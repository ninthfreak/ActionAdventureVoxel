extends SceneTree
## Checks that maps come back as they were saved (addons/voxel_engine/voxel_save.gd), in
## today's version and the one before. From this project's folder:
##
##   godot --headless --path . --script res://tools/map_file_test.gd

const FOLDER := "user://map_file_test"
const CK := Vector3i(-1, 0, 2)

var _failed := 0

## What VoxelSave asks of a world, with nothing drawn.
class Shelf:
	extends Node
	var chunks := {}
	func get_chunk_keys() -> Array:
		return chunks.keys()
	func get_chunk_data(ck: Vector3i) -> ChunkData:
		return chunks[ck]
	func set_chunk_data(ck: Vector3i, data: ChunkData) -> void:
		chunks[ck] = data
	func rebuild_all() -> void:
		pass

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _run() -> void:
	_clean()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_check_today()
	_check_other_names()
	_check_v2()
	_check_bad_files()
	_clean()
	print("map files: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _clean() -> void:
	for file in DirAccess.get_files_at(FOLDER) if DirAccess.dir_exists_absolute(FOLDER) else []:
		DirAccess.remove_absolute(FOLDER.path_join(file))
	DirAccess.remove_absolute(FOLDER)

## A chunk with every shape in every material, turned every way in turn.
func _full() -> ChunkData:
	var data := ChunkData.new()
	var i := 0
	for shape in range(1, ShapeRegistry.count()):
		for mat in MaterialRegistry.count():
			data.set_block(i % 16, i / 256, i / 16 % 16, Vector2i(shape, mat), i % Orientations.COUNT)
			i += 1
	return data

func _same(a: ChunkData, b: ChunkData) -> bool:
	return a.shapes == b.shapes and a.mats == b.mats and a.rots == b.rots

func _check_today() -> void:
	var from := Shelf.new()
	from.chunks[CK] = _full()
	from.chunks[Vector3i.ZERO] = ChunkData.new()
	var path := FOLDER + "/today.vxel"
	_expect(VoxelSave.save_world(from, path, {"gen_version": 7, "params_hash": 1234567890123}) == OK, "a map saves")
	var to := Shelf.new()
	_expect(VoxelSave.load_world(to, path) == OK and to.chunks.size() == 1 and _same(to.chunks[CK], from.chunks[CK]),
		"it loads as it was, without its empty chunks")
	_expect(VoxelSave.last_meta == {"gen_version": 7, "params_hash": 1234567890123, "marks": {}, "objects": {}, "depth": 0, "strip": false}, "with which generator made it")
	var mark := {"at": Vector3i(1, 2, 3), "name": "Well", "by": ""}
	VoxelSave.save_world(from, path, {"marks": {4: mark, 5: {"at": "here"}, "x": mark}})
	VoxelSave.load_world(to, path)
	_expect(VoxelSave.last_meta["marks"] == {4: mark}, "and its marks, but not a broken one")
	VoxelSave.save_world(from, path)
	_expect(DirAccess.get_files_at(FOLDER).size() == 1, "saving again leaves nothing beside it")
	from.free()
	to.free()

## A map from a game with other shapes and materials: the names are what counts.
func _check_other_names() -> void:
	var data := ChunkData.new()
	for x in 5:
		data.shapes[x] = [1, 2, 3, 1, 0][x]
		data.mats[x] = [0, 1, 0, 2, 0][x]
		data.rots[x] = 5
	var file := {"version": 3, "shape_palette": ["air", "ramp", "cube", "no-such-shape"],
		"mat_palette": ["wood", "brick", "no-such-material"],
		"chunks": {CK: data.shapes}, "mats": {CK: data.mats}, "rots": {CK: data.rots}}
	print("  (two warnings about blocks that are missing belong here)")
	var to := Shelf.new()
	VoxelSave.put_in(to, file)
	var got: ChunkData = to.chunks[CK]
	_expect(got.get_block(0, 0, 0) == Blocks.of("ramp", "wood") and got.get_block(1, 0, 0) == Blocks.of("cube", "brick")
		and got.get_rot(1, 0, 0) == 5, "blocks keep their names when the ids have changed")
	_expect(Blocks.is_missing(got.get_block(2, 0, 0)) and Blocks.is_missing(got.get_block(3, 0, 0))
		and not Blocks.is_missing(got.get_block(0, 0, 0)) and got.get_block(4, 0, 0) == Blocks.AIR,
		"a shape or a material there is no more is kept, as a stand-in")
	_expect(VoxelSave.last_missing == {"no-such-shape in wood": 1, "ramp in no-such-material": 1}, "and it is said which")
	_expect(Blocks.is_solid(got.get_block(2, 0, 0)) and Blocks.is_solid(got.get_block(3, 0, 0))
		and ShapeRegistry.get_collision(got.get_block(2, 0, 0).x) is BoxShape3D, "they are solid")
	_expect(ShapeRegistry.known() == ShapeRegistry.count() - 1 and MaterialRegistry.known() == MaterialRegistry.count() - 1
		and not "no-such-material" in MapEdit._materials(), "and not offered to build with")

	var path := FOLDER + "/missing.vxel"
	VoxelSave.save_world(to, path)
	var saved := VoxelSave.read(path)
	var names: Array = range(4).map(func(x: int) -> String: return "%s in %s" % [
		saved["shape_palette"][saved["chunks"][CK][x]], saved["mat_palette"][saved["mats"][CK][x]]])
	_expect(names == ["ramp in wood", "cube in brick", "no-such-shape in wood", "ramp in no-such-material"]
		and saved["rots"][CK][2] == 5, "saved again, each has its own name and turn still")
	var again := Shelf.new()
	VoxelSave.load_world(again, path)
	_expect(_same(again.chunks[CK], got) and VoxelSave.last_missing.size() == 2, "and comes back the same")

	# a map without them, saved while there are stand-ins, lists their names but has none of them
	var whole := Shelf.new()
	whole.chunks[CK] = ChunkData.new()
	whole.chunks[CK].set_block(0, 0, 0, Blocks.of("cube", "brick"))
	VoxelSave.save_world(whole, path)
	VoxelSave.load_world(whole, path)
	_expect(VoxelSave.last_missing.is_empty(), "another map is not said to miss them")

	var many := file.duplicate()
	many["mat_palette"] = range(MaterialRegistry.MOST).map(func(i: int) -> String: return "none-%d" % i)
	print("  (an error about room belongs here)")
	_expect(VoxelSave.has_room(file) and not VoxelSave.has_room(many), "one with more missing than there is room for is refused")
	var said: String = load("res://scripts/menu_bar_ui.gd").open_trouble("user://full.vxel", ERR_OUT_OF_MEMORY)
	_expect("full.vxel" in said and "not in the game now" in said and not "memory" in said, "and the person is told why")
	for shelf: Node in [to, again, whole]:
		shelf.free()

func _check_v2() -> void:
	var want := {"grass.cube": ["cube", "grass"], "brick-grey.slab-half": ["slab-half", "brick-gray"],
		"oak.octagon": ["octagon-full", "wood"], "birch.octagon-half": ["octagon-half", "wood"],
		"wood.stairs-2": ["stairs-4", "wood"], "water.cube": ["cube", "water"], "brick.opening": []}
	var ids := PackedByteArray()
	var rots := PackedByteArray()
	ids.resize(ChunkData.VOLUME)
	rots.resize(ChunkData.VOLUME)
	for i in want.size():
		ids[i] = i + 1
		rots[i] = i
	var palette := ["air"] + want.keys()
	var native := {"version": 2, "palette": palette, "chunks": {CK: ids}, "rots": {CK: rots}, "gen_version": 7,
		"params_hash": 42}
	var path := FOLDER + "/old.vxel"
	var file := FileAccess.open_compressed(path, FileAccess.WRITE, VoxelSave.COMPRESSION)
	file.store_var(native)
	file.close()
	var at := "%d,%d,%d" % [CK.x, CK.y, CK.z]
	var json := native.duplicate()
	json["chunks"] = {at: Marshalls.raw_to_base64(ids)}
	json["rots"] = {at: Marshalls.raw_to_base64(rots)}
	var json_path := FOLDER + "/older.vxel"
	file = FileAccess.open(json_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(json))
	file.close()
	for old in [path, json_path]:
		var before := FileAccess.get_file_as_bytes(old)
		var to := Shelf.new()
		var wrong := 0 if VoxelSave.load_world(to, old) == OK else 1
		var got: ChunkData = to.chunks.get(CK, ChunkData.new())
		for i in want.size():
			var names: Array = want.values()[i]
			var block := Blocks.of(names[0], names[1]) if names else Blocks.AIR
			if got.get_block(i, 0, 0) != block or (names and got.get_rot(i, 0, 0) != i):
				wrong += 1
		_expect(wrong == 0 and VoxelSave.last_meta["params_hash"] == 42, "an old map loads (%s)" % old.get_file())
		VoxelSave.save_world(to, old)
		var again := Shelf.new()
		VoxelSave.load_world(again, old)
		_expect(FileAccess.get_file_as_bytes(old.get_basename() + " (old blocks).vxel") == before
			and _same(again.chunks[CK], got), "saved over, it is today's, and the old file is kept beside it")
		to.free()
		again.free()

func _check_bad_files() -> void:
	var good := {"version": 3, "shape_palette": ["air"], "mat_palette": [], "chunks": {}, "mats": {}, "rots": {}}
	var missing := good.duplicate()
	missing["chunks"] = {CK: ChunkData.new().shapes}      # and no materials for it
	var short := good.duplicate()
	short["chunks"] = {CK: PackedByteArray([1, 2])}
	short["mats"] = {CK: PackedByteArray([1, 2])}
	var opened := 0
	for bad: Variant in [missing, short, {"version": 3}, "text", 7]:
		var file := FileAccess.open_compressed(FOLDER + "/bad.vxel", FileAccess.WRITE, VoxelSave.COMPRESSION)
		file.store_var(bad)
		file.close()
		opened += 0 if VoxelSave.read(FOLDER + "/bad.vxel").is_empty() else 1
	_expect(opened == 0 and VoxelSave._is_map(good), "a file that is not all there is refused")
