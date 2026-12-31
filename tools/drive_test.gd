extends SceneTree
## File > New > Driving strip: it opens, is kept in a saved map, and goes with the next one; the car is got
## into and out of with E, and goes as fast as each engine should. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/drive_test.gd

const SAVED := "user://maps/drive_test.vxel"
var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _strip: DriveStrip
var _main: Node

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _run() -> void:
	_main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	_world = _main.get_node("VoxelWorld")
	_player = _main.get_node("Player")
	_strip = _main.get_node("DriveStrip")
	var folk: Townsfolk = _main.get_node("Townsfolk")
	var fog: float = _strip._environment.fog_density
	await _ticks(5)
	_expect(not _world.strip and _strip.car == null and _strip.get_child_count() == 0, "the game does not start with it")

	var menu: Node = _main.get_node("MenuBar")
	menu._on_file_item(menu.FileItem.NEW)
	var dialog: NewMapDialog = menu._new_dialog
	dialog._checks["strip"].button_pressed = true
	_expect(dialog._checks["town"].disabled and dialog._checks["street"].disabled and dialog._size.disabled, "it is chosen alone")
	var began := Time.get_ticks_msec()
	dialog.get_ok_button().pressed.emit()
	print("  made in %.1f s, %d chunks" % [(Time.get_ticks_msec() - began) / 1000.0, _world.get_chunk_keys().size()])
	await _ticks(60)
	var car := _strip.car
	_expect(_player.is_on_floor() and absf(_feet()) < 0.05 and car.is_beside(_player.global_position) == false, "the player stands on the road (%.2f)" % _feet())
	_expect(car.position.y > -0.1 and car.position.y < 0.12 and car.linear_velocity.length() < 0.05, "the car stands on its wheels (%.3f)" % car.position.y)
	_expect(folk.people.is_empty(), "nobody else is there")

	_player._put_at(car.global_position + Vector3(-1.6, 0.0, 0.0))
	await _ticks(5)
	await _press("interact")
	_expect(car.driver == _player and _player._character.get_parent() == car._seat and car._camera.current, "E gets in")
	var tops := []
	var starts := []
	for engine in 3:
		car.engine = engine
		car.linear_velocity = Vector3.ZERO
		car.position = Vector3(2.2, 0.05, 5900.0)
		Input.action_press("move_up")
		var to_40 := 0.0
		for i in 1500:
			if i == 900:                              # the rest of the way at once: it must hold that speed
				car.linear_velocity = Vector3.FORWARD * [45.0, 80.0, 130.0][engine] / 3.6
			await physics_frame
			if to_40 == 0.0 and car.speed() * 3.6 > 40.0:
				to_40 = i / 60.0
		tops.append(car.speed() * 3.6)
		starts.append(to_40)
		print("  %s: %.0f km/h, to 40 in %.1f s" % [Car.ENGINES[engine][0], tops[-1], to_40])
		_expect(absf(car.position.x - 2.2) < 1.5 and car.global_basis.y.y > 0.99, "it goes straight, on its wheels (x %.2f)" % car.position.x)
		if engine == 1:
			await _steer(car)
			car.rotation = Vector3.ZERO
			car.angular_velocity = Vector3.ZERO
		Input.action_release("move_up")
	_expect(absf(tops[0] - 45.0) < 3.0 and absf(tops[1] - 80.0) < 3.0 and tops[2] > 115.0, "each engine has its speed")
	_expect(starts[0] > 2.5 * starts[1] and starts[1] > 1.4 * starts[2], "and a weaker one takes much longer to get going")
	await _press("interact")
	_expect(car.driver == _player, "nobody gets out at full speed")
	var from := car.position
	var fast := car.speed()
	Input.action_press("move_down")
	while car.speed() > 0.5:
		await physics_frame
	Input.action_release("move_down")
	print("  stops from %.0f km/h in %.0f m" % [fast * 3.6, from.distance_to(car.position)])
	Input.action_press("move_down")
	await _ticks(120)
	_expect(car.speed() < -1.0 and car.speed() > -5.0, "it backs up (%.1f m/s)" % car.speed())
	Input.action_release("move_down")
	Input.action_press("jump")
	await _ticks(90)
	Input.action_release("jump")
	await _press("interact")
	await _ticks(20)
	_expect(car.driver == null and _player.car == null and _player._character.get_parent() == _player and _player.is_on_floor()
		and absf(_feet()) < 0.05 and root.get_camera_3d() == _main.get_node("CameraRig/Camera3D"), "E gets out, onto the road")
	var stood := _player.global_position
	Input.action_press("move_left")
	await _ticks(30)
	Input.action_release("move_left")
	_expect(_player.global_position.distance_to(stood) > 0.5, "and walks off")

	car.position = Vector3(2.2, 0.05, 40.0)           # past the first city's gate, for the panel
	car.take(_player)
	Input.action_press("move_up")
	await _ticks(400)
	Input.action_release("move_up")
	_expect(_strip._passed.has(0) and _strip._text.text.contains("First city reached"), "the panel says when a city is reached")
	_main.get_node("ModeManager").set_mode(2)
	_expect(car.driver == null and _player.car == null, "another mode is out of the car")
	_main.get_node("ModeManager").set_mode(0)

	_world.save_map(SAVED)
	car.take(_player)
	_world.new_map(24)
	_main.get_node("ModeManager").put_player_at_start()
	await _ticks(30)
	_expect(_strip.get_child_count() == 0 and _strip.car == null and _player.car == null and _player.is_on_floor()
		and _strip._environment.fog_density == fog, "it goes with the next map, and the player stands in that")
	menu._on_open_selected(SAVED)
	await _ticks(30)
	_expect(_world.strip and _strip.car != null and _player.is_on_floor() and _player.global_position.z > 6000.0, "a saved one opens as it was")
	DirAccess.remove_absolute(SAVED)
	print("drive: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _steer(car: Car) -> void:
	var was := car.global_rotation.y
	Input.action_press("move_left")
	var least := 1.0
	for i in 180:
		await physics_frame
		least = minf(least, car.global_basis.y.y)
	Input.action_release("move_left")
	_expect(wrapf(car.global_rotation.y - was, -PI, PI) > 0.4 and least > 0.98, "it steers left at full speed without tipping (%.0f degrees in 3 s, upright %.3f)" % [
		rad_to_deg(wrapf(car.global_rotation.y - was, -PI, PI)), least])

func _feet() -> float:
	return _player.global_position.y + _player._feet_height()

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _press(action: String) -> void:
	for down: bool in [true, false]:
		var event := InputEventAction.new()
		event.action = action
		event.pressed = down
		Input.parse_input_event(event)
		await _ticks(2)
