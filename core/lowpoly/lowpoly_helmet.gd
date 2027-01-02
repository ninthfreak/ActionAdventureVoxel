@tool
class_name LowpolyHelmet
extends RefCounted

## Helmets: a hat (GarmentItem.is_parts_hat) whose shell is made by a rule, sized to each head. The game's twin of
## lowpoly/helmet.py, checked against it corner by corner (tests/test_lowpoly.gd). Read that file for the reasoning.
##
## The values are GarmentItem.helmet: {sides, back, opening, strap, visor}. Hair is pressed flat under a helmet and what
## hangs is left off (HairSettings.under_helmet), and ears it covers are left out (covers_ears). Its parts, if it has any
## (a badge, a crest), are made on a shell of MADE size, standing on z 0, and stretched to the shell of the head it is on.

const ROLES: Array[String] = ["shell", "trim", "strap", "visor"]
const START_COLORS := {"shell": "blue 1", "trim": "warm gray 1", "strap": "warm gray 1", "visor": "cool gray 4"}
const DEFAULTS := {"sides": 1, "back": 1, "opening": 1, "strap": true, "visor": "none"}
const SIDE_LABELS: Array[String] = ["Above the ears", "Over the ears", "To the jaw", "Closed round the chin"]
const BACK_LABELS: Array[String] = ["High", "To the nape", "To the neck"]
const OPENING_LABELS: Array[String] = ["Small", "Usual", "Large", "Largest"]
const VISORS: Array[String] = ["none", "up", "down"]
const VISOR_LABELS: Array[String] = ["None", "Up", "Down"]
const SEE_THROUGH := 0.38          ## how much of the visor's color shows over what is behind it

const GAP := 0.35
const THICK := 0.45
const POWER := 2.5
const CX := 12.0
const MID := 12.3                  ## the middle, front to back: the plane of the ears
const BASE := 34.5
const SIDES: Array[float] = [35.0, 30.7, 28.2, 25.9]
const BACK: Array[float] = [31.5, 29.2, 27.2]
const BROW := 36.9
const BROW_STEP := 0.35
const HALF := 6.3
const HALF_STEP := 0.45
const CORNER := 0.9
const BAR := 29.4
const BAR_STEP := 0.5
const HIGH := 8.9
const DOME: Array[float] = [72.0, 52.0, 33.0]
const MADE: Array[float] = [8.9, 8.2, 9.35]
const VISOR_OFF := 0.35
const VISOR_PAST := 9.0
const VISOR_LOW := 29.2
const VISOR_UP := 72.0
const PIVOT: Array[float] = [0.0, 35.6]
const ARM: Array[float] = [36.1, 34.6]
const STRAP_Y: Array[float] = [-2.7, -1.6]
const STRAP_OFF := 0.18
const BOTTOM := 26.0


## The values as they are built: every one there, and each within what there is.
static func clean(raw: Variant) -> Dictionary:
	var p: Dictionary = raw if raw is Dictionary else {}
	var out := {}
	for key: String in ["sides", "back", "opening"]:
		var v: Variant = p.get(key, DEFAULTS[key])
		out[key] = clampi(int(v) if (v is int or v is float) else int(DEFAULTS[key]), 0, 2 if key == "back" else 3)
	out["strap"] = bool(p["strap"]) if p.get("strap") is bool else true
	out["visor"] = String(p["visor"]) if p.get("visor") is String and VISORS.has(p["visor"]) else "none"
	return out


static func is_helmet(item: GarmentItem) -> bool:
	return item != null and item.is_parts_hat() and not item.helmet.is_empty()


static func covers_ears(item: GarmentItem) -> bool:
	return is_helmet(item) and int(clean(item.helmet)["sides"]) >= 1


## The smooth form: half its width, its depth to the front and to the back, and its dome's height over BASE.
class Form extends RefCounted:
	var w := 0.0
	var f := 0.0
	var b := 0.0
	var h := 0.0

	static func of(p_w: float, p_f: float, p_b: float, p_h: float) -> Form:
		var out := Form.new()
		out.w = p_w
		out.f = p_f
		out.b = p_b
		out.h = p_h
		return out

	func grown(by: float) -> Form:
		return Form.of(w + by, f + by, b + by, h + by)

	## How far out a place is, level: 1 is on the wall.
	func out_of(x: float, y: float) -> float:
		return pow(absf(x) / w, POWER) + pow(absf(y) / (f if y < 0.0 else b), POWER)

	## How far in the form has drawn at a height, as a share of the wall's.
	func share(z: float) -> float:
		var up := minf(maxf(0.0, z - BASE) / h, 1.0)
		return pow(1.0 - pow(up, POWER), 1.0 / POWER)

	func reach(theta: float) -> float:
		return pow(out_of(sin(theta), -cos(theta)), -1.0 / POWER)

	func at(theta: float, z: float) -> PackedFloat64Array:
		var r := reach(theta) * share(z)
		return Vec64.v(CX + r * sin(theta), MID - r * cos(theta), z)

	## The angle from the front at which the wall is x from the middle.
	func angle(x: float) -> float:
		var lo := 0.0
		var hi := 0.5 * PI
		for i in 40:
			var m := 0.5 * (lo + hi)
			if reach(m) * sin(m) < x:
				lo = m
			else:
				hi = m
		return hi


## The smallest form that holds these corners of a head (at the head's own heights), GAP clear of them.
static func round_head(points: Array) -> Form:
	var wide := 0.0
	var front := -INF
	var back := -INF
	for p: PackedFloat64Array in points:
		wide = maxf(wide, absf(p[0] - CX))
		front = maxf(front, -(p[1] - MID))
		back = maxf(back, p[1] - MID)
	var form := Form.of(wide + GAP, front + GAP, back + GAP, 1.0)
	var grow := 0.0
	for p: PackedFloat64Array in points:
		var room := 1.0 - pow((p[2] - BASE + GAP) / HIGH, POWER) if p[2] > BASE else 1.0   # what the dome leaves there
		grow = maxf(grow, form.out_of(p[0] - CX, p[1] - MID) / room)
	grow = pow(grow, 1.0 / POWER)
	if grow > 1.0:
		form.w *= grow
		form.f *= grow
		form.b *= grow
	form.h = HIGH
	return form


## The form on a dressed figure's head, or null where there is no head.
static func form_on(f: LowpolyFigure, raise: float) -> Form:
	var points: Array = []
	for poly: Dictionary in f.polygons:
		if bool(poly["hidden"]) or String(poly["piece"]) != "head" or String(poly["at"]) == "ear":
			continue
		for k in poly["corners"]:
			var p := f.point64(k)
			points.append(Vec64.v(p[0], p[1], p[2] - raise))
	return null if points.is_empty() else round_head(points)


## The shell's edge, half way round: [theta, its height] each, the front first.
static func _edge(form: Form, p: Dictionary) -> Array:
	var opening := int(p["opening"])
	var sides := int(p["sides"])
	var top := BROW + BROW_STEP * opening
	var side := SIDES[sides]
	var back := BACK[int(p["back"])]
	var t := form.angle(HALF + HALF_STEP * opening)
	var turn := func(k: float) -> float: return t + k * (PI - t)
	return [[0.0, top], [0.4 * t, top], [0.8 * t, top], [t, top - CORNER], [t, side + 0.6 if sides == 1 or sides == 2 else side],
		[turn.call(0.1), side], [turn.call(0.28), side], [turn.call(0.44), 0.5 * (side + back)], [turn.call(0.6), back],
		[turn.call(0.8), back], [PI, back]]


## The shell's faces: [corners, role] each.
static func _shell(form: Form, p: Dictionary) -> Array:
	var half := _edge(form, p)
	var inner := form.grown(-THICK)
	var out: Array = []
	var brow := BROW + BROW_STEP * int(p["opening"])
	var rings: Array[float] = []
	for d in DOME:
		var z := BASE + form.h * sin(deg_to_rad(d))
		if z > brow + 0.5:
			rings.append(z)
	var put := func(corners: Array, inside: bool, keep: bool) -> void:
		if not keep:
			corners.reverse()
		out.append([corners, "trim" if inside else "shell"])
	var column := func(g: Form, t: float, low: float) -> Array:
		var k := g.h / form.h
		var up: Array = []
		for z in rings:
			up.append(g.at(t, BASE + (z - BASE) * k))
		for z: float in [brow, BASE, 31.5]:
			up.append(g.at(t, maxf(z, low)))
		up.append(g.at(t, low))
		return up
	for side: float in [1.0, -1.0]:
		for pair in [[form, true], [inner, false]]:
			var g: Form = pair[0]
			var outside: bool = pair[1]
			var cols: Array = half.map(func(e: Array) -> Array: return column.call(g, side * float(e[0]), float(e[1])))
			var apex := Vec64.v(CX, MID, BASE + g.h)
			for c in cols.size() - 1:
				var a: Array = cols[c]
				var b: Array = cols[c + 1]
				put.call([apex, a[0], b[0]], not outside, (side > 0.0) == outside)
				for i in a.size() - 1:
					put.call([a[i], a[i + 1], b[i + 1], b[i]], not outside, (side > 0.0) == outside)
		for c in half.size() - 1:                            # the strip along the edge
			var t := side * float(half[c][0])
			var u := side * float(half[c + 1][0])
			var z: float = half[c][1]
			var y: float = half[c + 1][1]
			put.call([form.at(t, z), inner.at(t, z), inner.at(u, y), form.at(u, y)], true, side > 0.0)
		if int(p["sides"]) == 3:                             # the chin bar
			var high := BAR - BAR_STEP * int(p["opening"])
			var low := SIDES[3]
			for c in 3:
				var a := side * float(half[c][0])
				var b := side * float(half[c + 1][0])
				put.call([form.at(a, high), form.at(a, low), form.at(b, low), form.at(b, high)], false, side > 0.0)
				put.call([inner.at(a, high), inner.at(a, low), inner.at(b, low), inner.at(b, high)], true, side < 0.0)
				put.call([form.at(a, high), form.at(b, high), inner.at(b, high), inner.at(a, high)], true, side > 0.0)
				put.call([form.at(a, low), inner.at(a, low), inner.at(b, low), form.at(b, low)], true, side > 0.0)
	return out


## The visor, seen from both sides, its two arms and their pivots.
static func _visor(form: Form, p: Dictionary) -> Array:
	var g := form.grown(VISOR_OFF)
	var opening := int(p["opening"])
	var t := form.angle(HALF + HALF_STEP * opening) + deg_to_rad(VISOR_PAST)
	var low := BAR - BAR_STEP * opening - 0.5 if int(p["sides"]) == 3 else VISOR_LOW
	var grid: Array = []
	for z: float in [BROW + BROW_STEP * opening + 0.5, ARM[0], ARM[1], low]:
		grid.append(range(-4, 5).map(func(k: int) -> PackedFloat64Array: return g.at(k * t / 4.0, z)))
	for side: float in [1.0, -1.0]:
		for z in ARM:
			grid.append([t, 0.5 * (t + 0.5 * PI), 0.5 * PI].map(func(u: float) -> PackedFloat64Array: return g.at(side * u, z)))
	if String(p["visor"]) == "up":
		var cy := MID + PIVOT[0]
		var cz := PIVOT[1]
		var a := deg_to_rad(VISOR_UP)
		var turned := grid.map(func(row: Array) -> Array: return row.map(func(v: PackedFloat64Array) -> PackedFloat64Array:
			return Vec64.v(v[0], cy + ((v[1] - cy) * cos(a) + (v[2] - cz) * sin(a)), cz + ((v[2] - cz) * cos(a) - (v[1] - cy) * sin(a)))))
		var out_by := 1.0                                    # moved out from its pivots until it is clear of the dome
		while out_by < 1.5 and _touches(turned, g, cy, cz, out_by):
			out_by += 0.01
		grid = turned.map(func(row: Array) -> Array: return row.map(func(v: PackedFloat64Array) -> PackedFloat64Array:
			return Vec64.v(v[0], cy + out_by * (v[1] - cy), cz + out_by * (v[2] - cz))))
	var out: Array = []
	var both := func(a: Array, b: Array, k: int, role: String) -> void:
		out.append([[a[k], b[k], b[k + 1], a[k + 1]], role])
		out.append([[a[k + 1], b[k + 1], b[k], a[k]], role])
	for i in [4, 6]:
		for k in 2:
			both.call(grid[i], grid[i + 1], k, "trim")
	for i in 3:
		for k in 8:
			both.call(grid[i], grid[i + 1], k, "visor")
	for side: float in [1.0, -1.0]:
		var ring := func(x: float) -> Array: return range(8).map(func(k: int) -> PackedFloat64Array:
			return Vec64.v(CX + side * x, MID + PIVOT[0] + 0.95 * cos(PI * (k + 0.5) / 4), PIVOT[1] + 0.95 * sin(PI * (k + 0.5) / 4)))
		var a: Array = ring.call(form.w - 0.5)
		var b: Array = ring.call(form.w + 0.75)
		var made: Array = [b.duplicate()]
		for k in 8:
			made.append([a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]])
		for q: Array in made:
			if side < 0.0:
				q.reverse()
			out.append([q, "trim"])
	return out


static func _touches(rows: Array, g: Form, cy: float, cz: float, by: float) -> bool:
	for row: Array in rows:
		for v: PackedFloat64Array in row:
			if absf(v[0] - CX) >= 0.8 * g.w:
				continue
			var x := by * (v[0] - CX)
			var y := cy + by * (v[1] - cy) - MID
			var z := cz + by * (v[2] - cz)
			if g.out_of(x, y) + pow(maxf(0.0, z - BASE) / g.h, POWER) < 1.0:
				return true
	return false


## How far the head reaches from its middle at a depth and a height.
static func _across(head: LowpolyLibrary.Head, y: float, z: float) -> float:
	var i := 0
	while i < head.ring_z.size() - 2 and not (head.ring_z[i + 1] - 1e-9 <= z and z <= head.ring_z[i] + 1e-9):
		i += 1
	var f := (head.ring_z[i] - z) / (head.ring_z[i] - head.ring_z[i + 1])
	var above := head.ring_points[i]
	var below := head.ring_points[i + 1]
	var n := above.size() / 3
	var best := 0.0
	for k in n:
		var m := (k + 1) % n
		var ax := (1.0 - f) * above[3 * k] + f * below[3 * k]
		var ay := (1.0 - f) * above[3 * k + 1] + f * below[3 * k + 1]
		var bx := (1.0 - f) * above[3 * m] + f * below[3 * m]
		var by := (1.0 - f) * above[3 * m + 1] + f * below[3 * m + 1]
		if (ay - y) * (by - y) <= 0.0 and absf(ay - by) > 1e-9:
			best = maxf(best, absf(ax + (y - ay) / (by - ay) * (bx - ax) - CX))
	return best


## The chin strap: down the head's own side in front of the ear, and across under the chin.
static func _strap(head: LowpolyLibrary.Head, p: Dictionary) -> Array:
	var side_low := SIDES[int(p["sides"])]
	var zs: Array[float] = [side_low + 0.8]
	for z in head.ring_z:
		if z < side_low + 0.5:
			zs.append(z)
	var ys: Array[float] = [MID + STRAP_Y[0], MID + STRAP_Y[1]]
	var out: Array = []
	for side: float in [1.0, -1.0]:
		var line := func(off: float) -> Array:
			var rows: Array = []
			for r in zs.size():
				var last := r == zs.size() - 1
				rows.append(ys.map(func(y: float) -> PackedFloat64Array:
					var x := _across(head, y, zs[r])
					return Vec64.v(CX + side * (x + (0.6 * off if last else off)), y, zs[r] - off if last else zs[r])))
			rows.append(ys.map(func(y: float) -> PackedFloat64Array: return Vec64.v(CX, y, BOTTOM - off)))
			return rows
		var o: Array = line.call(STRAP_OFF)
		var i: Array = line.call(-0.1)
		for k in o.size() - 1:
			for q: Array in [[o[k][0], o[k + 1][0], o[k + 1][1], o[k][1]], [i[k][0], i[k + 1][0], o[k + 1][0], o[k][0]],
					[o[k][1], o[k + 1][1], i[k + 1][1], i[k][1]]]:
				if side < 0.0:
					q.reverse()
				out.append([q, "strap"])
	return out


## How the helmet's own space lies on a form: [its middle front to back, how much its parts are stretched across, front
## to back and up, the height of its z 0], at the head's own heights (as LowpolyHat.fit has a hat's).
static func fit_of(form: Form) -> Array:
	var outer := form.grown(THICK)
	return [MID + 0.5 * (outer.b - outer.f), outer.w / MADE[0], 0.5 * (outer.f + outer.b) / MADE[1], outer.h / MADE[2], BASE]


## The shell, strap and visor round a form, at the head's own heights: [corners, role] each. No head, no strap.
static func shell(item: GarmentItem, head: LowpolyLibrary.Head, form: Form) -> Array:
	var p := clean(item.helmet)
	var outer := form.grown(THICK)
	var out := _shell(outer, p)
	if bool(p["strap"]) and int(p["sides"]) < 3 and head != null:
		out.append_array(_strap(head, p))
	if String(p["visor"]) != "none":
		out.append_array(_visor(outer, p))
	return out


## The shell in the helmet's own space, round no head at all, for a picture of the item alone: {pts, color, role} each.
static func alone(item: GarmentItem, colors: Dictionary) -> Array:
	var form := Form.of(MADE[0] - THICK, MADE[1] - THICK, MADE[1] - THICK, MADE[2] - THICK)
	return in_own_space(shell(item, null, form), fit_of(form), colors)


## Polygons made round a form ([corners, role]), in the helmet's own space: {pts, color, role} each.
static func in_own_space(made: Array, how: Array, colors: Dictionary) -> Array:
	var out: Array = []
	for q: Array in made:
		var flat := PackedFloat64Array()
		for v: PackedFloat64Array in q[0]:
			flat.append_array(Vec64.v((v[0] - CX) / float(how[1]), (v[1] - float(how[0])) / float(how[2]), (v[2] - float(how[4])) / float(how[3])))
		out.append({"pts": flat, "color": colors.get(q[1], Color8(128, 128, 128)), "role": q[1]})
	return out


## A helmet's polygons on a dressed figure: as LowpolyHat.on_head.
static func on_head(f: LowpolyFigure, item: GarmentItem, colors: Dictionary, head: LowpolyLibrary.Head, raise: float) -> Array:
	var form := form_on(f, raise)
	if form == null:
		return [[], ["no head to wear it on"]]
	var all: Array = []                                      # [corners, color, role]
	for q: Array in shell(item, head, form):
		all.append([q[0], colors.get(q[1], Color8(128, 128, 128)), q[1]])
	var how := fit_of(form)
	for q in HeldItemShape.polygons(item, colors, MADE[0] / MADE[1]):
		var flat: PackedFloat64Array = q["pts"]
		var corners: Array = []
		for k in flat.size() / 3:
			corners.append(Vec64.v(CX + flat[3 * k] * float(how[1]), float(how[0]) + flat[3 * k + 1] * float(how[2]),
				BASE + flat[3 * k + 2] * float(how[3])))
		all.append([corners, q["color"], ""])
	var out: Array = []
	for q: Array in all:
		var corners: Array = q[0]
		var kept: Array = []
		for i in corners.size():
			if Vec64.norm(Vec64.sub(corners[i], corners[i - 1])) > 1e-6:
				kept.append(corners[i])
		if kept.size() < 3:
			continue
		var n := Vec64.v(0.0, 0.0, 0.0)
		for i in kept.size():
			n = Vec64.add(n, Vec64.cross(kept[i], kept[(i + 1) % kept.size()]))
		if Vec64.norm(n) < 1e-9:
			continue
		var w := PackedFloat64Array()
		var shares: Array = []
		for v: PackedFloat64Array in kept:
			w.append_array(Vec64.v(v[0], v[1], v[2] + raise))
			shares.append({"head": 1.0})
		var made := {"pts": w, "shares": shares, "color": q[1], "part": "head"}
		if String(q[2]) == "visor":
			made["see_through"] = SEE_THROUGH
		out.append(made)
	return [out, []]
