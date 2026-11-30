extends SceneTree
## Replays a board exported from the game's Debug button and reports what every unit did.
##
##   godot --headless -s tools/replay.gd -- --file=/path/to/debug.json [--trace]
##
## The export holds the enemies, terrain, the placed army and any stat changes, so the fight here is
## the same fight the player saw. For each unit it prints how far it walked compared with the
## straight line (a wandering unit scores high), how often it reversed direction (jitter), how close
## it got to its neighbours (overlap), and when it first attacked. --trace adds positions twice a second.

func _init() -> void:
	var path := ""
	var trace := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--file="):
			path = a.substr(7)
		elif a == "--trace":
			trace = true
	if path == "" or not FileAccess.file_exists(path):
		print("give a debug export with --file=path")
		quit(1)
		return
	var d = JSON.parse_string(FileAccess.open(path, FileAccess.READ).get_as_text())
	if not (d is Dictionary):
		print("that file is not a debug export")
		quit(1)
		return
	if d.get("units") is Dictionary:
		Sim.apply_overrides(d.units)
	if d.get("effects") is Dictionary:
		Sim.apply_effects(d.effects)
	var day: Dictionary = d.day
	var army: Array = d.army
	if int(d.get("v", Sim.VERSION)) != Sim.VERSION:
		print("note: exported under battle rules v%d, replaying under v%d, so the fight may differ" % [int(d.v), Sim.VERSION])
	var s := Sim.make(army, day.enemies, true, day.get("terrain", []))
	var n := s.units.size()
	var walked: Array = []
	var start: Array = []
	var last: Array = []
	var lastdir: Array = []
	var flips: Array = []
	var first_atk: Array = []
	var closest: Array = []
	for u in s.units:
		walked.append(0.0)
		start.append(Vector2(u.x, u.y))
		last.append(Vector2(u.x, u.y))
		lastdir.append(Vector2.ZERO)
		flips.append(0)
		first_atk.append(-1.0)
		closest.append(99.0)
	while s.result == "":
		s.step()
		for e in s.events:
			if e.e == "atk" and first_atk[e.id] < 0.0:
				first_atk[e.id] = s.time()
		s.events.clear()
		for u in s.units:
			if u.hp <= 0.0:
				continue
			var p := Vector2(u.x, u.y)
			var mv: Vector2 = p - last[u.id]
			if mv.length() > 0.0005:
				walked[u.id] += mv.length()
				if lastdir[u.id] != Vector2.ZERO and mv.normalized().dot(lastdir[u.id]) < -0.3:
					flips[u.id] += 1
				lastdir[u.id] = mv.normalized()
			last[u.id] = p
			for w in s.units:
				if w.id != u.id and w.hp > 0.0:
					var gap: float = p.distance_to(Vector2(w.x, w.y)) - u.r - w.r
					if gap < closest[u.id]:
						closest[u.id] = gap
		if trace and s.tick % 10 == 0:
			var row := "t=%4.1f " % s.time()
			for u in s.units:
				row += "%s%d(%.2f,%.2f)%s " % [u.type.substr(0, 3), u.id, u.x, u.y, "" if u.hp > 0.0 else "x"]
			print(row)
	print("result: %s at %.2fs, %d enemies left" % [s.result, s.time(), s.foes_left])
	for u in s.units:
		var straight: float = start[u.id].distance_to(last[u.id])
		print("%-2d %-8s %s%s start (%.1f,%.1f) end (%.2f,%.2f) | walked %.2f, straight %.2f | reversals %d | nearest gap to another unit %.2f%s | first attack %s | %s" % [
			u.id, u.type, "ally " if u.team == 0 else "enemy", " 2-star" if u.star == 2 else "", start[u.id].x, start[u.id].y, last[u.id].x, last[u.id].y,
			walked[u.id], straight, flips[u.id], closest[u.id], " OVERLAP" if closest[u.id] < -0.08 else "",
			("%.2fs" % first_atk[u.id]) if first_atk[u.id] >= 0.0 else "never", "alive" if u.hp > 0.0 else "died %.2fs" % (u.dead * Sim.DT)])
	quit()
