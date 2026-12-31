extends SceneTree
## The player is never held fast by the corner of a wall (docs/movement-freeze.md). It is put at many
## exact places round one, and walks off by its own keys, to where nothing is in the way. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/freeze_test.gd

const CORNER := Vector3(-37.5, 0.0, -17.5)           ## on the street: a wall east of it, floor blocks meeting there
const AWAY := {"move_left": Vector3.LEFT, "move_up": Vector3.FORWARD, "move_down": Vector3.BACK}
const TICKS := 20
var _failed := 0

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
	main.get_node("VoxelWorld").generate_map(MapGenParams.for_map(["street"], 96, 96))
	main.get_node("CameraRig").camera_rotate_degrees = 0.0
	var player: CharacterBody3D = main.get_node("Player")
	for i in 10:
		await physics_frame
	var high: float = -player._feet_height()
	var held := {}
	var most := 0.0                                  # that it was ever off the floor
	var tried := 0
	for action: String in AWAY:
		held[action] = 0
		for x in [0.0, 0.0003, 0.0007]:
			for z in [-0.001, -0.0005, 0.0, 0.0005, 0.001]:
				for y in [0.0, 0.0005, 0.00094, 0.0015]:
					var from := CORNER + Vector3(x - 0.35, high + y, z)
					player.velocity = Vector3.ZERO
					player.global_position = from
					Input.action_press(action)
					for i in TICKS:
						await physics_frame
						most = maxf(most, player.global_position.y - high)
					Input.action_release(action)
					tried += 1
					if (player.global_position - from).dot(AWAY[action]) < 0.2:
						held[action] += 1
	_expect(held.values().all(func(count: int) -> bool: return count == 0), "%d walks off from a corner of a wall; held fast: %s" % [tried, held])
	_expect(most < 0.02, "and never lifted to be seen (%.1f mm at most)" % (most * 1000.0))
	print("freeze: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))
