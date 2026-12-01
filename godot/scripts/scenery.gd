class_name Scenery
extends Control
## Grass, trees and bushes around the battlefield, so the playable grid sits in a meadow, not in
## a dark box. Purely for looks: nothing here is part of the battle.
##
## It fills the whole space the battlefield has been given, behind it. The battlefield draws its
## own bright, chequered grid on top; everything outside that grid is this, a shade darker, so
## the squares that can be played on still stand out. Only made when the art pack is installed.

var board: Board

## [file, frame width, frame height, how tall it is drawn in squares, how far up the picture its foot is]
const KINDS := {
	"tree1": ["deco/tree1.png", 192, 256, 3.0, 0.86],
	"tree2": ["deco/tree2.png", 192, 256, 3.0, 0.86],
	"tree3": ["deco/tree3.png", 192, 192, 2.3, 0.8],
	"tree4": ["deco/tree4.png", 192, 192, 2.3, 0.8],
	"bush1": ["deco/bush1.png", 128, 128, 1.5, 0.62],
	"bush2": ["deco/bush2.png", 128, 128, 1.5, 0.6],
	"bush3": ["deco/bush3.png", 128, 128, 1.5, 0.62],
	"bush4": ["deco/bush4.png", 128, 128, 1.5, 0.6],
	"stump": ["deco/stump.png", 192, 256, 3.0, 0.75],
}


static func available() -> bool:
	return Sprites.grass() != null and Sprites.have("deco/bush1.png") and Sprites.have("deco/tree1.png")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## A steady number from 0 to 1 for a spot on the ground, so the same things grow in the same
## places every time (this is looks only; the battle has its own seeded dice).
static func _roll(i: int, j: int, salt: int) -> float:
	return float(absi(hash(Vector3i(i, j, salt))) % 10000) / 10000.0


func _draw() -> void:
	if board == null or board.cell <= 0.0:
		return
	var cell := board.cell
	# Where the playable grid sits, in this control's own coordinates.
	var origin: Vector2 = board.global_position - global_position + Vector2(0, Board.PAD_T * cell)
	var grid := Rect2(origin, Vector2(Sim.COLS, Sim.ROWS) * cell)
	# Grass over everything, laid on the same squares as the grid so the two join without a seam.
	var shade := Color(0.74, 0.8, 0.7)
	var i0 := int(floor(-origin.x / cell)) - 1
	var j0 := int(floor(-origin.y / cell)) - 1
	var i1 := int(ceil((size.x - origin.x) / cell)) + 1
	var j1 := int(ceil((size.y - origin.y) / cell)) + 1
	for i in range(i0, i1):
		for j in range(j0, j1):
			draw_texture_rect(Sprites.grass(), Rect2(origin + Vector2(i, j) * cell, Vector2(cell + 1, cell + 1)), false, shade)
	# Things growing on it, on a loose lattice, nearest last so they overlap properly. Nothing
	# stands on the grid itself: trees keep to the sides, bushes may also edge the strips above
	# and below it.
	var keep_clear := grid.grow(cell * 0.2)
	var step := cell * 0.8
	var spots: Array = []
	for i in range(int(floor(-origin.x / step)) - 1, int(ceil((size.x - origin.x) / step)) + 1):
		for j in range(int(floor(-origin.y / step)) - 1, int(ceil((size.y - origin.y) / step)) + 2):
			var p := origin + Vector2(float(i) + _roll(i, j, 1) * 0.7, float(j) + _roll(i, j, 2) * 0.7) * step
			if keep_clear.has_point(p):
				continue
			var beside := p.x < grid.position.x or p.x > grid.end.x
			var r := _roll(i, j, 3)
			var kind := ""
			if beside:
				if r < 0.3:
					kind = "tree%d" % (1 + int(_roll(i, j, 4) * 4.0))
				elif r < 0.6:
					kind = "bush%d" % (1 + int(_roll(i, j, 4) * 4.0))
				elif r < 0.64:
					kind = "stump"
			elif r < 0.3:
				kind = "bush%d" % (1 + int(_roll(i, j, 4) * 4.0))
			if kind == "":
				continue
			# The grid is drawn over all of this, so anything that would reach onto it would be
			# sliced off at its edge. Such a plant is simply left out. The sizes are the part of
			# each picture that is actually drawn on, in squares: [width, height].
			var body := Vector2(1.7, 2.5) if kind.begins_with("tree") else (Vector2(0.6, 0.5) if kind == "stump" else Vector2(0.85, 0.6))
			var drawn := Rect2(p.x - body.x * cell / 2.0, p.y - body.y * cell, body.x * cell, body.y * cell + cell * 0.12)
			if drawn.intersects(grid):
				continue
			spots.append([p, kind])
	spots.sort_custom(func(a, b): return a[0].y < b[0].y)
	for s in spots:
		var k: Array = KINDS[s[1]]
		var tex := Sprites._load(str(k[0]))
		if tex == null:
			continue
		var h := float(k[3]) * cell
		var w := h * float(k[1]) / float(k[2])
		# The first frame of the sheet, standing with its foot on the spot.
		draw_texture_rect_region(tex, Rect2(s[0] - Vector2(w / 2.0, h * float(k[4])), Vector2(w, h)), Rect2(0, 0, float(k[1]), float(k[2])))
