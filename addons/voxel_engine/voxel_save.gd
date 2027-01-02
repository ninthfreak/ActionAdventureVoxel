class_name VoxelSave
## Maps on disk (.vxel): one dictionary, written by Godot (store_var) into a file it
## compresses. Maps from before 2026-12-29 are the same dictionary as JSON text, with
## its chunks in base64; they still open, and are written the new way when saved.
##
##   version        3
##   shape_palette  every shape's name, at its id in this file ("air" first)
##   mat_palette    every material's name, the same
##   chunks         Vector3i -> the chunk's shapes (ChunkData.shapes)
##   mats           Vector3i -> its materials (ChunkData.mats)
##   rots           Vector3i -> how each block is turned (ChunkData.rots)
##   marks          number -> {at, name, by} (voxel_world.gd); none in a map from before 2026-12-30
##   objects        cell -> {id, turn, open if it is, runs if it is an engine that does by itself, palette and engines if not its usual, belt, pictures and loop (SweepBoards) if it has them} (voxel_world.gd); none in a map from before 2026-12-30
##   depth          how far down its rock goes; none in a map from before 2026-12-30, which had a thin crust
##   strip          true for a driving strip (StripMaker): there is land that is not blocks
##   ids            "game.json" for a map in the shared game file (GamePackage), whose blocks, objects and engines
##                  are spelled as the editor has them: "slab_half". Elsewhere as the exported files: "slab-half"
##   gen_version, params_hash   which map generator made it (voxel_world.gd)
##
## A block whose shape or material there is no more is kept, by its name, and drawn as a stand-in
## (ShapeRegistry.stand_in): `last_missing` says which. It is itself again once it is exported again.
##
## Version 2 (until 2026-12-29) had one palette of "material.shape" names, and the blocks'
## ids in `chunks`. Those still open (_from_v2), and the file is kept beside the map, as
## "<name> (old blocks).vxel", when the map is saved over it.

const COMPRESSION := FileAccess.COMPRESSION_ZSTD
const COMPRESSED := "GCPF"                           ## what a file Godot compressed starts with

## Metadata (e.g. gen_version) from the most recent successful load_world call.
static var last_meta: Dictionary = {}
## The blocks of the map last read that there is no shape or no material for: "slab-half in brick" -> how many.
static var last_missing: Dictionary = {}

static func save_world(world: Node, path: String, meta: Dictionary = {}) -> Error:
	return write(path, data_of(world, meta))

## The dictionary to save a world as.
static func data_of(world: Node, meta: Dictionary = {}) -> Dictionary:
	var chunks := {}
	var mats := {}
	var rots := {}
	for ck: Vector3i in world.get_chunk_keys():
		var data: ChunkData = world.get_chunk_data(ck)
		if not data or data.is_empty():
			continue
		chunks[ck] = data.shapes
		mats[ck] = data.mats
		rots[ck] = data.rots

	var save_data := {
		"version": 3,
		"shape_palette": _shape_names(),
		"mat_palette": _material_names(),
		"chunks": chunks,
		"mats": mats,
		"rots": rots,
	}
	save_data.merge(meta)
	return save_data

static func write(path: String, save_data: Dictionary) -> Error:
	var dir_path := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)

	# written beside it and then put in its place, so that a save cut short leaves
	# the map there was
	var fresh := path + ".new"
	var f := FileAccess.open_compressed(fresh, FileAccess.WRITE, COMPRESSION)
	if not f:
		return FileAccess.get_open_error()
	var stored := f.store_var(save_data)
	f.close()
	if not stored:
		DirAccess.remove_absolute(fresh)
		return ERR_FILE_CANT_WRITE
	_keep_v2(path)
	return DirAccess.rename_absolute(fresh, path)

## Reading a version 2 map swaps its retired shapes for others, so the file is worth
## keeping when a save would replace it.
static func _keep_v2(path: String) -> void:
	var kept := path.get_basename() + " (old blocks).vxel"
	if FileAccess.file_exists(path) and not FileAccess.file_exists(kept) and _read_as_saved(path).has("palette"):
		DirAccess.copy_absolute(path, kept)

## A map file's dictionary as version 3 has it; empty when the file is not a map. Nothing
## in the world is touched, so a bad file does no harm.
static func read(path: String) -> Dictionary:
	if GamePackage.holds(path):
		var alone := GamePackage.taken_out(path)
		var inside := read(alone) if alone else {}
		if alone:
			DirAccess.remove_absolute(alone)
		return inside
	var out := _read_as_saved(path)
	if out.get("ids") == EDITORS_IDS:
		_spell_as_exported(out)
	return _from_v2(out) if out.has("palette") else out

static func there_is(path: String) -> bool:
	return GamePackage.has_map(path) if GamePackage.holds(path) else FileAccess.file_exists(path)

# --- The shared game file -----------------------------------------------------

const EDITORS_IDS := "game.json"

## A map's dictionary with the ids as the editor has them. A material's is the same in both. A placed item is
## two things there: "kerosene-lamp-hang" is "kerosene_lamp", placed the "way" called "hang".
static func as_in_the_game_file(save_data: Dictionary) -> Dictionary:
	var out := save_data.duplicate()
	out["ids"] = EDITORS_IDS
	out["shape_palette"] = save_data["shape_palette"].map(_as_the_editor)
	out["objects"] = {}
	for at: Vector3i in save_data.get("objects", {}):
		var object: Dictionary = save_data["objects"][at].duplicate()
		var chosen := ObjectRegistry.chosen_as(object["id"])
		if chosen != object["id"]:
			object["way"] = object["id"].trim_prefix(chosen + "-")
		object["id"] = _as_the_editor(chosen)
		if object.has("engines"):
			var engines := {}
			for mount: String in object["engines"]:
				engines[mount] = _as_the_editor(object["engines"][mount])
			object["engines"] = engines
		out["objects"][at] = object
	return out

static func _as_the_editor(id: String) -> String:
	return id.replace("-", "_")

static func _as_exported(id: String) -> String:
	return id.replace("_", "-")

static func _spell_as_exported(save_data: Dictionary) -> void:
	save_data.erase("ids")
	if save_data.get("shape_palette") is Array:
		save_data["shape_palette"] = save_data["shape_palette"].map(_as_exported)
	var objects: Variant = save_data.get("objects")
	for object: Variant in objects.values() if objects is Dictionary else []:
		if not object is Dictionary or not object.get("id") is String:
			continue
		object["id"] = _as_exported(object["id"])
		if object.get("way") is String:
			object["id"] += "-" + object["way"]
			object.erase("way")
		if object.get("engines") is Dictionary:
			for mount: Variant in object["engines"]:
				if object["engines"][mount] is String:
					object["engines"][mount] = _as_exported(object["engines"][mount])

## What a map has in it, by the editor's ids: for it to say "3 maps use this" before one is deleted.
static func uses_of(save_data: Dictionary) -> Dictionary:
	var shapes := {}
	var materials := {}
	for ck: Vector3i in save_data["chunks"]:
		var chunk: PackedByteArray = save_data["chunks"][ck]
		var mats: PackedByteArray = save_data["mats"][ck]
		for id in range(1, save_data["shape_palette"].size()):
			if not shapes.has(id) and chunk.has(id):
				shapes[id] = _as_the_editor(save_data["shape_palette"][id])
		for id in save_data["mat_palette"].size():
			# air has material 0 too
			if not materials.has(id) and mats.has(id) and (id > 0 or mats.count(0) > chunk.count(ShapeRegistry.AIR)):
				materials[id] = save_data["mat_palette"][id]
	var objects := {}
	var placed := {}
	for object: Dictionary in save_data.get("objects", {}).values():
		if ObjectRegistry.is_table(object["id"]):       # none of the editor's objects, but it is made of materials
			for material: String in ObjectRegistry.table_materials(object.get("palette", "")).values():
				if not material in materials.values():
					materials[material] = material
			continue
		if ObjectRegistry.is_board(object["id"]):       # nor is that
			continue
		var chosen := ObjectRegistry.chosen_as(object["id"])
		if chosen != object["id"]:
			placed[[_as_the_editor(chosen), object["id"].trim_prefix(chosen + "-")]] = true
		elif not ObjectRegistry.is_coded(chosen):         # an engine's code says all there is to it
			objects[_as_the_editor(chosen)] = true
		for engine: String in object.get("engines", {}).values():
			if engine and not ObjectRegistry.is_coded(engine):
				objects[_as_the_editor(engine)] = true
	var out := {"blocks": shapes.values(), "materials": materials.values(), "objects": objects.keys(), "placed": placed.keys()}
	for what: String in out:
		out[what].sort()
	return out


## The dictionary in the version it was saved in, its chunks as bytes by Vector3i.
static func _read_as_saved(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if not f:
		return {}
	var out: Variant
	if f.get_buffer(COMPRESSED.length()) == COMPRESSED.to_ascii_buffer():
		f = FileAccess.open_compressed(path, FileAccess.READ, COMPRESSION)
		if not f:
			return {}
		out = f.get_var()
	else:
		f.seek(0)
		out = _from_json(f.get_as_text())
	return out if _is_map(out) else {}

## Whether it is all there: a file cut short still reads as a dictionary, with holes.
static func _is_map(found: Variant) -> bool:
	if not (found is Dictionary) or not (found.get("chunks") is Dictionary):
		return false
	var v2: bool = found.has("palette")
	for palette: Variant in ([found["palette"]] if v2 else [found.get("shape_palette"), found.get("mat_palette")]):
		if not (palette is Array) or not palette.all(func(one: Variant) -> bool: return one is String):
			return false
	for part: Variant in [found["chunks"], found.get("rots", {}), {} if v2 else found.get("mats")]:
		if not (part is Dictionary):
			return false
		for ck: Variant in part:
			if not (ck is Vector3i) or not (part[ck] is PackedByteArray) or part[ck].size() != ChunkData.VOLUME:
				return false
	return v2 or found["mats"].has_all(found["chunks"].keys())

static func load_world(world: Node, path: String) -> Error:
	if not there_is(path):
		return ERR_FILE_NOT_FOUND
	var save_data := read(path)
	if save_data.is_empty():
		return ERR_PARSE_ERROR
	if not has_room(save_data):
		return ERR_OUT_OF_MEMORY
	put_in(world, save_data)
	return OK

## Whether there are ids enough for the names in a map that are not known here. One that there
## are not is not to be opened: some of its blocks would be lost.
static func has_room(save_data: Dictionary) -> bool:
	var new_to := func(names: Array, finder: Callable) -> int:
		return names.filter(func(one: String) -> bool: return finder.call(one) < 0).size()
	if ShapeRegistry.count() + new_to.call(save_data["shape_palette"], ShapeRegistry.get_id) <= ShapeRegistry.MOST \
			and MaterialRegistry.count() + new_to.call(save_data["mat_palette"], MaterialRegistry.get_id) <= MaterialRegistry.CHECKERED:
		return true
	push_error("map: it has more shapes or materials that are missing here than there is room for, so it was not opened")
	return false

## Put a map that was read into the world, over what is there.
static func put_in(world: Node, save_data: Dictionary) -> void:
	last_meta = {
		"gen_version": int(save_data.get("gen_version", 0)),
		"params_hash": int(save_data.get("params_hash", 0)),
		"marks": _marks_in(save_data.get("marks")),
		"objects": _objects_in(save_data.get("objects")),
		"depth": int(save_data.get("depth", 0)),
		"strip": save_data.get("strip") == true,
	}
	var shape_ids := PackedInt32Array()               # by the file's id; -1 for one not known, until a block has it
	var mat_ids := PackedInt32Array()
	for shape_name: String in save_data["shape_palette"]:
		shape_ids.append(ShapeRegistry.get_id(shape_name))
	for material_name: String in save_data["mat_palette"]:
		mat_ids.append(MaterialRegistry.get_id(material_name))
	# as a rule there is nothing to look up, block by block
	var same_ids: bool = save_data["shape_palette"] == _shape_names() and save_data["mat_palette"] == _material_names() \
		and ShapeRegistry.count() == ShapeRegistry.known() and MaterialRegistry.count() == MaterialRegistry.known()

	var lost := {}                                    # block -> how many: with a number that the file has no name for
	last_missing = {}
	var rots: Dictionary = save_data.get("rots", {})
	for ck: Vector3i in save_data["chunks"]:
		var data := ChunkData.new()
		data.shapes = save_data["chunks"][ck]
		data.mats = save_data["mats"][ck]
		if rots.has(ck):
			data.rots = rots[ck]
		if not same_ids:
			for i in ChunkData.VOLUME:
				var was := Vector2i(data.shapes[i], data.mats[i])
				if was.x == ShapeRegistry.AIR:
					continue
				if was.x >= shape_ids.size() or was.y >= mat_ids.size():
					lost[was] = lost.get(was, 0) + 1
					data.shapes[i] = ShapeRegistry.AIR
					data.mats[i] = 0
					continue
				if shape_ids[was.x] < 0:
					shape_ids[was.x] = ShapeRegistry.stand_in(save_data["shape_palette"][was.x])
				if mat_ids[was.y] < 0:
					mat_ids[was.y] = MaterialRegistry.stand_in(save_data["mat_palette"][was.y])
				var now := Vector2i(shape_ids[was.x], mat_ids[was.y])
				if Blocks.is_missing(now):
					var what := "%s in %s" % [ShapeRegistry.get_name_of(now.x), MaterialRegistry.get_name_of(now.y)]
					last_missing[what] = last_missing.get(what, 0) + 1
				data.shapes[i] = now.x
				data.mats[i] = now.y
		world.set_chunk_data(ck, data)
	for was: Vector2i in lost:
		push_warning("map: %d blocks of shape %s in %s left out, as the file does not say what they are" % [lost[was],
			_name_at(save_data["shape_palette"], was.x), _name_at(save_data["mat_palette"], was.y)])
	for what: String in last_missing:
		push_warning("map: %d blocks of %s are kept, and drawn checkered: there is no such block now" % [last_missing[what], what])

	world.rebuild_all()

static func _marks_in(found: Variant) -> Dictionary:
	var out := {}
	for id: Variant in found if found is Dictionary else {}:
		var mark: Variant = found[id]
		if id is int and mark is Dictionary and mark.get("at") is Vector3i and mark.get("name") is String and mark.get("by") is String:
			out[id] = mark
	return out

## The editor's first car, gone since 2026-12-31. Of the new ones the kei takes up no more room.
const RENAMED := {"car": "kei"}

## One of a name there is no more stays in the map, and is drawn as a magenta box.
static func _objects_in(found: Variant) -> Dictionary:
	var out := {}
	for at: Variant in found if found is Dictionary else {}:
		var object: Variant = found[at]
		if at is Vector3i and object is Dictionary and object.get("id") is String and object.get("turn") is int:
			out[at] = {"id": RENAMED.get(object["id"], object["id"]), "turn": posmod(object["turn"], 4)}
			if object.get("open") == true:
				out[at]["open"] = true
			if object.get("runs") == true:
				out[at]["runs"] = true
			if object.get("palette") is String:
				out[at]["palette"] = object["palette"]
			if object.get("engines") is Dictionary:
				var engines: Dictionary = object["engines"]
				if engines and (engines.keys() + engines.values()).all(func(one: Variant) -> bool: return one is String):
					out[at]["engines"] = engines
			if object.get("belt") is Vector3i:
				out[at]["belt"] = object["belt"]
			if object.has("pictures") and SweepBoards.checked(object["pictures"]):
				out[at]["pictures"] = SweepBoards.checked(object["pictures"])
			if object.has("loop") and SweepBoards.checked_loop(object["loop"]):
				out[at]["loop"] = SweepBoards.checked_loop(object["loop"])
	Belts.tidy(out)
	return out

static func _name_at(palette: Array, id: int) -> String:
	return palette[id] if id < palette.size() else "number %d" % id

static func _shape_names() -> Array:
	return range(ShapeRegistry.count()).map(ShapeRegistry.get_name_of)

static func _material_names() -> Array:
	return range(MaterialRegistry.count()).map(MaterialRegistry.get_name_of)

## A version 2 map as version 3 has it: each block's one id, for a "material.shape" name,
## becomes a shape and a material (OldBlocks). Goes once no version 2 maps are left.
static func _from_v2(v2: Dictionary) -> Dictionary:
	var shape_of := PackedByteArray()                 # by the id in the file
	var mat_of := PackedByteArray()
	shape_of.resize(256)
	mat_of.resize(256)
	var palette: Array = v2["palette"]
	var unknown := {}                                 # id -> how many
	for id in mini(palette.size(), 256):
		var block := OldBlocks.find(palette[id])
		if block.x < 0:
			unknown[id] = 0
		else:
			shape_of[id] = block.x
			mat_of[id] = block.y
	var chunks := {}
	var mats := {}
	for ck: Vector3i in v2["chunks"]:
		var ids: PackedByteArray = v2["chunks"][ck]
		var chunk_mats := PackedByteArray()
		chunk_mats.resize(ChunkData.VOLUME)
		for i in ChunkData.VOLUME:
			var id := ids[i]
			if id:
				chunk_mats[i] = mat_of[id]
				ids[i] = shape_of[id]
				if unknown.has(id):
					unknown[id] += 1
		chunks[ck] = ids
		mats[ck] = chunk_mats
	for id: int in unknown:
		if unknown[id]:
			push_warning("map: %d blocks of %s left out, as there is no such block now" % [unknown[id], palette[id]])
	var out := v2.duplicate()
	out.erase("palette")
	out.merge({"version": 3, "shape_palette": _shape_names(), "mat_palette": _material_names(),
		"chunks": chunks, "mats": mats}, true)
	return out

## A map as it was saved until 2026-12-29: its chunks are base64, by "x,y,z".
static func _from_json(text: String) -> Variant:
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return null
	var out: Dictionary = json.data
	for part in ["chunks", "rots"]:
		if not (out.get(part) is Dictionary):
			continue
		var by_key := {}
		for key: String in out[part]:
			var at := key.split_floats(",")
			if at.size() == 3:
				by_key[Vector3i(int(at[0]), int(at[1]), int(at[2]))] = Marshalls.base64_to_raw(out[part][key])
		out[part] = by_key
	return out
