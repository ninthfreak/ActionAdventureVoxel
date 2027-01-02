class_name ObjectRegistry
## The objects: things that stand in the world and are not blocks. Whatever .glb files are in
## objects/, exported by VoxelCharacterMaker's editor with a .json each (its SPEC.md 7.10), by
## name. An object takes up whole cells; its front is -z, and its origin the middle of its floor.
##
## And the held items that can be placed (placed/, its SPEC.md 7.15: a torch, a lamp), one cell
## each. Such a one is chosen by its name ("torch"), but there is a .glb for each way it can be
## there, and that is what stands in the world: "torch-wall" (placed_as).
##
## And the editor's sweep board (SweepBoards), which has no .glb either: one cell each, and those side by side
## are one sign.
##
## And the editor's table (BlockTable, its SPEC.md 7.14), which has no .glb: one cell each, and those
## side by side are drawn as one (PlacedObjects). Its palette is the materials of its top, its frame and
## its legs: "fiberglass/steel/steel", or one for all three: "steel".

const FOLDER := "res://objects"
const PLACED := "res://placed"
const TABLE := "table"
const TABLE_FILE := "res://table.json"               ## the editor's: what its usual table is made of
## The tables to choose from in Build mode. Claude can name any materials.
const TABLES: Array[String] = ["steel", "fiberglass/steel/steel", "black-plastic-panel/steel/steel",
	"plastic-orange/steel/steel", "plastic-violet/steel/steel", "plastic-green/steel/steel",
	"steel-rusted", "steel-corrugated/steel/steel", "concrete/steel/steel", "wood"]
const WAYS := {PlacedItem.WAYS[0]: "floor", PlacedItem.WAYS[1]: "wall", PlacedItem.WAYS[2]: "ceiling"}
## The turns, 0 to 3, by the way the front faces.
const FACES: Array[String] = ["north", "west", "south", "east"]

static var _bodies := {}                             ## a vehicle's name -> its body's PackedScene; its frame is in _scenes
static var _scenes := {}                             ## name -> PackedScene
static var _facts := {}                              ## name -> what its .json says
static var _names: Array[String] = []
static var _placed := {}                             ## "torch-wall" -> ["torch", "wall"]
static var _icons := {}                              ## name -> Texture2D

static func names() -> Array[String]:
	if _names.is_empty():
		for file in ShapeRegistry._files(FOLDER, ".json"):
			var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [FOLDER, file]))
			var vehicle: bool = facts is Dictionary and facts.has("vehicle")
			var scene := load("%s/%s%s.glb" % [FOLDER, file, "-frame" if vehicle else ""]) as PackedScene
			var body := load("%s/%s-body.glb" % [FOLDER, file]) as PackedScene if vehicle else null
			if not scene or vehicle and not body or not (facts is Dictionary and facts.get("size") is Dictionary):
				push_error("object %s: its .glb or its .json cannot be read, left out" % file)
				continue
			_scenes[file] = scene
			if vehicle:
				_bodies[file] = body
			_facts[file] = facts
			_names.append(file)
		for file in ShapeRegistry._files(PLACED, ".json"):
			var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [PLACED, file]))
			var ways: Variant = facts.get("placed") if facts is Dictionary else null
			if not ways is Dictionary or file in _names:
				push_error("placed item %s: its .json cannot be read, or an object has its name; left out" % file)
				continue
			for way: String in WAYS:
				var scene := load("%s/%s" % [PLACED, ways[way]]) as PackedScene if ways.has(way) else null
				if scene:
					var id: String = "%s-%s" % [file, way]
					_scenes[id] = scene
					_facts[id] = facts
					_placed[id] = [file, way]
					_facts[file] = facts
			if _facts.has(file):
				_names.append(file)
		if not TABLE in _names:
			BlockTable.load_materials("res://materials/materials.json")
			_facts[TABLE] = {"name": "Table", "size": {"across": 1, "deep": 1, "tall": 1}}
			_names.append(TABLE)
		if not SweepBoards.ID in _names:
			SweepBoards.load_up()
			_facts[SweepBoards.ID] = {"name": "Sweep board", "size": {"across": 1, "deep": 1, "tall": 1}}
			_names.append(SweepBoards.ID)
		_names.sort()
	return _names

## What stands in the world for one that is chosen, on the "floor", the "wall" or the "ceiling":
## "" if it cannot be there. An object is the same everywhere.
static func placed_as(object: String, on: String) -> String:
	if not has(object) or _scenes.has(object) or is_table(object) or is_board(object) or is_coded(object):
		return object
	var id: String = "%s-%s" % [object, WAYS.find_key(on)]
	return id if _placed.has(id) else ""

## Where one that is chosen can be: among "floor", "wall" and "ceiling". [] for an object: anywhere.
static func places_of(object: String) -> Array:
	return [] if not has(object) or _scenes.has(object) or is_table(object) or is_board(object) or is_coded(object) else WAYS.values().filter(
		func(on: String) -> bool: return placed_as(object, on) != "")

## What was chosen for one that stands in the world, and what it is on ("" for an object).
static func chosen_as(id: String) -> String:
	return _placed[id][0] if has(id) and _placed.has(id) else id

static func is_on(id: String) -> String:
	return WAYS[_placed[id][1]] if has(id) and _placed.has(id) else ""

## The editor's table, unless there is an object of that name.
static func is_table(object: String) -> bool:
	return object == TABLE and has(TABLE) and not _scenes.has(TABLE)

## The editor's sweep board, unless there is an object of that name.
static func is_board(object: String) -> bool:
	return object == SweepBoards.ID and has(object) and not _scenes.has(object)

static func has(object: String) -> bool:
	return object in names() or _placed.has(object) or is_coded(object)

# An engine's code is an object too (VoxelCharacterMaker's docs/ENGINE_CODES.md), built the first time it is needed
# and in no list: there are 11,880.

## How many cells the largest there can be takes up at most, whichever way it is turned (tools/coded_engine_test.gd).
const CODED_MOST := Vector3i(11, 7, 11)
static var _coded := {}                              ## what begins as a code does -> whether it is one
static var _ahead: Array[String] = []                ## codes to be built on another thread, the first of them now
static var _task := -1
static var _built := []                              ## what that thread made

static func is_coded(object: String) -> bool:
	if not object.begins_with(EngineShape.CODE):
		return false
	if not _coded.has(object):
		_coded[object] = not EngineShape.from_code(object).is_empty() and not object in names()
	return _coded[object]

## Whether all it takes to draw an object of the world ({id, engines}) is there. If not, it is being built, on
## another thread: ask again each frame.
static func is_ready(object: Dictionary) -> bool:
	_take_built()
	var ready := true
	for id: String in [object["id"]] + object.get("engines", {}).values():
		if is_coded(id) and not _scenes.has(id):
			ready = false
			if not id in _ahead:
				_ahead.append(id)
	_build_ahead()
	return ready

## One at a time. Nobody may wait for the task before it is done: it needs the main thread to make a mesh.
static func _build_ahead() -> void:
	if _task == -1 and _ahead:
		GameColors.color(GameColors.names()[0])       # its table is made here, not on two threads at once
		var code := _ahead[0]
		_task = WorkerThreadPool.add_task(func() -> void: _built = ObjectGlb.packed_of(EngineShape.make_coded(code)))

static func _take_built() -> void:
	if _task == -1 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_keep(_ahead.pop_front(), _built)
	_built = []
	_build_ahead()

## As the game is quit: Godot would wait for the thread, and the thread for a mesh of the main thread, for good.
## So what it asks for is seen to here until it is done.
static func stop_building() -> void:
	_ahead = _ahead.slice(0, 1)
	while _task != -1:
		RenderingServer.force_sync()
		OS.delay_msec(1)
		_take_built()

## Needed at once: here, now.
static func _build(code: String) -> void:
	if not _scenes.has(code):
		_keep(code, ObjectGlb.packed_of(EngineShape.make_coded(code)))

static func _keep(code: String, packed: Array) -> void:
	if packed.is_empty():
		push_error("the engine %s cannot be built" % code)
		_coded[code] = false
	elif not _scenes.has(code):
		_scenes[code] = packed[0]
		_facts[code] = packed[1]

## What its .json says, {} for one there is no more: for Running and ObjectPalette.
static func facts(object: String) -> Dictionary:
	if is_coded(object):
		_build(object)
	return _facts[object] if has(object) else {}

## The vehicles there are, light to heavy: each a frame with a body on it (VoxelCharacterMaker's SPEC.md 7.17).
static func vehicles() -> Array[String]:
	var out := names().filter(is_vehicle)
	out.sort_custom(func(a: String, b: String) -> bool: return facts(a)["vehicle"]["kg"] < facts(b)["vehicle"]["kg"])
	return out

static func is_vehicle(object: String) -> bool:
	return facts(object).has("vehicle")

## A vehicle's two halves, for RoadVehicle: [its frame, its body].
static func halves_of(object: String) -> Array[Node3D]:
	names()
	return [_scenes[object].instantiate(), _bodies[object].instantiate()]

## What is bolted on a vehicle, or its body: each its own object.
static func bolt_on(one: Node3D, object: String) -> void:
	BoltedOn.put_on(one, facts(object), func(thing: String) -> Variant:
		return [make(thing), facts(thing)] if has(thing) else null)

## The engines there are, small to huge and weak to strong.
static func engines() -> Array[String]:
	var out: Array[String] = []
	for object in names():
		if facts(object).has("engine"):
			out.append(object)
	var rank := func(object: String) -> float:
		var its: Dictionary = facts(object)["engine"]
		return EngineMount.SIZES.find(its["size"]) * 1e6 + float(its["power_kw"])
	out.sort_custom(func(a: String, b: String) -> bool: return rank.call(a) < rank.call(b))
	return out

## Where engines go in an object, as its .json has them.
static func mounts_of(object: String) -> Array:
	return facts(object).get("engine_mounts", [])

## The engine at a mount of an object that stands in the world ({id, turn, engines}): the one it comes
## with, unless it was changed. "" for none, or one there is no more.
static func engine_at(object: Dictionary, mount: Dictionary) -> String:
	var id: String = object.get("engines", {}).get(mount["name"], mount["comes_with"])
	return id if facts(id).has("engine") else ""

## Put its engines in, and under one with its feet in the air a stand.
static func fit_engines(one: Node3D, object: Dictionary) -> void:
	for mount: Dictionary in mounts_of(object["id"]):
		var id := engine_at(object, mount)
		if id and EngineMount.fits(mount, facts(id)):
			var engine := make(id)
			EngineMount.put(one, mount["name"], engine, facts(id), mount["palette"])
			_put_stand(engine, EngineMount.gap_under(mount, facts(id)))

## Two steel rails on four legs, as high as the gap.
static func _put_stand(engine: Node3D, gap: float) -> void:
	const RAIL := 0.06
	if gap < 0.01:
		return
	var box := AABB()
	for found: Array in meshes(engine):
		var its: AABB = found[1] * found[0].get_aabb()
		box = its if box.size == Vector3.ZERO else box.merge(its)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.3, 0.32, 0.36)
	var stand := Node3D.new()
	stand.name = "Stand"
	var middle := box.get_center()
	var put := func(size: Vector3, at: Vector3) -> void:
		var bar := MeshInstance3D.new()
		bar.mesh = BoxMesh.new()
		bar.mesh.size = size
		bar.mesh.material = steel
		bar.position = at
		stand.add_child(bar)
	var rail := minf(RAIL, gap)
	for x: float in [-0.3, 0.3]:
		put.call(Vector3(RAIL, rail, box.size.z * 0.8), Vector3(middle.x + x * box.size.x, -rail / 2.0, middle.z))
		if gap > rail:
			for z: float in [-0.35, 0.35]:
				put.call(Vector3(RAIL, gap - rail, RAIL), Vector3(middle.x + x * box.size.x, -(gap + rail) / 2.0, middle.z + z * box.size.z))
	engine.add_child(stand)

## The palettes (skins) to choose from. Owner, 2026-12-31: there is no oak or walnut in this world.
const NOT_HERE: Array[String] = ["oak", "walnut"]

static func palettes_of(object: String) -> Array[String]:
	if is_table(object):
		return TABLES.filter(func(one: String) -> bool: return is_palette(object, one))
	return ObjectPalette.names(facts(object)).filter(func(palette: String) -> bool: return not palette in NOT_HERE)

## The one it is in when none is named: its first, unless that is one this world has not.
static func usual_palette(object: String) -> String:
	if is_table(object):
		var made: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE_FILE)) if FileAccess.file_exists(TABLE_FILE) else null
		var its: String = "/".join(BlockTable.PIECES.map(func(piece: String) -> String: return str(made.get(piece, "")))) if made is Dictionary else ""
		return its if is_palette(object, its) and not NOT_HERE.any(func(one: String) -> bool: return one in its) else TABLES[0]
	var first := str(facts(object).get("first_palette", ""))
	if not first in NOT_HERE:
		return first
	var here := palettes_of(object)
	return "steel" if "steel" in here else here[0] if here else first

## Whether an object can be in it: for a table, one material there is, or three.
static func is_palette(object: String, palette: String) -> bool:
	if not is_table(object):
		return palette in palettes_of(object)
	var its := palette.split("/")
	return its.size() in [1, 3] and Array(its).all(func(one: String) -> bool:
		var id := MaterialRegistry.get_id(one)
		return id >= 0 and not MaterialRegistry.is_missing(id))

## What a table of this palette ("": the usual one) is made of, as BlockTable has it.
static func table_materials(palette: String) -> Dictionary:
	var its := (palette if palette else usual_palette(TABLE)).split("/")
	return {"top": its[0], "frame": its[mini(1, its.size() - 1)], "legs": its[its.size() - 1]}

## For people: "White", and of a table what its top is of.
static func palette_label(object: String, palette: String) -> String:
	return MaterialRegistry.label(MaterialRegistry.get_id(table_materials(palette)["top"])) if is_table(object) and is_palette(object, palette) \
		else palette.capitalize()

## For people: "Telephone".
static func label(object: String) -> String:
	return str(facts(object).get("name", object.capitalize()))

## How many cells it takes up, x, y and z, turned so. One, if there is no such object any more.
static func size_of(object: String, turn: int = 0) -> Vector3i:
	var size: Dictionary = facts(object).get("size", {})
	if size.is_empty():
		return Vector3i.ONE
	var out := Vector3i(int(size["across"]), int(size["tall"]), int(size["deep"]))
	return out if turn % 2 == 0 else Vector3i(out.z, out.y, out.x)

## The places on it to be at, as its .json has them: where to stand and climb it, or to sit.
static func spots_of(object: String) -> Array:
	return facts(object).get("spots", [])

## Where its origin is and how it is turned, for its lowest corner's cell.
static func transform_of(object: String, at: Vector3i, turn: int) -> Transform3D:
	var size := size_of(object, turn)
	var out := Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Vector3(at) + Vector3(size.x - 1, 0, size.z - 1) * 0.5)
	match is_on(object):
		"wall": return out.translated_local(Vector3(0.0, 0.5, 0.5))      # in the middle of the face behind it
		"ceiling": return out.translated_local(Vector3.UP)
	return out

## The cells an object ({id, turn}) is in, if its lowest corner is here.
static func cells_of(at: Vector3i, object: Dictionary) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var size := size_of(object["id"], object["turn"])
	for x in size.x:
		for y in size.y:
			for z in size.z:
				out.append(at + Vector3i(x, y, z))
	return out

## A new one, to put in the scene, in this palette (or its usual one), giving light if it does. A
## magenta box, if there is no such object any more.
static func make(object: String, palette := "") -> Node3D:
	if is_table(object):
		return BlockTable.make([Vector2i.ZERO], table_materials(palette))
	if is_board(object):
		return SweepBoards.make(1, PackedByteArray(), false)
	if has(object):
		var its := facts(object)
		var one: Node3D = _scenes[object if _scenes.has(object) else placed_as(object, places_of(object)[0])].instantiate()
		if _bodies.has(object):
			one.find_child("Body").add_child(_bodies[object].instantiate())
			bolt_on(one, object)
		var light: Variant = its.get("light")
		if light is Dictionary and not light.is_empty():
			ItemLight.light_up(one, light)
		var wears := palette if palette in ObjectPalette.names(facts(object)) else usual_palette(object)
		if wears != str(facts(object).get("first_palette", "")):      # the .glb is in that one
			ObjectPalette.wear(one, facts(object), wears)
		return one
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	var magenta := StandardMaterial3D.new()
	magenta.albedo_color = Color.MAGENTA
	box.material_override = magenta
	box.position.y = 0.5
	var out := Node3D.new()
	out.add_child(box)
	return out

## Every mesh in it, with where that is from the object's own node.
static func meshes(of: Node3D) -> Array:
	var out := []
	for mesh: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		var t := mesh.transform
		var over := mesh.get_parent()
		while over != of:
			t = (over as Node3D).transform * t
			over = over.get_parent()
		out.append([mesh, t])
	return out

const ICON := 128

## Its picture, for a button, in a palette ("": its usual one).
static func get_icon(object: String, palette := "") -> Texture2D:
	var key := [object, palette if palette else usual_palette(object)]
	if not _icons.has(key):
		var one := make(object, palette) if not is_board(object) else \
			SweepBoards.make(1, SweepIcons.bitmap("arrow", SweepBoards.pixels()), false)
		fit_engines(one, {"id": object})
		_icons[key] = picture_of(one)
	return _icons[key]

## The color to show a palette by: its first role's, which is most of the thing.
static func color_of(object: String, palette: String) -> Color:
	if is_table(object):
		var picture := MaterialRegistry.get_icon(MaterialRegistry.get_id(table_materials(palette)["top"])).get_image()
		picture.resize(1, 1, Image.INTERPOLATE_LANCZOS)
		return Color(picture.get_pixel(0, 0), 1.0)
	var its := facts(object)
	return Color(str(its["palettes"][palette][its["roles"][0]]["value"]))

## A picture of a thing, drawn once: from its front, or as the camera is told to look and with which way up. It takes the thing.
static func picture_of(one: Node3D, looking := Vector3(1.0, -0.8, 1.6), up := Vector3.UP) -> Texture2D:
	var view := SubViewport.new()
	view.size = Vector2i(ICON, ICON)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.basis = Basis.looking_at(looking, up)
	camera.position = camera.basis.z * 20.0
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color(0.56, 0.6, 0.66)   # a black one shows too
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.5
	camera.far = 40.0
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(Vector3(0.6, -1.0, 0.8))
	view.add_child(sun)
	for light in one.find_children("*", "Light3D", true, false):
		light.visible = false
	var seen := AABB()                                # as the camera sees it: x across, y up
	var first := true
	for found: Array in meshes(one):
		for corner: Vector3 in found[0].mesh.get_faces():
			var at: Vector3 = camera.basis.inverse() * (found[1] * corner)
			seen = AABB(at, Vector3.ZERO) if first else seen.expand(at)
			first = false
	var fit := 0.9 / maxf(maxf(seen.size.x, seen.size.y), 0.01)
	one.scale = Vector3.ONE * fit
	one.position = -(camera.basis * seen.get_center()) * fit
	view.add_child(one)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(view)
	return view.get_texture()
