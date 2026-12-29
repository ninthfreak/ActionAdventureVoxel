extends SceneTree
## Checks God mode's Surface Paint: its three modes, on the ground and on a wall. From
## this project's folder:
##
##   godot --headless --path . --script res://tools/paint_test.gd

var _world: Node
var _tool: PaintTool
var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	_world = main.get_node("VoxelWorld")
	_tool = PaintTool.new(_world)
	_tool._radius = 1
	_tool._block = Blocks.of("slab-half", "stone")
	var brick := Blocks.of("cube", "brick")
	var stairs := Blocks.of("stairs-4", "brick")
	var up := Vector3(0.0, 1.0, 0.0)

	# the middle block is stairs, turned
	for case: Array in [[PaintTool.What.BOTH, "slab-half", "stone", 0],
			[PaintTool.What.MATERIAL, "stairs-4", "stone", 2], [PaintTool.What.SHAPE, "slab-half", "brick", 2]]:
		_tool._what = case[0]
		var mode: String = PaintTool.WHAT_NAMES[case[0]]
		_build(brick, stairs)
		_tool.on_primary({"position": Vector3(0.0, 1.0, 0.0), "normal": up})
		_expect(_is(Vector3i.ZERO, case[1], case[2], case[3]), mode + ", on the ground")
		_expect(_is(Vector3i(2, 0, 0), "cube", "brick", 0), "  and nothing past the brush")

	_tool._what = PaintTool.What.MATERIAL
	for out: Vector3i in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.BACK, Vector3i.FORWARD]:
		_build(brick, brick)
		# a tower three across: a click on its side, with one block of that side covered
		var middle := Vector3i(0, 5, 0) + out
		var across := Vector3i(out.z, 0, out.x)
		for x in range(-1, 2):
			for z in range(-1, 2):
				for y in range(1, 9):
					_world.set_block_no_rebuild(x, y, z, brick)
		var cover := middle + across + out
		_world.set_block_no_rebuild(cover.x, cover.y, cover.z, brick)
		_tool.on_primary({"position": Vector3(middle) + Vector3(out) * 0.5 + up * 0.5, "normal": Vector3(out)})
		_expect(_is(middle, "cube", "stone", 0) and _is(middle + Vector3i.UP, "cube", "stone", 0)
			and _is(middle - across, "cube", "stone", 0), "a wall facing %s" % out)
		_expect(_is(middle + across, "cube", "brick", 0) and _is(middle - out, "cube", "brick", 0)
			and _is(Vector3i(middle.x, 8, middle.z), "cube", "brick", 0), "  not what is covered, behind or above")
	_world.history.undo()
	_expect(_is(Vector3i(0, 5, -1), "cube", "brick", 0), "one click is one step to undo")
	print("paint: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _build(ground: Vector2i, middle: Vector2i) -> void:
	_world.clear_world()
	for x in range(-4, 5):
		for z in range(-4, 5):
			_world.set_block_no_rebuild(x, 0, z, ground)
	_world.set_block_no_rebuild(0, 0, 0, middle, 2 if middle != ground else 0)

func _is(at: Vector3i, shape: String, material: String, rot: int) -> bool:
	return _world.get_block(at.x, at.y, at.z) == Blocks.of(shape, material) and _world.get_rot(at.x, at.y, at.z) == rot
