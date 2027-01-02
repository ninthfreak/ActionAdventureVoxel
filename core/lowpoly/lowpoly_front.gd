@tool
class_name LowpolyFront
extends RefCounted

## Shapes cut into the front of the torso (owner, 2026-12, for a suit), the special shapes "front", "collar" and "tie"
## (SpecialItem). lowpoly/front.py holds the same rule, and the Godot tests hold this to it corner for corner.
##
##   front   an open front: a V from the base of the neck down to its lowest button (to the chest, the belly or the
##           waist), or open to the hem (owner, 2027-01: a jacket unzipped), the two fronts hanging HEM_APART from the
##           middle; lapels rolled back from it (none, narrow, usual or wide; their own color role, "lapel"), and below
##           the button the fronts parted (closed, or 0.6, 1.2 or 1.8 apart at the waist line on each side, straight
##           down from there). Inside the V and the cutaway the item does not cover, and what is worn under it shows.
##   collar  a shirt's collar: a band round the neck ("collar"), with points, or with points spread and the neck open.
##   tie     on an item of its own, worn on a shirt: a necktie or a bow tie.
##
## The shapes are drawn on the average body's heights (the region table) and moved band by band to each body's own,
## and as wide as the body's neck against the masculine average's (within 0.8 to 1.2). A polygon inside an open shape
## is open to its item ("open": the item's id); one inside a lapel, a collar's points or a tie gets a claim [bulk, draw
## order, color, item, its layer's number, how it rolls] (LowpolyAssembler._dress, rule 6). A lapel rolls: flush with
## its item on its outer edge, LAPEL_STAND more along the V. An open shape cuts only the regions its item covers; a
## claim cuts wherever it lies. A corner within SNAP of a cut is taken as on it, so that no sliver is cut off beside it.
## New corners on the torso follow the parts their edge's two corners follow, in shares taken along the edge, and
## stand out as those two corners do, mixed the same way (`mixes`; LowpolyAssembler._dress): a cut changes who shows
## on a polygon, never how far or which way its cloth stands out.

const KINDS: Array[String] = ["front", "collar", "tie"]
const FRONT_BANDS: Array[String] = ["neck", "collar", "upper_chest", "lower_chest", "belly", "waist", "hips"]
const LEVELS: Array[String] = ["hips", "waist", "belly", "lower_chest", "upper_chest", "collar", "neck"]   ## bottom to top
const CX := 12.0
const NECK_REF := 2.38              ## half the neck's width at its top on the masculine average
const NECK_LO := 0.8                ## how much narrower or wider a body's shapes may be drawn
const NECK_HI := 1.2
const WAIST := 14.0                 ## the waist line: where a skirt hangs from (the top of the hips)
const V_TOP := 25.0                 ## a V starts at the base of the neck, this far out from the middle
const V_TOP_X := 1.9
const DEPTHS := {"to_chest": 18.5, "to_belly": 16.0, "to_waist": 14.8, "to_hem": 16.0}  ## where the V ends: the
                                    ## button; open to the hem there is no V, and it is where the lapels end
const HEM_APART := 2.1              ## open to the hem: how far each front hangs from the middle from the waist line down
const LAPEL_WIDTH := [0.0, 0.9, 1.5, 2.3]          ## none, narrow, usual, wide: out from the V at the gorge
const LAPEL_GORGE := [0.0, 22.6, 22.6, 22.2]       ## the gorge: where the lapel is widest (it meets the collar)
const LAPEL_STAND := 1.8                           ## how far a lapel stands over its item along the V
const CUTAWAY := [0.0, 0.6, 1.2, 1.8]              ## how far each front stands from the middle at the waist line
const CUTAWAY_TOP := 15.5                          ## the fronts part no higher than this, and half a unit below the
const CUTAWAY_LOW := 0.6                           ## button; and no lower than this above the waist line
const COLLAR_POINTS := [[0.05, 25.35], [1.35, 23.5], [2.45, 25.25]]
const OPEN_NECK := [0.9, 26.5, 23.2]               ## an open neck: this far out at this height, down to here
const OPEN_POINTS := [[0.9, 25.3], [1.9, 23.2], [2.7, 25.2]]
const COLLAR_STAND := 1.0
const TIE_TIP := 15.2                              ## a necktie's tip, and half its width there
const TIE_BLADE := 0.8
const TIE := [[0.0, TIE_TIP], [TIE_BLADE, TIE_TIP + 0.75 * TIE_BLADE], [0.38, 24.4], [0.0, 24.4]]
const KNOT := [[0.0, 24.3], [0.42, 24.3], [0.6, 25.6], [0.0, 25.6]]
const TIE_STAND := 0.6
const KNOT_STAND := 1.2
const BOW_Z := 25.05
const BOW_KNOT := [[0.0, BOW_Z - 0.3], [0.3, BOW_Z - 0.25], [0.3, BOW_Z + 0.25], [0.0, BOW_Z + 0.3]]
const BOW_WING := [[0.3, BOW_Z - 0.2], [1.35, BOW_Z - 0.55], [1.45, BOW_Z + 0.6], [0.3, BOW_Z + 0.2]]
const BOW_STAND := 1.4
const WING_STAND := 1.25
const ABOVE := 3.0                  ## an open shape reaches this far above the base of the neck, past anything it cuts
const BELOW := 3.0                  ## and a cutaway this far below the hips
const SNAP := 0.05                  ## a corner this near a cut is taken as on it: no sliver is cut off beside a corner


static func settings(kind: String, params: Dictionary) -> Dictionary:
	return SpecialItem.with_defaults(kind, params)


## Regions a shape covers as an ordinary garment would: a collar is a band round the neck, in its own color.
static func coverage(kind: String, _params: Dictionary) -> Dictionary:
	var out := {}
	if kind == "collar":
		for s in ["L", "R"]:
			for f in ["F", "B"]:
				out["neck.%s.%s" % [s, f]] = {"role": "collar", "bulk": 1}
	return out


## The roles a shape reads with these settings.
static func roles_read(kind: String, params: Dictionary) -> Array:
	match kind:
		"front": return ["lapel"] if lapels_of(params) > 0 else []
		"collar": return ["collar"]
		"tie": return ["tie"]
	return []


static func lapels_of(params: Dictionary) -> int:
	return clampi(LowpolyShapes._whole(settings("front", params)["lapels"], 2), 0, LAPEL_WIDTH.size() - 1)


## How far each front stands from the middle at the waist line (0: they meet), on the average body: drawn as wide as the
## body's front (width). A skirt on the same item parts as far there (LowpolyAssembler._layers, LowpolyShapes.skirt).
## Open to the hem, it is HEM_APART whatever the cutaway.
static func cutaway_of(params: Dictionary) -> float:
	var p := settings("front", params)
	if LowpolyShapes._text(p["depth"]) == "to_hem":
		return HEM_APART
	return float(CUTAWAY[clampi(LowpolyShapes._whole(p["cutaway"], 2), 0, CUTAWAY.size() - 1)])


## What a shape cuts: [[what, corners, role, stand, rolls]], what "open" or "claim"; corners [[x out from the middle on
## the figure's left, height on the average body]], convex. stand: a claim's bulk (over its item's, for one that rolls).
static func shapes(kind: String, params: Dictionary, regions: RegionMap) -> Array:
	var p := settings(kind, params)
	if kind == "front":
		var button := float(DEPTHS.get(LowpolyShapes._text(p["depth"]), DEPTHS["to_belly"]))
		var low := float(regions.band("hips").z0) - BELOW
		var n := lapels_of(params)
		if LowpolyShapes._text(p["depth"]) == "to_hem":             # one opening, straight-sided: the fronts hang apart
			var lean := (V_TOP_X - HEM_APART) / (V_TOP - WAIST)
			var fronts: Array = [["open", [[-1.0, low], [HEM_APART, low], [HEM_APART, WAIST], [V_TOP_X + lean * ABOVE, V_TOP + ABOVE],
				[-1.0, V_TOP + ABOVE]], "", 0.0, false]]
			if n > 0:
				fronts.append(["claim", [[HEM_APART + lean * (button - WAIST), button], [V_TOP_X + float(LAPEL_WIDTH[n]), float(LAPEL_GORGE[n])],
					[V_TOP_X, V_TOP]], "lapel", LAPEL_STAND, true])
			return fronts
		var slope := V_TOP_X / (V_TOP - button)
		var out: Array = [["open", [[-1.0, button], [0.0, button], [V_TOP_X + slope * ABOVE, V_TOP + ABOVE], [-1.0, V_TOP + ABOVE]],
			"", 0.0, false]]
		var apart := cutaway_of(params)
		if apart > 0.0:
			var top := maxf(minf(button - 0.5, CUTAWAY_TOP), WAIST + CUTAWAY_LOW)
			out.append(["open", [[-1.0, low], [apart, low], [apart, WAIST], [0.0, top], [-1.0, top]], "", 0.0, false])
		if n > 0:
			out.append(["claim", [[0.0, button], [V_TOP_X + float(LAPEL_WIDTH[n]), float(LAPEL_GORGE[n])], [V_TOP_X, V_TOP]],
				"lapel", LAPEL_STAND, true])
		return out
	if kind == "collar":
		var style := LowpolyShapes._text(p["style"])
		if style == "points":
			return [["claim", COLLAR_POINTS, "collar", COLLAR_STAND, false]]
		if style == "open":
			var x: float = OPEN_NECK[0]
			var z: float = OPEN_NECK[1]
			var low: float = OPEN_NECK[2]
			var slope := x / (z - low)
			return [["open", [[-1.0, low], [0.0, low], [x + slope * ABOVE, z + ABOVE], [-1.0, z + ABOVE]], "", 0.0, false],
				["claim", OPEN_POINTS, "collar", COLLAR_STAND, false]]
		return []
	if kind == "tie":
		if LowpolyShapes._text(p["kind"]) == "bow":
			return [["claim", BOW_KNOT, "tie", BOW_STAND, false], ["claim", BOW_WING, "tie", WING_STAND, false]]
		return [["claim", TIE, "tie", TIE_STAND, false], ["claim", KNOT, "tie", KNOT_STAND, false]]
	return []


# ------------------------------------------------------------------------------------------ each body ---

## The average body's heights and this body's, band by band: [average, this body's].
static func heights(body: LowpolyLibrary.Body, regions: RegionMap) -> Array:
	var a := PackedFloat64Array()
	var b := PackedFloat64Array()
	for n in LEVELS:
		a.append(float(regions.band(n).z0))
		b.append(float(body.heights64[n][0]))
	a.append(float(regions.band("neck").z1 + 1))
	b.append(float(body.heights64["neck"][1]))
	return [a, b]


## A height on the average body, on this one.
static func height(z: float, map: Array) -> float:
	var a: PackedFloat64Array = map[0]
	var b: PackedFloat64Array = map[1]
	var last := a.size() - 1
	if z <= a[0]:
		return b[0] + (z - a[0])
	if z >= a[last]:
		return b[last] + (z - a[last])
	for i in last:
		if z <= a[i + 1]:
			return b[i] + (z - a[i]) * (b[i + 1] - b[i]) / (a[i + 1] - a[i])
	return z


## How wide this body's shapes are drawn: its neck's half width at the neck band's top, against the masculine average's,
## within NECK_LO to NECK_HI.
static func width(body: LowpolyLibrary.Body) -> float:
	var top: float = body.heights64["neck"][1]
	var most := -INF
	for p in body.polygons:
		if String(p["piece"]) != "skin" or bool(p["hidden"]):
			continue
		for k in p["corners"]:
			if absf(body.points64[3 * k + 2] - top) < 1e-6:
				most = maxf(most, body.points64[3 * k])
	return clampf((most - CX) / NECK_REF, NECK_LO, NECK_HI)


# -------------------------------------------------------------------------------------------- cutting ---

## An upright plane through the front-view line p-q ([x out from the middle, height] on side s: 1 the figure's left),
## its normal toward `inside`: [a point on it, the normal].
static func _plane(p: Array, q: Array, inside: Array, s: float) -> Array:
	var pp := Vec64.v(CX + s * float(p[0]), 0.0, float(p[1]))
	var qq := Vec64.v(CX + s * float(q[0]), 0.0, float(q[1]))
	var d := Vec64.sub(qq, pp)
	var n := Vec64.v(-d[2], 0.0, d[0])
	var ii := Vec64.v(CX + s * float(inside[0]), 0.0, float(inside[1]))
	if Vec64.dot(Vec64.sub(ii, pp), n) < 0.0:
		n = Vec64.neg(n)
	return [pp, Vec64.div(n, sqrt(Vec64.dot(n, n)))]


## A polygon's corners cut by a plane: [the part on the side the normal points to, the part on the other side], either
## empty where the polygon has nothing. A corner within SNAP of the plane is taken as on it. A new corner follows the
## parts its edge's corners do, in shares taken along it (`shares`: a corner's position, _key4, to its shares; new ones
## are added); and it stands out as they do (`along`: a new corner's position to {a corner of the body's own: its
## share}, taken along its edge the same way; the assembler lifts it by that mix).
static func _split(p: PackedFloat64Array, point: PackedFloat64Array, normal: PackedFloat64Array, shares: Dictionary,
		along: Dictionary) -> Array:
	var n := p.size() / 3
	var d := PackedFloat64Array()
	var lo := INF
	var hi := -INF
	for i in n:
		var v := (p[3 * i] - point[0]) * normal[0] + (p[3 * i + 1] - point[1]) * normal[1] + (p[3 * i + 2] - point[2]) * normal[2]
		if absf(v) < SNAP:
			v = 0.0
		d.append(v)
		lo = minf(lo, v)
		hi = maxf(hi, v)
	if lo >= 0.0:
		return [p, PackedFloat64Array()]
	if hi <= 0.0:
		return [PackedFloat64Array(), p]
	var halves: Array = []
	for sign in [1.0, -1.0]:
		var out := PackedFloat64Array()
		for i in n:
			var j := (i + 1) % n
			var da: float = sign * d[i]
			var db: float = sign * d[j]
			if da >= 0.0:
				out.append_array(PackedFloat64Array([p[3 * i], p[3 * i + 1], p[3 * i + 2]]))
			if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
				var t := da / (da - db)
				var v := PackedFloat64Array([p[3 * i] + t * (p[3 * j] - p[3 * i]), p[3 * i + 1] + t * (p[3 * j + 1] - p[3 * i + 1]),
					p[3 * i + 2] + t * (p[3 * j + 2] - p[3 * i + 2])])
				out.append_array(v)
				var kv := _key4(v, 0)
				if not shares.has(kv):
					var sa: Dictionary = shares[_key4(p, i)]
					var sb: Dictionary = shares[_key4(p, j)]
					var mixed := {}
					for part in sa.keys():
						mixed[part] = float(mixed.get(part, 0.0)) + (1.0 - t) * float(sa[part])
					for part in sb.keys():
						mixed[part] = float(mixed.get(part, 0.0)) + t * float(sb[part])
					var kept := {}
					for part in mixed.keys():
						if float(mixed[part]) > 1e-12:
							kept[part] = mixed[part]
					shares[kv] = kept
					var ka := _key4(p, i)
					var kb := _key4(p, j)
					var mix := {}
					var wa: Dictionary = along.get(ka, {ka: 1.0})
					var wb: Dictionary = along.get(kb, {kb: 1.0})
					for c in wa.keys():
						mix[c] = float(mix.get(c, 0.0)) + (1.0 - t) * float(wa[c])
					for c in wb.keys():
						mix[c] = float(mix.get(c, 0.0)) + t * float(wb[c])
					var kept_mix := {}
					for c in mix.keys():
						if float(mix[c]) > 1e-12:
							kept_mix[c] = mix[c]
					along[kv] = kept_mix
		halves.append(out if out.size() >= 9 else PackedFloat64Array())
	return halves


## Cut the front polygons of side s down to the convex front-view shape; the part inside is opened to the item
## (`open`: its id) or given the claim, and marked with the step's number. What is cut away stays as it was. A polygon
## that is cut keeps the number of the one it was cut from ("origin"), so that pieces can be joined again. only: the
## regions to cut, if not all (an opening cuts only what its item covers: elsewhere it would change nothing but leave
## slivers).
static func _carve(recs: Array, corners: Array, s: float, open: String, claim: Array, step: int, shares: Dictionary,
		along: Dictionary, only: Dictionary = {}) -> Array:
	var side := "L" if s > 0.0 else "R"
	var inside := [0.0, 0.0]
	for c in corners:
		inside[0] += float(c[0])
		inside[1] += float(c[1])
	inside[0] /= float(corners.size())
	inside[1] /= float(corners.size())
	var planes: Array = []
	for i in corners.size():
		planes.append(_plane(corners[i], corners[(i + 1) % corners.size()], inside, s))
	var out: Array = []
	for r in recs:
		var rec: Dictionary = r
		if String(rec.get("front", "")) != side or (not only.is_empty() and not only.has((rec["poly"] as Dictionary)["region"])):
			out.append(rec)
			continue
		var rest: PackedFloat64Array = rec["pts"]
		var made: Array = []
		for plane in planes:
			var halves := _split(rest, plane[0], plane[1], shares, along)
			rest = halves[0]
			var away: PackedFloat64Array = halves[1]
			if not away.is_empty():
				var q := rec.duplicate()
				q["pts"] = away
				made.append(q)
			if rest.is_empty():
				break
		if not rest.is_empty():
			var q := rec.duplicate()
			q["pts"] = rest
			if open.is_empty():
				var claims: Array = (rec.get("claims", []) as Array).duplicate()
				claims.append(claim)
				q["claims"] = claims
			else:
				var opened: Array = (rec.get("open", []) as Array).duplicate()
				opened.append(open)
				q["open"] = opened
			var marks: Array = (rec.get("marks", []) as Array).duplicate()
			marks.append(step)
			q["marks"] = marks
			made.append(q)
		if made.size() > 1:
			for q in made:
				(q as Dictionary)["origin"] = int(rec.get("origin", rec["fid"]))
		out.append_array(made)
	return out


## Join neighboring pieces cut from the same polygon that carry the same marks, wherever the two together are still
## convex (as LowpolyFacialHair._merge does on the head): a cut only needs to stay where what is on its two sides
## differs.
static func _merge(recs: Array) -> Array:
	var groups := {}
	var out: Array = []
	for r in recs:
		var rec: Dictionary = r
		if int(rec.get("origin", -1)) < 0:
			out.append([rec])
			continue
		var k := "%d#%s" % [int(rec["origin"]), str(rec.get("marks", []))]
		if not groups.has(k):
			groups[k] = []
			out.append(groups[k])
		var pts := LowpolyFacialHair._tidy(rec["pts"])
		if pts.size() >= 9 and LowpolyFacialHair._area(pts) > 1e-9:
			var q := rec.duplicate()
			q["pts"] = pts
			(groups[k] as Array).append(q)
	for g in groups.values():
		var pieces: Array = g
		var joined := true
		while joined:
			joined = false
			for i in pieces.size():
				for j in range(i + 1, pieces.size()):
					var a: PackedFloat64Array = pieces[i]["pts"]
					var b: PackedFloat64Array = pieces[j]["pts"]
					var na := a.size() / 3
					var nb := b.size() / 3
					var found := 0
					var fs := -1
					var ft := -1
					for s in na:
						var ka := LowpolyFacialHair._key5(a, s)
						var ka1 := LowpolyFacialHair._key5(a, (s + 1) % na)
						for t in nb:
							if LowpolyFacialHair._key5(b, t) == ka1 and LowpolyFacialHair._key5(b, (t + 1) % nb) == ka:
								found += 1
								fs = s
								ft = t
					if found != 1:
						continue
					var both := PackedFloat64Array()
					for k in na:
						var m := (fs + 1 + k) % na
						both.append_array(PackedFloat64Array([a[3 * m], a[3 * m + 1], a[3 * m + 2]]))
					for k in nb - 2:
						var m := (ft + 2 + k) % nb
						both.append_array(PackedFloat64Array([b[3 * m], b[3 * m + 1], b[3 * m + 2]]))
					both = LowpolyFacialHair._tidy(both)
					var area_a := LowpolyFacialHair._area(a)
					var area_b := LowpolyFacialHair._area(b)
					if LowpolyFacialHair._convex(both) and absf(LowpolyFacialHair._area(both) - area_a - area_b) <= 1e-3 * (area_a + area_b):
						var q: Dictionary = (pieces[i] as Dictionary).duplicate()
						q["pts"] = both
						pieces[i] = q
						pieces.remove_at(j)
						joined = true
						break
				if joined:
					break
	var flat: Array = []
	for group in out:
		flat.append_array(group)
	return flat


## A lapel's bulk at a corner: flush with its item (base) on the lapel's outer edge, base + LAPEL_STAND along the V.
## roll: [base, top, side, apex x, apex z, outer x, outer z, inner x, inner z], in the body's own heights.
static func roll_bulk(roll: PackedFloat64Array, v: PackedFloat64Array) -> float:
	var x := roll[2] * (v[0] - CX)
	var z := v[2]
	var xo := roll[3] + (roll[5] - roll[3]) * (z - roll[4]) / (roll[6] - roll[4])
	var xi := roll[3] + (roll[7] - roll[3]) * (z - roll[4]) / (roll[8] - roll[4])
	var t := minf(maxf((xo - x) / maxf(xo - xi, 1e-6), 0.0), 1.0)
	return roll[0] + t * (roll[1] - roll[0])


## The most bulk an item has on the front of the torso: what a lapel stands over.
static func item_bulk(cov: Dictionary) -> float:
	var most := 0.0
	for key in cov.keys():
		var k := String(key)
		if FRONT_BANDS.has(k.split(".")[0]) and k.ends_with(".F"):
			most = maxf(most, float(int((cov[key] as Dictionary)["bulk"])))
	return most


## A corner's position to a ten-thousandth: how corners are told apart (as lowpoly/body.py share_key does, and as
## LowpolyAssembler welds them).
static func _key4(p: PackedFloat64Array, i: int) -> Vector3i:
	return Vector3i(roundi(p[3 * i] * 1e4), roundi(p[3 * i + 1] * 1e4), roundi(p[3 * i + 2] * 1e4))


## Whether a figure's polygon is on the front of the torso, where the shapes are cut: its side ("L", "R") or "".
static func _front_side(poly: Dictionary) -> String:
	var k := String(poly["region"])
	if String(poly["piece"]) != "skin" or bool(poly["hidden"]) or not k.ends_with(".F"):
		return ""
	var words := k.split(".")
	return words[1] if words.size() == 3 and FRONT_BANDS.has(words[0]) else ""


## Cut the shapes into the figure's torso, in place: its polygons, cut, opened and claimed, in the order they were;
## new corners added after its others. cuts: [[kind, settings, the item, its layer's number, its draw order, its colors
## {role: Color}, its regions {key: {role, bulk}}]], in the order worn. mixes: {} that each new corner's number is
## added to, with {the number of a corner of the body's own: its share} (_split): the assembler lifts it by that mix.
static func cut(f: LowpolyFigure, body: LowpolyLibrary.Body, regions: RegionMap, cuts: Array, mixes: Dictionary = {}) -> void:
	if cuts.is_empty():
		return
	var map := heights(body, regions)
	var k_wide := width(body)
	var shares := {}                    ## a skin corner's position (_key4) -> its shares
	var index := {}                     ## and its number
	var along := {}                     ## a new corner's position -> {a corner of the body's own (_key4): its share}
	var recs: Array = []
	for i in f.polygons.size():
		var poly: Dictionary = f.polygons[i]
		var corners: PackedInt32Array = poly["corners"]
		var pts := PackedFloat64Array()
		for c in corners:
			pts.append_array(f.point64(c))
		var rec := {"pts": pts, "poly": poly, "fid": i}
		if String(poly["piece"]) == "skin":
			for c in corners.size():
				var key := _key4(pts, c)
				if not index.has(key):
					index[key] = corners[c]
					shares[key] = f.weights[corners[c]]
			var side := _front_side(poly)
			if not side.is_empty():
				rec["front"] = side
		recs.append(rec)
	var step := 0
	for c in cuts:
		var kind := String(c[0])
		var params: Dictionary = c[1]
		var who := String(c[2])
		var colors: Dictionary = c[5]
		var base := item_bulk(c[6])
		for sh in shapes(kind, params, regions):
			var pts: Array = []
			for corner in sh[1]:
				pts.append([float(corner[0]) * k_wide, height(float(corner[1]), map)])
			for s in [1.0, -1.0]:
				var claim: Array = []
				if String(sh[0]) == "claim":
					var color: Color = colors.get(String(sh[2]), Color.MAGENTA)
					var stand := float(sh[3])
					if bool(sh[4]):
						claim = [base + stand, int(c[4]), color, who, int(c[3]), PackedFloat64Array([base, base + stand, s,
							pts[0][0], pts[0][1], pts[1][0], pts[1][1], pts[2][0], pts[2][1]])]
					else:
						claim = [stand, int(c[4]), color, who, int(c[3]), null]
				var opens := String(sh[0]) == "open"
				recs = _carve(recs, pts, s, who if opens else "", claim, step, shares, along, c[6] if opens else {})
				step += 1
	recs = _merge(recs)
	var skin: Array = []
	var at: Array = []
	for i in recs.size():
		if String((recs[i]["poly"] as Dictionary)["piece"]) == "skin":
			skin.append(recs[i])
			at.append(i)
	skin = LowpolyFacialHair.conform(skin)
	for i in at.size():
		recs[at[i]] = skin[i]
	var polys: Array = []
	for r in recs:
		var rec: Dictionary = r
		var poly: Dictionary = rec["poly"]
		if String(poly["piece"]) != "skin":
			polys.append(poly)
			continue
		var pts: PackedFloat64Array = rec["pts"]
		var corners := PackedInt32Array()
		for c in pts.size() / 3:
			var key := _key4(pts, c)
			if not index.has(key):
				index[key] = f.add_point(Vec64.at(pts, c), shares[key])
				var mix := {}
				for k in (along[key] as Dictionary).keys():
					mix[index[k]] = along[key][k]
				mixes[index[key]] = mix
			corners.push_back(index[key])
		var out := poly.duplicate()
		out["corners"] = corners
		if not (rec.get("claims", []) as Array).is_empty():
			out["claims"] = rec["claims"]
		if not (rec.get("open", []) as Array).is_empty():
			out["open"] = rec["open"]
		polys.append(out)
	f.polygons = polys
