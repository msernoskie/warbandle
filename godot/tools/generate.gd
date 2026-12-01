extends SceneTree
## Generates the coming days ahead of time and proves each one beatable.
##
##   godot --headless -s tools/generate.gd -- --days=7 [--from=2026-12-01]
##
## For every date it builds the day's enemy, finds the smallest gold at which thrown-together armies
## start winning, keeps one of those winning armies as proof, and replays that army to confirm the win.
## A day that cannot be beaten at any gold is thrown away and rolled again. The result is written to
## data/days.json, which ships inside the game, so players never wait for the gold to be worked out
## and never get an impossible day. Run it nightly or weekly, then rebuild the web export.

func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
	return parsed if parsed is Dictionary else {}


func _init() -> void:
	var days := 7
	var from := Daily.today()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--days="):
			days = int(a.substr(7))
		elif a.begins_with("--from="):
			from = a.substr(7)
	# Use the published stats, so the proof holds for what players actually get.
	var pub := _read("res://data/published.json")
	if pub.get("units") is Dictionary:
		Sim.apply_overrides(pub.units)
	if pub.get("effects") is Dictionary:
		Sim.apply_effects(pub.effects)
	var scheduled: Dictionary = {}
	if pub.get("scenarios") is Dictionary:
		scheduled = pub.scenarios
	# Every day carries the stat changes it was proven under, so it plays the same on any later
	# day, whatever the stats are by then.
	var units: Dictionary = pub.units if pub.get("units") is Dictionary else {}
	var effects: Dictionary = pub.effects if pub.get("effects") is Dictionary else {}
	var rules := Daily.rules_key()
	var old := _read("res://data/days.json")
	var out := {}
	if str(old.get("rules", "")) == rules and old.get("days") is Dictionary:
		out = old.days
		# A level scheduled last time may have been moved or removed since: those are worked out again.
		for d in out.keys():
			if bool(out[d].get("scheduled", false)):
				out.erase(d)
	var bad := 0
	for i in days:
		var date := Daily.add_days(from, i)
		if scheduled.has(date):
			var sc: Dictionary = scheduled[date]
			var terrain: Array = sc.get("terrain", [])
			var c := Daily.Calib.new(sc.enemies, date, terrain)
			while not c.done:
				c.advance(1000)
			# A level saved without gold gets the gold at which it becomes beatable.
			var g := int(sc.get("gold", 0))
			if g <= 0:
				g = c.gold
			var ok := c.gold < 60 and g >= c.gold
			print("%s  scheduled  %-28s gold %d, random armies start winning at %d: %s" % [date, sc.get("name", "?"), g, c.gold, "beatable" if ok else "CHECK THIS ONE, it may be too hard"])
			out.erase(date)
			if not ok:
				bad += 1
				continue
			# A scheduled level goes out as that date's day, with the gold its author set.
			out[date] = {"name": str(sc.get("name", "Custom warband")), "blurb": str(sc.get("blurb", "")), "enemies": sc.enemies,
				"terrain": terrain, "gold": g, "proof": c.proof, "scheduled": true}
			continue
		var made := false
		for salt in 10:
			var day := Daily.gen_day(date, salt)
			var c := Daily.Calib.new(day.enemies, date, day.terrain)
			while not c.done:
				c.advance(1000)
			if c.gold >= 60 or c.proof.is_empty():
				continue
			var check := Sim.make(c.proof, day.enemies, false, day.terrain)
			check.run()
			if check.result != "win":
				continue
			day["gold"] = c.gold
			day["proof"] = c.proof
			day["salt"] = salt
			out[date] = day
			print("%s  generated  %-28s %2d enemies, gold %2d, proof army of %d wins in %.1fs%s" % [date, day.name, day.enemies.size(), c.gold, c.proof.size(), check.time(), "" if salt == 0 else " (roll %d)" % (salt + 1)])
			made = true
			break
		if not made:
			bad += 1
			print("%s  FAILED: ten rolls and none was beatable" % date)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data"))
	var f := FileAccess.open("res://data/days.json", FileAccess.WRITE)
	for d in out:
		out[d]["units"] = units
		out[d]["effects"] = effects
		out[d]["v"] = Sim.VERSION
	f.store_string(JSON.stringify({"rules": rules, "v": Sim.VERSION, "made": Time.get_datetime_string_from_system(), "days": out}, "\t"))
	f.close()
	print("wrote data/days.json with %d days, %d problems" % [out.size(), bad])
	quit(1 if bad > 0 else 0)
