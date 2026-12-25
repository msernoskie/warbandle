class_name UI
extends RefCounted
## Small helpers for building the interface in code.

const FG := Color("ece6d8")
const MUTED := Color("a199b5")
const GOLD := Color("f4c64b")
const ALLY := Color("57c8f2")
const FOE := Color("ef5d7c")
const WIN := Color("8fd65a")
## Unit names are soft blue, ability names soft green, gold costs gold.
const NAME := Color("8fc4f2")
const ABILITY := Color("9fdc9f")


## The game-wide look for ordinary buttons: a filled box with a visible border, so anything
## clickable reads as a button. Hover brightens the border, a pressed or selected button turns it gold.
static var _theme: Theme = null


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	_theme = t
	var spec := {
		"normal": [Color("272338"), Color("5f5880")],
		"hover": [Color("332e4a"), Color("b3abc9")],
		"pressed": [Color("191622"), Color("f4c64b")],
		"hover_pressed": [Color("211d2e"), Color("f4c64b")],
		"disabled": [Color("1b1925"), Color("322e45")],
		"focus": [Color(0, 0, 0, 0), Color("57c8f2")],
	}
	for st in spec:
		var sb := StyleBoxFlat.new()
		sb.bg_color = spec[st][0]
		sb.border_color = spec[st][1]
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		if st == "focus":
			sb.draw_center = false
		for kind in ["Button", "OptionButton"]:
			t.set_stylebox(st, kind, sb)
	for kind in ["Button", "OptionButton"]:
		t.set_color("font_disabled_color", kind, Color(0.48, 0.46, 0.56))
	if TsUi.on():
		_dress(t)
	return t


## With the Tiny Swords UI art installed, buttons and panels are drawn from it.
static func _dress(t: Theme) -> void:
	for kind in ["Button", "OptionButton"]:
		t.set_stylebox("normal", kind, TsUi.button("normal"))
		t.set_stylebox("hover", kind, TsUi.button("hover"))
		t.set_stylebox("pressed", kind, TsUi.button("pressed"))
		t.set_stylebox("hover_pressed", kind, TsUi.button("pressed"))
		t.set_stylebox("disabled", kind, TsUi.button("disabled"))
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(c, kind, Color("fbf7ea"))
		t.set_color("font_disabled_color", kind, Color(0.8, 0.8, 0.85, 0.7))
		# A dark edge keeps light text readable on the bright button faces.
		t.set_color("font_outline_color", kind, Color("1d2b3a"))
		t.set_constant("outline_size", kind, 4)
	t.set_stylebox("panel", "PanelContainer", TsUi.panel())


## A section heading. With the art pack it is lettered on a small pointed ribbon (row picks the
## colour: 0 blue, 1 red, 2 yellow, 3 purple, 4 black); without it, small muted capitals.
static func heading(text: String, row := 0) -> Label:
	var l := label(text, 11, MUTED)
	if TsUi.on() and TsUi.tex("ribbons_small.png") != null:
		l.add_theme_stylebox_override("normal", TsUi.tag(row))
		l.add_theme_color_override("font_color", Color("fbf7ea"))
		l.add_theme_color_override("font_outline_color", Color("1d2b3a"))
		l.add_theme_constant_override("outline_size", 4)
		l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return l


## A list that scrolls up and down inside the space it is given, with its bar always on show at
## the right so it is obvious there may be more. The bar is dressed to sit on the wooden trays.
static func scroller(content: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(content)
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size.x = 10
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.1, 0.08, 0.1, 0.55)
	track.set_corner_radius_all(5)
	track.content_margin_left = 5
	track.content_margin_right = 5
	bar.add_theme_stylebox_override("scroll", track)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var g := StyleBoxFlat.new()
		g.bg_color = Color("e8c98a") if st == "grabber" else Color("f4c64b")
		g.border_color = Color("3a2a1a")
		g.set_border_width_all(1)
		g.set_corner_radius_all(5)
		bar.add_theme_stylebox_override(st, g)
	return sc


## A box that holds one group of things together: the wooden tray with the art pack, otherwise
## nothing but the stack itself. Returns [the node to add to the layout, the stack to fill].
static func tray() -> Array:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	if not TsUi.on() or TsUi.tex("wood.png") == null:
		return [v, v]
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", TsUi.tray())
	p.add_child(v)
	return [p, v]


## The main action of a screen as the art pack's sword: hilt on the left, the words on the blade.
## Without the art it is the plain gold button.
## spill lets the drawing stand that many pixels above and below the button's own box, so a big
## sword does not make its row taller.
## centred puts the words in the middle of the whole sword, hilt included, for a sword that
## hangs under something it should line up with; otherwise they sit in the middle of the blade.
static func sword(b: Button, font_size: int, scale := 0.5, spill := 0.0, centred := false) -> void:
	if not TsUi.on() or TsUi.tex("swords.png") == null:
		style(b, GOLD, Color("221a05"), font_size)
		return
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := TsUi.sword("pressed" if st == "hover_pressed" else st, 0, scale)
		sb.expand_margin_top = spill
		sb.expand_margin_bottom = spill
		if centred:
			sb.content_margin_right = sb.content_margin_left
		b.add_theme_stylebox_override(st, sb)
	# The words on the blade are lettered like every other button: light, with a dark edge.
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, Color("fbf7ea"))
	b.add_theme_color_override("font_disabled_color", Color(0.86, 0.86, 0.9, 0.75))
	b.add_theme_color_override("font_outline_color", Color("1d2b3a"))
	b.add_theme_constant_override("outline_size", 5)
	b.add_theme_font_size_override("font_size", font_size)
	b.custom_minimum_size.y = 128.0 * scale - spill * 2.0


## Dress a toggle button as a shop card. Without the art it stays an ordinary button.
static func card(b: Button) -> void:
	if not TsUi.on():
		return
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, TsUi.card("pressed" if st == "hover_pressed" else st))
	b.add_theme_constant_override("outline_size", 0)


## The same bordered look with tight padding, for small buttons such as calendar days.
static func compact(b: Button) -> void:
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var sb: StyleBox = theme().get_stylebox(st, "Button").duplicate()
		sb.content_margin_left = 4
		sb.content_margin_right = 2
		# The drawn buttons keep room for their lip at the bottom.
		sb.content_margin_top = 3
		sb.content_margin_bottom = 9 if TsUi.on() and sb is StyleBoxTexture else 3
		b.add_theme_stylebox_override(st, sb)


static func label(text: String, font_size: int = 15, col: Color = FG, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(on_press)
	return b


static func icon(type: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Sprites.tex(type)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.custom_minimum_size = Vector2(px, px)
	t.modulate = Sprites.tint_of(type)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


## A solid, chunky button for the actions that matter.
static func style(b: Button, bg: Color, fg: Color, font_size: int) -> void:
	if TsUi.on():
		# The drawn buttons come in two colours: red for a screen's main action, blue otherwise.
		var red := bg.r > bg.b
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, TsUi.button("pressed" if st == "hover_pressed" else st, red, 18))
		b.add_theme_font_size_override("font_size", font_size)
		return
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		if st == "hover":
			sb.bg_color = bg.lightened(0.18)
		elif st == "pressed":
			sb.bg_color = bg.darkened(0.15)
		elif st == "disabled":
			sb.bg_color = Color(0.22, 0.21, 0.27)
		sb.set_corner_radius_all(8)
		sb.border_width_bottom = 5
		sb.border_color = sb.bg_color.darkened(0.4)
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 8
		sb.content_margin_bottom = 10
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.53, 0.62))
	b.add_theme_font_size_override("font_size", font_size)


static func tint_icon(b: Button, type: String) -> void:
	var c := Sprites.tint_of(type)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(k, c)


## A picture from any texture, drawn crisp at a fixed size.
static func tex_icon(tex: Texture2D, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


## The coin from the art pack, sized to sit beside a number of the given font size with its bottom
## edge on the text's baseline (the bottom of the digits), or null without the art. It goes in an
## HBoxContainer next to the label.
static func coin(font_size: int) -> Control:
	var tex := TsUi.tex("coin.png")
	if tex == null:
		return null
	var px := float(font_size) * 0.95
	var font := ThemeDB.fallback_font
	# A label is as tall as the font's ascent plus descent; the digits stand on the line between.
	var line := font.get_height(font_size)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(px, line)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var t := TextureRect.new()
	t.texture = tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The drawing stops at row 56 of its 64 pixel square, so the picture is placed with that lower
	# edge, not the square's, on the baseline (a touch under it, where the digits' outline ends).
	t.size = Vector2(px, px) * (64.0 / 56.0)
	t.position = Vector2((px - t.size.x) / 2.0, font.get_ascent(font_size) - t.size.y * (56.0 / 64.0) + float(font_size) * 0.2)
	holder.add_child(t)
	return holder


## Lay out a shop card inside a button: picture, a name, its gold cost in gold, and a second line.
## A plain button has one text colour, so the card is built from labels the click passes through.
static func fill_card(b: Button, pic: Control, title: String, title_col: Color, cost: int, sub: String, sub_col: Color) -> void:
	b.icon = null
	b.text = ""
	clear(b)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8
	row.offset_right = -8
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	b.add_child(row)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pic)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	row.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var nl := label(title, 15, title_col)
	nl.clip_text = true
	nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nl)
	if TsUi.tex("coin.png") != null:
		top.add_child(label(str(cost), 14, GOLD))
		top.add_child(coin(14))
		top.add_theme_constant_override("separation", 2)
	else:
		top.add_child(label("%d gold" % cost, 14, GOLD))
	# The second line may wrap to two lines on a tall card; anything longer is trimmed.
	# On the art pack's slate cards the soft lavender is too faint, so the second line is paler.
	var sl := label(sub, 11 if TsUi.on() else 12, Color("e2def0") if TsUi.on() and sub_col == MUTED else sub_col)
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.max_lines_visible = 2
	sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(sl)


static func panel(title: String) -> Array:
	var p := PanelContainer.new()
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 12)
	p.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	if title != "":
		v.add_child(label(title, 16, GOLD))
	return [p, v]


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()



## The "no" flash: red comes on fast and fades back. Everything that flashes goes through
## flash_red, so it all turns the same amount of red for the same time.
const RED := Color("ff2a2a")
## How far toward RED the colours go at the height of the flash (0 none, 1 all red).
const RED_MIX := 0.55
const RED_IN := 0.08
const RED_OUT := 0.32
## Mixes what is drawn toward red and leaves its transparency alone. A plain red modulate only
## multiplies, which leaves a blue unit or dark ink looking much as it did.
const RED_SHADER := "shader_type canvas_item;\nuniform vec3 red = vec3(1.0, 0.16, 0.16);\nuniform float amount = 0.0;\nvoid fragment() {\n\tCOLOR.rgb = mix(COLOR.rgb, red, amount);\n}\n"
static var _red_shader: Shader


## Flash a node, and everything drawn inside it, red and back.
static func flash_red(n: CanvasItem) -> void:
	if n == null or not n.is_inside_tree():
		return
	if _red_shader == null:
		_red_shader = Shader.new()
		_red_shader.code = RED_SHADER
	if n.has_meta("red_tw") and n.get_meta("red_tw") is Tween and (n.get_meta("red_tw") as Tween).is_valid():
		(n.get_meta("red_tw") as Tween).kill()
	var mat := n.material as ShaderMaterial
	if mat == null or mat.shader != _red_shader:
		mat = ShaderMaterial.new()
		mat.shader = _red_shader
		mat.set_shader_parameter("red", Vector3(RED.r, RED.g, RED.b))
		mat.set_shader_parameter("amount", 0.0)
		n.material = mat
	_share_material(n)
	var tw := n.create_tween()
	tw.tween_property(mat, "shader_parameter/amount", RED_MIX, RED_IN)
	tw.tween_property(mat, "shader_parameter/amount", 0.0, RED_OUT)
	tw.tween_callback(func(): n.material = null)
	n.set_meta("red_tw", tw)


static func _share_material(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasItem:
			(c as CanvasItem).use_parent_material = true
		_share_material(c)
