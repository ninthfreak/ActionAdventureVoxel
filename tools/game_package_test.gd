extends SceneTree
## Checks that maps come back whole from the shared game file, and that a save leaves the editor's part
## as it is (addons/voxel_engine/game_package.gd), on files made here. From this project's folder:
##
##   godot --headless --path . --script res://tools/game_package_test.gd
##
## With "-- <a .chargame> <a .vxel>" it also puts that map in a copy of that file, and compares.

const FOLDER := "user://game_package_test"
const CK := Vector3i(-1, 0, 2)
const LAMP := "kerosene-lamp-hang"

var _failed := 0
var _file := ""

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

func _expect(ok: bool, what: String, more: Variant = "") -> void:
	print("  ok      " if ok else "  FAILED  ", what, "" if ok else "  %s" % [more])
	if not ok:
		_failed += 1

func _run() -> void:
	_file = ProjectSettings.globalize_path(FOLDER + "/Test game.chargame")
	_clean()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_check_maps()
	_check_names()
	_check_meanwhile()
	_check_refused()
	_check_backups()
	if OS.get_cmdline_user_args().size() == 2:
		_check_real(OS.get_cmdline_user_args()[0], OS.get_cmdline_user_args()[1])
	_clean()
	print("game package: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _clean() -> void:
	for folder in [FOLDER + "/backups", FOLDER]:
		for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)

func _put(path: String, files: Dictionary) -> void:
	var zip := ZIPPacker.new()
	zip.open(path)
	for entry: String in files:
		zip.start_file(entry)
		zip.write_file(files[entry])
		zip.close_file()
	zip.close()

func _all(path: String) -> Dictionary:
	return GamePackage._entries(path, func(_entry: String) -> bool: return true).get("files", {})

func _editors(files: Dictionary) -> Dictionary:
	var out := files.duplicate()
	for entry: String in files:
		if entry.begins_with("world/"):
			out.erase(entry)
	return out

## As the editor writes one, with a folder it does not have today.
func _fresh(version := 63) -> Dictionary:
	var picture := PackedByteArray()
	picture.resize(5000)
	for i in picture.size():
		picture[i] = hash(i) & 0xff
	return {"game.json": ('{"version": %d,  "odd": 1.50}\r\n' % version).to_utf8_buffer(), "textures/a.png": picture,
		"symbols/new kind é.bin": PackedByteArray([0, 0, 7])}

func _map() -> Dictionary:
	var world := Shelf.new()
	var data := ChunkData.new()
	var i := 0
	for shape in range(1, ShapeRegistry.known()):
		for mat in MaterialRegistry.known():
			data.set_block(i % 16, i / 256, i / 16 % 16, Vector2i(shape, mat), i % Orientations.COUNT)
			i += 1
	world.chunks[CK] = data
	return VoxelSave.data_of(world, {"gen_version": 7, "strip": false, "depth": -128, "marks": {3: {"at": Vector3i.ONE, "name": "here", "by": ""}},
		"objects": {Vector3i(1, 2, 3): {"id": LAMP, "turn": 2}, Vector3i(5, 0, 0): {"id": "pump-jack", "turn": 1, "engines": {"Engine": "inline-four"}, "palette": "default"},
			Vector3i(9, 0, 0): {"id": "gone-thing", "turn": 0}, Vector3i(12, 0, 0): {"id": "door", "turn": 3, "open": true}}})

func _check_maps() -> void:
	var fresh := _fresh()
	_put(_file, fresh)
	var map := _map()
	var path := GamePackage.path_of(_file, "one-map")
	_expect(GamePackage.holds(path) and GamePackage.package_of(path) == _file and GamePackage.id_of(path) == "one-map", "a path into a game file is taken apart")
	_expect(not VoxelSave.there_is(path) and GamePackage.maps_in(_file) == {"maps": []}, "a file of the editor's has no maps")
	var why := GamePackage.save_map(path, "One Map", map)
	_expect(why == "", "a map is saved in it", why)
	_expect(_editors(_all(_file)) == fresh, "all that is the editor's is as it was, byte for byte, unknown kinds too")
	_expect(VoxelSave.there_is(path) and VoxelSave.read(path) == map, "the map comes back the same in everything")
	_expect(map["objects"][Vector3i(1, 2, 3)] == {"id": LAMP, "turn": 2}, "and the open one was not changed by saving")
	_expect(GamePackage.maps_in(_file) == {"maps": [["one-map", "One Map", true]]}, "it is in the list, by name")
	var alone := FOLDER + "/alone.vxel"
	var file := FileAccess.open(alone, FileAccess.WRITE)
	file.store_buffer(_all(_file)["world/maps/one-map.vxel"])
	file.close()
	var within := VoxelSave._read_as_saved(alone)
	_expect("slab_half" in within["shape_palette"] and not "slab-half" in within["shape_palette"] and "black-plastic-panel" in within["mat_palette"],
		"in the file its blocks have the editor's ids, and its materials theirs")
	_expect(within["objects"][Vector3i(1, 2, 3)] == {"id": "kerosene_lamp", "way": "hang", "turn": 2}
		and within["objects"][Vector3i(5, 0, 0)]["engines"] == {"Engine": "inline_four"}, "and so have its objects and engines, a placed one in two parts")
	_expect(VoxelSave.read(alone) == map, "taken out of it, it still opens")
	var uses: Dictionary = GamePackage.read_index(_file)["index"]["maps"]["one-map"]["uses"]
	_expect(uses["blocks"].size() == ShapeRegistry.known() - 1 and uses["materials"].size() == MaterialRegistry.known()
		and uses["objects"] == ["door", "gone_thing", "inline_four", "pump_jack"] and uses["placed"] == [["kerosene_lamp", "hang"]], "it says what it uses", uses)
	var little := Shelf.new()
	little.chunks[CK] = ChunkData.new()
	little.chunks[CK].set_block(0, 0, 0, Vector2i(ShapeRegistry.get_id("cube"), 1))
	_expect(VoxelSave.uses_of(VoxelSave.data_of(little)) == {"blocks": ["cube"], "materials": [MaterialRegistry.get_name_of(1)], "objects": [], "placed": []},
		"and not what is only air")

func _check_names() -> void:
	var files := _all(_file)
	var index := {"format": "world", "version": 1, "groups": {"coco": {"name": "Coco", "facts": {"city": "coco"}}}, "links": [{"from": ["a", "b"]}],
		"later": {"x": 1}, "maps": {"one-map": {"name": "One Map", "part_of": "coco", "at": [0, 5, 0], "uses": {"facts": {"city": ["coco"]}}}, "lost": {"name": "Lost"}}}
	files["world/world.json"] = JSON.stringify(index).to_utf8_buffer()
	_put(_file, files)
	var found := GamePackage.read_index(_file)
	_expect(GamePackage.id_for(found, " one map") == "one-map" and GamePackage.id_for(found, "Coco: homes") == "coco-homes"
		and GamePackage.id_for(found, "Coco") == "coco-2" and GamePackage.id_for(found, "../é") == "map", "a name gives an id that is free, or its own map's")
	var why := GamePackage.save_map(GamePackage.path_of(_file, "coco-homes"), "Coco: homes", _map())
	why += GamePackage.save_map(GamePackage.path_of(_file, "one-map"), "One Map", _map())
	var now: Dictionary = GamePackage.read_index(_file)["index"]
	var entry: Dictionary = now["maps"]["one-map"]
	_expect(why == "" and now["groups"] == index["groups"] and now["links"] == index["links"] and now["later"] == {"x": 1}
		and entry["part_of"] == "coco" and entry["at"] == [0, 5, 0] and entry["uses"]["facts"] == {"city": ["coco"]}, "groups, links and what is not known are kept", now)
	_expect(GamePackage.maps_in(_file)["maps"] == [["coco-homes", "Coco: homes", true], ["lost", "Lost", false], ["one-map", "One Map", true]],
		"one whose map is gone is still listed, as missing")

func _check_meanwhile() -> void:
	var path := GamePackage.path_of(_file, "one-map")
	var newer := _all(_file)
	newer.merge(_fresh(99), true)
	newer["textures/b.png"] = PackedByteArray([1, 2, 3])
	newer.erase("textures/a.png")
	var calls := [0]
	GamePackage.before_swap = func() -> void:
		calls[0] += 1
		if calls[0] == 1:
			_put(_file, newer)
	var why := GamePackage.save_map(path, "Newer", _map())
	_expect(why == "" and calls[0] == 2 and _editors(_all(_file)) == _editors(newer), "the editor saved meanwhile: its newer part is kept", why)
	_expect(GamePackage.name_of(path) == "Newer", "and the map is saved too")
	GamePackage.before_swap = func() -> void:
		calls[0] += 1
		newer["game.json"] = str(calls[0]).to_utf8_buffer()
		_put(_file, newer)
	why = GamePackage.save_map(path, "Never", _map())
	GamePackage.before_swap = Callable()
	_expect(why.contains("kept changing") and _all(_file) == newer and not FileAccess.file_exists(_file + GamePackage.PART), "one that changes every time is given up, and left as it is", why)

func _check_refused() -> void:
	var path := GamePackage.path_of(_file, "one-map")
	var whole := FileAccess.get_file_as_bytes(_file)
	var refused := func(bytes: PackedByteArray, what: String) -> void:
		var file := FileAccess.open(_file, FileAccess.WRITE)
		file.store_buffer(bytes)
		file.close()
		var why := GamePackage.save_map(path, "X", _map())
		_expect(why != "" and FileAccess.get_file_as_bytes(_file) == bytes and not FileAccess.file_exists(_file + GamePackage.PART), "refused, and as it was: " + what, why)
	refused.call("cut short".to_utf8_buffer(), "no ZIP")
	refused.call(whole.slice(0, whole.size() / 2), "half of one")
	var files := _fresh()
	_put(_file, files)
	var bytes := FileAccess.get_file_as_bytes(_file)
	var at := bytes.hex_encode().find("textures/a.png".to_utf8_buffer().hex_encode()) / 2
	for i in range(at + 200, at + 240):
		bytes[i] = bytes[i] ^ 0xff
	refused.call(bytes, "a damaged picture")
	var make := func(change: Dictionary) -> PackedByteArray:
		var with := files.duplicate()
		with.merge(change, true)
		_put(_file, with)
		return FileAccess.get_file_as_bytes(_file)
	refused.call(make.call({"world/world.json": "{oops".to_utf8_buffer()}), "a list of maps that cannot be read")
	refused.call(make.call({"world/world.json": '{"version": 2, "maps": {}}'.to_utf8_buffer()}), "maps of a newer version")
	files.erase("game.json")
	refused.call(make.call({}), "one with nothing of the editor's")
	DirAccess.remove_absolute(_file)
	_expect(GamePackage.save_map(path, "X", _map()) != "" and not FileAccess.file_exists(_file), "the file gone: refused, and not made")
	_expect(VoxelSave.read(path).is_empty() and not VoxelSave.there_is(path), "and nothing is read from it")

func _check_backups() -> void:
	var folder := _file.get_base_dir() + "/backups"
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	_put(_file, _fresh())
	var before := FileAccess.get_file_as_bytes(_file)
	var others: Array[String] = ["Test game notes.txt", "Test game 2.chargame", "Another 2020-01-01.chargame"]
	for file: String in others + range(1, 13).map(func(day: int) -> String: return "Test game 2020-01-%02d.chargame" % day):
		FileAccess.open(folder.path_join(file), FileAccess.WRITE).store_string("old")
	var path := GamePackage.path_of(_file, "one-map")
	GamePackage.save_map(path, "X", _map())
	GamePackage.save_map(path, "Y", _map())
	var today := "Test game %s.chargame" % Time.get_date_string_from_system()
	_expect(FileAccess.get_file_as_bytes(folder.path_join(today)) == before, "the first save of a day keeps the file as it was, and the next leaves that")
	var left := Array(DirAccess.get_files_at(folder))
	_expect(left.size() == 13 and others.all(func(one: String) -> bool: return one in left) and today in left
		and not "Test game 2020-01-03.chargame" in left and "Test game 2020-01-04.chargame" in left, "the last 10 are kept, and no other file is touched", left)

func _check_real(package: String, map: String) -> void:
	DirAccess.copy_absolute(package, _file)
	var before := _editors(_all(_file))
	var its := VoxelSave.read(map)
	var path := GamePackage.path_of(_file, "real")
	var began := Time.get_ticks_msec()
	var why := GamePackage.save_map(path, "Real", its)
	var took := Time.get_ticks_msec() - began
	_expect(why == "" and _editors(_all(_file)) == before, "the real file: the editor's %d entries are as they were (%d ms)" % [before.size(), took], why)
	began = Time.get_ticks_msec()
	_expect(VoxelSave.read(path) == its, "and the real map is the same: %d chunks, %d objects (read in %d ms)" % [its["chunks"].size(), its["objects"].size(), Time.get_ticks_msec() - began])
	print("          uses ", GamePackage.read_index(_file)["index"]["maps"]["real"]["uses"])
