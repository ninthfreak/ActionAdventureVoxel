@tool
class_name LowpolyAge
extends RefCounted

## Age lines (owner, 2026-12: "a facial aging feature, to better convey a character's age. A handful of proper aging
## lines on the face should do it"): a character's own value, none, middle-aged, senior or elderly. lowpoly/age.py
## holds the same rule, and says what each age draws; tests/test_lowpoly.gd holds the two together.
##
## A line is a strip that tapers, worked out flat in a view of the head (from the front, or for the crow's feet from
## SIDE_VIEW round the side) and laid on the head's bare skin as it is drawn: the triangles its polygons are cut into
## (a fan from each one's first corner), each piece of the strip in its triangle's plane, then LIFT toward the
## viewer. Where hair, facial hair or a garment has claimed the skin there is no line. The lines under the eyes and
## the crow's feet follow the eye's size. The color is the skin's, darker (SHADES), lit as the skin is.

const NONE := "none"
const AGES: Array[String] = ["none", "middle_aged", "senior", "elderly"]
const WORDS := {"none": "None", "middle_aged": "Middle-aged", "senior": "Senior", "elderly": "Elderly"}
## A line's color: the skin's, times these.
const SHADES := {"middle_aged": [0.78, 0.72, 0.70], "senior": [0.70, 0.62, 0.60], "elderly": [0.65, 0.56, 0.54]}
const THICK := 0.24          ## a line of weight 1, across at its widest
const LIFT := 0.05           ## how far a line stands off the head, toward the viewer
const FACING := 0.25         ## a triangle of the skin takes a line only where it faces the view at least this much
const SIDE_VIEW := 58.0      ## degrees round from the front: the crow's feet are drawn seen from here
## Where the crow's feet start: from the eye's middle, out and up (at the usual eye size), no further out than the
## side of the flat part of the face.
const CORNER := [2.45, -0.45]
## The face's polygons for age lines have this role (LowpolyFigure.polygons).
const ROLE := "age"


## One of AGES; anything else is none.
static func clean(age: String) -> String:
	return age if AGES.has(age) else NONE


## An age in words: "Middle-aged", "None".
static func words(age: String) -> String:
	return String(WORDS[clean(age)])


## A line's color: the skin's, darker, rounded as Python rounds (half to even).
static func color(skin: Color, age: String) -> Color:
	var k: Array = SHADES[age]
	return Color8(LowpolyFace._round_even(skin.r8 * float(k[0])), LowpolyFace._round_even(skin.g8 * float(k[1])),
		LowpolyFace._round_even(skin.b8 * float(k[2])))


# ------------------------------------------------------------------------------------------- the lines ---

## A line across the forehead: from one side to the other, its ends `drop` lower than its middle.
static func _arch(z: float, half: float, drop: float, n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in n:
		var u := -half + 2.0 * half * k / (n - 1)
		out.append(u)
		out.append(z - drop * ((u / half) * (u / half)))
	return out


## A line under an eye, from the eye's middle (out and up): lowest at c, its ends `rise` higher at the further.
static func _under(z: float, rise: float, u0: float, u1: float, c: float, n: int) -> PackedFloat64Array:
	var far := maxf(c - u0, u1 - c)
	var out := PackedFloat64Array()
	for k in n:
		var u := u0 + (u1 - u0) * k / (n - 1)
		out.append(u)
		out.append(z + rise * (((u - c) / far) * ((u - c) / far)))
	return out


## Crow's feet: one line for each angle (degrees up from straight back along the side), from `gap` off the corner.
static func _feet(angles: Array, length: float, gap: float = 0.12) -> Array:
	var out: Array = []
	for a in angles:
		var c := cos(deg_to_rad(float(a)))
		var s := sin(deg_to_rad(float(a)))
		out.append(PackedFloat64Array([gap * c, gap * s, (gap + length) * c, (gap + length) * s]))
	return out


## Each age's lines: [where, points (flat: across, up, in turn), weight, taper, on both sides]. lowpoly/age.py LINES
## says what each "where" and taper means.
static func lines_of(age: String) -> Array:
	var out: Array = []
	match age:
		"middle_aged":
			out = [["face", _arch(37.42, 2.3, 0.12, 7), 1.0, "both", false],
				["face", _arch(37.98, 1.6, 0.10, 5), 0.85, "both", false],
				["face", PackedFloat64Array([1.62, 30.35, 1.80, 29.85, 1.86, 29.35]), 0.9, "both", true]]
			for f in _feet([14, -14], 0.75):
				out.append(["corner", f, 0.85, "out", true])
		"senior":
			out = [["face", _arch(37.38, 2.9, 0.16, 9), 1.0, "both", false],
				["face", _arch(37.95, 2.3, 0.12, 7), 1.0, "both", false],
				["face", PackedFloat64Array([1.56, 30.5, 1.82, 29.95, 1.90, 29.35, 1.82, 28.8]), 1.0, "both", true],
				["face", PackedFloat64Array([0.42, 35.55, 0.50, 36.05, 0.56, 36.55]), 0.9, "both", true],
				["eye", _under(-3.0, 0.32, -1.15, 1.25, 0.05, 6), 0.85, "both", true]]
			for f in _feet([26, 0, -24], 0.95):
				out.append(["corner", f, 1.0, "out", true])
		"elderly":
			out = [["face", _arch(37.30, 3.5, 0.20, 9), 1.1, "both", false],
				["face", _arch(37.84, 3.1, 0.16, 9), 1.1, "both", false],
				["face", _arch(38.34, 2.3, 0.11, 7), 1.0, "both", false],
				["face", PackedFloat64Array([1.50, 30.65, 1.84, 29.98, 1.95, 29.3, 1.86, 28.68, 1.62, 28.2]), 1.2, "both", true],
				["face", PackedFloat64Array([0.38, 35.45, 0.50, 36.05, 0.60, 36.7]), 1.1, "both", true],
				["eye", _under(-3.0, 0.32, -1.2, 1.3, 0.05, 6), 1.1, "both", true],
				["eye", _under(-3.45, 0.42, -0.9, 1.35, 0.25, 6), 0.9, "both", true]]
			for f in _feet([30, 6, -18, -40], 1.15):
				out.append(["corner", f, 1.15, "out", true])
	return out


# ------------------------------------------------------------------------------------------- the views ---

## A view of the head: [across, its way in] (each x, y, z). Points are seen as (across, height), from (mirror_x,
## depth_center_y, 0). "front": across is x; "side": SIDE_VIEW round toward the figure's left (side 1) or right (-1),
## across pointing back along that side.
static func view(kind: String, side: int = 1) -> Array:
	if kind == "front":
		return [Vec64.v(1.0, 0.0, 0.0), Vec64.v(0.0, 1.0, 0.0)]
	var a := deg_to_rad(SIDE_VIEW)
	return [Vec64.v(side * cos(a), sin(a), 0.0), Vec64.v(-side * sin(a), cos(a), 0.0)]


## The head's bare skin as it is drawn: [[a, b, c], ...] for each polygon of the head that nothing has claimed (not an
## ear, not hidden), a fan from its first corner; the figure's first `count` polygons.
static func skin_triangles(f: LowpolyFigure, count: int) -> Array:
	var out: Array = []
	for i in count:
		var q: Dictionary = f.polygons[i]
		if String(q["piece"]) != "head" or not String(q["by"]).is_empty() or bool(q["hidden"]) \
				or bool(q.get("hem", false)) or String(q.get("at", "")) == "ear":
			continue
		var c: PackedInt32Array = q["corners"]
		for k in range(1, c.size() - 1):
			out.append([f.point64(c[0]), f.point64(c[k]), f.point64(c[k + 1])])
	return out


## The triangles facing a view, each [corners flat in the view (anticlockwise), its bounds (x0, x1, z0, z1), its first
## corner, its normal].
static func _seen(tris: Array, origin: PackedFloat64Array, across: PackedFloat64Array, way: PackedFloat64Array) -> Array:
	var out: Array = []
	for tri in tris:
		var a: PackedFloat64Array = tri[0]
		var b: PackedFloat64Array = tri[1]
		var c: PackedFloat64Array = tri[2]
		var n := Vec64.cross(Vec64.sub(b, a), Vec64.sub(c, a))
		var ln := Vec64.norm(n)
		if ln < 1e-12 or -Vec64.dot(n, way) < FACING * ln:
			continue
		var flat := PackedFloat64Array()
		for v in [a, b, c]:
			flat.append(Vec64.dot(Vec64.sub(v, origin), across))
			flat.append((v as PackedFloat64Array)[2])
		if LowpolyFace._area(flat) < 1e-12:
			continue
		var turn := (flat[2] - flat[0]) * (flat[5] - flat[1]) - (flat[3] - flat[1]) * (flat[4] - flat[0])
		if turn < 0.0:
			flat = PackedFloat64Array([flat[4], flat[5], flat[2], flat[3], flat[0], flat[1]])
		var bounds := PackedFloat64Array([minf(flat[0], minf(flat[2], flat[4])), maxf(flat[0], maxf(flat[2], flat[4])),
			minf(flat[1], minf(flat[3], flat[5])), maxf(flat[1], maxf(flat[3], flat[5]))])
		out.append([flat, bounds, a, n])
	return out


## A line as flat pieces (anticlockwise): for each step along it a four-sided piece, or a triangle where an end comes
## to a point. width: across at its widest.
static func _strip(points: PackedFloat64Array, width: float, taper: String) -> Array:
	var n := points.size() / 2
	var along := PackedFloat64Array([0.0])
	for i in range(1, n):
		var dx := points[2 * i] - points[2 * i - 2]
		var dy := points[2 * i + 1] - points[2 * i - 1]
		along.append(along[i - 1] + sqrt(dx * dx + dy * dy))
	var left := PackedFloat64Array()
	var right := PackedFloat64Array()
	for i in n:
		var i1 := mini(i + 1, n - 1)
		var i0 := maxi(i - 1, 0)
		var tx := points[2 * i1] - points[2 * i0]
		var ty := points[2 * i1 + 1] - points[2 * i0 + 1]
		var tl := sqrt(tx * tx + ty * ty)
		tx = tx / tl
		ty = ty / tl
		var f := along[i] / along[n - 1]
		var w := 0.0
		if taper == "both":
			w = width * pow(sin(PI * f), 0.55) if f > 0.0 and f < 1.0 else 0.0
		else:
			w = width * pow(1.0 - f, 0.6) * minf(1.0, 4.0 * f + 0.55)
		var sx := -ty * 0.5 * w
		var sy := tx * 0.5 * w
		left.append_array(PackedFloat64Array([points[2 * i] + sx, points[2 * i + 1] + sy]))
		right.append_array(PackedFloat64Array([points[2 * i] - sx, points[2 * i + 1] - sy]))
	var out: Array = []
	for i in n - 1:
		var piece := LowpolyFace._tidy(PackedFloat64Array([left[2 * i], left[2 * i + 1], left[2 * i + 2], left[2 * i + 3],
			right[2 * i + 2], right[2 * i + 3], right[2 * i], right[2 * i + 1]]))
		var m := piece.size() / 2
		if m < 3:
			continue
		var turn := 0.0
		for k in m:
			var j := (k + 1) % m
			turn += piece[2 * k] * piece[2 * j + 1] - piece[2 * j] * piece[2 * k + 1]
		if turn <= 0.0:
			var back := PackedFloat64Array()
			for k in range(m - 1, -1, -1):
				back.append(piece[2 * k])
				back.append(piece[2 * k + 1])
			piece = back
		out.append(piece)
	return out


## A line's points flat in its view: (across, height) in turn.
static func _flat_points(head: LowpolyLibrary.Head, where: String, points: PackedFloat64Array, side: int,
		middle: Array, scale: float, origin: PackedFloat64Array, across: PackedFloat64Array, raise: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var n := points.size() / 2
	if where == "face":
		for i in n:
			out.append(points[2 * i] * side)
			out.append(points[2 * i + 1] + raise)
		return out
	if where == "eye":
		for i in n:
			out.append(side * (float(middle[0]) + points[2 * i] * scale))
			out.append(float(middle[1]) + points[2 * i + 1] * scale + raise)
		return out
	var u := minf(float(middle[0]) + float(CORNER[0]) * scale, head.face_half_width)     # "corner": the crow's feet
	var x := head.mirror_x + side * u
	var start := Vec64.v(x, head.face_y(x), float(middle[1]) + float(CORNER[1]) * scale + raise)
	var a0 := Vec64.dot(Vec64.sub(start, origin), across)
	for i in n:
		out.append(a0 + points[2 * i])
		out.append(start[2] + points[2 * i + 1])
	return out


## A flat piece of a line laid on the triangles it lies over: [corners in 3D (x, y, z in turn)], each in its
## triangle's plane, LIFT toward the viewer, facing the viewer.
static func _laid(piece: PackedFloat64Array, seen: Array, origin: PackedFloat64Array, across: PackedFloat64Array,
		way: PackedFloat64Array) -> Array:
	var up := Vec64.v(0.0, 0.0, 1.0)
	var lo_x := INF
	var hi_x := -INF
	var lo_z := INF
	var hi_z := -INF
	for i in piece.size() / 2:
		lo_x = minf(lo_x, piece[2 * i])
		hi_x = maxf(hi_x, piece[2 * i])
		lo_z = minf(lo_z, piece[2 * i + 1])
		hi_z = maxf(hi_z, piece[2 * i + 1])
	var mirrored := Vec64.dot(Vec64.cross(across, up), way) > 0.0     # anticlockwise in the view faces away from it
	var out: Array = []
	for s in seen:
		var flat: PackedFloat64Array = s[0]
		var b: PackedFloat64Array = s[1]
		if b[0] > hi_x + 1e-9 or b[1] < lo_x - 1e-9 or b[2] > hi_z + 1e-9 or b[3] < lo_z - 1e-9:
			continue
		var part := piece
		for k in 3:
			var j := (k + 1) % 3
			part = LowpolyFace._clip(part, flat[2 * k], flat[2 * k + 1], flat[2 * j], flat[2 * j + 1], true)
			if part.size() < 6:
				break
		if part.size() < 6:
			continue
		part = LowpolyFace._tidy(part)
		if part.size() < 6 or LowpolyFace._area(part) < 1e-7:
			continue
		var a: PackedFloat64Array = s[2]
		var nrm: PackedFloat64Array = s[3]
		var nd := Vec64.dot(nrm, way)
		var pts: Array = []
		for i in part.size() / 2:
			var base := Vec64.add(Vec64.add(origin, Vec64.mul(across, part[2 * i])), Vec64.mul(up, part[2 * i + 1]))
			var t := Vec64.dot(nrm, Vec64.sub(a, base)) / nd
			pts.append(Vec64.add(base, Vec64.mul(way, t - LIFT)))
		if mirrored:
			pts.reverse()
		var flat3 := PackedFloat64Array()
		for p in pts:
			flat3.append_array(p)
		out.append(flat3)
	return out


## Each piece of each line, flat and as laid: [[the flat piece in its view, [its pieces on the head, in 3D]], ...],
## line by line (the figure's left side first), each line from its start. The figure's first `count` polygons are its
## head and what is on it; raise: how far the head is raised on this body; size: the eye box against the game's
## (LowpolyFace.size_of).
static func laid(f: LowpolyFigure, count: int, head: LowpolyLibrary.Head, age: String, size: float, raise: float) -> Array:
	age = clean(age)
	if age == NONE:
		return []
	var scale := size / LowpolyFace.EYE_SIZE
	var w := float(EyeSet.BOX_W)
	var middle := [absf(float(EyeSet.BOX_X0) - head.mirror_x) - 0.5 * w, 0.5 * (head.face_flat[0] + head.face_flat[1])]
	var origin := Vec64.v(head.mirror_x, head.depth_center_y, 0.0)
	var tris := skin_triangles(f, count)
	var views := {}
	var out: Array = []
	for line in lines_of(age):
		var where := String(line[0])
		for side in ([1, -1] if bool(line[4]) else [1]):
			var key := "front" if where != "corner" else "side %d" % side
			if not views.has(key):
				var v := view("front" if where != "corner" else "side", side)
				views[key] = [v[0], v[1], _seen(tris, origin, v[0], v[1])]
			var across: PackedFloat64Array = views[key][0]
			var way: PackedFloat64Array = views[key][1]
			var flat := _flat_points(head, where, line[1], side, middle, scale, origin, across, raise)
			for piece in _strip(flat, THICK * float(line[2]), String(line[3])):
				out.append([piece, _laid(piece, views[key][2], origin, across, way)])
	return out


## A character's age lines, added to its figure as the face's own polygons (piece "face", role ROLE, following the
## head), laid on the skin of the figure's first `count` polygons. skin: the character's skin color.
static func add(f: LowpolyFigure, count: int, head: LowpolyLibrary.Head, age: String, size: float, raise: float,
		skin: Color) -> void:
	age = clean(age)
	if age == NONE:
		return
	var rgb := color(skin, age)
	for made in laid(f, count, head, age, size, raise):
		for pts in made[1]:
			var p: PackedFloat64Array = pts
			var corners := PackedInt32Array()
			for i in p.size() / 3:
				corners.push_back(f.add_point(Vec64.v(p[3 * i], p[3 * i + 1], p[3 * i + 2]), {"head": 1.0}))
			f.polygons.append({"corners": corners, "color": rgb, "region": "", "part": "head",
				"piece": LowpolyAssembler.FACE_PIECE, "hidden": false, "by": "", "at": "", "unlit": false, "role": ROLE})
