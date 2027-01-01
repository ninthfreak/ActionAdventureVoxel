extends SceneTree
## File > New > City street: it is there at every size, nothing stands in a block, and the player
## can walk from the middle to each place in it without a jump. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/street_test.gd

## Where the feet are.
const PLACES := {
	"home 1's door": Vector3(-35.5, -2, -10), "home 2's door": Vector3(-25.5, -2, -10), "home 3's door": Vector3(-15.5, -2, -10),
	"home 4's door": Vector3(-5.5, -2, -10), "home 5's door": Vector3(4.5, -2, -10), "home 6's door": Vector3(18.5, -2, -10),
	"the engine house": Vector3(30, 0, -15), "behind the row": Vector3(-20, 0, -24),
	"the depot": Vector3(-31, 0, 12), "the canteen": Vector3(-15.5, 0, 15), "the store": Vector3(-1, 0, 15),
	"the fiberglass home's door": Vector3(22.5, -2, 10), "the concrete home's door": Vector3(28.5, -2, 10),
	"the bridge": Vector3(9, 5, 0),
}
const FOOT := Vector3(17, 0, 8.5)                     ## of the bridge's stairs: the path would cut across their side
var _failed := 0
var _world: Node
var _player: CharacterBody3D

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _run() -> void:
	seed(7)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var folk: Townsfolk = main.get_node("Townsfolk")
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	var walkable: Walkable = main.get_node("Walkable")
	await walkable.ready_to_walk
	await _check_dialog(main)
	for across: int in [256, 160, 96]:
		_world.generate_map(MapGenParams.for_map(["street"], across, across))
		_check_standing(across)
	main.get_node("ModeManager").put_player_at_start()
	await walkable.ready_to_walk
	if walkable._changed:                             # the bake under way was of a map before
		await walkable.ready_to_walk
	for i in 30:
		await physics_frame
	_expect(folk.people.size() == folk.count and folk.people.all(func(who: Townsperson) -> bool:
		return who.global_position.y > -3.0 and maxf(absf(who.global_position.x), absf(who.global_position.z)) < 48.0), "people are about")
	for who in folk.people:                           # not in the way of what follows
		who.queue_free()
	folk.people.clear()
	folk.count = 0
	for place: String in PLACES:
		await _check_way(place, PLACES[place])
	for at: Vector3i in _world.objects:                # with the doors open, into each home
		if _world.objects[at]["id"] == "door":
			(main.get_node("Objects") as PlacedObjects).toggle(at)
	for i in 60:
		await physics_frame
	for place: String in PLACES:
		if place.ends_with("door"):
			await _check_home(place, PLACES[place])
	print("street: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _check_dialog(main: Node) -> void:
	var menu: Node = main.get_node("MenuBar")
	menu._on_file_item(menu.FileItem.NEW)
	await process_frame
	var dialog: NewMapDialog = menu._new_dialog
	dialog._checks["hills"].button_pressed = true
	dialog._checks["street"].button_pressed = true
	_expect(dialog._checks.keys().all(func(one: String) -> bool: return dialog._checks[one].disabled == (one != "street")),
		"with the street checked the others are grayed out")
	_expect(dialog.params().street_enabled and dialog.params().hill_amplitude == 0.0, "and are not in the map")
	dialog.get_cancel_button().pressed.emit()
	await process_frame

func _check_standing(across: int) -> void:
	var bad := []
	var taken := {}
	for at: Vector3i in _world.objects:
		for cell in ObjectRegistry.cells_of(at, _world.objects[at]):
			if taken.has(cell) or _world.get_block(cell.x, cell.y, cell.z) != Blocks.AIR or not ObjectRegistry.has(_world.objects[at]["id"]):
				bad.append([_world.objects[at]["id"], cell])
			taken[cell] = true
	_expect(_world.objects.size() > 100 and bad.is_empty(), "%d m across: %d objects, each with its own room %s" % [across, _world.objects.size(), bad])

## Godot's path by the middles of the ways it goes through: the shortest one grazes corners, and the player snags.
func _path(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	var asked := NavigationPathQueryParameters3D.new()
	asked.map = map
	asked.start_position = from
	asked.target_position = to
	asked.path_postprocessing = NavigationPathQueryParameters3D.PATH_POSTPROCESSING_EDGECENTERED
	var found := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(asked, found)
	return found.path

## The player goes along Godot's own path there, steered as with a stick.
func _check_way(place: String, to: Vector3) -> void:
	_player.start_at_middle()
	for i in 5:
		await physics_frame
	var map := _player.get_world_3d().navigation_map
	var path := _path(map, Vector3.ZERO, to)
	if place == "the bridge":
		path = _path(map, Vector3.ZERO, FOOT) + _path(map, FOOT, to)
	if path.is_empty() or path[-1].distance_to(to) > 0.7:
		_expect(false, "a way to %s (it ends at %s)" % [place, path[-1] if path else "nothing"])
		return
	var next := 0
	var ticks := 0
	while next < path.size() and ticks < 3000:
		var way: Vector3 = path[next] - _player.global_position
		way.y = 0.0
		if way.length() < 0.3:
			next += 1
			continue
		way = way.normalized()
		_steer(way)
		await physics_frame
		ticks += 1
	_steer(Vector3.ZERO)
	for i in 20:
		await physics_frame
	var feet: Vector3 = _player.global_position + Vector3.UP * _player._feet_height()
	_expect(feet.distance_to(to) < 1.0, "the player walks to %s in %.0f s%s" % [place, ticks / 60.0, "" if feet.distance_to(to) < 1.0 else ": is at %s" % feet])

func _steer(way: Vector3) -> void:
	for one: Array in [["move_right", way.x], ["move_left", -way.x], ["move_down", way.z], ["move_up", -way.z]]:
		if one[1] > 0.01:
			Input.action_press(one[0], one[1])
		else:
			Input.action_release(one[0])

func _check_home(place: String, at: Vector3) -> void:
	var inward := Vector3(0.0, 0.0, signf(at.z))
	var from := Vector3(roundf(at.x - 0.5), at.y + 0.02, at.z)
	_player.velocity = Vector3.ZERO
	_player._put_feet(from)
	_steer(inward)
	for i in 90:
		await physics_frame
	_steer(Vector3.ZERO)
	var feet: Vector3 = _player.global_position + Vector3.UP * _player._feet_height()
	_expect((feet - from).dot(inward) > 2.0 and absf(feet.y - at.y) < 0.1, "through %s, into the home (%s)" % [place, feet])
