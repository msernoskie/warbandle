extends SceneTree
## Headless check: godot --headless --path godot -s tests/balance.gd
## Generates two weeks of days, calibrates gold, and confirms the sim is deterministic.


func _init() -> void:
	var bad := 0
	for i in 14:
		var date := Daily.add_days(Daily.LAUNCH, i)
		var day := Daily.gen_day(date)
		var t0 := Time.get_ticks_msec()
		var gold := Daily.calibrate_now(day.enemies, date, day.terrain)
		var blocked := Daily.blocked_cells(day.terrain)
		var ms := Time.get_ticks_msec() - t0
		var rng := RandomNumberGenerator.new()
		rng.seed = 12345 + i
		var wins := 0
		var casts := 0
		for k in 30:
			var army := Daily.rand_army(rng, gold, blocked)
			var a := Sim.make(army, day.enemies, true, day.terrain)
			a.run()
			var b := Sim.make(army, day.enemies, false, day.terrain)
			b.run()
			if a.result != b.result or a.tick != b.tick:
				bad += 1
			if a.result == "win":
				wins += 1
			for u in a.units:
				pass
		var tk: String = str(day.terrain[0].k) + " x" + str(day.terrain.size()) if not day.terrain.is_empty() else "none"
		print("%s  %-30s n=%-3d terrain=%-10s gold=%-3d random wins %2d/30  calibrate %dms" % [date, day.name, day.enemies.size(), tk, gold, wins, ms])
	print("determinism mismatches: %d" % bad)
	quit(1 if bad > 0 else 0)
