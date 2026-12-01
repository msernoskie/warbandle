class_name Daily
extends RefCounted
## Dates, the date-seeded daily warband, army merge rules and the gold calibration.

const LAUNCH := "2026-11-26"


static func fmt(y: int, m: int, d: int) -> String:
	return "%04d-%02d-%02d" % [y, m, d]


## The hosted game's day is the site's day: it changes at midnight Eastern time for everyone, not
## on each device's own clock. The site says what today is and when it ends (Net.want_state), and
## those two values are kept here. Empty on the desktop and on a plain local copy.
static var server_today := ""
static var server_until := 0
## Set on a hosted game, where the date must not come from the device's own time zone.
static var eastern := false


static func today() -> String:
	if server_today != "" and int(Time.get_unix_time_from_system()) < server_until:
		return server_today
	if eastern:
		# Not heard from the site yet, or its day has just ended: work the Eastern date out here.
		# The site still refuses days that have not started, so a wrong clock opens nothing early.
		var s := str(JavaScriptBridge.eval("new Intl.DateTimeFormat('en-CA', {timeZone: 'America/New_York', year: 'numeric', month: '2-digit', day: '2-digit'}).format(new Date())"))
		if s.length() == 10:
			return s
	var d := Time.get_date_dict_from_system()
	return fmt(d.year, d.month, d.day)


## Seconds until the next battle starts.
static func secs_left() -> int:
	var now := int(Time.get_unix_time_from_system())
	if server_until > now:
		return server_until - now
	if eastern:
		var t := str(JavaScriptBridge.eval("new Intl.DateTimeFormat('en-GB', {timeZone: 'America/New_York', hour: '2-digit', minute: '2-digit', second: '2-digit', hourCycle: 'h23'}).format(new Date())"))
		var p := t.split(":")
		if p.size() == 3:
			return 86400 - (int(p[0]) * 3600 + int(p[1]) * 60 + int(p[2]))
	var n := Time.get_time_dict_from_system()
	return 86400 - (n.hour * 3600 + n.minute * 60 + n.second)


static func unix(date: String) -> int:
	return Time.get_unix_time_from_datetime_string(date + "T12:00:00")


static func add_days(date: String, n: int) -> String:
	var d := Time.get_date_dict_from_unix_time(unix(date) + n * 86400)
	return fmt(d.year, d.month, d.day)


static func day_no(date: String) -> int:
	return int(round((unix(date) - unix(LAUNCH)) / 86400.0)) + 1


static func nice(date: String) -> String:
	var d := Time.get_datetime_dict_from_datetime_string(date + "T12:00:00", true)
	var wd := ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
	var mo := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s %s %d" % [wd[d.weekday], mo[d.month - 1], d.day]


static func _put(out: Array, used: Dictionary, t: String, cx: float, cy: float) -> void:
	var best := -1
	var bd := 1e9
	for c in range(5, Sim.COLS):
		for w in Sim.ROWS:
			var k := c * Sim.ROWS + w
			if used.has(k):
				continue
			var d := (c + 0.5 - cx) * (c + 0.5 - cx) + (w + 0.5 - cy) * (w + 0.5 - cy)
			if d < bd:
				bd = d
				best = k
	if best < 0:
		return
	used[best] = true
	out.append({"t": t, "x": float(best / Sim.ROWS) + 0.5, "y": float(best % Sim.ROWS) + 0.5})


## The enemy for a date. A salt above zero rolls a different one for the same date, used when the
## first roll turns out to be unbeatable.
static func gen_day(date: String, salt: int = 0) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = ("warband:" + date + ("" if salt == 0 else "#%d" % salt)).hash()
	var out: Array = []
	var used := {}
	var kind := r.randi_range(0, 6)
	var name := ""
	var blurb := ""
	match kind:
		0:
			var packs := r.randi_range(2, 4)
			for i in packs:
				var cx := 5.5 + r.randf() * 4.0
				var cy := 0.5 + r.randf() * 5.0
				for j in r.randi_range(3, 5):
					_put(out, used, "goblin", cx, cy)
				if r.randf() < 0.35:
					_put(out, used, "slinger", cx + 1.0, cy)
			name = ["", "", "Two", "Three", "Four"][packs] + " goblin packs"
			blurb = "Small raiding parties spread across the field. Each goblin is weak, but they arrive together."
		1:
			_put(out, used, "warlord", 8.0, 3.0)
			for j in r.randi_range(0, 3):
				_put(out, used, "goblin", 6.0, 3.0)
			name = "The Warlord"
			blurb = "One enormous goblin. Every swing also hits whoever stands beside its target."
		2:
			var b := r.randi_range(2, 3)
			for i in b:
				_put(out, used, "brute", 6.5 + r.randf() * 2.0, 0.5 + r.randf() * 5.0)
			for j in r.randi_range(3, 6):
				_put(out, used, "goblin", 6.0, 3.0)
			name = ("Two" if b == 2 else "Three") + " brutes and their runts"
			blurb = "Slow, heavy hitters with a screen of goblins out front."
		3:
			for i in r.randi_range(4, 7):
				_put(out, used, "wolf", 6.0 + r.randf() * 3.5, 0.5 + r.randf() * 5.0)
			for j in r.randi_range(0, 4):
				_put(out, used, "goblin", 5.5, 3.0)
			name = "Cutthroat gang"
			blurb = "Cutthroats slip straight past your front line to reach archers and mages."
		4:
			var s := r.randi_range(4, 6)
			for i in s:
				_put(out, used, "slinger", 9.0, 0.5 + i * (5.0 / (s - 1)))
			for j in r.randi_range(4, 7):
				_put(out, used, "goblin", 5.5, 0.5 + r.randf() * 5.0)
			name = "Bomb squad"
			blurb = "Bombers charge in behind a screen of goblins. Kill them before their fuses burn down."
		5:
			_put(out, used, "brute", 6.5, 3.0)
			var wy := 1.0 + r.randf() * 4.0
			for j in r.randi_range(2, 3):
				_put(out, used, "wolf", 7.5, wy)
			for j in r.randi_range(3, 4):
				_put(out, used, "goblin", 5.5, 3.0)
			for j in r.randi_range(2, 3):
				_put(out, used, "slinger", 9.0, 3.0)
			name = "Mixed warband"
			blurb = "A bit of everything: a brute, cutthroats on the flank, bombers behind."
		_:
			for i in r.randi_range(14, 18):
				_put(out, used, "goblin", 5.5 + r.randf() * 4.0, 0.5 + r.randf() * 5.0)
			name = "Goblin horde"
			blurb = "No plan, no formation, just a great many goblins."
	# Every day gets two to four squares of terrain in the two columns between the armies. Most days
	# use one kind; about a third mix in a second. At most three squares go in one column, so there
	# is always a way through.
	var terrain: Array = []
	var kinds := ["chasm", "barrier", "wall"]
	var kind_a: String = kinds[r.randi_range(0, 2)]
	var kind_b: String = kinds[r.randi_range(0, 2)] if r.randf() < 0.35 else kind_a
	var want := r.randi_range(2, 4)
	var per_col := {4: 0, 5: 0}
	var tries := 0
	while terrain.size() < want and tries < 60:
		tries += 1
		var c := r.randi_range(4, 5)
		var w := r.randi_range(0, Sim.ROWS - 1)
		if used.has(c * Sim.ROWS + w) or per_col[c] >= 3:
			continue
		used[c * Sim.ROWS + w] = true
		per_col[c] += 1
		terrain.append({"k": kind_a if terrain.size() % 2 == 0 else kind_b, "c": c, "r": w})
	return {"name": name, "blurb": blurb, "enemies": out, "terrain": terrain}


## Identifies the rules in force: unit stats, effects and the battle code version.
static func rules_key() -> String:
	return str(JSON.stringify([Sim.defs, Sim.VERSION, Sim.effects]).hash())


## Identifies one exact challenge: the enemies, the gold and the unit stats in force.
static func key_of(day: Dictionary) -> String:
	return str(JSON.stringify([day.enemies, int(day.get("gold", 0)), Sim.defs, Sim.VERSION, day.get("terrain", []), Sim.effects]).hash())


static func cost(p: Dictionary) -> int:
	var item := str(p.get("i", ""))
	return int(Sim.defs[p.t].cost) * (3 if int(p.get("s", 1)) == 2 else 1) + Sim.item_cost(item)


## Fuse three 1-star copies into a 2-star on the unit at index i, using its two nearest copies.
static func merge_at(army: Array, i: int) -> bool:
	var keep: Dictionary = army[i]
	if int(keep.s) == 2:
		return false
	var others: Array = []
	for j in army.size():
		var p: Dictionary = army[j]
		if j != i and p.t == keep.t and int(p.s) != 2:
			var dc := int(p.c) - int(keep.c)
			var dr := int(p.r) - int(keep.r)
			others.append([dc * dc + dr * dr, j])
	if others.size() < 2:
		return false
	others.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var a: int = others[0][1]
	var b: int = others[1][1]
	keep.s = 2
	army.remove_at(maxi(a, b))
	army.remove_at(mini(a, b))
	return true


## Squares units cannot stand on, keyed by column * ROWS + row.
static func blocked_cells(terrain: Array) -> Dictionary:
	var out := {}
	for t in terrain:
		if Sim.TERRAIN.has(t.k) and Sim.TERRAIN[t.k].move:
			out[int(t.c) * Sim.ROWS + int(t.r)] = true
	return out


static func free_cells(army: Array, blocked: Dictionary = {}) -> Array:
	var taken := blocked.duplicate()
	for p in army:
		taken[int(p.c) * Sim.ROWS + int(p.r)] = true
	var out: Array = []
	for k in Sim.ZONE * Sim.ROWS:
		if not taken.has(k):
			out.append(k)
	return out


static func split_at(army: Array, i: int, blocked: Dictionary = {}) -> bool:
	var u: Dictionary = army[i]
	if int(u.s) != 2:
		return false
	var free: Array = []
	for k in free_cells(army, blocked):
		var c: int = k / Sim.ROWS
		var r: int = k % Sim.ROWS
		free.append([(c - int(u.c)) * (c - int(u.c)) + (r - int(u.r)) * (r - int(u.r)), k])
	if free.size() < 2:
		return false
	free.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	u.s = 1
	for n in 2:
		var k: int = free[n][1]
		army.append({"t": u.t, "c": k / Sim.ROWS, "r": k % Sim.ROWS, "s": 1})
	return true


static func rand_army(r: RandomNumberGenerator, g: int, blocked: Dictionary = {}) -> Array:
	var army: Array = []
	while true:
		var ok: Array = []
		for t in Sim.PLAYER_TYPES:
			if int(Sim.defs[t].cost) <= g:
				ok.append(t)
		var free := free_cells(army, blocked)
		if ok.is_empty() or free.is_empty():
			break
		var t: String = ok[r.randi_range(0, ok.size() - 1)]
		var k: int = free[r.randi_range(0, free.size() - 1)]
		army.append({"t": t, "c": k / Sim.ROWS, "r": k % Sim.ROWS, "s": 1})
		g -= maxi(1, int(Sim.defs[t].cost))
		if r.randf() < 0.5:
			merge_at(army, army.size() - 1)
	return army


## Starting gold: the smallest purse at which a few randomly built armies win.
## That proves the day is beatable and leaves room for a planned army to do it cleanly.
## Runs in slices so the game stays responsive while it works.
class Calib:
	const N := 16
	const NEED := 2
	var enemies: Array
	var terrain: Array
	var blocked: Dictionary
	var base_seed: int
	var lo := 3
	var hi := 60
	var mid := 0
	var i := 0
	var wins := 0
	var rng: RandomNumberGenerator
	var done := false
	var gold := 0
	## A winning army found at the final gold: proof the day can be beaten.
	var proof: Array = []
	var _proofs := {}

	func _init(e: Array, date: String, t: Array = []) -> void:
		enemies = e
		terrain = t
		blocked = Daily.blocked_cells(t)
		base_seed = ("gold:" + date).hash()
		_next()

	func _next() -> void:
		if lo >= hi:
			done = true
			gold = lo
			proof = _proofs.get(gold, [])
			return
		mid = (lo + hi) >> 1
		i = 0
		wins = 0
		rng = RandomNumberGenerator.new()
		rng.seed = base_seed + mid * 7919

	func advance(ms: int) -> void:
		var t0 := Time.get_ticks_msec()
		while not done and Time.get_ticks_msec() - t0 < ms:
			var army := Daily.rand_army(rng, mid, blocked)
			var s := Sim.make(army, enemies, false, terrain)
			s.run()
			i += 1
			if s.result == "win":
				wins += 1
				if not _proofs.has(mid):
					_proofs[mid] = army
			if wins >= NEED:
				hi = mid
				_next()
			elif i >= N:
				lo = mid + 1
				_next()


static func calibrate_now(enemies: Array, date: String, terrain: Array = []) -> int:
	var c := Calib.new(enemies, date, terrain)
	while not c.done:
		c.advance(1000)
	return c.gold
