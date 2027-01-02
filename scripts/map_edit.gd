class_name MapEdit
extends Node
## Big changes to the map, from the lists of steps Claude sends (scripts/map_link.gd). The
## steps are worked out into `cells` first, each seeing what the ones before it did, and
## only put in the world all together: one step for Undo, or nothing at all on a mistake.
## A Node with the world's get_block and set_block_no_rebuild, so the map generator can
## build its houses and trees into it.

const MOST_CELLS := 300000
const REACH := 512
const LOWEST := Floors.LOWEST_Y
const HIGHEST := 100
## In `cells`, where a new object is: air, until a later step puts something else there.
const TAKEN := Vector3i(0, 0, -1)
const SIDES: Array[String] = ["east", "north", "west", "south"]   # the turns 0 to 3 of a ramp

var cells := {}                                       ## where -> Vector3i(shape, material, rot)
var objects := {}                                     ## the new ones: as VoxelWorld.objects
var joined := {}                                      ## those there already that get a belt or pictures, or lose them: the same
var belts := 0                                        ## how many belts were put on or taken off
var signs := 0                                        ## how many signs got other pictures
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
	for at: Vector3i in objects.keys():
		if not _is_whole(at):                            # a later step built over it
			objects.erase(at)
	for at: Vector3i in joined.keys():
		if not _stays(at):
			joined.erase(at)
	for at: Vector3i in cells:
		if cells[at] == TAKEN:
			cells[at] = Vector3i.ZERO
	return true

func _is_whole(at: Vector3i) -> bool:
	return ObjectRegistry.cells_of(at, objects[at]).all(func(cell: Vector3i) -> bool: return cells.get(cell) == TAKEN)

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
		"tunnel": _do_tunnel(step)
		"cave": _do_cave(step)
		"trees": _do_trees(step)
		"object": _do_object(step)
		"belt": _do_belt(step)
		"sign": _do_sign(step)
		_: error = "is no kind of step: use box, cells, wall, cylinder, replace, copy, ground, hill, house, trees, tunnel, cave, object, belt or sign"

# --- What the generator asks of a world ---------------------------------------

func get_block(x: int, y: int, z: int) -> Vector2i:
	var found := _at(_placed(Vector3i(x, y, z)))
	return Vector2i(found.x, found.y)

func set_block_no_rebuild(x: int, y: int, z: int, block: Vector2i, rot: int = 0) -> void:
	var now := 0 if block == Blocks.AIR else rot if ShapeRegistry.is_full_cube(block.x) else turned(rot, _turn)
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
	if not error and shape == NOT_SENT and mat == NOT_SENT:
		error = "needs a new material, a new shape or both"
	if error:
		return
	for x in range(box.position.x, box.end.x):
		for y in range(box.position.y, box.end.y):
			for z in range(box.position.z, box.end.z):
				var at := Vector3i(x, y, z)
				var was := _at(at)
				if was.x == ShapeRegistry.AIR or old_shape != NOT_SENT and was.x != old_shape or old_mat != NOT_SENT and was.y != old_mat:
					continue
				cells[at] = Vector3i.ZERO if NO_BLOCK in [shape, mat] else Vector3i(shape if shape >= 0 else was.x, mat if mat >= 0 else was.y, was.z)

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
	var also := {}                                      # the objects that are in it whole
	for list: Dictionary in [_world.objects, objects]:
		for at: Vector3i in list:
			if ObjectRegistry.cells_of(at, list[at]).all(func(cell: Vector3i) -> bool:
					return box.has(cell) and (cells.get(cell) == TAKEN if list == objects else not cells.has(cell))):
				also[at] = joined.get(at, list[at])
	_place_at(box.size, to, turns)
	for at: Vector3i in taken:
		var put: Vector3i = taken[at]
		set_block_no_rebuild(at.x, at.y, at.z, Vector2i(put.x, put.y), put.z)
	var now_at := {}
	for at: Vector3i in also:
		var object := {"id": also[at]["id"], "turn": (also[at]["turn"] + turns) % 4}
		if also[at].has("palette"):
			object["palette"] = also[at]["palette"]
		if also[at].has("engines"):
			object["engines"] = also[at]["engines"]
		if also[at].has("runs"):
			object["runs"] = true
		if also[at].has("pictures"):
			object["pictures"] = also[at]["pictures"]
		if also[at].has("loop"):
			object["loop"] = also[at]["loop"]
		var far := at + ObjectRegistry.size_of(also[at]["id"], also[at]["turn"]) - Vector3i.ONE
		now_at[at] = _placed(at - box.position).min(_placed(far - box.position))
		_stand(now_at[at], object)
	for at: Vector3i in now_at:                         # a belt is copied with both its wheels
		var other: Variant = also[at].get("belt")
		if not error and now_at.has(other):
			objects[now_at[at]] = Belts.with(objects[now_at[at]], now_at[other])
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
	if not error and (top < 0 or under < 0):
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
		var at := Vector3i(x, above, z)
		if _at(at).x != ShapeRegistry.AIR or cells.get(at) == TAKEN or _world.object_at(at) != null:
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

## Something that is not a block, stood in the middle of `at`.
func _do_object(step: Dictionary) -> void:
	var at := _spot(step.get("at"), "at")
	var id := str(step.get("object", ""))
	var turn := ObjectRegistry.FACES.find(str(step.get("faces", "south")))
	if not error and not ObjectRegistry.has(id):
		error = "has no such engine: %s" % id if id.begins_with(EngineShape.CODE) else "needs an object there is: %s" % (", ".join(ObjectRegistry.names()) if ObjectRegistry.names() else "there are none yet")
	if not error and turn < 0:
		error = "faces north, west, south or east, not %s" % step.get("faces")
	var palette := str(step.get("palette", ""))
	if not error and palette and not ObjectRegistry.is_palette(id, palette):
		error = "has no palette %s for the %s: use %s" % [palette, id, "one material for all of it, or three: top/frame/legs"
			if ObjectRegistry.is_table(id) else ", ".join(ObjectRegistry.palettes_of(id))]
	var runs: bool = step.get("runs", false) == true
	if not error and runs and not ObjectRegistry.facts(id).has("engine"):
		error = "has \"runs\", which is for an engine: the %s is none" % id
	if error:
		return
	var places := ObjectRegistry.places_of(id)
	if places:
		var on := str(step.get("on", places[0]))
		if not on in places:
			error = "has the %s on: %s. Not on %s" % [id, " or ".join(places), on]
			return
		var front: Vector3i = [Vector3i.FORWARD, Vector3i.LEFT, Vector3i.BACK, Vector3i.RIGHT][turn]
		var holds: Vector3i = {"floor": at + Vector3i.DOWN, "wall": at - front, "ceiling": at + Vector3i.UP}[on]
		if _at(holds).x == ShapeRegistry.AIR:
			error = "has nothing to put the %s on: %s is air (%s)" % [id, holds,
				"on a wall, the block behind it, away from where it faces" if on == "wall" else "the block %s it" % ("under" if on == "floor" else "over")]
			return
		id = ObjectRegistry.placed_as(id, on)
	var size := ObjectRegistry.size_of(id, turn)
	var object := {"id": id, "turn": turn}
	if palette:
		object["palette"] = palette
	if runs:
		object["runs"] = true
	_stand(at - Vector3i((size.x - 1) / 2, 0, (size.z - 1) / 2), object)

## A belt between two wheels, or none any more on one.
func _do_belt(step: Dictionary) -> void:
	var ends: Array = [step.get("remove")] if step.has("remove") else _list_of(step, "between")
	if not error and not step.has("remove") and ends.size() != 2:
		error = "needs between as two wheels' cells, or remove as one"
	var wheels: Array[Vector3i] = []
	for one: Variant in ends:
		var cell := _spot(one, "remove" if step.has("remove") else "between")
		if error:
			return
		var found := _object_in(cell)
		if found.is_empty() or not Belts.is_wheel(found[1]["id"]):
			error = "needs a belt wheel in %s (%s)" % [cell, ", ".join(Belts.WHEELS.keys())]
			return
		wheels.append(found[0])
	if error:
		return
	if step.has("remove"):
		var other: Variant = _object_in(wheels[0])[1].get("belt")
		if other == null:
			error = "has no belt to remove there"
			return
		for at: Vector3i in [wheels[0], other]:
			if _object_in(at):
				_set_object(at, Belts.without(_object_in(at)[1]))
	else:
		var one: Dictionary = _object_in(wheels[0])[1]
		var other: Dictionary = _object_in(wheels[1])[1]
		var why := Belts.trouble(wheels[0], one, wheels[1], other, _at, _object_in)
		if why:
			error = "cannot join %s and %s: %s" % [wheels[0], wheels[1], why]
			return
		_set_object(wheels[0], Belts.with(one, wheels[1]))
		_set_object(wheels[1], Belts.with(other, wheels[0]))
	belts += 1

## What is on the sweep board that the one in `at` is part of, all of it.
func _do_sign(step: Dictionary) -> void:
	var at := _spot(step.get("at"), "at")
	if error:
		return
	var all := {}                                       # the objects as the steps so far leave them
	for list: Dictionary in [_world.objects, objects]:
		for each: Vector3i in list:
			if ObjectRegistry.is_board(list[each]["id"]) and _object_in(each):
				all[each] = _object_in(each)[1]
	var sign_cells := SweepBoards.sign_at(all, at)
	if sign_cells.is_empty():
		error = "needs a sweep-board in %s" % at
		return
	if not step.has("loop"):
		var shown := _pictures_in(step, sign_cells.size())
		if not error:
			for i in sign_cells.size():
				_set_object(sign_cells[i], SweepBoards.with(all[sign_cells[i]], shown[i]))
			signs += 1
		return
	var loop := _list_of(step, "loop")
	if not error and (loop.is_empty() or loop.size() > SweepBoards.LOOP_MOST):
		error = "needs 1 to %d in its loop" % SweepBoards.LOOP_MOST
	var loops := sign_cells.map(func(_at: Vector3i) -> Array: return [])
	for each: Variant in loop:
		if error:
			return
		if not each is Dictionary:
			error = "has something in its loop that is not {icons, seconds}"
			return
		var seconds: Variant = each.get("seconds")
		if not (seconds is float or seconds is int) or seconds < SweepBoards.SECONDS_LEAST or seconds > SweepBoards.SECONDS_MOST:
			error = "needs seconds from %d to %d for each in its loop" % [SweepBoards.SECONDS_LEAST, SweepBoards.SECONDS_MOST]
			return
		var shown := _pictures_in({"size": step.get("size", SweepIcons.SMALL)}.merged(each, true), sign_cells.size())
		for i in shown.size():
			loops[i].append(shown[i].merged({"seconds": float(seconds)}))
	if error:
		return
	for i in sign_cells.size():
		_set_object(sign_cells[i], SweepBoards.with_loop(all[sign_cells[i]], loops[i]))
	signs += 1

## Icons for a whole sign, as each of its blocks has them (SweepBoards). [] if there is something wrong.
func _pictures_in(step: Dictionary, blocks: int) -> Array:
	var size := str(step.get("size", SweepIcons.SMALL))
	var icons := _list_of(step, "icons").duplicate()
	if not error and not size in [SweepIcons.SMALL, SweepIcons.LARGE]:
		error = "has a size that is not small or large"
	for icon: Variant in icons:
		if not error and not (icon is String and (icon == SweepBoards.BLANK or icon in SweepBoards.icons())):
			error = "has no icon %s: use %s, or \"\" for none" % [icon, ", ".join(SweepBoards.icons())]
	var slots := SweepIcons.slots(size, blocks)
	if not error and icons.size() > slots:
		error = "has %d icons, and that sign, %d blocks long, holds %d" % [icons.size(), blocks, slots]
	if error:
		return []
	while icons.size() < slots:
		icons.append(SweepBoards.BLANK)
	var row := blocks * 2
	return range(blocks).map(func(i: int) -> Dictionary:
		return {"size": size, "icons": [icons[i]] if size == SweepIcons.LARGE else
			[icons[i * 2], icons[i * 2 + 1], icons[row + i * 2], icons[row + i * 2 + 1]]})

## [where the object in this cell is, the object] as the steps so far leave it, or [].
func _object_in(cell: Vector3i) -> Array:
	if cells.get(cell) == TAKEN:
		for at: Vector3i in objects:
			if _is_whole(at) and cell in ObjectRegistry.cells_of(at, objects[at]):
				return [at, objects[at]]
		return []
	var there: Variant = _world.object_at(cell)
	return [there, joined.get(there, _world.objects[there])] if there != null and _stays(there) else []

func _set_object(at: Vector3i, object: Dictionary) -> void:
	if objects.has(at):
		objects[at] = object
	else:
		joined[at] = object

## Whether no step so far put anything where this object of the world is.
func _stays(at: Vector3i) -> bool:
	return ObjectRegistry.cells_of(at, _world.objects[at]).all(func(each: Vector3i) -> bool: return not cells.has(each))

func _stand(at: Vector3i, object: Dictionary) -> void:
	var its := ObjectRegistry.cells_of(at, object)
	for cell in its:
		var there: Variant = _world.object_at(cell)
		if there != null and _stays(there) or cells.get(cell) == TAKEN or _at(cell).x != ShapeRegistry.AIR or cell.y < LOWEST:
			error = "has no room for the %s, which is %d x %d x %d (x, y, z) there: %s is taken" % [object["id"],
				ObjectRegistry.size_of(object["id"], object["turn"]).x, ObjectRegistry.size_of(object["id"], object["turn"]).y,
				ObjectRegistry.size_of(object["id"], object["turn"]).z, cell]
			return
	for cell in its:
		cells[cell] = TAKEN
	objects[at] = object

## A way dug along a path of points, each where the feet are in the middle of it. Between two
## points it goes straight north, south, east or west, with stairs where it goes up or down,
## and level for a little at each point, so that others can branch off there.
func _do_tunnel(step: Dictionary) -> void:
	var path: Array[Vector3i] = []
	for one: Variant in _list_of(step, "path"):
		path.append(_spot(one, "path"))
	var wide := _number(step, "width", 3, 1, 15)
	var high := _number(step, "height", 3, 2, 15)
	var every := _number(step, "supports", 0, 0, 32)
	var wood := _block_of({"material": step.get("support_material", "wood")})
	var stairs := _block_of({"material": step.get("stairs_material", "stone"), "shape": "stairs-4"})
	var floor_mat := _id(step, "floor", MaterialRegistry.get_id, _materials)
	if not error and path.size() < 2:
		error = "needs a path of two points or more"
	if error:
		return
	var before := (wide - 1) / 2                       # to one side of the middle, and to the other
	var after := wide / 2
	var level := after + 1                            # of the way at each point
	var air := {}
	var put := {}                                     # stairs and floors
	var frames := {}
	for k in path.size() - 1:
		var from := path[k]
		var to := path[k + 1]
		var off := Vector3i(to.x - from.x, 0, to.z - from.z)
		var long := absi(off.x) + absi(off.z)
		if off.x != 0 and off.z != 0 or long == 0:
			error = "has to go straight north, south, east or west from point %d to %d: add a point at the corner" % [k + 1, k + 2]
			return
		var drop := to.y - from.y
		if drop != 0 and absi(drop) > long - 2 * level:
			error = "is too steep from point %d to %d: %d up or down needs a way of %d or more" % [k + 1, k + 2, absi(drop), absi(drop) + 2 * level]
			return
		var way := off / long
		var side := Vector3i(-way.z, 0, way.x).abs()
		var heights := PackedInt32Array()
		for i in long + 1:
			heights.append(from.y + roundi(drop * clampf(float(i - level) / maxi(long - 2 * level, 1), 0.0, 1.0)))
		# round a corner the whole square of it is dug
		var first := -after if k > 0 else 0
		var last := long + (after if k < path.size() - 2 else 0)
		for i in range(first, last + 1):
			var y := heights[clampi(i, 0, long)]
			var middle := Vector3i(from.x, y, from.z) + way * i
			var rise := 0                              # the way the stairs here go up: on, back or none
			if i >= 0 and i < long and heights[i + 1] > y:
				rise = 1
			elif i > 0 and i <= long and heights[i - 1] > y:
				rise = -1
			var top := high + absi(rise)
			for s in range(-before, after + 1):
				var foot := middle + side * s
				for up in top:
					air[foot + Vector3i.UP * up] = true
				if rise:
					var up_way := way * rise
					put[foot] = Vector3i(stairs.x, stairs.y, SIDES.find(["north", "west", "", "east", "south"][up_way.x + up_way.z * 2 + 2]))
				var under := foot + Vector3i.DOWN
				if floor_mat >= 0:
					put[under] = Vector3i(ShapeRegistry.get_id("cube"), floor_mat, 0)
				elif not Blocks.is_solid(_block_at(under)):
					put[under] = Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("stone"), 0)
			if every and i > 0 and i < long and i % every == 0:
				for s: int in [-before - 1, after + 1]:
					for up in top + 1:
						frames[middle + side * s + Vector3i.UP * up] = true
				for s in range(-before, after + 1):
					frames[middle + side * s + Vector3i.UP * top] = true
	for at: Vector3i in air:
		cells[at] = Vector3i.ZERO
	for at: Vector3i in put:
		if not air.has(at) or put[at].x == stairs.x:       # no floor where another part is dug below
			cells[at] = put[at]
	for at: Vector3i in frames:                       # let into the walls and the roof, out of the way
		if not air.has(at) and Blocks.is_solid(_block_at(at)):
			cells[at] = wood

func _block_at(at: Vector3i) -> Vector2i:
	var found := _at(at)
	return Vector2i(found.x, found.y)

## A hollow in the rock, longer, wider and higher by `size`, with uneven walls. Its floor is flat enough to walk.
func _do_cave(step: Dictionary) -> void:
	var center := _spot(step.get("center"), "center")
	var sent: Variant = step.get("size")
	var size := read_spot(sent)
	if not error and (size == NOWHERE or size.x < 4 or size.y < 3 or size.z < 4 or size.x > 100 or size.y > 60 or size.z > 100):
		error = "needs size as [x, y, z], from 4, 3 and 4 to 100, 60 and 100"
	if error:
		return
	var rough := FastNoiseLite.new()
	rough.seed = center.x * 73 + center.y * 179 + center.z * 283    # the same cave each time
	rough.frequency = 0.09
	var half := Vector3(size) * 0.5
	for x in range(-ceili(half.x), ceili(half.x) + 1):
		for z in range(-ceili(half.z), ceili(half.z) + 1):
			var floor_y := center.y + roundi(rough.get_noise_2d(x * 0.7, z * 0.7))
			for y in range(0, size.y + 1):
				var off := Vector3(x / half.x, float(y) / size.y, z / half.z).length()
				var at := Vector3i(center.x + x, floor_y + y, center.z + z)
				if off < 0.9 + 0.35 * rough.get_noise_3d(x, y, z) and at.y <= HIGHEST:
					cells[at] = Vector3i.ZERO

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
	return Vector3i.ZERO if mat < 0 or shape < 0 else Vector3i(shape, mat, rot)

const NOT_SENT := -1
const NO_BLOCK := -2

## A name's number; NO_BLOCK for "air", which is no number of a material (0 is the first of them);
## NOT_SENT for none sent, and `otherwise` is none either.
func _id(step: Dictionary, what: String, finder: Callable, names: Callable, otherwise: String = "") -> int:
	var sent: String = str(step.get(what, otherwise))
	if sent.is_empty():
		return NOT_SENT
	if sent == "air":
		return NO_BLOCK
	var id: int = finder.call(sent)
	if id < 0 and not error:
		error = "has no such %s as \"%s\": there are %s" % [what.trim_prefix("old_"), sent, ", ".join(names.call())]
	return id

static func _shapes() -> Array:
	return range(1, ShapeRegistry.known()).map(ShapeRegistry.get_name_of)

static func _materials() -> Array:
	return range(MaterialRegistry.known()).map(MaterialRegistry.get_name_of)

## A box of whole blocks between two corners, both in it, whichever way they are given.
class AABB3i:
	var position: Vector3i
	var size: Vector3i
	var end: Vector3i

	func _init(a: Vector3i, b: Vector3i) -> void:
		position = a.min(b)
		end = a.max(b) + Vector3i.ONE
		size = end - position

	func has(at: Vector3i) -> bool:
		return at.clamp(position, end - Vector3i.ONE) == at

	func volume() -> int:
		return size.x * size.y * size.z
