## Measures what Godot's own animation would save: the character system's animator (GDScript) against Godot's
## AnimationPlayer, on the same characters and clip. Bakes one clip into a Godot Animation (every bone's pose at
## BAKE_FPS, as the character system computes it), plays both on N characters, and prints the cost a frame and how
## far the baked pose is from the character system's. Results of 2026-12-28 are in docs/INTEGRATION.md.
##
##   godot --headless --path . --script res://tools/bench_native_animation.gd
extends SceneTree
const N := 30
const FRAMES := 300
const DT := 1.0 / 60.0
const BAKE_FPS := 30.0

func _make(game: GameFile) -> GameCharacter:
	var c := GameCharacter.new()
	root.add_child(c)
	c.setup(game, "traveler")
	c.animator.set_process(false)          # we drive it by hand, and time it
	return c

## Every bone's pose at each 1/BAKE_FPS of the clip, as the character system computes it, into an Animation.
func _bake(c: GameCharacter, clip: String) -> Animation:
	var sk := c.rig.skeleton
	var length := float(Animations.clip(clip)["length"])
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	var path := String(c.get_path_to(sk))
	var tracks := {}
	for b in sk.get_bone_count():
		var n := sk.get_bone_name(b)
		var tp := a.add_track(Animation.TYPE_POSITION_3D); a.track_set_path(tp, path + ":" + n)
		var tr := a.add_track(Animation.TYPE_ROTATION_3D); a.track_set_path(tr, path + ":" + n)
		var ts := a.add_track(Animation.TYPE_SCALE_3D); a.track_set_path(ts, path + ":" + n)
		tracks[b] = [tp, tr, ts]
	var steps := int(ceil(length * BAKE_FPS))
	for i in steps + 1:
		var t := minf(i / BAKE_FPS, length)
		c.rig.apply_pose_values(Animations.sample(clip, t))
		for b in sk.get_bone_count():
			a.position_track_insert_key(tracks[b][0], t, sk.get_bone_pose_position(b))
			a.rotation_track_insert_key(tracks[b][1], t, sk.get_bone_pose_rotation(b))
			a.scale_track_insert_key(tracks[b][2], t, sk.get_bone_pose_scale(b))
	a.optimize()
	return a

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var game := GameCharacter.load_game("")
	var clip := "running"
	var t0 := Time.get_ticks_usec()
	var one := _make(game)
	printerr("one character built: %d ms; bones %d" % [(Time.get_ticks_usec() - t0) / 1000, one.rig.skeleton.get_bone_count()])
	t0 = Time.get_ticks_usec()
	var anim := _bake(one, clip)
	printerr("baked '%s' (%.2f s) at %d fps: %d ms, %d tracks" % [clip, anim.length, BAKE_FPS, (Time.get_ticks_usec() - t0) / 1000, anim.get_track_count()])
	var chars: Array[GameCharacter] = [one]
	for i in N - 1: chars.append(_make(game))
	# 1. The character system's animator, as the game plays it.
	for c in chars: c.animator.play(clip, 0.0)
	var t := Time.get_ticks_usec()
	for f in FRAMES:
		for c in chars: c.animator.advance(DT)
	var ours := float(Time.get_ticks_usec() - t) / FRAMES
	# 2. Godot's AnimationPlayer on the same characters, the baked clip.
	var players: Array[AnimationPlayer] = []
	for c in chars:
		c.animator.playing = false
		var lib := AnimationLibrary.new(); lib.add_animation(clip, anim)
		var p := AnimationPlayer.new(); c.add_child(p)
		p.root_node = p.get_path_to(c)
		p.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		p.add_animation_library("", lib); p.play(clip)
		players.append(p)
	t = Time.get_ticks_usec()
	for f in FRAMES:
		for p in players: p.advance(DT)
	var native := float(Time.get_ticks_usec() - t) / FRAMES
	# 3. Same pose? Compare bones at one time.
	var probe := 0.37
	players[0].seek(probe, true)
	var sk := chars[0].rig.skeleton
	var baked_rot := []
	for b in sk.get_bone_count(): baked_rot.append(sk.get_bone_pose_rotation(b))
	chars[0].rig.apply_pose_values(Animations.sample(clip, probe))
	var worst := 0.0
	for b in sk.get_bone_count(): worst = maxf(worst, rad_to_deg((baked_rot[b] as Quaternion).angle_to(sk.get_bone_pose_rotation(b))))
	printerr("RESULT %d characters, per frame: character system %.3f ms (%.3f each), AnimationPlayer %.3f ms (%.3f each), %.0fx" % [N, ours / 1000.0, ours / 1000.0 / N, native / 1000.0, native / 1000.0 / N, ours / native])
	printerr("RESULT worst bone difference at %.2f s between keys: %.2f degrees" % [probe, worst])
	printerr("RESULT baked clip memory, about: %d KB" % [anim.get_track_count() * (int(anim.length * BAKE_FPS) + 1) * 16 / 1024])
	quit()
