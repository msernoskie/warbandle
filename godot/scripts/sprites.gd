class_name Sprites
extends RefCounted
## Unit looks. Every unit has built-in 8x8 pixel art, and any unit can instead use an
## animated character sheet from assets/ts (chosen on the Units admin page).
##
## The sheets are optional. They come from the Tiny Swords packs, which may not be redistributed,
## so they are not in the repository: tools/install_art.sh copies them in from your own download.
## Without them every unit wears its pixel art and the board draws its own grass, rocks and effects.

const PAL := {"a": "a9bccd", "b": "4d6076", "c": "57c8f2", "h": "c9ced6", "f": "f0c9a0", "s": "e8edf2", "g": "7ecb4f", "k": "1b1a12",
	"m": "3d6b25", "w": "b9b3c4", "p": "8d6be8", "y": "f4c64b", "o": "cfcabb", "r": "b3324f", "t": "ffffff", "n": "8a6642"}
const ART := {
	"tank": ["..aaaa..", ".abbbba.", ".abccba.", "aaaccaaa", "acaccaca", "acaaaaca", ".aabbaa.", ".bb..bb."],
	"fighter": ["......s.", "..hh.s..", ".hhhhs..", ".hffh...", "..cccs..", ".cccc...", "..c.c...", ".bb.bb.."],
	"archer": ["..yy....", ".yyyy.n.", ".yffy.n.", "..cc.n..", ".ccccn..", "..cc.n..", "..c.c.n.", ".bb.bbn."],
	"mage": ["...p....", "..ppp..y", ".ppppp.n", "..fff..n", ".ppppp.n", ".ppppp.n", ".ppppp..", "pp...pp."],
	"goblin": ["........", "g......g", "gggggggg", ".gkggkg.", ".gggggg.", "..gmmg..", "..nnnn..", "..n..n.."],
	"slinger": [".....o..", "g.nnnn.g", "ggnnnngg", ".gkggkg.", ".gggggg.", "..gggg..", "..nnnn..", "..n..n.."],
	"wolf": ["........", "w.....w.", "ww...www", ".wwwwwkw", "wwwwwwww", ".wwwwww.", ".w.w.w..", ".w.w.w.."],
	"brute": [".gggggg.", "gkggggkg", "gggggggg", "ggmmmmgg", "nnnnnnnn", "gnnnnnng", "g.nnnn.g", "..nn.nn."],
	"warlord": ["y.y..y.y", "yyyyyyyy", "gkggggkg", "gggggggg", "gmtmmtmg", "rrrrrrrr", "grrrrrrg", ".rr..rr."],
}

## Character sheets: 100x100 frames in horizontal strips, one PNG per animation.
## "icon" is the part of the first idle frame that holds the character; "px" is its height in pixels.
## To add a character, drop its strips in a new folder and add a line here.
## 8x8 icons for each unit's ability, shown above its head when it casts and in the unit panel.
const ABILITY_ART := {
	"tank": ["yyyyyyyy", "yccttccy", "yccttccy", "yccccccy", "yccccccy", ".yccccy.", "..yccy..", "...yy..."],
	"fighter": ["..ssss..", ".s....s.", "s..ss..s", "s.s..s.s", "s.s.ss.s", "s..s...s", ".s..sss.", "..ss...."],
	"archer": ["s..s..s.", "ss.ss.ss", "s..s..s.", "n..n..n.", "n..n..n.", "n..n..n.", "n..n..n.", "........"],
	"mage": ["......yy", ".....yo.", "..rr.y..", ".rryr...", "rryyrr..", "rryyrr..", ".rrrr...", "..rr...."],
	"goblin": ["r......r", "rr....rr", ".rr..rr.", "..rrrr..", "r..rr..r", "rr....rr", ".rr..rr.", "..rrrr.."],
	"slinger": ["...oo...", "..oooo..", ".oooooo.", ".ookooo.", ".oooooo.", "..oooo..", "y..oo..y", ".y....y."],
	"wolf": ["w..w..w.", "w..w..w.", ".w..w..w", ".w..w..w", "..w..w..", "..w..w..", "...w..w.", "........"],
	"brute": ["..nnnn..", ".nnnnnn.", ".nnnnnn.", "..nnnn..", "...nn...", "y.yyyy.y", ".y.yy.y.", "y..yy..y"],
	"warlord": ["y.y..y.y", "yyyyyyyy", ".yyyyyy.", "........", "r.rrrr.r", ".r....r.", "r.rrrr.r", "........"],
}

const ITEM_ART := {
	"mana": ["...nn...", "...tt...", "..t..t..", ".tcccct.", "tcctccct", "tcccccct", ".tcccct.", "..tttt.."],
	"health": ["...nn...", "...tt...", "..t..t..", ".trrrrt.", "trrtrrrt", "trrrrrrt", ".trrrrt.", "..tttt.."],
	"ice": ["...t....", "..tct...", ".tccct..", "tccccct.", ".tccct..", "..tct...", "...t....", "........"],
	"fire": ["...y....", "..yy....", "..yry...", ".yrry.y.", ".yrrryy.", "yrryrry.", "yrryyry.", ".yyyyy.."],
}

const TS := "res://assets/ts/"
## Looks a unit can wear. Each animation is [file, row in the sheet, frames, frames per second, loops].
## "px" is roughly the character's height in the sheet, used to scale it to the board;
## "icon" is the part of the first idle frame used for buttons and lists.
const SKINS := {
	"warrior_blue": {"label": "Warrior (blue)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(53, 45, 96, 96), "anims": {"idle": ["warrior_blue/Idle.png", 0, 8, 10.0, true], "walk": ["warrior_blue/Run.png", 0, 6, 12.0, true], "attack": ["warrior_blue/Attack.png", 0, 4, 14.0, false]}},
	"lancer_blue": {"label": "Lancer (blue)", "fw": 320, "fh": 320, "px": 92.0, "icon": Rect2(96, 98, 106, 106), "anims": {"idle": ["lancer_blue/Idle.png", 0, 12, 10.0, true], "walk": ["lancer_blue/Run.png", 0, 6, 12.0, true], "attack": ["lancer_blue/Attack.png", 0, 3, 10.0, false], "cast": ["lancer_blue/Defence.png", 0, 6, 10.0, false]}},
	"archer_blue": {"label": "Archer (blue)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(48, 44, 96, 96), "anims": {"idle": ["archer_blue/Idle.png", 0, 6, 10.0, true], "walk": ["archer_blue/Run.png", 0, 4, 10.0, true], "attack": ["archer_blue/Shoot.png", 0, 8, 18.0, false]}},
	"monk_blue": {"label": "Monk (blue)", "fw": 192, "fh": 192, "px": 80.0, "icon": Rect2(52, 52, 88, 88), "anims": {"idle": ["monk_blue/Idle.png", 0, 6, 10.0, true], "walk": ["monk_blue/Run.png", 0, 4, 10.0, true], "attack": ["monk_blue/Heal.png", 0, 11, 20.0, false]}},
	"pawn_blue": {"label": "Knife pawn (blue)", "fw": 192, "fh": 192, "px": 78.0, "icon": Rect2(57, 55, 88, 88), "anims": {"idle": ["pawn_blue/Idle.png", 0, 8, 10.0, true], "walk": ["pawn_blue/Run.png", 0, 6, 12.0, true], "attack": ["pawn_blue/Attack.png", 0, 4, 14.0, false]}},
	"warrior_yellow": {"label": "Warrior (yellow)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(53, 45, 96, 96), "anims": {"idle": ["warrior_yellow/Idle.png", 0, 8, 10.0, true], "walk": ["warrior_yellow/Run.png", 0, 6, 12.0, true], "attack": ["warrior_yellow/Attack.png", 0, 4, 14.0, false]}},
	"lancer_yellow": {"label": "Lancer (yellow)", "fw": 320, "fh": 320, "px": 92.0, "icon": Rect2(96, 98, 106, 106), "anims": {"idle": ["lancer_yellow/Idle.png", 0, 12, 10.0, true], "walk": ["lancer_yellow/Run.png", 0, 6, 12.0, true], "attack": ["lancer_yellow/Attack.png", 0, 3, 10.0, false], "cast": ["lancer_yellow/Defence.png", 0, 6, 10.0, false]}},
	"archer_yellow": {"label": "Archer (yellow)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(48, 44, 96, 96), "anims": {"idle": ["archer_yellow/Idle.png", 0, 6, 10.0, true], "walk": ["archer_yellow/Run.png", 0, 4, 10.0, true], "attack": ["archer_yellow/Shoot.png", 0, 8, 18.0, false]}},
	"monk_yellow": {"label": "Monk (yellow)", "fw": 192, "fh": 192, "px": 80.0, "icon": Rect2(52, 52, 88, 88), "anims": {"idle": ["monk_yellow/Idle.png", 0, 6, 10.0, true], "walk": ["monk_yellow/Run.png", 0, 4, 10.0, true], "attack": ["monk_yellow/Heal.png", 0, 11, 20.0, false]}},
	"pawn_yellow": {"label": "Knife pawn (yellow)", "fw": 192, "fh": 192, "px": 78.0, "icon": Rect2(57, 55, 88, 88), "anims": {"idle": ["pawn_yellow/Idle.png", 0, 8, 10.0, true], "walk": ["pawn_yellow/Run.png", 0, 6, 12.0, true], "attack": ["pawn_yellow/Attack.png", 0, 4, 14.0, false]}},
	"warrior_black": {"label": "Warrior (black)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(53, 45, 96, 96), "anims": {"idle": ["warrior_black/Idle.png", 0, 8, 10.0, true], "walk": ["warrior_black/Run.png", 0, 6, 12.0, true], "attack": ["warrior_black/Attack.png", 0, 4, 14.0, false]}},
	"lancer_black": {"label": "Lancer (black)", "fw": 320, "fh": 320, "px": 92.0, "icon": Rect2(96, 98, 106, 106), "anims": {"idle": ["lancer_black/Idle.png", 0, 12, 10.0, true], "walk": ["lancer_black/Run.png", 0, 6, 12.0, true], "attack": ["lancer_black/Attack.png", 0, 3, 10.0, false], "cast": ["lancer_black/Defence.png", 0, 6, 10.0, false]}},
	"archer_black": {"label": "Archer (black)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(48, 44, 96, 96), "anims": {"idle": ["archer_black/Idle.png", 0, 6, 10.0, true], "walk": ["archer_black/Run.png", 0, 4, 10.0, true], "attack": ["archer_black/Shoot.png", 0, 8, 18.0, false]}},
	"monk_black": {"label": "Monk (black)", "fw": 192, "fh": 192, "px": 80.0, "icon": Rect2(52, 52, 88, 88), "anims": {"idle": ["monk_black/Idle.png", 0, 6, 10.0, true], "walk": ["monk_black/Run.png", 0, 4, 10.0, true], "attack": ["monk_black/Heal.png", 0, 11, 20.0, false]}},
	"pawn_black": {"label": "Knife pawn (black)", "fw": 192, "fh": 192, "px": 78.0, "icon": Rect2(57, 55, 88, 88), "anims": {"idle": ["pawn_black/Idle.png", 0, 8, 10.0, true], "walk": ["pawn_black/Run.png", 0, 6, 12.0, true], "attack": ["pawn_black/Attack.png", 0, 4, 14.0, false]}},
	"torch_red": {"label": "Torch goblin (red)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(43, 43, 92, 92), "anims": {"idle": ["torch_red.png", 0, 7, 10.0, true], "walk": ["torch_red.png", 1, 6, 12.0, true], "attack": ["torch_red.png", 2, 6, 14.0, false]}},
	"tnt_red": {"label": "Dynamite goblin (red)", "fw": 192, "fh": 192, "px": 80.0, "icon": Rect2(55, 52, 92, 92), "anims": {"idle": ["tnt_red.png", 0, 6, 10.0, true], "walk": ["tnt_red.png", 1, 6, 12.0, true], "attack": ["tnt_red.png", 2, 7, 16.0, false]}},
	"torch_purple": {"label": "Torch goblin (purple)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(43, 43, 92, 92), "anims": {"idle": ["torch_purple.png", 0, 7, 10.0, true], "walk": ["torch_purple.png", 1, 6, 12.0, true], "attack": ["torch_purple.png", 2, 6, 14.0, false]}},
	"tnt_purple": {"label": "Dynamite goblin (purple)", "fw": 192, "fh": 192, "px": 80.0, "icon": Rect2(55, 52, 92, 92), "anims": {"idle": ["tnt_purple.png", 0, 6, 10.0, true], "walk": ["tnt_purple.png", 1, 6, 12.0, true], "attack": ["tnt_purple.png", 2, 7, 16.0, false]}},
	"torch_yellow": {"label": "Torch goblin (yellow)", "fw": 192, "fh": 192, "px": 85.0, "icon": Rect2(43, 43, 92, 92), "anims": {"idle": ["torch_yellow.png", 0, 7, 10.0, true], "walk": ["torch_yellow.png", 1, 6, 12.0, true], "attack": ["torch_yellow.png", 2, 6, 14.0, false]}},
	"tnt_yellow": {"label": "Dynamite goblin (yellow)", "fw": 192, "fh": 192, "px": 80.0, "icon": Rect2(55, 52, 92, 92), "anims": {"idle": ["tnt_yellow.png", 0, 6, 10.0, true], "walk": ["tnt_yellow.png", 1, 6, 12.0, true], "attack": ["tnt_yellow.png", 2, 7, 16.0, false]}},
}
const DEFAULT_SKINS := {"tank": "lancer_blue", "fighter": "warrior_blue", "archer": "archer_blue", "mage": "monk_blue",
	"goblin": "torch_red", "slinger": "tnt_red", "wolf": "pawn_black", "brute": "warrior_black", "warlord": "torch_purple"}
## One-shot effects: [file, frame size, frames per row, rows, frames per second].
const FX := {
	"explosion": ["fx/explosion.png", 192, 8, 1, 16.0],
	"dust": ["fx/dust.png", 64, 10, 1, 20.0],
	"dead": ["fx/dead.png", 128, 7, 2, 13.0],
	"heal": ["fx/heal.png", 192, 11, 1, 18.0],
	"fire": ["fx/fire3.png", 64, 12, 1, 14.0, true],
	# The water splash, played slowly and on a loop around a chilled unit's feet.
	"splash": ["fx/splash.png", 192, 9, 1, 6.0, true],
	# The heal spiral recoloured as flame (see _flame), for the mage's Meteor.
	"flame": ["fx/heal.png", 192, 11, 1, 16.0],
}

static var skins: Dictionary = DEFAULT_SKINS.duplicate()
static var _cache := {}
static var _frames := {}
static var _have := {}


static func set_skins(o: Dictionary) -> void:
	skins = DEFAULT_SKINS.duplicate()
	for t in o:
		skins[t] = str(o[t])


## The look a unit type uses, or "" for its built-in pixel art.
static func skin_of(type: String) -> String:
	var s := str(skins.get(type, ""))
	return s if SKINS.has(s) and have(str(SKINS[s].anims.idle[0])) else ""


## The look one unit on the board wears. The player's 2-star units wear the gold version of their
## look when the pack has one, so a merged unit stands out at a glance.
static func unit_skin(type: String, team: int, star: int) -> String:
	var s := skin_of(type)
	if team == 0 and star == 2 and s.ends_with("_blue"):
		var y := s.trim_suffix("_blue") + "_yellow"
		if SKINS.has(y) and have(str(SKINS[y].anims.idle[0])):
			return y
	return s


## True when an art file is installed.
static func have(path: String) -> bool:
	if not _have.has(path):
		_have[path] = ResourceLoader.exists(TS + path)
	return _have[path]


## True when the sheet for an effect (explosion, dust, dead, heal, fire) is installed.
static func fx_ok(anim: String) -> bool:
	return have(str(FX[anim][0]))


static func tint_of(type: String) -> Color:
	var s := skin_of(type)
	return SKINS[s].get("tint", Color.WHITE) if s != "" else Color.WHITE


static func _load(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = (load(TS + path) as Texture2D) if have(path) else null
	return _cache[path]


static func frames(skin: String) -> SpriteFrames:
	if _frames.has(skin):
		return _frames[skin]
	var sf := SpriteFrames.new()
	var spec: Dictionary = SKINS[skin]
	for anim in spec.anims:
		var a: Array = spec.anims[anim]
		sf.add_animation(anim)
		# set_animation_loop is deprecated in Godot 4.7. A slim engine build leaves deprecated calls
		# out and ignores them without an error, which made every animation loop forever.
		sf.set_animation_loop_mode(anim, SpriteFrames.LOOP_LINEAR if a[4] else SpriteFrames.LOOP_NONE)
		sf.set_animation_speed(anim, a[3])
		for i in int(a[2]):
			var at := AtlasTexture.new()
			at.atlas = _load(str(a[0]))
			at.region = Rect2(i * int(spec.fw), int(a[1]) * int(spec.fh), int(spec.fw), int(spec.fh))
			sf.add_frame(anim, at)
	_frames[skin] = sf
	return sf


## The heal spiral with its colours shifted to fire. A plain tint cannot do this (the sheet is
## blue-green, and tinting that red only darkens it), so each pixel's brightness is mapped onto a
## ramp from deep red through orange to pale yellow. Made once, when first needed.
static func _flame() -> Texture2D:
	if _cache.has("flame"):
		return _cache["flame"]
	var img := _load("fx/heal.png").get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var ramp := [Color("6a0d06"), Color("c21d10"), Color("ee3d16"), Color("ff7a1e"), Color("ffbe3c")]
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var v := clampf(c.get_luminance() * 0.95, 0.0, 0.999) * float(ramp.size() - 1)
			var i := int(v)
			var out: Color = ramp[i].lerp(ramp[i + 1], v - float(i))
			out.a = c.a
			img.set_pixel(x, y, out)
	_cache["flame"] = ImageTexture.create_from_image(img)
	return _cache["flame"]


static func fx_frames() -> SpriteFrames:
	if _frames.has("fx"):
		return _frames["fx"]
	var sf := SpriteFrames.new()
	for anim in FX:
		var a: Array = FX[anim]
		if not fx_ok(anim):
			continue
		sf.add_animation(anim)
		sf.set_animation_loop_mode(anim, SpriteFrames.LOOP_LINEAR if a.size() > 5 else SpriteFrames.LOOP_NONE)
		sf.set_animation_speed(anim, a[4])
		for row in int(a[3]):
			for i in int(a[2]):
				var at := AtlasTexture.new()
				at.atlas = _flame() if anim == "flame" else _load(str(a[0]))
				at.region = Rect2(i * int(a[1]), row * int(a[1]), int(a[1]), int(a[1]))
				sf.add_frame(anim, at)
	_frames["fx"] = sf
	return sf


static func arrow() -> Texture2D:
	return _load("arrow.png")


static func dynamite() -> Texture2D:
	if not have("dynamite.png"):
		return null
	if not _cache.has("dyn"):
		var at := AtlasTexture.new()
		at.atlas = _load("dynamite.png")
		at.region = Rect2(0, 0, 64, 64)
		_cache["dyn"] = at
	return _cache["dyn"]


## The animated foam the pack draws where water meets land: 16 frames, 192 pixels each, with the
## land tile in the middle of the frame.
static func foam() -> Texture2D:
	return _load("water_foam.png")


static func grass() -> Texture2D:
	return _load("grass.png")


static func rock(i: int) -> Texture2D:
	return _load("rocks/rock%d.png" % (1 + i % 4))


static func _pixels(rows: Array) -> Texture2D:
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 8:
		var row: String = rows[y]
		for x in 8:
			var ch := row[x]
			if ch != ".":
				img.set_pixel(x, y, Color.html(PAL[ch]))
	return ImageTexture.create_from_image(img)


## Item pictures made from the art pack when it is installed: [file, the part of the sheet to use,
## colours to remap its brightness onto (darkest first), or none to keep its own colours].
## The pack has no potions, so the nearest things stand in: meat heals, a spell orb turned blue is
## mana, a flame is fire, and a gold crystal turned pale blue is ice.
const ITEM_ICON := {
	"health": ["items/meat.png", Rect2i(0, 0, 64, 64), []],
	"mana": ["items/orb.png", Rect2i(0, 0, 128, 128), ["0b1a3a", "1f4fa0", "3f8fe0", "8fd0ff", "eaf8ff"]],
	"fire": ["fx/fire3.png", Rect2i(192, 0, 64, 64), ["5a0c06", "b81a10", "e8421a", "ff7a1e", "ffb23c"]],
	"ice": ["items/crystal.png", Rect2i(0, 0, 128, 128), ["0e2c48", "1b5a92", "3a8fd0", "74c4f2", "b8e8ff"]],
}


static func item_tex(kind: String) -> Texture2D:
	var key := "item:" + kind
	if not _cache.has(key):
		var art = _item_art(kind)
		_cache[key] = art if art != null else _pixels(ITEM_ART[kind])
	return _cache[key]


## One item picture from the art pack, cut down to what is drawn, recoloured if asked, and set in
## the middle of a square so it sits evenly wherever an icon goes. Null without the art.
static func _item_art(kind: String):
	if not ITEM_ICON.has(kind) or not have(str(ITEM_ICON[kind][0])):
		return null
	var spec: Array = ITEM_ICON[kind]
	var sheet := _load(str(spec[0])).get_image()
	if sheet.is_compressed():
		sheet.decompress()
	sheet.convert(Image.FORMAT_RGBA8)
	var img := sheet.get_region(spec[1])
	var used := img.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return null
	img = img.get_region(used)
	var ramp: Array = spec[2]
	if not ramp.is_empty():
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a <= 0.0:
					continue
				var v := clampf(c.get_luminance(), 0.0, 0.999) * float(ramp.size() - 1)
				var i := int(v)
				var out: Color = Color(str(ramp[i])).lerp(Color(str(ramp[i + 1])), v - float(i))
				out.a = c.a
				img.set_pixel(x, y, out)
	var side := maxi(img.get_width(), img.get_height()) + 2
	var sq := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	sq.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((side - img.get_width()) / 2, (side - img.get_height()) / 2))
	return ImageTexture.create_from_image(sq)


## Abilities drawn with an icon from the art pack when it is installed.
const ABILITY_ICON := {"tank": "ui/shield.png", "brute": "ui/hammer.png"}


static func ability_tex(type: String) -> Texture2D:
	var key := "ability:" + type
	if not _cache.has(key):
		var art := str(ABILITY_ICON.get(type, ""))
		_cache[key] = _load(art) if art != "" and have(art) else _pixels(ABILITY_ART[type])
	return _cache[key]


## White return arrow for the book's back button; the button tints it.
static func return_arrow() -> Texture2D:
	if not _cache.has("return"):
		_cache["return"] = _pixels(["..t.....", ".tt.....", "tttttt..", ".tt...t.", "..t...t.", "......t.", "..ttttt.", "........"])
	return _cache["return"]


## A still picture of the unit for buttons and lists.
static func tex(type: String) -> Texture2D:
	var skin := skin_of(type)
	var key := type + ":" + skin
	if _cache.has(key):
		return _cache[key]
	var t: Texture2D
	if skin != "":
		var at := AtlasTexture.new()
		var idle: Array = SKINS[skin].anims.idle
		at.atlas = _load(str(idle[0]))
		var r: Rect2 = SKINS[skin].icon
		at.region = Rect2(r.position + Vector2(0, int(idle[1]) * int(SKINS[skin].fh)), r.size)
		t = at
	else:
		t = _pixels(ART[type])
	_cache[key] = t
	return t
