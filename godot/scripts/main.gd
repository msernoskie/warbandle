extends Control
## Root of the game: header, the Play tab, and the two admin tabs.

var tabs: TabContainer
var play: Play
var editor: ScenarioEditor
var admin: UnitAdmin
var challenges: Challenges
var leaderboard: Leaderboard
var pub_msg: Label
var day_lbl: Label
var next_lbl: Label


func _ready() -> void:
	theme = UI.theme()
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	head.add_child(UI.label("Warbandle", 24, UI.GOLD))
	day_lbl = UI.label("", 15)
	head.add_child(day_lbl)
	if Store.is_admin() and not OS.has_feature("web"):
		head.add_child(UI.button("Publish for players", func():
			var err := Store.publish()
			pub_msg.text = err if err != "" else "Published. Rebuild the browser version to send it out."))
		pub_msg = UI.label("", 12, UI.MUTED)
		head.add_child(pub_msg)
	next_lbl = UI.label("", 13, UI.MUTED)
	next_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	next_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(next_lbl)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	play = Play.new()
	play.name = "Play"
	tabs.add_child(play)
	challenges = Challenges.new()
	challenges.name = "Challenges"
	tabs.add_child(challenges)
	challenges.play.connect(func(ch: Dictionary):
		play.start_challenge(ch)
		tabs.current_tab = 0)
	leaderboard = Leaderboard.new()
	leaderboard.name = "Leaderboard"
	tabs.add_child(leaderboard)
	if Store.is_admin():
		_add_admin()
	elif Store.wants_admin_check():
		# Hosted game with ?admin: the tabs appear only if the server says this visitor is the admin.
		Net.admin_checked.connect(func(ok: bool):
			if ok and admin == null:
				Store.admin_ok = true
				Store.apply()
				_add_admin()
				play.boot()
				challenges.rebuild())
		Net.check_admin()

	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_tick)
	add_child(t)
	_tick()
	if OS.get_cmdline_user_args().has("--demo"):
		play.demo()
	if OS.get_cmdline_user_args().has("--terrain"):
		play.demo_terrain()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--play-debug="):
			# Test hook: load a board exported with the Debug button, with its stat changes, and start it.
			var dbg = JSON.parse_string(FileAccess.open(arg.substr(13), FileAccess.READ).get_as_text())
			if dbg is Dictionary:
				Sim.apply_overrides(dbg.get("units", {}))
				Sim.apply_effects(dbg.get("effects", {}))
				dbg.day["blurb"] = str(dbg.day.get("blurb", ""))
				play.start_test(dbg.day)
				play.st.army = dbg.army
				play.refresh()
				play._on_start()
		if arg.begins_with("--stat="):
			# Test hook: show the fighter in the info panel and open the help book at one stat.
			play.info = {"t": "fighter", "star": 1, "foe": false}
			play.refresh()
			play.book.open_stat(arg.substr(7))
		if arg.begins_with("--book="):
			play.book.page = arg.substr(7)
			play.book._render()
			play.book.set_collapsed(false)
	if OS.get_cmdline_user_args().has("--print-debug"):
		print("DEBUG " + play.debug_json())
	if OS.get_cmdline_user_args().has("--longhint"):
		play.say("This is a deliberately long status message to check that the hint box keeps its height when the text would need three or four lines to show in full, which used to push the battlefield around.")
		play.info = {"t": "slinger", "star": 1, "foe": true}
		play.refresh()
	if OS.get_cmdline_user_args().has("--merge"):
		play.demo_merge()
	if OS.get_cmdline_user_args().has("--units") and admin != null:
		tabs.current_tab = admin.get_index()
	if OS.get_cmdline_user_args().has("--units2") and admin != null:
		tabs.current_tab = admin.get_index()
		admin._set_star(2)
	if OS.get_cmdline_user_args().has("--scenarios") and editor != null:
		tabs.current_tab = editor.get_index()
	# Test hook: load the random board into the editor with no gold set and press Test battle.
	if OS.get_cmdline_user_args().has("--test-battle") and editor != null:
		tabs.current_tab = editor.get_index()
		editor._random()
		editor.gold_in.value = 0
		editor._test()
	# Test hooks: add or remove an example curated challenge so the tab can be captured with content.
	if OS.get_cmdline_user_args().has("--seed-challenge"):
		var ex := Daily.gen_day("2026-12-05")
		ex["name"] = "Example challenge"
		ex["gold"] = 16
		Store.add_curated(ex)
		challenges.rebuild()
	if OS.get_cmdline_user_args().has("--unseed-challenge"):
		for ch in Store.get_curated():
			if ch.name == "Example challenge":
				Store.del_curated(str(ch.id))
	# Test hooks: open the Leaderboard tab, on a given day, with the calendar showing.
	for a in OS.get_cmdline_user_args():
		if a == "--leaderboard" or a.begins_with("--leaderboard="):
			tabs.current_tab = leaderboard.get_index()
			if a.contains("="):
				leaderboard.show_date(a.get_slice("=", 1))
		if a == "--calendar":
			leaderboard._open_cal.call_deferred()
	if OS.get_cmdline_user_args().has("--challenges"):
		tabs.current_tab = challenges.get_index()


func _add_admin() -> void:
	editor = ScenarioEditor.new()
	editor.name = "Scenarios"
	tabs.add_child(editor)
	admin = UnitAdmin.new()
	admin.name = "Units"
	tabs.add_child(admin)
	editor.changed.connect(func(d: String):
		if d == play.date:
			play.boot())
	editor.test.connect(func(scn: Dictionary):
		play.start_test(scn)
		tabs.current_tab = 0)
	admin.saved.connect(play.boot)
	admin.saved.connect(editor.refresh_icons)
	play.test_ended.connect(func(): tabs.current_tab = editor.get_index())
	editor.curated.connect(challenges.rebuild)
	tabs.tab_changed.connect(func(i: int):
		if i != 0:
			play.end_test())



func _tick() -> void:
	var today := Daily.today()
	if today != play.date and play.phase != "battle" and play.sandbox == null:
		play.boot()
	day_lbl.text = "Day %d · %s" % [Daily.day_no(play.date), Daily.nice(play.date)]
	var n := Time.get_time_dict_from_system()
	var s: int = 86400 - (n.hour * 3600 + n.minute * 60 + n.second)
	next_lbl.text = "Next battle in %02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
