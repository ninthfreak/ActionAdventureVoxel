class_name StripMaker
extends RefCounted
## The driving strip (docs/driving-strip.md), for MapGenerator: a straight road over flat land past
## three cities, to try how far apart they should be. Only what stands on the land is blocks: telegraph
## poles, and something to see every minute or less. The land, the road and the cities are DriveStrip's.
## It is always the same. The road runs north and south through x 0.

const LEG := 6664                                     ## from a city to the next: 5 minutes at 80 km/h, near enough
const START := Vector3i(0, 0, LEG)                    ## at the south end, so nothing is far from the middle of the world,
                                                      ## where Godot's numbers are finest
## Where the gates are, south to north, and what they are called.
const CITIES := {LEG: "Start", 0: "First city", -LEG: "Second city"}
const POLES_EVERY := 48
const POLES_AT := -10                                 ## x
const SIGHTS_EVERY := 833                             ## 37 seconds at 80 km/h; there is a city where one would be at each eighth

var _world: Node
var _objects := {}

## Gives the objects, as VoxelWorld.objects.
static func build(world: Node) -> Dictionary:
	var one := StripMaker.new()
	one._world = world
	for z in range(-LEG + 24, LEG + 200, POLES_EVERY):
		one._pole(z)
	var sights: Array[Callable] = [one._pump_jacks, one._pipeline, one._mesa, one._hut, one._wreck, one._tanks, one._ruin]
	for leg in 2:
		for i in 7:
			sights[(i + leg * 3) % 7].call(LEG * (1 - leg) - (i + 1) * SIGHTS_EVERY, 1 if (i + leg) % 2 == 0 else -1)
	return one._objects

func _box(a: Vector3i, b: Vector3i, material: String, shape := "cube", turn := 0) -> void:
	var block := Blocks.of(shape, material) if material else Blocks.AIR
	var from := a.min(b)
	var to := a.max(b)
	for y in range(from.y, to.y + 1):
		for z in range(from.z, to.z + 1):
			for x in range(from.x, to.x + 1):
				_world.set_block_no_rebuild(x, y, z, block, turn)

func _stand(object: String, x: int, y: int, z: int, turn := 0) -> void:
	_objects[Vector3i(x, y, z)] = {"id": object, "turn": turn}

func _pole(z: int) -> void:
	_box(Vector3i(POLES_AT, 0, z), Vector3i(POLES_AT, 7, z), "wood", "post")
	_box(Vector3i(POLES_AT - 1, 7, z), Vector3i(POLES_AT + 1, 7, z), "wood", "slab-quarter")

## `side` is 1 for east of the road, -1 for west; the poles are there, so those stand further off.
func _pump_jacks(z: int, side: int) -> void:
	for i in 3:
		_stand("pump-jack", side * (22 + i * 9), 0, z - i * 14, 1 if side > 0 else 3)
	for i in 4:
		_stand("fuel-drum", side * 17, 0, z + 2 * i)

## Over the road on trestles.
func _pipeline(z: int, _side: int) -> void:
	for x in range(-88, 89, 16):
		_box(Vector3i(x, 0, z), Vector3i(x, 6, z + 1), "steel-rusted")
	_box(Vector3i(-96, 7, z), Vector3i(96, 8, z + 1), "steel")

func _mesa(z: int, side: int) -> void:
	for layer: Array in [[0, 7, 26, 30], [8, 13, 21, 24], [14, 15, 16, 17]]:
		var middle := side * 70
		for x in range(-layer[2], layer[2] + 1):
			var wide: int = layer[3] - absi(x) / 3 - (x * x * 7 + layer[0]) % 4
			_box(Vector3i(middle + x, layer[0], z - wide), Vector3i(middle + x, layer[1], z + wide), "red-rock")

func _hut(z: int, side: int) -> void:
	var near := side * 16
	var far := side * 23
	_box(Vector3i(near, 0, z), Vector3i(far, 3, z + 5), "concrete-stained")
	_box(Vector3i(near + side, 0, z + 1), Vector3i(far - side, 3, z + 4), "")
	_box(Vector3i(near - side, 4, z - 1), Vector3i(far + side, 4, z + 6), "steel-corrugated")
	_box(Vector3i(near, 0, z + 2), Vector3i(near, 2, z + 2), "")
	_box(Vector3i(near, 1, z + 4), Vector3i(near, 2, z + 4), "window-glass")
	_box(Vector3i(far, 5, z + 5), Vector3i(far, 14, z + 5), "steel", "post")
	_stand("fuel-drum", near, 0, z + 7)

func _wreck(z: int, side: int) -> void:
	_stand("car", side * 13, 0, z, 1)
	_box(Vector3i(side * 17, 0, z + 5), Vector3i(side * 19, 0, z + 6), "steel-rusted")
	_stand("fuel-drum", side * 12, 0, z + 6)

func _tanks(z: int, side: int) -> void:
	for i in 3:
		var middle := Vector3i(side * 34, 0, z - i * 18)
		for x in range(-6, 7):
			var wide := floori(sqrt(42.0 - x * x))
			_box(middle + Vector3i(x, 0, -wide), middle + Vector3i(x, 9, wide), "steel" if i else "steel-rusted")

func _ruin(z: int, side: int) -> void:
	for x in 14:
		for deep: int in [0, 9]:
			_box(Vector3i(side * (18 + x), 0, z + deep), Vector3i(side * (18 + x), (x * 5 + deep) % 4, z + deep), "brick")
	for deep in 10:
		_box(Vector3i(side * 31, 0, z + deep), Vector3i(side * 31, 2 + deep * 3 % 4, z + deep), "brick")
