class_name UnitAdmin
extends VBoxContainer
## Admin page: every unit, its look and every stat in one table, editable, for the 1-star and the
## 2-star version of each unit, and below that every buff, debuff and item.

signal saved

var boxes := {}
var looks := {}
var icons := {}
var skin_ids: Array = [""]
var msg: Label
var fx_boxes := {}
## Which version the table is showing, and the numbers held for each. d2 remembers what the 2-star
## numbers would be if nothing had been set by hand, so untouched ones keep following the 1-star ones.
var star := 1
var v1 := {}
var v2 := {}
var d2 := {}
var tab1: Button
var tab2: Button
var star_note: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UI.label("Every unit, its look and every stat, and below them every buff, debuff and item. Defence reduces physical damage and magic resist reduces magic damage, both as 100 / (100 + value). A unit gains its mana per second while it has a target and casts its ability at full mana. Saving a stat change alters the challenge, so today's attempts and gold start over.", 13, UI.MUTED, true))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	add_child(srow)
	tab1 = UI.button("1-STAR STATS", _set_star.bind(1))
	tab2 = UI.button("2-STAR STATS", _set_star.bind(2))
	for tb in [tab1, tab2]:
		tb.toggle_mode = true
		srow.add_child(tb)
	star_note = UI.label("", 13, UI.MUTED, true)
	srow.add_child(star_note)
	for s in Sprites.SKINS:
		skin_ids.append(s)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3 + Sim.STATS.size() + 1
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 14)
	scroll.add_child(inner)
	inner.add_child(grid)
	grid.add_child(Control.new())
	grid.add_child(UI.label("Unit", 12, UI.MUTED))
	grid.add_child(UI.label("Look", 12, UI.MUTED))
	for row in Sim.STATS:
		grid.add_child(UI.label(row[1], 12, UI.MUTED))
	grid.add_child(UI.label("Ability at full mana", 12, UI.MUTED))
	for t in Sim.PLAYER_TYPES + Sim.FOE_TYPES:
		var d: Dictionary = Sim.defs[t]
		var foe: bool = Sim.FOE_TYPES.has(t)
		icons[t] = UI.icon(t, 36)
		grid.add_child(icons[t])
		grid.add_child(UI.label(str(d.name) + ("\nenemy" if foe else "\nplayer"), 13, UI.FOE if foe else UI.NAME))
		var ob := OptionButton.new()
		ob.add_item("Built-in pixel art")
		for s in Sprites.SKINS:
			ob.add_item(str(Sprites.SKINS[s].label))
		ob.selected = maxi(0, skin_ids.find(Sprites.skin_of(t)))
		ob.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(ob)
		looks[t] = ob
		boxes[t] = {}
		for row in Sim.STATS:
			if row[0] == "cost" and foe:
				grid.add_child(UI.label("", 12))
				continue
			var sb := SpinBox.new()
			sb.min_value = 1.0 if row[0] == "cost" else 0.0
			sb.max_value = row[3] * (3.0 if row[0] == "cost" else 1.0)
			sb.step = row[2]
			sb.custom_minimum_size = Vector2(84, 0)
			grid.add_child(sb)
			boxes[t][row[0]] = sb
		var ab := UI.label("%s: %s" % [d.ability, d.ability_text], 12, UI.ABILITY, true)
		ab.custom_minimum_size = Vector2(260, 0)
		grid.add_child(ab)
	inner.add_child(UI.label("Buffs, debuffs and items", 16, UI.GOLD))
	var fx := GridContainer.new()
	fx.columns = 5
	fx.add_theme_constant_override("h_separation", 18)
	fx.add_theme_constant_override("v_separation", 6)
	inner.add_child(fx)
	for e in Sim.EFFECTS_BASE:
		var spec: Dictionary = Sim.EFFECTS_BASE[e]
		var kind := str(spec.kind)
		fx.add_child(UI.label(str(spec.name), 14, UI.FOE if kind == "Debuff" else (UI.WIN if kind == "Buff" else UI.GOLD)))
		fx.add_child(UI.label("%s · %s" % [kind, spec.from], 12, UI.MUTED))
		fx_boxes[e] = {}
		var cells := 0
		for p in spec.p:
			var h := HBoxContainer.new()
			h.add_child(UI.label(str(Sim.PARAM_LABELS[e][p]), 12, UI.FG))
			var fsb := SpinBox.new()
			fsb.min_value = 0.0
			fsb.max_value = 999.0
			fsb.step = 0.1
			fsb.value = Sim.ev(e, p)
			fsb.custom_minimum_size = Vector2(84, 0)
			h.add_child(fsb)
			fx.add_child(h)
			fx_boxes[e][p] = fsb
			cells += 1
		for i in range(cells, 3):
			fx.add_child(Control.new())
	var row2 := HBoxContainer.new()
	add_child(row2)
	row2.add_child(UI.button("Save changes", _save))
	row2.add_child(UI.button("Reset to defaults", _reset))
	msg = UI.label("", 13, UI.MUTED, true)
	row2.add_child(msg)
	_pull()
	_show()


## What a stat would be at 2 stars if nothing were set by hand: triple health, attack and cost.
func _derive(t: String, k: String) -> float:
	return float(v1[t][k]) * (3.0 if (k == "hp" or k == "atk" or k == "cost") else 1.0)


func _pull() -> void:
	for t in boxes:
		v1[t] = {}
		v2[t] = {}
		d2[t] = {}
		for k in boxes[t]:
			v1[t][k] = Sim.star_stat(t, k, 1)
		for k in boxes[t]:
			v2[t][k] = Sim.star_stat(t, k, 2)
			d2[t][k] = _derive(t, k)


## Copy what is on screen into the numbers for the version being shown.
func _store() -> void:
	for t in boxes:
		var foe: bool = Sim.FOE_TYPES.has(t)
		for k in boxes[t]:
			if star == 1:
				v1[t][k] = boxes[t][k].value
			elif not foe and k != "cost":
				v2[t][k] = boxes[t][k].value


## 2-star numbers nobody has touched keep following the 1-star ones.
func _sync2() -> void:
	for t in boxes:
		for k in boxes[t]:
			var nd := _derive(t, k)
			if is_equal_approx(float(v2[t][k]), float(d2[t][k])):
				v2[t][k] = nd
			d2[t][k] = nd


func _set_star(s: int) -> void:
	_store()
	star = s
	_sync2()
	_show()


func _show() -> void:
	tab1.button_pressed = star == 1
	tab2.button_pressed = star == 2
	star_note.text = "The basic version of every unit." if star == 1 else "Player units only, since enemies have no 2-star version. Untouched numbers follow the 1-star ones (triple health and attack). Cost is always three copies."
	for t in boxes:
		var foe: bool = Sim.FOE_TYPES.has(t)
		for k in boxes[t]:
			var sb: SpinBox = boxes[t][k]
			if star == 1:
				sb.value = float(v1[t][k])
				sb.editable = true
				sb.modulate.a = 1.0
			elif foe:
				sb.value = float(v1[t][k])
				sb.editable = false
				sb.modulate.a = 0.3
			elif k == "cost":
				sb.value = float(v1[t][k]) * 3.0
				sb.editable = false
				sb.modulate.a = 0.6
			else:
				sb.value = float(v2[t][k])
				sb.editable = true
				sb.modulate.a = 1.0


func _save() -> void:
	_store()
	_sync2()
	var o := {}
	var tuned := 0
	for t in boxes:
		for k in boxes[t]:
			if not is_equal_approx(float(v1[t][k]), float(Sim.BASE[t][k])):
				if not o.has(t):
					o[t] = {}
				o[t][k] = float(v1[t][k])
		if Sim.FOE_TYPES.has(t):
			continue
		var s2 := {}
		for k in boxes[t]:
			if k != "cost" and not is_equal_approx(float(v2[t][k]), _derive(t, k)):
				s2[k] = float(v2[t][k])
		if not s2.is_empty():
			if not o.has(t):
				o[t] = {}
			o[t]["star2"] = s2
			tuned += s2.size()
	var sk := {}
	for t in looks:
		sk[t] = skin_ids[looks[t].selected]
	var fo := {}
	for e in fx_boxes:
		for p in fx_boxes[e]:
			var fv: float = fx_boxes[e][p].value
			if not is_equal_approx(fv, float(Sim.EFFECTS_BASE[e].p[p])):
				if not fo.has(e):
					fo[e] = {}
				fo[e][p] = fv
	Store.set_effects(fo)
	Store.set_skins(sk)
	Store.set_units(o)
	for t in icons:
		icons[t].texture = Sprites.tex(t)
		icons[t].modulate = Sprites.tint_of(t)
	msg.text = "Saved. %d unit%s differ from the default stats, %d 2-star number%s set by hand." % [o.size(), "" if o.size() == 1 else "s", tuned, "" if tuned == 1 else "s"]
	saved.emit()


func _reset() -> void:
	for t in boxes:
		for k in boxes[t]:
			v1[t][k] = float(Sim.BASE[t][k])
		for k in boxes[t]:
			v2[t][k] = _derive(t, k)
			d2[t][k] = _derive(t, k)
		looks[t].selected = maxi(0, skin_ids.find(str(Sprites.DEFAULT_SKINS.get(t, ""))))
	for e in fx_boxes:
		for p in fx_boxes[e]:
			fx_boxes[e][p].value = float(Sim.EFFECTS_BASE[e].p[p])
	_show()
	_save()
	msg.text = "Back to the default stats and looks."
