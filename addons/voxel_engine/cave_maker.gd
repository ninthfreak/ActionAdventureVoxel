class_name CaveMaker
extends RefCounted
## A natural cave for MapGenerator (docs/mines-and-caves.md, "The method"): chambers, winding
## ways between them, one loop, a pool, and a way in that begins open to the sky. It is drawn
## like a map: one floor and one roof for each column, never over itself, so that all of it can
## be seen in Explore, and nowhere steeper than 1 m in 3, so that all of it can be walked. First
## choose(), while the ground is bare and the mine has its place; then dig().

const TRIES := 150                                    ## with a pool, in the first half of them
const MOUTHS := 4000
const SLOPE := 1.0 / 3.0
const ROOF := 3                                       ## the least height
const OVER := 3                                       ## rock left over a roof, but at the way in
const FROM_WATER := 10
const FROM_EDGE := 7                                  ## the mouth, of the map
const TO_FIRST := 30                                  ## places tried for the first chamber
const BY: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

## Where it went, for who asks.
var mouth := Vector2i.ZERO                            ## the column where the way in begins, on the ground
var floors := {}                                      ## column -> the height of the feet there
var roofs := {}                                       ## column -> how high it is
var ramps := {}                                       ## column -> the way its ramp goes up
var pool := {}                                        ## columns with water for a floor
var approach: Array[Vector2i] = []                    ## from the mouth to the middle of the map, on the ground
var chambers: Array = []                              ## each [middle, radius, height of the floor]

var _g: MapGenerator
var _rng := RandomNumberGenerator.new()
var _edge := FastNoiseLite.new()
var _bend := FastNoiseLite.new()
var _out := 0                                         ## how far from the middle of the map it goes
var _kept := {}                                       ## columns that are the mine's
var _in := {}                                         ## columns of the way in: they may be open to the sky
var _of := {}                                         ## column -> [its chamber, how far out in it: 1 is the edge]

func _init(generator: MapGenerator) -> void:
	_g = generator
	_rng.seed = _g.p.world_seed + 6                   # its own: the rest is the same with caves or without
	_edge.seed = _g.p.world_seed + 7
	_edge.frequency = 0.06
	_bend.seed = _g.p.world_seed + 8
	_bend.frequency = 0.045
	_out = _g.half - _g.half / 5

# --- Where --------------------------------------------------------------------

## False if no place was found.
func choose() -> bool:
	if _g.mine:
		_kept = _g.mine.columns(5)
	var walk := _g.foot_ways()
	var under := _grid(false)
	var from_top := _grid(true)
	var tries := 0
	var far := _g.half - FROM_EDGE
	var found := []                                   # near the middle, or the town, first: it is to be found
	for i in MOUTHS:
		var at := Vector2i(_rng.randi_range(-far, far), _rng.randi_range(-far, far))
		if _is_mouth(at) and not walk.is_point_solid(at):
			found.append([Vector2(at).length() + _rng.randf() * 12.0, at])
	found.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for one: Array in found:
		mouth = one[1]
		approach = walk.get_id_path(mouth, Vector2i.ZERO)
		if approach.is_empty():
			continue
		tries += 1
		if _lay_out(under, from_top) and (pool or tries > TRIES / 2):
			_keep_clear()
			return true
		if tries == TRIES:
			break
	return false

## The ground: the lowest of a lake's or a river's bed, where there is one.
func _ground(c: Vector2i) -> int:
	var h := _g._get_h(c.x, c.y)
	return h if h >= 0 else h - 5

func _is_mouth(at: Vector2i) -> bool:
	var h := _g._get_h(at.x, at.y)
	if h < 0 or not _g.p.town_enabled and maxi(absi(at.x), absi(at.y)) < 14:
		return false
	for x in range(-3, 4):
		for z in range(-3, 4):
			var c := at + Vector2i(x, z)
			if _g._get_h(c.x, c.y) != h or _kept.has(c) or not _is_wild(c):
				return false
	for x in range(-FROM_WATER, FROM_WATER + 1, 2):
		for z in range(-FROM_WATER, FROM_WATER + 1, 2):
			if _g._get_h(at.x + x, at.y + z) < 0:
				return false
	return true

## Whether the way in may be open to the sky here.
func _may_open(c: Vector2i) -> bool:
	return _is_wild(c) and _g._get_h(c.x, c.y) >= 0

## Neither the town's nor a road.
func _is_wild(c: Vector2i) -> bool:
	return not (_g.p.town_enabled and maxi(absi(c.x), absi(c.y)) <= _g.p.town_half_extent + 3) and not _g.is_road(c)

## Where a way can go, and at what cost: noise, so that it winds. The way in, `from_top`, goes
## under the town, the roads and the water only when it has to: it has to be deep there.
func _grid(from_top: bool) -> AStarGrid2D:
	var grid := AStarGrid2D.new()
	var out := _g.half - FROM_EDGE if from_top else _out
	grid.region = Rect2i(-out, -out, out * 2 + 1, out * 2 + 1)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()
	for z in range(-out, out + 1):
		for x in range(-out, out + 1):
			var c := Vector2i(x, z)
			grid.set_point_weight_scale(c, 1.0 + 27.0 * absf(_bend.get_noise_2dv(c)))
			if _kept.has(c):
				grid.set_point_solid(c)
			elif from_top and not _may_open(c):
				grid.set_point_weight_scale(c, 12.0)
	return grid

func _keep_clear() -> void:
	_g._mark_area(mouth.x, mouth.y, 9)
	for c: Vector2i in floors:
		if _is_open(c):
			_g._mark_area(c.x, c.y, 3)

## Whether there is nothing over this column but the sky.
func _is_open(c: Vector2i) -> bool:
	return _in.has(c) and floors[c] + roofs[c] > _ground(c) - 2

# --- One try ------------------------------------------------------------------

func _lay_out(under: AStarGrid2D, from_top: AStarGrid2D) -> bool:
	floors = {}
	roofs = {}
	ramps = {}
	pool = {}
	chambers = []
	_in = {}
	_of = {}
	var h := _g._get_h(mouth.x, mouth.y)
	# the first chamber as far off as the way down to it needs, the others around it
	var small := _g.half <= 48
	var radius := _rng.randf_range(5, 7) if small else _rng.randf_range(6, 9)
	var middle := mouth
	for i in TO_FIRST:
		middle = mouth + Vector2i(Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(30, 46))
		if _has_room(middle, radius):
			break
	if not _has_room(middle, radius):
		return false
	var way_in := from_top.get_id_path(mouth, middle)
	if way_in.is_empty():
		return false
	var deep := h - mini(int((way_in.size() - radius) * SLOPE), h + 15)
	if deep > _ground(middle) - 9:
		return false
	chambers.append([middle, radius, float(deep)])
	var many := 4 if small else 6 if _g.half <= 80 else 8
	for i in 300:
		if chambers.size() == many:
			break
		radius = _rng.randf_range(5, 9) if small else _rng.randf_range(6, 12)
		var beside: Array = chambers[_rng.randi_range(0, chambers.size() - 1)]
		middle = beside[0] + Vector2i(Vector2.from_angle(_rng.randf() * TAU) * (beside[1] + radius + _rng.randf_range(8, 26)))
		if _has_room(middle, radius) and chambers.all(func(other: Array) -> bool:
				return Vector2(other[0] - middle).length() > other[1] + radius + 6):
			chambers.append([middle, radius, 0.0])
	if chambers.size() < 3:
		return false
	var ways := _join(under)
	if ways.is_empty():
		return false
	for i in chambers.size():
		_draw_chamber(i)
	_draw_way(way_in, float(h), chambers[0][2])
	for c: Vector2i in floors:
		if not _of.has(c):
			_in[c] = true
	for one: Array in ways:
		_draw_way(one[0], chambers[one[1]][2], chambers[one[2]][2])
	_even_out(float(h))
	if not _is_under_ground():
		return false
	_lay_ramps()
	var walked := _walk()
	if walked.size() < floors.size() * 0.97 or chambers.any(func(one: Array) -> bool: return not walked.has(one[0])):
		return false
	for c: Vector2i in floors.keys():
		if not walked.has(c):
			floors.erase(c)
	_lay_pool()
	return true

func _has_room(middle: Vector2i, radius: float) -> bool:
	var far := ceili(radius * 1.3)
	if maxi(absi(middle.x), absi(middle.y)) + far > _out:
		return false
	for x in range(-far, far + 1, 2):
		for z in range(-far, far + 1, 2):
			if _kept.has(middle + Vector2i(x, z)):
				return false
	return true

## Each chamber to the nearest that is joined, a bit deeper than that, and one join more, for a
## loop. Gives [the way, from which chamber, to which]; none if one cannot be got to.
func _join(grid: AStarGrid2D) -> Array:
	var out := []
	var pairs := []
	var joined: Array[int] = [0]
	while joined.size() < chambers.size():
		var best := [INF, 0, 0]
		for a in joined:
			for b in chambers.size():
				var far := Vector2(chambers[a][0] - chambers[b][0]).length()
				if not b in joined and far < best[0]:
					best = [far, a, b]
		var line := grid.get_id_path(chambers[best[1]][0], chambers[best[2]][0])
		if line.is_empty():
			return []
		var down := mini(_rng.randi_range(2, 6), int((line.size() - chambers[best[1]][1] - chambers[best[2]][1]) * SLOPE))
		chambers[best[2]][2] = chambers[best[1]][2] - maxi(down, 0)
		joined.append(best[2])
		pairs.append([best[1], best[2]])
		out.append([line, best[1], best[2]])
	var more := [INF, 0, 0]
	for a in chambers.size():
		for b in range(a + 1, chambers.size()):
			var far: float = Vector2(chambers[a][0] - chambers[b][0]).length() + absf(chambers[a][2] - chambers[b][2]) * 3.0
			if not [a, b] in pairs and not [b, a] in pairs and far < more[0]:
				more = [far, a, b]
	if more[0] < INF:
		var line := grid.get_id_path(chambers[more[1]][0], chambers[more[2]][0])
		if line:
			out.append([line, more[1], more[2]])
	return out

func _draw_chamber(i: int) -> void:
	var middle: Vector2i = chambers[i][0]
	var radius: float = chambers[i][1]
	var level: bool = chambers.all(func(other: Array) -> bool: return other[2] >= chambers[i][2])     # for the pool
	var far := ceili(radius * 1.4)
	for x in range(-far, far + 1):
		for z in range(-far, far + 1):
			var c := middle + Vector2i(x, z)
			var off := Vector2(x, z).length() / (radius * (1.0 + 0.55 * _edge.get_noise_2dv(c)))
			if off < 1.0 and not floors.has(c) and not _kept.has(c):
				floors[c] = chambers[i][2] + (0.0 if level else _bend.get_noise_2dv(c * 2) * 2.0)
				roofs[c] = maxi(ROOF, roundi(ROOF + (1.0 - off * off) * radius * 0.65 + _edge.get_noise_2dv(c * 3) * 1.5))
				_of[c] = [i, off]

func _draw_way(line: Array[Vector2i], from: float, to: float) -> void:
	var its := line.filter(func(c: Vector2i) -> bool: return not _of.has(c))
	for i in its.size():
		var wide := 1.6 + absf(_edge.get_noise_2dv(its[i] * 2)) * 2.5
		var far := ceili(wide)
		for x in range(-far, far + 1):
			for z in range(-far, far + 1):
				var c: Vector2i = its[i] + Vector2i(x, z)
				var off := Vector2(x, z).length()
				if off > wide or _of.has(c) or _kept.has(c) or _in.has(c):
					continue
				if not floors.has(c) or off < 1.0:
					floors[c] = lerpf(from, to, (i + 1.0) / (its.size() + 1.0))
				roofs[c] = maxi(roofs.get(c, 0), ROOF + roundi(absf(_edge.get_noise_2dv(c)) * 3.0))

## Gentle all over, from the mouth down: what is steeper is raised. Then in whole blocks.
func _even_out(top: float) -> void:
	for i in 6:
		var was := floors.duplicate()
		for c: Vector2i in was:
			var sum: float = was[c] * 2.0
			var many := 2.0
			for by in BY:
				if was.has(c + by):
					sum += was[c + by]
					many += 1.0
			floors[c] = minf(sum / many, top)
	for c: Vector2i in floors:
		if Vector2(c - mouth).length() < 2.5:
			floors[c] = top
	var next := floors.keys()
	next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return floors[a] > floors[b])
	while next:
		var again := {}
		for c: Vector2i in next:
			for by in BY:
				if floors.has(c + by) and floors[c + by] < floors[c] - SLOPE - 0.001:
					floors[c + by] = floors[c] - SLOPE
					again[c + by] = true
		next = again.keys()
	for c: Vector2i in floors:
		floors[c] = roundi(floors[c])

## Whether it leaves rock enough over itself, but for the way in, that comes up through it; roofs
## that are too high are made lower.
func _is_under_ground() -> bool:
	for c: Vector2i in floors:
		var ground := _ground(c)
		if _in.has(c):
			if floors[c] > ground:
				return false
			if BY.any(func(by: Vector2i) -> bool: return not _may_open(c + by * 2)):
				roofs[c] = mini(roofs[c], ground - OVER - floors[c])
				if roofs[c] < ROOF:
					return false
		elif floors[c] + ROOF + OVER > ground:
			return false
		else:
			roofs[c] = mini(roofs[c], ground - OVER - floors[c])
	return true

# --- On foot ------------------------------------------------------------------

## Whether one walks from a column to the one beside it, and back: level, or by a ramp's ends.
func _goes(c: Vector2i, by: Vector2i) -> bool:
	var to := c + by
	if not floors.has(to) or pool.has(to):
		return false
	var here: Variant = ramps.get(c)
	var there: Variant = ramps.get(to)
	match floors[to] - floors[c]:
		1: return here == by and (there == null or there == by)
		-1: return there == -by and (here == null or here == -by)
		0: return (here == null or here == -by or here == there) and (there == null or there == by or there == here)
	return false

## All that is walked to from the mouth; with `seen`, on from `next`.
func _walk(seen := {}, next: Array[Vector2i] = []) -> Dictionary:
	if seen.is_empty():
		seen[mouth] = true
		next = [mouth]
	while next:
		var c: Vector2i = next.pop_back()
		for by in BY:
			if not seen.has(c + by) and _goes(c, by):
				seen[c + by] = true
				next.append(c + by)
	return seen

## A ramp, two wide where it can be, for each place that is not walked to yet.
func _lay_ramps() -> void:
	var steps := []                                   # [the low side of a step a ramp fits at, the way up, how good]
	for c: Vector2i in floors:
		for by in BY:
			if not _fits(c, by):
				continue
			var good := 0
			for side: Vector2i in [Vector2i(by.y, by.x), -Vector2i(by.y, by.x)]:
				good += 2 * int(_fits(c + side, by)) + int(floors.get(c + side) == floors[c])
			steps.append([c, by, good])
	var seen := _walk()
	while seen.size() < floors.size():
		var best := []
		for one: Array in steps:
			if seen.has(one[0]) != seen.has(one[0] + one[1]) and (best.is_empty() or one[2] > best[2]) and _is_clear(one[0], one[1]):
				best = one
		if best.is_empty():
			break
		var c: Vector2i = best[0]
		ramps[c] = best[1]
		for side: Vector2i in [Vector2i(best[1].y, best[1].x), -Vector2i(best[1].y, best[1].x)]:
			if _fits(c + side, best[1]) and _is_clear(c + side, best[1]):
				ramps[c + side] = best[1]
				break
		seen = _walk()                                # all again: a ramp's side may shut what was open

func _fits(c: Vector2i, by: Vector2i) -> bool:
	return floors.has(c) and floors.get(c + by) == floors[c] + 1 and floors.get(c - by) == floors[c]

func _is_clear(c: Vector2i, by: Vector2i) -> bool:
	return not ramps.has(c) and not ramps.has(c + by) and not ramps.has(c - by)

## Water in the middle of the lowest chamber that has a level place for it, with a way around.
func _lay_pool() -> void:
	var by_depth := range(chambers.size())
	by_depth.sort_custom(func(a: int, b: int) -> bool: return chambers[a][2] < chambers[b][2])
	for i: int in by_depth:
		var levels := {}
		for c: Vector2i in floors:
			if _of.has(c) and _of[c][0] == i and _of[c][1] < 0.62 and not ramps.has(c) \
					and BY.all(func(by: Vector2i) -> bool: return floors.get(c + by) == floors[c] and not ramps.has(c + by)):
				levels.get_or_add(floors[c], []).append(c)
		for level: int in levels:
			if levels[level].size() > maxi(11, pool.size()):
				pool = {}
				for c: Vector2i in levels[level]:
					pool[c] = true
		if pool:
			if _walk().size() == floors.size() - pool.size():
				return
			pool = {}

# --- Digging ------------------------------------------------------------------

## Boulders around the mouth, up to three high, to know it by from afar: beside the way in and
## the way to it, never on them.
func _lay_boulders(world: Node) -> void:
	var clear := {}
	for c: Vector2i in floors.keys().filter(_is_open) + approach.slice(0, 14):
		for x in range(-1, 2):
			for z in range(-1, 2):
				clear[c + Vector2i(x, z)] = true
	var stone := Blocks.of("cube", "stone")
	var turn := _rng.randf() * TAU
	for i in 9:
		var middle := Vector2(mouth) + Vector2.from_angle(turn + i * TAU / 9.0) * _rng.randf_range(4.5, 6.5)
		var size := Vector3(_rng.randf_range(1.2, 2.0), _rng.randf_range(1.6, 3.2), _rng.randf_range(1.2, 2.0))
		for x in range(-2, 3):
			for z in range(-2, 3):
				var c := Vector2i(middle.round()) + Vector2i(x, z)
				var h := _g._get_h(c.x, c.y)
				if clear.has(c) or h < 0 or _kept.has(c) or not _is_wild(c):
					continue
				for y in 3:
					if Vector3(x / size.x, y / size.y, z / size.z).length() < 1.0:
						world.set_block_no_rebuild(c.x, h + y, c.y, stone)

## In a world that has its rock.
func dig(world: Node) -> void:
	_lay_boulders(world)
	var soil := FastNoiseLite.new()
	soil.seed = _g.p.world_seed + 9
	soil.frequency = 0.09
	var stone := Blocks.of("cube", "stone")
	var gravel := Blocks.of("cube", "gravel")
	var dirt := Blocks.of("cube", "dirt")
	var water := Blocks.of("cube", "water")
	for c: Vector2i in floors:
		var y: int = floors[c]
		var open := _is_open(c)
		var ground := _ground(c)
		for up in range(y, ground if open else y + roofs[c]):
			world.set_block_no_rebuild(c.x, up, c.y, Blocks.AIR)
		var what := soil.get_noise_2dv(c)
		if pool.has(c):
			world.set_block_no_rebuild(c.x, y - 1, c.y, water)
			world.set_block_no_rebuild(c.x, y - 2, c.y, gravel)
		elif y < ground:
			world.set_block_no_rebuild(c.x, y - 1, c.y, gravel if what > 0.18 else dirt if open or what < -0.22 else stone)
		if ramps.has(c):
			var rises: Array[int] = [MapGenerator.RISE_W, MapGenerator.RISE_E, MapGenerator.RISE_N, MapGenerator.RISE_S]
			world.set_block_no_rebuild(c.x, y, c.y, Blocks.of("ramp", "dirt" if open else "stone"), rises[BY.find(ramps[c])])
