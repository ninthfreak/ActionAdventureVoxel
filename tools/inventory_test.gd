extends SceneTree
## The inventory: its window, by key and by mouse as a person drags, what is then on the body, F, and
## what happens to it on a ladder. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/inventory_test.gd

var _failed := 0
var _player: CharacterBody3D
var _who: GameCharacter
var _inventory: Inventory
var _window: InventoryWindow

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
	_player = main.get_node("Player")
	_who = _player._character
	_inventory = main.get_node("Inventory")
	_window = _inventory._window
	main.get_node("VoxelWorld").new_map(24)
	_player._put_feet(Vector3(0, 0.05, 0))
	await _ticks(10)
	await _check_window()
	await _check_drags()
	await _check_both_hands()
	await _check_ladder()
	await _check_modes(main)
	print("inventory: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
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
	var a := _middle(from)
	var b := _middle(to)
	await _mouse(a)
	await _mouse(a, MOUSE_BUTTON_LEFT, true)
	for i in range(1, 6):
		await _mouse(a.lerp(b, i / 5.0), MOUSE_BUTTON_NONE, false, true)
	await _mouse(b, MOUSE_BUTTON_LEFT, false)

func _tile(id: String) -> Button:
	return _window._tiles[id]

func _box(spot: String) -> Button:
	return _window._boxes[spot]

## The body has what the inventory says, and each item is in one place.
func _agrees() -> bool:
	for spot: String in Inventory.SPOTS:
		var has := _who.held_in(spot) if spot in Inventory.HANDS else _who.carried_at(spot)
		if has != _inventory.at(spot):
			return false
	var places := _inventory.equipped.values()
	return places.all(func(id: String) -> bool: return id != "" and places.count(id) == 1)

func _check_window() -> void:
	var held := 0
	for item: GarmentItem in _who.game_file.items.values():
		held += int(item.is_held())
	_expect(_inventory.items.size() == held and held >= 13 and "standard_rifle" in _inventory.items and "torch" in _inventory.items,
		"one of every held item: %d" % held)
	await _press("inventory")
	_expect(_window.visible and not _player.control_enabled, "I opens the window, and the player waits")
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	_expect(screen.encloses(Rect2(_window.position, _window.size)), "it fits the screen (%s of %s)" % [_window.size, screen.size])
	await _press("inventory")
	_expect(not _window.visible and _player.control_enabled, "I closes it")
	await _press("inventory")

func _check_drags() -> void:
	await _drag(_tile("small_pistol"), _box("hip_R"))
	_expect(_inventory.at("hip_R") == "small_pistol" and _agrees(), "a pistol dragged from the grid is at the right hip")
	_expect(_tile("small_pistol").disabled and _tile("small_pistol").text == "Right hip", "its square in the grid says so")
	await _drag(_box("hip_R"), _box("hip_L"))
	_expect(_inventory.at("hip_L") == "small_pistol" and _inventory.at("hip_R") == "mantle_torch" and _agrees(), "hip to hip, the two change places")
	await _drag(_box("hip_R"), _box("L"))
	_expect(_who.held_in("L") == "mantle_torch" and _who.rig.lights().size() == 1 and _agrees(), "the flashlight in the left hand is lit")
	await _drag(_tile("torch"), _box("L"))
	_expect(_inventory.at("L") == "torch" and _inventory.where("mantle_torch") == Inventory.PACK and _agrees(), "a full box: what was there goes to the pack")
	await _drag(_box("L"), _tile("torch"))
	_expect(_inventory.at("L") == "" and not _tile("torch").disabled and _agrees(), "dragged back to the grid it is put away")
	await _drag(_box("hip_L"), _box("hip_L"))
	_expect(_inventory.at("hip_L") == "small_pistol" and _agrees(), "dropped where it was it stays")
	await _drag(_box("back"), _box("R"))
	_expect(_inventory.equipped.size() == 1 and _agrees(), "an empty box has nothing to drag")
	for id in _inventory.items:
		for spot in Inventory.SPOTS:
			_inventory.put(id, spot)
			var may := not (_inventory.takes_both_hands(id) and spot in ["hip_L", "hip_R"])
			if not _agrees() or (_inventory.at(spot) == id) != may:
				_expect(false, "%s at %s" % [id, spot])
		_inventory.put(id, Inventory.PACK)
	_expect(_agrees(), "every item can be at every place, but none for both hands at a hip")

func _check_both_hands() -> void:
	for id: String in _inventory.equipped.values():
		_inventory.put(id, Inventory.PACK)
	await _drag(_tile("mantle_torch"), _box("L"))
	await _drag(_tile("standard_rifle"), _box("R"))
	_expect(_inventory.at("R") == "standard_rifle" and _inventory.at("L") == "" and _agrees(), "a rifle takes both hands: the left one's flashlight goes to the pack")
	_expect(_box("L").disabled and _box("L").tooltip_text.contains("both hands"), "the left box shows the rifle dimmed, and says why")
	await _drag(_tile("mantle_torch"), _box("L"))
	_expect(_inventory.at("L") == "mantle_torch" and _inventory.at("R") == "" and _agrees(), "taking the flashlight in the left puts the rifle away")
	await _drag(_box("L"), _box("hip_L"))
	await _drag(_tile("standard_rifle"), _box("R"))
	await _drag(_box("R"), _box("hip_R"))
	_expect(_inventory.at("R") == "standard_rifle" and _inventory.at("hip_R") == "" and _agrees(), "a hip box does not take the rifle")
	var a := _middle(_box("R"))
	await _mouse(a, MOUSE_BUTTON_LEFT, true)
	await _mouse(a + Vector2(0, 60), MOUSE_BUTTON_NONE, false, true)
	await _mouse(a + Vector2(0, 90), MOUSE_BUTTON_NONE, false, true)
	_expect(_box("hip_R").modulate.a < 0.5 and _box("back").modulate.a == 1.0 and _window._help.text.contains("both hands"), "dragged, the hips are dimmed and the top line says why")
	await _mouse(a + Vector2(0, 90), MOUSE_BUTTON_LEFT, false)
	_expect(_box("hip_R").modulate.a == 1.0 and _window._help.text == InventoryWindow.HELP, "and let go, all is as before")
	await _drag(_box("hip_L"), _box("R"))
	_expect(_inventory.at("R") == "mantle_torch" and _inventory.at("back") == "standard_rifle" and _agrees(), "the flashlight dragged from the hip onto it: the rifle goes to the back")
	_inventory.put("mantle_torch", "hip_L")
	_inventory.put("standard_rifle", "R")
	_window.hide()
	await _press("use_item")
	_expect(_inventory.at("R") == "mantle_torch" and _inventory.at("back") == "standard_rifle" and _inventory.at("hip_L") == "" and _agrees(), "F draws the flashlight and puts the rifle on the back")
	await _press("use_item")
	_expect(_inventory.at("R") == "" and _inventory.at("hip_L") == "mantle_torch" and _agrees(), "F puts the flashlight back")
	_inventory.put("mantle_torch", Inventory.PACK)
	await _press("use_item")
	_expect(_inventory.at("R") == "standard_rifle" and _inventory.at("back") == "" and _agrees(), "with nothing at the hip F draws the rifle from the back")
	await _press("use_item")
	_expect(_inventory.at("R") == "" and _inventory.at("back") == "standard_rifle" and _agrees(), "and puts it back there")
	_inventory.put("standard_rifle", "R")
	_inventory.put("standard_rifle_side_lever", "back")
	_inventory.put("mantle_torch", "hip_L")
	await _press("use_item")
	_expect(_inventory.at("R") == "mantle_torch" and _inventory.where("standard_rifle") == Inventory.PACK and _agrees(), "with the back full the rifle goes to the pack")
	_inventory.put("standard_rifle_side_lever", Inventory.PACK)

func _check_ladder() -> void:
	_inventory.put("standard_rifle", "R")
	_player.set_physics_process(false)
	_player._ladder = Ladder.new()
	_inventory._physics_process(0.0)
	_expect(_who.held_in("R") == "" and _who.carried_at("back") == "standard_rifle", "on a ladder the rifle is on the back")
	_player._ladder = null
	_inventory._physics_process(0.0)
	_inventory.put("mantle_torch", "R")
	_inventory.put("standard_rifle", "back")
	_inventory.put("small_pistol", "hip_L")
	_inventory.put("standard_pistol", "L")
	_player.set_physics_process(false)
	_player._ladder = Ladder.new()
	_inventory._physics_process(0.0)
	_expect(_who.held_in("R") == "" and _who.held_in("L") == "", "on a ladder the hands are empty")
	_expect(_who.carried_at("hip_R") == "mantle_torch" and _who.gives_light("hip_R") and _who.carried_at("hip_L") == "small_pistol",
		"the flashlight hangs at the free hip, lit; nothing is pushed off its place")
	_player._ladder = null
	_player.set_physics_process(true)
	_inventory._physics_process(0.0)
	_expect(_agrees() and not _who.gives_light("hip_R") and _inventory.at("L") == "standard_pistol", "off it, all is in hand again")

func _check_modes(main: Node) -> void:
	var modes := main.get_node("ModeManager")
	modes.set_mode(1)
	await _ticks(2)
	await _press("inventory")
	_expect(_window.visible, "I opens it in Build mode too")
	await _press("inventory")
	_expect(not _window.visible and _player.control_enabled, "and closes it")
	modes.set_mode(2)
	await _ticks(2)
	await _press("inventory")
	_expect(not _window.visible, "not in God mode, where nobody is played")
	modes.set_mode(0)
