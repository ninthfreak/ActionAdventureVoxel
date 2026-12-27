@tool
class_name LowpolyDrawn
extends RefCounted

## Shapes of their own, fixed at a place on the figure: the beard, the ponytail, the bun, horns and pauldrons
## (the owner's choice, 2026-11: fixed types with a few settings each, in place of the voxel figure's drawn cells).
## lowpoly/drawn.py, which this follows step for step in full precision (Vec64), checked against it corner by corner.
##
## Every type is built the same way: its settings give a few cross-sections (each an oval: where it is, how wide, how
## thick), joined into one closed low-poly piece (a loft); a section with no width is a point. A section is placed in
## its anchor's own directions: a across (outward at a shoulder), b out from the anchor, c the third direction.
##
##   beard       the character's own (two values, not an item: CharacterDef.beard_hang, beard_tip): how far it hangs
##               below the chin and its tip, blunt to pointed, or spreading; one piece with the facial hair it grows
##               from. With hair on the cheeks it grows from the whole jaw (jaw_beard; spreading, spread_beard);
##               otherwise from under the lower lip, over the chin (chin_beard; spreading is drawn blunt there)
##   ponytail    from the back of the head, clear of the back and the hair: height, length, thickness, tie
##   bun         on top, at the back or at the nape: position, size
##   horns       a pair, from the brow: length, curve, spread, thickness
##   pauldrons   a pair, one on each shoulder: size, drop. Each bends between the chest and its upper arm (an arm is
##               one rigid piece at the shoulder, so a pauldron following it alone turns under the armpit).

const SIDES := 8                     ## points round every section
const CLEAR := 0.35                  ## how far a beard or a tail stays off what it hangs over
const CX := 12.0
const CY := 12.0
const GRAY := Color8(128, 128, 128)
# The character's own beard (owner, 2026-12): a hang (how far it hangs below the chin, 1 to 5) and a tip (0 blunt to 3
# pointed), one piece with the facial hair it grows from: its top lies on that hair along the beard's own edge on the
# face, and it grows fuller toward the jaw, so no line shows where the two meet. With hair on the cheeks it wraps the
# whole jaw back to the ears (jaw_beard); otherwise it grows from under the lower lip, over the chin (chin_beard).
# lowpoly/drawn.py says how.
const CHIN_Z := 26.0                 ## the head's lowest ring: a beard hangs beard_length below it (head heights)
const JAW_Z := 27.5                  ## the jaw beard's rows on the face end here, at the jaw (head heights)
const JAW_BACK := 0.6                ## its back at the jaw, this far in front of the head's depth center (the ear is just behind)
const EDGE_LIFT := 0.06              ## at its top edge it lies this far over the facial hair it grows from
const SIDE_LIFT := 0.15              ## at the jaw it stands this far over it at the sides,
const CHIN_LIFT := 0.5               ## and this far at the chin: a beard is fullest at the chin
const SHARES: Array[float] = [0.1, 0.22, 0.36, 0.5, 0.64, 0.78, 0.9, 1.0]   ## its sections below the top, as shares of the way to the tip
## its half-width at each share, against the jaw's: by tip (blunt, tapered, narrow, pointed)
const PROFILE := [
	[0.99, 0.95, 0.89, 0.84, 0.79, 0.72, 0.62, 0.46],
	[0.99, 0.93, 0.83, 0.72, 0.61, 0.48, 0.35, 0.22],
	[0.98, 0.91, 0.79, 0.66, 0.52, 0.37, 0.22, 0.10],
	[0.98, 0.90, 0.76, 0.61, 0.46, 0.30, 0.14, 0.0],
]
## from the chin: against its width under the lip, wider over the chin first
const CHIN_PROFILE := [
	[1.14, 1.18, 1.14, 1.08, 1.0, 0.9, 0.76, 0.58],
	[1.14, 1.16, 1.08, 0.96, 0.82, 0.64, 0.46, 0.28],
	[1.13, 1.14, 1.04, 0.9, 0.72, 0.52, 0.32, 0.14],
	[1.12, 1.12, 1.0, 0.84, 0.64, 0.42, 0.2, 0.0],
]
const CHIN_HALF := 2.5               ## the beard from the chin: its half-width under the lip
const CHIN_DEPTH := 2.4              ## and how far its back is behind its front there (in the face)
const CHIN_N := 16                   ## points round each of its sections
const CHIN_SQUARE := 2.6             ## its sections' roundness: 2 an ellipse, more is boxier
const CHIN_TOP := 0.22               ## down to this share, it goes from its outline under the lip to its sections
const BULGE := 0.45                  ## how far its front stands forward of a straight line from its top to its tip, at most
const CHIN_BULGE := 0.72             ## the same, from the chin
const TIP_THICK: Array[float] = [1.3, 1.1, 0.9, 0.6]   ## how thick it is at the tip, front to back, by tip
const LEAST := 1.0                   ## the least a section is thick, front to back
# The spreading beard (FacialHairSettings.SPREADING; owner, 2026-12, on Karl Marx's and Ultron's human form's: "Their
# beards just go out"). From the jaw only: from the chin it is drawn blunt. spread_beard.
const SPREAD_SLOPE := 0.25           ## each side goes out this far for each unit down, from the top edge's widest point
const SPREAD_THICK := 4.0            ## how deep its end is, front to back
const SPREAD_SQUARE := 2.2           ## its end's roundness in front: 2 an ellipse, more is boxier (flat on the chest behind)
const SPREAD_N := 48                 ## its end's outline: this many edges round the front
const SPREAD_ARC := 1.5              ## its end's corners, and its back on the chest, this much higher than its middle in front
const SPREAD_ROLL := 1.5             ## its end is rolled under by a quarter circle this big, all round
const SPREAD_SHARES: Array[float] = [0.12, 0.25, 0.38, 0.5, 0.62, 0.75, 0.88, 1.0]   ## its sections from the jaw to the end
const SPREAD_TURNS: Array[float] = [35.0, 65.0, 90.0]   ## the rolled end's sections: degrees round the quarter circle

static var X := PackedFloat64Array([1.0, 0.0, 0.0])
static var Y := PackedFloat64Array([0.0, 1.0, 0.0])
static var Z := PackedFloat64Array([0.0, 0.0, 1.0])


static func _sec(a: float, b: float, c: float, w: float, t: float, role: String) -> Dictionary:
	return {"a": a, "b": b, "c": c, "w": maxf(0.0, w), "t": maxf(0.0, t), "role": role}


# ------------------------------------------------------------------------------------------------- types ---

## The settings a character's beard is built from: its hang and tip, and its facial hair ({area: length}): from the
## jaw with hair on the cheeks, else from the chin; and how far that hair stands off the face where it grows (steps of
## bulk).
static func beard_params(hang: int, tip: int, values: Dictionary) -> Dictionary:
	var worn := FacialHairSettings.clean(values)
	var jaw := worn.has("cheeks")
	var grows := String(worn.get("cheeks" if jaw else "goatee", ""))
	return {"hang": hang, "tip": tip, "from": "jaw" if jaw else "chin",
		"steps": float(LowpolyFacialHair.STEPS.get(grows, 0.0))}


## How far a beard hangs below the chin (the head's lowest ring), for a hang of 1 to 5.
static func beard_length(hang: int) -> float:
	return 2.0 + 2.0 * clampi(hang, 1, 5)


## The character's beard on the dressed figure (beard_params): its polygons, [] for no hang.
static func beard(fit: LowpolyShapes.Fit, params: Dictionary, colors: Dictionary) -> Array:
	var hang := clampi(int(params.get("hang", 0)), 0, 5)
	var tip := clampi(int(params.get("tip", FacialHairSettings.DEFAULT_TIP)), 0, FacialHairSettings.TIP_MAX)
	if hang < 1:
		return []
	var m := LowpolyHood.Measure.of(fit)
	var P := PackedFloat64Array()
	for poly in fit.figure.polygons:
		if bool(poly["hidden"]) or String(poly["piece"]) == "head" \
				or RegionMap.key_band(String(poly.get("region", ""))) == "neck":
			continue
		for k in poly["corners"]:
			P.append_array(fit.figure.point64(k))
	var lift := float(params.get("steps", 0.0)) * LowpolyAssembler.BULK_UNIT
	var made := jaw_beard(m, hang, tip, P, lift) if String(params.get("from", "")) == "jaw" \
		else chin_beard(m, hang, tip, P, lift)
	return loft_rings(made[0], made[1], colors.get("hair", GRAY), {"head": 1.0})


## The dressed head's ring at a head height, as figure points (between its two rings either side).
static func _ring_at(m: LowpolyHood.Measure, zh: float) -> Array:
	var n := m.head_z.size()
	if zh >= m.head_z[0]:
		return (m.head_rings[0] as Array).duplicate()
	if zh <= m.head_z[n - 1]:
		return (m.head_rings[n - 1] as Array).duplicate()
	var i := 0
	while not (m.head_z[i + 1] <= zh and zh <= m.head_z[i]):
		i += 1
	var f := (m.head_z[i] - zh) / (m.head_z[i] - m.head_z[i + 1])
	var out: Array = []
	for k in (m.head_rings[i] as Array).size():
		var a: PackedFloat64Array = m.head_rings[i][k]
		var b: PackedFloat64Array = m.head_rings[i + 1][k]
		out.append(Vec64.add(Vec64.mul(a, 1.0 - f), Vec64.mul(b, f)))
	return out


## How far from (cx, cy), the way (dx, dy) points (across and depth), a closed ring of points reaches: its farthest
## crossing, 0 if none.
static func _ray(ring: Array, cx: float, cy: float, dx: float, dy: float) -> float:
	var best := 0.0
	var n := ring.size()
	for i in n:
		var p: PackedFloat64Array = ring[i]
		var q: PackedFloat64Array = ring[(i + 1) % n]
		var ax := p[0] - cx
		var ay := p[1] - cy
		var ex := q[0] - p[0]
		var ey := q[1] - p[1]
		var den := dx * (-ey) - dy * (-ex)
		if absf(den) < 1e-12:
			continue
		var t := (ax * (-ey) - ay * (-ex)) / den
		var u := (dx * ay - dy * ax) / den
		if u >= -1e-9 and u <= 1.0 + 1e-9 and t > best:
			best = t
	return best


## How far forward the figure under a beard's section reaches (the least depth of the corners P within a unit of its
## height and most of its half-width a across), CLEAR in front of it; far back if nothing is there.
static func _chest(P: PackedFloat64Array, z: float, a: float) -> float:
	var reach := maxf(a * 0.85, 0.6)
	var nearest := INF
	for j in P.size() / 3:
		if absf(P[3 * j + 2] - z) <= 1.0 and absf(P[3 * j] - CX) <= reach:
			nearest = minf(nearest, P[3 * j + 1])
	return (nearest if nearest < INF else 99.0) - CLEAR


## The ways out from (CX, cy) the jaw beard's corners lie, each [dx, dy], in order round from the figure's left: at the
## head's own corners down the face and halfway between them, where the head's side meets the cut in front of the
## ear, two on the cut, the right side the mirror of the left, and the middle of the cut.
static func _strands(m: LowpolyHood.Measure, cy: float, ear_back: float) -> Array:
	var ring := _ring_at(m, 29.0)
	var n := ring.size()
	var left: Array = []                                 # [x, y]
	for i in n:
		var a: PackedFloat64Array = ring[i]
		var b: PackedFloat64Array = ring[(i + 1) % n]
		if a[0] < CX - 1e-6 or a[1] > ear_back:
			continue
		left.append([a[0], a[1]])
		if b[1] <= ear_back:
			left.append([0.5 * (a[0] + b[0]), 0.5 * (a[1] + b[1])])
		else:
			var f := (ear_back - a[1]) / (b[1] - a[1])
			left.append([a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f])
			break
	var xb := float(left[left.size() - 1][0])
	left.append([CX + (xb - CX) * 0.6, ear_back])
	left.append([CX + (xb - CX) * 0.25, ear_back])
	var pts: Array = left.duplicate()
	for q in left:
		if absf(float(q[0]) - CX) > 1e-6:
			pts.append([2.0 * CX - float(q[0]), float(q[1])])
	pts.append([CX, ear_back])
	var keyed: Array = []                                # [angle, dx, dy]
	for q in pts:
		var dx := float(q[0]) - CX
		var dy := float(q[1]) - cy
		var length := sqrt(dx * dx + dy * dy)
		dx /= length
		dy /= length
		keyed.append([fposmod(atan2(-dy, dx) - 1e-9, 2.0 * PI), dx, dy])
	keyed.sort_custom(func(p: Array, q: Array) -> bool: return float(p[0]) < float(q[0]))
	var out: Array = []
	for k in keyed:
		out.append([float(k[1]), float(k[2])])
	return out


static func _angle(x: float, y: float) -> float:
	return atan2(absf(x - CX), -(y - CY))


## How high the beard's edge is on the face, along the strand from (CX, cy) the way (dx, dy) points: the cheek line
## (LowpolyFacialHair.CHEEK_LINE, then the sideburn's foot) between its points, at its first point under the mouth, at
## its last on round to the cut.
static func _edge(m: LowpolyHood.Measure, cy: float, dx: float, dy: float) -> float:
	var ring := _ring_at(m, 30.0)
	var a: PackedFloat64Array = ring[0]
	var b: PackedFloat64Array = ring[1]
	var f := LowpolyFacialHair.MOUTH_ROOM / absf(b[0] - a[0])
	var line: Array = [float(LowpolyFacialHair.CHEEK_LINE[0]), float(LowpolyFacialHair.CHEEK_LINE[1]),
		float(LowpolyFacialHair.CHEEK_LINE[2]), m.head_z[3]]
	var knots: Array = [[_angle(a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f), line[0]]]
	for j in [1, 2, 3]:
		var corner: PackedFloat64Array = ring[j]
		knots.append([_angle(corner[0], corner[1]), line[j]])
	var r := _ray(ring, CX, cy, dx, dy)
	var phi := _angle(CX + r * dx, cy + r * dy)
	if phi < float(knots[0][0]):
		return float(knots[0][1])
	if phi >= float(knots[3][0]):
		return float(knots[3][1])
	var k := 0
	for i in 4:
		if float(knots[i][0]) <= phi:
			k = i
	var p0 := float(knots[k][0])
	var h0 := float(knots[k][1])
	return h0 + (float(knots[k + 1][1]) - h0) * (phi - p0) / (float(knots[k + 1][0]) - p0)


## The jaw beard's rings on the face, top to the jaw: [rings, centers, ear_back, cy, dirs]. lowpoly/drawn.py _jaw_top
## says how. (CX, cy): the center its strands go out from, the ways dirs ([dx, dy] each).
static func _jaw_top(m: LowpolyHood.Measure, lift: float) -> Array:
	var dz := m.dz
	var ear_back := CY - JAW_BACK
	var front_jaw := INF
	for p in _ring_at(m, JAW_Z):
		front_jaw = minf(front_jaw, (p as PackedFloat64Array)[1])
	var cy := 0.5 * (front_jaw + ear_back)
	var dirs := _strands(m, cy, ear_back)
	var edge: Array[float] = []
	for d in dirs:
		edge.append(_edge(m, cy, float(d[0]), float(d[1])))
	var rings: Array = []
	var centers: Array = []
	for s: float in [0.0, 0.5, 1.0]:                     # on the face: from its edge down to the jaw
		var ring: Array = []
		for i in dirs.size():
			var dx := float(dirs[i][0])
			var dy := float(dirs[i][1])
			var h := edge[i]
			var z := h + (JAW_Z - h) * s
			var zs: Array[float] = [z, h]
			for zr in m.head_z:
				if z < zr and zr < h:
					zs.append(zr)
			var reach := 0.0
			for zz in zs:
				reach = maxf(reach, _ray(_ring_at(m, zz), CX, cy, dx, dy))
			var front := maxf(0.0, -dy)
			var out := lift + EDGE_LIFT * (1.0 - s) + (SIDE_LIFT + (CHIN_LIFT - SIDE_LIFT) * front * front) * s
			ring.append(Vec64.v(CX + (reach + out) * dx, minf(cy + (reach + out) * dy, ear_back), z + dz))
		rings.append(ring)
		centers.append(Vec64.v(CX, cy, JAW_Z + dz))
	return [rings, centers, ear_back, cy, dirs]


## A beard grown from the whole jaw, ear to ear: [rings of points top to tip (one point for a pointed tip), their
## centers]. lowpoly/drawn.py jaw_beard says how; the spreading tip is spread_beard. P: the dressed figure's corners
## (flat), the head's and the neck's left out. lift: how far the facial hair it grows from stands off the face.
static func jaw_beard(m: LowpolyHood.Measure, hang: int, tip: int, P: PackedFloat64Array, lift: float) -> Array:
	if tip == FacialHairSettings.SPREADING:
		return spread_beard(m, hang, P, lift)
	var dz := m.dz
	var point := clampi(tip, 0, 3)
	var made := _jaw_top(m, lift)
	var rings: Array = made[0]
	var centers: Array = made[1]
	var ear_back := float(made[2])
	var top: Array = rings[2]
	var a0 := 0.0
	var front0 := INF
	for q in top:
		a0 = maxf(a0, absf((q as PackedFloat64Array)[0] - CX))
		front0 = minf(front0, (q as PackedFloat64Array)[1])
	var z0 := JAW_Z + dz
	var L := z0 - (CHIN_Z + dz - beard_length(hang))
	var rows: Array = []                                 # [share, figure z, half-width, back]
	for i in SHARES.size():
		var f := SHARES[i]
		var z := z0 - L * f
		var a := a0 * float(PROFILE[point][i])
		rows.append([f, z, a, minf(ear_back, _chest(P, z, maxf(a, 1.0)))])
	var tip_front := float(rows[rows.size() - 1][3]) - TIP_THICK[point]
	for row in rows:
		var f := float(row[0])
		var z := float(row[1])
		var a := float(row[2])
		var back := float(row[3])
		var front := minf(front0 + (tip_front - front0) * pow(f, 1.4) - BULGE * 4.0 * f * (1.0 - f), back - LEAST)
		if a <= 1e-6:
			rings.append([Vec64.v(CX, front + 0.4, z)])
			centers.append(Vec64.v(CX, front + 0.4, z))
			continue
		var ring: Array = []
		for q in top:
			var qq: PackedFloat64Array = q
			ring.append(Vec64.v(CX + (qq[0] - CX) * a / a0, minf(front + (qq[1] - front0), back), z))
		rings.append(ring)
		centers.append(Vec64.v(CX, 0.5 * (front + back), z))
	return [rings, centers]


## The jaw beard with the spreading tip: [rings of points top to end, their centers]. lowpoly/drawn.py spread_beard
## says how: its sides one straight line out from the top edge's widest point to a broad end, rounded in front, flat
## on the chest, its corners and its back higher than its middle in front, rolled under and closed by a point.
static func spread_beard(m: LowpolyHood.Measure, hang: int, P: PackedFloat64Array, lift: float) -> Array:
	var dz := m.dz
	var made := _jaw_top(m, lift)
	var rings: Array = made[0]
	var centers: Array = made[1]
	var ear_back := float(made[2])
	var dirs: Array = made[4]
	var top: Array = rings[0]
	var widest := 0
	for i in top.size():
		if absf((top[i] as PackedFloat64Array)[0] - CX) > absf((top[widest] as PackedFloat64Array)[0] - CX):
			widest = i
	var wt := absf((top[widest] as PackedFloat64Array)[0] - CX)
	var zt := (top[widest] as PackedFloat64Array)[2]
	for r in [1, 2]:                                     # on the face: never narrower than its sides
		var ring: Array = rings[r]
		var zsum := 0.0
		var a := 0.0
		for q in ring:
			zsum += (q as PackedFloat64Array)[2]
			a = maxf(a, absf((q as PackedFloat64Array)[0] - CX))
		var k := maxf(1.0, (wt + SPREAD_SLOPE * (zt - zsum / ring.size())) / a)
		var wider: Array = []
		for q in ring:
			var qq: PackedFloat64Array = q
			wider.append(Vec64.v(CX + (qq[0] - CX) * k, qq[1], qq[2]))
		rings[r] = wider
	var jaw: Array = rings[2]
	var ze := CHIN_Z + dz - beard_length(hang) + SPREAD_ROLL   # the middle of its end, before it is rolled under
	var wb := wt + SPREAD_SLOPE * (zt - (ze + SPREAD_ARC))
	var back := minf(ear_back, _chest(P, ze, wb))
	var e := 2.0 / SPREAD_SQUARE                         # its end: rounded in front, flat on the chest
	var outline: Array = []
	for k in SPREAD_N + 1:
		var f := PI * k / SPREAD_N
		outline.append(PackedFloat64Array([CX + wb * signf(cos(f)) * pow(absf(cos(f)), e),
			back - SPREAD_THICK * pow(absf(sin(f)), e)]))
	var ce_y := back - 0.45 * SPREAD_THICK
	var end: Array = []
	for d in dirs:                                       # lowest in front in the middle
		var dx := float(d[0])
		var dy := float(d[1])
		var r := _ray(outline, CX, ce_y, dx, dy)
		var x := CX + r * dx
		var y := ce_y + r * dy
		var u := absf(x - CX) / wb
		var v := (y - (back - SPREAD_THICK)) / SPREAD_THICK
		end.append(Vec64.v(x, minf(y, back), ze + SPREAD_ARC * minf(1.0, u * u + v * v)))
	for f in SPREAD_SHARES:                              # straight from the jaw to its end
		var ring: Array = []
		var zsum := 0.0
		var a := 0.0
		var front := INF
		for i in jaw.size():
			var q := Vec64.add(Vec64.mul(jaw[i], 1.0 - f), Vec64.mul(end[i], f))
			ring.append(q)
			zsum += q[2]
			a = maxf(a, absf(q[0] - CX))
			front = minf(front, q[1])
		var z := zsum / ring.size()
		var behind := minf(ear_back, _chest(P, z, maxf(a, 1.0)))
		var push := maxf(0.0, front - (behind - LEAST))   # forward over what is there, never thinner
		var placed: Array = []
		for q in ring:
			var qq: PackedFloat64Array = q
			placed.append(Vec64.v(qq[0], minf(qq[1] - push, behind), qq[2]))
		rings.append(placed)
		centers.append(Vec64.v(CX, ce_y, z))
	var last: Array = rings[rings.size() - 1]
	var ysum := 0.0
	var flat := -INF
	for q in last:
		ysum += (q as PackedFloat64Array)[1]
		flat = maxf(flat, (q as PackedFloat64Array)[1])
	var cr_y := ysum / last.size()
	for turn in SPREAD_TURNS:                            # its end rolled under
		var t := deg_to_rad(turn)
		var ring: Array = []
		var zsum := 0.0
		for q in last:
			var qq: PackedFloat64Array = q
			var vx := qq[0] - CX
			var vy := 0.0 if qq[1] > flat - 1e-3 else qq[1] - cr_y   # on the chest: it stays there
			var n := sqrt(vx * vx + vy * vy)
			var inset := minf(SPREAD_ROLL * (1.0 - cos(t)), 0.8 * n)
			var z := qq[2] - SPREAD_ROLL * sin(t)
			ring.append(Vec64.v(qq[0] - inset * (vx / maxf(n, 1e-9)), qq[1] - inset * (vy / maxf(n, 1e-9)), z))
			zsum += z
		rings.append(ring)
		centers.append(Vec64.v(CX, cr_y, zsum / ring.size()))
	last = rings[rings.size() - 1]                       # closed by a point under the middle, level with its lowest
	ysum = 0.0
	var low := INF
	for q in last:
		ysum += (q as PackedFloat64Array)[1]
		low = minf(low, (q as PackedFloat64Array)[2])
	var pt := Vec64.v(CX, ysum / last.size(), low)
	rings.append([pt])
	centers.append(pt)
	return [rings, centers]


static func _signed_pow(u: float, e: float) -> float:
	return signf(u) * pow(absf(u), e)


## A section of the beard from the chin: CHIN_N points round ([x, y]), half-width a, from front to back (depth).
static func _section(a: float, front: float, back: float) -> Array:
	var cy := 0.5 * (front + back)
	var h := 0.5 * (back - front)
	var e := 2.0 / CHIN_SQUARE
	var out: Array = []
	for k in CHIN_N:
		var f := 2.0 * PI * (k + 0.5) / CHIN_N
		out.append([CX + a * _signed_pow(cos(f), e), cy + h * _signed_pow(-sin(f), e)])
	return out


## A beard grown from under the lower lip, over the chin: [rings of points top to tip (one point for a pointed tip),
## their centers]. lowpoly/drawn.py chin_beard says how. P: the dressed figure's corners (flat), the head's and the
## neck's left out. lift: how far the chin's facial hair stands off the face (0 for none).
static func chin_beard(m: LowpolyHood.Measure, hang: int, tip: int, P: PackedFloat64Array, lift: float) -> Array:
	var dz := m.dz
	var point := 0 if tip == FacialHairSettings.SPREADING else clampi(tip, 0, 3)   # spreading: from the jaw only
	var front0 := INF
	for p in _ring_at(m, LowpolyFacialHair.MOUTH_FLOOR):
		front0 = minf(front0, (p as PackedFloat64Array)[1])
	front0 -= lift
	var a0 := CHIN_HALF
	var top: Array = []                                  # [x, y]
	for k in CHIN_N:
		var f := 2.0 * PI * (k + 0.5) / CHIN_N
		var u := cos(f)
		var v := -sin(f)
		top.append([CX + a0 * _signed_pow(u, 0.6), front0 + (0.0 if v < 0.0 else CHIN_DEPTH * pow(absf(v), 0.6))])
	var z0 := LowpolyFacialHair.MOUTH_FLOOR + dz
	var L := z0 - (CHIN_Z + dz - beard_length(hang))
	var back_top := front0 + CHIN_DEPTH
	var rows: Array = []                                 # [share, figure z, half-width, back]
	for i in SHARES.size():
		var f := SHARES[i]
		var z := z0 - L * f
		var a := a0 * float(CHIN_PROFILE[point][i])
		rows.append([f, z, a, _chest(P, z, maxf(a, 1.0))])
	var k_chest := -1
	for i in rows.size():
		if float(rows[i][3]) < back_top:
			k_chest = i
			break
	for i in rows.size():                                # the back: one line from the chin's to the chest
		if k_chest < 0 or i >= k_chest:
			rows[i][3] = minf(back_top, float(rows[i][3]))
		else:
			rows[i][3] = back_top + (float(rows[k_chest][3]) - back_top) * (z0 - float(rows[i][1])) \
				/ (z0 - float(rows[k_chest][1]))
	var tip_front := float(rows[rows.size() - 1][3]) - TIP_THICK[point]
	var first: Array = []
	for q in top:
		first.append(Vec64.v(float(q[0]), float(q[1]), z0))
	var rings: Array = [first]
	var centers: Array = [Vec64.v(CX, front0 + 1.2, z0)]
	for row in rows:
		var f := float(row[0])
		var z := float(row[1])
		var a := float(row[2])
		var back := float(row[3])
		var front := minf(front0 + (tip_front - front0) * pow(f, 1.4) - CHIN_BULGE * 4.0 * f * (1.0 - f), back - LEAST)
		if a <= 1e-6:
			rings.append([Vec64.v(CX, front + 0.4, z)])
			centers.append(Vec64.v(CX, front + 0.4, z))
			continue
		var sec := _section(a, front, back)
		var ring: Array = []
		for j in sec.size():
			var x := float(sec[j][0])
			if f <= CHIN_TOP:                            # from its outline under the lip into the sections
				var t := f / CHIN_TOP
				x = (1.0 - t) * (CX + (float(top[j][0]) - CX) * a / a0) + t * x
			ring.append(Vec64.v(x, float(sec[j][1]), z))
		rings.append(ring)
		centers.append(Vec64.v(CX, 0.5 * (front + back), z))
	return [rings, centers]


## The closed piece through rings of the same number of points, top to bottom (a ring of one point is a tip): one
## four-cornered polygon between each two rings, a cap on each end that is not a point. follows: what every corner
## follows.
static func loft_rings(rings: Array, centers: Array, color: Color, follows: Dictionary) -> Array:
	var part := ""
	var best := -INF
	for key in follows.keys():
		if float(follows[key]) > best:
			best = float(follows[key])
			part = String(key)
	var polys: Array = []
	var shares := func(n: int) -> Array:
		var out: Array = []
		for i in n:
			out.append(follows)
		return out
	for i in rings.size() - 1:
		var A: Array = rings[i]
		var B: Array = rings[i + 1]
		if B.size() == 1:
			for k in A.size():
				_put(polys, [A[k], A[(k + 1) % A.size()], B[0]], shares.call(3), color, part)
			continue
		for k in A.size():
			_put(polys, [A[k], A[(k + 1) % A.size()], B[(k + 1) % B.size()], B[k]], shares.call(4), color, part)
	_put(polys, _turned_ring(rings[0]), shares.call((rings[0] as Array).size()), color, part)
	var last: Array = rings[rings.size() - 1]
	if last.size() > 1:
		_put(polys, last.duplicate(), shares.call(last.size()), color, part)
	return outward(polys)


## A ring's points the other way round, from the same first point: a cap at the start of a piece.
static func _turned_ring(ring: Array) -> Array:
	var out: Array = [ring[0]]
	for k in range(ring.size() - 1, 0, -1):
		out.append(ring[k])
	return out


## A closed piece, its faces wound from its rings' own order (so that every edge is crossed once each way), turned to
## face out as a whole: if its volume comes out negative, every face is turned over. (A face turned on its own, by
## which side of the piece's axis it faces, went wrong where the piece is sheared: the shortest beard from the chin, a
## ponytail at many settings, each with a face turned in and so not drawn.)
static func outward(polys: Array) -> Array:
	var volume := 0.0
	for q in polys:
		var p: PackedFloat64Array = q["pts"]
		var n := p.size() / 3
		var first := Vec64.at(p, 0)
		for i in range(1, n - 1):
			volume += Vec64.dot(first, Vec64.cross(Vec64.at(p, i), Vec64.at(p, i + 1)))
	if volume < 0.0:
		for q in polys:
			var p: PackedFloat64Array = q["pts"]
			var turned := PackedFloat64Array()
			for i in range(p.size() / 3 - 1, -1, -1):
				turned.append_array(Vec64.at(p, i))
			q["pts"] = turned
			var shares: Array = (q["shares"] as Array).duplicate()
			shares.reverse()
			q["shares"] = shares
	return polys


## Sections, in the directions of the back of the head (b back, c up), from where the tail is tied.
static func ponytail(p: Dictionary) -> Array:
	var length := 4.0 + 2.5 * clampi(LowpolyShapes._whole(p["length"], 3), 1, 5)
	var W := 2.4 + 0.8 * clampi(LowpolyShapes._whole(p["thickness"], 2), 1, 3)
	var root := "tie" if LowpolyShapes._flag(p["tie"]) else "hair"
	var path := [[-0.6, 0.0, 0.6, 0.55, root], [0.5, -0.1, 0.65, 0.6, "hair"], [1.4, -0.55, 0.95, 0.75, "hair"],
		[1.9, -0.3 * length, 1.0, 0.75, "hair"], [1.5, -0.58 * length, 0.85, 0.65, "hair"],
		[0.6, -0.82 * length, 0.55, 0.45, "hair"], [0.0, -length, 0.0, 0.0, "hair"]]
	var out: Array = []
	for e in path:
		out.append(_sec(0.0, float(e[0]), float(e[1]), W * float(e[2]), W * float(e[3]), String(e[4])))
	return out


## Sections along the way out of the head (b), round.
static func bun(p: Dictionary) -> Array:
	var R := 1.6 + 0.5 * clampi(LowpolyShapes._whole(p["size"], 2), 1, 3)
	var c := 1.2 if LowpolyShapes._text(p["position"]) == "top" else 0.0      # on top, a little toward the back
	var out: Array = []
	for e in [[-0.5, 1.2], [0.2, 1.85], [0.9, 2.0], [1.55, 1.5], [1.95, 0.0]]:
		out.append(_sec(0.0, float(e[0]) * R, c, float(e[1]) * R, float(e[1]) * R, "hair"))
	return out


## Sections of the left horn, in the brow's directions (b forward, c up); the right one is its mirror.
static func horns(p: Dictionary) -> Array:
	var length := 2.0 + 1.5 * clampi(LowpolyShapes._whole(p["length"], 2), 1, 5)
	var curve := clampi(LowpolyShapes._whole(p["curve"], 1), 0, 3)
	var spread := clampi(LowpolyShapes._whole(p["spread"], 1), 0, 3)
	var D := 1.0 + 0.4 * clampi(LowpolyShapes._whole(p["thickness"], 2), 1, 3)
	var at := Vec64.v(3.0 + 0.5 * spread, -1.4, 0.4)
	var out: Array = []
	var steps := 5
	for i in steps + 1:
		var u := float(i) / steps
		out.append(_sec(at[0], at[1], at[2], D * pow(1.0 - u, 0.9), D * pow(1.0 - u, 0.9), "horn"))
		var back := deg_to_rad(30.0 * curve) * (u + 0.5 / steps)          # it turns back as it grows
		at = Vec64.add(at, Vec64.mul(Vec64.unit(Vec64.v(0.12 * spread, -sin(back), cos(back))), length / steps))
	return out


## Sections of the left pauldron, in the shoulder's directions (a outward, b up, c forward); its width runs front to
## back (c), its thickness square to that.
static func pauldrons(p: Dictionary) -> Array:
	var k := 0.8 + 0.15 * clampi(LowpolyShapes._whole(p["size"], 2), 1, 3)
	var drop := clampi(LowpolyShapes._whole(p["drop"], 1), 0, 3)
	var rows := [[-1.2, 0.6, 5.4, 1.2], [0.6, 1.5, 7.0, 2.2], [2.4, 1.1, 7.2, 2.2], [3.4, -0.3 - 0.5 * drop, 6.8, 1.8],
		[3.9, -1.4 - 0.9 * drop, 5.8, 1.4], [4.0, -2.0 - 1.1 * drop, 4.6, 1.0]]
	var out: Array = []
	for e in rows:
		out.append(_sec(float(e[0]) * k, float(e[1]), 0.0, float(e[2]) * k, float(e[3]), "plate"))
	return out


# ----------------------------------------------------------------------------------------------- anchors ---
# A frame: [origin, a, b, c] (directions as unit vectors).

static func _head_back(m: LowpolyHood.Measure, zh: float) -> Array:
	return [Vec64.v(CX, CY + m.head(PI, zh), zh + m.dz), X, Y, Z]


static func _crown(m: LowpolyHood.Measure) -> Array:
	return [m.crown_top, X, Z, Y]


static func _brow(m: LowpolyHood.Measure) -> Array:
	return [(m.head_rings[m.head_z.find(37.0)][0] as PackedFloat64Array).duplicate(), X, Vec64.neg(Y), Z]


## The top of the arm on the dressed figure: its middle, at the arm's highest corner.
static func _shoulder(fit: LowpolyShapes.Fit, side: String) -> Array:
	var s := 1.0 if side == "L" else -1.0
	var pts := PackedFloat64Array()
	var top := -INF
	for poly in fit.figure.polygons:
		if String(poly["piece"]) != "arm_" + side or bool(poly["hidden"]):
			continue
		for k in poly["corners"]:
			pts.append_array(fit.figure.point64(k))
			top = maxf(top, fit.figure.points64[3 * k + 2])
	var sum := PackedFloat64Array([0.0, 0.0, 0.0])
	var n := 0
	for i in pts.size() / 3:
		if pts[3 * i + 2] > top - 0.6:
			sum = Vec64.add(sum, Vec64.at(pts, i))
			n += 1
	var o := Vec64.div(sum, float(maxi(n, 1)))
	o[2] = top
	return [o, Vec64.mul(X, s), Z, Vec64.neg(Y)]


# -------------------------------------------------------------------------------------------- the loft ---

static func _center(frame: Array, s: Dictionary, sign: float = 1.0) -> PackedFloat64Array:
	var p := Vec64.add(frame[0], Vec64.mul(frame[1], sign * float(s["a"])))
	p = Vec64.add(p, Vec64.mul(frame[2], float(s["b"])))
	return Vec64.add(p, Vec64.mul(frame[3], float(s["c"])))


## Move each section from the first on out along one of the anchor's directions ("b" or "c") until it stands CLEAR of
## every corner P (flat) beside it: those within its width across (x) and a unit of its height.
static func stand_clear(sections: Array, frame: Array, P: PackedFloat64Array, along: String, first: int) -> Array:
	var D: PackedFloat64Array = frame[2] if along == "b" else frame[3]
	for i in range(first, sections.size()):
		var s: Dictionary = sections[i]
		if float(s["w"]) <= 0.0:
			continue
		var ctr := _center(frame, s)
		var most := -INF
		for j in P.size() / 3:
			if absf(P[3 * j + 2] - ctr[2]) <= 1.0 and absf(P[3 * j] - ctr[0]) <= 0.5 * float(s["w"]):
				most = maxf(most, P[3 * j] * D[0] + P[3 * j + 1] * D[1] + P[3 * j + 2] * D[2])
		if most == -INF:
			continue
		var need := most + 0.5 * float(s["t"]) + CLEAR - Vec64.dot(ctr, D)
		if need > 0.0:
			s[along] = float(s[along]) + need
	return sections


## The closed piece through the sections. follows: for every section, the parts its corners follow. sign -1 mirrors it
## across (a). Returns [{pts (flat), color, shares, part}].
static func loft(sections: Array, frame: Array, colors: Dictionary, follows: Array, width_axis: String = "a",
		sign: float = 1.0) -> Array:
	var across: PackedFloat64Array = Vec64.mul(frame[1], sign) if width_axis == "a" else frame[3]
	var cs: Array = []
	for s in sections:
		cs.append(_center(frame, s, sign))
	var n := cs.size()
	var rings: Array = []
	for i in n:
		var T := Vec64.unit(Vec64.sub(cs[mini(i + 1, n - 1)], cs[maxi(i - 1, 0)]))
		var Xs := Vec64.unit(Vec64.sub(across, Vec64.mul(T, Vec64.dot(across, T))))
		var Ys := Vec64.cross(T, Xs)
		var w := 0.5 * float(sections[i]["w"])
		var t := 0.5 * float(sections[i]["t"])
		var ring: Array = []
		if w <= 1e-9 and t <= 1e-9:
			ring.append(cs[i])
		else:
			for k in SIDES:
				var f := 2.0 * PI * (k + 0.5) / SIDES
				ring.append(Vec64.add(Vec64.add(cs[i], Vec64.mul(Xs, w * cos(f))), Vec64.mul(Ys, t * sin(f))))
		rings.append(ring)
	var part := ""
	var best := -INF
	for key in (follows[0] as Dictionary).keys():
		if float(follows[0][key]) > best:
			best = float(follows[0][key])
			part = String(key)
	var polys: Array = []
	for i in n - 1:                                       # each wound from the rings' order: see outward
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var color: Color = colors.get(String(sections[i]["role"]), GRAY)
		var fa: Dictionary = follows[i]
		var fb: Dictionary = follows[i + 1]
		if a.size() == 1 and b.size() == 1:
			continue
		if a.size() == 1:
			for k in SIDES:
				_put(polys, [a[0], b[(k + 1) % SIDES], b[k]], [fa, fb, fb], color, part)
		elif b.size() == 1:
			for k in SIDES:
				_put(polys, [b[0], a[k], a[(k + 1) % SIDES]], [fb, fa, fa], color, part)
		else:
			for k in SIDES:
				_put(polys, [a[k], a[(k + 1) % SIDES], b[(k + 1) % SIDES], b[k]], [fa, fa, fb, fb], color, part)
	for end in [0, n - 1]:                               # close the ends that are not points
		var r: Array = rings[end]
		if r.size() > 1:
			var sh: Array = []
			for k in SIDES:
				sh.append(follows[end])
			_put(polys, _turned_ring(r) if end == 0 else r.duplicate(), sh, colors.get(String(sections[end]["role"]), GRAY), part)
	return outward(polys)


static func _put(polys: Array, pts: Array, shares: Array, color: Color, part: String) -> void:
	var flat := PackedFloat64Array()
	for p in pts:
		flat.append_array(p)
	polys.append({"pts": flat, "color": color, "shares": shares, "part": part})


# --------------------------------------------------------------------------------------------- building ---

## A ponytail's two bones (owner, 2026-12: "try the ponytail thing"): one at the tie and one halfway down the tail.
## They turn with the head in every pose; the game swings them as the head moves (LowpolyRig, a spring), so the tail
## lags and settles. Its sections follow the head to the tie, the first bone down to halfway and the second to the tip
## (lowpoly/drawn.py, tail_follows).
const TAIL_BONES: Array[String] = ["tail_top", "tail_mid"]


static func tail_follows(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append({"head": 1.0} if i < 3 else ({"tail_top": 1.0} if i == 3 else {"tail_mid": 1.0}))
	return out


## Where a ponytail's bones turn and where its tail ends (x, y, z of each in turn): the tie, between the bones'
## sections, and the tip. For the game's spring only (nothing here turns them), so it has no Python twin.
static func tail_points(sections: Array, frame: Array) -> PackedFloat64Array:
	var c := func(i: int) -> PackedFloat64Array: return _center(frame, sections[i], 1.0)
	var out := PackedFloat64Array()
	out.append_array(c.call(1))
	out.append_array(Vec64.mul(Vec64.add(c.call(3), c.call(4)), 0.5))
	out.append_array(c.call(sections.size() - 1))
	return out


## A shape of one of SpecialItem.OWN_SHAPES on the dressed figure: [polygons, notes], and for a ponytail a third:
## where its bones are (tail_points).
static func build(fit: LowpolyShapes.Fit, kind: String, params: Dictionary, colors: Dictionary, name: String) -> Array:
	if kind != "pauldrons" and fit.head == null:
		return [[], ["%s: no head to put it on" % name]]
	if kind == "beard":
		return [beard(fit, params, colors), []]
	var p := LowpolyShapes.settings(kind, params)
	var sections: Array = []
	match kind:
		"ponytail": sections = ponytail(p)
		"bun": sections = bun(p)
		"horns": sections = horns(p)
		"pauldrons": sections = pauldrons(p)
		_: return [[], ["%s: no such shape as '%s'" % [name, kind]]]
	if kind == "pauldrons":
		var polys: Array = []
		for side in ["L", "R"]:
			var follows: Array = []
			for s in sections:                   # inner end mostly with the chest, outer with the arm
				var f := clampf(0.35 + 0.12 * float(s["a"]), 0.2, 0.85)
				follows.append({"upper_arm_" + side: f, "chest": 1.0 - f})
			polys.append_array(loft(sections, _shoulder(fit, String(side)), colors, follows, "c"))
		return [polys, []]
	var m := LowpolyHood.Measure.of(fit)
	var head: Array = []
	for s in sections:
		head.append({"head": 1.0})
	match kind:
		"ponytail":
			var frame := _head_back(m, 29.0 + 2.5 * clampi(LowpolyShapes._whole(p["height"], 1), 0, 3))
			stand_clear(sections, frame, m.corners(-INF, true), "b", 3)       # behind the back and the hair
			return [loft(sections, frame, colors, tail_follows(sections.size())), [], tail_points(sections, frame)]
		"bun":
			var where := LowpolyShapes._text(p["position"])
			var frame := _crown(m) if where == "top" else _head_back(m, 35.0 if where == "back" else 29.5)
			return [loft(sections, frame, colors, head), []]
	var brow := _brow(m)                                 # horns: the left one and its mirror
	var both := loft(sections, brow, colors, head)
	both.append_array(loft(sections, brow, colors, head, "a", -1.0))
	return [both, []]
