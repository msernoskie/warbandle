class_name Leaderboard
extends VBoxContainer
## The Leaderboard tab: who cleared a day's battle, fewest attempts first, then fastest clear.
## It opens on today. The calendar button at the top picks any day since the game launched.
##
## On a hosted game the rows come from the site's score database. Anywhere else there is no server,
## and the tab shows the clears made on this device.

var date := ""
var date_btn: Button
var prev_btn: Button
var next_btn: Button
var today_btn: Button
var title: Label
var sub: Label
var grid: GridContainer
var note: Label
var cal: PopupPanel
var cal_title: Label
var cal_grid: GridContainer
var cal_prev: Button
var cal_next: Button
## The month the calendar is showing.
var cal_y := 0
var cal_m := 0


## A small drawn calendar page, so the date button reads as a calendar without needing an icon file.
class CalIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(18, 18)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := UI.GOLD
		draw_rect(Rect2(1, 3, 16, 14), c, false, 2.0)
		draw_rect(Rect2(1, 3, 16, 4), c)
		draw_rect(Rect2(4, 0, 2, 5), c)
		draw_rect(Rect2(12, 0, 2, 5), c)
		for i in 3:
			for j in 2:
				draw_rect(Rect2(4 + i * 4, 9 + j * 4, 2, 2), c)


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	prev_btn = UI.button("<", func(): show_date(Daily.add_days(date, -1)))
	prev_btn.tooltip_text = "The day before"
	bar.add_child(prev_btn)
	date_btn = UI.button("", _open_cal)
	date_btn.tooltip_text = "Pick a day"
	date_btn.custom_minimum_size = Vector2(230, 0)
	var ic := CalIcon.new()
	ic.position = Vector2(12, 8)
	date_btn.add_child(ic)
	bar.add_child(date_btn)
	next_btn = UI.button(">", func(): show_date(Daily.add_days(date, 1)))
	next_btn.tooltip_text = "The day after"
	bar.add_child(next_btn)
	today_btn = UI.button("Today", func(): show_date(Daily.today()))
	bar.add_child(today_btn)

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
	scroll.add_child(grid)
	note = UI.label("", 13, UI.MUTED, true)
	add_child(note)

	_build_cal()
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


## Dates are YYYY-MM-DD, so comparing the text compares the days.
func show_date(d: String) -> void:
	var today := Daily.today()
	date = Daily.LAUNCH if d < Daily.LAUNCH else (today if d > today else d)
	date_btn.text = "      %s, %s" % [Daily.nice(date), date.substr(0, 4)]
	prev_btn.disabled = date <= Daily.LAUNCH
	next_btn.disabled = date >= today
	today_btn.disabled = date == today
	if is_visible_in_tree():
		Net.want_day(date)
		Net.fetch_day_board(date, Daily.key_of(Store.day_for(date)), date == today)
	_fill()


func _fill() -> void:
	if grid == null:
		return
	var today := Daily.today()
	var day := Store.day_for(date)
	var key := Daily.key_of(day)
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
	title.text = "Day %d · %s" % [Daily.day_no(date), str(day.name) if same_rules else "an earlier version of the game"]
	var bits: Array = []
	if date == today:
		bits.append("Today's battle")
	if same_rules and str(day.get("blurb", "")) != "":
		bits.append(str(day.blurb))
	if not same_rules:
		bits.append("These clears were made under older battle rules, so the board is not the one this copy of the game would show for that day.")
	sub.text = "  ·  ".join(bits)
	sub.visible = sub.text != ""

	UI.clear(grid)
	if not rows.is_empty():
		for h in ["#", "Name", "Tries", "Best time"]:
			grid.add_child(UI.label(h, 13, UI.MUTED))
	var me := Store.player_name().to_lower()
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


func _build_cal() -> void:
	cal = PopupPanel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1d1a2a")
	sb.border_color = Color("5f5880")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	cal.add_theme_stylebox_override("panel", sb)
	add_child(cal)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	cal.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	cal_prev = UI.button("<", func(): _cal_step(-1))
	head.add_child(cal_prev)
	cal_title = UI.label("", 16, UI.GOLD)
	cal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(cal_title)
	cal_next = UI.button(">", func(): _cal_step(1))
	head.add_child(cal_next)
	cal_grid = GridContainer.new()
	cal_grid.columns = 7
	cal_grid.add_theme_constant_override("h_separation", 4)
	cal_grid.add_theme_constant_override("v_separation", 4)
	v.add_child(cal_grid)


func _open_cal() -> void:
	cal_y = int(date.substr(0, 4))
	cal_m = int(date.substr(5, 2))
	_fill_cal()
	var at := date_btn.get_screen_position() + Vector2(0, date_btn.size.y + 4)
	cal.popup(Rect2i(Vector2i(at), Vector2i.ZERO))


func _cal_step(n: int) -> void:
	cal_m += n
	if cal_m < 1:
		cal_m = 12
		cal_y -= 1
	elif cal_m > 12:
		cal_m = 1
		cal_y += 1
	_fill_cal()
	cal.size = Vector2i.ZERO


func _fill_cal() -> void:
	var today := Daily.today()
	var names := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	cal_title.text = "%s %d" % [names[cal_m - 1], cal_y]
	var month := "%04d-%02d" % [cal_y, cal_m]
	cal_prev.disabled = month <= Daily.LAUNCH.substr(0, 7)
	cal_next.disabled = month >= today.substr(0, 7)
	UI.clear(cal_grid)
	for w in ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]:
		var l := UI.label(w, 12, UI.MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(40, 20)
		cal_grid.add_child(l)
	var first: int = Time.get_datetime_dict_from_datetime_string(month + "-01T12:00:00", true).weekday
	for i in first:
		cal_grid.add_child(Control.new())
	var leap := (cal_y % 4 == 0 and cal_y % 100 != 0) or cal_y % 400 == 0
	var count: int = [31, 29 if leap else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][cal_m - 1]
	for n in range(1, count + 1):
		var d := "%s-%02d" % [month, n]
		var b := UI.button(str(n), func():
			cal.hide()
			show_date(d))
		b.custom_minimum_size = Vector2(40, 34)
		b.disabled = d < Daily.LAUNCH or d > today
		if d == date:
			UI.style(b, UI.GOLD, Color("221a05"), 15)
		elif d == today:
			b.add_theme_color_override("font_color", UI.GOLD)
		cal_grid.add_child(b)
