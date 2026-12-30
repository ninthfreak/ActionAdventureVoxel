class_name RunLean
extends SkeletonModifier3D
## Leans a character forward from the waist, over whatever clip is playing: put it under the
## character's skeleton and set `lean`. The legs are left alone, so the feet stay on the
## ground, and the head turns back up by as much, so the character looks where it goes.
## Godot runs it after the clip and before the hair's spring, which is under it.

## Radians, forward.
var lean := 0.0

func _process_modification_with_delta(_delta: float) -> void:
	if is_zero_approx(lean):
		return
	_tilt("chest", -lean)                            # the character faces -Z
	_tilt("head", lean)

## Turn a bone about the character's own left-to-right line, whatever way its parent is turned.
func _tilt(bone_name: String, by: float) -> void:
	var skeleton := get_skeleton()
	var bone := skeleton.find_bone(bone_name)
	if bone < 0:
		return
	var pose := skeleton.get_bone_global_pose(bone)
	pose.basis = Basis(Vector3.RIGHT, by) * pose.basis
	skeleton.set_bone_global_pose(bone, pose)
