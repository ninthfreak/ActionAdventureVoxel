class_name Walkable
extends NavigationRegion3D
## Where people can walk in the block world, on Godot's own navigation: baked from the blocks'
## collision, off the main thread, when the game starts and again after the blocks change.

## A baked world is in use.
signal ready_to_walk

@export var world_path: NodePath
## Seconds without a change before it is baked again.
@export var settle := 0.5

var world: Node
var _wait := 0.0
var _busy := false
var _in_the_way := {}                                ## of the objects (PlacedObjects.in_the_way)
var _changed := true
var _task := -1
## Triangles of each shape, by its id.
var _faces := {}

func _ready() -> void:
	world = get_node(world_path)
	world.blocks_changed.connect(func() -> void:
		_changed = true
		_wait = settle)
	world.objects_changed.connect(_on_objects_changed)

## A sign that shows something else, or a belt, is in nobody's way.
func _on_objects_changed() -> void:
	var now := PlacedObjects.in_the_way(world.objects)
	if now == _in_the_way:
		return
	_in_the_way = now
	_changed = true
	_wait = settle

func _process(delta: float) -> void:
	_wait -= delta
	if _busy or not _changed or _wait > 0.0:
		return
	if world.strip:                                  # kilometers of it, and nobody there
		_changed = false
		return
	_busy = true
	_changed = false
	var chunks: Array = world.solid_blocks()
	for chunk: Array in chunks:
		for group: Array in chunk[1]:
			if not _faces.has(group[0]):
				# a box's collision has no mesh of its own; another shape's is around its drawn mesh
				var is_box := ShapeRegistry.get_collision(group[0]) is BoxShape3D
				_faces[group[0]] = (BoxMesh.new() if is_box else ShapeRegistry.get_mesh(group[0])).get_faces()
	_task = WorkerThreadPool.add_task(_gather.bind(chunks, _faces.duplicate(), PlacedObjects.faces_in(world.objects)))

## On another thread: every block's triangles, in the world.
func _gather(chunks: Array, faces: Dictionary, objects: Array) -> void:
	var source := NavigationMeshSourceGeometryData3D.new()
	for chunk: Array in chunks:
		var at: Vector3 = chunk[0]
		for group: Array in chunk[1]:
			var shape: PackedVector3Array = faces[group[0]]
			var turned: Transform3D = group[1]
			for i: int in group[2]:
				source.add_faces(shape, Transform3D(turned.basis,
					at + turned.origin + Vector3(i & 15, i >> 8, (i >> 4) & 15)))
	for object: Array in objects:
		source.add_faces(object[0], object[1])
	_bake.call_deferred(source)

func _bake(source: NavigationMeshSourceGeometryData3D) -> void:
	_finish_task()
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.25                            # the navigation map's own (Godot's default)
	mesh.cell_height = 0.25
	mesh.agent_radius = 0.25                         # through a door one block wide
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.5                       # half a block: a stair's step, not a block
	mesh.agent_max_slope = 50.0
	NavigationServer3D.bake_from_source_geometry_data_async(mesh, source, _use.bind(mesh))

func _use(mesh: NavigationMesh) -> void:
	navigation_mesh = mesh
	await NavigationServer3D.map_changed             # the map takes it at its next step
	_busy = false
	ready_to_walk.emit()

## Whether this is in a cell of something large that stands about.
func is_in_object(at: Vector3) -> bool:
	var found: Variant = world.object_at(Orientations.cell_at(at))
	return found != null and PlacedObjects.collision_of(world.objects[found]["id"])[1]

func _finish_task() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _exit_tree() -> void:
	_finish_task()
