extends SceneTree
## The editor's table in the game: chosen and placed in Build mode, joined to the ones beside it,
## undone, bumped into, saved, and stood there by Claude. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/table_test.gd

const FILE := "user://table_test.vxel"
const WHITE := "fiberglass/steel/steel"
var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _editor: Node
var _objects: PlacedObjects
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

## The cells of each table that is drawn, the smallest first.
func _tables() -> Array:
	var out := _objects._tables.keys().map(func(one: Array) -> int: return one[2].size())
	out.sort()
	return out

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	_editor = main.get_node("BlockEditor")
	_objects = main.get_node("Objects")
	_link = main.get_node("MapLink")
	_world.new_map(24)
	await _ticks(5)
	_check_registry()
	await _check_build(main)
	_check_joining()
	await _check_bump(main)
	_check_file()
	await _check_claude()
	await _check_picker(main)
	print("tables: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _check_registry() -> void:
	print("- what there is")
	_expect("table" in ObjectRegistry.names() and ObjectRegistry.is_table("table") and not ObjectRegistry.is_table("chair"), "there is a table")
	_expect(ObjectRegistry.palettes_of("table").size() == ObjectRegistry.TABLES.size(), "every one to choose is of materials there are")
	_expect(not "oak" in ObjectRegistry.usual_palette("table"), "the usual one is not oak (%s)" % ObjectRegistry.usual_palette("table"))
	_expect(ObjectRegistry.table_materials(WHITE) == {"top": "fiberglass", "frame": "steel", "legs": "steel"}
		and ObjectRegistry.table_materials("wood") == {"top": "wood", "frame": "wood", "legs": "wood"}, "three materials, or one for all")
	_expect(not ObjectRegistry.is_palette("table", "cheese") and not ObjectRegistry.is_palette("table", "steel/steel") and not ObjectRegistry.is_palette("table", ""), "not of what there is not, nor of two")
	_expect(not ObjectRegistry.color_of("table", "fiberglass/steel/steel").is_equal_approx(ObjectRegistry.color_of("table", "wood")), "each has a color to show")

## Look from here to there; headless there is no mouse to capture, so what the click calls is called.
func _aim(from: Vector3, to: Vector3) -> void:
	_player.set_physics_process(false)
	var camera := root.get_camera_3d()
	camera.look_at_from_position(from, to)
	await _ticks(2)
	camera.look_at_from_position(from, to)

func _check_build(main: Node) -> void:
	print("- Build mode")
	main.get_node("ModeManager").set_mode(1)
	await _ticks(3)
	_editor.select_object("table", WHITE)
	await _aim(Vector3(2.0, 2.5, 3.0), Vector3(2.0, 0.0, 0.0))
	_editor._place_block()
	var at := Vector3i(2, 0, 0)
	_expect(_world.objects.get(at, {}) == {"id": "table", "turn": _editor.object_turn, "palette": WHITE}, "a click puts a table down")
	await _ticks(2)
	await _aim(Vector3(2.0, 2.5, 3.0), Vector3(2.0, 0.75, 0.0))
	_editor.set_tool(1)
	_editor._delete_block()
	_expect(_world.objects.is_empty() and _tables() == [], "pointed at and deleted, it is gone")
	_world.history.undo()
	_expect(_world.objects.has(at) and _tables() == [1], "undone, it is back")
	_world.history.undo()
	_expect(_world.objects.is_empty() and _tables() == [], "undone again, there was none")
	main.get_node("ModeManager").set_mode(0)
	_player.set_physics_process(true)

func _put(cells: Array, palette: String) -> void:
	var these := {}
	for at: Vector3i in cells:
		these[at] = {"id": "table", "turn": 0, "palette": palette}
	_world.edit("tables", {}, these)

func _check_joining() -> void:
	print("- joining")
	_put(range(4).map(func(x: int) -> Vector3i: return Vector3i(x, 0, 4)), WHITE)
	_expect(_tables() == [4], "four in a row are one")
	var one: BlockTable = _objects._tables.values()[0]
	_expect(one.corners().size() == 4 and one.position == Vector3(0, 0, 4), "on four legs, where they were put")
	_put([Vector3i(0, 0, 5)], "steel")
	_expect(_tables() == [1, 4] and _objects._tables.values().has(one), "one of other materials stands on its own, and the first is left as it was")
	_put([Vector3i(0, 1, 4)], WHITE)
	_expect(_tables() == [1, 1, 4], "nor does one on another floor join")
	_world.edit("turned", {}, {Vector3i(4, 0, 4): {"id": "table", "turn": 1, "palette": WHITE}})
	_expect(_tables() == [1, 1, 5], "the way it was turned does not matter")
	_world.remove_object("one out", Vector3i(2, 0, 4))
	_expect(_tables() == [1, 1, 2, 2], "one taken out of the middle leaves two")
	_world.history.undo()
	_expect(_tables() == [1, 1, 5], "and undone, they are one")
	_put([Vector3i(3, 0, 5), Vector3i(3, 0, 6)], WHITE)
	_expect(_tables() == [1, 1, 7] and _objects._tables.values().any(func(t: BlockTable) -> bool: return t.corners().size() == 5 or t.corners().size() == 6), "round a corner too")
	for i in 7:
		_world.history.undo()
	_expect(_world.objects.is_empty() and _tables() == [], "all undone")

func _check_bump(main: Node) -> void:
	print("- in the way")
	_put(range(-2, 3).map(func(x: int) -> Vector3i: return Vector3i(x, 0, 0)), "steel")
	await _ticks(3)
	var space := _player.get_world_3d().direct_space_state
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(1.5, 3, 0), Vector3(1.5, -2, 0), 1 | PlacedObjects.LARGE))
	_expect(absf(down.get("position", Vector3.ZERO).y - BlockTable.HEIGHT) < 0.01, "its top is solid, between two blocks as well")
	_player.global_position = Vector3(0.0, 0.1, 2.5)
	_player.velocity = Vector3.ZERO
	await _ticks(20)
	var hit := _player.move_and_collide(Vector3(0, 0, -5))
	_expect(hit != null and _player.global_position.z > 0.5, "nobody walks through it (%.2f)" % _player.global_position.z)
	_expect(PlacedObjects.faces_in(_world.objects).size() == 5, "and townspeople are told to walk around it")
	_world.history.undo()

func _check_file() -> void:
	print("- saved")
	_put([Vector3i(5, 0, 5), Vector3i(6, 0, 5)], WHITE)
	_put([Vector3i(8, 0, 5)], "wood")
	var was: Dictionary = _world.objects.duplicate(true)
	_expect(_world.save_map(FILE, "Tables"), "saved")
	_world.new_map(24)
	_expect(_tables() == [], "a new map has none")
	_expect(_world.load_map(FILE) == OK and _world.objects == was and _tables() == [1, 2], "opened again, they are as they were")
	var data := VoxelSave.read(FILE)
	var uses := VoxelSave.uses_of(data)
	_expect("fiberglass" in uses["materials"] and "wood" in uses["materials"] and uses["materials"].count("steel") == 1 and not "table" in uses["objects"],
		"the game file says what they are made of (%s)" % ", ".join(uses["materials"]))
	_expect(VoxelSave.as_in_the_game_file(data)["objects"][Vector3i(5, 0, 5)] == {"id": "table", "turn": 0, "palette": WHITE}, "and the shared file has them so")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE))

func _check_claude() -> void:
	print("- Claude")
	_world.new_map(24)
	var said: Dictionary = await _link.answer_to("list_blocks", {})
	_expect("table (1 x 1 x 1" in said["text"] and "top/frame/legs" in said["text"], "is told of it")
	said = await _link.answer_to("edit_map", {"name": "t", "steps": [
		{"do": "object", "object": "table", "at": [0, 0, 0], "palette": "plastic-orange/steel-rusted/steel"},
		{"do": "object", "object": "table", "at": [1, 0, 0], "palette": "plastic-orange/steel-rusted/steel"},
		{"do": "object", "object": "chair", "at": [0, 0, 1]},
		{"do": "copy", "from": [0, 0, 0], "to": [1, 0, 1], "to_corner": [5, 0, 5], "turn": 1}]})
	_expect(said["ok"] and _tables() == [2, 2], "puts tables of any materials, and copies them (%s)" % said["text"].left(80))
	said = await _link.answer_to("edit_map", {"name": "t", "steps": [{"do": "object", "object": "table", "at": [0, 0, 4], "palette": "cheese"}]})
	_expect(not said["ok"] and "top/frame/legs" in said["text"], "not of cheese: %s" % said["text"].left(110))
	said = await _link.answer_to("read_blocks", {"from": [0.0, 0.0, 0.0], "to": [1.0, 1.0, 1.0]})
	_expect("object table" in said["text"] and "plastic-orange/steel-rusted/steel" in said["text"], "and reads them")

func _check_picker(main: Node) -> void:
	print("- the picker")
	root.size = Vector2i(1152, 648)
	main.get_node("ModeManager").set_mode(1)
	var selector: Node = main.get_node("BlockSelectorUI")
	var picker: BlockPicker = selector._picker
	_editor.select_object("table", WHITE)
	selector._open()
	await _ticks(3)
	_expect(Rect2(Vector2.ZERO, root.get_visible_rect().size).encloses(Rect2(picker.position, picker.size)), "fits the screen (%s)" % picker.size)
	var tops := picker._colors.get_children()
	_expect(picker._color_title.text == "Tabletop" and tops.size() == ObjectRegistry.TABLES.size(), "its tops: %s" % ", ".join(tops.map(func(b: Button) -> String: return b.text.strip_edges())))
	_expect(tops.filter(func(b: Button) -> bool: return b.button_pressed).map(func(b: Button) -> String: return b.text.strip_edges()) == ["Fiberglass"], "the one chosen is marked")
	tops[3].pressed.emit()
	_expect(_editor.selected_object == "table" and _editor.selected_palette == ObjectRegistry.TABLES[3] and not picker.visible, "a click on another chooses it and closes")
