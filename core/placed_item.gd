@tool
class_name PlacedItem
extends RefCounted

## A held item placed in the world (owner, 2026-12, of a torch: "Able to be held or placed on a wall or on top of a flat
## surface"; SPEC.md section 7.15). It is the same item, held or placed: GarmentItem.placed says in which of the three ways
## it can be, and a part's "when" that it is there only in some of them (a torch's foot, its bracket, a lamp's hook:
## HeldItemShape.shows). How each stands is one rule for every item, with nothing to set by hand:
##
##   STAND   on something flat: upright as made, its lowest point on it. Its origin: there, under the item's middle.
##   WALL    leaned WALL_LEAN forward about its grip, all but the parts that are there only on a wall (the bracket), which
##           stay as made; its rearmost point on the wall. Its origin: on the wall, at half its height, so that in the
##           middle of a block's face it is centered there; the wall is behind it, its front (-z in Godot) away from it.
##   HANG    from something above: upright as made, its highest point there. Its origin: there, over the item's middle.
##
## The game gets, in its `placed/` folder, named as an object's files are (ObjectGlb.base_name):
##   - `<name>-stand.glb`, `<name>-wall.glb`, `<name>-hang.glb`: one for each way it can be placed: "shape" (what is plain
##     or see-through), "glow" (what glows; its own node, to put out), and "light", Godot's own light, at its place.
##   - `<name>.json`: its name, the ways, its roles and palettes, how each role is finished, and its light with its flicker
##     (ItemLight.light_up).

const FOLDER := "placed"
const GENERATOR := "VoxelCharacterMaker placed items"
const WAYS: Array[String] = [HeldItemShape.STAND, HeldItemShape.WALL, HeldItemShape.HANG]
const WAY_LABELS: Array[String] = ["Standing on something flat", "On a wall", "Hanging from above"]
const WALL_LEAN := 22.0                  ## degrees


static func clean_ways(raw: Variant) -> Array[String]:
	var out: Array[String] = []
	if raw is Array:
		for way in WAYS:
			if (raw as Array).has(way):
				out.append(way)
	return out


## Whether a part is one of a wall's fittings: there on a wall and nowhere else.
static func is_fitting(part: Dictionary) -> bool:
	return part.get("when", []) == [HeldItemShape.WALL]


## Where the item goes when it is placed so, in its own axes and units: [the move of the item, the move of a wall's
## fittings]. The placed origin is 0.
static func moves(it: GarmentItem, way: String) -> Array:
	var lean := Transform3D.IDENTITY
	if way == HeldItemShape.WALL:
		var g: Array = it.grip["position"]
		var grip := Vector3(float(g[0]), float(g[1]), float(g[2]))
		var turn := Basis(Vector3.RIGHT, deg_to_rad(WALL_LEAN))        # its top toward the front, -y
		lean = Transform3D(turn, grip - turn * grip)
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for q in HeldItemShape.polygons(it, {}, 1.0, way):
		var fitting := is_fitting(it.parts[int(q["part"])])
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
			if not fitting:
				p = lean * p
			lo = lo.min(p)
			hi = hi.max(p)
	if lo.x > hi.x:
		return [lean, Transform3D.IDENTITY]
	var by := Vector3.ZERO
	match way:
		HeldItemShape.STAND: by.z = -lo.z
		HeldItemShape.HANG: by.z = -hi.z
		HeldItemShape.WALL: by = Vector3(0.0, -hi.y, -0.5 * (lo.z + hi.z))
	var shift := Transform3D(Basis.IDENTITY, by)
	return [shift * lean, shift]


## Its polygons placed so (HeldItemShape.polygons, moved).
static func polygons(it: GarmentItem, colors: Dictionary, way: String) -> Array:
	var move := moves(it, way)
	var out := HeldItemShape.polygons(it, colors, 1.0, way)
	for q in out:
		var by: Transform3D = move[1 if is_fitting(it.parts[int(q["part"])]) else 0]
		var flat: PackedFloat64Array = q["pts"]
		for k in range(0, flat.size(), 3):
			var p := by * Vector3(flat[k], flat[k + 1], flat[k + 2])
			flat[k] = p.x
			flat[k + 1] = p.y
			flat[k + 2] = p.z
		q["pts"] = flat
	return out


## It placed so, as a scene.
static func scene_of(it: GarmentItem, way: String) -> Node3D:
	var colors := ObjectGlb.colors_of(it)
	var root := Node3D.new()
	root.name = "%s-%s" % [ObjectGlb.base_name(it.id), way]
	for node in ObjectGlb.shapes_of(it, polygons(it, colors, way), ObjectGlb.materials_of(it), "", Vector3.ZERO):
		root.add_child(node)
	if not it.light.is_empty():
		var light := ItemLight.make(it.light)
		var move: Transform3D = moves(it, way)[0]
		light.transform = ObjectGlb.to_godot_move(move * Transform3D(Basis.IDENTITY, LightSettings.place_of(it.light)))
		root.add_child(light, true)
	ObjectGlb.own(root, root)
	return root


static func facts_of(it: GarmentItem) -> Dictionary:
	var files := {}
	for way in it.placed:
		files[way] = "%s-%s.glb" % [ObjectGlb.base_name(it.id), way]
	return {"generator": GENERATOR, "id": it.id, "name": it.name, "placed": files, "roles": Array(it.roles),
		"first_palette": it.first_palette(), "palettes": ObjectGlb.palettes_of(it), "finishes": it.finishes.duplicate(),
		"light": LightSettings.facts_of(it.light) if not it.light.is_empty() else {}}


## The files of one item, into a folder: {"files": [names], "wrong": "" or what went wrong}.
static func export(it: GarmentItem, folder: String) -> Dictionary:
	var files: Array[String] = []
	if HeldItemShape.polygons(it, {}, 1.0, HeldItemShape.EVERY).is_empty():
		return {"files": files, "wrong": "%s has no parts" % it.name}
	for way in it.placed:
		var name := "%s-%s.glb" % [ObjectGlb.base_name(it.id), way]
		var wrong := ObjectGlb.write_scene(scene_of(it, way), folder.path_join(name))
		if not wrong.is_empty():
			return {"files": files, "wrong": "%s: %s" % [it.name, wrong]}
		files.append(name)
	var wrote := ObjectGlb.write_facts(facts_of(it), folder.path_join(ObjectGlb.base_name(it.id) + ".json"))
	if wrote.is_empty():
		files.append(ObjectGlb.base_name(it.id) + ".json")
	return {"files": files, "wrong": wrote if wrote.is_empty() else "%s: %s" % [it.name, wrote]}


## Every held item that can be placed, into the game's `placed/` folder; what an export wrote and is no longer in the
## game file is taken away (ExportLedger). As ObjectGlb.export_all.
static func export_all(game: GameFile, folder: String) -> Dictionary:
	var written: Array = []
	var refused: Array = []
	var keep: Array[String] = []
	var files: Array[String] = []
	var all: Array[GarmentItem] = []
	for id in game.held_ids():
		if not game.item(id).placed.is_empty():
			all.append(game.item(id))
	if all.is_empty() and not DirAccess.dir_exists_absolute(folder):
		return {"written": written, "refused": refused, "removed": []}
	DirAccess.make_dir_recursive_absolute(folder)
	for it in all:
		keep.append(ObjectGlb.base_name(it.id) + ".json")
		for way in it.placed:
			keep.append("%s-%s.glb" % [ObjectGlb.base_name(it.id), way])
		var done := export(it, folder)
		files.append_array(done["files"])
		if String(done["wrong"]).is_empty():
			written.append(ObjectGlb.base_name(it.id))
		else:
			refused.append(done["wrong"])
	return {"written": written, "refused": refused, "removed": ExportLedger.prune(folder, keep, files)}
