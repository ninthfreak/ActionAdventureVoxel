@tool
class_name ClipBaker
extends RefCounted

## Animation clips (Animations: keyed in code, or a file's) worked out ahead as Godot Animations, for an AnimationTree
## to play on a LowpolyRig's skeleton (owner, 2026-12: "we need to use the native animation system"). Playing one is
## then all Godot's own code: no script runs while a character moves (RigAnimator).
##
## A clip is poses; what the skeleton takes also has the rules in it: the shoulder shrug, the cloth bones that follow
## the legs, and standing on the ground (LowpolyPose, which says them). Here each rule is worked out KEYS times a
## second, closer where a motion bends sharply, and kept as keys, steady between them:
##   - every turn (the parts', the clavicles', the cloth bones') is the same for every body: worked out once a clip,
##     for all characters (_turns). A figure holding an item in both hands holds it through every clip: those
##     parts are held still in its own copy (_with_held);
##   - how far the hips come down to stand on the ground, and how far a shrug moves each arm's joint, are the body's
##     (its legs, its soles, its shoulders): worked out for each figure (bake), quickly, with Godot's own transforms.
## Every clip has the same tracks, one key where nothing moves, so that a crossfade always has both sides.
##
## A clip also says its moments (RigAnimator.moment): one more track, of calls, which Godot makes as it plays past them.
## They are the ones in the clip ("moments": [[seconds, name], ...]) and its footsteps, worked out from this figure's
## feet (_footsteps).

const SKELETON := "Skeleton"          ## the skeleton's name under the rig, which the tracks' paths start with
## Keys a second to start from. A skirt's front changes legs in a moment, and at 30 a second a run's was up to 47 mm from
## the rules between two keys: where a bone turns more than SHARP degrees off the straight way past a key, the gaps on
## both sides of it are halved, up to HALVINGS times.
const KEYS := 30.0
const SHARP := 0.6
const HALVINGS := 4
const LEGS: Array[String] = ["pelvis", "thigh_L", "shin_L", "foot_L", "thigh_R", "shin_R", "foot_R"]
const ARMS: Array[String] = ["upper_arm_L", "upper_arm_R"]
## A foot coming down, as a moment's name: a foot is down under DOWN from the ground, and has stepped if it was RISEN since
## it was last down (meters; a foot that shifts in an idle comes 17 mm off). One that touches for less than STAYS seconds
## only brushes the ground.
const FOOTSTEPS := {"L": "foot_L", "R": "foot_R"}
const DOWN := 0.005
const RISEN := 0.018
const STAYS := 0.07
## What the call tracks call: LowpolyRig.on_moment. An over-clip's by another way to the same node, so that a filter can
## tell the two apart (RigAnimator).
const HEARS := ^"."
const HEARS_OVER := ^"Skeleton/.."
## The rig itself, which steps nearer a gun (gripping).
const ITSELF := ^"."

## clip id -> {"clip": the clip it was made from, "animation": the turns, "stands": [Vector3, ...], "legs": {part: [turn,
## ...]}, "clavicles": {side: [turn, ...]}}
static var _shared := {}


## A clip as an Animation for this figure on this rig. Null if there is no such clip.
static func bake(rig: LowpolyRig, id: String) -> Animation:
	var c := Animations.clip(id)
	if c.is_empty() or rig == null or rig.body_figure() == null:
		return null
	var made := _turns(id, c, rig.body_figure().held_pose)
	var out: Animation = (made["animation"] as Animation).duplicate()
	var stands: Array = made["stands"]
	var at: Array = made["at"]
	var legs := _legs(rig, made)
	var hips := _hips(rig, made, legs)
	_positions(out, "pelvis", at, hips)
	for part in ARMS:
		_positions(out, part, at, _shoulder(rig, part, made["clavicles"][part.right(1)]))
	_calls(out, HEARS, id, (c.get("moments", []) as Array) + _footsteps(rig, made, legs, hips))
	if out.loop_mode == Animation.LOOP_NONE:         # played backward it ends here, of which Godot says nothing
		var track := out.add_track(Animation.TYPE_METHOD)
		out.track_set_path(track, HEARS)
		out.track_insert_key(track, 0.0, {"method": &"on_start", "args": []})
	return out


## A clip to play over another on the upper body (RigAnimator.play_over), whose hips stay the other's: the turn of its own
## hips goes to its chest. Nothing is held in it: it moves the arms itself.
static func bake_over(rig: LowpolyRig, id: String) -> Animation:
	var c := Animations.clip(id)
	if c.is_empty() or rig == null or rig.body_figure() == null:
		return null
	var made := _turns(id, c, {})
	var out: Animation = (made["animation"] as Animation).duplicate()
	var at: Array = made["at"]
	for part in ARMS:
		_positions(out, part, at, _shoulder(rig, part, made["clavicles"][part.right(1)]))
	var chest := out.find_track(NodePath("%s:chest" % SKELETON), Animation.TYPE_ROTATION_3D)
	var turns: Array = []
	for k in at.size():
		turns.append((made["legs"]["pelvis"][k] as Quaternion) * out.rotation_track_interpolate(chest, at[k]))
	out.remove_track(chest)
	_rotations(out, "chest", at, turns)
	_calls(out, HEARS_OVER, id, c.get("moments", []))
	return out


## Work clips out ahead, so that nobody waits for one when it first plays (GameCharacter.prepare_clips).
static func prepare(ids: Array) -> void:
	for id: String in ids:
		var c := Animations.clip(id)
		if not c.is_empty():
			_turns(id, c, {})


## Forget what was worked out (a test's; a changed clip is noticed without it).
static func forget() -> void:
	_shared.clear()


## A pose held by a skeleton now, as an Animation of the same tracks as any clip's: what a crossfade starts from.
static func still(skeleton: Skeleton3D) -> Animation:
	var out := Animation.new()
	out.length = 1.0
	for bone in turned_bones():
		var i := skeleton.find_bone(bone)
		_rotations(out, bone, [0.0], [skeleton.get_bone_pose_rotation(i)])
	for bone in ["pelvis"] + ARMS:
		_positions(out, bone, [0.0], [skeleton.get_bone_pose_position(skeleton.find_bone(bone))])
	return out


## Some parts held in a pose, as an Animation: a gunner's hands on the gun at one of its tilts (RigAnimator.grip). It moves
## only them, and the whole figure `ahead` (its own units, straight ahead) from where it stands.
static func gripping(rig: LowpolyRig, pose: Dictionary, ahead: float) -> Animation:
	var out := Animation.new()
	out.length = 1.0
	for part: String in pose:
		_rotations(out, part, [0.0], [LowpolyRig.godot_basis(LowpolyPose.limb_turn(part, pose[part])).get_rotation_quaternion()])
	for part in ARMS:
		var clavicle := _clavicle(pose, part.right(1))
		_rotations(out, "clavicle_" + part.right(1), [0.0], [clavicle])
		_positions(out, part, [0.0], _shoulder(rig, part, [clavicle]))
	var track := out.add_track(Animation.TYPE_POSITION_3D)
	out.track_set_path(track, ITSELF)
	out.position_track_insert_key(track, 0.0, Vector3(0.0, 0.0, -ahead * FigureAxes.UNIT * rig.scale.z))
	return out


## The bones a clip turns: every part, and the cloth's. (A ponytail's and long hair's are the spring's.)
static func turned_bones() -> Array[String]:
	return LowpolyLibrary.PARTS + LowpolyPose.CLOTH_BONES


# -------------------------------------------------------------------------------------------- the same for all ---

static func _turns(id: String, c: Dictionary, held: Dictionary) -> Dictionary:
	var had: Dictionary = _shared.get(id, {})
	if had.is_empty() or not is_same(had["clip"], c):
		had = _work_out(c)
		_shared[id] = had
	return had if held.is_empty() else _with_held(had, held)


## What a clip's turns are for a figure that holds these parts still (LowpolyFigure.held_pose: the arms, and how the
## body stands behind them; never the legs, which the cloth follows).
static func _with_held(made: Dictionary, held: Dictionary) -> Dictionary:
	var out := made.duplicate()
	var animation: Animation = (made["animation"] as Animation).duplicate()
	out["animation"] = animation
	out["legs"] = (made["legs"] as Dictionary).duplicate()
	out["clavicles"] = (made["clavicles"] as Dictionary).duplicate()
	var still := func(bone: String, turn: Quaternion) -> void:
		var track := animation.find_track(NodePath("%s:%s" % [SKELETON, bone]), Animation.TYPE_ROTATION_3D)
		for k in range(animation.track_get_key_count(track) - 1, -1, -1):
			animation.track_remove_key(track, k)
		animation.rotation_track_insert_key(track, 0.0, turn)
	for part: String in held:
		if not (part in LowpolyLibrary.PARTS) or part.begins_with("clavicle_"):
			continue
		var turn := MotionClips.turn(held[part])
		still.call(part, turn)
		if part in LEGS:
			var all: Array = []
			all.resize((made["at"] as Array).size())
			all.fill(turn)
			out["legs"][part] = all
		if part in ARMS:
			var s := part.right(1)
			var rides := _clavicle(held, s)
			still.call("clavicle_" + s, rides)
			var all: Array = []
			all.resize((made["at"] as Array).size())
			all.fill(rides)
			out["clavicles"][s] = all
	return out


static func _work_out(c: Dictionary) -> Dictionary:
	var animation := Animation.new()
	animation.length = float(c["length"])
	animation.loop_mode = Animation.LOOP_LINEAR if bool(c["loop"]) else Animation.LOOP_NONE
	var at: Array = []
	var all: Array = []                              # at each key: [how it stands, {bone: its turn}]
	var n := maxi(2, int(ceil(animation.length * KEYS - 1e-6)) + 1)
	for k in n:
		at.append(k * animation.length / (n - 1))
		all.append(_moment(c, at[k]))
	if bool(c["loop"]):
		all[n - 1] = all[0]                          # a file's times can fall a hair short of its end
	for i in HALVINGS:
		if not _halve(c, at, all):
			break
	var turns := {}
	for bone in turned_bones():
		turns[bone] = all.map(func(moment: Array) -> Quaternion: return moment[1][bone])
		_rotations(animation, bone, at, turns[bone])
	var legs := {}
	for part in LEGS:
		legs[part] = turns[part]
	return {"clip": c, "animation": animation, "at": at, "legs": legs,
		"stands": all.map(func(moment: Array) -> Vector3: return moment[0]),
		"clavicles": {"L": turns["clavicle_L"], "R": turns["clavicle_R"]}}


## Put a key half way into the gaps beside every key that a bone turns sharply at. False if there is none.
static func _halve(c: Dictionary, at: Array, all: Array) -> bool:
	var gaps := {}
	for k in range(1, at.size() - 1):
		var share: float = (at[k] - at[k - 1]) / (at[k + 1] - at[k - 1])
		for bone in turned_bones():
			var before: Quaternion = all[k - 1][1][bone]
			if before.slerp(all[k + 1][1][bone], share).angle_to(all[k][1][bone]) > deg_to_rad(SHARP):
				gaps[k - 1] = true
				gaps[k] = true
				break
	for k in range(at.size() - 2, -1, -1):
		if gaps.has(k):
			var half: float = 0.5 * (at[k] + at[k + 1])
			at.insert(k + 1, half)
			all.insert(k + 1, _moment(c, half))
	return not gaps.is_empty()


static func _moment(c: Dictionary, seconds: float) -> Array:
	var pose := Animations.sample(c, seconds)
	var turns := {}
	for part in LowpolyLibrary.PARTS:
		if part.begins_with("clavicle_"):
			turns[part] = _clavicle(pose, part.right(1))
		else:
			turns[part] = MotionClips.turn(pose.get(part, Vector3.ZERO))
	var cloth := LowpolyPose.cloth_turns(_leg_turns(pose))
	for bone in LowpolyPose.CLOTH_BONES:
		turns[bone] = LowpolyRig.godot_basis(cloth[bone]).get_rotation_quaternion()
	return [LowpolyPose.standing(pose), turns]


static func _clavicle(pose: Dictionary, side: String) -> Quaternion:
	var arm := LowpolyPose.limb_turn("upper_arm_" + side, pose.get("upper_arm_" + side, Vector3.ZERO))
	return LowpolyRig.godot_basis(LowpolyPose.shrug_turn(arm, side)).get_rotation_quaternion()


## The legs' turns as LowpolyPose.cloth_turns asks for them, seen from the pelvis (it looks at nothing else).
static func _leg_turns(pose: Dictionary) -> Dictionary:
	var none := Vec64.v(0.0, 0.0, 0.0)
	var out := {"pelvis": [Vec64.identity(), none]}
	for s in ["L", "R"]:
		var thigh := LowpolyPose.limb_turn("thigh_" + s, pose.get("thigh_" + s, Vector3.ZERO))
		out["thigh_" + s] = [thigh, none]
		out["shin_" + s] = [Vec64.matmul(thigh, LowpolyPose.limb_turn("shin_" + s, pose.get("shin_" + s, Vector3.ZERO))), none]
	return out


# -------------------------------------------------------------------------------------------------- the body's ---

## The feet at every key, the hips where they are at rest (meters, y up): {"ground": how low the soles are at rest,
## "low": {side: [the sole's lowest, ...]}, "at": {side: [the ankle, ...]}}.
static func _legs(rig: LowpolyRig, made: Dictionary) -> Dictionary:
	var rest := {}                                   # each leg part's step from its parent
	for part in LEGS:
		rest[part] = rig.rest_origin(part)
	var soles := {}                                  # each foot's corners from its own joint, and the lowest at rest
	var ground := INF
	for s in ["L", "R"]:
		var joint: Vector3 = rest["pelvis"] + rest["thigh_" + s] + rest["shin_" + s] + rest["foot_" + s]
		var corners := rig.sole_corners("foot_" + s)
		ground = minf(ground, _lowest(corners))
		soles[s] = Transform3D(Basis(), -joint) * corners
	var legs: Dictionary = made["legs"]
	var out := {"ground": ground, "low": {"L": [], "R": []}, "at": {"L": [], "R": []}}
	for k in (made["at"] as Array).size():
		var hips := Transform3D(Basis(legs["pelvis"][k] as Quaternion), rest["pelvis"])
		for s in ["L", "R"]:
			var t := hips
			for part in ["thigh_" + s, "shin_" + s, "foot_" + s]:
				t = t * Transform3D(Basis(legs[part][k] as Quaternion), rest[part])
			out["low"][s].append(_lowest(t * (soles[s] as PackedVector3Array)))
			out["at"][s].append(t.origin)
	return out


## Where the hips are at every key: LowpolyPose.drop, with Godot's transforms (meters, y up).
static func _hips(rig: LowpolyRig, made: Dictionary, legs: Dictionary) -> Array:
	var ground: float = legs["ground"]
	var stands: Array = made["stands"]
	var out: Array = []
	for k in stands.size():
		var how: Vector3 = stands[k]
		var down := -how.z * FigureAxes.UNIT
		if how.x > 0.0 and ground < INF:
			var left: float = legs["low"]["L"][k]
			var right: float = legs["low"]["R"][k]
			var lower := minf(left, right)
			down += how.x * (lower + absf(how.y) * ((left if how.y < 0.0 else right) - lower) - ground)
		out.append(rig.rest_origin("pelvis") - Vector3(0.0, down, 0.0))
	return out


## When each foot comes down: [[seconds, FOOTSTEPS' name], ...]. In a clip that travels, a step is a foot gone as far
## ahead as it goes, and down (_strides): a heavy body's foot hardly leaves the ground as it swings through. In any
## other, it is a foot that was up and is down again (_put_down). Travels, here: both feet swing half a leg's length or
## more (a walk's do two thirds; an idle that wanders a little is called a clip that travels too, and a third is its most).
static func _footsteps(rig: LowpolyRig, made: Dictionary, legs: Dictionary, hips: Array) -> Array:
	var out: Array = []
	if float(legs["ground"]) == INF:
		return out
	var at: Array = made["at"]
	var on_ground: Array = (made["stands"] as Array).map(func(how: Vector3) -> bool: return how.x >= 0.5)
	var loops := (made["animation"] as Animation).loop_mode != Animation.LOOP_NONE
	var high := {"L": [], "R": []}                   # each foot over the ground, at every key
	var ahead := Vector3.ZERO                        # which way it goes: on the ground, the feet go the other way
	for s: String in FOOTSTEPS:
		for k in at.size():
			high[s].append(float(legs["low"][s][k]) - float(legs["ground"]) + (hips[k] as Vector3).y
				- rig.rest_origin("pelvis").y)
			if k > 0 and on_ground[k] and high[s][k] < DOWN and high[s][k - 1] < DOWN:
				ahead -= (legs["at"][s][k] - legs["at"][s][k - 1]) * Vector3(1, 0, 1)
	var strides := loops and bool((made["clip"] as Dictionary).get("travels", false))
	var leg := rig.rest_origin("shin_L").length() + rig.rest_origin("foot_L").length()
	var far := {}                                    # how far ahead each foot is, at every key
	for s: String in FOOTSTEPS:
		far[s] = legs["at"][s].map(func(p: Vector3) -> float: return p.dot(ahead.normalized()))
		strides = strides and far[s].max() - far[s].min() >= 0.5 * leg
	for s: String in FOOTSTEPS:
		var times := _strides(far[s], high[s], at) if strides else _put_down(high[s], on_ground, at, loops)
		for seconds: float in times:
			out.append([seconds, FOOTSTEPS[s]])
	return out


## The steps of one foot in a looping clip that travels. far: how far ahead it is at every key. A swing that is less than
## half the longest is no step of its own (a foot that wavers).
static func _strides(far: Array, high: Array, at: Array) -> Array:
	var out: Array = []
	var spans := at.size() - 1
	var enough: float = 0.5 * (far.max() - far.min())
	var swings := false
	var turn := 0                                    # the farthest of this swing, or the farthest back of this stance
	for step in range(1, 2 * spans + 1):             # twice round: the first says how it comes to its start
		var k := step % spans
		if swings == (far[k] > far[turn]):
			turn = k
		elif absf(far[k] - far[turn]) > enough:
			if swings and step > spans:
				var lands := turn                    # a run's foot is still in the air then
				while high[lands] >= DOWN and lands != k:
					lands = (lands + 1) % spans
				out.append(at[lands])
			swings = not swings
			turn = k
	return out


## The times one foot is put down in any other clip.
static func _put_down(high: Array, on_ground: Array, at: Array, loops: bool) -> Array:
	var out: Array = []
	var spans := at.size() - 1
	var risen := false
	for step in spans * (2 if loops else 1):
		var k := step % spans
		if high[k] > RISEN:
			risen = true
		if risen and on_ground[k + 1] and high[k + 1] < DOWN and not _lifts(high, at, k + 1, loops):
			risen = false
			if step >= spans or not loops:
				out.append(at[k + 1])
	return out


## Whether a foot that is down at a key is up again within STAYS seconds: it only brushed the ground.
static func _lifts(high: Array, at: Array, from: int, loops: bool) -> bool:
	var spans := at.size() - 1
	var gone := 0.0
	var k := from
	while gone < STAYS:
		if k == spans:
			if not loops:
				return false
			k = 0
		gone += at[k + 1] - at[k]
		k += 1
		if high[k] > RISEN:
			return true
	return false


static func _lowest(points: PackedVector3Array) -> float:
	var low := INF
	for p in points:
		low = minf(low, p.y)
	return low


## Where an arm's joint is under the chest at every key: it rides on its clavicle (LowpolyPose.shrug_offset).
static func _shoulder(rig: LowpolyRig, part: String, clavicles: Array) -> Array:
	var from := rig.rest_origin("clavicle_" + part.right(1))
	var arm := rig.rest_origin(part)
	var out: Array = []
	for turn in clavicles:
		out.append((turn as Quaternion) * (arm - from) + from)
	return out


# -------------------------------------------------------------------------------------------------- the tracks ---

static func _rotations(into: Animation, bone: String, at: Array, turns: Array) -> void:
	var track := into.add_track(Animation.TYPE_ROTATION_3D)
	into.track_set_path(track, NodePath("%s:%s" % [SKELETON, bone]))
	var first: Quaternion = turns[0]
	var moves := turns.any(func(q: Quaternion) -> bool: return not q.is_equal_approx(first))
	for k in (turns.size() if moves else 1):
		into.rotation_track_insert_key(track, at[k], turns[k])


static func _positions(into: Animation, bone: String, at: Array, places: Array) -> void:
	var track := into.add_track(Animation.TYPE_POSITION_3D)
	into.track_set_path(track, NodePath("%s:%s" % [SKELETON, bone]))
	var first: Vector3 = places[0]
	var moves := places.any(func(p: Vector3) -> bool: return not p.is_equal_approx(first))
	for k in (places.size() if moves else 1):
		into.position_track_insert_key(track, at[k], places[k])


## A clip's moments, each a call of LowpolyRig.on_moment(name, clip). A track holds one call at a time, and a hit can come
## with a foot: the second goes a thousandth of a second beside the first. One at the very start goes a thousandth in:
## Godot passes over a call at 0 when the clip starts from a pose.
static func _calls(into: Animation, to: NodePath, clip: String, moments: Array) -> void:
	if moments.is_empty():
		return
	var track := into.add_track(Animation.TYPE_METHOD)
	into.track_set_path(track, to)
	for m: Array in moments:
		var at := clampf(float(m[0]), minf(0.001, into.length), into.length)
		var beside := 0.001 if at < 0.5 * into.length else -0.001
		while into.track_find_key(track, at, Animation.FIND_MODE_APPROX) >= 0:
			at += beside
		into.track_insert_key(track, at, {"method": &"on_moment", "args": [String(m[1]), clip]})


## What a clip worked out says as it plays: [[seconds, name], ...], its footsteps and its own.
static func moments_of(a: Animation) -> Array:
	var out: Array = []
	for track in (a.get_track_count() if a != null else 0):
		if a.track_get_type(track) == Animation.TYPE_METHOD:
			for k in a.track_get_key_count(track):
				if a.method_track_get_name(track, k) == &"on_moment":
					out.append([a.track_get_key_time(track, k), a.method_track_get_params(track, k)[0]])
	return out
