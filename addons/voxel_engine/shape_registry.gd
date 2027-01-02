class_name ShapeRegistry
## The block shapes: whatever .glb files are in shapes/, exported by VoxelCharacterMaker's
## editor, by name. Geometry only: what a block is made of is a material (MaterialRegistry).
## Ids are given in the names' order each time the game starts; a saved map keeps names.
## A shape a map has and shapes/ does not gets an id after those (stand_in), so that the map
## keeps it: drawn as a checkered cube, and never offered to build with.

const AIR := 0
const FOLDER := "res://shapes"
const MOST_TRIANGLES := 500
const MOST := 256                                    ## ids: ChunkData has a byte for one
const CELL := AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)   ## what a shape has to stay inside

static var _names: Array[String] = []                ## by id; "air" first
static var _ids := {}
static var _known := 0                               ## how many are in shapes/, air's included; stand-ins come after
static var _meshes: Array[Mesh] = []                 ## by id; null for air
static var _icons: Array[Texture2D] = []             ## by id; null for air
static var _collisions := {}                         ## id -> Shape3D, made when first asked for

static func _ready_up() -> void:
	if not _names.is_empty():
		return
	_add("air", null)
	for shape_name in _files(FOLDER, ".glb"):
		var mesh := _read(shape_name)
		if mesh:
			_add(shape_name, mesh)
	_known = _names.size()

static func _add(shape_name: String, mesh: Mesh) -> void:
	_ids[shape_name] = _names.size()
	_names.append(shape_name)
	_meshes.append(mesh)

## The names of a folder's files of one kind, in order. An exported game has only their
## .import files there.
static func _files(folder: String, ending: String) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		var found := file.trim_suffix(".import")
		if found.ends_with(ending) and not found.trim_suffix(ending) in out:
			out.append(found.trim_suffix(ending))
	out.sort()
	return out

## A shape's mesh, or null, and an error that says why, when it breaks the contract.
static func _read(shape_name: String) -> Mesh:
	var scene := load("%s/%s.glb" % [FOLDER, shape_name]) as PackedScene
	var root := scene.instantiate() if scene else null
	var found := root.find_children("*", "MeshInstance3D", true, false) if root else []
	var mesh := (found[0] as MeshInstance3D).mesh if found.size() == 1 else null
	if root:
		root.free()
	if not mesh:
		push_error("shape %s: not one mesh, left out" % shape_name)
		return null
	if not CELL.grow(0.001).encloses(mesh.get_aabb()):
		push_error("shape %s: reaches out of its cell (%s), left out" % [shape_name, mesh.get_aabb()])
		return null
	var triangles := mesh.get_faces().size() / 3
	if triangles > MOST_TRIANGLES:
		push_error("shape %s: %d triangles, %d at most, left out" % [shape_name, triangles, MOST_TRIANGLES])
		return null
	return mesh

## How many ids there are, air's and the stand-ins' included.
static func count() -> int:
	_ready_up()
	return _names.size()

## How many of them there are shapes for: what there is to build with.
static func known() -> int:
	_ready_up()
	return _known

static func is_missing(id: int) -> bool:
	return id >= known()

## The id of a shape there is no file for.
static func stand_in(shape_name: String) -> int:
	_ready_up()
	if not _ids.has(shape_name):
		_add(shape_name, _meshes[_ids["cube"]])
	return _ids[shape_name]

## -1 when there is no such shape.
static func get_id(shape_name: String) -> int:
	_ready_up()
	return _ids.get(shape_name, -1)

static func get_name_of(id: int) -> String:
	_ready_up()
	return _names[id]

## For people: "Slab Half".
static func label(id: int) -> String:
	return get_name_of(id).capitalize() + (" (missing)" if is_missing(id) else "")

static func get_mesh(id: int) -> Mesh:
	_ready_up()
	return _meshes[id]

static func is_full_cube(id: int) -> bool:
	return get_name_of(id) == "cube"

## Its picture, for a button: gray, seen from above its low side, so that steps show. None for a stand-in.
static func get_icon(id: int) -> Texture2D:
	if is_missing(id):
		return null
	if _icons.is_empty():
		_draw_icons()
	return _icons[id]

const ICON := 128                                    ## pixels
const ICON_ROOM := 1.75                              ## meters across an icon: a cube, corner to corner

## Every shape in one row before one camera, drawn once; an icon is its part of that.
static func _draw_icons() -> void:
	var view := SubViewport.new()
	view.name = "ShapeIcons"
	view.size = Vector2i(ICON * known(), ICON)
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ICON_ROOM
	camera.basis = Basis.looking_at(Vector3(1.0, -1.0, -1.6))
	camera.position = camera.basis.z * 20.0
	camera.environment = Environment.new()
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color.WHITE
	camera.environment.ambient_light_energy = 0.35
	camera.far = 40.0
	view.add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(Vector3(0.35, -1.0, -0.6))
	view.add_child(sun)
	var gray := StandardMaterial3D.new()
	gray.albedo_color = Color(0.8, 0.8, 0.8)

	_icons = [null]
	for id in range(1, known()):
		var one := MeshInstance3D.new()
		one.mesh = get_mesh(id)
		one.material_override = gray
		one.position = camera.basis.x * ICON_ROOM * (id - (known() - 1) * 0.5) - Vector3(0.0, 0.5, 0.0)
		view.add_child(one)
		var icon := AtlasTexture.new()
		icon.atlas = view.get_texture()
		icon.region = Rect2(ICON * id, 0, ICON, ICON)
		_icons.append(icon)
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(view)

## A box for the cube and the stand-ins, a ramp for stairs (their risers have lips a capsule cannot climb;
## it rises toward +X as they do), and the shape's convex hull for the others.
static func get_collision(id: int) -> Shape3D:
	if id == AIR:
		return null
	if not _collisions.has(id):
		var shape: Shape3D
		if is_full_cube(id) or is_missing(id):
			shape = BoxShape3D.new()
			shape.size = Vector3.ONE
		elif get_name_of(id).begins_with("stairs-"):
			shape = ConvexPolygonShape3D.new()
			shape.points = PackedVector3Array([
				Vector3(-0.5, 0.0, -0.5), Vector3(-0.5, 0.0, 0.5),
				Vector3(0.5, 0.0, -0.5), Vector3(0.5, 0.0, 0.5),
				Vector3(0.5, 1.0, -0.5), Vector3(0.5, 1.0, 0.5),
			])
		else:
			shape = get_mesh(id).create_convex_shape(true, true)
		_collisions[id] = shape
	return _collisions[id]
