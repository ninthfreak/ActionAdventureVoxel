class_name MineMaker
extends RefCounted
## A mine for MapGenerator (docs/mines-and-caves.md): a timber shed over stairs down, one to
## three levels of a main tunnel with others off it, rooms and ore, torches as far as the first
## main tunnel's beginning and dark beyond, and a gravel path to a road, or to the middle of a
## map without one. It is dug by the steps Claude digs with (MapEdit). First choose(), while the
## ground is bare; then dig().

const DEEP := -12                                     ## the floor of the first level
const APART := 12                                     ## and how much deeper each next one is
const ROOM := 3                                       ## a room goes so far each way from its middle
const LAYOUTS := 60                                   ## tries
const TRIES := 600
const FROM_WATER := 12
const LEVEL := 2                                      ## the way is level this far at both ends of the stairs (MapEdit's)
const LIT := 15                                       ## how far down the main tunnel the torches go

## Where a mine went, for who asks.
var start := Vector3i.ZERO                            ## the doorway, where the feet are
var way := Vector3i.ZERO                              ## the way in
var tunnels: Array = []                               ## each [from, to]; of a level, the main one's parts first
var stairs: Array = []                                ## for each level [from, to], the first from the doorway
var loops: Array = []                                 ## those of the tunnels that join two others
var rooms: Array = []                                 ## the middles of their floors
var levels := 1                                       ## how many it was to have

var _g: MapGenerator
var _from_edge := 0                                   ## or the outside of the map is in view down there
var _rng := RandomNumberGenerator.new()
var _mains: Array = []                                ## for each level, how many parts its main tunnel has
var _covered := 0                                     ## how far in the ground closes over the stairs
var _path: Array[Vector2i] = []

func _init(generator: MapGenerator) -> void:
	_g = generator
	_from_edge = _g.half / 5
	_rng.seed = _g.p.world_seed + 4                   # its own: the town is the same with a mine or without

# --- Where --------------------------------------------------------------------

## Find a place, and keep it and the path to it clear. False if there is none.
func choose() -> bool:
	var found := []
	var out := _g.half - _from_edge
	for i in TRIES:
		var at := Vector2i(_rng.randi_range(-out, out), _rng.randi_range(-out, out))
		var turn: Vector3i = [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK][_rng.randi_range(0, 3)]
		var good := _worth(at, turn)
		if good > -INF:
			found.append([good, at, turn])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var grid := _ways()
	for one: Array in found.slice(0, 40):
		var at: Vector2i = one[1]
		way = one[2]
		start = Vector3i(at.x, _g._get_h(at.x, at.y), at.y)
		_covered = _covered_from(at, way)
		_path = _path_to(grid)
		if _path:
			_keep_clear()
			return true
	return false

func _column(at: Vector2i, turn: Vector3i, along: int, side: int) -> Vector2i:
	return at + Vector2i(turn.x, turn.z) * along + Vector2i(-turn.z, turn.x) * side

## How good a place is for the doorway: into a hillside, and not far off. -INF: it cannot be there.
func _worth(at: Vector2i, turn: Vector3i) -> float:
	var h := _g._get_h(at.x, at.y)
	var stairs := h - DEEP + 2 * LEVEL
	var end := _column(at, turn, stairs + 24, 0)
	var out := _g.half - _from_edge
	if absi(end.x) > out or absi(end.y) > out or not _g.p.town_enabled and maxi(absi(at.x), absi(at.y)) < 16:
		return -INF
	for along in range(-3, 13):
		for side in range(-3, 4):
			var c := _column(at, turn, along, side)
			var its := _g._get_h(c.x, c.y)
			if _g.p.town_enabled and maxi(absi(c.x), absi(c.y)) <= _g.p.town_half_extent + 2 or _is_road(c):
				return -INF
			if its != h and along < 3 or its < h:
				return -INF
	for x in range(-FROM_WATER, FROM_WATER + 1, 2):
		for z in range(-FROM_WATER, FROM_WATER + 1, 2):
			if _g._get_h(at.x + x, at.y + z) < 0:
				return -INF
	for along in range(FROM_WATER, stairs):
		for side in [-3, 0, 3]:
			var c := _column(at, turn, along, side)
			if _g._get_h(c.x, c.y) < 0:
				return -INF
	if _covered_from(at, turn) > 8:
		return -INF
	var inside := _column(at, turn, 7, 0)
	var rise := mini(_g._get_h(inside.x, inside.y) - h, 4)
	var faces := Vector2(turn.x, turn.z).dot(Vector2(at).normalized())      # 1: the doorway is seen from the middle
	return rise * 10.0 + faces * 20.0 - 0.4 * Vector2(at).length() + _rng.randf() * 8.0

## The first meter from which on there are two blocks of ground or more over the stairs.
func _covered_from(at: Vector2i, turn: Vector3i) -> int:
	var h := _g._get_h(at.x, at.y)
	var out := 0
	for along in range(0, h - DEEP + 2 * LEVEL):
		var top := h - maxi(along - LEVEL, 0) + 3 if along >= LEVEL else h + 2
		for side in range(-2, 3):
			var c := _column(at, turn, along, side)
			if _g._get_h(c.x, c.y) - 1 - top < 2:
				out = along + 1
	return out

func _is_road(c: Vector2i) -> bool:
	return _g._in_bounds(c.x, c.y) and _g._tops[_g._idx(c.x, c.y)] in [Blocks.of("cube", "gravel"), Blocks.of("cube", "stone-block"),
		Blocks.of("cube", "asphalt"), Blocks.of("cube", "concrete")]

# --- The path -----------------------------------------------------------------

## Where a path can go: not in water, not where it is steep, in town only on the roads.
func _ways() -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-_g.half, -_g.half, _g.half * 2, _g.half * 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for z in range(-_g.half, _g.half):
		for x in range(-_g.half, _g.half):
			var c := Vector2i(x, z)
			var h := _g._get_h(x, z)
			var town := _g.p.town_enabled and maxi(absi(x), absi(z)) <= _g.p.town_half_extent
			var steps := 0
			var steep := false
			for by: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other := absi(_g._get_h(x + by.x, z + by.y) - h) if _g._in_bounds(x + by.x, z + by.y) else 0
				steps += int(other > 0)
				steep = steep or other > 1
			var road := _is_road(c)
			grid.set_point_solid(c, h < 0 or steep and not road or town and not road)
			grid.set_point_weight_scale(c, 1.0 if road else 1.5 + steps)
	return grid

## From the doorway to the first road, or to the middle of the map.
func _path_to(grid: AStarGrid2D) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var shed: Array[Vector2i] = []                     # not through it
	for along in range(-1, _covered + 5):
		for side in range(-5, 6):
			if along < 1 and side == 0:
				continue                             # the way out
			var c := _column(Vector2i(start.x, start.z), way, along, side)
			if not grid.is_point_solid(c):
				grid.set_point_solid(c)
				shed.append(c)
	for c in grid.get_id_path(Vector2i(start.x, start.z), Vector2i.ZERO):
		if _is_road(c):
			break
		out.append(c)
	for c in shed:
		grid.set_point_solid(c, false)
	return out

func _keep_clear() -> void:
	for along in range(-3, _covered + 5):
		for side in range(-4, 5):
			_g._occupied[_column(Vector2i(start.x, start.z), way, along, side)] = true
	for c in _path:
		_g._mark_area(c.x, c.y, 2)

## Two blocks wide, with ramps where it goes up.
func _lay_path(world: Node) -> void:
	var gravel := Blocks.of("cube", "gravel")
	var ramp := Blocks.of("ramp", "stone")
	for c in _path:
		for by: Vector2i in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
			var at := c + by
			var h := _g._get_h(at.x, at.y)
			if _g._in_bounds(at.x, at.y) and h >= 0 and not _is_road(at):
				world.set_block_no_rebuild(at.x, h - 1, at.y, gravel)
	for i in _path.size() - 1:
		var step := _path[i + 1] - _path[i]
		var up := _g._get_h(_path[i + 1].x, _path[i + 1].y) - _g._get_h(_path[i].x, _path[i].y)
		if up == 0:
			continue
		var low := _path[i] if up > 0 else _path[i + 1]
		var to := step if up > 0 else -step
		var rot: int = {Vector2i.RIGHT: MapGenerator.RISE_E, Vector2i.UP: MapGenerator.RISE_N,
			Vector2i.LEFT: MapGenerator.RISE_W, Vector2i.DOWN: MapGenerator.RISE_S}[to]
		for by: Vector2i in [Vector2i.ZERO, Vector2i(absi(step.y), absi(step.x))]:
			var at := low + by
			var h := _g._get_h(at.x, at.y)
			if h == _g._get_h(low.x, low.y) and _g._get_h(at.x + to.x, at.y + to.y) == h + 1:
				world.set_block_no_rebuild(at.x, h, at.y, ramp, rot)

# --- Down there ---------------------------------------------------------------

## Dig it, in a world that has its rock. Gives the torches, as VoxelWorld.objects.
func dig(world: Node) -> Dictionary:
	_lay_path(world)
	var foot := start + way * (start.y - DEEP + 2 * LEVEL)           # of the stairs
	foot.y = DEEP
	_lay_out(foot)
	var steps := []
	for level in stairs.size():
		var its := _on_level(level)
		var path := [stairs[level][0], stairs[level][1]] + its.slice(0, _mains[level]).map(func(one: Array) -> Vector3i: return one[1])
		steps.append({"do": "tunnel", "path": path.map(_list), "supports": 4})
		for one: Array in its.slice(_mains[level]):
			steps.append({"do": "tunnel", "path": one.map(_list), "supports": 4})
	for middle: Vector3i in rooms:
		steps.append({"do": "box", "from": _list(middle - Vector3i(ROOM, 0, ROOM)), "to": _list(middle + Vector3i(ROOM, 3, ROOM)), "material": "air"})
		for post: Vector3i in [Vector3i(-ROOM, 0, -ROOM), Vector3i(ROOM, 0, -ROOM), Vector3i(-ROOM, 0, ROOM), Vector3i(ROOM, 0, ROOM)]:
			steps.append({"do": "box", "from": _list(middle + post), "to": _list(middle + post + Vector3i.UP * 3), "material": "wood"})
	var edit := MapEdit.new(world)
	var fine := edit.run(steps)
	if fine:
		_put_ore(edit)
		_build_shed(edit)
		fine = edit.run(_torches(foot))
	if not fine:
		push_error("the mine: " + edit.error)
	else:
		for at: Vector3i in edit.cells:
			var put: Vector3i = edit.cells[at]
			world.set_block_no_rebuild(at.x, at.y, at.z, Vector2i(put.x, put.y), put.z)
	var out := edit.objects if fine else {}
	edit.free()
	return out

static func _list(at: Vector3i) -> Array:
	return [at.x, at.y, at.z]

func _on_level(level: int) -> Array:
	return tunnels.filter(func(one: Array) -> bool: return one[0].y == DEEP - level * APART)

## One level on a small map, two on a medium one and three on a large one: the best of some
## tries, as not every one has the room for all its levels, a loop and a room on each.
func _lay_out(foot: Vector3i) -> void:
	levels = 1 if _g.half <= 48 else 2 if _g.half <= 80 else 3
	var best := []
	var most := -1
	for i in LAYOUTS:
		tunnels = []
		stairs = [[start, foot]]
		loops = []
		rooms = []
		_mains = []
		var good := 0
		for level in levels:
			good += 100 + _lay_level(level)
			if level + 1 < levels and not _lay_stairs(level):
				break
		for level in stairs.size():
			good += _lay_rooms(level)
		if good > most:
			most = good
			best = [tunnels, stairs, loops, rooms, _mains]
		if good == levels * 120:
			break
	tunnels = best[0]
	stairs = best[1]
	loops = best[2]
	rooms = best[3]
	_mains = best[4]

## The main tunnel, straight on from the stairs and maybe round a corner, those off it, and
## one between two of them, so that there is another way back. 10 if there was room for that.
func _lay_level(level: int) -> int:
	var foot: Vector3i = stairs[level][1]
	var on_way := _way_of(stairs[level])
	var side := Vector3i(-on_way.z, 0, on_way.x)
	var length := mini(_room(foot, on_way), _rng.randi_range(34, 56) if _g.half > 48 else _rng.randi_range(24, 36))
	var mains := [[foot, foot + on_way * length]]
	var corner: Vector3i = mains[0][1]
	var turn := side * (1 if _rng.randf() < 0.5 else -1)
	if _room(corner, turn) < 16:
		turn = -turn
	var on := mini(_room(corner, turn), _rng.randi_range(16, 34))
	if on >= 12:
		mains.append([corner, corner + turn * on])
	tunnels.append_array(mains)
	_mains.append(mains.size())
	var off := []                                     # [the part it goes off, the way it goes, itself]
	for part: Array in mains:
		var along := _way_of(part)
		var hand := Vector3i(-along.z, 0, along.x) * (1 if _rng.randf() < 0.5 else -1)
		var at := _rng.randi_range(7, 11)
		while at < _length(part) - 9:
			var from: Vector3i = part[0] + along * at
			var to_side := hand if _rng.randf() < 0.65 else -hand
			for each: Vector3i in [to_side, -to_side]:
				var reach := mini(_room(from, each), _rng.randi_range(9, 24))
				while reach >= 8 and not _is_free([from + each * 3, from + each * reach], 1, [part]):
					reach -= 4
				if reach >= 8:
					tunnels.append([from, from + each * reach])
					off.append([part, each, tunnels[-1]])
					break
			at += _rng.randi_range(8, 14)
	for i in off.size():
		for k in range(i + 1, off.size()):
			if off[i][0] != off[k][0] or off[i][1] != off[k][1]:
				continue
			var far := mini(_length(off[i][2]), _length(off[k][2]))
			var link := [off[i][2][0] + off[i][1] * far, off[k][2][0] + off[k][1] * far]
			if _is_free(link, 1, [off[i][2], off[k][2]]):
				tunnels.append(link)
				loops.append(link)
				return 10
	return 0

## Down to the next level from the end of a tunnel, on or to a side. False if none has the room.
func _lay_stairs(level: int) -> bool:
	var found := []
	for one: Array in _on_level(level):
		var along := _way_of(one)
		for each: Vector3i in [along, Vector3i(-along.z, 0, along.x), Vector3i(along.z, 0, -along.x)]:
			var foot: Vector3i = one[1] + each * (APART + 2 * LEVEL)
			if not one in loops and _room(foot, each) >= 24 and not _goes_on(one) and _is_free([one[1] + each * 3, foot], 1, [one]):
				found.append([one[1], foot + Vector3i.DOWN * APART])
	if found.is_empty():
		return false
	stairs.append(found[_rng.randi_range(0, found.size() - 1)])
	return true

## Dug-out rooms at one or two ends. 10 if there is one.
func _lay_rooms(level: int) -> int:
	var ends := _on_level(level).filter(func(one: Array) -> bool: return not one in loops and not _goes_on(one))
	var many := 0
	while ends and many < 2:
		var one: Array = ends.pop_at(_rng.randi_range(0, ends.size() - 1))
		if _is_free([one[1], one[1]], ROOM, [one]):
			rooms.append(one[1])
			many += 1
	return mini(many, 1) * 10

## Whether something else goes on from the end of a tunnel.
func _goes_on(one: Array) -> bool:
	return (tunnels + stairs + loops).any(func(other: Array) -> bool: return other != one and one[1] in other)

static func _way_of(one: Array) -> Vector3i:
	var by: Vector3i = one[1] - one[0]
	return Vector3i(signi(by.x), 0, signi(by.z))

static func _length(one: Array) -> int:
	var by: Vector3i = (one[1] - one[0]).abs()
	return by.x + by.z

## How far one can go that way before the edge of the map.
func _room(from: Vector3i, along: Vector3i) -> int:
	var out := _g.half - _from_edge
	return out - (from.x * along.x + from.z * along.z)

## Whether something so much wider than its line to each side keeps from all else on its level,
## but for what it belongs to.
func _is_free(line: Array, wider: int, but: Array) -> bool:
	var y: int = line[0].y
	var its := _area(line, wider)
	for other: Array in tunnels + stairs:
		if (other[0].y == y or other[1].y == y) and not other in but and its.intersects(_area(other, 4)):
			return false
	return rooms.all(func(at: Vector3i) -> bool: return at.y != y or not its.intersects(_area([at, at], ROOM + 3)))

static func _area(one: Array, wider: int) -> Rect2i:
	var from := Vector2i(one[0].x, one[0].z)
	var to := Vector2i(one[1].x, one[1].z)
	return Rect2i(from.min(to), (to - from).abs() + Vector2i.ONE).grow(wider)

## Ore in the rock that is laid bare: much in the rooms, a little in the tunnels. It is only to
## be looked at (owner, 2026-12-30: "just decoration for mines"): nothing is ever mined.
func _put_ore(edit: MapEdit) -> void:
	var stone := Blocks.of("cube", "stone")
	var veins := FastNoiseLite.new()
	veins.seed = _g.p.world_seed + 5
	veins.frequency = 0.16
	var kinds := [["coal", "iron"], ["iron", "copper"], ["copper", "gold"]]
	if levels == 2:
		kinds.remove_at(1)
	for at: Vector3i in edit.cells.keys():
		if at.y > DEEP + 3 or edit.cells[at] != Vector3i.ZERO:
			continue
		var level := mini(ceili((DEEP - at.y) / float(APART)), levels - 1)
		var in_room := rooms.any(func(middle: Vector3i) -> bool:
			return middle.y <= at.y and at.y < middle.y + 4 and maxi(absi(at.x - middle.x), absi(at.z - middle.z)) <= ROOM)
		for by: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			var rock := at + by
			if edit.cells.has(rock) or edit.get_block(rock.x, rock.y, rock.z) != stone:
				continue
			var much := veins.get_noise_3dv(rock)
			if absf(much) > (0.12 if in_room else 0.42):
				var ore := Blocks.of("cube", "stone-flecked-" + kinds[level][int(much > 0)])
				edit.cells[rock] = Vector3i(ore.x, ore.y, 0)

## Planks and a pitched roof over the stairs, as far as the ground does not cover them. Where
## a hill does already, there is nothing of it.
func _build_shed(edit: MapEdit) -> void:
	var side := Vector3i(-way.z, 0, way.x)
	var back := maxi(_covered, 2)
	var plank := Blocks.of("cube", "oak-plank")
	var post := Blocks.of("cube", "wood")
	var along_x := way.x != 0
	var put := func(at: Vector3i, block: Vector2i, rot: int = 0) -> void:
		if not edit.cells.has(at) and edit.get_block(at.x, at.y, at.z) == Blocks.AIR:
			edit.set_block_no_rebuild(at.x, at.y, at.z, block, rot)
	for along in back + 1:
		for s in range(-2, 3):
			var foot := start + way * along + side * s
			if absi(s) == 2 or along == back:
				for up in 3:
					put.call(foot + Vector3i.UP * up, post if absi(s) == 2 and along in [0, back] else plank)
			var high := 5 - absi(s)                    # 3 at the walls, 5 at the ridge
			if along in [0, back]:
				for up in range(3, high):
					put.call(foot + Vector3i.UP * up, plank)
			if s == 0:
				put.call(foot + Vector3i.UP * high, Blocks.of("gable", "slate"), 1 if along_x else 0)
			else:
				var in_ward: Vector3i = -side * signi(s)
				put.call(foot + Vector3i.UP * high, Blocks.of("ramp", "slate"),
					[MapGenerator.RISE_E, MapGenerator.RISE_N, MapGenerator.RISE_W, MapGenerator.RISE_S][
						[Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.LEFT, Vector3i.BACK].find(in_ward)])

## One on each side of the doorway, then on alternate walls every 5 or 6 m.
func _torches(foot: Vector3i) -> Array:
	var side := Vector3i(-way.z, 0, way.x)
	var names := {Vector3i.RIGHT: "east", Vector3i.FORWARD: "north", Vector3i.LEFT: "west", Vector3i.BACK: "south"}
	var out := []
	for s in [-2, 2]:
		out.append({"do": "object", "object": "torch", "on": "wall", "at": _list(start - way + side * s + Vector3i.UP), "faces": names[-way]})
	var long := (foot.x - start.x) * way.x + (foot.z - start.z) * way.z
	var hand := 1
	for each in range(6, long + LIT, 6):
		for shift in 4:                              # past where a tunnel goes off
			var along := each + shift
			var side_of := 0
			for h in [hand, -hand]:
				if side_of == 0 and (along < long or not _is_open(start + way * along + side * h * 2)):
					side_of = h
			if side_of == 0:
				continue
			var at := start + way * along + side * side_of
			at.y = start.y - clampi(along - LEVEL, 0, start.y - DEEP) + 2 if along < long else DEEP + 1
			out.append({"do": "object", "object": "torch", "on": "wall", "at": _list(at), "faces": names[-side * side_of]})
			hand = -side_of
			break
	return out

## Whether another tunnel than the first is dug here, on the first level.
func _is_open(at: Vector3i) -> bool:
	return _on_level(0).slice(1).any(func(one: Array) -> bool: return _area(one, 1).has_point(Vector2i(at.x, at.z)))
