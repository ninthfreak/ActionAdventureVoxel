@tool
extends Node3D
## Orthographic camera rig for a 3D-rendered-as-2D action RPG.
##
## The rig pivots about its X axis; the camera sits at a fixed local offset
## behind it. Rotating the rig orbits the camera from a flat side view (pitch 0)
## up to a true top-down (pitch 90) with no gimbal degeneracy, and screen-up
## always corresponds to world -Z, so player input mapping stays constant.
##
## All three knobs below are exported and update live in the editor — scrub them
## in the inspector with the scene open to find the look you want:
##   - camera_pitch_degrees: 90 = classic top-down, ~55-65 = tilted 3/4 (shows voxels)
##   - camera_distance: how far the camera sits back (orthographic, so this only
##     affects clipping/feel, not apparent size)
##   - camera_view_size: the orthographic zoom — smaller = more zoomed in

@export_range(0.0, 90.0, 0.5) var camera_pitch_degrees: float = 60.0:
	set(value):
		camera_pitch_degrees = value
		_apply()

@export_range(-180.0, 180.0, 0.5) var camera_rotate_degrees: float = 0.0:
	set(value):
		camera_rotate_degrees = value
		_apply()

@export var camera_distance: float = 18.0:
	set(value):
		camera_distance = value
		_apply()

@export var camera_view_size: float = 12.0:
	set(value):
		camera_view_size = value
		_apply()

## What the camera follows at runtime (the Player). Leave empty to stay put.
@export var target_path: NodePath
@export var follow: CameraFollow

## Degrees per second when rotating with the gamepad right stick.
@export var camera_rotate_speed: float = 150.0

## The player further off than this (meters) was put there, and the camera goes at once.
const JUMP_CUT := 10.0
## The most the player's height is off the camera's, as a share of the view's.
const MOST_OFF := 0.3
## Seconds for the look ahead to come and go.
const AHEAD_TIME := 0.5

var _speed := Vector3.ZERO
var _ahead := Vector3.ZERO
var _ahead_speed := Vector3.ZERO

func _ready() -> void:
	_apply()

func _apply() -> void:
	rotation_degrees = Vector3(-camera_pitch_degrees, camera_rotate_degrees, 0.0)
	var cam := get_node_or_null("Camera3D") as Camera3D
	if cam:
		cam.position = Vector3(0.0, 0.0, camera_distance)
		cam.rotation = Vector3.ZERO
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = camera_view_size

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var turn := Input.get_axis("camera_left", "camera_right")
	if absf(turn) > 0.0:
		camera_rotate_degrees = wrapf(camera_rotate_degrees - turn * camera_rotate_speed * delta, -180.0, 180.0)
	_follow(delta)

## Godot's Camera3D has no smoothing of its own (its Camera2D has), so it is done here.
func _follow(delta: float) -> void:
	var player := get_node_or_null(target_path) as CharacterBody3D
	if not player:
		return
	# where the player is drawn this frame, between two physics ticks (physics
	# interpolation); the rig itself moves every frame, so it has that off
	var at := player.get_global_transform_interpolated().origin
	var cam := get_node("Camera3D") as Camera3D
	if not cam.current or at.distance_to(global_position) > JUMP_CUT:
		global_position = at                         # not seen, or the player was put elsewhere
		_speed = Vector3.ZERO
		_ahead = Vector3.ZERO
		_ahead_speed = Vector3.ZERO
		return
	var going: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z) / player.movement.run_speed
	var ahead := _toward(_ahead, going.limit_length() * follow.look_ahead, _ahead_speed, AHEAD_TIME, delta)
	_ahead = ahead[0]
	_ahead_speed = ahead[1]

	var level := _toward(Vector3(global_position.x, 0.0, global_position.z), Vector3(at.x, 0.0, at.z) + _ahead,
		Vector3(_speed.x, 0.0, _speed.z), follow.behind, delta)
	var height: float = at.y if follow.height_behind <= 0.0 else player.camera_height(at.y)
	var upright := _toward(Vector3(0.0, global_position.y, 0.0), Vector3(0.0, height, 0.0),
		Vector3(0.0, _speed.y, 0.0), follow.height_behind, delta)
	_speed = level[1] + upright[1]
	var to: Vector3 = level[0] + upright[0]
	# never so far off that the player nears the top or the bottom of the screen
	var most := camera_view_size * MOST_OFF
	to.y = clampf(to.y, at.y - most, at.y + most)
	global_position = to

## A step toward a place, starting and stopping gently and never past it (a critically damped
## spring): [the place now, the speed now]. Behind a steady mover it stays `time` seconds back.
func _toward(from: Vector3, to: Vector3, speed: Vector3, time: float, delta: float) -> Array[Vector3]:
	if time <= 0.0:
		return [to, Vector3.ZERO]
	var pull := 2.0 / time
	var off := from - to
	var push := (speed + pull * off) * delta
	var left := exp(-pull * delta)
	return [to + (off + push) * left, (speed - pull * push) * left]
