extends SceneTree
## Checks that the player can walk what is made to be walked on: stairs, ramps, gables and
## slabs, up and down, each way round, walking and running, and every staircase in the
## generated town. It drives the game's own player with its own input. From this
## project's folder:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/walk_test.gd

## Move action, the way it goes, and the turn a ramp or stairs has to rise that way.
const WAYS := [["move_right", Vector3i(1, 0, 0), 0], ["move_up", Vector3i(0, 0, -1), 1],
	["move_left", Vector3i(-1, 0, 0), 2], ["move_down", Vector3i(0, 0, 1), 3]]
const FAR := 200                                     ## where the test's own ground is, clear of the town
const TOWNS: Array[int] = [1337, 7, 42]              ## world seeds

var _world: Node
var _player: CharacterBody3D
var _feet := 0.0                                     ## of the player, from its origin
var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	main.get_node("CameraRig").camera_rotate_degrees = 0.0
	await process_frame
	_feet = _player._feet_height()

	for shape: String in ["stairs-4", "ramp"]:
		for running in [false, true]:
			await _check_climb(shape, running)
	for shape: String in ["gable", "slab-half", "slab-quarter"]:
		await _check_over(shape)
	await _check_wall()
	for town in TOWNS:
		await _check_town(town)
	print("walking: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

# --- checks -----------------------------------------------------------------

## Four of them in a row, up to a level place, and back down.
func _check_climb(shape: String, running: bool) -> void:
	var up := PackedStringArray()
	var climbed := 0
	var down := PackedStringArray()
	for way: Array in WAYS:
		_ground()
		var dir: Vector3i = way[1]
		for k in 24:                                 # level long enough not to walk off its end
			for side in [-1, 0, 1]:
				var across: Vector3i = Vector3i(dir.z, 0, dir.x) * side
				for y in mini(k, 4):
					_put(dir * k + across + Vector3i(0, y, 0), "cube", 0)
				if k < 4:
					_put(dir * k + across + Vector3i(0, k, 0), shape, way[2])
		_world.rebuild_all()
		var went := await _walk(Vector3(dir) * -2.0, way[0], running, 60 if running else 120)
		if absf(went["end"].y - 4.0) > 0.1 or went["air"] > 6:
			up.append("%s: ended %.2f m up, %d ticks off the ground" % [way[0], went["end"].y, went["air"]])
		climbed = maxi(climbed, went["climb"])
		var back: Array = WAYS[(WAYS.find(way) + 2) % 4]
		went = await _walk(Vector3(dir) * 6.0 + Vector3(0, 4, 0), back[0], running, 50 if running else 100)
		if absf(went["end"].y) > 0.1 or (not running and went["air"] > 6):
			down.append("%s: ended %.2f m up, %d ticks off the ground" % [back[0], went["end"].y, went["air"]])
	var how := "%s %s" % [shape, "running" if running else "walking"]
	_expect(up.is_empty(), "up %s, all four ways; 4 m up took %.2f s %s" % [how, climbed / 60.0, "; ".join(up)])
	_expect(down.is_empty(), "down %s, all four ways %s" % [how, "; ".join(down)])

## One of them in the way, on level ground.
func _check_over(shape: String) -> void:
	var wrong := PackedStringArray()
	for way: Array in WAYS:
		for rot in 2:
			_ground()
			_put(Vector3i.ZERO, shape, rot)
			_world.rebuild_all()
			var went := await _walk(Vector3(way[1]) * -2.0, way[0], false, 50)
			if went["end"].dot(Vector3(way[1])) < 1.5:
				wrong.append("%s, turn %d: stopped at %s" % [way[0], rot, went["end"]])
	_expect(wrong.is_empty(), "over a %s, every way %s" % [shape, "; ".join(wrong)])

func _check_wall() -> void:
	_ground()
	_put(Vector3i.ZERO, "cube", 0)
	_world.rebuild_all()
	var went := await _walk(Vector3(-2, 0, 0), "move_right", true, 50)
	_expect(went["end"].x < -0.7 and went["end"].y < 0.1, "a whole block still needs a jump")

## Each run of stairs in the town, from the cell before its first step.
func _check_town(town: int) -> void:
	_world.regenerate(town)
	await _ticks(2)
	var stairs := Blocks.of("stairs-4", "wood")
	var runs := 0
	var wrong := PackedStringArray()
	for ck: Vector3i in _world.get_chunk_keys():
		for i in ChunkData.VOLUME:
			var at := ck * ChunkData.SIZE + Vector3i(i & 15, i >> 8, (i >> 4) & 15)
			if _world.get_block(at.x, at.y, at.z) != stairs:
				continue
			var way: Array = WAYS[_world.get_rot(at.x, at.y, at.z)]
			var before: Vector3i = at - way[1]
			if _world.get_block(before.x, before.y - 1, before.z) == stairs:
				continue                             # not the first step
			runs += 1
			var went := await _walk(Vector3(before) - Vector3(FAR, 0, FAR), way[0], false, 60)
			if absf(went["end"].y - at.y - Floors.HEIGHT) > 0.1:
				wrong.append("from %s: ended %.2f m up" % [before, went["end"].y - at.y])
	_expect(wrong.is_empty() and runs > 0, "town %d: up all %d staircases %s" % [town, runs, "; ".join(wrong)])

# --- the ground, and walking on it ------------------------------------------

func _ground() -> void:
	_world.clear_world()
	for x in range(-14, 15):
		for z in range(-14, 15):
			_put(Vector3i(x, -1, z), "cube", 0)

func _put(at: Vector3i, shape: String, rot: int) -> void:
	_world.set_block_no_rebuild(at.x + FAR, at.y, at.z + FAR, Blocks.of(shape, "stone"), rot)

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

## The player set down at a place, then walked one way. {"end": where its feet are,
## "air": the most ticks in a row it was off the ground, "climb": the ticks it took from
## 0.1 to 3.9 m up}
func _walk(from: Vector3, action: String, running: bool, ticks: int) -> Dictionary:
	var middle := Vector3(FAR, 0.0, FAR)
	_player.velocity = Vector3.ZERO
	_player.global_position = from + middle - Vector3(0.0, _feet - 0.02, 0.0)
	_player.reset_physics_interpolation()
	await _ticks(10)
	Input.action_press(action)
	if running:
		Input.action_press("run")
	var air := 0
	var longest := 0
	var climb := 0
	for i in ticks:
		await physics_frame
		air = 0 if _player.is_on_floor() else air + 1
		longest = maxi(longest, air)
		var height := _player.global_position.y + _feet
		climb += 1 if height > 0.1 and height < 3.9 else 0
	Input.action_release(action)
	Input.action_release("run")
	await _ticks(20)
	return {"end": _player.global_position - middle + Vector3(0.0, _feet, 0.0), "air": longest, "climb": climb}
