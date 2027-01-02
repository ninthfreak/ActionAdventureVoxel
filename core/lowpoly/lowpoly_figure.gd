@tool
class_name LowpolyFigure
extends RefCounted

## A low-poly character put together: its corners, the parts each corner follows, and its polygons.
##
## This is what the game and the editor draw and pose (runtime/lowpoly_rig.gd). It is built once per change of
## body, head or clothing; posing never rebuilds it. make() puts a bare body and head together in a skin color;
## LowpolyAssembler dresses it and draws its face, by the rules lowpoly/dress.py and its neighbors hold in Python.
##
## Units and axes are the asset files' (LowpolyLibrary): x across, y depth (the figure faces -y), z up.

var body_id := ""
var head_shape := ""
## the kind of ear on the head (LowpolyLibrary.Head.ear_kinds)
var ears := ""
## how much bigger than its files it is drawn: the character's scale (LowpolyAssembler.scale_of). Every corner,
## pivot and length here stays as the files have it; the rig draws the whole figure this much bigger, evenly.
var scale := 1.0
## how big the head is drawn, about its pivot: the body's (LowpolyLibrary.Body.head_scale; 0.9, and 0.81 on the
## child). The head and all that follows it are made here at full size; the rig and LowpolyPose draw them smaller.
var head_scale := 1.0
## every corner, in the asset files' units
var points := PackedVector3Array()
## the same corners in full precision (x, y, z of each in turn): what dressing, special shapes and cloth work from,
## so that they agree with lowpoly/ (Vec64). `points` is these rounded to single precision, for drawing.
var points64 := PackedFloat64Array()
## per corner: {part: share}; a ponytail's corners follow its bones (LowpolyDrawn.TAIL_BONES)
var weights: Array = []
## a ponytail's bones: where the first turns, where the second turns, where the tail ends (x, y, z of each, asset
## units); empty with no ponytail. For the game's spring (LowpolyRig).
var tail := PackedFloat64Array()
## the same for shoulder-length or long hair's bones (LowpolyHair.HANG_BONES), which follow the chest: where the first
## turns, where the second turns, where the hair ends; empty with no such hair.
var hang := PackedFloat64Array()
## {corners: PackedInt32Array (into points), color: Color, region: String, part: String, piece: String,
##  hidden: bool, by: String (the worn item that made it, "" for bare skin), at: String (on a head: "ring",
##  "crown", "base" or "ear"; "" elsewhere), hard: bool (made by a hard item: drawn flat, LowpolyAssembler._mark_hard;
##  absent on the face)}; a hem also has hem: true. The face's polygons are piece "face",
##  with role (white, iris, pupil, line, lid, brow or mouth) and unlit: true for those drawn in their own color.
##  A full-face mask's front pieces under a painted texture also have uv: PackedVector2Array, where in the picture
##  each corner is (LowpolyMask.picture_at); they are drawn in their color with `mask_picture` over it.
var polygons: Array = []
## the painted texture on the figure's full-face mask (MaskPaint), {} with none
var mask_picture: Dictionary = {}
## the symbols on what is worn (ClothSymbols.put): where each is, its picture and its paint. A polygon one falls on has
## symbol: its number here, and symbol_at: PackedVector2Array, where in the picture each corner is
var symbols: Array = []
## what is sewn on what is worn (ClothDetails.put): each garment's closing, pockets and their paints. A polygon they can
## fall on has detail: its number here, and detail_at: PackedVector2Array, where on the garment each corner is
var details: Array = []
## part -> {"parent": String, "pivot": Vector3, "pivot64": PackedFloat64Array}, every part after its parent
## (LowpolyLibrary.PARTS)
var parts: Dictionary = {}
## hanging cloth (skirts, capes): laid afresh for every pose (LowpolyCloth.lay_all), in draw order
var cloths: Array = []
## the arms' angles while an item is carried in both hands or over a shoulder (HeldItemShape.both_hands, over_shoulder),
## part -> Vector3 degrees as poses write them: the upper arm, forearm and hand of each arm that holds; aimed
## (HeldItemShape.aimed), the pelvis, the chest and the head too. They replace the pose's for those parts in every pose
## (LowpolyRig.apply_pose_values); {} when nothing is held so.
var held_pose: Dictionary = {}
## The bare body's torso, a box for each band of it (HeldItemShape.torso_boxes), which arms that hold keep clear of.
var torso: Array = []
## Where the butt of what it aims goes on each shoulder of the bare body (HeldItemShape.pocket): {"L", "R": point}.
var pockets: Dictionary = {}
## The items in its hands and at its carry spots, for the rig to hang on their bones (HeldItemShape._hang): {item, colors,
## part: the bone, turn, at: where the item stands on the figure at rest, mirrored}. Their polygons are among `polygons`
## too, for picking, printing and checks, but not when only what is held was worked out (hung_only).
var hung: Array = []
var hung_only := false
## What is worked out once a dressing and kept with it, the same in every copy: how the figure sits (HeldItemShape.seated).
## Read and written under HeldItemShape's lock.
var kept: Dictionary = {}
## the hands closed into fists (HeldItemShape.close_hand): "L", "R"
var fists: Array[String] = []
var warnings: Array[String] = []


## A bare body with a head on it, with the ears of one kind ("": the usual), in one color: but a child's hips,
## which are its underpants (LowpolySkin.briefs). Returns null if the body or the head is not in the library.
static func make(library: LowpolyLibrary, p_body_id: String, p_head_shape: String, skin: Color,
		p_ears: String = "") -> LowpolyFigure:
	var body := library.body(p_body_id)
	var head := library.head(p_head_shape, p_ears)
	if body == null or head == null:
		return null
	var f := LowpolyFigure.new()
	f.body_id = p_body_id
	f.head_shape = p_head_shape
	f.ears = head.ears
	f.head_scale = body.head_scale
	f.parts = body.parts.duplicate(true)
	f.points.append_array(body.points)
	f.points64.append_array(body.points64)
	for w in body.shares:
		f.weights.append((w as Dictionary).duplicate())
	var under := LowpolySkin.briefs(body)
	var white := GameColors.color(LowpolySkin.BRIEFS_COLOR)
	for p in body.polygons:
		var poly: Dictionary = p
		var mine := white if (under.has(String(poly["region"])) and String(poly["piece"]) == "skin") else skin
		f.polygons.append({"corners": poly["corners"], "color": mine, "region": poly["region"],
			"part": poly["part"], "piece": poly["piece"], "hidden": poly["hidden"], "by": "", "at": ""})
	# The head library's heads stand at the average body's heights; a short body's neck is lower.
	var first := f.points.size()
	for k in head.points.size():
		f.add_point(Vec64.v(head.points64[3 * k], head.points64[3 * k + 1], head.points64[3 * k + 2] + body.head_raise),
			{"head": 1.0})
	for p in head.polygons:
		var poly: Dictionary = p
		var corners := PackedInt32Array()
		for k in poly["corners"]:
			corners.push_back(first + int(k))
		var at: Array = poly.get("at", [])
		f.polygons.append({"corners": corners, "color": skin, "region": poly["region"], "part": "head",
			"piece": "head", "hidden": false, "by": "", "at": String(at[0]) if not at.is_empty() else ""})
	f.torso = HeldItemShape.torso_boxes(f)
	f.pockets = {"L": HeldItemShape.pocket(f, "L"), "R": HeldItemShape.pocket(f, "R")}
	return f


## Add a corner (full precision) that follows these parts. Returns its number.
func add_point(p: PackedFloat64Array, shares: Dictionary) -> int:
	points.push_back(Vector3(p[0], p[1], p[2]))
	points64.append_array(p)
	weights.append(shares)
	return points.size() - 1


## A corner where the figure at rest is drawn: where it is here, but for what follows the head (the head part, a
## ponytail's bones and long hair's) on a figure whose head is drawn smaller (head_scale), which is drawn that much
## nearer the head's pivot (LowpolyPose.transforms at rest).
func drawn_at_rest(k: int) -> Vector3:
	var p := points[k]
	if head_scale == 1.0:
		return p
	var hp: Vector3 = (parts["head"] as Dictionary)["pivot"]
	var w: Dictionary = weights[k]
	var at := Vector3.ZERO
	for bone in w:
		var follows: bool = bone == "head" or bone in LowpolyDrawn.TAIL_BONES or bone in LowpolyHair.HANG_BONES
		at += float(w[bone]) * (hp + (p - hp) * head_scale if follows else p)
	return at


## A copy to draw more on (LowpolyAssembler.face_on): its own lists of corners, polygons, cloths and warnings. The
## polygons, corner shares and cloths in them are the same ones, and are not changed by adding to the lists.
func copy() -> LowpolyFigure:
	var c := LowpolyFigure.new()
	c.body_id = body_id
	c.head_shape = head_shape
	c.scale = scale
	c.head_scale = head_scale
	c.points = points.duplicate()
	c.points64 = points64.duplicate()
	c.weights = weights.duplicate()
	c.polygons = polygons.duplicate()
	c.mask_picture = mask_picture
	c.symbols = symbols
	c.details = details
	c.parts = parts
	c.cloths = cloths.duplicate()
	c.tail = tail.duplicate()
	c.hang = hang.duplicate()
	c.held_pose = held_pose.duplicate()
	c.torso = torso
	c.pockets = pockets
	c.hung = hung.duplicate()
	c.kept = kept
	c.fists = fists.duplicate()
	c.warnings = warnings.duplicate()
	return c


## A corner in full precision.
func point64(k: int) -> PackedFloat64Array:
	return Vec64.at(points64, k)


func visible_polygons() -> int:
	var n := 0
	for p in polygons:
		if not bool(p["hidden"]):
			n += 1
	return n


func triangles() -> int:
	var n := 0
	for p in polygons:
		if not bool(p["hidden"]):
			n += (p["corners"] as PackedInt32Array).size() - 2
	return n


## Bounds of the corners that a part's visible polygons use, at rest, as drawn (drawn_at_rest), in the asset files'
## units. "" for the whole figure.
func bounds(part: String = "") -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p in polygons:
		if bool(p["hidden"]) or (not part.is_empty() and String(p["part"]) != part):
			continue
		for k in p["corners"]:
			var at := drawn_at_rest(k)
			lo = lo.min(at)
			hi = hi.max(at)
	if lo.x > hi.x:
		return AABB()
	return AABB(lo, hi - lo)
