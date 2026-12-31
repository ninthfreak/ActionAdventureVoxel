class_name LadderGrip
extends TwoBoneIK3D
## Keeps a character's hands and feet on a ladder's rungs, whatever clip is playing: Godot's own
## limb solver. Put it under the character's skeleton; `influence` says how much. A hand and the
## other side's foot go up two rungs while the body goes up one, then the other two.

const LIMBS := [["upper_arm_R", "forearm_R", "hand_R"], ["thigh_L", "shin_L", "foot_L"],
	["upper_arm_L", "forearm_L", "hand_L"], ["thigh_R", "shin_R", "foot_R"]]
const STRIDE := Ladder.RUNG * 2.0
const LIFT := 0.06                                    ## out from the ladder on the way to the next rung
const HAND_IN := 0.05                                 ## the wrist is this far short of the rung
const FOOT_IN := 0.09                                 ## and the ankle
const HANDS_APART := 0.16                             ## at most: the rails are 21 cm out

var _targets: Array[Marker3D] = []
var _poles: Array[Marker3D] = []

func _ready() -> void:
	influence = 0.0
	setting_count = LIMBS.size()
	for i in LIMBS.size():
		for kept: Array[Marker3D] in [_targets, _poles]:
			var mark := Marker3D.new()
			mark.top_level = true
			mark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(mark)
			kept.append(mark)
		set_root_bone_name(i, LIMBS[i][0])
		set_middle_bone_name(i, LIMBS[i][1])
		set_end_bone_name(i, LIMBS[i][2])
		set_target_node(i, get_path_to(_targets[i]))
		set_pole_node(i, get_path_to(_poles[i]))
		set_pole_direction(i, SkeletonModifier3D.SECONDARY_DIRECTION_MINUS_Z if _is_foot(i)
			else SkeletonModifier3D.SECONDARY_DIRECTION_PLUS_Z)

static func _is_foot(i: int) -> bool:
	return i % 2 == 1

func _rest(bone: String) -> Vector3:
	var skeleton := get_skeleton()
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin

## How far over the feet the lower hand's rung is: the highest that both hands can go by.
func hands_over() -> float:
	var shoulder := _rest("upper_arm_L")
	var arm := shoulder.distance_to(_rest("forearm_L")) + _rest("forearm_L").distance_to(_rest("hand_L"))
	var ahead := Ladder.OFF + Ladder.TO_RUNG - HAND_IN + shoulder.z
	var up := shoulder.y + sqrt(maxf(pow(arm * 0.97, 2) - ahead * ahead - pow(absf(shoulder.x) - HANDS_APART, 2), 0.0))
	return Ladder.SOLE + maxf(floorf((up - Ladder.RUNG - Ladder.SOLE) / Ladder.RUNG), 1.0) * Ladder.RUNG

## Hold the ladder with the feet of the body so high.
func hold(ladder: Ladder, height: float) -> void:
	var hands := hands_over() - Ladder.SOLE
	var highest := ladder.top - Ladder.RUNG + Ladder.FIRST
	var into := ladder.into
	var at := Vector3(ladder.foot.x, 0.0, ladder.foot.z) + into * (Ladder.OFF + Ladder.TO_RUNG)
	for i in LIMBS.size():
		var second := 0.5 if i > 1 else 0.0           # the pair that goes when the first has gone
		var strides := (height - ladder.low()) / STRIDE + second + 0.0001
		var share := smoothstep(0.0, 0.5, strides - floorf(strides))
		var rung := ladder.low() + Ladder.SOLE + (floorf(strides) + share - second) * STRIDE
		var out := LIFT * sin(share * PI)
		var bone: Vector3 = _rest(LIMBS[i][0])
		if _is_foot(i):
			_targets[i].global_position = at + ladder.right() * bone.x - into * (FOOT_IN + out) \
				+ Vector3.UP * (rung + _rest(LIMBS[i][2]).y)
			_poles[i].global_position = at + ladder.right() * bone.x * 3.0 + into * 0.5 + Vector3.UP * (height + bone.y)
		else:
			_targets[i].global_position = at + ladder.right() * clampf(bone.x, -HANDS_APART, HANDS_APART) \
				- into * (HAND_IN + out) + Vector3.UP * minf(rung + hands, highest)
			_poles[i].global_position = at + ladder.right() * bone.x * 4.0 - into * 0.7 + Vector3.UP * height
