class_name Play
extends HBoxContainer
## The daily challenge: buy and place units, start the battle, watch it play out.

signal test_ended

var date := ""
var day: Dictionary = {}
var key := ""
var gold := -1
var st: Dictionary = {"attempts": 0, "won": false, "win_attempts": 0, "best": 0.0, "army": []}
var phase := "setup"
var sel := "tank"
var pick := -1
var sim: Sim = null
var speed := 1.0
var acc := 0.0
var sandbox = null
## A curated challenge being played instead of today's battle, and where its progress is saved.
var challenge = null
## An earlier day the player chose to play. Empty means today's battle.
var picked := ""
var slot := ""
var test_lbl: Label
var test_btn: Button
var calib: Daily.Calib = null
## True while the site is still being asked for this date's battle. Nothing of a battle is shown
## until it answers: enemies on the field mean the gold is known and the game can be played.
var _await_day := false
var _pulse_tw: Tween = null
## The unit shown in the stats panel: {t, star, foe}. Empty hides the panel.
var info := {}
## The potion picked in the item shop, waiting to be given to a unit. Empty when none.
var sel_item := ""
var item_btns := {}
var info_panel: PanelContainer
var info_icon: TextureRect
var info_name: Label
var info_tab1: Button
var info_tab2: Button
var info_stats: HBoxContainer
var info_ab_icon: TextureRect
var info_ab_lbl: RichTextLabel

var board: Board
var eyebrow: Label
var name_lbl: Label
var blurb_lbl: Label
var att_lbl: Label
var best_lbl: Label
var start_btn: Button
var clear_btn: Button
var speed_btn: Button
var _msg := ""
var act_lbl: Label
var merge_btn: Button
var split_btn: Button
var sell_btn: Button
var shop_btns := {}
var result: CenterContainer
var res_title: Label
var res_text: Label
var res_again: Button
var name_row: HBoxContainer
var name_in: LineEdit
var name_note: Label
var name_change: Button
## How the last battle ended, kept for the debug export.
var last := {}
var dbg: AcceptDialog
var dbg_text: TextEdit
var test_bar: HBoxContainer
var brief: HBoxContainer
var brief_pad: Control
## The battlefield's whole space (meadow and frame), for lining other things up with it.
var field: Control
var _glow: Panel
var _glow_tw: Tween
var _swell_tw: Tween
var _sell_glow: Panel
var _sell_glow_tw: Tween
var _sell_swell_tw: Tween
## What was spent when a buy last failed for want of gold, or -1. Sell glows until less is spent.
var _sell_nudge_at := -1
var book: Book


func _ready() -> void:
	# With the help book open the three columns need 1280 across at the least, which is the
	# narrowest the game is ever shown (see the stretch settings in project.godot).
	add_theme_constant_override("separation", 11)
	Net.board_changed.connect(func(): book.standings = _standings_text())
	Net.post_done.connect(_on_posted)
	# Today's battle arriving from the site replaces the stand-in, as long as the player is still
	# setting up and it really is a different board.
	Net.day_missing.connect(func(d: String):
		if d == date and _await_day:
			boot())
	Net.day_arrived.connect(func(d: String):
		if d == date and _await_day:
			boot()
		elif d == date and sandbox == null and challenge == null and phase == "setup" and Store.get_scenario(date) == null and Store.key_for(Store.server_day(d)) != key:
			boot())
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# Everything around the battlefield is kept compact so the battlefield itself gets the height.
	left.add_theme_constant_override("separation", 5)
	# Three columns: the barracks (units and items to buy), the battlefield with its controls, and the book.
	# The cards sit beside the battlefield, not under it, so the battlefield gets the full height.
	var barracks := VBoxContainer.new()
	barracks.custom_minimum_size = Vector2(236, 0)
	barracks.add_theme_constant_override("separation", 6)
	add_child(barracks)
	add_child(left)

	test_bar = HBoxContainer.new()
	test_lbl = UI.label("", 14, UI.GOLD, true)
	test_bar.add_child(test_lbl)
	test_btn = UI.button("", _leave_mode)
	test_bar.add_child(test_btn)
	test_bar.hide()
	left.add_child(test_bar)

	# The briefing: the battle's name, attempts, best clear and the Start button. It is built here
	# and the main screen moves it up into the header, so the battlefield gets that height.
	brief = HBoxContainer.new()
	brief.add_theme_constant_override("separation", 10)
	brief.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(brief)
	var bv := VBoxContainer.new()
	bv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bv.add_theme_constant_override("separation", -3)
	brief.add_child(bv)
	eyebrow = UI.heading("TODAY'S BATTLE", 0)
	name_lbl = UI.label("", 22, UI.FOE)
	if TsUi.on():
		# The day's name sits on the red ribbon from the art pack.
		name_lbl.add_theme_stylebox_override("normal", TsUi.ribbon(1, 0.7))
		name_lbl.add_theme_font_size_override("font_size", 18)
		name_lbl.add_theme_color_override("font_color", Color("fff3e0"))
		name_lbl.add_theme_color_override("font_outline_color", Color("3a1420"))
		name_lbl.add_theme_constant_override("outline_size", 5)
		# In the header the name stands in the middle of its space, its heading centred above it.
		name_lbl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		eyebrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	blurb_lbl = UI.label("", 14, UI.MUTED, true)
	if TsUi.on():
		# The tag rides a few pixels higher than the stack would put it, without making the stack
		# any taller: the holder gives back at the bottom what it takes at the top.
		var lift := MarginContainer.new()
		lift.add_theme_constant_override("margin_top", -5)
		lift.add_theme_constant_override("margin_bottom", 5)
		lift.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lift.z_index = 3
		lift.add_child(eyebrow)
		bv.add_child(lift)
	else:
		bv.add_child(eyebrow)
	bv.add_child(name_lbl)
	bv.add_child(blurb_lbl)
	# The briefing lives in the book (Today's Enemy) to leave the board more room.
	blurb_lbl.hide()
	start_btn = UI.button("Start", _on_start)
	start_btn.custom_minimum_size = Vector2(250, 52)
	if TsUi.on():
		# The Start sword hangs right under the battle's name, the name's ribbon lying over the
		# top of the blade. The tag and the ribbon are drawn smaller here so the stack is no
		# taller than the header was.
		eyebrow.add_theme_stylebox_override("normal", TsUi.tag(0, 0.34))
		eyebrow.add_theme_font_size_override("font_size", 9)
		name_lbl.add_theme_stylebox_override("normal", TsUi.ribbon(1, 0.56))
		name_lbl.add_theme_font_size_override("font_size", 15)
		bv.add_theme_constant_override("separation", -11)
		eyebrow.z_index = 3
		name_lbl.z_index = 2
		start_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		UI.sword(start_btn, 26, 0.56, 16.0, true)
	else:
		UI.sword(start_btn, 24)
	att_lbl = _stat(brief, "ATTEMPTS", UI.FG)
	best_lbl = _stat(brief, "BEST CLEAR", UI.FG)
	# An empty spacer at the end: the main screen sizes it so the Best clear slip ends level with
	# the right edge of the battlefield's grass.
	brief_pad = Control.new()
	brief.add_child(brief_pad)
	# A soft gold glow behind the blade, breathing slowly while Start can be pressed.
	_glow = Panel.new()
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.show_behind_parent = true
	_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	# A little larger than the blade, so the gold shows as a halo all round it.
	_glow.offset_left = 58
	_glow.offset_right = -22
	_glow.offset_top = -3
	_glow.offset_bottom = 3
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color(1.0, 0.8, 0.3, 0.45)
	gsb.set_corner_radius_all(16)
	gsb.shadow_color = Color(1.0, 0.76, 0.2, 0.8)
	gsb.shadow_size = 24
	_glow.add_theme_stylebox_override("panel", gsb)
	_glow.modulate.a = 0.0
	start_btn.add_child(_glow)
	bv.add_child(start_btn)

	var arc := AspectRatioContainer.new()
	arc.ratio = Board.ASPECT
	arc.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	# The battlefield's whole space: scenery behind, the battlefield itself, the wooden frame on top.
	field = Control.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(field)
	var scenery: Scenery = null
	if TsUi.on() and Scenery.available():
		scenery = Scenery.new()
		scenery.set_anchors_preset(Control.PRESET_FULL_RECT)
		# Held a few pixels inside the space, so no grass or leaf shows past the frame's outer
		# edge (the frame's rim sits a little inside its own corners).
		scenery.offset_left = 5
		scenery.offset_top = 6
		scenery.offset_right = -5
		scenery.offset_bottom = -4
		field.add_child(scenery)
	arc.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.add_child(arc)
	board = Board.new()
	board.cell_clicked.connect(_on_cell)
	board.cell_right_clicked.connect(_on_right)
	board.cell_dragged.connect(_on_drag)
	arc.add_child(board)
	if scenery != null:
		# The meadow shows through around the grid, and follows the battlefield when it resizes.
		scenery.board = board
		board.see_through = true
		board.resized.connect(scenery.queue_redraw)
		board.item_rect_changed.connect(scenery.queue_redraw)
		field.resized.connect(scenery.queue_redraw)
	if TsUi.on():
		# The wooden table from the art pack frames the battlefield and its meadow. It only draws
		# its border.
		var frame := Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fsb := TsUi.wood_frame()
		if scenery != null:
			# Around the meadow the frame stays inside its own space, so it cannot reach up over
			# the tab bar or out over the columns beside it.
			fsb.expand_margin_left = 4.0
			fsb.expand_margin_right = 4.0
			fsb.expand_margin_top = 0.0
			fsb.expand_margin_bottom = 8.0
		frame.add_theme_stylebox_override("panel", fsb)
		frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		if scenery != null:
			board.host_gold.call_deferred(field)
			# Over the meadow but under the battlefield, so the health bars and names of units in
			# the top and bottom rows are drawn over the frame, not hidden by it.
			field.add_child(frame)
			field.move_child(frame, scenery.get_index() + 1)
		else:
			arc.add_child(frame)
	result = CenterContainer.new()
	# Units and effects on the board use raised draw layers; the result panel has to sit above all of them.
	result.z_index = 300
	result.hide()
	arc.add_child(result)
	var rp := UI.panel("")
	result.add_child(rp[0])
	if TsUi.on():
		# The win and post-your-score overlay is the art pack's dark sheet with gold corners, with
		# room around the words so the corner ornaments stay clear of them.
		var sheet := TsUi.panel()
		for side in ["left", "right"]:
			sheet.set("content_margin_" + side, 30.0)
		sheet.content_margin_top = 24.0
		sheet.content_margin_bottom = 26.0
		rp[0].add_theme_stylebox_override("panel", sheet)
		rp[0].custom_minimum_size = Vector2(420, 0)
		rp[1].add_theme_constant_override("separation", 12)
	res_title = UI.label("", 30, UI.WIN)
	res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_text = UI.label("", 15)
	res_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_again = UI.button("", _again)
	if TsUi.on():
		UI.sword(res_again, 16)
		res_again.custom_minimum_size.x = 240
		res_again.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rp[1].add_child(res_title)
	rp[1].add_child(res_text)
	name_note = UI.label("", 13, UI.MUTED)
	name_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rp[1].add_child(name_note)
	name_row = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	rp[1].add_child(name_row)
	name_in = LineEdit.new()
	if TsUi.on():
		# The name box: a dark inset with a gold line, to sit on the sheet.
		for st in ["normal", "focus"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color("2b303c")
			box.border_color = Color("f4c64b") if st == "focus" else Color("b9973f")
			box.set_border_width_all(2)
			box.set_corner_radius_all(4)
			box.content_margin_left = 10
			box.content_margin_right = 10
			box.content_margin_top = 7
			box.content_margin_bottom = 7
			name_in.add_theme_stylebox_override(st, box)
		name_in.add_theme_color_override("font_color", Color("fbf7ea"))
		name_in.add_theme_color_override("font_placeholder_color", Color(0.75, 0.74, 0.8, 0.7))
	name_in.placeholder_text = "Your name, letters and numbers"
	name_in.max_length = 16
	name_in.custom_minimum_size = Vector2(240, 0)
	name_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_in.text_changed.connect(_name_typed)
	name_in.text_submitted.connect(func(_t: String): _post_name())
	name_row.add_child(name_in)
	name_row.add_child(UI.button("Post to leaderboard", _post_name))
	name_change = UI.button("Change name", func():
		name_row.show()
		name_change.hide()
		name_note.text = "Enter the name to show on the leaderboard.")
	name_change.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rp[1].add_child(name_change)
	rp[1].add_child(res_again)

	var row := HBoxContainer.new()
	left.add_child(row)
	clear_btn = UI.button("Clear army", _on_clear)
	speed_btn = UI.button("Speed 1x", _on_speed)
	for n in [clear_btn, speed_btn]:
		row.add_child(n)
	var db := UI.button("Debug", _on_debug)
	db.tooltip_text = "Copy this exact board (enemies, terrain, your army, stats) as text, to report a problem."
	row.add_child(db)
	dbg = AcceptDialog.new()
	dbg.title = "Debug export"
	var dv := VBoxContainer.new()
	dv.add_child(UI.label("Copied to the clipboard. If pasting gives nothing, select the text below and copy it.", 13, UI.MUTED))
	dbg_text = TextEdit.new()
	dbg_text.editable = false
	dbg_text.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	dbg_text.custom_minimum_size = Vector2(620, 300)
	dbg_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(dbg_text)
	dbg.add_child(dv)
	add_child(dbg)
	var acts := row
	# The hint is one line that never wraps: longer text is trimmed with an ellipsis (the full text
	# is in the tooltip). A wrapping label is as tall as its text, and under the barracks that made
	# the whole screen taller than the window whenever a message showed, so every click that set or
	# cleared one resized the battlefield and pushed the panel under it off the bottom. The main
	# screen moves it up into the empty middle of the tab bar, where it costs no height at all.
	act_lbl = UI.label("", 13, UI.MUTED)
	act_lbl.custom_minimum_size = Vector2(0, 22)
	act_lbl.clip_text = true
	act_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	act_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	act_lbl.mouse_filter = Control.MOUSE_FILTER_PASS
	merge_btn = UI.button("MERGE TO 2-STAR", _act.bind("merge"))
	merge_btn.custom_minimum_size = Vector2(180, 42)
	UI.style(merge_btn, UI.GOLD, Color("221a05"), 17)
	split_btn = UI.button("SPLIT INTO 3", _act.bind("split"))
	UI.style(split_btn, Color("57c8f2"), Color("06222e"), 15)
	sell_btn = UI.button("SELL", _act.bind("sell"))
	UI.style(sell_btn, Color("d9455f"), Color("2b060d"), 15)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	acts.add_child(gap)
	for n in [merge_btn, split_btn, sell_btn]:
		acts.add_child(n)
	# The gold halo for Sell, the same as Start's, lit when a buy fails for want of gold.
	_sell_glow = Panel.new()
	_sell_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sell_glow.show_behind_parent = true
	_sell_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sgsb := StyleBoxFlat.new()
	sgsb.bg_color = Color(1.0, 0.8, 0.3, 0.45)
	sgsb.set_corner_radius_all(10)
	sgsb.shadow_color = Color(1.0, 0.76, 0.2, 0.8)
	sgsb.shadow_size = 14
	_sell_glow.add_theme_stylebox_override("panel", sgsb)
	_sell_glow.modulate.a = 0.0
	sell_btn.add_child(_sell_glow)

	var ip := UI.panel("")
	info_panel = ip[0]
	ip[1].add_theme_constant_override("separation", 2)
	for side in ["top", "bottom"]:
		ip[0].get_child(0).add_theme_constant_override("margin_" + side, 5)
	left.add_child(info_panel)
	var ih := HBoxContainer.new()
	ih.add_theme_constant_override("separation", 10)
	# Tall enough for a name plus the item it carries, so selecting a unit with an item changes nothing.
	ih.custom_minimum_size = Vector2(0, 44)
	ip[1].add_child(ih)
	info_icon = UI.icon("tank", 40)
	ih.add_child(info_icon)
	info_name = UI.label("", 16, UI.GOLD)
	info_name.custom_minimum_size = Vector2(130, 0)
	ih.add_child(info_name)
	info_ab_icon = TextureRect.new()
	info_ab_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	info_ab_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	info_ab_icon.custom_minimum_size = Vector2(36, 36)
	info_ab_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ih.add_child(info_ab_icon)
	# Rich text, so the numbers can be white and "AD" can be a link into the help book.
	info_ab_lbl = RichTextLabel.new()
	info_ab_lbl.bbcode_enabled = true
	info_ab_lbl.clip_contents = true
	info_ab_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_ab_lbl.add_theme_font_size_override("normal_font_size", 12)
	# Always exactly three lines tall, which holds the longest description even with the help book
	# open. The box must not follow its text (fit_content): a taller description made the panel
	# taller and the battlefield above it smaller, so the battlefield jumped from unit to unit.
	# In a very narrow window a fourth line scrolls inside the box.
	info_ab_lbl.fit_content = false
	info_ab_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info_ab_lbl.scroll_active = true
	info_ab_lbl.custom_minimum_size = Vector2(0, ceilf(info_ab_lbl.get_theme_font("normal_font").get_height(12) * 3.0))
	info_ab_lbl.add_theme_color_override("default_color", UI.ABILITY)
	info_ab_lbl.meta_underlined = true
	info_ab_lbl.meta_clicked.connect(func(meta): book.open_stat(str(meta)))
	# The description sits in its own box: a dark inset with a gold line.
	var ab_box := PanelContainer.new()
	ab_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ab_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ab_sb := StyleBoxFlat.new()
	ab_sb.bg_color = Color("2b303c") if TsUi.on() else Color(0.08, 0.07, 0.11, 0.6)
	ab_sb.border_color = Color("b9973f") if TsUi.on() else Color("5f5880")
	ab_sb.set_border_width_all(2)
	ab_sb.set_corner_radius_all(5)
	ab_sb.content_margin_left = 10
	ab_sb.content_margin_right = 10
	ab_sb.content_margin_top = 4
	ab_sb.content_margin_bottom = 4
	ab_box.add_theme_stylebox_override("panel", ab_sb)
	ab_box.add_child(info_ab_lbl)
	ih.add_child(ab_box)
	info_tab1 = UI.button("1-STAR", _info_star.bind(1))
	info_tab2 = UI.button("2-STAR", _info_star.bind(2))
	for tb in [info_tab1, info_tab2]:
		tb.toggle_mode = true
		tb.custom_minimum_size = Vector2(80, 0)
		tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ih.add_child(tb)
	info_stats = HBoxContainer.new()
	info_stats.add_theme_constant_override("separation", 2 if TsUi.on() else 14)
	ip[1].add_child(info_stats)

	# Units and items each sit in their own tray, under their own heading, so the two read apart.
	var unit_tray := UI.tray()
	barracks.add_child(unit_tray[0])
	unit_tray[1].add_child(UI.heading("UNITS", 0))
	var shop := VBoxContainer.new()
	shop.add_theme_constant_override("separation", 4 if TsUi.on() else 6)
	# Each shop scrolls on its own, with its bar always on show down the right, so it is plain
	# there can be more below. The two trays share the column's height by how much each holds.
	unit_tray[1].add_child(UI.scroller(shop))
	unit_tray[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	unit_tray[0].size_flags_stretch_ratio = 0.9
	for t in Sim.PLAYER_TYPES:
		var b := Button.new()
		b.toggle_mode = true
		b.icon = Sprites.tex(t)
		b.expand_icon = true
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.custom_minimum_size = Vector2(0, 62 if TsUi.on() else 56)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_on_shop.bind(t))
		UI.card(b)
		shop.add_child(b)
		shop_btns[t] = b

	var item_tray := UI.tray()
	barracks.add_child(item_tray[0])
	item_tray[1].add_child(UI.heading("ITEMS", 2))
	var items := VBoxContainer.new()
	items.add_theme_constant_override("separation", 4 if TsUi.on() else 6)
	item_tray[1].add_child(UI.scroller(items))
	item_tray[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in Sim.ITEMS:
		var ib := Button.new()
		ib.toggle_mode = true
		ib.icon = Sprites.item_tex(k)
		ib.expand_icon = true
		ib.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ib.custom_minimum_size = Vector2(0, 72 if TsUi.on() else 62)
		ib.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ib.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ib.clip_text = true
		ib.add_theme_font_size_override("font_size", 13)
		ib.pressed.connect(_on_item.bind(k))
		UI.card(ib)
		items.add_child(ib)
		item_btns[k] = ib
	# The hint starts at the foot of the barracks; the main screen moves it into the tab bar.
	barracks.add_child(act_lbl)

	book = Book.new()
	add_child(book)

	boot()


## Start breathes gold while it is ready to be pressed, and goes quiet otherwise.
func _set_glow(on: bool) -> void:
	if _glow == null or on == (_glow_tw != null):
		return
	if _glow_tw != null:
		_glow_tw.kill()
		_glow_tw = null
	if _swell_tw != null:
		_swell_tw.kill()
		_swell_tw = null
	start_btn.scale = Vector2.ONE
	if not on:
		_glow.modulate.a = 0.0
		return
	# A gold shadow that never quite goes out while Start is ready.
	_glow.modulate.a = 0.4
	_glow_tw = create_tween().set_loops()
	_glow_tw.tween_property(_glow, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_tw.tween_property(_glow, "modulate:a", 0.4, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# Left unpressed for ten seconds, the sword itself starts to swell and settle, slowly, as a
	# nudge. The wait is a tween of its own, so the loop after it has no pause in it.
	_swell_tw = create_tween()
	_swell_tw.tween_interval(10.0)
	_swell_tw.tween_callback(func():
		start_btn.pivot_offset = start_btn.size / 2.0
		_swell_tw = create_tween().set_loops()
		_swell_tw.tween_property(start_btn, "scale", Vector2(1.07, 1.07), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_swell_tw.tween_property(start_btn, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT))


## A buy failed for want of gold. No words: the ghost under the pointer, the gold that is left
## and the picked card all flash red together, and Sell lights up as the way out.
func _no_gold() -> void:
	Sfx.play("error")
	board.flash_no_gold()
	var card: Button = item_btns.get(sel_item) if sel_item != "" else shop_btns.get(sel)
	if card != null:
		UI.flash_red(card)
	_sell_nudge_at = spent()
	_nudge_sell(true)


## Sell glows gold and swells and settles, as Start does when it has waited to be pressed.
func _nudge_sell(on: bool) -> void:
	if not on:
		_sell_nudge_at = -1
	if _sell_glow == null or on == (_sell_glow_tw != null):
		return
	if _sell_glow_tw != null:
		_sell_glow_tw.kill()
		_sell_glow_tw = null
	if _sell_swell_tw != null:
		_sell_swell_tw.kill()
		_sell_swell_tw = null
	sell_btn.scale = Vector2.ONE
	if not on:
		_sell_glow.modulate.a = 0.0
		return
	_sell_glow.modulate.a = 0.4
	_sell_glow_tw = create_tween().set_loops()
	_sell_glow_tw.tween_property(_sell_glow, "modulate:a", 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sell_glow_tw.tween_property(_sell_glow, "modulate:a", 0.4, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	sell_btn.pivot_offset = sell_btn.size / 2.0
	_sell_swell_tw = create_tween().set_loops()
	_sell_swell_tw.tween_property(sell_btn, "scale", Vector2(1.07, 1.07), 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sell_swell_tw.tween_property(sell_btn, "scale", Vector2.ONE, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _stat(parent: Node, title: String, col: Color) -> Label:
	var v := VBoxContainer.new()
	if TsUi.on() and TsUi.tex("paper.png") != null:
		# With the art pack each figure sits on a slip of pale paper, in dark ink.
		var slip := PanelContainer.new()
		slip.add_theme_stylebox_override("panel", TsUi.slip())
		slip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slip.custom_minimum_size = Vector2(78, 0)
		v.add_theme_constant_override("separation", -2)
		var cap := UI.label(title, 10, Color("7d6848"))
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(cap)
		var num := UI.label("", 20, Color("3b2a1a"))
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(num)
		slip.add_child(v)
		parent.add_child(slip)
		return num
	v.add_child(UI.label(title, 11, UI.MUTED))
	var l := UI.label("", 22, col)
	v.add_child(l)
	parent.add_child(v)
	return l


func say(t: String) -> void:
	_msg = t


func boot() -> void:
	var today := Daily.today()
	# Any day that has started can be played again. Days ahead cannot.
	if picked >= today or picked < Daily.LAUNCH:
		picked = ""
	date = picked if picked != "" else today
	slot = date
	if sandbox != null:
		day = sandbox
	elif challenge != null:
		day = challenge
		slot = "c:" + str(challenge.id)
	else:
		# A day the developer scheduled wins, then one generated ahead and proven beatable,
		# and only then one made up on the spot.
		# The site's database comes before the days shipped in the game's own files.
		Net.want_day(date)
		day = Store.day_for(date)
	# Each board is played under the unit stats it was made for.
	Store.apply_day(day)
	key = Daily.key_of(day)
	if sandbox == null:
		Net.fetch_board(slot, key)
	var raw: Dictionary = {} if sandbox != null else Store.get_day(slot, key)
	st = {"attempts": int(raw.get("attempts", 0)), "won": bool(raw.get("won", false)), "win_attempts": int(raw.get("win_attempts", 0)), "best": float(raw.get("best", 0.0)), "army": []}
	for p in raw.get("army", []):
		if Sim.PLAYER_TYPES.has(p.get("t")):
			st.army.append({"t": str(p.t), "c": int(p.c), "r": int(p.r), "s": int(p.get("s", 1)), "i": str(p.get("i", "")) if Sim.ITEMS.has(p.get("i", "")) else ""})
	phase = "setup"
	sim = null
	pick = -1
	info = {}
	sel_item = ""
	result.hide()
	Sfx.music("setup")
	test_bar.visible = sandbox != null or challenge != null or picked != ""
	if sandbox != null:
		eyebrow.text = "TEST SCENARIO"
		test_lbl.text = "Test battle. Nothing here is recorded."
		test_btn.text = "Back to the editor"
	elif challenge != null:
		eyebrow.text = "CURATED CHALLENGE"
		test_lbl.text = "Curated challenge. Attempts and best time are kept for this board."
		test_btn.text = "Back to today's battle"
	elif picked != "":
		eyebrow.text = ("DAY %d · %s" % [Daily.day_no(date), Daily.nice(date)]).to_upper()
		test_lbl.text = "An earlier day. Attempts and best time are kept for this board."
		test_btn.text = "Back to today's battle"
	else:
		eyebrow.text = "TODAY'S BATTLE"
	name_lbl.text = str(day.name)
	blurb_lbl.text = str(day.blurb)
	say("")

	book.set_day(day)

	for t in Sim.PLAYER_TYPES:
		var d: Dictionary = Sim.defs[t]
		var b: Button = shop_btns[t]
		UI.fill_card(b, UI.icon(t, 40), str(d.name), UI.NAME, int(d.cost), str(d.ability), UI.ABILITY)

	for k in item_btns:
		UI.fill_card(item_btns[k], UI.tex_icon(Sprites.item_tex(k), 34), str(Sim.ITEMS[k].name), UI.FG, Sim.item_cost(k), Sim.item_about(k), UI.MUTED)
	gold = -1
	calib = null
	_await_day = false
	if int(day.get("gold", 0)) > 0:
		gold = int(day.gold)
	elif Store.get_gold(slot, key) > 0:
		gold = Store.get_gold(slot, key)
	elif sandbox == null and challenge == null and Net.day_pending(date):
		# The site's answer is on its way and brings the day's gold with it. Wait for it rather
		# than work a stand-in out: boot runs again when the answer is in, or when it is not coming.
		_await_day = true
		name_lbl.text = ""
		blurb_lbl.text = ""
	else:
		calib = Daily.Calib.new(day.enemies, slot, day.get("terrain", []))
	refresh()


func spent() -> int:
	var s := 0
	for p in st.army:
		s += Daily.cost(p)
	return s


func persist() -> void:
	if sandbox == null:
		Store.set_day(slot, key, st)


func refresh() -> void:
	_render_info()
	if gold >= 0:
		while spent() > gold and not st.army.is_empty():
			st.army.pop_back()
			pick = -1
	# The badge shows what is left and the total, each with a coin. Until the gold is known it is
	# hidden and a coin turns on the field instead.
	board.gold_left = maxi(0, gold - spent()) if gold >= 0 else 0
	board.gold_total = gold
	board.gold_text = ""
	board.waiting = gold < 0 and phase == "setup"
	att_lbl.text = str(st.attempts)
	best_lbl.text = ("%.2fs" % st.best) if st.won else "none"
	start_btn.disabled = gold < 0 or (phase == "setup" and st.army.is_empty())
	_set_glow(phase == "setup" and not start_btn.disabled)
	if phase == "battle":
		start_btn.text = "Skip to end"
	elif phase == "done":
		start_btn.text = "Play again" if sim != null and sim.result == "win" else "Retry"
	else:
		start_btn.text = "Start"
	clear_btn.disabled = phase != "setup" or st.army.is_empty()
	for t in shop_btns:
		shop_btns[t].button_pressed = t == sel and sel_item == ""
	for k in item_btns:
		item_btns[k].button_pressed = k == sel_item
	var a = st.army[pick] if phase == "setup" and pick >= 0 else null
	if a == null:
		# No words here telling the player what to do next: how to play lives in the help book,
		# and what can be done is shown by the thing itself (a glow, a ghost, a flash).
		act_lbl.text = ""
		act_lbl.add_theme_color_override("font_color", UI.MUTED)
		_pulse(false)
		merge_btn.disabled = true
		split_btn.disabled = true
		sell_btn.disabled = true
	else:
		act_lbl.text = ""
		var same := 0
		for p in st.army:
			if p.t == a.t and int(p.s) != 2:
				same += 1
		merge_btn.disabled = int(a.s) == 2 or same < 3
		act_lbl.add_theme_color_override("font_color", UI.MUTED)
		_pulse(not merge_btn.disabled)
		split_btn.disabled = int(a.s) != 2 or Daily.free_cells(st.army, Daily.blocked_cells(day.get("terrain", []))).size() < 2
		sell_btn.disabled = false
	# What the next click on the board would place rides under the pointer, half see-through:
	# the picked item, or the shop unit when no unit is being moved. It stays when the gold has
	# run short: a click then flashes it red.
	var ghost_unit := ""
	if phase == "setup" and gold >= 0 and sel_item == "" and pick < 0 and sel != "":
		ghost_unit = sel
	# Sell stops asking for a click once something has been sold or the battle is on.
	if _sell_nudge_at >= 0 and (phase != "setup" or spent() < _sell_nudge_at):
		_nudge_sell(false)
	board.set_ghost(ghost_unit, sel_item if phase == "setup" and gold >= 0 else "")
	if _msg != "":
		act_lbl.text = _msg
		act_lbl.add_theme_color_override("font_color", UI.FG)
	act_lbl.tooltip_text = act_lbl.text
	if st.won:
		book.standings = _standings_text()
	else:
		book.standings = _standings_text()
	if phase == "setup":
		board.hints = []
		for p in st.army:
			if int(p.s) != 2 and _ones(str(p.t)) >= 3:
				board.hints.append(Vector2i(int(p.c), int(p.r)))
		# The enemy is not shown until the gold is known: a field with enemies on it is one that
		# can be played.
		board.show_setup(st.army, day.enemies if gold >= 0 else [], Vector2i(int(a.c), int(a.r)) if a != null else Vector2i(-1, -1), day.get("terrain", []))


func _info_star(s: int) -> void:
	if info.is_empty():
		return
	info.star = s
	_render_info()


func _num(v: float) -> String:
	return str(int(round(v))) if is_equal_approx(v, round(v)) else ("%.2f" % v).rstrip("0")


## The panel under the board: every stat and the ability of the selected unit, at 1 star or 2 stars.
## It is always there (showing the shop pick when nothing is selected) so the board never jumps.
func _render_info() -> void:
	# An item picked in the shop is what the panel is about, until a unit or an enemy is clicked.
	var item := sel_item if info.is_empty() and Sim.ITEMS.has(sel_item) else ""
	# Nothing picked anywhere: the panel keeps its size and says so.
	var blank := info.is_empty() and item == "" and sel == ""
	if info.is_empty() and item == "" and not blank:
		info = {"t": sel, "star": 1, "foe": false}
	# An item or the empty panel is about no unit; any unit will do for the numbers left unused.
	var any_unit: String = sel if Sim.defs.has(sel) else str(Sim.defs.keys()[0])
	var t: String = any_unit if item != "" or blank else str(info.t)
	var d: Dictionary = Sim.defs[t]
	var star: int = 1 if item != "" or blank else int(info.star)
	var foe: bool = item == "" and not blank and bool(info.foe)
	var m := 3.0 if star == 2 else 1.0
	var carried := ""
	if blank:
		info_icon.texture = null
		info_name.text = ""
	elif item != "":
		info_icon.texture = Sprites.item_tex(item)
		info_icon.modulate = Color.WHITE
		info_name.text = str(Sim.ITEMS[item].name)
		info_name.add_theme_color_override("font_color", UI.FG)
	else:
		info_icon.texture = Sprites.tex(t)
		info_icon.modulate = Sprites.tint_of(t)
		if not foe and pick >= 0 and pick < st.army.size():
			carried = str(st.army[pick].get("i", ""))
		info_name.text = str(d.name) + ((" · " + str(d.element)) if d.has("element") else "") + ("  (enemy)" if foe else "") + (("\n+ " + str(Sim.ITEMS[carried].name)) if Sim.ITEMS.has(carried) else "")
		info_name.add_theme_color_override("font_color", UI.FOE if foe else UI.NAME)
	# The star tabs keep their place when they do not apply (an enemy, an item): hidden, they
	# would hand their width to the description and everything beside them would move.
	for tb in [info_tab1, info_tab2]:
		tb.visible = true
		tb.disabled = foe or item != "" or blank
		tb.modulate.a = 0.0 if tb.disabled else 1.0
		tb.mouse_filter = Control.MOUSE_FILTER_IGNORE if tb.disabled else Control.MOUSE_FILTER_STOP
	info_tab1.button_pressed = star == 1
	info_tab2.button_pressed = star == 2
	UI.clear(info_stats)
	# Every stat comes from the unit's own 1-star or 2-star numbers. On the 2-star tab, whatever differs
	# from the 1-star version is picked out.
	var rows: Array = []
	# On the paper slips the longer names are shortened so ten slips fit on one line.
	var short := {"Atk speed": "Atk spd", "Magic res": "Mag res", "Mana / sec": "Mana/s"} if TsUi.on() else {}
	# A magic unit's damage stat is magic damage (MD), with its own entry in the help book.
	var dmg: Array = ["Magic dmg", "atk"] if Sim.dmg_tag(t) == "MD" else ["Attack", "atk"]
	short["Magic dmg"] = "Mag dmg"
	for pair in [["Health", "hp"], dmg, ["Atk speed", "aspd"], ["Defence", "def"], ["Magic res", "mr"], ["Mana", "mana"], ["Mana / sec", "mgen"], ["Range", "range"], ["Move", "speed"]]:
		var val2 := Sim.star_stat(t, pair[1], star)
		rows.append([pair[0], val2, not is_equal_approx(val2, Sim.star_stat(t, pair[1], 1)), "md" if pair[0] == "Magic dmg" else pair[1]])
	if not foe:
		rows.append(["Cost", float(d.cost) * m, true, "cost"])
	if item != "":
		# An item has no stats of its own, only what it costs.
		rows = [["Cost", float(Sim.item_cost(item)), true, "cost"]]
	elif blank:
		# One slip, unseen, holds the row's height.
		rows = [["Cost", 0.0, true, "cost"]]
	# With the art pack each stat sits on a slip of pale paper in dark ink.
	var paper := TsUi.on() and TsUi.tex("paper.png") != null
	for row in rows:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", -2 if paper else 0)
		# The stat's name is what explains it: hovering it asks "What is X?" and clicking opens the
		# help book at that stat. A small info mark at its top right shows that it can be asked.
		var key: String = row[3]
		var cap := HBoxContainer.new()
		cap.add_theme_constant_override("separation", 2)
		cap.alignment = BoxContainer.ALIGNMENT_CENTER if paper else BoxContainer.ALIGNMENT_BEGIN
		cap.mouse_filter = Control.MOUSE_FILTER_STOP
		cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cap.tooltip_text = "What is %s?" % ("magic damage" if row[0] == "Magic dmg" else str(row[0]).to_lower())
		cap.gui_input.connect(func(e: InputEvent):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				book.open_stat(key))
		var cl := UI.label(str(short.get(row[0], row[0])).to_upper(), 9 if paper else 10, Color("7d6848") if paper else UI.MUTED)
		cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_child(cl)
		if TsUi.tex("info.png") != null:
			var mark := UI.tex_icon(TsUi.tex("info.png"), 10)
			mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.add_child(mark)
		v.add_child(cap)
		var val: float = row[1]
		var txt := "Melee" if row[0] == "Range" and val <= 0.0 else _num(val)
		# Cost is always gold; the stats a 2-star triples are picked out in blue.
		var col := UI.GOLD if row[0] == "Cost" else (UI.ALLY if star == 2 and row[2] else UI.FG)
		if paper:
			col = Color("a06a08") if row[0] == "Cost" else (Color("1c6ea6") if star == 2 and row[2] else Color("3b2a1a"))
		var num := UI.label(txt, 16, col)
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if paper else HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(num)
		if paper:
			var slip := PanelContainer.new()
			var sb := TsUi.slip(0.4)
			sb.content_margin_left = 3.0
			sb.content_margin_right = 3.0
			sb.content_margin_top = 2.0
			sb.content_margin_bottom = 2.0
			slip.add_theme_stylebox_override("panel", sb)
			slip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slip.add_child(v)
			info_stats.add_child(slip)
		else:
			info_stats.add_child(v)
	if item != "" or blank:
		# The one slip stays a slip's width, at the left, where a unit's first stat is.
		for i in 9:
			var pad := Control.new()
			pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			info_stats.add_child(pad)
		info_ab_icon.texture = null
	if blank:
		for c in info_stats.get_children():
			(c as Control).modulate.a = 0.0
			_no_mouse(c)
		info_ab_lbl.tooltip_text = ""
		info_ab_lbl.text = ""
		return
	if item != "":
		var about := Sim.item_about(item)
		info_ab_lbl.tooltip_text = "%s: %s" % [Sim.ITEMS[item].name, about]
		info_ab_lbl.text = "[color=#%s]%s:[/color] %s" % [ABILITY_NAME.to_html(false), Sim.ITEMS[item].name, _ability_rich(about)]
		return
	info_ab_icon.texture = Sprites.ability_tex(t)
	var desc := Sim.ability_desc(t, m)
	info_ab_lbl.tooltip_text = "%s: %s" % [d.ability, desc]
	info_ab_lbl.text = "[color=#%s]%s:[/color] %s" % [ABILITY_NAME.to_html(false), d.ability, _ability_rich(desc)]


## The colour of an ability's name where its description is written out, so the name stands apart.
const ABILITY_NAME := Color("ffb86b")
## Words in an ability's description that name a stat, and the help book entry each opens
## (Book.STAT_ENTRY). Longer phrases come first so "max health" is not read as just "health".
const STAT_WORDS := [
	["attack speed", "aspd"], ["magic resist", "mr"], ["magic damage", "md"], ["physical damage", "atk"],
	["max health", "hp"], ["health", "hp"], ["defence", "def"], ["attack", "atk"], ["mana", "mana"],
	["AD", "atk"], ["MD", "md"],
]


## An ability's description as rich text: numbers in white like the stats below it, and every
## mention of a stat underlined and clickable, opening the help book at that stat.
func _ability_rich(desc: String) -> String:
	var white := UI.FG.to_html(false)
	var words: Array = []
	for w in STAT_WORDS:
		words.append(str(w[0]))
	var rx := RegEx.new()
	# One pass over the text, so a link is never put inside another tag: either a number or a
	# stat word. AD and MD match as written; the other words match in any case.
	rx.compile("(\\d+(?:\\.\\d+)?%?)|\\b(AD|MD)\\b|(?i)\\b(" + "|".join(words.slice(0, words.size() - 2)) + ")\\b")
	var out := ""
	var at := 0
	for m in rx.search_all(desc):
		out += desc.substr(at, m.get_start() - at)
		var hit := m.get_string()
		if m.get_string(1) != "":
			out += "[color=#%s]%s[/color]" % [white, hit]
		else:
			var key := ""
			for w in STAT_WORDS:
				if str(w[0]).to_lower() == hit.to_lower():
					key = str(w[1])
					break
			out += "[url=%s]%s[/url]" % [key, hit]
		at = m.get_end()
	return out + desc.substr(at)


func _ones(t: String) -> int:
	var n := 0
	for p in st.army:
		if p.t == t and int(p.s) != 2:
			n += 1
	return n


## The merge button breathes while a merge is on offer.
func _pulse(on: bool) -> void:
	if on == (_pulse_tw != null):
		return
	if _pulse_tw != null:
		_pulse_tw.kill()
		_pulse_tw = null
	merge_btn.scale = Vector2.ONE
	if on:
		merge_btn.pivot_offset = merge_btn.size / 2.0
		_pulse_tw = create_tween().set_loops()
		_pulse_tw.tween_property(merge_btn, "scale", Vector2(1.08, 1.08), 0.45).set_trans(Tween.TRANS_SINE)
		_pulse_tw.tween_property(merge_btn, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_SINE)


func _terrain_at(c: int, r: int) -> String:
	for t in day.get("terrain", []):
		if int(t.c) == c and int(t.r) == r:
			return str(t.k)
	return ""


func _unit_at(c: int, r: int) -> int:
	for i in st.army.size():
		if int(st.army[i].c) == c and int(st.army[i].r) == r:
			return i
	return -1


func _on_cell(c: int, r: int) -> void:
	if phase != "setup" or gold < 0:
		return
	var tk := _terrain_at(c, r)
	if tk != "" and (c >= Sim.ZONE or Sim.TERRAIN[tk].move):
		say("%s: %s" % [Sim.TERRAIN[tk].name, Sim.TERRAIN[tk].about])
		refresh()
		return
	if c >= Sim.ZONE:
		pick = -1
		info = {}
		for e in day.enemies:
			if int(floor(e.x)) == c and int(floor(e.y)) == r:
				info = {"t": str(e.t), "star": 1, "foe": true}
		say("")
		refresh()
		return
	var i := _unit_at(c, r)
	say("")
	if sel_item != "":
		if i >= 0:
			var u: Dictionary = st.army[i]
			var cur := str(u.get("i", ""))
			if cur == sel_item:
				u["i"] = ""
				Sfx.play("pick")
			else:
				var delta := Sim.item_cost(sel_item) - Sim.item_cost(cur)
				if spent() + delta > gold:
					_no_gold()
				else:
					u["i"] = sel_item
					sel_item = ""
					Sfx.play("give")
		persist()
		refresh()
		return
	if i >= 0:
		pick = -1 if pick == i else i
		Sfx.play("pick")
	elif pick >= 0:
		st.army[pick].c = c
		st.army[pick].r = r
		pick = -1
		Sfx.play("place")
	elif sel == "":
		# Nothing is picked in the shop, so an empty square has nothing to take.
		pass
	elif spent() + int(Sim.defs[sel].cost) > gold:
		_no_gold()
	else:
		st.army.append({"t": sel, "c": c, "r": r, "s": 1})
		Sfx.play("place")
	info = {"t": str(st.army[pick].t), "star": int(st.army[pick].s), "foe": false} if pick >= 0 else {}
	persist()
	refresh()


## A unit was dragged from one square and dropped on another: move it, or swap with whoever is there.
func _on_drag(c0: int, r0: int, c1: int, r1: int) -> void:
	if phase != "setup":
		return
	var i := _unit_at(c0, r0)
	if i < 0:
		refresh()
		return
	var tk := _terrain_at(c1, r1)
	if c1 < Sim.ZONE and not (tk != "" and Sim.TERRAIN[tk].move):
		var j := _unit_at(c1, r1)
		if j >= 0:
			st.army[j].c = c0
			st.army[j].r = r0
		st.army[i].c = c1
		st.army[i].r = r1
		say("")
	pick = -1
	info = {}
	persist()
	refresh()


func _on_right(c: int, r: int) -> void:
	if phase != "setup":
		return
	var i := _unit_at(c, r)
	if i < 0:
		return
	st.army.remove_at(i)
	Sfx.play("sell")
	# After a sale nothing is selected, in the shop or on the board.
	sel = ""
	sel_item = ""
	pick = -1
	info = {}
	say("")
	persist()
	refresh()


func _act(what: String) -> void:
	if phase != "setup" or pick < 0:
		return
	say("")
	match what:
		"merge":
			if Daily.merge_at(st.army, pick):
				Sfx.play("merge")
		"split":
			if Daily.split_at(st.army, pick, Daily.blocked_cells(day.get("terrain", []))):
				Sfx.play("split")
		"sell":
			st.army.remove_at(pick)
			Sfx.play("sell")
			# After a sale nothing is selected, in the shop or on the board.
			sel = ""
			sel_item = ""
	pick = -1
	info = {}
	persist()
	refresh()


## Let go of whatever is selected: the shop's unit or item, and the unit picked on the board.
func deselect() -> void:
	if sel == "" and sel_item == "" and pick < 0 and info.is_empty():
		return
	sel = ""
	sel_item = ""
	pick = -1
	info = {}
	say("")
	refresh()


## A click anywhere that is not the board, the info panel or something to press (a card, a
## button, a slider, a text box) lets go of the selection.
func _input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if not is_visible_in_tree() or board == null:
		return
	var h: Node = get_viewport().gui_get_hovered_control()
	while h != null:
		if h == board or h == info_panel or h is BaseButton or h is Range or h is LineEdit or h is TextEdit:
			return
		h = h.get_parent()
	deselect()


static func _no_mouse(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_no_mouse(c)


func _on_shop(t: String) -> void:
	Sfx.play("pick")
	sel = t
	sel_item = ""
	pick = -1
	info = {"t": t, "star": 1, "foe": false}
	refresh()


func _on_item(k: String) -> void:
	Sfx.play("pick")
	sel_item = "" if sel_item == k else k
	pick = -1
	info = {}
	say("")
	refresh()


## Everything needed to replay this exact board somewhere else: tools/replay.gd reads this text.
func debug_json() -> String:
	return JSON.stringify({
		"game": "warbandle", "v": Sim.VERSION, "date": date, "slot": slot,
		"mode": "test" if sandbox != null else ("challenge" if challenge != null else "daily"),
		"gold": gold, "attempts": st.attempts, "last": last,
		"day": {"name": day.name, "enemies": day.enemies, "terrain": day.get("terrain", []), "gold": int(day.get("gold", 0))},
		"army": st.army, "units": Store.shared("units"), "effects": Store.shared("effects"),
	})


func _on_debug() -> void:
	var text := debug_json()
	DisplayServer.clipboard_set(text)
	dbg_text.text = text
	dbg.popup_centered()


func _on_clear() -> void:
	st.army = []
	pick = -1
	info = {}
	persist()
	refresh()


func _on_speed() -> void:
	speed = 2.0 if speed == 1.0 else (4.0 if speed == 2.0 else 1.0)
	speed_btn.text = "Speed %dx" % int(speed)


func _on_start() -> void:
	if phase == "done":
		_again()
		return
	if phase == "battle":
		sim.run()
		board.consume(false)
		board.sync(true)
		_finish()
		return
	if phase != "setup" or st.army.is_empty() or gold < 0:
		return
	st.attempts += 1
	pick = -1
	info = {}
	persist()
	say("")
	sim = Sim.make(st.army, day.enemies, true, day.get("terrain", []))
	phase = "battle"
	Sfx.play("start")
	Sfx.music("battle")
	acc = 0.0
	board.show_battle(sim)
	refresh()


func _process(delta: float) -> void:
	if calib != null:
		# Nothing can be done on the field until the gold is known, so the working out gets most
		# of each frame.
		calib.advance(40)
		if calib.done:
			gold = calib.gold
			if sandbox == null:
				Store.set_gold(slot, key, gold)
			calib = null
			refresh()
	if phase != "battle":
		return
	acc += minf(delta, 0.1) * speed
	while acc >= Sim.DT and sim.result == "":
		sim.step()
		acc -= Sim.DT
	board.consume(true)
	board.sync()
	if sim.result != "":
		_finish()


func _finish() -> void:
	phase = "done"
	Sfx.play("win" if sim.result == "win" else "lose")
	Sfx.music("setup")
	last = {"result": sim.result, "time": sim.time(), "enemies_left": sim.foes_left}
	var t := sim.time()
	if sim.result == "win":
		var first: bool = not st.won
		var faster: bool = first or t < st.best
		if first:
			st.won = true
			st.win_attempts = st.attempts
		if faster:
			st.best = t
		res_title.text = "Victory"
		res_title.add_theme_color_override("font_color", UI.WIN)
		if first:
			res_text.text = "Cleared in %.2fs on attempt %d." % [t, st.attempts]
		elif faster:
			res_text.text = "Cleared in %.2fs. A new best." % t
		else:
			res_text.text = "Cleared in %.2fs. Your best is still %.2fs." % [t, st.best]
		res_again.text = "Go for a faster clear"
		# No accounts: a name typed here is all the leaderboard needs. It is remembered for next time.
		name_row.visible = sandbox == null
		name_note.visible = sandbox == null
		if sandbox == null:
			name_in.text = Store.player_name()
			if name_in.text != "":
				# A returning player is posted straight away: no box, just the confirmation.
				Store.post_score(slot, key, name_in.text, st.win_attempts, st.best, st.army)
				name_row.hide()
				name_change.show()
				name_note.text = "Submitted as %s" % name_in.text
			else:
				name_change.hide()
				name_note.text = "Enter a name to put this clear on the leaderboard."
		else:
			name_change.hide()
	else:
		res_title.text = "Out of time" if sim.result == "timeout" else "Defeated"
		res_title.add_theme_color_override("font_color", UI.FOE)
		res_text.text = "%d %s still standing%s." % [sim.foes_left, "enemy was" if sim.foes_left == 1 else "enemies were", " after 45 seconds" if sim.result == "timeout" else ""]
		res_again.text = "Retry"
		name_row.hide()
		name_note.hide()
		name_change.hide()
	persist()
	result.show()
	refresh()


## Only letters and digits get into the name box.
func _name_typed(t: String) -> void:
	var clean := Store.clean_name(t)
	if clean != t:
		name_in.text = clean
		name_in.caret_column = clean.length()


## The shared leaderboard answered a post.
func _on_posted(ok: bool, message: String) -> void:
	if ok:
		name_note.text = "Submitted as %s" % Store.player_name()
	else:
		# Let the player try again, for example with another name.
		name_note.text = message
		name_row.show()
		name_change.hide()


func _post_name() -> void:
	var n := Store.clean_name(name_in.text)
	if n == "":
		name_note.text = "Type a name first: letters and numbers only."
		return
	var old := Store.player_name()
	if old != "" and old != n:
		Store.drop_score(slot, key, old)
	Store.set_player_name(n)
	Store.post_score(slot, key, n, st.win_attempts, st.best, st.army)
	name_row.hide()
	name_change.show()
	name_note.text = "Sending..." if Net.active() else "Submitted"
	book.standings = _standings_text()


func _standings_text() -> String:
	var lines: Array = []
	var rows := Store.scores(slot, key) if sandbox == null else []
	for i in rows.size():
		var r: Dictionary = rows[i]
		lines.append("%d. %s   %d %s   %.2fs" % [i + 1, r.name, r.a, "try" if r.a == 1 else "tries", r.t])
	if lines.is_empty():
		lines.append("Nobody has posted a clear of this board yet.")
	if st.won and Store.player_name() == "":
		lines.append("You cleared it on attempt %d, best %.2fs. Enter a name after a win to post it." % [st.win_attempts, st.best])
	lines.append("")
	if not Net.active():
		lines.append("This copy of the game has no score server, so the board only holds clears made on this device.")
	elif not Net.boards.has(slot + ":" + key):
		lines.append("Loading the shared leaderboard. Until it arrives this shows clears made on this device.")
	else:
		lines.append("Shared with everyone who plays here.")
	return "\n".join(lines)


func _again() -> void:
	phase = "setup"
	sim = null
	result.hide()
	refresh()


func start_test(scn: Dictionary) -> void:
	sandbox = scn
	boot()


func start_challenge(ch: Dictionary) -> void:
	sandbox = null
	challenge = ch
	boot()


## Play the battle of a given day: today's, or any earlier one.
func show_day(d: String) -> void:
	sandbox = null
	challenge = null
	picked = d
	boot()


func _leave_mode() -> void:
	if sandbox != null:
		test_ended.emit()
	elif challenge != null or picked != "":
		challenge = null
		picked = ""
		boot()


func end_test() -> void:
	if sandbox != null:
		sandbox = null
		boot()


## Used by the --demo flag: place a small army and start, so a screenshot shows a live battle.
func demo() -> void:
	while calib != null and not calib.done:
		calib.advance(1000)
	_process(0.0)
	var order := ["tank", "archer", "mage", "fighter", "archer", "fighter"]
	var cells := [[3, 2], [1, 1], [0, 3], [3, 4], [1, 4], [2, 3]]
	for i in order.size():
		if spent() + int(Sim.defs[order[i]].cost) <= gold:
			st.army.append({"t": order[i], "c": cells[i][0], "r": cells[i][1], "s": 1})
	if st.army.size() > 2:
		st.army[0]["i"] = "health"
		st.army[2]["i"] = "fire"
		st.army[1]["i"] = "ice"
	refresh()
	_on_start()


## Used by the --merge flag: three archers placed and one selected, to show the merge prompt.
func demo_merge() -> void:
	while calib != null and not calib.done:
		calib.advance(1000)
	_process(0.0)
	st.army = [{"t": "archer", "c": 1, "r": 1, "s": 1}, {"t": "archer", "c": 1, "r": 2, "s": 1}, {"t": "archer", "c": 1, "r": 3, "s": 1}, {"t": "tank", "c": 3, "r": 5, "s": 1, "i": "health"}, {"t": "fighter", "c": 2, "r": 0, "s": 2, "i": "fire"}]
	pick = 1
	info = {"t": "archer", "star": 2, "foe": false}
	refresh()


## Used by the --terrain flag: a test scenario with all three terrain kinds, then a battle.
func demo_terrain() -> void:
	start_test({"name": "Terrain test", "blurb": "A wall, a chasm and a magic barrier between the lines.", "gold": 22,
		"enemies": [{"t": "slinger", "x": 8.5, "y": 0.5}, {"t": "slinger", "x": 8.5, "y": 2.5}, {"t": "slinger", "x": 8.5, "y": 4.5}, {"t": "goblin", "x": 6.5, "y": 1.5}, {"t": "goblin", "x": 6.5, "y": 3.5}, {"t": "brute", "x": 7.5, "y": 2.5}],
		"terrain": [{"k": "wall", "c": 4, "r": 1}, {"k": "wall", "c": 4, "r": 2}, {"k": "chasm", "c": 5, "r": 3}, {"k": "chasm", "c": 5, "r": 4}, {"k": "barrier", "c": 4, "r": 4}, {"k": "barrier", "c": 4, "r": 5}]})
	demo()
