class_name Book
extends PanelContainer
## The field guide on the right of the play screen: a leather book with a contents page
## and one page per topic. Choosing a chapter turns the page; the arrow at the bottom
## right turns back to the contents.

## Ink on paper by default. With the art pack the page is its dark sheet with gold corners, and
## the inks turn light to suit (set in _ready, before anything is drawn).
static var INK := Color("3b2a1a")
static var HEAD := Color("7a2a1a")
static var FADED := Color("7d6848")
static var PAPER := Color("ead9b5")
static var RULE := Color("b89b6a")
const NUMERALS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"]
const CHAPTERS := [
	["today", "Today's Enemy", "Who you face, the ground you fight on, and your record."],
	["units", "Units", "The four soldiers you can hire."],
	["abilities", "Abilities", "What every unit casts at full mana."],
	["stats", "Stats", "What each number does in a fight."],
	["enemies", "Enemies", "Everything that may come at you."],
	["terrain", "Terrain", "Water, barriers and rocks."],
	["items", "Items", "Potions and augments your units can carry."],
	["elements", "Elements", "Arcane, fire, ice and what they do."],
	["how", "How to Play", "Placing, merging and winning."],
]
const STATS := [
	["Health", "Damage a unit can take before it falls."],
	["Attack (AD)", "Attack damage: the physical damage of one basic attack, before the target's defence. Abilities are a multiple of it, written like 70% AD."],
	["Magic damage (MD)", "What the mage has in place of attack damage: the magic damage of one bolt, before the target's magic resist. Its ability is a multiple of it, written like 300% MD. Magic cannot pass a magic barrier, and it turns to fire or ice when the unit carries that augment."],
	["Attack speed", "Basic attacks per second."],
	["Defence", "Reduces physical damage. 100 defence halves it: damage is multiplied by 100 / (100 + defence)."],
	["Magic resist", "The same as defence, against magic damage such as the mage's bolts and Meteor."],
	["Mana", "How much mana the unit needs to cast its ability."],
	["Mana per second", "Mana gained each second while the unit has an enemy to fight. Ranged units have it; melee units have none."],
	["Mana from fighting", "Melee units earn a flat amount of mana for each basic attack they make and each hit they take. Ranged units earn a little for each basic attack on top of their mana per second. Abilities never generate mana for the unit using them, and a spinning fighter gains none until the spin ends."],
	["Range", "How far a unit can attack, in squares. Melee units must stand next to their target."],
	["Move speed", "Squares walked per second."],
	["Melee slots", "Melee attackers stand in slots around their target: its four sides and four corners, so eight small attackers can surround one unit. Big attackers need more room, so fewer of them fit. One attacker per slot. A slot is closed when one of the target's own side stands there, or rocks, water or the edge of the field. So tanks stacked in a wall show only their fronts, tanks in a V show more, and tanks standing apart can be surrounded. Attackers with no slot go looking for someone else."],
	["Cost", "Gold to hire one. A 2-star unit is three copies merged: triple health, triple attack, and its ability hits three times as hard."],
]

var day: Dictionary = {}
var standings := "":
	set(v):
		standings = v
		if page == "today" and body != null:
			_render()
var page := "index"

var holder: Control
var sheet: PanelContainer
var title: Label
var body: VBoxContainer
## Which Stats entry explains each stat, and the entries on the page now, by heading.
const STAT_ENTRY := {"hp": "Health", "atk": "Attack (AD)", "md": "Magic damage (MD)", "aspd": "Attack speed", "def": "Defence", "mr": "Magic resist",
	"mana": "Mana", "mgen": "Mana per second", "range": "Range", "speed": "Move speed", "cost": "Cost"}
var _marks := {}
var scroll: ScrollContainer
var back: Button
var folio: Label
var serif: SystemFont
var _tw: Tween
## The book starts closed: just its spine at the edge of the screen. Clicking the spine opens it.
var collapsed := true
var spine: Button
var _leather: StyleBoxFlat
var _hot := false
## Width of the strip on the left of the open book that closes it when clicked.
const TAB := 30.0


func _ready() -> void:
	custom_minimum_size = Vector2(300, 0)
	if TsUi.on():
		INK = Color("ece6d8")
		HEAD = Color("f4c64b")
		FADED = Color("d8d2c2")
		RULE = Color("8a7a4a")
	var leather := StyleBoxFlat.new()
	leather.bg_color = Color("4a2f1c")
	leather.border_color = Color("2a190d")
	leather.set_border_width_all(3)
	leather.border_width_left = 12
	leather.set_corner_radius_all(10)
	leather.content_margin_left = 8
	leather.content_margin_right = 10
	leather.content_margin_top = 10
	leather.content_margin_bottom = 10
	add_theme_stylebox_override("panel", leather)
	_leather = leather
	mouse_exited.connect(func():
		_hot = false
		queue_redraw())

	serif = SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Palatino", "Book Antiqua", "Times New Roman", "serif"])

	# The sheet sits in a plain Control, not a container, so its turn animation is not reset by layout.
	holder = Control.new()
	holder.clip_contents = true
	add_child(holder)
	spine = Button.new()
	# With the art pack the spine carries only its gold arrow; without it, the word and a drawn arrow.
	spine.text = "" if TsUi.gold_arrow() != null else "h\ne\nl\np"
	spine.tooltip_text = "Open the help book: units, abilities, stats, enemies, terrain and how to play."
	# A solid arrow to the right of the word, level with its middle. The open book shows the same arrow hollow, with a chevron in front.
	spine.draw.connect(func():
		var art := TsUi.gold_arrow()
		if art != null:
			var px := 34.0
			spine.draw_texture_rect(art, Rect2(spine.size / 2.0 - Vector2(px, px) / 2.0, Vector2(px, px)), false, Color(1.25, 1.25, 1.25) if spine.is_hovered() else Color.WHITE)
			return
		var m := Vector2(spine.size.x / 2.0 + 15.0, spine.size.y / 2.0)
		_soft_line(spine, PackedVector2Array([m + Vector2(-3, -7), m + Vector2(3, 0), m + Vector2(-3, 7), m + Vector2(-3, -7)]), 5.0, true, Color("f4c64b") if spine.is_hovered() else Color("e3c98a")))
	spine.flat = true
	spine.add_theme_font_override("font", serif)
	spine.add_theme_font_size_override("font_size", 17)
	for k in ["font_color", "font_focus_color"]:
		spine.add_theme_color_override(k, Color("e3c98a"))
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		spine.add_theme_color_override(k, Color("f4c64b"))
	spine.pressed.connect(set_collapsed.bind(false))
	add_child(spine)
	sheet = PanelContainer.new()
	holder.add_child(sheet)
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.border_color = Color("c7ae7e")
	paper.set_border_width_all(2)
	paper.border_width_left = 5
	paper.set_corner_radius_all(4)
	paper.content_margin_left = 20
	paper.content_margin_right = 16
	paper.content_margin_top = 14
	paper.content_margin_bottom = 10
	sheet.add_theme_stylebox_override("panel", paper)
	if TsUi.on():
		var dark := TsUi.panel()
		dark.content_margin_left = 22
		dark.content_margin_right = 18
		dark.content_margin_top = 18
		dark.content_margin_bottom = 14
		sheet.add_theme_stylebox_override("panel", dark)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	sheet.add_child(v)
	title = _text("", 24, HEAD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	v.add_child(_rule())
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	v.add_child(_rule())
	var foot := HBoxContainer.new()
	v.add_child(foot)
	var shut := Button.new()
	shut.flat = true
	shut.text = "Close"
	shut.tooltip_text = "Close the book"
	shut.add_theme_font_override("font", serif)
	shut.add_theme_font_size_override("font_size", 14)
	for k in ["font_color", "font_focus_color"]:
		shut.add_theme_color_override(k, INK)
	for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		shut.add_theme_color_override(k, HEAD)
	shut.pressed.connect(set_collapsed.bind(true))
	foot.add_child(shut)
	folio = _text("", 13, FADED)
	folio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(folio)
	back = Button.new()
	back.flat = true
	back.icon = Sprites.return_arrow()
	back.expand_icon = true
	back.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	back.custom_minimum_size = Vector2(44, 36)
	back.tooltip_text = "Back to the contents"
	for k in ["icon_normal_color", "icon_focus_color"]:
		back.add_theme_color_override(k, INK)
	for k in ["icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color"]:
		back.add_theme_color_override(k, HEAD)
	back.pressed.connect(open.bind("index"))
	foot.add_child(back)
	_render()
	set_collapsed(not bool(Store.data.profile.get("book_open", false)))


## Closed, the book is only its spine and the battlefield gets the room. The choice is remembered.
func set_collapsed(c: bool) -> void:
	collapsed = c
	holder.visible = not c
	spine.visible = c
	custom_minimum_size = Vector2(58 if c else 322, 0)
	_leather.content_margin_left = 8.0 if c else TAB
	# Closed, with the art pack, the spine is a quiet strip of the same dark sheet as the open
	# page, with its gold corners, carrying the gold arrow. (The wooden table was tried here: its
	# planks repeating down a tall thin strip looked far too busy.)
	if TsUi.on():
		var strip := TsUi.panel()
		strip.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		strip.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
		for side in ["left", "right", "top", "bottom"]:
			strip.set("content_margin_" + side, 4.0)
		add_theme_stylebox_override("panel", strip if c else _leather)
	queue_redraw()
	if bool(Store.data.profile.get("book_open", false)) == c:
		Store.data.profile["book_open"] = not c
		Store.save()


## A wide arrowhead pointing right, centred on m.
func _arrow(m: Vector2) -> PackedVector2Array:
	return PackedVector2Array([m + Vector2(-7, -13), m + Vector2(7, 0), m + Vector2(-7, 13)])


## A line with rounded corners and ends: the strokes plus a dot on every point. With fill, a closed
## outline is filled in too, which gives a solid shape with rounded corners.
func _soft_line(on: CanvasItem, pts: PackedVector2Array, width: float, fill: bool, col: Color) -> void:
	if fill:
		on.draw_colored_polygon(pts.slice(0, pts.size() - 1), col)
	on.draw_polyline(pts, col, width, true)
	for p in pts:
		on.draw_circle(p, width / 2.0, col)


## Open, the leather strip on the left carries a hollow arrow with a chevron in front: click to close.
func _draw() -> void:
	if collapsed:
		return
	var col := Color("f4c64b") if _hot else Color("e3c98a")
	var m := Vector2(TAB / 2.0 - 4.0, size.y / 2.0)
	var art := TsUi.gold_arrow()
	if art != null:
		# The same gold arrow as on the closed spine: here it sends the book back to the edge.
		draw_texture_rect(art, Rect2(Vector2(TAB / 2.0 - 15.0, size.y / 2.0 - 15.0), Vector2(30, 30)), false, Color(1.25, 1.25, 1.25) if _hot else Color.WHITE)
		return
	var a := _arrow(m)
	a.append(a[0])
	_soft_line(self, a, 2.5, false, col)
	_soft_line(self, PackedVector2Array([m + Vector2(3, -13), m + Vector2(15, 0), m + Vector2(3, 13)]), 2.5, false, col)


func _gui_input(e: InputEvent) -> void:
	if collapsed:
		return
	if e is InputEventMouseMotion:
		var hot: bool = e.position.x < TAB
		if hot != _hot:
			_hot = hot
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hot else Control.CURSOR_ARROW
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and e.position.x < TAB:
		_hot = false
		mouse_default_cursor_shape = Control.CURSOR_ARROW
		set_collapsed(true)


func set_day(d: Dictionary) -> void:
	day = d
	if body != null:
		_render()


## Turn to a page: the sheet folds shut toward the spine, the content changes, and it opens again.
func open(p: String) -> void:
	if p == page:
		return
	if _tw != null:
		_tw.kill()
	sheet.pivot_offset = Vector2(0, sheet.size.y / 2.0)
	_tw = create_tween()
	_tw.tween_property(sheet, "scale:x", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tw.parallel().tween_property(sheet, "modulate", Color(0.7, 0.64, 0.52), 0.16)
	_tw.tween_callback(func():
		page = p
		_render())
	_tw.tween_property(sheet, "scale:x", 1.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tw.parallel().tween_property(sheet, "modulate", Color.WHITE, 0.2)


func _text(t: String, font_size: int, col: Color, wrap: bool = false) -> Label:
	var l := UI.label(t, font_size, col, wrap)
	l.add_theme_font_override("font", serif)
	return l


func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = RULE
	r.custom_minimum_size = Vector2(0, 2)
	return r


func _entry(pic: Control, heading: String, text: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	if pic != null:
		pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(pic)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.add_child(_text(heading, 16, HEAD, true))
	v.add_child(_text(text, 13, INK, true))
	h.add_child(v)
	body.add_child(h)


func _swatch(col: Color) -> ColorRect:
	var s := ColorRect.new()
	s.color = col
	s.custom_minimum_size = Vector2(36, 36)
	return s


## Ability icons are drawn for a dark board, so on the page they sit on an ink tile.
func _ability_pic(type: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("241a12")
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(4)
	p.add_theme_stylebox_override("panel", sb)
	var t := TextureRect.new()
	t.texture = Sprites.ability_tex(type)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(30, 30)
	p.add_child(t)
	return p


func _type_of(d: Dictionary) -> String:
	for t in Sim.defs:
		if Sim.defs[t] == d:
			return t
	return "tank"


func _stat_line(d: Dictionary) -> String:
	return "Health %d · Attack %d · %s attacks a second\nDefence %d · Magic resist %d · %s\nMana %d: %s" % [int(d.hp), int(d.atk), str(snappedf(float(d.aspd), 0.01)), int(d.def), int(d.mr),
		("Range %s" % str(snappedf(float(d.range), 0.1))) if float(d.range) > 0.0 else "Melee", int(d.mana), Sim.mana_note(_type_of(d))]


## Open the book at the Stats chapter and point out one stat. key is the stat's short name ("atk", "hp"...).
## Returns false when the book has no entry for it.
func open_stat(key: String) -> bool:
	if not STAT_ENTRY.has(key):
		return false
	set_collapsed(false)
	if _tw != null:
		_tw.kill()
		sheet.scale.x = 1.0
		sheet.modulate = Color.WHITE
	page = "stats"
	_render()
	var e: Control = _marks.get(STAT_ENTRY[key])
	if e == null:
		return false
	# Wait for the page to lay itself out before scrolling to the entry, then flash it.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(e):
		return true
	scroll.ensure_control_visible(e)
	e.modulate = Color(0.75, 0.35, 0.1)
	create_tween().tween_property(e, "modulate", Color.WHITE, 1.4)
	return true


func _render() -> void:
	UI.clear(body)
	_marks = {}
	scroll.scroll_vertical = 0
	back.visible = page != "index"
	var idx := 0
	for i in CHAPTERS.size():
		if CHAPTERS[i][0] == page:
			idx = i + 1
			title.text = CHAPTERS[i][1]
	folio.text = "" if idx == 0 else "Chapter %s" % NUMERALS[idx - 1]
	match page:
		"index":
			title.text = "Field Guide"
			body.add_child(_text("A commander's handbook. Choose a chapter.", 13, FADED, true))
			for i in CHAPTERS.size():
				var b := Button.new()
				b.flat = true
				b.alignment = HORIZONTAL_ALIGNMENT_LEFT
				b.text = "%s.   %s" % [NUMERALS[i], CHAPTERS[i][1]]
				b.tooltip_text = CHAPTERS[i][2]
				b.add_theme_font_override("font", serif)
				b.add_theme_font_size_override("font_size", 19)
				for k in ["font_color", "font_focus_color"]:
					b.add_theme_color_override(k, INK)
				for k in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
					b.add_theme_color_override(k, HEAD)
				b.pressed.connect(open.bind(CHAPTERS[i][0]))
				var v := VBoxContainer.new()
				v.add_theme_constant_override("separation", 0)
				v.add_child(b)
				var sub := _text("        " + CHAPTERS[i][2], 12, FADED, true)
				v.add_child(sub)
				body.add_child(v)
		"today":
			if day.is_empty():
				return
			body.add_child(_text("%s. %s" % [day.name, day.blurb], 13, INK, true))
			var counts := {}
			for e in day.enemies:
				counts[e.t] = int(counts.get(e.t, 0)) + 1
			for t in counts:
				var d: Dictionary = Sim.defs[t]
				_entry(UI.icon(t, 36), "%d x %s" % [counts[t], d.name], "%s\n%s\n%s: %s" % [d.about, _stat_line(d), d.ability, Sim.ability_desc(t, 1.0)])
			var tc := {}
			for t in day.get("terrain", []):
				tc[t.k] = int(tc.get(t.k, 0)) + 1
			for k in tc:
				_entry(_swatch(Sim.TERRAIN[k].color), "%d x %s" % [tc[k], Sim.TERRAIN[k].name], str(Sim.TERRAIN[k].about))
			body.add_child(_rule())
			_entry(null, "Leaderboard", standings)
		"units":
			for t in Sim.PLAYER_TYPES:
				var d: Dictionary = Sim.defs[t]
				_entry(UI.icon(t, 36), "%s · %d gold" % [d.name, int(d.cost)], "%s\n%s\nCasts %s." % [d.about, _stat_line(d), d.ability])
		"abilities":
			body.add_child(_text("A unit's mana fills while it fights: melee units from attacking and being hit, ranged units over time and from attacking. At full mana it casts, and the icon appears above its head. Abilities themselves generate no mana: only basic attacks and, for melee units, hits taken.", 13, FADED, true))
			for t in Sim.PLAYER_TYPES + Sim.FOE_TYPES:
				var d: Dictionary = Sim.defs[t]
				_entry(_ability_pic(t), "%s (%s)" % [d.ability, d.name], "%s Needs %d mana (%s)." % [Sim.ability_desc(t, 1.0), int(d.mana), Sim.mana_note(t)])
		"stats":
			for row in STATS:
				_entry(null, row[0], row[1])
				_marks[row[0]] = body.get_child(body.get_child_count() - 1)
		"enemies":
			for t in Sim.FOE_TYPES:
				var d: Dictionary = Sim.defs[t]
				_entry(UI.icon(t, 36), str(d.name), "%s\n%s\nCasts %s." % [d.about, _stat_line(d), d.ability])
		"terrain":
			body.add_child(_text("Every generated day has a few squares of terrain between the two armies, usually of one kind.", 13, FADED, true))
			for k in Sim.TERRAIN:
				_entry(_swatch(Sim.TERRAIN[k].color), str(Sim.TERRAIN[k].name), str(Sim.TERRAIN[k].about))
		"items":
			body.add_child(_text("Pick an item from the list on the left, then click one of your units. Each unit carries one potion, shown under it on the board. Click the unit again with the same potion picked to take it back.", 13, FADED, true))
			for k in Sim.ITEMS:
				var p := _ability_pic("tank")
				(p.get_child(0) as TextureRect).texture = Sprites.item_tex(k)
				_entry(p, "%s · %d gold" % [Sim.ITEMS[k].name, Sim.item_cost(k)], Sim.item_about(k))
		"elements":
			_entry(null, "Arcane", "The mage's own element. Arcane bolts and Meteor are magic damage, reduced by magic resist and not by defence. They glow violet.")
			_entry(null, "Fire", "A unit carrying the Fire augment glows red and its attacks and abilities turn to fire. Everything it hits starts to burn.")
			_entry(null, "Burn", "A burning unit loses %s%% of its max health every second for %s seconds, through defence and shields. Being hit again restarts the clock; it never stacks." % [Sim._n(Sim.ev("burn", "pct")), Sim._n(Sim.ev("burn", "secs"))])
			_entry(null, "Ice", "A unit carrying the Ice augment glows pale blue and its attacks and abilities turn to ice. Everything it hits is chilled.")
			_entry(null, "Chilled", "A chilled unit moves and attacks %s%% slower for %s seconds and turns frosty blue. Being hit again restarts the clock." % [Sim._n(Sim.ev("chill", "pct")), Sim._n(Sim.ev("chill", "secs"))])
			_entry(null, "Fire and bombers", "A bomber that burns for %s seconds without a break explodes where it stands, and its blast hurts its own side too." % Sim._n(Sim.ev("burn", "detonate")))
		"how":
			_entry(null, "Hire and place", "Pick a unit on the left, then click a square in the blue zone. Drag a placed unit to move it, or onto another to swap them. Click one to select it, to merge or split it, or to see its stats. Right click sells it.")
			_entry(null, "Merge", "Own three of the same unit? Select one and press Merge to fuse them into a 2-star. Split undoes it. Three bodies or one strong one is your call.")
			_entry(null, "Fight", "Press Start and watch. Kill every enemy within 45 seconds to win. The same army in the same squares always fights the same way, so adjust and try again.")
			_entry(null, "Score", "Fewest attempts to a first win ranks highest, then the fastest clear. A new enemy arrives at midnight.")
