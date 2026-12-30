extends SceneTree
## Daylight in the block world (scripts/sky_light.gd): all of it in town, indoors too, and none
## deep in a mine. Headless:  godot --headless --fixed-fps 60 --path . --script tools/dark_test.gd

var _failed := 0
var _world: Node
var _sky: SkyLight

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_sky = main.get_node("SkyLight")
	for number in [1337, 7, 21]:
		_world.regenerate(number)
		await _worked_out()
		var darkest := 1.0
		var inside := 0
		for x in range(-30, 31):
			for z in range(-30, 31):
				for y in 12:
					if not Blocks.is_solid(_world.get_block(x, y, z)):
						var light := _sky.at(Vector3(x, y + 0.5, z))
						darkest = minf(darkest, light)
						inside += int(light < 1.0)
		_expect(darkest > 0.6 and inside > 100, "town %d is light, indoors too: %.2f the least" % [number, darkest])

	_world.new_map(24)
	await _dig([{"do": "tunnel", "path": [[0, 0, -20], [0, -12, 0], [0, -12, 18]]}])
	_expect(_light(0, 0, -20) == 1.0 and _light(0, 5, 5) == 1.0, "all of it outside")
	var last := 1.0
	var falls := true
	for step: Array in [[0, -20], [-3, -14], [-6, -9], [-9, -4], [-12, 1], [-12, 6]]:
		var light := _light(0, step[0], step[1])
		falls = falls and light <= last
		last = light
	_expect(falls and last == 0.0, "less the further down, and none at the bottom")
	_expect(_light(0, -40, 0) == 0.0 and _light(0, -300, 0) == 0.0, "none in the rock")
	_world.new_map(48)
	_world.edit("a hole", {Vector3i(3, -50, 3): Vector3i.ZERO})
	var holes := 0                                    # the rock's chunks once shared one array, and all had it
	for ck: Vector3i in _world.get_chunk_keys():
		if ck.y < -1:
			holes += _world.get_chunk_data(ck).shapes.count(ShapeRegistry.AIR)
	_expect(holes == 1, "one block dug deep down is one hole (%d)" % holes)
	_world.new_map(24)
	var whole := {}                                    # a chunk that is all dug has no blocks, and is not rock
	for x in range(-16, 0):
		for y in range(-48, -32):
			for z in range(-16, 0):
				whole[Vector3i(x, y, z)] = Vector3i.ZERO
	_world.edit("a chunk", whole)
	await _worked_out()
	_expect(_light(-8, -40, -8) == 0.0, "none in a cavern shut in, as big as a chunk")
	await _dig([{"do": "box", "from": [-8, -33, -8], "to": [-8, -1, -8], "material": "air"}])
	_expect(_light(-8, -47, -8) == 1.0 and _light(-1, -40, -8) > 0.9, "a shaft from the sky lights it")
	await _dig([{"do": "box", "from": [-8, -1, -8], "to": [-8, -1, -8], "material": "stone"}])
	_expect(_light(-8, -47, -8) == 0.0, "and shut again, none")
	_expect(_light(-24, -100, 0) == 0.0 and _light(-40, 3, 0) == 1.0, "off the map, by the height")
	print("dark: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _light(x: int, y: int, z: int) -> float:
	return _sky.at(Vector3(x, y + 0.5, z))

func _dig(steps: Array) -> void:
	var edit := MapEdit.new(_world)
	if not edit.run(JSON.parse_string(JSON.stringify(steps))):
		_expect(false, edit.error)
	_world.edit("dug", edit.cells)
	edit.free()
	await _worked_out()

## For the blocks as they are now, and not one that was under way.
func _worked_out() -> void:
	await process_frame
	while _sky._changed or _sky._task != -1:
		await process_frame
