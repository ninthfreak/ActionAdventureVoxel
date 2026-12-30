extends CharacterBody3D

## Speeds, turning and the jump: set in the running game with the Movement panel (M).
@export var movement: MovementSettings
## Max ledge the player auto-climbs without jumping. Covers the half-block
## riser lip on stair blocks and low curbs; kept below 1.0 so full voxel
## blocks still need a jump.
@export var step_height: float = 0.55
@export var mouse_sensitivity: float = 0.0025
@export var fps_camera_path: NodePath

@export_group("Character")
## The game file the player's character is in, a .chargame made in VoxelCharacterMaker's editor; "" = the
## character system's starter game file. Its animation clips are the ones played. The game's own game file will
## live in characters/.
@export_file("*.chargame") var game_path: String = ""
## The saved character in that game file that the player is.
@export var character_id: String = "traveler"
@export_group("")

@export_group("Clips")
## The clip each state plays, by name: the game file's clips made from motion
## files (owner, 2026-12), or the character system's keyed ones (idle, walk, run,
## jump, fall, land). A name the game file does not have falls back to the keyed
## clip, with a warning.
@export var idle_clip: String = "idle_2"
@export var walk_clip: String = "walking"
@export var run_clip: String = "running"
## Stopping from a run, and bracing to turn round in one.
@export var stop_clip: String = "run_to_stop"
@export var jump_clip: String = "jumping_up"
@export var fall_clip: String = "falling_idle"
## Landing after an ordinary drop or jump.
@export var land_clip: String = "land"
## Landing after a big fall: at least hard_fall_height meters down from where the
## player left the floor to where it lands, so the height of a jump does not count
## (owner, 2026-12-28). 2.5 m: a fall of 3 blocks or more (walking off 3 blocks
## measures 2.9 m, as the floor snap holds the first bit), not one of 2.
@export var hard_land_clip: String = "hard_landing"
@export var hard_fall_height: float = 2.5
@export_group("")

## Set by the ModeManager. When false the player is inert (God mode).
var control_enabled := true
## Third-person (camera-rig-relative movement, visible body) vs first-person
## (mouse-look, body hidden, movement relative to own facing).
var first_person := false

## Time in the air before it counts: shorter hops (a frame off the floor on a
## slope, a step down) neither show the fall clip nor land.
const AIR_GRACE := 0.12
## The jump button counts this long (seconds) before the player lands, and this long after
## it walks off an edge.
const JUMP_EARLY := 0.12
const JUMP_LATE := 0.1
## Steering ends a landing's clip at once, and a hard landing's after this long: the player
## moves on all the same, and would slide along in it.
const HARD_LAND_TIME := 0.4
## Slower than this (m/s), a skid is over and a run has not begun.
const BARELY_MOVING := 1.0
## A push off that gets nowhere (a wall) is over after this long.
const PUSH_TIME := 0.25

## What a run ends in: STOP, let go of, the feet planted while it slows; or steered back the
## way it came, BRAKE, still facing ahead, then PUSH, turned round and off again. Steering
## ends a STOP at once, and a jump ends any of them.
enum Skid { NONE, STOP, BRAKE, PUSH }

var _character: GameCharacter
## The clips played, by state, once checked against the game file (_take_clips).
var _clips := {}
var _clip := ""
var _is_jumping := false
## The jump button let go on the way up: this jump rises no further than it must.
var _jump_let_go := false
## Since the jump button was pressed, and since the player last stood on the floor.
var _since_press := INF
var _since_floor := INF
var _air_time := 0.0
var _landing := false
var _hard := false
var _land_time := 0.0
## Where the player last stood on the floor: how far a landing dropped.
var _floor_y := 0.0
## horizontal speed over the ground, from how far the player really moved
## (walls, step-ups and slopes included), smoothed over a few frames: what
## walk and run play at
var _ground_speed := 0.0
var _lean: RunLean
var _skid := Skid.NONE
var _push_time := 0.0
## Whether the player steers with run held, however fast it goes yet.
var _wants_run := false
var _cutaway := 0.0
var _water_reveal := 0.0
var _voxel_world: Node
var _fps_cam: Camera3D
var _fps_pitch := 0.0
## Where the eyes are, from this node: the first-person camera's place in the scene.
var _eyes := Vector3.ZERO

func _ready() -> void:
	# 45-degree ramp and stair hulls must count as floor, and snapping keeps
	# the capsule glued to slopes when walking downhill
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.6
	_voxel_world = get_node_or_null("../VoxelWorld")
	_floor_y = global_position.y
	if not fps_camera_path.is_empty():
		_fps_cam = get_node_or_null(fps_camera_path) as Camera3D
	if _fps_cam:
		_eyes = _fps_cam.position
		_fps_cam.top_level = true                    # placed every frame (_place_eyes)
		_place_eyes()
	_spawn_character()

## The body is a GameCharacter from the character system, built from the
## game file while the game runs. Its origin is at its feet, so it stands on the
## bottom of the collision capsule. It faces -Z, as this node does.
func _spawn_character() -> void:
	var game_file := GameCharacter.load_game(game_path)
	if game_file == null:
		return
	_character = GameCharacter.new()
	_character.name = "Character"
	_character.position.y = _feet_height()
	add_child(_character)
	if not _character.setup(game_file, character_id):
		_character.queue_free()
		_character = null
		return
	_character.animator.finished.connect(_on_clip_finished)
	_take_clips()
	_prepare()
	_play(_clips.idle, 0.0)

## Each state's clip, as set above; one the game file in use does not have
## (setup made its clips the ones played) falls back to the keyed clip.
func _take_clips() -> void:
	var known := Animations.all_names()
	var asked := {
		"idle": [idle_clip, Animations.IDLE], "walk": [walk_clip, Animations.WALK],
		"run": [run_clip, Animations.RUN], "stop": [stop_clip, Animations.IDLE], "jump": [jump_clip, Animations.JUMP],
		"fall": [fall_clip, Animations.FALL], "land": [land_clip, Animations.LAND],
		"hard_land": [hard_land_clip, Animations.LAND],
	}
	for state: String in asked:
		var wanted: String = asked[state][0]
		if wanted in known:
			_clips[state] = wanted
		else:
			push_warning("player: no clip '%s' for %s in the game file; playing '%s'" % [wanted, state, asked[state][1]])
			_clips[state] = asked[state][1]

## Everything the character works out the first time it is needed, worked out while the
## game loads: each clip as a Godot Animation for this body, how far its steps go, and
## the shut eyes of a blink. Left for later, the first walk or landing would hitch.
func _prepare() -> void:
	for clip: String in _clips.values():
		_character.animator.animation(clip)
		_character.cycle_distance(clip)
	_character.prepare_faces([GameCharacter.SHUT])

## Where the feet go: the bottom of the collision capsule, in this node's space.
func _feet_height() -> float:
	var col := get_node_or_null("Collision") as CollisionShape3D
	if col and col.shape is CapsuleShape3D:
		return col.position.y - (col.shape as CapsuleShape3D).height * 0.5
	return 0.0

func _unhandled_input(event: InputEvent) -> void:
	if not control_enabled or not first_person:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		rotation.y -= event.relative.x * mouse_sensitivity
		_fps_pitch = clampf(_fps_pitch - event.relative.y * mouse_sensitivity, -1.4, 1.4)

## This node moves in physics ticks, 60 a second, and Godot draws it between two of
## them (physics interpolation, project.godot). What follows it every frame goes by
## where it is drawn, not by global_position, or it would shake against it.
func _process(_delta: float) -> void:
	_place_eyes()
	if control_enabled:
		RenderingServer.global_shader_parameter_set("voxel_player_pos",
			get_global_transform_interpolated().origin + Vector3(0.0, 1.0, 0.0))

## The first-person camera: it goes with the body as drawn, but turns with the mouse
## at once, not a tick late.
func _place_eyes() -> void:
	if _fps_cam:
		var turn := Basis(Vector3.UP, rotation.y)
		_fps_cam.global_transform = Transform3D(turn * Basis(Vector3.RIGHT, _fps_pitch),
			get_global_transform_interpolated().origin + turn * _eyes)

func set_body_visible(v: bool) -> void:
	if _character:
		_character.visible = v

func _read_input_direction() -> Vector3:
	var raw := Vector3.ZERO
	raw.x = Input.get_axis("move_left", "move_right")
	raw.z = Input.get_axis("move_up", "move_down")
	if raw.length() < 0.01:
		return Vector3.ZERO
	if first_person:
		# movement relative to where the player (mouse-look) is facing
		return (Basis(Vector3.UP, rotation.y) * raw).normalized()
	var cam_rig := get_node_or_null("../CameraRig")
	if cam_rig:
		# rotate screen-space input by the camera's yaw so "up" is always
		# away from the camera, whatever direction it faces
		raw = Basis(Vector3.UP, deg_to_rad(cam_rig.camera_rotate_degrees)) * raw
	return raw.normalized()

func _physics_process(delta: float) -> void:
	if not control_enabled:
		return
	var input_dir := _read_input_direction()
	var running := Input.is_action_pressed("run")
	var speed := movement.run_speed if running else movement.walk_speed
	_wants_run = running and not input_dir.is_zero_approx()
	var over_ground := Vector3(velocity.x, 0.0, velocity.z)
	_update_skid(input_dir, over_ground, delta)
	var target := Vector3.ZERO if _skid == Skid.BRAKE else input_dir * speed

	var change := movement.slow_down if target.is_zero_approx() else movement.speed_up
	if not is_on_floor():
		change = movement.air_steer
	over_ground = over_ground.move_toward(target, change * delta)
	velocity.x = over_ground.x
	velocity.z = over_ground.z

	_since_press = 0.0 if Input.is_action_just_pressed("jump") else _since_press + delta
	if is_on_floor():
		_is_jumping = false
		_since_floor = 0.0
		velocity.y = 0.0
	else:
		_since_floor += delta
	var jumped := _since_press <= JUMP_EARLY and _since_floor <= JUMP_LATE and not _is_jumping
	if jumped:
		velocity.y = movement.jump_speed()
		_is_jumping = true
		_jump_let_go = false
		_since_press = INF
	elif not is_on_floor():
		_jump_let_go = _jump_let_go or not Input.is_action_pressed("jump")
		var short := _is_jumping and _jump_let_go and velocity.y > 0.0
		velocity.y -= (movement.let_go_gravity() if short else movement.gravity) * delta

	var pre_xz := Vector2(global_position.x, global_position.z)
	var intended := Vector2(velocity.x, velocity.z)
	move_and_slide()

	# A slab or a curb is a vertical riser that floor_max_angle can't climb; if we
	# walked into a low ledge and stalled, lift up and over it. Only for a wall: a
	# ramp or stairs (a wedge) slow us as much, and lifting there shot us up them.
	if is_on_floor() and is_on_wall() and intended.length() > 0.1:
		var moved := Vector2(global_position.x, global_position.z).distance_to(pre_xz)
		if moved < intended.length() * delta * 0.7:
			# probe at least a capsule-radius past the lip so we land on top of
			# the step rather than dropping back down in front of it
			_try_step_up(intended.normalized(), maxf(0.45, intended.length() * delta + 0.1))

	# how fast the player really went over the ground this frame (before a
	# respawn, which is a jump across the map, not movement)
	var moved_xz := Vector2(global_position.x, global_position.z).distance_to(pre_xz)
	_ground_speed = lerpf(_ground_speed, moved_xz / delta, clampf(delta * 10.0, 0.0, 1.0))

	# fell off the map — respawn at town center
	if global_position.y < -30.0:
		global_position = Vector3(0.5, 3.0, 0.5)
		velocity = Vector3.ZERO
		reset_physics_interpolation()                # there at once, not drawn on the way

	# in first person the mouse controls facing; only auto-turn in third person.
	# The character faces -Z, so turn this node's -Z toward the movement.
	if not first_person and input_dir.length() > 0.1 and _skid != Skid.BRAKE:
		var desired_yaw := atan2(-input_dir.x, -input_dir.z)
		var quick := 2.0 if _skid == Skid.PUSH else 1.0
		rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(movement.turn_speed * quick * delta, 0.0, 1.0))

	_update_animation(delta, jumped, not input_dir.is_zero_approx())
	_update_cutaway(delta)

## Whether the player skids now (Skid), by where it steers and how it goes over the ground.
func _update_skid(input_dir: Vector3, over_ground: Vector3, delta: float) -> void:
	var speed := over_ground.length()
	var steers := not input_dir.is_zero_approx()
	var back := steers and input_dir.dot(over_ground.normalized()) < -0.5
	if not _character or first_person or not is_on_floor() or _landing:
		_skid = Skid.NONE
		return
	match _skid:
		Skid.NONE, Skid.STOP:
			var runs: bool = _is_run_speed(speed) and (_skid == Skid.STOP or _clip == _clips.run)
			if back and runs:
				_skid = Skid.BRAKE
			elif steers:
				_skid = Skid.NONE
			elif runs:
				_skid = Skid.STOP
			elif _skid == Skid.STOP and _clip == _clips.stop and not _character.animator.playing:
				_skid = Skid.NONE                    # its clip is over
		Skid.BRAKE:
			if not steers:
				_skid = Skid.STOP
			elif speed < BARELY_MOVING:
				_skid = Skid.PUSH
				_push_time = 0.0
			elif not back:
				_skid = Skid.NONE
		Skid.PUSH:
			_push_time += delta
			if not steers or speed >= BARELY_MOVING and not back or _push_time >= PUSH_TIME:
				_skid = Skid.NONE

func _is_run_speed(speed: float) -> bool:
	return speed > (movement.walk_speed + movement.run_speed) * 0.5

## Climb a low ledge blocking horizontal motion: raise the capsule by
## step_height, probe forward, then drop onto whatever surface is there.
## Bails out (no teleport) if the ledge is too tall or there's no floor ahead.
func _try_step_up(dir_xz: Vector2, dist: float) -> void:
	var horiz := Vector3(dir_xz.x, 0.0, dir_xz.y) * dist
	var up := Vector3.UP * step_height
	var from := global_transform
	if test_move(from, up):
		return  # no headroom to lift
	var lifted := from.translated(up)
	if test_move(lifted, horiz):
		return  # wall taller than a step, not a stair
	var ahead := lifted.translated(horiz)
	var landing := KinematicCollision3D.new()
	if test_move(ahead, Vector3.DOWN * (step_height + 0.1), landing):
		global_position = ahead.origin + landing.get_travel()
		velocity.y = 0.0

## When something solid is overhead (i.e. we're indoors), fade in the
## cutaway global that the cel shader uses to dither away roof and walls.
## When submerged, fade in the water-reveal global so water goes see-through.
## Third-person only — in first person the camera is already inside the room,
## so nothing needs to turn translucent.
func _update_cutaway(delta: float) -> void:
	var target := 0.0
	var water_target := 0.0
	if _voxel_world:
		var here := Orientations.cell_at(global_position)
		var px := here.x
		var pz := here.z
		# wall/ceiling cutaway is third-person only — in first person the
		# camera is already inside the room
		if not first_person:
			var py := floori(global_position.y) + 2
			for y in range(py, py + 14):
				if Blocks.is_solid(_voxel_world.get_block(px, y, pz)):
					target = 1.0
					break
		# water turns see-through when submerged in every mode
		var water := Blocks.of("cube", "water")
		if _voxel_world.get_block(px, floori(global_position.y + 0.3), pz) == water \
			or _voxel_world.get_block(px, floori(global_position.y + 1.2), pz) == water:
			water_target = 1.0
	_cutaway = move_toward(_cutaway, target, delta * 4.0)
	_water_reveal = move_toward(_water_reveal, water_target, delta * 4.0)
	# transparent pipeline costs real frame time — only pay it while an
	# effect is actually visible
	MaterialRegistry.set_translucent_pipeline(_cutaway > 0.001)
	RenderingServer.global_shader_parameter_set("voxel_cutaway", _cutaway)
	RenderingServer.global_shader_parameter_set("voxel_water_reveal", _water_reveal)
	# slice plane: keep the wall row at chest height, hide everything above.
	# Snapped to the block grid so the cut lands exactly on block tops.
	RenderingServer.global_shader_parameter_set("voxel_cut_height", floorf(global_position.y + 0.1) + 1.0)
	RenderingServer.global_shader_parameter_set("voxel_cut_radius", 10.0)
	RenderingServer.global_shader_parameter_set("voxel_cut_soft", 1.0)

## The states: idle, walk and run on the ground, and a skid out of a run; jump on the way up from a
## jump; fall in the air; land on touching down (a hard landing after a big
## fall), then on into idle, walk or run.
## Walk and run play at the pace the player really moves, so the foot on the
## ground stays put (GameCharacter.cycle_distance).
func _update_animation(delta: float, jumped: bool, steers: bool) -> void:
	if not _character:
		return
	if jumped:
		_landing = false
		_skid = Skid.NONE
		_air_time = 0.0
		_play(_clips.jump, 0.1)
	elif not is_on_floor():
		_air_time += delta
		_landing = false
		if _is_jumping and velocity.y > 0.0:
			_play(_clips.jump, 0.1)
		elif _is_jumping or _air_time >= AIR_GRACE:
			_play(_clips.fall, 0.25)
	else:
		if _air_time >= AIR_GRACE:
			_hard = _floor_y - global_position.y >= hard_fall_height
			_landing = _hard or not steers
			_land_time = 0.0
			if _landing:
				_clip = ""        # from its start, even if a landing was still playing
				_play(_clips.hard_land if _hard else _clips.land, 0.08)
		_air_time = 0.0
		_floor_y = global_position.y
		_land_time += delta
		if steers and (not _hard or _land_time >= HARD_LAND_TIME):
			_landing = false
		if not _landing:
			if _skid != Skid.NONE:
				_play(_clips.stop, 0.1)
			else:
				_play(_ground_clip(), 0.2)
	_character.animator.speed = _clip_speed(_clip)
	_lean_forward(delta)

## Which clip by how fast the player is going (move_and_slide has already taken
## out what a wall blocks); how fast it plays is _clip_speed's.
func _ground_clip() -> String:
	var h_speed := Vector2(velocity.x, velocity.z).length()
	if h_speed > 0.5:
		return _clips.run if _wants_run or _is_run_speed(h_speed) else _clips.walk
	return _clips.idle

## Playback speed: for a clip that travels, the clip's own length over the
## distance one cycle carries this character, times the speed it moves at.
func _clip_speed(clip: String) -> float:
	if not Animations.travels(clip):
		return 1.0
	var dist := _character.cycle_distance(clip)
	if dist <= 0.0:
		return 1.0
	var stepped := 1.0 - movement.run_slide / 100.0 * _run_share()
	return _ground_speed * stepped * float(Animations.clip(clip)["length"]) / dist

## How far between the walk speed (0) and the run speed (1) the player really goes.
func _run_share() -> float:
	if movement.run_speed <= movement.walk_speed:
		return 0.0
	return clampf(inverse_lerp(movement.walk_speed, movement.run_speed, _ground_speed), 0.0, 1.0)

## The body leans into a run, and comes upright in the air, landing or slowing down.
func _lean_forward(delta: float) -> void:
	if not is_instance_valid(_lean):                 # none yet, or it went with a skeleton made again
		_lean = RunLean.new()
		_lean.name = "RunLean"
		_character.rig.skeleton.add_child(_lean)
		_character.rig.skeleton.move_child(_lean, 0)
	var target := deg_to_rad(movement.run_lean) * _run_share() if _clip == _clips.run else 0.0
	_lean.lean = lerpf(_lean.lean, target, clampf(delta * 10.0, 0.0, 1.0))

## For the Movement panel: how fast the player really goes, and how many times a second its
## legs go through a whole stride, left and right.
func ground_speed() -> float:
	return _ground_speed

func stride_rate() -> float:
	if not _character or not Animations.travels(_clip):
		return 0.0
	return _character.animator.speed / float(Animations.clip(_clip)["length"])

func _on_clip_finished(clip: String) -> void:
	if (clip == _clips.land or clip == _clips.hard_land) and _landing:
		_landing = false
		_play(_ground_clip(), 0.2)

func _play(clip: String, crossfade: float) -> void:
	if clip == _clip:
		return
	_clip = clip
	_character.play(clip, crossfade)
