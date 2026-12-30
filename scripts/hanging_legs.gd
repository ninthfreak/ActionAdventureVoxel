class_name HangingLegs
extends SkeletonModifier3D
## Lets a character's legs dangle, knees a little bent and toes down, over a clip that stands:
## put it under the character's skeleton. `influence` says how much. For hanging from an edge,
## until there is a clip made for it.

## Degrees each bone turns, forward and up (+) or back and down (-).
const TURNS := {"thigh_L": 14.0, "shin_L": -34.0, "foot_L": -38.0, "thigh_R": 2.0, "shin_R": -18.0, "foot_R": -38.0}

## Radians both legs swing to the character's left (-: right), for moving along an edge.
var swing := 0.0

func _process_modification_with_delta(_delta: float) -> void:
	var skeleton := get_skeleton()
	for part: String in ["thigh_L", "thigh_R"]:
		var bone := skeleton.find_bone(part)
		var pose := skeleton.get_bone_global_pose(bone)
		pose.basis = Basis(Vector3.BACK, -swing) * pose.basis
		skeleton.set_bone_global_pose(bone, pose)
	for part: String in TURNS:
		var bone := skeleton.find_bone(part)
		skeleton.set_bone_pose_rotation(bone,
			skeleton.get_bone_pose_rotation(bone) * Quaternion(Vector3.RIGHT, deg_to_rad(TURNS[part])))
