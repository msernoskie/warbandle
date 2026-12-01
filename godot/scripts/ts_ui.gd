class_name TsUi
extends RefCounted
## The interface dressed in the Tiny Swords UI art: buttons, panels, the wooden frame, ribbons,
## the coin and the mouse pointer.
##
## The art is optional, like the unit sheets (see Sprites): it lives in assets/ts/ui, which the
## public repository does not carry. Without it on() is false and the game keeps its plain look.
##
## The sheets hold each piece of a stretchable box apart from the others, with empty space
## between: three columns and three rows of opaque pixels. box() finds those pieces and packs the
## outer edge of each into one small texture that Godot can stretch as a nine-patch.

static var _on := -1
static var _boxes := {}
static var _tex := {}


static func on() -> bool:
	if _on < 0:
		_on = 1 if Sprites.have("ui/button_blue.png") and Sprites.have("ui/paper_special.png") else 0
	return _on == 1


static func _image(file: String) -> Image:
	var t := load(Sprites.TS + "ui/" + file) as Texture2D
	var img := t.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## The stretches of columns (or rows) that hold any opaque pixel, as [start, end) pairs.
static func _runs(img: Image, columns: bool, area: Rect2i) -> Array:
	var out: Array = []
	var start := -1
	var n := area.size.x if columns else area.size.y
	var m := area.size.y if columns else area.size.x
	for i in n + 1:
		var any := false
		if i < n:
			for j in m:
				var p := Vector2i(area.position.x + i, area.position.y + j) if columns else Vector2i(area.position.x + j, area.position.y + i)
				if img.get_pixelv(p).a > 0.02:
					any = true
					break
		if any and start < 0:
			start = i
		elif not any and start >= 0:
			out.append([start, i])
			start = -1
	return out


## A stretchable box from a sheet. l, t, r, b are how many pixels of each outer piece to keep as
## the fixed border (0 keeps the whole piece). area picks one box out of a sheet that holds several.
## rows is false for a sheet that only stretches sideways (ribbons, bars).
static func box(file: String, l: int, t: int, r: int, b: int, area := Rect2i(), rows := true, scale := 1.0) -> StyleBoxTexture:
	var key := "%s|%d|%d|%d|%d|%s|%s|%s" % [file, l, t, r, b, area, rows, scale]
	if _boxes.has(key):
		return _boxes[key].duplicate()
	var img := _image(file)
	if area.size == Vector2i.ZERO:
		area = Rect2i(Vector2i.ZERO, img.get_size())
	var cx := _runs(img, true, area)
	var cy := _runs(img, false, area)
	if cx.size() < 3 or (rows and cy.size() < 3) or cy.is_empty():
		push_warning("TsUi: %s does not slice into three pieces" % file)
		return StyleBoxTexture.new()
	# Source spans: [start, length] for the left, middle and right pieces, then top, middle, bottom.
	var lw: int = cx[0][1] - cx[0][0] if l <= 0 else mini(l, cx[0][1] - cx[0][0])
	var rw: int = cx[-1][1] - cx[-1][0] if r <= 0 else mini(r, cx[-1][1] - cx[-1][0])
	var xs := [[cx[0][0], lw], [cx[1][0], cx[1][1] - cx[1][0]], [cx[-1][1] - rw, rw]]
	var ys: Array
	if rows:
		var th: int = cy[0][1] - cy[0][0] if t <= 0 else mini(t, cy[0][1] - cy[0][0])
		var bh: int = cy[-1][1] - cy[-1][0] if b <= 0 else mini(b, cy[-1][1] - cy[-1][0])
		ys = [[cy[0][0], th], [cy[1][0], cy[1][1] - cy[1][0]], [cy[-1][1] - bh, bh]]
	else:
		ys = [[cy[0][0], cy[-1][1] - cy[0][0]]]
	var w: int = xs[0][1] + xs[1][1] + xs[2][1]
	var h := 0
	for y in ys:
		h += int(y[1])
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var dy := 0
	for y in ys:
		var dx := 0
		for x in xs:
			out.blit_rect(img, Rect2i(area.position.x + int(x[0]), area.position.y + int(y[0]), int(x[1]), int(y[1])), Vector2i(dx, dy))
			dx += int(x[1])
		dy += int(y[1])
	if scale != 1.0:
		out.resize(maxi(1, int(round(w * scale))), maxi(1, int(round(h * scale))), Image.INTERPOLATE_BILINEAR)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(out)
	sb.texture_margin_left = xs[0][1] * scale
	sb.texture_margin_right = xs[2][1] * scale
	if rows:
		sb.texture_margin_top = ys[0][1] * scale
		sb.texture_margin_bottom = ys[2][1] * scale
	_boxes[key] = sb
	return sb.duplicate()


## One picture from the UI folder (the coin, the pointer).
static func tex(file: String) -> Texture2D:
	if not _tex.has(file):
		_tex[file] = (load(Sprites.TS + "ui/" + file) as Texture2D) if Sprites.have("ui/" + file) else null
	return _tex[file]


## An ordinary button: the blue one, or the red one for the main action of a screen.
## state is "normal", "hover", "pressed" or "disabled".
static func button(state: String, red := false, pad := 12) -> StyleBoxTexture:
	var colour := "red" if red else "blue"
	# A button that cannot be pressed is drawn as the dull pressed-in blue one.
	var down := state == "pressed" or state == "disabled"
	if state == "disabled":
		colour = "blue"
	var sb := box("button_%s%s.png" % [colour, "_pressed" if down else ""], 16, 14 if not down else 12, 16, 20 if not down else 14)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	# The unpressed button stands on a lip; pressed, the face drops onto it.
	sb.content_margin_top = 8.0 if down else 4.0
	sb.content_margin_bottom = 8.0 if down else 12.0
	if state == "hover":
		sb.modulate_color = Color(1.12, 1.12, 1.12)
	elif state == "disabled":
		sb.modulate_color = Color(0.72, 0.72, 0.78, 0.8)
	return sb


## A shop card: a quiet slate box that turns into the bright button when it is the one selected.
static func card(state: String) -> StyleBoxTexture:
	var sel := state == "pressed"
	var sb := box("button_blue%s.png" % ("" if sel else "_pressed"), 16, 12, 16, 14 if not sel else 20)
	if sel:
		# The bright button stands on a lip the quiet one does not have. The lip hangs below the
		# card's own box, so the face, and the words on it, stay exactly where they were.
		sb.expand_margin_bottom = 6.0
	if state == "hover":
		sb.modulate_color = Color(1.15, 1.15, 1.15)
	return sb


## The wooden frame alone, laid over the edge of the battlefield and spilling out around it.
static func wood_frame() -> StyleBoxTexture:
	var sb := wood()
	sb.draw_center = false
	sb.expand_margin_left = 18.0
	sb.expand_margin_right = 18.0
	sb.expand_margin_top = 14.0
	sb.expand_margin_bottom = 24.0
	return sb


## The dark sheet with gold corners, for panels that hold light text.
static func panel() -> StyleBoxTexture:
	var sb := box("paper_special.png", 30, 30, 30, 30)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	# The content may sit closer to the edge than the corner ornaments are wide.
	for side in ["left", "right", "top", "bottom"]:
		sb.set("content_margin_" + side, 10.0)
	return sb


## The wooden table. Its corner pieces carry the metal brackets, which are taller than the plank
## rim, so the pieces are used whole and scaled down (cutting them to the rim sliced the brackets).
## At WOOD scale the rim is about 9 pixels at the sides and top and 15 at the bottom.
const WOOD := 0.42


static func wood() -> StyleBoxTexture:
	var sb := box("wood.png", 0, 0, 0, 0, Rect2i(), true, WOOD)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return sb


## A ribbon that stretches sideways. row picks the colour: 0 blue, 1 red, 2 yellow, 3 purple, 4 black.
static func ribbon(row := 0, scale := 0.6) -> StyleBoxTexture:
	var sb := box("ribbons_small.png", 0, 0, 0, 0, Rect2i(0, row * 128, 320, 64), false, scale)
	sb.content_margin_left = 62.0 * scale + 4.0
	sb.content_margin_right = 62.0 * scale + 4.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 10.0
	return sb


## A picture from the UI folder with its colours replaced: each pixel's brightness picks a colour
## from ramp (darkest first), so the shading and the dark outline survive. Used to turn the pack's
## green arrow into the gold of the help book.
static func recolour(file: String, ramp: Array) -> Texture2D:
	var key := "re|" + file
	if not _tex.has(key):
		if not Sprites.have("ui/" + file):
			_tex[key] = null
		else:
			var img := _image(file)
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					if c.a <= 0.0:
						continue
					var v := clampf(c.get_luminance(), 0.0, 0.999) * float(ramp.size() - 1)
					var i := int(v)
					var out: Color = ramp[i].lerp(ramp[i + 1], v - float(i))
					out.a = c.a
					img.set_pixel(x, y, out)
			_tex[key] = ImageTexture.create_from_image(img)
	return _tex[key]


## The pack's arrow in the help book's gold. Points right.
static func gold_arrow() -> Texture2D:
	return recolour("arrow.png", [Color("2a1c0c"), Color("8a5f1e"), Color("d9a53a"), Color("f4c64b"), Color("fff0b8")])


## The sword, as a button that stretches sideways: hilt on the left, the words on the blade.
## row picks the hilt colour: 0 blue, 1 red, 2 yellow, 3 purple, 4 black.
static func sword(state: String, row := 0, scale := 0.5) -> StyleBoxTexture:
	var sb := box("swords.png", 0, 0, 0, 0, Rect2i(0, row * 128, 448, 128), false, scale)
	sb.content_margin_left = 105.0 * scale + 2.0
	sb.content_margin_right = 92.0 * scale * 0.7
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	if state == "hover":
		sb.modulate_color = Color(1.12, 1.12, 1.12)
	elif state == "pressed":
		sb.modulate_color = Color(0.82, 0.82, 0.86)
	elif state == "disabled":
		sb.modulate_color = Color(0.62, 0.62, 0.68, 0.7)
	return sb


## The frame of a health bar, sized so its slot is slot_h pixels tall. Returns [stylebox, the
## border above the slot, the border beside it, the frame's full height].
## The frame may be squashed: side is the scale of its end caps, set apart from its height.
static func bar_frame(slot_h: float, side := 0.0) -> Array:
	var key := "bar|%s|%s" % [slot_h, side]
	if not _boxes.has(key):
		# In the sheet the frame is 51 pixels tall with a 20 pixel slot 15 pixels down, 11 in from the side.
		var k := slot_h / 20.0
		var ks := side if side > 0.0 else k
		_boxes[key] = [box("bar_big.png", 0, 0, 0, 0, Rect2i(), false, ks), 15.0 * k, 11.0 * ks, 51.0 * k]
	return _boxes[key]


## The thin bar's frame, for mana, sized so its slot is slot_h pixels tall. Returns the same four
## values as bar_frame.
static func thin_frame(slot_h: float, side := 0.0) -> Array:
	var key := "thin|%s|%s" % [slot_h, side]
	if not _boxes.has(key):
		# In the sheet the frame is 19 pixels tall with a 6 pixel slot 8 pixels down, 10 in from the side.
		var k := slot_h / 6.0
		var ks := side if side > 0.0 else k
		_boxes[key] = [box("bar_small.png", 0, 0, 0, 0, Rect2i(), false, ks), 8.0 * k, 10.0 * ks, 19.0 * k]
	return _boxes[key]


## The folded paper banner, small, as the backing of the gold badge.
static func banner(scale := 0.36) -> StyleBoxTexture:
	var sb := box("banner.png", 0, 0, 0, 0, Rect2i(), true, scale)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	# The paper itself starts well inside the left edge (the fold) and ends above the bottom curl.
	# Even room either side of the words, measured from the paper's own edges (the fold on the
	# left stands a few pixels outside the sheet).
	sb.content_margin_left = 100.0 * scale * 0.55
	sb.content_margin_right = 84.0 * scale * 0.42
	sb.content_margin_top = 68.0 * scale * 0.42
	sb.content_margin_bottom = 111.0 * scale * 0.62
	return sb


## A slip of the pale paper, for a small figure with a caption (attempts, best clear).
static func slip(scale := 0.5) -> StyleBoxTexture:
	# The whole of each torn-edged piece, scaled down: cutting the pieces down left seams.
	var sb := box("paper.png", 0, 0, 0, 0, Rect2i(), true, scale)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 6.0
	return sb


## A small ribbon with pointed ends, for a section heading. row picks the colour as in ribbon().
static func tag(row := 0, scale := 0.42) -> StyleBoxTexture:
	var sb := box("ribbons_small.png", 0, 0, 0, 0, Rect2i(0, row * 128 + 64, 320, 64), false, scale)
	sb.content_margin_left = 62.0 * scale * 0.6
	sb.content_margin_right = 62.0 * scale * 0.6
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 4.0
	return sb


## The wooden table filled in, as the backing that holds one group of cards together.
static func tray() -> StyleBoxTexture:
	var sb := wood()
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 16.0
	return sb
