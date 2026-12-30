extends Node
## The game's link to its server, when it has one.
##
## Hosted on a real site, the game talks to that site's own API at /api/warbandle for the shared
## leaderboard and to ask whether this visitor is the admin. On the desktop, or served from this
## machine for development, there is no server: base stays empty and everything falls back to
## what is stored on the device.
##
## The server trusts nothing sent from here. It checks every field of a posted score, and the admin
## answer comes from a sign-in handled by the host (Cloudflare Access), never from this code.

## A board's rows arrived, or changed after a post.
signal board_changed
## A post finished. ok is false with a message to show when the server refused it.
signal post_done(ok: bool, message: String)
## The server answered whether this visitor is the admin.
signal admin_checked(ok: bool)
## The site's database had a battle for this date.
signal day_arrived(date: String)
## The site was asked for this date's battle and has none, or did not answer in time.
signal day_missing(date: String)
## The site said what day it is and what is in force.
signal state_arrived

## The Leaderboard tab's rows for a date arrived, or could not be fetched.
signal day_board_changed(date: String)

var base := ""
## What the Leaderboard tab shows per date: {state: "loading" | "ok" | "failed", rows, rules, at}.
## rules is the battle rules those clears were made under, which may be older than this copy's.
## at is when the rows came from the server (unix seconds). Boards that arrived are kept on the
## device, so the server is asked for a date at most once per FRESH seconds, across reloads too.
var day_boards := {}
const FRESH := 3600
const KEEP := 40
## Rows per board, keyed "slot:key": [{name, a, t}], best first, as the server sent them.
var boards := {}


func _ready() -> void:
	if Store.hosted():
		base = str(JavaScriptBridge.eval("window.location.origin")) + "/api/warbandle"
		var saved = Store.data.get("lb")
		if saved is Dictionary:
			for d in saved:
				var b = saved[d]
				if b is Dictionary and b.get("rows") is Array:
					var rows: Array = []
					for r in b.rows:
						if r is Dictionary:
							rows.append({"name": Store.clean_name(str(r.get("name", ""))), "a": int(r.get("a", 0)), "t": float(r.get("t", 0.0))})
					day_boards[str(d)] = {"state": "ok", "rows": rows, "rules": str(b.get("rules", "")), "at": int(b.get("at", 0))}


func active() -> bool:
	return base != ""


## A random id kept on this device. The server keeps one row per device per board, so a player can
## improve or rename their own row but cannot overwrite someone else's.
func _device() -> String:
	var d := str(Store.data.profile.get("device", ""))
	if d.length() < 16:
		# 16 random bytes from the browser's secure generator, as hex.
		d = str(JavaScriptBridge.eval("Array.from(crypto.getRandomValues(new Uint8Array(16)), b => b.toString(16).padStart(2, '0')).join('')"))
		Store.data.profile["device"] = d
		Store.save()
	return d


func _call(method: HTTPClient.Method, path: String, body: String, done: Callable) -> void:
	var h := HTTPRequest.new()
	add_child(h)
	h.timeout = 10.0
	# In a browser the response is already unpacked by the time it gets here. Left on, Godot tries
	# to unpack a compressed reply a second time and reports the request as failed.
	h.accept_gzip = false
	h.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, bytes: PackedByteArray):
		h.queue_free()
		# Only JSON is parsed: an error page from a plain file server is not, and is not reported.
		var text := bytes.get_string_from_utf8() if result == HTTPRequest.RESULT_SUCCESS else ""
		var parsed = JSON.parse_string(text) if text.begins_with("{") else null
		done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0, parsed if parsed is Dictionary else {}))
	var headers := PackedStringArray(["Content-Type: application/json"]) if body != "" else PackedStringArray()
	if h.request(base + path, headers, method, body) != OK:
		h.queue_free()
		done.call(0, {})


func fetch_board(slot: String, key: String) -> void:
	if not active():
		return
	_call(HTTPClient.METHOD_GET, "/scores?board=%s&rules=%s" % [slot.uri_encode(), key.uri_encode()], "", func(code: int, d: Dictionary):
		if code != 200 or not (d.get("rows") is Array):
			return
		boards[slot + ":" + key] = _rows(d)
		# The Play tab asks for today's board when the game loads and after a post, so the
		# Leaderboard tab gets that copy for free, with the player's own new clear in it.
		if slot == Daily.today():
			_keep_day_board(slot, boards[slot + ":" + key], key)
		board_changed.emit())


func _rows(d: Dictionary) -> Array:
	var rows: Array = []
	for r in d.rows:
		if r is Dictionary:
			rows.append({"name": Store.clean_name(str(r.get("name", ""))), "a": int(r.get("attempts", 0)), "t": float(r.get("time", 0.0))})
	return rows


## The leaderboard for a day's battle, for the Leaderboard tab. key is the board this copy of the
## game would play on that date. For today that is the board asked for, so the tab matches the Play
## tab. For an earlier day the server is asked without rules first: it answers with the board that
## day was actually played on, which survives later balance changes. A server that does not offer
## that yet refuses, and the request is made again with key.
##
## The server is only asked if this device has no copy of that date's board from the last hour.
func fetch_day_board(date: String, key: String, exact: bool) -> void:
	if not active():
		return
	var b: Dictionary = day_boards.get(date, {})
	var now := int(Time.get_unix_time_from_system())
	if b.get("state") == "loading":
		return
	if b.get("state") == "ok" and now - int(b.get("at", 0)) < FRESH and now >= int(b.get("at", 0)) and (not exact or str(b.get("rules", "")) == key):
		return
	var had: bool = b.get("state") == "ok"
	day_boards[date] = {"state": "loading", "rows": b.get("rows", []), "rules": b.get("rules", key), "at": int(b.get("at", 0))}
	var failed := func():
		# Keep showing the copy this device already had, if any.
		var cur: Dictionary = day_boards[date]
		day_boards[date] = {"state": "ok" if had else "failed", "rows": cur.rows if had else [], "rules": cur.rules, "at": cur.at}
		day_board_changed.emit(date)
	var with_key := func():
		_call(HTTPClient.METHOD_GET, "/scores?board=%s&rules=%s" % [date.uri_encode(), key.uri_encode()], "", func(code: int, d: Dictionary):
			if code == 200 and d.get("rows") is Array:
				_keep_day_board(date, _rows(d), key)
			else:
				failed.call())
	if exact:
		with_key.call()
		return
	_call(HTTPClient.METHOD_GET, "/scores?board=%s" % date.uri_encode(), "", func(code: int, d: Dictionary):
		if code == 200 and d.get("rows") is Array:
			_keep_day_board(date, _rows(d), str(d.get("rules", key)))
		elif code == 0:
			failed.call()
		else:
			with_key.call())


## Rows for a date arrived from the server: show them and remember them on this device.
func _keep_day_board(date: String, rows: Array, rules: String) -> void:
	day_boards[date] = {"state": "ok", "rows": rows, "rules": rules, "at": int(Time.get_unix_time_from_system())}
	var out := {}
	var dates := day_boards.keys()
	dates.sort()
	for d in dates.slice(maxi(0, dates.size() - KEEP)):
		var b: Dictionary = day_boards[d]
		if b.state == "ok":
			out[d] = {"rows": b.rows, "rules": b.rules, "at": b.at}
	Store.data["lb"] = out
	Store.save()
	day_board_changed.emit(date)


func post(slot: String, key: String, name: String, attempts: int, best: float, army: Array) -> void:
	if not active():
		return
	var body := JSON.stringify({"board": slot, "rules": key, "name": Store.clean_name(name), "attempts": attempts,
		"time": best, "army": army, "device": _device()})
	_call(HTTPClient.METHOD_POST, "/scores", body, func(code: int, d: Dictionary):
		if code == 200:
			post_done.emit(true, "")
			fetch_board(slot, key)
		elif code == 409:
			post_done.emit(false, "Someone already has that name on this board. Pick another.")
		elif code == 429:
			post_done.emit(false, "Too many posts from here today. Your clear is still saved on this device.")
		elif code == 0:
			post_done.emit(false, "Could not reach the leaderboard. Your clear is saved on this device.")
		else:
			post_done.emit(false, "The leaderboard did not accept that (%s)." % str(d.get("error", code))))


## Ask the site what is in force: its date (the day changes at midnight Eastern time for everyone),
## when that day ends, and the featured levels and unit looks. The answer is kept on the device and
## holds until the day ends, so the site is asked once per day per device, not on every visit.
var _asked_state := 0


func want_state() -> void:
	var now := int(Time.get_unix_time_from_system())
	# Within a day the answer is good for an hour, so a renamed day or a new featured level
	# reaches a player the same day without asking the site on every visit.
	var fresh := now < Daily.server_until and now - int(Store.data.state.get("at", 0)) < 3600
	if not active() or fresh or now - _asked_state < 60:
		return
	_asked_state = now
	_call(HTTPClient.METHOD_GET, "/state", "", func(code: int, d: Dictionary):
		var today := str(d.get("today", ""))
		if code != 200 or today.length() != 10 or int(d.get("until", 0)) <= int(Time.get_unix_time_from_system()):
			return
		var cfg = d.get("config")
		var renamed = d.get("names")
		Store.keep_state(today, int(d.until), cfg if cfg is Dictionary else {}, renamed if renamed is Dictionary else {})
		state_arrived.emit())


## Ask the site for the battle it has stored for a date. Days are made and proven beatable ahead of
## time and put in the site's database, so a new day needs no new build of the game. Each one
## carries the unit stats it was proven under. The site hands out any day that has started and
## refuses the ones that have not. A day already on this device is not asked for again.
var _asked_days := {}
## Dates asked for and not yet answered. While a date is here the game shows no battle for it:
## the site's day comes with its gold, and a stand-in shown first would only be swapped out.
var _pending_days := {}
## How long the site gets to answer before the game goes on without it.
const DAY_WAIT := 4.0


func day_pending(date: String) -> bool:
	return _pending_days.has(date)


func want_day(date: String) -> void:
	if not active() or _asked_days.has(date) or Store.server_days.has(date):
		return
	_asked_days[date] = true
	_pending_days[date] = true
	get_tree().create_timer(DAY_WAIT).timeout.connect(func(): _day_answered(date, false))
	_call(HTTPClient.METHOD_GET, "/day?date=%s" % date.uri_encode(), "", func(code: int, d: Dictionary):
		var day = Store._clean(d.day) if code == 200 and d.get("day") is Dictionary else null
		if day != null and int(day.gold) > 0:
			Store.keep_server_day(date, day)
			_day_answered(date, true)
		else:
			_day_answered(date, false))


## The answer for a date is in (or the wait ran out). A day that turns up after the wait still
## counts: it replaces the stand-in for as long as the player is setting up.
func _day_answered(date: String, found: bool) -> void:
	var was_pending := _pending_days.erase(date)
	if found:
		day_arrived.emit(date)
	elif was_pending:
		day_missing.emit(date)


## The helper that runs beside a local admin copy (tools/admin_server.py). It is the only way
## anything is published: it lives on this machine, checks every level and loads the site's
## database. path is under /local, and the answer comes back as (http code, parsed JSON).
func local(method: HTTPClient.Method, path: String, body: String, done: Callable) -> void:
	if not OS.has_feature("web"):
		done.call(0, {})
		return
	var keep := base
	base = str(JavaScriptBridge.eval("window.location.origin")) + "/local"
	_call(method, path, body, done)
	base = keep


## Ask the server whether this visitor is signed in as the admin.
func check_admin() -> void:
	if not active():
		admin_checked.emit(false)
		return
	_call(HTTPClient.METHOD_GET, "/admin/whoami", "", func(code: int, d: Dictionary):
		admin_checked.emit(code == 200 and d.get("admin") == true))
