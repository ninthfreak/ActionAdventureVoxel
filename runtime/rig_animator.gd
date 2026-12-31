@tool
class_name RigAnimator
extends Node

## Plays animation clips (Animations) on a LowpolyRig with Godot's own AnimationTree (owner, 2026-12: "we need to use
## the native animation system"). ClipBaker works a clip out as a Godot Animation the first time this figure plays it;
## after that no script runs while the character moves: this has no _process, and must not get one
## (tests/test_native.gd).
##
## Changing clips blends from the clip or the pose the figure had to the new clip over `crossfade` seconds (Godot's
## blending), so a walk starts from wherever an idle was. A clip that does not loop holds its last pose and says so
## (finished); its crossfade is never longer than it is. `speed` is how fast the clip plays (1: its own
## pace); the game sets it for a clip that travels (Animations.cycle_distance) so that the feet keep pace with the
## node. Set in the same frame as play, it leaves the crossfade its own seconds. At 0 the clip stands still, and one that
## does not loop does not end; under 0 it goes backward (a walk back), and one that does not loop goes from its end to
## its start and has ended there.
##
## Over that clip, or over a pose with no clip, another can play on some of the body only (play_over: the upper body or
## one arm): a wave or a reload while the legs walk on. It blends in, plays at its own pace and blends out again. One
## at a time: a second takes over from the first.
##
## The tree is `tree`, a child of the rig: its library holds the clips this figure has played (animation()). In it: two
## slots a clip can be in, the one playing and the one it blends from, behind a Transition; the speed (TimeScale); then
## two layers for what plays over it (OneShot, filtered to some of the bones), so that one over-clip can blend into
## another. An AnimationPlayer alone plays the slots for a seventh less, but cannot keep a clip to some of the bones
## (docs/NOTES.md has the numbers).

## Under what plays over it, the hands can be on an object (grip: MountedGun): the arms worked out at a few places of the
## object, which Godot blends between (a BlendSpace1D, at GRIP_AT), so that they follow a gun as it tilts with no script.
## Those two nodes are in the tree only while they are.

signal finished(clip_name: String)
## A clip played over the other came to its end (not sent for one that was stopped, or that another took over from).
signal over_finished(clip_name: String)
## A moment in a clip that plays: a foot coming down ("foot_L", "foot_R": worked out from the feet, ClipBaker), or one the
## clip has by name ("hit"). Godot calls it as it plays past it; sent at the frame's end, so that whoever hears it can
## play another clip. Through a crossfade the footsteps are those of the clip that shows most, and only its own.
signal moment(what: String, clip_name: String)

## The name, in the tree's library, of the pose a crossfade starts from, and what the names of the clips played over
## others start with. Not a clip's: an id has no such letters.
const FROM := "~from"
const OVER := "~over "
const GRIP := "~grip "
## Where in the tree the hands are between the places given to grip(): what a Tween moves (MountedGun).
const GRIP_AT := "parameters/grips/blend_position"
const GRIP_HOLDS := "parameters/hands/blend_amount"

## What a clip played over another can move, and the parts that is. The hips and the legs are always the other's.
const UPPER := "upper body"
const LEFT_ARM := "left arm"
const RIGHT_ARM := "right arm"
const MOVES := {
	UPPER: ["chest", "head", "clavicle_L", "upper_arm_L", "forearm_L", "hand_L",
		"clavicle_R", "upper_arm_R", "forearm_R", "hand_R"],
	LEFT_ARM: ["clavicle_L", "upper_arm_L", "forearm_L", "hand_L"],
	RIGHT_ARM: ["clavicle_R", "upper_arm_R", "forearm_R", "hand_R"],
}

var rig: LowpolyRig = null
var tree: AnimationTree = null
var clip_name := ""
var speed := 1.0: set = set_speed
## seconds into the clip (in its own time, within its length)
var time: float: get = get_time, set = set_time
var playing: bool: get = is_playing
## the clip playing over it ("" for none), and the parts it moves
var over := ""
var over_parts: Array = []
## seconds into it (0 with none)
var over_time: float: get = get_over_time

## the parts that hold on to an object ([]: none do)
var grips: Array = []
var _letting_go: Tween = null
var _fade := 0.0
## play() was called and Godot has not been told yet (_begin): at the frame's end, or when somebody looks
var _waiting := false
var _start := 0.0
## the clip is under way (a clip that is over, or stopped, is not)
var _on := false
## the pose under an over-clip when no clip plays: the figure's own, without what the over-clip does to it
var _under: Dictionary = {}
var _slot := "a"
var _layer := "a"
## what the library was made for (LowpolyRig.clip_key) and each clip in it: its name there -> the clip it was made from
var _made_for: Array = []
var _made := {}
## moments played past and not sent yet; and none are heard while the clip is moved to a place in it (_seek)
var _heard: Array = []
var _deaf := false


static func make(p_rig: LowpolyRig) -> RigAnimator:
	var a := RigAnimator.new()
	a.name = "Animator"
	a.rig = p_rig
	p_rig.rebuilt.connect(a._on_rebuilt)
	a.tree = AnimationTree.new()
	a.tree.name = "Clips"
	a.tree.active = false
	a.tree.add_animation_library("", AnimationLibrary.new())
	a.tree.tree_root = _layout()
	a.tree.callback_mode_method = AnimationMixer.ANIMATION_CALLBACK_MODE_METHOD_IMMEDIATE
	a.tree.animation_finished.connect(func(_which: StringName) -> void: a._look_for_ends())
	p_rig.add_child(a.tree)
	return a


static func _layout() -> AnimationNodeBlendTree:
	var t := AnimationNodeBlendTree.new()
	for slot in ["a", "b", "over_a", "over_b"]:
		t.add_node(slot, AnimationNodeAnimation.new())
		t.add_node("seek_" + slot, AnimationNodeTimeSeek.new())
		t.connect_node("seek_" + slot, 0, slot)
	var now := AnimationNodeTransition.new()
	now.input_count = 2
	t.add_node("now", now)
	for i in 2:
		now.set_input_name(i, ["a", "b"][i])
		t.connect_node("now", i, ["seek_a", "seek_b"][i])
	t.add_node("speed", AnimationNodeTimeScale.new())
	t.connect_node("speed", 0, "now")
	var under := "speed"
	for layer in ["a", "b"]:
		var shot := AnimationNodeOneShot.new()
		shot.filter_enabled = true
		shot.set_filter_path(ClipBaker.HEARS_OVER, true)     # its own moments are heard, and the other's still are
		t.add_node("shot_" + layer, shot)
		t.connect_node("shot_" + layer, 0, under)
		t.connect_node("shot_" + layer, 1, "seek_over_" + layer)
		under = "shot_" + layer
	t.connect_node("output", 0, under)
	return t


## Play a clip from its start, blending in from the pose the figure has now. False, and nothing changed, with no such clip.
func play(p_clip: String, crossfade: float = 0.2) -> bool:
	if Animations.clip(p_clip).is_empty():
		push_error("no animation '%s'" % p_clip)
		return false
	if _waiting:
		_begin()                                     # two in one frame: the second blends from the first's start
	clip_name = p_clip
	_fade = maxf(crossfade, 0.0)
	_start = 0.0
	_waiting = true
	_begin_if_waiting.call_deferred()
	return true


## Play a clip on some of the body (`moves`: UPPER, LEFT_ARM or RIGHT_ARM; "" the clip's own, else UPPER) over whatever
## the figure is doing, blending in and out over `crossfade` seconds. Its own hips' turn goes to the chest, so the upper
## body faces as the clip has it. What is held in both hands stays in its main hand; an arm the clip moves lets go of
## it meanwhile. A clip that loops goes on until stop_over. False, and nothing done, with no such clip or no figure yet.
func play_over(p_clip: String, moves: String = "", crossfade: float = 0.15) -> bool:
	var c := Animations.clip(p_clip)
	if c.is_empty():
		push_error("no animation '%s'" % p_clip)
		return false
	if rig == null or rig.body_figure() == null:
		return false
	var parts: Array = MOVES.get(moves if not moves.is_empty() else String(c.get("moves", UPPER)), [])
	if parts.is_empty():
		push_error("'%s': a clip plays over another on the %s" % [moves, ", ".join(MOVES.keys())])
		return false
	_begin_if_waiting()
	_play_over(p_clip, parts, crossfade, 0.0)
	return true


## End what plays over the clip, blending back.
func stop_over(crossfade: float = 0.15) -> void:
	if over.is_empty():
		return
	over = ""
	_shot(_layer).fadeout_time = maxf(crossfade, 0.0)
	tree.set("parameters/shot_%s/request" % _layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	if rig.is_inside_tree():                         # Godot does not say when it has blended out
		rig.get_tree().create_timer(crossfade + 0.05).timeout.connect(_look_for_ends)


## Put the hands on an object, blending in: held[i] is {"pose", "step"} (HeldItemShape.gripped) for the object at at[i] (a
## gun's tilt), in rising order; `now` where it is. They stay on through every clip, but for an arm that plays another over
## it, till let_go. Again for other places.
func grip(at: Array, held: Array, now: float, crossfade: float = 0.25) -> void:
	if rig.body_figure() == null:
		return
	_begin_if_waiting()
	_drop_grips()
	if not _on and not _over_shows():
		_stand_under()
	_keep_for(rig.clip_key())
	grips = (held[0]["pose"] as Dictionary).keys()
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = float(at[0]) - 1.0
	space.max_space = float(at[-1]) + 1.0
	for i in at.size():
		_put(GRIP + str(i), ClipBaker.gripping(rig, held[i]["pose"], held[i]["step"]))
		var one := AnimationNodeAnimation.new()
		one.animation = GRIP + str(i)
		space.add_blend_point(one, at[i], -1, "at%d" % i)
	var hands := AnimationNodeBlend2.new()
	hands.filter_enabled = true
	hands.set_filter_path(ClipBaker.ITSELF, true)
	for part: String in grips + ["clavicle_L", "clavicle_R"]:
		hands.set_filter_path(NodePath("%s:%s" % [ClipBaker.SKELETON, part]), true)
	var t: AnimationNodeBlendTree = tree.tree_root
	t.add_node("grips", space)
	t.add_node("hands", hands)
	t.disconnect_node("shot_a", 0)
	t.connect_node("hands", 0, "speed")
	t.connect_node("hands", 1, "grips")
	t.connect_node("shot_a", 0, "hands")
	tree.set(GRIP_AT, now)
	tree.active = true
	if crossfade > 0.0 and rig.is_inside_tree():
		tree.set(GRIP_HOLDS, 0.0)
		_letting_go = rig.create_tween()
		_letting_go.tween_property(tree, GRIP_HOLDS, 1.0, crossfade)
	else:
		tree.set(GRIP_HOLDS, 1.0)
	tree.advance(0.0)
	rig.drive(self)


## Take the hands off again, blending back.
func let_go(crossfade: float = 0.25) -> void:
	if grips.is_empty():
		return
	if crossfade > 0.0 and rig.is_inside_tree():
		if _letting_go != null:
			_letting_go.kill()
		_letting_go = rig.create_tween()
		_letting_go.tween_property(tree, GRIP_HOLDS, 0.0, crossfade)
		_letting_go.tween_callback(let_go.bind(0.0))
		return
	tree.set(GRIP_HOLDS, 0.0)
	tree.advance(0.0)
	_drop_grips()
	_look_for_ends()


func _drop_grips() -> void:
	if _letting_go != null:
		_letting_go.kill()
		_letting_go = null
	if grips.is_empty():
		return
	grips = []
	var t: AnimationNodeBlendTree = tree.tree_root
	t.disconnect_node("shot_a", 0)
	t.remove_node("hands")
	t.remove_node("grips")
	t.connect_node("shot_a", 0, "speed")
	rig.position = Vector3.ZERO


## With no clip: the pose the figure has is what is played under what comes over it.
func _stand_under() -> void:
	_under = rig._raw_pose
	rig.highlight([])
	_put(FROM, ClipBaker.still(rig.skeleton))
	_node(_slot).animation = FROM


## Stop where it is, what plays over it too: the figure keeps the pose it has. Its hands stay on what they hold.
func stop() -> void:
	_begin_if_waiting()
	_waiting = false                                 # with no figure yet it is not played when there is one
	if not _on and not _over_shows():
		return
	_start = time
	_on = false
	over = ""
	over_parts = []
	if not grips.is_empty():
		_stand_under()
	else:
		_rest()
	for layer in ["a", "b"]:
		tree.set("parameters/shot_%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)


## Move the clip on by `delta` seconds at once (Godot moves it by itself in the scene).
func advance(delta: float) -> void:
	_begin_if_waiting()
	if tree.active:
		var blending := float(tree.get("parameters/now/prev_xfading")) > 0.0
		tree.advance(delta)
		if blending and float(tree.get("parameters/now/prev_xfading")) <= 0.0:
			_end_blend()
		_tell()
		_look_for_ends()


## Godot draws the last of a blend a frame after its time is up. In the scene nobody sees that; but a figure that comes to
## rest then would stay in it, and one large step would show it.
func _end_blend() -> void:
	for i in 2:
		tree.advance(1e-5)


## A clip as Godot's Animation for this figure, worked out if it has not played yet; null if there is none, or no figure.
func animation(p_clip: String) -> Animation:
	return _animation(p_clip, p_clip)


func _animation(called: String, p_clip: String) -> Animation:
	var c := Animations.clip(p_clip)
	if c.is_empty() or rig == null or rig.body_figure() == null:
		return null
	_keep_for(rig.clip_key())
	if not _made.has(called) or not is_same(_made[called], c):
		_put(called, ClipBaker.bake(rig, p_clip) if called == p_clip else ClipBaker.bake_over(rig, p_clip))
		_made[called] = c
	return tree.get_animation_library("").get_animation(called)


func _put(called: String, what: Animation) -> void:
	var library := tree.get_animation_library("")
	if library.has_animation(called):
		library.remove_animation(called)
	library.add_animation(called, what)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(tree):
		tree.active = false                          # with nobody to play it, the figure keeps the pose it has
		tree.queue_free()


func is_playing() -> bool:
	return _waiting or _on


func set_speed(value: float) -> void:
	if value == speed:
		return
	speed = value
	if is_instance_valid(tree) and not _waiting:
		tree.set("parameters/speed/scale", value)


func get_time() -> float:
	if _waiting or not _on:
		return _start
	return float(tree.get("parameters/%s/current_position" % _slot))


func get_over_time() -> float:
	return float(tree.get("parameters/over_%s/current_position" % _layer)) if not over.is_empty() else 0.0


func set_time(value: float) -> void:
	_start = value
	if not _waiting and _on:
		_seek(_slot, _within(value))


## The pose the clip itself gives now (no crossfade, nothing held, nothing over it): what the bones cannot say.
func sampled() -> Dictionary:
	return _under if not _under.is_empty() else Animations.sample(clip_name, time)


## Where the bones are read back at (LowpolyRig._read): the same twice, and nothing has moved between.
func place() -> Array:
	var out := [clip_name, time, tree.get("parameters/now/prev_xfading")]
	for layer in ["a", "b"]:
		if _shows(layer):
			out.append_array([layer, tree.get("parameters/over_%s/current_position" % layer),
				tree.get("parameters/shot_%s/fade_out_remaining" % layer)])
	if not grips.is_empty():
		out.append_array([tree.get(GRIP_AT), tree.get(GRIP_HOLDS)])
	return out


## Tell Godot what play() asked for, if it has not been told.
func _begin_if_waiting() -> void:
	if _waiting and is_instance_valid(rig) and rig.body_figure() != null:
		_begin()


func _begin() -> void:
	_waiting = false
	var a := animation(clip_name)
	if a == null:                                    # its clip is gone (another game file's clips are in use)
		return
	var fade := _fade * absf(speed)                  # the blend is counted in the clip's time, as the speed has it
	if a.loop_mode == Animation.LOOP_NONE:
		fade = minf(fade, a.length)                  # it ends with the clip
		if speed < 0.0 and _start == 0.0:
			_start = a.length                        # backward, from its end
	rig.highlight([])                                # it was drawn where the figure stood
	# from a clip under way Godot blends by itself, both moving; from a pose, or part way through a blend, it needs the
	# pose as something to blend from. From itself too: two of one clip would each tell of its moments, a blow struck twice
	var from := _node(_slot)
	var stands := not _on and _over_shows()          # the pose is in the slot already: what is over it is not to be
	if not tree.get_animation_library("").has_animation(from.animation) \
			or (fade > 0.0 and not stands and (not _on or from.animation == clip_name
				or float(tree.get("parameters/now/prev_xfading")) > 0.0)):
		_put(FROM, ClipBaker.still(rig.skeleton))
		from.animation = FROM
	if not tree.active:                              # Godot blends only from what it has played, if for no time at all
		tree.active = true
		tree.advance(0.0)
	_slot = "b" if _slot == "a" else "a"
	_node(_slot).animation = clip_name
	((tree.tree_root as AnimationNodeBlendTree).get_node("now") as AnimationNodeTransition).xfade_time = maxf(fade, 0.0)
	tree.set("parameters/now/transition_request", _slot)
	tree.set("parameters/speed/scale", speed)
	_on = true
	_under = {}
	_deaf = _start != 0.0                            # it goes on from there: its start is not played
	tree.advance(0.0)
	_deaf = false
	rig.drive(self)
	if _start != 0.0:
		_seek(_slot, _within(_start))


func _play_over(p_clip: String, parts: Array, crossfade: float, from: float) -> void:
	var called := OVER + p_clip
	var a := _animation(called, p_clip)
	if a == null:
		return
	if not _on and not _over_shows():                # over a pose: that is what is played under it
		_stand_under()
	var adds := bool(Animations.clip(p_clip).get("adds", false))
	var fade := 0.0 if adds else clampf(crossfade, 0.0, a.length * 0.5)
	if _shows(_layer):
		_shot(_layer).fadeout_time = maxf(fade, 0.05)
		tree.set("parameters/shot_%s/request" % _layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_shot(_layer).set_filter_path(ClipBaker.HEARS_OVER, false)      # it tells of nothing more: the new one may be the same clip
	_layer = "b" if _layer == "a" else "a"
	var shot := _shot(_layer)
	shot.mix_mode = AnimationNodeOneShot.MIX_MODE_ADD if adds else AnimationNodeOneShot.MIX_MODE_BLEND
	shot.fadein_time = fade
	shot.fadeout_time = fade
	shot.set_filter_path(ClipBaker.HEARS_OVER, true)
	for part: String in MOVES[UPPER]:
		shot.set_filter_path(NodePath("%s:%s" % [ClipBaker.SKELETON, part]), part in parts)
	_node("over_" + _layer).animation = called
	tree.set("parameters/shot_%s/request" % _layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	over = p_clip
	over_parts = parts
	tree.active = true
	_deaf = from > 0.0
	tree.advance(0.0)
	_deaf = false
	rig.drive(self)
	if from > 0.0:
		_seek("over_" + _layer, from)


func _node(slot: String) -> AnimationNodeAnimation:
	return (tree.tree_root as AnimationNodeBlendTree).get_node(slot)


func _shot(layer: String) -> AnimationNodeOneShot:
	return (tree.tree_root as AnimationNodeBlendTree).get_node("shot_" + layer)


func _shows(layer: String) -> bool:
	return bool(tree.get("parameters/shot_%s/active" % layer))


func _over_shows() -> bool:
	return tree.active and (_shows("a") or _shows("b") or not grips.is_empty())


func _seek(slot: String, seconds: float) -> void:
	tree.set("parameters/seek_%s/seek_request" % slot, seconds)
	_deaf = true
	tree.advance(0.0)
	_deaf = false


## Godot plays past a clip's moment (LowpolyRig.on_moment).
func on_moment(what: String, clip: String) -> void:
	if _deaf:
		return
	if clip != over:
		var shows := clip_name
		if what in ClipBaker.FOOTSTEPS.values():
			var fade: AnimationNodeTransition = (tree.tree_root as AnimationNodeBlendTree).get_node("now")
			if float(tree.get("parameters/now/prev_xfading")) > 0.5 * fade.xfade_time and fade.xfade_time > 0.0:
				shows = _node("b" if _slot == "a" else "a").animation
		if clip != shows:
			return
	if _heard.is_empty():
		_tell.call_deferred()
	_heard.append([what, clip])


## Godot is at the start of a clip that does not loop (LowpolyRig.on_start).
func on_start() -> void:
	if speed < 0.0:
		_look_for_ends.call_deferred()


func _tell() -> void:
	var heard := _heard
	_heard = []
	for m: Array in heard:
		moment.emit(m[0], m[1])


func _within(seconds: float) -> float:
	var c := Animations.clip(clip_name)
	if c.is_empty():
		return 0.0
	return fposmod(seconds, float(c["length"])) if bool(c["loop"]) else clampf(seconds, 0.0, float(c["length"]))


## The library is one figure's: its legs, its soles, what it holds. For another, the clips are worked out again.
func _keep_for(key: Array) -> void:
	if key == _made_for:
		return
	_made_for = key
	_made = {}
	var library := tree.get_animation_library("")
	for id in library.get_animation_list():
		library.remove_animation(id)


## The figure was built again. The same legs, soles and hold (a blink): everything goes on as it was. Otherwise the clip,
## and what plays over it, go on from where they were, on the new ones.
func _on_rebuilt() -> void:
	if _waiting:                                     # asked to play before there was a figure
		_begin_if_waiting.call_deferred()
		return
	if rig.body_figure() == null or not (_on or _over_shows()):
		return
	if rig.clip_key() == _made_for:
		tree.advance(0.0)
		return
	_drop_grips()                                    # another body's: who laid them there lays them again (built)
	if not (_on or _over_shows()):
		_rest()
		return
	var was_over := over
	var at := float(tree.get("parameters/over_%s/current_position" % _layer))
	for layer in ["a", "b"]:
		tree.set("parameters/shot_%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if _on:
		_start = time
		_fade = 0.0
		_begin()
	else:                                            # over a pose, which the rig has put back
		_keep_for(rig.clip_key())
		_put(FROM, ClipBaker.still(rig.skeleton))
		_node(_slot).animation = FROM
		tree.advance(0.0)
	over = ""
	if not was_over.is_empty():
		_play_over(was_over, over_parts, 0.0, at)
	else:
		_look_for_ends()


## Has a clip come to its end? Godot says so a moment after; this can be asked at any time.
func _look_for_ends() -> void:
	var ended := false
	var over_ended := ""
	if not over.is_empty() and not _shows(_layer):
		over_ended = over
		over = ""
		over_parts = []
	if _on and not _waiting:
		var length := float(Animations.clip(clip_name).get("length", 0.0))
		if _node(_slot).animation == clip_name and not bool(Animations.clip(clip_name).get("loop", false)) \
				and (time >= length - 1e-5 if speed >= 0.0 else time <= 1e-5):
			_start = length if speed >= 0.0 else 0.0
			_on = false
			ended = true
	if tree.active and not _on and not _over_shows():
		_end_blend()
		_rest()
	if not over_ended.is_empty():
		over_finished.emit(over_ended)
	if ended:
		finished.emit(clip_name)


## Nothing moves any more: the figure keeps the pose it has, and Godot has nothing to do.
func _rest() -> void:
	if rig.driver == self:
		rig.settle()
	_under = {}
	tree.active = false
