extends Node3D
## One chunk as drawn and collided with. Its blocks are drawn by a MultiMesh per
## (block, orientation); its collision is one static body with a shape per block,
## made straight on Godot's physics server, with no node per block (those were
## 78,000 of the game's 80,000 nodes). Built whole again whenever a block in the
## chunk changes, so build() reads the blocks' bytes directly and hands Godot
## each MultiMesh in one piece.

var chunk_key := Vector3i.ZERO
var data: ChunkData

## The chunk's static body on the physics server; not valid when nothing in the
## chunk collides. It is this node's to place, take out of the world and free.
var _body := RID()

func build() -> void:
	for child in get_children():
		child.queue_free()
	_free_body()

	if not data or data.is_empty():
		return

	var groups := _exposed_blocks()
	for key: int in groups:
		var id := key >> 5
		var rot := key & 31
		var positions: PackedVector3Array = groups[key]
		_draw_blocks(id, rot, positions)
		_collide_blocks(id, rot, positions)
	_place_body()

## The blocks that are not enclosed, by (id << 5) | rot, so that each group is one
## MultiMesh. Fully enclosed blocks (buried terrain fill, building attic fill)
## are invisible and out of reach, and are skipped entirely. A block is enclosed
## when all six neighbors are solid full cubes; at the chunk's edge it counts as
## exposed, to keep the seams safe.
func _exposed_blocks() -> Dictionary:
	const LAST := ChunkData.SIZE - 1
	const ROW := ChunkData.SIZE                       # to the next z (ChunkData's order)
	const LAYER := ChunkData.SIZE * ChunkData.SIZE    # to the next y
	var blocks := data.blocks
	var rots := data.rots
	var hides := BlockRegistry.solid_cubes()
	var groups := {}
	var i := 0
	for y in ChunkData.SIZE:
		for z in ChunkData.SIZE:
			for x in ChunkData.SIZE:
				var id := blocks[i]
				if id != BlockRegistry.AIR and (
						x == 0 or x == LAST or y == 0 or y == LAST or z == 0 or z == LAST
						or not (hides[blocks[i - 1]] and hides[blocks[i + 1]]
							and hides[blocks[i - ROW]] and hides[blocks[i + ROW]]
							and hides[blocks[i - LAYER]] and hides[blocks[i + LAYER]])):
					var key := (id << 5) | rots[i]
					if not groups.has(key):
						groups[key] = PackedVector3Array()
					groups[key].append(Vector3(x, y, z))
				i += 1
	return groups

func _draw_blocks(id: int, rot: int, positions: PackedVector3Array) -> void:
	var mesh := BlockRegistry.get_mesh(id)
	if mesh:
		_draw_many(mesh, Orientations.block_transform(rot, Vector3.ZERO), positions)

## The same mesh at each position, all turned and moved by `t` first. Only the place
## changes from one to the next. MultiMesh.buffer holds each transform as three rows
## of four.
func _draw_many(mesh: Mesh, t: Transform3D, positions: PackedVector3Array) -> MultiMeshInstance3D:
	var one := PackedFloat32Array([
		t.basis.x.x, t.basis.y.x, t.basis.z.x, 0.0,
		t.basis.x.y, t.basis.y.y, t.basis.z.y, 0.0,
		t.basis.x.z, t.basis.y.z, t.basis.z.z, 0.0,
	])
	var buffer := PackedFloat32Array()
	for pos in positions:
		one[3] = t.origin.x + pos.x
		one[7] = t.origin.y + pos.y
		one[11] = t.origin.z + pos.z
		buffer.append_array(one)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = positions.size()
	mm.buffer = buffer
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	return mmi

func _collide_blocks(id: int, rot: int, positions: PackedVector3Array) -> void:
	var shape := BlockRegistry.get_collision_shape(id)
	if not shape:
		return
	if not _body.is_valid():
		_body = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_attach_object_instance_id(_body, get_instance_id())   # what a ray says it hit
	# a box is centered on its own middle; other shapes share the mesh's origin, so
	# they take the same cell-centered orientation transform
	var t := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)) if shape is BoxShape3D \
		else Orientations.block_transform(rot, Vector3.ZERO)
	var shape_rid := shape.get_rid()                 # BlockRegistry keeps the shape for good
	for pos in positions:
		PhysicsServer3D.body_add_shape(_body, shape_rid, Transform3D(t.basis, t.origin + pos))
	# Debug > Visible Collision Shapes draws collision nodes, and these are not
	# nodes: drawn here instead, with the lines and the color Godot would use
	if (Engine.get_main_loop() as SceneTree).debug_collisions_hint:
		_draw_many(_outline_of(shape), t, positions).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static var _outlines := {}                           ## Shape3D -> its lines (_outline_of)

static func _outline_of(shape: Shape3D) -> Mesh:
	if not _outlines.has(shape):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = ProjectSettings.get_setting("debug/shapes/collision/shape_color")
		var points := PackedVector3Array()
		var drawn := shape.get_debug_mesh()          # its lines, then its faces, filled
		for i in drawn.get_surface_count():
			if drawn.surface_get_primitive_type(i) == Mesh.PRIMITIVE_LINES:
				points.append_array(drawn.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		var lines := ArrayMesh.new()
		lines.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
		lines.surface_set_material(0, material)
		_outlines[shape] = lines
	return _outlines[shape]

## Put the body where this node is, in the world this node is in.
func _place_body() -> void:
	if _body.is_valid() and is_inside_tree():
		PhysicsServer3D.body_set_state(_body, PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
		PhysicsServer3D.body_set_space(_body, get_world_3d().space)

func _free_body() -> void:
	if _body.is_valid():
		PhysicsServer3D.free_rid(_body)
		_body = RID()

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_ENTER_WORLD:
			_place_body()
		NOTIFICATION_EXIT_WORLD:
			if _body.is_valid():
				PhysicsServer3D.body_set_space(_body, RID())
		NOTIFICATION_PREDELETE:
			_free_body()
