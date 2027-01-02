extends SceneTree
## Build mode's Marker tool and God mode's (scripts/marks.gd): a click puts a marker block down. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/marker_tool_test.gd

var _failed := 0
var _world: Node
var _editor: Node
var _camera: Camera3D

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

## As in look_tool_test.gd: headless has no mouse to capture, so a click goes to the editor itself.
func _click() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_editor._unhandled_input(click)
	await _ticks(2)

func _look(from: Vector3, to: Vector3, camera: Camera3D = _camera) -> void:
	camera.look_at_from_position(from, to)
	var way := camera.global_basis.inverse() * camera.project_ray_normal(root.get_mouse_position())
	camera.global_basis = camera.global_basis * Basis(Quaternion(way, Vector3.FORWARD))
	await _ticks(2)

func _where() -> Array:
	return _world.marks.values().map(func(mark: Dictionary) -> Vector3i: return mark["at"])

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_editor = main.get_node("BlockEditor")
	var modes := main.get_node("ModeManager")
	var player: CharacterBody3D = main.get_node("Player")
	_camera = player.get_node("FPSCamera")
	var ui: Node = root.find_children("*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/block_editor_ui.gd"))[0]
	var label: Label = ui._block_label
	_world.new_map(24)
	await _ticks(5)
	modes.set_mode(1)
	await _ticks(3)
	player.set_physics_process(false)
	player.set_process(false)
	_world.edit("thing", {Vector3i(3, 1, 0): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("concrete"), 0)})
	_editor.aim_from_center = false
	_editor.set_camera(_camera)

	var buttons: Array = root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Marker Tool")
	_expect(buttons.size() == 1, "Tab's list has a Marker Tool")
	buttons[0].pressed.emit()
	await _ticks(2)
	_expect(_editor.tool == _editor.Tool.MARK and "marker 1" in label.text, "which picks it (%s)" % label.text)
	await _look(Vector3(3, 1.5, 6), Vector3(3, 1.5, 0))
	_expect(_editor._marker_ghost.visible and _editor._marker_ghost.position == Vector3(3, 1.5, 1) and _world.marks.is_empty(), "the marker shows where it would go, and nothing is put yet")
	_expect(_editor._marker_ghost.get_child(0).text == "1" and not _editor._ghost.visible, "with its number")
	await _click()
	_expect(_where() == [Vector3i(3, 1, 1)], "a click puts it in the empty cell before the block")
	_expect(_world.get_block(3, 1, 1) == Blocks.AIR and _world.get_block(3, 1, 0) != Blocks.AIR, "and no block changes")
	_expect("marker 2" in label.text, "the next is 2")
	await _click()
	_expect(_where() == [Vector3i(3, 1, 1), Vector3i(3, 1, 2)], "another goes on the marker itself")
	await _look(Vector3(3, 6, 1.4), Vector3(3, 2, 1))
	await _click()
	_expect(_where().back() == Vector3i(3, 2, 1), "on its top too")
	await _look(Vector3(-4, 4, 4), Vector3(-4, 0, 0))
	await _click()
	_expect(_where().size() == 4 and _where().back().y == 0, "on the ground, it stands on it (%s)" % _where().back())
	_world.history.undo()
	await _ticks(1)
	_expect(_where().size() == 3, "Undo takes it back")
	_world.history.redo()
	_expect(_where().size() == 4 and _world.marks.has(4), "Redo puts it again")

	_editor.set_tool(_editor.Tool.DELETE)
	await _look(Vector3(3, 1.5, 6), Vector3(3, 1.5, 0))
	_expect(_editor._outline.visible and _editor._outline.position == Vector3(3, 1, 2) and not _editor._marker_ghost.visible, "Delete outlines the nearest marker")
	await _click()
	_expect(_where().size() == 3 and not _world.marks.has(2) and _world.get_block(3, 1, 0) != Blocks.AIR, "and takes only that")
	_world.history.undo()
	_expect(_world.marks.keys() == [1, 2, 3, 4], "Undo brings it back, with its number")
	_world.history.redo()
	await _click()
	await _click()
	_expect(not _world.marks.has(1) and _world.get_block(3, 1, 0) == Blocks.AIR, "with no marker before it, the block goes as ever")

	_editor.set_tool(_editor.Tool.LOOK)
	var k := InputEventKey.new()
	k.physical_keycode = KEY_K
	k.pressed = true
	var was: int = _world.marks.size()
	root.push_input(k)
	await _ticks(2)
	_expect(_world.marks.size() == was, "K marks nothing any more")

	modes.set_mode(2)
	await _ticks(3)
	var god := main.get_node("GodMode")
	var tool: MarkTool = god._tools.filter(func(t: GodTool) -> bool: return t is MarkTool)[0]
	god._select_tool(god._tools.find(tool))
	god._camera.set_process(false)
	await _look(Vector3(8, 12, 8), Vector3(8, 0, 7.9), god._camera)
	tool.on_primary(god._raycast())
	_expect(_where().back() == Vector3i(8, 0, 8), "God mode's Marks tool puts one on the ground (%s)" % _where().back())
	tool.on_primary(god._raycast())
	_expect(_where().back() == Vector3i(8, 1, 8), "and one on that")
	print("marker tool: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))
