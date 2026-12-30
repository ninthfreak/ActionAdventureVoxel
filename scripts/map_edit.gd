class_name MapEdit
extends Node
## Big changes to the map, from the lists of steps Claude sends (scripts/map_link.gd). The
## steps are worked out into `cells` first, each seeing what the ones before it did, and
## only put in the world all together: one step for Undo, or nothing at all on a mistake.
## A Node with the world's get_block and set_block_no_rebuild, so the map generator can
## build its houses and trees into it.

const MOST_CELLS := 300000
const REACH := 512
const LOWEST := -20
const HIGHEST := 100
const SIDES: Array[String] = ["east", "north", "west", "south"]   # the turns 0 to 3 of a ramp

var cells := {}                                       ## where -> Vector3i(shape, material, rot)
var error := ""                                       ## what was wrong, if something was
var _world: Node
var _turn := 0                                        # what is put is turned so, about (0, 0),
var _shift := Vector3i.ZERO                           # and then moved
var _top := HIGHEST                                   # the highest there may be a block

func _init(world: Node) -> void:
	_world = world

func run(steps: Array) -> bool:
	_top = LOWEST
	for ck: Vector3i in _world.get_chunk_keys():
		_top = maxi(_top, (ck.y + 1) * ChunkData.SIZE)
	for i in steps.size():
		if not (steps[i] is Dictionary):
			error = "is not an object"
		else:
			_step(steps[i])
		if not error and cells.size() > MOST_CELLS:
			error = "makes it more than %d blocks: split it into several edits" % MOST_CELLS
		if error:
			error = "Step %d (%s) %s. Nothing was changed." % [i + 1, steps[i].get("do", "?") if steps[i] is Dictionary else "?", error]
			return false
		for at: Vector3i in cells:                       # the next step may look above this one
			_top = maxi(_top, at.y)
	return true

func _step(step: Dictionary) -> void:
	match step.get("do", ""):
		"box": _do_box(step)
		"cells": _do_cells(step)
		"wall": _do_wall(step)
		"cylinder": _do_cylinder(step)
		"replace": _do_replace(step)
		"copy": _do_copy(step)
		"ground": _do_ground(step)
		"hill": _do_hill(step)
		"house": _do_house(step)
		"trees": _do_trees(step)
		_: error = "is no kind of step: use box, cells, wall, cylinder, replace, copy, ground, hill, house or trees"

# --- What the generator asks of a world ---------------------------------------

func get_block(x: int, y: int, z: int) -> Vector2i:
	var found := _at(_placed(Vector3i(x, y, z)))
	return Vector2i(found.x, found.y)

func set_block_no_rebuild(x: int, y: int, z: int, block: Vector2i, rot: int = 0) -> void:
	var now := rot if ShapeRegistry.is_full_cube(block.x) or block == Blocks.AIR else turned(rot, _turn)
	cells[_placed(Vector3i(x, y, z))] = Vector3i(block.x, block.y, now)

func _placed(at: Vector3i) -> Vector3i:
	return _turn_about(at, _turn) + _shift

func _at(at: Vector3i) -> Vector3i:
	if cells.has(at):
		return cells[at]
	var block: Vector2i = _world.get_block(at.x, at.y, at.z)
	return Vector3i(block.x, block.y, _world.get_rot(at.x, at.y, at.z))

## Quarter turns to the left, seen from above: east goes to north.
static func _turn_about(at: Vector3i, turns: int) -> Vector3i:
	for i in turns:
		at = Vector3i(at.z, at.y, -at.x)
	return at

static func turned(rot: int, turns: int) -> int:
	if turns == 0:
		return rot
	var wanted := Basis(Vector3.UP, turns * PI * 0.5) * Orientations.basis_of(rot)
	for i in Orientations.COUNT:
		if Orientations.basis_of(i).is_equal_approx(wanted):
			return i
	return rot

# --- The steps ----------------------------------------------------------------

func _do_box(step: Dictionary) -> void:
	var box := _box_of(step)
	var put := _block_of(step)
	var part: String = str(step.get("part", "all"))
	var only: String = str(step.get("only", "any"))
	if not error and not part in ["all", "walls", "shell"]:
		error = "has a part that is not all, walls or shell"
	if not error and not only in ["any", "air", "blocks"]:
		error = "has an only that is not any, air or blocks"
	if error:
		return
	var last := box.end - Vector3i.ONE
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			for z in range(box.position.z, box.end.z):
				var side := x == box.position.x or x == last.x or z == box.position.z or z == last.z
				if part == "walls" and not side or part == "shell" and not side and y != box.position.y and y != last.y:
					continue
				var at := Vector3i(x, y, z)
				if only != "any" and (_at(at).x == ShapeRegistry.AIR) != (only == "air"):
					continue
				cells[at] = put

func _do_cells(step: Dictionary) -> void:
	var put := _block_of(step)
	for one: Variant in _list_of(step, "at"):
		var at := _spot(one, "at")
		if error:
			return
		cells[at] = put

func _do_wall(step: Dictionary) -> void:
	var from := _spot(step.get("from"), "from")
	var to := _spot(step.get("to"), "to")
	var high := _number(step, "height", 3, 1, 64)
	var put := _block_of(step)
	if error:
		return
	for at: Vector2i in Geometry2D.bresenham_line(Vector2i(from.x, from.z), Vector2i(to.x, to.z)):
		var y0: int = _surface(at.x, at.y) + 1 if step.get("on_ground", false) else from.y
		for y in range(y0, y0 + high):
			cells[Vector3i(at.x, y, at.y)] = put

func _do_cylinder(step: Dictionary) -> void:
	var center := _spot(step.get("center"), "center")
	var radius := _number(step, "radius", 0, 1, 64)
	var high := _number(step, "height", 1, 1, 100)
	var put := _block_of(step)
	if error:
		return
	var round_off := func(dx: int, dz: int) -> bool: return dx * dx + dz * dz <= (radius + 0.4) * (radius + 0.4)
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			if not round_off.call(dx, dz):
				continue
			if step.get("hollow", false) and round_off.call(absi(dx) + 1, dz) and round_off.call(dx, absi(dz) + 1):
				continue
			for y in high:
				cells[center + Vector3i(dx, y, dz)] = put

func _do_replace(step: Dictionary) -> void:
	var box := _box_of(step)
	var old_shape := _id(step, "old_shape", ShapeRegistry.get_id, _shapes)
	var old_mat := _id(step, "old_material", MaterialRegistry.get_id, _materials)
	var shape := _id(step, "shape", ShapeRegistry.get_id, _shapes)
	var mat := _id(step, "material", MaterialRegistry.get_id, _materials)
	if not error and shape < 0 and mat < 0:
		error = "needs a new material, a new shape or both"
	if error:
		return
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			for z in range(box.position.z, box.end.z):
				var at := Vector3i(x, y, z)
				var was := _at(at)
				if was.x == ShapeRegistry.AIR or old_shape >= 0 and was.x != old_shape or old_mat >= 0 and was.y != old_mat:
					continue
				cells[at] = Vector3i(0, 0, 0) if mat == 0 else Vector3i(shape if shape >= 0 else was.x, mat if mat >= 0 else was.y, was.z)

func _do_copy(step: Dictionary) -> void:
	var box := _box_of(step)
	var to := _spot(step.get("to_corner"), "to_corner")
	var turns := _number(step, "turn", 0, 0, 3)
	if error:
		return
	var taken := {}
	for x in box.size.x:
		for y in box.size.y:
			for z in box.size.z:
				var found := _at(box.position + Vector3i(x, y, z))
				if found.x != ShapeRegistry.AIR or step.get("with_air", false):
					taken[Vector3i(x, y, z)] = found
	_place_at(box.size, to, turns)
	for at: Vector3i in taken:
		var put: Vector3i = taken[at]
		set_block_no_rebuild(at.x, at.y, at.z, Vector2i(put.x, put.y), put.z)
	_place_at(Vector3i.ONE, Vector3i.ZERO, 0)

## From here on, what is put at (0, 0, 0) and up is turned, with its lowest corner at `to`.
func _place_at(size: Vector3i, to: Vector3i, turns: int) -> void:
	_turn = turns
	var far := _turn_about(Vector3i(size.x - 1, 0, size.z - 1), turns)
	_shift = to - Vector3i(mini(far.x, 0), 0, mini(far.z, 0))

func _do_ground(step: Dictionary) -> void:
	var from := _column_of(step.get("from"), "from")
	var top := _id(step, "material", MaterialRegistry.get_id, _materials, "grass")
	var under := _id(step, "under", MaterialRegistry.get_id, _materials, "dirt")
	if not error and (top <= 0 or under <= 0):
		error = "needs materials other than air"
	if error:
		return
	if step.has("heights"):
		var rows := _list_of(step, "heights")
		for j in rows.size():
			if not (rows[j] is Array):
				error = "needs heights as rows of numbers, one row for each z"
			for i in rows[j].size() if not error else 0:
				if not (rows[j][i] is float) or rows[j][i] < LOWEST + 5 or rows[j][i] > HIGHEST:
					error = "has a height that is not a number from %d to %d" % [LOWEST + 5, HIGHEST]
					return
				_column(from.x + i, from.y + j, int(rows[j][i]), top, under)
		return
	var to := _column_of(step.get("to"), "to")
	var y := _number(step, "y", LOWEST, LOWEST + 5, HIGHEST)
	var area := Rect2i(from, Vector2i.ZERO).expand(to)
	if not error and (area.size.x + 1) * (area.size.y + 1) > MOST_CELLS / 5:
		error = "is too large: split it into several edits"
	if error:
		return
	for x in range(area.position.x, area.end.x + 1):
		for z in range(area.position.y, area.end.y + 1):
			_column(x, z, y, top, under)

func _do_hill(step: Dictionary) -> void:
	var center := _column_of(step.get("center"), "center")
	var radius := _number(step, "radius", 0, 2, 64)
	var high := _number(step, "height", 0, -15, 40)
	if error:
		return
	for dx in range(-radius, radius + 1):
		for dz in range(-radius, radius + 1):
			var off := Vector2(dx, dz).length() / radius
			var more := roundi(high * (0.5 + 0.5 * cos(off * PI))) if off < 1.0 else 0
			if more == 0:
				continue
			var x := center.x + dx
			var z := center.y + dz
			var ground := _surface(x, z, true)
			if ground < LOWEST:
				continue
			var mat := _at(Vector3i(x, ground, z)).y
			_column(x, z, clampi(ground + more, LOWEST + 5, HIGHEST), mat, MaterialRegistry.get_id("dirt"))

## A column of ground, its top block at `y`: nothing above it, no hole below.
func _column(x: int, z: int, y: int, top: int, under: int) -> void:
	var cube := ShapeRegistry.get_id("cube")
	for above in range(y + 1, _top + 1):
		if _at(Vector3i(x, above, z)).x != ShapeRegistry.AIR:
			cells[Vector3i(x, above, z)] = Vector3i.ZERO
	cells[Vector3i(x, y, z)] = Vector3i(cube, top, 0)
	var solid := y - 4                                 # nothing below: a crust 4 thick
	for below in range(y - 4, LOWEST - 1, -1):
		var found := _at(Vector3i(x, below, z))
		if Blocks.is_solid(Vector2i(found.x, found.y)):
			solid = below
			break
	for below in range(solid + 1, y):
		cells[Vector3i(x, below, z)] = Vector3i(cube, under, 0)

func _do_house(step: Dictionary) -> void:
	var corner := _spot(step.get("corner"), "corner")
	var wide := _number(step, "size_x", 0, 5, 40)
	var deep := _number(step, "size_z", 0, 5, 40)
	var floors := _number(step, "floors", 1, 1, 5)
	var door := SIDES.find(str(step.get("door", "south")))
	var walls: String = str(step.get("walls", "brick"))
	var roof: String = str(step.get("roof", "pitched"))
	var style := {}
	for one: Dictionary in MapGenerator.WALL_SETS:
		if one["wall"][1] == walls:
			style = one.duplicate()
	if not error and style.is_empty():
		error = "has no such walls: use %s" % ", ".join(MapGenerator.WALL_SETS.map(func(one: Dictionary) -> String: return one["wall"][1]))
	if not error and door < 0:
		error = "has a door that is not north, east, south or west"
	if not error and not roof in ["pitched", "flat"]:
		error = "has a roof that is not pitched or flat"
	if error:
		return
	style["flat_chance"] = 1.0 if roof == "flat" else 0.0
	var turns := posmod(door - SIDES.find("south"), 4)  # the generator's door is on the south
	var size := Vector3i(wide, floors * Floors.HEIGHT, deep) if turns % 2 == 0 else Vector3i(deep, floors * Floors.HEIGHT, wide)
	for x in wide:
		for z in deep:
			for y in size.y + mini(wide, deep) / 2 + 1:
				cells[corner + Vector3i(x, y, z)] = Vector3i.ZERO
	_place_at(size, corner, turns)
	var maker := MapGenerator.new()
	maker.p = MapGenParams.new()
	maker._place_building(self, 0, 0, size.x, size.z, floors, style)
	_place_at(Vector3i.ONE, Vector3i.ZERO, 0)

func _do_trees(step: Dictionary) -> void:
	var kind: String = str(step.get("kind", "oak"))
	if not kind in ["oak", "birch"]:
		error = "has a kind that is not oak or birch"
	var maker := MapGenerator.new()
	for one: Variant in _list_of(step, "at"):
		var at := _column_of(one, "at")
		if error:
			return
		var y := _surface(at.x, at.y) + 1
		if y <= LOWEST:
			error = "has a tree at %s, where there is no ground" % at
		elif kind == "oak":
			maker._place_oak(self, at.x, at.y, y)
		else:
			maker._place_birch(self, at.x, at.y, y)

## The highest solid block of a column, LOWEST - 1 if there is none; `under_trees`: which is
## not part of a tree.
func _surface(x: int, z: int, under_trees: bool = false) -> int:
	var tree := [MaterialRegistry.get_id("leaves"), MaterialRegistry.get_id("wood")]
	for y in range(_top, LOWEST - 1, -1):
		var found := _at(Vector3i(x, y, z))
		if Blocks.is_solid(Vector2i(found.x, found.y)) and not (under_trees and found.y in tree):
			return y
	return LOWEST - 1

# --- Reading what was sent ----------------------------------------------------
# Each gives something harmless and says so in `error` when it is wrong.

func _spot(sent: Variant, what: String) -> Vector3i:
	var out := read_spot(sent)
	if out == NOWHERE and not error:
		error = "needs %s as [x, y, z], x and z within %d and y from %d to %d" % [what, REACH, LOWEST, HIGHEST]
	return out

const NOWHERE := Vector3i(999999, 0, 0)

static func read_spot(sent: Variant) -> Vector3i:
	if not (sent is Array) or sent.size() != 3 or not sent.all(func(n: Variant) -> bool: return n is float or n is int):
		return NOWHERE
	var out := Vector3i(roundi(sent[0]), roundi(sent[1]), roundi(sent[2]))
	return out if absi(out.x) <= REACH and absi(out.z) <= REACH and out.y >= LOWEST and out.y <= HIGHEST else NOWHERE

func _column_of(sent: Variant, what: String) -> Vector2i:
	var at := read_spot([sent[0], 0, sent[1]]) if sent is Array and sent.size() == 2 else NOWHERE
	if at == NOWHERE and not error:
		error = "needs %s as [x, z], both within %d" % [what, REACH]
	return Vector2i(at.x, at.z)

func _box_of(step: Dictionary) -> AABB3i:
	var out := AABB3i.new(_spot(step.get("from"), "from"), _spot(step.get("to"), "to"))
	if not error and out.volume() > MOST_CELLS * 4:
		error = "is too large: split it into several edits"
	return out

func _number(step: Dictionary, what: String, otherwise: int, least: int, most: int) -> int:
	var sent: Variant = step.get(what, otherwise)
	if not (sent is float or sent is int) or sent < least or sent > most:
		if not error:
			error = "needs %s from %d to %d" % [what, least, most]
		return least
	return roundi(sent)

func _list_of(step: Dictionary, what: String) -> Array:
	var sent: Variant = step.get(what)
	if not (sent is Array) and not error:
		error = "needs a list for %s" % what
	return sent if sent is Array else []

## The block a step puts: Vector3i(shape, material, rot); material "air" takes blocks away.
func _block_of(step: Dictionary) -> Vector3i:
	if not step.has("material") and not error:
		error = "needs a material"
	var mat := _id(step, "material", MaterialRegistry.get_id, _materials, "air")
	var shape := _id(step, "shape", ShapeRegistry.get_id, _shapes, "cube")
	var rot := _number(step, "rot", 0, 0, Orientations.COUNT - 1)
	if step.has("rises"):
		rot = SIDES.find(str(step["rises"]))
		if rot < 0 and not error:
			error = "has a rises that is not north, east, south or west"
	return Vector3i.ZERO if mat <= 0 or shape <= 0 else Vector3i(shape, mat, rot)

## A name's number, 0 for "air"; -1 for none sent, and `otherwise` is none either.
func _id(step: Dictionary, what: String, finder: Callable, names: Callable, otherwise: String = "") -> int:
	var sent: String = str(step.get(what, otherwise))
	if sent.is_empty():
		return -1
	if sent == "air":
		return 0
	var id: int = finder.call(sent)
	if id < 0 and not error:
		error = "has no such %s as \"%s\": there are %s" % [what.trim_prefix("old_"), sent, ", ".join(names.call())]
	return id

static func _shapes() -> Array:
	return range(1, ShapeRegistry.count()).map(ShapeRegistry.get_name_of)

static func _materials() -> Array:
	return range(1, MaterialRegistry.count()).map(MaterialRegistry.get_name_of)

## A box of whole blocks between two corners, both in it, whichever way they are given.
class AABB3i:
	var position: Vector3i
	var size: Vector3i
	var end: Vector3i

	func _init(a: Vector3i, b: Vector3i) -> void:
		position = a.min(b)
		end = a.max(b) + Vector3i.ONE
		size = end - position

	func volume() -> int:
		return size.x * size.y * size.z
