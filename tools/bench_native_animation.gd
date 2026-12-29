## What characters on the move cost: whole frames with 30 of them running, as the game plays them (GameCharacter.play,
## which is Godot's AnimationPlayer), less the same frames with none. Headless, so without what the graphics card draws.
## Until 2026-12-29 it compared the character system's own clip player with Godot's; that player is gone, and
## VoxelCharacterMaker's tests/test_native.gd watches it does not come back. Results are in docs/INTEGRATION.md.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/bench_native_animation.gd
extends SceneTree
const N := 30
const FRAMES := 300

func _initialize() -> void:
	_go.call_deferred()

## The middle one of FRAMES frames, in ms.
func _frame_ms() -> float:
	var times: Array[float] = []
	for i in FRAMES:
		var t := Time.get_ticks_usec()
		await process_frame
		times.append((Time.get_ticks_usec() - t) / 1000.0)
	times.sort()
	return times[FRAMES / 2]

func _go() -> void:
	for i in 10:
		await process_frame
	var empty: float = await _frame_ms()
	var game := GameCharacter.load_game("")
	var chars: Array[GameCharacter] = []
	for i in N:
		var c := GameCharacter.new()
		root.add_child(c)
		c.setup(game, "traveler")
		c.position.x = i
		chars.append(c)
	for c in chars:
		c.play("running", 0.0)
	for i in 30:
		await process_frame
	var full: float = await _frame_ms()
	print("RESULT %d characters running: %.3f ms a frame (%.4f each)" % [N, full - empty, (full - empty) / N])
	quit()
