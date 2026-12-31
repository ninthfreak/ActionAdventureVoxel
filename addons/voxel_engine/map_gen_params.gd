class_name MapGenParams
extends Resource
## Tunable knobs for MapGenerator. Edit these on the VoxelWorld node in the
## Inspector — the world regenerates on the next run whenever they change.

@export_group("World")
@export var world_seed: int = 1337
@export_range(64, 512, 2) var world_size: int = 160

@export_group("Terrain")
## Vertical scale of the large rolling hills, in blocks.
@export_range(0.0, 12.0, 0.1) var hill_amplitude: float = 4.0
## Lower = wider, gentler hills.
@export_range(0.001, 0.1, 0.001) var hill_frequency: float = 0.013
## Vertical scale of the small bumpy detail, in blocks.
@export_range(0.0, 4.0, 0.1) var detail_amplitude: float = 1.5
@export_range(0.001, 0.2, 0.001) var detail_frequency: float = 0.05
@export_range(0, 12) var max_height: int = 6
## How deep water basins can go (negative = below ground level).
@export_range(-8, 0) var min_height: int = -3

@export_group("Water")
@export var lake_enabled: bool = true
@export var lake_center: Vector2i = Vector2i(-52, 44)
@export var lake_radius: Vector2 = Vector2(16, 12)
@export var river_enabled: bool = true
## Center x of the river's winding path.
@export var river_x: float = 50.0
## How far the river meanders side to side, in blocks.
@export_range(0.0, 24.0, 0.5) var river_wander: float = 8.0
@export_range(1, 4) var river_half_width: int = 1

@export_group("Town")
@export var town_enabled: bool = true
## Half-extent of the flattened town area, in blocks.
@export_range(10, 80) var town_half_extent: int = 34
## Blocks over which the terrain blends from flat town back to hills.
@export_range(0, 30) var town_blend: int = 10
@export_range(10, 60) var road_spacing: int = 24
## Chance that each plot between roads gets a building.
@export_range(0.0, 1.0, 0.05) var building_density: float = 0.75
@export_range(1, 5) var min_floors: int = 1
@export_range(1, 5) var max_floors: int = 4
@export var plaza_enabled: bool = true
@export var lamps_enabled: bool = true

@export_group("Vegetation")
## Fraction of open grass columns that seed a full oak tree.
@export_range(0.0, 0.1, 0.001) var tree_density: float = 0.007
## Birches only appear inside noise-defined groves.
@export_range(0.0, 0.1, 0.001) var birch_density: float = 0.012
@export_range(0.0, 0.05, 0.001) var town_tree_density: float = 0.004

## Not exported, or hash_value would change and every world from before be made anew.
var boulders_enabled := true
var mine_enabled := false
var caves_enabled := false
## A street of a factory city (StreetMaker), on flat red dirt, and nothing else.
var street_enabled := false
## The driving strip, and nothing else (StripMaker).
var strip_enabled := false
## Over 0: the hills begin this much higher and never go below the ground, where all is water,
## and they come down to the shores.
var hill_lift := 0.0

## Those of a new map with only these features: any of hills, lake, river, town, trees,
## boulders, mine and caves; or street or strip, which are always alone. The town grows with the map, and the water is beside it, on sides the seed picks.
static func for_map(features: Array[String], across: int, its_seed: int) -> MapGenParams:
	for alone: String in ["street", "strip"]:
		if alone in features:
			features = [alone]
	var out := MapGenParams.new()
	out.street_enabled = "street" in features
	out.strip_enabled = "strip" in features
	out.world_seed = its_seed
	out.world_size = across
	if "hills" in features:
		out.hill_amplitude = 8.0
		out.hill_lift = 1.5
	else:
		out.hill_amplitude = 0.0
		out.detail_amplitude = 0.0
	out.town_enabled = "town" in features
	out.lake_enabled = "lake" in features
	out.river_enabled = "river" in features
	out.boulders_enabled = "boulders" in features
	out.mine_enabled = "mine" in features
	out.caves_enabled = "caves" in features
	if not "trees" in features:
		out.tree_density = 0.0
		out.birch_density = 0.0
		out.town_tree_density = 0.0
	var by := across / 160.0                         # what the numbers above are for
	out.town_half_extent = clampi(roundi(34 * by) + (3 if by > 1.0 else 0), out.road_spacing + 6, 80)
	out.town_blend = roundi(10 * by)
	out.lake_radius = Vector2(16, 12) * by
	out.river_wander = 8.0 * minf(by, 1.0)
	var chance := RandomNumberGenerator.new()
	chance.seed = its_seed
	var side := 1 if chance.randf() < 0.5 else -1
	out.river_x = side * (out.town_half_extent + out.river_wander + 8.0)
	var lake_x := out.town_half_extent + out.lake_radius.x + 2.0
	out.lake_center = Vector2i(roundi(-side * lake_x), roundi(chance.randf_range(-0.6, 0.6) * across * 0.5))
	return out

## Stable hash of every exported value — stored in the save file so a
## params change triggers regeneration.
func hash_value() -> int:
	var acc := []
	for prop in get_property_list():
		if (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) and (prop.usage & PROPERTY_USAGE_STORAGE):
			acc.append([prop.name, get(prop.name)])
	return str(acc).hash()
