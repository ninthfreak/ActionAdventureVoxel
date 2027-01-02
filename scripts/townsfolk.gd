class_name Townsfolk
extends Node3D
## The people about town: so many of one kind, each rolled from a number (GameCharacter's
## archetypes), so no two games have the same ones. They are of the shared game file the open map is in,
## as it was last saved, by this game or by the editor. On any other map they are the built-in ones.

@export var count := 12
## The kind in the game file (Archetype).
@export var kind := "villager"
## A game file to take them from whatever the map; "" for the open map's.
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
var _game_file: GameFile
var _from := ""                                      ## the file _game_file was read from, "" for the built-in one
var _stamp := ""                                     ## and what it said then

func _ready() -> void:
	if count <= 0:
		return
	add_to_group("cut_away")
	add_to_group("of_the_game_file")
	_walkable = get_node(walkable_path)
	_walkable.ready_to_walk.connect(_on_walkable)
	_walkable._world.strip_changed.connect(_on_strip)

## Nobody is about on the driving strip. They come again with the next map.
func _on_strip() -> void:
	if _walkable._world.strip:
		for who in people:
			who.queue_free()
		people.clear()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and not people.is_empty():      # back from the editor, perhaps
		look_again.call_deferred()                   # no child can be added while a notification goes round

## Read the game file, if it is another one now or something but its maps was changed in it. Everybody is then made again
## from it where they are: the same numbers, so what no policy changed stays as it was.
func look_again() -> void:
	var path := game_path
	if not path and GamePackage.holds(_walkable._world.current_path):
		path = GamePackage.package_of(_walkable._world.current_path)
	var stamp := _stamp_of(path)
	if _game_file and path == _from and stamp == _stamp:
		return
	_from = path
	_stamp = stamp
	var built_in := GameCharacter.load_game("")
	_game_file = GameFile.load_from(path) if path else built_in
	var why := "" if not _game_file or _game_file.archetypes.has(kind) else "has no kind '%s'" % kind
	if not _game_file:
		why = "cannot be read: %s" % GameFile.last_error()
	if why:
		push_warning("townsfolk: %s %s. So they are the built-in ones" % [path.get_file(), why])
		_game_file = built_in
	if _game_file != built_in:
		_game_file.clips = built_in.clips            # all characters move by one file's clips, and the player's are these
	for i in people.size():
		var old := people[i]
		people[i] = _make(old.number)
		people[i].put(old.global_position)
		old.queue_free()

## What the file says of everything but the maps, in short (game.json names the pictures by what is in them).
static func _stamp_of(path: String) -> String:
	var zip := ZIPReader.new()
	if not path or zip.open(path) != OK:
		return ""
	var out := ""
	for entry: String in [GameFile.GAME_JSON, GameFile.PEOPLE_JSON]:
		if zip.file_exists(entry):
			out += zip.read_file(entry).get_string_from_utf8().md5_text()
	return out

func _make(number: int) -> Townsperson:
	var who := Townsperson.make(_game_file, kind, number)
	who.player = get_node_or_null(player_path)
	who.next_place = func(from: Vector3) -> Vector3: return _place(from, farthest_walk)
	add_child(who)
	return who

## The world is there, or has changed: whoever is not here yet comes, and nobody is left in a
## wall, in the air or shut in somewhere.
func _on_walkable() -> void:
	if _walkable._world.strip:
		return
	look_again()
	while people.size() < count:
		var at := _place(middle, roam)
		if at == Vector3.INF:                        # nowhere: an empty map
			break
		people.append(_make(randi_range(1, 999999)))
		people[-1].put(at)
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
