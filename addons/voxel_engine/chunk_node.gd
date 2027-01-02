extends Node3D
## One chunk as drawn and collided with. Its blocks are drawn by a MultiMesh per
## (shape, pass, orientation); its collision is one static body with a shape per block,
## made straight on Godot's physics server, with no node per block (those were
## 78,000 of the game's 80,000 nodes). Built whole again whenever a block in the
## chunk changes, so build() reads the blocks' bytes directly and hands Godot
## each MultiMesh in one piece.

var chunk_key := Vector3i.ZERO
var data: ChunkData
## The chunks around it, in the order of SIDES: a ChunkData, null where there is only air,
## or OUTSIDE, past the edge or the bottom of the map: what faces that way is not drawn.
var around: Array = [null, null, null, null, null, null]

const SIDES: Array[Vector3i] = [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.DOWN, Vector3i.UP, Vector3i.FORWARD, Vector3i.BACK]
const OUTSIDE := true

## The chunk's static body on the physics server; not valid when nothing in the
## chunk collides. It is this node's to place, take out of the world and free.
var _body := RID()

## The blocks with collision, each group [shape id, how it is turned and set in its cell,
## the cells]. Never changed once made: other threads read it (Walkable).
var solids := []

func build() -> void:
	for child in get_children():
		child.queue_free()
	_free_body()
	solids = []

	if not data or data.is_empty():
		return

	var groups := _exposed_blocks()
	for key: int in groups:
		var shape := key >> 7
		var kind := (key >> 5) & 3 as MaterialRegistry.Pass
		var rot := key & 31
		_draw_blocks(shape, kind, rot, groups[key])
		_collide_blocks(shape, rot, groups[key])
	_place_body()

## The cells (their places in ChunkData's arrays) of the blocks that are not enclosed, by
## (shape << 7) | (pass << 5) | rot, so that each group is one MultiMesh whatever its
## blocks are made of. Fully enclosed blocks (buried terrain fill, building attic fill)
## are invisible and out of reach, and are skipped entirely. A block is enclosed when
## all six neighbors are full cubes that are solid to look at and to touch, in the chunks
## around this one too.
func _exposed_blocks() -> Dictionary:
	const LAST := ChunkData.SIZE - 1
	const ROW := ChunkData.SIZE                       # to the next z (ChunkData's order)
	const LAYER := ChunkData.SIZE * ChunkData.SIZE    # to the next y
	var shapes := data.shapes
	var mats := data.mats
	var rots := data.rots
	var cube := ShapeRegistry.get_id("cube")
	var passes: PackedByteArray = MaterialRegistry.tables()["passes"]
	var hiding: PackedByteArray = MaterialRegistry.tables()["hiding"]
	var groups := {}
	# whether the block across each side hides, by where it is on that side
	var hidden_by: Array[PackedByteArray] = []
	for side in 6:
		hidden_by.append(_hiding_side(around[side], side, cube, hiding))
	if data.is_rock() and hidden_by.all(func(side: PackedByteArray) -> bool: return side.count(1) == LAYER):
		return groups                                 # deep in the rock, as most of the map is
	var i := 0
	for y in ChunkData.SIZE:
		for z in ChunkData.SIZE:
			for x in ChunkData.SIZE:
				var shape := shapes[i]
				if shape != ShapeRegistry.AIR and (
						not ((hidden_by[3][z * ROW + x] if y == LAST else shapes[i + LAYER] == cube and hiding[mats[i + LAYER]])
							and (hidden_by[0][y * ROW + z] if x == 0 else shapes[i - 1] == cube and hiding[mats[i - 1]])
							and (hidden_by[1][y * ROW + z] if x == LAST else shapes[i + 1] == cube and hiding[mats[i + 1]])
							and (hidden_by[4][y * ROW + x] if z == 0 else shapes[i - ROW] == cube and hiding[mats[i - ROW]])
							and (hidden_by[5][y * ROW + x] if z == LAST else shapes[i + ROW] == cube and hiding[mats[i + ROW]])
							and (hidden_by[2][z * ROW + x] if y == 0 else shapes[i - LAYER] == cube and hiding[mats[i - LAYER]]))):
					var key := (shape << 7) | (passes[mats[i]] << 5) | rots[i]
					if not groups.has(key):
						groups[key] = PackedInt32Array()
					groups[key].append(i)
				i += 1
	return groups

## 1 for each block of another chunk that lies against this one's side and hides what is
## behind it, by y and z, z and x, or y and x.
func _hiding_side(other: Variant, side: int, cube: int, hiding: PackedByteArray) -> PackedByteArray:
	const ROW := ChunkData.SIZE
	const LAYER := ChunkData.SIZE * ChunkData.SIZE
	var out := PackedByteArray()
	out.resize(LAYER)
	if other is bool or other != null and other.is_rock():
		out.fill(1)
	elif other != null:
		var shapes: PackedByteArray = other.shapes
		var mats: PackedByteArray = other.mats
		var axis := side / 2                           # x, y or z
		var first: int = (0 if side % 2 else ChunkData.SIZE - 1) * [1, LAYER, ROW][axis]
		var down: int = [LAYER, ROW, LAYER][axis]
		var across: int = [ROW, 1, 1][axis]
		for a in ChunkData.SIZE:
			for b in ChunkData.SIZE:
				var i: int = first + a * down + b * across
				if shapes[i] == cube and hiding[mats[i]]:
					out[a * ROW + b] = 1
	return out

func _draw_blocks(shape: int, kind: MaterialRegistry.Pass, rot: int, cells: PackedInt32Array) -> void:
	var drawn := _draw_many(ShapeRegistry.get_mesh(shape), Orientations.block_transform(rot, Vector3.ZERO), cells,
		ShapeRegistry.is_missing(shape))
	drawn.material_override = MaterialRegistry.pass_material(kind)
	if kind == MaterialRegistry.Pass.SEE_THROUGH:
		drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The same mesh in each cell, all turned and moved by `t` first. Only the place and the
## material change from one to the next. MultiMesh.buffer holds each transform as three
## rows of four, then the custom data, whose first number is the material (Blocks.drawn_as).
func _draw_many(mesh: Mesh, t: Transform3D, cells: PackedInt32Array, missing := false) -> MultiMeshInstance3D:
	var one := PackedFloat32Array([
		t.basis.x.x, t.basis.y.x, t.basis.z.x, 0.0,
		t.basis.x.y, t.basis.y.y, t.basis.z.y, 0.0,
		t.basis.x.z, t.basis.y.z, t.basis.z.z, 0.0,
		0.0, 0.0, 0.0, 0.0,
	])
	var mats := data.mats
	var buffer := PackedFloat32Array()
	for i in cells:
		one[3] = t.origin.x + (i & 15)                # x, then z, then y (ChunkData's order)
		one[7] = t.origin.y + (i >> 8)
		one[11] = t.origin.z + ((i >> 4) & 15)
		one[12] = MaterialRegistry.CHECKERED if missing else mats[i]
		buffer.append_array(one)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = cells.size()
	mm.buffer = buffer
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	return mmi

func _collide_blocks(shape_id: int, rot: int, cells: PackedInt32Array) -> void:
	var solid := PackedInt32Array()                   # a group can hold materials of both kinds
	var is_solid: PackedByteArray = MaterialRegistry.tables()["solid"]
	var mats := data.mats
	for i in cells:
		if is_solid[mats[i]]:
			solid.append(i)
	if solid.is_empty():
		return
	var shape := ShapeRegistry.get_collision(shape_id)
	# a box is centered on its own middle; other shapes share the mesh's origin, so
	# they take the same cell-centered orientation transform
	var turned := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.5, 0.0)) if shape is BoxShape3D \
		else Orientations.block_transform(rot, Vector3.ZERO)
	solids.append([shape_id, turned, solid])
	if not _body.is_valid():
		_body = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_attach_object_instance_id(_body, get_instance_id())   # what a ray says it hit
	var t: Transform3D = solids[-1][1]
	var shape_rid := shape.get_rid()                 # ShapeRegistry keeps the shape for good
	for i in solid:
		PhysicsServer3D.body_add_shape(_body, shape_rid,
			Transform3D(t.basis, t.origin + Vector3(i & 15, i >> 8, (i >> 4) & 15)))
	# Debug > Visible Collision Shapes draws collision nodes, and these are not
	# nodes: drawn here instead, with the lines and the color Godot would use
	if (Engine.get_main_loop() as SceneTree).debug_collisions_hint:
		_draw_many(_outline_of(shape), t, solid).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
