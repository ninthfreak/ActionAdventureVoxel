extends SceneTree
## Objects in the world: put down and taken away in Build mode, undone, saved,
## bumped into, and stood there by Claude. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/objects_test.gd

const FILE := "user://objects_test.vxel"
var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _editor: Node
var _link: MapLink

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
	_editor = main.get_node("BlockEditor")
	_link = main.get_node("MapLink")
	_world.new_map(24)
	await _ticks(5)
	await _check_build(main)
	await _check_bump(main)
	_check_file()
	await _check_claude()
	await _check_cut(main)
	await _check_lamps(main)
	await _check_palettes(main)
	await _check_runs(main)
	await _check_inventory(main)
	print("objects: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

## Look from here to there and click. Headless there is no mouse to capture, which a click in
## Build mode asks for, so what the click calls is called.
func _click(from: Vector3, to: Vector3) -> void:
	_player.set_physics_process(false)
	_player.set_process(false)                       # it puts the camera at the eyes
	(_player.get_node("FPSCamera") as Camera3D).look_at_from_position(from, to)
	await _ticks(2)
	if _editor.tool == 0:
		_editor._place_block()
	else:
		_editor._delete_block()
	await _ticks(2)

func _check_build(main: Node) -> void:
	_player.global_position = Vector3(20, 1, 20)
	main.get_node("ModeManager").set_mode(1)
	_editor.select_object("kei")
	await _click(Vector3(0, 4, 6), Vector3(0.2, 0, 0.1))
	_expect(_world.objects == {Vector3i(0, 0, -1): {"id": "kei", "turn": 0}}, "a car put on the ground (%s)" % _world.objects)
	_expect(_world.object_at(Vector3i(1, 1, 1)) == Vector3i(0, 0, -1) and _world.object_at(Vector3i(2, 0, 0)) == null, "it is in 2 x 2 x 3 cells")
	await _click(Vector3(0, 6, 6), Vector3(3.0, 0, 2.6))
	_expect(_world.objects.size() == 2, "another beside it")
	_world.history.undo()
	await _click(Vector3(-6, 3, 0), Vector3(-0.9, 0, 0))
	_expect(_world.objects.size() == 1, "none where there is no room")
	_editor.select_block(Blocks.of("cube", "stone"))
	_world.edit("a wall", {Vector3i(-10, 0, 0): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("stone"), 0),
		Vector3i(-10, 1, 0): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("stone"), 0)})
	await _ticks(2)
	_editor.select_object("telephone")
	var faced := []
	for way: Vector3i in [Vector3i.FORWARD, Vector3i.LEFT, Vector3i.BACK, Vector3i.RIGHT]:
		var wall := Vector3(-10, 1.5, 0)
		await _click(wall + Vector3(way) * 3.0, wall)
		var at := Vector3i(-10, 1, 0) + way
		var front := ObjectRegistry.transform_of("telephone", at, _world.objects[at]["turn"]).basis * Vector3.FORWARD if _world.objects.has(at) else Vector3.ZERO
		faced.append(front.is_equal_approx(Vector3(way)))
	_expect(faced == [true, true, true, true], "on each side of a wall, its back to it")
	_editor.set_tool(1)
	await _click(Vector3(-10, 2, 3), Vector3(-10, 1.05, 1))
	_expect(_world.objects.size() == 4 and not _world.objects.has(Vector3i(-10, 1, 1)), "one taken away (%d)" % _world.objects.size())
	_world.history.undo()
	_expect(_world.objects.size() == 5, "and back again")
	for i in 5:
		_world.history.undo()
	_expect(_world.objects.keys() == [Vector3i(0, 0, -1)], "all undone but the car")
	_world.history.redo()
	_editor.select_block(Blocks.of("cube", "stone"))
	_expect(_editor.selected_object == "" and _editor.tool == 0, "a block chosen, and it builds with that")
	await _click(Vector3(0.5, 5, 0.6), Vector3(0.5, 0, 0.5))
	_expect(_world.objects.has(Vector3i(0, 0, -1)), "a block on the car leaves the car")

func _check_bump(main: Node) -> void:
	main.get_node("ModeManager").set_mode(0)
	_player.set_physics_process(true)
	_player.set_process(true)
	main.get_node("CameraRig").camera_rotate_degrees = 0.0
	_player._put_feet(Vector3(-4, 0.1, 0.5))
	_player.velocity = Vector3.ZERO
	await _ticks(20)
	Input.action_press("move_right")
	await _ticks(240)
	Input.action_release("move_right")
	_expect(_player.global_position.x < 0.2 and _player.global_position.x > -1.5, "a car stops the player (x %.2f)" % _player.global_position.x)
	var walkable: Walkable = main.get_node("Walkable")
	while walkable._changed or walkable._busy:
		await process_frame
	var map := _player.get_world_3d().navigation_map
	var way := NavigationServer3D.map_get_path(map, Vector3(-5, 0, 0.5), Vector3(6, 0, 0.5), true)
	var through := Array(way).any(func(at: Vector3) -> bool: return at.y < 0.6 and at.x > -0.3 and at.x < 1.3 and at.z > -1.3 and at.z < 1.3)
	var aside := Array(way).map(func(at: Vector3) -> float: return absf(at.z)).max() as float
	_expect(not through and aside > 1.5, "people walk around it (%.1f m aside)" % aside)

func _check_file() -> void:
	_world.edit("a lost one", {}, {Vector3i(5, 0, 5): {"id": "no-such-object", "turn": 1}})
	var before: Dictionary = _world.objects.duplicate(true)
	_world.save_map(FILE)
	_world.new_map(24)
	_expect(_world.objects.is_empty(), "a new map has none")
	_world.load_map(FILE)
	_expect(_world.objects == before and _world.object_at(Vector3i(1, 1, 1)) != null, "saved with the map, one there is no more too")
	DirAccess.remove_absolute(FILE)
	_world.regenerate(7)
	_expect(_world.objects.is_empty(), "another world has none")
	_world.history.undo()
	_expect(_world.objects == before, "and undone, they are back")

func _edit(steps: Array) -> Dictionary:
	return await _link.answer_to("edit_map", JSON.parse_string(JSON.stringify({"name": "Test", "steps": steps})))

func _check_claude() -> void:
	_expect(VoxelSave._objects_in({Vector3i.ZERO: {"id": "car", "turn": 1}}) == {Vector3i.ZERO: {"id": "kei", "turn": 1}}, "the car of an old map is a kei car")
	_world.new_map(24)
	var said := await _link.answer_to("list_blocks", {})
	_expect("kei (2 x 2 x 3" in said["text"] and "telephone" in said["text"], "Claude is told which there are")
	var answer := await _edit([{"do": "box", "from": [4, 0, 4], "to": [4, 0, 4], "material": "stone"},
		{"do": "object", "object": "telephone", "at": [4, 1, 4], "faces": "east"}, {"do": "object", "object": "kei", "at": [10, 0, 10], "faces": "west"}])
	_expect(answer["ok"] and _world.objects == {Vector3i(4, 1, 4): {"id": "telephone", "turn": 3}, Vector3i(9, 0, 10): {"id": "kei", "turn": 1}},
		"it puts them down (%s)" % answer["text"])
	said = await _link.answer_to("read_blocks", {"from": [0.0, 0.0, 0.0], "to": [12.0, 2.0, 12.0]})
	_expect("object telephone, in [4, 1, 4] to [4, 1, 4] (shown as air), faces east" in said["text"], "and reads where they are")
	for wrong: Dictionary in [{"do": "object", "object": "kei", "at": [10, 0, 9]}, {"do": "object", "object": "boat", "at": [0, 0, 0]},
			{"do": "object", "object": "kei", "at": [0, -3, 0]}, {"do": "object", "object": "kei", "at": [0, 0, 0], "faces": "up"}, {"do": "object"}]:
		answer = await _edit([wrong])
		_expect(not answer["ok"] and _world.objects.size() == 2, "not so: %s" % answer["text"].left(110))
	answer = await _edit([{"do": "copy", "from": [3, 0, 3], "to": [5, 2, 5], "to_corner": [-10, 0, -10], "turn": 1}])
	_expect(answer["ok"] and _world.objects.get(Vector3i(-9, 1, -9)) == {"id": "telephone", "turn": 0}, "a copy, turned, has its telephone")
	answer = await _edit([{"do": "object", "object": "telephone", "at": [0, 0, 0]}, {"do": "box", "from": [0, 0, 0], "to": [1, 0, 0], "material": "stone"},
		{"do": "ground", "from": [2, 2], "to": [12, 12], "y": -1}])
	_expect(answer["ok"] and _world.objects.keys() == [Vector3i(-9, 1, -9)], "built over, they are gone (%s)" % answer["text"].left(140))
	await _link.answer_to("undo_edit", {})
	_expect(_world.objects.size() == 3, "undone, back")
	answer = await _edit([{"do": "cells", "at": [[10, 0, 10]], "material": "air"}])
	_expect(answer["ok"] and _world.objects.size() == 2 and "1 objects" in answer["text"], "one taken away")

func _check_cut(main: Node) -> void:
	_world.new_map(24)
	_world.edit("two storeys", {}, {Vector3i(0, 0, 0): {"id": "telephone", "turn": 0}, Vector3i(0, 4, 0): {"id": "telephone", "turn": 0}})
	var shown := func(at: Vector3i) -> bool: return main.get_node("Objects")._nodes[at][2].get_meta("shown", true)
	main.get_node("ModeManager").set_mode(2)
	main.get_node("GodMode")._floor_slider.value = 0
	_expect(shown.call(Vector3i.ZERO) and not shown.call(Vector3i(0, 4, 0)), "God mode's floor 0 hides what stands on floor 1")
	main.get_node("GodMode")._floor_slider.value = Floors.MAX_FLOOR + 1
	_expect(shown.call(Vector3i(0, 4, 0)), "and All shows it")
	await _ticks(1)

func _check_lamps(main: Node) -> void:
	_world.new_map(24)
	main.get_node("ModeManager").set_mode(1)
	var stone := Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("stone"), 0)
	_world.edit("a post", {Vector3i(0, 0, 0): stone, Vector3i(0, 1, 0): stone, Vector3i(0, 2, 0): stone, Vector3i(0, 2, 1): stone})
	await _ticks(2)
	_editor.select_object("torch")
	await _click(Vector3(3, 1.5, 0), Vector3(0, 1.5, 0))
	await _click(Vector3(-3, 3, 5), Vector3(-3, 0, 4))
	_expect(_world.objects == {Vector3i(1, 1, 0): {"id": "torch-wall", "turn": 3}, Vector3i(-3, 0, 4): {"id": "torch-stand", "turn": 0}},
		"a torch, on a wall and on the ground (%s)" % _world.objects)
	await _click(Vector3(0, 0.3, 1.2), Vector3(0, 2, 1))
	_expect(_world.objects.size() == 2 and _editor._trouble_at(_editor._object_place(_editor._raycast_cursor())) == "goes on: floor, wall", "not under a ceiling")
	_editor.select_object("kerosene-lamp")
	await _click(Vector3(0, 0.3, 1.2), Vector3(0, 2, 1))
	_expect(_world.objects.get(Vector3i(0, 1, 1), {}).get("id") == "kerosene-lamp-hang", "a lamp is")
	var nodes: Dictionary = main.get_node("Objects")._nodes
	var torch: Node3D = nodes[Vector3i(1, 1, 0)][2]
	_expect(torch.position.is_equal_approx(Vector3(0.5, 1.5, 0)) and ItemLight.is_lit(torch), "the torch is on the face of the wall, lit")
	_expect((nodes[Vector3i(0, 1, 1)][2] as Node3D).position.is_equal_approx(Vector3(0, 2, 1)), "the lamp hangs from the ceiling")
	var more := {}
	for i in 12:
		more[Vector3i(-20 + i, 0, 10)] = {"id": "torch-stand", "turn": 0}
	_world.edit("many", {}, more)
	await _ticks(30)
	var lights: Array = main.get_node("Objects")._lights
	_expect(lights.size() == 15 and lights.filter(func(one: Light3D) -> bool: return one.shadow_enabled).size() == PlacedObjects.SHADOWS,
		"of 15 lights the nearest %d throw shadows" % PlacedObjects.SHADOWS)
	_world.new_map(24)
	var answer := await _edit([{"do": "box", "from": [0, 0, 0], "to": [0, 2, 0], "material": "stone"},
		{"do": "object", "object": "torch", "on": "wall", "at": [-1, 1, 0], "faces": "west"}])
	_expect(answer["ok"] and _world.objects == {Vector3i(-1, 1, 0): {"id": "torch-wall", "turn": 1}}, "Claude hangs one on a wall it built")
	var said := await _link.answer_to("read_blocks", {"from": [-2.0, 0.0, -1.0], "to": [1.0, 2.0, 1.0]})
	_expect("object torch on the wall, in" in said["text"], "and reads it")
	for wrong: Dictionary in [{"do": "object", "object": "torch", "on": "wall", "at": [5, 1, 0], "faces": "west"},
			{"do": "object", "object": "torch", "on": "ceiling", "at": [5, 0, 0]}, {"do": "object", "object": "mantle-torch", "at": [5, 0, 0]}]:
		answer = await _edit([wrong])
		_expect(not answer["ok"] and _world.objects.size() == 1, "not so: %s" % answer["text"].left(120))

## The color a role of the object that stands there is drawn in.
func _drawn(objects: PlacedObjects, at: Vector3i, role: String) -> Color:
	for mesh: MeshInstance3D in objects._nodes[at][2].find_children("*", "MeshInstance3D", true, false):
		for k in mesh.mesh.get_surface_count():
			var look := mesh.get_active_material(k) as BaseMaterial3D
			if ObjectPalette.role_of(look) == role or ObjectPalette.role_of(mesh.mesh.surface_get_material(k)) == role:
				return look.albedo_color
	return Color.TRANSPARENT

func _color(object: String, palette: String, role: String) -> Color:
	return Color(ObjectRegistry.facts(object)["palettes"][palette][role]["value"])

func _check_palettes(main: Node) -> void:
	const FILE := "user://palette_test.vxmap"
	var objects: PlacedObjects = main.get_node("Objects")
	var here := ObjectRegistry.palettes_of("door")
	_expect("steel" in here and "plastic orange" in here and not "oak" in here and not "walnut" in here, "a door's skins, without the woods there are not (%s)" % ", ".join(here))
	_world.new_map(24)
	main.get_node("ModeManager").set_mode(1)
	_player.global_position = Vector3(20, 1, 20)
	_editor.object_turn = 0
	_editor.select_object("door", "plastic orange")
	await _click(Vector3(0, 3, 5), Vector3(0, 0, 0))
	var at: Vector3i = _world.objects.keys()[0]
	_expect(_world.objects[at].get("palette") == "plastic orange", "put down in Build mode in the skin that was chosen (%s)" % _world.objects)
	_expect(_drawn(objects, at, "door").is_equal_approx(_color("door", "plastic orange", "door")), "and drawn in it")
	(_player.get_node("FPSCamera") as Camera3D).look_at_from_position(Vector3(at) + Vector3(0, 1, 4), Vector3(at) + Vector3(0, 1, 0))
	_editor.select_object("telephone")
	await _ticks(2)
	_editor._try_open_copy()
	_editor._apply_copy()
	_editor._copy_open = false
	_editor._copy_layer.visible = false
	main.get_node("ModeManager").set_frozen(false)
	_expect(_editor.selected_object == "door" and _editor.selected_palette == "plastic orange", "Tab held on it copies the skin too")
	await _check_copies(main)
	await _check_picker(main)
	_world.edit("no skin named", {}, {Vector3i(5, 0, 5): {"id": "door", "turn": 0}})
	_expect(_drawn(objects, Vector3i(5, 0, 5), "door").is_equal_approx(_color("door", "steel", "door")), "with none named a door is steel, not oak")
	_world.save_map(FILE)
	var before: Dictionary = _world.objects.duplicate(true)
	_world.new_map(24)
	_world.load_map(FILE)
	_expect(_world.objects == before, "saved with the map")
	DirAccess.remove_absolute(FILE)
	_world.new_map(24)
	var said := await _link.answer_to("list_blocks", {})
	_expect("plastic magenta" in said["text"] and not "walnut" in said["text"], "Claude is told the skins")
	var answer := await _edit([{"do": "object", "object": "door", "at": [0, 0, 0], "palette": "steel"}])
	_expect(answer["ok"] and _world.objects[Vector3i.ZERO]["palette"] == "steel", "it names one")
	answer = await _edit([{"do": "copy", "from": [0, 0, 0], "to": [0, 1, 0], "to_corner": [4, 0, 4], "turn": 1}])
	_expect(answer["ok"] and _world.objects[Vector3i(4, 0, 4)].get("palette") == "steel", "a copy has it")
	answer = await _edit([{"do": "object", "object": "door", "at": [8, 0, 0], "palette": "oak"}])
	_expect(not answer["ok"] and "plastic green" in answer["text"], "not so: %s" % answer["text"].left(120))
	said = await _link.answer_to("read_blocks", {"from": [0.0, 0.0, 0.0], "to": [1.0, 2.0, 1.0]})
	_expect("palette steel" in said["text"], "and it reads it")
	_world.edit("another skin", {}, {Vector3i.ZERO: {"id": "door", "turn": 0, "palette": "white"}})
	_expect(_drawn(objects, Vector3i.ZERO, "door").is_equal_approx(_color("door", "white", "door")), "another skin is drawn")
	_world.history.undo()
	_expect(_drawn(objects, Vector3i.ZERO, "door").is_equal_approx(_color("door", "steel", "door")), "and undone, the one before")

## What else there is to an object is copied with it, in Build mode and by Claude.
func _check_copies(main: Node) -> void:
	var was := {Vector3i(-6, 0, 8): {"id": "pump-jack", "turn": 0, "engines": {"Engine": ""}},
		Vector3i(6, 0, 8): {"id": SweepBoards.ID, "turn": 2, "pictures": {"size": "large", "icons": ["arrow"]}},
		Vector3i(8, 0, 8): {"id": "door", "turn": 2, "open": true}}
	_world.edit("to copy", {}, was)
	await _ticks(3)
	for from: Vector3i in was:
		_editor.select_object("telephone")
		_editor._copy_object = was[from].duplicate(true)
		_editor._apply_copy()
		var there: Array = _world.objects.keys()
		await _click(Vector3(-8, 8, -5), Vector3(-8, 0, -12))
		var put: Array = _world.objects.keys().filter(func(at: Vector3i) -> bool: return not at in there)
		_expect(put.size() == 1 and _world.objects[put[0]].merged({"turn": 0}, true) == was[from].merged({"turn": 0}, true),
			"Build mode copies all there is to a %s (%s)" % [was[from]["id"], _world.objects.get(put[0]) if put else "none put"])
		_world.history.undo()
	var answer := await _edit([{"do": "copy", "from": [8, 0, 8], "to": [8, 1, 8], "to_corner": [12, 0, 8], "turn": 1}])
	_expect(answer["ok"] and _world.objects.get(Vector3i(12, 0, 8)) == {"id": "door", "turn": 3, "open": true}, "Claude's copy of an open door is open")
	_world.history.undo()
	_world.history.undo()
	_editor.select_object("telephone")
	_expect(_editor.selected_more.is_empty(), "and something chosen after is as usual")

## The picker by mouse: an object, then its color.
func _check_picker(main: Node) -> void:
	root.size = Vector2i(1152, 648)
	var selector: Node = main.get_node("BlockSelectorUI")
	var picker: BlockPicker = selector._picker
	_editor.select_object("telephone")
	selector._open()
	await _ticks(3)
	_expect(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(Rect2(picker.position, picker.size)), "the picker fits the screen (%s)" % picker.size)
	await _click_on(picker, picker._objects["door"])
	var names := picker._colors.get_children().map(func(one: Button) -> String: return one.text.strip_edges())
	_expect(picker.visible and names.size() == ObjectRegistry.palettes_of("door").size() and "Steel" in names, "a door clicked, its colors are there to choose (%s)" % ", ".join(names))
	_expect(_editor.selected_object == "door" and _editor.selected_palette == "steel", "and it is chosen already, in one (%s)" % _editor.selected_palette)
	await _click_on(picker, picker._colors.get_child(names.find("Plastic Violet")))
	_expect(not picker.visible and _editor.selected_palette == "plastic violet", "a click on violet chooses it and closes the picker")
	selector._open()
	await _ticks(3)
	_expect((picker._colors.get_child(names.find("Plastic Violet")) as Button).button_pressed, "opened again, it is the one marked")
	(picker._objects["torch"].get_parent().get_parent() as ScrollContainer).ensure_control_visible(picker._objects["torch"])
	await _ticks(3)
	await _click_on(picker, picker._objects["torch"])
	_expect(not picker.visible and _editor.selected_object == "torch", "a torch, which has only one, closes it at once")

func _click_on(window: Window, button: Control) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = Vector2(window.position) + button.get_global_rect().get_center()
		event.global_position = event.position
		Input.parse_input_event(event)
		await _ticks(2)

func _check_runs(main: Node) -> void:
	var objects: PlacedObjects = main.get_node("Objects")
	_world.new_map(24)
	_world.edit("jacks", {}, {Vector3i(0, 0, 0): {"id": "pump-jack", "turn": 0}, Vector3i(6, 0, 0): {"id": "pump-jack", "turn": 0}, Vector3i(-4, 0, 0): {"id": "door", "turn": 0}})
	var parts: Array = objects._nodes[Vector3i.ZERO][2].find_children("*", "Node3D", true, false)
	var was: Array = parts.map(func(part: Node3D) -> Transform3D: return part.global_transform)
	var player := func(at: Vector3i) -> AnimationPlayer: return EngineMount.own(objects._nodes[at][2], "*", "AnimationPlayer")[0]
	await _ticks(60)
	var moved := range(parts.size()).filter(func(i: int) -> bool: return not parts[i].global_transform.is_equal_approx(was[i])).size()
	_expect(moved > 0 and player.call(Vector3i.ZERO).is_playing(), "the pump jack runs (%d parts moved in a second)" % moved)
	_expect(absf(player.call(Vector3i.ZERO).current_animation_position - player.call(Vector3i(6, 0, 0)).current_animation_position) > 0.1, "two are not in step")
	_expect(not player.call(Vector3i(-4, 0, 0)).is_playing(), "a door does not run")
	await _ticks(400)
	_expect(player.call(Vector3i.ZERO).is_playing(), "round and round")

func _check_inventory(main: Node) -> void:
	var inventory: Inventory = main.get_node("Inventory")
	var who: GameCharacter = _player._character
	main.get_node("ModeManager").set_mode(0)
	_world.new_map(24)
	_player.set_physics_process(true)
	_player.set_process(true)
	_player._put_feet(Vector3(0, 0.05, 0))
	_player.velocity = Vector3.ZERO
	await _ticks(20)
	_expect(who.carried_at(Inventory.DRAW_FROM) == "mantle_torch" and who.held_in("R") == "" and who.rig.lights().is_empty(), "the flashlight is at the hip, out")
	await _press_use()
	_expect(who.held_in("R") == "mantle_torch" and who.carried_at(Inventory.DRAW_FROM) == "" and who.rig.lights().size() == 1, "F takes it in hand, lit")
	var worst := 0.0
	Input.action_press("move_right")
	Input.action_press("run")
	for i in 90:
		await _ticks(1)
		var light := who.rig.lights()[0]
		worst = maxf(worst, rad_to_deg((-light.global_basis.z).angle_to(-_player.global_basis.z)))
	Input.action_release("move_right")
	Input.action_release("run")
	_expect(worst < Inventory.BEAM_DOWN + 15.0, "its beam goes ahead in a run (%.0f degrees off at most, turning)" % worst)
	main.get_node("ModeManager").set_mode(1)
	_expect(inventory._eye_light != null and not who.is_visible_in_tree(), "in Build mode the light goes with the eyes")
	main.get_node("ModeManager").set_mode(2)
	_expect(inventory._eye_light == null or inventory._eye_light.is_queued_for_deletion(), "in God mode there is none")
	main.get_node("ModeManager").set_mode(0)
	await _press_use()
	_expect(who.held_in("R") == "" and who.carried_at(Inventory.DRAW_FROM) == "mantle_torch" and inventory.at("R") == "", "F puts it away")

func _press_use() -> void:
	for down in [true, false]:
		var key: InputEvent = InputMap.action_get_events("use_item")[0].duplicate()
		key.pressed = down
		Input.parse_input_event(key)
		await _ticks(2)
