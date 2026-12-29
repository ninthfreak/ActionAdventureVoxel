class_name ChunkData
## The blocks of a 16 x 16 x 16 piece of the world: a byte each for the shape, the
## material and the turn, x first, then z, then y.

const SIZE := 16
const VOLUME := SIZE * SIZE * SIZE

## A chunk's shapes when there are none, to compare with (is_empty).
static var _empty := _zeros()

var shapes := _zeros()                               ## ShapeRegistry ids; 0 is air
var mats := _zeros()                                 ## MaterialRegistry ids; 0 where it is air
var rots := _zeros()                                 ## 0-23 (Orientations); 0-3 are plain yaw

func get_block(x: int, y: int, z: int) -> Vector2i:
	if not _inside(x, y, z):
		return Blocks.AIR
	var i := x + z * SIZE + y * SIZE * SIZE
	return Vector2i(shapes[i], mats[i])

func get_rot(x: int, y: int, z: int) -> int:
	return rots[x + z * SIZE + y * SIZE * SIZE] if _inside(x, y, z) else 0

func set_block(x: int, y: int, z: int, block: Vector2i, rot: int = 0) -> void:
	if not _inside(x, y, z):
		return
	var i := x + z * SIZE + y * SIZE * SIZE
	var air := block.x == ShapeRegistry.AIR
	shapes[i] = block.x
	mats[i] = 0 if air else block.y
	rots[i] = 0 if air else clampi(rot, 0, Orientations.COUNT - 1)

static func _inside(x: int, y: int, z: int) -> bool:
	return x >= 0 and x < SIZE and y >= 0 and y < SIZE and z >= 0 and z < SIZE

static func _zeros() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(VOLUME)                               # filled with 0
	return out

func is_empty() -> bool:
	return shapes == _empty
