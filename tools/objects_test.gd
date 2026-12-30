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
	_editor.select_object("car")
	await _click(Vector3(0, 4, 6), Vector3(0.2, 0, 0.1))
	_expect(_world.objects == {Vector3i(0, 0, -1): {"id": "car", "turn": 0}}, "a car put on the ground (%s)" % _world.objects)
	_expect(_world.object_at(Vector3i(1, 1, 2)) == Vector3i(0, 0, -1) and _world.object_at(Vector3i(2, 0, 0)) == null, "it is in 2 x 2 x 4 cells")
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
	var through := Array(way).any(func(at: Vector3) -> bool: return at.y < 0.6 and at.x > -0.3 and at.x < 1.3 and at.z > -1.3 and at.z < 2.3)
	var aside := Array(way).map(func(at: Vector3) -> float: return absf(at.z - 0.5)).max() as float
	_expect(not through and aside > 1.5, "people walk around it (%.1f m aside)" % aside)

func _check_file() -> void:
	_world.edit("a lost one", {}, {Vector3i(5, 0, 5): {"id": "no-such-object", "turn": 1}})
	var before: Dictionary = _world.objects.duplicate(true)
	_world.save_map(FILE)
	_world.new_map(24)
	_expect(_world.objects.is_empty(), "a new map has none")
	_world.load_map(FILE)
	_expect(_world.objects == before and _world.object_at(Vector3i(1, 1, 2)) != null, "saved with the map, one there is no more too")
	DirAccess.remove_absolute(FILE)
	_world.regenerate(7)
	_expect(_world.objects.is_empty(), "another world has none")
	_world.history.undo()
	_expect(_world.objects == before, "and undone, they are back")

func _edit(steps: Array) -> Dictionary:
	return await _link.answer_to("edit_map", JSON.parse_string(JSON.stringify({"name": "Test", "steps": steps})))

func _check_claude() -> void:
	_world.new_map(24)
	var said := await _link.answer_to("list_blocks", {})
	_expect("car (2 x 2 x 4" in said["text"] and "telephone" in said["text"], "Claude is told which there are")
	var answer := await _edit([{"do": "box", "from": [4, 0, 4], "to": [4, 0, 4], "material": "stone"},
		{"do": "object", "object": "telephone", "at": [4, 1, 4], "faces": "east"}, {"do": "object", "object": "car", "at": [10, 0, 10], "faces": "west"}])
	_expect(answer["ok"] and _world.objects == {Vector3i(4, 1, 4): {"id": "telephone", "turn": 3}, Vector3i(9, 0, 10): {"id": "car", "turn": 1}},
		"it puts them down (%s)" % answer["text"])
	said = await _link.answer_to("read_blocks", {"from": [0.0, 0.0, 0.0], "to": [12.0, 2.0, 12.0]})
	_expect("object telephone, in [4, 1, 4] to [4, 1, 4] (shown as air), faces east" in said["text"], "and reads where they are")
	for wrong: Dictionary in [{"do": "object", "object": "car", "at": [10, 0, 9]}, {"do": "object", "object": "boat", "at": [0, 0, 0]},
			{"do": "object", "object": "car", "at": [0, -3, 0]}, {"do": "object", "object": "car", "at": [0, 0, 0], "faces": "up"}, {"do": "object"}]:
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
