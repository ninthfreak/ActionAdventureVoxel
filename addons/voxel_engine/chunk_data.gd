class_name ChunkData

const SIZE := 16
const VOLUME := SIZE * SIZE * SIZE

## A chunk's blocks when there are none, to compare with (is_empty).
static var _empty := _no_blocks()

var blocks := PackedByteArray()
## Per-block orientation index, 0-23 (see Orientations). 0-3 are plain yaw.
var rots := PackedByteArray()

func _init() -> void:
	blocks.resize(VOLUME)
	blocks.fill(0)
	rots.resize(VOLUME)
	rots.fill(0)

func get_block(x: int, y: int, z: int) -> int:
	if x < 0 or x >= SIZE or y < 0 or y >= SIZE or z < 0 or z >= SIZE:
		return 0
	return blocks[x + z * SIZE + y * SIZE * SIZE]

func set_block(x: int, y: int, z: int, id: int, rot: int = 0) -> void:
	if x < 0 or x >= SIZE or y < 0 or y >= SIZE or z < 0 or z >= SIZE:
		return
	var i := x + z * SIZE + y * SIZE * SIZE
	blocks[i] = id
	rots[i] = clampi(rot, 0, Orientations.COUNT - 1)

func get_rot(x: int, y: int, z: int) -> int:
	if x < 0 or x >= SIZE or y < 0 or y >= SIZE or z < 0 or z >= SIZE:
		return 0
	return rots[x + z * SIZE + y * SIZE * SIZE]

static func _no_blocks() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(VOLUME)                               # filled with 0
	return out

func is_empty() -> bool:
	return blocks == _empty
