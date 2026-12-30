class_name BlockTable
extends Node3D

## A table, placed like a block; tables side by side join into one (owner, 2026-12: "put multiple tables together, but
## maintain 4 legs as long as the shape is square. I'd want to be able to apply multiple materials to it."; SPEC.md
## section 7.14). It is three materials, by name: its top, its frame (the band under the top) and its legs. A game
## copies this file in.
##
##   BlockTable.load_materials("res://materials/materials.json")   once: the materials the editor exports
##   BlockTable.make([Vector2i.ZERO], {"top": "oak-plank", "legs": "steel"})   a table a block big (or make(): the
##                              usual one; the editor's table.json is such a dictionary)
##   join(other)                the table beside it, of the same materials, joins it (the caller frees the other)
##   split_at(cell)             a block of it was broken: what is left, a table for each piece it falls into
##   set_materials({"legs": "wood"})   other materials, the ones not named as they were
##   to_dict() / from_dict(d)   what the game saves
##   BlockTable.look = func(name: String) -> Material: ...   the game's own materials, in place of plain Godot ones
##
## Its cells are blocks counted from the node, Vector2i(x, z), a meter each; the node stands at the middle of the
## floor of its cell (0, 0). Joining and breaking never move the node or number the cells anew.
##
## A leg stands at each outside corner of the shape: any square or rectangle has four, an L five, a U six. The boards
## run along the longer side, and the grain up the legs: the picture is laid by the table (the mesh's UVs are meters),
## not by the world, as a block's is. The game's own material should lay its picture by UV too, divided by the
## material's world_size.
##
## Everything it draws is one mesh in one child node, Parts, made again when the table changes; it does nothing each
## frame. What the game adds to the node (a collider) stays, and fitting it is the game's.

const DEFAULTS := {"top": "oak-plank", "frame": "wood", "legs": "wood"}
const PIECES: Array[String] = ["top", "frame", "legs"]
const VERSION := 1
const PARTS := "Parts"
const FILE := "table.json"               ## what the editor exports: DEFAULTS as the game file has them
const MAX_CELLS := 64
# A real table's sizes, in meters.
const HEIGHT := 0.75
const TOP := 0.04                        ## how thick the top is
const EDGE := 0.02                       ## how far the top stops short of an open side of its cell
const FRAME := 0.09                      ## how tall the frame is
const FRAME_THICK := 0.025
const FRAME_BACK := 0.06                 ## the frame's outside, in from the cell's side
const LEG := 0.07
const LEG_BACK := 0.05                   ## a leg's outside: a centimeter proud of the frame
const MISSING_COLOR := "warm gray 3"     ## a material nobody loaded
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## The game's own materials: called with a material's name, gives the Material to draw it with (null: the plain one).
static var look := Callable()

static var _roster := {}                 # name -> {"picture": a texture or its file's path, "world_size", "pass"}
static var _made := {}                   # name -> StandardMaterial3D, the first time a table shows it

var cells: Array[Vector2i] = [Vector2i.ZERO]
var materials: Dictionary = DEFAULTS.duplicate()

var _parts: MeshInstance3D = null


static func make(at: Array = [Vector2i.ZERO], of: Dictionary = {}) -> BlockTable:
	var made := BlockTable.new()
	made.cells = _clean_cells(at)
	made.set_materials(of)
	return made


func _init() -> void:
	name = "Table"


## Other materials, by name; the ones not named stay.
func set_materials(of: Dictionary) -> void:
	for piece in PIECES:
		var id: Variant = of.get(piece)
		if id is String and not id.is_empty():
			materials[piece] = id
	_build()


# ---------------------------------------------------------------------------------------------------- joining

## The table beside this one joins it: this one takes its cells, and the caller frees it. False, and nothing changed,
## if it is of other materials, does not stand on the same blocks' grid and floor, has no side against this one, or
## overlaps it, or if the two are more than MAX_CELLS. Both are under one parent; either may be turned a quarter turn.
func join(other: BlockTable) -> bool:
	if other == null or other == self or cells.size() + other.cells.size() > MAX_CELLS or other.materials != materials:
		return false
	var there := transform.affine_inverse() * other.transform
	var theirs: Array[Vector2i] = []
	var touching := false
	for cell in other.cells:
		var at := there * Vector3(cell.x, 0.0, cell.y)
		var mine := Vector2i(roundi(at.x), roundi(at.z))
		if at.distance_to(Vector3(mine.x, 0.0, mine.y)) > 0.01 or cells.has(mine):
			return false
		theirs.append(mine)
		for side in SIDES:
			touching = touching or cells.has(mine + side)
	if not touching:
		return false
	cells.append_array(theirs)
	cells = _clean_cells(cells)
	_build()
	return true


## The block in this cell was broken. This table keeps the first piece of what is left; each other piece is a new
## table, returned, placed where it was under this one's parent (the caller adds it there). Breaking the only block
## leaves this table as it is: the caller frees it.
func split_at(cell: Vector2i) -> Array[BlockTable]:
	var out: Array[BlockTable] = []
	if cells.size() == 1 or not cells.has(cell):
		return out
	var left := cells.duplicate()
	left.erase(cell)
	var pieces := groups(left)
	cells = _clean_cells(pieces[0])
	_build()
	for k in range(1, pieces.size()):
		var piece := make(pieces[k], materials)
		piece.transform = transform
		out.append(piece)
	return out


## Cells sorted into the pieces that hang together side by side (a corner alone does not hold).
static func groups(of: Array) -> Array:
	var left := {}
	for cell in _clean_cells(of):
		left[cell] = true
	var out := []
	while not left.is_empty():
		var piece: Array[Vector2i] = [left.keys()[0]]
		left.erase(piece[0])
		var k := 0
		while k < piece.size():
			for side in SIDES:
				if left.erase(piece[k] + side):
					piece.append(piece[k] + side)
			k += 1
		out.append(piece)
	return out


## Each cell once, in one order whatever order they came in.
static func _clean_cells(raw: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in raw:
		if not out.has(cell):
			out.append(cell)
	out.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	return out


# ---------------------------------------------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {"version": VERSION, "cells": cells.map(func(c: Vector2i) -> Array: return [c.x, c.y]),
		"top": materials["top"], "frame": materials["frame"], "legs": materials["legs"]}


## Put a saved table back. False, and nothing changed, for cells that are no table.
func from_dict(d: Dictionary) -> bool:
	var raw: Variant = d.get("cells")
	if not raw is Array or raw.is_empty() or raw.size() > MAX_CELLS:
		return false
	var saved := []
	for pair in raw:
		if not pair is Array or pair.size() != 2 or not (pair[0] is float or pair[0] is int) \
				or not (pair[1] is float or pair[1] is int):
			return false
		saved.append(Vector2i(int(pair[0]), int(pair[1])))
	if groups(saved).size() != 1:
		return false
	cells = _clean_cells(saved)
	set_materials(d)
	return true


# ---------------------------------------------------------------------------------------------------- materials

## The materials the editor exports, from its materials.json (each one's picture beside it, read the first time a
## table shows it). How many, or -1 if the file cannot be read.
static func load_materials(path: String) -> int:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("materials") is Array:
		push_error("no materials in %s" % path)
		return -1
	var found := {}
	for entry in data["materials"]:
		if entry is Dictionary and not String(entry.get("name", "")).is_empty():
			found[String(entry["name"])] = {"picture": path.get_base_dir().path_join(String(entry["name"]) + ".png"),
				"world_size": float(entry.get("world_size", 1.0)), "pass": String(entry.get("pass", "opaque"))}
	use(found)
	return found.size()


## The materials to draw tables with: name -> {"picture": a Texture2D or a PNG's path, "world_size": meters a repeat,
## "pass": "opaque", "cutout" or "transparent"}. A table already made shows them after refresh().
static func use(roster: Dictionary) -> void:
	_roster = roster
	_made = {}


## The Material a table draws a material with: the game's own (look), or a plain Godot one.
static func material_of(id: String) -> Material:
	if look.is_valid():
		var own: Variant = look.call(id)
		if own is Material:
			return own
	if not _made.has(id):
		var entry: Dictionary = _roster.get(id, {})
		var m := StandardMaterial3D.new()
		m.roughness = 0.9
		var picture := _picture_of(entry.get("picture"))
		if picture == null:
			m.albedo_color = GameColors.color(MISSING_COLOR)
		else:
			m.albedo_texture = picture
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			m.uv1_scale = Vector3.ONE / maxf(0.01, float(entry.get("world_size", 1.0)))
			match String(entry.get("pass", "opaque")):
				"cutout":
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				"transparent":
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		_made[id] = m
	return _made[id]


static func _picture_of(source: Variant) -> Texture2D:
	if source is Texture2D:
		return source
	if not source is String:
		return null
	if ResourceLoader.exists(source):
		return load(source) as Texture2D
	if not FileAccess.file_exists(source):
		return null
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(source)) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Draw it with the materials as they are now (after use, load_materials or a new look).
func refresh() -> void:
	for k in PIECES.size():
		_parts.set_surface_override_material(k, material_of(materials[PIECES[k]]))


# ---------------------------------------------------------------------------------------------------- the shape

## The outside corners of the shape, where its legs stand: [cell, Vector2i(which way in x, in z)] each.
func corners() -> Array:
	var out := []
	for cell in cells:
		for x: int in [-1, 1]:
			for z: int in [-1, 1]:
				if not cells.has(cell + Vector2i(x, 0)) and not cells.has(cell + Vector2i(0, z)):
					out.append([cell, Vector2i(x, z)])
	return out


## Whether the boards run along x (else z): the longer side; x where the two are as long.
func boards_along_x() -> bool:
	var low := cells[0]
	var high := cells[0]
	for cell in cells:
		low = low.min(cell)
		high = high.max(cell)
	return high.x - low.x >= high.y - low.y


func _build() -> void:
	if _parts == null:
		_parts = MeshInstance3D.new()
		_parts.name = PARTS
		add_child(_parts)
	var grain := Vector3.AXIS_X if boards_along_x() else Vector3.AXIS_Z
	var mesh := ArrayMesh.new()
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	_slab(top, [EDGE], func(cell: Vector2i, u: float, v: float) -> bool: return _inside(cell, u, v, EDGE),
		HEIGHT - TOP, HEIGHT, grain)
	top.commit(mesh)
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	_slab(frame, [FRAME_BACK, FRAME_BACK + FRAME_THICK], func(cell: Vector2i, u: float, v: float) -> bool:
		return _inside(cell, u, v, FRAME_BACK) and not _inside(cell, u, v, FRAME_BACK + FRAME_THICK),
		HEIGHT - TOP - FRAME, HEIGHT - TOP, -1)
	frame.commit(mesh)
	var legs := SurfaceTool.new()
	legs.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner in corners():
		var out := Vector2(corner[1]) * (0.5 - LEG_BACK - LEG / 2.0) + Vector2(corner[0])
		var half := Vector3(LEG / 2.0, 0.0, LEG / 2.0)
		var middle := Vector3(out.x, 0.0, out.y)
		_box(legs, middle - half, middle + half + Vector3(0.0, HEIGHT - TOP, 0.0))
	legs.commit(mesh)
	_parts.mesh = mesh
	refresh()


## Whether a point of a cell (0 to 1 across it) is in the shape drawn in by `inset` from its open sides.
func _inside(cell: Vector2i, u: float, v: float, inset: float) -> bool:
	var x := -1 if u < inset else (1 if u > 1.0 - inset else 0)
	var z := -1 if v < inset else (1 if v > 1.0 - inset else 0)
	return (x == 0 or cells.has(cell + Vector2i(x, 0))) and (z == 0 or cells.has(cell + Vector2i(0, z))) \
		and (x == 0 or z == 0 or cells.has(cell + Vector2i(x, z)))


## A flat slab from y0 to y1: each cell is cut at `cuts` in from each side, and the bits `filled` says are in it are
## drawn, with a wall only where the next bit is out. `grain`: the axis its picture runs along (-1: along each wall,
## as a frame's boards do). The cuts are the same in every cell, so the bits meet corner to corner.
func _slab(st: SurfaceTool, cuts: Array, filled: Callable, y0: float, y1: float, grain: int) -> void:
	var lines := [0.0]
	lines.append_array(cuts)
	for k in range(cuts.size() - 1, -1, -1):
		lines.append(1.0 - float(cuts[k]))
	lines.append(1.0)
	var n := lines.size() - 1
	var bit := func(cell: Vector2i, i: int, j: int) -> bool:
		var c := cell + Vector2i(floori(i / float(n)), floori(j / float(n)))
		if not cells.has(c):
			return false
		var a := posmod(i, n)
		var b := posmod(j, n)
		return filled.call(c, (float(lines[a]) + float(lines[a + 1])) / 2.0, (float(lines[b]) + float(lines[b + 1])) / 2.0)
	for cell in cells:
		for i in n:
			for j in n:
				if not bit.call(cell, i, j):
					continue
				var low := Vector3(cell.x - 0.5 + float(lines[i]), y0, cell.y - 0.5 + float(lines[j]))
				var high := Vector3(cell.x - 0.5 + float(lines[i + 1]), y1, cell.y - 0.5 + float(lines[j + 1]))
				var flat := grain
				if flat < 0:                             # a frame's underside runs the way its board does
					flat = Vector3.AXIS_X if bit.call(cell, i - 1, j) or bit.call(cell, i + 1, j) else Vector3.AXIS_Z
				_face(st, low, high, Vector3.AXIS_Y, 1, flat)
				_face(st, low, high, Vector3.AXIS_Y, -1, flat)
				for way: int in [-1, 1]:
					if not bit.call(cell, i + way, j):
						_face(st, low, high, Vector3.AXIS_X, way, Vector3.AXIS_Z if grain < 0 else grain)
					if not bit.call(cell, i, j + way):
						_face(st, low, high, Vector3.AXIS_Z, way, Vector3.AXIS_X if grain < 0 else grain)


## An upright box, its picture's grain running up it.
static func _box(st: SurfaceTool, low: Vector3, high: Vector3) -> void:
	for axis in 3:
		for way: int in [-1, 1]:
			_face(st, low, high, axis, way, Vector3.AXIS_Y)


## One side of the box from `low` to `high`: the one facing `way` along `axis`. UV in meters, U along the grain (along
## the side's length where the grain runs into it: a board's end).
static func _face(st: SurfaceTool, low: Vector3, high: Vector3, axis: int, way: int, grain: int) -> void:
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	var along := grain if grain != axis else (a if a != Vector3.AXIS_Y else b)
	var across := 3 - axis - along
	var normal := Vector3.ZERO
	normal[axis] = way
	var points: Array[Vector3] = []
	for corner: Array in [[low, low], [high, low], [high, high], [low, high]]:
		var p := Vector3.ZERO
		p[axis] = high[axis] if way > 0 else low[axis]
		p[a] = (corner[0] as Vector3)[a]
		p[b] = (corner[1] as Vector3)[b]
		points.append(p)
	if way > 0:
		points.reverse()                                 # Godot's front is clockwise
	for k: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_uv(Vector2(points[k][along], points[k][across]))
		st.add_vertex(points[k])
