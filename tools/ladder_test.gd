extends SceneTree
## Ladders: up, onto the floor at the top, back down over its edge, leaping off, and hands and feet
## on the rungs. It drives the game's own player with its own input. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/ladder_test.gd

const HIGH := 5
## By the ladder's turn: the keys at it, and away from it.
const KEYS := [["move_down", "move_up"], ["move_right", "move_left"], ["move_up", "move_down"], ["move_left", "move_right"]]
var _failed := 0
var _world: Node
var _player: CharacterBody3D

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
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	main.get_node("CameraRig").camera_rotate_degrees = 0.0
	await _ticks(5)
	for turn in 4:
		await _check_up_and_down(turn)
	await _check_hold()
	await _check_leap()
	await _check_shut()
	await _check_low()
	for turn in 4:
		await _check_roof(turn, "ladder-quarter", "slab-quarter", 0.25)
	await _check_roof(1, "ladder-half", "slab-half", 0.5)
	await _check_air()
	await _check_build(main)
	await _check_street(main)
	print("ladders: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _into(turn: int) -> Vector3:
	return Basis(Vector3.UP, turn * PI * 0.5) * Vector3.BACK

## A block of a building, so high, with a ladder of so many pieces in the middle of one side.
func _set_up(turn: int, high: int = HIGH, pieces: int = HIGH, from: int = 0) -> void:
	for action: String in ["move_up", "move_down", "move_left", "move_right", "jump", "run"]:
		Input.action_release(action)
	_player._leave_ladder()
	_world.new_map(24)
	var into := Vector3i(_into(turn).round())
	var cells := {}
	for deep in range(1, 7):
		for side in range(-3, 4):
			for y in high:
				cells[into * deep + Vector3i(into.z, 0, into.x) * side + Vector3i(0, y, 0)] = \
					Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("concrete"), 0)
	var objects := {}
	for y in pieces:
		objects[Vector3i(0, from + y, 0)] = {"id": "ladder", "turn": turn}
	_world.edit("ladder", cells, objects)
	await _ticks(3)

func _stand(at: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player._ledge = null
	_player._put_feet(at + Vector3.UP * 0.02)
	_player.reset_physics_interpolation()
	await _ticks(45)

func _feet() -> Vector3:
	return _player._feet()

## Hold a key until something is so, or for so long. The ticks it took, or -1.
func _until(key: String, so: Callable, most: int = 500) -> int:
	Input.action_press(key)
	for i in most:
		if so.call():
			return i
		await physics_frame
	return -1

func _check_up_and_down(turn: int) -> void:
	await _set_up(turn)
	var into := _into(turn)
	var facing: String = ObjectRegistry.FACES[turn]
	await _stand(-into * 2.0)
	var most := 0.0
	var last := _feet()
	Input.action_press(KEYS[turn][0])
	var ticks := -1
	for i in 600:
		await physics_frame
		most = maxf(most, _feet().distance_to(last))
		last = _feet()
		if _player.is_on_floor() and _feet().y > HIGH - 0.05 and not _player._ladder and not _player._ledge:
			ticks = i
			break
	Input.action_release(KEYS[turn][0])
	_expect(ticks > 0, "facing %s: up %d m and onto the top, steering at it, in %.1f s" % [facing, HIGH, ticks / 60.0])
	_expect(most < 0.15, "  without a jump on the way (most in a tick: %.3f m)" % most)
	await _ticks(20)
	_expect(_feet().dot(into) > 0.5 and absf(_feet().y - HIGH) < 0.05, "  and stands there")

	await _stand(into * 1.6 + Vector3.UP * HIGH)
	var on := await _until(KEYS[turn][1], func() -> bool: return _player._ladder != null, 120)
	_expect(on >= 0, "  over the edge it gets on")
	most = 0.0
	last = _feet()
	for i in 600:
		await physics_frame
		most = maxf(most, _feet().distance_to(last))
		last = _feet()
		if not _player._ladder:
			break
	_expect(not _player._ladder and _feet().y < 0.2 and most < 0.15, "  down to the ground, holding the same key (feet %.2f, most in a tick %.3f)" % [_feet().y, most])
	await _ticks(30)
	_expect(not _player._ladder and absf(_feet().y) < 0.05, "  and is off it")
	Input.action_release(KEYS[turn][1])

	# up is the up key, whichever way it faces
	await _stand(-into * 0.8)
	await _until(KEYS[turn][0], func() -> bool: return _player._ladder != null, 60)
	Input.action_release(KEYS[turn][0])
	await _ticks(20)
	var before := _feet().y
	Input.action_press("move_up")
	await _ticks(60)
	Input.action_release("move_up")
	var up := _feet().y - before
	Input.action_press("move_down")
	await _ticks(30)
	Input.action_release("move_down")
	_expect(up > 1.0 and up < 1.4 and _feet().y < before + up - 0.4, "  the up key is up (%.2f m in a second) and the down key down" % up)

## Let go of the keys it stays, its hands and feet on rungs.
func _check_hold() -> void:
	await _set_up(2)
	await _stand(Vector3(0, 0, 0.8))
	await _until("move_up", func() -> bool: return _player._ladder != null, 60)
	var worst := 0.0
	var skeleton: Skeleton3D = _player._character.rig.skeleton
	for stop in 5:
		Input.action_press("move_up")
		await _ticks(17 + stop * 5)
		Input.action_release("move_up")
		await _ticks(40)
		var before := _feet().y
		await _ticks(20)
		if absf(_feet().y - before) > 0.001:
			_expect(false, "it does not stay: %.3f" % (_feet().y - before))
		await skeleton.skeleton_updated              # the pose with the limbs put on the rungs
		for bone: String in ["hand_L", "hand_R", "foot_L", "foot_R"]:
			var at := skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin)
			if bone.begins_with("foot"):
				at.y -= skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin.y
			var off := absf(fposmod(at.y - Ladder.FIRST + 0.125, Ladder.RUNG) - 0.125)
			worst = maxf(worst, off)
	_expect(_player._ladder != null, "let go of the keys, it stays on")
	_expect(worst < 0.03, "hands and feet are on rungs, at most %.3f m off" % worst)

func _check_leap() -> void:
	Input.action_press("jump")
	await _ticks(3)
	Input.action_release("jump")
	var off := _player._ladder == null
	await _ticks(90)
	_expect(off and _feet().z > 0.8 and absf(_feet().y) < 0.05, "a jump leaps off, away from the wall (to %.1f m)" % _feet().z)

## A block over the ladder, and a wall with no top in reach.
func _check_shut() -> void:
	await _set_up(2)
	_world.edit("lid", {Vector3i(0, HIGH, 0): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("concrete"), 0)})
	await _stand(Vector3(0, 0, 0.8))
	await _until("move_up", func() -> bool: return false, 400)
	_expect(_player._ladder != null and _feet().y + _player._height() < HIGH + 0.02, "a block over it stops the head (%.2f)" % (_feet().y + _player._height()))
	await _set_up(2, 9)
	await _stand(Vector3(0, 0, 0.8))
	await _until("move_up", func() -> bool: return false, 400)
	_expect(_player._ladder != null and _feet().y < HIGH - 0.5, "with no floor at its top it stays on the ladder (%.2f)" % _feet().y)
	Input.action_release("move_up")

## One piece, up one block; and one that is taken away.
func _check_low() -> void:
	await _set_up(2, 1, 1)
	await _stand(Vector3(0, 0, 1.0))
	var ticks := await _until("move_up", func() -> bool: return _feet().y > 0.98 and _player.is_on_floor(), 200)
	_expect(ticks > 0, "up a ladder of one piece")
	await _set_up(2)
	await _stand(Vector3(0, 0, 0.8))
	await _until("move_up", func() -> bool: return _feet().y > 2.0, 300)
	Input.action_release("move_up")
	_world.edit("gone", {}, {Vector3i(0, 0, 0): {}, Vector3i(0, 1, 0): {}, Vector3i(0, 2, 0): {}, Vector3i(0, 3, 0): {}, Vector3i(0, 4, 0): {}})
	await _ticks(90)
	_expect(_player._ladder == null and absf(_feet().y) < 0.05, "a ladder taken away drops who is on it")

## One that ends above the ground is jumped to, and going down it drops at its end.
## A house with a thin roof on it, and a short ladder on top of the whole ones, which ends level with the roof.
func _check_roof(turn: int, short: String, slab: String, thick: float) -> void:
	await _set_up(turn, 2, 2)
	var into := Vector3i(_into(turn).round())
	var roof := {}
	for deep in range(1, 7):
		for side in range(-3, 4):
			roof[into * deep + Vector3i(into.z, 0, into.x) * side + Vector3i(0, 2, 0)] = \
				Vector3i(ShapeRegistry.get_id(slab), MaterialRegistry.get_id("concrete"), 0)
	_world.edit("roof", roof, {Vector3i(0, 2, 0): {"id": short, "turn": turn}})
	await _ticks(3)
	var ladder := Ladder.at(_world, Vector3i.ZERO)
	_expect(absf(ladder.top - 2.0 - thick) < 0.03, "%s, facing %s: it ends at the roof (%.2f)" % [short, ObjectRegistry.FACES[turn], ladder.top])
	await _stand(_into(turn) * -2.0)
	var up := func() -> bool: return _player.is_on_floor() and _feet().y > 1.95 + thick and not _player._ladder and not _player._ledge
	var ticks := await _until(KEYS[turn][0], up, 400)
	Input.action_release(KEYS[turn][0])
	await _ticks(20)
	_expect(ticks > 0 and absf(_feet().y - 2.0 - thick) < 0.05, "  up onto the roof (%d ticks, feet %.2f)" % [ticks, _feet().y])
	await _stand(_into(turn) * 1.6 + Vector3.UP * (2.0 + thick))
	var on := await _until(KEYS[turn][1], func() -> bool: return _player._ladder != null, 120)
	var off := await _until(KEYS[turn][1], func() -> bool: return _player._ladder == null, 400)
	await _ticks(20)
	Input.action_release(KEYS[turn][1])
	_expect(on >= 0 and off > 30 and _feet().y < 0.1, "  and over the edge, down the ladder (on %d, off %d, feet %.2f)" % [on, off, _feet().y])

func _check_air() -> void:
	await _set_up(2, HIGH, HIGH - 1, 1)
	await _stand(Vector3(0, 0, 0.9))
	Input.action_press("jump")
	var ticks := await _until("move_up", func() -> bool: return _player._ladder != null, 60)
	Input.action_release("jump")
	Input.action_release("move_up")
	_expect(ticks > 0, "jumped to, one that ends 1 m up is caught")
	await _ticks(20)
	await _until("move_down", func() -> bool: return _player._ladder == null, 200)
	await _ticks(60)
	Input.action_release("move_down")
	_expect(absf(_feet().y) < 0.05, "and let go of at its end")

func _check_build(main: Node) -> void:
	await _set_up(2)
	main.get_node("ModeManager").set_mode(1)
	_player.rotation.y = 0.0
	await _stand(Vector3(0, 0, 1.0))
	var ticks := await _until("move_up", func() -> bool: return _feet().y > HIGH - 0.05 and _player.is_on_floor(), 500)
	_expect(ticks > 0 and absf(_player.rotation.y) < 0.01, "in Build mode too, looking where one looks")
	Input.action_release("move_up")
	main.get_node("ModeManager").set_mode(0)

func _check_street(main: Node) -> void:
	_world.generate_map(MapGenParams.for_map(["street"] as Array[String], 96, 0))
	await _ticks(5)
	for x: int in [-35, -31]:
		await _stand(Vector3(x, 0, 20.4))
		var ticks := await _until("move_up", func() -> bool: return _feet().y > 6.2 and _player.is_on_floor(), 700)
		_expect(ticks > 0, "up the street's tank at %d (feet %.2f)" % [x, _feet().y])
		Input.action_release("move_up")
		await _ticks(10)
		ticks = await _until("move_down", func() -> bool: return _feet().y < 0.05 and not _player._ladder and _player.is_on_floor(), 700)
		_expect(ticks > 200, "and down it, not a fall (%.1f s)" % (ticks / 60.0))
		Input.action_release("move_down")
