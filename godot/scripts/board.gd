class_name Board
extends Control
## The battlefield. Draws the grid, owns the unit views, turns sim events into tweens and effects.

## The grid does not fill the whole board: a strip is left above it for health bars and stars on the
## top row, and a deeper one below it for the item carried by a unit on the bottom row.
const PAD_T := 0.5
const PAD_B := 0.85
const ASPECT := float(Sim.COLS) / (Sim.ROWS + PAD_T + PAD_B)

signal cell_clicked(c: int, r: int)
signal cell_right_clicked(c: int, r: int)
signal cell_dragged(c0: int, r0: int, c1: int, r1: int)

var cell := 48.0
var editor := false
var pick := Vector2i(-1, -1)
## Squares holding units that could be merged right now.
var hints: Array = []
## Shown on the battlefield while placing units; fades out when the fight starts.
var gold_text := "":
	set(v):
		gold_text = v
		_sync_gold()
## Gold left to spend and the day's total, shown as "X (coin) of Y (coin)". A total below zero
## means the gold is not known yet, and gold_text is shown instead.
var gold_left := 0
var gold_total := -1
var _gold: PanelContainer
var _g_left: Label
var _g_of: Label
var _g_total: Label
var _g_coins: Array = []
## The number on show while it counts toward gold_left.
var _g_shown := 0
var _g_count: Tween
var _gold_host: Control
## Dragging a unit while placing: where the press began, the view being carried, the square under the pointer.
var _setup_views := {}
var _press := Vector2i(-1, -1)
var _press_pos := Vector2.ZERO
var _dragging := false
var _drag_view: UnitView = null
var _hover := Vector2i(-1, -1)
## What a click would place: a unit type or an item, shown half see-through under the pointer.
var _ghost_unit := ""
var _ghost_item := ""
var _ghost: Node2D
var _ghost_made := ""
var _mouse_in := false
var _mouse_pos := Vector2.ZERO
var _gold_tw: Tween = null
var sim: Sim = null
var _views: Array = []
var _layer: Node2D
var _fx: Array = []
var _army: Array = []
var _enemies: Array = []
var _terrain: Array = []
var _pops := 0


var _foam_t := 0.0
## True while the battle is still being fetched or its gold worked out. A coin turns over in the
## middle of the enemy's half, where the enemy will stand: no words, and it goes when they arrive.
var waiting := false:
	set(v):
		if waiting != v:
			waiting = v
			_wait_t = 0.0
			_place_wait()
			queue_redraw()
var _wait_coin: TextureRect
var _wait_t := 0.0
## Set when scenery is drawn behind the battlefield: the strips above and below the grid then
## show it instead of a dark fill.
var see_through := false

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer = Node2D.new()
	add_child(_layer)
	_ghost = Node2D.new()
	_ghost.z_index = 40
	_ghost.modulate.a = 0.5
	_ghost.hide()
	add_child(_ghost)
	mouse_exited.connect(func():
		_mouse_in = false
		_place_ghost())
	# The gold badge: what is left, a coin, "of", the total, a coin. With the art pack it sits on
	# the folded paper banner in dark ink; without it, on a plain dark box in gold.
	_gold = PanelContainer.new()
	_gold.z_index = 50
	_gold.position = Vector2(10, 10)
	_gold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paper := TsUi.on() and TsUi.tex("banner.png") != null
	var ink := Color("3b2a1a") if paper else Color("f4c64b")
	if paper:
		_gold.add_theme_stylebox_override("panel", TsUi.banner())
	else:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.07, 0.11, 0.86)
		sb.set_corner_radius_all(8)
		sb.border_width_left = 5
		sb.border_color = Color("f4c64b")
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 2
		sb.content_margin_bottom = 2
		_gold.add_theme_stylebox_override("panel", sb)
	var row := HBoxContainer.new()
	# Each number hugs its coin; the word between the two pairs gets even room on both sides.
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold.add_child(row)
	_g_left = UI.label("", 18, ink)
	_g_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_g_of = UI.label("", 14, ink)
	_g_total = UI.label("", 18, ink)
	row.add_child(_g_left)
	for l in [_g_of, _g_total]:
		var coin := UI.coin(18)
		if coin != null:
			_g_coins.append(coin)
			row.add_child(coin)
		row.add_child(l)
	# The last coin follows the total.
	if _g_coins.size() == 2:
		row.move_child(_g_coins[1], row.get_child_count() - 1)
	add_child(_gold)
	_gold.hide()
	var coin_tex := TsUi.tex("coin.png")
	if coin_tex != null:
		_wait_coin = TextureRect.new()
		_wait_coin.texture = coin_tex
		_wait_coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_wait_coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wait_coin.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_wait_coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wait_coin.z_index = 30
		_wait_coin.hide()
		add_child(_wait_coin)
	resized.connect(_relayout)
	_relayout()


## Where the waiting coin turns: the middle of the enemy's half of the field.
func _wait_at() -> Vector2:
	return Vector2(Sim.COLS * 0.75, PAD_T + Sim.ROWS * 0.5) * cell


func _place_wait() -> void:
	if _wait_coin == null:
		return
	_wait_coin.visible = waiting
	_wait_coin.size = Vector2(cell, cell) * 0.9
	_wait_coin.pivot_offset = _wait_coin.size / 2.0
	_wait_coin.position = _wait_at() - _wait_coin.size / 2.0
	_wait_coin.scale = Vector2.ONE


func _relayout() -> void:
	if size.x <= 0.0:
		return
	cell = size.x / Sim.COLS
	_layer.position = Vector2(0, PAD_T * cell)
	_place_wait()
	_sync_gold()
	if sim != null:
		for v: UnitView in _views:
			v.resize(cell)
		sync(true)
	else:
		_rebuild()


func _sync_gold() -> void:
	if _gold == null:
		return
	var known := gold_total >= 0
	for coin in _g_coins:
		coin.visible = known
	_g_total.visible = known
	_g_left.visible = known
	if known:
		_g_of.text = "  of  " if not _g_coins.is_empty() else " gold left of "
		_g_total.text = str(gold_total)
		_count_gold()
	else:
		_g_of.text = gold_text
	_gold.reset_size()
	# The badge sits in the strip under the grid, on the enemy side, where it covers no square and no item.
	# Bottom left, low in the strip so an item hanging under a bottom-row unit stays clear of it.
	# With the wooden frame on, the badge moves in from the corner the frame covers.
	var inset := 14.0 if TsUi.on() else 0.0
	_gold.position = Vector2(8.0 + inset, (PAD_T + Sim.ROWS + PAD_B) * cell - _gold.size.y - 4.0 - inset * 0.6)
	if _gold_host != null:
		# In the meadow's own bottom left corner, just inside the wooden frame.
		_gold.position = Vector2(44.0, _gold_host.size.y - _gold.size.y - 40.0)
	if sim == null and not editor and (gold_text != "" or gold_total >= 0):
		if _gold_tw != null:
			_gold_tw.kill()
			_gold_tw = null
		_gold.modulate.a = 1.0
		_gold.show()
	elif _gold.visible and _gold_tw == null:
		_gold_tw = _gold.create_tween()
		_gold_tw.tween_property(_gold, "modulate:a", 0.0, 0.3)
		_gold_tw.tween_callback(_gold.hide)


## Move the gold badge out of the battlefield into the space around it (the meadow), where it
## sits in that space's bottom left corner.
func host_gold(host: Control) -> void:
	_gold_host = host
	_gold.reparent(host)
	host.resized.connect(_sync_gold)
	_sync_gold()


## Run the number on show to gold_left through every value in between, each one popping in.
func _count_gold() -> void:
	if _g_count != null:
		_g_count.kill()
		_g_count = null
	if not _gold.visible or _g_shown == gold_left:
		# Nothing to animate from (the badge was hidden) or nothing changed.
		_g_shown = gold_left
		_g_left.text = str(_g_shown)
		_g_left.scale = Vector2.ONE
		return
	var steps := absi(gold_left - _g_shown)
	var dir := 1 if gold_left > _g_shown else -1
	var each := clampf(0.3 / float(steps), 0.035, 0.09)
	_g_count = create_tween()
	for i in steps:
		_g_count.tween_callback(func():
			_g_shown += dir
			_g_left.text = str(_g_shown)
			_g_left.pivot_offset = _g_left.size / 2.0
			_g_left.scale = Vector2(1.45, 1.45))
		_g_count.tween_property(_g_left, "scale", Vector2.ONE, each).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _clear() -> void:
	for c in _layer.get_children():
		_layer.remove_child(c)
		c.queue_free()
	_views = []
	_fx = []
	_setup_views = {}
	_dragging = false
	_drag_view = null


func _mk(type: String, team: int, star: int, x: float, y: float, show_bars: bool) -> UnitView:
	var v := UnitView.new()
	_layer.add_child(v)
	v.setup(type, team, star, cell, show_bars)
	v.position = Vector2(x, y) * cell
	v.z_index = int(y * 10.0)
	return v


func show_setup(army: Array, enemies: Array, picked: Vector2i, terrain: Array = []) -> void:
	sim = null
	_terrain = terrain
	_army = army
	_enemies = enemies
	pick = picked
	_sync_gold()
	_rebuild()


func _rebuild() -> void:
	_clear()
	for p in _army:
		var pv := _mk(str(p.t), 0, int(p.get("s", 1)), float(p.c) + 0.5, float(p.r) + 0.5, true)
		pv.show_num = true
		pv.item = str(p.get("i", ""))
		_setup_views[Vector2i(int(p.c), int(p.r))] = pv
	for e in _enemies:
		_mk(str(e.t), 1, 1, float(e.x), float(e.y), true).show_num = true
	queue_redraw()


func show_battle(s: Sim) -> void:
	_clear()
	sim = s
	pick = Vector2i(-1, -1)
	_sync_gold()
	for u: Sim.U in s.units:
		var bv := _mk(u.type, u.team, u.star, u.x, u.y, true)
		bv.item = u.item
		_views.append(bv)
	sync()


func sync(snap: bool = false) -> void:
	if sim == null:
		return
	for u: Sim.U in sim.units:
		var v: UnitView = _views[u.id]
		if u.hp > 0.0:
			var np := Vector2(u.x, u.y) * cell
			# Walking is read from the sim, not from pixel movement: the sim steps 20 times a second
			# while the screen redraws more often, so most frames show no movement at all.
			v.set_moving(sim.tick - u.walk <= 2)
			v.face(u.face_left)
			v.position = np if snap else v.position.lerp(np, 0.45)
			v.z_index = int(u.y * 10.0)
			v.mana = u.mana / u.maxmana if u.maxmana > 0.0 else 0.0
			v.shield = u.shield / u.mhp if sim.tick < u.shield_t else 0.0
			if u.fuse_t >= 0:
				# A lit bomber shows its fuse burning down in place of a mana bar.
				v.mana = clampf(1.0 - float(u.fuse_t - sim.tick) * Sim.DT / maxf(0.05, u.fuse), 0.0, 1.0)
			var f := u.hp / u.mhp
			if f > v.hp:
				v.hp = f
				if v.hp_lag < f:
					v.hp_lag = f
			elif f < v.hp - 0.0005:
				# Burn drains health without a hit event, so the bar follows the sim here.
				v.hp = f
				v.hp_lag = maxf(f, v.hp_lag - 0.01)
			v.set_burning(sim.tick < u.burn_t and u.burn_since >= 0)
			v.set_chilled(sim.tick < u.chill_t)
			# The spin stops with the battle, even if it had time left.
			v.set_spinning(sim.tick < u.whirl_t and sim.result == "", Sim.ev("whirl", "radius") * cell)
			if u.item == "mana":
				v.item_state = 1 if sim.tick < u.boost_t else 2
			elif u.item == "health":
				v.item_state = 0 if not u.item_used else (1 if sim.tick < u.regen_t else 2)
			v.queue_redraw()
	queue_redraw()


## Play back what the sim just did. Pass animate=false when skipping ahead.
func consume(animate: bool) -> void:
	if sim == null:
		return
	if animate:
		for e in sim.events:
			match e.e:
				"hit":
					var u: Sim.U = sim.units[e.id]
					var v: UnitView = _views[e.id]
					v.hit(Vector2(-1, 0) if u.team == 0 else Vector2(1, 0))
					Sfx.play("hit")
					v.set_hp(maxf(0.0, u.hp / u.mhp))
					if e.amt >= 1.0:
						_pop(str(int(round(e.amt))), v.position + Vector2(0, -cell * 0.5), Color("c9b6ff") if e.magic else Color("ece6d8"), 12)
				"item":
					_spawn_fx("heal", _views[e.id].position, cell * 2.4)
					Sfx.play("heal")
				"fuse":
					var fz: UnitView = _views[e.id]
					fz.cast_flash()
					fz._play("attack")
					Sfx.play("fuse")
					_pop("!", fz.position + Vector2(0, -cell * 0.9), Color("ff5a4a"), 22)
				"die":
					var dv: UnitView = _views[e.id]
					dv.die()
					Sfx.play("die")
					_spawn_fx("dead", dv.position, cell * 1.7)
					# When the skull has played out and the body is gone, a puff of dust is left.
					var gone_at: Vector2 = dv.position
					var skull: Array = Sprites.FX["dead"]
					var wait := (float(int(skull[2]) * int(skull[3])) / float(skull[4])) if Sprites.fx_ok("dead") else 0.3
					var dtw := _layer.create_tween()
					dtw.tween_interval(wait - 0.1)
					dtw.tween_callback(func(): _spawn_fx("dust", gone_at + Vector2(0, cell * 0.1), cell * 1.05, Color(1, 1, 1, 0.85)))
				"atk":
					var a: UnitView = _views[e.id]
					var dir: Vector2 = Vector2(e.tx, e.ty) * cell - a.position
					a.lunge(dir.normalized())
				"cast":
					var c: UnitView = _views[e.id]
					c.cast_flash()
					c.show_ability()
					Sfx.play("buff" if e.name == "Shield Wall" or e.name == "War Cry" else "cast")
					if e.r > 0.0:
						_fx.append({"p": c.position, "r": float(e.r), "t": 0.0, "col": Color("f4c64b")})
						_spawn_fx("dust", c.position + Vector2(0, cell * 0.25), float(e.r) * cell * 0.9, Color(1, 1, 1, 0.7))
					if e.name == "Shield Wall" or e.name == "War Cry":
						_spawn_fx("heal", c.position, cell * 2.6)
				"fizz":
					Sfx.play("fizz")
					_fx.append({"p": Vector2(e.x, e.y) * cell, "r": 0.35, "t": 0.0, "col": Color("c9b6ff")})
					_spawn_fx("dust", Vector2(e.x, e.y) * cell, cell * 0.7)
				"boom":
					Sfx.play("boom")
					var el := int(e.get("elem", 0))
					var ring := Color("ff9a3c")
					var tint := Color.WHITE
					if el == 2:
						ring = Color("7fd8ff")
						tint = Color(0.55, 0.85, 1.0)
					elif el == 0 and e.get("magic", false) and int(e.get("team", 1)) == 1:
						ring = Color("b98cff")
						tint = Color(0.75, 0.55, 1.0)
					var hit_at: Vector2 = Vector2(e.x, e.y) * cell
					_fx.append({"p": hit_at, "r": float(e.r), "t": 0.0, "col": ring})
					_spawn_fx("explosion", hit_at, float(e.r) * cell * 3.6, tint)
					if e.get("magic", false) and int(e.get("team", 1)) == 0 and el != 2:
						_fire_tornado(hit_at, float(e.r) * cell * 2.6)
	else:
		for u: Sim.U in sim.units:
			var v: UnitView = _views[u.id]
			if u.hp <= 0.0:
				v.hide()
			else:
				v.hp = u.hp / u.mhp
				v.hp_lag = v.hp
	sim.events.clear()


## Play a one-shot sprite effect (explosion, dust, death skull, heal glow) at a point on the board.
func _spawn_fx(anim: String, at: Vector2, px: float, tint: Color = Color.WHITE) -> void:
	if not Sprites.fx_ok(anim):
		# That effect sheet is not installed: a plain expanding ring stands in.
		_fx.append({"p": at, "r": px / cell * 0.3, "t": 0.0, "col": Color("ece6d8") if tint == Color.WHITE else tint})
		return
	var a := AnimatedSprite2D.new()
	a.modulate = tint
	a.sprite_frames = Sprites.fx_frames()
	a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fw: float = Sprites.FX[anim][1]
	a.scale = Vector2(px / fw, px / fw)
	a.position = at
	a.z_index = 80
	_layer.add_child(a)
	a.play(anim)
	# Removed on a timer set to the animation's own length. Waiting for the "finished" signal was not
	# enough: in the browser build the effect kept replaying, so skulls and dust piled up on the field.
	var spec: Array = Sprites.FX[anim]
	var life := float(int(spec[2]) * int(spec[3])) / float(spec[4])
	var tw := a.create_tween()
	tw.tween_interval(life)
	tw.tween_callback(a.queue_free)


## The mage's Meteor landing: three flame spirals, started a moment apart, each a little taller
## and narrower than the last and every other one mirrored, so together they read as a twisting
## column of fire. Without the effect sheet the explosion and its ring are all that show.
func _fire_tornado(at: Vector2, px: float) -> void:
	if not Sprites.fx_ok("flame"):
		return
	for i in 3:
		var a := AnimatedSprite2D.new()
		a.sprite_frames = Sprites.fx_frames()
		a.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var k := px / 192.0
		a.scale = Vector2(k * (1.0 - 0.18 * i), k * (1.0 + 0.22 * i))
		a.flip_h = i == 1
		a.position = at + Vector2(0, -cell * 0.22 * i)
		a.z_index = 81 + i
		a.modulate = Color(1, 1, 1, 0.0)
		# Only the last, tallest spiral glows: all three glowing washed the red out to white.
		if i == 2:
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			a.material = mat
		_layer.add_child(a)
		var life := 11.0 / 16.0
		var tw := a.create_tween()
		tw.tween_interval(0.13 * i)
		tw.tween_callback(func():
			a.modulate.a = 0.95
			a.play("flame"))
		tw.tween_interval(life * 0.7)
		tw.tween_property(a, "modulate:a", 0.0, life * 0.3)
		tw.tween_callback(a.queue_free)


func _pop(text: String, at: Vector2, col: Color, font_size: int) -> void:
	if _pops >= 40:
		return
	_pops += 1
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color("14121c"))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.z_index = 100
	add_child(l)
	l.position = at - Vector2(l.get_minimum_size().x / 2.0, -PAD_T * cell)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y - cell * 0.6, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.7).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		_pops -= 1
		l.queue_free())


func _is_water(c: int, r: int) -> bool:
	for t in _terrain:
		if int(t.c) == c and int(t.r) == r and str(t.k) == "chasm":
			return true
	return false


func _process(delta: float) -> void:
	if waiting:
		# The coin turns on its upright axis, a full turn in a little over a second.
		_wait_t += delta
		if _wait_coin != null:
			_wait_coin.scale.x = cos(_wait_t * 5.0)
		else:
			queue_redraw()
	# Water foam is animated, so a board with water on it is redrawn ten times a second.
	if Sprites.foam() != null:
		var before := int(_foam_t * 10.0)
		_foam_t += delta
		if int(_foam_t * 10.0) != before:
			for t in _terrain:
				if str(t.k) == "chasm":
					queue_redraw()
					break
	if _fx.is_empty():
		return
	var keep: Array = []
	for f in _fx:
		f.t += delta
		if f.t < 0.4:
			keep.append(f)
	_fx = keep
	queue_redraw()


func _draw() -> void:
	if waiting and _wait_coin == null:
		# Without the art pack: a gold arc going round in the same place.
		draw_arc(_wait_at(), cell * 0.3, _wait_t * 5.0, _wait_t * 5.0 + 4.4, 24, UI.GOLD, maxf(3.0, cell * 0.07), true)
	if not see_through:
		draw_rect(Rect2(Vector2.ZERO, size), Color("2c3a22"))
	# Everything below is drawn in grid space, shifted down past the top strip.
	draw_set_transform(Vector2(0, PAD_T * cell), 0.0, Vector2.ONE)
	for c in Sim.COLS:
		for r in Sim.ROWS:
			if Sprites.grass() != null:
				draw_texture_rect(Sprites.grass(), Rect2(c * cell, r * cell, cell + 1, cell + 1), false)
			else:
				draw_rect(Rect2(c * cell, r * cell, cell + 1, cell + 1), Color("6f9a45"))
			if (c + r) % 2 == 1:
				draw_rect(Rect2(c * cell, r * cell, cell + 1, cell + 1), Color(0, 0, 0, 0.09))
	for t in _terrain:
		var rc := Rect2(int(t.c) * cell, int(t.r) * cell, cell, cell)
		match str(t.k):
			"chasm" when Sprites.foam() != null:
				# Water as the art pack draws it: its flat colour, with animated foam along every
				# side that meets land. The foam sheet is drawn around a land tile, so for each
				# neighbouring land square the part of its foam that falls on this square is used.
				draw_rect(rc, Color("47abaa"))
				var fx := float(int(_foam_t * 10.0) % 16) * 192.0
				for side in [[0, -1, 64, 128], [0, 1, 64, 0], [-1, 0, 128, 64], [1, 0, 0, 64]]:
					if not _is_water(int(t.c) + int(side[0]), int(t.r) + int(side[1])):
						draw_texture_rect_region(Sprites.foam(), rc, Rect2(fx + float(side[2]), float(side[3]), 64, 64))
				if not _is_water(int(t.c), int(t.r) - 1):
					draw_rect(Rect2(rc.position, Vector2(cell, cell * 0.09)), Color(0.05, 0.2, 0.22, 0.35))
			"chasm":
				draw_rect(rc, Color("3f9a9b"))
				draw_rect(rc.grow(-cell * 0.12), Color("47abaa"))
				draw_line(rc.position + Vector2(cell * 0.2, cell * 0.35), rc.position + Vector2(cell * 0.5, cell * 0.35), Color(1, 1, 1, 0.45), 2.0)
				draw_line(rc.position + Vector2(cell * 0.45, cell * 0.65), rc.position + Vector2(cell * 0.8, cell * 0.65), Color(1, 1, 1, 0.45), 2.0)
				draw_rect(rc, Color(0.92, 0.98, 0.95, 0.75), false, 2.0)
			"barrier":
				draw_rect(rc.grow(-3), Color(0.55, 0.42, 0.95, 0.3))
				draw_line(rc.position + Vector2(cell * 0.5, 5), rc.position + Vector2(cell - 5, cell * 0.5), Color(0.85, 0.78, 1.0, 0.55), 2.0)
				draw_line(rc.position + Vector2(cell - 5, cell * 0.5), rc.position + Vector2(cell * 0.5, cell - 5), Color(0.85, 0.78, 1.0, 0.55), 2.0)
				draw_line(rc.position + Vector2(cell * 0.5, cell - 5), rc.position + Vector2(5, cell * 0.5), Color(0.85, 0.78, 1.0, 0.55), 2.0)
				draw_line(rc.position + Vector2(5, cell * 0.5), rc.position + Vector2(cell * 0.5, 5), Color(0.85, 0.78, 1.0, 0.55), 2.0)
				draw_rect(rc.grow(-3), Color(0.8, 0.72, 1.0, 0.95), false, 2.0)
			"wall":
				draw_rect(rc, Color(0, 0, 0, 0.18))
				var rock := Sprites.rock(int(t.c) + int(t.r) * 3)
				if rock != null:
					draw_texture_rect(rock, rc.grow(cell * 0.12), false)
				else:
					var mid := rc.get_center()
					draw_circle(mid + Vector2(-cell * 0.14, cell * 0.1), cell * 0.3, Color("6d6a72"))
					draw_circle(mid + Vector2(cell * 0.16, cell * 0.14), cell * 0.24, Color("7d7a83"))
					draw_circle(mid + Vector2(0, -cell * 0.1), cell * 0.27, Color("8f8c96"))
					draw_circle(mid + Vector2(-cell * 0.06, -cell * 0.17), cell * 0.1, Color("aeabb5"))
	var h := cell * Sim.ROWS
	if sim == null:
		draw_rect(Rect2(0, 0, Sim.ZONE * cell, h), Color(0.34, 0.78, 0.95, 0.13))
		draw_dashed_line(Vector2(Sim.ZONE * cell, 0), Vector2(Sim.ZONE * cell, h), Color(0.34, 0.78, 0.95, 0.7), 2.0, 8.0)
		if editor:
			draw_string(ThemeDB.fallback_font, Vector2(0, h / 2.0), "PLAYER ZONE", HORIZONTAL_ALIGNMENT_CENTER, Sim.ZONE * cell, 14, Color(0.34, 0.78, 0.95, 0.85))
		for hc in hints:
			draw_rect(Rect2(hc.x * cell + 4, hc.y * cell + 4, cell - 8, cell - 8), Color(0.96, 0.78, 0.3, 0.6), false, 2.0)
		if _dragging and _inside(_hover):
			# Green where the unit may be dropped, red where it may not.
			draw_rect(Rect2(_hover.x * cell + 2, _hover.y * cell + 2, cell - 4, cell - 4), Color("8fd65a") if _hover.x < Sim.ZONE else Color("ef5d7c"), false, 3.0)
		if pick.x >= 0:
			draw_rect(Rect2(pick.x * cell + 2, pick.y * cell + 2, cell - 4, cell - 4), Color("f4c64b"), false, 3.0)
		return
	for u: Sim.U in sim.units:
		if u.hp > 0.0 and u.fuse_t >= 0:
			var burn := clampf(1.0 - float(u.fuse_t - sim.tick) * Sim.DT / maxf(0.05, u.fuse), 0.0, 1.0)
			var at := Vector2(u.x, u.y) * cell
			draw_circle(at, u.blast * cell, Color(1.0, 0.25, 0.2, 0.08 + 0.2 * burn))
			draw_arc(at, u.blast * cell, 0.0, TAU, 48, Color(1.0, 0.35, 0.25, 0.5 + 0.5 * burn), 2.0)
	for f in _fx:
		var k: float = f.t / 0.4
		draw_circle(f.p, f.r * cell * (0.4 + 0.6 * k), Color(f.col, 0.45 * (1.0 - k)))
	for p: Sim.Shot in sim.shots:
		var z := 8.0 if p.aoe > 0.0 else 5.0
		# Fire is orange, ice is pale blue, arcane is violet.
		var col := Color("ff6a2a") if p.elem == 1 else (Color("7fd8ff") if p.elem == 2 else (Color("b98cff") if p.magic else (Color("cfcabb") if p.team == 1 else Color("f4c64b"))))
		if p.team == 0 and not p.magic and p.aoe <= 0.0 and Sprites.arrow() != null:
			var k := cell / 60.0
			draw_set_transform(Vector2(p.x, p.y + PAD_T) * cell, atan2(p.ty - p.y, p.tx - p.x), Vector2(k, k))
			draw_texture(Sprites.arrow(), Vector2(-32, -32), Color(1.0, 0.45, 0.22) if p.elem == 1 else (Color(0.55, 0.85, 1.0) if p.elem == 2 else Color.WHITE))
			draw_set_transform(Vector2(0, PAD_T * cell), 0.0, Vector2.ONE)
		elif p.team == 1 and not p.magic and p.aoe <= 0.0 and Sprites.dynamite() != null:
			var k2 := cell / 70.0
			draw_set_transform(Vector2(p.x, p.y + PAD_T) * cell, sim.tick * 0.45, Vector2(k2, k2))
			draw_texture(Sprites.dynamite(), Vector2(-32, -32))
			draw_set_transform(Vector2(0, PAD_T * cell), 0.0, Vector2.ONE)
		elif p.magic:
			# A spell in flight: a glowing ball with a short tail, so it can be followed. The
			# player's mage throws fire; a Meteor is the larger one.
			var mine := p.team == 0 and p.elem != 2
			var core := Color("ffd35a") if mine else col.lightened(0.45)
			var glow := Color("ff5a1e") if mine else col
			var pos := Vector2(p.x, p.y) * cell
			var back := (pos - Vector2(p.tx, p.ty) * cell).normalized()
			var rad := cell * (0.2 if p.aoe > 0.0 else 0.11)
			for j in 4:
				draw_circle(pos + back * rad * 0.9 * float(j + 1), rad * (0.8 - 0.17 * j), Color(glow, 0.38 - 0.08 * j))
			draw_circle(pos, rad * 1.6, Color(glow, 0.3))
			draw_circle(pos, rad, glow)
			draw_circle(pos, rad * 0.55, core)
		else:
			draw_rect(Rect2(p.x * cell - z / 2.0, p.y * cell - z / 2.0, z, z), col)
	draw_string(ThemeDB.fallback_font, Vector2(0, 22), "%.2fs" % sim.time(), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 16, Color("ece6d8"))


## Not enough gold: the ghost under the pointer, the gold that is left and its coin all flash red.
func flash_no_gold() -> void:
	UI.flash_red(_ghost)
	UI.flash_red(_g_left)
	if not _g_coins.is_empty():
		UI.flash_red(_g_coins[0])


## Say what the next click on the board would place: a unit from the shop, or an item. Empty for
## both when a click would place nothing (a battle running, a unit being moved).
func set_ghost(unit: String, item: String) -> void:
	if unit == _ghost_unit and item == _ghost_item:
		return
	_ghost_unit = unit
	_ghost_item = item
	_place_ghost()


## The ghost follows the pointer while it is over the board, and is built again only when what it
## shows, or the size of a square, changes.
func _place_ghost() -> void:
	var want := ""
	if _mouse_in and sim == null and not editor and not _dragging:
		want = ("item:" + _ghost_item) if _ghost_item != "" else _ghost_unit
	if want == "":
		_ghost.hide()
		return
	var made := "%s@%d" % [want, int(cell)]
	if made != _ghost_made:
		_ghost_made = made
		for c in _ghost.get_children():
			_ghost.remove_child(c)
			c.queue_free()
		if _ghost_item != "":
			var sp := Sprite2D.new()
			sp.texture = Sprites.item_tex(_ghost_item)
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var side := maxf(1.0, float(maxi(sp.texture.get_width(), sp.texture.get_height())))
			sp.scale = Vector2.ONE * (cell * 0.6 / side)
			_ghost.add_child(sp)
		else:
			var v := UnitView.new()
			_ghost.add_child(v)
			v.setup(_ghost_unit, 0, 1, cell, false)
	_ghost.position = _mouse_pos
	_ghost.show()


func _cell_at(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / cell)), int(floor((pos.y - PAD_T * cell) / cell)))


func _inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < Sim.COLS and p.y >= 0 and p.y < Sim.ROWS


## The square under a point on the screen, or (-1, -1) when the point is off the grid.
func cell_at_global(p: Vector2) -> Vector2i:
	var c := _cell_at(get_global_transform().affine_inverse() * p)
	return c if _inside(c) else Vector2i(-1, -1)


## Where a square is on the screen.
func cell_global_rect(c: Vector2i) -> Rect2:
	return get_global_transform() * Rect2(Vector2(c.x, c.y + PAD_T) * cell, Vector2(cell, cell))


## True while a unit is being carried from one square to another.
func dragging() -> bool:
	return _dragging


## A press and release on the same square is a click. Pressing one of your own units while placing
## and moving the pointer picks it up; letting go over another square drops it there.
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion or ev is InputEventMouseButton:
		_mouse_in = true
		_mouse_pos = ev.position
		_place_ghost.call_deferred()
	if ev is InputEventMouseButton:
		var p := _cell_at(ev.position)
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			if ev.pressed and _inside(p):
				cell_right_clicked.emit(p.x, p.y)
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
		if ev.pressed:
			if _inside(p):
				_press = p
				_press_pos = ev.position
				_dragging = false
				_drag_view = _setup_views.get(p) if sim == null and not editor else null
		elif _press.x >= 0:
			var from := _press
			_press = Vector2i(-1, -1)
			if _dragging:
				_dragging = false
				_drag_view = null
				if _inside(p) and p != from:
					cell_dragged.emit(from.x, from.y, p.x, p.y)
				else:
					_rebuild()
			elif p == from:
				cell_clicked.emit(p.x, p.y)
	elif ev is InputEventMouseMotion and _press.x >= 0 and _drag_view != null:
		if not _dragging and ev.position.distance_to(_press_pos) > 8.0:
			_dragging = true
			_drag_view.z_index = 300
		if _dragging:
			_drag_view.position = ev.position - Vector2(0, PAD_T * cell)
			_hover = _cell_at(ev.position)
			queue_redraw()
