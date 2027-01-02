extends SceneTree
## Sweep boards in the world (addons/voxel_engine/sweep_boards.gd): put down, joined, parted, set with
## E and by Claude, saved. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/sweep_board_test.gd

const FILE := "user://sweep_board_test.vxel"
var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _editor: Node
var _link: MapLink
var _drawn: PlacedObjects
var _interact: Interact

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
	_interact = main.get_node("Interact")
	_drawn = _interact._objects
	_world.new_map(24)
	await _ticks(5)
	_check_rows()
	await _check_join()
	_check_file()
	await _check_window()
	await _check_claude()
	await _check_loop()
	await _check_build(main)
	print("sweep boards: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _board(turn := 2) -> Dictionary:
	return {"id": SweepBoards.ID, "turn": turn}

func _clear() -> void:
	var none := {}
	for at: Vector3i in _world.objects:
		none[at] = {}
	_world.edit("clear", {}, none)

func _signs() -> Array:
	return _drawn._boards.keys()

func _sign() -> SweepSign:
	return _drawn._boards.values()[0]

func _show(icon: String) -> Dictionary:
	return {"size": "large", "icons": [icon]}

func _bits(icons: Array) -> PackedByteArray:
	return SweepBoards.joined(icons.map(func(icon: String) -> PackedByteArray: return SweepBoards.bits_of(_show(icon))))

func _check_rows() -> void:
	_expect(ObjectRegistry.is_board(SweepBoards.ID) and SweepBoards.ID in ObjectRegistry.names(), "it is among the objects")
	for turn in 4:
		var step := SweepBoards.onward(turn)
		var front := Vector3i((Basis(Vector3.UP, turn * PI * 0.5) * Vector3.FORWARD).round())
		_expect(Vector3(-front).cross(Vector3.UP).is_equal_approx(Vector3(step)), "facing %s: from the left to the right, as one sees it" % ObjectRegistry.FACES[turn])
	var many := {}
	for x in 18:
		many[Vector3i(x, 0, 0)] = _board()
	var found := SweepBoards.signs_in(many)
	_expect(found.size() == 2 and found[0][1].size() == 16 and found[1][1].size() == 2, "18 in a row are one of 16 and one of 2")
	many = {Vector3i(0, 0, 0): _board(), Vector3i(1, 0, 0): _board(0), Vector3i(0, 1, 0): _board(), Vector3i(0, 0, 1): _board()}
	_expect(SweepBoards.signs_in(many).size() == 4, "not with one that faces another way, nor one over the other or before it")

func _check_join() -> void:
	var a := Vector3i(0, 0, 0)
	_world.edit("two", {}, {a: _board(), a + Vector3i(2, 0, 0): _board()})
	_expect(_signs().size() == 2, "two apart are two signs")
	_world.set_pictures({a: _show("arrow"), a + Vector3i(2, 0, 0): _show("cross")})
	_expect(_sign().is_busy() and not _sign().shown.has(1), "a change is swept in")
	var sign_one := _sign()
	for i in 600:
		await process_frame
		if not sign_one.is_busy():
			break
	_expect(not sign_one.is_busy() and sign_one.shown == _bits(["arrow"]), "and is there when it has gone by")
	await _ticks(300)
	_world.edit("between", {}, {a + Vector3i(1, 0, 0): _board()})
	_expect(_signs().size() == 1 and _sign().blocks == 3 and not _sign().is_busy(), "one between joins them, and nothing moves")
	_expect(_sign().shown == _bits(["arrow", "", "cross"]), "each block shows what it did")
	_expect(_sign().position == Vector3(a), "it starts at the left, as one sees it")
	var hit := _player.get_world_3d().direct_space_state
	await _ticks(2)
	var ray := hit.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(2, 0.5, 4), Vector3(2, 0.5, -4), PlacedObjects.LARGE))
	_expect(not ray.is_empty() and absf(ray["position"].z - (SweepBoards.DEEP - 0.5)) < 0.01, "there is something to bump into, at its face")
	_world.remove_object("out", a + Vector3i(1, 0, 0))
	_expect(_signs().size() == 2 and _sign().shown == _bits(["arrow"]) and not _sign().is_busy(), "broken in the middle it is two again")
	_world.history.undo()
	_expect(_signs().size() == 1 and _sign().blocks == 3, "undone")
	_world.set_pictures({a: _show("circle")})
	_world.remove_object("out", a + Vector3i(2, 0, 0))
	_expect(_sign().blocks == 2 and _sign().is_busy() and _sign().target == _bits(["circle", ""]), "parted while it is being set, it goes on")

func _check_file() -> void:
	var was: Dictionary = _world.objects.duplicate(true)
	_world.save_map(FILE)
	_world.new_map(24)
	_expect(_signs().is_empty(), "a new map has none")
	_expect(_world.load_map(FILE) == OK and _world.objects == was, "opened again with its pictures")
	_expect(_sign().shown == _bits(["circle", ""]) and not _sign().is_busy(), "which are there at once")
	_expect(VoxelSave.uses_of(VoxelSave.read(FILE))["objects"].is_empty(), "it is none of the editor's objects")
	_expect(VoxelSave.as_in_the_game_file({"shape_palette": [], "objects": was})["objects"][Vector3i.ZERO]["id"] == "sweep_board", "in the shared game file as the editor spells it")
	_expect(SweepBoards.checked({"size": "small", "icons": ["arrow"]}).is_empty() and SweepBoards.checked("x").is_empty(), "what is not in order is left out")
	DirAccess.remove_absolute(FILE)

func _check_window() -> void:
	_player._put_feet(Vector3(0.5, 0.02, 1.8))
	_player.rotation.y = 0.0
	await _ticks(20)
	_expect(_interact.target() != null and _interact._objects.use_of(_interact.target()) == PlacedObjects.Use.BOARD, "beside it, E is for the sign")
	_expect(_interact._text.text.contains("Change the sign"), "and the note says so")
	var key := InputEventAction.new()
	key.action = "interact"
	key.pressed = true
	_interact._unhandled_input(key)
	await process_frame
	var window := _interact._signs
	_expect(window.visible and window._face.blocks == 2, "E opens its window")
	window.choose_icon("cross")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var side := window._face.size.y
	click.position = Vector2(side * 1.75, side * 0.75)
	window._face._gui_input(click)
	_expect(_world.objects[Vector3i(1, 0, 0)]["pictures"] == {"size": "small", "icons": ["", "", "", "cross"]}, "a click puts the small icon where it is (%s)" % _world.objects[Vector3i(1, 0, 0)].get("pictures"))
	_expect(_world.objects[Vector3i.ZERO]["pictures"] == _show("circle"), "the block beside it stays large")
	window.choose_size("large")
	window.put(1, 0)
	_expect(_world.objects[Vector3i(1, 0, 0)]["pictures"] == _show("cross"), "a large one takes the whole block")
	_world.edit("a telephone", {}, {Vector3i(6, 0, 0): {"id": "telephone", "turn": 0}})
	window.choose_icon("circle")
	window.put(1, 0)
	_world.history.undo()
	_expect(not _world.objects.has(Vector3i(6, 0, 0)) and _world.objects[Vector3i(1, 0, 0)]["pictures"] == _show("circle"), "another step taken back leaves the pictures put on since")
	var walkable: Walkable = _interact.get_node("../Walkable")
	walkable._changed = false
	window.clear()
	_expect(not walkable._changed, "a sign that changes is no new ground to walk on")
	_world.edit("a sign", {}, {Vector3i(6, 0, 0): {"id": SweepBoards.ID, "turn": 2}})
	_expect(walkable._changed, "one more sign is")
	_world.history.undo()
	_expect(not SweepBoards.joined(_signs()[0][1].map(func(at: Vector3i) -> PackedByteArray: return SweepBoards.bits_of(SweepBoards.pictures_of(_world.objects[at])))).has(1), "clear")
	_clear()
	_expect(not window.visible, "it closes when the sign is gone")
	await _ticks(2)

func _ask(steps: Array) -> Dictionary:
	return await _link.answer_to("edit_map", JSON.parse_string(JSON.stringify({"name": "Test", "steps": steps})))

func _check_claude() -> void:
	var put := {"do": "object", "object": SweepBoards.ID, "faces": "south"}
	var made := await _ask([put.merged({"at": [0, 2, 0]}), put.merged({"at": [1, 2, 0]}),
		{"do": "sign", "at": [1, 2, 0], "icons": ["arrow", "", "", "cross", "circle"]},
		{"do": "copy", "from": [0, 2, 0], "to": [1, 2, 0], "to_corner": [5, 2, 5], "turn": 1}])
	_expect(made["ok"] and _signs().size() == 2, "Claude puts up a sign, sets it and copies it (%s)" % made["text"])
	_expect(_world.objects[Vector3i(0, 2, 0)]["pictures"]["icons"] == ["arrow", "", "circle", ""] and _world.objects[Vector3i(1, 2, 0)]["pictures"]["icons"] == ["", "cross", "", ""], "the icons go along the top row, then the bottom one")
	var shown := _drawn._boards.values().map(func(one: SweepSign) -> PackedByteArray: return one.target)
	_expect(shown[0] == shown[1], "the copy, turned, shows the same")
	var again := await _ask([{"do": "sign", "at": [0, 2, 0], "size": "large", "icons": ["letter_a", "letter_b"]}])
	_expect(again["ok"] and _world.objects[Vector3i(1, 2, 0)]["pictures"] == _show("letter_b"), "and sets one that was there (%s)" % again["text"])
	_world.history.undo()
	_expect(_world.objects[Vector3i(1, 2, 0)]["pictures"]["size"] == "small", "which is one step to undo")
	var wrong := await _ask([{"do": "sign", "at": [0, 2, 0], "icons": ["dragon"]}])
	_expect(not wrong["ok"] and wrong["text"].contains("has no icon dragon"), "not an icon there is not")
	wrong = await _ask([{"do": "sign", "at": [0, 2, 0], "size": "large", "icons": ["arrow", "arrow", "arrow"]}])
	_expect(not wrong["ok"] and wrong["text"].contains("holds 2"), "nor too many (%s)" % wrong["text"])
	wrong = await _ask([{"do": "sign", "at": [9, 9, 9], "icons": []}])
	_expect(not wrong["ok"], "nor where there is none")
	var read := await _link.answer_to("read_blocks", {"from": [0.0, 2.0, 0.0], "to": [1.0, 2.0, 0.0]})
	_expect(read["text"].contains("shows small: arrow, blank, circle, blank"), "read_blocks tells what is on it")
	_clear()

func _check_loop() -> void:
	var put := {"do": "object", "object": SweepBoards.ID, "faces": "south"}
	SweepBoards.clock = 0.0
	var made := await _ask([put.merged({"at": [0, 0, 0]}), put.merged({"at": [1, 0, 0]}), {"do": "sign", "at": [0, 0, 0], "size": "large",
		"loop": [{"seconds": 20, "icons": ["arrow", "cross"]}, {"seconds": 10, "icons": ["circle", "cross"]}]},
		{"do": "copy", "from": [0, 0, 0], "to": [1, 0, 0], "to_corner": [6, 0, 6]}])
	_expect(made["ok"] and _signs().size() == 2 and _sign().shown == _bits(["arrow", "cross"]), "Claude gives a sign pictures to go through (%s)" % made["text"])
	_expect(_world.objects[Vector3i(6, 0, 6)].get("loop") == _world.objects[Vector3i.ZERO]["loop"], "a copy has them too")
	var steps: int = _world.history.get_version()
	SweepBoards.clock = 20.5
	await _ticks(60)
	_expect(_sign().target == _bits(["circle", "cross"]) and _sign().is_busy(), "when it is time the next is swept in")
	SweepBoards.clock = 30.5
	_drawn._look_in = 0.0
	await _ticks(3)
	_expect(_sign()._newest() == _bits(["arrow", "cross"]), "and then from the first again")
	_expect(steps == _world.history.get_version(), "which is no step of the history")
	_world.edit("out", {}, {Vector3i(1, 0, 0): {}})
	_world.edit("in", {}, {Vector3i(1, 0, 0): _board()})
	_expect(_world.objects[Vector3i.ZERO].has("loop"), "it goes on when a block is taken out")
	_world.history.undo()
	_world.history.undo()
	var was: Dictionary = _world.objects.duplicate(true)
	_world.save_map(FILE)
	_world.new_map(24)
	_expect(_world.load_map(FILE) == OK and _world.objects == was, "saved and opened again")
	DirAccess.remove_absolute(FILE)
	_expect(SweepBoards.checked_loop([{"size": "large", "icons": ["arrow"]}]).is_empty() and SweepBoards.checked_loop([{"size": "large", "icons": ["arrow"], "seconds": 0}])[0]["seconds"] == 10.0, "a file's list is checked")
	var read := await _link.answer_to("read_blocks", {"from": [0.0, 0.0, 0.0], "to": [0.0, 0.0, 0.0]})
	_expect(read["text"].contains("goes through: 20 s large: arrow; 10 s large: circle"), "read_blocks tells them")
	for wrong: Array in [[], [{"icons": ["arrow"]}], [{"seconds": 2, "icons": []}], [{"seconds": 20, "icons": ["dragon"]}], [7]]:
		var answer := await _ask([{"do": "sign", "at": [0, 0, 0], "loop": wrong}])
		_expect(not answer["ok"] and _world.objects == was, "not %s (%s)" % [wrong, answer["text"]])
	var window := _interact._signs
	window.open(_world, Vector3i.ZERO)
	window.choose_icon("cross")
	window.put(0, 0)
	_expect(_world.objects == was and not window._stop.disabled and window._clear.disabled, "in its window nothing is put on it by accident")
	SweepBoards.clock = 20.5
	await process_frame
	await process_frame
	_expect(window._showing[0]["icons"] == ["circle"], "the window goes along")
	window.stop()
	_expect(not window.changes() and window._stop.disabled and _world.objects[Vector3i.ZERO]["pictures"] == _show("circle"), "stopped, it keeps what it shows")
	_world.history.undo()
	_expect(_world.objects == was and window.changes(), "and that can be undone")
	window.stop()
	window.put(0, 0)
	_expect(not window.changes(), "then pictures can be put on it")
	window.hide()
	_clear()

func _check_build(main: Node) -> void:
	_player.global_position = Vector3(20, 1, 20)
	main.get_node("ModeManager").set_mode(1)
	await _ticks(3)
	_player.set_physics_process(false)
	_player.set_process(false)
	_editor.select_object(SweepBoards.ID)
	_editor.object_turn = 0
	_world.edit("one", {}, {Vector3i(0, 0, 0): _board(2)})
	var camera := _player.get_node("FPSCamera") as Camera3D
	camera.look_at_from_position(Vector3(4, 0.6, -0.3), Vector3(0.5, 0.5, -0.3))
	await _ticks(3)
	_editor._place_block()
	_expect(_world.objects.get(Vector3i(1, 0, 0), {}).get("turn") == 2 and _signs().size() == 1, "put at the side of one, it goes on with that sign")
	main.get_node("ModeManager").set_mode(0)
	_clear()
