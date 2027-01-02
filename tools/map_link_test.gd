extends SceneTree
## Checks what Claude can do to the map (scripts/map_link.gd, map_edit.gd) and the marks,
## over the same connection the bridge uses. From this project's folder:
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/map_link_test.gd

const PORT := 47811                                   # not the game's own, which may be running
const FILE := "user://map_link_test.vxel"

var _world: Node
var _link: MapLink
var _player: Node3D
var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	await process_frame
	_world = main.get_node("VoxelWorld")
	_link = main.get_node("MapLink")
	_player = main.get_node("Player")
	_world.new_map(24)
	_expect(_link.listen(PORT) == OK, "it listens")

	await _check_line()
	await _check_steps()
	await _check_house()
	await _check_under()
	await _check_mistakes()
	await _check_asphalt()
	await _check_undo()
	await _check_marks()
	await _check_player()
	await _check_move()
	await _check_no_tool()
	await _check_missing()
	print("map link: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _ask(tool: String, args: Dictionary = {}) -> Dictionary:
	# there and back through JSON, as from the bridge: its numbers are all floats
	return await _link.answer_to(tool, JSON.parse_string(JSON.stringify(args)))

func _edit(steps: Array) -> Dictionary:
	return await _ask("edit_map", {"name": "Test", "steps": steps})

func _is(x: int, y: int, z: int, shape: String, material: String = "", rot: int = 0) -> bool:
	var block: Vector2i = _world.get_block(x, y, z)
	return block == Blocks.AIR if shape == "air" else block == Blocks.of(shape, material) and _world.get_rot(x, y, z) == rot

func _check_line() -> void:
	var got := []
	for sent: String in ["GET / HTTP/1.1\r\n\r\n", JSON.stringify({"tool": "map_info", "args": {}}) + "\n"]:
		var peer := StreamPeerTCP.new()
		peer.connect_to_host("127.0.0.1", PORT)
		var heard := PackedByteArray()
		var put := false
		for i in 120:
			await process_frame
			OS.delay_msec(1)
			peer.poll()
			if peer.get_status() == StreamPeerTCP.STATUS_CONNECTED:
				if not put:
					peer.put_data(sent.to_utf8_buffer())
					put = true
				if peer.get_available_bytes():
					heard.append_array(peer.get_data(peer.get_available_bytes())[1])
		got.append(heard.get_string_from_utf8())
	_expect(got[0] == "", "what is not the bridge gets no answer")
	var answer: Variant = JSON.parse_string(got[1])
	_expect(answer is Dictionary and answer["ok"] and "Untitled" in answer["text"], "a line asked, a line answered")

func _check_steps() -> void:
	await _edit([{"do": "box", "from": [4, 2, 4], "to": [0, 0, 0], "material": "brick", "part": "walls"},
		{"do": "box", "from": [0, 0, 0], "to": [4, 0, 4], "material": "sand", "only": "air"},
		{"do": "cells", "at": [[2, 0, 0], [2, 1, 0]], "material": "air"},
		{"do": "cells", "at": [[2, 0, 5]], "material": "wood", "shape": "stairs-4", "rises": "north"}])
	_expect(_is(0, 0, 0, "cube", "brick") and _is(4, 2, 4, "cube", "brick") and _is(2, 0, 2, "cube", "sand")
		and _is(2, 1, 2, "air") and _is(2, 1, 0, "air") and _is(2, 0, 5, "stairs-4", "wood", 1), "boxes and cells")
	await _edit([{"do": "copy", "from": [0, 0, 0], "to": [4, 2, 5], "to_corner": [10, 0, 0], "turn": 1},
		{"do": "replace", "from": [10, 0, 0], "to": [15, 2, 4], "old_material": "brick", "material": "stone"}])
	# a turn to the left: what was at the south end is at the east one, the gap in the north is in the west
	_expect(_is(15, 0, 2, "stairs-4", "wood", 2) and _is(10, 1, 2, "air") and _is(10, 1, 0, "cube", "stone")
		and _is(12, 0, 2, "cube", "sand") and _is(0, 0, 0, "cube", "brick"), "a copy turned, then changed by the next step")
	await _edit([{"do": "ground", "from": [-20, -20], "to": [-10, -10], "y": 2, "material": "stone"},
		{"do": "hill", "center": [-15, 10], "radius": 6, "height": 4},
		{"do": "trees", "at": [[-15, -15]]}, {"do": "wall", "from": [-22, 0, 10], "to": [-8, 0, 10], "height": 1, "material": "wood", "on_ground": true}])
	_expect(_is(-15, 2, -15, "cube", "stone") and _is(-15, 0, -15, "cube", "dirt") and _is(-15, 3, -15, "octagon-full", "wood"), "ground, with a tree on it")
	_expect(_is(-15, 3, 10, "cube", "grass") and _is(-15, 4, 10, "cube", "wood") and _is(-22, 0, 10, "cube", "wood"), "a hill, with a wall over it")
	await _edit([{"do": "ground", "from": [-15, 9], "heights": [[-1, 0], [1, 5]]}, {"do": "cylinder", "center": [-15, 6, -4], "radius": 3, "height": 2, "material": "stone", "hollow": true}])
	_expect(_is(-15, 0, 9, "air") and _is(-14, 0, 9, "cube", "grass") and _is(-14, 5, 10, "cube", "grass") and _is(-14, 6, 10, "air"), "ground from heights")
	_expect(_is(-12, 7, -4, "cube", "stone") and _is(-15, 6, -4, "air"), "a hollow cylinder")
	var read: Dictionary = await _ask("read_blocks", {"from": [0, 0, 0], "to": [4, 0, 5]})
	_expect("   0 ##.##" in read["text"] and "   1 #aaa#" in read["text"] and "wood stairs-4 rot 1" in read["text"], "blocks read as text")
	var heights: Dictionary = await _ask("read_heights", {"from": [0, 0], "to": [2, 1]})
	_expect("   0   2a   2a   2a" in heights["text"] and "   1   2a   0b   0b" in heights["text"], "heights read as text")

func _check_house() -> void:
	for door: String in ["south", "east", "north", "west"]:
		var answer: Dictionary = await _edit([{"do": "box", "from": [-9, 0, -9], "to": [14, 14, 14], "material": "air"},
			{"do": "house", "corner": [0, 0, 0], "size_x": 9, "size_z": 9, "floors": 2, "door": door}])
		var at: Vector3i = {"south": Vector3i(4, 0, 8), "north": Vector3i(4, 0, 0), "east": Vector3i(8, 0, 4), "west": Vector3i(0, 0, 4)}[door]
		var out := []
		for cell: Vector3i in [Vector3i(4, 0, 8), Vector3i(4, 0, 0), Vector3i(8, 0, 4), Vector3i(0, 0, 4)]:
			if _is(cell.x, 0, cell.z, "air"):
				out.append(cell)
		_expect(answer["ok"] and out == [at] and not _is(0, 7, 0, "air") and _is(-1, 0, 0, "air") and _is(9, 0, 0, "air"), "a house, its only door to the " + door)

func _check_under() -> void:
	_expect(_is(0, -128, 0, "cube", "stone") and _is(-24, -60, 23, "cube", "stone") and _is(0, -129, 0, "air")
		and _is(0, -5, 0, "cube", "dirt") and _is(30, -60, 0, "air"), "a new map is rock down to y -128")
	# a mine: down to the south, on, then a T; walked from one end to both others
	var answer := await _edit([{"do": "ground", "from": [-24, -24], "to": [23, 23], "y": -1},
		{"do": "tunnel", "path": [[0, 0, -20], [0, -12, 0], [0, -12, 12]], "supports": 4}])
	_expect(answer["ok"], "a tunnel")
	answer = await _edit([{"do": "tunnel", "path": [[-12, -12, 12], [12, -12, 12]]}, {"do": "cave", "center": [-14, -12, 12], "size": [12, 6, 12]}])
	_expect(answer["ok"] and _is(-14, -11, 12, "air"), "a T, with a cave at an end")
	_expect(_is(2, -10, 4, "cube", "wood") and _is(-2, -12, 4, "cube", "wood") and _is(0, -9, 4, "cube", "wood") and _is(1, -12, 4, "air"), "its frames are out of the way")
	for end: Array in [["move_left", Vector3(-14, -12, 12)], ["move_right", Vector3(11, -12, 12)]]:
		_player._put_feet(Vector3(0, 0.1, -20))
		_player.velocity = Vector3.ZERO
		for i in 30:
			await physics_frame
		_expect(_player._under == 0.0, "the usual view at the way in")
		var kinds := 0
		var was := false
		_player.get_node("../CameraRig").camera_rotate_degrees = 0.0
		_player.get_node("../ModeManager").set_mode(0)
		for leg: Array in [["move_down", 2, 12.0], [end[0], 0, end[1].x]]:
			Input.action_press(leg[0])
			for i in 1800:
				await physics_frame
				if (_player._under > 0.0) != was:
					was = not was
					kinds += 1
				if absf(_player.global_position[leg[1]] - leg[2]) < 0.4:
					break
			Input.action_release(leg[0])
			for i in 20:
				await physics_frame
		_expect(kinds == 1 and _player._under == 1.0, "the view of a mine, from once on the way down (%d)" % kinds)
		var feet: Vector3 = _player.global_position + Vector3.UP * _player._feet_height()
		_expect(absf(feet.x - end[1].x) < 1.5 and absf(feet.z - 12.0) < 1.5 and absf(feet.y + 12.0) < 1.6, "walked down it and to the %s (%s)" % [end[0].trim_prefix("move_"), feet])

	# a map from before the rock
	var chunks := {}
	for ck: Vector3i in _world.get_chunk_keys():
		if ck.y >= -1:
			chunks[ck] = _world.get_chunk_data(ck)
	for ck: Vector3i in _world.get_chunk_keys():
		if ck.y < -1:
			_world._chunks.erase(ck)
	for x in range(-24, 24):
		for z in range(-24, 24):
			for y in range(-16, -5):
				_world.set_block_no_rebuild(x, y, z, Blocks.AIR)
	_world.set_block_no_rebuild(3, -1, 3, Blocks.of("cube", "ice"))
	VoxelSave.save_world(_world, FILE)
	_world.load_map(FILE)
	_expect(_is(0, -128, 20, "cube", "stone") and _is(20, -6, 20, "cube", "stone") and _is(3, -1, 3, "cube", "ice")
		and _is(20, -5, 20, "cube", "dirt") and _is(20, 0, 20, "air"), "a map from before gets the rock, and keeps what it had")
	DirAccess.remove_absolute(FILE)
	_world.new_map(24)
	await _edit([{"do": "box", "from": [-9, -1, -9], "to": [14, -1, 14], "material": "oak-plank"}])

## The first material of all, whose number is 0, as the shape of air is.
func _check_asphalt() -> void:
	_expect(MaterialRegistry.get_id("asphalt") == 0, "asphalt is number 0")
	var got := await _edit([{"do": "box", "from": [-20, 5, -20], "to": [-18, 5, -20], "material": "asphalt"},
		{"do": "cells", "at": [[-20, 6, -20]], "material": "asphalt", "shape": "slab-half"},
		{"do": "cells", "at": [[-18, 5, -20]], "material": "air"},
		{"do": "ground", "from": [-20, -18], "to": [-19, -18], "y": -1, "material": "asphalt", "under": "asphalt"}])
	_expect(not got.get("error") and _is(-20, 5, -20, "cube", "asphalt") and _is(-20, 6, -20, "slab-half", "asphalt")
		and _is(-20, -1, -18, "cube", "asphalt"), "asphalt is asphalt, in boxes, cells and ground")
	_expect(_is(-18, 5, -20, "air"), "and air is still air")
	await _edit([{"do": "box", "from": [-20, 5, -16], "to": [-19, 5, -16], "material": "brick"},
		{"do": "replace", "from": [-20, 5, -20], "to": [-20, 5, -20], "old_material": "asphalt", "material": "brick"},
		{"do": "replace", "from": [-20, 5, -16], "to": [-20, 5, -16], "material": "asphalt"},
		{"do": "replace", "from": [-19, 5, -16], "to": [-19, 5, -16], "old_material": "air", "material": "stone"}])
	_expect(_is(-20, 5, -20, "cube", "brick") and _is(-20, 5, -16, "cube", "asphalt") and _is(-19, 5, -16, "cube", "brick"),
		"it is replaced, replaces, and is not taken for air")
	await _edit([{"do": "replace", "from": [-20, 5, -16], "to": [-20, 5, -16], "material": "air"}])
	_expect(_is(-20, 5, -16, "air"), "air replaces")
	await _edit([{"do": "tunnel", "path": [[-10, -20, -10], [0, -20, -10]], "floor": "asphalt"}])
	_expect(_is(-5, -21, -10, "cube", "asphalt"), "a tunnel has a floor of it")
	var listed: String = JSON.stringify(await _ask("list_blocks"))
	_expect("asphalt" in listed, "and it is listed")

## The game opens a map with blocks it has not got, draws them, says so and saves them.
func _check_move() -> void:
	await _edit([{"do": "ground", "from": [-24, 4], "to": [-8, 20], "y": -1, "material": "stone"},
		{"do": "box", "from": [-20, 0, 8], "to": [-20, 2, 8], "material": "stone"},
		{"do": "cells", "at": [[-18, 0, 8]], "material": "stone", "shape": "slab-half"},
		{"do": "cells", "at": [[-16, 0, 8]], "material": "stone", "shape": "stairs-4", "rises": "north"},
		{"do": "cells", "at": [[-14, 1, 8]], "material": "stone"}])
	_link._modes.set_mode(2)
	var feet := func() -> Vector3: return _player.global_position + Vector3.UP * _player._feet_height()
	var got: Dictionary = await _ask("move_player", {"at": [-12, 0, 12], "look_at": [-12, 0, 8]})
	_expect(got["ok"] and "Explore" in got["text"] and _player.control_enabled, "moved out of God mode, into Explore")
	for i in 30:
		await physics_frame
	_expect(feet.call().distance_to(Vector3(-12, 0, 12)) < 0.1, "the player stands there, and stays (%.2v)" % feet.call())
	_expect((-_player.global_basis.z).dot(Vector3.FORWARD) > 0.99 and _player._fps_pitch < 0.0, "and looks at it, down and north")
	got = await _ask("move_player", {"at": [-18, 0, 8]})
	_expect(got["ok"] and absf(feet.call().y - 0.5) < 0.12 and (-_player.global_basis.z).dot(Vector3.FORWARD) > 0.99, "on a slab, still facing that way")
	_expect((await _ask("move_player", {"at": [-16, 0, 8]}))["ok"], "on stairs")
	_player.stand_at(Vector3(-12, 0, 12), Vector3(-12, 0, 8))
	var was := _player.global_position
	for wrong: Array in [[[-20, 1, 8], "in a wall"], [[-12, 5, 12], "in midair"], [[-14, 0, 8], "under a low block"], [[1], "nowhere"]]:
		got = await _ask("move_player", {"at": wrong[0]})
		_expect(not got["ok"] and _player.global_position.distance_to(was) < 0.1, "not %s" % wrong[1])
	await _edit([{"do": "box", "from": [-22, 3, 16], "to": [-20, 3, 18], "material": "stone"}])
	_expect((await _ask("move_player", {"at": [-21, 4, 17]}))["ok"], "on what was built just before")

## A click in God mode changes nothing until a tool is picked.
func _check_no_tool() -> void:
	await _ask("show_place", {"at": [-12, 0, 12]})
	var god: Node = _link._modes._god
	for i in 3:
		await physics_frame
	var steps: int = _world.history.get_version()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	god._unhandled_input(click)
	_expect(god._tool_idx == god.NONE and _world.history.get_version() == steps, "in God mode a click does nothing at first")
	god._tool_buttons[0].pressed.emit()
	var stone := Vector3(-12, 0, 12)
	god._tools[god._tool_idx].on_primary({"position": stone, "normal": Vector3.UP})
	_expect(god._tool_buttons[0].button_pressed and _world.history.get_version() != steps, "with the brush picked it does")
	_world.history.undo()
	god._tool_buttons[0].pressed.emit()
	_expect(god._tool_idx == god.NONE and not god._tool_buttons[0].button_pressed, "picked again, it is put away")
	god._tool_buttons[0].pressed.emit()
	_link._modes.set_mode(0)
	_link._modes.set_mode(2)
	_expect(god._tool_idx == god.NONE, "and put away on leaving")

func _check_missing() -> void:
	_world.new_map(24)
	_world.edit("A wall", {Vector3i(3, 0, 3): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("brick"), 0),
		Vector3i(4, 0, 3): Vector3i(ShapeRegistry.get_id("slab-half"), MaterialRegistry.get_id("stone"), 1)})
	_world.save_map(FILE)
	var saved := VoxelSave.read(FILE)
	saved["mat_palette"][saved["mat_palette"].find("brick")] = "gone-brick"
	saved["shape_palette"][saved["shape_palette"].find("slab-half")] = "gone-slab"
	var file := FileAccess.open_compressed(FILE, FileAccess.WRITE, VoxelSave.COMPRESSION)
	file.store_var(saved)
	file.close()
	print("  (two warnings about blocks that are missing belong here)")
	_expect(_world.load_map(FILE) == OK and _world.missing == {"cube in gone-brick": 1, "gone-slab in stone": 1}, "a map with missing blocks opens")
	for i in 3:
		await process_frame
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(4, 5, 3), Vector3(4, -5, 3)))
	_expect(not hit.is_empty() and absf(hit["position"].y - 1.0) < 0.01, "one without a shape is as solid as a cube")
	_expect("gone-brick" in JSON.stringify(await _ask("map_info")) and not "gone-brick" in JSON.stringify(await _ask("list_blocks")),
		"Claude is told of them, and not offered them")
	await _edit([{"do": "copy", "from": [3, 0, 3], "to": [4, 0, 3], "to_corner": [3, 0, 6]}])
	_world.save_current()
	var again := VoxelSave.read(FILE)
	_expect("gone-brick" in again["mat_palette"] and _is(3, 0, 6, "cube", "gone-brick") and _is(4, 0, 6, "gone-slab", "stone", 1),
		"they can be copied, and are saved by name")
	await _edit([{"do": "replace", "from": [0, 0, 0], "to": [8, 2, 8], "old_material": "gone-brick", "material": "brick"}])
	_expect(_is(3, 0, 3, "cube", "brick") and _is(3, 0, 6, "cube", "brick"), "and replaced by another")
	var menu := root.find_children("*", "AcceptDialog", true, false).filter(func(one: Node) -> bool: return one.title == "Missing Blocks")
	_expect(menu.is_empty(), "nothing is said but on File > Open")
	_world.new_map(24)
	_expect(_world.missing.is_empty(), "a new map misses nothing")
	DirAccess.remove_absolute(FILE)

func _check_mistakes() -> void:
	var steps_before: int = _world.history.get_history_count()
	var good := {"do": "box", "from": [0, 0, 0], "to": [1, 1, 1], "material": "ice"}
	for wrong: Variant in [{"do": "box", "from": [0, 0], "to": [1, 1, 1], "material": "ice"}, {"do": "box", "from": [0, 0, 0], "to": [1, 1, 1], "material": "cheese"},
			{"do": "box", "from": [0, 0, 0], "to": [1, 1, 1]}, {"do": "dance"}, "box", {"do": "cells", "at": 5, "material": "ice"}, {"do": "cells", "at": [["a", 1, 2]], "material": "ice"},
			{"do": "box", "from": [-500, 0, -500], "to": [500, 50, 500], "material": "ice"}, {"do": "box", "from": [0, 0, 0], "to": [99999, 1, 1], "material": "ice"},
			{"do": "house", "corner": [0, 0, 0], "size_x": 2, "size_z": 9}, {"do": "ground", "from": [0, 0], "heights": [["x"]]}, {"do": "ground", "from": [0, 0], "heights": [3]},
			{"do": "trees", "at": [[400, 400]]}, {"do": "trees", "at": [[0, 0]], "kind": "palm"}, {"do": "cylinder", "center": [0, 0, 0], "material": "ice"}, {"do": "copy", "from": [0, 0, 0], "to": [1, 1, 1]},
			{"do": "tunnel", "path": [[0, 0, 0]]}, {"do": "tunnel", "path": [[0, 0, 0], [5, 0, 5]]}, {"do": "tunnel", "path": [[0, 0, 0], [9, -9, 0]]}, {"do": "tunnel"},
			{"do": "cave", "center": [0, -20, 0]}, {"do": "cave", "center": [0, -20, 0], "size": [900, 2, 3]}]:
		var answer := await _edit([good, wrong])
		if answer["ok"] or not answer["text"].begins_with("Step 2"):
			_expect(false, "refused: %s: %s" % [wrong, answer["text"]])
	_expect(_world.history.get_history_count() == steps_before, "a mistake in any step: told which, and nothing changes")
	for wrong: Array in [["read_blocks", {}], ["read_blocks", {"from": [-500, 0, -500], "to": [500, 9, 500]}], ["read_heights", {"from": 3}], ["put_mark", {}],
			["remove_mark", {"number": "x"}], ["show_place", {"at": [1]}], ["edit_map", {}], ["picture", {"at": [0, 0, 0]}], ["nothing", {}]]:
		var answer: Dictionary = await _ask(wrong[0], wrong[1])
		if answer["ok"]:
			_expect(false, "%s takes %s" % wrong)

func _check_undo() -> void:
	await _edit([{"do": "box", "from": [20, 0, 20], "to": [21, 1, 21], "material": "ice"}])
	_expect("Claude: Test" == _world.history.get_action_name(_world.history.get_current_action()), "the Undo menu says whose it was")
	_world.edit("Wall", {Vector3i(20, 5, 20): Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("ice"), 0)})
	var answer: Dictionary = await _ask("undo_edit")
	_expect(not answer["ok"] and _is(20, 5, 20, "cube", "ice"), "it does not take back the owner's step")
	_world.history.undo()
	answer = await _ask("undo_edit")
	_expect(answer["ok"] and _is(20, 0, 20, "air"), "and its own it does")

func _check_marks() -> void:
	_world.toggle_mark(Vector3i(3, -1, 3))
	_world.toggle_mark(Vector3i(5, -1, 5))
	_world.name_mark(2, "Well")
	await _ask("put_mark", {"at": [7, -1, 7], "name": "Here?"})
	var text: String = (await _ask("list_marks"))["text"]
	_expect("1, put by the person: block [3, -1, 3], which is oak-plank cube" in text and "2 \"Well\"" in text and "3 \"Here?\", put by you" in text, "marks, the owner's and Claude's")
	var answer: Dictionary = await _ask("remove_mark", {"number": 1})
	_expect(not answer["ok"] and _world.marks.has(1), "it does not take away the owner's unasked")
	_world.toggle_mark(Vector3i(9, -1, 9))
	_world.toggle_mark(Vector3i(11, -1, 11))
	var two: Array = _world.marks.keys().filter(func(id: int) -> bool: return _world.marks[id]["at"].x in [9, 11])
	var before: int = _world.marks.size()
	answer = await _ask("remove_mark", {"numbers": two + [99], "person_asked": true})
	_expect(not answer["ok"] and _world.marks.size() == before, "nor any, if one of them is not there")
	answer = await _ask("remove_mark", {"numbers": two, "person_asked": true})
	_expect(answer["ok"] and two.size() == 2 and _world.marks.size() == before - 2 and _world.marks.has(1), "asked to, it does, and only those")
	_world.toggle_mark(Vector3i(3, -1, 3))
	_expect(not _world.marks.has(1) and _world.marks.size() == 2, "marked again, a mark is gone")
	_world.save_map(FILE)
	_world.new_map(8)
	_expect(_world.marks.is_empty(), "a new map has none")
	_world.load_map(FILE)
	_expect(_world.marks.size() == 2 and _world.marks[2]["name"] == "Well" and _world.marks[3]["at"] == Vector3i(7, -1, 7), "they are saved with the map")
	DirAccess.remove_absolute(FILE)
	await _ask("show_place", {"at": [7, -1, 7]})
	var camera := root.get_camera_3d()
	var seen := camera.unproject_position(Vector3(7, -0.5, 7))
	_expect(camera.name == "GodCamera" and seen.distance_to(root.get_visible_rect().size * 0.5) < 5.0, "a place shown is in the middle of the view")

func _check_player() -> void:
	_player.global_position = Vector3(0, 1, 0)
	await _edit([{"do": "box", "from": [-1, 0, -1], "to": [1, 4, 1], "material": "stone"}])
	_expect(_player.global_position.y + _player._feet_height() > 4.9, "built over, the player is put on top")
