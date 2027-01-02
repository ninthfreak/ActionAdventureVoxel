extends Node3D

const SAVE_PATH := "user://maps/world.vxel"

@export var gen_params: MapGenParams

## Absolute path of the map currently open, or "" for a never-saved new map.
## One in the shared game file has a path too (GamePackage).
var current_path: String = ""
var _map_name := ""                                  ## the name of one in the shared game file

## Fired whenever the open map changes (load / new / save-as) so the menu bar
## can update its title. Argument is a human-readable name.
signal map_changed(display_name: String)

## Fired when a save was requested but there is no path yet (untitled map) —
## the menu bar responds by opening its Save As dialog.
signal save_as_requested

## Fired when a save could not be made, with why. What was on disk is as it was.
signal save_failed(why: String)

## Fired for each chunk whose blocks were put, changed or taken away.
signal blocks_changed

## Fired when a mark is put, named or taken away.
signal marks_changed

## Fired when an object is put or taken away.
signal objects_changed

## An engine was started or stopped, and nothing else.
signal runs_changed

## Fired when `strip` is set.
signal strip_changed

## The map is the driving strip (StripMaker): flat land that is not blocks (DriveStrip), kilometers long.
var strip := false:
	set(value):
		strip = value
		strip_changed.emit()

## Numbered spots to talk about (scripts/marks.gd): number -> {at: Vector3i, name, by}, "by"
## being "" for the owner's and "Claude" for Claude's. Saved with the map; not undone.
var marks := {}

## What stands in the world and is not a block (ObjectRegistry): the cell of its lowest corner
## (least x, y and z) -> {id: its name, turn: 0 to 3, open: true if it is, palette, engines:
## {mount: engine, "" for none} where they were changed, belt: the cell of the wheel it is joined to (Belts), pictures: what
## is on a sweep board, or loop: what it goes through by itself (SweepBoards)}. No two share a cell, nor a block and an
## object. Saved with the map; changed by edit().
var objects := {}
## The open map's blocks that there is no shape or no material for: "slab-half in brick" -> how many
## there were when it was opened. They are kept, and drawn checkered.
var missing := {}
var _waits := false                                  ## some of `objects` cannot be drawn yet
var _object_cells := {}                              ## each cell one is in -> where that is in `objects`

## What Undo and Redo go through (Godot's UndoRedo): the edits made in Build and God
## mode (edit, regenerate). New and Open start it afresh, and it keeps the last 500.
var history := UndoRedo.new()

var _chunks: Dictionary = {}
var _chunk_nodes: Dictionary = {}

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	history.max_steps = 500
	var params := _get_params()
	var err := VoxelSave.load_world(self, SAVE_PATH)
	var up_to_date := err == OK \
		and int(VoxelSave.last_meta.get("gen_version", 0)) == MapGenerator.GEN_VERSION \
		and int(VoxelSave.last_meta.get("params_hash", 0)) == params.hash_value()
	if not up_to_date:
		clear_world()
		MapGenerator.generate(self, params)
		_save_to(SAVE_PATH)
	else:
		_deepen()
		_take_objects(VoxelSave.last_meta["objects"])
		_take_marks(VoxelSave.last_meta["marks"])
		strip = VoxelSave.last_meta["strip"]
		missing = VoxelSave.last_missing
	current_path = SAVE_PATH
	map_changed.emit(display_name())

func _get_params() -> MapGenParams:
	if gen_params:
		return gen_params
	return MapGenParams.new()

func clear_world() -> void:
	for ck in _chunk_nodes:
		_chunk_nodes[ck].queue_free()
	_chunk_nodes.clear()
	blocks_changed.emit()
	_chunks = {}                                     # a new one: the history may hold the old (regenerate)

func display_name() -> String:
	if current_path.is_empty():
		return "Untitled"
	if GamePackage.holds(current_path):
		return _map_name
	return current_path.get_file().get_basename()

# --- File operations (driven by the menu bar) ---------------------------------

## A new map, as MapGenParams.for_map has it.
func generate_map(params: MapGenParams) -> void:
	history.clear_history()
	clear_world()
	_take_objects({})
	strip = false
	_take_objects(MapGenerator.generate(self, params))
	strip = params.strip_enabled
	_take_marks({})
	missing = {}
	current_path = ""
	map_changed.emit(display_name())

## Flat grass, centered on the origin.
func new_map(half_extent: int = 24) -> void:
	generate_map(MapGenParams.for_map([], half_extent * 2, 0))

func load_map(path: String) -> Error:
	# read the file BEFORE destroying the current world, so a corrupt or missing
	# map leaves the open one untouched
	if not VoxelSave.there_is(path):
		return ERR_FILE_NOT_FOUND
	var save_data := VoxelSave.read(path)
	if save_data.is_empty():
		return ERR_PARSE_ERROR
	if not VoxelSave.has_room(save_data):
		return ERR_OUT_OF_MEMORY
	history.clear_history()
	clear_world()
	strip = false
	VoxelSave.put_in(self, save_data)
	strip = VoxelSave.last_meta["strip"]
	missing = VoxelSave.last_missing
	_deepen()
	_take_objects(VoxelSave.last_meta["objects"])
	_take_marks(VoxelSave.last_meta["marks"])
	current_path = path
	_map_name = GamePackage.name_of(path) if GamePackage.holds(path) else ""
	map_changed.emit(display_name())
	return OK

## Save to the current path; returns false if there is no path yet (Save As).
func save_current() -> bool:
	if current_path.is_empty():
		return false
	_save_to(current_path, _map_name)
	return true

## Save as another map; one in the shared game file has a name too. Whether it was saved.
func save_map(path: String, map_name := "") -> bool:
	if not _save_to(path, map_name):
		return false
	current_path = path
	_map_name = map_name
	map_changed.emit(display_name())
	return true

func _save_to(path: String, map_name := "") -> bool:
	var save_data := VoxelSave.data_of(self, {
		"gen_version": MapGenerator.GEN_VERSION,
		"params_hash": _get_params().hash_value(),
		"marks": marks,
		"objects": objects,
		"depth": Floors.LOWEST_Y,
		"strip": strip,
	})
	var why := ""
	if GamePackage.holds(path):
		why = GamePackage.save_map(path, map_name, save_data)
	else:
		var err := VoxelSave.write(path, save_data)
		if err != OK:
			why = "%s could not be written (%s)." % [path.get_file(), error_string(err)]
	if why:
		push_error("map not saved: " + why)
		save_failed.emit(why)
	return not why

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("editor_save"):
		if not save_current():
			save_as_requested.emit()  # untitled — menu bar opens Save As
		get_viewport().set_input_as_handled()

# --- Deep ground --------------------------------------------------------------

## A map from before 2026-12-30 has a crust of 5 blocks and nothing under it: give it the
## rock that new ones have.
func _deepen() -> void:
	if int(VoxelSave.last_meta.get("depth", 0)) > Floors.LOWEST_Y and not _chunks.is_empty():
		fill_under()
		rebuild_all()

## Stone under everything that is ground, down to Floors.LOWEST_Y. The ground is the
## rectangle of columns whose lowest block is a full one, not leaves, near the surface. What is there stays.
func fill_under() -> void:
	const NEAR := 8                                   # a hill's crust begins no higher
	const USUAL := -9                                 # where there is a hole, stone begins here
	var size := ChunkData.SIZE
	var cube := ShapeRegistry.get_id("cube")
	var leaves := MaterialRegistry.get_id("leaves")
	var stone := MaterialRegistry.get_id("stone")
	var from_ck := 0                                  # the lowest layer of chunks there is
	var stacks := {}
	for ck: Vector3i in _chunks:
		stacks[Vector2i(ck.x, ck.z)] = true
		from_ck = mini(from_ck, ck.y)
	var lowest := {}                                  # column -> its lowest block
	var from := Vector2i.MAX
	var to := Vector2i.MIN
	for stack: Vector2i in stacks:
		var chunks: Array[ChunkData] = []              # of this stack, from the lowest up
		for cy in range(from_ck, NEAR / size + 1):
			chunks.append(_chunks.get(Vector3i(stack.x, cy, stack.y)))
		for x in size:
			for z in size:
				var y := from_ck * size
				for chunk in chunks:
					if not chunk:
						y += size
						continue
					var i := x + z * size
					var shapes := chunk.shapes
					while i < ChunkData.VOLUME and shapes[i] == ShapeRegistry.AIR:
						i += size * size
						y += 1
					if i < ChunkData.VOLUME:
						if y <= NEAR and shapes[i] == cube and chunk.mats[i] != leaves:
							var at := stack * size + Vector2i(x, z)
							lowest[at] = y
							from = from.min(at)
							to = to.max(at)
						break
	if lowest.is_empty():
		return
	var ground := Rect2i(from, to - from + Vector2i.ONE)

	var rock := ChunkData.rock(stone)
	var bottom := floori(float(Floors.LOWEST_Y) / size)
	var first := Vector2i((Vector2(ground.position) / size).floor())
	var last := Vector2i((Vector2(ground.end - Vector2i.ONE) / size).floor())
	for cx in range(first.x, last.x + 1):
		for cz in range(first.y, last.y + 1):
			var area := Rect2i(Vector2i(cx, cz) * size, Vector2i.ONE * size)
			var whole := ground.encloses(area)
			for cy in range(bottom, floori(float(NEAR) / size) + 1):
				var ck := Vector3i(cx, cy, cz)
				var chunk := _chunks.get(ck) as ChunkData
				if not chunk:
					if cy * size + size - 1 > USUAL and cy >= 0:
						continue
					chunk = ChunkData.new()
					if whole and cy * size + size - 1 < from_ck * size:
						chunk.shapes = rock.shapes.duplicate()        # its own: = would share one, and what
						chunk.mats = rock.mats.duplicate()            # is dug in one chunk be dug in all
						_chunks[ck] = chunk
						continue
				for x in size:
					for z in size:
						var at := area.position + Vector2i(x, z)
						if not ground.has_point(at):
							continue
						for y in range(cy * size, mini((cy + 1) * size, lowest.get(at, USUAL + 1))):
							var i := x + z * size + posmod(y, size) * size * size
							if chunk.shapes[i] == ShapeRegistry.AIR:
								chunk.shapes[i] = cube
								chunk.mats[i] = stone
				if not chunk.is_empty():
					_chunks[ck] = chunk

# --- Marks --------------------------------------------------------------------

func _take_marks(from_file: Dictionary) -> void:
	marks = from_file
	marks_changed.emit()

## Its number is one more than the highest there is.
func add_mark(at: Vector3i, mark_name: String = "", by: String = "") -> int:
	var id: int = marks.keys().max() + 1 if marks else 1
	marks[id] = {"at": at, "name": mark_name, "by": by}
	marks_changed.emit()
	return id

func name_mark(id: int, mark_name: String) -> void:
	if marks[id]["name"] != mark_name:
		marks[id]["name"] = mark_name
		marks_changed.emit()

func remove_mark(id: int) -> void:
	marks.erase(id)
	marks_changed.emit()

## Mark a block, or take away the mark it has.
func toggle_mark(at: Vector3i) -> void:
	for id: int in marks:
		if marks[id]["at"] == at:
			remove_mark(id)
			return
	add_mark(at)

# --- Objects ------------------------------------------------------------------

func _exit_tree() -> void:
	ObjectRegistry.stop_building()

func _process(_delta: float) -> void:
	if _waits and objects.values().all(ObjectRegistry.is_ready):
		_take_objects(objects)

func _take_objects(now: Dictionary) -> void:
	objects = now
	_object_cells = {}
	_waits = false
	for at: Vector3i in objects:
		if is_inside_tree() and not ObjectRegistry.is_ready(objects[at]):
			_waits = true                             # for an engine that is being built: until then there is nothing there
			if ObjectRegistry.is_coded(objects[at]["id"]):
				continue
		for cell in ObjectRegistry.cells_of(at, objects[at]):
			_object_cells[cell] = at
	objects_changed.emit()

## Where the object in this cell is in `objects`, or null.
func object_at(cell: Vector3i) -> Variant:
	return _object_cells.get(cell)

## The same with the object, [where, it], or [].
func object_in(cell: Vector3i) -> Array:
	var at: Variant = object_at(cell)
	return [] if at == null else [at, objects[at]]

## Whether an engine of a map just opened is still being built: where it is, there seems to be nothing.
func is_building() -> bool:
	return _waits

## Have the engines that may be in these cells there now, before something is put in them.
func build_near(cells: Array) -> void:
	if not _waits or cells.is_empty():
		return
	var low: Vector3i = cells[0]
	var high := low
	for cell: Vector3i in cells:
		low = low.min(cell)
		high = high.max(cell)
	var box := AABB(low, high - low + Vector3i.ONE)
	var found := false
	for at: Vector3i in objects:
		var id: String = objects[at]["id"]
		if ObjectRegistry.is_coded(id) and not ObjectRegistry.is_ready({"id": id}) and box.intersects(AABB(at, ObjectRegistry.CODED_MOST)):
			ObjectRegistry.facts(id)
			found = true
	if found:
		_take_objects(objects)

## Whether there is nothing where an object would be.
func has_room(at: Vector3i, object: Dictionary) -> bool:
	build_near(ObjectRegistry.cells_of(at, object))
	return ObjectRegistry.cells_of(at, object).all(func(cell: Vector3i) -> bool:
		return object_at(cell) == null and cell.y >= Floors.LOWEST_Y and get_block(cell.x, cell.y, cell.z) == Blocks.AIR)

## Whether what opens there is open (`open` in `objects`, there only when it is): saved with the
## map, but not a step of the history. PlacedObjects moves it.
func set_open(at: Vector3i, open: bool) -> void:
	if open:
		objects[at]["open"] = true
	else:
		objects[at].erase("open")

## Start or stop an engine that stands by itself (`runs` in `objects`). Saved, and no step of the history, as doors are.
func set_runs(at: Vector3i, runs: bool) -> void:
	if runs:
		objects[at]["runs"] = true
	else:
		objects[at].erase("runs")
	runs_changed.emit()

## Another engine at a mount, or "" for none: saved with the map, and no step of the history either.
func set_engine(at: Vector3i, mount: String, engine: String) -> void:
	var engines: Dictionary = objects[at].get("engines", {}).duplicate()
	engines[mount] = engine
	objects[at]["engines"] = engines
	_take_objects(objects)

## What is on sweep boards: a cell -> as SweepBoards has it. No step of the history either: so the object itself is
## changed, which the steps before and after share, or taking back another step would take these back as well.
func set_pictures(now: Dictionary) -> void:
	for at: Vector3i in now:
		objects[at].erase("loop")
		objects[at]["pictures"] = now[at]
	objects_changed.emit()

func remove_object(step_name: String, at: Vector3i) -> void:
	edit(step_name, {}, {at: {}})

## Why there can be no belt between the wheels at these two places of `objects`, or "".
func belt_trouble(a: Vector3i, b: Vector3i) -> String:
	return Belts.trouble(a, objects[a], b, objects[b], func(cell: Vector3i) -> Vector3i:
		var block := get_block(cell.x, cell.y, cell.z)
		return Vector3i(block.x, block.y, get_rot(cell.x, cell.y, cell.z)), object_in)

## The wheels within reach of one, those it can be joined to and those it cannot, the nearest first:
## [{"at", "far": meters, "trouble": why not, or ""}, ...].
func belts_from(at: Vector3i) -> Array:
	var out := []
	var from := Belts.middle_of(at, objects[at])
	for other: Vector3i in objects:
		if other != at and Belts.is_wheel(objects[other]["id"]):
			var far := from.distance_to(Belts.middle_of(other, objects[other]))
			if far <= Belts.REACH + 0.01:
				out.append({"at": other, "far": far, "trouble": belt_trouble(at, other)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["far"] < b["far"])
	return out

## Join two wheels. Whether they can be is asked before (belt_trouble).
func add_belt(step_name: String, a: Vector3i, b: Vector3i) -> void:
	edit(step_name, {}, {a: Belts.with(objects[a], b), b: Belts.with(objects[b], a)})

func remove_belt(step_name: String, at: Vector3i) -> void:
	edit(step_name, {}, {at: Belts.without(objects[at])})

# --- Edits that Undo takes back -----------------------------------------------

## Change blocks as one step of the history. `cells`: where -> what, a
## Vector3i(shape, material, rot). Anything put in a cell of an object, air too, takes the
## object away. `new_objects`: where -> an object as in `objects`, or {} to take one away.
func edit(step_name: String, cells: Dictionary, new_objects: Dictionary = {}) -> void:
	build_near(cells.keys())
	var objects_after := objects.duplicate()
	if objects:
		for at: Vector3i in cells:
			if _object_cells.has(at):
				objects_after.erase(_object_cells[at])
	for at: Vector3i in new_objects:
		objects_after.erase(at)
		if new_objects[at]:
			objects_after[at] = new_objects[at]
	Belts.tidy(objects_after)
	var before := {}
	var after := {}
	for at: Vector3i in cells:
		var block := get_block(at.x, at.y, at.z)
		var was := Vector3i(block.x, block.y, get_rot(at.x, at.y, at.z))
		if was != cells[at]:
			before[at] = was
			after[at] = cells[at]
	if after.is_empty() and objects_after == objects:
		return
	history.create_action(step_name)
	history.add_do_method(_put_cells.bind(after))
	history.add_undo_method(_put_cells.bind(before))
	if objects_after != objects:
		history.add_do_method(_take_objects.bind(objects_after))
		history.add_undo_method(_take_objects.bind(objects))
	history.commit_action()

func _put_cells(cells: Dictionary) -> void:
	var touched := {}
	for at: Vector3i in cells:
		var put: Vector3i = cells[at]
		set_block_no_rebuild(at.x, at.y, at.z, Vector2i(put.x, put.y), put.z)
		_touch(at, touched)
	rebuild_keys(touched.keys())

## The chunks to build again after a block changed: its own, and those it is right beside,
## whose blocks it may have hidden or laid bare.
func _touch(at: Vector3i, touched: Dictionary) -> void:
	var ck := _world_to_chunk_key(at.x, at.y, at.z)
	touched[ck] = true
	var local := at - ck * ChunkData.SIZE
	for axis in 3:
		if local[axis] == 0 or local[axis] == ChunkData.SIZE - 1:
			var beside := ck
			beside[axis] += 1 if local[axis] else -1
			if _chunks.has(beside):
				touched[beside] = true

## The whole world made again from a seed, as one step of the history. The world it
## replaces is kept as it is, not copied: steps are taken back in order, so by the
## time this one is, that world is again what it was here.
func regenerate(world_seed: int) -> void:
	var params := _get_params()
	var old_chunks := _chunks
	var old_seed := params.world_seed
	params.world_seed = world_seed
	clear_world()
	MapGenerator.generate(self, params)
	history.create_action("Regenerate World")
	history.add_do_method(_put_world.bind(_chunks, world_seed, {}, false, {}))
	history.add_undo_method(_put_world.bind(old_chunks, old_seed, objects, strip, missing))
	strip = false
	missing = {}
	_take_objects({})
	history.commit_action(false)                     # done already

func _put_world(chunks: Dictionary, world_seed: int, its_objects: Dictionary, is_strip: bool, its_missing: Dictionary) -> void:
	_get_params().world_seed = world_seed            # a save says which seed made it
	clear_world()
	_chunks = chunks
	rebuild_all()
	_take_objects(its_objects)
	strip = is_strip
	missing = its_missing

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		history.free()

# --- Tool helpers (God mode) --------------------------------------------------

func rebuild_keys(keys: Array) -> void:
	for ck in keys:
		_rebuild_chunk(ck)

## Highest y at (x,z) holding a collidable block, or NO_SURFACE if the column
## is empty within the scanned range.
const NO_SURFACE := -2147483648
func surface_y(wx: int, wz: int, y_top: int = 40, y_bottom: int = Floors.LOWEST_Y) -> int:
	for y in range(y_top, y_bottom - 1, -1):
		if Blocks.is_solid(get_block(wx, y, wz)):
			return y
	return NO_SURFACE

func get_block(wx: int, wy: int, wz: int) -> Vector2i:
	var ck := _world_to_chunk_key(wx, wy, wz)
	var chunk := _chunks.get(ck) as ChunkData
	if not chunk:
		return Blocks.AIR
	var local := _world_to_local(wx, wy, wz)
	return chunk.get_block(local.x, local.y, local.z)

func get_rot(wx: int, wy: int, wz: int) -> int:
	var ck := _world_to_chunk_key(wx, wy, wz)
	var chunk := _chunks.get(ck) as ChunkData
	if not chunk:
		return 0
	var local := _world_to_local(wx, wy, wz)
	return chunk.get_rot(local.x, local.y, local.z)

func set_block(wx: int, wy: int, wz: int, block: Vector2i, rot: int = 0) -> void:
	var ck := _world_to_chunk_key(wx, wy, wz)
	var chunk := _chunks.get(ck) as ChunkData
	if not chunk:
		if block == Blocks.AIR:
			return
		chunk = ChunkData.new()
		_chunks[ck] = chunk
	var local := _world_to_local(wx, wy, wz)
	chunk.set_block(local.x, local.y, local.z, block, rot)
	var touched := {}
	_touch(Vector3i(wx, wy, wz), touched)
	rebuild_keys(touched.keys())

func set_block_no_rebuild(wx: int, wy: int, wz: int, block: Vector2i, rot: int = 0) -> void:
	var ck := _world_to_chunk_key(wx, wy, wz)
	var chunk := _chunks.get(ck) as ChunkData
	if not chunk:
		if block == Blocks.AIR:
			return
		chunk = ChunkData.new()
		_chunks[ck] = chunk
	var local := _world_to_local(wx, wy, wz)
	chunk.set_block(local.x, local.y, local.z, block, rot)

func rebuild_all() -> void:
	# snapshot: _rebuild_chunk erases empty chunks from _chunks as it goes
	for ck in _chunks.keys():
		_rebuild_chunk(ck)

func get_chunk_keys() -> Array:
	return _chunks.keys()

func get_chunk_data(ck: Vector3i) -> ChunkData:
	return _chunks.get(ck)

func set_chunk_data(ck: Vector3i, data: ChunkData) -> void:
	_chunks[ck] = data

## What can be bumped into, for whoever works on it on another thread: for each chunk
## [where it is, its groups], a group as in the chunk node's `solids`.
func solid_blocks() -> Array:
	return _chunk_nodes.values().map(func(node: Node3D) -> Array: return [node.position, node.solids])

func _rebuild_chunk(ck: Vector3i) -> void:
	blocks_changed.emit()
	var chunk := _chunks.get(ck) as ChunkData

	if _chunk_nodes.has(ck):
		var old_node: Node3D = _chunk_nodes[ck]
		old_node.queue_free()
		_chunk_nodes.erase(ck)

	if not chunk or chunk.is_empty():
		_chunks.erase(ck)
		return

	var node := preload("res://addons/voxel_engine/chunk_node.gd").new()
	node.chunk_key = ck
	node.data = chunk
	node.position = Vector3(ck.x * ChunkData.SIZE, ck.y * ChunkData.SIZE, ck.z * ChunkData.SIZE)
	for side in 6:
		var beside: Vector3i = ck + node.SIDES[side]
		node.around[side] = _chunks[beside] if _chunks.has(beside) else node.OUTSIDE if _is_outside(beside) else null
	node.build()
	if node.get_child_count() == 0:                  # deep in the rock: nothing to draw or to touch
		node.free()
		return
	add_child(node)
	_chunk_nodes[ck] = node

## Under the map, or beside it below the crust: nothing there will ever be seen from. A cavern
## that fills a chunk leaves none behind either, but it has others above or below it.
func _is_outside(ck: Vector3i) -> bool:
	if ck.y * ChunkData.SIZE < Floors.LOWEST_Y:
		return true
	if ck.y >= -1:
		return false
	for y in range(Floors.LOWEST_Y / ChunkData.SIZE, 0):
		if _chunks.has(Vector3i(ck.x, y, ck.z)):
			return false
	return true

func _world_to_chunk_key(wx: int, wy: int, wz: int) -> Vector3i:
	return Vector3i(
		floori(float(wx) / ChunkData.SIZE),
		floori(float(wy) / ChunkData.SIZE),
		floori(float(wz) / ChunkData.SIZE)
	)

func _world_to_local(wx: int, wy: int, wz: int) -> Vector3i:
	return Vector3i(
		posmod(wx, ChunkData.SIZE),
		posmod(wy, ChunkData.SIZE),
		posmod(wz, ChunkData.SIZE)
	)
