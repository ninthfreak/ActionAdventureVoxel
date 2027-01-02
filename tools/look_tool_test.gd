extends SceneTree
## Build mode's Look tool (scripts/block_editor.gd): it starts with it, a click tells and changes nothing. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/look_tool_test.gd

var _failed := 0
var _world: Node
var _editor: Node
var _modes: Node
var _camera: Camera3D
var _label: Label

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame
	await process_frame

## Headless has no mouse to capture, so the mode would take a click for the one that captures it: it goes to
## the editor, which aims with a free mouse, from wherever that is.
func _press(button: MouseButton, double := false) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = button
	click.pressed = true
	click.double_click = double
	_editor._unhandled_input(click)
	await _ticks(2)

## The camera turned so that what the mouse is over is in the middle of what is looked at.
func _look(from: Vector3, to: Vector3) -> void:
	_camera.look_at_from_position(from, to)
	var way := _camera.global_basis.inverse() * _camera.project_ray_normal(root.get_mouse_position())
	_camera.global_basis = _camera.global_basis * Basis(Quaternion(way, Vector3.FORWARD))
	await _ticks(2)

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_editor = main.get_node("BlockEditor")
	_modes = main.get_node("ModeManager")
	var player: CharacterBody3D = main.get_node("Player")
	_camera = player.get_node("FPSCamera")
	_label = root.find_children("*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/block_editor_ui.gd"))[0]._block_label
	_world.new_map(24)
	await _ticks(5)
	_modes.set_mode(1)
	await _ticks(3)
	player.set_physics_process(false)
	player.set_process(false)
	_world.edit("things", {Vector3i(3, 1, 0): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("concrete"), 0)}, {Vector3i(5, 0, 0): {"id": SweepBoards.ID, "turn": 2}})
	var was: Dictionary = _world.objects.duplicate(true)
	var version: int = _world.history.get_version()
	_editor.aim_from_center = false
	_editor.set_camera(_camera)
	_expect(_editor.tool == _editor.Tool.LOOK and _label.text.begins_with("Look"), "Build mode starts with it (%s)" % _label.text)
	_expect(not _editor._ghost.visible and not _editor._outline.visible, "and shows nothing")
	await _click_at(Vector3(3, 1.5, 4), Vector3(3, 1.5, 0))
	_expect(_label.text == "[3, 1, 0]   %s" % Blocks.label(_world.get_block(3, 1, 0)), "a click tells what it is and where (%s)" % _label.text)
	_expect(_editor._outline.visible and _editor._outline.position == Vector3(3, 1, 0) and not _editor._ghost.visible, "with an outline")
	await _look(Vector3(0, 3, 8), Vector3(0, 3, -8))
	_expect(_label.text.begins_with("[3, 1, 0]") and _editor._outline.visible, "which stay while one looks elsewhere")
	await _click_at(Vector3(5, 0.5, 4), Vector3(5, 0.5, 0))
	_expect(_label.text == "[5, 0, 0]   Sweep board", "an object by its name (%s)" % _label.text)
	_expect(_world.history.get_version() == version and _world.objects == was, "nothing was changed")
	await _check_markers()
	version = _world.history.get_version()
	_editor.select_block(Blocks.of("cube", "grass"))
	await _ticks(2)
	_expect(_editor.tool == _editor.Tool.PLACE and _label.text.begins_with("Place") and not _editor._outline.visible, "a block chosen is there to place")
	await _look(Vector3(3, 1.5, 4), Vector3(3, 1.5, 0))
	_expect(_editor._ghost.visible, "with its ghost")
	await _press(MOUSE_BUTTON_LEFT)
	_expect(_world.get_block(3, 1, 1) != Blocks.AIR, "and a click places it")
	_world.history.undo()
	version = _world.history.get_version()
	await _press(MOUSE_BUTTON_RIGHT)
	_expect(_editor.tool == _editor.Tool.LOOK and not _editor._ghost.visible and _world.history.get_version() == version, "a right click puts it away")
	_editor.select_object(SweepBoards.ID)
	await _ticks(2)
	await _press(MOUSE_BUTTON_RIGHT)
	_expect(not _editor._object_ghost.visible, "an object too")
	await _click_at(Vector3(3, 1.5, 4), Vector3(3, 1.5, 0))
	_world.history.undo()
	await _ticks(2)
	_expect(not _editor._outline.visible and _label.text.begins_with("Look"), "a block that goes takes its outline along")
	_editor.set_tool(_editor.Tool.DELETE)
	_modes.set_mode(0)
	await _ticks(2)
	_modes.set_mode(1)
	await _ticks(2)
	_expect(_editor.tool == _editor.Tool.LOOK, "coming back to Build mode, it is Look again")
	print("look tool: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

## A double-click puts a marker on the block, a right click takes the marker it is on, and neither does more.
func _check_markers() -> void:
	var at := func() -> Array: return _world.marks.values().map(func(mark: Dictionary) -> Vector3i: return mark["at"])
	_expect(_world.marks.is_empty(), "single clicks put no marker")
	await _click_at(Vector3(3, 1.5, 6), Vector3(3, 1.5, 0))
	await _press(MOUSE_BUTTON_LEFT, true)
	_expect(at.call() == [Vector3i(3, 1, 1)] and _world.get_block(3, 1, 0) != Blocks.AIR and _world.get_block(3, 1, 1) == Blocks.AIR, "a double-click puts one on that side of the block (%s)" % [at.call()])
	_expect(_label.text.begins_with("[3, 1, 0]") and _editor.tool == _editor.Tool.LOOK, "and tells what the block is, still with Look (%s)" % _label.text)
	await _click_at(Vector3(5, 0.5, 4), Vector3(5, 0.5, 0))
	await _press(MOUSE_BUTTON_LEFT, true)
	_expect(at.call().size() == 2, "on an object too (%s)" % [at.call()])
	await _look(Vector3(3, 6, 0.1), Vector3(3, 2, 0))
	await _press(MOUSE_BUTTON_LEFT, true)
	_expect(at.call().size() == 2, "two quick clicks on two things are not one")
	await _look(Vector3(0, 3, 8), Vector3(0, 9, -8))
	await _press(MOUSE_BUTTON_LEFT)
	await _press(MOUSE_BUTTON_LEFT, true)
	_expect(at.call().size() == 2, "nor does one on the sky")
	await _look(Vector3(-4, 4, 4), Vector3(-4, 0, 0))
	var version: int = _world.history.get_version()
	await _press(MOUSE_BUTTON_RIGHT)
	_expect(_world.history.get_version() == version, "a right click on the ground does nothing")
	await _look(Vector3(3, 1.5, 6), Vector3(3, 1.5, 0))
	_editor.select_block(Blocks.of("cube", "grass"))
	await _ticks(2)
	await _press(MOUSE_BUTTON_RIGHT)
	_expect(at.call().size() == 2 and _editor.tool == _editor.Tool.LOOK, "with a block in hand, a right click puts that away and leaves the marker")
	await _press(MOUSE_BUTTON_RIGHT)
	_expect(at.call().size() == 1 and not _world.marks.has(1) and _world.get_block(3, 1, 0) != Blocks.AIR, "the next one takes the marker, and only that")
	await _press(MOUSE_BUTTON_RIGHT)
	_expect(at.call().size() == 1 and _world.get_block(3, 1, 0) != Blocks.AIR, "and never the block")
	_world.history.undo()
	_expect(_world.marks.has(1) and at.call().size() == 2, "Undo brings it back, with its number")
	for i in 2:
		_world.history.undo()
	_expect(_world.marks.is_empty(), "and takes back those put down")

func _click_at(from: Vector3, to: Vector3) -> void:
	await _look(from, to)
	await _press(MOUSE_BUTTON_LEFT)
