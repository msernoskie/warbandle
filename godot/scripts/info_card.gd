class_name InfoCard
extends PanelContainer
## What a unit or an item is: its name, its ability and its numbers, on a small card.
##
## The card is not part of the screen's layout. It comes up beside whatever the pointer has rested
## on for half a second (a shop card, a unit on the field), stays exactly where it came up while
## the pointer is on that thing or on the card itself, and goes when the pointer has left both.
## Nothing else on the screen moves or gives up room for it.
##
## A click is the player doing something, not asking: it puts the card away, and nothing comes up
## for the thing that was clicked until the pointer has left it and come back.

## A stat's name, or a stat word in the description, was clicked.
signal stat_asked(key: String)

## How long the pointer rests on a thing before its card comes up.
const WAIT := 0.5
## How long the pointer may be on neither the thing nor the card before the card goes: just long
## enough to cross the seam between the two.
const GRACE := 0.12
## The width of what is inside the card. The card is this plus its border.
const INNER := 322.0
const DESC_SIZE := 12
## The colour of an ability's name where its description is written out, so the name stands apart.
const ABILITY_NAME := Color("ffb86b")
## Words in an ability's description that name a stat, and the help book entry each opens
## (Book.STAT_ENTRY). Longer phrases come first so "max health" is not read as just "health".
const STAT_WORDS := [
	["attack speed", "aspd"], ["magic resist", "mr"], ["magic damage", "md"], ["physical damage", "atk"],
	["max health", "hp"], ["health", "hp"], ["defence", "def"], ["attack", "atk"], ["mana", "mana"],
	["AD", "atk"], ["MD", "md"],
]

## Asked every frame: what the pointer is on. Answers {} for nothing, or
##   at:   a name for the place (a shop card, a square of the field), whatever stands there
##   key:  a name for the thing a card can be shown for; left out when there is none
##   rect: where that thing is on the screen
##   what: {t, star, foe, item} for a unit (item is what it carries), or {item} for an item
var source: Callable
## Where the pointer last was, in screen coordinates.
var pointer := Vector2(-1, -1)

var _shown := ""
var _what := {}
var _star := 1
var _rest_key := ""
var _rest := 0.0
var _away := 0.0
## The place last clicked. Nothing comes up there until the pointer has left it.
var _muted := ""
## Held open by a test or a screenshot, whatever the pointer does.
var _pinned := false

var _icon: TextureRect
var _name: Label
var _carried: Label
var _tabs: Array = []
var _cost: Control
var _ab_icon: TextureRect
var _ab_lbl: RichTextLabel
var _stats: GridContainer


func _init() -> void:
	# Outside the layout of whatever holds it, drawn over everything on the screen, and it takes
	# the clicks that land on it, so none falls through to the field underneath.
	top_level = true
	z_index = 1000
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	if TsUi.on():
		# The art pack's dark sheet with gold corners, drawn in close.
		var sheet := TsUi.panel()
		sheet.content_margin_left = 12.0
		sheet.content_margin_right = 12.0
		sheet.content_margin_top = 9.0
		sheet.content_margin_bottom = 11.0
		add_theme_stylebox_override("panel", sheet)
	else:
		# It lies over the field, so without the art it still has to be a solid box.
		var plain := StyleBoxFlat.new()
		plain.bg_color = Color("1d1a29")
		plain.border_color = Color("5f5880")
		plain.set_border_width_all(2)
		plain.set_corner_radius_all(8)
		plain.set_content_margin_all(10.0)
		add_theme_stylebox_override("panel", plain)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	add_child(v)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.custom_minimum_size = Vector2(INNER, 38)
	v.add_child(head)
	_icon = UI.icon("tank", 34)
	head.add_child(_icon)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	names.add_theme_constant_override("separation", -3)
	head.add_child(names)
	_name = UI.label("", 15, UI.NAME)
	_name.clip_text = true
	names.add_child(_name)
	_carried = UI.label("", 11, UI.FG)
	_carried.clip_text = true
	names.add_child(_carried)
	for s in [1, 2]:
		var tb := UI.button("%d-STAR" % s, _set_star.bind(s))
		tb.toggle_mode = true
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 11)
		tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# The game's own button, drawn in close so two of them sit beside a name.
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var sb: StyleBox = UI.theme().get_stylebox(st, "Button").duplicate()
			sb.content_margin_left = 8
			sb.content_margin_right = 8
			sb.content_margin_top = 3
			# The drawn buttons keep room for their lip at the bottom.
			sb.content_margin_bottom = 9 if sb is StyleBoxTexture else 3
			tb.add_theme_stylebox_override(st, sb)
		head.add_child(tb)
		_tabs.append(tb)
	# An item has one number, its cost, which stands where a unit's star tabs are.
	_cost = HBoxContainer.new()
	_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_cost)

	# The description sits in its own box: a dark inset with a gold line.
	var box := PanelContainer.new()
	var inset := StyleBoxFlat.new()
	inset.bg_color = Color("2b303c") if TsUi.on() else Color(0.08, 0.07, 0.11, 0.6)
	inset.border_color = Color("b9973f") if TsUi.on() else Color("5f5880")
	inset.set_border_width_all(2)
	inset.set_corner_radius_all(5)
	inset.content_margin_left = 8
	inset.content_margin_right = 8
	inset.content_margin_top = 4
	inset.content_margin_bottom = 5
	box.add_theme_stylebox_override("panel", inset)
	v.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_ab_icon = TextureRect.new()
	_ab_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ab_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ab_icon.custom_minimum_size = Vector2(28, 28)
	_ab_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_ab_icon)
	# Rich text, so the numbers can be white and "AD" can be a link into the help book.
	_ab_lbl = RichTextLabel.new()
	_ab_lbl.bbcode_enabled = true
	_ab_lbl.scroll_active = false
	_ab_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ab_lbl.add_theme_font_size_override("normal_font_size", DESC_SIZE)
	_ab_lbl.add_theme_color_override("default_color", UI.ABILITY)
	_ab_lbl.meta_underlined = true
	_ab_lbl.meta_clicked.connect(func(meta): stat_asked.emit(str(meta)))
	row.add_child(_ab_lbl)

	_stats = GridContainer.new()
	_stats.columns = 5
	_stats.add_theme_constant_override("h_separation", 2)
	_stats.add_theme_constant_override("v_separation", 2)
	v.add_child(_stats)


func showing() -> bool:
	return visible


## The name of the thing the card is about, or "" when it is put away.
func shown_key() -> String:
	return _shown


func star() -> int:
	return _star


## True when every line of the description is inside its box.
func text_fits() -> bool:
	return _ab_lbl.get_content_height() <= _ab_lbl.size.y + 0.5


## Bring the card up for a thing (as the source answers) and leave it up. For tests and pictures.
func pin(src: Dictionary) -> void:
	_pinned = true
	_open(src)


func unpin() -> void:
	_pinned = false
	close()


func close() -> void:
	hide()
	_shown = ""
	_away = 0.0


func _open(src: Dictionary) -> void:
	_shown = str(src.key)
	_what = src.what
	_star = int(_what.get("star", 1))
	_away = 0.0
	_render()
	show()
	reset_size()
	_place(src.rect)


## Beside the thing, touching it, so the pointer can go from one to the other without leaving
## both: to its right where there is room, otherwise to its left, and never off the screen.
func _place(src: Rect2) -> void:
	var view := get_viewport_rect().grow(-6.0)
	var x := src.end.x - 2.0
	if x + size.x > view.end.x:
		x = src.position.x - size.x + 2.0
	x = clampf(x, view.position.x, maxf(view.position.x, view.end.x - size.x))
	var y := clampf(src.position.y, view.position.y, maxf(view.position.y, view.end.y - size.y))
	position = Vector2(x, y).round()


func _pointer_on_me() -> bool:
	var n: Node = get_viewport().gui_get_hovered_control()
	while n != null:
		if n == self:
			return true
		n = n.get_parent()
	return false


func _process(delta: float) -> void:
	if _pinned:
		return
	var src: Dictionary = source.call() if source.is_valid() else {}
	var at := str(src.get("at", ""))
	var key := str(src.get("key", ""))
	var on_me := visible and _pointer_on_me()
	if _muted != "" and at != _muted and not on_me:
		_muted = ""
	if visible:
		if on_me or key == _shown:
			_away = 0.0
		else:
			_away += delta
			if _away >= GRACE:
				close()
	if key != _rest_key:
		_rest_key = key
		_rest = 0.0
	elif key != "" and key != _shown and at != _muted:
		_rest += delta
		if _rest >= WAIT:
			_open(src)


func _input(ev: InputEvent) -> void:
	if not ev is InputEventMouse:
		return
	pointer = (ev as InputEventMouse).position
	var mb := ev as InputEventMouseButton
	if mb == null or _pinned or not (mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]):
		return
	if visible and _pointer_on_me():
		return
	# A press or a release anywhere else: the card goes, and the wait starts again.
	var src: Dictionary = source.call() if source.is_valid() else {}
	close()
	_rest = 0.0
	# On a touch screen there is no pointer to rest: a tap on a unit or a card is the only way
	# to ask, so only a tap on an empty place is kept quiet.
	var touch := mb.device == InputEvent.DEVICE_ID_EMULATION
	if not touch or str(src.get("key", "")) == "":
		_muted = str(src.get("at", ""))


func _set_star(s: int) -> void:
	_star = s
	_render()
	reset_size()


static func _num(v: float) -> String:
	return str(int(round(v))) if is_equal_approx(v, round(v)) else ("%.2f" % v).rstrip("0")


func _render() -> void:
	UI.clear(_stats)
	UI.clear(_cost)
	if not _what.has("t"):
		var item := str(_what.item)
		_icon.texture = Sprites.item_tex(item)
		_icon.modulate = Color.WHITE
		_name.text = str(Sim.ITEMS[item].name)
		_name.add_theme_color_override("font_color", UI.FG)
		_carried.hide()
		for tb in _tabs:
			tb.hide()
		_cost.show()
		_cost.add_child(_slip(["Cost", float(Sim.item_cost(item)), true, "cost"], 1))
		_ab_icon.hide()
		_stats.hide()
		_describe("", [Sim.item_about(item)], 0)
		return
	var t := str(_what.t)
	var d: Dictionary = Sim.defs[t]
	var foe := bool(_what.get("foe", false))
	var carried := str(_what.get("item", ""))
	_icon.texture = Sprites.tex(t)
	_icon.modulate = Sprites.tint_of(t)
	_name.text = str(d.name) + ((" · " + str(d.element)) if d.has("element") else "") + ("  (enemy)" if foe else "")
	_name.add_theme_color_override("font_color", UI.FOE if foe else UI.NAME)
	_carried.visible = Sim.ITEMS.has(carried)
	if _carried.visible:
		_carried.text = "+ " + str(Sim.ITEMS[carried].name)
	# An enemy comes at one strength only, so it has no star tabs.
	for i in _tabs.size():
		_tabs[i].visible = not foe
		_tabs[i].set_pressed_no_signal(_star == i + 1)
	_cost.hide()
	# Every stat comes from the unit's own 1-star or 2-star numbers. On the 2-star tab, whatever
	# differs from the 1-star version is picked out.
	var rows: Array = []
	# A magic unit's damage stat is magic damage (MD), with its own entry in the help book.
	var dmg: Array = ["Magic dmg", "atk"] if Sim.dmg_tag(t) == "MD" else ["Attack", "atk"]
	for pair in [["Health", "hp"], dmg, ["Atk speed", "aspd"], ["Defence", "def"], ["Magic res", "mr"], ["Mana", "mana"], ["Mana / sec", "mgen"], ["Range", "range"], ["Move", "speed"]]:
		var val := Sim.star_stat(t, pair[1], _star)
		rows.append([pair[0], val, not is_equal_approx(val, Sim.star_stat(t, pair[1], 1)), "md" if pair[0] == "Magic dmg" else pair[1]])
	if not foe:
		rows.append(["Cost", float(d.cost) * (3.0 if _star == 2 else 1.0), true, "cost"])
	for r in rows:
		_stats.add_child(_slip(r, _star))
	_stats.show()
	_ab_icon.texture = Sprites.ability_tex(t)
	_ab_icon.show()
	# The box is as tall as the longer of the two descriptions, so the card is the same size on
	# both star tabs and a click on a tab moves nothing.
	var texts: Array = [Sim.ability_desc(t, 1.0)]
	if not foe:
		texts.append(Sim.ability_desc(t, 3.0))
	_describe(str(d.ability), texts, _star - 1 if not foe else 0)


## One stat on its slip of paper: its name, which opens the help book at that stat, over its number.
## row is [name, value, whether a 2-star changes it, help book key].
func _slip(row: Array, star_shown: int) -> Control:
	# With the art pack each stat sits on a slip of pale paper in dark ink.
	var paper := TsUi.on() and TsUi.tex("paper.png") != null
	# The longer names are shortened so five slips fit across the card.
	var short := {"Atk speed": "Atk spd", "Magic res": "Mag res", "Mana / sec": "Mana/s", "Magic dmg": "Mag dmg"}
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -3 if paper else -2)
	# The stat's name is what explains it: hovering it asks "What is X?" and clicking opens the
	# help book at that stat. A small info mark at its top right shows that it can be asked.
	var key: String = row[3]
	var cap := HBoxContainer.new()
	cap.add_theme_constant_override("separation", 2)
	cap.alignment = BoxContainer.ALIGNMENT_CENTER
	cap.mouse_filter = Control.MOUSE_FILTER_STOP
	cap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cap.tooltip_text = "What is %s?" % ("magic damage" if row[0] == "Magic dmg" else str(row[0]).to_lower())
	cap.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			stat_asked.emit(key))
	var cl := UI.label(str(short.get(row[0], row[0])).to_upper(), 9, Color("7d6848") if paper else UI.MUTED)
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_child(cl)
	if TsUi.tex("info.png") != null:
		var mark := UI.tex_icon(TsUi.tex("info.png"), 9)
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.add_child(mark)
	v.add_child(cap)
	var val: float = row[1]
	var txt := "Melee" if row[0] == "Range" and val <= 0.0 else _num(val)
	# Cost is always gold; the stats a 2-star triples are picked out in blue.
	var col := UI.GOLD if row[0] == "Cost" else (UI.ALLY if star_shown == 2 and row[2] else UI.FG)
	if paper:
		col = Color("a06a08") if row[0] == "Cost" else (Color("1c6ea6") if star_shown == 2 and row[2] else Color("3b2a1a"))
	var num := UI.label(txt, 14, col)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(num)
	if not paper:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.custom_minimum_size.x = 60
		return v
	var slip := PanelContainer.new()
	var sb := TsUi.slip(0.4)
	sb.content_margin_left = 2.0
	sb.content_margin_right = 2.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	slip.add_theme_stylebox_override("panel", sb)
	slip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slip.custom_minimum_size.x = 60
	slip.add_child(v)
	return slip


## Write a description into its box: texts[shown] is the one on show, and the box is made tall
## enough for the longest of them. title is the ability's name, or "" for none.
func _describe(title: String, texts: Array, shown: int) -> void:
	var box: StyleBox = _ab_lbl.get_parent().get_parent().get_theme_stylebox("panel")
	var w := INNER - box.get_minimum_size().x
	if _ab_icon.visible:
		w -= _ab_icon.custom_minimum_size.x + 8.0
	var font := _ab_lbl.get_theme_font("normal_font")
	var lead := (title + ": ") if title != "" else ""
	var h := 0.0
	for t in texts:
		h = maxf(h, font.get_multiline_string_size(lead + str(t), HORIZONTAL_ALIGNMENT_LEFT, w, DESC_SIZE).y)
	_ab_lbl.custom_minimum_size = Vector2(w, ceilf(h) + 1.0)
	var rich := _rich(str(texts[shown]))
	_ab_lbl.text = ("[color=#%s]%s:[/color] %s" % [ABILITY_NAME.to_html(false), title, rich]) if title != "" else rich


## A description as rich text: numbers in white like the stats under it, and every mention of a
## stat underlined and clickable, opening the help book at that stat.
static func _rich(desc: String) -> String:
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
