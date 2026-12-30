class_name PlacedObjects
extends Node3D
## The objects that stand in the world, drawn and to bump into. Which there are, and where, is
## the world's (VoxelWorld.objects), saved with the map and undone with its edits.

## Physics layers: what is large enough to bump into, and what is not (a telephone, a torch on
## a wall), which can only be pointed at. What looks for blocks (layer 1) finds neither.
const LARGE := 4
const SMALL := 8
const SMALL_SIZE := 0.5                              ## meters across and deep

@export var voxel_world_path: NodePath

var _world: Node
var _nodes := {}                                     ## cell -> [the object's name, its turn, its node]
static var _collisions := {}                         ## name -> [Shape3D, is it large]

func _ready() -> void:
	add_to_group("cut_away")
	_world = get_node(voxel_world_path)
	_world.objects_changed.connect(_put_up)
	_put_up()

func _put_up() -> void:
	for at: Vector3i in _nodes.keys():
		var now: Dictionary = _world.objects.get(at, {})
		if now.get("id") != _nodes[at][0] or now.get("turn") != _nodes[at][1]:
			_nodes[at][2].queue_free()
			_nodes.erase(at)
	for at: Vector3i in _world.objects:
		if _nodes.has(at):
			continue
		var id: String = _world.objects[at]["id"]
		var turn: int = _world.objects[at]["turn"]
		var one := ObjectRegistry.make(id)
		one.transform = ObjectRegistry.transform_of(id, at, turn)
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		shape.shape = collision_of(id)[0]
		body.collision_layer = LARGE if collision_of(id)[1] else SMALL
		body.collision_mask = 0
		body.add_child(shape)
		one.add_child(body)
		add_child(one)
		_nodes[at] = [id, turn, one]
	apply_cut()

## [its shape, just as it looks, and whether it is large]: made once for each object.
static func collision_of(object: String) -> Array:
	if not _collisions.has(object):
		var one := ObjectRegistry.make(object)
		var faces := PackedVector3Array()
		var box := AABB()
		for found: Array in ObjectRegistry.meshes(one):
			faces.append_array(found[1] * found[0].mesh.get_faces())
			var its: AABB = found[1] * found[0].get_aabb()
			box = its if box.size == Vector3.ZERO else box.merge(its)
		one.free()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		_collisions[object] = [shape, maxf(box.size.x, box.size.z) >= SMALL_SIZE]
	return _collisions[object]

## The triangles of all the large ones, for who has to walk around them (Walkable).
static func faces_in(objects: Dictionary) -> Array:
	var out := []
	for at: Vector3i in objects:
		var id: String = objects[at]["id"]
		var found := collision_of(id)
		if found[1]:
			out.append([(found[0] as ConcavePolygonShape3D).get_faces(), ObjectRegistry.transform_of(id, at, objects[at]["turn"])])
	return out

## Those above a cut are not drawn. They stay where they are, and a lamp stays lit.
func apply_cut() -> void:
	for at: Vector3i in _nodes:
		var one: Node3D = _nodes[at][2]
		var shown := not Cutaway.hides(one.position)
		if one.get_meta("shown", true) != shown:
			one.set_meta("shown", shown)
			for found: Array in ObjectRegistry.meshes(one):
				found[0].layers = 1 if shown else 0
