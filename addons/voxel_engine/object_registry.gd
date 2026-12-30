class_name ObjectRegistry
## The objects: things that stand in the world and are not blocks. Whatever .glb files are in
## objects/, exported by VoxelCharacterMaker's editor with a .json each (its SPEC.md 7.10), by
## name. An object takes up whole cells; its front is -z, and its origin the middle of its floor.

const FOLDER := "res://objects"
## The turns, 0 to 3, by the way the front faces.
const FACES: Array[String] = ["north", "west", "south", "east"]

static var _scenes := {}                             ## name -> PackedScene
static var _facts := {}                              ## name -> what its .json says
static var _names: Array[String] = []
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
	return _names

static func has(object: String) -> bool:
	return object in names()

## For people: "Telephone".
static func label(object: String) -> String:
	return str(_facts[object].get("name", object.capitalize())) if has(object) else object.capitalize()

## How many cells it takes up, x, y and z, turned so. One, if there is no such object any more.
static func size_of(object: String, turn: int = 0) -> Vector3i:
	if not has(object):
		return Vector3i.ONE
	var size: Dictionary = _facts[object]["size"]
	var out := Vector3i(int(size["across"]), int(size["tall"]), int(size["deep"]))
	return out if turn % 2 == 0 else Vector3i(out.z, out.y, out.x)

## Where its origin is and how it is turned, for its lowest corner's cell.
static func transform_of(object: String, at: Vector3i, turn: int) -> Transform3D:
	var size := size_of(object, turn)
	return Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Vector3(at) + Vector3(size.x - 1, 0, size.z - 1) * 0.5)

## The cells an object ({id, turn}) is in, if its lowest corner is here.
static func cells_of(at: Vector3i, object: Dictionary) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var size := size_of(object["id"], object["turn"])
	for x in size.x:
		for y in size.y:
			for z in size.z:
				out.append(at + Vector3i(x, y, z))
	return out

## A new one, to put in the scene. A magenta box, if there is no such object any more.
static func make(object: String) -> Node3D:
	if has(object):
		return _scenes[object].instantiate()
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

## Its picture, for a button. All are drawn once, in one row, when the first is asked for.
static func get_icon(object: String) -> Texture2D:
	if _icons.is_empty():
		_draw_icons()
	return _icons[object]

static func _draw_icons() -> void:
	var view := SubViewport.new()
	view.name = "ObjectIcons"
	view.size = Vector2i(ICON * names().size(), ICON)
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.0
	camera.basis = Basis.looking_at(Vector3(1.0, -0.8, 1.6))      # from its front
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
	for i in names().size():
		var one := make(names()[i])
		var seen := AABB()                            # as the camera sees it: x across, y up
		var first := true
		for found: Array in meshes(one):
			for corner: Vector3 in found[0].mesh.get_faces():
				var at: Vector3 = camera.basis.inverse() * (found[1] * corner)
				seen = AABB(at, Vector3.ZERO) if first else seen.expand(at)
				first = false
		var fit := 0.9 / maxf(maxf(seen.size.x, seen.size.y), 0.01)
		one.scale = Vector3.ONE * fit
		one.position = camera.basis.x * (i - (names().size() - 1) * 0.5) - camera.basis * seen.get_center() * fit
		view.add_child(one)
		var icon := AtlasTexture.new()
		icon.atlas = view.get_texture()
		icon.region = Rect2(ICON * i, 0, ICON, ICON)
		_icons[names()[i]] = icon
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(view)
