class_name LedgeHands
extends TwoBoneIK3D
## Keeps a character's hands on an edge, whatever clip is playing: Godot's own arm solver.
## Put it under the character's skeleton. `influence` says how much (0 none, 1 all the way).

const SIDES := ["L", "R"]
## How far a wrist is over the top it lies on, and out from where it hangs at rest.
const OVER := 0.05
const APART := 0.02
## How much further from the edge the shoulders are for the body leaning back as it hangs.
const LEANS := 0.04

## Moving along the edge: how far the body goes before a hand is put forward, how far past its
## own place it goes (the hand on the side it goes to has the least arm to spare; the other
## comes in under the shoulder), how long that takes (seconds) and how high it is lifted.
const HOLDS_FOR := 0.16
const FIRST_PAST := 0.05
const OTHER_PAST := 0.15
const STEP_TIME := 0.13
const LIFT := 0.06

## The hand being put forward (-1: neither), since when, and from where.
var _moving := -1
var _moving_time := 0.0
var _moving_from := Vector3.ZERO

var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []

func _ready() -> void:
	influence = 0.0
	setting_count = SIDES.size()
	for i in SIDES.size():
		for kept: Array[Marker3D] in [_targets, _poles]:
			var mark := Marker3D.new()
			mark.top_level = true
			mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mark)
			kept.append(mark)
		set_root_bone_name(i, "upper_arm_" + SIDES[i])
		set_middle_bone_name(i, "forearm_" + SIDES[i])
		set_end_bone_name(i, "hand_" + SIDES[i])
		set_target_node(i, get_path_to(_targets[i]))
		set_pole_node(i, get_path_to(_poles[i]))
		set_pole_direction(i, SkeletonModifier3D.SECONDARY_DIRECTION_PLUS_Z)

## Take hold of an edge.
func hold(ledge: Ledge) -> void:
	_moving = -1
	for i in SIDES.size():
		_targets[i].global_position = _place(ledge, i)
		_put_pole(ledge, i)

## Go along an edge hand over hand, the body being at `ledge` now and going `way` (level; zero:
## it has stopped, and the hands come to rest).
func follow(ledge: Ledge, way: Vector3, delta: float) -> void:
	var due := [0.0, 0.0]
	var past := [Vector3.ZERO, Vector3.ZERO]
	for i in SIDES.size():
		_put_pole(ledge, i)
		past[i] = way * (FIRST_PAST if way.dot(_side(ledge, i)) > 0.0 else OTHER_PAST)
		var short: Vector3 = _place(ledge, i) + past[i] - _targets[i].global_position
		due[i] = short.dot(way) if way else short.length()
	if _moving == -1:
		var most := 0 if due[0] > due[1] else 1
		if due[most] < (HOLDS_FOR if way else 0.02):
			return
		_moving = most
		_moving_time = 0.0
		_moving_from = _targets[most].global_position
	_moving_time += delta
	var share := minf(_moving_time / STEP_TIME, 1.0)
	_targets[_moving].global_position = _moving_from.lerp(_place(ledge, _moving) + past[_moving], share) \
		+ Vector3.UP * LIFT * sin(share * PI)
	if share >= 1.0:
		_moving = -1

## How far out from the middle a hand is.
func hand_apart() -> float:
	var skeleton := get_skeleton()
	return absf(skeleton.get_bone_global_rest(skeleton.find_bone("hand_L")).origin.x) + APART

## Along the edge, from the body's middle to a hand.
func _side(ledge: Ledge, i: int) -> Vector3:
	return Vector3.UP.cross(ledge.out).normalized() * (-hand_apart() if SIDES[i] == "L" else hand_apart())

func _place(ledge: Ledge, i: int) -> Vector3:
	return ledge.edge - ledge.out * Ledge.HANDS_IN + Vector3.UP * OVER + _side(ledge, i)

func _put_pole(ledge: Ledge, i: int) -> void:
	_poles[i].global_position = ledge.edge + ledge.out * 0.6 - Vector3.UP * 0.6 + _side(ledge, i) * 3.0

## How far over its feet a character can hold an edge this far in front of it, with bent elbows.
static func reach_up(skeleton: Skeleton3D, ahead: float) -> float:
	var at := func(bone: String) -> Vector3: return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	var shoulder: Vector3 = at.call("upper_arm_L")
	var arm: float = shoulder.distance_to(at.call("forearm_L")) + (at.call("forearm_L") as Vector3).distance_to(at.call("hand_L"))
	var ahead_in := ahead + Ledge.HANDS_IN + LEANS
	return shoulder.y + sqrt(maxf(arm * arm * 0.86 - ahead_in * ahead_in, 0.0)) - OVER
