extends SceneTree
## The people about town: they come, walk about on the ground, and keep out of walls, each other
## and the player. Headless:  godot --headless --fixed-fps 60 --path . --script tools/townsfolk_test.gd

var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _folk: Townsfolk

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _run() -> void:
	seed(7)
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	_folk = main.get_node("Townsfolk")
	_world.regenerate(7)                             # the same town always, not the map last saved
	await _come(main.get_node("Walkable"))
	await _walk_about()
	await _arrive(main.get_node("Walkable"))
	await _meet_player()
	await _round_a_hole(main.get_node("Walkable"))
	await _world_changes(main.get_node("Walkable"))
	await _of_the_game_file(main.get_node("Walkable"))
	print("townsfolk: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _come(walkable: Walkable) -> void:
	await walkable.ready_to_walk
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 20000 and not _folk.people.all(_is_here):
		await process_frame
	_expect(_folk.people.size() == _folk.count and _folk.people.all(_is_here), "%d people come" % _folk.people.size())
	var looks := {}
	for who in _folk.people:
		looks[who.name] = true
	_expect(looks.size() == _folk.count, "each somebody else")

func _is_here(who: Townsperson) -> bool:
	return who._cycle > 0.0 and who._character.visible

## A minute and a half of the game.
func _walk_about() -> void:
	var walked := {}
	var last := {}
	var worst := {"in a wall": 0, "off the ground": 0, "in each other": 0}
	var fastest := 0.0
	for who in _folk.people:
		walked[who] = 0.0
		last[who] = who.global_position
	for i in 540:
		await _ticks(10)
		for who in _folk.people:
			var at := who.global_position
			walked[who] += Vector2(at.x - last[who].x, at.z - last[who].z).length()
			fastest = maxf(fastest, at.distance_to(last[who]) * 6.0)
			last[who] = at
			worst["in a wall"] += int(_in_wall(at))
			worst["off the ground"] += int(absf(_ground_at(at) - at.y) > 0.3)
			for other in _folk.people:
				if other != who and other.global_position.distance_to(at) < 0.45:
					worst["in each other"] += 1
	var least: float = walked.values().min()
	_expect(least > 10.0, "everybody walks about in 90 s: %.0f m the least, %.0f the most" % [least, walked.values().max()])
	for what: String in worst:
		_expect(worst[what] == 0, "nobody %s (%d of %d looks)" % [what, worst[what], 540 * _folk.count])
	_expect(fastest < 3.5, "nobody jumps about (%.1f m/s the fastest)" % fastest)

## In a block, at the knees or the chest.
func _in_wall(at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.12
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.exclude = [_player.get_rid()]
	for up in [0.8, 1.3]:
		query.transform.origin = at + Vector3.UP * up
		if not _world.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return true
	return false

func _ground_at(at: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 3.0, 1, [_player.get_rid()])
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position.y if hit else -INF

## Beside a curb the walking map is up to 0.8 m over the ground, and at a wall it can lead where nobody gets: who is sent
## to such a place stops, and does not walk on the spot.
func _arrive(walkable: Walkable) -> void:
	var slab := Blocks.of("slab-quarter", "concrete")
	var curb := {}
	for x in range(-10, 11):
		for z: int in [3, 4]:
			if _world.get_block(x, 0, z) == Blocks.AIR:
				curb[Vector3i(x, 0, z)] = Vector3i(slab.x, slab.y, 0)
	_world.edit("a curb", curb)
	await walkable.ready_to_walk
	var over_ground := _place_over_ground(0.6, 0.95, true)
	_expect(over_ground != Vector3.INF and await _stops(over_ground, true), "sent to a place over the ground, they stop there (%.1v)" % over_ground)
	var behind_wall := _place_over_ground(1.4, 1.6, false)
	_expect(behind_wall != Vector3.INF and await _stops(behind_wall, false), "sent where a wall is in the way, they give up (%.1v)" % behind_wall)
	_world.history.undo()
	await walkable.ready_to_walk

## A place on the walking map that is this far over the ground under it; one they can get to, or any.
func _place_over_ground(least: float, most: float, in_reach: bool) -> Vector3:
	var map := _folk.get_world_3d().navigation_map
	for x in range(-90, 91):
		for z in 90:
			var near := Vector3(x * 0.1 + 0.03, 0.5, z * 0.1 + 0.03)      # not along the seams of blocks
			var at := NavigationServer3D.map_get_closest_point(map, near)
			if Vector2(at.x - near.x, at.z - near.z).length() > 0.02:
				continue
			var ground := _folk.people[0]._ray(at + Vector3.UP * 0.3, at + Vector3.DOWN * 3.0)
			if ground and absf(ground.position.y) < 0.01 and at.y > least and at.y < most and (not in_reach or _folk._can_reach(at)):
				return at
	return Vector3.INF

## Whether somebody sent there from near by is standing still after 8 seconds at most, and there if `at_it`.
func _stops(at: Vector3, at_it: bool) -> bool:
	var who := _folk.people[2]
	var places := who.next_place
	who.put(NavigationServer3D.map_get_closest_point(_folk.get_world_3d().navigation_map, at + Vector3(2.5, 0.0, 0.0)))
	who.next_place = func(_from: Vector3) -> Vector3: return at
	who._stand = 0.01
	await _ticks(5)
	var ticks := 0
	while not who.is_standing() and ticks < 480:
		await _ticks(1)
		ticks += 1
	who.next_place = places
	return ticks < 480 and (not at_it or Vector2(who.global_position.x - at.x, who.global_position.z - at.z).length() < 1.0)

## Somebody sent straight at the player, who stands still; and the player run at somebody.
func _meet_player() -> void:
	var who := _folk.people[0]
	_player.global_position = Vector3(0.5, 1.0, 0.5)
	_player.velocity = Vector3.ZERO
	await _ticks(60)
	var stood := _player.global_position
	who.put(stood + Vector3(3.0, _player._feet_height(), 0.0))
	who._stand = 0.0
	who._agent.target_position = who.global_position + Vector3(-6.0, 0.0, 0.0)
	var nearest := INF
	for i in 400:
		await _ticks(1)
		nearest = minf(nearest, Vector2(who.global_position.x - stood.x, who.global_position.z - stood.z).length())
	_expect(_player.global_position.distance_to(stood) < 0.05, "nobody pushes the player (%.2f m off at the nearest)" % nearest)

	who.put(stood + Vector3(3.0, _player._feet_height(), 0.0))
	who._stand = 100.0
	Input.action_press("move_right")
	Input.action_press("run")
	var bumped := INF
	for i in 50:
		await _ticks(1)
		bumped = minf(bumped, Vector2(who.global_position.x - _player.global_position.x, who.global_position.z - _player.global_position.z).length())
	Input.action_release("move_right")
	Input.action_release("run")
	_expect(bumped > 0.6 and bumped < 0.8, "the player bumps into somebody, not through (%.2f m)" % bumped)
	await _ticks(60)
	_player.global_position = stood
	_player.velocity = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _ticks(20)
	Input.action_press("move_right")
	Input.action_press("run")
	await _ticks(25)
	Input.action_press("jump")
	var hung := false
	var close := INF
	for i in 90:
		await _ticks(1)
		hung = hung or _player._ledge != null
		close = minf(close, Vector2(who.global_position.x - _player.global_position.x, who.global_position.z - _player.global_position.z).length())
	for action: String in ["move_right", "run", "jump"]:
		Input.action_release(action)
	_expect(not hung, "the player does not hang from somebody's head (%.2f m near)" % close)
	who._stand = 1.0

## A hole a block wide, and everybody sent over to the other side of it at once, in each other's way.
func _round_a_hole(walkable: Walkable) -> void:
	var hole := Vector3i.MAX                         # the middle of level open ground
	for x in range(-20, 21):
		for z in range(-20, 21):
			if hole == Vector3i.MAX and range(-5, 6).all(func(i: int) -> bool: return range(-5, 6).all(func(j: int) -> bool:
					return _world.get_block(x + i, -1, z + j) != Blocks.AIR and _world.get_block(x + i, 0, z + j) == Blocks.AIR)):
				hole = Vector3i(x, -1, z)
	var middle := Vector3(hole.x, 0.0, hole.z)
	var level := await _cross(middle)
	_world.set_block(hole.x, hole.y, hole.z, Blocks.AIR)
	await walkable.ready_to_walk
	if walkable._changed:
		await walkable.ready_to_walk
	var round_it := await _cross(middle)
	_expect(round_it[0] == 0, "round a hole, in a crowd: nobody goes down in it (%d ticks)" % round_it[0])
	_expect(round_it[1] > 0.6 * level[1], "and they get over there: %d, of %d with no hole" % [round_it[1], level[1]])

## [ticks somebody was below the ground, how many came to the other side], of six rounds.
func _cross(middle: Vector3) -> Array:
	var below := 0
	var across := 0
	for round in 6:
		var going := {}
		for k in _folk.people.size():
			var who := _folk.people[k]
			var out := Vector3.RIGHT.rotated(Vector3.UP, (k + round * 0.3) * TAU / _folk.people.size()) * 3.5
			who.put(middle + out)
			who._stand = 0.0
			who._agent.target_position = middle - out
			going[who] = middle - out
		for i in 600:
			await _ticks(1)
			for who in _folk.people:
				below += int(who.global_position.y < -0.05)
				if going.has(who) and Vector2(who.global_position.x - going[who].x, who.global_position.z - going[who].z).length() < 1.2:
					going.erase(who)
					across += 1
	return [below, across]

## A block put on somebody, then another map.
func _world_changes(walkable: Walkable) -> void:
	var who := _folk.people[1]
	who.stop()
	who._stand = 100.0
	var at := Vector3i(Orientations.cell_at(who.global_position))
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in 3:
				_world.set_block(at.x + x, at.y + y, at.z + z, Blocks.of("cube", "stone"))
	await walkable.ready_to_walk
	await _ticks(5)
	_expect(not _in_wall(who.global_position), "walled in, they are put somewhere else")
	who._stand = 1.0
	_world.regenerate(7)
	await walkable.ready_to_walk
	await _ticks(120)
	var wrong := _folk.people.filter(func(each: Townsperson) -> bool:
		return _in_wall(each.global_position) or absf(_ground_at(each.global_position) - each.global_position.y) > 0.3)
	_expect(wrong.is_empty() and _folk.people.size() == _folk.count, "in another town, all on the ground (%d not)" % wrong.size())

## On a map of a shared game file they are as that file says, and change when it does.
func _of_the_game_file(walkable: Walkable) -> void:
	var file := ProjectSettings.globalize_path("user://townsfolk_test.chargame")
	var editor := GameFile.create_default()
	editor.add_policy(CharacterPolicy.from_json("blue", {"name": "Blue hair", "people": {"hair_color": [["blue 1", 4]]}}))
	editor.archetype("villager")["links"].push_front({"policy": "blue"})
	_expect(editor.save_to(file) == "", "(a game file)")
	var hair := func() -> Array:
		return _folk.people.map(func(who: Townsperson) -> String: return who._character.definition.hair_color)
	var all_are := func(color: String) -> bool: return hair.call().all(func(one: String) -> bool: return one == color)
	_expect(not all_are.call("blue 1"), "on a map of no game file they are the built-in ones")
	var moves: Dictionary = Animations.clip("walking")
	_expect(_world.save_map(GamePackage.path_of(file, "town"), "Town"), "(a map in it)")
	_expect(_world.load_map(GamePackage.path_of(file, "town")) == OK, "(and that opened)")
	await walkable.ready_to_walk
	await process_frame
	_expect(all_are.call("blue 1") and _folk.people.size() == _folk.count, "on a map in a game file they are of that file")
	_expect(Animations.clip("walking").hash() == moves.hash(), "and the clips are as they were, for the player")
	await _wait_for_all()
	_expect(_folk.people.all(_is_here), "they are all there to see")

	var were := _folk.people.duplicate()
	_world.save_current()
	_folk.look_again()
	_expect(_folk.people == were, "a saved map leaves them be")
	var numbers := were.map(func(who: Townsperson) -> int: return who.number)
	var places := were.map(func(who: Townsperson) -> Vector3: return who.global_position)
	editor = GameFile.load_from(file)
	editor.policy("blue").people["hair_color"] = [["red 1", 4]]
	editor.save_to()
	root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)      # as Godot does it: no child can be added meanwhile
	await process_frame
	_expect(_folk.people.all(func(who: Townsperson) -> bool: return who.is_inside_tree()), "clicked away and back, they are all in the game")
	_expect(all_are.call("red 1"), "what the editor saved shows as the game comes to the front")
	_expect(_folk.people.map(func(who: Townsperson) -> int: return who.number) == numbers
		and _folk.people.map(func(who: Townsperson) -> Vector3: return who.global_position) == places, "on the same people, where they were")

	var link: MapLink = _folk.get_parent().get_node("MapLink")
	await link.answer_to("set_policy", {"id": "blue", "values": {"people": {"hair_color": [["green 1", 4]]}}})
	var saved: Dictionary = await link.answer_to("save_people", {})
	_expect(saved["ok"] and all_are.call("green 1"), "and so does what Claude saved")
	await _wait_for_all()
	_expect(_folk.people.all(_is_here) and _folk.get_children().size() == _folk.count, "nobody is left over")
	editor = GameFile.load_from(file)
	editor.remove_archetype("villager")
	editor.save_to()
	_folk.look_again()
	_expect(not all_are.call("green 1") and _folk.people.size() == _folk.count, "without their kind in it they are the built-in ones")
	_world.regenerate(7)
	DirAccess.remove_absolute(file)

func _wait_for_all() -> void:
	var from := Time.get_ticks_msec()
	while Time.get_ticks_msec() - from < 20000 and not _folk.people.all(_is_here):
		await process_frame
