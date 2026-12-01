class_name DatePicker
extends HBoxContainer
## Picks a day of the game: a button showing the date that opens a month calendar, with buttons
## for the day before, the day after and today. Only days that have started can be picked, from
## the game's launch up to today.

signal picked(date: String)

var date := ""
var date_btn: Button
var prev_btn: Button
var next_btn: Button
var today_btn: Button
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


func _init() -> void:
	# The arrows sit close against the date; Today stands a little apart.
	add_theme_constant_override("separation", 2)
	prev_btn = UI.button("<", func(): _pick(Daily.add_days(date, -1)))
	prev_btn.tooltip_text = "The day before"
	add_child(prev_btn)
	date_btn = UI.button("", _open_cal)
	date_btn.tooltip_text = "Pick a day"
	date_btn.custom_minimum_size = Vector2(230, 0)
	var ic := CalIcon.new()
	ic.position = Vector2(12, 8)
	date_btn.add_child(ic)
	add_child(date_btn)
	next_btn = UI.button(">", func(): _pick(Daily.add_days(date, 1)))
	next_btn.tooltip_text = "The day after"
	add_child(next_btn)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6, 0)
	add_child(gap)
	today_btn = UI.button("Today", func(): _pick(Daily.today()))
	add_child(today_btn)
	_build_cal()
	set_date(Daily.today())


## Dates are YYYY-MM-DD, so comparing the text compares the days.
static func clamp_date(d: String) -> String:
	var today := Daily.today()
	return Daily.LAUNCH if d < Daily.LAUNCH else (today if d > today else d)


## Show a date without announcing it.
func set_date(d: String) -> void:
	var today := Daily.today()
	date = clamp_date(d)
	# "Tue, Dec 1": the weekday, then the date.
	var parts := Daily.nice(date).split(" ", false, 1)
	date_btn.text = "      %s, %s" % [parts[0], parts[1]]
	prev_btn.disabled = date <= Daily.LAUNCH
	next_btn.disabled = date >= today
	today_btn.disabled = date == today


func _pick(d: String) -> void:
	set_date(d)
	picked.emit(date)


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
			_pick(d))
		b.custom_minimum_size = Vector2(40, 34)
		b.disabled = d < Daily.LAUNCH or d > today
		if d == date:
			UI.style(b, UI.GOLD, Color("221a05"), 15)
		elif d == today:
			b.add_theme_color_override("font_color", UI.GOLD)
		cal_grid.add_child(b)
