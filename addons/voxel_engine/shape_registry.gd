class_name ShapeRegistry
## The block shapes: whatever .glb files are in shapes/, exported by VoxelCharacterMaker's
## editor, by name. Geometry only: what a block is made of is a material (MaterialRegistry).
## Ids are given in the names' order each time the game starts; a saved map keeps names.

const AIR := 0
const FOLDER := "res://shapes"
const MOST_TRIANGLES := 500
const CELL := AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)   ## what a shape has to stay inside

static var _names: Array[String] = []                ## by id; "air" first
static var _ids := {}
static var _meshes: Array[Mesh] = []                 ## by id; null for air
static var _collisions := {}                         ## id -> Shape3D, made when first asked for

static func _ready_up() -> void:
	if not _names.is_empty():
		return
	_add("air", null)
	for shape_name in _files(FOLDER, ".glb"):
		var mesh := _read(shape_name)
		if mesh:
			_add(shape_name, mesh)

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

## How many ids there are, air's included.
static func count() -> int:
	_ready_up()
	return _names.size()

## -1 when there is no such shape.
static func get_id(shape_name: String) -> int:
	_ready_up()
	return _ids.get(shape_name, -1)

static func get_name_of(id: int) -> String:
	_ready_up()
	return _names[id]

static func get_mesh(id: int) -> Mesh:
	_ready_up()
	return _meshes[id]

static func is_full_cube(id: int) -> bool:
	return get_name_of(id) == "cube"

## A box for the cube, a ramp for stairs (their risers have lips a capsule cannot climb;
## it rises toward +X as they do), and the shape's convex hull for the others.
static func get_collision(id: int) -> Shape3D:
	if id == AIR:
		return null
	if not _collisions.has(id):
		var shape: Shape3D
		if is_full_cube(id):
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
