class_name ScenarioEditor
extends HBoxContainer
## Admin page: a calendar of days, and a board to build the enemy for any of them.

signal changed(date: String)
signal test(scn: Dictionary)
signal curated

const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

var year := 2026
var month := 11
var date := ""
var cells: Array = []
## Terrain squares: {k, c, r}.
var tcells: Array = []
var ter_btns := {}
var esel := "goblin"

var cal: GridContainer
var cal_title: Label
var title: Label
var name_in: LineEdit
var blurb_in: LineEdit
var gold_in: SpinBox
## Gold being worked out for a board, what to do with the board once it is known, and the board itself.
var _calib: Daily.Calib = null
var _after: Callable
var _pending: Dictionary = {}
var board: Board
var msg: Label
var unname_btn: Button
var del_btn: Button
var foe_btns := {}


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var lp := UI.panel("")
	lp[0].custom_minimum_size = Vector2(440, 0)
	add_child(lp[0])
	var head := HBoxContainer.new()
	lp[1].add_child(head)
	head.add_child(UI.button("<", _shift.bind(-1)))
	cal_title = UI.label("", 16, UI.GOLD)
	cal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(cal_title)
	head.add_child(UI.button(">", _shift.bind(1)))
	cal = GridContainer.new()
	cal.columns = 7
	lp[1].add_child(cal)
	lp[1].add_child(UI.label("Gold text marks a day you scheduled or renamed. Every other day gets the random warband shown. Pick a day to build or change its scenario, or to rename it.", 13, UI.MUTED, true))
	lp[1].add_child(UI.button("Jump to the next open day", func(): open(next_open())))

	var rp := UI.panel("")
	rp[0].size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(rp[0])
	title = UI.label("", 16, UI.GOLD)
	rp[1].add_child(title)
	var row := HBoxContainer.new()
	rp[1].add_child(row)
	name_in = LineEdit.new()
	name_in.placeholder_text = "Name, e.g. Custom warband"
	name_in.max_length = 60
	name_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_in)
	row.add_child(UI.label("Gold (0 = auto)", 13, UI.MUTED))
	gold_in = SpinBox.new()
	gold_in.min_value = 0
	gold_in.max_value = 99
	row.add_child(gold_in)
	blurb_in = LineEdit.new()
	blurb_in.placeholder_text = "Briefing: one line the player reads before the fight"
	blurb_in.max_length = 200
	rp[1].add_child(blurb_in)
	var foes := HBoxContainer.new()
	rp[1].add_child(foes)
	for t in Sim.FOE_TYPES:
		var b := Button.new()
		b.toggle_mode = true
		b.icon = Sprites.tex(t)
		b.expand_icon = true
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.text = str(Sim.defs[t].name)
		b.custom_minimum_size = Vector2(0, 44)
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.tint_icon(b, t)
		b.button_pressed = t == esel
		b.pressed.connect(_pick_foe.bind(t))
		foes.add_child(b)
		foe_btns[t] = b
	var ters := HBoxContainer.new()
	rp[1].add_child(ters)
	ters.add_child(UI.label("Terrain", 13, UI.MUTED))
	for k in Sim.TERRAIN:
		var tb := Button.new()
		tb.toggle_mode = true
		tb.text = str(Sim.TERRAIN[k].name)
		tb.tooltip_text = str(Sim.TERRAIN[k].about)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.pressed.connect(_pick_foe.bind("t:" + k))
		ters.add_child(tb)
		ter_btns["t:" + k] = tb
	var arc := AspectRatioContainer.new()
	arc.ratio = Board.ASPECT
	arc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	arc.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	rp[1].add_child(arc)
	board = Board.new()
	board.editor = true
	board.cell_clicked.connect(_on_cell)
	board.cell_right_clicked.connect(_on_right)
	arc.add_child(board)
	var acts := HFlowContainer.new()
	rp[1].add_child(acts)
	acts.add_child(UI.button("Save to this day", _save))
	acts.add_child(UI.button("Test battle", _test))
	acts.add_child(UI.button("Save as curated challenge", _curate))
	acts.add_child(UI.button("Suggest gold", _suggest))
	acts.add_child(UI.button("Start from the random one", _random))
	acts.add_child(UI.button("Clear board", func():
		cells = []
		tcells = []
		_draw_board()))
	del_btn = UI.button("Unschedule", _unschedule)
	acts.add_child(del_btn)
	# Renaming changes only the words (name and briefing) of whatever battle the day has: one that
	# has been played, today's, or one still to come. The battle and its leaderboard are untouched.
	var ren := UI.button("Rename this day", _rename)
	ren.tooltip_text = "Give this day the name and briefing typed above, without changing its battle."
	acts.add_child(ren)
	unname_btn = UI.button("Undo rename", _unname)
	acts.add_child(unname_btn)
	msg = UI.label("", 13, UI.MUTED, true)
	rp[1].add_child(msg)
	open(next_open())


func refresh_icons() -> void:
	for t in foe_btns:
		foe_btns[t].icon = Sprites.tex(t)
		UI.tint_icon(foe_btns[t], t)
	_draw_board()


func next_open() -> String:
	var t := Daily.today()
	for i in range(1, 400):
		var d := Daily.add_days(t, i)
		if not Store.data.scenarios.has(d):
			return d
	return t


func open(d: String) -> void:
	date = d
	year = int(d.substr(0, 4))
	month = int(d.substr(5, 2))
	cells = []
	tcells = []
	var s = Store.get_scenario(d)
	# The fields start with what the day is called now, so a rename is an edit, not a retype.
	var cur_day := Store.day_for(d)
	name_in.text = str(cur_day.name)
	blurb_in.text = str(cur_day.get("blurb", ""))
	gold_in.value = int(s.gold) if s != null else 0
	if s != null:
		for e in s.enemies:
			cells.append({"t": e.t, "c": int(floor(e.x)), "r": int(floor(e.y))})
		tcells = s.terrain.duplicate(true)
	msg.text = ""
	_render()


func _shift(n: int) -> void:
	month += n
	if month < 1:
		month = 12
		year -= 1
	elif month > 12:
		month = 1
		year += 1
	_render()


func _render() -> void:
	var today := Daily.today()
	cal_title.text = "%s %d" % [MONTHS[month - 1], year]
	UI.clear(cal)
	for w in ["S", "M", "T", "W", "T", "F", "S"]:
		var l := UI.label(w, 11, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cal.add_child(l)
	var first := Daily.fmt(year, month, 1)
	var lead: int = Time.get_datetime_dict_from_datetime_string(first + "T12:00:00", true).weekday
	for i in lead:
		cal.add_child(Control.new())
	var d := first
	while int(d.substr(5, 2)) == month:
		var s = Store.get_scenario(d)
		var b := Button.new()
		b.toggle_mode = true
		b.button_pressed = d == date
		b.custom_minimum_size = Vector2(58, 74)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_contents = true
		UI.compact(b)
		UI.card(b)
		# The tile's words are laid out by hand inside the tile's face: the day number at the top
		# left, the battle's name under it, wrapped and trimmed. As button text they ran over the
		# drawn border and sat at a different height on every tile.
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 7
		box.offset_top = 6
		box.offset_right = -5
		box.offset_bottom = -8
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 0)
		b.add_child(box)
		var num := UI.label("%d%s" % [int(d.substr(8, 2)), "  today" if d == today else ""], 12, UI.GOLD if d == today else UI.FG)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		num.clip_text = true
		box.add_child(num)
		var renamed := Store.names().has(d)
		var nm := UI.label(str(Store.day_for(d).name), 9, UI.GOLD if s != null or renamed else Color("dcd8ea"), true)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.size_flags_vertical = Control.SIZE_EXPAND_FILL
		nm.max_lines_visible = 3
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.add_theme_constant_override("line_spacing", -2)
		# Whole words only: a long word is not split across two lines.
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD
		box.add_child(nm)
		b.tooltip_text = "%s: %s" % [Daily.nice(d), nm.text]
		if d < today:
			b.modulate.a = 0.5
		b.pressed.connect(open.bind(d))
		cal.add_child(b)
		d = Daily.add_days(d, 1)
	var cur = Store.get_scenario(date)
	title.text = "%s%s · %s" % [Daily.nice(date), " (today, live now)" if date == today else "", "scheduled" if cur != null else "random unless you save one"]
	del_btn.disabled = cur == null
	unname_btn.disabled = not Store.names().has(date)
	_draw_board()


func _draw_board() -> void:
	var en: Array = []
	for e in cells:
		en.append({"t": e.t, "x": e.c + 0.5, "y": e.r + 0.5})
	board.show_setup([], en, Vector2i(-1, -1), tcells)


func _pick_foe(t: String) -> void:
	esel = t
	for k in foe_btns:
		foe_btns[k].button_pressed = k == t
	for k in ter_btns:
		ter_btns[k].button_pressed = k == t


func _terrain_i(c: int, r: int) -> int:
	for i in tcells.size():
		if int(tcells[i].c) == c and int(tcells[i].r) == r:
			return i
	return -1


## Right click clears whatever is on the square.
func _on_right(c: int, r: int) -> void:
	for i in cells.size():
		if cells[i].c == c and cells[i].r == r:
			cells.remove_at(i)
			break
	var ti := _terrain_i(c, r)
	if ti >= 0:
		tcells.remove_at(ti)
	_draw_board()


func _on_cell(c: int, r: int) -> void:
	var ti := _terrain_i(c, r)
	if esel.begins_with("t:"):
		var k := esel.substr(2)
		msg.text = ""
		if ti >= 0 and tcells[ti].k == k:
			tcells.remove_at(ti)
		else:
			if Sim.TERRAIN[k].move:
				for e in cells:
					if e.c == c and e.r == r:
						msg.text = "An enemy stands there. Remove it first."
						return
			if ti >= 0:
				tcells.remove_at(ti)
			tcells.append({"k": k, "c": c, "r": r})
		_draw_board()
		return
	if c < Sim.ZONE:
		msg.text = "Enemies go to the right of the player zone."
		return
	if ti >= 0 and Sim.TERRAIN[tcells[ti].k].move:
		msg.text = "Nothing can stand on a %s." % str(Sim.TERRAIN[tcells[ti].k].name).to_lower()
		return
	msg.text = ""
	for i in cells.size():
		if cells[i].c == c and cells[i].r == r:
			cells.remove_at(i)
			_draw_board()
			return
	if cells.size() >= 36:
		msg.text = "36 enemies is the limit."
		return
	cells.append({"t": esel, "c": c, "r": r})
	_draw_board()


## Build the scenario on the board and hand it to done. If the gold box is empty, a fair amount is
## worked out first, a slice per frame, so the page stays responsive: in a browser the same work done
## in one go locks the tab for long enough to look frozen.
func _draft_then(done: Callable) -> void:
	if cells.is_empty():
		msg.text = "Place at least one enemy first."
		return
	if _calib != null:
		msg.text = "Still working out the gold. One moment."
		return
	var en: Array = []
	for e in cells:
		en.append({"t": e.t, "x": e.c + 0.5, "y": e.r + 0.5})
	var nm := name_in.text.strip_edges()
	var d := {"name": nm if nm != "" else "Custom warband", "blurb": blurb_in.text.strip_edges(), "enemies": en, "gold": int(gold_in.value), "terrain": tcells.duplicate(true)}
	if int(d.gold) >= 3:
		done.call(d)
		return
	_pending = d
	_after = done
	_calib = Daily.Calib.new(en, date, d.terrain)
	msg.text = "Working out a fair amount of gold..."
	set_process(true)


func _process(_delta: float) -> void:
	if _calib == null:
		set_process(false)
		return
	_calib.advance(12)
	if not _calib.done:
		msg.text = "Working out a fair amount of gold: trying %d..." % _calib.mid
		return
	_pending["gold"] = _calib.gold
	_calib = null
	set_process(false)
	gold_in.value = int(_pending.gold)
	msg.text = ""
	_after.call(_pending)


func _save() -> void:
	_draft_then(func(d: Dictionary):
		Store.set_scenario(date, d)
		_render()
		msg.text = "Scheduled for %s with %d gold." % [Daily.nice(date), d.gold]
		changed.emit(date))


func _rename() -> void:
	if name_in.text.strip_edges() == "":
		msg.text = "Type the new name in the name box first."
		return
	Store.set_day_name(date, name_in.text, blurb_in.text)
	_render()
	msg.text = "%s is now called \"%s\". Press Publish to live to send it to players." % [Daily.nice(date), name_in.text.strip_edges()]
	changed.emit(date)


func _unname() -> void:
	Store.del_day_name(date)
	open(date)
	msg.text = "%s has its own name back." % Daily.nice(date)
	changed.emit(date)


func _unschedule() -> void:
	Store.del_scenario(date)
	_render()
	msg.text = "%s is back to its random warband." % Daily.nice(date)
	changed.emit(date)


## Keep this board as a curated challenge, apart from the calendar.
func _curate() -> void:
	_draft_then(func(d: Dictionary):
		Store.add_curated(d)
		msg.text = "Saved \"%s\" to the Challenges tab with %d gold." % [d.name, d.gold]
		curated.emit())


func _test() -> void:
	_draft_then(func(d: Dictionary): test.emit(d))


func _suggest() -> void:
	gold_in.value = 0
	_draft_then(func(d: Dictionary):
		msg.text = "Even 60 gold rarely wins this. Thin out the enemy." if d.gold >= 60 else "%d gold is the smallest purse at which a few randomly built armies win." % d.gold)


func _random() -> void:
	var g := Daily.gen_day(date)
	cells = []
	tcells = g.terrain.duplicate(true)
	for e in g.enemies:
		cells.append({"t": e.t, "c": int(floor(e.x)), "r": int(floor(e.y))})
	name_in.text = g.name
	blurb_in.text = g.blurb
	gold_in.value = 0
	msg.text = ""
	_draw_board()
