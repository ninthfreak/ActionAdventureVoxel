@tool
class_name Portrait
extends RefCounted

## A painted portrait of a character (owner, 2026-12; SPEC.md section 7.13): any character the game can build, a saved
## one by its id or a person of an archetype by its number, drawn in a pose a few values set, and painted over: one
## 256 by 256 picture, hung in the world as a block's material (a picture panel; GameFile.keep_portrait).
##
##   var picture: Image = await Portrait.paint(game_file, {"character": "baron"}, Portrait.stock("Formal"))
##   var picture: Image = await Portrait.paint(game_file, {"archetype": "soldier", "number": 12}, values)
##
## Nothing about the person is chosen again: the figure is the real one, built by GameCharacter. It is drawn in a
## window of its own off screen (a SubViewport under the scene tree's root), then painted: smoothed in patches the
## way paint lies (a Kuwahara filter), its colors pulled toward the pigments a painter of this world has (PIGMENTS:
## iron-oxide reds and browns, lead white, ultramarine, chrome yellow, cobalt blue; no cadmium and no vermilion, so a
## bright red comes out brick), its outline loosened a little by the brush (FRAY), on a canvas's grain. It is drawn
## at twice the size and halved, and the frame is painted round it. The same inputs give the same picture on one
## machine; another graphics card can differ in the last shade.
##
## It needs a renderer: in a game run with --headless (no graphics) paint() returns null. It makes no shape, so it
## has no Python twin; the arm poses are a rule of their own here (pose_of), not poses of runtime/poses.gd.
##
## The values (a Dictionary, as clean() makes it; the game file keeps them by name):
##   framing     head (head and shoulders), bust, half (half length)
##   turn        -2 to 2: the body turned that many steps of TURN_STEP degrees (+ toward the viewer's right)
##   head_turn   -1 to 1: the head turned a step more (or back), HEAD_TURN degrees
##   head_tilt   -1 to 1: the head tipped toward a shoulder, HEAD_TILT degrees (+ toward the viewer's left)
##   eyes        head (where the head points) or viewer
##   hands       sides, chest (the right hand on the chest), folded, hip (the left hand on the hip), holding (the
##               right hand holds `item` before the chest). The hands are not seen at head and shoulders, where the
##               value is kept but changes nothing (the editor grays it). (The brief had them at half length alone, but
##               its own Formal pose is a bust with a hand on the chest, which a bust shows.)
##   item        a held item's id, for hands "holding" ("" = what the character holds in the right hand, if anything)
##   seated      true: the legs of the Sitting pose
##   lids, mouth an expression (EyeLids, Mouths); "" = the character's own
##   light       left or right: where the light comes from, seen from the viewer
##   frame       none, wood (plain wood) or gilt (carved gilt), in frame_color (one of the 64), painted into the picture
##   background  plain, gradient (soft) or drape (cloth hanging in folds), in background_color (one of the 64)
##   variation   0 or more: a number that nudges the angles by a degree or two (0: none); the same number, the same
##               nudge

const SIZE := 256                       ## the picture, square: a block's worth (a larger one is this a block)
const INNER := 512                      ## the painting is drawn at twice its size, then halved
## The shapes a portrait is painted in, blocks across by blocks up (PortraitBoard: placed blocks joined): one block,
## two tall, two by two. Every portrait kept is painted in all three.
const SHAPES: Array[String] = ["1x1", "1x2", "2x2"]
const SHAPE_LABELS := {"1x1": "One block", "1x2": "Two tall", "2x2": "Two by two"}
## How wide the frame is painted, in the picture's pixels: the picture panel's raised edge is as wide
## (BlockShape "picture_panel": 3/32 of a block).
const BORDER := 24
## The eyes' places painted for a board that is haunted (PortraitBoard.haunted: the eyes follow the player), as
## CharacterRequest.look turns them, in eye rows: from looking the farthest toward the viewer's left to the farthest
## toward the right, a quarter row (about 5 degrees) apart. A board shows the nearest, fading quickly to the next
## halfway between (a slow fade showed two irises).
const EYE_LOOKS: Array[float] = [-1.5, -1.25, -1.0, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, 1.0, 1.25, 1.5]
## Degrees of turn an eye row stands for (eye_look).
const EYE_ROW := 22.0
## The pixels round the eyes' differences kept with them.
const EYE_MARGIN := 3
## How far the brush loosens the figure's outline (owner, 2026-12, of the looks tried: "B with just a hint of C";
## 0.15 chosen).
const FRAY := 0.15
const TURN_STEP := 15.0
const HEAD_TURN := 15.0
const HEAD_TILT := 8.0
## The most the variation nudges an angle, in degrees.
const NUDGE := 2.0

const FRAMINGS: Array[String] = ["head", "bust", "half"]
const FRAMING_LABELS := {"head": "Head & shoulders", "bust": "Bust", "half": "Half length"}
## How far below the head the picture reaches, as a share of the way from the head down to the hips.
const FRAMING_REACH := {"head": 0.35, "bust": 0.62, "half": 1.3}
const HANDS: Array[String] = ["sides", "chest", "folded", "hip", "holding"]
const HAND_LABELS := {"sides": "At sides", "chest": "On chest", "folded": "Folded", "hip": "On hip",
	"holding": "Holding"}
const EYES: Array[String] = ["head", "viewer"]
const EYE_LABELS := {"head": "Where the head points", "viewer": "At the viewer"}
const LIGHTS: Array[String] = ["left", "right"]
const FRAMES: Array[String] = ["none", "wood", "gilt"]
const FRAME_LABELS := {"none": "None", "wood": "Plain wood", "gilt": "Carved gilt"}
const BACKGROUNDS: Array[String] = ["plain", "gradient", "drape"]
const BACKGROUND_LABELS := {"plain": "Plain", "gradient": "Soft gradient", "drape": "Draped cloth"}

const DEFAULTS := {"framing": "bust", "turn": 1, "head_turn": 0, "head_tilt": 0, "eyes": "head", "hands": "sides",
	"item": "", "seated": false, "lids": "", "mouth": "", "light": "left", "frame": "wood",
	"frame_color": "olive 1", "background": "gradient", "background_color": "blue 2", "variation": 0}

## The stock poses: a start, every value still the person's to change after.
const STOCK_ORDER: Array[String] = ["Formal", "Seated", "Commander"]
const STOCK := {
	"Formal": {"framing": "bust", "turn": 1, "hands": "chest"},
	"Seated": {"framing": "half", "seated": true, "hands": "folded"},
	"Commander": {"framing": "half", "turn": -1, "hands": "hip", "eyes": "viewer"},
}

## The 64 colors a painter of this world has: every one but the cadmium reds, oranges and yellows, vermilion, and the
## hot pinks, purples, teals and greens no earth or mineral gives (red 3 and 4, flame 1 to 4, pink 2 to 4, purple 4
## and 5, teal 4 and 5, green 4 and 5, olive 4). Flame 5, the chrome yellow, stays.
const NOT_PIGMENTS: Array[String] = ["red 3", "red 4", "flame 1", "flame 2", "flame 3", "flame 4", "pink 2",
	"pink 3", "pink 4", "purple 4", "purple 5", "teal 4", "teal 5", "green 4", "green 5", "olive 4"]
## How far the colors are pulled toward the nearest pigments (their hue and strength; the lightness is kept).
const PULL := 0.6

const SHADER := preload("res://runtime/portrait_paint.gdshader")

## How far the last pose_of left each hand from its place ("L", "R") and each elbow from where a person's would be
## ("elbow_L", "elbow_R"), in the asset files' units: what the checks hold to.
static var missed := {}


# ---------------------------------------------------------------------------------------------- the values ---

static func defaults() -> Dictionary:
	return DEFAULTS.duplicate()


## A stock pose's values, over the defaults (an unknown name: the defaults).
static func stock(name: String) -> Dictionary:
	var out := defaults()
	out.merge(STOCK.get(name, {}), true)
	return out


## Values as they can be used: every one there, each one of its choices (a value missing or not one of them: the
## default).
static func clean(raw: Dictionary) -> Dictionary:
	var out := defaults()
	for key in ["framing", "eyes", "hands", "light", "frame", "background"]:
		var choices: Array = {"framing": FRAMINGS, "eyes": EYES, "hands": HANDS, "light": LIGHTS, "frame": FRAMES,
			"background": BACKGROUNDS}[key]
		if raw.has(key) and String(raw[key]) in choices:
			out[key] = String(raw[key])
	out["turn"] = clampi(int(raw.get("turn", out["turn"])), -2, 2)
	out["head_turn"] = clampi(int(raw.get("head_turn", 0)), -1, 1)
	out["head_tilt"] = clampi(int(raw.get("head_tilt", 0)), -1, 1)
	out["variation"] = maxi(0, int(raw.get("variation", 0)))
	out["seated"] = bool(raw.get("seated", false))
	out["item"] = String(raw.get("item", ""))
	out["lids"] = String(raw.get("lids", "")) if EyeLids.has_state(String(raw.get("lids", ""))) else ""
	out["mouth"] = String(raw.get("mouth", "")) if Mouths.has_state(String(raw.get("mouth", ""))) else ""
	for key in ["frame_color", "background_color"]:
		if GameColors.has(String(raw.get(key, ""))):
			out[key] = String(raw[key])
	return out


## Whether the hands are seen (and so whether `hands` and `item` change anything): at a bust and half length.
static func hands_shown(values: Dictionary) -> bool:
	return String(values.get("framing", "")) != "head"


## Who is painted, as kept: {"character": id} or {"archetype": id, "number": n}.
static func who_character(character_id: String) -> Dictionary:
	return {"character": character_id}


static func who_rolled(archetype_id: String, number: int) -> Dictionary:
	return {"archetype": archetype_id, "number": number}


static func clean_who(raw: Dictionary) -> Dictionary:
	if not String(raw.get("character", "")).is_empty():
		return who_character(String(raw["character"]))
	if not String(raw.get("archetype", "")).is_empty():
		return who_rolled(String(raw["archetype"]), int(raw.get("number", 0)))
	return {}


## Who, in words: "baron" or "soldier number 12".
static func who_said(who: Dictionary) -> String:
	if who.has("character"):
		return String(who["character"])
	if who.has("archetype"):
		return "%s number %d" % [who["archetype"], int(who.get("number", 0))]
	return "nobody"


## What is wrong with painting this person from this game file, or "".
static func why_not(game: GameFile, who: Dictionary) -> String:
	if game == null:
		return "no game file"
	if who.has("character"):
		return "" if game.character(String(who["character"])) != null else "no character '%s' in the game file" % who["character"]
	if who.has("archetype"):
		return "" if game.archetype(String(who["archetype"])) != null else "no archetype '%s' in the game file" % who["archetype"]
	return "nobody is chosen"


## The pigments' colors (PIGMENTS), as the shader takes them.
static func pigments() -> Array[String]:
	var out: Array[String] = []
	for name in GameColors.names():
		if not (name in NOT_PIGMENTS):
			out.append(name)
	return out


# ------------------------------------------------------------------------------------------------ the pose ---

## The angles a variation nudges, by name, each between -NUDGE and NUDGE degrees; all 0 for variation 0.
static func nudges(variation: int) -> Dictionary:
	var out := {"body": 0.0, "head_turn": 0.0, "head_tilt": 0.0, "lean": 0.0, "arm_L": 0.0, "arm_R": 0.0}
	if variation <= 0:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("portrait %d" % variation)
	for key in ["body", "head_turn", "head_tilt", "lean", "arm_L", "arm_R"]:
		out[key] = snappedf(rng.randf_range(-NUDGE, NUDGE), 0.01)
	return out


## How far the whole figure is turned about its upright, in degrees (Godot's y; + toward the viewer's right).
static func body_turn(values: Dictionary) -> float:
	return TURN_STEP * int(values["turn"]) + float(nudges(int(values["variation"]))["body"])


## The pose to draw a character's figure in, for these values (clean()): part -> Euler degrees, as runtime/poses.gd
## writes them. The legs are the Sitting pose's when seated; the arms are put where `hands` says by one rule for every
## body (_hands: the hand at a place found on this figure's own surface, the elbow where a person's would be).
static func pose_of(fig: LowpolyFigure, values: Dictionary) -> Dictionary:
	var nudge := nudges(int(values["variation"]))
	var pose := {}
	if bool(values["seated"]):
		var sit := Poses.get_pose(Poses.SITTING)
		for part in ["thigh_L", "thigh_R", "shin_L", "shin_R"]:
			pose[part] = sit[part]
	pose["chest"] = Vector3(-3.0 + float(nudge["lean"]), 0, 0)
	pose["head"] = Vector3(0, HEAD_TURN * int(values["head_turn"]) + float(nudge["head_turn"]),
		-HEAD_TILT * int(values["head_tilt"]) + float(nudge["head_tilt"]))
	pose["upper_arm_L"] = Vector3(0, 0, -4)
	pose["upper_arm_R"] = Vector3(0, 0, 4)
	missed = {}
	if fig != null and hands_shown(values):
		_hands(fig, pose, String(values["hands"]))
	for side in ["L", "R"]:
		var key: String = "upper_arm_" + side
		pose[key] = (pose[key] as Vector3) + Vector3(float(nudge["arm_" + side]), 0, 0)
	return pose


## How far the eyes are turned (CharacterRequest.look) for these values: none, unless they look at the viewer, when
## they are turned back against the head's turn, a row for every EYE_ROW degrees, a row and a half at most.
static func eye_look(values: Dictionary) -> float:
	if String(values["eyes"]) != "viewer":
		return 0.0
	return look_toward(face_turn(values), 0.0)


## How far the face is turned, as seen (degrees, + toward the viewer's right): the body's turn and the head's.
static func face_turn(values: Dictionary) -> float:
	return body_turn(values) + HEAD_TURN * int(values["head_turn"])


## The eyes' turn (CharacterRequest.look, + toward the viewer's right) for a face turned `face` degrees to look toward
## something `toward` degrees off the picture's straight ahead (both + toward the viewer's right), as far as eyes turn
## (EYE_LOOKS' ends). (Until 2026-12 the sign was the other way, and eyes "at the viewer" looked away from them.)
static func look_toward(face: float, toward: float) -> float:
	return clampf((toward - face) / EYE_ROW, EYE_LOOKS[0], EYE_LOOKS[EYE_LOOKS.size() - 1])


# A place on the figure: x the character's left, y its back (the front at -y), z up, in the asset files' units (24 a
# meter), with the figure in the pose so far (its legs and chest).

## Put the arms where `hands` says: each hand at a place on this figure's own surface, its elbow where a person's
## would be (out, and a little back or forward), solved for this figure's arms (_reach).
static func _hands(fig: LowpolyFigure, pose: Dictionary, hands: String) -> void:
	if hands == "sides":
		return
	var t := LowpolyPose.transforms(pose, fig.parts, fig.head_scale)
	var torso := _posed(fig, t, ["chest", "pelvis"])
	var thighs := _posed(fig, t, ["thigh_L", "thigh_R"])
	var hip := _at(t, fig, "pelvis")
	var shoulder_r := _at(t, fig, "upper_arm_R")
	var shoulder_l := _at(t, fig, "upper_arm_L")
	var top := (shoulder_r.z + shoulder_l.z) * 0.5
	var span := top - hip.z
	var wide := absf(shoulder_l.x - shoulder_r.x)
	var cx := hip.x                                  # the body's middle, across
	match hands:
		"chest":
			# the right hand flat on the left of the chest, over the heart
			var z := top - 0.3 * span
			var x := cx + 0.1 * wide
			var y := _front(torso, z, x - 0.12 * wide, x + 0.12 * wide) - 0.55
			_reach(fig, pose, "R", Vector3(x, y, z), Vector3(-0.9, -0.25, -1.0))
		"folded":
			# one hand over the other, before the waist or in the lap
			var z := hip.z + 0.3 * span
			var y := _front(torso, z, cx - 0.15 * wide, cx + 0.15 * wide) - 0.8
			if pose.has("thigh_L"):
				var lap := _top(thighs, cx - 0.3 * wide, cx + 0.3 * wide, y - 6.0, y + 1.0)
				z = maxf(lap + 0.9, hip.z - 0.5)
				y = _front(torso, z + 1.0, cx - 0.15 * wide, cx + 0.15 * wide) - 2.2
			_reach(fig, pose, "L", Vector3(cx + 0.06 * wide, y + 0.3, z), Vector3(1.0, 0.25, -1.0))
			_reach(fig, pose, "R", Vector3(cx - 0.04 * wide, y - 0.5, z + 0.35), Vector3(-1.0, 0.25, -1.0))
		"hip":
			# the left hand on the hip, the elbow out to the side and back
			var z := hip.z + 0.22 * span
			var x := _side(torso, z) + 0.45
			var y := _middle(torso, z, cx) + 0.4
			_reach(fig, pose, "L", Vector3(x, y, z), Vector3(1.0, 0.45, -0.35))
		"holding":
			# the right forearm up before the body, the hand holding the item
			var z := hip.z + 0.5 * span
			var y := _front(torso, z, cx - 0.3 * wide, cx + 0.1 * wide) - 3.5
			_reach(fig, pose, "R", Vector3(cx - 0.18 * wide, y, z), Vector3(-0.5, 0.3, -1.0))


## Where a part's joint is in the pose.
static func _at(t: Dictionary, fig: LowpolyFigure, part: String) -> Vector3:
	var m: Array = t[part]
	var piv: PackedFloat64Array = (fig.parts[part] as Dictionary)["pivot64"]
	return Vec64.to_vector3(Vec64.add(Vec64.apply(m[0], piv), m[1]))


## The corners of the figure's shown polygons of these parts, in the pose.
static func _posed(fig: LowpolyFigure, t: Dictionary, parts: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var seen := {}
	for p in fig.polygons:
		if bool(p["hidden"]) or not (String(p["part"]) in parts):
			continue
		for k in p["corners"]:
			if seen.has(k):
				continue
			seen[k] = true
			out.append(Vec64.to_vector3(LowpolyPose.bend(t, fig.point64(k), fig.weights[k])))
	return out


## The front of the body at height z, between x0 and x1 (its least y there).
static func _front(pts: PackedVector3Array, z: float, x0: float, x1: float) -> float:
	var best := INF
	for band in [1.0, 2.0, 4.0]:
		for p in pts:
			if absf(p.z - z) <= band and p.x >= x0 and p.x <= x1:
				best = minf(best, p.y)
		if best < INF:
			return best
	return -4.0


## The body's left side at height z (its most x there).
static func _side(pts: PackedVector3Array, z: float) -> float:
	var best := -INF
	for p in pts:
		if absf(p.z - z) <= 1.0:
			best = maxf(best, p.x)
	return best if best > -INF else 4.0


## The middle of the body's depth at height z, at its left side (left of cx).
static func _middle(pts: PackedVector3Array, z: float, cx: float) -> float:
	var lo := INF
	var hi := -INF
	for p in pts:
		if absf(p.z - z) <= 1.0 and p.x > cx:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
	return 0.5 * (lo + hi) if lo < INF else 0.0


## The top of the thighs between x0 and x1 and between y0 and y1.
static func _top(pts: PackedVector3Array, x0: float, x1: float, y0: float, y1: float) -> float:
	var best := -INF
	for p in pts:
		if p.x >= x0 and p.x <= x1 and p.y >= y0 and p.y <= y1:
			best = maxf(best, p.z)
	return best if best > -INF else 0.0


## The middle of a hand at rest: the corners that follow it most.
static func _hand_middle(fig: LowpolyFigure, side: String) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for k in fig.weights.size():
		if float((fig.weights[k] as Dictionary).get("hand_" + side, 0.0)) >= 0.5:
			sum += fig.points[k]
			n += 1
	if n == 0:
		return Vec64.to_vector3((fig.parts["hand_" + side] as Dictionary)["pivot64"])
	return sum / n


## Turn one arm so that its hand's middle is at `goal` and its elbow where a person's would be: on the side of the
## line from shoulder to hand that `out` points to. The elbow's place comes from the arm's two lengths; the upper
## arm's turn that puts the elbow there, with the elbow bending toward the hand, is worked out exactly and written as
## the pose's angles (runtime/poses.gd); a few small steps then take up what the shoulder's shrug moves.
static func _reach(fig: LowpolyFigure, pose: Dictionary, side: String, goal: Vector3, out: Vector3) -> void:
	var upper := "upper_arm_" + side
	var fore := "forearm_" + side
	var hand := "hand_" + side
	var middle := Vec64.of(_hand_middle(fig, side))
	var piv_u := Vec64.to_vector3((fig.parts[upper] as Dictionary)["pivot64"])
	var piv_f := Vec64.to_vector3((fig.parts[fore] as Dictionary)["pivot64"])
	var d0 := (piv_f - piv_u).normalized()               # the upper arm at rest
	var d1 := (Vec64.to_vector3(middle) - piv_f).normalized()   # the forearm at rest, to the hand's middle
	var a := (piv_f - piv_u).length()
	var b := (Vec64.to_vector3(middle) - piv_f).length()
	var h0 := (Vector3.RIGHT - d0 * d0.x).normalized()    # the elbow's hinge at rest: across
	var f0 := Basis(d0, h0, d0.cross(h0))
	var elbow := Vector3.ZERO
	for _pass in 3:
		var t := LowpolyPose.transforms(pose, fig.parts, fig.head_scale)
		var s := _at(t, fig, upper)
		var to := goal - s
		var d := clampf(to.length(), absf(a - b) + 0.01, a + b - 0.01)
		var u := to.normalized()
		var along := (a * a - b * b + d * d) / (2.0 * d)
		var w := (out - u * out.dot(u)).normalized()
		elbow = s + u * along + w * sqrt(maxf(0.0, a * a - along * along))
		var du := (elbow - s).normalized()
		var df := (goal - elbow).normalized()
		var hd := -du.cross(df)
		if hd.length() < 1e-4:
			hd = Vector3.RIGHT
		hd = (hd - du * hd.dot(du)).normalized()
		var world := Basis(du, hd, du.cross(hd)) * f0.inverse()
		var chest := _basis(t["chest"][0])
		var r := chest.inverse() * world                 # the upper arm's own turn under the chest
		# r = Rz(turn) Rx(-forward) Ry(side), as LowpolyPose.limb_turn has it (rows: r[row][column])
		var m := _rows(r)
		var bx := asin(clampf(m[2][1], -1.0, 1.0))
		var cz := atan2(-m[2][0], m[2][2])
		var az := atan2(-m[0][1], m[1][1])
		pose[upper] = Vector3(-rad_to_deg(bx), rad_to_deg(az), rad_to_deg(cz))
		# the elbow: the forearm turned about the hinge from where it is at rest to the hand
		var local := world.inverse() * df
		var bend := rad_to_deg(atan2(d1.z, d1.y) - atan2(local.z, local.y))
		pose[fore] = Vector3(wrapf(bend, -180.0, 180.0), 0, 0)
	# small steps take up the rest (the shrug moves the shoulder as the arm rises)
	var x := [(pose[upper] as Vector3).x, (pose[upper] as Vector3).y, (pose[upper] as Vector3).z, (pose[fore] as Vector3).x]
	var cost := func(q: Array) -> float:
		pose[upper] = Vector3(q[0], q[1], q[2])
		pose[fore] = Vector3(q[3], 0, 0)
		var tt := LowpolyPose.transforms(pose, fig.parts, fig.head_scale)
		var e := _at(tt, fig, fore)
		var h := Vec64.to_vector3(Vec64.add(Vec64.apply(tt[hand][0], middle), tt[hand][1]))
		return (e - elbow).length_squared() + 2.0 * (h - goal).length_squared()
	var best: float = cost.call(x)
	var step := 2.0
	while step >= 0.125:
		var better := false
		for i in 4:
			for dir in [1.0, -1.0]:
				var q: Array = x.duplicate()
				q[i] = float(q[i]) + dir * step
				var c: float = cost.call(q)
				if c < best:
					best = c
					x = q
					better = true
		if not better:
			step *= 0.5
	pose[upper] = Vector3(snappedf(x[0], 0.01), snappedf(x[1], 0.01), snappedf(x[2], 0.01))
	pose[fore] = Vector3(snappedf(x[3], 0.01), 0, 0)
	pose[hand] = Vector3.ZERO
	var t1 := LowpolyPose.transforms(pose, fig.parts, fig.head_scale)
	missed[side] = (Vec64.to_vector3(Vec64.add(Vec64.apply(t1[hand][0], middle), t1[hand][1])) - goal).length()
	missed["elbow_" + side] = (_at(t1, fig, fore) - elbow).length()


## A Vec64 turn (rows) as a Basis.
static func _basis(m: PackedFloat64Array) -> Basis:
	return Basis(Vector3(m[0], m[3], m[6]), Vector3(m[1], m[4], m[7]), Vector3(m[2], m[5], m[8]))


## A Basis's rows: r[row][column].
static func _rows(b: Basis) -> Array:
	return [[b.x.x, b.y.x, b.z.x], [b.x.y, b.y.y, b.z.y], [b.x.z, b.y.z, b.z.z]]


# ------------------------------------------------------------------------------------------ the painting ---

## Whether pictures can be painted here: a renderer is running (not --headless).
static func can_paint() -> bool:
	return DisplayServer.get_name() != "headless"


## Blocks across and up of a shape ("1x2": 1 across, 2 up); an unknown one is one block.
static func blocks_of(shape: String) -> Vector2i:
	match shape:
		"1x2": return Vector2i(1, 2)
		"2x2": return Vector2i(2, 2)
	return Vector2i(1, 1)


## Paint a portrait: the person (who: who_character or who_rolled) from this game file, in these values (clean() is
## applied), in a shape (SHAPES). Returns the picture, SIZE pixels a block (256 square; 256 by 512 two tall; 512
## square two by two), or null when nobody can be built or nothing can be drawn here (can_paint). It takes a few
## frames: await it.
##
## A larger shape is the same painting on a larger canvas: two by two is one block's framing at twice the pixels (the
## brush the same size on the wall, so finer for the person); two tall keeps one block's width of the person and
## shows twice as far down (at half length, the whole figure). The frame is the same width on the wall (BORDER a
## block's worth), round the whole picture.
static func paint(game: GameFile, who: Dictionary, raw_values: Dictionary, shape: String = "1x1") -> Image:
	var values := clean(raw_values)
	if not why_not(game, who).is_empty() or not can_paint():
		return null
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var blocks := blocks_of(shape)
	var figures: Array = await _figure(tree, game, who, values, blocks)
	if figures.is_empty():
		return null
	var painted: Image = await _paint(tree, figures[0], values)
	return framed(painted, String(values["frame"]), GameColors.color(String(values["frame_color"])), blocks * SIZE)


## paint(), and the eyes painted at each of EYE_LOOKS for a haunted board, from the same figure in the same framing:
## {"picture": as paint's, "eyes": the patch of the picture round the eyes at each look, side by side (EYE_LOOKS'
## order), "rect": where the patch lies in the picture (Rect2i), "face": face_turn}; {} where paint gives null. Only
## the patch is kept, as only the eyes change (about 75 by 35 pixels on one block's picture).
static func paint_haunted(game: GameFile, who: Dictionary, raw_values: Dictionary, shape: String = "1x1") -> Dictionary:
	var values := clean(raw_values)
	if not why_not(game, who).is_empty() or not can_paint():
		return {}
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {}
	var blocks := blocks_of(shape)
	var figures: Array = await _figure(tree, game, who, values, blocks, EYE_LOOKS)
	if figures.size() != EYE_LOOKS.size() + 1:
		return {}
	var color := GameColors.color(String(values["frame_color"]))
	var pictures: Array[Image] = []
	for fig in figures:
		var painted: Image = await _paint(tree, fig, values)
		pictures.append(framed(painted, String(values["frame"]), color, blocks * SIZE))
	var picture := pictures[0]
	var rect := Rect2i()
	for k in range(1, pictures.size()):
		var changed := _changed(picture, pictures[k])
		if changed.has_area():
			rect = changed if not rect.has_area() else rect.merge(changed)
	if not rect.has_area():
		rect = Rect2i(0, 0, 1, 1)                        # no eyes to be seen
	rect = rect.grow(EYE_MARGIN).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
	var strip := Image.create(rect.size.x * EYE_LOOKS.size(), rect.size.y, false, Image.FORMAT_RGBA8)
	for k in EYE_LOOKS.size():
		strip.blit_rect(pictures[k + 1], rect, Vector2i(rect.size.x * k, 0))
	return {"picture": picture, "eyes": strip, "rect": rect, "face": face_turn(values)}


## The smallest rectangle holding every pixel where two pictures of a size differ. Rows that are the same are passed
## over whole (only the eyes' rows differ).
static func _changed(a: Image, b: Image) -> Rect2i:
	var lo := Vector2i(a.get_width(), a.get_height())
	var hi := Vector2i(-1, -1)
	var da := a.get_data()
	var db := b.get_data()
	var row := a.get_width() * 4
	for y in a.get_height():
		var at := y * row
		if da.slice(at, at + row) == db.slice(at, at + row):
			continue
		var x := 0
		while da[at + x * 4] == db[at + x * 4] and da[at + x * 4 + 1] == db[at + x * 4 + 1] \
				and da[at + x * 4 + 2] == db[at + x * 4 + 2] and da[at + x * 4 + 3] == db[at + x * 4 + 3]:
			x += 1
		var last := a.get_width() - 1
		while da[at + last * 4] == db[at + last * 4] and da[at + last * 4 + 1] == db[at + last * 4 + 1] \
				and da[at + last * 4 + 2] == db[at + last * 4 + 2] and da[at + last * 4 + 3] == db[at + last * 4 + 3]:
			last -= 1
		lo = Vector2i(mini(lo.x, x), mini(lo.y, y))
		hi = Vector2i(maxi(hi.x, last), maxi(hi.y, y))
	return Rect2i(lo, hi - lo + Vector2i.ONE) if hi.x >= 0 else Rect2i()


## paint() in every shape: shape -> picture (none if it could not be painted).
static func paint_all(game: GameFile, who: Dictionary, values: Dictionary) -> Dictionary:
	var out := {}
	for shape in SHAPES:
		var img: Image = await paint(game, who, values, shape)
		if img == null:
			return {}
		out[shape] = img
	return out


## paint(), as a texture.
static func paint_texture(game: GameFile, who: Dictionary, values: Dictionary) -> ImageTexture:
	var img: Image = await paint(game, who, values)
	return ImageTexture.create_from_image(img) if img != null else null


## The figure alone, on nothing, INNER a block, framed by its own joints: [the figure], and with `looks` the figure
## again with its eyes turned each of those ways (CharacterRequest.look), in the same framing; [] if nobody is built.
static func _figure(tree: SceneTree, game: GameFile, who: Dictionary, values: Dictionary,
		blocks: Vector2i = Vector2i.ONE, looks: Array = []) -> Array:
	var v := SubViewport.new()
	v.size = blocks * INNER
	v.own_world_3d = true
	v.transparent_bg = true
	v.msaa_3d = Viewport.MSAA_4X
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(v)
	var light_x := 1.0 if String(values["light"]) == "left" else -1.0
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.85)
	env.ambient_light_energy = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	v.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_energy = 1.55
	key.shadow_enabled = true
	key.light_color = Color(1.0, 0.95, 0.88)
	v.add_child(key)
	key.look_at_from_position(Vector3(2.2 * light_x, 2.4, -2.0), Vector3(0, 1, 0), Vector3.UP)
	var fill := DirectionalLight3D.new()
	fill.light_energy = 0.25
	fill.light_color = Color(0.8, 0.85, 1.0)
	v.add_child(fill)
	fill.look_at_from_position(Vector3(-2.0 * light_x, 1.0, -2.0), Vector3(0, 1, 0), Vector3.UP)
	var c := GameCharacter.new()
	c.world_light = false                            # the painting has a light of its own
	c.blinks = false
	v.add_child(c)
	var built := c.setup(game, String(who["character"])) if who.has("character") \
		else c.setup_rolled(game, String(who["archetype"]), int(who.get("number", 0)))
	if not built:
		v.queue_free()
		return []
	var holds := ""
	if String(values["hands"]) == "holding" and hands_shown(values):
		holds = String(values["item"]) if not String(values["item"]).is_empty() else c.held_in(RegionMap.SIDE_RIGHT)
	for side in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT]:
		if not c.held_in(side).is_empty():
			c.release(side)
	if not holds.is_empty() and game.item(holds) != null and game.item(holds).is_held():
		c.hold(holds, RegionMap.SIDE_RIGHT)
	c.set_expression(String(values["lids"]) if not String(values["lids"]).is_empty() else c.definition.lids,
		String(values["mouth"]) if not String(values["mouth"]).is_empty() else c.definition.mouth)
	c.set_look(eye_look(values))
	_put_pose(c, values)
	c.rotation_degrees.y = body_turn(values)
	await RenderingServer.frame_post_draw
	var sk: Skeleton3D = c.rig.skeleton
	var head := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("head"))).origin
	var pelvis := (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("pelvis"))).origin
	var head_rest := (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("head"))).origin
	var mesh_top := head_rest.y
	var mesh_bottom := pelvis.y
	for n in c.rig.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var box := mi.global_transform * mi.get_aabb()
		mesh_top = maxf(mesh_top, box.end.y)
		mesh_bottom = minf(mesh_bottom, box.position.y)
	var top := head.y + (mesh_top - head_rest.y) + 0.06
	var bottom := head.y - (head.y - pelvis.y) * float(FRAMING_REACH[String(values["framing"])])
	if blocks.y > blocks.x:
		# taller than wide: the same width, further down, but no further than the feet (the whole figure then, a
		# little narrower)
		bottom = maxf(top - (top - bottom) * float(blocks.y) / float(blocks.x), mesh_bottom - 0.04)
	var cam := Camera3D.new()
	cam.fov = 18
	v.add_child(cam)
	cam.current = true
	var mid := Vector3(head.x * 0.6 + pelvis.x * 0.4, (top + bottom) / 2.0, 0)
	var dist := (top - bottom) / 2.0 / tan(deg_to_rad(cam.fov / 2.0))
	cam.look_at_from_position(mid + Vector3(0, 0.05, -dist), mid, Vector3.UP)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out: Array[Image] = [v.get_texture().get_image()]
	for look in looks:
		c.set_look(float(look))                           # dressed again: the pose put back on it
		_put_pose(c, values)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		out.append(v.get_texture().get_image())
	v.queue_free()
	return out


## Its pose on the figure. The arms are the portrait's: a pistol is not kept at the waist (HeldItemShape.at_ready), where a
## picture would not show it.
static func _put_pose(c: GameCharacter, values: Dictionary) -> void:
	var it := c.game_file.item(c.held_in(RegionMap.SIDE_RIGHT))
	if it != null and HeldItemShape.way_of(it, false, false) == HeldItemShape.READY:
		c.rig.figure.held_pose = {}
	c.rig.apply_pose_values(pose_of(c.rig.figure, values))


## The painted pass over the figure and its background, the figure's size.
static func _paint(tree: SceneTree, fig: Image, values: Dictionary) -> Image:
	var v := SubViewport.new()
	v.size = fig.get_size()
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(v)
	var rect := TextureRect.new()
	rect.texture = ImageTexture.create_from_image(fig)
	rect.size = Vector2(fig.get_size())
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var bg := GameColors.color(String(values["background_color"]))
	m.set_shader_parameter("figure", rect.texture)
	m.set_shader_parameter("fray", FRAY)
	m.set_shader_parameter("bg_mode", BACKGROUNDS.find(String(values["background"])))
	m.set_shader_parameter("bg_color", Vector3(bg.r, bg.g, bg.b))
	m.set_shader_parameter("light_x", 1.0 if String(values["light"]) == "left" else -1.0)
	m.set_shader_parameter("pull", PULL)
	var pig := PackedVector3Array()
	for name in pigments():
		var c := GameColors.color(name)
		pig.append(Vector3(c.r, c.g, c.b))
	var count := pig.size()
	while pig.size() < 64:
		pig.append(Vector3.ZERO)
	m.set_shader_parameter("pigments", pig)
	m.set_shader_parameter("pigment_count", count)
	rect.material = m
	v.add_child(rect)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := v.get_texture().get_image()
	v.queue_free()
	return img


## The painting (any size) brought down to fit inside the frame, and the frame painted round it: `size` (SIZE square
## by default). The frame is BORDER pixels wide (none: the painting fills the picture); its top and left catch the
## light, its bottom and right are in shade, and it throws a thin shadow on the painting.
static func framed(painted: Image, style: String, color: Color, size: Vector2i = Vector2i(SIZE, SIZE)) -> Image:
	var border := 0 if style == "none" else BORDER
	var inner := size - Vector2i(2, 2) * border
	var pic := painted.duplicate() as Image
	pic.convert(Image.FORMAT_RGBA8)
	pic.resize(inner.x, inner.y, Image.INTERPOLATE_LANCZOS)
	var out := _frame(style, color, size).duplicate() as Image
	out.blit_rect(pic, Rect2i(Vector2i.ZERO, inner), Vector2i(border, border))
	return out


## The frame alone, black inside, kept for the last few styles, colors and sizes asked for: the frame does not
## depend on the painting, and Keep frames 14 pictures of each shape.
static var _frames := {}
static func _frame(style: String, color: Color, size: Vector2i) -> Image:
	var key := [style, color, size]
	if _frames.has(key):
		return _frames[key]
	if _frames.size() >= 6:
		_frames.clear()
	var border := 0 if style == "none" else BORDER
	var out := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(Color.BLACK)
	var last_x := size.x - 1
	var last_y := size.y - 1
	for y in size.y:
		# only the molding is drawn: whole rows within the border, and the border's width at each side of the rest
		var xs: Array = range(size.x) if y < border or y > last_y - border \
				else range(border) + range(size.x - border, size.x)
		for x: int in xs:
			var d := mini(mini(x, y), mini(last_x - x, last_y - y))
			var t := float(d) / float(border)
			# which side's molding: the nearest edge (top and left catch the light; a corner's diagonal goes to the
			# top, or to the left against the bottom)
			var on_top_left := y == d or (x == d and x < y)
			var c := color * (1.18 if on_top_left else 0.72) * (0.85 + 0.3 * sin(t * PI))
			var across_top := y < border or y > last_y - border
			var along := float(x if across_top else y)
			if style == "wood":
				var across := float(y if across_top else x)
				c *= 0.9 + 0.12 * sin(across * 1.3 + sin(along * 0.05) * 3.0)
			else:
				# carved: beads along the middle of the molding, a raised inner lip, a dark outer edge
				if t > 0.35 and t < 0.65:
					c *= 0.8 + 0.45 * (0.5 + 0.5 * cos(along * 0.8))
				if t > 0.8:
					c *= 1.2
				if t < 0.12:
					c *= 0.7
			if d == border - 1:
				c *= 0.55
			out.set_pixel(x, y, Color(clampf(c.r, 0, 1), clampf(c.g, 0, 1), clampf(c.b, 0, 1)))
	_frames[key] = out
	return out
