@tool
class_name LowpolyPose
extends RefCounted

## Posing the low-poly figure in full precision: what lowpoly/pose.py does, for the parts of the figure that are
## worked out per pose rather than drawn by the skeleton (hanging cloth, LowpolyCloth).
##
## The skeleton (LowpolyRig) bends the figure for drawing, in single precision. Cloth is laid over the posed figure
## by rules that make choices a hundred-thousandth can tip, so it is laid over the figure as posed here, in double
## precision, the same way lowpoly/ poses it. The two agree to well under a thousandth of a unit.
##
## A pose is the game's own (runtime/poses.gd): part -> Euler angles in degrees about Godot's X, Y and Z. A transform
## is [A, t] (Vec64 matrix and vector): a point of the figure at rest goes to A @ point + t, in the asset files' units.


## For every part, in the order of LowpolyLibrary.PARTS (every part after its parent): [A, t].
## parts: part -> {"parent": String, "pivot64": PackedFloat64Array}, as LowpolyFigure.parts has it. A clavicle is not
## posed: it turns with its arm (shrug_turn), and the arm's joint rides on it (shrug_offset).
## head_scale: the head and all that follows it drawn that much smaller about the head's pivot (the child's body,
## LowpolyLibrary.Body.head_scale): the head part and a ponytail's bones with it, and long hair's bones, which follow
## the chest, about the same point. lowpoly/pose.py transforms.
static func transforms(pose: Dictionary, parts: Dictionary, head_scale: float = 1.0) -> Dictionary:
	var out := {}
	for part in LowpolyLibrary.PARTS:
		var r: PackedFloat64Array
		if part.begins_with("clavicle_"):
			var s := part.right(1)
			r = shrug_turn(limb_turn("upper_arm_" + s, pose.get("upper_arm_" + s, Vector3.ZERO)), s)
		else:
			r = limb_turn(part, pose.get(part, Vector3.ZERO))
		if part == "head" and head_scale != 1.0:
			r = _scaled(r, head_scale)
		var entry: Dictionary = parts[part]
		var piv: PackedFloat64Array = entry["pivot64"]
		var t := Vec64.sub(piv, Vec64.apply(r, piv))
		if part.begins_with("upper_arm_"):
			t = Vec64.add(t, shrug_offset(r, part.right(1), parts))
		var parent := String(entry["parent"])
		if parent.is_empty():
			out[part] = [r, t]
		else:
			var ap: PackedFloat64Array = out[parent][0]
			var tp: PackedFloat64Array = out[parent][1]
			out[part] = [Vec64.matmul(ap, r), Vec64.add(Vec64.apply(ap, t), tp)]
	for bone in LowpolyDrawn.TAIL_BONES:          # a ponytail's bones turn with the head: only the game swings them
		out[bone] = out["head"]
	for bone in LowpolyHair.HANG_BONES:           # and long hair's with the chest
		out[bone] = out["chest"]
		if head_scale != 1.0:                     # drawn at the head's size, about the head's pivot
			var a: PackedFloat64Array = out["chest"][0]
			var hp: PackedFloat64Array = (parts["head"] as Dictionary)["pivot64"]
			out[bone] = [_scaled(a, head_scale), Vec64.add(Vec64.apply(a, Vec64.sub(hp, Vec64.mul(hp, head_scale))), out["chest"][1])]
	return out


## s * m, for a 3 by 3 matrix.
static func _scaled(m: PackedFloat64Array, s: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for x in m:
		out.append(s * x)
	return out


## A part's own turn in a pose (the game's Euler angles in degrees), under its parent: lowpoly/pose.py from_game, then
## limb_turn: the game's order, turn, then forward, then sideways.
static func limb_turn(part: String, deg: Vector3) -> PackedFloat64Array:
	var hangs := not (part in ["chest", "head", "pelvis"])
	var fwd: float = deg.x if hangs else -deg.x
	var turn: float = deg.y
	var side: float = -deg.z if part.ends_with("_L") else deg.z
	var side_sign := -1.0 if part.ends_with("_L") else 1.0
	return Vec64.matmul(Vec64.matmul(Vec64.rz(turn), Vec64.rx((-1.0 if hangs else 1.0) * fwd)), Vec64.ry(side_sign * side))


# ------------------------------------------------------------------------------------------ the shoulder shrug ---
# lowpoly/pose.py, "the shoulder shrug" (owner, 2026-12): as an arm rises past SHRUG_FROM degrees from hanging straight
# down, its clavicle turns up by SHRUG of the rest, at most SHRUG_MOST, about the depth axis through its pivot by the
# neck; the arm's joint moves up with it and keeps the direction the pose gives it. Nothing in a walk or a run.

const SHRUG := 0.25
const SHRUG_FROM := 30.0
const SHRUG_MOST := 40.0


## A clavicle turned up `deg` under the chest, its outer end lifting.
static func clavicle_turn(side: String, deg: float) -> PackedFloat64Array:
	return Vec64.ry(-deg if side == "L" else deg)


## A clavicle's turn under the chest, for its upper arm turned `upper` under the chest.
static func shrug_turn(upper: PackedFloat64Array, side: String) -> PackedFloat64Array:
	var d := Vec64.apply(upper, Vec64.v(0.0, 0.0, -1.0))
	var rise := rad_to_deg(acos(clampf(-d[2], -1.0, 1.0)))            # from hanging straight down
	return clavicle_turn(side, minf(maxf(SHRUG * (rise - SHRUG_FROM), 0.0), SHRUG_MOST))


## How far the shoulder joint is moved under the chest by its clavicle, for its upper arm turned `upper`.
static func shrug_offset(upper: PackedFloat64Array, side: String, parts: Dictionary) -> PackedFloat64Array:
	var r := shrug_turn(upper, side)
	var piv: PackedFloat64Array = parts["upper_arm_" + side]["pivot64"]
	var c: PackedFloat64Array = parts["clavicle_" + side]["pivot64"]
	return Vec64.sub(Vec64.add(Vec64.apply(r, Vec64.sub(piv, c)), c), piv)


## Every part standing: no turn at all (the cloth bones too).
static func rest() -> Dictionary:
	var out := {}
	for part in LowpolyLibrary.PARTS:
		out[part] = [Vec64.identity(), Vec64.v(0.0, 0.0, 0.0)]
	for bone in CLOTH_BONES:
		out[bone] = [Vec64.identity(), Vec64.v(0.0, 0.0, 0.0)]
	return out


## Where a point of the figure at rest goes in a pose: the blend of its parts' movements, by its shares.
static func bend(t: Dictionary, point: PackedFloat64Array, shares: Dictionary) -> PackedFloat64Array:
	var out := PackedFloat64Array([0.0, 0.0, 0.0])
	for part in shares.keys():
		var m: Array = t[part]
		var moved := Vec64.add(Vec64.apply(m[0], point), m[1])
		var w := float(shares[part])
		out = Vec64.add(out, Vec64.mul(moved, w))
	return out


# ---------------------------------------------------------------------------------------------- on the ground ---
# lowpoly/pose.py, "on the ground": a pose may carry one value that is not a part's turn, "ground", a Vector3:
#   x  how far the figure stands on the ground, from 0 to 1. At 1 the whole figure is lowered until the foot it stands
#      on is as low as the feet stand at rest (the ground, the rig's origin): a bent knee then lowers the hips instead
#      of lifting the foot. At 0, and in a pose that does not say, the figure hangs from its hips where it stands at
#      rest: every test pose does (sitting is on a seat), and so does a figure in the air. Between, that share.
#   y  which foot it stands on: -1 the left, 1 the right, 0 whichever is lower; between, that share of the way from the
#      lower foot to the one named. The leg swinging through can reach lower than the foot the figure is on (a toe
#      pointed down, a shin leaning back) and must not take its weight.
#   z  how far above the ground that foot is held, in units: a run's flight. It raises the figure whatever x is.
# Lowering moves every part, so everything the parts carry comes down with them.

const GROUND := "ground"
## the two feet, in the order foot_points puts them
const FEET: Array[String] = ["foot_L", "foot_R"]


## The corners of the feet at rest, each foot following its own part (it turns at the ankle): {"foot_L": flat points,
## "foot_R": flat points}. Every
## polygon of a foot counts, bare or covered: a booted figure stands on its soles. Each corner once, in the order the
## polygons first name it (lowpoly/pose.py feet, which has the bare body).
static func feet(figure: LowpolyFigure) -> Dictionary:
	var out := {}
	var seen := {}
	for poly in figure.polygons:
		if not String(poly["piece"]).begins_with("foot"):
			continue
		var part := String(poly["part"])
		var pts: PackedFloat64Array = out.get(part, PackedFloat64Array())
		for k in (poly["corners"] as PackedInt32Array):
			if not seen.has(k):
				seen[k] = true
				pts.append_array(figure.point64(k))
		out[part] = pts                    # a packed array is a value: put the grown one back
	return out


## The feet's corners in a pose (t: transforms), the left foot's first: flat points.
static func foot_points(t: Dictionary, the_feet: Dictionary) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for part in FEET:
		if not the_feet.has(part):
			continue
		var pts: PackedFloat64Array = the_feet[part]
		var a: PackedFloat64Array = t[part][0]
		var tt: PackedFloat64Array = t[part][1]
		for i in pts.size() / 3:
			out.append_array(Vec64.add(Vec64.apply(a, Vec64.at(pts, i)), tt))
	return out


static func _lowest(flat: PackedFloat64Array) -> float:
	var low := INF
	for i in flat.size() / 3:
		low = minf(low, flat[3 * i + 2])
	return low


## How a pose stands: Vector3(share, foot, lift), clamped: a curve through keys of 1 can pass 1 a little, and one
## between keys of no lift and a run's flight dips a little below 0, which would sink the foot into the ground.
static func standing(pose: Dictionary) -> Vector3:
	var v: Vector3 = pose.get(GROUND, Vector3.ZERO)
	return Vector3(clampf(v.x, 0.0, 1.0), clampf(v.y, -1.0, 1.0), maxf(v.z, 0.0))


## How far a pose lowers the figure (units; negative raises it): its share of the way from where the figure's parts put
## the foot it stands on to where the feet stand at rest, less its lift.
static func drop(t: Dictionary, pose: Dictionary, the_feet: Dictionary) -> float:
	var how := standing(pose)
	if how.x == 0.0 or the_feet.is_empty():
		return -how.z
	var rest := INF
	for part in the_feet.keys():
		rest = minf(rest, _lowest(the_feet[part]))
	var left := _lowest(foot_points(t, {FEET[0]: the_feet.get(FEET[0], PackedFloat64Array())}))
	var right := _lowest(foot_points(t, {FEET[1]: the_feet.get(FEET[1], PackedFloat64Array())}))
	var low := minf(left, right)
	var on := low + (-how.y) * (left - low) if how.y < 0.0 else low + how.y * (right - low)
	return how.x * (on - rest) - how.z


## t with every part lowered by the pose's drop (t itself when the pose does not stand).
static func stand(t: Dictionary, pose: Dictionary, the_feet: Dictionary) -> Dictionary:
	var d := drop(t, pose, the_feet)
	if d == 0.0:
		return t
	var down := Vec64.v(0.0, 0.0, d)
	var out := {}
	for k in t.keys():
		out[k] = [t[k][0], Vec64.sub(t[k][1], down)]
	return out


# ------------------------------------------------------------------------------------------------ cloth bones ---
# Bones that hanging cloth follows (LowpolyCloth, "following the bones"; lowpoly/pose.py, which this follows step for
# step): not parts of the body, turned by the legs. A skirt has a bone for each of its four sides at the hip line,
# under the pelvis, and under each of those another at knee height for the cloth below the knee; a cape has one bone
# at the hip line. A thigh's swing is how far its knee has gone forward of straight down (negative: back), its spread
# how far it leans out to its own side; a shin's reach how far it points forward of straight down; all seen from the
# pelvis.

const FOLLOW := 1.0                  ## how much of a thigh's swing the skirt bones at the hip take
const CAPE_FOLLOW := 0.8             ## how much of the back leg's swing a cape bone takes
const CLOTH_BONES: Array[String] = ["skirt_front", "skirt_back", "skirt_left", "skirt_right", "cape_back",
	"skirt_front_low", "skirt_back_low", "skirt_left_low", "skirt_right_low"]
## a cloth bone's parent (the others: the pelvis)
const CLOTH_PARENT := {"skirt_front_low": "skirt_front", "skirt_back_low": "skirt_back", "skirt_left_low": "skirt_left",
	"skirt_right_low": "skirt_right"}


static func _pivot(parts: Dictionary, part: String) -> PackedFloat64Array:
	return (parts[part] as Dictionary)["pivot64"]


## Where the skirt's upper bones and the cape's bone turn: between the two hip joints.
static func hip_point(parts: Dictionary) -> PackedFloat64Array:
	return Vec64.mul(Vec64.add(_pivot(parts, "thigh_L"), _pivot(parts, "thigh_R")), 0.5)


## Where the skirt's lower bones turn: at the hip point's middle and depth, at knee height.
static func knee_point(parts: Dictionary) -> PackedFloat64Array:
	var p := hip_point(parts)
	p[2] = 0.5 * (_pivot(parts, "shin_L")[2] + _pivot(parts, "shin_R")[2])
	return p


## {side: [swing, spread, reach]} in degrees, for "L" and "R": the thigh's swing and spread, and how far its shin
## points forward of straight down (negative: back), all seen from the pelvis.
static func leg_angles(t: Dictionary) -> Dictionary:
	var ap: PackedFloat64Array = t["pelvis"][0]
	var down := Vec64.v(0.0, 0.0, -1.0)
	var out := {}
	for s in ["L", "R"]:
		var d := Vec64.apply(Vec64.transpose(ap), Vec64.apply(t["thigh_" + s][0], down))
		var swing := rad_to_deg(atan2(-d[1], -d[2]))
		var spread := rad_to_deg(asin(clampf(d[0] if s == "L" else -d[0], -1.0, 1.0)))
		var k := Vec64.apply(Vec64.transpose(ap), Vec64.apply(t["shin_" + s][0], down))
		var reach := rad_to_deg(atan2(-k[1], -k[2]))
		out[s] = [swing, spread, reach]
	return out


## How each cloth bone is turned, under its parent: {bone: matrix}. At the hip, the front of a skirt follows the thigh
## furthest forward, its back the thigh furthest back (each only that way), its sides their own thigh. At the knee, the
## front follows the shin that reaches furthest forward and the back the shin that reaches furthest back (only back),
## whichever leg it is: in a walk the leg swinging through has its thigh forward and its shin back, and the cloth
## behind must clear that heel. A side follows its own shin. A cape follows the thigh furthest back.
static func cloth_turns(t: Dictionary) -> Dictionary:
	var a := leg_angles(t)
	var sl: float = a["L"][0]
	var ol: float = a["L"][1]
	var rl: float = a["L"][2]
	var sr: float = a["R"][0]
	var orr: float = a["R"][1]
	var rr: float = a["R"][2]
	var front := FOLLOW * maxf(maxf(sl, sr), 0.0)
	var back := FOLLOW * minf(minf(sl, sr), 0.0)
	return {
		"skirt_front": Vec64.rx(-front),
		"skirt_back": Vec64.rx(-back),
		"skirt_left": Vec64.matmul(Vec64.rx(-FOLLOW * sl), Vec64.ry(-FOLLOW * ol)),
		"skirt_right": Vec64.matmul(Vec64.rx(-FOLLOW * sr), Vec64.ry(FOLLOW * orr)),
		"skirt_front_low": Vec64.rx(-(maxf(rl, rr) - front)),
		"skirt_back_low": Vec64.rx(-(minf(minf(rl, rr), 0.0) - back)),
		"skirt_left_low": Vec64.rx(-(rl - FOLLOW * sl)),
		"skirt_right_low": Vec64.rx(-(rr - FOLLOW * sr)),
		"cape_back": Vec64.rx(-CAPE_FOLLOW * minf(minf(sl, sr), 0.0)),
	}


## The cloth bone's own pivot: the hip point, or the knee point for a bone at the knee.
static func cloth_pivot(parts: Dictionary, bone: String) -> PackedFloat64Array:
	return knee_point(parts) if bone.ends_with("_low") else hip_point(parts)


static func cloth_parent(bone: String) -> String:
	return String(CLOTH_PARENT.get(bone, "pelvis"))


## t with the cloth bones added: each turned at its own point, carried by its parent.
static func with_cloth_bones(t: Dictionary, parts: Dictionary) -> Dictionary:
	var turns := cloth_turns(t)
	for bone in CLOTH_BONES:
		var r: PackedFloat64Array = turns[bone]
		var piv := cloth_pivot(parts, bone)
		var ap: PackedFloat64Array = t[cloth_parent(bone)][0]
		var tp: PackedFloat64Array = t[cloth_parent(bone)][1]
		t[bone] = [Vec64.matmul(ap, r), Vec64.add(Vec64.apply(ap, Vec64.sub(piv, Vec64.apply(r, piv))), tp)]
	return t
