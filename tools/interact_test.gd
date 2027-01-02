extends SceneTree
## E: doors opened and closed, walked through, saved; and the sun set. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/interact_test.gd

const FILE := "user://interact_test.vxel"
const DOOR := Vector3i(0, 0, 0)
var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _objects: PlacedObjects
var _interact: Interact
var _modes: Node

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
	_objects = main.get_node("Objects")
	_interact = main.get_node("Interact")
	_modes = main.get_node("ModeManager")
	await _ticks(5)
	for turn in 4:
		await _check_door(turn)
	await _check_shut_in()
	await _check_kept()
	await _check_who()
	await _check_closing_click(main)
	await _check_sun(main)
	print("interact: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

## A wall right across with a door in it, facing the way of the turn.
func _set_up(turn: int) -> void:
	_world.new_map(24)
	var cells := {}
	for i in range(-6, 7):
		for y in 4:
			if i != 0 or y > 1:
				cells[Vector3i(i, y, 0) if turn % 2 == 0 else Vector3i(0, y, i)] = Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("concrete"), 0)
	_world.edit("wall", cells, {DOOR: {"id": "door", "turn": turn}})

func _stand(at: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player._put_feet(at + Vector3.UP * 0.02)
	_player.reset_physics_interpolation()
	await _ticks(5)

func _press_e() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.pressed = pressed
		Input.parse_input_event(key)
		await _ticks(2)

## Straight on for so long; how far that way it is then.
func _go(way: Vector3, ticks: int) -> float:
	var yaw: float = _player.get_node("../CameraRig").camera_rotate_degrees
	var stick := Basis(Vector3.UP, -deg_to_rad(yaw)) * way
	for one: Array in [["move_right", stick.x], ["move_left", -stick.x], ["move_down", stick.z], ["move_up", -stick.z]]:
		if one[1] > 0.0:
			Input.action_press(one[0], one[1])
	await _ticks(ticks)
	for one: String in ["move_right", "move_left", "move_down", "move_up"]:
		Input.action_release(one)
	await _ticks(20)
	return _player.global_position.dot(way)

func _check_door(turn: int) -> void:
	_set_up(turn)
	await _ticks(5)
	var out := Basis(Vector3.UP, turn * PI * 0.5) * Vector3.FORWARD     # the way its front looks
	for side: Vector3 in [out, -out]:
		var name_of := "turn %d, from the %s" % [turn, "front" if side == out else "back"]
		if _world.objects[DOOR].get("open"):
			_objects.toggle(DOOR)
			await _ticks(60)
		await _stand(side * 1.4)
		var shut := await _go(-side, 60)
		_expect(shut < 0.2, "%s: shut, it stops the player (%.2f)" % [name_of, shut])
		await _stand(side * 1.4)
		await process_frame
		_expect(_interact._note.visible and _interact._text.text.ends_with("Open"), "%s: the note says E opens it" % name_of)
		await _press_e()
		await _ticks(50)
		_expect(_world.objects[DOOR].get("open") == true and _interact._text.text.ends_with("Close"), "%s: E opens it" % name_of)
		var through := await _go(-side, 80)
		_expect(through > 0.9, "%s: open, the player walks through (%.2f)" % [name_of, through])

## E while standing in the doorway: nobody is pushed, and it blocks once the player is gone.
func _check_shut_in() -> void:
	_set_up(0)
	_objects.toggle(DOOR)
	await _ticks(60)
	await _stand(Vector3(0, 0, -0.35))
	var was := _player.global_position
	await _press_e()
	await _ticks(90)
	_expect(not _objects.is_open(DOOR) and _player.global_position.distance_to(was) < 0.05, "shut on the player: not pushed")
	var out := await _go(Vector3.BACK, 60)
	_expect(out > 0.9, "and not stuck (%.2f)" % out)
	var back := await _go(Vector3.FORWARD, 90)
	_expect(back < 0.2, "then it is in the way again (%.2f)" % back)

func _check_kept() -> void:
	_set_up(1)
	_objects.toggle(DOOR)
	await _ticks(60)
	_world.save_map(FILE)
	_objects.toggle(DOOR)
	await _ticks(60)
	_world.load_map(FILE)
	await _ticks(5)
	_expect(_objects.is_open(DOOR), "open in the file, open when it is opened again")
	var leaf: Node3D = _objects._nodes[DOOR][2].get_node("Door")
	_expect(absf(leaf.rotation_degrees.y) > 85.0, "and its leaf stands so (%.0f degrees)" % leaf.rotation_degrees.y)
	await _stand(Vector3(-1.4, 0, 0))
	_expect(await _go(Vector3.RIGHT, 80) > 0.9, "and one can walk through")
	_world.remove_object("no door", DOOR)
	_world.history.undo()
	await _ticks(3)
	_expect(_objects.is_open(DOOR), "taken away and put back by Undo, it is as it was")
	DirAccess.remove_absolute(FILE)

func _check_who() -> void:
	_set_up(0)
	_world.edit("another", {}, {Vector3i(2, 0, -2): {"id": "pipe-valve", "turn": 0}, Vector3i(-3, 0, -2): {"id": "telephone", "turn": 0}})
	await _stand(Vector3(2, 0, -3))
	_expect(_interact.target() == Vector3i(2, 0, -2), "a valve turns too")
	await _stand(Vector3(-3, 0, -2.6))
	_expect(_interact.target() == null, "a telephone does not open")
	await _stand(Vector3(0, 0, -4))
	_expect(_interact.target() == null, "nor does a door from 4 m off")
	await _stand(Vector3(0, 0, -1.2))
	_modes.set_mode(1)
	_player.rotation.y = PI                           # looks south, at it
	_expect(_interact.target() == DOOR, "Build: the door ahead")
	_player.rotation.y = 0.0
	_expect(_interact.target() == null, "Build: not the one behind")
	_modes.set_mode(2)
	_expect(_interact.target() == null, "God: none")
	_modes.set_mode(0)

## What the game hears of the mouse.
class Ear extends Node:
	var heard := 0
	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			heard += 1

## The click that closes a window does nothing else: in Build mode it would place a block.
func _check_closing_click(main: Node) -> void:
	var size_was := root.size
	root.size = Vector2i(1152, 648)
	_world.edit("signs", {}, {Vector3i(6, 0, 0): {"id": "sweep-board", "turn": 2}, Vector3i(9, 0, 0): {"id": "belt-wheel-small", "turn": 2},
		Vector3i(-9, 0, -9): {"id": "pump-jack", "turn": 0}})
	await _ticks(3)
	var ear := Ear.new()
	main.add_child(ear)
	await _click_beside()
	_expect(ear.heard == 1, "a click with no window open is heard")
	for at: Vector3i in [Vector3i(6, 0, 0), Vector3i(9, 0, 0), Vector3i(-9, 0, -9)]:
		ear.heard = 0
		_interact._use(at)
		await _ticks(2)
		var window: GameWindow = [_interact._signs, _interact._belts, _interact._engines].filter(func(one: GameWindow) -> bool: return one.visible)[0]
		var waits: bool = not _player.control_enabled
		await _click_beside()
		_expect(not window.visible and waits and _player.control_enabled and ear.heard == 0, "%s: a click beside its window closes it, and does nothing else" % _world.objects[at]["id"])
	ear.queue_free()
	_world.history.undo()
	root.size = size_was

func _click_beside() -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = Vector2(1140, 630)
		root.push_input(event)
		await _ticks(1)

func _check_sun(main: Node) -> void:
	var sun: Sun = main.get_node("Sun")
	var tuner: Node = main.get_node("CameraTuner")
	var sky: Environment = main.get_node("WorldEnvironment").environment
	var day := [sun.light_energy, sun.rotation_degrees, sky.ambient_light_energy]
	tuner._sun_slider.value = 180.0
	await _ticks(5)
	_expect(tuner._sun_label.text.contains("set") and sun.night() == 1.0, "the slider's end: %s" % tuner._sun_label.text)
	_expect(sun.light_energy < 0.3 and sky.ambient_light_energy < day[2] * 0.4 and sky.background_energy_multiplier < 0.1, "dark: the light, the shade and the sky")
	_expect(sun.basis.z.y > 0.5, "the moon is up")
	var ball: MeshInstance3D = sun.get_node("GasGiant")
	var dark_night := [sun.light_energy, sky.ambient_light_energy, sky.background_energy_multiplier]
	_expect(not ball.visible and not tuner._giant.disabled, "no gas giant until it is asked for")
	tuner._giant.button_pressed = true
	await _ticks(5)
	_expect(ball.visible and sun.light_energy > dark_night[0] * 2.0 and sky.ambient_light_energy > dark_night[1] * 2.0 \
		and sky.background_energy_multiplier > dark_night[2], "the giant is up: a brighter night")
	_expect(sun.light_energy < day[0] * 0.4, "and still a night")
	var toward: Vector3 = ball.material_override.get_shader_parameter("toward")
	_expect(toward.distance_to(sun.global_basis.z) < 0.01, "its light comes from where it stands")
	_modes.set_mode(2)
	_expect(not ball.visible, "God mode: no giant by day")
	_modes.set_mode(0)
	tuner._giant.button_pressed = false
	await _ticks(5)
	_expect(not ball.visible and is_equal_approx(sun.light_energy, dark_night[0]), "it is down, and dark again")
	tuner._giant.button_pressed = true
	_modes.set_mode(2)
	_expect(sun.night() == 0.0 and sky.background_energy_multiplier == 1.0, "God mode has the day to work in")
	_modes.set_mode(0)
	await _ticks(3)
	_expect(sun.night() == 1.0, "and it is night again after")
	tuner._sun_slider.value = roundf(-day[1].x)
	await _ticks(5)
	_expect(not ball.visible and tuner._giant.disabled and tuner._giant.text.contains("night"), "by day it is not there, and its box is gray and says why")
	_expect(is_equal_approx(sun.light_energy, day[0]) and sun.rotation_degrees.distance_to(day[1]) < 1.0 and absf(sky.ambient_light_energy - day[2]) < 0.01,
		"back to day, as it was (%s, now %s)" % [day, [sun.light_energy, sun.rotation_degrees, sky.ambient_light_energy]])
