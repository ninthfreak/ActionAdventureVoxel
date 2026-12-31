@tool
class_name BlockShape
extends RefCounted

## A block's shape (SPEC.md section 7.9): a few parts (HeldItemShape's box, wedge, cylinder, outline...) in one cell of
## the game's world, 1 m each way, and nothing else. Shape and material are apart (owner, 2026-12): a block has no
## color and no texture; the game puts a material on it where it is placed (its renderer plan: a placed block is a
## shape, a material and a turn). The game reads each shape as a .glb (BlockGlb), by its id.
##
## A block is kept as a GarmentItem of the slot BLOCK (its id, name and parts; nothing else of an item is used or
## saved), so that the Items tab's handles, panels and undo work on it as they do on a held item.
##
## The cell, in the figure's units (24 a meter; SPEC.md section 2): x across from -12 to 12, y front (-12) to back (12),
## z up from 0 to 24. In Godot (and in the .glb) a block is x and z from -0.5 to 0.5, y up from 0 to 1, and its front
## faces -z: the same turn of the axes as a figure's (FigureAxes.direction_to_godot), at a meter a unit.
##
## The first fourteen starter blocks are the shapes of PrismCraft, the block tool before this one, standing as its exports
## did (a ramp and the stairs rise toward Godot's +x; a gable's ridge runs along z): made of parts here, so a 45-degree
## edge is one straight face and a block is a few dozen triangles at most. Where PrismCraft's 32 steps a block put an
## edge, the outline's 16 a block do not reach, the nearest is taken: the diagonal wall is a quarter of a block thick
## (PrismCraft's 7/32), the pipe's bend starts 1/16 in from the corner (its 3/32).
##
## Three more are the owner's (2026-12): the two halves of a ramp half as steep, the lower rising from the floor to half a
## block and the upper from half a block to the top, toward +x as the ramp does; and a square post a quarter block wide.

const CELL := 24.0                      ## a block, across, deep and tall, in the figure's units
const HALF := 12.0
const OUTSIDE_BY := 0.01                ## how far past the cell a corner may be before the block is said to reach out
const CATEGORY := "block"

## The starter blocks, as the game asks for them (their ids), with their names.
const STARTERS: Array[String] = ["cube", "ramp", "gable", "diagwall", "diamond", "chamfered", "cross", "panel",
	"slab_quarter", "slab_half", "stairs_4", "pipe_quarter", "octagon_full", "octagon_half", "ramp_low", "ramp_high",
	"post"]
const STARTER_NAMES := {"cube": "Cube", "ramp": "Ramp", "gable": "Gable", "diagwall": "Diagonal wall",
	"diamond": "Diamond", "chamfered": "Chamfered", "cross": "Cross", "panel": "Panel", "slab_quarter": "Quarter slab",
	"slab_half": "Half slab", "stairs_4": "Stairs", "pipe_quarter": "Pipe bend", "octagon_full": "Octagon",
	"octagon_half": "Thin octagon", "ramp_low": "Gentle ramp lower half", "ramp_high": "Gentle ramp upper half",
	"post": "Square post", "picture_panel": "Picture panel"}
## A stock shape beyond PrismCraft's (owner, 2026-12): the picture panel a portrait hangs on (Portrait;
## GameFile.keep_portrait), a thin board at the back of its cell (its front, -z, faces the room) with a raised edge as
## wide as the frame painted into a portrait. A portrait's material is laid on by the block, a meter a repeat, so the
## whole picture covers the front, and the painted frame falls on the raised edge. Not a starter: a game gets it when
## the first portrait is kept, or from the Blocks tab's stock shapes.
const PICTURE_PANEL := "picture_panel"
## The picture panel's raised edge, a share of the block: Portrait.BORDER of its SIZE.
const PICTURE_EDGE := 3.0 / 32.0
const PICTURE_BOARD := 1.0 / 32.0          ## how thick the board is
const PICTURE_RAISE := 1.0 / 32.0          ## how far the edge stands out of it
## Every stock shape the Blocks tab offers: the starters, then the picture panel.
const STOCK: Array[String] = ["cube", "ramp", "gable", "diagwall", "diamond", "chamfered", "cross", "panel",
	"slab_quarter", "slab_half", "stairs_4", "pipe_quarter", "octagon_full", "octagon_half", "ramp_low", "ramp_high", "post",
	"picture_panel"]


## A block of these parts.
static func make(id: String, name: String, parts: Array) -> GarmentItem:
	var it := GarmentItem.new()
	it.id = id
	it.name = name
	it.slot = GarmentItem.BLOCK
	it.category = CATEGORY
	it.palettes = {GarmentItem.DEFAULT_PALETTE: {GarmentItem.DEFAULT_ROLE: GameColors.DEFAULT}}
	it.parts = parts
	return it


## What the game file keeps of a block: its name and parts.
static func to_json(it: GarmentItem) -> Dictionary:
	var parts: Array = []
	for p in it.parts:
		var one: Dictionary = (p as Dictionary).duplicate(true)
		one.erase("role")                                # a block has no colors
		parts.append(one)
	return {"name": it.name, "parts": parts}


static func from_json(id: String, data: Dictionary) -> GarmentItem:
	var parts: Array = []
	for raw in (data.get("parts", []) as Array):
		if raw is Dictionary:
			parts.append(HeldItemShape.clean_part(raw, GarmentItem.DEFAULT_ROLE))
	return make(id, String(data.get("name", id)), parts)


## A block's name for a new one: the next free "Block 2", "Block 3"...
static func free_name(game: GameFile, base: String = "Block") -> String:
	var taken := {}
	for id in game.item_ids_made_on(GarmentItem.BLOCK):
		taken[game.item(id).name] = true
	if not taken.has(base):
		return base
	var n := 2
	while taken.has("%s %d" % [base, n]):
		n += 1
	return "%s %d" % [base, n]


# ------------------------------------------------------------------------------------------- the starters ---

## The starter blocks, in order.
static func starters() -> Array[GarmentItem]:
	var out: Array[GarmentItem] = []
	for id in STARTERS:
		out.append(starter(id))
	return out


static func starter(id: String) -> GarmentItem:
	var parts: Array = []
	match id:
		"cube": parts = [_box(-0.5, 0.5, 0.0, 1.0, -0.5, 0.5)]
		"panel": parts = [_box(-0.5, 0.5, 0.0, 1.0 / 32.0, -0.5, 0.5)]
		"picture_panel":
			var e := PICTURE_EDGE
			var back := 0.5 - PICTURE_BOARD
			var front := back - PICTURE_RAISE
			parts = [_box(-0.5, 0.5, 0.0, 1.0, back, 0.5),
				_box(-0.5, 0.5, 1.0 - e, 1.0, front, back), _box(-0.5, 0.5, 0.0, e, front, back),
				_box(-0.5, -0.5 + e, e, 1.0 - e, front, back), _box(0.5 - e, 0.5, e, 1.0 - e, front, back)]
		"slab_quarter": parts = [_box(-0.5, 0.5, 0.0, 0.25, -0.5, 0.5)]
		"slab_half": parts = [_box(-0.5, 0.5, 0.0, 0.5, -0.5, 0.5)]
		"stairs_4":
			for k in 4:
				parts.append(_box(-0.5 + 0.25 * k, -0.25 + 0.25 * k, 0.0, 0.25 * (k + 1), -0.5, 0.5))
		"cross":
			parts = [_box(-0.5, 0.5, 0.0, 1.0, -0.25, 0.25), _box(-0.25, 0.25, 0.0, 1.0, -0.5, -0.25),
				_box(-0.25, 0.25, 0.0, 1.0, 0.25, 0.5)]
		"ramp": parts = [_slope(-0.5, 0.5, 1.0, true)]
		"ramp_low": parts = [_slope(-0.5, 0.5, 0.5, true)]
		"ramp_high": parts = [_box(-0.5, 0.5, 0.0, 0.5, -0.5, 0.5), _slope(-0.5, 0.5, 0.5, true, 0.5)]
		"post": parts = [_box(-0.125, 0.125, 0.0, 1.0, -0.125, 0.125)]
		"gable": parts = [_slope(-0.5, 0.0, 0.5, true), _slope(0.0, 0.5, 0.5, false)]
		"octagon_full": parts = [_post(1.0)]
		"octagon_half": parts = [_post(0.5)]
		"diamond": parts = [_plan([[0.0, -0.5], [0.5, 0.0], [0.0, 0.5], [-0.5, 0.0]])]
		"chamfered":
			var c := 0.375
			parts = [_plan([[-c, -0.5], [c, -0.5], [0.5, -c], [0.5, c], [c, 0.5], [-c, 0.5], [-0.5, c], [-0.5, -c]])]
		"diagwall":
			parts = [_plan([[-0.5, -0.5], [-0.5, -0.25], [0.25, 0.5], [0.5, 0.5], [0.5, 0.25], [-0.25, -0.5]])]
		"pipe_quarter":                              # a quarter of a ring round the block's (+x, +z) corner
			parts = [_plan([[-0.5, 0.5], [-0.5, 0.0625], [0.0625, -0.5], [0.5, -0.5], [0.5, -0.4375],
				[0.125, -0.4375], [-0.4375, 0.125], [-0.4375, 0.5]])]
	return make(id, String(STARTER_NAMES.get(id, id)), parts)


## A box from x0 to x1, y0 to y1 (up) and z0 to z1, in Godot's axes and meters.
static func _box(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> Dictionary:
	var part := HeldItemShape.new_part("box", GarmentItem.DEFAULT_ROLE)
	part["position"] = [-0.5 * (x0 + x1) * CELL, 0.5 * (z0 + z1) * CELL, 0.5 * (y0 + y1) * CELL]
	part["size"] = [(x1 - x0) * CELL, (z1 - z0) * CELL, (y1 - y0) * CELL]
	return part


## A wedge from x0 to x1 (Godot), the whole depth, `tall` high at one end: at x1 if `up_to_x1`, else at x0. It stands
## `from` up.
static func _slope(x0: float, x1: float, tall: float, up_to_x1: bool, from: float = 0.0) -> Dictionary:
	var part := HeldItemShape.new_part("wedge", GarmentItem.DEFAULT_ROLE)
	part["position"] = [-0.5 * (x0 + x1) * CELL, 0.0, (from + 0.5 * tall) * CELL]
	part["size"] = [CELL, (x1 - x0) * CELL, tall * CELL]          # turned a quarter: its depth runs across
	part["rotation"] = [0.0, 0.0, 90.0 if up_to_x1 else -90.0]    # its tall back toward Godot's +x (our -x), or -x
	return part


## An eight-sided post the block's height, `wide` across (Godot meters), its flat sides square to the block's.
static func _post(wide: float) -> Dictionary:
	var part := HeldItemShape.new_part("cylinder", GarmentItem.DEFAULT_ROLE)
	part["sides"] = 8
	part["position"] = [0.0, 0.0, HALF]
	part["size"] = [wide * CELL, wide * CELL, CELL]
	return part


## A shape seen from above (points [x, z] in Godot meters, on sixteenths of a block), the block's height: an outline
## part laid flat, its thickness standing up.
static func _plan(points: Array) -> Dictionary:
	var part := HeldItemShape.new_part("outline", GarmentItem.DEFAULT_ROLE)
	part["position"] = [0.0, 0.0, HALF]
	part["size"] = [CELL, CELL, CELL]
	part["rotation"] = [90.0, 0.0, 0.0]
	var grid: Array = []
	for p in points:                                 # across = 0.5 - x, up = 0.5 - z (the part is tipped forward)
		grid.append([int(round((0.5 - float(p[0])) * HeldItemShape.GRID)),
			int(round((0.5 - float(p[1])) * HeldItemShape.GRID))])
	part["points"] = grid
	return part


# ---------------------------------------------------------------------------------------------- turning ---

## Turn the whole block a quarter turn about its upright axis, `steps` times (one step: a quarter turn
## anticlockwise seen from above; -1 the other way). Every part's place and turn go round with it.
static func turn_quarter(it: GarmentItem, steps: int) -> void:
	var deg := 90.0 * steps
	var r := Vec64.rz(deg)
	for p in it.parts:
		var part: Dictionary = p
		var at: Array = part["position"]
		var moved := Vec64.apply(r, Vec64.v(float(at[0]), float(at[1]), float(at[2])))
		part["position"] = [_clean(moved[0]), _clean(moved[1]), float(at[2])]
		var rot: Array = (part["rotation"] as Array).duplicate()
		rot[2] = _angle(float(rot[2]) + deg)
		part["rotation"] = rot


## Turn the whole block upside down (over about its across axis): what was at the bottom is at the top.
static func turn_upside_down(it: GarmentItem) -> void:
	for p in it.parts:
		var part: Dictionary = p
		var at: Array = part["position"]
		part["position"] = [float(at[0]), _clean(-float(at[1])), _clean(CELL - float(at[2]))]
		var rot: Array = part["rotation"]                # Rx(180) Rz(c) Ry(b) Rx(a) = Rz(-c) Ry(-b) Rx(a + 180)
		part["rotation"] = [_angle(float(rot[0]) + 180.0), _angle(-float(rot[1])), _angle(-float(rot[2]))]


static func _angle(deg: float) -> float:
	var a := fposmod(deg + 180.0, 360.0) - 180.0
	return 180.0 if is_equal_approx(a, -180.0) else _clean(a)


static func _clean(v: float) -> float:
	var r := snappedf(v, 0.001)
	return 0.0 if r == 0.0 else r


# -------------------------------------------------------------------------------------------- the shape ---

## A point of the block (the figure's units) in Godot's axes, in meters.
static func godot_point(p: PackedFloat64Array, at: int = 0) -> Vector3:
	return Vector3(-p[at], p[at + 2], p[at + 1]) / CELL


## The block's faces in Godot's axes and meters: [{pts: PackedVector3Array, normal: Vector3}], each turned outward
## (anticlockwise seen from outside). Parts overlap as they do in an item: nothing is cut away.
static func faces(it: GarmentItem) -> Array:
	var out: Array = []
	for q in HeldItemShape.polygons(it, {}):
		var flat: PackedFloat64Array = q["pts"]
		var pts := PackedVector3Array()
		for k in flat.size() / 3:
			pts.append(godot_point(flat, 3 * k))
		var normal := Vector3.ZERO                        # Newell's: sound for a face of any number of corners
		for k in pts.size():
			var a := pts[k]
			var b := pts[(k + 1) % pts.size()]
			normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		if normal.length() < 1e-9:
			continue
		out.append({"pts": pts, "normal": normal.normalized()})
	return out


## The parts (by number) that reach outside the block's cell: a block must fit its cell to be exported.
static func parts_outside(it: GarmentItem) -> Array:
	var out: Array = []
	for i in it.parts.size():
		for flat in HeldItemShape.part_polygons(it.parts[i]):
			if _outside(flat, bool((it.parts[i] as Dictionary).get("mirror", false))):
				out.append(i)
				break
	return out


static func _outside(flat: PackedFloat64Array, mirrored: bool) -> bool:
	for k in flat.size() / 3:
		var x := absf(flat[3 * k]) if mirrored else flat[3 * k]
		if absf(x) > HALF + OUTSIDE_BY or absf(flat[3 * k + 1]) > HALF + OUTSIDE_BY \
				or flat[3 * k + 2] < -OUTSIDE_BY or flat[3 * k + 2] > CELL + OUTSIDE_BY:
			return true
	return false


## How much of the cell the block fills (0 to 1, a cube 1), counting where parts overlap twice.
static func volume(it: GarmentItem) -> float:
	var v := 0.0
	for f in faces(it):
		var pts: PackedVector3Array = f["pts"]
		for k in range(1, pts.size() - 1):
			v += pts[0].dot(pts[k].cross(pts[k + 1])) / 6.0
	return v


## How many triangles the block's .glb will have.
static func triangle_count(it: GarmentItem) -> int:
	var n := 0
	for f in faces(it):
		n += (f["pts"] as PackedVector3Array).size() - 2
	return n
