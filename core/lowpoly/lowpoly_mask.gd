@tool
class_name LowpolyMask
extends RefCounted

## A character's mask (MaskSettings), built in front of its face: lowpoly/mask.py, followed step for step in full
## precision and checked against it corner by corner (tests/test_masks.gd). Read that file for the rule.
##
## The gas mask is the full-face mask's plates with round eyepieces (a raised rim, tinted glass the eye shows through),
## the plates' edge sealed straight back to the face, a snout drawn out of them into a huge ribbed filter can, and two
## straps painted round the head, one over the ears and one under them. The seal and the straps lie on the head's own
## surface as it is: the bare head (pieces' default, what mask.py makes), or the figure's head with its hair and beard
## (add). Each piece has a role (mask, strap, rim, glass, can, band) whose color it takes from the character's gas mask
## palette (MaskSettings.GAS_ROLES).
##
## The full-face mask is two flat plates that meet down the middle of the face, each turned back as the face's patches
## are, OFF in front of it and THICK thick: an oval outline a little larger than the face and eye holes. The hockey
## texture paints black dots on its front (no holes: "treat it as a texture only"), drawn in their own color like the
## eyes' pupils; a painted texture (MaskPaint) is a picture drawn on the plates' front pieces (add: each such piece's
## corners say where in the picture they are, picture_places), so it adds no polygon and the plates' own edges cut
## it; the plates' edge takes the color painted along it.
## Each plate is cut into straight-sided strips (the same cut as the Python's); the right plate is the left's mirror
## image. Every corner follows the head.

const PIECE := "mask"
const OFF := 0.6
const THICK := 0.3
const ANGLE := 15.0
const SIZE := 1.1
const MIDDLE := 32.4
const OUTLINE := [[0.0, 39.0], [3.8, 38.5], [6.3, 36.6], [7.1, 33.2], [6.6, 29.6], [5.0, 27.2], [2.6, 26.0], [0.0, 25.7]]
const SPAN := 3
const EYE_GROW := [0.45, 0.35]
const EYE_POWER := 3.0
const EYE_SIDES := 16
const DOTS := [[0.5, 28.6], [1.3, 28.6], [0.9, 27.6], [4.6, 29.2], [4.9, 28.2], [0.6, 37.5], [1.5, 37.3]]
const DOT_RADIUS := 0.3
const DOT_SIDES := 6
const DOT_LIFT := 0.03
# The gas mask.
const LENS := [2.85, 3.1]               ## an eyepiece's half width and height, in the plate's terms: its eye shows whole
const LENS_SIDES := 24
const RIM_W := 0.5                      ## the rim round it: this wide
const RIM_H := 0.6                      ## standing this far off the plate's front
const GLASS_SHOWS := 0.5                ## how much of the glass's color shows over the eye behind it (tinted)
const SEAL_MAX := 3.0                   ## the plates' edge is sealed straight back to the face, at most this far
const SEAL_GAP := 0.05                  ## stopping this short of it
const CAN_AT := [0.0, 27.8]             ## where the snout leaves the plates (across, height)
const CAN_DIR := [0.0, -1.0, -0.75]     ## the can points out and down
const CAN_SIDES := 14
const SNOUT := [[-0.5, 2.3], [1.1, 1.25]]   ## the snout's rings: [along the can's axis from the plates' front, radius]
const NECK := 0.35                      ## the threaded neck between the snout and the can
const CAN_R := 2.7                      ## the can: "Huge can" (owner)
const CAN_L := 3.8
const RIBS := [[0.22, 0.34], [0.66, 0.78]]  ## its ribs, from and to (parts of its length)
const RIB := 0.2                        ## standing this far out
const CAN_END := [0.25, 0.86]           ## its end: this much further on, narrowing to this part of its radius
const BOSS := [0.03, 0.35]              ## the boss on the end: this far in front of it, this part of the can's radius
const STRAP_W := 0.8
const STRAP_LIFT := 0.12                ## the straps lie this far off the head's surface
const STRAP_STEPS := 48                 ## corners along each strap from the plates round to the back of the head
## The straps: [height at the plates' edge, over the ears' top where it meets the head (+, Head.ear_rest) or under
## their bottom (-) beside them, the same at the back of the head].
const STRAPS := [[35.6, 0.8, 2.4], [29.4, -0.8, -0.6]]


## Add a character's mask to a figure, on its head raised by `raise`.
static func add(figure: LowpolyFigure, head: LowpolyLibrary.Head, raise: float, settings: Dictionary) -> void:
	var m := MaskSettings.clean(settings)
	if m.is_empty():
		return
	var color := GameColors.color(String(m.get("color", MaskSettings.DEFAULT_COLOR)))
	var gas := String(m["style"]) == MaskSettings.GAS
	var palette: Dictionary = m.get("palette", {})
	var paint: Dictionary = m.get("paint", {})
	var pictured := not gas and not paint.is_empty() and MaskPaint.painted(paint) > 0
	var shape: Array = []
	if pictured:
		figure.mask_picture = paint
		shape = half(head.mirror_x)
	for piece in pieces(head, raise, m, figure_surface(figure) if gas else []):
		var corners := PackedInt32Array()
		for q in piece[0]:
			corners.push_back(figure.add_point(q, {"head": 1.0}))
		var role := String(piece[1])
		var poly := {"corners": corners, "color": role_color(role, color, palette), "region": "", "part": "head",
			"piece": PIECE, "hidden": false, "by": "", "at": role, "unlit": role == "dot"}
		if role == "glass":
			poly["see_through"] = GLASS_SHOWS
		if pictured and role == "mask":
			var uv := picture_places(head, raise, piece[0], shape)
			if not uv.is_empty():
				poly["uv"] = uv
		figure.polygons.append(poly)


## How far inside the front's edge the plates' edge takes its color from the picture: most of a pixel.
const EDGE_IN := 0.75 * MaskPaint.CELL


## Where in a painted texture's picture each corner of a piece of the full-face mask is (picture_at), or nothing for
## a piece no picture is drawn on (the plates' backs). A front piece: where its corners are. A piece of the plates'
## edge (round the rim or an eye hole, from the front to the back): both ends of it where the front's edge beside it
## is, EDGE_IN inside it, so the edge is the color painted along it and a border drawn to the edge goes over it.
## `shape`: half(head.mirror_x). (mask.py picture_places)
static func picture_places(head: LowpolyLibrary.Head, raise: float, corners: Array, shape: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var slope := tan(deg_to_rad(ANGLE))                # a plate goes back this much for each unit across the figure
	var c := cos(deg_to_rad(ANGLE))
	var flat: Array = []                               # each corner on its plate: [across, height]
	var front: Array = []                              # those of them on the front
	for q in corners:
		var depth := head.plane_y - OFF + absf(float(q[0]) - head.mirror_x) * slope - float(q[1])
		var at := [(float(q[0]) - head.mirror_x) / c, float(q[2]) - raise]
		if absf(depth - THICK) < 1e-6:
			front.append(at)
		elif absf(depth) > 1e-6:
			return out                                 # not a piece of the plates (a dot stands off them)
		flat.append(at)
	var push := [0.0, 0.0]
	if front.size() < flat.size():
		if front.size() != 2:
			return out                                 # a back piece
		var along := [float(front[1][0]) - float(front[0][0]), float(front[1][1]) - float(front[0][1])]
		var length := sqrt(along[0] * along[0] + along[1] * along[1])
		push = [-along[1] / length * EDGE_IN, along[0] / length * EDGE_IN]
		var middle := [0.5 * (float(front[0][0]) + float(front[1][0])), 0.5 * (float(front[0][1]) + float(front[1][1]))]
		if not _on_plate(shape, middle[0] + push[0], middle[1] + push[1]):
			push = [-push[0], -push[1]]
	for at in flat:
		out.push_back(Vector2((float(at[0]) + push[0] - MaskPaint.LEFT) / (MaskPaint.COLUMNS * MaskPaint.CELL),
			(MaskPaint.TOP - float(at[1]) - push[1]) / (MaskPaint.ROWS * MaskPaint.CELL)))
	return out


## Whether a place (across, height) is on a plate's front: inside the outline and in no eye hole (`shape`: half()'s,
## the left plate's, which the right mirrors).
static func _on_plate(shape: Array, across: float, height: float) -> bool:
	var x := -absf(across)
	if not _inside(shape[0], x, height):
		return false
	for hole in shape[1]:
		if _inside(hole, x, height):
			return false
	return true


static func _inside(ring: Array, x: float, z: float) -> bool:
	var inside := false
	for i in ring.size():
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % ring.size()]
		if (float(a[1]) > z) != (float(b[1]) > z):
			if x < float(a[0]) + (z - float(a[1])) / (float(b[1]) - float(a[1])) * (float(b[0]) - float(a[0])):
				inside = not inside
	return inside


## Where in a painted texture's picture a place on the plates is: [across, down], each 0 to 1 over the whole picture
## (MaskPaint: LEFT and TOP its top left corner, the figure's right at the picture's left), on a head raised by
## `raise`. The place's own across and height on its plate, as `place` in pieces laid it.
static func picture_at(head: LowpolyLibrary.Head, raise: float, q: PackedFloat64Array) -> PackedFloat64Array:
	var across := (q[0] - head.mirror_x) / cos(deg_to_rad(ANGLE))
	return PackedFloat64Array([(across - MaskPaint.LEFT) / (MaskPaint.COLUMNS * MaskPaint.CELL),
		(MaskPaint.TOP - (q[2] - raise)) / (MaskPaint.ROWS * MaskPaint.CELL)])


## A piece's color by its role: a gas mask's parts their palette's (`palette`, MaskSettings.clean_palette), black for
## the hockey dots, the full-face mask its own.
static func role_color(role: String, color: Color, palette: Dictionary = {}) -> Color:
	if role == "dot":
		return GameColors.PUPIL
	if palette.has(role):
		return GameColors.color(String(palette[role]))
	if role in MaskSettings.GAS_ROLES and role != "mask":
		return GameColors.color(String(MaskSettings.DEFAULT_GAS_PALETTE[role]))
	return color


## The head's surface for the gas mask to lie on, as triangles (see _cast): a figure's head as it is (hair and beard
## included; not the ears, not what is drawn on the face).
static func figure_surface(figure: LowpolyFigure) -> Array:
	var out: Array = []
	for p in figure.polygons:
		if String(p["part"]) != "head" or String(p["piece"]) != "head" or bool(p["hidden"]) or String(p["at"]) == "ear":
			continue
		var pts: Array = []
		for k in (p["corners"] as PackedInt32Array):
			pts.append(figure.point64(k))
		out.append_array(_triangles(pts))
	return out


## The bare head's surface (not the ears), raised onto its neck: what mask.py lies the gas mask on.
static func head_surface(head: LowpolyLibrary.Head, raise: float) -> Array:
	var out: Array = []
	for poly in head.polygons:
		var at: Array = poly.get("at", [])
		if not at.is_empty() and String(at[0]) == "ear":
			continue
		var pts: Array = []
		for k in (poly["corners"] as PackedInt32Array):
			pts.append(Vec64.v(head.points64[3 * k], head.points64[3 * k + 1], head.points64[3 * k + 2] + raise))
		out.append_array(_triangles(pts))
	return out


## A polygon as a fan of triangles from its first corner, each [9 coordinates, its lowest and highest height].
static func _triangles(pts: Array) -> Array:
	var out: Array = []
	for i in range(1, pts.size() - 1):
		var t := PackedFloat64Array()
		for q in [pts[0], pts[i], pts[i + 1]]:
			t.append_array(q)
		t.append(minf(t[2], minf(t[5], t[8])))
		t.append(maxf(t[2], maxf(t[5], t[8])))
		out.append(t)
	return out


## How far along a level ray (d[2] = 0) from o it first meets the surface, or INF (mask.py _cast, step for step).
static func _cast(tris: Array, o: PackedFloat64Array, d: PackedFloat64Array) -> float:
	var best := INF
	for tri in tris:
		var t: PackedFloat64Array = tri
		if o[2] < t[9] or o[2] > t[10]:
			continue
		var e1x := t[3] - t[0]
		var e1y := t[4] - t[1]
		var e1z := t[5] - t[2]
		var e2x := t[6] - t[0]
		var e2y := t[7] - t[1]
		var e2z := t[8] - t[2]
		var px := d[1] * e2z - d[2] * e2y
		var py := d[2] * e2x - d[0] * e2z
		var pz := d[0] * e2y - d[1] * e2x
		var det := e1x * px + e1y * py + e1z * pz
		if absf(det) < 1e-12:
			continue
		var inv := 1.0 / det
		var sx := o[0] - t[0]
		var sy := o[1] - t[1]
		var sz := o[2] - t[2]
		var u := (sx * px + sy * py + sz * pz) * inv
		if u < -1e-9 or u > 1.0 + 1e-9:
			continue
		var qx := sy * e1z - sz * e1y
		var qy := sz * e1x - sx * e1z
		var qz := sx * e1y - sy * e1x
		var v := (d[0] * qx + d[1] * qy + d[2] * qz) * inv
		if v < -1e-9 or u + v > 1.0 + 1e-9:
			continue
		var hit := (e2x * qx + e2y * qy + e2z * qz) * inv
		if hit > 1e-9 and hit < best:
			best = hit
	return best


static func _smooth(points: Array, per: int) -> Array:
	var out: Array = []
	var n := points.size()
	for i in n:
		var p0: Array = points[(i - 1 + n) % n]
		var p1: Array = points[i]
		var p2: Array = points[(i + 1) % n]
		var p3: Array = points[(i + 2) % n]
		for k in per:
			var t := float(k) / per
			var q := [0.0, 0.0]
			for j in 2:
				q[j] = 0.5 * (2.0 * p1[j] + (p2[j] - p0[j]) * t + (2.0 * p0[j] - 5.0 * p1[j] + 4.0 * p2[j] - p3[j]) * t * t
					+ (3.0 * p1[j] - p0[j] - 3.0 * p2[j] + p3[j]) * t * t * t)
			out.append(q)
	return out


static func _superellipse(c: Array, rx: float, ry: float, sides: int, power: float) -> Array:
	var out: Array = []
	for k in sides:
		var t := TAU * k / sides
		var ct := cos(t)
		var st := sin(t)
		out.append([float(c[0]) + rx * signf(ct) * pow(absf(ct), 2.0 / power), float(c[1]) + ry * signf(st) * pow(absf(st), 2.0 / power)])
	return out


static func _area2(poly: Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p: Array = poly[i]
		var q: Array = poly[(i + 1) % poly.size()]
		a += float(p[0]) * float(q[1]) - float(q[0]) * float(p[1])
	return a


static func _reversed(a: Array) -> Array:
	var b := a.duplicate()
	b.reverse()
	return b


## The left plate in its own flat terms: [outline anticlockwise (the fold its edge from the top back to the bottom),
## [the eye hole, clockwise]], each point [across, height].
static func half(cx: float) -> Array:
	var c := cos(deg_to_rad(ANGLE))
	var ring: Array = []
	for p in OUTLINE:
		ring.append([float(p[0]) * SIZE, MIDDLE + (float(p[1]) - MIDDLE) * SIZE])
	for i in range(OUTLINE.size() - 2, 0, -1):
		ring.append([-float(ring[i][0]), float(ring[i][1])])
	var smooth := _smooth(ring, SPAN)
	var bottom := (OUTLINE.size() - 1) * SPAN
	var outline: Array = []
	for p in smooth.slice(bottom) + [smooth[0]]:
		outline.append([0.0, p[1]] if absf(float(p[0])) < 1e-12 else p)
	if _area2(outline) < 0.0:
		outline = _reversed(outline)
	var w := float(EyeSet.BOX_W)
	var h := float(EyeSet.BOX_H)
	var middle := absf(float(EyeSet.BOX_X0) - cx) - 0.5 * w
	var holes: Array = [_superellipse([-middle / c, 0.5 * (29.0 + 37.0)], 0.5 * w * LowpolyFace.EYE_SIZE / c + EYE_GROW[0],
		0.5 * h * LowpolyFace.EYE_SIZE + EYE_GROW[1], EYE_SIDES, EYE_POWER)]
	var turned: Array = []
	for hole in holes:
		turned.append(_reversed(hole) if _area2(hole) > 0.0 else hole)
	return [outline, turned]


static func _at(e: Array, z: float) -> float:
	var a: Array = e[0]
	var b: Array = e[1]
	return float(a[0]) + (float(b[0]) - float(a[0])) * (z - float(a[1])) / (float(b[1]) - float(a[1]))


## The plate cut into straight-sided pieces: [[corners [across, height]]], as mask.py's strips().
static func strips(outline: Array, holes: Array) -> Array:
	var edges: Array = []
	var rings: Array = [outline] + holes
	var seen := {}
	for ring in rings:
		for i in (ring as Array).size():
			var a: Array = ring[i]
			var b: Array = ring[(i + 1) % (ring as Array).size()]
			if absf(float(a[1]) - float(b[1])) > 1e-12:
				edges.append([a, b])
			seen[snappedf(float(a[1]), 1e-9)] = true
	var levels: Array = seen.keys()
	levels.sort()
	var out: Array = []
	var open := {}
	for li in levels.size() - 1:
		var z0: float = levels[li]
		var z1: float = levels[li + 1]
		var zm := 0.5 * (z0 + z1)
		var cross: Array = []
		for i in edges.size():
			var e: Array = edges[i]
			var lo := minf(float(e[0][1]), float(e[1][1]))
			var hi := maxf(float(e[0][1]), float(e[1][1]))
			if lo < zm and zm < hi:
				cross.append([_at(e, zm), i])
		cross.sort_custom(func(p: Array, q: Array) -> bool:
			return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
		var now := {}
		for k in range(0, cross.size() - 1, 2):
			var pair := Vector2i(int(cross[k][1]), int(cross[k + 1][1]))
			now[pair] = open[pair] if open.has(pair) else z0
			open.erase(pair)
		out.append_array(_close(edges, open, z0))
		open = now
	out.append_array(_close(edges, open, float(levels[-1])))
	return out


static func _close(edges: Array, open: Dictionary, top: float) -> Array:
	var keys: Array = open.keys()
	keys.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var bp: float = open[p]
		var bq: float = open[q]
		return bp < bq or (bp == bq and (p.x < q.x or (p.x == q.x and p.y < q.y))))
	var out: Array = []
	for pair in keys:
		var l: Array = edges[pair.x]
		var r: Array = edges[pair.y]
		var z0: float = open[pair]
		var pts := [[_at(l, z0), z0], [_at(r, z0), z0], [_at(r, top), top], [_at(l, top), top]]
		var kept: Array = []
		for p in pts:
			if kept.is_empty() or Vector2(float(p[0]) - float(kept[-1][0]), float(p[1]) - float(kept[-1][1])).length() > 1e-9:
				kept.append(p)
		if kept.size() > 2 and Vector2(float(kept[0][0]) - float(kept[-1][0]), float(kept[0][1]) - float(kept[-1][1])).length() <= 1e-9:
			kept.pop_back()
		out.append(kept)
	return out


static func _newell(poly: Array) -> PackedFloat64Array:
	var n := Vec64.v(0.0, 0.0, 0.0)
	for i in poly.size():
		n = Vec64.add(n, Vec64.cross(poly[i], poly[(i + 1) % poly.size()]))
	return n


## The hockey texture's dots on the left plate, in its flat terms.
static func dots() -> Array:
	var c := cos(deg_to_rad(ANGLE))
	var out: Array = []
	for v in DOTS:
		out.append(_superellipse([-float(v[0]) * SIZE / c, MIDDLE + (float(v[1]) - MIDDLE) * SIZE], DOT_RADIUS, DOT_RADIUS, DOT_SIDES, 2.0))
	return out


## The mask on a head raised onto its neck: [[corners (PackedFloat64Array each), role]], each facing out, in mask.py's
## order. The full-face mask's roles are "mask" and "dot" (a painted texture makes no piece: it is drawn on the
## front pieces, add); a gas mask's (_gas) lies on `surface` (triangles: the bare head's when empty).
static func pieces(head: LowpolyLibrary.Head, raise: float, settings: Dictionary, surface: Array = []) -> Array:
	var style := String(settings.get("style", MaskSettings.NONE))
	if style == MaskSettings.GAS:
		return MirrorCuts.pieces(_gas(head, raise, surface if not surface.is_empty() else head_surface(head, raise)))
	if style != MaskSettings.FULL_FACE:
		return []
	var cx := head.mirror_x
	var parts := half(cx)
	var outline: Array = parts[0]
	var holes: Array = parts[1]
	var th := deg_to_rad(ANGLE)
	var place := func(p: Array, extra: float) -> PackedFloat64Array:
		return Vec64.v(cx + float(p[0]) * cos(th), head.plane_y - OFF - extra + absf(float(p[0])) * sin(th), float(p[1]) + raise)
	var out_n := Vec64.v(-sin(th), -cos(th), 0.0)
	var left: Array = []
	var flat := strips(outline, holes)
	for piece in flat:
		var front: Array = (piece as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, THICK))
		left.append(front if Vec64.dot(_newell(front), out_n) > 0.0 else _reversed(front))
	for piece in flat:
		var back: Array = (piece as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, 0.0))
		left.append(back if Vec64.dot(_newell(back), out_n) < 0.0 else _reversed(back))
	for ring in [outline] + holes:
		for i in (ring as Array).size():
			var a: Array = ring[i]
			var b: Array = ring[(i + 1) % (ring as Array).size()]
			if absf(float(a[0])) < 1e-12 and absf(float(b[0])) < 1e-12:
				continue
			var quad := [place.call(a, THICK), place.call(b, THICK), place.call(b, 0.0), place.call(a, 0.0)]
			var d := [float(b[0]) - float(a[0]), float(b[1]) - float(a[1])]
			var mid := [0.5 * (float(a[0]) + float(b[0])), 0.5 * (float(a[1]) + float(b[1]))]
			var outward := Vec64.sub(place.call([mid[0] + d[1] * 1e-3, mid[1] - d[0] * 1e-3], 0.5 * THICK), place.call(mid, 0.5 * THICK))
			left.append(quad if Vec64.dot(_newell(quad), outward) > 0.0 else _reversed(quad))
	var roled: Array = left.map(func(poly: Array) -> Array: return [poly, "mask"])
	if String(settings.get("texture", MaskSettings.DEFAULT_TEXTURE)) == MaskSettings.HOCKEY:
		for dot in dots():
			var front: Array = (dot as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, THICK + DOT_LIFT))
			roled.append([front if Vec64.dot(_newell(front), out_n) > 0.0 else _reversed(front), "dot"])
	var all := roled.duplicate()
	for piece in roled:
		var mirrored: Array = (piece[0] as Array).map(func(p: PackedFloat64Array) -> PackedFloat64Array: return Vec64.v(2.0 * cx - p[0], p[1], p[2]))
		mirrored.reverse()
		all.append([mirrored, piece[1]])
	return MirrorCuts.pieces(all)                 # each on the right cut as its twin on the left is


static func _facing(poly: Array, want: PackedFloat64Array) -> Array:
	return poly if Vec64.dot(_newell(poly), want) > 0.0 else _reversed(poly)


static func _mean(poly: Array) -> PackedFloat64Array:
	var m := Vec64.v(0.0, 0.0, 0.0)
	for q in poly:
		m = Vec64.add(m, q)
	return Vec64.div(m, poly.size())


## The gas mask (mask.py gas_pieces): the left plate (front, back, outline's edge, the eyepiece's rim and glass), the
## right plate its mirror image, the seals back to the face (the left's, the right's), then the snout and can, then the
## straps.
static func _gas(head: LowpolyLibrary.Head, raise: float, tris: Array) -> Array:
	var cx := head.mirror_x
	var th := deg_to_rad(ANGLE)
	var place := func(p: Array, extra: float) -> PackedFloat64Array:
		return Vec64.v(cx + float(p[0]) * cos(th), head.plane_y - OFF - extra + absf(float(p[0])) * sin(th), float(p[1]) + raise)
	var outline: Array = half(cx)[0]
	var middle := absf(float(EyeSet.BOX_X0) - cx) - 0.5 * float(EyeSet.BOX_W)
	var lc := [-middle / cos(th), 0.5 * (29.0 + 37.0)]
	var hole := _superellipse(lc, LENS[0], LENS[1], LENS_SIDES, 2.0)
	if _area2(hole) > 0.0:
		hole = _reversed(hole)
	var out_n := Vec64.v(-sin(th), -cos(th), 0.0)
	var left: Array = []
	var flat := strips(outline, [hole])
	for piece in flat:
		left.append([_facing((piece as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, THICK)), out_n), "mask"])
	for piece in flat:
		left.append([_facing((piece as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, 0.0)), Vec64.neg(out_n)), "mask"])
	var edges: Array = []                     # the outline's edges but the fold: [a, b, outward]
	for i in outline.size():
		var a: Array = outline[i]
		var b: Array = outline[(i + 1) % outline.size()]
		if absf(float(a[0])) < 1e-12 and absf(float(b[0])) < 1e-12:
			continue
		var mid := [0.5 * (float(a[0]) + float(b[0])), 0.5 * (float(a[1]) + float(b[1]))]
		var d := [float(b[0]) - float(a[0]), float(b[1]) - float(a[1])]
		edges.append([a, b, Vec64.sub(place.call([mid[0] + d[1] * 1e-3, mid[1] - d[0] * 1e-3], 0.5 * THICK), place.call(mid, 0.5 * THICK))])
	for e in edges:
		left.append([_facing([place.call(e[0], THICK), place.call(e[1], THICK), place.call(e[1], 0.0), place.call(e[0], 0.0)], e[2]), "mask"])
	var grow := func(p: Array) -> Array:
		var dx := float(p[0]) - float(lc[0])
		var dz := float(p[1]) - float(lc[1])
		var r := sqrt(dx * dx + dz * dz)
		return [float(lc[0]) + dx * (r + RIM_W) / r, float(lc[1]) + dz * (r + RIM_W) / r]
	var lens_mid: PackedFloat64Array = place.call(lc, 0.0)
	var top := THICK + RIM_H
	for i in hole.size():
		var a: Array = hole[i]
		var b: Array = hole[(i + 1) % hole.size()]
		var ao: Array = grow.call(a)
		var bo: Array = grow.call(b)
		left.append([_facing([place.call(a, top), place.call(b, top), place.call(bo, top), place.call(ao, top)], out_n), "rim"])
		var outer := [place.call(ao, THICK), place.call(bo, THICK), place.call(bo, top), place.call(ao, top)]
		left.append([_facing(outer, Vec64.sub(_mean([outer[0], outer[1]]), lens_mid)), "rim"])
		var inner := [place.call(a, 0.0), place.call(b, 0.0), place.call(b, top), place.call(a, top)]
		left.append([_facing(inner, Vec64.sub(lens_mid, _mean([place.call(a, THICK), place.call(b, THICK)]))), "rim"])
	left.append([_facing(hole.map(func(p: Array) -> PackedFloat64Array: return place.call(p, 0.5 * THICK)), out_n), "glass"])
	var all := left.duplicate()
	for piece in left:
		var mirrored: Array = (piece[0] as Array).map(func(p: PackedFloat64Array) -> PackedFloat64Array: return Vec64.v(2.0 * cx - p[0], p[1], p[2]))
		mirrored.reverse()
		all.append([mirrored, piece[1]])
	# the seal, from the plates' back straight back to the face: cast on each side, not mirrored, for the head's two
	# sides are not quite each other's mirror image once its polygons are cut into triangles (nor is all hair)
	var back := func(q: PackedFloat64Array) -> PackedFloat64Array:
		var t := _cast(tris, q, Vec64.v(0.0, 1.0, 0.0))
		return Vec64.v(q[0], q[1] + (SEAL_MAX if t == INF else clampf(t - SEAL_GAP, 0.0, SEAL_MAX)), q[2])
	for side in [1.0, -1.0]:
		for e in edges:
			var a: PackedFloat64Array = place.call(e[0], 0.0)
			var b: PackedFloat64Array = place.call(e[1], 0.0)
			var outward: PackedFloat64Array = e[2]
			if side < 0.0:
				a = Vec64.v(2.0 * cx - a[0], a[1], a[2])
				b = Vec64.v(2.0 * cx - b[0], b[1], b[2])
				outward = Vec64.v(-outward[0], outward[1], outward[2])
			all.append([_facing([a, b, back.call(b), back.call(a)], outward), "mask"])
	all.append_array(_can(place.call(CAN_AT, THICK)))
	all.append_array(_straps(head, raise, tris, outline))
	return all


## The snout and the can, from `base` on the plates' front (mask.py _can): rings round the can's axis, each band
## between two of them facing out from it (a flat step facing along it), the end and its boss.
static func _can(base: PackedFloat64Array) -> Array:
	var dir := Vec64.unit(Vec64.v(CAN_DIR[0], CAN_DIR[1], CAN_DIR[2]))
	var side := Vec64.unit(Vec64.cross(dir, Vec64.v(0.0, 0.0, 1.0)))
	var up := Vec64.unit(Vec64.cross(side, dir))
	var ring := func(along: float, r: float) -> Array:
		var c := Vec64.add(base, Vec64.mul(dir, along))
		var out: Array = []
		for k in CAN_SIDES:
			var a := TAU * k / CAN_SIDES
			out.append(Vec64.add(c, Vec64.mul(Vec64.add(Vec64.mul(side, cos(a)), Vec64.mul(up, sin(a))), r)))
		return out
	var d1: float = float(SNOUT[1][0]) + NECK
	# [along, radius, the role of the band that arrives at this ring]
	var rings: Array = [[float(SNOUT[0][0]), float(SNOUT[0][1]), ""], [float(SNOUT[1][0]), float(SNOUT[1][1]), "mask"],
		[d1, float(SNOUT[1][1]), "band"], [d1, CAN_R, "can"]]
	for rib in RIBS:
		var f0 := d1 + CAN_L * float(rib[0])
		var f1 := d1 + CAN_L * float(rib[1])
		rings.append_array([[f0, CAN_R, "can"], [f0, CAN_R + RIB, "band"], [f1, CAN_R + RIB, "band"], [f1, CAN_R, "band"]])
	rings.append_array([[d1 + CAN_L, CAN_R, "can"], [d1 + CAN_L + float(CAN_END[0]), CAN_R * float(CAN_END[1]), "can"]])
	var pts: Array = rings.map(func(g: Array) -> Array: return ring.call(float(g[0]), float(g[1])))
	var out: Array = []
	for i in rings.size() - 1:
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		var step := absf(float(rings[i][0]) - float(rings[i + 1][0])) < 1e-12
		for k in CAN_SIDES:
			var k2 := (k + 1) % CAN_SIDES
			var quad := [a[k], a[k2], b[k2], b[k]]
			var want: PackedFloat64Array
			if step:
				want = dir if float(rings[i + 1][1]) < float(rings[i][1]) else Vec64.neg(dir)
			else:
				var m := _mean(quad)
				want = Vec64.sub(m, Vec64.add(base, Vec64.mul(dir, Vec64.dot(dir, Vec64.sub(m, base)))))
			out.append([_facing(quad, want), String(rings[i + 1][2])])
	out.append([_facing(pts[-1], dir), "can"])
	var end: Array = rings[-1]
	out.append([_facing(ring.call(float(end[0]) + float(BOSS[0]), CAN_R * float(BOSS[1])), dir), "band"])
	return out


## The two straps, painted on the head round the back (mask.py _straps): from under the plates' edge on one side to
## under it on the other, its height eased from the plates to beside the ears and on to the back, each corner where a
## level ray in to the head's middle meets its surface, STRAP_LIFT off it. Where the head bulges between a strap's two
## edges (a ring's crease runs under it) so far its middle would come within a quarter of STRAP_LIFT of it, the strap
## stands out by the rest, its middle that far off.
static func _straps(head: LowpolyLibrary.Head, raise: float, tris: Array, outline: Array) -> Array:
	var cx := head.mirror_x
	var ya := head.depth_center_y
	var th := deg_to_rad(ANGLE)
	var ear_lo := INF                    # under the ear's bottom
	var ear_hi := head.ear_rest()        # over its top where it meets the head (under the point of a pointed one)
	for poly in head.polygons:
		var at: Array = poly.get("at", [])
		if at.is_empty() or String(at[0]) != "ear":
			continue
		for k in (poly["corners"] as PackedInt32Array):
			ear_lo = minf(ear_lo, head.points64[3 * k + 2])
	var out: Array = []
	for strap in STRAPS:
		var zf := float(strap[0])
		var ear := ear_hi if float(strap[1]) > 0.0 else ear_lo
		var ze := ear + float(strap[1])
		var zb := ear + float(strap[2])
		var edge := 0.0
		for i in outline.size():
			var a: Array = outline[i]
			var b: Array = outline[(i + 1) % outline.size()]
			var lo := minf(float(a[1]), float(b[1]))
			var hi := maxf(float(a[1]), float(b[1]))
			if hi > lo and zf >= lo and zf <= hi:
				edge = maxf(edge, absf(_at([a, b], zf)))
		var th0 := atan2((edge - 0.3) * cos(th), ya - (head.plane_y - OFF + (edge - 0.3) * sin(th)))
		var at_ear := (0.5 * PI - th0) / (PI - th0)
		var rows: Array = [[], []]
		for i in range(-STRAP_STEPS, STRAP_STEPS + 1):
			var u := float(i) / STRAP_STEPS
			var a := PI if i == 0 else signf(u) * (th0 + (PI - th0) * (1.0 - absf(u)))
			var f := (absf(a) - th0) / (PI - th0)
			var z := lerpf(zf, ze, f / at_ear) if f < at_ear else lerpf(ze, zb, (f - at_ear) / (1.0 - at_ear))
			var d := Vec64.v(-sin(a), cos(a), 0.0)
			var origins: Array = []                                   # the top edge, the bottom edge, the middle
			var ts: Array = []
			for h in [0.5, -0.5, 0.0]:
				var o := Vec64.v(cx + sin(a) * 40.0, ya - cos(a) * 40.0, z + raise + h * STRAP_W)
				var t := _cast(tris, o, d)
				origins.append(o)
				ts.append(32.0 if t == INF else t)
			var bulge := maxf(0.0, 0.5 * (float(ts[0]) + float(ts[1])) - float(ts[2]) - 0.75 * STRAP_LIFT)   # nearer at the middle
			for e in 2:
				rows[e].append(Vec64.add(origins[e], Vec64.mul(d, float(ts[e]) - STRAP_LIFT - bulge)))
		for i in (rows[0] as Array).size() - 1:
			var quad := [rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]]
			var m := _mean(quad)
			out.append([_facing(quad, Vec64.v(m[0] - cx, m[1] - ya, 0.0)), "strap"])
	return out
