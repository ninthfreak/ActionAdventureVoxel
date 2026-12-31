class_name ObjectRegistry
## The objects: things that stand in the world and are not blocks. Whatever .glb files are in
## objects/, exported by VoxelCharacterMaker's editor with a .json each (its SPEC.md 7.10), by
## name. An object takes up whole cells; its front is -z, and its origin the middle of its floor.
##
## And the held items that can be placed (placed/, its SPEC.md 7.15: a torch, a lamp), one cell
## each. Such a one is chosen by its name ("torch"), but there is a .glb for each way it can be
## there, and that is what stands in the world: "torch-wall" (placed_as).

const FOLDER := "res://objects"
const PLACED := "res://placed"
const WAYS := {PlacedItem.WAYS[0]: "floor", PlacedItem.WAYS[1]: "wall", PlacedItem.WAYS[2]: "ceiling"}
## The turns, 0 to 3, by the way the front faces.
const FACES: Array[String] = ["north", "west", "south", "east"]

static var _scenes := {}                             ## name -> PackedScene
static var _facts := {}                              ## name -> what its .json says
static var _names: Array[String] = []
static var _placed := {}                             ## "torch-wall" -> ["torch", "wall"]
static var _icons := {}                              ## name -> Texture2D

static func names() -> Array[String]:
	if _names.is_empty():
		for file in ShapeRegistry._files(FOLDER, ".glb"):
			var scene := load("%s/%s.glb" % [FOLDER, file]) as PackedScene
			var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/%s.json" % [FOLDER, file]))
			if not scene or not (facts is Dictionary and facts.get("size") is Dictionary):
				push_error("object %s: its .glb or its .json cannot be read, left out" % file)
				continue
			_scenes[file] = scene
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
		_names.sort()
	return _names

## What stands in the world for one that is chosen, on the "floor", the "wall" or the "ceiling":
## "" if it cannot be there. An object is the same everywhere.
static func placed_as(object: String, on: String) -> String:
	if not has(object) or _scenes.has(object):
		return object
	var id: String = "%s-%s" % [object, WAYS.find_key(on)]
	return id if _placed.has(id) else ""

## Where one that is chosen can be: among "floor", "wall" and "ceiling". [] for an object: anywhere.
static func places_of(object: String) -> Array:
	return [] if not has(object) or _scenes.has(object) else WAYS.values().filter(
		func(on: String) -> bool: return placed_as(object, on) != "")

## What was chosen for one that stands in the world, and what it is on ("" for an object).
static func chosen_as(id: String) -> String:
	return _placed[id][0] if has(id) and _placed.has(id) else id

static func is_on(id: String) -> String:
	return WAYS[_placed[id][1]] if has(id) and _placed.has(id) else ""

static func has(object: String) -> bool:
	return object in names() or _placed.has(object)

## What its .json says, {} for one there is no more: for Running and ObjectPalette.
static func facts(object: String) -> Dictionary:
	return _facts[object] if has(object) else {}

## The palettes (skins) to choose from. Owner, 2026-12-31: there is no oak or walnut in this world.
const NOT_HERE: Array[String] = ["oak", "walnut"]

static func palettes_of(object: String) -> Array[String]:
	return ObjectPalette.names(facts(object)).filter(func(palette: String) -> bool: return not palette in NOT_HERE)

## The one it is in when none is named: its first, unless that is one this world has not.
static func usual_palette(object: String) -> String:
	var first := str(facts(object).get("first_palette", ""))
	if not first in NOT_HERE:
		return first
	var here := palettes_of(object)
	return "steel" if "steel" in here else here[0] if here else first

## For people: "Telephone".
static func label(object: String) -> String:
	return str(_facts[object].get("name", object.capitalize())) if has(object) else object.capitalize()

## How many cells it takes up, x, y and z, turned so. One, if there is no such object any more.
static func size_of(object: String, turn: int = 0) -> Vector3i:
	if not has(object) or not _facts[object].has("size"):
		return Vector3i.ONE
	var size: Dictionary = _facts[object]["size"]
	var out := Vector3i(int(size["across"]), int(size["tall"]), int(size["deep"]))
	return out if turn % 2 == 0 else Vector3i(out.z, out.y, out.x)

## The places on it to be at, as its .json has them: where to stand and climb it, or to sit.
static func spots_of(object: String) -> Array:
	return _facts[object].get("spots", []) if has(object) else []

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
	if has(object):
		var one: Node3D = _scenes[object if _scenes.has(object) else placed_as(object, places_of(object)[0])].instantiate()
		var light: Variant = _facts[object].get("light")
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
		_icons[key] = picture_of(make(object, palette))
	return _icons[key]

## The color to show a palette by: its first role's, which is most of the thing.
static func color_of(object: String, palette: String) -> Color:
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
