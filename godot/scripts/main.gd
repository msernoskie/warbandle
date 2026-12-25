extends Control
## Root of the game: header, the Play tab, and the two admin tabs.

var tabs: TabContainer
var play: Play
var editor: ScenarioEditor
var admin: UnitAdmin
var challenges: Challenges
var leaderboard: Leaderboard
var pub_msg: Label
var day_pick: DatePicker
var live_btn: Button
var live_dlg: AcceptDialog
var live_text: TextEdit
var live_send: Button
var live_poll: Timer
var next_lbl: Label
## Sits over the right end of the tab bar: the countdown and, for the developer, the publish buttons.
var corner: HBoxContainer
var sound_box: PanelContainer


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
	var title := UI.label("Warbandle", 24, UI.GOLD)
	if TsUi.on():
		# The game's name on a ribbon, and the pack's pointer for the mouse.
		title.add_theme_stylebox_override("normal", TsUi.ribbon(0, 0.75))
		title.add_theme_color_override("font_color", Color("fbf7ea"))
		title.add_theme_color_override("font_outline_color", Color("1d2b3a"))
		title.add_theme_constant_override("outline_size", 5)
		title.add_theme_font_size_override("font_size", 20)
		if TsUi.tex("cursor.png") != null:
			Input.set_custom_mouse_cursor(TsUi.tex("cursor.png"), Input.CURSOR_ARROW, Vector2(19, 15))
		if TsUi.tex("cursor_hand.png") != null:
			Input.set_custom_mouse_cursor(TsUi.tex("cursor_hand.png"), Input.CURSOR_POINTING_HAND, Vector2(24, 14))
	head.add_child(title)
	# The day being played. Any day that has started can be picked and played again.
	day_pick = DatePicker.new()
	day_pick.picked.connect(func(d: String):
		play.show_day(d)
		tabs.current_tab = 0)
	head.add_child(day_pick)
	day_pick.date_btn.custom_minimum_size.x = 150
	# The header is as tall as the briefing; everything else keeps its own height in the middle.
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for c in day_pick.get_children():
		if c is Control:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# The header's right half belongs to the battle's briefing (moved in below). The countdown and
	# the developer's publish buttons sit over the empty right end of the tab bar.
	corner = HBoxContainer.new()
	corner.add_theme_constant_override("separation", 10)
	corner.z_index = 5
	add_child(corner)
	if Store.is_admin() and not OS.has_feature("web"):
		pub_msg = UI.label("", 12, UI.MUTED)
		corner.add_child(pub_msg)
		var pub_btn := UI.button("Publish for players", func():
			var err := Store.publish()
			pub_msg.text = err if err != "" else "Published. Rebuild the browser version to send it out.")
		UI.compact(pub_btn)
		corner.add_child(pub_btn)
	next_lbl = UI.label("", 13, UI.MUTED)
	next_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	corner.add_child(next_lbl)

	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(tabs)
	play = Play.new()
	play.name = "Play"
	tabs.item_rect_changed.connect(_place_corner)
	# The hint starts where the tabs end, which is only known once the tab bar has laid them out.
	tabs.get_tab_bar().resized.connect(_place_corner)
	tabs.add_child(play)
	# The briefing (name, attempts, best clear, Start) moves from the Play tab into the header.
	play.brief.reparent(head)
	_add_sound(head)
	# The briefing lines itself up with the battlefield, so it follows the battlefield's space
	# the moment that moves (the help book opening or closing), not a second later.
	play.field.item_rect_changed.connect(_place_corner)
	# The hint (what the last click did) moves into the empty middle of the tab bar, just above
	# the battlefield. There it is outside the layout, so no message can resize anything.
	play.act_lbl.reparent(self)
	play.act_lbl.z_index = 5
	tabs.tab_changed.connect(func(i: int):
		play.brief.visible = i == 0
		play.act_lbl.visible = i == 0)
	challenges = Challenges.new()
	challenges.name = "Challenges"
	tabs.add_child(challenges)
	challenges.play.connect(func(ch: Dictionary):
		play.start_challenge(ch)
		tabs.current_tab = 0)
	leaderboard = Leaderboard.new()
	leaderboard.name = "Leaderboard"
	tabs.add_child(leaderboard)
	leaderboard.play.connect(func(d: String):
		play.show_day(d)
		tabs.current_tab = 0)
	# The site's day and what is in force arriving (once a day per device) can change today's
	# battle, the featured levels and the looks.
	Net.state_arrived.connect(func():
		challenges.rebuild()
		if play.phase == "setup" and play.sandbox == null and play.challenge == null and play.picked == "" and play.date != Daily.today():
			play.boot())
	Net.want_state()
	_add_live(corner)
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
	# Test hook: rename today's battle for this run only (nothing is saved), to see the new name
	# in the header, the Scenarios calendar and the Leaderboard.
	if OS.get_cmdline_user_args().has("--rename-demo"):
		Store.data.names[Daily.today()] = {"name": "The renamed battle", "blurb": "A briefing typed by hand."}
		play.boot()
		if editor != null:
			editor.open(Daily.today())
	# Test hook: fill the Leaderboard tab with made-up players, to see a full board.
	if OS.get_cmdline_user_args().has("--lb-demo"):
		Store.data.profile["name"] = "Mark"
		leaderboard.demo = [{"name": "Rowan", "a": 1, "t": 9.45}, {"name": "Mark", "a": 1, "t": 13.7}, {"name": "CAC", "a": 2, "t": 11.85},
			{"name": "Juniper", "a": 3, "t": 8.2}, {"name": "Otto", "a": 3, "t": 14.05}, {"name": "LongNameSixteen1", "a": 7, "t": 21.6}]
		leaderboard._fill()
	# Test hook: show the help book closed, without changing the saved choice.
	if OS.get_cmdline_user_args().has("--book-closed"):
		var was := bool(Store.data.profile.get("book_open", false))
		play.book.set_collapsed(true)
		Store.data.profile["book_open"] = was
	# Test hook: show the win overlay as it looks when a name can be posted.
	if OS.get_cmdline_user_args().has("--win-overlay"):
		play.res_title.text = "Victory"
		play.res_title.add_theme_color_override("font_color", UI.WIN)
		play.res_text.text = "Cleared in 8.95s on attempt 1."
		play.name_note.text = "Enter a name to put this clear on the leaderboard."
		play.name_row.show()
		play.name_change.hide()
		play.res_again.text = "Go for a faster clear"
		play.result.show()
	# Test hook: half a second in, empty the army, so the gold badge can be seen counting back up.
	if OS.get_cmdline_user_args().has("--gold-count"):
		get_tree().create_timer(0.5).timeout.connect(func():
			play.st.army.clear()
			play.refresh())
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
			leaderboard.picker._open_cal.call_deferred()
	if OS.get_cmdline_user_args().has("--challenges"):
		tabs.current_tab = challenges.get_index()
	if OS.get_cmdline_user_args().has("--min-size"):
		_probe_min_size.call_deferred()
	if OS.get_cmdline_user_args().has("--click-shift"):
		_probe_click_shift.call_deferred()
	if OS.get_cmdline_user_args().has("--ghost"):
		_probe_ghost.call_deferred()
	if OS.get_cmdline_user_args().has("--no-gold"):
		_probe_no_gold.call_deferred()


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
	_place_corner.call_deferred()
	tabs.tab_changed.connect(func(i: int):
		if i != 0:
			play.end_test())



func _tick() -> void:
	var today := Daily.today()
	# A new day starting moves the player on to it, unless they are in a battle, a test, a featured
	# level or an earlier day they chose.
	if today != play.date and play.phase != "battle" and play.sandbox == null and play.challenge == null and play.picked == "":
		play.boot()
	# Once the site's day has ended, ask it what is in force now.
	Net.want_state()
	if day_pick.date != play.date or day_pick.next_btn.disabled != (play.date >= today):
		day_pick.set_date(play.date)
	var s := Daily.secs_left()
	next_lbl.text = "Next battle in %02d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	_place_corner()


## Publish to live: only on a local admin copy that has the helper beside it (./run_admin.sh).
## The helper checks every level, shows what would go out, and only then loads the site's database.
## Changes start with tomorrow's battle. Nothing in the hosted game can publish.
func _add_live(head: Control) -> void:
	if not OS.has_feature("web") or not Store.is_admin() or (Store.hosted() and not Store._force_server):
		return
	live_btn = UI.button("Publish to live", _live_check)
	live_btn.visible = false
	UI.compact(live_btn)
	head.add_child(live_btn)
	head.move_child(live_btn, 0)
	live_dlg = AcceptDialog.new()
	live_dlg.title = "Publish to live"
	live_dlg.ok_button_text = "Close"
	live_text = TextEdit.new()
	live_text.editable = false
	live_text.custom_minimum_size = Vector2(760, 420)
	live_dlg.add_child(live_text)
	live_send = live_dlg.add_button("Send to live", true)
	live_send.pressed.connect(_live_send)
	add_child(live_dlg)
	live_poll = Timer.new()
	live_poll.wait_time = 1.5
	live_poll.timeout.connect(_live_poll)
	add_child(live_poll)
	Net.local(HTTPClient.METHOD_GET, "/ping", "", func(code: int, _d: Dictionary):
		live_btn.visible = code == 200)


func _live_check() -> void:
	var body := {}
	for k in Store.SHARED:
		body[k] = Store.data[k]
	live_send.disabled = true
	live_text.text = "Checking the levels. Each one is proven beatable, so this takes a minute or two..."
	live_dlg.popup_centered()
	Net.local(HTTPClient.METHOD_POST, "/check", JSON.stringify(body), func(code: int, d: Dictionary):
		if code != 200:
			live_text.text = "The helper did not accept that: %s" % str(d.get("error", code))
			return
		live_poll.start())


func _live_send() -> void:
	live_send.disabled = true
	live_text.text += "\n\nSending to the live database..."
	Net.local(HTTPClient.METHOD_POST, "/send", "{}", func(code: int, d: Dictionary):
		if code != 200:
			live_text.text += "\nThe helper did not accept that: %s" % str(d.get("error", code))
			return
		live_poll.start())


func _live_poll() -> void:
	Net.local(HTTPClient.METHOD_GET, "/job", "", func(code: int, d: Dictionary):
		if code != 200:
			live_poll.stop()
			live_text.text += "\nLost contact with the helper."
			return
		live_text.text = str(d.get("text", ""))
		live_text.scroll_vertical = live_text.get_line_count()
		if not bool(d.get("running", false)):
			live_poll.stop()
			live_send.disabled = not bool(d.get("can_send", false)))


## Keep the corner strip on the right end of the tab bar, and the hint between the tabs and it.
func _place_corner() -> void:
	if corner == null or tabs == null:
		return
	# The briefing's last slip (Best clear) ends level with the right edge of the battlefield's
	# grass, which is the frame's inner edge, about 31 pixels inside the battlefield's space.
	if play != null and play.brief_pad != null and play.field != null and play.brief.get_parent() != null:
		var head := play.brief.get_parent() as Control
		var grass_right := play.field.global_position.x + play.field.size.x - (31.0 if TsUi.on() else 0.0)
		var want := maxf(0.0, head.global_position.x + head.size.x - grass_right - 10.0)
		# The sound panel stands after the briefing, at the header's right end.
		if sound_box != null:
			want = maxf(0.0, want - sound_box.size.x - float(head.get_theme_constant("separation")))
		# Never by more than the header has to spare on the narrowest screen the game lays out
		# for (1280 wide): with the help book open the header is nearly full, and a wider spacer
		# would make the layout's minimum wider than that screen. Then the slips sit as far left
		# as they can, a little short of the grass edge.
		var others := head.get_combined_minimum_size().x - play.brief_pad.custom_minimum_size.x
		want = minf(want, maxf(0.0, 1280.0 - 20.0 - others))
		if absf(play.brief_pad.custom_minimum_size.x - want) > 0.5:
			play.brief_pad.custom_minimum_size.x = want
	corner.reset_size()
	var bar_y := tabs.global_position.y - global_position.y
	corner.position = Vector2(size.x - corner.size.x - 14.0, bar_y + (32.0 - corner.size.y) / 2.0)
	if play == null or play.act_lbl.get_parent() != self:
		return
	var bar := tabs.get_tab_bar()
	var x0 := tabs.global_position.x - global_position.x + 16.0
	if bar.tab_count > 0:
		x0 = bar.global_position.x - global_position.x + bar.get_tab_rect(bar.tab_count - 1).end.x + 16.0
	play.act_lbl.position = Vector2(x0, bar_y)
	play.act_lbl.size = Vector2(maxf(0.0, corner.position.x - 16.0 - x0), 32.0)


## Test hook (--min-size): go through every state a click can reach, with the help book open and
## closed, and check that the layout's minimum size stays inside the smallest screen the game is
## shown at (1280 x 800, see the stretch settings) and that neither it nor the battlefield's space
## changes from state to state. If either fails, clicking makes the battlefield jump.
func _probe_min_size() -> void:
	var long_msg := "Not enough gold for the bomb squad. Right click a unit to sell it. And then a good many more words, so that this message would need several lines if it were allowed to wrap."
	var states := {
		"idle": func(): play._on_shop("tank"),
		"enemy side hint": func(): play._on_cell(Sim.ZONE + 1, 0),
		"unit placed": func(): play._on_cell(0, 0),
		"unit selected": func(): play._on_cell(0, 0),
		"item picked": func(): play._on_item(Sim.ITEMS.keys()[0]),
		"item on empty": func(): play._on_cell(1, 1),
		"nothing selected": func(): play.deselect(),
		"long message": func():
			play.say(long_msg)
			play.refresh(),
	}
	for t in Sim.PLAYER_TYPES:
		states["shop " + t] = func(): play._on_shop(t)
		states["2-star " + t] = func():
			play._on_shop(t)
			play._info_star(2)
	for e in Sim.defs:
		if not Sim.PLAYER_TYPES.has(e):
			states["foe " + e] = func():
				play.info = {"t": e, "star": 1, "foe": true}
				play.refresh()
	var was := bool(Store.data.profile.get("book_open", false))
	var layout: Control = get_child(0)
	var field: Control = play.board.get_parent().get_parent()
	var bad := 0
	for closed in [false, true]:
		play.book.set_collapsed(closed)
		var first_min := Vector2.ZERO
		var first_field := Vector2.ZERO
		for k in states:
			play.say("")
			states[k].call()
			for i in 3:
				await get_tree().process_frame
			var mn := layout.get_combined_minimum_size()
			if first_min == Vector2.ZERO:
				first_min = mn
				first_field = field.size
			var ok := mn == first_min and field.size == first_field and mn.x <= 1280.0 and mn.y <= 800.0
			if not ok:
				bad += 1
			print("MIN %s book_%s %-16s min=%s view=%s field=%s info=%s" % ["ok  " if ok else "FAIL", "closed" if closed else "open", k, mn, get_viewport_rect().size, field.size, play.info_panel.size])
	Store.data.profile["book_open"] = was
	print("MIN RESULT: %s" % ("layout is steady" if bad == 0 else "%d states change or overflow the layout" % bad))
	get_tree().quit(1 if bad > 0 else 0)


## Where every control under a node sits on screen, keyed by its place in the tree. The stat
## slips themselves are left out.
func _snap(n: Node, path: String, out: Dictionary) -> void:
	# Start swells on its own after ten seconds unpressed; that is not a click moving it.
	# Merge and Sell pulse the same way while they are asking for a click.
	if play != null and (n == play.start_btn or n == play.sell_btn or n == play.merge_btn):
		return
	# The name is one line, or two when the unit carries an item, centred in a row of fixed
	# height: its own box changes with its text and nothing around it does.
	if play != null and n == play.info_name:
		return
	if n is Control:
		if not (n as Control).is_visible_in_tree():
			return
		out[path] = [(n as Control).get_global_rect(), n.get_class(), str(n.get("text")).left(18) if n.get("text") != null else ""]
	# The stat slips are rebuilt for whatever is shown; the row they sit in must not move.
	if play != null and n == play.info_stats:
		return
	for i in n.get_child_count():
		_snap(n.get_child(i), "%s/%d" % [path, i], out)


## Test hook (--click-shift): click from unit to unit and item to item with real mouse clicks, and
## report every control on the Play screen that moved or changed size from one click to the next.
## With --shots=<dir> a picture of the screen is saved after each click.
func _probe_click_shift() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
	var click := func(b: Control):
		var at := b.get_global_rect().get_center()
		var mv := InputEventMouseMotion.new()
		mv.position = at
		mv.global_position = at
		get_viewport().push_input(mv, true)
		for down in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = down
			ev.position = at
			ev.global_position = at
			get_viewport().push_input(ev, true)
	var steps: Array = []
	steps.append(["place tank", func():
		play._on_shop("tank")
		play._on_cell(0, 0)])
	for t in Sim.PLAYER_TYPES:
		steps.append(["shop " + t, func(): click.call(play.shop_btns[t])])
	for k in Sim.ITEMS:
		steps.append(["item " + k, func(): click.call(play.item_btns[k])])
	for pair in [["shop", "tank"], ["item", "mana"], ["shop", "fighter"], ["item", "ice"], ["item", "ice"], ["shop", "mage"]]:
		steps.append(["%s %s" % pair, func(): click.call((play.shop_btns if pair[0] == "shop" else play.item_btns)[pair[1]])])
	# Nothing selected at all (as after a sale or a click on empty screen), then a pick again.
	steps.append(["nothing selected", func(): play.deselect()])
	steps.append(["shop archer", func(): click.call(play.shop_btns["archer"])])
	steps.append(["click elsewhere", func(): click.call(play.act_lbl)])
	steps.append(["item fire", func(): click.call(play.item_btns["fire"])])
	var bad := 0
	for closed in [false, true]:
		play.book.set_collapsed(closed)
		var prev := {}
		for st in steps:
			st[1].call()
			for i in 4:
				await get_tree().process_frame
			var now := {}
			_snap(self, "", now)
			var moved: Array = []
			for k in now:
				if prev.has(k) and prev[k][0] != now[k][0]:
					moved.append("    %s %s '%s' %s -> %s" % [k, now[k][1], now[k][2], prev[k][0], now[k][0]])
			if not prev.is_empty():
				for k in now:
					if not prev.has(k):
						moved.append("    %s %s '%s' appeared" % [k, now[k][1], now[k][2]])
				for k in prev:
					if not now.has(k):
						moved.append("    %s %s '%s' went away" % [k, prev[k][1], prev[k][2]])
			print("SHIFT %s book_%s %-18s moved=%d" % ["ok  " if moved.is_empty() else "FAIL", "closed" if closed else "open", st[0], moved.size()])
			if shots != "":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%s.png" % [shots, "closed" if closed else "open", steps.find(st), str(st[0]).replace(" ", "_")])
			for m in moved.slice(0, 12):
				print(m)
			bad += 1 if not moved.is_empty() else 0
			prev = now
	print("SHIFT RESULT: %s" % ("nothing moves" if bad == 0 else "%d clicks move something" % bad))
	get_tree().quit(1 if bad > 0 else 0)


## Test hook (--ghost --shots=<dir>): move the pointer over the board with a unit picked in the
## shop, then with an item picked, and save a picture of each.
func _probe_ghost() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
	for i in 10:
		await get_tree().process_frame
	var steps := [["unit", func(): play._on_shop("fighter")], ["item", func(): play._on_item("fire")]]
	for st in steps:
		st[1].call()
		var at: Vector2 = play.board.get_global_rect().position + play.board.size * Vector2(0.22, 0.6)
		for d in [Vector2(-6, 0), Vector2.ZERO]:
			var mv := InputEventMouseMotion.new()
			mv.position = at + d
			mv.global_position = at + d
			get_viewport().push_input(mv, true)
			await get_tree().process_frame
		for i in 4:
			await get_tree().process_frame
		print("GHOST %s visible=%s at=%s" % [st[0], play.board._ghost.visible, play.board._ghost.position])
		if shots != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/ghost_%s.png" % [shots, st[0]])
	get_tree().quit(0)


## Test hook (--no-gold --shots=<dir>): buy tanks until the gold runs out, click once more, and
## save a picture at the height of the red flash and another after it has faded.
func _probe_no_gold() -> void:
	var shots := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.get_slice("=", 1)
	for i in 10:
		await get_tree().process_frame
	# The army on the board is the player's own for the day: it is put back at the end.
	var army_was: Array = play.st.army.duplicate(true)
	play._on_shop("tank")
	var at: Vector2 = play.board.get_global_rect().position + play.board.size * Vector2(0.22, 0.6)
	for d in [Vector2(-6, 0), Vector2.ZERO]:
		var mv := InputEventMouseMotion.new()
		mv.position = at + d
		mv.global_position = at + d
		get_viewport().push_input(mv, true)
		await get_tree().process_frame
	var cells: Array = Daily.free_cells(play.st.army, Daily.blocked_cells(play.day.get("terrain", [])))
	var n := 0
	while play.spent() + int(Sim.defs["tank"].cost) <= play.gold and n < cells.size():
		play._on_cell(int(cells[n]) / Sim.ROWS, int(cells[n]) % Sim.ROWS)
		n += 1
	var before: int = play.st.army.size()
	# The real pointer is somewhere else and takes the board's hover away, so put ours back.
	for d in [Vector2(-6, 0), Vector2.ZERO]:
		var mv := InputEventMouseMotion.new()
		mv.position = at + d
		mv.global_position = at + d
		get_viewport().push_input(mv, true)
	play._on_cell(int(cells[n]) / Sim.ROWS, int(cells[n]) % Sim.ROWS)
	print("NOGOLD army %d -> %d, msg='%s', nudge=%s" % [before, play.st.army.size(), play._msg, play._sell_nudge_at])
	await get_tree().create_timer(UI.RED_IN + 0.02).timeout
	var amt := func(n: CanvasItem) -> float:
		return float((n.material as ShaderMaterial).get_shader_parameter("amount")) if n.material is ShaderMaterial else 0.0
	print("NOGOLD peak red: ghost=%.2f (visible=%s) card=%.2f gold=%.2f coin=%.2f" % [amt.call(play.board._ghost), play.board._ghost.visible, amt.call(play.shop_btns["tank"]), amt.call(play.board._g_left), amt.call(play.board._g_coins[0])])
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/nogold_peak.png" % shots)
	await get_tree().create_timer(UI.RED_OUT + 0.3).timeout
	print("NOGOLD after red: ghost=%.2f card=%.2f gold=%.2f coin=%.2f sell_scale=%s glow=%.2f" % [amt.call(play.board._ghost), amt.call(play.shop_btns["tank"]), amt.call(play.board._g_left), amt.call(play.board._g_coins[0]), play.sell_btn.scale, play._sell_glow.modulate.a])
	if shots != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/nogold_after.png" % shots)
	# Selling one puts the glow out.
	play._on_right(int(cells[0]) / Sim.ROWS, int(cells[0]) % Sim.ROWS)
	await get_tree().process_frame
	print("NOGOLD sold: nudge=%s glow=%.2f" % [play._sell_nudge_at, play._sell_glow.modulate.a])
	play.st.army = army_was
	play.persist()
	get_tree().quit(0)


## The sound panel at the header's right end: a note to click for mute, and a slider under it
## for the volume. With the art pack it is a slip of paper like the ones beside it.
func _add_sound(head: Control) -> void:
	sound_box = PanelContainer.new()
	sound_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var paper := TsUi.on() and TsUi.tex("paper.png") != null
	if paper:
		var sb := TsUi.slip()
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		sb.content_margin_top = 4.0
		sb.content_margin_bottom = 7.0
		sound_box.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	sound_box.add_child(v)
	var note := TsUi.tex("music.png") if TsUi.on() else null
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = Vector2(64, 30)
	for st in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = note
	btn.add_child(icon)
	# Muted: the note fades and a red cross is laid over it.
	var cross := TextureRect.new()
	cross.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cross.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cross.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	cross.set_anchors_preset(Control.PRESET_FULL_RECT)
	cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cross.texture = TsUi.tex("cross.png") if TsUi.on() else null
	btn.add_child(cross)
	var ink := Color("3b2a1a") if paper else UI.FG
	if note == null:
		btn.add_theme_color_override("font_color", ink)
		btn.add_theme_color_override("font_hover_color", ink)
		btn.add_theme_font_size_override("font_size", 12)
	v.add_child(btn)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = Sfx.level()
	slider.custom_minimum_size = Vector2(64, 14)
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.tooltip_text = "Volume"
	var track := StyleBoxFlat.new()
	track.bg_color = Color("7d6848") if paper else Color("3a3550")
	track.set_corner_radius_all(3)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("1c6ea6") if paper else UI.GOLD
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	# The knob: a small round dot, drawn here so it is the same with and without the art pack.
	var dot := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
	for y in 14:
		for x in 14:
			var d := Vector2(x - 6.5, y - 6.5).length()
			if d <= 6.5:
				dot.set_pixel(x, y, Color("3b2a1a") if d > 4.5 else Color("f4e9c9"))
	var knob := ImageTexture.create_from_image(dot)
	for k in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(k, knob)
	v.add_child(slider)
	var show := func():
		var off: bool = Sfx.level() <= 0.0
		# Muted, the slider stands at nothing; unmuted, it goes back to where it was.
		slider.set_value_no_signal(Sfx.level())
		icon.modulate.a = 0.35 if off else 1.0
		cross.visible = off
		btn.text = ("Muted" if off else "Sound") if note == null else ""
		btn.tooltip_text = "Toggle mute"
	btn.pressed.connect(func():
		Sfx.set_muted(not Sfx.muted)
		show.call())
	slider.value_changed.connect(func(val: float):
		Sfx.set_volume(val)
		show.call())
	show.call()
	head.add_child(sound_box)
	sound_box.resized.connect(_place_corner)
