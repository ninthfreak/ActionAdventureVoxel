class_name GamePackage
## The shared game file (docs/shared-game-file.md): a .chargame, which is a ZIP that VoxelCharacterMaker's editor
## makes and writes too. What is under world/ in it is this game's, the maps; the rest is the editor's, and saving a map
## copies it as it is on disk at that moment. The policies are both's: PeopleLink saves those.
##
## A map in one has a path like one in a folder: ".../Diesel_world.chargame/world/maps/coco-homes.vxel".

const ENDING := ".chargame"
const EDITORS := "game.json"                         ## without it, it is no game file
const WORLD := "world/"
const INDEX := "world/world.json"
const MAPS := "world/maps/"
const VERSION := 1                                   ## of world/
const PART := ".game.part"                           ## what a save writes beside the file; the editor has its own ending
const TRIES := 5                                     ## how often a save begins again when the file changed meanwhile
const BACKUPS := "backups"
const KEPT := 10

## Called just before a save takes its place: the test saves as the editor there.
static var before_swap := Callable()

static func path_of(package: String, id: String) -> String:
	return package.path_join(MAPS + id + ".vxel")

## Whether it is the path of a map in a game file.
static func holds(path: String) -> bool:
	return path.contains(ENDING + "/" + MAPS)

static func package_of(path: String) -> String:
	return path.left(path.rfind(ENDING + "/" + MAPS) + ENDING.length())

static func id_of(path: String) -> String:
	return path.get_file().get_basename()

# --- Reading ------------------------------------------------------------------

## What world.json says, and which maps there are: {index, ids}, or {error}.
static func read_index(package: String) -> Dictionary:
	var found := _entries(package, func(entry: String) -> bool: return entry == INDEX or entry == EDITORS)
	if found.has("error"):
		return found
	var out := _index_in(found["files"], package)
	if not out.has("error"):
		out["ids"] = found["names"].filter(func(entry: String) -> bool: return entry.begins_with(MAPS) and entry.ends_with(".vxel")) \
			.map(func(entry: String) -> String: return id_of(entry))
	return out

## The maps in a game file, by name: {maps: [[id, name, whether it is there]]}, or {error}.
static func maps_in(package: String) -> Dictionary:
	var found := read_index(package)
	if found.has("error"):
		return found
	var said: Dictionary = found["index"]["maps"]
	var maps := []
	for id: String in found["ids"] + said.keys().filter(func(one: String) -> bool: return not one in found["ids"]):
		maps.append([id, name_in(found["index"], id), id in found["ids"]])
	maps.sort_custom(func(a: Array, b: Array) -> bool: return a[1].naturalnocasecmp_to(b[1]) < 0)
	return {"maps": maps}

static func name_in(index: Dictionary, id: String) -> String:
	var entry: Variant = index["maps"].get(id)
	return entry["name"] if entry is Dictionary and entry.get("name") is String else id

static func name_of(path: String) -> String:
	var found := read_index(package_of(path))
	return id_of(path) if found.has("error") else name_in(found["index"], id_of(path))

## A map's .vxel, put in a file of its own to read it from: "" if it cannot be read. To be deleted after.
static func taken_out(path: String) -> String:
	var entry := MAPS + path.get_file()
	var found := _entries(package_of(path), func(one: String) -> bool: return one == entry)
	if found.has("error") or not found["files"].has(entry):
		return ""
	var file := FileAccess.open(_temporary(), FileAccess.WRITE)
	if not file or not file.store_buffer(found["files"][entry]):
		return ""
	file.close()
	return _temporary()

static func has_map(path: String) -> bool:
	var zip := ZIPReader.new()
	return FileAccess.file_exists(package_of(path)) and zip.open(package_of(path)) == OK and zip.file_exists(MAPS + path.get_file())

static func _temporary() -> String:
	return "user://in_package_%d.vxel" % OS.get_process_id()

## The entries of a game file that are wanted: {files: {entry: bytes}, names: all of them}, or {error}. Godot's ZIPReader
## gives nothing for a damaged entry, so an empty one counts as damaged.
static func _entries(package: String, wanted: Callable) -> Dictionary:
	if not FileAccess.file_exists(package):
		return {"error": "%s is not there." % package.get_file()}
	var zip := ZIPReader.new()
	if zip.open(package) != OK:
		return {"error": "%s cannot be read." % package.get_file()}
	var names := Array(zip.get_files()).filter(func(entry: String) -> bool: return not entry.ends_with("/"))
	var files := {}
	for entry: String in names:
		if wanted.call(entry):
			files[entry] = zip.read_file(entry)
			if files[entry].is_empty():
				return {"error": "%s in %s is damaged or empty." % [entry, package.get_file()]}
	return {"files": files, "names": names}

static func _index_in(files: Dictionary, package: String) -> Dictionary:
	if not files.has(EDITORS):
		return {"error": "%s is not a game file of the editor's." % package.get_file()}
	if not files.has(INDEX):
		return {"index": {"format": "world", "version": VERSION, "maps": {}}}
	var index: Variant = JSON.parse_string(files[INDEX].get_string_from_utf8())
	if not index is Dictionary or not index.get("maps") is Dictionary or not index.get("version") is float:
		return {"error": "The list of maps in %s cannot be read." % package.get_file()}
	return {"index": JsonIO.normalize_numbers(index)}

# --- Saving -------------------------------------------------------------------

## The id a map of this name is saved under: that of the map there with the name, or a new one.
static func id_for(found: Dictionary, map_name: String) -> String:
	for id: String in _ids_in(found):
		if name_in(found["index"], id).nocasecmp_to(map_name.strip_edges()) == 0:
			return id
	var letters := RegEx.create_from_string("[a-z0-9]+")
	var base := "-".join(letters.search_all(map_name.to_lower()).map(func(one: RegExMatch) -> String: return one.get_string()))
	base = base if base else "map"
	var taken: Array = _ids_in(found) + found["index"].get("groups", {}).keys()       # they share one set of ids
	var out := base
	var n := 2
	while out in taken:
		out = "%s-%d" % [base, n]
		n += 1
	return out

static func _ids_in(found: Dictionary) -> Array:
	var said: Array = found["index"]["maps"].keys()
	return said + found["ids"].filter(func(id: String) -> bool: return not id in said)

## Put a map (VoxelSave.data_of) in a game file, with the name to show. "" or why not; the file is then as it was.
static func save_map(path: String, map_name: String, save_data: Dictionary) -> String:
	var err := VoxelSave.write(_temporary(), VoxelSave.as_in_the_game_file(save_data))
	var map := FileAccess.get_file_as_bytes(_temporary())
	DirAccess.remove_absolute(_temporary())
	if err != OK or map.is_empty():
		return "The map could not be written (%s)." % error_string(err)
	var package := package_of(path)
	var id := id_of(path)
	var uses := VoxelSave.uses_of(save_data)
	for i in TRIES:
		var stamp := FileAccess.get_md5(package)
		var found := _entries(package, func(_entry: String) -> bool: return true)
		if found.has("error"):
			return found["error"]
		var files: Dictionary = found["files"]
		var its := _index_in(files, package)
		if its.has("error"):
			return its["error"]
		var index: Dictionary = its["index"]
		if index["version"] > VERSION:
			return "The maps in %s were saved by a newer version of the game." % package.get_file()
		var entry: Dictionary = index["maps"].get_or_add(id, {})
		entry["name"] = map_name
		entry.get_or_add("uses", {}).merge(uses, true)
		files[INDEX] = (JSON.stringify(index, "\t") + "\n").to_utf8_buffer()
		files[MAPS + id + ".vxel"] = map
		var wrong := _write(package + PART, files)
		if not wrong:
			wrong = back_up(package)
		if wrong:
			DirAccess.remove_absolute(package + PART)
			return wrong
		if before_swap.is_valid():
			before_swap.call()
		if FileAccess.get_md5(package) != stamp:      # the editor saved meanwhile: take its part as it is now
			DirAccess.remove_absolute(package + PART)
			continue
		err = DirAccess.rename_absolute(package + PART, package)
		if err != OK:
			DirAccess.remove_absolute(package + PART)
			return "%s could not be replaced (%s)." % [package.get_file(), error_string(err)]
		return ""
	return "%s kept changing while it was being saved. Try again." % package.get_file()

## Write a game file, and read it back: "" if all that should be in it is, byte for byte.
static func _write(part: String, files: Dictionary) -> String:
	var failed := "%s could not be written. Is the disk full?" % part.get_file()
	var zip := ZIPPacker.new()
	if zip.open(part) != OK:
		return failed
	var ok := true
	for entry: String in files:
		# pictures and maps are compressed already
		zip.compression_level = ZIPPacker.COMPRESSION_NONE if entry.get_extension() in ["png", "vxel"] else ZIPPacker.COMPRESSION_FAST
		ok = zip.start_file(entry) == OK and zip.write_file(files[entry]) == OK and zip.close_file() == OK and ok
	if zip.close() != OK or not ok:
		return failed
	return "" if _entries(part, func(_entry: String) -> bool: return true).get("files") == files else failed

## A copy of the file as it is, before the first save of a day, and the last KEPT of those.
static func back_up(package: String) -> String:
	var folder := package.get_base_dir().path_join(BACKUPS)
	var base := package.get_file().get_basename() + " "
	var copy := folder.path_join(base + Time.get_date_string_from_system() + ENDING)
	if FileAccess.file_exists(copy):
		return ""
	DirAccess.make_dir_recursive_absolute(folder)
	var err := DirAccess.copy_absolute(package, copy + PART)
	if err == OK:
		err = DirAccess.rename_absolute(copy + PART, copy)
	if err != OK:
		return "No backup could be made in %s (%s)." % [folder, error_string(err)]
	var ours := Array(DirAccess.get_files_at(folder)).filter(func(file: String) -> bool:
		return file.begins_with(base) and file.trim_prefix(base).match("????-??-??" + ENDING))
	ours.sort()
	for old: String in ours.slice(0, -KEPT) if ours.size() > KEPT else []:
		DirAccess.remove_absolute(folder.path_join(old))
	return ""
