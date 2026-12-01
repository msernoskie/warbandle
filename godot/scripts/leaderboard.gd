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
	scroll.add_child(grid)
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
