class_name Challenges
extends VBoxContainer
## The curated challenges: boards the developer built by hand for people to try whenever they like.
## They sit apart from the daily calendar and keep their own attempts and best time.

signal play(ch: Dictionary)

var list: VBoxContainer
var note: Label


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	add_child(UI.label("Hand-built boards you can try at any time. Each keeps its own attempts and best clear, separate from the daily battle.", 13, UI.MUTED, true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	note = UI.label("", 13, UI.MUTED, true)
	add_child(note)
	visibility_changed.connect(rebuild)
	rebuild()


func rebuild() -> void:
	if list == null:
		return
	UI.clear(list)
	var all := Store.get_curated()
	if all.is_empty():
		note.text = "No curated challenges yet." + (" Build a board in the Scenarios tab and press Save as curated challenge." if Store.is_admin() else "")
	else:
		note.text = "Challenges you add or remove here reach other players after you press Publish for players and rebuild the game." if Store.is_admin() and not OS.has_feature("web") else ""
	for ch in all:
		var p := UI.panel("")
		list.add_child(p[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		p[1].add_child(row)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		v.add_child(UI.label(str(ch.name), 20, UI.FOE))
		if str(ch.blurb) != "":
			v.add_child(UI.label(str(ch.blurb), 13, UI.MUTED, true))
		var foes := HBoxContainer.new()
		foes.add_theme_constant_override("separation", 6)
		v.add_child(foes)
		var counts := {}
		for e in ch.enemies:
			counts[e.t] = int(counts.get(e.t, 0)) + 1
		for t in counts:
			foes.add_child(UI.icon(t, 30))
			foes.add_child(UI.label("x%d  " % counts[t], 13))
		var extra := "%d gold" % int(ch.gold)
		if not ch.terrain.is_empty():
			extra += " · %d terrain squares" % ch.terrain.size()
		foes.add_child(UI.label(extra, 13, UI.GOLD))
		var st: Dictionary = Store.get_day("c:" + str(ch.id), Store.key_for(ch))
		var rec := "Not tried yet"
		if bool(st.get("won", false)):
			rec = "Cleared on attempt %d\nBest %.2fs" % [int(st.get("win_attempts", 0)), float(st.get("best", 0.0))]
		elif int(st.get("attempts", 0)) > 0:
			rec = "%d attempts, no clear yet" % int(st.attempts)
		var rl := UI.label(rec, 13, UI.WIN if bool(st.get("won", false)) else UI.MUTED)
		rl.custom_minimum_size = Vector2(190, 0)
		row.add_child(rl)
		var go := UI.button("PLAY", func(): play.emit(ch))
		go.custom_minimum_size = Vector2(120, 48)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.style(go, UI.GOLD, Color("221a05"), 18)
		row.add_child(go)
		if Store.is_admin():
			var rm := UI.button("Remove", func():
				Store.del_curated(str(ch.id))
				rebuild())
			rm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(rm)
