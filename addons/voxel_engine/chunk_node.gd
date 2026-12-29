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
	if not mesh:
		return
	# every block of a group turns the same way, so only its place changes from one
	# to the next. MultiMesh.buffer holds each transform as three rows of four.
	var t := Orientations.block_transform(rot, Vector3.ZERO)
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
