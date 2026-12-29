class_name VoxelSave
## Maps on disk (.vxel): one dictionary, written by Godot (store_var) into a file it
## compresses. Maps from before 2026-12-29 are the same dictionary as JSON text, with
## its chunks in base64; they still open, and are written the new way when saved.
##
##   version  2
##   palette  every block's name, at its id in this file
##   chunks   Vector3i -> the chunk's blocks (ChunkData.blocks)
##   rots     Vector3i -> how each is turned (ChunkData.rots)
##   gen_version, params_hash   which map generator made it (voxel_world.gd)

const COMPRESSION := FileAccess.COMPRESSION_ZSTD
const COMPRESSED := "GCPF"                           ## what a file Godot compressed starts with

## Metadata (e.g. gen_version) from the most recent successful load_world call.
static var last_meta: Dictionary = {}

static func save_world(world: Node, path: String, meta: Dictionary = {}) -> Error:
	var dir_path := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)

	var chunks := {}
	var rots := {}
	for ck: Vector3i in world.get_chunk_keys():
		var data: ChunkData = world.get_chunk_data(ck)
		if not data or data.is_empty():
			continue
		chunks[ck] = data.blocks
		rots[ck] = data.rots

	var save_data := {
		"version": 2,
		"palette": _palette(),
		"chunks": chunks,
		"rots": rots,
	}
	save_data.merge(meta)

	# written beside it and then put in its place, so that a save cut short leaves
	# the map there was
	var fresh := path + ".new"
	var f := FileAccess.open_compressed(fresh, FileAccess.WRITE, COMPRESSION)
	if not f:
		return FileAccess.get_open_error()
	f.store_var(save_data)
	f.close()
	return DirAccess.rename_absolute(fresh, path)

## A map file's dictionary, with its chunks as bytes by Vector3i; empty when the file
## is not a map. Nothing in the world is touched, so a bad file does no harm.
static func read(path: String) -> Dictionary:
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
	if not (found is Dictionary) or not (found.get("palette") is Array) \
			or not (found.get("chunks") is Dictionary) or not (found.get("rots", {}) is Dictionary):
		return false
	for block_name: Variant in found["palette"]:
		if not (block_name is String):
			return false
	for part: Dictionary in [found["chunks"], found.get("rots", {})]:
		for ck: Variant in part:
			if not (ck is Vector3i) or not (part[ck] is PackedByteArray) or part[ck].size() != ChunkData.VOLUME:
				return false
	return true

static func load_world(world: Node, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var save_data := read(path)
	if save_data.is_empty():
		return ERR_PARSE_ERROR
	put_in(world, save_data)
	return OK

## Put a map that was read into the world, over what is there.
static func put_in(world: Node, save_data: Dictionary) -> void:
	last_meta = {
		"gen_version": int(save_data.get("gen_version", 0)),
		"params_hash": int(save_data.get("params_hash", 0)),
	}
	var palette: Array = save_data["palette"]
	var same_ids := palette == _palette()             # nothing to look up, block by block
	var id_remap: Array[int] = []
	for block_name: String in palette:
		id_remap.append(BlockRegistry.get_id(block_name))

	var chunks: Dictionary = save_data["chunks"]
	var rots: Dictionary = save_data.get("rots", {})
	for ck: Vector3i in chunks:
		var raw: PackedByteArray = chunks[ck]
		var data := ChunkData.new()
		if not same_ids:
			for i in raw.size():
				raw[i] = id_remap[raw[i]] if raw[i] < id_remap.size() else BlockRegistry.AIR
		data.blocks = raw
		if rots.has(ck):
			data.rots = rots[ck]
		world.set_chunk_data(ck, data)

	world.rebuild_all()

static func _palette() -> Array:
	var out := []
	for i in BlockRegistry.block_count():
		out.append(BlockRegistry.get_name_from_id(i))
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
