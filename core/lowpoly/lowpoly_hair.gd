@tool
class_name LowpolyHair
extends RefCounted

## Hair on the low-poly head, as parts (the character's values: HairSettings). The same as lowpoly/hair.py, which this
## is checked against corner by corner (tests/test_lowpoly.gd); read that file for the reasoning.
##
##   the cut     a length for each of four areas of the scalp (top, sides, back, nape)
##   the front   the top's hair brought down over the forehead to an edge of its own
##   the locks   one beside each side of the face
##   the back    a bob, shoulder length or long hair, which hang from the head; a ponytail or a bun (LowpolyDrawn)
##   on top      spikes, or a crest along the middle of the head
##
## The cut, the front and a bob are made of the head's own polygons: the polygons an area covers are cut along its
## edge (with facial hair's tools) and given a claim, and the ordinary garment rules (LowpolyAssembler) recolor them,
## or lift them and give them their edges. What hangs, and what stands on top, is built on the dressed figure.
##
## An area is given flat: across in columns round the head from the front center (0) by the side seam (4) to the
## back center (7), and up in the head's own heights. On the figure's right the same, mirrored.

const BOB_STEPS := 3.125            ## a bob stands 1.5 off the head, over the usual and small ears (not the large or pointed)
const ABOVE_EAR := LowpolyFacialHair.ABOVE_EAR
const CROWN_LINE := 39.4            ## the top's hair comes down to here all round (the head's second ring), and to the hairline in front
const RIM := 31.0                   ## the bottom of the ears (the head's fourth ring); hair hangs from here
const RIM_RING := 3
const TOP := 42.0                   ## the top of the head
## in front, from the center out to the temple: [column, height]
const HAIRLINE := [[0.0, 38.5], [1.0, 38.5], [2.0, 38.9], [3.0, CROWN_LINE]]
## Each area as slabs side by side: [from column, to column, its lower edge at each, its upper edge at each]. (The
## top is everything above the crown line as well.)
const SLABS := {
	"top": [[0.0, 1.0, 38.5, 38.5, CROWN_LINE, CROWN_LINE], [1.0, 2.0, 38.5, 38.9, CROWN_LINE, CROWN_LINE],
		[2.0, 3.0, 38.9, CROWN_LINE, CROWN_LINE, CROWN_LINE]],
	"sides": [[2.0, 3.0, 38.9, 37.0, 38.9, CROWN_LINE], [3.0, 4.5, ABOVE_EAR, ABOVE_EAR, CROWN_LINE, CROWN_LINE],
		[4.5, 5.5, RIM, RIM, CROWN_LINE, CROWN_LINE]],
	"back": [[5.5, 7.0, RIM, RIM, CROWN_LINE, CROWN_LINE]],
	"nape": [[4.5, 5.5, 30.3, 29.4, RIM, RIM], [5.5, 7.0, 29.4, 28.8, RIM, RIM]],
}
const BOB := [[3.0, 7.0, RIM, RIM, CROWN_LINE, CROWN_LINE]]   ## round the head from the temples, over the ears
## A front's lower edge, from the figure's right temple (column -3) across to the left (3): [column, height].
const BANGS := {
	"straight": [[-3.0, 36.3], [3.0, 36.3]],
	"swept": [[-3.0, 37.3], [-1.0, 36.9], [1.0, 35.9], [2.0, 35.0], [3.0, 34.6]],
	"parted": [[-3.0, 34.8], [-2.0, 35.4], [-1.0, 36.3], [-0.45, 37.4], [0.0, 38.5], [0.45, 37.4], [1.0, 36.3], [2.0, 35.4],
		[3.0, 34.8]],
	"spiky": [[-3.0, 36.8], [-2.5, 35.6], [-2.0, 37.0], [-1.3, 35.9], [-0.85, 37.3], [-0.55, 36.2], [-0.28, 37.3], [0.0, 35.0],
		[0.28, 37.3], [0.55, 36.2], [0.85, 37.3], [1.3, 35.9], [2.0, 37.0], [2.5, 35.6], [3.0, 36.8]],
}
## Hair that hangs: from which column back (on both sides), how thick the slab is, and its rows below the rim:
## [height, how far its outline has drawn in toward the neck across, and front to back, as shares of the rim's].
const HANG_FROM := {"bob": 3.0, "shoulder": 4.5, "long": 4.5}
const HANG_THICK := {"bob": 99.0, "shoulder": 0.7, "long": 0.7}      ## a bob is as thick as it stands off the head
const HANG_ROWS := {
	"bob": [[27.6, 1.0, 1.0]],
	"shoulder": [[28.6, 1.0, 0.97], [26.2, 0.93, 0.80], [24.3, 0.84, 0.66]],
	"long": [[28.6, 1.0, 0.97], [26.2, 0.93, 0.80], [24.0, 0.84, 0.66], [19.5, 0.76, 0.62], [15.0, 0.62, 0.60]],
}
const HANG_MID := 0.3               ## the outline draws in toward a point this far behind the middle of the head
const HANG_CLEAR := 0.35            ## how far hanging hair stays off what it hangs over
const HANG_NEAR_X := 1.0            ## at its two edges it stays clear of what is this far out to the side, too
const HANG_FADE := 0.5              ## and of what is this much further off than it need be, less and less
const FOLLOW_HEAD := 28.0           ## hanging hair follows the head down to here,
const FOLLOW_CHEST := 24.0          ## the chest from here, and a mix between
## Shoulder-length and long hair swing in the game (owner, 2026-12: "Yes, try long and shoulder-length hair swinging").
## What of them follows the chest follows two bones of its own instead, which every pose turns with the chest
## (LowpolyPose) and which the game swings (LowpolyRig): the first down to the row before HANG_SPLIT, the second from
## it. A bob does not swing: it is too short to show it. lowpoly/hair.py.
const HANG_BONES: Array[String] = ["hang_top", "hang_mid"]
const HANG_SPLIT := {"shoulder": 3, "long": 4}     ## the first row (counting the rim as 0) that follows the second bone
## The rows above are the average body's heights. Below the neck the hair hangs down past these bands, and on another
## body a row is at the same place among its own (a short body's are lower and closer together)...
const DOWN_BACK: Array[String] = ["neck", "collar", "upper_chest", "lower_chest", "belly", "waist", "hips"]
## ...the average body's heights of them: the neck's top, then each one's bottom (lowpoly/body.py BANDS)...
const DOWN_BACK_AVERAGE: Array[float] = [26.0, 25.0, 24.0, 20.0, 17.0, 15.0, 14.0, 11.0]
## ...and, where they are closer together, this share of the way on toward where hair of the same length would be: on
## a short body it is a little longer, for its size, than on the average.
const HANG_LONGER := 0.25
## A lock beside the face: a strand of three sides (its back flat), from under the top's hair at the temple down to a narrow end
## (lowpoly/hair.py). The column its middle runs down; on the head, its rows as [height, how far its middle stands off
## the head, half its width, half its thickness]...
const LOCK_U := 2.4
const LOCK_HEAD := [[39.2, 0.2, 0.9, 0.5], [37.2, 0.75, 1.3, 0.85], [31.0, 0.7, 1.45, 0.95]]
## ...and below it, as [height, how far out from the middle it is as a share of where it left the cheek, half its width,
## half its thickness, how far it has turned to lie on the front of the body].
const LOCK_ROWS := {
	"chin": [[29.0, 0.96, 1.15, 0.8, 0.2], [27.0, 0.9, 0.35, 0.3, 0.4]],
	"shoulder": [[28.6, 0.95, 1.35, 0.9, 0.3], [26.2, 0.84, 1.1, 0.7, 0.6], [23.8, 0.74, 0.35, 0.28, 0.8]],
	"chest": [[28.6, 0.95, 1.4, 0.9, 0.3], [26.2, 0.82, 1.35, 0.8, 0.6], [23.8, 0.68, 1.25, 0.65, 0.9], [21.0, 0.58, 1.0, 0.5, 1.0], [18.4, 0.54, 0.32, 0.25, 1.0]],
}
const LOCK_BACK := 0.6              ## its flat back is this share of its thickness behind its middle
const LOCK_CLEAR := 0.2              ## how far a lock stays in front of what it hangs over
const SPIKE_HIGH := 1.6
const SPIKE_LEAN := [0.0, 0.25, 0.35]   ## a spike's tip leans back and up, by this much of its height
const SPIKE_SUNK := 0.8             ## a spike's foot stands at this share of the hair's height: just inside it
const CREST_HIGH := 2.1
const CREST_HALF := [1.0, 0.38]     ## half the crest's width: at its foot, and at its top
const CREST_SUNK := 0.4             ## its foot is this far inside the head
## the crest's line: [column, height, how high it stands there as a share of CREST_HIGH]; column 0 the front, 7 the back
const CREST := [[0.0, 38.5, 0.45], [0.0, CROWN_LINE, 0.9], [0.0, 41.2, 1.0], [7.0, TOP, 1.0], [7.0, 41.2, 1.0],
	[7.0, CROWN_LINE, 1.0], [7.0, 37.0, 0.95], [7.0, 34.0, 0.8], [7.0, 31.3, 0.4]]


## Where spikes stand: [column, height, half its width in columns, half its height]. The same on both sides: a ring
## of seven near the top, one on the middle in front and then one every two columns; a ring of fourteen under it, one
## in every column, so between those; three over the forehead.
static func spike_spots() -> Array:
	var out: Array = []
	for u in range(-6, 7, 2):
		out.append([float(u), 41.6, 0.5, 0.35])
	for u in range(-7, 7):
		out.append([u + 0.5, 40.3, 0.5, 0.8])
	for u in [-0.6, 0.0, 0.6]:
		out.append([u, 38.95, 0.5, 0.4])
	return out


# ---------------------------------------------------------------------------------------------- the scalp ---

## A head's rings, at the head library's heights, to place hair by column and height.
class Scalp extends RefCounted:
	var head: LowpolyLibrary.Head
	var n := 14
	var zs := PackedFloat64Array()
	var cx := 12.0
	var cy := 12.0
	var crown := PackedFloat64Array()
	var _lift_rings: Array = []          ## per ring: the way hair stands off each of its corners (flat)
	var _lift_crown := PackedFloat64Array()

	static func of(p_head: LowpolyLibrary.Head) -> Scalp:
		var sc := Scalp.new()
		sc.head = p_head
		sc.n = p_head.ring_points[0].size() / 3
		sc.zs = p_head.ring_z
		sc.cx = p_head.mirror_x
		sc.cy = p_head.depth_center_y
		var top := 0                     # the crown: the head's highest corner
		for k in p_head.points64.size() / 3:
			if p_head.points64[3 * k + 2] > p_head.points64[3 * top + 2]:
				top = k
		sc.crown = Vec64.at(p_head.points64, top)
		return sc

	func corner(i: int, k: int) -> PackedFloat64Array:
		return Vec64.at(head.ring_points[i], posmod(k, n))

	## The place round a ring of column j on side s (1: the figure's left).
	func k_of(j: int, s: float) -> int:
		return posmod(j, n) if s > 0.0 else posmod(n - j, n)

	## What the head calls the polygon between rings i and i + 1, columns j and j + 1, on side s.
	func at_key(i: int, j: int, s: float) -> String:
		return "ring|%d|%d" % [i, j if s > 0.0 else n - 1 - j]

	## The point at column u and height z on that polygon (carried on past its edges, if outside them).
	func spot(i: int, j: int, s: float, u: float, z: float) -> PackedFloat64Array:
		var a := corner(i, k_of(j, s))
		var b := corner(i, k_of(j + 1, s))
		var d := corner(i + 1, k_of(j, s))
		var c := corner(i + 1, k_of(j + 1, s))
		var f := u - float(j)
		var t := (zs[i] - z) / (zs[i] - zs[i + 1])
		var top := Vec64.add(a, Vec64.mul(Vec64.sub(b, a), f))
		var low := Vec64.add(d, Vec64.mul(Vec64.sub(c, d), f))
		return Vec64.add(top, Vec64.mul(Vec64.sub(low, top), t))

	func facet_normal(i: int, j: int, s: float) -> PackedFloat64Array:
		var a := corner(i, k_of(j, s))
		var b := corner(i, k_of(j + 1, s))
		var d := corner(i + 1, k_of(j, s))
		var c := corner(i + 1, k_of(j + 1, s))
		var m := Vec64.cross(Vec64.sub(c, a), Vec64.sub(d, b))
		m = Vec64.div(m, Vec64.norm(m))
		var mid := Vec64.sub(Vec64.mul(Vec64.add(a, c), 0.5), Vec64.v(cx, cy, 0.5 * (a[2] + c[2])))
		return m if Vec64.dot(m, mid) > 0.0 else Vec64.mul(m, -1.0)

	## The point at column u (0 to 14 round the head; less than 0 is the figure's right) on ring i.
	func ring_point(i: int, u: float) -> PackedFloat64Array:
		var k0 := int(floor(u + 1e-12))
		var f := u - float(k0)
		return Vec64.add(Vec64.mul(corner(i, k0), 1.0 - f), Vec64.mul(corner(i, k0 + 1), f))

	## The way hair stands off each corner of the head: what the garment rules lift along (the corner's normal, level
	## where it is nearer level than upright).
	func _lifts() -> void:
		if not _lift_rings.is_empty():
			return
		var acc := PackedFloat64Array()
		acc.resize(head.points64.size())
		acc.fill(0.0)
		var index := {}
		for k in head.points64.size() / 3:
			index[_key(Vec64.at(head.points64, k))] = k
		for p in head.polygons:
			var poly: Dictionary = p
			if String(poly["at_key"]).begins_with("ear"):
				continue
			var cs: PackedInt32Array = poly["corners"]
			var nrm := Vec64.v(0.0, 0.0, 0.0)
			for a in cs.size():
				nrm = Vec64.add(nrm, Vec64.cross(Vec64.at(head.points64, cs[a]), Vec64.at(head.points64, cs[(a + 1) % cs.size()])))
			for k in cs:
				for c in 3:
					acc[3 * k + c] += nrm[c]
		var way := func(v: PackedFloat64Array) -> PackedFloat64Array:
			var at := int(index.get(_key(v), -1))
			if at < 0:                       # no corner at that ten-thousandth: the nearest one
				at = 0
				for k in head.points64.size() / 3:
					if Vec64.norm(Vec64.sub(Vec64.at(head.points64, k), v)) < Vec64.norm(Vec64.sub(Vec64.at(head.points64, at), v)):
						at = k
			var nn := Vec64.at(acc, at)
			nn = Vec64.div(nn, Vec64.norm(nn))
			var flat := Vec64.v(nn[0], nn[1], 0.0)
			var fl := Vec64.norm(flat)
			return Vec64.div(flat, fl) if (absf(nn[2]) < 0.7 and fl > 1e-9) else nn
		for i in head.ring_points.size():
			var ring := PackedFloat64Array()
			for k in n:
				ring.append_array(way.call(corner(i, k)))
			_lift_rings.append(ring)
		_lift_crown = way.call(crown)

	static func _key(v: PackedFloat64Array) -> Vector3i:
		return Vector3i(roundi(v[0] * 1e4), roundi(v[1] * 1e4), roundi(v[2] * 1e4))

	## [the point that stands t off the head at column u, height z; the way hair stands off the head there].
	func stand(u: float, z: float, t: float = 0.0) -> Array:
		_lifts()
		var k0 := int(floor(u + 1e-12))
		var f := clampf(u - float(k0), 0.0, 1.0)
		var ka := posmod(k0, n)
		var kb := posmod(k0 + 1, n)
		var mix := func(rings: Array, i: int) -> PackedFloat64Array:
			return Vec64.add(Vec64.mul(Vec64.at(rings[i], ka), 1.0 - f), Vec64.mul(Vec64.at(rings[i], kb), f))
		var p: PackedFloat64Array
		var nrm: PackedFloat64Array
		if z >= zs[0] - 1e-12:
			var g := clampf((TOP - z) / (TOP - zs[0]), 0.0, 1.0)
			var low := Vec64.add(mix.call(head.ring_points, 0), Vec64.mul(mix.call(_lift_rings, 0), t))
			p = Vec64.add(Vec64.mul(Vec64.add(crown, Vec64.mul(_lift_crown, t)), 1.0 - g), Vec64.mul(low, g))
			nrm = Vec64.add(Vec64.mul(_lift_crown, 1.0 - g), Vec64.mul(mix.call(_lift_rings, 0), g))
		else:
			var i := 0
			for j in zs.size():
				if zs[j] >= z - 1e-12:
					i = j
			i = mini(i, zs.size() - 2)
			var g := (zs[i] - z) / (zs[i] - zs[i + 1])
			var hi := Vec64.add(mix.call(head.ring_points, i), Vec64.mul(mix.call(_lift_rings, i), t))
			var lo := Vec64.add(mix.call(head.ring_points, i + 1), Vec64.mul(mix.call(_lift_rings, i + 1), t))
			p = Vec64.add(Vec64.mul(hi, 1.0 - g), Vec64.mul(lo, g))
			nrm = Vec64.add(Vec64.mul(mix.call(_lift_rings, i), 1.0 - g), Vec64.mul(mix.call(_lift_rings, i + 1), g))
		return [p, Vec64.div(nrm, Vec64.norm(nrm))]


# ------------------------------------------------------------------------------------- the cut and the front ---

## y at x on the line through the points (xs rising); the end values outside them.
static func _interp(x: float, xs: PackedFloat64Array, ys: PackedFloat64Array) -> float:
	if x <= xs[0]:
		return ys[0]
	for i in range(1, xs.size()):
		if x <= xs[i]:
			return ys[i - 1] + (x - xs[i - 1]) * (ys[i] - ys[i - 1]) / (xs[i] - xs[i - 1])
	return ys[ys.size() - 1]


## A front on side s as slabs: from the center out to the temple, its own lower edge under the crown line.
static func _edge(front: String, s: float) -> Array:
	var us := PackedFloat64Array()
	var zs := PackedFloat64Array()
	for p in BANGS[front]:
		us.append(float(p[0]))
		zs.append(float(p[1]))
	var hu := PackedFloat64Array()
	var hz := PackedFloat64Array()
	for p in HAIRLINE:
		hu.append(float(p[0]))
		hz.append(float(p[1]))
	var stops: Array = []
	for u in hu:
		stops.append(u)
	for u in us:
		if s * u > 0.0:
			var a := snappedf(absf(u), 1e-6)
			var known := false
			for b in stops:
				known = known or absf(float(b) - a) < 1e-9
			if not known:
				stops.append(a)
	stops.sort()
	var out: Array = []
	for i in stops.size() - 1:
		var a: float = stops[i]
		var b: float = stops[i + 1]
		out.append([a, b, minf(_interp(s * a, us, zs), _interp(a, hu, hz)), minf(_interp(s * b, us, zs), _interp(b, hu, hz)),
			CROWN_LINE, CROWN_LINE])
	return out


## Every slab of the head that these values (as built: HairSettings.clean) put hair on: [[side, slab, its length, or
## "bob"]].
static func slabs(v: Dictionary) -> Array:
	var out: Array = []
	for s in [1.0, -1.0]:
		for area in HairSettings.AREAS:
			var length := String(v["cut_" + area])
			if length == HairSettings.NONE:
				continue
			var rows: Array = SLABS[area]
			if area == "top" and String(v["hair_front"]) != HairSettings.NONE:
				rows = _edge(String(v["hair_front"]), s)
			for slab in rows:
				out.append([s, slab, length])
		if String(v["hair_back"]) == "bob":
			for slab in BOB:
				out.append([s, slab, "bob"])
	return out


## A slab of side s as cuts of the head's polygons: [[the polygon's at_key, planes]], a plane ([a point, its normal
## pointing in]) for every edge of the slab that is not an edge of the polygon.
static func cuts(sc: Scalp, s: float, slab: Array) -> Array:
	var u0 := float(slab[0])
	var u1 := float(slab[1])
	var eps := 1e-9
	var out: Array = []
	for j in range(int(floor(u0 + eps)), int(ceil(u1 - eps))):
		var ua := maxf(u0, float(j))
		var ub := minf(u1, float(j + 1))
		var la := float(slab[2]) + (ua - u0) / (u1 - u0) * (float(slab[3]) - float(slab[2]))
		var lb := float(slab[2]) + (ub - u0) / (u1 - u0) * (float(slab[3]) - float(slab[2]))
		var ha := float(slab[4]) + (ua - u0) / (u1 - u0) * (float(slab[5]) - float(slab[4]))
		var hb := float(slab[4]) + (ub - u0) / (u1 - u0) * (float(slab[5]) - float(slab[4]))
		for i in sc.zs.size() - 1:
			var zt := sc.zs[i]
			var zb := sc.zs[i + 1]
			if minf(la, lb) >= zt - eps or maxf(ha, hb) <= zb + eps:
				continue
			var nrm := sc.facet_normal(i, j, s)
			var zm := 0.5 * (zt + zb)
			var planes: Array = []
			if ua > float(j) + eps:
				planes.append(LowpolyFacialHair._line(sc.spot(i, j, s, ua, zt), sc.spot(i, j, s, ua, zb), nrm, sc.spot(i, j, s, ub, zm)))
			if ub < float(j + 1) - eps:
				planes.append(LowpolyFacialHair._line(sc.spot(i, j, s, ub, zt), sc.spot(i, j, s, ub, zb), nrm, sc.spot(i, j, s, ua, zm)))
			if maxf(la, lb) > zb + eps:
				planes.append(LowpolyFacialHair._line(sc.spot(i, j, s, ua, la), sc.spot(i, j, s, ub, lb), nrm, sc.spot(i, j, s, ua, la + 1.0)))
			if minf(ha, hb) < zt - eps:
				planes.append(LowpolyFacialHair._line(sc.spot(i, j, s, ua, ha), sc.spot(i, j, s, ub, hb), nrm, sc.spot(i, j, s, ua, ha - 1.0)))
			out.append([sc.at_key(i, j, s), planes])
	return out


## Whether these values (as built) claim any of the head's polygons.
static func claims_head(v: Dictionary) -> bool:
	return not slabs(v).is_empty()


## The head's polygons (records, as LowpolyFacialHair cuts them) with hair marked on them: a new list in which the
## polygons the cut, the front and a bob cover carry a claim ([bulk, draw order, color, who]), cut along their edges.
## v: the values as built (HairSettings.clean). dz: how far the head stands from the head library's heights.
static func on_head(polys: Array, head: LowpolyLibrary.Head, v: Dictionary, hair: Color, stubble: Color, dz: float) -> Array:
	var todo := slabs(v)
	if todo.is_empty():
		return polys
	var sc := Scalp.of(head)
	var claim := func(what: String) -> Array:
		if what == "bob":
			return [BOB_STEPS, HairSettings.DRAW_ORDER, hair, HairSettings.OWNER]
		return [float(HairSettings.STEPS[what]), HairSettings.DRAW_ORDER, stubble if what == "stubble" else hair, HairSettings.OWNER]
	if String(v["cut_top"]) != HairSettings.NONE:        # everything above the crown line: whole polygons
		var top_claim: Array = claim.call(String(v["cut_top"]))
		var marked: Array = []
		for r in polys:
			var rec: Dictionary = r
			var key := String(rec["at_key"])
			if key.begins_with("crown|") or key.begins_with("ring|0|"):
				var q := rec.duplicate()
				var claims: Array = (rec.get("claims", []) as Array).duplicate()
				claims.append(top_claim)
				q["claims"] = claims
				marked.append(q)
			else:
				marked.append(rec)
		polys = marked
	for one in todo:
		var mine: Array = claim.call(String(one[2]))
		for cut in cuts(sc, float(one[0]), one[1]):
			var planes: Array = []
			for plane in cut[1]:
				var point: PackedFloat64Array = (plane[0] as PackedFloat64Array).duplicate()
				if dz != 0.0:
					point[2] = point[2] + dz
				planes.append([point, plane[1]])
			polys = LowpolyFacialHair._carve(polys, String(cut[0]), planes, mine)
	return LowpolyFacialHair.conform(LowpolyFacialHair._merge(polys))


# ------------------------------------------------------------------------------- what hangs, what stands ---

## A polygon ({pts (flat), color, shares, part}) wound to face the way `outward` points; nothing if it has no area.
static func _put(out: Array, pts: Array, shares: Array, color: Color, outward: PackedFloat64Array) -> void:
	var nrm := Vec64.v(0.0, 0.0, 0.0)
	for i in pts.size():
		nrm = Vec64.add(nrm, Vec64.cross(pts[i], pts[(i + 1) % pts.size()]))
	if Vec64.norm(nrm) < 1e-9:
		return
	var order := range(pts.size())
	if Vec64.dot(nrm, outward) < 0.0:
		order.reverse()
	var flat := PackedFloat64Array()
	var follows: Array = []
	for i in order:
		flat.append_array(pts[i])
		follows.append(shares[i])
	out.append({"pts": flat, "color": color, "shares": follows, "part": "head"})


## What a corner of hanging hair follows at a height of the head library: the head, lower down the chest (or, for
## hair that swings, one of its HANG_BONES in the chest's place).
static func _follow(z: float, below: String = "chest") -> Dictionary:
	var w := clampf((z - FOLLOW_CHEST) / (FOLLOW_HEAD - FOLLOW_CHEST), 0.0, 1.0)
	var out := {}
	if w > 1e-9:
		out["head"] = w
	if 1.0 - w > 1e-9:
		out[below] = 1.0 - w
	return out


## What follows the chest in row r of hanging hair of this kind: the chest, or for hair that swings one of its bones.
static func _below(kind: String, r: int) -> String:
	if not HANG_SPLIT.has(kind):
		return "chest"
	return HANG_BONES[0] if r < int(HANG_SPLIT[kind]) else HANG_BONES[1]


## Where hair that swings has its bones and where it ends (x, y, z of each in turn): the middle of the last row on the
## head, between the two bones' rows, and the middle of the bottom row. For the game's spring only (nothing here turns
## them), so it has no Python twin.
static func _hang_points(kind: String, outer: Array, inner: Array) -> PackedFloat64Array:
	var middle := func(r: int) -> PackedFloat64Array:
		var sum := Vec64.v(0.0, 0.0, 0.0)
		for c in (outer[r] as Array).size():
			sum = Vec64.add(sum, Vec64.add(outer[r][c], inner[r][c]))
		return Vec64.mul(sum, 0.5 / float((outer[r] as Array).size()))
	var split := int(HANG_SPLIT[kind])
	var out := PackedFloat64Array()
	out.append_array(middle.call(1))
	out.append_array(Vec64.mul(Vec64.add(middle.call(split - 1), middle.call(split)), 0.5))
	out.append_array(middle.call(outer.size() - 1))
	return out


## Where a row of hanging hair is on this body: a height of the average body's (HANG_ROWS) at the same place among
## this body's bands (DOWN_BACK), and on a body whose bands are closer together a little lower (HANG_LONGER). Above
## the neck it is on the head, which stands fit.raise from the head library's heights.
static func _down_back(fit: LowpolyShapes.Fit, z: float) -> float:
	var avg := DOWN_BACK_AVERAGE
	if z >= avg[0]:
		return z + fit.raise
	var mine: Array[float] = [fit.band(DOWN_BACK[0])[1]]
	for b in DOWN_BACK:
		mine.append(fit.band(b)[0])
	var at := mine[-1] - (avg[-1] - z)                     # below the last band: as far below its bottom
	for i in avg.size() - 1:
		if z >= avg[i + 1]:
			at = mine[i] + (avg[i] - z) / (avg[i] - avg[i + 1]) * (mine[i + 1] - mine[i])
			break
	return at + HANG_LONGER * (z + fit.raise - at)


## Hair that hangs from the head (a bob, shoulder length, long): a slab from the rim of the dressed head down, its
## outline drawing in toward the neck, pushed back clear of the dressed figure behind it (and of cloth laid so far).
## Returns [{pts, color, shares, part}]; for hair that swings, where its bones are goes into `bones` (_hang_points).
static func hanging(fit: LowpolyShapes.Fit, kind: String, color: Color, bones: Array = []) -> Array:
	var sc := Scalp.of(fit.head)
	var dz := fit.raise
	var u0 := float(HANG_FROM[kind])
	var half: Array = [u0]                                # from the side back to the back center
	for k in range(int(floor(u0 + 1e-9)) + 1, sc.n / 2 + 1):
		half.append(float(k))
	var cols: Array = half.duplicate()                    # and on round to the other side
	for i in range(half.size() - 2, -1, -1):
		cols.append(float(sc.n) - float(half[i]))
	var bare: Array = []
	var rim: Array = []
	for u in cols:
		var b := sc.ring_point(RIM_RING, float(u))
		b[2] = b[2] + dz
		bare.append(b)
		rim.append(fit.head_at(b))
	var mid_x := sc.cx
	var mid_y := sc.cy + HANG_MID
	var thick := float(HANG_THICK[kind])
	var drawn := func(v: PackedFloat64Array, z: float, sx: float, sy: float) -> PackedFloat64Array:
		var dx := v[0] - mid_x
		var dy := v[1] - mid_y
		return Vec64.v(mid_x + dx * sx, mid_y + dy * (sy if dy > 0.0 else 1.0), _down_back(fit, z))
	var outer: Array = [rim]
	var inner: Array = [bare]
	var follows: Array = [_follow(RIM, _below(kind, 0))]
	for row in HANG_ROWS[kind]:                           # every row as it is drawn in, before anything moves it
		var ro: Array = []
		var ri: Array = []
		for c in cols.size():
			var b: PackedFloat64Array = bare[c]
			var o: PackedFloat64Array = rim[c]
			var d := Vec64.sub(o, b)
			var t := Vec64.norm(d)
			var i_ := Vec64.sub(o, Vec64.mul(Vec64.div(d, t), minf(thick, t))) if t > 1e-9 else b
			ro.append(drawn.call(o, float(row[0]), float(row[1]), float(row[2])))
			ri.append(drawn.call(i_, float(row[0]), float(row[1]), float(row[2])))
		outer.append(ro)
		inner.append(ri)
		follows.append(_follow(float(row[0]), _below(kind, follows.size())))
	# What is behind it: of everything on the figure so far but the head (and of cloth laid so far), each polygon's
	# corners, the middles of its edges and its own middle. Each corner of the hair is moved straight back until it
	# stands clear of all of them that are behind the quads it is a corner of (so nothing comes through a quad), and,
	# fading out, a little beyond. Only what is far enough back and at the hair's heights can move anything: the rest
	# is left out before the corners are gone through.
	var rows := outer.size()
	var last := cols.size() - 1
	var least := INF                                      # the nearest any corner of the hair is to the figure
	for r in range(1, rows):
		for c in cols.size():
			least = minf(least, (inner[r][c] as PackedFloat64Array)[1])
	var z_top: float = (inner[0][0] as PackedFloat64Array)[2] + HANG_FADE
	var z_bottom: float = (inner[rows - 1][0] as PackedFloat64Array)[2] - HANG_FADE
	var P := PackedFloat64Array()
	var behind := func(pts: PackedFloat64Array) -> void:
		var n := pts.size() / 3
		var mx := 0.0
		var my := 0.0
		var mz := 0.0
		for k in n:
			var j := (k + 1) % n
			var x := pts[3 * k]
			var y := pts[3 * k + 1]
			var z := pts[3 * k + 2]
			mx += x
			my += y
			mz += z
			if y + HANG_CLEAR > least and z <= z_top and z >= z_bottom:
				P.append(x)
				P.append(y)
				P.append(z)
			var ey := 0.5 * (y + pts[3 * j + 1])
			var ez := 0.5 * (z + pts[3 * j + 2])
			if ey + HANG_CLEAR > least and ez <= z_top and ez >= z_bottom:
				P.append(0.5 * (x + pts[3 * j]))
				P.append(ey)
				P.append(ez)
		if my / n + HANG_CLEAR > least and mz / n <= z_top and mz / n >= z_bottom:
			P.append(mx / n)
			P.append(my / n)
			P.append(mz / n)
	for poly in fit.figure.polygons:
		if bool(poly["hidden"]) or String(poly["piece"]) == "head":
			continue
		var flat := PackedFloat64Array()
		for k in poly["corners"]:
			flat.append_array(fit.figure.point64(k))
		behind.call(flat)
	for made in fit.laid:
		behind.call(made[0])
	var moved: Array = []
	for r in range(1, rows):
		var z_hi: float = (inner[r - 1][0] as PackedFloat64Array)[2]
		var z_lo: float = (inner[mini(r + 1, rows - 1)][0] as PackedFloat64Array)[2]
		var by := PackedFloat64Array()
		for c in cols.size():
			var x_lo := INF
			var x_hi := -INF
			for rr in range(r - 1, mini(r + 1, rows - 1) + 1):
				for cc in range(maxi(c - 1, 0), mini(c + 1, last) + 1):
					var x: float = (inner[rr][cc] as PackedFloat64Array)[0]
					x_lo = minf(x_lo, x)
					x_hi = maxf(x_hi, x)
			var mine: PackedFloat64Array = inner[r][c]
			if c == 0 or c == last:                           # the open side: a little further out
				if mine[0] >= (inner[r][1 if c == 0 else last - 1] as PackedFloat64Array)[0]:
					x_hi += HANG_NEAR_X
				else:
					x_lo -= HANG_NEAR_X
			var need := 0.0
			for j in P.size() / 3:
				var gap := P[3 * j + 1] + HANG_CLEAR - mine[1]
				if gap <= need:
					continue
				var pz := P[3 * j + 2]
				var wz := clampf(1.0 - maxf(maxf(z_lo - pz, pz - z_hi), 0.0) / HANG_FADE, 0.0, 1.0)
				if wz <= 0.0:
					continue
				var px := P[3 * j]
				var wx := clampf(1.0 - maxf(maxf(x_lo - px, px - x_hi), 0.0) / HANG_FADE, 0.0, 1.0)
				need = maxf(need, gap * wz * wx)
			by.append(need)
		moved.append(by)
	for r in range(1, rows):
		for c in cols.size():
			var back: float = (moved[r - 1] as PackedFloat64Array)[c]
			var o: PackedFloat64Array = outer[r][c]
			var i_: PackedFloat64Array = inner[r][c]
			outer[r][c] = Vec64.v(o[0], o[1] + back, o[2])
			inner[r][c] = Vec64.v(i_[0], i_[1] + back, i_[2])
	if HANG_SPLIT.has(kind):
		bones.append(_hang_points(kind, outer, inner))
	var out: Array = []
	for r in outer.size() - 1:
		var fa: Dictionary = follows[r]
		var fb: Dictionary = follows[r + 1]
		for c in last:
			var q: Array = [outer[r][c], outer[r][c + 1], outer[r + 1][c + 1], outer[r + 1][c]]
			var mean := Vec64.mul(Vec64.add(Vec64.add(q[0], q[1]), Vec64.add(q[2], q[3])), 0.25)
			var away := Vec64.v(mean[0] - mid_x, mean[1] - mid_y, 0.0)
			_put(out, q, [fa, fa, fb, fb], color, away)
			_put(out, [inner[r][c], inner[r][c + 1], inner[r + 1][c + 1], inner[r + 1][c]], [fa, fa, fb, fb], color,
				Vec64.mul(away, -1.0))
		for pair in [[0, 1], [last, last - 1]]:              # the two edges toward the face
			var c := int(pair[0])
			var other := int(pair[1])
			_put(out, [outer[r][c], outer[r + 1][c], inner[r + 1][c], inner[r][c]], [fa, fb, fb, fa], color,
				Vec64.sub(outer[r + 1][c], outer[r + 1][other]))
	var bottom: Dictionary = follows[follows.size() - 1]
	var low := outer.size() - 1
	for c in last:                                           # the bottom
		_put(out, [outer[low][c], outer[low][c + 1], inner[low][c + 1], inner[low][c]], [bottom, bottom, bottom, bottom],
			color, Vec64.v(0.0, 0.0, -1.0))
	return out


## The two locks beside the face: each on the cheek in front of the ear, then hanging, moved forward clear of the dressed
## figure it hangs in front of (and of cloth laid so far). kind: HairSettings.LOCKS. Returns [{pts, color, shares, part}].
static func locks(fit: LowpolyShapes.Fit, kind: String, color: Color) -> Array:
	var sc := Scalp.of(fit.head)
	var up := Vec64.v(0.0, 0.0, fit.raise)
	var out: Array = []
	var P := PackedFloat64Array()                         # what it may hang over: corners, middles of edges, middles
	var before := func(pts: PackedFloat64Array) -> void:
		var n := pts.size() / 3
		var sum := Vec64.v(0.0, 0.0, 0.0)
		for k in n:
			var a := Vec64.at(pts, k)
			P.append_array(a)
			P.append_array(Vec64.mul(Vec64.add(a, Vec64.at(pts, (k + 1) % n)), 0.5))
			sum = Vec64.add(sum, a)
		P.append_array(Vec64.div(sum, float(n)))
	for poly in fit.figure.polygons:
		if bool(poly["hidden"]) or String(poly["piece"]) == "head":
			continue
		var flat := PackedFloat64Array()
		for k in poly["corners"]:
			flat.append_array(fit.figure.point64(k))
		before.call(flat)
	for made in fit.laid:
		before.call(made[0])
	for s in [1.0, -1.0]:
		var u := LOCK_U if s > 0.0 else float(sc.n) - LOCK_U
		var middles: Array = []                           # each row's middle, the way it faces, half its width and thickness
		var ways: Array = []
		var wides := PackedFloat64Array()
		var thicks := PackedFloat64Array()
		var follows: Array = []
		for row in LOCK_HEAD:
			var at := sc.stand(u, float(row[0]), 0.0)
			var way := Vec64.v((at[1] as PackedFloat64Array)[0], (at[1] as PackedFloat64Array)[1], 0.0)
			way = Vec64.div(way, Vec64.norm(way))
			middles.append(Vec64.add(Vec64.add(at[0], up), Vec64.mul(way, float(row[1]))))
			ways.append(way)
			wides.append(float(row[2]))
			thicks.append(float(row[3]))
			follows.append({"head": 1.0})
		var left: PackedFloat64Array = middles[-1]
		var first: PackedFloat64Array = ways[-1]
		for row in LOCK_ROWS[kind]:
			var turned := float(row[4])
			var way := Vec64.add(Vec64.mul(first, 1.0 - turned), Vec64.v(0.0, -turned, 0.0))
			middles.append(Vec64.v(sc.cx + (left[0] - sc.cx) * float(row[1]), left[1], _down_back(fit, float(row[0]))))
			ways.append(Vec64.div(way, Vec64.norm(way)))
			wides.append(float(row[2]))
			thicks.append(float(row[3]))
			follows.append(_follow(float(row[0])))
		for r in range(LOCK_HEAD.size(), middles.size()):    # forward, clear of everything between its rows' heights
			var c: PackedFloat64Array = middles[r]
			var way: PackedFloat64Array = ways[r]
			var z_hi: float = (middles[r - 1] as PackedFloat64Array)[2]
			var z_lo: float = (middles[mini(r + 1, middles.size() - 1)] as PackedFloat64Array)[2]
			var reach := wides[r] * absf(way[1]) + thicks[r] * absf(way[0])
			var deep := wides[r] * absf(way[0]) + thicks[r] * absf(way[1])
			var need := 0.0
			for j in P.size() / 3:
				var gap := c[1] + deep + LOCK_CLEAR - P[3 * j + 1]
				if gap <= need:
					continue
				var wz := clampf(1.0 - maxf(maxf(z_lo - P[3 * j + 2], P[3 * j + 2] - z_hi), 0.0) / HANG_FADE, 0.0, 1.0)
				var wx := clampf(1.0 - maxf(absf(P[3 * j] - c[0]) - reach, 0.0) / HANG_FADE, 0.0, 1.0)
				need = maxf(need, gap * wz * wx)
			middles[r] = Vec64.v(c[0], c[1] - need, c[2])
		var loops: Array = []
		for r in middles.size():
			var way: PackedFloat64Array = ways[r]
			var side := Vec64.mul(Vec64.v(-way[1], way[0], 0.0), float(s) * wides[r])    # mirrored: both are cut alike
			var back := Vec64.sub(middles[r], Vec64.mul(way, thicks[r] * LOCK_BACK))
			loops.append([Vec64.add(back, side), Vec64.add(middles[r], Vec64.mul(way, thicks[r])), Vec64.sub(back, side)])
		for r in loops.size() - 1:
			var a: Array = loops[r]
			var b: Array = loops[r + 1]
			var fa: Dictionary = follows[r]
			var fb: Dictionary = follows[r + 1]
			var mid := Vec64.mul(Vec64.add(middles[r], middles[r + 1]), 0.5)
			for i in 3:
				var j := (i + 1) % 3
				var mean := Vec64.mul(Vec64.add(Vec64.add(a[i], a[j]), Vec64.add(b[j], b[i])), 0.25)
				var away := Vec64.sub(mean, mid)
				# two triangles: a strand that turns has no flat sides
				_put(out, [a[i], a[j], b[j]], [fa, fa, fb], color, away)
				_put(out, [a[i], b[j], b[i]], [fa, fb, fb], color, away)
		var top: Dictionary = follows[0]
		var end: Dictionary = follows[-1]
		_put(out, loops[0], [top, top, top], color, Vec64.v(0.0, 0.0, 1.0))
		_put(out, loops[-1], [end, end, end], color, Vec64.v(0.0, 0.0, -1.0))
	return out


## Spiked hair: a point standing on each patch of the top of the head, on the top's hair. v: the values as built.
static func spikes(head: LowpolyLibrary.Head, v: Dictionary, color: Color, dz: float) -> Array:
	var sc := Scalp.of(head)
	var out: Array = []
	var t := float(HairSettings.STEPS.get(String(v["cut_top"]), 0.0)) * LowpolyAssembler.BULK_UNIT * SPIKE_SUNK
	var up := Vec64.v(0.0, 0.0, dz)
	var follow := [{"head": 1.0}, {"head": 1.0}, {"head": 1.0}]
	var lean := Vec64.v(float(SPIKE_LEAN[0]), float(SPIKE_LEAN[1]), float(SPIKE_LEAN[2]))
	for spot in spike_spots():
		var u := float(spot[0])
		var z := float(spot[1])
		var du := float(spot[2])
		var dh := float(spot[3])
		var foot: Array = []
		for ab in [[-du, -dh], [du, -dh], [du, dh], [-du, dh]]:
			foot.append(Vec64.add(sc.stand(u + float(ab[0]), z + float(ab[1]), t)[0], up))
		var center := sc.stand(u, z, t)
		var c := Vec64.add(center[0], up)
		var tip := Vec64.add(c, Vec64.mul(Vec64.add(center[1], lean), SPIKE_HIGH))
		for i in 4:
			var tri: Array = [foot[i], foot[(i + 1) % 4], tip]
			var mean := Vec64.div(Vec64.add(Vec64.add(tri[0], tri[1]), tri[2]), 3.0)
			_put(out, tri, follow, color, Vec64.sub(mean, c))
	return out


## A crest: a ridge along the middle of the head, from the hairline over the crown and down the back.
static func crest(head: LowpolyLibrary.Head, color: Color, dz: float) -> Array:
	var sc := Scalp.of(head)
	var out: Array = []
	var up := Vec64.v(0.0, 0.0, dz)
	var x := Vec64.v(1.0, 0.0, 0.0)
	var rows: Array = []
	for e in CREST:
		var got := sc.stand(float(e[0]), float(e[1]))
		var p := Vec64.add(got[0], up)
		var nrm: PackedFloat64Array = got[1]
		var h := CREST_HIGH * float(e[2])
		var foot := Vec64.sub(p, Vec64.mul(nrm, CREST_SUNK))
		var ridge := Vec64.add(p, Vec64.mul(nrm, h))
		rows.append([Vec64.add(foot, Vec64.mul(x, float(CREST_HALF[0]))), Vec64.sub(foot, Vec64.mul(x, float(CREST_HALF[0]))),
			Vec64.add(ridge, Vec64.mul(x, float(CREST_HALF[1]))), Vec64.sub(ridge, Vec64.mul(x, float(CREST_HALF[1])))])
	var follow := [{"head": 1.0}, {"head": 1.0}, {"head": 1.0}, {"head": 1.0}]
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		_put(out, [a[0], b[0], b[2], a[2]], follow, color, x)
		_put(out, [a[1], b[1], b[3], a[3]], follow, color, Vec64.mul(x, -1.0))
		_put(out, [a[2], b[2], b[3], a[3]], follow, color, Vec64.add(Vec64.sub(a[2], a[0]), Vec64.sub(b[2], b[0])))
	var first: Array = rows[0]
	var end: Array = rows[rows.size() - 1]
	_put(out, [first[0], first[1], first[3], first[2]], follow, color, Vec64.v(0.0, -1.0, 0.2))
	_put(out, [end[0], end[1], end[3], end[2]], follow, color, Vec64.v(0.0, 1.0, -0.3))
	return out
