extends SceneTree
## Checks that the player can walk what is made to be walked on: stairs, ramps, gables and
## slabs, up and down, each way round, walking and running, no faster than it should,
## every staircase in the generated town, and stopping and turning round in a run,
## jumps, and edges caught and climbed, and rolls. It drives the game's own player with its
## own input. From this project's folder:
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
	main.get_node("Townsfolk").count = 0             # nobody in the way (townsfolk_test.gd)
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
	for shape: String in ["stairs-4", "ramp"]:
		for running in [false, true]:
			await _check_beside_wall(shape, running)
	await _check_wall()
	await _check_run_ends()
	await _check_jumps()
	await _check_ledges()
	await _check_roll()
	await _check_camera()
	await _check_flying(main)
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
	var least := 9999                                # ticks, of the four ways
	var most := 0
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
		var went := await _walk(Vector3(dir) * -2.0, way[0], running, 80 if running else 140)
		if absf(went["end"].y - 4.0) > 0.1 or went["air"] > 6:
			up.append("%s: ended %.2f m up, %d ticks off the ground" % [way[0], went["end"].y, went["air"]])
		least = mini(least, went["climb"])
		most = maxi(most, went["climb"])
		var back: Array = WAYS[(WAYS.find(way) + 2) % 4]
		went = await _walk(Vector3(dir) * 6.0 + Vector3(0, 4, 0), back[0], running, 50 if running else 100)
		if absf(went["end"].y) > 0.1 or (not running and went["air"] > 6):
			down.append("%s: ended %.2f m up, %d ticks off the ground" % [back[0], went["end"].y, went["air"]])
	var how := "%s %s" % [shape, "running" if running else "walking"]
	_expect(up.is_empty(), "up %s, all four ways %s" % [how, "; ".join(up)])
	# 4 m along the ground at full speed is the fastest it can honestly be
	var flat: float = 4.0 / (_player.movement.run_speed if running else _player.movement.walk_speed)
	_expect(least / 60.0 > flat * 0.9 and most / 60.0 < flat * 2.5,
		"4 m up %s takes %.2f to %.2f s; 4 m on the level takes %.2f" % [how, least / 60.0, most / 60.0, flat])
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

## Up them pushing into a wall alongside, as on the stairs in a building.
func _check_beside_wall(shape: String, running: bool) -> void:
	_ground()
	for x in range(-3, 24):
		for y in 8:
			_put(Vector3i(x, y, -1), "cube", 0)
		for y in clampi(x, 0, 4):
			_put(Vector3i(x, y, 0), "cube", 0)
		if x >= 0 and x < 4:
			_put(Vector3i(x, x, 0), shape, 0)
	_world.rebuild_all()
	Input.action_press("move_up")
	var went := await _walk(Vector3(-2, 0, 0), "move_right", running, 120 if running else 200)
	Input.action_release("move_up")
	var flat: float = 4.0 / (_player.movement.run_speed if running else _player.movement.walk_speed)
	_expect(absf(went["end"].y - 4.0) < 0.1 and went["climb"] / 60.0 > flat * 0.9,
		"up %s %s, pushing into a wall alongside: ended %.2f m up, took %.2f s" % [shape,
		"running" if running else "walking", went["end"].y, went["climb"] / 60.0])

func _check_wall() -> void:
	_ground()
	_put(Vector3i.ZERO, "cube", 0)
	_world.rebuild_all()
	var went := await _walk(Vector3(-2, 0, 0), "move_right", true, 50)
	_expect(went["end"].x < -0.7 and went["end"].y < 0.1, "a whole block still needs a jump")

## Let go of in a run, turned back in one, and steered again while stopping.
func _check_run_ends() -> void:
	_ground()
	_world.rebuild_all()
	var movement: MovementSettings = _player.movement
	var clips: Dictionary = _player._clips
	await _run_right()
	var from := _player.global_position.x
	Input.action_release("move_right")
	await _ticks(10)
	var skids: bool = _player._clip == clips.stop
	await _ticks(80)
	var slid := _player.global_position.x - from
	var most := movement.run_speed * movement.run_speed / (2.0 * movement.slow_down) + 0.2
	_expect(skids and slid > 0.0 and slid < most and _player._clip == clips.idle,
		"let go of in a run: skids %.2f m, then stands" % slid)

	await _run_right()
	Input.action_release("move_right")
	await _ticks(4)
	Input.action_press("move_up")
	await _ticks(20)
	_expect(_player._clip == clips.run and _player.velocity.z < -movement.run_speed * 0.8,
		"steered again while stopping: off at once")
	Input.action_release("move_up")

	await _run_right()
	var ahead := _player.global_transform.basis.z
	Input.action_release("move_right")
	Input.action_press("move_left")
	await _ticks(5)
	var braces: bool = _player._clip == clips.stop and _player.velocity.x > 0.0 \
		and _player.global_transform.basis.z.dot(ahead) > 0.99
	var ticks := 5
	while _player.velocity.x > -movement.run_speed * 0.95 and ticks < 200:
		await _ticks(1)
		ticks += 1
	await _ticks(10)
	_expect(braces and _player._clip == clips.run and _player.global_transform.basis.z.dot(ahead) < -0.95,
		"turned back in a run: braces facing ahead, then off the other way, at full speed in %.2f s" % (ticks / 60.0))
	Input.action_release("move_left")
	Input.action_release("run")
	await _ticks(60)

## Held and tapped, pressed a little early and a little late, and landed in a run.
func _check_jumps() -> void:
	_ground()
	for x in range(0, 15):                           # a drop of 4 m at the middle
		for z in range(-14, 15):
			_world.set_block_no_rebuild(x + FAR, -1, z + FAR, Blocks.AIR, 0)
			_put(Vector3i(x, -5, z), "cube", 0)
	_world.rebuild_all()
	var movement: MovementSettings = _player.movement
	var held := await _jump(60)
	var tapped := await _jump(1)
	var between := await _jump(8)
	_expect(absf(held - movement.jump_height) < 0.15 and absf(tapped - movement.tap_height) < 0.15
		and between > tapped + 0.1 and between < held - 0.1,
		"a jump held rises %.2f m, tapped %.2f, let go part way up %.2f" % [held, tapped, between])

	await _stand(-8.0)
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	while _player.velocity.y > 0.0 or _player.global_position.y + _feet > 0.3:
		await _ticks(1)
	Input.action_press("jump")
	var again := false
	for i in 15:
		await _ticks(1)
		again = again or _player.velocity.y > 1.0
	Input.action_release("jump")
	await _ticks(60)
	_expect(again, "pressed just before landing, it still jumps")

	for late in [4, 12]:
		await _stand(-4.0)
		Input.action_press("move_right")
		Input.action_press("run")
		while _player.is_on_floor():
			await _ticks(1)
		await _ticks(late)
		Input.action_press("jump")
		await _ticks(2)
		var up: bool = _player.velocity.y > 1.0
		Input.action_release("jump")
		Input.action_release("move_right")
		Input.action_release("run")
		await _ticks(90)
		_expect(up == (late == 4), "pressed %.2f s after running off an edge, it %s" % [late / 60.0,
			"still jumps" if late == 4 else "does not"])

	await _stand(-13.0)
	Input.action_press("move_right")
	Input.action_press("run")
	await _ticks(20)
	Input.action_press("jump")
	await _ticks(2)
	Input.action_release("jump")
	while not _player.is_on_floor():
		await _ticks(1)
	await _ticks(2)
	_expect(_player._clip == _player._clips.run, "landing in a run, it runs on")
	Input.action_release("move_right")
	Input.action_release("run")
	await _ticks(60)

## Edges caught, hung from, climbed and let go, and what is not caught.
func _check_ledges() -> void:
	var wrong := PackedStringArray()
	for way: Array in WAYS:
		_wall(way[1], 3)
		var end := await _jump_at(way, 60, 90)
		if absf(end.y - 3.0) > 0.05:
			wrong.append("%s: ended %.2f m up" % [way[0], end.y])
	_expect(wrong.is_empty(), "up a wall of 3 blocks, held on at it, all four ways %s" % "; ".join(wrong))
	var right: Array = WAYS[0]
	_wall(right[1], 2)
	_expect(absf((await _jump_at(right, 2, 90)).y - 2.0) < 0.05, "up a wall of 2 blocks with a tap")
	_wall(right[1], 4)
	_expect(absf((await _jump_at(right, 60, 90)).y) < 0.05, "a wall of 4 blocks is too high")
	_wall(right[1], 3)
	_put(Vector3i(0, 3, 0), "cube", 0)
	_put(Vector3i(0, 4, 0), "cube", 0)
	_put(Vector3i(0, 5, 0), "cube", 0)
	_world.rebuild_all()
	_expect(absf((await _jump_at(right, 60, 90)).y) < 0.05, "no edge is caught with a block standing on it")

	_wall(right[1], 3)
	var hung := await _jump_at(right, 60, 0)
	await _ticks(60)
	var still := _player.global_position.y + _feet
	_expect(_player._ledge != null and not _player._climbing and hung.y > 1.0 and absf(still - hung.y) < 0.1,
		"let go of the keys, it hangs, its feet %.2f m up" % still)
	await _hands_on()
	Input.action_press("jump")
	await _ticks(60)
	Input.action_release("jump")
	_expect(absf(_player.global_position.y + _feet - 3.0) < 0.05, "a jump climbs too")
	await _along()
	await _jump_at(right, 60, 0)
	Input.action_press("move_left")
	await _ticks(60)
	Input.action_release("move_left")
	_expect(_player._ledge == null and absf(_player.global_position.y + _feet) < 0.05, "steered away, it drops")
	await _ticks(20)

## Off a wall of 4 blocks: steering, a roll and on into the run; not steering, a hard landing.
func _check_roll() -> void:
	_wall(Vector3i(-1, 0, 0), 4)
	var clips: Dictionary = _player._clips
	for how: String in ["steering", "a jump out of it", "keys let go in the air"]:
		_player.velocity = Vector3.ZERO
		_player.global_position = Vector3(FAR - 3.0, 4.02 - _feet, FAR)
		_player.reset_physics_interpolation()
		await _ticks(20)
		Input.action_press("move_right")
		Input.action_press("run")
		while _player.is_on_floor():
			await _ticks(1)
		await _ticks(6)
		if how == "keys let go in the air":
			Input.action_release("move_right")
		while not _player.is_on_floor():
			await _ticks(1)
		await _ticks(3)
		var from := _player.global_position.x
		if how == "keys let go in the air":
			_expect(_player._clip == clips.hard_land, "a big fall, " + how + ": a hard landing")
		elif how == "steering":
			var ticks := 0
			var rolled: bool = _player._clip == clips.roll
			while _player._rolling and ticks < 200:
				await _ticks(1)
				ticks += 1
			await _ticks(2)
			_expect(rolled and _player._clip == clips.run and _player.velocity.x > _player.movement.run_speed * 0.95,
				"a big fall, steering: rolls %.1f m in %.2f s, and runs on" % [_player.global_position.x - from, ticks / 60.0])
		else:
			Input.action_press("jump")
			await _ticks(4)
			Input.action_release("jump")
			_expect(not _player._rolling and _player.velocity.y > 1.0, "a jump ends a roll at once")
		Input.action_release("move_right")
		Input.action_release("run")
		await _ticks(130)

## The camera: still in a jump, a little behind in a run, up a climb and down a fall after
## the player, and at once where the player is put.
func _check_camera() -> void:
	var rig: Node3D = _player.get_node("../CameraRig")
	var follow: CameraFollow = rig.follow
	var off := func() -> Vector3: return _player.global_position - rig.global_position
	_ground()
	_world.rebuild_all()
	await _stand(-8.0)
	await _ticks(60)
	var from := rig.global_position.y
	var moved := 0.0
	var top := 0.0
	Input.action_press("jump")
	for i in 60:
		await _ticks(1)
		moved = maxf(moved, absf(rig.global_position.y - from))
		top = maxf(top, (off.call() as Vector3).y)
	Input.action_release("jump")
	_expect(moved < 0.05 and top > 2.0, "the camera keeps its height in a jump (%.2f m of %.2f)" % [moved, top])
	await _run_right()
	var behind := (off.call() as Vector3).x
	_expect(absf(behind - _player.movement.run_speed * follow.behind) < 0.12, "it is %.2f m behind in a run" % behind)
	Input.action_release("move_right")
	Input.action_release("run")
	await _ticks(90)
	_expect((off.call() as Vector3).length() < 0.02, "and with the player once it stands")
	_wall(Vector3i(1, 0, 0), 3)
	await _jump_at(WAYS[0], 60, 60)
	await _ticks(60)
	_expect(_player.global_position.y + _feet > 2.9 and (off.call() as Vector3).length() < 0.05, "up a climb with it")
	_ground()
	_world.rebuild_all()
	_player.global_position = Vector3(FAR, 25.0, FAR)
	_player.reset_physics_interpolation()
	await _ticks(2)
	_expect((off.call() as Vector3).length() < 1.0, "at once where the player is put")
	var most := 0.0
	while not _player.is_on_floor():
		await _ticks(1)
		most = maxf(most, absf((off.call() as Vector3).y))
	_expect(most <= rig.camera_view_size * rig.MOST_OFF + 0.6, "never far behind a long fall (%.1f m)" % most)
	await _ticks(130)

## Along edges: around a whole house of 5 by 6 blocks and back, holding one key; into and out of
## an inside corner; to where a wall is higher; and up from a corner.
func _along() -> void:
	for way: String in ["move_down", "move_up"]:
		_wall(Vector3i(1, 0, 0), 3)
		await _jump_at(WAYS[0], 60, 0)
		var from := _player.global_position
		Input.action_press(way)
		await _hands_on(1500, "around a house, " + way)
		var walked := _walked
		var back := INF
		for i in 900:                                # 22 m around it
			await _ticks(1)
			back = minf(back, _player.global_position.distance_to(from))
		Input.action_release(way)
		_expect(_player._ledge != null and back < 0.1 and walked > 12.0, "around the house (%.2f m from where it began)" % back)

	# corners cut off a little, which are gone around; and a lot, where it stops. Never into the block
	for shape: String in ["chamfered", "cross"]:
		_wall(Vector3i(1, 0, 0), 3)
		for y in 3:
			_put(Vector3i(0, y, 2), shape, 0)
		_world.rebuild_all()
		await _jump_at(WAYS[0], 60, 0)
		var inside := false
		Input.action_press("move_down")
		for i in 500:
			await _ticks(1)
			var top := Vector3(_player.global_position.x, 3.5, _player.global_position.z)
			inside = inside or not _world.get_world_3d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters3D.create(top, top - Vector3.UP, 1, [_player.get_rid()])).is_empty()
		Input.action_release("move_down")
		var around: bool = _player._ledge != null and _player._ledge.out.z > 0.9
		_expect(_player._ledge != null and not inside and around == (shape == "chamfered"),
			"a %s corner: %s, never in the block" % [shape, "around it" if around else "stops"])

	# an L: the wall, and another toward the player at its end
	_wall(Vector3i(1, 0, 0), 3)
	for x in range(-4, 0):
		for y in 3:
			_put(Vector3i(x, y, 2), "cube", 0)
	_world.rebuild_all()
	await _jump_at(WAYS[0], 60, 0)
	Input.action_press("move_down")
	await _hands_on(260, "into an inside corner")
	_expect(_player._ledge != null and _player._ledge.out.z < -0.9 and _player.global_position.x < FAR - 1.5,
		"around an inside corner")
	Input.action_release("move_down")
	await _ticks(10)
	Input.action_press("move_right")                 # back, as this wall faces
	await _ticks(260)
	_expect(_player._ledge != null and _player._ledge.out.x < -0.9, "and back")
	Input.action_release("move_right")

	# stopped in the middle of an outside corner, then up
	_wall(Vector3i(1, 0, 0), 3)
	await _jump_at(WAYS[0], 60, 0)
	Input.action_press("move_down")
	for i in 400:
		await _ticks(1)
		if _player._ledge and _player._ledge.outside and _player._ledge.bend() > 0.95:
			break
	Input.action_release("move_down")
	await _ticks(20)
	Input.action_press("jump")
	await _ticks(60)
	Input.action_release("jump")
	_expect(absf(_player.global_position.y + _feet - 3.0) < 0.05, "up from the very corner")

	# higher at one end
	_wall(Vector3i(1, 0, 0), 3)
	_put(Vector3i(0, 3, 2), "cube", 0)
	_world.rebuild_all()
	await _jump_at(WAYS[0], 60, 0)
	Input.action_press("move_down")
	await _ticks(300)
	Input.action_release("move_down")
	_expect(_player._ledge != null and _player.global_position.z - FAR < 1.5, "it stops where the wall is higher (%.2f m)" % (_player.global_position.z - FAR))
	Input.action_press("move_right")
	await _ticks(60)
	Input.action_release("move_right")
	_expect(absf(_player.global_position.y + _feet - 3.0) < 0.05, "and climbs from there")

## How far the hands are from the edge they hold.
## The body is watched too: out of the walls, and never jumping.
var _walked := 0.0
func _hands_on(looks: int = 3, where: String = "hanging") -> void:
	var skeleton: Skeleton3D = _player._character.rig.skeleton
	var off := [0.0, 0.0]                             # along an edge, and at a corner
	var measure := func() -> void:
		for i in 2:
			if i == _player._hands._moving:          # in the air, on its way to its next hold
				continue
			var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + "LR"[i])).origin
			var at := int(_player._ledge != null and _player._ledge.to_corner() < 0.6)
			off[at] = maxf(off[at], hand.distance_to(_player._hands._targets[i].global_position))
	skeleton.skeleton_updated.connect(measure)
	var last := _player.global_position
	var least := INF
	var fastest := 0.0
	_walked = 0.0
	for i in looks:
		await process_frame
		var at := _player.global_position
		_walked += at.distance_to(last)
		fastest = maxf(fastest, at.distance_to(last) * 60.0)
		last = at
		for k in 16:
			var chest := at + Vector3(0.0, _feet + 0.6, 0.0)
			var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
				chest, chest + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16.0) * 0.5, 1, [_player.get_rid()]))
			if hit:
				least = minf(least, chest.distance_to(hit.position))
	skeleton.skeleton_updated.disconnect(measure)
	_expect(off[0] < 0.04 and off[1] < 0.08, "%s: its hands are on the edge, within %.3f m, and %.3f at a corner" % [where, off[0], off[1]])
	_expect(least > 0.17 and fastest < 2.5, "%s: its middle %.2f m from the wall, %.1f m/s at most" % [where, least, fastest])

## A wall so many blocks high across the middle, going on that way.
func _wall(way: Vector3i, high: int) -> void:
	_ground()
	for k in 6:
		for side in range(-2, 3):
			for y in high:
				_put(way * k + Vector3i(way.z, 0, way.x) * side + Vector3i(0, y, 0), "cube", 0)
	_world.rebuild_all()

## Run at the wall from 2 m off and jump. Once it has caught the edge the keys are held for so
## many ticks more. Where its feet are then.
func _jump_at(way: Array, jump_ticks: int, on: int) -> Vector3:
	if _player._ledge:
		_player._let_go()
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(FAR, 0.02 - _feet, FAR) + Vector3(way[1]) * -2.0
	_player.reset_physics_interpolation()
	await _ticks(20)
	Input.action_press(way[0])
	Input.action_press("run")
	await _ticks(12)
	Input.action_press("jump")
	for i in 70:
		if i == jump_ticks:
			Input.action_release("jump")
		await _ticks(1)
		if _player._ledge:
			break
	Input.action_release("jump")
	await _ticks(on)
	Input.action_release(way[0])
	Input.action_release("run")
	await _ticks(25)
	return _player.global_position + Vector3(0.0, _feet, 0.0)

## How high the feet get with the jump button down for so many ticks.
func _jump(ticks: int) -> float:
	await _stand(-8.0)
	var top := 0.0
	Input.action_press("jump")
	for i in 80:
		if i == ticks:
			Input.action_release("jump")
		await physics_frame
		top = maxf(top, _player.global_position.y + _feet)
	Input.action_release("jump")
	return top

func _stand(x: float) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(FAR + x, 0.02 - _feet, FAR)
	_player.reset_physics_interpolation()
	await _ticks(20)

## At full speed to the right, from 8 m left of the middle.
func _run_right() -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(FAR - 8.0, 0.02 - _feet, FAR)
	_player.reset_physics_interpolation()
	Input.action_press("move_right")
	Input.action_press("run")
	await _ticks(60)

func _tap(button: String, ticks: int) -> void:
	Input.action_press(button)
	await _ticks(ticks)
	Input.action_release(button)
	await _ticks(4)

## With real key events, so that C and Space are what does it.
func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func _double_tap() -> void:
	for i in 2:
		_key(KEY_SPACE, true)
		await _ticks(3)
		_key(KEY_SPACE, false)
		await _ticks(5)

## In Build mode a double tap flies, in Explore it does not.
func _check_flying(main: Node) -> void:
	var height := func() -> float: return _player.global_position.y + _feet
	_ground()
	for x in range(-2, 3):
		for z in range(-2, 3):
			_put(Vector3i(x, 12, z), "cube", 0)       # a ceiling
	_world.rebuild_all()
	await _ticks(2)
	await _stand(0.0)
	await _double_tap()
	await _ticks(60)
	_expect(not _player._flying and _player.is_on_floor(), "no flying in Explore")
	main.get_node("ModeManager").set_mode(1)
	await _stand(0.0)
	await _tap("jump", 3)
	await _ticks(60)
	await _tap("jump", 3)
	await _ticks(60)
	_expect(not _player._flying and _player.is_on_floor(), "two jumps, one after the other, are jumps")
	await _double_tap()
	var from: float = height.call()
	await _ticks(60)
	_expect(_player._flying and absf(height.call() - from) < 0.1, "Space twice: in the air, and stays at %.2f m" % height.call())
	_key(KEY_SPACE, true)
	await _ticks(30)
	var up: float = height.call() - from
	await _ticks(150)
	_key(KEY_SPACE, false)
	_expect(up > 2.0 and height.call() < 12.0 and height.call() > 9.5, "Space goes up (%.1f m in half a second), and not through a ceiling (%.1f)" % [up, height.call()])
	await _ticks(10)
	_player.rotation.y = 0.0
	var at: Vector3 = _player.global_position
	Input.action_press("move_right")
	await _ticks(60)
	Input.action_release("move_right")
	await _ticks(10)
	var went: Vector3 = _player.global_position - at
	_expect(went.x > 5.0 and absf(went.y) < 0.05 and _player.velocity.length() < 0.01, "level, %.1f m in a second, and it stops" % went.x)
	_key(KEY_C, true)
	await _ticks(20)
	_key(KEY_C, false)
	await _ticks(20)
	var low: float = height.call()
	await _ticks(20)
	_expect(_player._flying and low < 10.0 and absf(height.call() - low) < 0.02, "C goes down, and let go it stays")
	_key(KEY_C, true)
	await _ticks(150)
	_key(KEY_C, false)
	_expect(not _player._flying and _player.is_on_floor(), "down on the ground it walks again")
	await _double_tap()
	_key(KEY_SPACE, true)
	await _ticks(40)
	_key(KEY_SPACE, false)
	await _ticks(30)
	await _double_tap()
	_expect(not _player._flying, "Space twice again: it falls")
	await _ticks(90)
	await _double_tap()
	main.get_node("ModeManager").set_mode(0)
	await _ticks(60)
	_expect(not _player._flying and _player.is_on_floor(), "back in Explore it is on the ground")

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
			var went := await _walk(Vector3(before) - Vector3(FAR, 0, FAR), way[0], false, 110)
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
	# `ticks` are for a walk of 6 m/s and a run of 12: as far at the speeds set now
	var movement: MovementSettings = _player.movement
	ticks = ceili(ticks * (12.0 / movement.run_speed if running else 6.0 / movement.walk_speed))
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
