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

## The Leaderboard tab's rows for a date arrived, or could not be fetched.
signal day_board_changed(date: String)

var base := ""
## What the Leaderboard tab shows per date: {state: "loading" | "ok" | "failed", rows, rules}.
## rules is the battle rules those clears were made under, which may be older than this copy's.
var day_boards := {}
## Rows per board, keyed "slot:key": [{name, a, t}], best first, as the server sent them.
var boards := {}


func _ready() -> void:
	if Store.hosted():
		base = str(JavaScriptBridge.eval("window.location.origin")) + "/api/warbandle"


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
		var parsed = JSON.parse_string(bytes.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS else null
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
func fetch_day_board(date: String, key: String, exact: bool) -> void:
	if not active():
		return
	var b: Dictionary = day_boards.get(date, {})
	day_boards[date] = {"state": "loading", "rows": b.get("rows", []), "rules": b.get("rules", key)}
	var with_key := func():
		_call(HTTPClient.METHOD_GET, "/scores?board=%s&rules=%s" % [date.uri_encode(), key.uri_encode()], "", func(code: int, d: Dictionary):
			if code == 200 and d.get("rows") is Array:
				day_boards[date] = {"state": "ok", "rows": _rows(d), "rules": key}
			else:
				day_boards[date] = {"state": "failed", "rows": [], "rules": key}
			day_board_changed.emit(date))
	if exact:
		with_key.call()
		return
	_call(HTTPClient.METHOD_GET, "/scores?board=%s" % date.uri_encode(), "", func(code: int, d: Dictionary):
		if code == 200 and d.get("rows") is Array:
			day_boards[date] = {"state": "ok", "rows": _rows(d), "rules": str(d.get("rules", key))}
			day_board_changed.emit(date)
		else:
			with_key.call())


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


## Ask the site for the battle it has stored for a date. Days are generated and proven beatable
## ahead of time and put in the site's database, so a new day needs no new build of the game. The
## request carries the rules this copy of the game plays by: a day proven under other rules is not
## offered, and the game falls back to the days in its own files or to making one up.
var _asked_days := {}


func want_day(date: String) -> void:
	if not active() or _asked_days.has(date):
		return
	_asked_days[date] = true
	_call(HTTPClient.METHOD_GET, "/day?date=%s&rules=%s" % [date.uri_encode(), Daily.rules_key().uri_encode()], "", func(code: int, d: Dictionary):
		if code != 200 or not (d.get("day") is Dictionary):
			return
		var day = Store._clean(d.day)
		if day != null and int(day.gold) > 0:
			Store.server_days[date] = day
			day_arrived.emit(date))


## Ask the server whether this visitor is signed in as the admin.
func check_admin() -> void:
	if not active():
		admin_checked.emit(false)
		return
	_call(HTTPClient.METHOD_GET, "/admin/whoami", "", func(code: int, d: Dictionary):
		admin_checked.emit(code == 200 and d.get("admin") == true))
