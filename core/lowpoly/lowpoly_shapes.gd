@tool
class_name LowpolyShapes
extends RefCounted

## Special shapes on the low-poly figure: straps, skirt, cape (SPEC.md section 0); the hood is LowpolyHood and the
## shapes of their own LowpolyDrawn, both measured from the Fit below. The same as lowpoly/specials.py, which this is
## checked against corner by corner (tests/test_lowpoly.gd); read that file for the reasoning.
##
## Each takes the settings its item has (SpecialItem.param_spec: the same names, options and defaults) and is
## measured from the dressed figure (Fit), so it fits any body and stands clear of whatever is worn under it.
##
##   straps   two bands lying on the chest: up the front from the bottom of the belly, over the top beside the
##            neck, straight down the back. Fixed to the chest; they bend with it.
##   skirt    hanging cloth (LowpolyCloth), fixed at the waist line. Its settings choose its columns: how long each
##            is, where the cloth is cut open, how much it flares. With a waistband it also covers the waist as an
##            ordinary garment would (coverage()).
##   cape     hanging cloth, fixed along the shoulder line at the back.
##   armor    a stiff panel on the chest, on shoulder straps: LowpolyArmor.
##
## Full precision throughout (Vec64), as for the face and the cloth.

const BUILT: Array[String] = ["skirt", "cape", "straps", "hood", "ponytail", "bun", "horns", "pauldrons", "armor"]
const HANGS: Array[String] = ["skirt", "cape"]       ## placed after everything else worn; by layer, then draw order, among themselves

const SKIRT_LENGTH := {"to_seat": "upper_thigh", "to_knee": "knee", "to_shin": "shin", "to_ankle": "ankle"}   ## the band whose floor the hem reaches
const CAPE_LENGTH := {"to_waist": "waist", "to_knee": "knee", "to_ankle": "ankle"}
const CAPE_WIDTH := {"narrow": -1.0, "shoulders": 0.0, "wide": 1.0}
const MAX_SLANT := 6.0
const MIN_ROWS := 2.0               ## however steep the slant, the high side keeps this much cloth below the hips
const OPEN_AT_HEM := 2.0            ## a front opening: how far each flap's edge stands from the middle at the hem
## Not a setting: on an item with an open front cut away below its button (LowpolyFront), how far each flap's edge
## stands from the middle at the waist line; and how much further it parts by the hem.
const FRONT_GAP := "_front_gap"
const GAP_SPREAD := 1.4
const WRAP_PAST_MIDDLE := 1.0       ## a wrap: how far past the middle its cut edge ends, at the hem
const STRAP_PROUD := 0.12           ## how far a strap stands off what it lies on: a flat band, no thickness
const STRAP_STRAIGHT := 0.12        ## a strap takes no extra points where it runs this straight
const STRAP_SHRUG_PASSES := 4       ## how many times a strap's clavicle shares are raised to clear a shrugged shoulder
## A shape's corner further than this from both shoulder joints (at rest) follows the chest as it was made to
## (lowpoly/dress.py CLAVICLE_REACH: as far as a clavicle reaches on the skin, 4.5, and 3 more).
const CLAVICLE_REACH := 7.5
const STRAP_AT_WAIST := 0.6         ## where a strap meets the waist, as a share of the waist's half width


## The dressed figure, as a special shape measures it (lowpoly/dress.py Fit).
class Fit extends RefCounted:
	var body: LowpolyLibrary.Body       ## the bare body: its bands, rings and shares
	var figure: LowpolyFigure           ## dressed so far, in full precision (points64)
	var surface: Dictionary = {}        ## a bare body corner -> where it is once dressed (only those that moved)
	var laid: Array = []                ## cloth laid standing so far: [[polygon (flat points), role], ...]
	var cx := 12.0
	var head: LowpolyLibrary.Head       ## the head (its rings), for a hood and the shapes on the head; null if none
	var raise := 0.0                    ## how far the head is moved from the head library's heights onto this neck
	var head_corners := {}              ## a head corner's bare place (to a ten-thousandth) -> its number
	var crown_k := -1                   ## the head's top corner

	## The head, and its corners in the figure: numbers first to first + count - 1, before anything was dressed.
	func use_head(p_head: LowpolyLibrary.Head, p_raise: float, first: int, count: int) -> void:
		head = p_head
		raise = p_raise
		for k in range(first, first + count):
			var key := Vector3i(roundi(figure.points64[3 * k] * 1e4), roundi(figure.points64[3 * k + 1] * 1e4),
				roundi(figure.points64[3 * k + 2] * 1e4))
			if not head_corners.has(key):
				head_corners[key] = k
			if crown_k < 0 or figure.points64[3 * k + 2] > figure.points64[3 * crown_k + 2]:
				crown_k = k

	## Where a head corner (by its bare place) is once the figure is dressed; the place itself if no corner is there.
	func head_at(p: PackedFloat64Array) -> PackedFloat64Array:
		var key := Vector3i(roundi(p[0] * 1e4), roundi(p[1] * 1e4), roundi(p[2] * 1e4))
		return at(int(head_corners[key])) if head_corners.has(key) else p.duplicate()

	## The head's top corner, bare.
	func crown() -> PackedFloat64Array:
		return figure.point64(crown_k)

	## A band's bottom and top on this body.
	func band(name: String) -> PackedFloat64Array:
		return body.heights64[name]

	## The heights of the bare body's rings in those bands, bottom to top (to a ten-thousandth). A dome patch's corners
	## are on no level ring, and are left out.
	func heights(bands: Array) -> PackedFloat64Array:
		var seen := {}
		for p in body.polygons:
			if String(p["piece"]) != "skin" or bool(p["hidden"]) or not String(p.get("patch", "")).is_empty() \
					or not bands.has(RegionMap.key_band(String(p["region"]))):
				continue
			for k in p["corners"]:
				seen[roundi(body.points64[3 * k + 2] * 1e4)] = true
		var keys: Array = seen.keys()
		keys.sort()
		var out := PackedFloat64Array()
		for key in keys:
			out.append(int(key) / 1e4)
		return out

	## The bare body's own corners at a ring height, in order: the front center, then round by the figure's left.
	## Corner numbers (into the body, and the figure).
	func ring(z: float) -> PackedInt32Array:
		var seen := {}
		var order_seen: Array = []
		for p in body.polygons:
			if String(p["piece"]) != "skin" or bool(p["hidden"]):
				continue
			for k in p["corners"]:
				if absf(body.points64[3 * k + 2] - z) < 1e-6:
					var key := Vector3i(roundi(body.points64[3 * k] * 1e4), roundi(body.points64[3 * k + 1] * 1e4),
						roundi(body.points64[3 * k + 2] * 1e4))
					if not seen.has(key):
						order_seen.append(key)
					seen[key] = int(k)
		var ks := PackedInt32Array()
		var pts: Array = []
		for key in order_seen:
			ks.append(int(seen[key]))
			pts.append(bare(int(seen[key])))
		var out := PackedInt32Array()
		for i in _round(pts):
			out.append(ks[i])
		return out

	## Points in order round their middle: the front center first, then round by the figure's left. Their numbers.
	func _round(pts: Array) -> Array:
		var n := pts.size()
		if n == 0:
			return []
		var c := PackedFloat64Array([0.0, 0.0, 0.0])
		for p in pts:
			c = Vec64.add(c, p)
		c = Vec64.div(c, float(n))
		var angle: Array = []
		for i in n:
			var p: PackedFloat64Array = pts[i]
			angle.append([fposmod(atan2(p[0] - c[0], -(p[1] - c[1])), TAU), i])
		angle.sort_custom(func(a: Array, b: Array) -> bool:
			return float(a[0]) < float(b[0]) or (float(a[0]) == float(b[0]) and int(a[1]) < int(b[1])))
		var order: Array = []
		for e in angle:
			order.append(int(e[1]))
		var front := -1
		for i in order:
			var p: PackedFloat64Array = pts[i]
			if absf(p[0] - cx) < 1e-6 and (front < 0 or p[1] < (pts[front] as PackedFloat64Array)[1]):
				front = i
		if front < 0:
			front = order[0]
		var at := order.find(front)
		var out: Array = []
		for j in n:
			out.append(order[(at + j) % n])
		return out

	## The skin cut level at a ring height, in order as ring() gives a ring's corners: [the bare points, where each is
	## once dressed]. Where nothing crosses the height these are the ring's corners. Across a dome patch, whose corners
	## are on no level ring, they are where the height crosses the edges of its triangles as drawn (fans from each
	## polygon's first corner), dressed as those edges' corners are (lowpoly/dress.py Fit.section).
	func section(z: float) -> Array:
		var got := {}
		var keys: Array = []
		for p in body.polygons:
			if String(p["piece"]) != "skin" or bool(p["hidden"]):
				continue
			var c: PackedInt32Array = p["corners"]
			for k in c:
				if absf(body.points64[3 * k + 2] - z) < 1e-6 and not got.has(k):
					keys.append(k)
					got[k] = [bare(k), at(k)]
			for i in range(1, c.size() - 1):
				for e in [[c[0], c[i]], [c[i], c[i + 1]], [c[0], c[i + 1]]]:
					var a: int = e[0]
					var b: int = e[1]
					var za := body.points64[3 * a + 2]
					var zb := body.points64[3 * b + 2]
					if absf(za - z) < 1e-6 or absf(zb - z) < 1e-6 or (za - z) * (zb - z) > 0.0:
						continue
					if za > zb:                             # from the lower corner, whichever way the edge is drawn
						var swap := a
						a = b
						b = swap
						za = body.points64[3 * a + 2]
						zb = body.points64[3 * b + 2]
					var key := Vector2i(a, b)
					if got.has(key):
						continue
					var t := (z - za) / (zb - za)
					keys.append(key)
					got[key] = [Vec64.add(bare(a), Vec64.mul(Vec64.sub(bare(b), bare(a)), t)),
						Vec64.add(at(a), Vec64.mul(Vec64.sub(at(b), at(a)), t))]
		var pts: Array = []
		for key in keys:
			pts.append(got[key][0])
		var bare_pts: Array = []
		var worn_pts: Array = []
		for i in _round(pts):
			bare_pts.append(got[keys[i]][0])
			worn_pts.append(got[keys[i]][1])
		return [bare_pts, worn_pts]

	## Where one of the bare figure's corners (the body's, or the head's) is once the figure is dressed. The dressed
	## figure keeps every bare corner at its own number, so one that did not move is read from there.
	func at(k: int) -> PackedFloat64Array:
		return surface[k] if surface.has(k) else Vec64.at(figure.points64, k)

	func bare(k: int) -> PackedFloat64Array:
		return Vec64.at(body.points64, k)

	func shares(k: int) -> Dictionary:
		return figure.weights[k]

	## Every corner of the dressed figure (and of cloth laid so far) that a cloth of this kind hangs over, and its
	## height standing: [points (flat), heights].
	func points(kind: String) -> Array:
		var p := PackedFloat64Array()
		var z0 := PackedFloat64Array()
		for poly in figure.polygons:
			if not LowpolyCloth.hangs_over(kind, String(poly["piece"]), RegionMap.key_band(String(poly["region"]))):
				continue
			for k in poly["corners"]:
				p.append_array(Vec64.at(figure.points64, k))
				z0.append(figure.points64[3 * k + 2])
		if LowpolyCloth.hangs_over(kind, "cloth:", ""):
			for made in laid:
				var flat: PackedFloat64Array = made[0]
				p.append_array(flat)
				for i in flat.size() / 3:
					z0.append(flat[3 * i + 2])
		return [p, z0]

	var _shrug: Shrug = null

	## The shoulders shrugged their most, for this body (Shrug).
	func shrug() -> Shrug:
		if _shrug == null:
			_shrug = Shrug.new(body)
		return _shrug

	## triangles(bands) with the shoulders shrugged their most (Shrug), each corner moved by its shares.
	func shrugged(bands: Array) -> PackedFloat64Array:
		var sh := shrug()
		var out := PackedFloat64Array()
		for poly in figure.polygons:
			if String(poly["piece"]) != "skin" or not bands.has(RegionMap.key_band(String(poly["region"]))):
				continue
			var c: PackedInt32Array = poly["corners"]
			var m: Array = []
			for k in c:
				m.append(sh.moved(Vec64.at(figure.points64, k), figure.weights[k]))
			for i in range(1, c.size() - 1):
				out.append_array(m[0])
				out.append_array(m[i])
				out.append_array(m[i + 1])
		return out

	## The dressed skin in those bands, as triangles (nine numbers each).
	func triangles(bands: Array) -> PackedFloat64Array:
		var out := PackedFloat64Array()
		for poly in figure.polygons:
			if String(poly["piece"]) != "skin" or not bands.has(RegionMap.key_band(String(poly["region"]))):
				continue
			var c: PackedInt32Array = poly["corners"]
			for i in range(1, c.size() - 1):
				out.append_array(Vec64.at(figure.points64, c[0]))
				out.append_array(Vec64.at(figure.points64, c[i]))
				out.append_array(Vec64.at(figure.points64, c[i + 1]))
		return out


## The shoulders shrugged their most (LowpolyPose.SHRUG_MOST) under a still chest: where a corner goes by its shares,
## and the share of a clavicle that a shape's corner takes to keep its place over the skin (lowpoly/dress.py Shrug).
class Shrug extends RefCounted:
	var joints: Array = []                  ## the shoulder joints, left then right
	var turns: Array = []                   ## [A, t] of each clavicle at its most, under the chest: left, then right
	var tris := PackedFloat64Array()        ## the skin near the shoulders, per triangle: a, b, c, then them shrugged (18 each)
	var splits := PackedFloat64Array()      ## per triangle, each corner's (left, right) share of its chest and clavicles (6 each)
	var normals := PackedFloat64Array()     ## per triangle, its normal at rest, then shrugged (6 each; 0 for none)
	var balls := PackedFloat64Array()       ## per triangle, a ball round it: center and radius (4 each), to skip the far ones
	var _known := {}                        ## a place (its three numbers) -> what share() said there: a shape repeats its corners

	func _init(body: LowpolyLibrary.Body) -> void:
		for s in ["L", "R"]:
			joints.append(body.parts["upper_arm_" + s]["pivot64"])
			var r := LowpolyPose.clavicle_turn(s, LowpolyPose.SHRUG_MOST)
			var c: PackedFloat64Array = body.parts["clavicle_" + s]["pivot64"]
			turns.append([r, Vec64.sub(c, Vec64.apply(r, c))])
		for poly in body.polygons:
			if String(poly["piece"]) != "skin" or bool(poly["hidden"]):
				continue
			var cs: PackedInt32Array = poly["corners"]
			var near := false
			for k in cs:
				near = near or reach(Vec64.at(body.points64, k)) <= LowpolyShapes.CLAVICLE_REACH + 4.0
			if not near:
				continue
			var p: Array = []
			var split: Array = []
			var moved_: Array = []
			for k in cs:
				var v := Vec64.at(body.points64, k)
				var sh: Dictionary = body.shares[k]
				var whole := float(sh.get("chest", 0.0)) + float(sh.get("clavicle_L", 0.0)) + float(sh.get("clavicle_R", 0.0))
				var l := float(sh.get("clavicle_L", 0.0)) / whole if whole > 0.0 else 0.0
				var r := float(sh.get("clavicle_R", 0.0)) / whole if whole > 0.0 else 0.0
				p.append(v)
				split.append([l, r])
				moved_.append(moved(v, {"clavicle_L": l, "clavicle_R": r}))
			for i in range(1, cs.size() - 1):
				for x in [p[0], p[i], p[i + 1], moved_[0], moved_[i], moved_[i + 1]]:
					tris.append_array(x)
				for x in [split[0], split[i], split[i + 1]]:
					splits.append(float(x[0]))
					splits.append(float(x[1]))
				normals.append_array(_unit_normal(p[0], p[i], p[i + 1]))
				normals.append_array(_unit_normal(moved_[0], moved_[i], moved_[i + 1]))
				var mid := Vec64.mul(Vec64.add(Vec64.add(p[0], p[i]), p[i + 1]), 1.0 / 3.0)
				balls.append_array(mid)
				balls.append(maxf(Vec64.norm(Vec64.sub(p[0], mid)), maxf(Vec64.norm(Vec64.sub(p[i], mid)), Vec64.norm(Vec64.sub(p[i + 1], mid)))))

	static func _unit_normal(a: PackedFloat64Array, b: PackedFloat64Array, c: PackedFloat64Array) -> PackedFloat64Array:
		var n := Vec64.cross(Vec64.sub(b, a), Vec64.sub(c, a))
		var size := Vec64.norm(n)
		return Vec64.div(n, size) if size > 1e-9 else Vec64.v(0.0, 0.0, 0.0)

	## How far a point is from the nearer shoulder joint.
	func reach(v: PackedFloat64Array) -> float:
		return minf(Vec64.norm(Vec64.sub(v, joints[0])), Vec64.norm(Vec64.sub(v, joints[1])))

	## Where a corner with these shares goes: only its clavicle shares move it.
	func moved(v: PackedFloat64Array, shares: Dictionary) -> PackedFloat64Array:
		var out := v.duplicate()
		for i in 2:
			var k := float(shares.get("clavicle_L" if i == 0 else "clavicle_R", 0.0))
			if k != 0.0:
				var m: Array = turns[i]
				out = Vec64.add(out, Vec64.mul(Vec64.sub(Vec64.add(Vec64.apply(m[0], v), m[1]), v), k))
		return out

	## The clavicle and its share for a corner of a shape that lies on the figure at v, following the chest, so that
	## with the shoulder shrugged its most it keeps its place over the skin: [] far from both shoulders or over skin
	## that does not follow one, else [side ("L" or "R"), share]. lowpoly/dress.py Shrug.share.
	func share(v: PackedFloat64Array) -> Array:
		if splits.is_empty() or reach(v) > LowpolyShapes.CLAVICLE_REACH:
			return []
		if _known.has(v):
			return _known[v]
		# the first nearest triangle, as a search of them all in order finds it: a triangle whose ball is further off
		# than the nearest ball's triangle is cannot be nearer
		var x := v[0]
		var y := v[1]
		var z := v[2]
		var count := splits.size() / 6
		var guess := 0
		var guess_d := INF
		for t in count:
			var dx := x - balls[4 * t]
			var dy := y - balls[4 * t + 1]
			var dz := z - balls[4 * t + 2]
			var d := dx * dx + dy * dy + dz * dz
			if d < guess_d:
				guess_d = d
				guess = t
		var bound := sqrt(LowpolyShapes._nearest(v, Vec64.at(tris, 6 * guess), Vec64.at(tris, 6 * guess + 1), Vec64.at(tris, 6 * guess + 2))[3])
		var best := -1
		var w := PackedFloat64Array()
		for t in count:
			var dx := x - balls[4 * t]
			var dy := y - balls[4 * t + 1]
			var dz := z - balls[4 * t + 2]
			var far := balls[4 * t + 3] + bound
			if dx * dx + dy * dy + dz * dz > far * far * (1.0 + 1e-9) + 1e-12:
				continue
			var got := LowpolyShapes._nearest(v, Vec64.at(tris, 6 * t), Vec64.at(tris, 6 * t + 1), Vec64.at(tris, 6 * t + 2))
			if best < 0 or got[3] < w[3]:
				best = t
				w = got
		var left := w[0] * splits[6 * best] + w[1] * splits[6 * best + 2] + w[2] * splits[6 * best + 4]
		var right := w[0] * splits[6 * best + 1] + w[1] * splits[6 * best + 3] + w[2] * splits[6 * best + 5]
		if left <= 0.0 and right <= 0.0:
			_known[v] = []
			return []
		var side := 0 if left >= right else 1
		var a := Vec64.at(tris, 6 * best)
		var b := Vec64.at(tris, 6 * best + 1)
		var c := Vec64.at(tris, 6 * best + 2)
		var off := Vec64.sub(v, Vec64.add(Vec64.add(Vec64.mul(a, w[0]), Vec64.mul(b, w[1])), Vec64.mul(c, w[2])))
		var n := Vec64.at(normals, 2 * best)
		var mn := Vec64.at(normals, 2 * best + 1)
		off = Vec64.add(off, Vec64.mul(Vec64.sub(mn, n), Vec64.dot(off, n)))      # its height off the skin turns with it
		var goal := Vec64.add(Vec64.add(Vec64.add(Vec64.mul(Vec64.at(tris, 6 * best + 3), w[0]),
			Vec64.mul(Vec64.at(tris, 6 * best + 4), w[1])), Vec64.mul(Vec64.at(tris, 6 * best + 5), w[2])), off)
		var m: Array = turns[side]
		var step := Vec64.sub(Vec64.add(Vec64.apply(m[0], v), m[1]), v)  # where all the clavicle's share would take it
		var size := Vec64.dot(step, step)
		var k := clampf(Vec64.dot(step, Vec64.sub(goal, v)) / size, 0.0, 1.0) if size > 1e-9 else (left if side == 0 else right)
		_known[v] = [("L" if side == 0 else "R"), k] if k > 0.0 else []
		return _known[v]

	## Where a corner at v that follows the chest goes, once it follows its clavicle too.
	func follow(v: PackedFloat64Array) -> PackedFloat64Array:
		var got := share(v)
		return v.duplicate() if got.is_empty() else moved(v, {"clavicle_" + String(got[0]): float(got[1])})


## Shapes that lie on the figure (its polygons from `first` on: straps, a hood, hair, a drawn shape) are made following
## the chest. Near a shoulder they follow its clavicle as the skin under them does: a corner's chest share is split
## between the chest and the clavicle as Shrug.share says (hair that swings: the share of its bone, which stands in
## for the chest's). A corner that already follows a clavicle is left as it is. lowpoly/dress.py follow_clavicles.
static func follow_clavicles(f: LowpolyFigure, first: int, body: LowpolyLibrary.Body) -> void:
	var shrug := Shrug.new(body)
	for j in range(first, f.polygons.size()):
		if f.polygons[j].has("stiff"):                       # armor's panels: fixed to the chest, and never bent
			continue
		for k in f.polygons[j]["corners"]:
			var w: Dictionary = f.weights[k]
			var key := "chest"
			for bone in LowpolyHair.HANG_BONES:
				if not w.has(key) and w.has(bone):
					key = bone
			if not w.has(key) or w.has("clavicle_L") or w.has("clavicle_R"):
				continue
			var got := shrug.share(Vec64.at(f.points64, k))
			if got.is_empty():
				continue
			var c := float(w[key])
			var nw := w.duplicate()
			nw[key] = c * (1.0 - float(got[1]))
			nw["clavicle_" + String(got[0])] = c * float(got[1])
			f.weights[k] = nw


## The point of the triangle (a, b, c) nearest p, as its weights on the three corners, and the distance squared:
## [wa, wb, wc, d2]. Ericson's regions, in his order: each corner, then each edge, then inside (lowpoly/dress.py
## nearest_on_triangles, which does all the triangles at once).
static func _nearest(p: PackedFloat64Array, a: PackedFloat64Array, b: PackedFloat64Array, c: PackedFloat64Array) -> PackedFloat64Array:
	var ab := Vec64.sub(b, a)
	var ac := Vec64.sub(c, a)
	var ap := Vec64.sub(p, a)
	var bp := Vec64.sub(p, b)
	var cp := Vec64.sub(p, c)
	var d1 := Vec64.dot(ab, ap)
	var d2 := Vec64.dot(ac, ap)
	var d3 := Vec64.dot(ab, bp)
	var d4 := Vec64.dot(ac, bp)
	var d5 := Vec64.dot(ab, cp)
	var d6 := Vec64.dot(ac, cp)
	var vc := d1 * d4 - d3 * d2
	var vb := d5 * d2 - d1 * d6
	var va := d3 * d6 - d5 * d4
	var w: PackedFloat64Array
	if d1 <= 0.0 and d2 <= 0.0:
		w = PackedFloat64Array([1.0, 0.0, 0.0])
	elif d3 >= 0.0 and d4 <= d3:
		w = PackedFloat64Array([0.0, 1.0, 0.0])
	elif d6 >= 0.0 and d5 <= d6:
		w = PackedFloat64Array([0.0, 0.0, 1.0])
	elif vc <= 0.0 and d1 >= 0.0 and d3 <= 0.0:
		w = PackedFloat64Array([1.0 - d1 / (d1 - d3), d1 / (d1 - d3), 0.0])
	elif vb <= 0.0 and d2 >= 0.0 and d6 <= 0.0:
		w = PackedFloat64Array([1.0 - d2 / (d2 - d6), 0.0, d2 / (d2 - d6)])
	elif va <= 0.0 and d4 - d3 >= 0.0 and d5 - d6 >= 0.0:
		var e := (d4 - d3) / ((d4 - d3) + (d5 - d6))
		w = PackedFloat64Array([0.0, 1.0 - e, e])
	else:
		var s := va + vb + vc
		w = PackedFloat64Array([1.0 - vb / s - vc / s, vb / s, vc / s])
	var q := Vec64.add(Vec64.add(Vec64.mul(a, w[0]), Vec64.mul(b, w[1])), Vec64.mul(c, w[2]))
	var gap := Vec64.sub(p, q)
	w.append(Vec64.dot(gap, gap))
	return w


## A shape's settings: its defaults, with what the item sets.
static func settings(kind: String, params: Dictionary) -> Dictionary:
	var out := SpecialItem.default_params(kind)
	for key in params.keys():
		if out.has(key):
			out[key] = params[key]
	return out


## Settings read as lowpoly/specials.py reads them, so that a hand-edited file of the wrong type still builds: a word
## from anything (a number that is not one of the options falls back to the default), Python's truth for a flag (any
## non-empty text is on), and a whole number from a number or a numeric text (anything else: the default).
static func _text(v: Variant) -> String:
	return str(v)


static func _flag(v: Variant) -> bool:
	if v is String:
		return not (v as String).is_empty()
	if v is bool or v is int or v is float:
		return bool(v)
	return v != null


static func _whole(v: Variant, fallback: int) -> int:
	if v is int or v is float or v is bool:
		return int(v)
	if v is String and (v as String).is_valid_float():
		return int(float(v))
	return fallback


## Regions a shape covers as an ordinary garment would: {region: {role, bulk}}.
static func coverage(kind: String, params: Dictionary) -> Dictionary:
	var out := {}
	if kind == "skirt" and _flag(settings(kind, params)["waistband"]):
		for s in ["L", "R"]:
			for f in ["F", "B"]:
				out["waist.%s.%s" % [s, f]] = {"role": "cloth", "bulk": 1}     # a one-row band, in the cloth color
	return out


## Level directions pointing out of a closed ring of points, one per point.
static func outward(ring: Array) -> Array:
	var n := ring.size()
	var c := PackedFloat64Array([0.0, 0.0, 0.0])
	for p in ring:
		c = Vec64.add(c, p)
	c = Vec64.div(c, float(n))
	var out: Array = []
	for i in n:
		var t := Vec64.sub(ring[(i + 1) % n], ring[(i - 1 + n) % n])
		var d := Vec64.v(t[1], -t[0], 0.0)
		if Vec64.dot(d, Vec64.sub(ring[i], c)) < 0.0:
			d = Vec64.neg(d)
		out.append(Vec64.unit(d))
	return out


static func _mix(a: Dictionary, b: Dictionary, f: float) -> Dictionary:
	var out := {}
	for part in a.keys():
		out[part] = float(out.get(part, 0.0)) + (1.0 - f) * float(a[part])
	for part in b.keys():
		out[part] = float(out.get(part, 0.0)) + f * float(b[part])
	var kept := {}
	for part in out.keys():
		if float(out[part]) > 1e-9:
			kept[part] = out[part]
	return kept


static func _argmax(xs: PackedFloat64Array) -> int:
	var best := 0
	for i in xs.size():
		if xs[i] > xs[best]:
			best = i
	return best


static func _argmin(xs: PackedFloat64Array) -> int:
	var best := 0
	for i in xs.size():
		if xs[i] < xs[best]:
			best = i
	return best


# --------------------------------------------------------------------------------------------- skirt ---

## Returns [LowpolyCloth or null, notes].
static func skirt(fit: Fit, params: Dictionary, colors: Dictionary, name: String) -> Array:
	var p := settings("skirt", params)
	var notes: Array[String] = []
	var gap := float(params.get(FRONT_GAP, 0.0))
	var cx := fit.cx
	var z_top := fit.band("hips")[1]                       # the waist line: the cloth is fixed along it
	var z_hip := fit.band("hips")[0]                       # below here an opening is open
	var ring := fit.ring(z_top)
	var n := ring.size()
	var xs := PackedFloat64Array()
	for k in ring:
		xs.append(fit.bare(k)[0] - cx)
	if n % 2 != 0 or n < 8 or absf(xs[0]) > 1e-6 or absf(xs[n / 2]) > 1e-6 or _argmax(xs) != 2 or _argmin(xs) != n - 2:
		return [null, ["%s: the waist is not a ring this expects (the front center first, the sides third from it)" % name]]
	# front, round by the figure's left, to the back and on; round the back, one point each side or more (NOTES 4zzv)
	const F := 0
	const AL := 1
	const SL := 2
	var R := n / 2
	var SR := n - 2
	var AR := n - 1
	var BL: Array = range(SL + 1, R)
	var BR: Array = range(R + 1, SR)
	var w: Array = []
	var sh: Array = []
	for k in ring:
		w.append(fit.at(k))
		sh.append(fit.shares(k))
	var d := outward(w)
	# the sides, the widest points: straight out (from their neighbors they lean toward the nearer one, and a side
	# column leaning forward lets a knee through; NOTES 4zzv)
	d[SL] = Vec64.v(1.0, 0.0, 0.0)
	d[SR] = Vec64.v(-1.0, 0.0, 0.0)
	var hem_z: float = fit.band(String(SKIRT_LENGTH.get(_text(p["length"]), "knee")))[0]
	# flare: the hem is that much wider than the hips, all round, widening evenly below them
	var flare := atan2(float(clampi(_whole(p["flare"], 1), 0, 3)), z_hip - hem_z)
	var four := _text(p["panels"]) == "four"
	var opening := _text(p["opening"])
	if not (opening in ["none", "wrap", "front"]):
		notes.append("%s: unknown opening '%s'" % [name, opening])
		opening = "none"
	var left := _text(p["side"]) != "right"               # the side the hem rises toward and a wrap opens on
	var slant := clampf(float(_whole(p["slant"], 0)), 0.0, minf(MAX_SLANT, maxf(0.0, z_hip - hem_z - MIN_ROWS)))
	var trim := _flag(p["hem_trim"])
	var got := fit.points(LowpolyCloth.OVER_SKIRT)
	var pp: PackedFloat64Array = got[0]
	var z0: PackedFloat64Array = got[1]
	var rest := LowpolyPose.rest()
	var levels := PackedFloat64Array()
	for z in fit.heights(["hips"]):
		if z_hip < z and z < z_top - 1e-6:
			levels.append(z)

	# Where each of the ring's columns hangs at the hem: the width the slant runs across, and what an opening is
	# measured along.
	var base: Array = []
	for k in n:
		var dk: PackedFloat64Array = d[k]
		base.append(LowpolyCloth.Column.make(w[k], sh[k], dk, Vec64.v(dk[1], -dk[0], 0.0), hem_z, trim, flare, [], 1.0, levels))
	var all := PackedInt32Array()
	for k in n:
		all.append(k)
	var first := LowpolyCloth.make(name, base, [[all, true]], colors, "pelvis", LowpolyCloth.OVER_SKIRT)
	first.settle(rest, pp, z0)
	var at_hem := first.ends(rest, pp, z0)
	var xh := PackedFloat64Array()
	for k in n:
		xh.append(at_hem[3 * k] - cx)
	var lo: float = xh[_argmin(xh)]
	var hi: float = xh[_argmax(xh)]

	var hem_at := func(x: float) -> float:
		var t := clampf((x - lo) / maxf(hi - lo, 1e-9), 0.0, 1.0)
		return hem_z + (t if left else 1.0 - t) * slant

	var cols: Array = []
	## A column at ring point a, or part of the way from a to b. Returns its number.
	## opts: hem, trim_on, spread, side (each optional)
	var add := func(a: int, b: int = -1, f: float = 0.0, opts: Dictionary = {}) -> int:
		if b < 0:
			b = a
		var top := Vec64.lerp3(w[a], w[b], f)
		var out := Vec64.unit(Vec64.lerp3(d[a], d[b], f))
		var x := xh[a] + f * (xh[b] - xh[a])
		var side: PackedFloat64Array = opts.get("side", Vec64.v(out[1], -out[0], 0.0))
		var hem: float = opts["hem"] if opts.has("hem") else float(hem_at.call(x))
		cols.append(LowpolyCloth.Column.make(top, _mix(sh[a], sh[b], f), out, side, hem,
			bool(opts.get("trim_on", trim)), flare, opts.get("spread", []), 1.0, levels))
		return cols.size() - 1

	var near := func(k: int) -> int:                       # ring points named from the open (or high) side
		return k if left else (n - k) % n
	var sign := 1.0 if left else -1.0
	var u := func(k: int) -> float:                        # how far toward that side a column hangs
		return sign * xh[near.call(k)]

	## A wrap's front on its open side, from the middle out to its edge (ring point edge_a, or part of the way from
	## edge_a to edge_b). The cloth is cut on a line from that edge at the hips to just past the middle at the level
	## hem. Returns the columns, from the middle outward.
	var open_front := func(edge_a: int, edge_b: int, edge_f: float) -> Array:
		var u_front: float = u.call(1)
		var u_edge: float = float(u.call(edge_a)) + edge_f * (float(u.call(edge_b)) - float(u.call(edge_a)))
		var slope := (z_hip - hem_z) / maxf(u_edge - WRAP_PAST_MIDDLE, 1e-6)
		var cut := func(uu: float) -> float:
			return hem_z + (uu - WRAP_PAST_MIDDLE) * slope
		var hem_u := func(uu: float) -> float:
			return hem_at.call(sign * uu)
		var u_meet := WRAP_PAST_MIDDLE                     # where the cut meets the hem
		for _i in 60:
			u_meet = WRAP_PAST_MIDDLE + (float(hem_u.call(u_meet)) - hem_z) / slope
		var made: Array = []
		if u_meet < u_front - 0.3:                         # the cut meets the hem before the front corner
			made.append(add.call(F, near.call(1), u_meet / u_front, {"hem": hem_u.call(u_meet)}))
			made.append(add.call(near.call(1), -1, 0.0, {"hem": cut.call(u_front), "trim_on": false}))
		elif u_meet > u_front + 0.3 and u_meet < u_edge - 0.3:      # or beyond it
			made.append(add.call(near.call(1)))
			made.append(add.call(near.call(1), near.call(2), (u_meet - u_front) / (float(u.call(2)) - u_front),
				{"hem": hem_u.call(u_meet)}))
		else:
			made.append(add.call(near.call(1), -1, 0.0, {"hem": maxf(hem_u.call(u_front), cut.call(u_front))}))
		# the edge itself: cloth to the hips only
		made.append(add.call(near.call(edge_a), near.call(edge_b), edge_f, {"hem": z_hip, "trim_on": false}))
		return made

	var half := 0.5
	var back_two := func() -> Array:
		var made: Array = [add.call(SL, BL[0], half)]
		for k in BL + [R] + BR:
			made.append(add.call(k))
		made.append(add.call(BR[-1], SR, half))
		return made
	var sheets: Array = []
	if opening == "none":
		if four:
			var ring_cols: Array = []
			for k in n:
				ring_cols.append(add.call(k))
			sheets = [[ring_cols, true]]
		else:                                              # front and back cloths, the sides open
			var front_cols: Array = [add.call(SR, AR, half), add.call(AR), add.call(F), add.call(AL), add.call(AL, SL, half)]
			sheets = [[front_cols, false], [back_two.call(), false]]
	elif opening == "wrap":
		if four:
			var run: Array = []                            # side, round the back, to the front
			for k in range(SL, n):
				run.append(add.call(near.call(k)))
			run.append(add.call(F))
			run.append_array(open_front.call(2, 2, 0.0))
			sheets = [[run, false]]
		else:
			var run: Array = [add.call(near.call(SR), near.call(AR), half), add.call(near.call(AR)), add.call(F)]
			run.append_array(open_front.call(1, 2, half))
			sheets = [[run, false], [back_two.call(), false]]
	else:                                                  # open down the front: two flaps
		var flap := func(s: float) -> int:
			if gap <= 0.0:
				return add.call(F, -1, 0.0, {"hem": hem_at.call(s * OPEN_AT_HEM), "spread": [z_hip, OPEN_AT_HEM],
					"side": Vec64.v(s, 0.0, 0.0)})
			# the flaps already apart at the waist line, as an open front's cutaway is (a tailcoat's tails, a frock
			# coat): that far out along the waist ring, past its next point toward the side where that is nearer the middle
			var a := AL if s > 0.0 else AR
			var b := SL if s > 0.0 else SR
			var wa: PackedFloat64Array = w[a]
			var wb: PackedFloat64Array = w[b]
			var xa := absf(wa[0] - cx)
			var settings := {"hem": hem_at.call(s * (gap + GAP_SPREAD)), "spread": [z_top, GAP_SPREAD], "side": Vec64.v(s, 0.0, 0.0)}
			if gap <= xa:
				return add.call(F, a, gap / xa, settings)
			return add.call(a, b, minf((gap - xa) / maxf(absf(wb[0] - cx) - xa, 1e-9), 1.0), settings)
		var wl: PackedFloat64Array = w[AL]
		var wr: PackedFloat64Array = w[AR]
		var past_l := gap > absf(wl[0] - cx)               # the flap starts beyond the ring's next point
		var past_r := gap > absf(wr[0] - cx)
		if four:
			var run: Array = [flap.call(1.0)]
			for k in range(AL, n):
				if not ((k == AL and past_l) or (k == AR and past_r)):
					run.append(add.call(k))
			run.append(flap.call(-1.0))
			sheets = [[run, false]]
		else:
			var one: Array = [flap.call(1.0)]
			if not past_l:
				one.append(add.call(AL))
			one.append(add.call(AL, SL, half))
			var two: Array = [add.call(SR, AR, half)]
			if not past_r:
				two.append(add.call(AR))
			two.append(flap.call(-1.0))
			sheets = [[one, false], [two, false], [back_two.call(), false]]
	var cloth := LowpolyCloth.make(name, cols, sheets, colors, "pelvis", LowpolyCloth.OVER_SKIRT)
	cloth.settle(rest, pp, z0)
	return [cloth, notes]


# ---------------------------------------------------------------------------------------------- cape ---

## Returns [LowpolyCloth or null, notes].
static func cape(fit: Fit, params: Dictionary, colors: Dictionary, name: String) -> Array:
	var p := settings("cape", params)
	var cx := fit.cx
	var z_top := fit.band("collar")[0]                     # the shoulder line, under the collar
	var hem_z: float = fit.band(String(CAPE_LENGTH.get(_text(p["length"]), "knee")))[0]
	if hem_z >= z_top:
		return [null, ["%s: its hem is not below its shoulders" % name]]
	var ring := fit.ring(z_top)
	var xs := PackedFloat64Array()
	for k in ring:
		xs.append(fit.bare(k)[0] - cx)
	var n := ring.size()
	if n % 2 != 0 or n < 8 or _argmax(xs) != 2 or _argmin(xs) != n - 2:
		return [null, ["%s: the shoulder line is not a ring this expects (the front center first, the sides third from it)" % name]]
	var tops: Array = []
	var sh: Array = []
	for i in range(2, n - 1):                              # shoulder, round the back, shoulder
		tops.append(fit.at(ring[i]))
		sh.append(fit.shares(ring[i]))
	var extra: float = CAPE_WIDTH.get(_text(p["width"]), 0.0)
	var last := tops.size() - 1
	for pair in [[0, 1], [last, last - 1]]:                # narrower or wider than the shoulders, by a unit
		var e: int = pair[0]
		var inner: int = pair[1]
		var s := signf(tops[e][0] - cx)
		if extra > 0.0:
			tops[e] = Vec64.add(tops[e], Vec64.v(s * extra, 0.0, 0.0))
		elif extra < 0.0:
			var f := minf(0.9, -extra / maxf(absf(tops[e][0] - tops[inner][0]), 1e-6))
			tops[e] = Vec64.lerp3(tops[e], tops[inner], f)
			sh[e] = _mix(sh[e], sh[inner], f)
	var flare := float(clampi(_whole(p["flare"], 1), 0, 3))
	var half := 0.0
	for t in tops:
		half = maxf(half, absf(t[0] - cx))
	var cols: Array = []
	var order := PackedInt32Array()
	for i in tops.size():
		var ux: float = (tops[i][0] - cx) / half          # the hem is wider than the shoulders by the flare
		cols.append(LowpolyCloth.Column.make(tops[i], sh[i], Vec64.v(0.0, 1.0, 0.0), Vec64.v(1.0, 0.0, 0.0), hem_z,
			_flag(p["hem_trim"]), 0.0, [z_top, flare * ux]))
		order.append(i)
	var cloth := LowpolyCloth.make(name, cols, [[order, false]], colors, "chest", LowpolyCloth.OVER_CAPE,
		Vec64.v(0.0, 1.0, 0.0))
	var got := fit.points(LowpolyCloth.OVER_CAPE)
	cloth.settle(LowpolyPose.rest(), got[0], got[1])
	return [cloth, []]


# -------------------------------------------------------------------------------------------- straps ---

## Where a closed ring of points crosses the upright plane at x: at the front, or at the back. Empty if nowhere.
static func _cross(loop: Array, x: float, back: bool) -> PackedFloat64Array:
	var best := PackedFloat64Array()
	var n := loop.size()
	for i in n:
		var a: PackedFloat64Array = loop[i]
		var b: PackedFloat64Array = loop[(i + 1) % n]
		if (a[0] - x) * (b[0] - x) > 0.0 or absf(a[0] - b[0]) < 1e-9:
			continue
		var p := Vec64.add(a, Vec64.mul(Vec64.sub(b, a), (x - a[0]) / (b[0] - a[0])))
		if best.is_empty() or (p[1] > best[1] if back else p[1] < best[1]):
			best = p
	return best


## How far along `direction` the surface (triangles) still is, at the furthest of these points, up to `limit`; 0 where
## it is not in the way. Only triangles near the points are looked at: a hit is never further than `limit` along.
static func _above(points: Array, direction: PackedFloat64Array, tris: PackedFloat64Array, limit := 3.0) -> float:
	var lo := PackedFloat64Array([INF, INF, INF])
	var hi := PackedFloat64Array([-INF, -INF, -INF])
	for p in points:
		var q: PackedFloat64Array = p
		for c in 3:
			lo[c] = minf(lo[c], minf(q[c], q[c] + limit * direction[c]))
			hi[c] = maxf(hi[c], maxf(q[c], q[c] + limit * direction[c]))
	var near := PackedInt32Array()
	for t in tris.size() / 9:
		var inside := true
		for c in 3:
			var a := minf(tris[9 * t + c], minf(tris[9 * t + 3 + c], tris[9 * t + 6 + c]))
			var b := maxf(tris[9 * t + c], maxf(tris[9 * t + 3 + c], tris[9 * t + 6 + c]))
			inside = inside and b >= lo[c] - 0.01 and a <= hi[c] + 0.01
		if inside:
			near.append(t)
	var best := 0.0
	for t in near:
		var a := Vec64.at(tris, 3 * t)
		var e1 := Vec64.sub(Vec64.at(tris, 3 * t + 1), a)
		var e2 := Vec64.sub(Vec64.at(tris, 3 * t + 2), a)
		var h := Vec64.cross(direction, e2)
		var det := Vec64.dot(e1, h)
		if not absf(det) > 1e-12:
			continue
		var inv := 1.0 / det
		for p in points:
			var s := Vec64.sub(p, a)
			var u := Vec64.dot(s, h) * inv
			var q := Vec64.cross(s, e1)
			var v := Vec64.dot(q, direction) * inv
			var far := Vec64.dot(e2, q) * inv
			if u >= -1e-9 and v >= -1e-9 and u + v <= 1.0 + 1e-9 and far > 1e-6 and far < limit:
				best = maxf(best, far)
	return best


## How far the surface (triangles, nine numbers each) stands above the triangle `face` ([a, b, c], wound to face out),
## where it is over the face: 0 if it is nowhere over it, and none further than `limit` counts. Exact for flat
## triangles: the most is at a corner of the face (under the surface), a corner of the surface (over the face), or
## where an edge of the surface crosses an edge of the face (lowpoly/specials.py _through).
static func _through(face: Array, tris: PackedFloat64Array, limit := 1.0) -> float:
	var a: PackedFloat64Array = face[0]
	var b: PackedFloat64Array = face[1]
	var c: PackedFloat64Array = face[2]
	var n := Vec64.cross(Vec64.sub(b, a), Vec64.sub(c, a))
	var size := Vec64.norm(n)
	if size < 1e-12 or tris.is_empty():
		return 0.0
	n = Vec64.div(n, size)
	# a triangle wholly under the face's plane, or wholly further than the limit, cannot come through it
	var kept := PackedFloat64Array()
	for t in tris.size() / 9:
		var low := INF
		var high := -INF
		for i in 3:
			var hk := (tris[9 * t + 3 * i] - a[0]) * n[0] + (tris[9 * t + 3 * i + 1] - a[1]) * n[1] + (tris[9 * t + 3 * i + 2] - a[2]) * n[2]
			low = minf(low, hk)
			high = maxf(high, hk)
		if high > 0.0 and low < limit:
			kept.append_array(tris.slice(9 * t, 9 * t + 9))
	tris = kept
	if tris.is_empty():
		return 0.0
	var most := _above([a, b, c], n, tris, limit)
	var e1 := Vec64.div(Vec64.sub(b, a), Vec64.norm(Vec64.sub(b, a)))
	var e2 := Vec64.cross(n, e1)
	# the face in its own plane: a at the origin, b along x
	var bx := Vec64.dot(Vec64.sub(b, a), e1)
	var by := Vec64.dot(Vec64.sub(b, a), e2)
	var cx_ := Vec64.dot(Vec64.sub(c, a), e1)
	var cy_ := Vec64.dot(Vec64.sub(c, a), e2)
	var fx := PackedFloat64Array([0.0, bx, cx_])
	var fy := PackedFloat64Array([0.0, by, cy_])
	var count := tris.size() / 3
	var h := PackedFloat64Array()
	var px := PackedFloat64Array()
	var py := PackedFloat64Array()
	h.resize(count)
	px.resize(count)
	py.resize(count)
	for k in count:
		var dx := tris[3 * k] - a[0]
		var dy := tris[3 * k + 1] - a[1]
		var dz := tris[3 * k + 2] - a[2]
		h[k] = dx * n[0] + dy * n[1] + dz * n[2]
		px[k] = dx * e1[0] + dy * e1[1] + dz * e1[2]
		py[k] = dx * e2[0] + dy * e2[1] + dz * e2[2]
		if h[k] > 0.0 and h[k] < limit \
				and bx * py[k] - by * px[k] >= 0.0 \
				and (cx_ - bx) * (py[k] - by) - (cy_ - by) * (px[k] - bx) >= 0.0 \
				and (0.0 - cx_) * (py[k] - cy_) - (0.0 - cy_) * (px[k] - cx_) >= 0.0:
			most = maxf(most, h[k])
	for t in count / 3:
		for edge in 3:
			var u := 3 * t + edge
			var v := 3 * t + (edge + 1) % 3
			var dx := px[v] - px[u]
			var dy := py[v] - py[u]
			for side in 3:
				var p0x := fx[side]
				var p0y := fy[side]
				var ex := fx[(side + 1) % 3] - p0x
				var ey := fy[(side + 1) % 3] - p0y
				var den := dx * ey - dy * ex
				if not absf(den) > 1e-12:
					continue
				var rx := p0x - px[u]
				var ry := p0y - py[u]
				var s_ := (rx * ey - ry * ex) / den
				var t_ := (rx * dy - ry * dx) / den
				if s_ >= 0.0 and s_ <= 1.0 and t_ >= 0.0 and t_ <= 1.0:
					var hh := h[u] + s_ * (h[v] - h[u])
					if hh > 0.0 and hh < limit:
						most = maxf(most, hh)
	return most


## Returns [[{pts (flat), color, shares (one per corner)}, ...], notes].
static func straps(fit: Fit, params: Dictionary, colors: Dictionary, name: String) -> Array:
	var p := settings("straps", params)
	var cx := fit.cx
	var cy := 12.0
	var width := float(clampi(_whole(p["width"], 1), 1, 2))
	var half := 0.5 * width
	var z0 := fit.band("belly")[0]
	var z1 := fit.band("collar")[0]
	var z2 := fit.band("collar")[1]
	var zs := PackedFloat64Array()                          # up the chest
	for z in fit.heights(["belly", "lower_chest", "upper_chest"]):
		if z0 - 1e-6 <= z and z <= z1 + 1e-6:
			zs.append(z)
	var bare := {}
	var worn := {}
	var all_z := zs.duplicate()
	all_z.append(z2)
	for z in all_z:
		var cut := fit.section(z)                           # across the bust's patch: the chest cut level there
		bare[roundi(z * 1e4)] = cut[0]                      # by height to a ten-thousandth: the rings' own heights
		worn[roundi(z * 1e4)] = cut[1]
	var max_x := func(loop: Array) -> float:
		var m := -INF
		for q in loop:
			m = maxf(m, (q as PackedFloat64Array)[0])
		return m
	var at_z := func(table: Dictionary, z: float) -> Array:
		return table.get(roundi(z * 1e4), [])
	if not bare.has(roundi(z1 * 1e4)) or not bare.has(roundi(z0 * 1e4)) or zs.is_empty():
		return [[], ["%s: the chest's rings are not where the bands say" % name]]
	var edge: float = float(max_x.call(at_z.call(bare, z1))) - cx
	var beside_neck: float = float(max_x.call(at_z.call(bare, z2))) - cx
	if edge < beside_neck + 1.0:
		return [[], ["%s: the chest has no room beside the neck for a strap" % name]]
	# Over the shoulder a strap sits halfway between the neck and the edge of the chest's top row; a second unit of
	# width goes outward if the top row reaches that far, otherwise in toward the neck. From there it runs straight
	# to the front of the waist (lowpoly/specials.py).
	var at_top := 0.5 * (beside_neck + edge)
	if width >= 2.0:
		at_top += 0.5 if at_top + 1.5 <= edge + 0.25 else -0.5
	var at_waist := minf(at_top, STRAP_AT_WAIST * (float(max_x.call(at_z.call(bare, z0))) - cx) + (0.5 if width >= 2.0 else 0.0))
	var where := func(z: float) -> float:
		return at_waist + (at_top - at_waist) * (z - z0) / (z1 - z0)
	var over := ["waist", "belly", "lower_chest", "upper_chest", "collar", "neck"]
	var tris := fit.triangles(over)
	var shrug := fit.shrug()
	var shrugged := fit.shrugged(over)                      # the shoulders shrugged their most (Shrug)
	var boxes := PackedFloat64Array()                       # each of its triangles' least and most x, y, z
	for t in shrugged.size() / 9:
		for c in 3:
			boxes.append(minf(shrugged[9 * t + c], minf(shrugged[9 * t + 3 + c], shrugged[9 * t + 6 + c])))
		for c in 3:
			boxes.append(maxf(shrugged[9 * t + c], maxf(shrugged[9 * t + 3 + c], shrugged[9 * t + 6 + c])))
	var bottom_share := fit.shares(fit.ring(zs[0])[0])               # the belly's bottom row bends a little with the waist
	var inside := Vec64.v(cx, cy + 0.2, 0.5 * (z0 + z1))
	var polys: Array = []
	for sign in [1.0, -1.0]:
		var stations: Array = []                             # [inner edge, fold, outer edge, folded]: up the front, over, down the back
		var top_at := -1
		for back in [false, true]:
			var run: Array = []
			for z in zs:
				var loop: Array = at_z.call(worn, z)
				var room := -INF
				for q in loop:
					room = maxf(room, sign * (q[0] - cx))
				var c := minf(float(where.call(z)), room - half - 0.2)        # a waist too narrow for it: move in
				var lo: float = cx + sign * (c - half)
				var hi: float = cx + sign * (c + half)
				var inner := _cross(loop, lo, back)
				var outer := _cross(loop, hi, back)
				if inner.is_empty() or outer.is_empty():
					return [[], ["%s: the chest is too narrow for them" % name]]
				# a corner of the ring under the strap: the strap folds over it
				var front_y := 0.5 * (inner[1] + outer[1])
				var fold := PackedFloat64Array()
				var fold_off := INF
				for q in loop:
					if minf(lo, hi) + 0.08 < q[0] and q[0] < maxf(lo, hi) - 0.08 and absf(q[1] - front_y) < 2.5 \
							and ((q[1] > cy + 0.3) == back):
						var off := absf(q[0] - cx - sign * c)
						if fold.is_empty() or off < fold_off:
							fold = q
							fold_off = off
				run.append([inner, fold if not fold.is_empty() else _cross(loop, cx + sign * c, back), outer, not fold.is_empty()])
			if not back:
				stations.append_array(run)
				var a: PackedFloat64Array = _furthest(at_z.call(worn, z1), sign, cx)
				var b: PackedFloat64Array = _furthest(at_z.call(worn, z2), sign, cx)
				var up := Vec64.sub(b, a)                    # the slope from the shoulder up to the neck
				if absf(up[0]) < 1e-6:
					return [[], ["%s: no shoulder slope to cross" % name]]
				var on := func(x: float) -> PackedFloat64Array:
					return Vec64.add(a, Vec64.mul(up, clampf((x - a[0]) / up[0], 0.0, 1.0)))
				stations.append([on.call(cx + sign * (at_top - half)), on.call(cx + sign * at_top),
					on.call(cx + sign * (at_top + half)), false])
				top_at = stations.size() - 1
			else:
				run.reverse()
				stations.append_array(run)
		var count := stations.size()
		var keep := PackedInt32Array([0])                    # drop the stations where the strap runs straight
		for i in range(1, count - 1):
			var bend := 0.0
			for e in 3:
				var a: PackedFloat64Array = stations[keep[-1]][e]
				var q: PackedFloat64Array = stations[i][e]
				var b: PackedFloat64Array = stations[i + 1][e]
				var ab := Vec64.sub(b, a)
				bend = maxf(bend, Vec64.norm(Vec64.cross(ab, Vec64.sub(q, a))) / maxf(Vec64.norm(ab), 1e-9))
			if bend > STRAP_STRAIGHT or i == top_at or bool(stations[i][3]) != bool(stations[keep[-1]][3]):
				keep.append(i)
		keep.append(count - 1)
		var ups: Array = []
		for j in keep.size():
			var i := keep[j]
			var along := Vec64.sub(stations[keep[mini(j + 1, keep.size() - 1)]][1], stations[keep[maxi(j - 1, 0)]][1])
			var up := Vec64.cross(along, Vec64.sub(stations[i][2], stations[i][0]))
			if Vec64.dot(up, Vec64.sub(stations[i][1], inside)) < 0.0:
				up = Vec64.neg(up)
			ups.append(Vec64.unit(up))                       # square to the strap, away from the chest
		# how far the strap must stand off so that nothing under it comes through
		var need := PackedFloat64Array()
		need.resize(keep.size())
		need.fill(0.0)
		for j in keep.size() - 1:
			var sa: Array = stations[keep[j]]
			var sb: Array = stations[keep[j + 1]]
			var grid: Array = []
			for e in [0, 1]:
				for u in [0.0, 0.25, 0.5, 0.75, 1.0]:
					for v in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]:
						var ga := Vec64.add(Vec64.mul(sa[e], 1.0 - u), Vec64.mul(sa[e + 1], u))
						var gb := Vec64.add(Vec64.mul(sb[e], 1.0 - u), Vec64.mul(sb[e + 1], u))
						grid.append(Vec64.add(Vec64.mul(ga, 1.0 - v), Vec64.mul(gb, v)))
			var rise := _above(grid, Vec64.unit(Vec64.add(ups[j], ups[j + 1])), tris)
			need[j] = maxf(need[j], rise)
			need[j + 1] = maxf(need[j + 1], rise)
		var rows: Array = []
		for j in keep.size():
			var i := keep[j]
			var row: Array = []
			for e in 3:
				row.append(Vec64.add(stations[i][e], Vec64.mul(ups[j], STRAP_PROUD + need[j])))
			rows.append(row)
		# each corner follows its clavicle as the shapes do (Shrug); and where, with the shoulders shrugged their most,
		# the skin would still come closer than half the strap's standoff (a long triangle of it sweeping up with the
		# shoulder), the corners of that stretch take more of their clavicle, until it clears: the strap lifts off a
		# raised shoulder, as a real one does, rather than the shirt coming through it (lowpoly/specials.py)
		var takes: Array = []                                # per kept station, per corner: [] or [side, share]
		for j in keep.size():
			var i := keep[j]
			var row_takes: Array = []
			for e in 3:
				row_takes.append([] if (i == 0 or i == count - 1) else shrug.share(rows[j][e]))
			takes.append(row_takes)
		var last: Array = []                                 # the shares as the last pass began
		for _pass in STRAP_SHRUG_PASSES:
			var now := takes.duplicate(true)
			var moved: Array = []
			for j in keep.size():
				var m: Array = []
				for e in 3:
					var tk: Array = takes[j][e]
					m.append(rows[j][e] if tk.is_empty() else shrug.moved(rows[j][e], {"clavicle_" + String(tk[0]): float(tk[1])}))
				moved.append(m)
			var more := false
			for j in keep.size() - 1:
				var still := true                            # a stretch the shrug does not move
				for e in 3:
					still = still and (takes[j][e] as Array).is_empty() and (takes[j + 1][e] as Array).is_empty()
				if still:
					continue
				var same := not last.is_empty()                  # nothing of it moved since the last pass looked at it:
				for e in 3:                                      # what it found then still holds, and it did all it could
					same = same and now[j][e] == last[j][e] and now[j + 1][e] == last[j + 1][e]
				if same:
					continue
				var sa: Array = moved[j]
				var sb: Array = moved[j + 1]
				var n := Vec64.cross(Vec64.sub(sb[1], sa[1]), Vec64.add(Vec64.sub(sa[2], sa[0]), Vec64.sub(sb[2], sb[0])))
				if Vec64.dot(n, Vec64.add(ups[j], ups[j + 1])) < 0.0:
					n = Vec64.neg(n)
				n = Vec64.unit(n)
				# its faces as they are drawn: two where it folds over a corner, else one across
				var folded := bool(stations[keep[j]][3]) or bool(stations[keep[j + 1]][3])
				var faces: Array = [[sa[0], sa[1], sb[1], sb[0]], [sa[1], sa[2], sb[2], sb[1]]] if folded else [[sa[0], sa[2], sb[2], sb[0]]]
				var rise := 0.0
				for face in faces:
					var f: Array = []
					for q in face:
						f.append(Vec64.sub(q, Vec64.mul(n, 0.5 * STRAP_PROUD)))
					var lo := PackedFloat64Array([INF, INF, INF])
					var hi := PackedFloat64Array([-INF, -INF, -INF])
					for q in f:
						for c in 3:
							lo[c] = minf(lo[c], q[c])
							hi[c] = maxf(hi[c], q[c])
					var near := PackedFloat64Array()            # only the skin near it can come through it
					for t in shrugged.size() / 9:
						if boxes[6 * t + 3] >= lo[0] - 1.0 and boxes[6 * t] <= hi[0] + 1.0 \
								and boxes[6 * t + 4] >= lo[1] - 1.0 and boxes[6 * t + 1] <= hi[1] + 1.0 \
								and boxes[6 * t + 5] >= lo[2] - 1.0 and boxes[6 * t + 2] <= hi[2] + 1.0:
							near.append_array(shrugged.slice(9 * t, 9 * t + 9))
					for tri in [[f[0], f[1], f[2]], [f[0], f[2], f[3]], [f[0], f[1], f[3]], [f[1], f[2], f[3]]]:   # cut either way
						if Vec64.dot(Vec64.cross(Vec64.sub(tri[1], tri[0]), Vec64.sub(tri[2], tri[0])), n) < 0.0:
							tri.reverse()
						rise = maxf(rise, _through(tri, near))
				if rise <= 0.0:
					continue
				for jj in [j, j + 1]:
					for e in 3:
						var tk: Array = takes[jj][e]
						if tk.is_empty() or float(tk[1]) >= 1.0:
							continue
						var m: Array = shrug.turns[0 if String(tk[0]) == "L" else 1]
						var go := Vec64.dot(Vec64.sub(Vec64.add(Vec64.apply(m[0], rows[jj][e]), m[1]), rows[jj][e]), n)   # how far its clavicle takes it out
						if go > 1e-6:
							takes[jj][e] = [tk[0], minf(1.0, float(tk[1]) + rise / go)]
							more = true
			if not more:
				break
			last = now
		var follow: Array = []                               # per kept station, per corner: its shares
		for j in keep.size():
			var i := keep[j]
			var row_follow: Array = []
			for e in 3:
				var tk: Array = takes[j][e]
				if i == 0 or i == count - 1:
					row_follow.append(bottom_share)
				elif tk.is_empty():
					row_follow.append({"chest": 1.0})
				else:
					row_follow.append({"chest": 1.0 - float(tk[1]), "clavicle_" + String(tk[0]): float(tk[1])})
			follow.append(row_follow)
		for j in rows.size() - 1:
			var facing := Vec64.add(ups[j], ups[j + 1])
			if bool(stations[keep[j]][3]) or bool(stations[keep[j + 1]][3]):       # folded over a corner here: two faces
				for e in [0, 1]:
					_put(polys, [rows[j][e], rows[j][e + 1], rows[j + 1][e + 1], rows[j + 1][e]],
						[follow[j][e], follow[j][e + 1], follow[j + 1][e + 1], follow[j + 1][e]], facing, colors)
			else:
				_put(polys, [rows[j][0], rows[j][2], rows[j + 1][2], rows[j + 1][0]],
					[follow[j][0], follow[j][2], follow[j + 1][2], follow[j + 1][0]], facing, colors)
	return [polys, []]


## Of a ring's points, the one furthest out to that side (the first, of equals).
static func _furthest(loop: Array, sign: float, cx: float) -> PackedFloat64Array:
	var best: PackedFloat64Array = loop[0]
	for q in loop:
		if sign * (q[0] - cx) > sign * (best[0] - cx):
			best = q
	return best


static func _put(polys: Array, pts: Array, corner_shares: Array, facing: PackedFloat64Array, colors: Dictionary) -> void:
	var n := PackedFloat64Array([0.0, 0.0, 0.0])
	for i in pts.size():
		n = Vec64.add(n, Vec64.cross(pts[i], pts[(i + 1) % pts.size()]))
	if Vec64.dot(n, facing) < 0.0:
		pts.reverse()
		corner_shares.reverse()
	var flat := PackedFloat64Array()
	for q in pts:
		flat.append_array(q)
	polys.append({"pts": flat, "color": colors.get("strap", Color.MAGENTA), "shares": corner_shares})
