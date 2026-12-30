class_name ChunkData
## The blocks of a 16 x 16 x 16 piece of the world: a byte each for the shape, the
## material and the turn, x first, then z, then y.

const SIZE := 16
const VOLUME := SIZE * SIZE * SIZE

## A chunk's shapes when there are none, to compare with (is_empty).
static var _empty := _zeros()
static var _cubes := PackedByteArray()                ## and when there are only cubes (is_rock)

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

## Whether it is one kind of full block all through, that nothing is seen through: rock.
func is_rock() -> bool:
	if _cubes.is_empty():
		_cubes = _zeros()
		_cubes.fill(ShapeRegistry.get_id("cube"))
	return shapes == _cubes and mats.count(mats[0]) == VOLUME and MaterialRegistry.tables()["hiding"][mats[0]]

## A chunk of nothing but this material.
static func rock(material: int) -> ChunkData:
	var out := ChunkData.new()
	out.shapes.fill(ShapeRegistry.get_id("cube"))
	out.mats.fill(material)
	return out

static func _inside(x: int, y: int, z: int) -> bool:
	return x >= 0 and x < SIZE and y >= 0 and y < SIZE and z >= 0 and z < SIZE

static func _zeros() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(VOLUME)                               # filled with 0
	return out

func is_empty() -> bool:
	return shapes == _empty
