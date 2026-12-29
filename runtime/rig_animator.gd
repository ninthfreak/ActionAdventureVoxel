@tool
class_name RigAnimator
extends Node

## Plays animation clips (Animations) on a LowpolyRig with Godot's own AnimationPlayer (owner, 2026-12: "we need to use
## the native animation system"). ClipBaker works a clip out as a Godot Animation the first time this figure plays it;
## after that no script runs while the character moves: this has no _process, and must not get one
## (tests/test_native.gd).
##
## Changing clips blends from the clip or the pose the figure had to the new clip over `crossfade` seconds (Godot's
## blending: every bone turns the short way), so a walk starts from wherever an idle was. A clip that does not loop holds its last pose
## and says so (finished); its crossfade is never longer than it is. `speed` is how fast the clip plays (1: its own
## pace); the game sets it for a clip that travels (Animations.cycle_distance) so that the feet keep pace with the
## node. Set in the same frame as play, it leaves the crossfade its own seconds.
##
## The player is `player`, a child of the rig: its library holds the clips this figure has played, so a game that wants
## more of Godot's animation system (an AnimationTree, layers, events) has them there (animation()).

signal finished(clip_name: String)

## The name, in the player's library, of the pose a crossfade starts from. Not a clip's: an id has no such letters.
const FROM := "~from"

var rig: LowpolyRig = null
var player: AnimationPlayer = null
var clip_name := ""
var speed := 1.0: set = set_speed
## seconds into the clip (in its own time, within its length)
var time: float: get = get_time, set = set_time
var playing: bool: get = is_playing

var _fade := 0.0
## play() was called and Godot's player has not been told yet (_begin): at the frame's end, or when somebody looks
var _waiting := false
var _start := 0.0
## what the library was made for (LowpolyRig.clip_key) and each clip in it: id -> the clip it was made from
var _made_for: Array = []
var _made := {}


static func make(p_rig: LowpolyRig) -> RigAnimator:
	var a := RigAnimator.new()
	a.name = "Animator"
	a.rig = p_rig
	p_rig.rebuilt.connect(a._on_rebuilt)
	a.player = AnimationPlayer.new()
	a.player.name = "Player"
	a.player.add_animation_library("", AnimationLibrary.new())
	a.player.animation_finished.connect(a._on_finished)
	p_rig.add_child(a.player)
	return a


## Play a clip from its start, blending in from the pose the figure has now.
func play(p_clip: String, crossfade: float = 0.2) -> void:
	if Animations.clip(p_clip).is_empty():
		push_error("no animation '%s'" % p_clip)
		return
	if _waiting:
		_begin()                                     # two in one frame: the second blends from the first's start
	clip_name = p_clip
	_fade = maxf(crossfade, 0.0)
	_start = 0.0
	_waiting = true
	_begin_if_waiting.call_deferred()


## Stop where it is: the figure keeps the pose it has.
func stop() -> void:
	if not playing:
		return
	_begin_if_waiting()
	player.pause()
	_let_go()


## Move the clip on by `delta` seconds at once (Godot's player moves it by itself in the tree).
func advance(delta: float) -> void:
	_begin_if_waiting()
	if is_playing():
		player.advance(delta)


## A clip as Godot's Animation for this figure, worked out if it has not played yet; null if there is none, or no figure.
func animation(p_clip: String) -> Animation:
	var c := Animations.clip(p_clip)
	if c.is_empty() or rig == null or rig.body_figure() == null:
		return null
	_keep_for(rig.clip_key())
	var library := player.get_animation_library("")
	if not _made.has(p_clip) or not is_same(_made[p_clip], c):
		if library.has_animation(p_clip):
			library.remove_animation(p_clip)
		library.add_animation(p_clip, ClipBaker.bake(rig, p_clip))
		_made[p_clip] = c
	return library.get_animation(p_clip)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(player):
		player.stop(true)                            # with nobody to play it, the figure keeps the pose it has
		player.queue_free()


func is_playing() -> bool:
	return _waiting or (is_instance_valid(player) and player.is_playing())


func set_speed(value: float) -> void:
	speed = value
	if is_instance_valid(player) and not _waiting and player.speed_scale != value:
		player.speed_scale = value


func get_time() -> float:
	if _waiting or not is_instance_valid(player):
		return _start
	return player.current_animation_position if player.is_playing() else _start


func set_time(value: float) -> void:
	_start = value
	if not _waiting and is_playing():
		player.seek(_within(value), true)


## The pose the clip itself gives now (no crossfade, nothing held): what the bones cannot say, how it stands.
func sampled() -> Dictionary:
	return Animations.sample(clip_name, time)


## Tell Godot's player what play() asked for, if it has not been told.
func _begin_if_waiting() -> void:
	if _waiting and is_instance_valid(rig) and rig.body_figure() != null:
		_begin()


func _begin() -> void:
	_waiting = false
	var a := animation(clip_name)
	if a == null:                                    # its clip is gone (another game file's clips are in use)
		return
	var fade := _fade * speed                        # Godot counts a crossfade in the clip's time
	if a.loop_mode == Animation.LOOP_NONE:
		fade = minf(fade, a.length)                  # it ends with the clip
	rig.highlight([])                                # it was drawn where the figure stood
	player.speed_scale = speed
	# from another clip Godot blends by itself, both moving. From a pose, or from the same clip again, it needs
	# the pose as something to blend from
	if fade <= 0.0 or not player.is_playing() or player.current_animation == clip_name:
		player.stop(true)
	if fade > 0.0 and not player.is_playing():
		var library := player.get_animation_library("")
		if library.has_animation(FROM):
			library.remove_animation(FROM)
		library.add_animation(FROM, ClipBaker.still(rig.skeleton))
		player.play(FROM)
		player.advance(0.0)
	player.play(clip_name, fade if fade > 0.0 else -1.0)
	rig.drive(self)
	if _start != 0.0:
		player.seek(_within(_start), true)
	elif fade <= 0.0:
		player.advance(0.0)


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
	var library := player.get_animation_library("")
	for id in library.get_animation_list():
		library.remove_animation(id)


## The figure was built again. The same legs, soles and hold (a blink): the player goes on as it was. Otherwise the clip
## goes on from where it was, on the new ones.
func _on_rebuilt() -> void:
	if rig.body_figure() == null or _waiting or not player.is_playing():
		return
	if rig.clip_key() == _made_for:
		player.advance(0.0)
		return
	_start = time
	_fade = 0.0
	_begin()


func _let_go() -> void:
	_start = time
	if rig.driver == self:
		rig.settle()


func _on_finished(which: StringName) -> void:
	if String(which) != clip_name:
		return
	_start = float(Animations.clip(clip_name).get("length", 0.0))
	if rig.driver == self:
		rig.settle()
	finished.emit(clip_name)
