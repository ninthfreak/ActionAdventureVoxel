@tool
class_name ObjectGlb
extends RefCounted

## An object as the game reads it (ObjectShape; SPEC.md section 7.10): two files named for its id, hyphens for
## underscores, in the game's `objects/` folder:
##
##   - `<name>.glb`: its shape, in Godot's axes and meters (x across, y up, front at -z; the origin the middle of its
##     floor), flat-shaded: a surface for each color role it uses, with a material named for the role, in the first
##     palette's color. Its moving pieces are nodes, each at its pivot, nested as they sit on each other, and its
##     spots empty nodes, each at its place, facing its way, under what it sits on (scene_of). Its clips are its
##     animations, each named for its clip, moving the pieces' nodes (ObjectClips.animation_of).
##     Written by Godot's own glTF writer.
##   - `<name>.json`: what a .glb does not say: its name, its size in blocks, its roles in order, every palette (each
##     role's color by name and by value: the game recolors the role's material), how each piece moves, each spot's
##     kind (stand or seat), and each clip's length, whether it loops (a .glb does not say) and the pieces it moves.
##
## Unlike a block's, an object's file is not under PrismCraft's contract: it has colors and moving pieces. Nothing is refused for a part outside its space (ObjectShape.parts_outside says it, on the tab).

const FOLDER := "objects"
const GENERATOR := "VoxelCharacterMaker objects"
const PLAYER := "AnimationPlayer"     ## the node an object's clips are on, in the scene that is written


## The file name the game asks for, without its ending: the id with hyphens for underscores.
static func base_name(id: String) -> String:
	return id.replace("_", "-")


## The colors an object is drawn in: its first palette's, by role (a role without one is gray). Here, in
## core/, and not in the editor's BlockThumb (which draws with it): the game copies core/ and not editor/.
static func colors_of(it: GarmentItem) -> Dictionary:
	var out := {}
	var palette: Dictionary = it.palettes.get(it.first_palette(), {})
	for role in it.roles:
		var name := String(palette.get(role, ""))
		out[role] = GameColors.color(name) if GameColors.has(name) else Color8(150, 150, 150)
	return out


## The object as a scene: a Node3D named for its id, holding its body as a MeshInstance3D, "shape" (the parts in no
## piece), and a Node3D for each piece that sits on the body, named for it, at its pivot; each of those holds its own
## parts as a "shape" (vertices from its pivot) and a Node3D for each piece that sits on it, and so on. At rest a
## piece's node is only moved, never turned: the game turns or slides it about its own place (facts_of says how).
## Each spot is a Node3D named for it, under the node of what it sits on, at its place and turned about up to face its
## way: its -z is where a person there faces, as a character's front is (GameCharacter.sit_on and stand_at).
static func scene_of(it: GarmentItem) -> Node3D:
	var colors := colors_of(it)
	var polys := HeldItemShape.polygons(it, colors)
	var materials := {}                                  # one material a role, shared by every piece: one to recolor
	for role in it.roles:
		var material := StandardMaterial3D.new()
		material.resource_name = role
		material.albedo_color = colors.get(role, Color.GRAY)
		materials[role] = material
	var root := Node3D.new()
	root.name = base_name(it.id)
	var body := _shape_of(it, polys, materials, "", Vector3.ZERO)
	if body != null:
		root.add_child(body)
	_add_pieces(it, polys, materials, root, "", Vector3.ZERO)
	var paths := piece_paths(it)
	for spot in it.spots:
		var on := String(spot["on"])
		var parent: Node3D = root if on.is_empty() else root.get_node(NodePath(String(paths[on])))
		var at := Vector3.ZERO if on.is_empty() else ObjectShape.pivot_of(it.pieces[ObjectShape.piece_index(it, on)])
		var node := Node3D.new()
		node.name = String(spot["name"])
		node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(spot["facing"]))),
			to_godot(ObjectShape.place_of(spot) - at))
		parent.add_child(node)
	if not it.clips.is_empty():                        # its clips, played on the pieces' nodes (ObjectClips)
		var player := AnimationPlayer.new()
		player.name = PLAYER
		var library := AnimationLibrary.new()
		for clip in it.clips:
			library.add_animation(StringName(String(clip["name"])), ObjectClips.animation_of(it, clip))
		player.add_animation_library(&"", library)
		root.add_child(player)
	_own(root, root)
	return root


static func _own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		_own(child, root)


static func _add_pieces(it: GarmentItem, polys: Array, materials: Dictionary, parent: Node3D, on: String,
		at: Vector3) -> void:
	for name in ObjectShape.pieces_on(it, on):
		var piece: Dictionary = it.pieces[ObjectShape.piece_index(it, name)]
		var pivot := ObjectShape.pivot_of(piece)
		var node := Node3D.new()
		node.name = name
		node.position = to_godot(pivot - at)
		parent.add_child(node)
		var shape := _shape_of(it, polys, materials, name, pivot)
		if shape != null:
			node.add_child(shape)
		_add_pieces(it, polys, materials, node, name, pivot)


## A way or a place in the figure's units as Godot has it, in meters (BlockShape.godot_point).
static func to_godot(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.z, v.y) * FigureAxes.UNIT


## A piece's parts ("": the body's) as one MeshInstance3D, "shape", from its pivot: a surface for each color role, in
## the roles' own order, with the role's material (materials: role -> it). Null if it has none.
static func _shape_of(it: GarmentItem, polys: Array, materials: Dictionary, piece: String, pivot: Vector3) \
		-> MeshInstance3D:
	var from := to_godot(pivot)
	var by_role := {}                                    # role -> [verts, normals, indices]
	for q in polys:
		var part: Dictionary = it.parts[int(q["part"])]
		if ObjectShape.piece_of_part(part) != piece:
			continue
		var role := String(part.get("role", ""))
		if not by_role.has(role):
			by_role[role] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		var flat: PackedFloat64Array = q["pts"]
		var corners := PackedVector3Array()
		for k in flat.size() / 3:
			corners.append(BlockShape.godot_point(flat, 3 * k) - from)
		var normal := Vector3.ZERO                        # Newell's, as BlockShape.faces
		for k in corners.size():
			var a := corners[k]
			var b := corners[(k + 1) % corners.size()]
			normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		if normal.length() < 1e-9:
			continue
		normal = normal.normalized()
		var lists: Array = by_role[role]                 # packed arrays are values: taken out, added to, put back
		var verts: PackedVector3Array = lists[0]
		var normals: PackedVector3Array = lists[1]
		var indices: PackedInt32Array = lists[2]
		var base := verts.size()
		for c in corners:
			verts.append(c)
			normals.append(normal)
		for i in range(1, corners.size() - 1):           # Godot's front is clockwise: laid the other way round
			indices.append_array(PackedInt32Array([base, base + i + 1, base + i]))
		by_role[role] = [verts, normals, indices]
	if by_role.is_empty():
		return null
	var mesh := ArrayMesh.new()
	for role in it.roles:
		if not by_role.has(role):
			continue
		var lists: Array = by_role[role]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = lists[0]
		arrays[Mesh.ARRAY_NORMAL] = lists[1]
		arrays[Mesh.ARRAY_INDEX] = lists[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials[role])
		mesh.surface_set_name(mesh.get_surface_count() - 1, role)
	var shape := MeshInstance3D.new()
	shape.name = "shape"
	shape.mesh = mesh
	return shape


## What the .json says of each piece, each after what it sits on: its name, what it sits on ("" the body), its node's
## path from the object's own node, its pivot (Godot's axes, meters, from the object's origin), how it moves, the
## axis it moves about or along (Godot's axes; a turn goes the right-hand way about it, as Basis(axis, angle) does),
## and, for a hinge or a slide, its ends (degrees, or meters) about its place at rest, 0.
static func pieces_of(it: GarmentItem) -> Array:
	var out: Array = []
	var paths := piece_paths(it)
	for entry in ObjectShape.piece_tree(it):
		var name := String(entry[0])
		var piece: Dictionary = it.pieces[ObjectShape.piece_index(it, name)]
		var on := String(piece["on"])
		var pivot := to_godot(ObjectShape.pivot_of(piece))
		var way := to_godot(ObjectShape.axis_way(piece)) / FigureAxes.UNIT
		var facts := {"name": name, "on": on, "path": paths[name], "pivot": [_r(pivot.x), _r(pivot.y), _r(pivot.z)],
			"motion": String(piece["motion"]), "axis": [_r(way.x), _r(way.y), _r(way.z)]}
		match String(piece["motion"]):
			ObjectShape.HINGE:
				facts["low"] = _r(float(piece["low"]))
				facts["high"] = _r(float(piece["high"]))
				facts["units"] = "degrees"
			ObjectShape.SLIDE:
				facts["low"] = _r(float(piece["low"]) * FigureAxes.UNIT)
				facts["high"] = _r(float(piece["high"]) * FigureAxes.UNIT)
				facts["units"] = "meters"
		out.append(facts)
	return out


## Each piece's node's path from the object's own node: name -> path ("" the object's own node, "").
static func piece_paths(it: GarmentItem) -> Dictionary:
	var paths := {"": ""}
	for entry in ObjectShape.piece_tree(it):
		var name := String(entry[0])
		var on := String(it.pieces[ObjectShape.piece_index(it, name)]["on"])
		paths[name] = name if on.is_empty() else String(paths[on]) + "/" + name
	return paths


## What the .json says of each spot: its name, kind (stand or seat), what it sits on ("" the body), its node's path,
## its place (Godot's axes, meters, from the object's origin, at rest) and its facing (degrees about Godot's up, the
## right-hand way, from the object's front, -z).
static func spots_of(it: GarmentItem) -> Array:
	var out: Array = []
	var paths := piece_paths(it)
	for spot in it.spots:
		var on := String(spot["on"])
		var name := String(spot["name"])
		var place := to_godot(ObjectShape.place_of(spot))
		out.append({"name": name, "kind": String(spot["kind"]), "on": on,
			"path": name if on.is_empty() else String(paths[on]) + "/" + name,
			"place": [_r(place.x), _r(place.y), _r(place.z)], "facing": _r(float(spot["facing"]))})
	return out


## A number kept to six places (no float dust, such as -0.0 or 0.30000000000000004, in the file).
static func _r(v: float) -> float:
	var out := snappedf(v, 0.000001)
	return 0.0 if out == 0.0 else out


## What the .json beside the .glb says.
static func facts_of(it: GarmentItem) -> Dictionary:
	var size := ObjectShape.clean_size(it.blocks_size)
	var palettes := {}
	for palette in it.palettes.keys():
		var set_for: Dictionary = it.palettes[palette]
		var out := {}
		for role in it.roles:
			var name := String(set_for.get(role, ""))
			out[role] = {"color": name, "value": "#" + GameColors.color(name).to_html(false) if GameColors.has(name)
				else ""}
		palettes[String(palette)] = out
	return {"generator": GENERATOR, "id": it.id, "name": it.name,
		"size": {"across": size[0], "deep": size[1], "tall": size[2]},
		"roles": Array(it.roles), "first_palette": it.first_palette(), "palettes": palettes, "pieces": pieces_of(it),
		"spots": spots_of(it), "clips": ObjectClips.facts_of(it)}


## Write an object's two files into a folder. Returns "" or what went wrong.
static func export(it: GarmentItem, folder: String) -> String:
	if it.parts.is_empty():
		return "%s has no parts" % it.name
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK and not DirAccess.dir_exists_absolute(folder):
		return "could not make %s" % folder
	var root := scene_of(it)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	var path := folder.path_join(base_name(it.id) + ".glb")
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	root.free()
	if err != OK:
		return "%s: the .glb was not written (%s)" % [it.name, error_string(err)]
	var f := FileAccess.open(folder.path_join(base_name(it.id) + ".json"), FileAccess.WRITE)
	if f == null:
		return "%s: the .json was not written" % it.name
	f.store_string(JSON.stringify(facts_of(it), "\t", false) + "\n")
	f.close()
	return ""


## Write every object of a game file into a folder, and take away the files of objects no longer in it that an
## export wrote (ExportLedger). Returns {written: [names], refused: [what was wrong], removed: [file names]}.
static func export_all(game: GameFile, folder: String) -> Dictionary:
	var written: Array = []
	var refused: Array = []
	var keep: Array[String] = []
	var files: Array[String] = []
	DirAccess.make_dir_recursive_absolute(folder)
	for id in game.item_ids_made_on(GarmentItem.OBJECT):
		var it := game.item(id)
		keep.append_array([base_name(id) + ".glb", base_name(id) + ".json"])
		var why := export(it, folder)
		if why.is_empty():
			written.append(base_name(id))
			files.append_array([base_name(id) + ".glb", base_name(id) + ".json"])
		else:
			refused.append(why)
	return {"written": written, "refused": refused, "removed": ExportLedger.prune(folder, keep, files)}
