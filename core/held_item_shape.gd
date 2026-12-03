@tool
class_name HeldItemShape
extends RefCounted

## Held items (weapons, shields, tools, potions) are built from PARTS, each a simple shape placed, turned and sized in
## the item's own space, and colored by one of the item's roles:
##
##   box       a block
##   wedge     a block whose top slopes from its back edge down to its front edge
##   cylinder  a round or many-sided post (its sides: 3 for a triangle, 4 for a square, 8 for nearly round)
##   cone      a post narrowing to a point at its top
##   sphere    a ball of a few faces
##   outline   a flat shape drawn on a grid, given thickness: blades, axe heads, shields
##   spin      half a side view drawn on a grid and spun round its middle: bottles, handles, pommels, staff ends
##
## A part fills its size: width across (x), depth (y), height (z), in the figure's units (24 a meter). A drawing is
## made on a GRID x GRID grid and stretched to the part's size: an outline's points are (across, up); a spin's are
## (out from the middle, up), out 0 being the middle. A part can also be mirrored: drawn twice, the second copy across
## the item's middle (x -> -x).
##
## Every shape is a closed piece with its faces turned outward. Nothing is cut away from anything: parts overlap.
##
## Holding: the GRIP is where the hand closes, and its turn is how the item sits in that hand. Unturned, an item made
## standing up and facing the front is held as a sword is, in the right hand with the arm hanging: its top (+z) points
## ahead, out of the thumb's side of the fist; its front (-y) faces outward, away from the body; its left side (+x, on
## the viewer's right) faces down. So a sword or an axe made standing up needs no turn; a bottle, held upright, is
## turned 90 degrees sideways (its grip's rotation 0, 90, 0). The left hand holds the mirror image, as the body's left
## arm mirrors its right. In a figure, a held item is drawn at the palm (the middle of the hand) and rides the forearm
## (add_to_figure). lowpoly/held.py makes the same shapes and holds them the same way (tests/test_held_items.gd checks).

const KINDS: Array[String] = ["box", "wedge", "cylinder", "cone", "sphere", "outline", "spin"]
const ROUND: Array[String] = ["cylinder", "cone", "sphere", "spin"]
const DRAWN: Array[String] = ["outline", "spin"]
const GRID := 16
const MIN_SIZE := 0.1
const MIN_SIDES := 3
const MAX_SIDES := 24
const PIECE := "held"


static func kind_label(kind: String) -> String:
	match kind:
		"box": return "Box"
		"wedge": return "Wedge"
		"cylinder": return "Cylinder"
		"cone": return "Cone"
		"sphere": return "Sphere"
		"outline": return "Drawn outline, with thickness"
		"spin": return "Drawn side view, spun round"
	return kind


## A kind's name in a word or two, for a button or a list.
static func kind_name(kind: String) -> String:
	return kind_label(kind).get_slice(",", 0)


## A part of this kind at the item's middle, in a role.
static func new_part(kind: String, role: String) -> Dictionary:
	var part := {"kind": kind, "role": role, "position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0],
		"size": [2.0, 2.0, 2.0], "sides": 8, "mirror": false, "points": []}
	match kind:
		"cylinder": part["size"] = [1.0, 1.0, 4.0]
		"cone": part["size"] = [2.0, 2.0, 3.0]
		"outline":
			part["size"] = [2.0, 0.5, 6.0]
			part["points"] = [[0, 0], [GRID, 0], [GRID, GRID], [0, GRID]]
		"spin":
			part["size"] = [2.0, 2.0, 4.0]
			part["points"] = [[GRID, 0], [GRID, GRID]]
	return part


static func _numbers(raw: Variant, fallback: Array) -> Array:
	var out: Array = []
	for i in fallback.size():
		var v: Variant = (raw as Array)[i] if raw is Array and i < (raw as Array).size() else fallback[i]
		out.append(float(v) if (v is float or v is int) else float(fallback[i]))
	return out


## A part as the file keeps it, whatever was read: every field there, of its type, within its limits.
static func clean_part(raw: Dictionary, fallback_role: String) -> Dictionary:
	var kind := String(raw.get("kind", "box"))
	if not (kind in KINDS):
		kind = "box"
	var base := new_part(kind, String(raw.get("role", fallback_role)))
	if String(base["role"]).is_empty():
		base["role"] = fallback_role
	base["position"] = _numbers(raw.get("position", []), base["position"])
	base["rotation"] = _numbers(raw.get("rotation", []), base["rotation"])
	var size := _numbers(raw.get("size", []), base["size"])
	for i in 3:
		size[i] = maxf(MIN_SIZE, float(size[i]))
	base["size"] = size
	var sides: Variant = raw.get("sides", base["sides"])
	base["sides"] = clampi(int(sides) if (sides is int or sides is float) else 8, MIN_SIDES, MAX_SIDES)
	base["mirror"] = bool(raw.get("mirror", false)) if raw.get("mirror", false) is bool else false
	if kind in DRAWN:
		var points: Array = []
		var raw_points: Variant = raw.get("points", base["points"])
		if raw_points is Array:
			for p in raw_points:
				if p is Array and (p as Array).size() >= 2:
					points.append([clampi(int(p[0]), 0, GRID), clampi(int(p[1]), 0, GRID)])
		base["points"] = points
	return base


## A grip as the file keeps it. `needed`: an item always has one (at the middle if none was read); a second grip is
## {} when there is none.
static func clean_grip(raw: Variant, needed: bool) -> Dictionary:
	if not (raw is Dictionary) or ((raw as Dictionary).is_empty() and not needed):
		return {"position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0]} if needed else {}
	return {"position": _numbers(raw.get("position", []), [0.0, 0.0, 0.0]),
		"rotation": _numbers(raw.get("rotation", []), [0.0, 0.0, 0.0])}


## The turn a part (or a grip) has: tipped forward or back about the item's width (x), then sideways about its depth
## (y), then turned about its height (z).
static func turn(rotation: Array) -> PackedFloat64Array:
	return Vec64.matmul(Vec64.rz(float(rotation[2])), Vec64.matmul(Vec64.ry(float(rotation[1])), Vec64.rx(float(rotation[0]))))


# --------------------------------------------------------------------------------------------- shapes ---

## A part's polygons in the item's space (its turn and place applied; not mirrored): Array of flat point lists.
static func part_polygons(part: Dictionary) -> Array:
	var size: Array = part["size"]
	var sx := float(size[0])
	var sy := float(size[1])
	var sz := float(size[2])
	var sides := int(part.get("sides", 8))
	var local: Array = []
	match String(part["kind"]):
		"box": local = _box(sx, sy, sz)
		"wedge": local = _wedge(sx, sy, sz)
		"cylinder": local = _lathe([[1.0, 0.0], [1.0, 1.0]], sides, sx, sy, sz)
		"cone": local = _lathe([[1.0, 0.0], [0.0, 1.0]], sides, sx, sy, sz)
		"sphere":
			var rings := maxi(2, ((sides / 2 + 1) / 2) * 2)      # even, so that there is a ring round the middle
			var profile: Array = []
			for j in rings + 1:
				var a := -PI / 2.0 + PI * j / rings
				profile.append([0.0 if j == 0 or j == rings else cos(a), 0.5 + 0.5 * sin(a)])
			local = _lathe(profile, sides, sx, sy, sz)
		"outline":
			local = _extrude(_drawn(part), sx, sy, sz)
		"spin":
			local = _lathe(_drawn(part), sides, sx, sy, sz)
	_outward(local)
	var r := turn(part["rotation"])
	var at: Array = part["position"]
	var t := Vec64.v(float(at[0]), float(at[1]), float(at[2]))
	var out: Array = []
	for poly in local:
		var flat := PackedFloat64Array()
		for p in (poly as Array):
			flat.append_array(Vec64.add(Vec64.apply(r, p), t))
		out.append(flat)
	return out


## A drawing's points, each [across, up] from 0 to 1 (full precision: a Vector2 is not).
static func _drawn(part: Dictionary) -> Array:
	var out: Array = []
	for p in (part.get("points", []) as Array):
		out.append([float(p[0]) / GRID, float(p[1]) / GRID])
	return out


static func _v(x: float, y: float, z: float) -> PackedFloat64Array:
	return Vec64.v(x, y, z)


static func _box(sx: float, sy: float, sz: float) -> Array:
	var x := 0.5 * sx
	var y := 0.5 * sy
	var z := 0.5 * sz
	var c := [_v(-x, -y, -z), _v(x, -y, -z), _v(x, y, -z), _v(-x, y, -z),
		_v(-x, -y, z), _v(x, -y, z), _v(x, y, z), _v(-x, y, z)]
	return [[c[0], c[3], c[2], c[1]], [c[4], c[5], c[6], c[7]], [c[0], c[1], c[5], c[4]],
		[c[1], c[2], c[6], c[5]], [c[2], c[3], c[7], c[6]], [c[3], c[0], c[4], c[7]]]


## A block whose top slopes from the full height at its back (+y) to nothing at its front (-y).
static func _wedge(sx: float, sy: float, sz: float) -> Array:
	var x := 0.5 * sx
	var y := 0.5 * sy
	var z := 0.5 * sz
	var fl := _v(-x, -y, -z)
	var fr := _v(x, -y, -z)
	var bl := _v(-x, y, -z)
	var br := _v(x, y, -z)
	var tl := _v(-x, y, z)
	var tr := _v(x, y, z)
	return [[fl, bl, br, fr], [bl, tl, tr, br], [fl, fr, tr, tl], [fl, tl, bl], [fr, br, tr]]


## A profile (each point: out from the middle 0 to 1, up 0 to 1) spun round the middle with `sides` faces, the first
## face square to the front. An end of the profile off the middle is closed with a flat cap. The ring at 1 out fills
## the part's width and depth exactly, whatever its number of sides (a square post of width 2 is 2 wide, not 1.4),
## and the middle is the middle of that ring's box.
static func _lathe(profile: Array, sides: int, sx: float, sy: float, sz: float) -> Array:
	var pts: Array = profile.duplicate()
	if pts.size() < 2:
		return []
	if float(pts[0][0]) > 1e-9:
		pts.insert(0, [0.0, float(pts[0][1])])
	if float(pts[-1][0]) > 1e-9:
		pts.append([0.0, float(pts[-1][1])])
	var ring: Array = []
	var lo_x := INF
	var lo_y := INF
	var hi_x := -INF
	var hi_y := -INF
	for k in sides:
		var a := TAU * k / sides + PI / sides
		ring.append([sin(a), -cos(a)])
		lo_x = minf(lo_x, sin(a))
		hi_x = maxf(hi_x, sin(a))
		lo_y = minf(lo_y, -cos(a))
		hi_y = maxf(hi_y, -cos(a))
	var mid_x := 0.5 * (lo_x + hi_x)
	var mid_y := 0.5 * (lo_y + hi_y)
	var scale_x := sx / (hi_x - lo_x)
	var scale_y := sy / (hi_y - lo_y)
	var at := func(p: Array, k: int) -> PackedFloat64Array:
		var u: Array = ring[k % sides]
		var r := float(p[0])
		return _v(r * (float(u[0]) - mid_x) * scale_x, r * (float(u[1]) - mid_y) * scale_y, (float(p[1]) - 0.5) * sz)
	var out: Array = []
	for i in pts.size() - 1:
		for k in sides:
			var quad := [at.call(pts[i], k), at.call(pts[i], k + 1), at.call(pts[i + 1], k + 1), at.call(pts[i + 1], k)]
			var kept := _distinct(quad)
			if kept.size() >= 3:
				out.append(kept)
	return out


## A flat outline (each point: across 0 to 1, up 0 to 1) given thickness: a face in front, one behind, and a band
## round its edge. A drawing that crosses itself is left open where its faces cannot be found.
static func _extrude(outline: Array, sx: float, sy: float, sz: float) -> Array:
	var flat: Array = []
	var same := func(a: Array, b: Array) -> bool:
		return absf(float(a[0]) - float(b[0])) < 1e-9 and absf(float(a[1]) - float(b[1])) < 1e-9
	for p in outline:
		if flat.is_empty() or not same.call(flat[-1], p):
			flat.append(p)
	if flat.size() > 2 and same.call(flat[0], flat[-1]):
		flat.pop_back()
	if flat.size() < 3:
		return []
	if _area2(flat) < 0.0:
		flat.reverse()                              # anticlockwise, seen from the front
	var front := func(p: Array) -> PackedFloat64Array:
		return _v((float(p[0]) - 0.5) * sx, -0.5 * sy, (float(p[1]) - 0.5) * sz)
	var back := func(p: Array) -> PackedFloat64Array:
		return _v((float(p[0]) - 0.5) * sx, 0.5 * sy, (float(p[1]) - 0.5) * sz)
	var out: Array = []
	for tri in triangles(flat):
		out.append([front.call(flat[tri[0]]), front.call(flat[tri[1]]), front.call(flat[tri[2]])])
		out.append([back.call(flat[tri[2]]), back.call(flat[tri[1]]), back.call(flat[tri[0]])])
	var n := flat.size()
	for i in n:
		var a: Array = flat[i]
		var b: Array = flat[(i + 1) % n]
		out.append([front.call(a), back.call(a), back.call(b), front.call(b)])
	return out


## Twice the area of an outline ([x, y] points), positive if it runs anticlockwise.
static func _area2(pts: Array) -> float:
	var area := 0.0
	var n := pts.size()
	for i in n:
		area += float(pts[i][0]) * float(pts[(i + 1) % n][1]) - float(pts[(i + 1) % n][0]) * float(pts[i][1])
	return area


## An anticlockwise outline ([x, y] points) cut into triangles, by ear clipping: [[i, j, k], ...] by point number.
## Each time, the first corner that bulges outward with no other point in or on its triangle is cut off; if there is
## none, the first corner in a straight line with its neighbors (a triangle of no area, so the edges still meet).
## A drawing that crosses itself can have neither: what is left then is not filled. lowpoly/held.py does the same.
static func triangles(pts: Array) -> Array:
	var left: Array = range(pts.size())
	var out: Array = []
	while left.size() > 3:
		var n := left.size()
		var cut := -1
		for pass_ in 2:
			for i in n:
				var a: Array = pts[left[(i + n - 1) % n]]
				var b: Array = pts[left[i]]
				var c: Array = pts[left[(i + 1) % n]]
				var turn_ := (float(b[0]) - float(a[0])) * (float(c[1]) - float(b[1])) \
					- (float(b[1]) - float(a[1])) * (float(c[0]) - float(b[0]))
				if pass_ == 1:
					if absf(turn_) <= 1e-12:
						cut = i
						break
					continue
				if turn_ <= 1e-12:
					continue
				var clear := true
				for j in n:
					if j == i or j == (i + n - 1) % n or j == (i + 1) % n:
						continue
					var p: Array = pts[left[j]]
					if not (same_point(p, a) or same_point(p, b) or same_point(p, c)) and _in_triangle(p, a, b, c):
						clear = false
						break
				if clear:
					cut = i
					break
			if cut >= 0:
				break
		if cut < 0:
			return out
		out.append([left[(cut + n - 1) % n], left[cut], left[(cut + 1) % n]])
		left.remove_at(cut)
	out.append([left[0], left[1], left[2]])
	return out


static func same_point(a: Array, b: Array) -> bool:
	return absf(float(a[0]) - float(b[0])) < 1e-9 and absf(float(a[1]) - float(b[1])) < 1e-9


## Whether p is in the anticlockwise triangle a, b, c or on its edge.
static func _in_triangle(p: Array, a: Array, b: Array, c: Array) -> bool:
	for e in [[a, b], [b, c], [c, a]]:
		var u: Array = e[0]
		var v: Array = e[1]
		var side := (float(v[0]) - float(u[0])) * (float(p[1]) - float(u[1])) - (float(v[1]) - float(u[1])) * (float(p[0]) - float(u[0]))
		if side < -1e-12:
			return false
	return true


## The corners of a polygon without repeats (a corner on the middle of a spin is shared by its whole ring).
static func _distinct(corners: Array) -> Array:
	var out: Array = []
	for c in corners:
		var dup := false
		for d in out:
			dup = dup or Vec64.norm(Vec64.sub(c, d)) < 1e-9
		if not dup:
			out.append(c)
	return out


## Turn every face of a closed piece outward: if the piece's volume comes out negative its faces point in, and all are
## turned round.
static func _outward(polys: Array) -> void:
	var volume := 0.0
	for poly in polys:
		var p: Array = poly
		for i in range(1, p.size() - 1):
			volume += Vec64.dot(p[0], Vec64.cross(p[i], p[i + 1]))
	if volume < 0.0:
		for poly in polys:
			(poly as Array).reverse()


# --------------------------------------------------------------------------------------------- an item ---

## Every polygon of a held item, in its own space: [{pts (flat), color, part (its number), mirrored}].
## colors: role -> Color (a role it lacks is gray).
static func polygons(item: GarmentItem, colors: Dictionary) -> Array:
	var out: Array = []
	for i in item.parts.size():
		var part: Dictionary = item.parts[i]
		var color: Color = colors.get(String(part.get("role", "")), Color8(128, 128, 128))
		var made := part_polygons(part)
		for flat in made:
			out.append({"pts": flat, "color": color, "part": i, "mirrored": false})
		if bool(part.get("mirror", false)):
			for flat in made:
				var m := PackedFloat64Array()
				var f: PackedFloat64Array = flat
				for k in range(f.size() / 3 - 1, -1, -1):          # across the middle, and turned round to face out
					m.append_array(Vec64.v(-f[3 * k], f[3 * k + 1], f[3 * k + 2]))
				out.append({"pts": m, "color": color, "part": i, "mirrored": true})
	return out


## The middle of a figure's hand on one side ("L" or "R"), standing: the middle of the box round its hand band (so a
## glove, grown all round, does not move it). The open hand's: a fist (close_hand) leaves its fingers in the figure,
## hidden, and is not counted.
static func palm(figure: LowpolyFigure, side: String) -> PackedFloat64Array:
	var lo := Vec64.v(INF, INF, INF)
	var hi := Vec64.v(-INF, -INF, -INF)
	for poly in figure.polygons:
		var region := String(poly["region"])
		if region.is_empty() or RegionMap.key_band(region) != "hand" or RegionMap.key_side(region) != side \
				or String(poly["piece"]) == FIST_PIECE:
			continue
		for k in poly["corners"]:
			var p := figure.point64(k)
			for i in 3:
				lo[i] = minf(lo[i], p[i])
				hi[i] = maxf(hi[i], p[i])
	if lo[0] == INF:
		return Vec64.v(0.0, 0.0, 0.0)
	return Vec64.mul(Vec64.add(lo, hi), 0.5)


## The right hand's frame, unturned: the item's (x, y, z) to the figure's (y, -z, -x): its top ahead (-y), its front
## outward (-x, the figure's right), its left side (+x) down.
const RIGHT_HAND := [0.0, 1.0, 0.0, 0.0, 0.0, -1.0, -1.0, 0.0, 0.0]


## A hand's frame, unturned ("R" or "L"): RIGHT_HAND, or its mirror image for the left hand. In it x is down the hand,
## y is in toward the palm (the body), z is ahead.
static func hand_frame(side: String) -> PackedFloat64Array:
	var hand := PackedFloat64Array(RIGHT_HAND)
	if side == RegionMap.SIDE_LEFT:
		hand = Vec64.matmul(PackedFloat64Array([-1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]), hand)
	return hand


## How an item sits in a hand ("R" or "L"): [A, t] taking a point of the item to the figure, standing, with the grip at
## `at`. For the left hand A is a mirror image (it turns faces inside out: add_to_figure reverses them).
static func in_hand(item: GarmentItem, at: PackedFloat64Array, side: String) -> Array:
	var hand := hand_frame(side)
	var g: Array = item.grip["position"]
	var a := Vec64.matmul(hand, Vec64.transpose(turn(item.grip["rotation"])))
	var t := Vec64.sub(at, Vec64.apply(a, Vec64.v(float(g[0]), float(g[1]), float(g[2]))))
	return [a, t]


## Draw a held item in a figure's hand ("L" or "R"): every corner rides that forearm.
static func add_to_figure(figure: LowpolyFigure, item: GarmentItem, colors: Dictionary, side: String) -> void:
	var placed := in_hand(item, palm(figure, side), side)
	var mirrored := side == RegionMap.SIDE_LEFT
	var part := "forearm_" + side
	for q in polygons(item, colors):
		var flat: PackedFloat64Array = q["pts"]
		var corners := PackedInt32Array()
		for k in flat.size() / 3:
			var p := Vec64.add(Vec64.apply(placed[0], Vec64.at(flat, k)), placed[1])
			corners.push_back(figure.add_point(p, {part: 1.0}))
		if mirrored:
			corners.reverse()
		figure.polygons.append({"corners": corners, "color": q["color"], "region": "", "part": part, "piece": PIECE,
			"hidden": false, "by": item.id, "at": side})


# ---------------------------------------------------------------------------------------- a closed hand ---

## The fist a hand closes into round what it holds (owner, 2026-12: hands should "look different with an item in
## hand"; of the mock-ups, a fist with a thumb, rounded off). The open hand is a mitten; a held item hides it, and in
## its place stands a block from the wrist down, round the grip, and the thumb down the block's front.
##
## Measured from the hand itself, in its frame (hand_frame: x down, y in toward the palm, z ahead), from the wrist (the
## hand's top ring of corners) and the end of its fingers:
const FIST_PIECE := "fist"
const FIST_LIFT := 0.05     ## the block's top stands this far (units) up inside the forearm, so no seam shows
const FIST_LONG := 0.86     ## it is this share of the open hand's length
const FIST_IN := 0.12       ## the curled fingers make it this share of the wrist's thickness thicker on the palm side
const FIST_OUT := 0.04      ## and this share on the back of the hand
const FIST_AHEAD := 0.03    ## this share of the wrist's width wider ahead (the forefinger's side)
const FIST_BEHIND := 0.0    ## and this behind (the little finger's)
const FIST_FLARE := 0.3     ## from the wrist it widens to its full thickness this share of the way down
const FIST_SIDES := 0.7     ## goes straight down to this share
const FIST_ROUND := 0.28    ## then rounds in to its bottom by this share of its thickness on each side
const FIST_BEVEL := 0.18    ## its ends round in all round over this share of its length
const FIST_FRONT := 0.85    ## to this size at the front
const FIST_BACK := 0.75     ## and this at the back
const THUMB_WIDE := 0.24    ## the thumb: this share of the fist's length wide
const THUMB_THICK := 0.6    ## and this share of its width thick
const THUMB_FROM := 0.12    ## down the front of the fist from this share of its height
const THUMB_TO := 0.8       ## to this
const THUMB_IN := 0.3       ## its top this share of the fist's thickness in from the palm side
const THUMB_LEAN := 0.15    ## and its tip this much further out
const THUMB_ENDS := 0.18    ## its ends rounded over this share of its length
const THUMB_TIP := 0.55     ## to this size
const THUMB_SIDES := 6


## Close a figure's hand ("L" or "R") into a fist. The hand's polygons are hidden (all but a hem at the wrist, where
## a glove meets a bare forearm) and the fist is drawn in their color (skin, or a glove's), riding the forearm as a held
## item does: the block and the thumb, each a closed piece whose polygons share their corners (smooth shading rounds
## them), and a lid over the wrist inside the block (on corners of its own; lid: true), so that nothing shows
## through, whatever the block misses. A hidden polygon is a hidden copy (a figure copy shares its polygons with the figure:
## LowpolyFigure.copy). lowpoly/held.py's fist() makes the same corners.
static func close_hand(figure: LowpolyFigure, side: String) -> void:
	var hand: Array[int] = []
	var top := -INF
	for i in figure.polygons.size():
		var p: Dictionary = figure.polygons[i]
		var region := String(p["region"])
		if bool(p["hidden"]) or bool(p.get("hem", false)) or String(p["piece"]) == FIST_PIECE or region.is_empty() \
				or RegionMap.key_band(region) != "hand" or RegionMap.key_side(region) != side:
			continue
		hand.append(i)
		for k in p["corners"]:
			top = maxf(top, figure.points64[3 * k + 2])
	var ring: Array[int] = []
	for i in hand:
		for k in figure.polygons[i]["corners"]:
			if figure.points64[3 * k + 2] >= top - 1e-6 and not ring.has(k):
				ring.append(k)
	if ring.size() < 3:
		return
	var at := palm(figure, side)
	var frame := hand_frame(side)
	var back := Vec64.transpose(frame)
	var local := func(k: int) -> PackedFloat64Array:
		return Vec64.apply(back, Vec64.sub(figure.point64(k), at))
	var x_end := -INF
	for i in hand:
		for k in figure.polygons[i]["corners"]:
			x_end = maxf(x_end, (local.call(k) as PackedFloat64Array)[0])
	var wrist: Array = ring.map(func(k: int) -> PackedFloat64Array: return local.call(k))
	var first: Dictionary = figure.polygons[hand[0]]
	for i in hand:
		var hidden: Dictionary = (figure.polygons[i] as Dictionary).duplicate()
		hidden["hidden"] = true
		figure.polygons[i] = hidden

	var mirrored := side == RegionMap.SIDE_LEFT
	var part := "forearm_" + side
	var add := func(corners: PackedInt32Array) -> void:
		if mirrored:
			corners.reverse()
		figure.polygons.append({"corners": corners, "color": first["color"], "region": first["region"], "part": part,
			"piece": FIST_PIECE, "hidden": false, "by": first["by"], "at": side})
	for solid in fist_solids(wrist, x_end):
		var made := PackedInt32Array()
		for q in solid[0]:
			made.push_back(figure.add_point(Vec64.add(Vec64.apply(frame, q), at), {part: 1.0}))
		for poly in solid[1]:
			var corners := PackedInt32Array()
			for j in poly:
				corners.push_back(made[j])
			add.call(corners)
	var lid := PackedInt32Array()
	for j in ring_order(wrist):
		var k := ring[j]
		lid.push_back(figure.add_point(figure.point64(k), (figure.weights[k] as Dictionary).duplicate()))
	add.call(lid)
	figure.polygons[-1]["lid"] = true


## The fist's two closed pieces in the hand's frame, from the wrist's corners there and the end of the fingers (x_end):
## [[points, polygons (lists of point numbers, faces outward)], ...], the block and then the thumb.
static func fist_solids(wrist: Array, x_end: float) -> Array:
	var lo := Vec64.v(INF, INF, INF)
	var hi := Vec64.v(-INF, -INF, -INF)
	var x_wrist := 0.0
	for q in wrist:
		x_wrist += float(q[0]) / wrist.size()
		for i in 3:
			lo[i] = minf(lo[i], q[i])
			hi[i] = maxf(hi[i], q[i])
	var thick0 := hi[1] - lo[1]
	var wide0 := hi[2] - lo[2]
	var y_out := lo[1] - FIST_OUT * thick0
	var y_in := hi[1] + FIST_IN * thick0
	var z_back := lo[2] - FIST_BEHIND * wide0
	var z_front := hi[2] + FIST_AHEAD * wide0
	var x0 := x_wrist - FIST_LIFT
	var x1 := x_wrist + FIST_LONG * (x_end - x_wrist)
	var thick := y_in - y_out
	var length := z_front - z_back
	var tall := x1 - x0
	var cut := FIST_ROUND * thick
	var flare := x0 + FIST_FLARE * tall
	var sides := x0 + FIST_SIDES * tall
	var section := [[lo[1], x0], [hi[1], x0], [y_in, flare], [y_in, sides], [y_in - cut, x1], [y_out + cut, x1],
		[y_out, sides], [y_out, flare]]
	var y_mid := 0.5 * (y_out + y_in)
	var x_mid := 0.5 * (x0 + x1)
	var bevel := FIST_BEVEL * length
	var block_rings: Array = []
	for r in [[z_back, FIST_BACK], [z_back + bevel, 1.0], [z_front - bevel, 1.0], [z_front, FIST_FRONT]]:
		var ring: Array = []
		for s in section:
			var scale := float(r[1])
			ring.append(Vec64.v(x_mid + scale * (float(s[1]) - x_mid), y_mid + scale * (float(s[0]) - y_mid), float(r[0])))
		block_rings.append(ring)

	var wide := THUMB_WIDE * length
	var deep := THUMB_THICK * wide
	var from := Vec64.v(x0 + THUMB_FROM * tall, y_in - THUMB_IN * thick, z_front)
	var to := Vec64.v(x0 + THUMB_TO * tall, y_in - (THUMB_IN + THUMB_LEAN) * thick, z_front)
	var thumb_rings: Array = []
	for r in [[0.0, THUMB_TIP], [THUMB_ENDS, 1.0], [1.0 - THUMB_ENDS, 1.0], [1.0, THUMB_TIP]]:
		var c := Vec64.lerp3(from, to, float(r[0]))
		var ring: Array = []
		for k in THUMB_SIDES:
			var a := TAU * k / THUMB_SIDES
			var scale := float(r[1])
			ring.append(Vec64.v(c[0], c[1] + scale * 0.5 * wide * cos(a), c[2] + scale * 0.5 * deep * sin(a)))
		thumb_rings.append(ring)
	return [_loft(block_rings), _loft(thumb_rings)]


## A closed piece from rings of points (each ring the same number, in the same turn), its ends capped: [points,
## polygons], faces outward.
static func _loft(rings: Array) -> Array:
	var points: Array = []
	for ring in rings:
		points.append_array(ring)
	var n: int = (rings[0] as Array).size()
	var polys: Array = []
	var cap := []
	for j in range(n - 1, -1, -1):
		cap.append(j)
	polys.append(cap)
	for i in rings.size() - 1:
		for j in n:
			polys.append([i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j])
	var end := []
	for j in n:
		end.append((rings.size() - 1) * n + j)
	polys.append(end)
	var volume := 0.0
	for poly in polys:
		for i in range(1, (poly as Array).size() - 1):
			volume += Vec64.dot(points[poly[0]], Vec64.cross(points[poly[i]], points[poly[i + 1]]))
	if volume < 0.0:
		for poly in polys:
			(poly as Array).reverse()
	return [points, polys]


## A ring of corners in order round it (the wrist's, in the hand's frame), for a face downward (+x): their numbers in
## `points`, sorted by their angle round their middle (y toward z), and turned round if that faces up.
static func ring_order(points: Array) -> Array:
	var mid := Vec64.v(0.0, 0.0, 0.0)
	for q in points:
		mid = Vec64.add(mid, Vec64.div(q, points.size()))
	var order: Array = range(points.size())
	var angle := func(j: int) -> float:
		var q: PackedFloat64Array = points[j]
		return atan2(q[2] - mid[2], q[1] - mid[1])
	order.sort_custom(func(a: int, b: int) -> bool: return angle.call(a) < angle.call(b))
	var n := Vec64.v(0.0, 0.0, 0.0)
	for i in order.size():
		n = Vec64.add(n, Vec64.cross(points[order[i]], points[order[(i + 1) % order.size()]]))
	if n[0] < 0.0:
		order.reverse()
	return order


# ------------------------------------------------------------------------------------------ carried items ---

## Carry spots (owner, 2026-12: "possibly more places on the body where items can hang off of, like hanging on either
## side of the belt or on the back"): a held item can hang at the left hip, the right hip or on the back, as well as be
## held. It hangs from its HANG point (GarmentItem.hang: a point of the item and a turn; with none, the grip's point,
## unturned). Unturned, an item made standing up hangs with its top up and its front facing out from the body; a sword
## is hung by the top of its blade and turned over (180 degrees forward), so its blade points down. The spot leans it:
## at a hip its lower end swings back, on the back it lies across, its upper end toward the right shoulder. The right
## hip holds the mirror image of the left's. The item is set against the body, just clear of it (whatever the depth
## of its hang point), and rides the pelvis (a hip) or the chest (the back). lowpoly/held.py's carried() does the same.
const SPOT_LEFT_HIP := "hip_L"
const SPOT_RIGHT_HIP := "hip_R"
const SPOT_BACK := "back"
const SPOTS: Array[String] = [SPOT_LEFT_HIP, SPOT_RIGHT_HIP, SPOT_BACK]
const HIP_LEAN := 30.0      ## degrees: at a hip the item's lower end swings back this much
const BACK_LEAN := 35.0     ## on the back it lies across this much, its upper end toward the right shoulder
const CARRY_CLEAR := 0.2    ## units between the body (or what it wears) and the item
const CARRY_PIECE := "carried"
## The parts of the figure an item is set clear of: the body and what it wears, and shapes that lie on it (straps,
## pauldrons, a lowered hood), not hair (a ponytail, a long beard).
const CARRY_NOT_CLEAR_OF: Array[String] = ["shape:ponytail", "shape:long_beard", "shape:bun", "shape:horns", "shape:hair"]


static func spot_label(spot: String) -> String:
	match spot:
		SPOT_LEFT_HIP: return "Left hip"
		SPOT_RIGHT_HIP: return "Right hip"
		SPOT_BACK: return "Back"
	return spot


## The part an item at a spot rides.
static func spot_part(spot: String) -> String:
	return "chest" if spot == SPOT_BACK else "pelvis"


## A spot's frame, unturned and not yet leaned: the item's (x, y, z) to the figure's. Its top (+z) up, its front (-y)
## out from the body. The right hip's is the left's mirror image.
static func spot_frame(spot: String) -> PackedFloat64Array:
	match spot:
		SPOT_LEFT_HIP: return PackedFloat64Array([0.0, -1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0])
		SPOT_RIGHT_HIP: return PackedFloat64Array([0.0, 1.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0])
	return PackedFloat64Array([-1.0, 0.0, 0.0, 0.0, -1.0, 0.0, 0.0, 0.0, 1.0])


## The way out from the body at a spot (a unit vector, the figure's axes).
static func spot_out(spot: String) -> PackedFloat64Array:
	match spot:
		SPOT_LEFT_HIP: return Vec64.v(1.0, 0.0, 0.0)
		SPOT_RIGHT_HIP: return Vec64.v(-1.0, 0.0, 0.0)
	return Vec64.v(0.0, 1.0, 0.0)


## How a spot leans what hangs there: a turn sideways (about the item's depth), in degrees.
static func spot_lean(spot: String) -> float:
	return BACK_LEAN if spot == SPOT_BACK else -HIP_LEAN


## Where a spot is on a figure, standing: a hip at the side of the waist (the belt line), halfway between its front and
## back; the back at the middle of the upper back (so a sword hung there by the top of its blade has its hilt over the
## shoulder). Measured from the waist's or the upper chest's polygons as the figure is dressed.
static func spot_point(figure: LowpolyFigure, spot: String) -> PackedFloat64Array:
	var band := "upper_chest" if spot == SPOT_BACK else "waist"
	var lo := Vec64.v(INF, INF, INF)
	var hi := Vec64.v(-INF, -INF, -INF)
	for p in figure.polygons:
		var region := String(p["region"])
		if bool(p["hidden"]) or region.is_empty() or RegionMap.key_band(region) != band:
			continue
		for k in p["corners"]:
			for i in 3:
				lo[i] = minf(lo[i], figure.points64[3 * k + i])
				hi[i] = maxf(hi[i], figure.points64[3 * k + i])
	if lo[0] == INF:
		return Vec64.v(0.0, 0.0, 0.0)
	match spot:
		SPOT_LEFT_HIP: return Vec64.v(hi[0], 0.5 * (lo[1] + hi[1]), 0.5 * (lo[2] + hi[2]))
		SPOT_RIGHT_HIP: return Vec64.v(lo[0], 0.5 * (lo[1] + hi[1]), 0.5 * (lo[2] + hi[2]))
	return Vec64.v(0.5 * (lo[0] + hi[0]), hi[1], 0.5 * (lo[2] + hi[2]))


## Where an item hangs from, and how it turns there: its own hang, or its grip's point, unturned.
static func hang_of(item: GarmentItem) -> Dictionary:
	if not item.hang.is_empty():
		return item.hang
	return {"position": (item.grip["position"] as Array).duplicate(), "rotation": [0.0, 0.0, 0.0]}


## How an item hangs at a spot on a figure: [A, t] taking a point of the item to the figure, standing. For the right
## hip A is a mirror image (add_carried turns its faces round).
static func at_spot(figure: LowpolyFigure, item: GarmentItem, spot: String) -> Array:
	var hang := hang_of(item)
	var a := Vec64.matmul(spot_frame(spot), Vec64.matmul(Vec64.ry(spot_lean(spot)), Vec64.transpose(turn(hang["rotation"]))))
	var h: Array = hang["position"]
	var t := Vec64.sub(spot_point(figure, spot), Vec64.apply(a, Vec64.v(float(h[0]), float(h[1]), float(h[2]))))
	var out := spot_out(spot)
	var z_lo := INF
	var z_hi := -INF
	var inner := INF
	for q in polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			var p := Vec64.add(Vec64.apply(a, Vec64.at(flat, k)), t)
			z_lo = minf(z_lo, p[2])
			z_hi = maxf(z_hi, p[2])
			inner = minf(inner, Vec64.dot(p, out))
	var body := -INF
	for p in figure.polygons:
		var piece := String(p["piece"])
		if bool(p["hidden"]) or not (piece == "skin" or (piece.begins_with("shape:") and not piece in CARRY_NOT_CLEAR_OF)):
			continue
		for k in p["corners"]:
			var b := figure.point64(k)
			if b[2] >= z_lo and b[2] <= z_hi:
				body = maxf(body, Vec64.dot(b, out))
	if body > -INF and inner < INF:
		t = Vec64.add(t, Vec64.mul(out, body + CARRY_CLEAR - inner))
	return [a, t]


## Hang an item at a spot on a figure: every corner rides that spot's part.
static func add_carried(figure: LowpolyFigure, item: GarmentItem, colors: Dictionary, spot: String) -> void:
	var placed := at_spot(figure, item, spot)
	var mirrored := spot == SPOT_RIGHT_HIP
	var part := spot_part(spot)
	for q in polygons(item, colors):
		var flat: PackedFloat64Array = q["pts"]
		var corners := PackedInt32Array()
		for k in flat.size() / 3:
			corners.push_back(figure.add_point(Vec64.add(Vec64.apply(placed[0], Vec64.at(flat, k)), placed[1]), {part: 1.0}))
		if mirrored:
			corners.reverse()
		figure.polygons.append({"corners": corners, "color": q["color"], "region": "", "part": part,
			"piece": CARRY_PIECE, "hidden": false, "by": item.id, "at": spot})
