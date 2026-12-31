class_name MapGenerator
extends RefCounted
## Procedurally builds a world from a MapGenParams: rolling terrain with snow caps and
## muddy banks, a lake and river, a road-grid town with varied masonry
## buildings (real gable roofs, south-facing doors), a plaza with a fountain,
## proper multi-block trees, and scattered ore boulders.
##
## Rotation semantics (Basis(UP, rot * PI/2) applied to the mesh):
##   ramps/stairs rise toward: rot 0 = +X (east), 1 = -Z (north),
##                             2 = -X (west),     3 = +Z (south)
##   gable ridge runs:         rot 0 = along Z,   1 = along X
## South is +Z (screen-down at the default camera).

const GEN_VERSION := 7

const RISE_E := 0
const RISE_N := 1
const RISE_W := 2
const RISE_S := 3

## Building styles, each part a shape and a material. A style with no "window" leaves
## them open; one with no "ramp" always has a flat roof.
const WALL_SETS := [
	{"wall": ["cube", "brick"], "corner": ["cross", "brick"],
	 "ramp": ["ramp", "slate"], "gable": ["gable", "slate"], "flat_chance": 0.2},
	{"wall": ["cube", "brick-yellow"], "corner": ["cross", "brick-yellow"],
	 "ramp": ["ramp", "slate"], "gable": ["gable", "slate"], "flat_chance": 0.2},
	{"wall": ["cube", "brick-gray"], "corner": ["chamfered", "brick-gray"],
	 "ramp": ["ramp", "slate"], "gable": ["gable", "slate"], "flat_chance": 0.3},
	{"wall": ["cube", "stone-block"], "corner": ["cross", "stone-block"],
	 "ramp": ["ramp", "wood"], "gable": ["gable", "wood"], "flat_chance": 0.15},
	{"wall": ["cube", "concrete-block"], "corner": ["chamfered", "concrete-block"],
	 "ramp": ["ramp", "concrete"], "gable": ["gable", "wood"], "flat_chance": 0.7},
	{"wall": ["cube", "steel-corrugated"], "corner": ["cross", "steel"], "window": ["cube", "steel"],
	 "flat_roof": ["panel", "steel-corrugated"]},
]

var p: MapGenParams
var half: int
var road_lines: Array[int] = []

var _heights: PackedInt32Array
var _tops: Array[Vector2i] = []                      ## the ground's block, by column
var _occupied: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _detail := FastNoiseLite.new()
var _wobble := FastNoiseLite.new()                   ## the river's

var mine: MineMaker                                  ## null: there is none
var caves: CaveMaker                                 ## the same
var _objects := {}
var _foot_ways: AStarGrid2D

## Gives the objects that stand in it, as VoxelWorld.objects.
static func generate(world: Node, params: MapGenParams = null) -> Dictionary:
	var g := MapGenerator.new()
	g.p = params if params else MapGenParams.new()
	g._run(world)
	return g._objects

func _run(world: Node) -> void:
	if p.strip_enabled:
		_objects = StripMaker.build(world)
		world.rebuild_all()
		return
	half = p.world_size / 2
	_rng.seed = p.world_seed
	_detail.seed = p.world_seed + 1
	_detail.frequency = p.detail_frequency
	_wobble.seed = p.world_seed + 2
	_wobble.frequency = 0.03
	_compute_road_lines()
	_build_height_map()
	_carve_river()
	_mark_surfaces()
	_emit_terrain(world)
	_emit_road_ramps(world)
	_choose_under_ground()
	_emit_town(world)
	_mark_area(0, 0, 1)                              # clear, for who begins there
	if p.boulders_enabled:
		_emit_boulders(world)
	_emit_trees(world)
	world.fill_under()
	if p.street_enabled:
		_objects = StreetMaker.build(world, half)
	if mine:
		_objects = mine.dig(world)
	if caves:
		caves.dig(world)
	world.rebuild_all()

## Where the mine and the cave go. On a small map the mine may take the only place for a cave:
## then it has to go elsewhere.
func _choose_under_ground() -> void:
	for i in 5:
		if p.mine_enabled:
			mine = mine if mine else MineMaker.new(self)
			if not mine.choose():
				push_warning("no place for a mine on this map")
				mine = null
		if not p.caves_enabled:
			return
		caves = CaveMaker.new(self)
		if caves.choose():
			return
		caves = null
		if mine == null:
			break
	push_warning("no place for a cave on this map")

## The block a building style has for a part; air if it has none.
func _part(style: Dictionary, part: String) -> Vector2i:
	return Blocks.of(style[part][0], style[part][1]) if style.has(part) else Blocks.AIR

func _compute_road_lines() -> void:
	road_lines.clear()
	if not p.town_enabled or p.road_spacing <= 0:
		return
	var n := (p.town_half_extent - 6) / p.road_spacing
	for i in range(-n, n + 1):
		road_lines.append(i * p.road_spacing)

func _idx(x: int, z: int) -> int:
	return (z + half) * (half * 2) + (x + half)

func _in_bounds(x: int, z: int) -> bool:
	return x >= -half and x < half and z >= -half and z < half

func _get_h(x: int, z: int) -> int:
	if not _in_bounds(x, z):
		return 0
	return _heights[_idx(x, z)]

## Whether this column is paved: a road, a sidewalk or a way.
func is_road(c: Vector2i) -> bool:
	return _in_bounds(c.x, c.y) and _tops[_idx(c.x, c.y)] in [Blocks.of("cube", "gravel"), Blocks.of("cube", "stone-block"),
		Blocks.of("cube", "asphalt"), Blocks.of("cube", "concrete")]

## Where a path can go: not in water, not where it is steep, in town only on the roads.
func foot_ways() -> AStarGrid2D:
	if _foot_ways:
		return _foot_ways
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-half, -half, half * 2, half * 2)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for z in range(-half, half):
		for x in range(-half, half):
			var c := Vector2i(x, z)
			var h := _get_h(x, z)
			var town := p.town_enabled and maxi(absi(x), absi(z)) <= p.town_half_extent
			var steps := 0
			var steep := false
			for by: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var other := absi(_get_h(x + by.x, z + by.y) - h) if _in_bounds(x + by.x, z + by.y) else 0
				steps += int(other > 0)
				steep = steep or other > 1
			var road := is_road(c)
			grid.set_point_solid(c, h < 0 or steep and not road or town and not road)
			grid.set_point_weight_scale(c, 1.0 if road else 1.5 + steps)
	_foot_ways = grid
	return grid

func _build_height_map() -> void:
	var big := FastNoiseLite.new()
	big.seed = p.world_seed
	big.frequency = p.hill_frequency
	big.fractal_octaves = 3

	var size := half * 2
	_heights = PackedInt32Array()
	_heights.resize(size * size)
	_tops.resize(size * size)

	for z in range(-half, half):
		for x in range(-half, half):
			var h := big.get_noise_2d(x, z) * p.hill_amplitude \
				+ _detail.get_noise_2d(x, z) * p.detail_amplitude
			if p.hill_lift > 0.0:
				h = maxf(h + p.hill_lift, 0.0) * _from_shore(x, z)
			if p.town_enabled:
				var town_d := maxf(absf(float(x)), absf(float(z)))
				if town_d < p.town_half_extent:
					h = 0.0
				elif town_d < p.town_half_extent + p.town_blend:
					h = lerpf(0.0, h, (town_d - p.town_half_extent) / float(p.town_blend))
			if p.lake_enabled:
				var lx := (x - p.lake_center.x) / p.lake_radius.x
				var lz := (z - p.lake_center.y) / p.lake_radius.y
				var lake := 1.0 - sqrt(lx * lx + lz * lz)
				if lake > 0.0:
					h = minf(h, -1.0 - 2.0 * lake)
			_heights[_idx(x, z)] = clampi(roundi(h), p.min_height, p.max_height)

## 0 at the water, 1 where the hills are as they are.
func _from_shore(x: int, z: int) -> float:
	const OVER := 9.0                                 # meters
	var out := 1.0
	if p.lake_enabled:
		out = clampf((((Vector2(x, z) - Vector2(p.lake_center)) / p.lake_radius).length() - 1.0) * p.lake_radius.y / OVER, 0.0, 1.0)
	if p.river_enabled:
		out = minf(out, clampf((absi(x - _river_at(z)) - p.river_half_width) / OVER, 0.0, 1.0))
	return out

## The middle of the river, x.
func _river_at(z: int) -> int:
	return roundi(p.river_x + p.river_wander * sin(float(z) * 0.06) + 4.0 * _wobble.get_noise_2d(0.0, float(z)))

func _carve_river() -> void:
	if not p.river_enabled:
		return
	for z in range(-half, half):
		var xc := _river_at(z)
		for dx in range(-p.river_half_width, p.river_half_width + 1):
			var x := xc + dx
			if _in_bounds(x, z):
				_heights[_idx(x, z)] = mini(_get_h(x, z), -1)

func _mark_surfaces() -> void:
	var grass := Blocks.of("cube", "grass")
	var sand := Blocks.of("cube", "sand")
	var mud := Blocks.of("cube", "mud")
	var snow := Blocks.of("cube", "snow")
	var asphalt := Blocks.of("cube", "asphalt")
	var walkway := Blocks.of("cube", "concrete")
	var gravel := Blocks.of("cube", "gravel")
	var stone_block := Blocks.of("cube", "stone-block")
	var water := Blocks.of("cube", "water")

	for z in range(-half, half):
		for x in range(-half, half):
			var i := _idx(x, z)
			var town_d := maxi(absi(x), absi(z))
			var country_road := p.town_enabled and town_d > p.town_half_extent \
				and (absi(x) <= 1 or absi(z) <= 1)
			var causeway := false
			if country_road and _heights[i] < 0:
				_heights[i] = 0  # causeway where a road crosses water
				causeway = true
			var h := _heights[i]
			if h < 0:
				_tops[i] = water
				continue
			var top := grass
			if h >= 5:
				top = snow
			elif h <= 1 and _near_water(x, z, 2):
				top = sand
				if _near_water(x, z, 1) and _detail.get_noise_2d(x * 2.0, z * 2.0) > 0.25:
					top = mud
			if causeway:
				top = stone_block  # reads as a stone bridge deck
			elif country_road:
				top = gravel
			elif p.town_enabled and town_d <= p.town_half_extent:
				var on_road := false
				var on_walk := false
				for line: int in road_lines:
					if absi(x - line) <= 1 or absi(z - line) <= 1:
						on_road = true
					elif absi(x - line) == 2 or absi(z - line) == 2:
						on_walk = true
				if on_road:
					top = asphalt
				elif on_walk:
					top = walkway
			_tops[i] = top

func _near_water(x: int, z: int, dist: int) -> bool:
	for dz in range(-dist, dist + 1):
		for dx in range(-dist, dist + 1):
			if _get_h(x + dx, z + dz) < 0:
				return true
	return false

func _emit_terrain(world: Node) -> void:
	var dirt := Blocks.of("cube", "dirt")
	var water := Blocks.of("cube", "water")
	for z in range(-half, half):
		for x in range(-half, half):
			var h := _get_h(x, z)
			if h < 0:
				# water column: 4-layer dirt bed, water up to one below ground
				for y in range(h - 5, h - 1):
					world.set_block_no_rebuild(x, y, z, dirt)
				for y in range(h - 1, -1):
					world.set_block_no_rebuild(x, y, z, water)
				continue
			# solid column: surface block plus 4 layers of sub-floor, so the
			# band below ground level (floor -1) is fully solid and diggable; the rock
			# under it is VoxelWorld.fill_under's
			for y in range(h - 5, h - 1):
				world.set_block_no_rebuild(x, y, z, dirt)
			world.set_block_no_rebuild(x, h - 1, z, _tops[_idx(x, z)])

## Where a country road steps up a hill, add a stone ramp so it stays walkable.
func _emit_road_ramps(world: Node) -> void:
	if not p.town_enabled:
		return
	var ramp := Blocks.of("ramp", "stone")
	var gravel := Blocks.of("cube", "gravel")
	for z in range(-half, half):
		for x in range(-half, half):
			if _tops[_idx(x, z)] != gravel:
				continue
			var h := _get_h(x, z)
			var on_x_road := absi(x) <= 1
			var rise := -1
			if on_x_road:
				if _get_h(x, z + 1) == h + 1:
					rise = RISE_S
				elif _get_h(x, z - 1) == h + 1:
					rise = RISE_N
			else:
				if _get_h(x + 1, z) == h + 1:
					rise = RISE_E
				elif _get_h(x - 1, z) == h + 1:
					rise = RISE_W
			if rise >= 0:
				world.set_block_no_rebuild(x, h, z, ramp, rise)
				_occupied[Vector2i(x, z)] = true

func _emit_town(world: Node) -> void:
	if not p.town_enabled or road_lines.size() < 2:
		return
	var plaza_done := not p.plaza_enabled
	for xi in road_lines.size() - 1:
		for zi in road_lines.size() - 1:
			# plot between two adjacent roads, inside the sidewalks
			var px0 := road_lines[xi] + 3
			var px1 := road_lines[xi + 1] - 3
			var pz0 := road_lines[zi] + 3
			var pz1 := road_lines[zi + 1] - 3
			var pw := px1 - px0 + 1
			var pd := pz1 - pz0 + 1
			if pw < 5 or pd < 5:
				continue
			if not plaza_done and px0 > 0 and pz0 > 0:
				_emit_plaza(world, px0, pz0, mini(pw, 11), mini(pd, 11))
				plaza_done = true
				continue
			if _rng.randf() > p.building_density:
				continue
			var w := _rng.randi_range(5, mini(pw, 12))
			var d := _rng.randi_range(5, mini(pd, 12))
			var bx := px0 + _rng.randi_range(0, pw - w)
			var bz := pz0 + _rng.randi_range(0, pd - d)
			var lo := mini(p.min_floors, p.max_floors)
			var hi := maxi(p.min_floors, p.max_floors)
			var floors := _rng.randi_range(lo, hi)
			var wall_set: Dictionary = WALL_SETS[_rng.randi_range(0, WALL_SETS.size() - 1)]
			_place_building(world, bx, bz, w, d, floors, wall_set)
	if p.lamps_enabled:
		_emit_lamps(world)

func _place_building(world: Node, x0: int, z0: int, w: int, d: int, floors: int, ws: Dictionary) -> void:
	# upper storeys need room for a staircase run (Floors.HEIGHT steps) + landing
	if w < 8 or d < 6:
		floors = 1
	var wall := _part(ws, "wall")
	var corner := _part(ws, "corner")
	var window := _part(ws, "window")
	var floor_block := Blocks.of("cube", "oak-plank")
	var wall_top := floors * Floors.HEIGHT
	var door_x := x0 + w / 2
	var south_z := z0 + d - 1

	for gz in range(z0 - 1, z0 + d + 1):
		for gx in range(x0 - 1, x0 + w + 1):
			_occupied[Vector2i(gx, gz)] = true

	for gz in range(z0, z0 + d):
		for gx in range(x0, x0 + w):
			var on_perim := gx == x0 or gx == x0 + w - 1 or gz == z0 or gz == south_z
			if not on_perim:
				world.set_block_no_rebuild(gx, -1, gz, floor_block)  # wood interior floor
				continue
			var is_corner := (gx == x0 or gx == x0 + w - 1) and (gz == z0 or gz == south_z)
			# a window's block faces along the wall's thin axis
			var window_rot := 0 if (gz == z0 or gz == south_z) else 1
			for y in range(0, wall_top):
				# door: 1 wide, 2 tall, centered on the SOUTH wall
				if gz == south_z and gx == door_x and y <= 1:
					continue
				var block := wall
				var rot := 0
				if is_corner:
					block = corner
				elif y % Floors.HEIGHT == 2 and (gx + gz) % 2 == 0:
					block = window  # mid-wall band of each storey
					rot = window_rot
				world.set_block_no_rebuild(gx, y, gz, block, rot)

	_place_interior_floors(world, x0, z0, w, d, floors)

	var flat: bool = not ws.has("ramp") or _rng.randf() < float(ws["flat_chance"])
	if flat:
		_flat_roof(world, x0, z0, w, d, wall_top, ws)
	else:
		_gable_roof(world, x0, z0, w, d, wall_top, ws)

## One staircase run per storey transition, alternating between the north
## and south interior wall so runs never stack into each other's headroom.
## Transition f climbs one Floors.HEIGHT band; each run is HEIGHT stair
## blocks with plank fill below, plus a stairwell hole in the deck.
func _stair_run(f: int, x0: int, z0: int, w: int, d: int) -> Array:
	var cells := []
	if f % 2 == 0:
		# along the north interior wall, climbing east.
		# Entry cell (x0+1) stays open floor so the run is approachable;
		# the top stair lands flush with the deck.
		for k in Floors.HEIGHT:
			cells.append({"x": x0 + 2 + k, "z": z0 + 1, "y": f * Floors.HEIGHT + k, "rot": RISE_E})
	else:
		# along the south interior wall, climbing west; entry at x0+w-2
		for k in Floors.HEIGHT:
			cells.append({"x": x0 + w - 3 - k, "z": z0 + d - 2, "y": f * Floors.HEIGHT + k, "rot": RISE_W})
	return cells

func _place_interior_floors(world: Node, x0: int, z0: int, w: int, d: int, floors: int) -> void:
	if floors < 2:
		return
	var deck := Blocks.of("cube", "oak-plank")
	var stair := Blocks.of("stairs-4", "wood")

	for f in range(1, floors):
		# deck under storey f, with a stairwell hole above the run below
		var deck_y := f * Floors.HEIGHT - 1
		var holes := {}
		for cell: Dictionary in _stair_run(f - 1, x0, z0, w, d):
			holes[Vector2i(cell["x"], cell["z"])] = true
		for gz in range(z0 + 1, z0 + d - 1):
			for gx in range(x0 + 1, x0 + w - 1):
				if holes.has(Vector2i(gx, gz)):
					continue
				world.set_block_no_rebuild(gx, deck_y, gz, deck)

	for f in range(0, floors - 1):
		for cell: Dictionary in _stair_run(f, x0, z0, w, d):
			var cx: int = cell["x"]
			var cz: int = cell["z"]
			var cy: int = cell["y"]
			for y in range(f * Floors.HEIGHT, cy):
				world.set_block_no_rebuild(cx, y, cz, deck)  # riser fill
			world.set_block_no_rebuild(cx, cy, cz, stair, cell["rot"])

func _flat_roof(world: Node, x0: int, z0: int, w: int, d: int, wall_top: int, ws: Dictionary) -> void:
	var deck := _part(ws, "flat_roof") if ws.has("flat_roof") else Blocks.of("slab-half", "concrete")
	var parapet := _part(ws, "wall")
	for gz in range(z0, z0 + d):
		for gx in range(x0, x0 + w):
			var on_perim := gx == x0 or gx == x0 + w - 1 or gz == z0 or gz == z0 + d - 1
			world.set_block_no_rebuild(gx, wall_top, gz, parapet if on_perim else deck)

## Pitched roof from ramp pieces meeting at a gable ridge along the long axis.
func _gable_roof(world: Node, x0: int, z0: int, w: int, d: int, wall_top: int, ws: Dictionary) -> void:
	var ramp := _part(ws, "ramp")
	var gable := _part(ws, "gable")
	var fill := _part(ws, "wall")
	var ridge_along_x := w >= d
	var short_len := d if ridge_along_x else w

	for gz in range(z0, z0 + d):
		for gx in range(x0, x0 + w):
			var j := (gz - z0) if ridge_along_x else (gx - x0)
			var dist := mini(j, short_len - 1 - j)
			var is_ridge := (short_len % 2 == 1) and (j == short_len / 2)
			# gable-end walls fill the triangle under the slope
			for y in range(wall_top, wall_top + dist):
				world.set_block_no_rebuild(gx, y, gz, fill)
			if is_ridge:
				world.set_block_no_rebuild(gx, wall_top + dist, gz, gable, 1 if ridge_along_x else 0)
			else:
				var rise: int
				if ridge_along_x:
					rise = RISE_S if j < short_len / 2 else RISE_N
				else:
					rise = RISE_E if j < short_len / 2 else RISE_W
				world.set_block_no_rebuild(gx, wall_top + dist, gz, ramp, rise)

func _emit_plaza(world: Node, x0: int, z0: int, w: int, d: int) -> void:
	var paving := Blocks.of("cube", "stone-block")
	var rim := Blocks.of("cube", "stone-block")
	var water := Blocks.of("cube", "water")
	var pole := Blocks.of("octagon-half", "steel")
	var bench := Blocks.of("slab-quarter", "wood")

	for gz in range(z0, z0 + d):
		for gx in range(x0, x0 + w):
			world.set_block_no_rebuild(gx, -1, gz, paving)
			_occupied[Vector2i(gx, gz)] = true

	# fountain: stone rim around a water basin
	var cx := x0 + w / 2
	var cz := z0 + d / 2
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dz == 0:
				world.set_block_no_rebuild(cx, 0, cz, water)
			else:
				world.set_block_no_rebuild(cx + dx, 0, cz + dz, rim)

	# benches facing the fountain
	for offset: Vector2i in [Vector2i(-3, 0), Vector2i(3, 0), Vector2i(0, -3), Vector2i(0, 3)]:
		world.set_block_no_rebuild(cx + offset.x, 0, cz + offset.y, bench)

	for pole_corner: Vector2i in [
		Vector2i(x0, z0), Vector2i(x0 + w - 1, z0),
		Vector2i(x0, z0 + d - 1), Vector2i(x0 + w - 1, z0 + d - 1),
	]:
		for y in 2:
			world.set_block_no_rebuild(pole_corner.x, y, pole_corner.y, pole)

func _emit_lamps(world: Node) -> void:
	var pole := Blocks.of("octagon-half", "steel")
	for lx: int in road_lines:
		for lz: int in road_lines:
			for corner: Vector2i in [
				Vector2i(lx + 2, lz + 2), Vector2i(lx - 2, lz + 2),
				Vector2i(lx + 2, lz - 2), Vector2i(lx - 2, lz - 2),
			]:
				if _occupied.has(corner):
					continue
				_occupied[corner] = true
				for y in 3:
					world.set_block_no_rebuild(corner.x, y, corner.y, pole)

## Rare mineral-flecked boulders on the open hills.
func _emit_boulders(world: Node) -> void:
	var grass := Blocks.of("cube", "grass")
	var ores: Array[Vector2i] = [
		Blocks.of("cube", "stone-flecked-coal"), Blocks.of("cube", "stone-flecked-iron"),
		Blocks.of("cube", "stone-flecked-copper"), Blocks.of("cube", "stone-flecked-gold"),
	]
	for z in range(-half, half):
		for x in range(-half, half):
			var h := _get_h(x, z)
			if h < 2 or _tops[_idx(x, z)] != grass:
				continue
			if _occupied.has(Vector2i(x, z)):
				continue
			var r := absi((x * 40503) ^ (z * 570925063) ^ p.world_seed) % 1000
			if r < 2:
				world.set_block_no_rebuild(x, h, z, ores[absi(x * 31 + z * 7) % ores.size()])
				_occupied[Vector2i(x, z)] = true

func _emit_trees(world: Node) -> void:
	var grass := Blocks.of("cube", "grass")
	var cluster := FastNoiseLite.new()
	cluster.seed = p.world_seed + 3
	cluster.frequency = 0.04

	var tree_r := int(p.tree_density * 1000.0)
	var birch_r := tree_r + int(p.birch_density * 1000.0)
	var town_r := int(p.town_tree_density * 1000.0)

	for z in range(-half, half):
		for x in range(-half, half):
			var h := _get_h(x, z)
			if h < 0 or _tops[_idx(x, z)] != grass:
				continue
			if _occupied.has(Vector2i(x, z)):
				continue
			var r := absi((x * 92837111) ^ (z * 689287499) ^ (p.world_seed * 2654435761)) % 1000
			var in_town := p.town_enabled and maxi(absi(x), absi(z)) <= p.town_half_extent
			if in_town:
				if r < town_r:
					_place_oak(world, x, z, h)
			elif r < tree_r:
				_place_oak(world, x, z, h)
			elif r < birch_r and cluster.get_noise_2d(x, z) > 0.3:
				_place_birch(world, x, z, h)

## Oak: octagon trunk, 3x3x2 leaf crown plus a cross on top.
func _place_oak(world: Node, x: int, z: int, h: int) -> void:
	var trunk := Blocks.of("octagon-full", "wood")
	var leaves := Blocks.of("cube", "leaves")
	var trunk_h := 3 + absi(x * 13 + z * 29) % 2
	for y in range(h, h + trunk_h):
		world.set_block_no_rebuild(x, y, z, trunk)
	var top := h + trunk_h
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for y in [top - 1, top]:
				if dx == 0 and dz == 0 and y < top:
					continue  # trunk occupies this cell
				_leaf(world, x + dx, y, z + dz, leaves)
	for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		_leaf(world, x + offset.x, top + 1, z + offset.y, leaves)
	_mark_area(x, z, 2)

## Birch: slim half-octagon trunk with a small crown.
func _place_birch(world: Node, x: int, z: int, h: int) -> void:
	var trunk := Blocks.of("octagon-half", "wood")
	var leaves := Blocks.of("cube", "leaves")
	var trunk_h := 3
	for y in range(h, h + trunk_h):
		world.set_block_no_rebuild(x, y, z, trunk)
	var top := h + trunk_h
	for offset: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		_leaf(world, x + offset.x, top, z + offset.y, leaves)
	_leaf(world, x, top + 1, z, leaves)
	_mark_area(x, z, 1)

func _leaf(world: Node, x: int, y: int, z: int, leaves: Vector2i) -> void:
	if world.get_block(x, y, z) == Blocks.AIR:
		world.set_block_no_rebuild(x, y, z, leaves)

func _mark_area(x: int, z: int, radius: int) -> void:
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			_occupied[Vector2i(x + dx, z + dz)] = true
