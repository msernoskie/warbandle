extends Node
## Everything the game remembers.
##
## Two layers. "Published" is a file shipped inside the game (res://data/published.json): unit stats,
## effects, looks, scheduled scenarios and curated challenges, the same for every player.
## "Local" is this player's own file: their attempts and best times, plus, for the admin, a working
## copy of the shared data that only reaches players when it is published and the game is rebuilt.
## A second shipped file (res://data/days.json) holds days generated ahead of time and proven beatable.

const PATH := "user://warband.json"
const PUB_PATH := "res://data/published.json"
const DAYS_PATH := "res://data/days.json"
const SHARED := ["scenarios", "units", "looks2", "effects", "curated", "names"]

var data := {"days": {}, "scenarios": {}, "units": {}, "gold": {}, "looks2": {}, "effects": {}, "curated": {}, "profile": {}, "scores": {}, "lb": {}, "state": {}, "sdays": {}, "names": {}}
var pub := {}
var bundled := {}

var _asked_admin := false
## True once the server has confirmed this visitor is signed in as the admin (hosted game only).
var admin_ok := false
var _host := ""
var _force_server := false


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _ready() -> void:
	if OS.has_feature("web"):
		_asked_admin = str(JavaScriptBridge.eval("window.location.search")).contains("admin")
		_host = str(JavaScriptBridge.eval("window.location.hostname"))
		# For testing against a stand-in server on this machine: ?server makes a local copy use its API.
		_force_server = str(JavaScriptBridge.eval("window.location.search")).contains("server")
	pub = _read(PUB_PATH)
	bundled = _read(DAYS_PATH)
	var had := FileAccess.file_exists(PATH)
	var parsed := _read(PATH)
	for k in data.keys():
		if parsed.get(k) is Dictionary:
			data[k] = parsed[k]
	if not had:
		# First run on this machine: start the working copy from what is published.
		for k in SHARED:
			if pub.get(k) is Dictionary:
				data[k] = pub[k].duplicate(true)
	# What the site said on an earlier visit: its day, and the battles already fetched.
	Daily.eastern = hosted()
	if hosted():
		Daily.server_today = str(data.state.get("today", ""))
		Daily.server_until = int(data.state.get("until", 0))
		for d in data.sdays:
			var day = _clean(data.sdays[d])
			if day != null:
				server_days[str(d)] = day
	apply()


func save() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


## True when the game is running in a browser on a real site, as opposed to the desktop project or
## a copy served from this machine for development.
func hosted() -> bool:
	if not OS.has_feature("web"):
		return false
	if _force_server:
		return true
	if _host == "localhost" or _host == "127.0.0.1" or _host == "[::1]" or _host.ends_with(".localhost") or _host == "":
		return false
	# An admin copy served to the home network (tools/admin_server.py with WARBANDLE_BIND set) is a
	# development copy too. A private address can never be the real site.
	return not _private_host(_host)


## True for an address that only exists inside a private network: 10.x.x.x, 192.168.x.x,
## 172.16.x.x to 172.31.x.x.
static func _private_host(h: String) -> bool:
	if not h.is_valid_ip_address() or h.contains(":"):
		return false
	var p := h.split(".")
	var a := int(p[0])
	var b := int(p[1])
	return a == 10 or (a == 192 and b == 168) or (a == 172 and b >= 16 and b <= 31)


## Who gets the developer tabs (Scenarios, Units):
## - the desktop project, always
## - a browser copy served from this machine, when the address ends in ?admin
## - the hosted game, only when the address ends in ?admin AND the server confirms the visitor is
##   signed in as the admin. There is no password in the game: the sign-in belongs to the host.
## The tabs only ever change data stored in that browser, so nothing here is a way into the server.
func is_admin() -> bool:
	if not OS.has_feature("web"):
		return true
	if not _asked_admin:
		return false
	return admin_ok if hosted() else true


## True when the hosted game should ask the server about the admin sign-in.
func wants_admin_check() -> bool:
	return hosted() and _asked_admin and not admin_ok


## The name a player types after a win. Letters and digits only, 16 at most.
static func clean_name(t: String) -> String:
	var out := ""
	for ch in t:
		if (ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z"):
			out += ch
	return out.substr(0, 16)


func player_name() -> String:
	return clean_name(str(data.profile.get("name", "")))


func set_player_name(n: String) -> void:
	data.profile["name"] = clean_name(n)
	save()


## Record a clear on the leaderboard for one board. One entry per name, best result kept.
## Today this list lives on the player's own device; a score server would receive the same call.
func post_score(slot: String, key: String, name: String, attempts: int, best: float, army: Array = []) -> void:
	var k := slot + ":" + key
	if not (data.scores.get(k) is Dictionary):
		data.scores[k] = {}
	data.scores[k][clean_name(name)] = {"a": attempts, "t": best}
	save()
	# On a hosted game the clear also goes to the shared leaderboard, with the army that won it.
	Net.post(slot, key, name, attempts, best, army)


func drop_score(slot: String, key: String, name: String) -> void:
	var k := slot + ":" + key
	if data.scores.get(k) is Dictionary:
		data.scores[k].erase(name)


## The leaderboard for one board: fewest attempts first, then fastest clear.
func scores(slot: String, key: String) -> Array:
	if Net.active() and Net.boards.has(slot + ":" + key):
		return Net.boards[slot + ":" + key]
	var out: Array = []
	var src = data.scores.get(slot + ":" + key)
	if src is Dictionary:
		for n in src:
			out.append({"name": str(n), "a": int(src[n].get("a", 0)), "t": float(src[n].get("t", 0.0))})
	out.sort_custom(func(x, y): return x.a < y.a or (x.a == y.a and (x.t < y.t or (x.t == y.t and x.name < y.name))))
	return out


## Shared data as this session should see it: the admin's working copy, or what was published.
func shared(k: String) -> Dictionary:
	if is_admin():
		return data[k]
	var p = pub.get(k)
	return p if p is Dictionary else {}


func apply() -> void:
	Sim.apply_overrides(shared("units"))
	Sim.apply_effects(shared("effects"))
	var looks = config().get("looks2")
	Sprites.set_skins(shared("looks2") if is_admin() or not (looks is Dictionary) else looks)


## Put in force the unit stats a board is played under. A board from the site's database brings
## its own; anything else uses the published stats. The admin always plays under the working copy,
## which is the point of an admin copy.
func apply_day(day: Dictionary) -> void:
	if is_admin():
		apply()
		return
	var u = day.get("units")
	var e = day.get("effects")
	Sim.apply_overrides(u if u is Dictionary else shared("units"))
	Sim.apply_effects(e if e is Dictionary else shared("effects"))


## The key of a board under its own stats, leaving the stats now in force as they were.
func key_for(day: Dictionary) -> String:
	var defs = Sim.defs
	var effects = Sim.effects
	apply_day(day)
	var k := Daily.key_of(day)
	Sim.defs = defs
	Sim.effects = effects
	return k


## What the site last said is in force apart from the days: featured levels and unit looks.
func config() -> Dictionary:
	var c = data.state.get("config")
	return c if c is Dictionary else {}


## Write the admin's working copy into the game's own files. Only works when the game is run from its
## project folder (the editor, or godot --path), and reaches players at the next build.
func publish() -> String:
	if OS.has_feature("web"):
		return "Publishing works from the desktop project, not the browser."
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var f := FileAccess.open(PUB_PATH, FileAccess.WRITE)
	if f == null:
		return "Could not write the published file. Run the game from its project folder."
	var out := {}
	for k in SHARED:
		out[k] = data[k]
	f.store_string(JSON.stringify(out, "\t"))
	pub = out.duplicate(true)
	return ""


func get_day(slot: String, key: String) -> Dictionary:
	return data.days.get(slot + ":" + key, {})


func set_day(slot: String, key: String, st: Dictionary) -> void:
	data.days[slot + ":" + key] = st.duplicate(true)
	save()


func get_gold(slot: String, key: String) -> int:
	return int(data.gold.get(slot + ":" + key, -1))


func set_gold(slot: String, key: String, g: int) -> void:
	data.gold[slot + ":" + key] = g
	save()


## Tidy a stored board (scheduled day, curated challenge or generated day) into the shape the game uses.
func _clean(d):
	if not (d is Dictionary) or not (d.get("enemies") is Array):
		return null
	var en: Array = []
	for e in d.enemies:
		if e is Dictionary and Sim.FOE_TYPES.has(e.get("t")):
			en.append({"t": str(e.t), "x": float(e.x), "y": float(e.y)})
	if en.is_empty():
		return null
	var ter: Array = []
	if d.get("terrain") is Array:
		for t in d.terrain:
			if t is Dictionary and Sim.TERRAIN.has(t.get("k")):
				ter.append({"k": str(t.k), "c": int(t.c), "r": int(t.r)})
	var out := {"name": str(d.get("name", "Custom warband")), "blurb": str(d.get("blurb", "")), "enemies": en, "gold": int(d.get("gold", 0)), "terrain": ter}
	# A board from the site's database carries the unit stats it was proven under, so it plays the
	# same on any later day. Sim.apply_overrides and Sim.apply_effects ignore anything unknown.
	if d.get("units") is Dictionary:
		out["units"] = d.units
	if d.get("effects") is Dictionary:
		out["effects"] = d.effects
	# The battle code version the board's gold was proven under, kept so a later build with
	# different battle rules can tell the gold no longer fits (see server_day).
	if d.has("v"):
		out["v"] = int(d.v)
	return out


func get_scenario(date: String):
	return _clean(shared("scenarios").get(date))


func set_scenario(date: String, d: Dictionary) -> void:
	data.scenarios[date] = d
	save()


func del_scenario(date: String) -> void:
	data.scenarios.erase(date)
	save()


## A day generated ahead of time and proven beatable, if the rules have not changed since it was made.
## Days the hosting site handed over from its database, already checked: date -> day.
var server_days := {}


## Keep a battle the site handed over. A day that has started never changes on the site, so it is
## fetched once per device. Only the most recent ones are kept.
func keep_server_day(date: String, day: Dictionary) -> void:
	server_days[date] = day
	data.sdays[date] = day
	var dates: Array = data.sdays.keys()
	dates.sort()
	for d in dates.slice(0, maxi(0, dates.size() - 60)):
		data.sdays.erase(d)
	save()


## Keep what the site said is in force: its date, when that day ends, featured levels and looks.
func keep_state(today: String, until: int, cfg: Dictionary, renamed: Dictionary = {}) -> void:
	data.state = {"today": today, "until": until, "config": cfg, "names": renamed, "at": int(Time.get_unix_time_from_system())}
	Daily.server_today = today
	Daily.server_until = until
	save()
	apply()


## The day the site's database holds for this date, or null.
## A day proven under other battle rules than this build plays by is not offered: its gold was
## worked out for different fights. The game then falls back to the days in its own files, or
## works one out on the spot. (Days stored before the version was recorded were all made under 27.)
func server_day(date: String):
	var d = server_days.get(date)
	if d is Dictionary and int(d.get("v", 27)) != Sim.VERSION:
		return null
	return d


## A day shipped in the game's own files, as long as the battle code has not changed since.
func bundled_day(date: String):
	if not (bundled.get("days") is Dictionary) or not (bundled.days.get(date) is Dictionary):
		return null
	if int(bundled.days[date].get("v", -1)) != Sim.VERSION:
		return null
	return _clean(bundled.days[date])


## The battle for a date from the best source this copy has: on an admin copy one scheduled in the
## Scenarios tab, then one from the site's database, then one shipped in the game's files, and only
## then one made up on the spot. Players get scheduled levels as ordinary days from the database.
func day_for(date: String) -> Dictionary:
	var c = get_scenario(date)
	if c == null:
		c = server_day(date)
	if c == null:
		c = bundled_day(date)
	var day: Dictionary = c if c != null else Daily.gen_day(date)
	# A day's name and briefing can be changed after the fact, for any day, without touching the
	# battle itself: the new words are laid over whatever the day came with.
	var n = names().get(date)
	if n is Dictionary and str(n.get("name", "")).strip_edges() != "":
		day = day.duplicate()
		day["name"] = str(n.name)
		day["blurb"] = str(n.get("blurb", day.get("blurb", "")))
	return day


## New names and briefings for days, by date: {"2026-12-04": {"name": ..., "blurb": ...}}. The
## admin sees the working copy; players get what the site has in force, or failing that what
## shipped in the game's files. A day's leaderboard does not depend on its name.
func names() -> Dictionary:
	if is_admin():
		return data.names
	var live = data.state.get("names")
	if live is Dictionary and not live.is_empty():
		return live
	var p = pub.get("names")
	return p if p is Dictionary else {}


func set_day_name(date: String, name: String, blurb: String) -> void:
	data.names[date] = {"name": name.strip_edges().substr(0, 60), "blurb": blurb.strip_edges().substr(0, 240)}
	save()


func del_day_name(date: String) -> void:
	data.names.erase(date)
	save()


func get_curated() -> Array:
	var out: Array = []
	var src := shared("curated")
	# Players get the featured levels the site has in force. Each brings its own unit stats.
	var live = config().get("curated")
	if not is_admin() and live is Dictionary:
		src = live
	var ids := src.keys()
	ids.sort()
	for id in ids:
		var c = _clean(src[id])
		if c != null:
			c["id"] = str(id)
			out.append(c)
	return out


func add_curated(d: Dictionary) -> String:
	var id := "c%d" % int(Time.get_unix_time_from_system() * 1000.0)
	data.curated[id] = d
	save()
	return id


func del_curated(id: String) -> void:
	data.curated.erase(id)
	save()


func set_skins(o: Dictionary) -> void:
	data.looks2 = o
	save()
	apply()


func set_effects(o: Dictionary) -> void:
	data.effects = o
	save()
	apply()


func set_units(overrides: Dictionary) -> void:
	data.units = overrides
	save()
	apply()
