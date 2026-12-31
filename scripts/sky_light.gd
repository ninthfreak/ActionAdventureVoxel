class_name SkyLight
extends Node
## How much daylight gets to every place in the block world: all of it under the open sky, less
## the further in from there, none deep in a mine. Worked out from the blocks off the main
## thread, when the game starts and again after they change, and given to the block shader as a
## 3D texture with a value for each cell. Godot has nothing that does: its ways to light a
## closed place are baked beforehand, or are ambient light, which the block shader does without.

## Daylight is worked out for the blocks as they are now.
signal ready_to_light

@export var world_path: NodePath
## Seconds without a change before it is worked out again.
@export var settle := 0.1

## Cells in from the open sky that are as light as it, and from where on there is none.
## No room in a house in town is dark (tools/dark_test.gd).
const LIT := 10
const DARK := 22

var _world: Node
var _wait := 0.0
var _changed := true
var _task := -1
## The box of cells there are values for, and the values: x, then y, then z. Outside it there
## is daylight from the ground up, and none under it.
var _box := AABB()
var _values := PackedByteArray()
var _texture: ImageTexture3D                         ## kept here: the shader only has its number

func _ready() -> void:
	_world = get_node(world_path)
	_world.blocks_changed.connect(func() -> void:
		_changed = true
		_wait = settle)

func _process(delta: float) -> void:
	_wait -= delta
	if _task != -1 or not _changed or _wait > 0.0:
		return
	_changed = false
	if _world.strip:                                  # under the open sky, and too long for a texture
		_use([AABB(), PackedByteArray()])
		return
	var chunks := {}                                  # packed arrays are copied when written to, so these stay as they are
	for ck: Vector3i in _world.get_chunk_keys():
		var data: ChunkData = _world.get_chunk_data(ck)
		chunks[ck] = null if data.is_rock() else [data.shapes, data.mats]
	_task = WorkerThreadPool.add_task(func() -> void:
		_use.call_deferred(spread(chunks, ShapeRegistry.get_id("cube"), MaterialRegistry.tables()["hiding"])))

func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

## From 0, none, to 1.
func at(place: Vector3) -> float:
	var cell := Vector3(Orientations.cell_at(place))
	if not _box.has_point(cell):
		return 1.0 if cell.y >= 0.0 else 0.0
	var i := Vector3i(cell - _box.position)
	return _values[i.x + int(_box.size.x) * (i.y + int(_box.size.y) * i.z)] / 255.0

func _use(found: Array) -> void:
	_exit_tree()
	_box = found[0]
	_values = found[1]
	var size := Vector3i(_box.size)
	if size.x * size.y * size.z > 0:
		var layers: Array[Image] = []
		var layer := size.x * size.y
		for z in size.z:
			layers.append(Image.create_from_data(size.x, size.y, false, Image.FORMAT_R8, _values.slice(z * layer, (z + 1) * layer)))
		var texture := ImageTexture3D.new()
		texture.create(Image.FORMAT_R8, size.x, size.y, size.z, false, layers)
		RenderingServer.global_shader_parameter_set("voxel_sky", texture)
		_texture = texture
	RenderingServer.global_shader_parameter_set("voxel_sky_from", _box.position)
	RenderingServer.global_shader_parameter_set("voxel_sky_size", _box.size)
	ready_to_light.emit()

## [the box, its values], from each chunk's [shapes, materials] by its key, or null for one that
## is all rock. Only full blocks that nothing is seen through stop light.
static func spread(chunks: Dictionary, cube: int, hiding: PackedByteArray) -> Array:
	const SIZE := ChunkData.SIZE
	var low := Vector3i.MAX
	var high := Vector3i.MIN
	for ck: Vector3i in chunks:
		if chunks[ck] != null:
			low = low.min(ck)
			high = high.max(ck)
	if low.x > high.x:
		return [AABB(), PackedByteArray()]
	low -= Vector3i.ONE                               # so that nothing dug is at the edge of the box
	high += Vector3i.ONE
	var size := (high - low + Vector3i.ONE) * SIZE
	var up := size.x
	var back := size.x * size.y

	# Blocks are 0. The rest is ALL where there is only air over it, and WAITS for light to get there where not.
	const NONE := 0
	const WAITS := 1
	const ALL := 255
	var values := PackedByteArray()
	values.resize(size.x * size.y * size.z)
	values.fill(ALL)
	var waiting := PackedInt32Array()
	var air := PackedByteArray()
	air.resize(ChunkData.VOLUME)
	var rock := air.duplicate()
	rock.fill(cube)
	var clear := PackedByteArray()
	clear.resize(SIZE * SIZE)
	clear.fill(ALL)
	var plain := air.duplicate()                      # materials: any that hides, for all of a rock chunk
	plain.fill(maxi(hiding.find(1), 0))
	for cx in range(low.x, high.x + 1):
		for cz in range(low.z, high.z + 1):
			var open := clear.duplicate()
			for cy in range(high.y, low.y - 1, -1):
				var ck := Vector3i(cx, cy, cz)
				var corner := (cx - low.x) * SIZE + up * (cy - low.y) * SIZE + back * (cz - low.z) * SIZE
				var shapes := air
				var mats := air
				if cy * SIZE < Floors.LOWEST_Y or chunks.has(ck) and chunks[ck] == null:
					shapes = rock
					mats = plain
				elif chunks.has(ck):
					shapes = chunks[ck][0]
					mats = chunks[ck][1]
				elif open == clear:
					continue
				var i := ChunkData.VOLUME
				for y in range(SIZE - 1, -1, -1):
					for z in range(SIZE - 1, -1, -1):
						for x in range(SIZE - 1, -1, -1):
							i -= 1
							if shapes[i] == cube and hiding[mats[i]]:
								open[x + z * SIZE] = WAITS
								values[corner + x + up * y + back * z] = NONE
							elif open[x + z * SIZE] == WAITS:
								values[corner + x + up * y + back * z] = WAITS
								waiting.append(corner + x + up * y + back * z)

	# from cell to cell, a ring at a time
	var ways: Array[int] = [1, -1, up, -up, back, -back]
	var last := values.size()
	var ring := PackedInt32Array()
	for i in waiting:
		for way in ways:
			var beside := i + way
			if beside >= 0 and beside < last and values[beside] == ALL:
				ring.append(i)
				break
	for i in ring:
		values[i] = share(1)
	for far in range(2, DARK):
		var next := PackedInt32Array()
		var value := share(far)
		for i in ring:
			for way in ways:
				var beside := i + way
				if beside >= 0 and beside < last and values[beside] == WAITS:
					values[beside] = value
					next.append(beside)
		ring = next
	# a block that is cut away shows the top of the one under it: as light as the cells beside it
	for i in waiting:
		if values[i] == WAITS:
			values[i] = NONE
		for way in ways:
			var beside := i + way
			if beside >= 0 and beside < last and values[beside] == NONE:
				values[beside] = values[i]
	return [AABB(low * SIZE, size), values]

## Of 255, so many cells in: never 255 itself, which is the open sky's, nor under 2: 1 is
## what waits for light.
static func share(far: int) -> int:
	return clampi(roundi(255.0 * (DARK - far) / (DARK - LIT)), 2, 254)
