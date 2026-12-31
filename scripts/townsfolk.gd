class_name Townsfolk
extends Node3D
## The people about town: so many of one kind, each rolled from a number (GameCharacter's
## archetypes), so no two games have the same ones.

@export var count := 12
## The kind in the game file (Archetype).
@export var kind := "villager"
@export_file("*.chargame") var game_path := ""
@export var walkable_path: NodePath
@export var player_path: NodePath
## They keep to this far around the middle of town, in meters.
@export var middle := Vector3(0.5, 0.0, 0.5)
@export var roam := 32.0
## How far they go at a time.
@export var farthest_walk := 25.0

var people: Array[Townsperson] = []
var _walkable: Walkable

func _ready() -> void:
	if count <= 0:
		return
	add_to_group("cut_away")
	_walkable = get_node(walkable_path)
	_walkable.ready_to_walk.connect(_on_walkable)
	_walkable._world.strip_changed.connect(_on_strip)

## Nobody is about on the driving strip. They come again with the next map.
func _on_strip() -> void:
	if _walkable._world.strip:
		for who in people:
			who.queue_free()
		people.clear()

## The world is there, or has changed: whoever is not here yet comes, and nobody is left in a
## wall, in the air or shut in somewhere.
func _on_walkable() -> void:
	if _walkable._world.strip:
		return
	var game_file: GameFile = null
	while people.size() < count:
		var at := _place(middle, roam)
		if at == Vector3.INF:                        # nowhere: an empty map
			break
		if not game_file:
			game_file = GameCharacter.load_game(game_path)
			if not game_file or not game_file.archetypes.has(kind):
				push_warning("townsfolk: no kind '%s' in the game file" % kind)
				return
		var who := Townsperson.make(game_file, kind, randi_range(1, 999999))
		who.player = get_node_or_null(player_path)
		who.next_place = func(from: Vector3) -> Vector3: return _place(from, farthest_walk)
		people.append(who)
		add_child(who)
		who.put(at)
	for who in people:
		if _can_reach(who.global_position) and not who.is_walled_in() \
				and not _walkable.is_in_object(who.global_position + Vector3.UP * 0.5):
			continue
		var at := _place(middle, roam)
		if at != Vector3.INF:
			who.put(at)

## Somebody above what is cut away is not in view (Cutaway).
func apply_cut() -> void:
	for who in people:
		who.visible = not Cutaway.hides(who.global_position)

## A place to walk to, this far away at most, in town, on the ground and not on a roof nobody
## can get up to. Vector3.INF if a few tries find none.
func _place(from: Vector3, far: float) -> Vector3:
	var map := get_world_3d().navigation_map
	for i in 12:
		var way := Vector2.from_angle(randf() * TAU) * far * sqrt(randf())
		var at := NavigationServer3D.map_get_closest_point(map, Vector3(from.x + way.x, middle.y, from.z + way.y))
		if Vector2(at.x - middle.x, at.z - middle.z).length() <= roam and _can_reach(at):
			return at
	return Vector3.INF

## Whether one can walk there from the middle of town.
func _can_reach(at: Vector3) -> bool:
	var map := get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, middle, at, true)
	return not path.is_empty() and path[-1].distance_to(at) < 1.0
