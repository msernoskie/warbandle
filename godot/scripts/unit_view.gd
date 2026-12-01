class_name UnitView
extends Node2D
## One unit on the board: sprite, shadow, health and mana bars, and the tweens that sell each hit.
## A unit with a character sheet also plays its idle, walk, attack, hurt and death animations.

const ALLY := Color("57c8f2")
const FOE := Color("ef5d7c")
const GOLD := Color("f4c64b")

var team := 0
var star := 1
var radius := 0.3
var cell := 48.0
var bars := false
var hp := 1.0
var mana := 0.0
## The full health and mana of this unit, for the numbers on its bars.
var hp_max := 1.0
## True while units are being placed: the health number shows even at full health.
var show_num := false
var mana_max := 0.0
var shield := 0.0
var moving := false
var kind := ""
## The potion this unit carries, drawn under its feet. State: 0 waiting, 1 working, 2 used up.
var item := ""
var item_state := 0
## Ability icon above the head: pop scale and opacity, tweened on each cast.
var ab_s := 0.0:
	set(v):
		ab_s = v
		queue_redraw()
var ab_a := 0.0:
	set(v):
		ab_a = v
		queue_redraw()
var _ab_tw: Tween
var _spin := false
var _turn: Node2D
var _spin_r := 0.0
var _spin_a := 0.0
var _flame: Node2D = null
var _frost: AnimatedSprite2D = null
## The pale chip behind the health bar. It trails the real value so a hit reads as a chunk falling away.
var hp_lag := 1.0:
	set(v):
		hp_lag = v
		queue_redraw()

var body: Node2D
var sprite: Node2D
var anim: AnimatedSprite2D = null
var _px := 8.0
var _tint := Color.WHITE
var _base_tint := Color.WHITE
var _base := Vector2.ONE
var _size := 24.0
var _hit_tw: Tween
var _lag_tw: Tween
var _atk_tw: Tween


func setup(type: String, team_: int, star_: int, cell_: float, show_bars: bool) -> void:
	team = team_
	star = star_
	kind = type
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	radius = float(Sim.defs[type].r)
	bars = show_bars
	hp_max = Sim.star_stat(type, "hp", star_)
	mana_max = Sim.star_stat(type, "mana", star_)
	body = Node2D.new()
	add_child(body)
	var skin := Sprites.unit_skin(type, team_, star_)
	if skin == "":
		var s := Sprite2D.new()
		s.texture = Sprites.tex(type)
		sprite = s
		_px = 8.0
	else:
		anim = AnimatedSprite2D.new()
		anim.sprite_frames = Sprites.frames(skin)
		anim.flip_h = team == 1
		anim.animation_finished.connect(_anim_done)
		anim.play("idle")
		sprite = anim
		_px = float(Sprites.SKINS[skin].px)
		_tint = Sprites.SKINS[skin].get("tint", Color.WHITE)
		_base_tint = _tint
		sprite.modulate = _tint
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# The sprite sits in its own holder so the Whirlwind turn does not fight the hit and cast tweens.
	_turn = Node2D.new()
	body.add_child(_turn)
	_turn.add_child(sprite)
	resize(cell_)


func resize(cell_: float) -> void:
	cell = cell_
	_size = maxf(18.0, radius * 2.5 * cell) * (1.25 if star == 2 else 1.0)
	# Character sheets have a lot of empty margin around the body, so they are drawn a little larger.
	var k := _size / _px * (1.35 if anim != null else 1.0)
	_base = Vector2(k, k)
	sprite.scale = _base
	queue_redraw()


func _play(a: String) -> void:
	if anim != null and anim.sprite_frames.has_animation(a):
		anim.play(a)


func _anim_done() -> void:
	anim.play("walk" if moving else "idle")


## Show or hide the flames on a burning unit.
func set_burning(on: bool) -> void:
	if on and _flame == null:
		if Sprites.fx_ok("fire"):
			var fl := AnimatedSprite2D.new()
			fl.sprite_frames = Sprites.fx_frames()
			fl.scale = Vector2(_size * 1.55 / 64.0, _size * 1.55 / 64.0)
			fl.play("fire")
			_flame = fl
		else:
			# The fire sheet is not installed: the small pixel flame stands in.
			var still := Sprite2D.new()
			still.texture = Sprites.item_tex("fire")
			still.scale = Vector2(_size * 0.6 / 8.0, _size * 0.6 / 8.0)
			_flame = still
		_flame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_flame.position = Vector2(0, -_size * 0.3)
		add_child(_flame)
	if _flame != null:
		_flame.visible = on


## A spinning unit (Whirlwind) turns on the spot inside a sweeping blade arc. reach is in pixels.
func set_spinning(on: bool, reach: float) -> void:
	if on == _spin:
		return
	_spin = on
	_spin_r = reach
	_spin_a = 0.0
	set_process(on)
	if not on:
		_turn.scale = Vector2.ONE
	queue_redraw()


func _process(delta: float) -> void:
	if not _spin:
		set_process(false)
		return
	_spin_a += delta * 16.0
	# Squeezing the width through zero and back reads as the body turning round.
	_turn.scale = Vector2(cos(_spin_a), 1.0)
	queue_redraw()


## A chilled unit turns frosty blue.
func set_chilled(on: bool) -> void:
	# With the art pack, a slow water splash also laps around the unit's feet while it is chilled.
	if on and _frost == null and Sprites.fx_ok("splash"):
		_frost = AnimatedSprite2D.new()
		_frost.sprite_frames = Sprites.fx_frames()
		_frost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_frost.scale = Vector2(_size * 1.5 / 64.0, _size * 1.5 / 64.0)
		_frost.position = Vector2(0, _size * 0.22)
		_frost.modulate = Color(0.85, 0.95, 1.0, 0.9)
		_frost.play("splash")
		add_child(_frost)
	if _frost != null:
		_frost.visible = on
	var c := Color(0.5, 0.78, 1.0) if on else _base_tint
	if c == _tint:
		return
	_tint = c
	if _hit_tw == null or not _hit_tw.is_running():
		sprite.modulate = _tint


func face(left: bool) -> void:
	if anim != null and anim.animation != "attack":
		anim.flip_h = left


func set_moving(m: bool) -> void:
	if m == moving:
		return
	moving = m
	if anim != null and (anim.animation == "idle" or anim.animation == "walk"):
		anim.play("walk" if m else "idle")


func _draw() -> void:
	var s := _size
	var col := FOE if team == 1 else ALLY
	if _spin:
		draw_set_transform(Vector2(0, s * 0.2), 0.0, Vector2(1.0, 0.55))
		draw_circle(Vector2.ZERO, _spin_r, Color(1, 1, 1, 0.05))
		for i in 2:
			var a0 := _spin_a + i * PI
			draw_arc(Vector2.ZERO, _spin_r * 0.92, a0, a0 + 1.9, 14, Color(1, 1, 1, 0.75), 3.0)
			draw_arc(Vector2.ZERO, _spin_r * 0.7, a0 + 0.5, a0 + 1.7, 10, Color(1, 1, 1, 0.3), 2.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if item == "fire" or item == "ice":
		# A unit carrying an augment glows in its element: red for fire, pale blue for ice.
		var gc := Color(1.0, 0.22, 0.08, 0.11) if item == "fire" else Color(0.45, 0.8, 1.0, 0.12)
		for i in 4:
			draw_circle(Vector2(0, -s * 0.05), s * (0.85 - i * 0.14), gc)
	draw_set_transform(Vector2(0, s * 0.42), 0.0, Vector2(1.0, 0.38))
	draw_circle(Vector2.ZERO, s * 0.42, Color(col, 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if item != "":
		var z := 20.0
		var a := 0.3 if item_state == 2 else 1.0
		var box := Rect2(Vector2(-z / 2.0 - 3.0, s * 0.56 + 2.0), Vector2(z + 6.0, z + 6.0))
		draw_rect(box, Color(0.08, 0.07, 0.11, 0.88 * a))
		draw_rect(box, Color(0.96, 0.78, 0.3, a) if item_state == 1 else Color(1, 1, 1, 0.45 * a), false, 2.0)
		draw_texture_rect(Sprites.item_tex(item), Rect2(box.position + Vector2(3, 3), Vector2(z, z)), false, Color(1, 1, 1, a))
	# Health on top with its number, and for units with an ability a slimmer mana bar right under it.
	# The number always shows while placing units; in a battle it shows once the unit has taken damage.
	var has_mana := mana_max > 0.0
	var bh := 10.0
	var mh := 5.0
	var art := TsUi.on() and TsUi.tex("bar_big.png") != null and TsUi.tex("bar_small.png") != null
	var top := -s / 2.0 - (bh + mh + 4.0 if has_mana else bh + 3.0)
	var num := 9
	if art:
		# Inside the pack's frames the slots are slimmer, so the frames do not swamp the unit:
		# the big frame for health, the thin one under it for mana.
		bh = 5.0
		mh = 2.4
		num = 8
		top = -s / 2.0 - (bh + 10.0 if has_mana else bh + 5.0)
	if bars and hp > 0.0:
		var bw := maxf(s * 0.62, 36.0) if art else maxf(s * 0.9, 46.0)
		var x0 := -bw / 2.0
		var font := ThemeDB.fallback_font
		var my := top + bh + 1.0
		if art:
			# The pack's thin bar for mana, drawn first so the health frame overlaps its top edge.
			if has_mana:
				var tf: Array = TsUi.thin_frame(mh, 0.5)
				my = top + bh + 2.0 + float(tf[1])
				draw_style_box(tf[0], Rect2(x0 - float(tf[2]) + 2.0, my - float(tf[1]), bw + float(tf[2]) * 2.0 - 4.0, float(tf[3])))
			# The pack's big bar frame around the health slot.
			# Squashed: the frame keeps the width of its end caps but is drawn low.
			var fr: Array = TsUi.bar_frame(bh, 0.35)
			draw_style_box(fr[0], Rect2(x0 - float(fr[2]), top - float(fr[1]), bw + float(fr[2]) * 2.0, float(fr[3])))
		else:
			draw_rect(Rect2(x0 - 1, top - 1, bw + 2, (bh + mh + 3.0) if has_mana else bh + 2.0), Color("14121c"))
		draw_rect(Rect2(x0, top, bw, bh), Color("2a2230"))
		draw_rect(Rect2(x0, top, bw * clampf(hp_lag, 0.0, 1.0), bh), Color(1, 1, 1, 0.85))
		draw_rect(Rect2(x0, top, bw * clampf(hp, 0.0, 1.0), bh), col.darkened(0.25))
		# A lighter band along the top of the fill, as on the pack's own bar.
		draw_rect(Rect2(x0, top + 1.0, bw * clampf(hp, 0.0, 1.0), 1.5 if art else 2.0), Color(1, 1, 1, 0.22))
		if shield > 0.0:
			draw_rect(Rect2(x0, top, bw * clampf(shield, 0.0, 1.0), 3), Color(1.0, 0.95, 0.7, 0.9))
		var ht := "%d/%d" % [maxi(1, int(round(hp * hp_max))), int(hp_max)]
		if show_num or hp < 0.999:
			var base := top + bh + (1.5 if art else -1.5)
			draw_string_outline(font, Vector2(x0, base), ht, HORIZONTAL_ALIGNMENT_CENTER, bw, num, 3, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(x0, base), ht, HORIZONTAL_ALIGNMENT_CENTER, bw, num, Color.WHITE)
		if has_mana:
			draw_rect(Rect2(x0, my, bw, mh), Color("2b2740"))
			# The bar brightens for the last stretch, so a cast about to go off stands out.
			draw_rect(Rect2(x0, my, bw * clampf(mana, 0.0, 1.0), mh), Color("d9c8ff") if mana >= 0.85 else Color("8d6be8"))
		elif mana > 0.0:
			# A lit bomber: its fuse burning down, as a thin strip under the health bar.
			draw_rect(Rect2(x0, top + bh + 1.0, bw * clampf(mana, 0.0, 1.0), 3), Color("ff7a4a"))
		top -= 5.0 if art else 3.0
	if star == 2:
		for i in 2:
			var c := Vector2(-5.0 + i * 10.0, top - 5.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -4), c + Vector2(4, 0), c + Vector2(0, 4), c + Vector2(-4, 0)]), GOLD)
	if ab_a > 0.0:
		var z := 30.0 * ab_s
		var mid := Vector2(0, top - 28.0)
		var box := Rect2(mid - Vector2(z, z) / 2.0 - Vector2(4, 4), Vector2(z + 8, z + 8))
		draw_rect(box, Color(0.08, 0.07, 0.11, 0.92 * ab_a))
		draw_rect(box, Color(0.96, 0.78, 0.3, ab_a), false, 2.0)
		draw_texture_rect(Sprites.ability_tex(kind), Rect2(mid - Vector2(z, z) / 2.0, Vector2(z, z)), false, Color(1, 1, 1, ab_a))


## Damage reaction: red flash, squash and a shove away from the blow, all eased back to rest.
func hit(dir: Vector2) -> void:
	if _hit_tw:
		_hit_tw.kill()
	if anim != null and anim.animation != "attack":
		_play("hurt")
	sprite.modulate = Color(1.0, 0.3, 0.3)
	sprite.scale = _base * Vector2(1.25, 0.78)
	sprite.position = dir * cell * 0.16
	_hit_tw = create_tween().set_parallel(true)
	_hit_tw.tween_property(sprite, "modulate", _tint, 0.25)
	_hit_tw.tween_property(sprite, "scale", _base, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_hit_tw.tween_property(sprite, "position", Vector2.ZERO, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_hp(frac: float) -> void:
	hp = frac
	if _lag_tw:
		_lag_tw.kill()
	_lag_tw = create_tween()
	_lag_tw.tween_interval(0.12)
	_lag_tw.tween_property(self, "hp_lag", frac, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	queue_redraw()


func lunge(dir: Vector2) -> void:
	if anim != null:
		if dir.x != 0.0:
			anim.flip_h = dir.x < 0.0
		_play("attack")
	if _atk_tw:
		_atk_tw.kill()
	_atk_tw = create_tween()
	_atk_tw.tween_property(body, "position", dir * cell * 0.18, 0.06)
	_atk_tw.tween_property(body, "position", Vector2.ZERO, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Pop the ability icon above the unit's head, hold it, then fade.
func show_ability() -> void:
	if _ab_tw:
		_ab_tw.kill()
	ab_a = 1.0
	ab_s = 0.3
	_ab_tw = create_tween()
	_ab_tw.tween_property(self, "ab_s", 1.0, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_ab_tw.tween_interval(0.8)
	_ab_tw.tween_property(self, "ab_a", 0.0, 0.3)


func cast_flash() -> void:
	_play("cast")
	var tw := create_tween()
	body.modulate = Color(1.6, 1.4, 0.6)
	body.scale = Vector2(1.3, 1.3)
	tw.set_parallel(true)
	tw.tween_property(body, "modulate", Color.WHITE, 0.4)
	tw.tween_property(body, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Death: the body squashes flat and fades. The board adds the skull effect on top.
func die() -> void:
	hp = 0.0
	set_spinning(false, 0.0)
	queue_redraw()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(body, "scale", Vector2(1.3, 0.12), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.2).set_delay(0.12)
	tw.chain().tween_callback(hide)
