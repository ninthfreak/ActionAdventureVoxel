@tool
class_name Animations
extends RefCounted

## Animation clips: poses over time. A pose is the game's own (runtime/poses.gd: part -> Euler angles in degrees, in
## Godot space). There are two kinds of clip, played the same way by name (clip, sample, RigAnimator):
##   - keyed here in code: the six below (names());
##   - kept as files, made from motion files on the editor's Animations tab (MotionClips; file_names()). A file's
##     clip has a key for every moment it was recorded at and blends between two keys by the short way round; all
##     else said here holds for it too.
## A keyed clip is a few key poses, evenly spaced over its length, and whether it loops:
##
##   {"label": shown in the editor, "length": seconds, "loop": bool, "travels": bool, "keys": [pose, ...]}
##
## Between its keys every angle moves on a smooth curve through them (uniform Catmull-Rom), so a clip has no corners
## where it passes a key. A looping clip runs from its last key back into its first; one that does not holds its last
## key once it is over. The figure does not move over the ground: a walk is a walk on the spot, and the game moves the
## node.
##
## Every key also says how the figure stands (GROUND, LowpolyPose "on the ground"): Vector3(share, foot, lift). On the
## ground (share 1) the whole figure is lowered or raised until the foot it stands on is on the ground, the node's
## origin: a crouch lowers the hips instead of lifting the feet. foot: -1 the left, 1 the right, 0 whichever is lower.
## lift: how far above the ground that foot is held, in the asset files' units (a run's flight). In the air (share 0)
## the figure hangs from its hips where it stands at rest, its legs free.
##
## A clip that travels (walk, run) knows how far one cycle carries the figure: cycle_distance (GameCharacter has it for
## its own body, in meters). The game moves the node; played at speed * length / cycle_distance times its own pace,
## the foot on the ground stays where it is. The speeds are the game's to choose.
##
## lowpoly/pose.py samples clips the same way (sample, travel), for the review pictures and lowpoly/check.py;
## tests/lowpoly_expected.json holds samples of every clip, and the distances, that the Godot tests hold this to.
##
## Hanging cloth needs nothing here: it follows cloth bones that the legs turn (LowpolyPose), so a clip moves it too.
##
## Each foot turns at its ankle (foot_L, foot_R; X+ lifts the toe). A foot's angle to the ground is its thigh's X plus
## its shin's plus its own (the pelvis does not tip in these clips), and the keys set it for what the foot is doing: a
## heel strike, flat under the weight, on the ball pushing off, the toe raised as the leg swings through so that it
## clears the ground.

const IDLE := "idle"
const WALK := "walk"
const RUN := "run"
const JUMP := "jump"
const FALL := "fall"
const LAND := "land"
const KEYED: Array[String] = [IDLE, WALK, RUN, JUMP, FALL, LAND]
## A gun going off: for RigAnimator.play_over only, over whatever the figure does. It does not take the chest and the
## head to a pose but adds a kick to the one they have ("adds"), and the arms ride on the chest, so that both hands stay
## on what they hold. Not among names(): alone it is nothing to play.
const RECOIL := "recoil"
## not a part: how a key stands on the ground (see above)
const GROUND := LowpolyPose.GROUND
## moments in one cycle that cycle_distance looks at (lowpoly/pose.py TRAVEL_STEPS)
const TRAVEL_STEPS := 120

static var _keyed := {}


## The clips keyed in code (lowpoly/ samples these; tests/lowpoly_expected.json holds them).
static func names() -> Array[String]:
	return KEYED.duplicate()


## The clips kept as files (MotionClips), by id.
static func file_names() -> Array[String]:
	var keyed := names() + [RECOIL]
	var out: Array[String] = []
	for id in MotionClips.names():
		if not (id in keyed):                        # a keyed clip's name is taken
			out.append(id)
	return out


## Every clip there is to play: the keyed ones, then the files'.
static func all_names() -> Array[String]:
	return names() + file_names()


static func display_name(name: String) -> String:
	var c := clip(name)
	return String(c.get("label", name))


## Whether a clip moves the figure over the ground (and so has a cycle_distance).
static func travels(name: String) -> bool:
	return bool(clip(name).get("travels", false))


## A clip by name ({} if there is none): a keyed one, else a file's (a file cannot take a keyed clip's name).
## The keyed ones are made once, and are not to be changed (read only).
static func clip(name: String) -> Dictionary:
	if not (name in KEYED or name == RECOIL):
		return MotionClips.clip(name)
	if not _keyed.has(name):
		var made := _keyed_clip(name)
		made.make_read_only()
		_keyed[name] = made
	return _keyed[name]


## What the body is doing in this clip ("" or one there is not: in this pose), as far as holding goes
## (CharacterRequest.stance): a clip that carries things high, sitting, or neither.
static func stance_of(name: String, pose: String) -> String:
	var c := clip(name)
	if c.is_empty():
		return HeldItemShape.SEATED if pose == Poses.SITTING else HeldItemShape.STANDING
	return HeldItemShape.HIGH if bool(c.get("high", false)) else HeldItemShape.STANDING


static func _keyed_clip(name: String) -> Dictionary:
	match name:
		IDLE:
			# Standing, breathing: the chest leans back a little and settles, the arms ease out and in.
			return {"label": "Idle", "length": 3.0, "loop": true, "travels": false, "keys": [
				on_ground({"upper_arm_L": Vector3(0, 0, -3), "upper_arm_R": Vector3(0, 0, 3),
					"forearm_L": Vector3(6, 0, 0), "forearm_R": Vector3(6, 0, 0)}),
				on_ground({"chest": Vector3(1.5, 0, 0), "head": Vector3(-1.5, 0, 0),
					"upper_arm_L": Vector3(0, 0, -5), "upper_arm_R": Vector3(0, 0, 5),
					"forearm_L": Vector3(9, 0, 0), "forearm_R": Vector3(9, 0, 0)}),
			]}
		WALK:
			# Two steps: the left foot reaches forward (contact), passes under (the right leg swings through, its knee
			# bent), then the same mirrored. Each arm swings with the opposite leg; the chest turns a little against
			# the hips and the head turns back to face ahead. At contact the figure is on whichever foot is lower
			# (the front heel or the back foot's toe); by passing its weight is on the front foot. On the ground the
			# front foot lands on its heel (toe up 5 degrees) and the back one is on its ball (heel up 14); at passing
			# both feet are level. A toe raised further (15 at contact, 6 passing) came through the front of a robe or
			# a long dress as the foot swung forward under it (by up to 0.29 units, lowpoly/check.py).
			var contact := on_ground({
				"thigh_L": Vector3(24, 0, 0), "shin_L": Vector3(-6, 0, 0), "foot_L": Vector3(-13, 0, 0),
				"thigh_R": Vector3(-18, 0, 0), "shin_R": Vector3(-24, 0, 0), "foot_R": Vector3(28, 0, 0),
				"upper_arm_L": Vector3(-16, 0, -3), "forearm_L": Vector3(12, 0, 0),
				"upper_arm_R": Vector3(18, 0, 3), "forearm_R": Vector3(24, 0, 0),
				"chest": Vector3(0, -5, 0), "head": Vector3(0, 4, 0),
			})
			var passing := on_ground({
				"thigh_L": Vector3(-2, 0, 0), "shin_L": Vector3(-4, 0, 0), "foot_L": Vector3(6, 0, 0),
				"thigh_R": Vector3(10, 0, 0), "shin_R": Vector3(-44, 0, 0), "foot_R": Vector3(34, 0, 0),
				"upper_arm_L": Vector3(0, 0, -3), "forearm_L": Vector3(14, 0, 0),
				"upper_arm_R": Vector3(2, 0, 3), "forearm_R": Vector3(16, 0, 0),
			}, -1.0)
			return {"label": "Walk", "length": 1.0, "loop": true, "travels": true,
				"keys": [contact, passing, mirror(contact), mirror(passing)]}
		RUN:
			# Two strides: the left foot lands ahead (contact), takes the weight with its knee bent (down), pushes off
			# behind (push), then both feet are off the ground (flight, held up a little); then the same mirrored.
			# The arms are bent and swing with the opposite leg; the chest leans forward and turns with the arm
			# that is forward, the head turning back to face ahead.
			# No lower leg reaches more than 55 degrees back of straight down (thigh + shin >= -55): a heel kicked
			# higher, toward the seat, comes through a skirt's back or a cape (they follow the legs by bones,
			# lowpoly/pose.py cloth_turns, and are not pushed by a heel). With the heel that low, the leg coming
			# through instead drives its knee forward early (already 35 degrees at contact).
			# The foot it runs on stays as the shin carries it (on the ball through the stride, 31 degrees at down,
			# pushing off at 45): a foot kept flat there made its corner on the ground speed up and slow down, and the
			# foot slid three times as far. The foot coming through has its toe raised instead, most as the other foot
			# lands (to 10 degrees down, from 55), so that it clears the ground: further than an ankle bends (45
			# degrees past square to the shin, where a real one goes about 25), because the heel is held low.
			var contact := on_ground({
				"thigh_L": Vector3(19, 0, 0), "shin_L": Vector3(-25, 0, 0),
				"thigh_R": Vector3(35, 0, 0), "shin_R": Vector3(-90, 0, 0), "foot_R": Vector3(45, 0, 0),
				"upper_arm_L": Vector3(-30, 0, -4), "forearm_L": Vector3(75, 0, 0),
				"upper_arm_R": Vector3(40, 0, 4), "forearm_R": Vector3(85, 0, 0),
				"chest": Vector3(-12, 8, 0), "head": Vector3(8, -6, 0),
			}, -1.0)
			var down := on_ground({
				"thigh_L": Vector3(7, 0, 0), "shin_L": Vector3(-38, 0, 0),
				"thigh_R": Vector3(45, 0, 0), "shin_R": Vector3(-100, 0, 0), "foot_R": Vector3(30, 0, 0),
				"upper_arm_L": Vector3(-5, 0, -4), "forearm_L": Vector3(80, 0, 0),
				"upper_arm_R": Vector3(10, 0, 4), "forearm_R": Vector3(85, 0, 0),
				"chest": Vector3(-14, 2, 0), "head": Vector3(9, -2, 0),
			}, -1.0)
			var push := on_ground({
				"thigh_L": Vector3(-25, 0, 0), "shin_L": Vector3(-20, 0, 0),
				"thigh_R": Vector3(55, 0, 0), "shin_R": Vector3(-80, 0, 0), "foot_R": Vector3(20, 0, 0),
				"upper_arm_L": Vector3(35, 0, -4), "forearm_L": Vector3(85, 0, 0),
				"upper_arm_R": Vector3(-30, 0, 4), "forearm_R": Vector3(75, 0, 0),
				"chest": Vector3(-12, -8, 0), "head": Vector3(8, 6, 0),
			}, -1.0)
			var flight := on_ground({
				"thigh_L": Vector3(-30, 0, 0), "shin_L": Vector3(-25, 0, 0),
				"thigh_R": Vector3(48, 0, 0), "shin_R": Vector3(-39, 0, 0),
				"upper_arm_L": Vector3(40, 0, -4), "forearm_L": Vector3(80, 0, 0),
				"upper_arm_R": Vector3(-35, 0, 4), "forearm_R": Vector3(75, 0, 0),
				"chest": Vector3(-12, -8, 0), "head": Vector3(8, 6, 0),
			}, 0.0, 1.2)
			return {"label": "Run", "length": 0.7, "loop": true, "travels": true,
				"keys": [contact, down, push, flight, mirror(contact), mirror(down), mirror(push), mirror(flight)]}
		JUMP:
			# The takeoff, from the moment the game sends the figure up: the left leg pushes off the ground, the right
			# knee drives up and the arms swing up (push); then in the air the legs draw up under the figure and the
			# arms open out (rise, tuck). It holds its last pose until the game plays fall. The foot driving up has its
			# toe raised; the one that pushed off points as it leaves the ground.
			return {"label": "Jump", "length": 0.4, "loop": false, "travels": false, "keys": [
				on_ground({
					"thigh_L": Vector3(-8, 0, 0), "shin_L": Vector3(-8, 0, 0),
					"thigh_R": Vector3(35, 0, 0), "shin_R": Vector3(-55, 0, 0), "foot_R": Vector3(10, 0, 0),
					"upper_arm_L": Vector3(10, 0, -6), "forearm_L": Vector3(25, 0, 0),
					"upper_arm_R": Vector3(5, 0, 6), "forearm_R": Vector3(25, 0, 0),
					"chest": Vector3(3, 0, 0),
				}),
				in_air({
					"thigh_L": Vector3(-5, 0, 0), "shin_L": Vector3(-35, 0, 0), "foot_L": Vector3(-10, 0, 0),
					"thigh_R": Vector3(55, 0, 0), "shin_R": Vector3(-75, 0, 0),
					"upper_arm_L": Vector3(100, 0, -10), "forearm_L": Vector3(25, 0, 0),
					"upper_arm_R": Vector3(95, 0, 10), "forearm_R": Vector3(25, 0, 0),
					"head": Vector3(4, 0, 0),
				}),
				in_air({
					"thigh_L": Vector3(25, 0, 0), "shin_L": Vector3(-55, 0, 0),
					"thigh_R": Vector3(50, 0, 0), "shin_R": Vector3(-70, 0, 0),
					"upper_arm_L": Vector3(90, 0, -20), "forearm_L": Vector3(30, 0, 0),
					"upper_arm_R": Vector3(85, 0, 20), "forearm_R": Vector3(30, 0, 0),
					"chest": Vector3(-2, 0, 0), "head": Vector3(2, 0, 0),
				}),
				in_air({
					"thigh_L": Vector3(30, 0, 0), "shin_L": Vector3(-60, 0, 0),
					"thigh_R": Vector3(40, 0, 0), "shin_R": Vector3(-55, 0, 0),
					"upper_arm_L": Vector3(60, 0, -45), "forearm_L": Vector3(28, 0, 0),
					"upper_arm_R": Vector3(55, 0, 45), "forearm_R": Vector3(25, 0, 0),
					"chest": Vector3(-3, 0, 0), "head": Vector3(-2, 0, 0),
				}),
			]}
		FALL:
			# In the air, coming down: the arms up and out for balance, the legs reaching, the knees taking turns.
			var reach := in_air({
				"thigh_L": Vector3(30, 0, 0), "shin_L": Vector3(-45, 0, 0),
				"thigh_R": Vector3(8, 0, 0), "shin_R": Vector3(-25, 0, 0),
				"upper_arm_L": Vector3(20, 0, -105), "forearm_L": Vector3(30, 0, 0),
				"upper_arm_R": Vector3(10, 0, 95), "forearm_R": Vector3(20, 0, 0),
				"chest": Vector3(4, 3, 0), "head": Vector3(-6, 0, 0),
			})
			return {"label": "Fall", "length": 0.8, "loop": true, "travels": false, "keys": [reach, mirror(reach)]}
		LAND:
			# Touching down on both feet (touch), the knees bending and the chest leaning in to take it (absorb),
			# then straightening (recover, settle). Short: the game then blends into idle, walk or run. It touches down
			# on the balls of the feet, then the heels come down and the feet stay flat through the crouch (the legs
			# bent alike there, so that both feet are down).
			return {"label": "Land", "length": 0.4, "loop": false, "travels": false, "keys": [
				on_ground({
					"thigh_L": Vector3(18, 0, 0), "shin_L": Vector3(-22, 0, 0),
					"thigh_R": Vector3(12, 0, 0), "shin_R": Vector3(-18, 0, 0),
					"upper_arm_L": Vector3(25, 0, -75), "forearm_L": Vector3(25, 0, 0),
					"upper_arm_R": Vector3(25, 0, 75), "forearm_R": Vector3(25, 0, 0),
					"chest": Vector3(-4, 0, 0),
				}),
				on_ground({
					"thigh_L": Vector3(60, 0, 0), "shin_L": Vector3(-78, 0, 0), "foot_L": Vector3(18, 0, 0),
					"thigh_R": Vector3(60, 0, 0), "shin_R": Vector3(-78, 0, 0), "foot_R": Vector3(18, 0, 0),
					"upper_arm_L": Vector3(35, 0, -20), "forearm_L": Vector3(35, 0, 0),
					"upper_arm_R": Vector3(35, 0, 20), "forearm_R": Vector3(35, 0, 0),
					"chest": Vector3(-28, 0, 0), "head": Vector3(22, 0, 0),
				}),
				on_ground({
					"thigh_L": Vector3(34, 0, 0), "shin_L": Vector3(-47, 0, 0), "foot_L": Vector3(13, 0, 0),
					"thigh_R": Vector3(34, 0, 0), "shin_R": Vector3(-47, 0, 0), "foot_R": Vector3(13, 0, 0),
					"upper_arm_L": Vector3(15, 0, -10), "forearm_L": Vector3(20, 0, 0),
					"upper_arm_R": Vector3(15, 0, 10), "forearm_R": Vector3(20, 0, 0),
					"chest": Vector3(-14, 0, 0), "head": Vector3(10, 0, 0),
				}),
				on_ground({
					"thigh_L": Vector3(8, 0, 0), "shin_L": Vector3(-12, 0, 0), "foot_L": Vector3(4, 0, 0),
					"thigh_R": Vector3(6, 0, 0), "shin_R": Vector3(-10, 0, 0), "foot_R": Vector3(4, 0, 0),
					"upper_arm_L": Vector3(0, 0, -4), "forearm_L": Vector3(8, 0, 0),
					"upper_arm_R": Vector3(0, 0, 4), "forearm_R": Vector3(8, 0, 0),
					"chest": Vector3(-3, 0, 0), "head": Vector3(2, 0, 0),
				}),
			]}
		RECOIL:
			return {"label": "Recoil", "length": 0.3, "loop": false, "travels": false, "adds": true, "keys": [
				on_ground({}),
				on_ground({"chest": Vector3(6, 0, 0), "head": Vector3(-3, 0, 0)}),
				on_ground({"chest": Vector3(4, 0, 0), "head": Vector3(-2.5, 0, 0)}),
				on_ground({"chest": Vector3(2, 0, 0), "head": Vector3(-1.5, 0, 0)}),
				on_ground({"chest": Vector3(0.6, 0, 0), "head": Vector3(-0.5, 0, 0)}),
				on_ground({}),
			]}
	return {}


## A key on the ground: the pose with how it stands (GROUND). foot: -1 the left, 1 the right, 0 whichever is lower;
## lift: how far above the ground that foot is held, in the asset files' units.
static func on_ground(pose: Dictionary, foot: float = 0.0, lift: float = 0.0, share: float = 1.0) -> Dictionary:
	var out := pose.duplicate()
	out[GROUND] = Vector3(share, foot, lift)
	return out


## A key in the air: the figure hangs from its hips where it stands at rest.
static func in_air(pose: Dictionary) -> Dictionary:
	return on_ground(pose, 0.0, 0.0, 0.0)


## The same pose for the other side: left and right swapped, and every turn about Y and Z the other way (a turn about
## X, forward or back, is the same on either side). How it stands names the other foot and keeps its share and lift.
static func mirror(pose: Dictionary) -> Dictionary:
	var out := {}
	for part in pose.keys():
		var name := String(part)
		var other := name
		if name.ends_with("_L"):
			other = name.trim_suffix("_L") + "_R"
		elif name.ends_with("_R"):
			other = name.trim_suffix("_R") + "_L"
		var v: Vector3 = pose[part]
		out[other] = Vector3(v.x, -v.y, v.z) if name == GROUND else Vector3(v.x, -v.y, -v.z)
	return out


## How far one cycle of a clip that travels carries a figure, in meters (0 for a clip that does not travel): through the
## cycle, whenever the clip stands on one foot (share at least half, that foot at least half, lifted less than half a
## unit), how far the corner of that foot lowest to the ground moves back by the next moment; the average of that, over
## the cycle. lowpoly/pose.py travel, step for step. The figure's own legs set it: a short body's is shorter.
## A keyed clip goes straight ahead, and this is how far. A file's clip may go any way over the ground (a sidestep):
## this is how far, and cycle_travel says which way.
static func cycle_distance(which: Variant, figure: LowpolyFigure) -> float:
	var c: Dictionary = clip(String(which)) if which is String else which
	return distance_of(c, cycle_travel(c, figure))


## cycle_distance, of what cycle_travel gives for the clip.
static func distance_of(c: Dictionary, v: PackedFloat64Array) -> float:
	return sqrt(v[0] * v[0] + v[1] * v[1]) if c.has("turns") else v[1]


## The same, as [to the figure's left, forward] in meters ([0, 0] for a clip that does not travel).
static func cycle_travel(which: Variant, figure: LowpolyFigure) -> PackedFloat64Array:
	var none := PackedFloat64Array([0.0, 0.0])
	var c: Dictionary = clip(String(which)) if which is String else which
	if c.is_empty() or not bool(c.get("travels", false)) or figure == null:
		return none
	var the_feet := LowpolyPose.feet(figure)
	if not (the_feet.has(LowpolyPose.FEET[0]) and the_feet.has(LowpolyPose.FEET[1])):
		return none
	var n := (the_feet[LowpolyPose.FEET[0]] as PackedFloat64Array).size() / 3
	var length := float(c["length"])
	var poses: Array = []
	var at: Array = []
	for k in TRAVEL_STEPS + 1:
		var pose := sample(c, k * length / TRAVEL_STEPS)
		poses.append(pose)
		var t := LowpolyPose.stand(LowpolyPose.transforms(pose, figure.parts, figure.head_scale), pose, the_feet)
		at.append(LowpolyPose.foot_points(t, the_feet))
	var back := 0.0
	var across := 0.0
	var moments := 0
	for k in TRAVEL_STEPS:
		var how := LowpolyPose.standing(poses[k])
		if how.x < 0.5 or absf(how.y) < 0.5 or how.z > 0.5:
			continue
		var a: PackedFloat64Array = at[k]
		var b: PackedFloat64Array = at[k + 1]
		var first := 0 if how.y < 0.0 else n
		var low := first
		for i in range(first, first + n):
			if a[3 * i + 2] < a[3 * low + 2]:
				low = i
		back += b[3 * low + 1] - a[3 * low + 1]             # +y is back: the figure faces -y
		across += b[3 * low] - a[3 * low]                   # +x is the figure's left
		moments += 1
	if moments == 0:
		return none
	# the ground passes back under the figure, and to its right as it goes left
	return PackedFloat64Array([-across / moments * TRAVEL_STEPS * FigureAxes.UNIT, back / moments * TRAVEL_STEPS * FigureAxes.UNIT])


## The pose a clip (or a clip's name) gives this many seconds in. A looping clip wraps; one that does not holds its
## first key before its start and its last after its end.
static func sample(which: Variant, seconds: float) -> Dictionary:
	var c: Dictionary = clip(String(which)) if which is String else which
	if c.is_empty():
		return {}
	if c.has("turns"):                               # a file's clip
		return MotionClips.sample(c, seconds)
	var keys: Array = c["keys"]
	var n := keys.size()
	if n == 1:
		return (keys[0] as Dictionary).duplicate()
	var loop := bool(c["loop"])
	var length := float(c["length"])
	var share := seconds / length
	share = fposmod(share, 1.0) if loop else clampf(share, 0.0, 1.0)
	var spans := n if loop else n - 1                # a looping clip has a span from its last key back to its first
	var at := share * spans
	var i := mini(int(floor(at)), spans - 1)
	var u := at - i
	var key := func(k: int) -> Dictionary:
		return keys[posmod(k, n)] if loop else keys[clampi(k, 0, n - 1)]
	var p0: Dictionary = key.call(i - 1)
	var p1: Dictionary = key.call(i)
	var p2: Dictionary = key.call(i + 1)
	var p3: Dictionary = key.call(i + 2)
	var parts := {}
	for p in [p0, p1, p2, p3]:
		for part in p.keys():
			parts[part] = true
	var out := {}
	for part in parts.keys():
		var a: Vector3 = p0.get(part, Vector3.ZERO)
		var b: Vector3 = p1.get(part, Vector3.ZERO)
		var d: Vector3 = p2.get(part, Vector3.ZERO)
		var e: Vector3 = p3.get(part, Vector3.ZERO)
		out[part] = 0.5 * (2.0 * b + (d - a) * u + (2.0 * a - 5.0 * b + 4.0 * d - e) * u * u
			+ (3.0 * b - a - 3.0 * d + e) * u * u * u)
	return out
