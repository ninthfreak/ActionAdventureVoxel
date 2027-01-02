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
## Hanging from an edge and pulling up by it: the hands are put on the edge whatever the clip
## (LedgeHands), so a straight body does. Then getting to its feet on top: a clip, and the
## seconds into it to start from (a hard landing's end, up from hands and feet).
@export var hang_clip: String = "idle"
@export var get_up_clip: String = "hard_landing"
@export var get_up_from: float = 1.25
@export var hard_fall_height: float = 2.5
## Landing after a big fall while steering: a roll, and on into the run. The part of the clip
## that is the roll, in seconds; the rest of it stands still.
@export var roll_clip: String = "falling_to_roll"
@export var roll_from: float = 0.1
@export var roll_to: float = 1.15
@export_group("")

## Set by the ModeManager. When false the player is inert (God mode).
var control_enabled := true
## The car the player is in, or null. Car drives it, and puts the player in and out.
var car: Car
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
## A roll: how much faster than recorded, the least speed it goes at, and how much of the
## usual turning it can be steered with.
const ROLL_PACE := 2.0
const ROLL_SPEED := 4.0
const ROLL_TURN := 0.4
## Hanging: how far the body is from the wall, how far past the hands an edge may be and still
## be caught (a fast fall goes this far in a tick), how long before steering on at the wall
## climbs, how long the climb takes, and how long after dropping before an edge is caught again.
const HANG_OFF := 0.26
const CATCH := 0.25
const HANG_BACK := deg_to_rad(6.0)             ## how far the body leans back from the wall
const HANG_TIME := 0.2
const CLIMB_TIME := 0.6
## The share of the climb after which the body is over the edge, and gets up.
const OVER_EDGE := 0.45
const DROP_TIME := 0.35
## Meters a second along an edge, and how far the legs swing behind.
const ALONG_SPEED := 0.75
## At an outside corner: as a share of that speed, and how much higher the body is, for the arms
## to reach around it.
const CORNER_SPEED := 0.4
const CORNER_RISE := 0.08
const LEGS_SWING := deg_to_rad(12.0)
## On a ladder: meters a second up and down, how fast hands and feet come to rest on their rungs
## once it stops, and how long getting on takes, from the ground and from the floor at its top.
const LADDER_SPEED := 1.2
const LADDER_REST := 0.4
const LADDER_ON := 0.2
const LADDER_OVER := 0.55
## A jump off one: away from it, and up, as a share of a jump.
const LADDER_LEAP := 3.0
const LADDER_JUMP := 0.6
## In the air facing a wall this near, and nearer by this many seconds at its speed, the player
## stretches up along it; falling hunched, its head would be in the wall.
const WALL_NEAR := 0.6
const WALL_SOON := 0.12
const PALM := 0.12
## Flying, in Build mode: the jump button pressed twice within this long (seconds) starts and
## ends it. Meters a second, with run held, up and down, and gained or lost each second.
const DOUBLE_TAP := 0.3
const FLY_SPEED := 7.0
const FLY_FAST := 16.0
const FLY_CLIMB := 6.0
const FLY_CHANGE := 60.0
const FLOOR_SNAP := 0.6
const UNSTICK := 0.004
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
## In the air by itself (Build mode), and since the last tap that may be the first of two.
var _flying := false
var _since_tap := INF
## The edge the player hangs from (null: none), how long it has, or has climbed, and since
## it last let one go.
var _ledge: Ledge
var _climbing := false
var _ledge_time := 0.0
var _since_drop := INF
var _hands: LedgeHands
var _legs: HangingLegs
var _hang_from := Vector3.ZERO
## How far the feet are below the edge.
var _hang_low := 0.0
## What was steered as the edge was caught: until it changes it means up, not along.
var _caught_going := Vector3.ZERO
## What is steered to go along the edge, and which way that is: 1 to the right, -1 to the left.
var _along_going := Vector3.ZERO
var _along_side := 0.0
## The ladder the player is on (null: none), how high its feet are, where it got on from and how
## long that has been, from above or not.
var _ladder: Ladder
var _ladder_high := 0.0
var _ladder_from := Vector3.ZERO
var _ladder_time := 0.0
var _ladder_over := false
## In the air off a ladder: not steered, it goes on the way it leapt.
var _leapt := false
var _grip: LadderGrip
## What was steered as it got on: until it changes it means on the same way, up (1) or down (-1).
var _on_going := Vector3.ZERO
var _on_way := 0.0
## What was steered as it got off: until it changes no ladder is got on, nor, up on a floor, does
## it lead back over the edge.
var _off_going := Vector3.ZERO
## How much the player stretches up along a wall, 0 to 1.
var _stretch := 0.0
var _landing := false
var _hard := false
var _rolling := false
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
## The scene's own ambient light, and how much of it is left where no daylight gets.
const AMBIENT := 0.4
const IN_THE_DARK := 0.15
var _daylight := 1.0
var _under := 0.0                                     # the same, for under the ground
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
	floor_snap_length = FLOOR_SNAP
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
		"roll": [roll_clip, Animations.LAND], "hang": [hang_clip, Animations.IDLE], "get_up": [get_up_clip, Animations.LAND],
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

## Whether both hands are on an edge, or reaching for one.
func needs_hands() -> bool:
	return car != null or _ledge != null or _ladder != null or _clip != "" and _clip == _clips.hang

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
	if car:
		_put_feet(car.global_position)
		velocity = car.linear_velocity
		return
	if not control_enabled:
		return
	var input_dir := _read_input_direction()
	_since_drop += delta
	if input_dir.dot(_off_going) < 0.95:
		_off_going = Vector3.ZERO
	if _ladder:
		_on_ladder(input_dir, delta)
		_update_cutaway(delta)
		return
	if _ledge:
		_on_ledge(input_dir, delta)
		_update_cutaway(delta)
		return
	if _update_flying(input_dir, delta):
		_update_cutaway(delta)
		return
	if _catch_ladder(input_dir):
		_update_cutaway(delta)
		return
	if _off_going and Ladder.near(_voxel_world, _feet(), input_dir, is_on_floor()):
		input_dir = Vector3.ZERO
	var running := Input.is_action_pressed("run")
	var speed := movement.run_speed if running else movement.walk_speed
	_wants_run = running and not input_dir.is_zero_approx()
	var over_ground := Vector3(velocity.x, 0.0, velocity.z)
	_update_skid(input_dir, over_ground, delta)
	var target := Vector3.ZERO if _skid == Skid.BRAKE else input_dir * speed
	if _rolling:                                     # the way it faces, whatever is steered
		target = -global_transform.basis.z * maxf(speed, ROLL_SPEED)

	var change := movement.slow_down if target.is_zero_approx() else movement.speed_up
	if not is_on_floor():
		change = 0.0 if _leapt and input_dir.is_zero_approx() else movement.air_steer
	else:
		_leapt = false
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
	if is_on_floor() and not is_on_wall() and intended.length() > 0.1 \
			and Vector2(global_position.x, global_position.z).distance_to(pre_xz) < intended.length() * delta * 0.05:
		_unstick(intended)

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

	_come_back()

	# in first person the mouse controls facing; only auto-turn in third person.
	# The character faces -Z, so turn this node's -Z toward the movement.
	if not first_person and input_dir.length() > 0.1 and _skid != Skid.BRAKE:
		var desired_yaw := atan2(-input_dir.x, -input_dir.z)
		var quick := ROLL_TURN if _rolling else 2.0 if _skid == Skid.PUSH else 1.0
		rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(movement.turn_speed * quick * delta, 0.0, 1.0))

	if _catch_ledge(input_dir):
		_update_cutaway(delta)
		return
	_update_animation(delta, jumped, not input_dir.is_zero_approx())
	_update_cutaway(delta)

## Godot's physics can hold a body fast where two blocks of the floor meet by the corner of a wall:
## every try to move, any way, ends on the floor (docs/movement-freeze.md). A hair higher it is free.
func _unstick(intended: Vector2) -> void:
	global_position.y += UNSTICK                     # not test_move first: held fast, that says up is blocked too
	velocity = Vector3(intended.x, 0.0, intended.y)
	move_and_slide()                                 # and down on the floor again: floor_snap_length

## Fell off the map: back in the middle of the town.
func _come_back() -> void:
	if global_position.y < Floors.LOWEST_Y - 20.0:
		global_position = Vector3(0.5, 3.0, 0.5)
		velocity = Vector3.ZERO
		reset_physics_interpolation()                # there at once, not drawn on the way

## Flying in Build mode: level the way it is steered, up with jump and down with crouch, and
## not through blocks. It ends with a double tap too, on coming down on the ground, and with
## the mode. Whether it flies.
func _update_flying(input_dir: Vector3, delta: float) -> bool:
	_since_tap += delta
	if not first_person:
		_since_tap = INF
		_fly(false)
		return false
	if Input.is_action_just_pressed("jump"):
		if _since_tap <= DOUBLE_TAP:
			_fly(not _flying)
			_since_tap = INF
		else:
			_since_tap = 0.0
	if not _flying:
		return false
	var fast := Input.is_action_pressed("run")
	var target := input_dir * (FLY_FAST if fast else FLY_SPEED)
	target.y = Input.get_axis("crouch", "jump") * FLY_CLIMB * (FLY_FAST / FLY_SPEED if fast else 1.0)
	velocity = velocity.move_toward(target, FLY_CHANGE * delta)
	move_and_slide()
	_come_back()
	if is_on_floor() and target.y < 0.0:
		_fly(false)
	return true

func _fly(on: bool) -> void:
	if _flying == on:
		return
	_flying = on
	floor_snap_length = 0.0 if on else FLOOR_SNAP    # or it is held to the ground it starts from
	_is_jumping = false
	_since_press = INF                               # the tap is no jump
	_since_floor = INF
	_ground_speed = 0.0
	_floor_y = global_position.y                     # how far it falls counts from here

## The height the camera keeps to, with the player drawn at a height: the floor it jumped
## from until it is below that, and its own on an edge.
func camera_height(drawn: float) -> float:
	return drawn if is_on_floor() or _ledge or _ladder else minf(drawn, _floor_y)

## Where the feet are, in the world.
func _feet() -> Vector3:
	return global_position + Vector3.UP * _feet_height()

## Falling past an edge while steering at its wall, the player catches it.
func _catch_ledge(input_dir: Vector3) -> bool:
	if not _character or first_person or is_on_floor() or velocity.y > 0.0 or input_dir.is_zero_approx() \
			or _since_drop < DROP_TIME:
		return false
	var hands := _feet().y + LedgeHands.reach_up(_character.rig.skeleton, HANG_OFF)
	var radius := (($Collision as CollisionShape3D).shape as CapsuleShape3D).radius
	var ledge := Ledge.find(self, _feet(), input_dir, radius + 0.2, hands, hands + CATCH)
	if not ledge:
		return false
	_ledge = ledge
	_climbing = false
	_ledge_time = 0.0
	_is_jumping = false
	_landing = false
	_rolling = false
	_since_press = INF
	_ground_speed = 0.0
	velocity = Vector3.ZERO
	_hang_from = ledge.edge + ledge.out * HANG_OFF
	_hang_low = hands - _feet().y
	_hang_from.y -= _hang_low
	_caught_going = input_dir
	_along_going = Vector3.ZERO
	_stretch = 0.0
	_ready_to_hang()
	_hands.hold(ledge)
	_play(_clips.hang, 0.15)
	_character.animator.speed = 1.0
	return true

func _ready_to_hang() -> void:
	if not is_instance_valid(_hands):                # none yet, or it went with a skeleton made again
		_hands = LedgeHands.new()
		_legs = HangingLegs.new()
		_legs.influence = 0.0
		_put_on_skeleton(_hands, "LedgeHands")
		_put_on_skeleton(_legs, "HangingLegs")
	if not is_instance_valid(_lean):
		_lean = RunLean.new()
		_put_on_skeleton(_lean, "RunLean")

## In the air facing a wall: upright, the hands on it and the legs hanging, as if for its edge.
## Whether there is one.
func _stretch_up(delta: float) -> bool:
	var wall := {}
	var ahead := -global_transform.basis.z
	var near := WALL_NEAR + maxf(Vector2(velocity.x, velocity.z).length() * WALL_SOON, 0.0)
	if not is_on_floor() and not first_person:
		var from := _feet() + Vector3.UP * 0.6
		wall = get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(from, from + ahead * near, 1, [get_rid()]))
		if wall and (absf(wall.normal.y) > 0.3 or ahead.dot(-wall.normal) < 0.7):
			wall = {}
	_stretch = move_toward(_stretch, 1.0 if wall else 0.0, delta * 8.0)
	if wall:
		_ready_to_hang()
		var place := Ledge.new()
		place.out = Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
		var off := Vector2(wall.position.x - global_position.x, wall.position.z - global_position.z).length()
		place.edge = Vector3(wall.position.x, _feet().y + LedgeHands.reach_up(_character.rig.skeleton, off), wall.position.z)
		place.edge += place.out * PALM                   # the wrists: the hands reach the wall from there
		_hands.hold(place)
	if is_instance_valid(_hands):
		_hands.influence = _stretch
		_legs.influence = _stretch
	return not wall.is_empty()

## Hanging: steering at the wall, or a jump, climbs; steering along it goes along it; steering
## away lets go; otherwise it hangs.
func _on_ledge(input_dir: Vector3, delta: float) -> void:
	_ledge_time += delta
	var catching := clampf(delta * 20.0, 0.0, 1.0)
	var out := _ledge.normal()
	if not first_person:
		rotation.y = lerp_angle(rotation.y, atan2(out.x, out.z), catching)
	if is_instance_valid(_grip):                     # up from a ladder: the hands go from it to the edge
		_grip.influence = move_toward(_grip.influence, 0.0, delta * 6.0)
	_lean.lean = lerpf(_lean.lean, 0.0 if _climbing else -HANG_BACK, catching)
	if _climbing:
		_climb()
		return
	_hands.influence = minf(_hands.influence + delta * 10.0, 1.0)
	_legs.influence = _hands.influence
	_put_feet(_feet().lerp(_hang_from, catching))
	if input_dir.dot(_caught_going) < 0.95:
		_caught_going = Vector3.ZERO
	var at_wall := input_dir.dot(-out)
	var sideways := input_dir.dot(Vector3.UP.cross(out))
	# around a corner the same keys go on the same way, though the wall faces another
	if input_dir.dot(_along_going) < 0.95:
		_along_going = Vector3.ZERO
		if not _caught_going and absf(sideways) > 0.4 and absf(sideways) > absf(at_wall) * 0.95:
			_along_going = input_dir
			_along_side = signf(sideways)
	var going := 0.0
	if _along_going:
		going = _go_along(_along_side * ALONG_SPEED * delta)
		at_wall = 0.0
	_hands.follow(_ledge, going, delta)
	# the legs are left behind, and come back past the middle as it stops
	_legs.swing = lerpf(_legs.swing, LEGS_SWING * signf(going), clampf(delta * 6.0, 0.0, 1.0))
	if first_person or at_wall < -0.5 or not _ledge.is_there(self):
		_let_go()
	elif (Input.is_action_just_pressed("jump") or at_wall > 0.5 and _ledge_time >= HANG_TIME) and _ledge.holds(self):
		_climbing = true
		_ledge_time = 0.0
		_hang_from = _feet()

## A step along the edge, to the right (-: left), as far as it goes on. How far it went.
func _go_along(by: float) -> float:
	if _ledge.outside:
		by *= lerpf(1.0, CORNER_SPEED, minf(_ledge.bend() * 4.0, 1.0))
	var further := _ledge.along(self, by, _hands.hand_apart())
	if not further:
		return 0.0
	_ledge = further
	_hang_from = further.hang(HANG_OFF)
	_hang_from.y -= _hang_low - (CORNER_RISE * further.bend() if further.outside else 0.0)
	return by

## Up first, then in over the edge, the hands left on it until the body is past them.
func _climb() -> void:
	var share := minf(_ledge_time / CLIMB_TIME, 1.0)
	var up := smoothstep(0.0, 0.7, share)
	var over := smoothstep(OVER_EDGE - 0.1, 1.0, share)
	if share >= OVER_EDGE and _clip != _clips.get_up:
		_play(_clips.get_up, 0.12)
		_character.animator.time = minf(get_up_from, float(Animations.clip(_clips.get_up)["length"]) * 0.7)
	var to := _ledge.stand()
	_put_feet(Vector3(lerpf(_hang_from.x, to.x, over), lerpf(_hang_from.y, to.y, up), lerpf(_hang_from.z, to.z, over)))
	_hands.influence = 1.0 - smoothstep(OVER_EDGE, OVER_EDGE + 0.25, share)
	_legs.influence = 1.0 - smoothstep(0.1, OVER_EDGE, share)
	if share >= 1.0:
		_ledge = null
		_climbing = false
		_floor_y = global_position.y
		_air_time = 0.0
		velocity = Vector3.DOWN * 0.1                # and onto the floor there

func _let_go() -> void:
	var radius := (($Collision as CollisionShape3D).shape as CapsuleShape3D).radius
	var off := (radius + 0.02) / (Ledge.TIGHT if _ledge.outside else 1.0)     # clear of a corner too
	_put_feet(_ledge.hang(off) + Vector3.UP * (_feet().y - _ledge.edge.y))
	_ledge = null
	_hands.influence = 0.0
	_legs.influence = 0.0
	_since_drop = 0.0
	_air_time = AIR_GRACE                            # falling, at once
	_floor_y = global_position.y

## Steering at a ladder gets on it, from the ground or in the air; so does steering out over the
## edge at its top.
func _catch_ladder(input_dir: Vector3) -> bool:
	if not _character or not _voxel_world or input_dir.is_zero_approx() or _off_going or _since_drop < DROP_TIME:
		return false
	var ladder := Ladder.near(_voxel_world, _feet(), input_dir, is_on_floor())
	if not ladder:
		return false
	var over := input_dir.dot(ladder.into) < 0.0
	if over and not ladder.edge_at_top(_voxel_world, self):
		return false
	_ready_to_hang()
	if not is_instance_valid(_grip):
		_grip = LadderGrip.new()
		_put_on_skeleton(_grip, "LadderGrip")
	_ladder = ladder
	_ladder_over = over
	_ladder_time = 0.0
	_ladder_from = _feet()
	var high := ladder.high(_grip.hands_over())
	_ladder_high = high if over else clampf(snappedf(_feet().y - ladder.low(), Ladder.RUNG) + ladder.low(),
		minf(ladder.low() + Ladder.RUNG, high), high)
	_on_going = input_dir
	_on_way = -1.0 if over else 1.0
	_is_jumping = false
	_landing = false
	_rolling = false
	_skid = Skid.NONE
	_since_press = INF
	_ground_speed = 0.0
	velocity = Vector3.ZERO
	_stretch = 0.0
	_hands.influence = 0.0
	_legs.influence = 0.0
	_play(_clips.hang, 0.15)
	_character.animator.speed = 1.0
	return true

## Up and down it, rung by rung. A jump leaps off.
func _on_ladder(input_dir: Vector3, delta: float) -> void:
	_ladder_time += delta
	var into := _ladder.into
	if not first_person:
		rotation.y = lerp_angle(rotation.y, atan2(-into.x, -into.z), clampf(delta * (9.0 if _ladder_over else 20.0), 0.0, 1.0))
	_lean.lean = lerpf(_lean.lean, 0.0, clampf(delta * 20.0, 0.0, 1.0))
	_grip.hold(_ladder, _ladder_high)
	var share := minf(_ladder_time / (LADDER_OVER if _ladder_over else LADDER_ON), 1.0)
	_grip.influence = smoothstep(0.5, 1.0, share) if _ladder_over else share
	var to := _ladder.place(_ladder_high)
	if share < 1.0:                                  # from above: out over the edge first, then down
		var out := smoothstep(0.0, 0.6, share) if _ladder_over else share
		var down := smoothstep(0.3, 1.0, share) if _ladder_over else share
		_put_feet(Vector3(lerpf(_ladder_from.x, to.x, out), lerpf(_ladder_from.y, to.y, down), lerpf(_ladder_from.z, to.z, out)))
		return
	if not Ladder.at(_voxel_world, Orientations.cell_at(_ladder.foot + Vector3.UP * 0.5)):
		_leave_ladder()                              # taken away
		return
	if Input.is_action_just_pressed("jump"):
		_leap_off()
		return
	var way := _ladder_way(input_dir)
	var low := _ladder.low()
	var high := _ladder.high(_grip.hands_over())
	if way > 0.0 and _ladder_high >= high:
		var edge := _ladder.edge_at_top(_voxel_world, self)
		if edge:
			_climb_off(edge, input_dir)
			return
	elif way < 0.0 and _ladder_high <= low:
		_off_going = input_dir
		_leave_ladder()
		return
	if way > 0.0 and not _ladder.is_clear(_voxel_world, _ladder_high, _height() + LADDER_SPEED * delta):
		way = 0.0
	if way:
		_ladder_high = clampf(_ladder_high + way * LADDER_SPEED * delta, low, high)
	else:
		var rest := low + roundf((_ladder_high - low) / Ladder.RUNG) * Ladder.RUNG
		if rest > _ladder_high and not _ladder.is_clear(_voxel_world, rest, _height()):
			rest -= Ladder.RUNG
		_ladder_high = move_toward(_ladder_high, clampf(rest, low, high), LADDER_REST * delta)
	_put_feet(_ladder.place(_ladder_high))

## 1 up, -1 down, 0 neither. The up and down keys are up and down whichever way the ladder faces;
## on one seen from the side, steering at it is up too.
func _ladder_way(input_dir: Vector3) -> float:
	if input_dir.dot(_on_going) > 0.95:
		return _on_way
	_on_going = Vector3.ZERO
	var keys := Input.get_axis("move_down", "move_up")
	if absf(keys) > 0.4:
		return signf(keys)
	var at_it := input_dir.dot(_ladder.into)
	return signf(at_it) if absf(at_it) > 0.5 else 0.0

## Over the edge at its top, as up from hanging by it.
func _climb_off(edge: Ledge, input_dir: Vector3) -> void:
	_ladder = null
	_off_going = input_dir
	_ledge = edge
	_climbing = true
	_ledge_time = 0.0
	_hang_from = _feet()
	_hands.hold(edge)

func _leap_off() -> void:
	var out := -_ladder.into
	_leave_ladder()
	velocity = out * LADDER_LEAP + Vector3.UP * movement.jump_speed() * LADDER_JUMP
	move_and_slide()                                 # off the floor it got on from, if it did
	_leapt = true
	_is_jumping = true
	_jump_let_go = false
	_play(_clips.jump, 0.1)

## Off it where it is, clear of its rails.
func _leave_ladder() -> void:
	if not _ladder:
		return
	_put_feet(_ladder.place(_ladder.low()) + Vector3.UP * (_feet().y - _ladder.low()))
	_ladder = null
	_grip.influence = 0.0
	_since_drop = 0.0
	_since_floor = INF
	_air_time = 0.0
	_floor_y = global_position.y
	velocity = Vector3.ZERO

func _height() -> float:
	return (($Collision as CollisionShape3D).shape as CapsuleShape3D).height

## What changes the pose over the clip goes before the hair's spring, and the lean before the hands.
func _put_on_skeleton(modifier: SkeletonModifier3D, called: String) -> void:
	modifier.name = called
	_character.rig.skeleton.add_child(modifier)
	for each: SkeletonModifier3D in [_grip, _hands, _legs, _lean]:
		if is_instance_valid(each) and each.is_inside_tree():
			_character.rig.skeleton.move_child(each, 0)

## Stand on the ground in the middle of the map.
func start_at_middle() -> void:
	if _voxel_world.strip:
		_put_at(StripMaker.START)
		return
	var y := 16
	while y > Floors.LOWEST_Y and not Blocks.is_solid(_voxel_world.get_block(0, y - 1, 0)):
		y -= 1
	_put_at(Vector3(0.0, y, 0.0))

## Put there to stand, whatever it was doing.
func _put_at(at: Vector3) -> void:
	_ledge = null
	_climbing = false
	_leave_ladder()
	_fly(false)
	velocity = Vector3.ZERO
	_put_feet(at + Vector3.UP * 0.02)
	_floor_y = global_position.y
	reset_physics_interpolation()

## Into a car's seat: the character sits there, and this node only goes along.
func get_in(its: Car) -> void:
	_put_at(its.global_position)
	car = its
	$Collision.disabled = true
	Cutaway.none()
	if _character:
		RoadVehicle.cockpit_of(its).take(_character, "Driver")

func get_out(at: Vector3, facing: float) -> void:
	if _character:
		RoadVehicle.cockpit_of(car).leave(_character)
	car = null
	$Collision.disabled = false
	if _character:
		_character.reparent(self, false)
		_character.transform = Transform3D(Basis.IDENTITY, Vector3.UP * _feet_height())
		_clip = ""
		_play(_clips.idle, 0.0)
	rotation.y = facing
	_put_at(at)

## Stood here, and turned to look at a place.
func stand_at(feet: Vector3, toward: Vector3) -> void:
	_put_at(feet)
	var way := toward - (global_position + _eyes)
	if Vector2(way.x, way.z).length() > 0.1:
		rotation.y = atan2(-way.x, -way.z)
		_fps_pitch = clampf(atan2(way.y, Vector2(way.x, way.z).length()), -1.4, 1.4)
		reset_physics_interpolation()

func _put_feet(at: Vector3) -> void:
	global_position = at - Vector3.UP * _feet_height()

## Whether the player skids now (Skid), by where it steers and how it goes over the ground.
func _update_skid(input_dir: Vector3, over_ground: Vector3, delta: float) -> void:
	var speed := over_ground.length()
	var steers := not input_dir.is_zero_approx()
	var back := steers and input_dir.dot(over_ground.normalized()) < -0.5
	if not _character or first_person or not is_on_floor() or _landing or _rolling:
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
	var under_target := 0.0
	if _voxel_world:
		var here := Orientations.cell_at(global_position)
		var px := here.x
		var pz := here.z
		# wall/ceiling cutaway is third-person only — in first person the
		# camera is already inside the room
		if not first_person:
			var py := floori(global_position.y) + 2
			for y in range(py, maxi(py + 14, 0)):         # under the ground, however high the cavern
				if Blocks.is_solid(_voxel_world.get_block(px, y, pz)):
					target = 1.0
					break
			under_target = target if py < 0 else 0.0
		# water turns see-through when submerged in every mode
		var water := Blocks.of("cube", "water")
		if _voxel_world.get_block(px, floori(global_position.y + 0.3), pz) == water \
			or _voxel_world.get_block(px, floori(global_position.y + 1.2), pz) == water:
			water_target = 1.0
	_cutaway = move_toward(_cutaway, target, delta * 4.0)
	_water_reveal = move_toward(_water_reveal, water_target, delta * 4.0)
	_under = move_toward(_under, under_target, delta * 4.0)
	# in a mine all above is taken away, far around, and not only thinned: the ground over it
	# would cover the player
	var hard := _under > 0.0
	var sky_light := get_node_or_null("../SkyLight") as SkyLight
	var daylight := sky_light.at(global_position + Vector3.UP) if sky_light else 1.0
	_daylight = move_toward(_daylight, daylight, delta * 2.0)
	_show_dark(_under, _daylight)
	RenderingServer.global_shader_parameter_set("voxel_dark", 1.0)
	# transparent pipeline costs real frame time — only pay it while an
	# effect is actually visible
	MaterialRegistry.set_translucent_pipeline(_cutaway > 0.001 and not hard)
	RenderingServer.global_shader_parameter_set("voxel_water_reveal", _water_reveal)
	# slice plane: keep the wall row at chest height, hide everything above.
	# Snapped to the block grid so the cut lands exactly on block tops.
	# In a home half under the ground, all that is over the ground: not the ground around it.
	var height := floorf(global_position.y + 0.1) + 1.0
	Cutaway.cut(_cutaway, height if hard else maxf(height, 0.0), cut_radius(), not hard, global_position, Cutaway.OVER)

func cut_radius() -> float:
	return 60.0 if _under > 0.0 else 10.0

## No sky around a mine: `under` 0 the usual sky, 1 black. The mist, and the light on people
## (the block shader has its own), are as `daylight` where the player is.
func _show_dark(under: float, daylight: float) -> void:
	var sky := get_world_3d().environment
	if not sky:
		return
	var sun := get_node_or_null("../Sun") as Sun
	var sky_left := sun.sky_left() if sun else 1.0
	var light_left := sun.light_left() if sun else 1.0
	sky.background_energy_multiplier = (1.0 - under) * sky_left
	sky.fog_light_energy = minf(1.0 - under, daylight) * sky_left
	sky.ambient_light_energy = lerpf(IN_THE_DARK, light_left, daylight) * AMBIENT

## The states: idle, walk and run on the ground, and a skid out of a run; jump on the way up from a
## jump; fall in the air; land on touching down (a hard landing after a big
## fall), then on into idle, walk or run.
## Walk and run play at the pace the player really moves, so the foot on the
## ground stays put (GameCharacter.cycle_distance).
func _update_animation(delta: float, jumped: bool, steers: bool) -> void:
	if not _character:
		return
	var at_wall := _stretch_up(delta)
	if jumped:
		_landing = false
		_rolling = false
		_skid = Skid.NONE
		_air_time = 0.0
		_play(_clips.hang if at_wall else _clips.jump, 0.1)
	elif not is_on_floor():
		_air_time += delta
		_landing = false
		if at_wall and (_is_jumping or _air_time >= AIR_GRACE):
			_rolling = false
			_play(_clips.hang, 0.12)
		elif _is_jumping and velocity.y > 0.0:
			_play(_clips.jump, 0.1)
		elif _is_jumping or _air_time >= AIR_GRACE:
			_rolling = false
			_play(_clips.fall, 0.25)
	else:
		if _air_time >= AIR_GRACE:
			_hard = _floor_y - global_position.y >= hard_fall_height
			_rolling = _hard and steers and not first_person \
				and Vector2(velocity.x, velocity.z).length() > BARELY_MOVING
			_landing = not _rolling and (_hard or not steers)
			_land_time = 0.0
			if _landing:
				_clip = ""        # from its start, even if a landing was still playing
				_play(_clips.hard_land if _hard else _clips.land, 0.08)
			elif _rolling:
				_play(_clips.roll, 0.06)
				_character.animator.time = roll_from
		_air_time = 0.0
		_floor_y = global_position.y
		_land_time += delta
		if steers and (not _hard or _land_time >= HARD_LAND_TIME):
			_landing = false
		if _rolling and (_clip != _clips.roll or _character.animator.time >= _roll_end()
				or Vector2(velocity.x, velocity.z).length() < BARELY_MOVING):
			_rolling = false                         # done, or up against a wall
		if not _landing and not _rolling:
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
	if _rolling:
		return ROLL_PACE
	if not Animations.travels(clip):
		return 1.0
	var dist := _character.cycle_distance(clip)
	if dist <= 0.0:
		return 1.0
	var stepped := 1.0 - movement.run_slide / 100.0 * _run_share()
	return _ground_speed * stepped * float(Animations.clip(clip)["length"]) / dist

func _roll_end() -> float:
	return minf(roll_to, float(Animations.clip(_clips.roll)["length"]) - 0.05)

## How far between the walk speed (0) and the run speed (1) the player really goes.
func _run_share() -> float:
	if movement.run_speed <= movement.walk_speed:
		return 0.0
	return clampf(inverse_lerp(movement.walk_speed, movement.run_speed, _ground_speed), 0.0, 1.0)

## The body leans into a run, and comes upright in the air, landing or slowing down.
func _lean_forward(delta: float) -> void:
	if not is_instance_valid(_lean):                 # none yet, or it went with a skeleton made again
		_lean = RunLean.new()
		_put_on_skeleton(_lean, "RunLean")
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
