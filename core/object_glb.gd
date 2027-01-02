@tool
class_name ObjectGlb
extends RefCounted

## An object as the game reads it (ObjectShape; SPEC.md section 7.10): two files named for its id, hyphens for
## underscores, in the game's `objects/` folder:
##
##   - `<name>.glb`: its shape, in Godot's axes and meters (x across, y up, front at -z; the origin the middle of its
##     floor), flat-shaded: a surface for each color role it uses, with a material named for the role, in the first
##     palette's color. Its moving pieces are nodes, each at its pivot, nested as they sit on each other, and its
##     spots empty nodes, each at its place, facing its way, under what it sits on (scene_of), and so its muzzles and
##     exhausts (ItemPoints), each facing out. Its clips are its
##     animations, each named for its clip, moving the pieces' nodes (ObjectClips.animation_of).
##     What glows is a mesh of its own beside "shape", "glow", and the light it gives Godot's own, "light" (ItemLight).
##     Written by Godot's own glTF writer.
##   - `<name>.json`: what a .glb does not say: its name, its size in blocks, its roles in order, every palette (each
##     role's color by name and by value: the game recolors the role's material), how each piece moves, each spot's
##     kind (stand or seat) and where the hands go there, its muzzles and exhausts and how fast it is aimed (what
##     MountedGun goes by), its mounts for engines and what is in them (EngineMount), its light with how it flickers, and each clip's length, whether it loops (a .glb does not say) and the pieces it moves.
##
## A vehicle (VehicleShape) has two .glb files, `<name>-frame.glb` and `<name>-body.glb`, so that the game can change its body; its
## spots and exhausts are nodes of the body's, its wheels and engine mount of the frame's; one .json says it all. What is bolted on it (BoltedThings) has files of its own: the body has only an empty node where each goes, and the .json
## says which file and palette ("bolted"; BoltedOn).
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
	var materials := materials_of(it)
	var root := Node3D.new()
	root.name = base_name(it.id)
	for body in shapes_of(it, polys, materials, "", Vector3.ZERO):
		root.add_child(body)
	_add_pieces(it, polys, materials, root, "", Vector3.ZERO)
	var paths := piece_paths(it)
	for spot in it.spots:
		var on := String(spot["on"])
		var parent: Node3D = root if on.is_empty() else root.get_node(NodePath(String(paths[on])))
		var at := Vector3.ZERO if on.is_empty() else ObjectShape.pivot_of(it.pieces[ObjectShape.piece_index(it, on)])
		var node := Node3D.new()
		node.name = String(spot["name"])
		node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(spot["facing"]))) * Basis(Vector3.RIGHT, deg_to_rad(float(spot.get("lean", 0.0)))),
			to_godot(ObjectShape.place_of(spot) - at))
		parent.add_child(node)
	var names := ItemPoints.outlet_names(it)
	for i in it.outlets.size():                        # its muzzles and exhausts, each facing out
		var on := String(it.outlets[i]["on"])
		var parent: Node3D = root if on.is_empty() else root.get_node(NodePath(String(paths[on])))
		var at := Vector3.ZERO if on.is_empty() else ObjectShape.pivot_of(it.pieces[ObjectShape.piece_index(it, on)])
		var node := Node3D.new()
		node.name = names[i]
		var way := to_godot(ItemPoints.outlet_way(it, i)).normalized()
		node.transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.99 else Vector3.BACK),
			to_godot(ItemPoints.place_of(it.outlets[i]) - at))
		parent.add_child(node)
	names = EngineShape.place_names(it)
	for i in it.engines.size():                        # where an engine's shaft comes, facing out along it (EngineMount)
		var on := String(it.engines[i]["on"])
		var parent: Node3D = root if on.is_empty() else root.get_node(NodePath(String(paths[on])))
		var at := Vector3.ZERO if on.is_empty() else ObjectShape.pivot_of(it.pieces[ObjectShape.piece_index(it, on)])
		var node := Node3D.new()
		node.name = names[i]
		node.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(it.engines[i]["facing"]) + 180.0)), to_godot(ObjectShape.place_of(it.engines[i]) - at))
		parent.add_child(node)
	if not it.light.is_empty():                        # its light, on what it moves with (LightSettings)
		var on := String(it.light["on"])
		if not paths.has(on):
			on = ""
		var from := Vector3.ZERO if on.is_empty() else ObjectShape.pivot_of(it.pieces[ObjectShape.piece_index(it, on)])
		var light := ItemLight.make(it.light)
		light.position = to_godot(LightSettings.place_of(it.light) - from)
		(root if on.is_empty() else root.get_node(NodePath(String(paths[on])))).add_child(light, true)
	if not it.clips.is_empty():                        # its clips, played on the pieces' nodes (ObjectClips)
		var player := AnimationPlayer.new()
		player.name = PLAYER
		var library := AnimationLibrary.new()
		for clip in it.clips:
			library.add_animation(StringName(String(clip["name"])), ObjectClips.animation_of(it, clip))
		player.add_animation_library(&"", library)
		root.add_child(player)
	own(root, root)
	return root


## Make every node under `node` the scene's, so that it is written with it.
static func own(node: Node, root: Node) -> void:
	for child in node.get_children():
		child.owner = root
		own(child, root)


## One material a role, named for it and shared by all that is drawn in it: one to recolor. What glows is shown in
## its color as it is, unshaded; what is see-through has an alpha.
static func materials_of(it: GarmentItem) -> Dictionary:
	var colors := colors_of(it)
	var out := {}
	for role in it.roles:
		var color: Color = colors.get(role, Color.GRAY)
		var material := StandardMaterial3D.new()
		material.resource_name = role
		material.set_meta("extras", {"role": role})      # Godot renames a material that has a piece's name ("door2"): this stays
		match LightSettings.finish_of(it, role):
			LightSettings.GLOWS:
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED       # KHR_materials_unlit
				material.albedo_color = color
			LightSettings.GLASS:
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
				color.a = LightSettings.GLASS_ALPHA
				material.albedo_color = color
			_:
				material.albedo_color = color
		out[role] = material
	return out


static func _add_pieces(it: GarmentItem, polys: Array, materials: Dictionary, parent: Node3D, on: String,
		at: Vector3) -> void:
	for name in ObjectShape.pieces_on(it, on):
		var piece: Dictionary = it.pieces[ObjectShape.piece_index(it, name)]
		var pivot := ObjectShape.pivot_of(piece)
		var node := Node3D.new()
		node.name = name
		node.position = to_godot(pivot - at)
		parent.add_child(node)
		for shape in shapes_of(it, polys, materials, name, pivot):
			node.add_child(shape)
		_add_pieces(it, polys, materials, node, name, pivot)


## A way or a place in the figure's units as Godot has it, in meters (BlockShape.godot_point).
static func to_godot(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.z, v.y) * FigureAxes.UNIT


## A move in the figure's axes and units as Godot has it, in meters.
static func to_godot_move(move: Transform3D) -> Transform3D:
	var b := move.basis
	return Transform3D(Basis(to_godot(b * Vector3(-1, 0, 0)), to_godot(b * Vector3(0, 0, 1)), to_godot(b * Vector3(0, 1, 0)))
		.scaled(Vector3.ONE / FigureAxes.UNIT), to_godot(move.origin))


## A piece's parts ("": the body's) from its pivot: "shape", all that does not glow, and "glow", what does, on its own so
## that it can be put out with the light (ItemLight), its origin under its middle; each only if there is any.
static func shapes_of(it: GarmentItem, polys: Array, materials: Dictionary, piece: String, pivot: Vector3) \
		-> Array[MeshInstance3D]:
	var mine := [[], []]
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for q in polys:
		var part: Dictionary = it.parts[int(q["part"])]
		if ObjectShape.piece_of_part(part) != piece:
			continue
		var glows := LightSettings.finish_of(it, String(part.get("role", ""))) == LightSettings.GLOWS
		(mine[1 if glows else 0] as Array).append(q)
		if glows:
			var flat: PackedFloat64Array = q["pts"]
			for k in range(0, flat.size(), 3):
				lo = lo.min(Vector3(flat[k], flat[k + 1], flat[k + 2]))
				hi = hi.max(Vector3(flat[k], flat[k + 1], flat[k + 2]))
	var out: Array[MeshInstance3D] = []
	var shape := _shape_of(it, mine[0], materials, pivot)
	if shape != null:
		out.append(shape)
	if not (mine[1] as Array).is_empty():
		var base := Vector3(0.5 * (lo.x + hi.x), 0.5 * (lo.y + hi.y), lo.z)
		var glow := _shape_of(it, mine[1], materials, base)
		if glow != null:
			glow.name = ItemLight.GLOW
			glow.position = to_godot(base - pivot)
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			out.append(glow)
	return out


## A face's normal as a .glb file has it: one a hair off straight up or down is made exactly so. Loading a mesh, Godot packs a normal
## and a tangent it makes for it as one turn, which for straight up is half a turn, and a hair off that (1e-7 to 1e-4) comes back
## pointing sideways: the fuel drum's top was shaded as a wall (found and measured in 4.7, 2026-12-31).
static func level(normal: Vector3) -> Vector3:
	if absf(normal.x) < 0.002 and absf(normal.z) < 0.002:
		return Vector3(0.0, signf(normal.y), 0.0)
	return normal


## Polygons as one MeshInstance3D, "shape", from a point: a surface for each color role, in the roles' own order, with the
## role's material (materials: role -> it). Null if there are none.
static func _shape_of(it: GarmentItem, polys: Array, materials: Dictionary, pivot: Vector3) -> MeshInstance3D:
	var from := to_godot(pivot)
	var by_role := {}                                    # role -> [verts, normals, indices]
	for q in polys:
		var part: Dictionary = it.parts[int(q["part"])]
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
		normal = level(normal.normalized())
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
		var facts := {"name": name, "kind": String(spot["kind"]), "on": on,
			"path": name if on.is_empty() else String(paths[on]) + "/" + name,
			"place": [_r(place.x), _r(place.y), _r(place.z)], "facing": _r(float(spot["facing"]))}
		if spot.has("lean"):
			facts["lean"] = _r(float(spot["lean"]))
		if spot.has("floor"):
			facts["floor"] = _r(float(spot["floor"]) * FigureAxes.UNIT)
		if spot.has("hands"):
			facts["hands"] = {"on": String(spot["hands"]["on"])}
			for side: String in ["R", "L"]:
				facts["hands"][side] = {"place": _three(to_godot(ObjectShape.hand_place(spot, side))),
					"thumb": _three(to_godot(ObjectShape.thumb_way(spot, side)) / FigureAxes.UNIT)}
		out.append(facts)
	return out


## What the .json says of each muzzle and exhaust, in the order they fire: its kind, what it moves with, its node's path,
## its place (Godot's axes, meters, from the object's origin, at rest) and the way it goes out.
static func outlets_of(it: GarmentItem) -> Array:
	var out: Array = []
	var paths := piece_paths(it)
	var names := ItemPoints.outlet_names(it)
	for i in it.outlets.size():
		var on := String(it.outlets[i]["on"])
		out.append({"kind": String(it.outlets[i]["kind"]), "on": on,
			"path": names[i] if on.is_empty() else String(paths[on]) + "/" + names[i],
			"place": _three(to_godot(ItemPoints.place_of(it.outlets[i]))),
			"way": _three(to_godot(ItemPoints.outlet_way(it, i)) / FigureAxes.UNIT)})
	return out


## What the .json says of each mount for an engine (EngineMount): its name, the biggest size it takes, what it moves with, its
## node's path, where the end of an engine's shaft comes and which way it points (Godot's axes, meters, from the object's
## origin, at rest), how high that is over what the engine stands on, the clip the engine drives ("": none) how many turns
## of the shaft one round of it takes, how fast the shaft goes when that clip goes at its own speed ("rpm"; 0: no clip), the
## power it needs, and the engine it comes with: its file in the same folder, without its ending ("": none),
## and which of its palettes it is in ("": its first).
static func mounts_of(it: GarmentItem) -> Array:
	var out: Array = []
	var paths := piece_paths(it)
	var names := EngineShape.place_names(it)
	for i in it.engines.size():
		var mount: Dictionary = it.engines[i]
		var on := String(mount["on"])
		var clip := ObjectClips.clip_index(it, String(mount["clip"]))
		out.append({"name": names[i], "size": String(mount["size"]), "on": on,
			"path": names[i] if on.is_empty() else String(paths[on]) + "/" + names[i],
			"place": _three(to_godot(ObjectShape.place_of(mount))),
			"way": _three(Basis(Vector3.UP, deg_to_rad(float(mount["facing"]))) * Vector3(0, 0, 1)),
			"up": EngineShape.ROOMS[mount["size"]]["up"], "clip": String(mount["clip"]), "turns": _r(float(mount["turns"])),
			"rpm": 0.0 if clip < 0 else _r(60.0 * float(mount["turns"]) / float(it.clips[clip]["length"])), "needs_kw": float(mount["needs_kw"]),
			"comes_with": base_name(String(mount["engine"])), "palette": String(mount["palette"])})
	return out


static func _three(v: Vector3) -> Array:
	return [_r(v.x), _r(v.y), _r(v.z)]


## A number kept to six places (no float dust, such as -0.0 or 0.30000000000000004, in the file).
static func _r(v: float) -> float:
	var out := snappedf(v, 0.000001)
	return 0.0 if out == 0.0 else out


## What the .json beside the .glb says.
static func facts_of(it: GarmentItem) -> Dictionary:
	var size := ObjectShape.blocks_of(it)
	var out := {"generator": GENERATOR, "id": it.id, "name": it.name,
		"size": {"across": size[0], "deep": size[1], "tall": size[2]},
		"roles": Array(it.roles), "first_palette": it.first_palette(), "palettes": palettes_of(it), "pieces": pieces_of(it),
		"spots": spots_of(it), "clips": ObjectClips.facts_of(it)}
	if it.needs_kw > 0.0:
		out["needs_kw"] = it.needs_kw
	if not it.outlets.is_empty():
		out["outlets"] = outlets_of(it)
		out["meets"] = _r(it.meets)
		out["turns_at"] = _r(it.turns_at)
	if not it.engines.is_empty():
		out["engine_mounts"] = mounts_of(it)
	if it.is_engine():
		out["engine"] = {"size": EngineShape.size_of(it), "cylinders": int(it.engine["cylinders"]),
			"power_kw": EngineShape.power_of(it.engine), "rpm": EngineShape.rpm_of(it.engine), "idle_rpm": EngineShape.idle_of(it.engine),
			"shaft_up": _r((EngineShape.shaft_of(it).z - (EngineShape.bounds(it)[0] as Vector3).z) * FigureAxes.UNIT)}
		out["clips"][0]["turns"] = EngineShape.TURNS[EngineShape.CRANK]
	if it.is_vehicle():
		out["vehicle"] = VehicleShape.facts_of(it)
		if not it.bolted.is_empty():
			out["bolted"] = BoltedThings.facts_of(it)
	if not it.finishes.is_empty():
		out["finishes"] = it.finishes.duplicate()
	if not it.light.is_empty():
		out["light"] = LightSettings.facts_of(it.light)
	return out


## Every palette, each role's color by name and by value.
static func palettes_of(it: GarmentItem) -> Dictionary:
	var palettes := {}
	for palette in it.palettes.keys():
		var set_for: Dictionary = it.palettes[palette]
		var out := {}
		for role in it.roles:
			var name := String(set_for.get(role, ""))
			out[role] = {"color": name, "value": "#" + GameColors.color(name).to_html(false) if GameColors.has(name)
				else ""}
		palettes[String(palette)] = out
	return palettes


## Write an object's two files into a folder. Returns "" or what went wrong. `game` has the things bolted on a vehicle.
static func export(it: GarmentItem, folder: String, game: GameFile = null) -> String:
	if it.parts.is_empty():
		return "%s has no parts" % it.name
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK and not DirAccess.dir_exists_absolute(folder):
		return "could not make %s" % folder
	var wrong := ""
	if it.is_vehicle():
		for which: String in [VehicleShape.OF_FRAME, VehicleShape.OF_BODY]:
			if wrong.is_empty():
				wrong = write_scene(half_scene_of(it, which, game), folder.path_join("%s-%s.glb" % [base_name(it.id), which]))
	else:
		wrong = write_scene(scene_of(it), folder.path_join(base_name(it.id) + ".glb"))
	if wrong.is_empty():
		wrong = write_facts(facts_of(it), folder.path_join(base_name(it.id) + ".json"))
	return "" if wrong.is_empty() else "%s: %s" % [it.name, wrong]


## A vehicle's frame, or its body, as a scene of its own: a frame has an empty node "Body" where a body goes on it, and a body's own
## place is that point, so that any body made for a frame's size goes on it (VehicleShape; RoadVehicle). A frame with a hitch has a node "Hitch" in the middle of its
## ball; a body has an empty node for each thing bolted on it (BoltedOn).
static func half_scene_of(it: GarmentItem, which: String, game: GameFile = null) -> Node3D:
	var root := scene_of(VehicleShape.half_of(it, which))
	if which == VehicleShape.OF_FRAME:
		var at := Node3D.new()
		at.name = "Body"
		at.position = Vector3(0, VehicleShape.rail_of(it.vehicle), 0)
		root.add_child(at)
		at.owner = root
		if it.vehicle["hitch"] == "ball":
			var ball := Node3D.new()
			ball.name = "Hitch"
			ball.position = VehicleShape.hitch_of(it.vehicle)
			root.add_child(ball)
			ball.owner = root
	else:
		for node in BoltedThings.nodes(it, game):
			root.add_child(node)
			node.owner = root
	return root


## An object ready for the game with no files: [its scene, as loading its .glb gives one, and its facts, as its .json has them]. For
## engines built from their codes (EngineShape.make_coded). It may be called on another thread, but the main thread must never stand still
## for it (WorkerThreadPool.wait_for_task_completion): making a mesh there needs the main thread, and both would wait for good. Look each
## frame whether it is done; if one is needed at once, build it on the main thread.
static func packed_of(it: GarmentItem) -> Array:
	var root := scene_of(it)
	var scene := PackedScene.new()
	var err := scene.pack(root)
	root.free()
	return [scene, JSON.parse_string(JSON.stringify(facts_of(it)))] if err == OK else []


## The names of an object's files.
static func files_of(it: GarmentItem) -> Array[String]:
	var name := base_name(it.id)
	if it.is_vehicle():
		return [name + "-frame.glb", name + "-body.glb", name + ".json"]
	return [name + ".glb", name + ".json"]


## Write a scene as a .glb, with Godot's own writer, and free it. Returns "" or what went wrong.
static func write_scene(root: Node3D, path: String) -> String:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	root.free()
	return "" if err == OK else "the .glb was not written (%s)" % error_string(err)


static func write_facts(facts: Dictionary, path: String) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return "the .json was not written"
	f.store_string(JSON.stringify(facts, "\t", false) + "\n")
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
	for id in game.item_ids_made_on(GarmentItem.OBJECT) + game.item_ids_made_on(GarmentItem.ENGINE) + game.item_ids_made_on(GarmentItem.VEHICLE):
		var it := game.item(id)
		keep.append_array(files_of(it))
		var why := export(it, folder, game)
		if why.is_empty():
			written.append(base_name(id))
			files.append_array(files_of(it))
		else:
			refused.append(why)
	return {"written": written, "refused": refused, "removed": ExportLedger.prune(folder, keep, files)}
