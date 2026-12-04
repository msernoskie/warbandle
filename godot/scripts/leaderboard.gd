class_name Leaderboard
extends VBoxContainer
## The Leaderboard tab: who cleared a day's battle, fewest attempts first, then fastest clear.
## It opens on today. The calendar button at the top picks any day since the game launched.
##
## On a hosted game the rows come from the site's score database. Anywhere else there is no server,
## and the tab shows the clears made on this device.

## Asks to play the day being shown.
signal play(date: String)

var date := ""
var picker: DatePicker
var play_btn: Button
var title: Label
var sub: Label
var grid: GridContainer
var note: Label


## Rows to show in place of the real ones (a test hook, to see the tab with a full board).
var demo: Array = []
var list: VBoxContainer
## Column widths of the dressed board: rank, tries, best time. The name takes what is left.
const COLS := [86.0, 110.0, 130.0]


func _art() -> bool:
	return TsUi.on() and TsUi.tex("paper.png") != null and TsUi.tex("ribbons_small.png") != null


## One cell of a row or of the headings, at its column's width.
func _cell(c: Control, width: float) -> Control:
	if width > 0.0:
		c.custom_minimum_size.x = width
	else:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## The board dressed in the art pack: column headings on small ribbons, then one slip of pale
## paper per player in dark ink. The first three places carry their rank on a coloured ribbon
## (gold, blue, red) and the player's own slip is tinted gold.
func _fill_art(rows: Array, me: String) -> void:
	UI.clear(list)
	if rows.is_empty():
		return
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	var pad := Control.new()
	pad.custom_minimum_size.x = 6
	head.add_child(pad)
	var names := ["RANK", "NAME", "TRIES", "BEST TIME"]
	var widths := [COLS[0], 0.0, COLS[1], COLS[2]]
	for i in 4:
		var holder := HBoxContainer.new()
		holder.add_child(UI.heading(names[i], 0))
		head.add_child(_cell(holder, widths[i]))
	list.add_child(head)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var slip := PanelContainer.new()
		var sb := TsUi.slip(0.5)
		sb.content_margin_left = 16.0
		sb.content_margin_right = 16.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 5.0
		slip.add_theme_stylebox_override("panel", sb)
		var mine := me != "" and str(r.name).to_lower() == me
		if mine:
			slip.self_modulate = Color(1.0, 0.9, 0.55)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		slip.add_child(row)
		var ink := Color("3b2a1a")
		var rank := UI.label(str(i + 1), 17, ink)
		var rank_box := HBoxContainer.new()
		if i < 3:
			# Gold, blue and red ribbons for first, second and third.
			rank.add_theme_stylebox_override("normal", TsUi.tag([2, 0, 1][i], 0.46))
			rank.add_theme_color_override("font_color", Color("fbf7ea"))
			rank.add_theme_color_override("font_outline_color", Color("1d2b3a"))
			rank.add_theme_constant_override("outline_size", 4)
			rank.add_theme_font_size_override("font_size", 14)
		else:
			rank.custom_minimum_size.x = 30
			rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rank_box.add_child(rank)
		row.add_child(_cell(rank_box, COLS[0]))
		var nl := UI.label(str(r.name) + ("   (you)" if mine else ""), 17, ink)
		nl.clip_text = true
		row.add_child(_cell(nl, 0.0))
		row.add_child(_cell(UI.label(str(int(r.a)), 17, ink), COLS[1]))
		row.add_child(_cell(UI.label("%.2fs" % float(r.t), 17, ink), COLS[2]))
		list.add_child(slip)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	picker = DatePicker.new()
	picker.picked.connect(show_date)
	add_child(picker)
	play_btn = UI.button("Play this day", func(): play.emit(date))
	UI.style(play_btn, UI.GOLD, Color("221a05"), 15)
	picker.add_child(play_btn)

	var p := UI.panel("")
	p[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(p[0])
	title = UI.label("", 20, UI.FOE)
	p[1].add_child(title)
	sub = UI.label("", 13, UI.MUTED, true)
	p[1].add_child(sub)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p[1].add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 6)
	# With the art pack the board is a stack of paper slips under ribbon headings (see _fill_art);
	# without it, the plain grid.
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.custom_minimum_size = Vector2(700, 0)
	list.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	scroll.add_child(list if _art() else grid)
	if _art():
		title.add_theme_stylebox_override("normal", TsUi.ribbon(1, 0.62))
		title.add_theme_font_size_override("font_size", 17)
		title.add_theme_color_override("font_color", Color("fff3e0"))
		title.add_theme_color_override("font_outline_color", Color("3a1420"))
		title.add_theme_constant_override("outline_size", 5)
		title.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	note = UI.label("", 13, UI.MUTED, true)
	add_child(note)

	Net.day_board_changed.connect(func(d: String):
		if d == date:
			_fill())
	# Off a server the Play tab's clears land on this device, so today's board is redrawn from there.
	Net.board_changed.connect(func():
		if date == Daily.today() and is_visible_in_tree():
			_fill())
	Net.day_arrived.connect(func(d: String):
		if d == date and is_visible_in_tree():
			show_date(date))
	visibility_changed.connect(func():
		if is_visible_in_tree():
			# Coming back to the tab on a new day starts on that day again.
			show_date(date if date != "" and date <= Daily.today() else Daily.today()))
	show_date(Daily.today())


func show_date(d: String) -> void:
	var today := Daily.today()
	picker.set_date(d)
	date = picker.date
	if is_visible_in_tree():
		Net.want_day(date)
		Net.fetch_day_board(date, Store.key_for(Store.day_for(date)), date == today)
	_fill()


func _fill() -> void:
	if grid == null:
		return
	var today := Daily.today()
	var day := Store.day_for(date)
	var key := Store.key_for(day)
	var rows: Array = []
	var state := "local"
	var same_rules := true
	var at := 0
	if Net.active():
		var b: Dictionary = Net.day_boards.get(date, {})
		state = str(b.get("state", "loading"))
		rows = b.get("rows", [])
		at = int(b.get("at", 0))
		same_rules = str(b.get("rules", key)) == key
	else:
		rows = Store.scores(date, key)
	title.text = str(day.name) if same_rules else "An earlier version of the game"
	var bits: Array = []
	if date == today:
		bits.append("Today's battle")
	if same_rules and str(day.get("blurb", "")) != "":
		bits.append(str(day.blurb))
	if not same_rules:
		bits.append("These clears were made under older battle rules, so the board is not the one this copy of the game would show for that day.")
	sub.text = "  ·  ".join(bits)
	sub.visible = sub.text != ""

	if not demo.is_empty():
		rows = demo
	var me := Store.player_name().to_lower()
	if _art():
		_fill_art(rows, me)
	UI.clear(grid)
	if not rows.is_empty():
		for h in ["#", "Name", "Tries", "Best time"]:
			grid.add_child(UI.label(h, 13, UI.MUTED))
	for i in rows.size():
		var r: Dictionary = rows[i]
		var col: Color = UI.GOLD if me != "" and str(r.name).to_lower() == me else UI.FG
		grid.add_child(UI.label(str(i + 1), 16, col))
		var nl := UI.label(str(r.name), 16, col)
		nl.custom_minimum_size = Vector2(220, 0)
		grid.add_child(nl)
		grid.add_child(UI.label(str(int(r.a)), 16, col))
		grid.add_child(UI.label("%.2fs" % float(r.t), 16, col))

	var lines: Array = []
	if state == "loading" and rows.is_empty():
		lines.append("Loading the leaderboard...")
	elif state == "failed":
		lines.append("Could not reach the leaderboard. Try again in a moment.")
	elif rows.is_empty():
		lines.append("Nobody has posted a clear of this battle%s." % (" yet" if date == today else ""))
	if state == "local":
		lines.append("This copy of the game has no score server, so this only holds clears made on this device.")
	elif state == "ok":
		var mins := int((Time.get_unix_time_from_system() - at) / 60.0)
		var when := "just now" if mins < 1 else ("1 minute ago" if mins == 1 else "%d minutes ago" % mins)
		lines.append("Shared with everyone who plays here. Fewest tries wins, then the fastest clear. Updated %s; it checks for new scores once an hour." % when)
	note.text = "\n".join(lines)
