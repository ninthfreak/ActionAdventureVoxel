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
	var skeleton := get_skeleton()
	var right := ledge.out.cross(Vector3.UP).normalized() * -1.0
	for i in SIDES.size():
		var hand := skeleton.get_bone_global_rest(skeleton.find_bone("hand_" + SIDES[i])).origin.x
		var side := right * (hand + signf(hand) * APART)
		_targets[i].global_position = ledge.edge - ledge.out * Ledge.HANDS_IN + Vector3.UP * OVER + side
		_poles[i].global_position = ledge.edge + ledge.out * 0.6 - Vector3.UP * 0.6 + side * 3.0

## How far over its feet a character can hold an edge this far in front of it, with bent elbows.
static func reach_up(skeleton: Skeleton3D, ahead: float) -> float:
	var at := func(bone: String) -> Vector3: return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
	var shoulder: Vector3 = at.call("upper_arm_L")
	var arm: float = shoulder.distance_to(at.call("forearm_L")) + (at.call("forearm_L") as Vector3).distance_to(at.call("hand_L"))
	var ahead_in := ahead + Ledge.HANDS_IN + LEANS
	return shoulder.y + sqrt(maxf(arm * arm * 0.92 - ahead_in * ahead_in, 0.0)) - OVER
