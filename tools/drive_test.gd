extends SceneTree
## File > New > Driving strip: it opens, is kept in a saved map, and goes with the next one; the car is got
## into and out of with E, and goes as fast as each vehicle's engine should. Headless:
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

	_expect(_strip.cars.size() == ObjectRegistry.vehicles().size() and _strip.cars.size() >= 6 and _strip.cars.all(func(its: Car) -> bool:
		return absf(its.position.y) < 0.12 and its.global_basis.y.y > 0.999), "one of each vehicle stands there: %d" % _strip.cars.size())

	_player._put_at(car.global_transform * Vector3(-car.wide * 0.5 - 0.6, 0.0, 0.0))
	await _ticks(5)
	await _press("interact")
	_expect(car.driver == _player and RoadVehicle.cockpit_of(car).at_spot("Driver") == _player._character and car._camera.current, "E gets in")
	var began_at := Time.get_ticks_msec()             # worked out on a thread of its own: in real time, not the game's
	while not _player._character.gripping and Time.get_ticks_msec() - began_at < 15000:
		await physics_frame
	print("  the hands took %d ms" % (Time.get_ticks_msec() - began_at))
	_expect(_player._character.gripping, "hands on the wheel")
	await _press("engine")
	var window: EngineWindow = _main.get_node("Interact")._engines
	_expect(window.visible and "mph" in window._tiles["pony-six"].text and window._tiles["muscle-v12"].disabled, "Q opens the engines, each with how fast it goes")
	await _press("engine")
	_expect(not window.visible and _player.control_enabled, "and closes them")
	var starts := {}
	var tops := {}
	for run: Array in [["kei", "kei-three"], ["ute", "small-utility-engine"], ["pony", "pony-six"], ["muscle", "muscle-v12"], ["truck", "truck-six"], ["gun-truck", "v8"]]:
		car.let_out()
		car.position = Vector3(40.0, 0.05, 6600.0)
		car.linear_velocity = Vector3.ZERO
		car = _strip.cars[_strip.cars.find_custom(func(its: Car) -> bool: return its.object["id"] == run[0])]
		car.set_engine("Engine", run[1])
		car.position = Vector3(2.2, 0.05, 5900.0)
		car.rotation = Vector3.ZERO
		car.reset_physics_interpolation()
		car.take(_player)
		var should := Car.top_speed(car.facts, car._kw)
		Input.action_press("move_up")
		var to_60 := 0.0                                # mph
		for i in 1100:
			if i == 720:                              # the rest of the way at once: it must hold that speed
				car.linear_velocity = Vector3.FORWARD * should
			await physics_frame
			if to_60 == 0.0 and car.speed() * Car.MPH > 60.0:
				to_60 = i / 60.0
		starts[run[0]] = to_60
		tops[run[0]] = car.speed() * Car.MPH
		print("  %s, %s: %.0f mph, to 60 in %.1f s" % [run[0], run[1], tops[run[0]], to_60])
		_expect(absf(car.speed() - should) < 1.0 and absf(car.position.x - 2.2) < 1.5 and car.global_basis.y.y > 0.99,
			"as fast as its engine should make it (%.0f), straight, on its wheels (x %.2f)" % [should * Car.MPH, car.position.x])
		await _steer(car)
		if run[0] != "gun-truck":
			Input.action_release("move_up")
	_expect(tops["pony"] >= 120.0, "the pony car does 120 mph")
	_expect(tops["ute"] < 32.0, "a small engine goes in a ute, and is slow")
	_expect(_strip.car == car and _strip._time < 30.0, "the panel times the one that is driven")
	await _press("interact")
	_expect(car.driver == _player, "nobody gets out at full speed")
	var from := car.position
	var fast := car.speed()
	Input.action_release("move_up")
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
	for i in 120:
		await physics_frame
		least = minf(least, car.global_basis.y.y)
	Input.action_release("move_left")
	_expect(wrapf(car.global_rotation.y - was, -PI, PI) > 0.1 and least > 0.97, "  it steers left at full speed without tipping (%.0f degrees in 2 s, upright %.3f)" % [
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
