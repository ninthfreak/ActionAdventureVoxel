class_name StreetMaker
extends RefCounted
## A street a block long in a factory city, for MapGenerator (docs/city-street.md): on the north
## side a row of black plastic homes, half under the ground, with the engine house that drives
## them all through one line shaft; on the south a fuel depot, a canteen, the company store and
## two better homes. It is always the same one. The street runs east and west through the middle.

const HALF := 40                                      ## the block's corners are this far east and west
const DEEP := 26                                      ## and the back of its lots north and south
const NEEDS := 96                                     ## across: the smallest map it fits in

const FLOOR := -2                                     ## where the feet are in a sunken home
const WALL := 11                                      ## the fronts are this far from the middle of the road
const SHAFT := Vector3i(0, 1, -20)                    ## the line shaft: its height, and how far back
const MAIN := -22                                     ## the pipe behind it
## Turns of what lies on its side: along x, along z.
const ALONG_X := 8
const ALONG_Z := 16

var _world: Node
var _half: int
var _objects := {}

## Build it on a flat map with ground under it. Gives the objects, as VoxelWorld.objects.
static func build(world: Node, half: int) -> Dictionary:
	var one := StreetMaker.new()
	one._world = world
	one._half = half
	one._lay_ground()
	one._lay_street()
	one._build_north()
	one._build_south()
	one._build_bridge()
	one._furnish_street()
	return one._objects

# --- Putting things -----------------------------------------------------------

func _put(x: int, y: int, z: int, material: String, shape := "cube", turn := 0) -> void:
	_world.set_block_no_rebuild(x, y, z, Blocks.of(shape, material), turn)

## From one corner to the other, both in it.
func _box(a: Vector3i, b: Vector3i, material: String, shape := "cube", turn := 0) -> void:
	var block := Blocks.of(shape, material) if material else Blocks.AIR
	var from := a.min(b)
	var to := a.max(b)
	for y in range(from.y, to.y + 1):
		for z in range(from.z, to.z + 1):
			for x in range(from.x, to.x + 1):
				_world.set_block_no_rebuild(x, y, z, block, turn)

func _clear(a: Vector3i, b: Vector3i) -> void:
	_box(a, b, "")

## Four walls and nothing in them.
func _walls(a: Vector3i, b: Vector3i, material: String) -> void:
	_box(a, b, material)
	_clear(a.min(b) + Vector3i(1, 0, 1), a.max(b) - Vector3i(1, 0, 1))

func _stand(object: String, x: int, y: int, z: int, turn := 0, palette := "") -> void:
	_objects[Vector3i(x, y, z)] = {"id": object, "turn": turn}
	if palette:
		_objects[Vector3i(x, y, z)]["palette"] = palette

## Something round, 2 blocks across, from its northwest corner.
func _round(x: int, z: int, from_y: int, to_y: int, material: String) -> void:
	_box(Vector3i(x, from_y, z), Vector3i(x, to_y, z), material, "pipe-quarter", 0)
	_box(Vector3i(x, from_y, z + 1), Vector3i(x, to_y, z + 1), material, "pipe-quarter", 1)
	_box(Vector3i(x + 1, from_y, z + 1), Vector3i(x + 1, to_y, z + 1), material, "pipe-quarter", 2)
	_box(Vector3i(x + 1, from_y, z), Vector3i(x + 1, to_y, z), material, "pipe-quarter", 3)

# --- The ground ---------------------------------------------------------------

func _lay_ground() -> void:
	var edge := _half - 1
	_box(Vector3i(-_half, -2, -_half), Vector3i(edge, -1, edge), "red-dirt")
	_box(Vector3i(-_half, -6, -_half), Vector3i(edge, -3, edge), "red-rock")

func _lay_street() -> void:
	for x in range(-_half, _half):
		for z in range(-_half, _half):
			var ax := absi(x)
			var az := absi(z)
			if az <= 4 or ax > HALF and ax <= HALF + 7:
				_put(x, -1, z, "asphalt")
			elif ax <= HALF and az <= DEEP:
				if az == 5 or ax == HALF:
					_put(x, -1, z, "concrete")
					_put(x, 0, z, "concrete", "slab-quarter")
				elif az <= 7 or ax >= HALF - 1:
					_put(x, -1, z, "concrete-stained")
				elif az >= 23:
					_put(x, -1, z, "gravel")
	for x in range(-HALF + 8, HALF, 16):               # drains
		for z: int in [-4, 4]:
			_put(x, -1, z, "steel-grating")
			_clear(Vector3i(x, -2, z), Vector3i(x, -2, z))

# --- Homes --------------------------------------------------------------------

## The door's palette by the home's wall: the division's orange on the company's black panels.
const HOME_DOORS := {"black-plastic-panel": "plastic orange", "fiberglass": "steel"}

## A home half under the ground, one storey. `side` is -1 north of the street, 1 south. Its
## door is at the foot of stairs, `door` blocks from its west end; the stairs are 2 wide.
func _home(x: int, wide: int, side: int, door: int, wall: String, rich := false) -> void:
	var front := WALL * side
	var back := (WALL + 6) * side
	var end := x + wide - 1
	_walls(Vector3i(x, FLOOR, front), Vector3i(end, 1, back), wall)
	_walls(Vector3i(x, FLOOR, front), Vector3i(end, -1, back), "fiberglass")    # the shell sprayed in the hole
	_box(Vector3i(x, FLOOR - 1, front), Vector3i(end, FLOOR - 1, back), "concrete")
	_box(Vector3i(x, 2, front), Vector3i(end, 2, back), "plastic-orange", "slab-quarter")
	_box(Vector3i(x + 1, 2, front + side), Vector3i(end - 1, 2, back - side), "bitumen", "slab-quarter")

	# down to the door
	var at := x + door
	_box(Vector3i(at - 1, FLOOR - 1, front - side), Vector3i(at + 2, -1, front - 3 * side), "concrete")
	_clear(Vector3i(at, FLOOR, front - side), Vector3i(at + 1, -1, front - 3 * side))
	var down := MapGenerator.RISE_S if side < 0 else MapGenerator.RISE_N
	_box(Vector3i(at, FLOOR, front - 2 * side), Vector3i(at + 1, FLOOR, front - 2 * side), "concrete", "stairs-4", down)
	_box(Vector3i(at, FLOOR, front - 3 * side), Vector3i(at + 1, FLOOR, front - 3 * side), "concrete")
	_box(Vector3i(at, -1, front - 3 * side), Vector3i(at + 1, -1, front - 3 * side), "concrete", "stairs-4", down)
	for rim: int in [at - 1, at + 2]:                 # a flood runs past it
		_box(Vector3i(rim, 0, front - side), Vector3i(rim, 0, front - 3 * side), "concrete", "slab-quarter")
	_clear(Vector3i(at, FLOOR, front), Vector3i(at, FLOOR + 1, front))
	_stand("door", at, FLOOR, front, 2 if side < 0 else 0, "white" if rich else HOME_DOORS[wall])

	# windows in the half that is above the ground
	var glass := range(at + 3, end - 1) if door < wide / 2 else range(x + 2, at - 1)
	for i: int in glass:
		_box(Vector3i(i, 0, front), Vector3i(i, 1 if rich else 0, front), "window-glass")
	_box(Vector3i(x + 3, 0, back), Vector3i(x + 4, 0, back), "window-glass")

	# a wind tower, which lets the heat and the heavy gas out, or a second roof that keeps the
	# sun off the first; and the stove's flue
	if rich:
		for i: int in [x, end]:
			for k: int in [front, back]:
				_box(Vector3i(i, 2, k), Vector3i(i, 3, k), "steel", "post")
		_box(Vector3i(x, 4, front - side), Vector3i(end, 4, back), "plastic-orange", "slab-quarter")
	else:
		var tower := end - 1 if door < wide / 2 else x + 1
		_box(Vector3i(tower, 2, back - side), Vector3i(tower, 3, back - side), wall)
		_put(tower, 4, back - side, "steel-grating")
		_put(tower, 5, back - side, "plastic-orange", "slab-quarter")
	var flue := x + 1 if door < wide / 2 else end - 1
	_box(Vector3i(flue, 2, back - side), Vector3i(flue, 3, back - side), "steel-rusted", "octagon-half")

	# a bunk, a chest, the stove, and the machine that the line shaft drives
	var far := end - 1 if door < wide / 2 else x + 1
	_box(Vector3i(far, FLOOR, front + side), Vector3i(far, FLOOR, front + 2 * side), "fiberglass", "slab-half")
	_put(far, FLOOR, front + 3 * side, "black-plastic-panel", "slab-half")
	_put(flue, FLOOR, back - side, "steel-rusted")
	_box(Vector3i(flue, FLOOR + 1, back - side), Vector3i(flue, 1, back - side), "steel-rusted", "octagon-half")
	_put(x + wide / 2, FLOOR, back - side, "steel", "chamfered")
	_stand("kerosene-lamp-hang", x + wide / 2, 1, front + 3 * side)

# --- North: the row, and what drives it ---------------------------------------

func _build_north() -> void:
	for i in 6:
		var x := -37 + 10 * i
		_home(x, 8, -1, 5 if i == 5 else 1, "black-plastic-panel")
		# its own takeoff from the shaft, through the back wall
		_put(x + 4, SHAFT.y, SHAFT.z, "steel-rusted", "octagon-full", ALONG_X)
		_box(Vector3i(x + 4, SHAFT.y, SHAFT.z + 1), Vector3i(x + 4, SHAFT.y, -WALL - 7), "black-plastic-panel", "post", ALONG_Z)
	for x in range(-37, 27):
		if posmod(x + 33, 10) != 0 or x > 20:
			_put(x, SHAFT.y, SHAFT.z, "steel", "post", ALONG_X)
	for x in range(-33, 20, 5):
		_put(x, 0, SHAFT.z, "steel-rusted", "post")
		if posmod(x + 33, 10):
			_put(x, SHAFT.y, SHAFT.z, "steel", "octagon-half", ALONG_X)
	_put(-38, 0, MAIN, "concrete")
	for x in range(-37, 24):
		_stand("pipe-valve" if posmod(x + 28, 20) == 0 else "pipe", x, 0, MAIN, 1)
	_engine_house()

func _engine_house() -> void:
	var a := Vector3i(24, 0, -23)
	var b := Vector3i(37, 4, -WALL)
	_walls(a, b, "concrete-block")
	_walls(Vector3i(a.x, 4, a.z), b, "plastic-orange")
	_box(Vector3i(a.x, -1, a.z), Vector3i(b.x, -1, b.z), "concrete-sulfur")
	_box(Vector3i(a.x, 5, a.z), Vector3i(b.x, 5, b.z), "steel-corrugated", "slab-quarter")
	_clear(Vector3i(28, 0, b.z), Vector3i(32, 2, b.z))                         # the way in, 5 wide
	_box(Vector3i(28, 3, b.z), Vector3i(32, 3, b.z), "steel")
	_box(Vector3i(28, -1, -8), Vector3i(32, -1, -10), "concrete-stained")
	_clear(Vector3i(28, 0, -5), Vector3i(32, 0, -5))                           # a gap in the curb for carts
	for x: int in [25, 34]:
		_box(Vector3i(x, 1, b.z), Vector3i(x + 2, 2, b.z), "window-glass")
	for z: int in [-20, -16]:
		_box(Vector3i(b.x, 1, z), Vector3i(b.x, 2, z + 2), "window-glass")
	# the shaft comes in through the wall, off the engine's flywheel
	for x: int in [24, 25, 26]:
		_put(x, SHAFT.y, SHAFT.z, "steel", "post", ALONG_X)
	_box(Vector3i(27, 0, -21), Vector3i(27, 2, -19), "steel-rusted")
	for z: int in [-21, -19]:                         # its corners cut off, for a wheel
		_put(27, 0, z, "steel", "post")
		_clear(Vector3i(27, 2, z), Vector3i(27, 2, z))
	_box(Vector3i(28, 0, -21), Vector3i(33, 0, -19), "concrete")
	_box(Vector3i(28, 1, -20), Vector3i(33, 1, -20), "steel")
	for x in range(28, 34):
		for z: int in [-21, -19]:
			_put(x, 1, z, "steel-rusted" if x % 2 else "steel", "octagon-full")
	_box(Vector3i(28, 2, -20), Vector3i(33, 2, -20), "steel-rusted", "octagon-half", ALONG_X)
	_round(34, -21, 0, 14, "steel-rusted")            # the stack, with the city's color around it
	_round(34, -21, 11, 12, "plastic-orange")
	for x: int in [25, 26]:
		_stand("fuel-drum", x, 0, -13)
	_stand("fuel-drum", 25, 0, -14)
	_box(Vector3i(34, 0, -14), Vector3i(36, 0, -13), "steel")                  # a bench
	for at: Vector2i in [Vector2i(30, -17), Vector2i(26, -16), Vector2i(35, -16)]:
		_stand("kerosene-lamp-hang", at.x, 4, at.y)

# --- South --------------------------------------------------------------------

func _build_south() -> void:
	_depot()
	_hall(-21, 12, "concrete-stained")
	_canteen()
	_hall(-7, 13, "concrete-block")
	_store()
	_home(17, 8, 1, 5, "fiberglass")
	_home(27, 11, 1, 1, "concrete", true)
	# what the better home keeps the street out with, and the water tank in the yard between
	_box(Vector3i(31, 0, 8), Vector3i(37, 0, 8), "concrete-block")
	_box(Vector3i(38, 0, 8), Vector3i(38, 0, 17), "concrete-block")
	_box(Vector3i(8, -1, 11), Vector3i(15, -1, 19), "gravel")
	_box(Vector3i(12, 0, 15), Vector3i(13, 0, 16), "concrete")
	_round(12, 15, 1, 4, "fiberglass")
	_box(Vector3i(12, 5, 15), Vector3i(13, 5, 16), "plastic-orange", "slab-quarter")

## A house on the ground, open to the street 2 wide in the middle, for what all of the row use.
func _hall(x: int, wide: int, wall: String) -> void:
	var end := x + wide - 1
	var way := x + wide / 2 - 1
	_walls(Vector3i(x, 0, WALL), Vector3i(end, 3, WALL + 8), wall)
	_walls(Vector3i(x, 3, WALL), Vector3i(end, 3, WALL + 8), "plastic-orange")
	_box(Vector3i(x, -1, WALL), Vector3i(end, -1, WALL + 8), "concrete")
	_box(Vector3i(way - 1, -1, 8), Vector3i(way + 2, -1, WALL), "concrete-stained")
	_box(Vector3i(x, 4, WALL), Vector3i(end, 4, WALL + 8), "bitumen", "slab-quarter")
	_clear(Vector3i(way, 0, WALL), Vector3i(way + 1, 2, WALL))
	for side: Array in [[x + 2, way - 2], [way + 3, end - 2]]:
		_box(Vector3i(side[0], 1, WALL), Vector3i(side[1], 2, WALL), "window-glass")
	for i: int in [x + 3, end - 3]:
		_stand("kerosene-lamp-hang", i, 3, WALL + 4)

func _canteen() -> void:
	for x: int in [-19, -14]:                         # long tables, a bench on each side
		_box(Vector3i(x, 0, 14), Vector3i(x + 2, 0, 14), "plastic-orange")
		for z: int in [13, 15]:
			_box(Vector3i(x, 0, z), Vector3i(x + 2, 0, z), "black-plastic-panel", "slab-half")
	_box(Vector3i(-19, 0, 17), Vector3i(-12, 0, 17), "steel")                  # the counter
	for x: int in [-18, -15]:
		_round(x, 18, 4, 5, "steel-rusted")           # what the vats let out
	# a sun roof over the roof
	for x: int in [-21, -10]:
		for z: int in [WALL, WALL + 8]:
			_box(Vector3i(x, 5, z), Vector3i(x, 5, z), "steel", "post")
			_put(x, 4, z, "steel", "post")
	_box(Vector3i(-21, 6, WALL), Vector3i(-10, 6, WALL + 8), "steel-corrugated", "slab-quarter")

func _store() -> void:
	for x: int in [-6, -3, 1, 4]:                     # shelves, and what is on them
		var goods: String = ["plastic-orange", "fiberglass", "plastic-green", "plastic-violet"][posmod(x, 4)]
		_box(Vector3i(x, 0, 16), Vector3i(x, 0, 18), "steel", "slab-half")
		_box(Vector3i(x, 1, 17), Vector3i(x, 1, 18), goods, "slab-half")
	_box(Vector3i(-6, 0, 13), Vector3i(-4, 0, 13), "steel")
	_stand("telephone", -5, 1, 13)
	_stand("fuel-drum", 4, 0, 13)
	# an awning over the front, on posts
	_box(Vector3i(-7, 3, 9), Vector3i(5, 3, 10), "plastic-orange", "slab-quarter")
	for x: int in [-7, 5]:
		_box(Vector3i(x, 0, 9), Vector3i(x, 2, 9), "steel", "post")

## Where the row gets its fuel: on sulfur concrete, with a lip that keeps in what is spilled.
func _depot() -> void:
	_box(Vector3i(-37, -1, 8), Vector3i(-24, -1, 20), "concrete-sulfur")
	for x: int in [-37, -24]:
		_box(Vector3i(x, 0, 8), Vector3i(x, 0, 20), "concrete-sulfur", "slab-quarter")
	for z: int in [8, 20]:
		_box(Vector3i(-37, 0, z), Vector3i(-24, 0, z), "concrete-sulfur", "slab-quarter")
	_clear(Vector3i(-33, 0, 8), Vector3i(-29, 0, 8))                           # the way in for carts
	_clear(Vector3i(-33, 0, 5), Vector3i(-29, 0, 5))
	for x: int in [-35, -31]:                         # tanks, a pipe out of each
		_box(Vector3i(x, 0, 17), Vector3i(x + 1, 0, 18), "concrete")
		_round(x, 17, 1, 5, "steel-rusted" if x == -35 else "steel")
		_round(x, 17, 4, 4, "plastic-orange")
		_box(Vector3i(x, 6, 17), Vector3i(x + 1, 6, 18), "steel", "slab-quarter")
		for y in 6:
			_stand("ladder", x, y, 19, 2)
	for x in range(-36, -27):
		_stand("pipe-valve" if x in [-34, -30] else "pipe", x, 0, 15, 1)
	for x in range(-28, -25):                         # drums under a roof
		for z: int in [17, 18]:
			_stand("fuel-drum", x, 0, z)
	_stand("fuel-drum", -27, 1, 18)
	for x: int in [-29, -25]:
		for z: int in [16, 19]:
			_box(Vector3i(x, 0, z), Vector3i(x, 2, z), "steel", "post")
	_box(Vector3i(-29, 3, 16), Vector3i(-25, 3, 19), "steel-corrugated", "slab-quarter")
	for x: int in [-36, -26]:
		_stand("fuel-drum", x, 0, 10)

# --- Over the street, and along it --------------------------------------------

## A bridge of steel grating with the pipe that feeds the south side on it.
func _build_bridge() -> void:
	const DECK := 4
	_box(Vector3i(8, DECK, -9), Vector3i(10, DECK, 9), "steel-grating")
	for z: int in [-9, -5, 5, 9]:
		for x: int in [8, 10]:
			_box(Vector3i(x, 0, z), Vector3i(x, DECK - 1, z), "steel", "post")
	_box(Vector3i(8, DECK + 1, -9), Vector3i(8, DECK + 1, 9), "steel-grating", "panel", 8)
	for z in range(-6, 7):
		_stand("pipe", 10, DECK + 1, z, 0)
	for side: int in [-1, 1]:
		_box(Vector3i(10, DECK, 7 * side), Vector3i(10, DECK + 1, 7 * side), "steel")
		_box(Vector3i(10, 0, 7 * side), Vector3i(10, DECK - 1, 7 * side), "steel-rusted", "octagon-half")
		for i in 5:
			_box(Vector3i(11 + i, DECK - i, 8 * side), Vector3i(11 + i, DECK - i, 9 * side), "steel", "stairs-4", MapGenerator.RISE_W)
		for z: int in [8, 9]:
			_box(Vector3i(12, 0, z * side), Vector3i(12, DECK - 2, z * side), "steel", "post")

func _furnish_street() -> void:
	for side: int in [-1, 1]:                         # lamps on arms over the curb
		for x: int in [-35, -22, -10, 2, 14, 26, 36]:
			_box(Vector3i(x, 0, 6 * side), Vector3i(x, 2, 6 * side), "steel", "post")
			_box(Vector3i(x, 3, 5 * side), Vector3i(x, 3, 6 * side), "steel", "slab-quarter")
			_stand("kerosene-lamp-hang", x, 2, 5 * side)
	_stand("car", -20, 0, -3, 1)
	_stand("car", 24, 0, 2, 3)
	_stand("car", 34, 0, -3, 1)
