extends SceneTree
## Engines in things: a pump jack runs by the one in it; E opens the window; engines dragged by mouse in,
## out and over each other; too big, too weak; saved, copied, and stood on a stand. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/engine_test.gd

const JACK := Vector3i.ZERO

var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _objects: PlacedObjects
var _window: EngineWindow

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
	root.size = Vector2i(1152, 648)                   # the game's own window; headless it is 64 pixels
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	_objects = main.get_node("Objects")
	_window = main.get_node("Interact")._engines
	_world.new_map(24)
	_world.edit("jack", {}, {JACK: {"id": "pump-jack", "turn": 0}})
	await _ticks(5)
	var shaft: Vector3 = _objects.mounts_at(JACK)[0]
	_player._put_feet(Vector3(shaft.x + 1.6, 0.05, shaft.z))
	await _ticks(20)
	await _check_runs()
	await _check_window()
	await _check_drags()
	_check_kept()
	print("engines: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _press(action: String) -> void:
	for down in [true, false]:
		var key: InputEvent = InputMap.action_get_events(action)[0].duplicate()
		key.pressed = down
		Input.parse_input_event(key)
		await _ticks(2)

func _mouse(at: Vector2, button: MouseButton = MOUSE_BUTTON_NONE, down: bool = false, held: bool = false) -> void:
	var event: InputEventMouse
	if button:
		event = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = down
	else:
		event = InputEventMouseMotion.new()
		event.relative = Vector2(8, 8)
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held or down else 0
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await _ticks(1)

func _middle(of: Control) -> Vector2:
	return Vector2(_window.position) + of.get_global_rect().get_center()

func _drag(from: Control, to: Control) -> void:
	for one in [from, to]:
		if one.get_parent() is GridContainer:         # as the wheel would, to a row further down
			(one.get_parent().get_parent() as ScrollContainer).ensure_control_visible(one)
	await _ticks(2)
	var a := _middle(from)
	var b := _middle(to)
	await _mouse(a)
	await _mouse(a, MOUSE_BUTTON_LEFT, true)
	for i in range(1, 6):
		await _mouse(a.lerp(b, i / 5.0), MOUSE_BUTTON_NONE, false, true)
	await _mouse(b, MOUSE_BUTTON_LEFT, false)

func _tile(id: String) -> Button:
	return _window._tiles[id]

func _box() -> Button:
	return _window._boxes["Engine"][1]

func _says() -> String:
	return _window._boxes["Engine"][2].text

func _jack() -> Node3D:
	return _objects._nodes[JACK][2]

## [the engine turns, the pump goes], over half a second.
func _goes() -> Array:
	var one := _jack()
	var engines := EngineMount.engines_in(one)
	var places := func(parts: Array) -> Array: return parts.map(func(part: Node3D) -> Transform3D: return part.global_transform)
	var its: Array = engines[0].find_children("*", "MeshInstance3D", true, false) if engines else []
	var pump: Array = EngineMount.own(one, "*", "MeshInstance3D")
	var before := [places.call(its), places.call(pump)]
	await _ticks(30)
	return [places.call(its) != before[0], places.call(pump) != before[1]]

func _check_runs() -> void:
	_expect(await _goes() == [true, true], "a new pump jack has its engine, and both go")
	var engine := EngineMount.engines_in(_jack())[0]
	_expect(engine.find_children("Stand", "", true, false).is_empty(), "its own engine has its feet on the frame: no stand")

func _check_window() -> void:
	var interact: Interact = _objects.get_parent().get_node("Interact")
	_expect(interact._note.visible and interact._text.text == "E   Engine", "a note by the engine says E")
	await _press("interact")
	_expect(_window.visible and not _player.control_enabled, "E opens the window, and the player waits")
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	_expect(screen.encloses(Rect2(_window.position, _window.size)), "it fits the screen (%s of %s)" % [_window.size, screen.size])
	await _press("interact")
	_expect(not _window.visible and _player.control_enabled, "E closes it")
	await _press("interact")
	_expect(_window._tiles.size() == ObjectRegistry.engines().size() and _window._tiles.size() >= 8, "every engine is there: %d" % _window._tiles.size())

func _check_drags() -> void:
	_expect(_tile("muscle-v12").disabled and "too big" in _tile("muscle-v12").text, "the large V12 is dimmed, and says it is too big")
	await _drag(_tile("muscle-v12"), _box())
	_expect(_window._engine_at(_window._boxes["Engine"][0]) == "single-cylinder", "and cannot be dragged there")
	await _drag(_tile("v8"), _box())
	_expect(EngineMount.engines_in(_jack()).size() == 1 and "V8" in _says() and await _goes() == [true, true], "a V8 dragged there takes the place, and pumps")
	await _drag(_tile("small-utility-engine"), _box())
	_expect("Too weak" in _says() and await _goes() == [true, false], "the small engine runs, and the pump stands still: it says too weak")
	var stand := EngineMount.engines_in(_jack())[0].find_children("Stand", "", true, false)
	_expect(stand.size() == 1, "it is on a stand")
	await _drag(_box(), _tile("v8"))
	_expect("Empty" in _says() and EngineMount.engines_in(_jack()).is_empty() and await _goes() == [false, false], "dragged out, nothing goes")
	await _drag(_tile("inline-four"), _box())
	_expect(await _goes() == [true, true], "and with another in it goes again")
	await _press("interact")

func _check_kept() -> void:
	const FILE := "user://engine_test.vox"
	VoxelSave.save_world(_world, FILE, {"objects": _world.objects})
	_world.new_map(24)
	VoxelSave.load_world(_world, FILE)
	DirAccess.remove_absolute(FILE)
	_expect(VoxelSave.last_meta["objects"][JACK].get("engines") == {"Engine": "inline-four"}, "a map saved and opened again has which engine")
	var odd: Dictionary = VoxelSave._objects_in({JACK: {"id": "pump-jack", "turn": 0, "engines": {"Engine": 7}}})
	_expect(not odd[JACK].has("engines"), "what is no engine's name in a file is left out")
	_world.edit("gone", {}, {JACK: {"id": "pump-jack", "turn": 0, "engines": {"Engine": "no-such"}}} )
	_expect(EngineMount.engines_in(_jack()).is_empty(), "an engine there is no more: an empty place")
