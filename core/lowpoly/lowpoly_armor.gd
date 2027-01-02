@tool
class_name LowpolyArmor
extends RefCounted

## Body armor: a stiff panel on the chest, hung on shoulder straps (LowpolyShapes.straps, which run on under it). The same
## as lowpoly/armor.py, which this is checked against corner by corner (tests/test_lowpoly.gd); read that file for the
## reasoning. In short: cloth follows the body, and a panel bridges it. How far forward its face stands is taken apart
## into how far at each height, less how far it has curved back at each step from the middle; both bend only one way, so
## a face clear of every corner of the dressed chest is clear of all of it, and every face of it is flat.

const LENGTHS := {"to_chest": "lower_chest", "to_belly": "belly", "to_waist": "waist"}   ## the band whose floor it reaches
const BACKS: Array[String] = ["mesh", "panel", "straps"]
const GAP := 0.15                       ## the panel's inside stands this far off what is under it
const THICK: Array[float] = [0.35, 0.65, 1.0]    ## a panel's thickness, by setting
const MESH := 0.15                      ## the mesh's
const FALL := 0.12                      ## below its furthest a panel draws back no faster than this, for each unit down
const CURVE := 0.9                      ## and it curves back no faster than this, for each unit across
const WIDE := 0.86                      ## its half width at the arms, as a share of the chest's
const LOW := 0.92                       ## and at the bottom, as a share of the body's there
const COLUMNS: Array[float] = [0.5, 0.8]         ## where it bends across, as shares of its half width
const TOP := 0.3                        ## its top edge is this far under the shoulder line
const ARM := 0.45                       ## its sides draw in from here up, as a share of its height
const BAND: Array[float] = [0.5, 2.1]   ## the side bands: their bottom and top, over the panel's bottom
const BAND_OFF := 0.12
const KEEP := 0.5                       ## how much of what stands out past the line of the ribs is left under it
const EASE := 1.0
const OVER: Array[String] = ["waist", "belly", "lower_chest", "upper_chest", "collar"]
const CY := 12.0


## What armor does to the chest under it, before anything is measured from it: what stands out past the line of the ribs is
## pushed back to KEEP of that (lowpoly/armor.py Press). Moves the figure's corners, and the places in `fit.surface`.
static func press(fit: LowpolyShapes.Fit) -> void:
	var z0 := fit.band("lower_chest")[0]
	var z1 := fit.band("collar")[0]
	var middle := func(z: float) -> float:
		var y := INF
		for v: PackedFloat64Array in fit.section(z)[1]:
			if absf(v[0] - fit.cx) < 1e-6:
				y = minf(y, v[1])
		return y
	var y0: float = middle.call(z0)
	var y1: float = middle.call(z1)
	var pressed := func(v: PackedFloat64Array) -> float:     # how deep a place is once pressed
		if v[2] <= z0 or v[2] >= z1:
			return v[1]
		var line := y0 + (v[2] - z0) / (z1 - z0) * (y1 - y0)
		if v[1] >= line:
			return v[1]
		return v[1] + (1.0 - KEEP) * minf(1.0, minf((v[2] - z0) / EASE, (z1 - v[2]) / EASE)) * (line - v[1])
	var f := fit.figure
	var done := {}
	for p: Dictionary in f.polygons:
		if String(p["piece"]) != "skin" or bool(p["hidden"]):
			continue
		for k: int in p["corners"]:
			if done.has(k):
				continue
			done[k] = true
			var v := Vec64.at(f.points64, k)
			var y: float = pressed.call(v)
			if y != v[1]:
				f.points64[3 * k + 1] = y
				f.points[k] = Vec64.to_vector3(Vec64.v(v[0], y, v[2]))
	for k: int in fit.surface:
		var v: PackedFloat64Array = fit.surface[k]
		var y: float = pressed.call(v)
		if y != v[1]:
			fit.surface[k] = Vec64.v(v[0], y, v[2])


## The corners of the curve over (or under) some points [(a, b)], in order of a.
static func _hull(points: Array, upper: bool) -> Array:
	var s := 1.0 if upper else -1.0
	var sorted := points.duplicate()
	sorted.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	var out: Array = []
	for p: Array in sorted:
		if not out.is_empty() and absf(out[-1][0] - p[0]) < 1e-9:
			if s * p[1] <= s * out[-1][1]:
				continue
			out.pop_back()
		while out.size() > 1:
			var a: Array = out[-2]
			var b: Array = out[-1]
			if s * ((b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])) < 0.0:
				break
			out.pop_back()
		out.append(p)
	return out


## The height of a line of points at a; level past its ends.
static func _along(line: Array, a: float) -> float:
	if a <= line[0][0]:
		return line[0][1]
	for i in line.size() - 1:
		var p: Array = line[i]
		var q: Array = line[i + 1]
		if a <= q[0]:
			return p[1] + (a - p[0]) / (q[0] - p[0]) * (q[1] - p[1])
	return line[-1][1]


## As _along, but running on past the ends the way it was going.
static func _ends(line: Array, a: float) -> float:
	var i := 0
	while i < line.size() - 2 and a > line[i + 1][0]:
		i += 1
	var p: Array = line[i]
	var q: Array = line[i + 1]
	return p[1] + (a - p[0]) / (q[0] - p[0]) * (q[1] - p[1])


## A panel's inside: how far forward of the body's middle it stands. way is -1 for the front, 1 for the back.
class Face extends RefCounted:
	var way := -1.0
	var cx := 12.0
	var ok := false
	var up: Array = []              ## how far out it stands at its heights, bottom to top: [[height, how far], ...]
	var back: Array = []            ## how far it has curved back, from its middle out: [[across, how far], ...]
	var off := 0.0

	func _init(tris: PackedFloat64Array, p_way: float, p_cx: float, half: float, z0: float, z1: float, falls: bool) -> void:
		way = p_way
		cx = p_cx
		var all: Array = []                                  # the corners of everything it has to clear: across, height, how far out
		for t in range(0, tris.size(), 9):
			var top := maxf(tris[t + 2], maxf(tris[t + 5], tris[t + 8]))
			var low_z := minf(tris[t + 2], minf(tris[t + 5], tris[t + 8]))
			var near := minf(absf(tris[t] - cx), minf(absf(tris[t + 3] - cx), absf(tris[t + 6] - cx)))
			var out := maxf(way * (tris[t + 1] - CY), maxf(way * (tris[t + 4] - CY), way * (tris[t + 7] - CY)))
			if top < z0 or low_z > z1 or near > half or out < 0.0:
				continue
			for k in [t, t + 3, t + 6]:
				all.append([absf(tris[k] - cx), tris[k + 2], way * (tris[k + 1] - CY)])
		ok = not all.is_empty()
		if not ok:
			return
		var far: Array = []                                  # the one furthest out of those on it; of equals, the highest
		for on_it: bool in [true, false]:
			for p: Array in all:
				if on_it and not (z0 - 1e-6 <= p[1] and p[1] <= z1 + 1e-6 and p[0] <= half + 1e-6):
					continue
				if far.is_empty() or roundi(p[2] * 1e6) > roundi(far[2] * 1e6) or (roundi(p[2] * 1e6) == roundi(far[2] * 1e6) and p[1] > far[1]):
					far = p
			if not far.is_empty():
				break
		var zm := minf(maxf(far[1], z0 + 0.25 * (z1 - z0)), z0 + 0.75 * (z1 - z0))
		var over := LowpolyArmor._hull(all.map(func(p: Array) -> Array: return [p[1], p[2]]), true)
		var most := maxf(far[2], LowpolyArmor._along(over, zm))
		var low := LowpolyArmor._along(over, z0)
		if falls:
			low = maxf(low, most - FALL * (zm - z0))
		up = [[z0, low], [zm, most], [z1, minf(most, LowpolyArmor._along(over, z1))]]
		var back_from := [[0.0, 0.0]]
		for p: Array in all:
			back_from.append([p[0], maxf(0.0, height(p[1]) - p[2])])
		var under := LowpolyArmor._hull(back_from, false)
		back = [[0.0, 0.0]]
		for x: float in [COLUMNS[0] * half, COLUMNS[1] * half, half]:
			var a: Array = back[-1]
			back.append([x, minf(LowpolyArmor._along(under, x), a[1] + CURVE * (x - a[0]))])
		back = LowpolyArmor._hull(back, false)
		var short := 0.0
		for p: Array in all:
			short = maxf(short, p[2] - height(p[1]) + curved(p[0]))
		off = GAP + short

	func height(z: float) -> float:
		return LowpolyArmor._ends(up, z)

	func curved(x: float) -> float:
		return LowpolyArmor._ends(back, x)

	## A place on it: x from the middle, and how far out of its inside.
	func at(x: float, z: float, out: float = 0.0) -> PackedFloat64Array:
		return Vec64.v(cx + x, CY + way * (height(z) - curved(absf(x)) + off + out), z)


## The part of a polygon [(x, z)] to the left of the line from a to b.
static func _cut(poly: Array, a: Array, b: Array) -> Array:
	var side := func(p: Array) -> float: return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
	var out: Array = []
	for i in poly.size():
		var p: Array = poly[i]
		var q: Array = poly[(i + 1) % poly.size()]
		var sp: float = side.call(p)
		var sq: float = side.call(q)
		if sp >= -1e-9:
			out.append(p)
		if (sp > 1e-9 and sq < -1e-9) or (sp < -1e-9 and sq > 1e-9):
			var f := sp / (sp - sq)
			out.append([p[0] + f * (q[0] - p[0]), p[1] + f * (q[1] - p[1])])
	return out


## A panel's polygons, [[corners, role], ...]: its face, its inside and its edge, by its left half's outline [(x, z)] and the
## same mirrored.
static func _panel(face: Face, outline: Array, thick: float, role: String) -> Array:
	var xs: Array = face.back.map(func(p: Array) -> float: return p[0])
	var zs: Array = face.up.map(func(p: Array) -> float: return p[0])
	for p: Array in outline:
		xs[-1] = maxf(xs[-1], p[0])
	xs[-1] += 1.0
	var cells: Array = []
	for i in xs.size() - 1:
		for j in zs.size() - 1:
			var c := [[xs[i], zs[j]], [xs[i + 1], zs[j]], [xs[i + 1], zs[j + 1]], [xs[i], zs[j + 1]]]
			for k in outline.size() - 1:
				if not c.is_empty():
					c = _cut(c, outline[k], outline[k + 1])
			var kept: Array = []
			for k in c.size():
				if absf(c[k][0] - c[k - 1][0]) + absf(c[k][1] - c[k - 1][1]) > 1e-6:
					kept.append(c[k])
			if kept.size() >= 3:
				cells.append(kept)
	var name_of := func(p: Array) -> Vector2i: return Vector2i(roundi(p[0] * 1e4), roundi(p[1] * 1e4))
	var edges := {}
	for c: Array in cells:
		for k in c.size():
			var p: Array = c[k]
			var q: Array = c[(k + 1) % c.size()]
			var a: Vector2i = name_of.call(p)
			var b: Vector2i = name_of.call(q)
			edges[Vector4i(a.x, a.y, b.x, b.y)] = [p, q]
	var polys: Array = []
	var put := func(pts: Array, flip: bool) -> void:
		if flip:
			pts.reverse()
		polys.append([pts, role])
	for side: float in [1.0, -1.0]:
		var turn := (side > 0.0) == (face.way > 0.0)
		for c: Array in cells:
			put.call(c.map(func(p: Array) -> PackedFloat64Array: return face.at(side * p[0], p[1], thick)), turn)
			put.call(c.map(func(p: Array) -> PackedFloat64Array: return face.at(side * p[0], p[1])), not turn)
		for e: Vector4i in edges:
			if edges.has(Vector4i(e.z, e.w, e.x, e.y)) or (e.x == 0 and e.z == 0):
				continue
			var p: Array = edges[e][0]
			var q: Array = edges[e][1]
			put.call([face.at(side * p[0], p[1]), face.at(side * q[0], q[1]), face.at(side * q[0], q[1], thick),
				face.at(side * p[0], p[1], thick)], turn)
	return polys


## How far from the middle a triangle (at t, of a flat list) reaches between two heights (0 if it is not there).
static func _reach(tris: PackedFloat64Array, t: int, cx: float, lo: float, hi: float) -> float:
	var out := 0.0
	for i in 3:
		var a := t + 3 * i
		var b := t + 3 * ((i + 1) % 3)
		var az := tris[a + 2]
		var bz := tris[b + 2]
		if lo <= az and az <= hi:
			out = maxf(out, absf(tris[a] - cx))
		for z: float in [lo, hi]:
			if (az - z) * (bz - z) < 0.0:
				out = maxf(out, absf(tris[a] + (z - az) / (bz - az) * (tris[b] - tris[a]) - cx))
	return out


## [polygons, notes], as LowpolyShapes.straps gives them; a panel's polygons are "stiff" (they never follow a clavicle).
static func armor(fit: LowpolyShapes.Fit, params: Dictionary, colors: Dictionary, name: String) -> Array:
	var p := LowpolyShapes.settings("armor", params)
	var thick := THICK[clampi(LowpolyShapes._whole(p["thick"], 2), 1, 3) - 1]
	var back := LowpolyShapes._text(p["back"])
	if not back in BACKS:
		back = "mesh"
	var made := LowpolyShapes.straps(fit, {"width": 2}, colors, name)
	if not (made[1] as Array).is_empty():
		return [[], made[1]]
	var polys: Array = made[0]
	var cx := fit.cx
	var z0 := fit.band(String(LENGTHS.get(LowpolyShapes._text(p["length"]), "belly")))[0]
	var line := fit.band("collar")[0]
	var z1 := line - TOP
	var wide := func(z: float) -> float:
		var m := 0.0
		for v: PackedFloat64Array in fit.section(z)[0]:
			m = maxf(m, absf(v[0] - cx))
		return m
	var half: float = WIDE * float(wide.call(fit.band("lower_chest")[1]))
	var low := minf(half, LOW * float(wide.call(z0)))
	var top := minf(0.5 * (float(wide.call(fit.band("collar")[1])) + float(wide.call(line))) + 1.6, half - 0.3)
	var outline := [[0.0, z0], [low - 0.5, z0], [low, z0 + 0.7], [half, maxf(z0 + 0.8, z1 - (1.0 - ARM) * (z1 - z0))],
		[top + 0.3, z1 - 1.0], [top, z1], [0.0, z1]]
	var under := fit.triangles(OVER)
	var tris := under.duplicate()
	for q: Dictionary in polys:
		var pts: PackedFloat64Array = q["pts"]
		for i in range(1, pts.size() / 3 - 1):
			for k in [0, i, i + 1]:
				tris.append_array(Vec64.at(pts, k))
	var front := Face.new(tris, -1.0, cx, half, z0, z1, true)
	var behind := Face.new(tris, 1.0, cx, half, z0, z1, false) if back != "straps" else null
	if not front.ok or (behind != null and not behind.ok):
		return [[], ["%s: no chest to lie on" % name]]
	var faces := _panel(front, outline, thick, "plate")
	if behind != null:
		var deep := thick if back == "panel" else MESH
		faces.append_array(_panel(behind, outline, deep, "back"))
		# a band across each side, clear of the flank: from inside one panel's edge, out to the side, and into the other's
		var zs := [z0 + BAND[0], z0 + BAND[1]]
		var x := low
		for t in range(0, under.size(), 9):
			x = maxf(x, _reach(under, t, cx, zs[0], zs[1]))
		x += BAND_OFF
		for side: float in [1.0, -1.0]:
			var run: Array = []
			for z: float in zs:
				var f := front.at(side * (low - 0.4), z, 0.5 * thick)
				var b := behind.at(side * (low - 0.4), z, 0.5 * deep)
				run.append([f, Vec64.v(cx + side * x, f[1] + 0.5, z), Vec64.v(cx + side * x, b[1] - 0.5, z), b])
			for k in 3:
				var q := [run[0][k], run[0][k + 1], run[1][k + 1], run[1][k]]
				if side < 0.0:
					q.reverse()
				faces.append([q, "strap"])
	for made_face: Array in faces:
		var flat := PackedFloat64Array()
		var shares: Array = []
		for v: PackedFloat64Array in made_face[0]:
			flat.append_array(v)
			shares.append({"chest": 1.0})
		polys.append({"pts": flat, "color": colors.get(made_face[1], Color.MAGENTA), "shares": shares, "stiff": true})
	return [polys, []]
