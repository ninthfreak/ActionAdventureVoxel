@tool
class_name LowpolyGlasses
extends RefCounted

## A character's glasses (GlassesSettings), built on its head: lowpoly/glasses.py, followed step for step in full
## precision (Vec64) and checked against it corner by corner (tests/test_lowpoly.gd). Read that file for the rule.
##
## A frame stands round each eye's box, a margin outside it, on a plane parallel to that eye's patch of the face and
## OFF in front of it; a bridge joins the rims; an arm runs from each rim's outer side out past the side of the head
## and back to rest on the ear, on its highest point under the arm (_ear_top). Every corner follows the head. The
## frame is drawn like the rest of the figure; a clear or tinted lens is see-through (`see_through`: how much of its
## color shows over what is behind; LowpolyRig draws those polygons apart), a solid one is not.

const PIECE := "glasses"
const OFF := 0.85
const MARGIN := 0.35
const RIM := {"thin": 0.32, "thick": 0.6}
const POWER := {"round": 2.0, "square": 7.0}
const SIDES := 24
const ATTACH := 0.35
const ARM_OUT := 0.2
const ARM_BACK := 1.2
const ARM_REST := 0.05
const ARM_SIDE := 0.1


## Add a character's glasses to a figure, on its head raised by `raise`.
static func add(figure: LowpolyFigure, head: LowpolyLibrary.Head, raise: float, settings: Dictionary) -> void:
	var g := GlassesSettings.clean(settings)
	if g.is_empty():
		return
	var frame := GameColors.color(String(g["frame"]))
	var lens := GameColors.color(String(g["lens"]))
	var shows := 1.0
	match String(g["lenses"]):
		"clear":
			lens = GameColors.color(GlassesSettings.CLEAR_COLOR)
			shows = GlassesSettings.CLEAR_SHOWS
		"tinted":
			shows = GlassesSettings.TINT_SHOWS
	for piece in pieces(head, raise, g):
		var corners := PackedInt32Array()
		var pts: Array = piece[0]
		for q in pts:
			corners.push_back(figure.add_point(q, {"head": 1.0}))
		var poly := {"corners": corners, "color": frame if piece[1] == "frame" else lens, "region": "", "part": "head",
			"piece": PIECE, "hidden": false, "by": "", "at": String(piece[1])}
		if piece[1] == "lens" and shows < 1.0:
			poly["see_through"] = shows
		figure.polygons.append(poly)


## The eye frames on a head, the figure's right eye first: [middle of its box, out, across away from the nose, up,
## half width along the patch, half height].
static func eye_frames(head: LowpolyLibrary.Head) -> Array:
	var cx := head.mirror_x
	var bend := deg_to_rad(head.bend_degrees)
	var w := float(EyeSet.BOX_W)
	var h := float(EyeSet.BOX_H)
	var middle := absf(float(EyeSet.BOX_X0) - cx) - 0.5 * w
	var out: Array = []
	for s: float in [-1.0, 1.0]:
		var x := cx + s * middle
		var c := Vec64.v(x, head.plane_y + absf(x - cx) * tan(bend), 0.5 * (head.face_flat[0] + head.face_flat[1]))
		out.append([c, Vec64.v(s * sin(bend), -cos(bend), 0.0), Vec64.v(s * cos(bend), sin(bend), 0.0), Vec64.v(0.0, 0.0, 1.0),
			0.5 * w * LowpolyFace.EYE_SIZE / cos(bend), 0.5 * h * LowpolyFace.EYE_SIZE])
	return out


## The glasses as polygons: [[corners (Array of PackedFloat64Array), role ("frame" or "lens")]], in glasses.py's
## order: each rim (the figure's right first) and its lens, the bridge, then each arm (two bars a side).
static func pieces(head: LowpolyLibrary.Head, raise: float, settings: Dictionary) -> Array:
	var style := String(settings.get("style", GlassesSettings.NONE))
	if not POWER.has(style):
		return []
	var rim: float = RIM.get(String(settings.get("thickness", "thin")), RIM["thin"])
	var p: float = POWER[style]
	var lenses := String(settings.get("lenses", "none"))
	var lift := Vec64.v(0.0, 0.0, raise)
	var out: Array = []
	var attach: Array = []
	for frame in eye_frames(head):
		var n: PackedFloat64Array = frame[1]
		var u: PackedFloat64Array = frame[2]
		var v: PackedFloat64Array = frame[3]
		var c := Vec64.add(Vec64.add(frame[0], Vec64.mul(n, OFF)), lift)
		var a: float = float(frame[4]) + MARGIN
		var b: float = float(frame[5]) + MARGIN
		var rings: Array = []
		for r in [[0.0, 0.5], [rim, 0.5], [rim, -0.5], [0.0, -0.5]]:
			var ring: Array = []
			for k in SIDES:
				var e := _superellipse(TAU * k / SIDES, a + float(r[0]), b + float(r[0]), p)
				ring.append(Vec64.add(Vec64.add(Vec64.add(c, Vec64.mul(u, e[0])), Vec64.mul(v, e[1])), Vec64.mul(n, float(r[1]) * rim)))
			rings.append(ring)
		var pts: Array = []
		for ring in rings:
			pts.append_array(ring)
		var faces: Array = []
		for k in SIDES:
			for i in 4:
				faces.append([i * SIDES + k, i * SIDES + (k + 1) % SIDES, ((i + 1) % 4) * SIDES + (k + 1) % SIDES,
					((i + 1) % 4) * SIDES + k])
		for f in _outward(pts, faces):
			out.append([(f as Array).map(func(j: int) -> PackedFloat64Array: return pts[j]), "frame"])
		if lenses != "none":
			var lens: Array = []
			for q in rings[0]:
				lens.append(Vec64.sub(q, Vec64.mul(n, 0.5 * rim)))
			var normal := Vec64.v(0.0, 0.0, 0.0)
			for i in lens.size():
				normal = Vec64.add(normal, Vec64.cross(lens[i], lens[(i + 1) % lens.size()]))
			if Vec64.dot(normal, n) <= 0.0:
				lens.reverse()
			out.append([lens, "lens"])
		attach.append([c, u, v, a, b])
	var at := func(i: int, toward: float) -> PackedFloat64Array:
		var e: Array = attach[i]
		return Vec64.add(Vec64.add(e[0], Vec64.mul(e[1], toward * (float(e[3]) + 0.5 * rim))), Vec64.mul(e[2], ATTACH * float(e[4])))
	out.append_array(_bar(at.call(0, -1.0), at.call(1, -1.0), rim))
	var cx := head.mirror_x
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var side := 0.0
		var ear_y := 0.0
		var ear_n := 0
		for poly in head.polygons:
			var is_ear := not (poly["at"] as Array).is_empty() and String(poly["at"][0]) == "ear"
			for k in poly["corners"]:
				var q := Vec64.at(head.points64, k)
				if is_ear:
					if (q[0] - cx) * s > 0.0:
						ear_y += q[1]
						ear_n += 1
				elif q[2] >= head.face_flat[0] - 1e-6 and q[2] <= head.face_flat[1] + 1e-6:
					side = maxf(side, absf(q[0] - cx))
		var start: PackedFloat64Array = at.call(i, 1.0)
		var hinge := Vec64.v(cx + s * (side + ARM_OUT + 0.5 * rim), start[1] + ARM_BACK, start[2])
		var rest := Vec64.add(Vec64.v(cx + s * (side + ARM_SIDE + 0.5 * rim), ear_y / maxf(ear_n, 1),
			_ear_top(head, s, side + ARM_SIDE, side + ARM_SIDE + rim) + ARM_REST + 0.5 * rim), lift)
		out.append_array(_bar(start, hinge, rim))
		out.append_array(_bar(hinge, rest, rim))
	return MirrorCuts.pieces(out)                # each on the right cut as its twin on the left is


## The highest point of the head's ear on side s (-1 right, 1 left) between near and far out from the middle (the
## arm's width): where the arm rests on it. On an octagon it is the top; on a pointed ear, where the arm crosses the
## edge rising to the point. glasses.py _ear_top.
static func _ear_top(head: LowpolyLibrary.Head, s: float, near: float, far: float) -> float:
	var cx := head.mirror_x
	var top := -INF
	for poly in head.polygons:
		var at: Array = poly["at"]
		var cs: PackedInt32Array = poly["corners"]
		if at.is_empty() or String(at[0]) != "ear" or (head.points64[3 * cs[0]] - cx) * s <= 0.0:
			continue
		for i in cs.size():
			var a := Vec64.at(head.points64, cs[i])
			var b := Vec64.at(head.points64, cs[(i + 1) % cs.size()])
			var da := (a[0] - cx) * s
			var db := (b[0] - cx) * s
			if da >= near and da <= far:
				top = maxf(top, a[2])
			for d in [near, far]:
				if (da - d) * (db - d) < 0.0:
					top = maxf(top, a[2] + (d - da) / (db - da) * (b[2] - a[2]))
	return top


static func _superellipse(t: float, a: float, b: float, p: float) -> Array:
	var c := cos(t)
	var s := sin(t)
	return [a * signf(c) * pow(absf(c), 2.0 / p), b * signf(s) * pow(absf(s), 2.0 / p)]


## A bar from p to q, `rim` tall and deep: its six faces, outward, each [corners, "frame"].
static func _bar(p: PackedFloat64Array, q: PackedFloat64Array, rim: float) -> Array:
	var along := Vec64.unit(Vec64.sub(q, p))
	var s := Vec64.mul(Vec64.unit(Vec64.cross(along, Vec64.v(0.0, 0.0, 1.0))), 0.5 * rim)
	var t := Vec64.mul(Vec64.unit(Vec64.cross(s, along)), 0.5 * rim)
	var pts := [Vec64.sub(Vec64.sub(p, s), t), Vec64.sub(Vec64.add(p, s), t), Vec64.add(Vec64.add(p, s), t),
		Vec64.add(Vec64.sub(p, s), t), Vec64.sub(Vec64.sub(q, s), t), Vec64.sub(Vec64.add(q, s), t),
		Vec64.add(Vec64.add(q, s), t), Vec64.add(Vec64.sub(q, s), t)]
	var out: Array = []
	for f in _outward(pts, [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]):
		out.append([(f as Array).map(func(j: int) -> PackedFloat64Array: return pts[j]), "frame"])
	return out


## Faces of a closed piece turned outward: its volume, from its own middle, positive.
static func _outward(points: Array, faces: Array) -> Array:
	var m := Vec64.v(0.0, 0.0, 0.0)
	for q in points:
		m = Vec64.add(m, Vec64.div(q, points.size()))
	var volume := 0.0
	for f in faces:
		for i in range(1, (f as Array).size() - 1):
			volume += Vec64.dot(Vec64.sub(points[f[0]], m), Vec64.cross(Vec64.sub(points[f[i]], m), Vec64.sub(points[f[i + 1]], m)))
	if volume >= 0.0:
		return faces
	var turned: Array = []
	for f in faces:
		var g: Array = (f as Array).duplicate()
		g.reverse()
		turned.append(g)
	return turned
