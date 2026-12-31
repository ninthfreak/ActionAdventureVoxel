extends SceneTree
## File > New: the dialog's choices, and that each feature is in the map when checked and not
## otherwise. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/new_map_test.gd

const ALL: Array[String] = ["hills", "lake", "river", "town", "trees", "boulders"]
var _failed := 0
var _world: Node
var _player: CharacterBody3D

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _run() -> void:
	_expect(MapGenParams.new().hash_value() == 1804230939, "the world the game starts in is not made anew (if its settings were changed on purpose, change this)")
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	for i in 5:
		await physics_frame
	await _check_dialog(main)
	_check_features()
	print("new map: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _check_dialog(main: Node) -> void:
	var menu: Node = main.get_node("MenuBar")
	var before: String = _world.current_path
	menu._on_file_item(menu.FileItem.NEW)
	await process_frame
	var dialog: NewMapDialog = menu._new_dialog
	_expect(dialog.visible and _world.current_path == before, "New asks first")
	_expect(dialog._checks.size() == 10 and dialog._checks.values().all(func(one: CheckBox) -> bool: return not one.button_pressed), "nothing is checked")
	_expect(dialog._checks["boulders"].disabled and not dialog._seed.editable, "boulders wait for hills, the seed for anything")
	dialog.get_cancel_button().pressed.emit()
	await process_frame
	_expect(not dialog.visible and _world.current_path == before and _player.control_enabled, "Cancel changes nothing")
	menu._on_file_item(menu.FileItem.NEW)
	await process_frame
	dialog.get_ok_button().pressed.emit()
	for i in 30:
		await physics_frame
	_expect(_world.current_path == "" and _count() == {"grass": 160 * 160}, "Create makes flat grass, 160 m across (%s)" % _count())
	menu._on_file_item(menu.FileItem.NEW)
	dialog._checks["hills"].button_pressed = true
	dialog._checks["boulders"].button_pressed = true
	dialog._size.select(0)
	dialog.get_ok_button().pressed.emit()
	for i in 60:
		await physics_frame
	var feet: float = _player.global_position.y + _player._feet_height()
	_expect(_player.is_on_floor() and _world.get_block(0, roundi(feet) - 1, 0) != Blocks.AIR, "the player stands on it, in the middle (y %.2f)" % feet)

## What is to be seen from above: how many columns have each material on top.
func _count() -> Dictionary:
	var out := {}
	var half := 160
	for x in range(-half, half):
		for z in range(-half, half):
			for y in range(24, -6, -1):
				var block: Vector2i = _world.get_block(x, y, z)
				if block != Blocks.AIR:
					var top := MaterialRegistry.get_name_of(block.y)
					out[top] = out.get(top, 0) + 1
					break
	return out

func _check_features() -> void:
	for across: int in [96, 160, 256]:
		var began := Time.get_ticks_msec()
		_world.generate_map(MapGenParams.for_map(ALL, across, 5))
		print("          %d m with everything: %d ms" % [across, Time.get_ticks_msec() - began])
	for number in [1, 2, 3, 4]:
		for feature in ALL:
			var asked: Array[String] = [feature]
			if feature == "boulders":
				asked.append("hills")
			_world.generate_map(MapGenParams.for_map(asked, 96, number))
			var seen := _count()
			var has := {"hills": _high() > 500, "water": seen.get("water", 0) > 90, "town": seen.get("asphalt", 0) > 100,
				"trees": seen.get("leaves", 0) > 20,
				"boulders": seen.keys().any(func(top: String) -> bool: return top.begins_with("stone-flecked"))}
			var wanted := {"hills": "hills" in asked, "water": feature in ["lake", "river"], "town": feature == "town",
				"trees": feature == "trees", "boulders": feature == "boulders"}
			if feature == "town":
				seen.erase("water")                   # the plaza's fountain
			var dry: bool = wanted["water"] or seen.get("water", 0) == 0
			_expect(has == wanted and dry, "%s alone, seed %d%s" % [feature, number, "" if has == wanted and dry else " %s %s" % [has, seen]])
	for across: int in [96, 160, 256]:
		var dry := true
		for number in 8:
			var params := MapGenParams.for_map(ALL, across, number)
			_world.generate_map(params)
			var town := params.town_half_extent
			for x in range(-town, town + 1):
				for z in range(-town, town + 1):
					dry = dry and _world.get_block(x, -1, z) != Blocks.of("cube", "water")
		_expect(dry, "no lake or river in the town, %d m across" % across)

func _high() -> int:
	var out := 0
	for x in range(-48, 48):
		for z in range(-48, 48):
			out += int(_world.get_block(x, 1, z).y in [MaterialRegistry.get_id("grass"), MaterialRegistry.get_id("dirt")])
	return out
