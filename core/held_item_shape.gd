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
## the item's middle (x -> -x). And it can be a RING (owner, 2026-12: "a ring part for wreaths and crowns"): drawn that
## many times evenly round the item's middle (its upright axis), each copy turned with it so that it faces out as the
## part does; a mirrored ring goes halfway round and its mirror image is the other half; on a hat the copies follow
## the opening's oval (ring_copies).
##
## Every shape is a closed piece with its faces turned outward. Nothing is cut away from anything: parts overlap.
##
## Holding: the GRIP is where the hand closes, and its turn is how the item sits in that hand. Unturned, an item made
## standing up and facing the front is held as a sword is, in the right hand with the arm hanging: its top (+z) points
## ahead, out of the thumb's side of the fist; its front (-y) faces outward, away from the body; its left side (+x, on
## the viewer's right) faces down. So a sword or an axe made standing up needs no turn; a bottle, held upright, is
## turned 90 degrees sideways (its grip's rotation 0, 90, 0). The left hand holds the mirror image, as the body's left
## arm mirrors its right. In a figure, a held item is drawn at the palm (the middle of the hand) and rides the hand
## (add_to_figure), the part that turns at the wrist. lowpoly/held.py makes the same shapes and holds them the same
## way (tests/test_held_items.gd checks).

const KINDS: Array[String] = ["box", "wedge", "cylinder", "cone", "sphere", "outline", "spin"]
## How many copies a part may have round the item's middle (1: not a ring).
const RINGS: Array[int] = [1, 3, 4, 5, 6, 8, 10, 12, 16, 24]
const ROUND: Array[String] = ["cylinder", "cone", "sphere", "spin"]
const DRAWN: Array[String] = ["outline", "spin"]
const GRID := 16
const MIN_SIZE := 0.1
const MIN_SIDES := 3
const MAX_SIDES := 24
const PIECE := "held"

## Where a held item can be, and which of its parts are there (a part's "when": a list of these; without one, always): in a
## hand (or hung on the body), and placed in the world, as the item allows (GarmentItem.placed; PlacedItem): standing on
## something flat, on a wall, hanging from above. A torch has a foot when it stands and a bracket on a wall.
const HELD := "held"
const STAND := "stand"
const WALL := "wall"
const HANG := "hang"
const PLACES: Array[String] = [HELD, STAND, WALL, HANG]
const PLACE_LABELS: Array[String] = ["Held", "Standing", "On a wall", "Hanging"]
const EVERY := ""                ## polygons: every part, wherever it belongs


## Whether a part is there where the item is (EVERY: any part is).
static func shows(part: Dictionary, place: String) -> bool:
	return place == EVERY or not part.has("when") or (part["when"] as Array).has(place)


## A part's places as the file keeps them: some of PLACES in their order, or [] for all of them.
static func clean_when(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for place in PLACES:
			if (raw as Array).has(place):
				out.append(place)
	return [] if out.size() == PLACES.size() else out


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
		"size": [2.0, 2.0, 2.0], "sides": 8, "mirror": false, "ring": 1, "points": []}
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
	base["ring"] = ring_of(raw)
	var when := clean_when(raw.get("when"))
	if not when.is_empty():
		base["when"] = when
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
	if part["kind"] == "faces":                             # a vehicle's surfaces, as the rule made them (VehicleShape): never kept or edited
		return part["faces"]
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

## How many copies of a part go round the item's middle (1: not a ring; a number not in RINGS is read as 1).
static func ring_of(part: Dictionary) -> int:
	var n: Variant = part.get("ring", 1)
	return int(n) if (n is int or n is float) and int(n) in RINGS else 1


## A part's polygons as made, and for a ring its copies after them, turned evenly round the middle (about z):
## [[turn (degrees), polygons]], the part's own first (turn 0). A mirrored ring goes halfway round, on the part's own
## side, a step of 180 / n, and its mirror image (polygons) is the other half: a ring of 6 mirrored is 12, the two
## halves facing each other. The copies stand on an oval through the part's own place: across, `oval` times as far out
## as front to back (a hat's opening, LowpolyHat.RW / RD); each is moved there whole, not stretched.
static func ring_copies(made: Array, part: Dictionary, oval: float = 1.0) -> Array:
	var n := ring_of(part)
	var out: Array = [[0.0, made]]
	var at: Array = part["position"]
	var c := Vec64.v(float(at[0]), float(at[1]), float(at[2]))
	var step := ((-180.0 if c[0] < 0.0 else 180.0) / n) if bool(part.get("mirror", false)) else 360.0 / n
	for k in range(1, n):
		var r := Vec64.rz(step * k)
		var shift := Vec64.v(Vec64.apply(r, c)[0] * (oval - 1.0), 0.0, 0.0)
		var copy: Array = []
		for flat in made:
			var f: PackedFloat64Array = flat
			var m := PackedFloat64Array()
			for j in f.size() / 3:
				m.append_array(Vec64.add(Vec64.apply(r, Vec64.v(f[3 * j], f[3 * j + 1], f[3 * j + 2])), shift))
			copy.append(m)
		out.append([step * k, copy])
	return out


## Every polygon of a held item, in its own space: [{pts (flat), color, part (its number), mirrored, turn}]: each
## part's, a ring's copies after it (turn: how far round, in degrees), and a mirrored part's mirror image of them all
## after those. colors: role -> Color (a role it lacks is gray). oval: ring_copies (a hat's is LowpolyHat.RW / RD).
## place: only the parts that are there where the item is (shows); in a hand, if nothing is said.
static func polygons(item: GarmentItem, colors: Dictionary, oval: float = 1.0, place: String = HELD) -> Array:
	var out: Array = []
	for i in item.parts.size():
		var part: Dictionary = item.parts[i]
		if not shows(part, place):
			continue
		var color: Color = colors.get(String(part.get("role", "")), Color8(128, 128, 128))
		var copies := ring_copies(part_polygons(part), part, oval)
		for copy in copies:
			for flat in (copy[1] as Array):
				out.append({"pts": flat, "color": color, "part": i, "mirrored": false, "turn": float(copy[0])})
		if bool(part.get("mirror", false)):
			for copy in copies:
				for flat in (copy[1] as Array):
					var m := PackedFloat64Array()
					var f: PackedFloat64Array = flat
					for k in range(f.size() / 3 - 1, -1, -1):          # across the middle, and turned round to face out
						m.append_array(Vec64.v(-f[3 * k], f[3 * k + 1], f[3 * k + 2]))
					out.append({"pts": m, "color": color, "part": i, "mirrored": true, "turn": float(copy[0])})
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


## Draw a held item in a figure's hand ("L" or "R"): every corner rides that hand (the part that turns at the wrist).
## place: [A, t], where the item stands on the figure at rest (both_hands' and over_shoulder's "place"); with none, by its
## grip (in_hand). For the left hand A is a mirror image either way.
static func add_to_figure(figure: LowpolyFigure, item: GarmentItem, colors: Dictionary, side: String,
		place: Array = []) -> void:
	var placed := in_hand(item, palm(figure, side), side) if place.is_empty() else place
	var mirrored := side == RegionMap.SIDE_LEFT
	var part := "hand_" + side
	_hang(figure, item, colors, part, placed[0], placed[1], mirrored, side)
	if figure.hung_only:
		return
	for q in polygons(item, colors):
		var flat: PackedFloat64Array = q["pts"]
		var corners := PackedInt32Array()
		for k in flat.size() / 3:
			corners.push_back(figure.add_point(Vec64.add(Vec64.apply(placed[0], Vec64.at(flat, k)), placed[1]), {part: 1.0}))
		if mirrored:
			corners.reverse()
		figure.polygons.append({"corners": corners, "color": q["color"], "region": "", "part": part, "piece": PIECE,
			"hidden": false, "by": item.id, "at": side})


## Note where an item stands on the figure at rest, for the rig to hang its mesh there (LowpolyFigure.hung).
static func _hang(figure: LowpolyFigure, item: GarmentItem, colors: Dictionary, part: String, turned: PackedFloat64Array,
		at: PackedFloat64Array, mirrored: bool, where: String) -> void:
	figure.hung.append({"item": item, "colors": colors, "part": part, "turn": turned, "at": at, "mirrored": mirrored,
		"where": where})


# ------------------------------------------------------------------------------------- arms that hold ---

## What an arm can do, and the search that finds one (_least): for the two carries and for aiming, below. A wrist bends
## and never twists: the forearm takes the twist, as a person's does. An arm is kept clear of the torso, a rounded box
## for each band of it.
const REACH_STEPS := 200
const SHOULDER_TWIST := 80.0     ## degrees a shoulder may twist
const FOREARM_TWIST := 85.0      ## and a forearm, about its length
const WRIST_BEND := 25.0         ## and a wrist bend toward or away from the thumb
const WRIST_PALM := 60.0         ## and toward the palm or the back of the hand
const TORSO: Array[String] = ["collar", "upper_chest", "lower_chest", "belly", "waist", "hips"]
const TORSO_ROUND := 3.0         ## a box's rounding: |dx/a|^n + |dy/b|^n = 1
const SHORT_OF_GRIP := 0.25      ## the figure warns when a palm is further than this from where it holds the item

## Arms already found, by body (its palms) and where the hand goes: the search depends on nothing else, and takes a
## moment. Over a shoulder the hand goes to the same place whatever the item is, so what is worn on the shoulder alone
## asks for another.
static var _reach_cache := {}
## Over both kinds of solves kept: figures are built on more than one thread (FigureBuilder).
static var _lock := Mutex.new()


static func _reach_key(figure: LowpolyFigure, side: String, place: Dictionary, kind: String) -> String:
	return "%s|%s|%s|%s|%s|%s|%s" % [kind, figure.body_id, side, palm(figure, "L"), palm(figure, "R"), place["goal"],
		place["way"]]


static func _aim_key(figure: LowpolyFigure, item: GarmentItem, side: String, sits: bool, palms: Dictionary, box: Array) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [sits, figure.body_id, side, palms["L"], palms["R"], box, figure.head_scale,
		figure.pockets[side], item.grip["position"], item.grip["rotation"], item.second_grip.get("position", []), item_butt(item)]


## The ways a figure holds an item: in one hand, as it is made to be held; so with the elbow bent, an item that aims in one
## hand (at_ready); in both hands (both_hands); aimed (aimed); over
## the shoulder (over_shoulder); aimed as it sits; on the lap (on_lap); across the chest as it sits, or sneaking
## (across_chest); standing on the floor beside it (upright); in one hand, up in front (raised_up); aimed in one hand
## (pointed), and so as it sits; up in front while the other hand aims so, and so as it sits. Which it is: way_of, and
## ways_of for all it holds.
const ONE_HAND := "one"
const READY := "ready"
const BOTH_HANDS := "both"
const AIMED := "aimed"
const OVER_SHOULDER := "over"
const AIMED_SEATED := "aimed_seated"
const LAP := "lap"
const CHEST := "chest"
const SNEAKING := "sneaking"
const UPRIGHT := "upright"
const RAISED := "raised"
const POINTED := "pointed"
const POINTED_SEATED := "pointed_seated"
const RAISED_AIMING := "raised_aiming"
const RAISED_AIMING_SEATED := "raised_aiming_seated"
## The ways that aim it: the body turns to the target, and so one item at a time is aimed.
const AIMS: Array[String] = [AIMED, AIMED_SEATED, POINTED, POINTED_SEATED]
## The ways that close both hands round it.
const IN_BOTH: Array[String] = [BOTH_HANDS, AIMED, AIMED_SEATED, LAP, CHEST, SNEAKING]
## How a seated figure can hold an item with a second grip (GameCharacter.seated_hold); the first by itself.
const SEATED_HOLDS: Array[String] = [LAP, CHEST, UPRIGHT]

## What the body is doing, as far as holding goes (CharacterRequest.stance): standing, or anything not said here; sitting
## (the Sitting pose); in a clip that carries things high (MotionClips "high": sneaking).
const STANDING := ""
const SEATED := "seated"
const HIGH := "high"


## How an item is held: aimed, if it is an item held in both hands and the figure is aiming; else over the shoulder, if
## asked for, but not while something is carried high; else in both hands or in one, down, up in front or at the
## ready, as the item is made. In both hands a
## seated figure holds it as `seat` says (SEATED_HOLDS).
static func way_of(item: GarmentItem, aiming: bool, over: bool, stance: String = STANDING, seat: String = LAP) -> String:
	if aiming and can_aim(item):
		if two_handed(item):
			return AIMED_SEATED if stance == SEATED else AIMED
		return POINTED_SEATED if stance == SEATED else POINTED
	if over and stance != HIGH:
		return OVER_SHOULDER
	if not two_handed(item):
		return RAISED if item.raised else (READY if item.aims else ONE_HAND)
	match stance:
		SEATED:
			return seat if seat in SEATED_HOLDS else LAP
		HIGH:
			return SNEAKING
	return BOTH_HANDS


## How the items a figure holds are held together, [[item, over its shoulder], ...] in the order of its hands (the right
## first): each its way_of, but that one item is aimed at a time (the body is turned to aim the first), and that what is
## held up in the other hand follows the aim.
static func ways_of(held: Array, aiming: bool, stance: String = STANDING, seat: String = LAP) -> Array[String]:
	var ways: Array[String] = []
	for h: Array in held:
		ways.append(way_of(h[0], aiming and not ways.any(func(w: String) -> bool: return w in AIMS), h[1], stance, seat))
	var follows := RAISED_AIMING if ways.has(POINTED) else (RAISED_AIMING_SEATED if ways.has(POINTED_SEATED) else RAISED)
	for i in ways.size():
		if ways[i] == RAISED:
			ways[i] = follows
	return ways


## Whether a way of holding has been worked out for this body and item, and so takes no time now.
static func is_solved(figure: LowpolyFigure, item: GarmentItem, side: String, way: String) -> bool:
	match way:
		ONE_HAND, READY:
			return true
		AIMED, AIMED_SEATED:
			return _has(_aim_cache, _aim_key(figure, item, side, way == AIMED_SEATED,
				{"L": palm(figure, "L"), "R": palm(figure, "R")}, head_box(figure)))
		POINTED, POINTED_SEATED:
			return _has(_aim_cache, _point_key(figure, item, side, way == POINTED_SEATED))
		LAP, CHEST, UPRIGHT:
			if not _has(figure.kept, KEPT_SEATED):               # its lap is not measured yet, which takes a moment too
				return false
	var place := _place_of(figure, item, side, way)
	if way in [RAISED_AIMING, RAISED_AIMING_SEATED]:
		way = RAISED                                             # its arm is found, and kept, as that
	if not _has(_reach_cache, _reach_key(figure, side, place, way)):
		return false
	return not way in [CHEST, SNEAKING] \
		or _has(_reach_cache, _reach_key(figure, other_side(side), _other_place(place), way))


static func _place_of(figure: LowpolyFigure, item: GarmentItem, side: String, way: String) -> Dictionary:
	match way:
		OVER_SHOULDER: return over_place(figure, item, side)
		RAISED: return raised_place(figure, item, side)
		RAISED_AIMING: return raised_place(figure, item, side, POINT_TURN)
		RAISED_AIMING_SEATED: return raised_place(figure, item, side, POINT_TURN_SEATED)
		LAP: return lap_place(figure, item, side)
		CHEST: return chest_place(figure, item, side, true)
		SNEAKING: return chest_place(figure, item, side, false)
		UPRIGHT: return upright_place(figure, item, side)
	return low_place(figure, item, side)


## How a figure holds an item in one of the ways: what both_hands and the others give; {} simply in one hand.
static func held_in(figure: LowpolyFigure, item: GarmentItem, side: String, way: String) -> Dictionary:
	match way:
		AIMED: return aimed(figure, item, side)
		AIMED_SEATED: return aimed(figure, item, side, true)
		POINTED: return pointed(figure, item, side)
		POINTED_SEATED: return pointed(figure, item, side, true)
		OVER_SHOULDER: return over_shoulder(figure, item, side)
		READY: return at_ready(figure, side)
		RAISED: return raised_up(figure, item, side)
		RAISED_AIMING: return raised_up(figure, item, side, POINT_TURN)
		RAISED_AIMING_SEATED: return raised_up(figure, item, side, POINT_TURN_SEATED)
		BOTH_HANDS: return both_hands(figure, item, side)
		LAP: return on_lap(figure, item, side)
		CHEST: return across_chest(figure, item, side, true)
		SNEAKING: return across_chest(figure, item, side, false)
		UPRIGHT: return upright(figure, item, side)
	return {}


static func _has(solves: Dictionary, key: String) -> bool:
	_lock.lock()
	var there := solves.has(key)
	_lock.unlock()
	return there


static func _kept(solves: Dictionary, key: String) -> Dictionary:
	_lock.lock()
	var out: Dictionary = (solves[key] as Dictionary).duplicate(true) if solves.has(key) else {}
	_lock.unlock()
	return out


static func _keep(solves: Dictionary, key: String, solved: Dictionary) -> void:
	_lock.lock()
	solves[key] = solved.duplicate(true)
	_lock.unlock()


## True when an item is held in both hands.
static func two_handed(item: GarmentItem) -> bool:
	return item != null and item.is_held() and not item.second_grip.is_empty()


## True when an item can be aimed: held in both hands, as a rifle is, or in one if it says so, as a pistol does.
static func can_aim(item: GarmentItem) -> bool:
	return item != null and item.is_held() and (two_handed(item) or item.aims)


static func other_side(side: String) -> String:
	return RegionMap.SIDE_LEFT if side == RegionMap.SIDE_RIGHT else RegionMap.SIDE_RIGHT


# --------------------------------------------------------------------------------------- the two carries ---

## How a figure carries what it holds, but for an item simply held in one hand (in_hand): two ways, each a rule for every
## item, not only a rifle (owner, 2026-12: "a generic two handed carry that's dead-lift style ... used for lots of two
## handed items including rifles, brooms, etc. I'd also like a one handed rifle carry that's over the shoulder, marching
## style"; docs/NOTES.md).
##
## In both hands (both_hands), an item with a second grip: as a bar at the top of a dead lift. Both arms hang, near
## straight; the item lies level across the front of the thighs, the middle between its two grips in front of the
## figure's middle, both fists over it with the thumbs toward each other. Its hands go on the line along it through the
## second grip (a rifle's grip hangs under the stock: the hand goes round the stock above it), so how the grip is turned
## does not matter: that is for aiming.
##
## Over a shoulder (over_shoulder), any item, in one hand: the hand in front, near the item's one end, the forearm about
## level; from it the item goes up and back over the shoulder, and outward, to pass beside the head (which is wider than
## the shoulders). Its top end goes back, or its bottom end, if the item says so (GarmentItem.shoulder_end: a broom,
## made standing on its bristles). An item may be made standing or lying: which way it is long, and which of its ends is
## then its top, is long_way. The other arm is free.
##
## In both the item is put in its place first, from the body, and the arm is then found that holds it there, each joint
## within a person's reach; the item rides the hand. Worked out standing; the arms hold it in every pose
## (LowpolyFigure.held_pose) but a seat's and a clip's that says so: seated and sneaking, an item held in both hands is held
## as below ("seated, and sneaking"). lowpoly/held.py both_hands and over_shoulder make the same (tests/test_held_items.gd checks).
const LOW_REACH := 0.99          ## a hanging arm is this share of its full length, shoulder to palm: the elbow a little bent
const LOW_CLEAR := 1.0           ## units between the figure's front and the item
const LOW_WIDTH := 7.0           ## the item is kept clear where it is this near the figure's middle
const LOW_BAND := [-2.0, 4.0]    ## the figure's front, where it hangs: units below and above the hip joint
const OVER_PITCH := 45.0         ## degrees the item goes up as it goes back
const OVER_YAW := 25.0           ## and outward
## Its line passes the shoulder joint this far out and behind, and this far over the arm's top (square to the line).
const OVER_AT := [0.5, -1.5, 0.7]
const OVER_OUT := 5.9            ## and at least this far from the figure's middle: slim shoulders are narrower than a head
const OVER_HAND := 1.8           ## units the hand is above the hanging elbow
const OVER_END := 2.2            ## units from the item's end to the hand
const OVER_PAST := 8.0           ## a long item is held further in: the hand is within this many units
const OVER_SHARE := 0.3          ## of this share of its length
const OVER_THICK := 2.0          ## what is thicker both ways than this, a fist does not close round: the hand goes on in along
const OVER_FIST := 1.2           ## the item, to the first place this far each way of which is thinner (none: it stays by the end)
const OVER_STEP := 0.25
## By way of holding: degrees the elbow is bent at least, units the arm keeps from the torso, and where the search for the
## arm starts (_aim_arm's q): others end at the same arm, on every body.
const HOLDS := {
	BOTH_HANDS: {"elbow": 4.0, "clear": 0.6, "start": [10.0, 5.0, 40.0, 10.0, 30.0, 0.0, 0.0]},
	OVER_SHOULDER: {"elbow": 20.0, "clear": 0.3, "start": [10.0, 5.0, 0.0, 95.0, 0.0, 0.0, 0.0]},
	RAISED: {"elbow": 20.0, "clear": 0.3, "start": [38.0, 20.0, 0.0, 50.0, 0.0, 0.0, 0.0]},
	LAP: {"elbow": 4.0, "clear": 0.6, "start": [30.0, 15.0, 0.0, 90.0, 0.0, 0.0, 0.0]},
	CHEST: {"elbow": 4.0, "clear": 0.6, "start": [30.0, 15.0, 0.0, 90.0, 0.0, 0.0, 0.0]},
	SNEAKING: {"elbow": 4.0, "clear": 0.6, "start": [30.0, 15.0, 0.0, 90.0, 0.0, 0.0, 0.0]},
	UPRIGHT: {"elbow": 4.0, "clear": 0.6, "start": [20.0, 10.0, 30.0, 60.0, 30.0, 0.0, 0.0]}}
const MIRROR := [-1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]


## How a figure holds an item with a second grip, held in the `side` hand: {
##   "pose": {part: Vector3}, the held pose: both upper arms', forearms' and hands' angles as poses write them;
##   "place": [A, t], where the item stands at rest to ride the main hand (add_to_figure);
##   "miss": how far (units) the other palm is from where it holds the item;
##   "joints": each arm's joints in degrees: [shoulder twist, elbow bend, forearm twist, wrist toward the palm, toward
##             the thumb], the same for both but for the sides}.
static func both_hands(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	return _mirrored(figure, side, low_place(figure, item, side), BOTH_HANDS)


## Both arms on an item put in its place, the other the mirror image of the main one.
static func _mirrored(figure: LowpolyFigure, side: String, place: Dictionary, way: String) -> Dictionary:
	var ctx := _hold_ctx(figure, side, place, way)
	var q := _reach_for(ctx, way)
	var across := ctx.duplicate()
	across["flip"] = -float(ctx["flip"])
	return _in_both(ctx, side, q, across, q, place)


static func _in_both(ctx: Dictionary, side: String, q: PackedFloat64Array, across: Dictionary, q_other: PackedFloat64Array,
		place: Dictionary) -> Dictionary:
	var other := other_side(side)
	var out := _held_so(ctx, side, q, place)
	(out["pose"] as Dictionary).merge(_arm_pose(across, other, q_other))
	var main_at: PackedFloat64Array = _aim_hand(ctx, side, _aim_arm(ctx, side, q))[0]
	var other_at: PackedFloat64Array = _aim_hand(across, other, _aim_arm(across, other, q_other))[0]
	out["miss"] = Vec64.norm(Vec64.sub(other_at, Vec64.add(main_at, Vec64.mul(place["way"], float(place["gap"])))))
	return out


## How a figure holds an item over its `side` shoulder, in that hand: as both_hands, but the pose is that arm's alone,
## "miss" is how far the palm is from where the item should be, and "past" how far (units) the item goes on past the
## shoulder: less than nothing, it is too short to rest there.
static func over_shoulder(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	var place := over_place(figure, item, side)
	var out := _in_one(figure, side, place, OVER_SHOULDER)
	out["past"] = place["past"]
	return out


## Held up in front in the `side` hand (GarmentItem.raised): as over_shoulder, but "past". turned: raised_place.
static func raised_up(figure: LowpolyFigure, item: GarmentItem, side: String, turned: float = 0.0) -> Dictionary:
	return _in_one(figure, side, raised_place(figure, item, side, turned), RAISED)


static func _in_one(figure: LowpolyFigure, side: String, place: Dictionary, way: String) -> Dictionary:
	var ctx := _hold_ctx(figure, side, place, way)
	var q := _reach_for(ctx, way)
	var out := _held_so(ctx, side, q, place)
	out["miss"] = Vec64.norm(Vec64.sub(_aim_hand(ctx, side, _aim_arm(ctx, side, q))[0], place["goal"]))
	return out


## The way (0, 1, 2: x, y, z) an item with a second grip is long: the grips are furthest apart.
static func grips_way(item: GarmentItem) -> int:
	var g: Array = item.grip["position"]
	var s: Array = item.second_grip["position"]
	var k := 0
	for i in [1, 2]:
		if absf(float(s[i]) - float(g[i])) >= absf(float(s[k]) - float(g[k])):
			k = i
	return k


## The way an item is long, and on it which way its top is (1 or -1): [0, 1 or 2, sign]. Along its two grips; with one, the
## way it reaches furthest (up, if it is as long up). Made standing, its top is up; made lying, it is the end the second
## grip is toward, or else the end further from the grip: a sword's point.
static func long_way(item: GarmentItem) -> Array:
	var g: Array = item.grip["position"]
	if not item.second_grip.is_empty():
		var way := grips_way(item)
		return [way, 1.0 if way == 2 or float(item.second_grip["position"][way]) >= float(g[way]) else -1.0]
	var lo := [INF, INF, INF]
	var hi := [-INF, -INF, -INF]
	for q in polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		for i in flat.size():
			lo[i % 3] = minf(lo[i % 3], flat[i])
			hi[i % 3] = maxf(hi[i % 3], flat[i])
	var k := 2
	for i in 2:
		if hi[i] - lo[i] > hi[k] - lo[k] + 1e-6:
			k = i
	return [k, 1.0 if k == 2 or hi[k] - float(g[k]) >= float(g[k]) - lo[k] - 1e-6 else -1.0]


## How far the right palm goes from its shoulder one way, the arm near straight, when it is a and b away the others.
static func _reaches(figure: LowpolyFigure, a: float, b: float) -> float:
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]
	var el: PackedFloat64Array = figure.parts["forearm_R"]["pivot64"]
	var full := Vec64.norm(Vec64.sub(el, sh)) + Vec64.norm(Vec64.sub(palm(figure, "R"), el))
	return sqrt(maxf(1.0, pow(LOW_REACH * full, 2.0) - a * a - b * b))


## Where an item held in both hands hangs: {"turn": its turn on the figure; "at": the main hand's point of the item;
## "goal": where that is; "way": which way the item's line goes from the main hand to the other; "gap": how far}.
static func low_place(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	var g: Array = item.grip["position"]
	var s: Array = item.second_grip["position"]
	var k := grips_way(item)
	var at := Vec64.v(float(s[0]), float(s[1]), float(s[2]))
	at[k] = float(g[k])
	var along := Vec64.v(0.0, 0.0, 0.0)
	along[k] = 1.0 if float(s[k]) >= float(g[k]) else -1.0
	var down := Vec64.v(1.0, 0.0, 0.0) if k == 2 else Vec64.v(0.0, 0.0, -1.0)
	# The right hand's: the item's line goes to the figure's left, its underside down.
	var a := Vec64.matmul(_columns(Vec64.v(0.0, 0.0, -1.0), Vec64.v(0.0, 1.0, 0.0), Vec64.v(1.0, 0.0, 0.0)),
		Vec64.transpose(_columns(down, Vec64.cross(along, down), along)))
	var gap := absf(float(s[k]) - float(g[k]))
	var back := 0.0                                              # how far back it reaches in front of the body
	for q in polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		var n := flat.size() / 3
		for i in n:
			var p := Vec64.apply(a, Vec64.sub(Vec64.at(flat, i), at))
			var r := Vec64.apply(a, Vec64.sub(Vec64.at(flat, (i + 1) % n), at))
			p[0] -= 0.5 * gap
			r[0] -= 0.5 * gap
			if minf(p[0], r[0]) > LOW_WIDTH or maxf(p[0], r[0]) < -LOW_WIDTH:
				continue
			for end in [p, r]:
				var y: float = end[1]
				if absf(end[0]) > LOW_WIDTH:                     # cut off where the item passes the width
					y = p[1] + (r[1] - p[1]) * ((signf(end[0]) * LOW_WIDTH - p[0]) / (r[0] - p[0]))
				back = maxf(back, y)
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]
	var middle: float = 0.5 * (sh[0] + figure.parts["upper_arm_L"]["pivot64"][0])
	var x := middle - 0.5 * gap
	var y := front_of(figure) - LOW_CLEAR - back
	var z := sh[2] - _reaches(figure, sh[0] - x, sh[1] - y)
	if side == RegionMap.SIDE_LEFT:
		return {"turn": Vec64.matmul(PackedFloat64Array(MIRROR), a), "at": at, "goal": Vec64.v(2.0 * middle - x, y, z),
			"way": Vec64.v(-1.0, 0.0, 0.0), "gap": gap}
	return {"turn": a, "at": at, "goal": Vec64.v(x, y, z), "way": Vec64.v(1.0, 0.0, 0.0), "gap": gap}


## Held up in front (owner, 2026-12: a torch, a flashlight): in front and to the side, the forearm about level, the item
## upright as it is made and its front ahead, whichever way it lies in the fist. The hand is a little under the shoulder,
## as far ahead as the arm goes with the elbow bent, and far enough out that a flame over it passes beside the head, which
## is wider than the shoulders. While the other hand aims (pointed) the body is turned from the target: the item's front
## stays on the target, and the arm swings toward it UP_FOLLOW of the way (owner, 2026-12: "Torch follows aim"; all the way,
## a flame is in the hair). As lowpoly/held.py UP_*.
const UP_REACH := 0.9            ## shoulder to palm, as a share of the arm's full length
const UP_LOW := 0.21             ## the palm this share of it below the shoulder
const UP_OUT := 0.37             ## and this share out from it
const UP_MIDDLE := 10.6          ## and at least this far (units) from the figure's middle
const UP_FOLLOW := 0.5           ## of the body's turn while the other hand aims, the arm swings back this share


## Where an item held up is: as low_place, "way" the way the thumb goes, up. turned: degrees the body is turned from the
## target to aim what the other hand holds (POINT_TURN, POINT_TURN_SEATED).
static func raised_place(figure: LowpolyFigure, item: GarmentItem, side: String, turned: float = 0.0) -> Dictionary:
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]
	var el: PackedFloat64Array = figure.parts["forearm_R"]["pivot64"]
	var full := Vec64.norm(Vec64.sub(el, sh)) + Vec64.norm(Vec64.sub(palm(figure, RegionMap.SIDE_RIGHT), el))
	var middle: float = 0.5 * (sh[0] + figure.parts["upper_arm_L"]["pivot64"][0])
	var x := minf(sh[0] - UP_OUT * full, middle - UP_MIDDLE)
	var out := sh[0] - x
	var ahead := sqrt(maxf(1.0, UP_REACH * full * (UP_REACH * full) - out * out - UP_LOW * full * (UP_LOW * full)))
	var g: Array = item.grip["position"]
	var a := Vec64.rz(turned)
	var goal := Vec64.add(sh, Vec64.apply(Vec64.rz(UP_FOLLOW * turned), Vec64.v(-out, -ahead, -UP_LOW * full)))
	if side == RegionMap.SIDE_LEFT:
		a = Vec64.matmul(PackedFloat64Array(MIRROR), a)
		goal[0] = 2.0 * middle - goal[0]
	return {"turn": a, "at": Vec64.v(float(g[0]), float(g[1]), float(g[2])), "goal": goal, "way": Vec64.v(0.0, 0.0, 1.0)}


## Where a hand that would hold an item h in from its end can close round it: h, or the first place further in, up to
## `most`, that is thin enough (a gun with its cylinder in the stock is not, near its end).
static func _thin_from(item: GarmentItem, way: int, up: float, end: float, into: float, h: float, most: float) -> float:
	var shapes: Array = polygons(item, {})
	var others: Array[int] = [(way + 1) % 3, (way + 2) % 3]
	for n in (int((most - h) / OVER_STEP + 1e-9) + 1 if most > h else 1):
		var mid := up * (end + into * (h + n * OVER_STEP))
		var a := mid - OVER_FIST
		var b := mid + OVER_FIST
		var lo: Array[float] = [INF, INF]
		var hi: Array[float] = [-INF, -INF]
		for q in shapes:
			var flat: PackedFloat64Array = q["pts"]
			var count := flat.size() / 3
			for c in count:
				var u := 3 * c
				var w := 3 * ((c + 1) % count)
				if flat[u + way] > flat[w + way]:
					var was := u
					u = w
					w = was
				if flat[w + way] < a or flat[u + way] > b:
					continue
				var long := flat[w + way] - flat[u + way]
				for j in 2:                                      # the piece of the edge under the hand
					var from := flat[u + others[j]]
					var to := flat[w + others[j]]
					if long > 1e-9:
						var slope := (to - from) / long
						to = from + slope * (minf(b, flat[w + way]) - flat[u + way])
						from += slope * (maxf(a, flat[u + way]) - flat[u + way])
					lo[j] = minf(lo[j], minf(from, to))
					hi[j] = maxf(hi[j], maxf(from, to))
		if minf(hi[0] - lo[0], hi[1] - lo[1]) <= OVER_THICK:
			return h + n * OVER_STEP
	return h


## Where an item goes over the shoulder: as low_place, "way" the way it goes back, and "past" (over_shoulder).
static func over_place(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	var line: Array = (item.grip if item.second_grip.is_empty() else item.second_grip)["position"]
	var long := long_way(item)
	var way: int = long[0]
	var up: float = long[1]
	var g := up * float(item.grip["position"][way])
	var lo := INF                                                # along it, its top the greatest
	var hi := -INF
	for q in polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			lo = minf(lo, up * flat[3 * k + way])
			hi = maxf(hi, up * flat[3 * k + way])
	if lo > hi:                                                  # an item with no parts yet
		lo = g
		hi = g
	var turned := item.shoulder_end == GarmentItem.SHOULDER_BOTTOM
	var from_grip := hi - g if turned else g - lo                # how far the grip is from the end in front
	var h := maxf(OVER_END, OVER_SHARE * (hi - lo) - OVER_PAST)
	if from_grip > 0.0:
		h = minf(h, from_grip)                                   # a sword's is by its end: not past it, onto the blade
	var at := Vec64.v(float(line[0]), float(line[1]), float(line[2]))
	var end := hi if turned else lo
	var into := -1.0 if turned else 1.0
	h = _thin_from(item, way, up, end, into, h, from_grip if from_grip > 0.0 else 0.5 * (hi - lo))
	at[way] = up * (end + into * h)
	var e := deg_to_rad(OVER_PITCH)
	var w := deg_to_rad(OVER_YAW)
	var d := Vec64.v(-cos(e) * sin(w), cos(e) * cos(w), sin(e))
	var x := Vec64.v(0.0, 0.0, -1.0)                             # its underside down
	x = Vec64.sub(x, Vec64.mul(d, Vec64.dot(x, d)))
	x = Vec64.div(x, Vec64.norm(x))
	var z := Vec64.neg(d) if turned else d
	var along := Vec64.v(0.0, 0.0, 0.0)
	along[way] = up
	var down := Vec64.v(1.0, 0.0, 0.0) if way == 2 else Vec64.v(0.0, 0.0, -1.0)
	var a := Vec64.matmul(_columns(x, Vec64.cross(z, x), z), Vec64.transpose(_columns(down, Vec64.cross(along, down), along)))
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]
	var top := -INF
	for poly in figure.polygons:
		if String(poly["part"]) == "upper_arm_R":
			for k in poly["corners"]:
				top = maxf(top, figure.point64(k)[2])
	var middle: float = 0.5 * (sh[0] + figure.parts["upper_arm_L"]["pivot64"][0])
	var over := Vec64.v(minf(sh[0] - OVER_AT[0], middle - OVER_OUT), sh[1] + OVER_AT[1], top + OVER_AT[2] / cos(e))
	var from_hand: float = (over[2] - figure.parts["forearm_R"]["pivot64"][2] - OVER_HAND) / sin(e)
	var goal := Vec64.sub(over, Vec64.mul(d, from_hand))
	var past := hi - lo - h - from_hand
	if side == RegionMap.SIDE_LEFT:
		var mirror := PackedFloat64Array(MIRROR)
		return {"turn": Vec64.matmul(mirror, a), "at": at, "goal": Vec64.v(2.0 * middle - goal[0], goal[1], goal[2]),
			"way": Vec64.apply(mirror, d), "past": past}
	return {"turn": a, "at": at, "goal": goal, "way": d, "past": past}


## The figure's front (the least y) where a carried item hangs, dressed as it is: the corners by the hips.
static func front_of(figure: LowpolyFigure) -> float:
	var z: float = figure.parts["thigh_R"]["pivot64"][2]
	var out := INF
	for poly in figure.polygons:
		if not String(poly["part"]) in ["chest", "pelvis", "thigh_L", "thigh_R"] or String(poly["piece"]) == PIECE:
			continue
		for k in poly["corners"]:
			var p := figure.point64(k)
			if p[2] >= z + LOW_BAND[0] and p[2] <= z + LOW_BAND[1]:
				out = minf(out, p[1])
	return out


static func _columns(x: PackedFloat64Array, y: PackedFloat64Array, z: PackedFloat64Array) -> PackedFloat64Array:
	return PackedFloat64Array([x[0], y[0], z[0], x[1], y[1], z[1], x[2], y[2], z[2]])


## What the search for a holding arm goes by (_hold_terms; _aim_arm and _aim_hand read it too).
static func _hold_ctx(figure: LowpolyFigure, side: String, place: Dictionary, way: String) -> Dictionary:
	return {"figure": figure, "side": side, "flip": 1.0 if side == RegionMap.SIDE_RIGHT else -1.0,
		"palms": {"L": palm(figure, "L"), "R": palm(figure, "R")}, "boxes": figure.torso,
		"goal": place["goal"], "way": place["way"], "elbow": HOLDS[way]["elbow"], "clear": HOLDS[way]["clear"],
		"key": _reach_key(figure, side, place, way)}


## The arm (_aim_arm's q) whose palm is at the goal with the thumb along the way, within a person's reach; kept.
static func _reach_for(ctx: Dictionary, way: String) -> PackedFloat64Array:
	var kept := _kept(_reach_cache, ctx["key"])
	if kept.is_empty():
		kept = {"q": _least(_hold_terms, ctx, PackedFloat64Array(HOLDS[way]["start"]))[1]}
		_keep(_reach_cache, ctx["key"], kept)
	return kept["q"]


## The terms, as lowpoly/held.py reach_for's.
static func _hold_terms(ctx: Dictionary, q: PackedFloat64Array) -> PackedFloat64Array:
	var s := String(ctx["side"])
	var figure: LowpolyFigure = ctx["figure"]
	var arm := _aim_arm(ctx, s, q)
	var held := _aim_hand(ctx, s, arm)
	var tw := _shoulder_twist(ctx, s, q)
	var miss := Vec64.sub(held[0], ctx["goal"])
	var ahead := Vec64.sub(Vec64.apply(held[1], _column(hand_frame(s), 2)), ctx["way"])
	var turned := float(ctx.get("turn", 10.0))
	var r := PackedFloat64Array([20.0 * miss[0], 20.0 * miss[1], 20.0 * miss[2], turned * ahead[0], turned * ahead[1],
		turned * ahead[2],
		0.6 * maxf(0.0, float(ctx["elbow"]) - q[3]), 0.6 * maxf(0.0, q[3] - 140.0),
		0.6 * maxf(0.0, absf(tw) - SHOULDER_TWIST), 0.6 * maxf(0.0, absf(q[4]) - FOREARM_TWIST),
		0.6 * maxf(0.0, absf(q[5]) - WRIST_PALM), 0.6 * maxf(0.0, absf(q[6]) - WRIST_BEND),
		0.02 * tw, 0.02 * q[4], 0.08 * q[5], 0.1 * q[6],
		0.3 * maxf(0.0, -10.0 - q[1]), 0.02 * maxf(0.0, q[1] - 20.0)])
	for p in _elbow_to_wrist(figure, s, arm[0]):
		r.push_back(3.0 * maxf(0.0, torso_depth(ctx["boxes"], p, float(ctx["clear"]))))
	return r


## An arm's elbow, the middle of its forearm and its wrist, standing.
static func _elbow_to_wrist(figure: LowpolyFigure, side: String, arm: Array) -> Array:
	var elbow := Vec64.add(Vec64.apply(arm[0][0], figure.parts["forearm_" + side]["pivot64"]), arm[0][1])
	var wrist := Vec64.add(Vec64.apply(arm[1][0], figure.parts["hand_" + side]["pivot64"]), arm[1][1])
	return [elbow, Vec64.mul(Vec64.add(elbow, wrist), 0.5), wrist]


static func _arm_pose(ctx: Dictionary, s: String, q: PackedFloat64Array) -> Dictionary:
	var arm := _aim_arm(ctx, s, q)
	return {"upper_arm_" + s: limb_angles("upper_arm_" + s, q[0], q[1], float(ctx["flip"]) * q[2]),
		"forearm_" + s: hand_angles(arm[2]), "hand_" + s: hand_angles(arm[1])}


## The hold an arm at q makes: its pose, its joints, and the item standing at rest so that the hand carries it to its
## place, turned as it should be, with the hand's point of it in the palm.
static func _held_so(ctx: Dictionary, side: String, q: PackedFloat64Array, place: Dictionary) -> Dictionary:
	var hand: PackedFloat64Array = _aim_hand(ctx, side, _aim_arm(ctx, side, q))[1]
	var a := Vec64.matmul(Vec64.transpose(hand), place["turn"])
	return {"pose": _arm_pose(ctx, side, q), "place": [a, Vec64.sub(ctx["palms"][side], Vec64.apply(a, place["at"]))],
		"joints": [_shoulder_twist(ctx, side, q), q[3], q[4], q[5], q[6]]}


## [[A, t] of the upper arm, [A, t] of the forearm], standing (the chest unturned), each turned [fwd, side, turn], or
## the forearm by fore_turn when it is given whole; the shoulder joint riding on its clavicle
## (LowpolyPose.shrug_offset).
static func _arm(figure: LowpolyFigure, side: String, upper: Array, fore: Array,
		fore_turn := PackedFloat64Array()) -> Array:
	var a := Vec64.identity()
	var t := Vec64.v(0.0, 0.0, 0.0)
	var out: Array = []
	for pair in [["upper_arm_" + side, upper], ["forearm_" + side, fore]]:
		var part := String(pair[0])
		var angles: Array = pair[1]
		var r := fore_turn
		if angles.size() == 3:
			r = _limb_turn(part, float(angles[0]), float(angles[1]), float(angles[2]))
		var piv: PackedFloat64Array = figure.parts[part]["pivot64"]
		t = Vec64.add(Vec64.apply(a, Vec64.sub(piv, Vec64.apply(r, piv))), t)
		if part.begins_with("upper_arm_"):
			t = Vec64.add(t, LowpolyPose.shrug_offset(r, side, figure.parts))
		a = Vec64.matmul(a, r)
		out.append([a, t])
	return out


## As LowpolyPose turns a limb (lowpoly/pose.py transforms).
static func _limb_turn(part: String, fwd: float, side: float, turn_: float) -> PackedFloat64Array:
	return Vec64.matmul(Vec64.rz(turn_), Vec64.matmul(Vec64.rx(-fwd), Vec64.ry((-1.0 if part.ends_with("_L") else 1.0) * side)))


## The turn by deg degrees about a direction.
static func spin(axis: PackedFloat64Array, deg: float) -> PackedFloat64Array:
	var k := Vec64.unit(axis)
	var kk := PackedFloat64Array([0.0, -k[2], k[1], k[2], 0.0, -k[0], -k[1], k[0], 0.0])
	var kk2 := Vec64.matmul(kk, kk)
	var a := deg_to_rad(deg)
	var out := Vec64.identity()
	for i in 9:
		out[i] += sin(a) * kk[i] + (1.0 - cos(a)) * kk2[i]
	return out


## How far (degrees) a turn twists about a direction: the turn less its swing (the least turn taking the direction
## where r takes it), as a joint feels it (lowpoly/held.py twist_about).
static func twist_about(r: PackedFloat64Array, axis: PackedFloat64Array) -> float:
	var k := Vec64.unit(axis)
	var a2 := Vec64.apply(r, k)
	var c := Vec64.cross(k, a2)
	var n := Vec64.norm(c)
	var s := Vec64.identity()
	if n > 1e-12:
		s = spin(c, rad_to_deg(atan2(n, Vec64.dot(k, a2))))
	var p := Vec64.unit(Vec64.cross(k, Vec64.v(0.3, 0.5, 0.8)))
	var q := Vec64.apply(Vec64.transpose(s), Vec64.apply(r, p))
	return rad_to_deg(atan2(Vec64.dot(Vec64.cross(p, q), k), Vec64.dot(p, q)))


## A hand's turn at the wrist (standing) as poses write it, the same for either hand: R = Rz(y) Rx(-x) Ry(z).
static func hand_angles(r: PackedFloat64Array) -> Vector3:
	return Vector3(-rad_to_deg(asin(clampf(r[7], -1.0, 1.0))), rad_to_deg(atan2(-r[1], r[4])),
		rad_to_deg(atan2(-r[6], r[8])))


## A limb's angles (fwd, side, turn) as poses write them.
static func limb_angles(part: String, fwd: float, side: float, turn_: float) -> Vector3:
	return Vector3(fwd, turn_, -side if part.ends_with("_L") else side)


## For each torso band: [z bottom, z top, x middle, y middle, half width, half depth], from a bare body's corners: taken
## as a figure is made (LowpolyFigure.torso), for once it is dressed the body under its clothes is not there to measure.
static func torso_boxes(figure: LowpolyFigure) -> Array:
	var lo := {}
	var hi := {}
	for poly in figure.polygons:
		var region := String(poly["region"])
		if region.is_empty() or String(poly["part"]) == "head" or not String(poly.get("by", "")).is_empty():
			continue
		var band := RegionMap.key_band(region)
		if not (band in TORSO) or String(poly["piece"]) in [PIECE, FIST_PIECE]:
			continue
		var l: PackedFloat64Array = lo.get(band, Vec64.v(INF, INF, INF))
		var h: PackedFloat64Array = hi.get(band, Vec64.v(-INF, -INF, -INF))
		for k in poly["corners"]:
			var p := figure.point64(k)
			for i in 3:
				l[i] = minf(l[i], p[i])
				h[i] = maxf(h[i], p[i])
		lo[band] = l
		hi[band] = h
	var out: Array = []
	for band in TORSO:
		if lo.has(band):
			var l: PackedFloat64Array = lo[band]
			var h: PackedFloat64Array = hi[band]
			out.append([l[2], h[2], 0.5 * (l[0] + h[0]), 0.5 * (l[1] + h[1]), 0.5 * (h[0] - l[0]), 0.5 * (h[1] - l[1])])
	return out


## How far a point is inside the torso, its boxes grown by margin: > 0 inside, roughly in units.
static func torso_depth(boxes: Array, p: PackedFloat64Array, margin: float) -> float:
	var best := -1.0
	for box in boxes:
		if p[2] < float(box[0]) - margin or p[2] > float(box[1]) + margin:
			continue
		var a := float(box[4]) + margin
		var b := float(box[5]) + margin
		var r := pow(absf(p[0] - float(box[2])) / a, TORSO_ROUND) + pow(absf(p[1] - float(box[3])) / b, TORSO_ROUND)
		best = maxf(best, (1.0 - pow(r, 1.0 / TORSO_ROUND)) * minf(a, b))
	return best


## M x = v for a small square M (row by row), by elimination with the largest pivot (lowpoly/held.py solve4).
static func solve4(m_in: PackedFloat64Array, v_in: PackedFloat64Array) -> PackedFloat64Array:
	var m := m_in.duplicate()
	var v := v_in.duplicate()
	var n := v.size()
	for c in n:
		var p := c
		for r in range(c + 1, n):
			if absf(m[n * r + c]) > absf(m[n * p + c]):
				p = r
		if p != c:
			for j in n:
				var tmp := m[n * c + j]
				m[n * c + j] = m[n * p + j]
				m[n * p + j] = tmp
			var tv := v[c]
			v[c] = v[p]
			v[p] = tv
		for r in range(c + 1, n):
			var f := m[n * r + c] / m[n * c + c]
			for j in range(c, n):
				m[n * r + j] -= f * m[n * c + j]
			v[r] -= f * v[c]
	var x := PackedFloat64Array()
	x.resize(n)
	for c in range(n - 1, -1, -1):
		var s := v[c]
		for j in range(c + 1, n):
			s -= m[n * c + j] * x[j]
		x[c] = s / m[n * c + c]
	return x


static func _column(m: PackedFloat64Array, c: int) -> PackedFloat64Array:
	return Vec64.v(m[c], m[3 + c], m[6 + c])


static func _dot(a: PackedFloat64Array, b: PackedFloat64Array) -> float:
	var s := 0.0
	for i in a.size():
		s += a[i] * b[i]
	return s


# --------------------------------------------------------------------------------- seated, and sneaking ---

## An item held in both hands hangs across the thighs, so sitting (or crouching) the thighs come up through it. Sitting it
## is held in one of three ways, all approved by the owner (2026-12, "They all look good"; docs/NOTES.md):
##
## On the lap (on_lap): level across the thighs, as low as they and what is worn on them let it lie, or as short arms
## reach; both fists over it with the thumbs toward each other, the arms mirror images. What a character does by itself.
##
## Across the chest (across_chest): slanting up to the other side, close in front of the body, clear of the lap; both
## thumbs toward its upper end.
##
## Upright (upright): standing on the floor beside the leg, in the one hand; the other arm is free.
##
## Sneaking it is held across the chest too, never over the shoulder (owner: that "doesn't seem like a plausible way to
## hold something big while sneaking").
##
## The lap is measured on the figure as it sits (the Sitting pose), with what it wears and any hanging cloth. The arms
## hang from the chest, so every place is worked out as the chest sees it: a point p of the seated figure is at
## A^-1 (p - t) of the chest's [A, t]. lowpoly/held.py makes the same (tests/test_held_items.gd checks).
const LAP_AHEAD := 3.2           ## units it lies in front of the belly
const LAP_NEAR := 0.6            ## units in front of and behind it that count as the lap under it
const LAP_CLEAR := 0.2           ## and it is this far over that, each point of it over what is right under it: what is no
const LAP_STRIPS := 1            ## further along it than this many slices
const LAP_BELOW := 1.0           ## the lap is lower than this far over the elbow
const CHEST_PITCH := 40.0        ## degrees it goes up to the other side
const CHEST_AHEAD := 1.3         ## units in front of the body
const CHEST_LOW := 1.2           ## the middle between the hands, this far below the middle of the hanging upper arm
const UPRIGHT_AHEAD := 6.5       ## units in front of the belly, or as far as a short arm reaches
const UPRIGHT_NEAR := 3.0        ## the leg it stands beside: what is this near in front and behind
const UPRIGHT_IN := 1.0          ## units out from that
const UPRIGHT_HAND := 2.0        ## the hand this far above the elbow
const UPRIGHT_ENDS := [4.0, 2.0] ## and at least this far from its bottom end and its top end
const SLICES := 2.0              ## edges are measured this many times a unit
const KEPT_SEATED := "seated"    ## LowpolyFigure.kept


## How a seated figure holds an item with a second grip on its lap: as both_hands.
static func on_lap(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	return _mirrored(figure, side, lap_place(figure, item, side), LAP)


## How a figure holds an item with a second grip across its chest, sitting or sneaking: as both_hands, "joints" the main
## arm's.
static func across_chest(figure: LowpolyFigure, item: GarmentItem, side: String, sits: bool) -> Dictionary:
	var way := CHEST if sits else SNEAKING
	var place := chest_place(figure, item, side, sits)
	var ctx := _hold_ctx(figure, side, place, way)
	var across := _hold_ctx(figure, other_side(side), _other_place(place), way)
	return _in_both(ctx, side, _reach_for(ctx, way), across, _reach_for(across, way), place)


## How a seated figure holds an item standing on the floor, in the `side` hand: as over_shoulder, but "past".
static func upright(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	return _in_one(figure, side, upright_place(figure, item, side), UPRIGHT)


## Where the other hand goes on an item across the chest, its thumb the same way.
static func _other_place(place: Dictionary) -> Dictionary:
	return {"goal": Vec64.add(place["goal"], Vec64.mul(place["way"], float(place["gap"]))), "way": place["way"]}


## The figure in the Sitting pose, its arms and head left out: {"seen": its points as the chest sees them, "there": the
## same points where they are, "chest": the chest's [A, t]}. The points are the corners, and where the edges cross upright
## slices a part of a unit apart. Kept with the figure as it is dressed (LowpolyFigure.kept).
static func seated(figure: LowpolyFigure) -> Dictionary:
	_lock.lock()
	var kept: Dictionary = figure.kept.get(KEPT_SEATED, {})      # read only: not copied
	_lock.unlock()
	if not kept.is_empty():
		return kept
	var t := LowpolyPose.with_cloth_bones(
		LowpolyPose.transforms(Poses.get_pose(Poses.SITTING), figure.parts, figure.head_scale), figure.parts)
	var out := {"seen": [], "there": [], "chest": t["chest"]}
	var back := Vec64.transpose(t["chest"][0])
	for poly in figure.polygons:
		var part := String(poly["part"])
		if part == "head" or part.begins_with("upper_arm_") or part.begins_with("forearm_") or part.begins_with("hand_") \
				or String(poly["piece"]) in [PIECE, LowpolySkin.PIECE]:
			continue
		var pts: Array = []
		for k in poly["corners"]:
			pts.append(LowpolyPose.bend(t, figure.point64(k), figure.weights[k]))
		_seat_edges(out, pts, back)
	LowpolyCloth.bind_all(figure)
	for c: LowpolyCloth in figure.cloths:
		for made in LowpolyCloth.posed(c.bound, t):
			var pts: Array = []
			for k in (made[0] as PackedFloat64Array).size() / 3:
				pts.append(Vec64.at(made[0], k))
			_seat_edges(out, pts, back)
	_lock.lock()
	figure.kept[KEPT_SEATED] = out
	_lock.unlock()
	return out


static func _seat_edges(into: Dictionary, there: Array, back: PackedFloat64Array) -> void:
	var seen: Array = there.map(func(p: PackedFloat64Array) -> PackedFloat64Array:
		return Vec64.apply(back, Vec64.sub(p, into["chest"][1])))
	for i in there.size():
		var j := (i + 1) % there.size()
		var a: PackedFloat64Array = seen[i]
		var b: PackedFloat64Array = seen[j]
		into["seen"].append(a)
		into["there"].append(there[i])
		if absf(b[1] - a[1]) > 1e-6:
			for k in range(ceili(minf(a[1], b[1]) * SLICES), floori(maxf(a[1], b[1]) * SLICES) + 1):
				var w := (k / SLICES - a[1]) / (b[1] - a[1])
				into["seen"].append(Vec64.lerp3(a, b, w))
				into["there"].append(Vec64.lerp3(there[i], there[j], w))


## The body's front (the least y) between two heights, dressed as it is.
static func _front_at(figure: LowpolyFigure, z0: float, z1: float) -> float:
	var out := INF
	for poly in figure.polygons:
		if not String(poly["part"]) in ["chest", "pelvis"] or String(poly["piece"]) in [PIECE, LowpolySkin.PIECE]:
			continue
		for k in poly["corners"]:
			var p := figure.point64(k)
			if p[2] >= z0 and p[2] <= z1:
				out = minf(out, p[1])
	return out


static func _belly(figure: LowpolyFigure) -> float:
	var el: float = figure.parts["forearm_R"]["pivot64"][2]
	return minf(front_of(figure), _front_at(figure, el - 5.0, el))


## An item's turn: the way it is long (way, up: long_way), its top's way, goes along d, its underside toward x.
static func _turned(way: int, up: float, x: PackedFloat64Array, d: PackedFloat64Array) -> PackedFloat64Array:
	var along := Vec64.v(0.0, 0.0, 0.0)
	along[way] = up
	var down := Vec64.v(1.0, 0.0, 0.0) if way == 2 else Vec64.v(0.0, 0.0, -1.0)
	x = Vec64.sub(x, Vec64.mul(d, Vec64.dot(x, d)))
	x = Vec64.div(x, Vec64.norm(x))
	return Vec64.matmul(_columns(x, Vec64.cross(d, x), d), Vec64.transpose(_columns(down, Vec64.cross(along, down), along)))


## {"axis": the way the grips are apart (0, 1, 2: x, y, z), "along": 1 or -1 from the main one to the other, "at": the
## main hand's point, on the line along the item through the second grip, "gap": how far apart}.
static func _between(item: GarmentItem) -> Dictionary:
	var g: Array = item.grip["position"]
	var s: Array = item.second_grip["position"]
	var k := grips_way(item)
	var at := Vec64.v(float(s[0]), float(s[1]), float(s[2]))
	at[k] = float(g[k])
	return {"axis": k, "along": 1.0 if float(s[k]) >= float(g[k]) else -1.0, "at": at, "gap": absf(float(s[k]) - float(g[k]))}


## A place worked out for the right hand, as low_place gives one: for the left its mirror image.
static func _for_side(figure: LowpolyFigure, side: String, place: Dictionary) -> Dictionary:
	if side == RegionMap.SIDE_LEFT:
		var mirror := PackedFloat64Array(MIRROR)
		var goal: PackedFloat64Array = place["goal"]
		var both: float = figure.parts["upper_arm_R"]["pivot64"][0] + figure.parts["upper_arm_L"]["pivot64"][0]
		place["turn"] = Vec64.matmul(mirror, place["turn"])
		place["way"] = Vec64.apply(mirror, place["way"])
		place["goal"] = Vec64.v(both - goal[0], goal[1], goal[2])
	return place


## How high the hand's point of an item goes for every point of the item to be LAP_CLEAR over the lap right under it.
static func _over_lap(figure: LowpolyFigure, item: GarmentItem, turned: PackedFloat64Array, at: PackedFloat64Array,
		goal: PackedFloat64Array) -> float:
	var under: float = figure.parts["forearm_R"]["pivot64"][2] + LAP_BELOW
	var top := {}                                                # by strip across it, a quarter off: the figure's middle
	for p: PackedFloat64Array in seated(figure)["seen"]:         # is not on an edge between two
		if absf(p[1] - goal[1]) < LAP_NEAR and p[2] < under:
			var k := floori(p[0] * SLICES + 0.25)
			top[k] = maxf(top.get(k, -INF), p[2])
	var out := -INF
	for poly in polygons(item, {}):
		var flat: PackedFloat64Array = poly["pts"]
		var count := flat.size() / 3
		for i in count:
			var a := Vec64.apply(turned, Vec64.sub(Vec64.at(flat, i), at))
			var b := Vec64.apply(turned, Vec64.sub(Vec64.at(flat, (i + 1) % count), at))
			var n := maxi(1, ceili(Vec64.norm(Vec64.sub(b, a)) * SLICES - 1e-6))
			for m in n:
				var x := a[0] + (b[0] - a[0]) * m / n
				var z := a[2] + (b[2] - a[2]) * m / n
				var k := floori((goal[0] + x) * SLICES + 0.25)
				for near in range(k - LAP_STRIPS, k + LAP_STRIPS + 1):
					out = maxf(out, float(top.get(near, -INF)) - z + LAP_CLEAR)
	return out


## Where an item lies on the lap: as low_place.
static func lap_place(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	var grips := _between(item)
	var gap: float = grips["gap"]
	var d := Vec64.v(1.0, 0.0, 0.0)
	var a := _turned(grips["axis"], grips["along"], Vec64.v(0.0, 0.0, -1.0), d)
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]
	var x: float = 0.5 * (sh[0] + figure.parts["upper_arm_L"]["pivot64"][0]) - 0.5 * gap
	var y := _belly(figure) - LAP_AHEAD
	var goal := Vec64.v(x, y, sh[2] - _reaches(figure, sh[0] - x, sh[1] - y))
	goal[2] = maxf(goal[2], _over_lap(figure, item, a, grips["at"], goal))
	return _for_side(figure, side, {"turn": a, "at": grips["at"], "goal": goal, "way": d, "gap": gap})


## Where an item goes across the chest: as low_place; clear of the lap if it sits.
static func chest_place(figure: LowpolyFigure, item: GarmentItem, side: String, sits: bool) -> Dictionary:
	var grips := _between(item)
	var gap: float = grips["gap"]
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]
	var el: float = figure.parts["forearm_R"]["pivot64"][2]
	var up := deg_to_rad(CHEST_PITCH)
	var d := Vec64.v(cos(up), 0.0, sin(up))
	var a := _turned(grips["axis"], grips["along"], Vec64.v(0.0, 0.0, -1.0), d)
	var y := minf(_front_at(figure, el - 1.0, sh[2]), _belly(figure)) - CHEST_AHEAD
	var middle: float = 0.5 * (sh[0] + figure.parts["upper_arm_L"]["pivot64"][0])
	var goal := Vec64.v(middle - 0.5 * gap * d[0], y, 0.5 * (sh[2] + el) - CHEST_LOW - 0.5 * gap * d[2])
	if sits:
		var top := sh[2] - 0.5 * gap * d[2]                      # its middle no higher than the shoulders: the face is there
		goal[2] = maxf(goal[2], minf(top, _over_lap(figure, item, a, grips["at"], goal)))
	return _for_side(figure, side, {"turn": a, "at": grips["at"], "goal": goal, "way": d, "gap": gap})


## Where an item stands on the floor beside the leg: as low_place, "gap" being nothing.
static func upright_place(figure: LowpolyFigure, item: GarmentItem, side: String) -> Dictionary:
	var long := long_way(item)
	var way: int = long[0]
	var up: float = long[1]
	var s: Array = item.second_grip["position"]
	var at := Vec64.v(float(s[0]), float(s[1]), float(s[2]))
	var lo := INF
	var hi := -INF
	for q in polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			lo = minf(lo, up * flat[3 * k + way])
			hi = maxf(hi, up * flat[3 * k + way])
	if lo > hi:                                                  # an item with no parts yet
		lo = up * at[way]
		hi = lo
	var y := _belly(figure) - UPRIGHT_AHEAD
	var sat := seated(figure)
	var ground := INF
	var out := INF
	for i in (sat["seen"] as Array).size():
		var p: PackedFloat64Array = sat["there"][i]
		ground = minf(ground, p[2])
		if absf(sat["seen"][i][1] - y) < UPRIGHT_NEAR:
			out = minf(out, p[0])
	var hand: float = figure.parts["forearm_R"]["pivot64"][2] + UPRIGHT_HAND - ground
	hand = maxf(float(UPRIGHT_ENDS[0]), minf(hand, hi - lo - float(UPRIGHT_ENDS[1])))
	at[way] = up * (lo + hand)
	var back := Vec64.transpose(sat["chest"][0])
	var d := Vec64.apply(back, Vec64.v(0.0, 0.0, 1.0))
	var goal := Vec64.apply(back, Vec64.sub(Vec64.v(out - UPRIGHT_IN, y, ground + hand), sat["chest"][1]))
	var sh: PackedFloat64Array = figure.parts["upper_arm_R"]["pivot64"]      # nearer, for a short arm
	goal[1] = maxf(goal[1], sh[1] - _reaches(figure, sh[0] - goal[0], sh[2] - goal[2]))
	return _for_side(figure, side, {"turn": _turned(way, up, Vec64.v(0.0, 1.0, 0.0), d), "at": at, "goal": goal, "way": d,
		"gap": 0.0})


# ---------------------------------------------------------------------------------------------------- aimed ---

## Aiming an item held in both hands: a rifle (owner, 2026-12: "Pursue this aim"; then, its stock was to be "up against
## the shoulder, kind of in the armpit"; docs/NOTES.md, "The stock in the shoulder"). The figure stands AIM_TURN degrees
## sideways to the target, the main side back: its pelvis turned, so that the target is straight ahead of where the
## figure stood (the game need not turn the node). The item's back end, its BUTT (item_butt), goes in the pocket of the
## main side's shoulder (pocket), and the item points at the target from there, level, its underside (+x) down. The head
## turns back to the target, bowed and tilted down to the stock. Both arms are found within a person's reach, each with
## the forearm twisting and the wrist bending toward the palm or the thumb, never twisting: the main hand holds the grip
## as the item's grip says (a pistol grip aims well; an item held along the fist, as a sword is, cannot be aimed), the
## other palm goes on the item at its second grip or up to AIM_SLIDE in front of or behind it, the fist along the item.
## Where the main arm falls short (a short body), the item is drawn in, the butt straight back into the shoulder. Worked
## out standing, from the body and the item alone, the first time it is asked for, and kept. lowpoly/held.py aimed makes
## the same (tests/test_held_items.gd checks).
const AIM_TURN := 58.0           ## degrees the figure stands sideways to the target (seated: the waist is turned)
const AIM_BOW := 18.0            ## degrees the head is bowed
const AIM_TILT := 22.0           ## and tilted toward the main side
## The butt: units in from the shoulder joint, toward the body's middle, at the joint's height; and behind the bare
## body's front there.
const AIM_BUTT := [0.6, 0.3]
## Units from the grip back to the butt, at least and at most: what reaches further back goes past the shoulder, and an
## item with no stock is held out as if it had one.
const AIM_PULL := [7.0, 9.5]
const AIM_DRAW := 4.0            ## what a unit of drawing in costs (the search's terms)
const AIM_SLIDE := 3.0           ## units the other hand may sit in front of or behind the second grip
const AIM_ELBOW := 15.0          ## degrees an aiming arm's elbow is bent at least
## The main arm's starting points: fwd, side and turn of the upper arm, the elbow's bend, the forearm's twist, the wrist
## toward the palm and toward the thumb, the right arm's (the left's turns the other way); and how far the item is
## drawn in, to start from.
const AIM_SEEDS := [[60.0, 20.0, 0.0, 90.0, 0.0, 0.0, 0.0], [80.0, 40.0, 30.0, 110.0, 40.0, 20.0, 0.0],
	[40.0, 10.0, -30.0, 70.0, -40.0, -20.0, 0.0], [90.0, 10.0, 0.0, 60.0, 60.0, 0.0, 0.0],
	[70.0, 30.0, 20.0, 120.0, -60.0, 30.0, 0.0]]
const AIM_DRAW_SEEDS := [0.0, 3.0]
## The other arm's, the same angles.
const AIM_OTHER_SEEDS := [[60.0, -10.0, 0.0, 60.0, 0.0, 0.0, 0.0], [80.0, 10.0, -30.0, 40.0, -40.0, 0.0, 0.0],
	[40.0, 20.0, 30.0, 90.0, 40.0, 0.0, 0.0], [90.0, 0.0, 0.0, 20.0, 0.0, 20.0, 0.0]]

static var _aim_cache := {}


## How a figure aims an item with a second grip, held in the `side` hand: {
##   "pose": {part: Vector3}, the aimed pose as poses write it: the pelvis, the chest (still), the head, both upper arms, forearms and hands;
##   "miss": how far (units) each palm is from where it holds the item, [main, other]: the main from where the item
##           should be, the other from the item as the main hand holds it;
##   "off": degrees the item, as the main hand holds it, points off the target;
##   "draw": how far (units) the item was drawn in, the butt into the shoulder, for a short arm;
##   "slide": where the other hand is along the item from the second grip (units, + toward the item's top end);
##   "thumb": 1.0 if the other hand's thumb points along the item toward its top end, -1.0 if back;
##   "joints": each arm's joints, {"M": main, "O": other}: [shoulder twist, elbow bend, forearm twist, wrist toward the
##             palm, wrist toward the thumb], degrees;
##   "item": [A, t] taking the item's points to the figure as the main hand holds it, standing with its pelvis
##           unturned}.
## The item rides the main hand as a one-handed item does (add_to_figure, unturned).
static func aimed(figure: LowpolyFigure, item: GarmentItem, side: String, sits: bool = false) -> Dictionary:
	var other := other_side(side)
	var flip := 1.0 if side == RegionMap.SIDE_RIGHT else -1.0
	var box := head_box(figure)
	var palms := {"L": palm(figure, "L"), "R": palm(figure, "R")}
	var key := _aim_key(figure, item, side, sits, palms, box)
	var kept := _kept(_aim_cache, key)
	if not kept.is_empty():
		return kept
	var hs := figure.head_scale
	var head := Vector3(-AIM_BOW, flip * AIM_TURN, -flip * AIM_TILT)            # as poses write it
	var r_h := Vec64.matmul(Vec64.rz(head.y), Vec64.matmul(Vec64.rx(AIM_BOW), Vec64.ry(head.z)))
	var piv_h: PackedFloat64Array = figure.parts["head"]["pivot64"]
	var t_h := Vec64.sub(piv_h, Vec64.mul(Vec64.apply(r_h, piv_h), hs))
	var a := deg_to_rad(AIM_TURN)
	var d := Vec64.v(flip * sin(a), -cos(a), 0.0)
	var x := Vec64.v(0.0, 0.0, -1.0)
	var y := Vec64.mul(Vec64.cross(d, x), flip)
	var a_it := PackedFloat64Array([x[0], y[0], d[0], x[1], y[1], d[1], x[2], y[2], d[2]])
	var g: Array = item.grip["position"]
	var s2: Array = item.second_grip["position"]
	var ctx := {"figure": figure, "side": side, "flip": flip, "palms": palms, "boxes": figure.torso,
		"head_turn": r_h, "head_at": t_h, "head_scale": hs, "head_box": box, "a_it": a_it,
		"place": figure.pockets[side], "butt": item_butt(item),
		"grip": Vec64.v(float(g[0]), float(g[1]), float(g[2])), "second": Vec64.v(float(s2[0]), float(s2[1]), float(s2[2])),
		"in_hand": in_hand(item, palms[side], side)[0], "stage": "main"}
	var best_cost := INF
	var xm := PackedFloat64Array()
	for k in AIM_DRAW_SEEDS:
		for seed in AIM_SEEDS:
			var start := PackedFloat64Array(seed)
			start.push_back(float(k))
			var found := _least(_aim_terms, ctx, start)
			if float(found[0]) < best_cost - 1e-9:
				best_cost = float(found[0])
				xm = found[1]
	# The other hand goes on the item as the main hand holds it (a degree or less off the ideal: "off").
	var main_held := _aim_hand(ctx, side, _aim_arm(ctx, side, xm.slice(0, 7)))
	var a_held := Vec64.matmul(main_held[1], ctx["in_hand"])
	var placed := [a_held, Vec64.sub(main_held[0], Vec64.apply(a_held, ctx["grip"]))]
	var wanted := _item_at(ctx, xm[7])
	var off := rad_to_deg(acos(clampf(_dot(_column(a_held, 2), _column(wanted[0], 2)), -1.0, 1.0)))
	ctx["stage"] = "other"
	ctx["side"] = other
	ctx["item_turn"] = placed[0]
	ctx["item_at"] = placed[1]
	ctx["line"] = Vec64.apply(placed[0], Vec64.v(0.0, 0.0, 1.0))
	best_cost = INF
	var xo := PackedFloat64Array()
	var best_toward := 1.0
	for toward in [1.0, -1.0]:
		ctx["toward"] = toward
		for seed in AIM_OTHER_SEEDS:
			var start := PackedFloat64Array(seed)
			start.push_back(0.0)
			var found := _least(_aim_terms, ctx, start)
			if float(found[0]) < best_cost - 1e-9:
				best_cost = float(found[0])
				xo = found[1]
				best_toward = toward
	var way := Vector3(0.0, -flip * AIM_TURN, 0.0)                    # the hips' turn, the chest held still; seated, the chest's
	var pose := {"chest": way, "head": head} if sits else {"pelvis": way, "chest": Vector3.ZERO, "head": head}
	var miss: Array = []
	var joints := {}
	for which in [["M", side, xm], ["O", other, xo]]:
		var s := String(which[1])
		var q: PackedFloat64Array = which[2]
		var arm := _aim_arm(ctx, s, q)
		pose["upper_arm_" + s] = limb_angles("upper_arm_" + s, q[0], q[1], flip * q[2])
		pose["forearm_" + s] = hand_angles(arm[2])
		pose["hand_" + s] = hand_angles(arm[1])
		var held := _aim_hand(ctx, s, arm)
		var want := Vec64.add(Vec64.apply(wanted[0], ctx["grip"]), wanted[1])
		if which[0] == "O":
			want = Vec64.add(Vec64.apply(placed[0], Vec64.add(ctx["second"], Vec64.v(0.0, 0.0, q[7]))), placed[1])
		miss.append(Vec64.norm(Vec64.sub(held[0], want)))
		joints[which[0]] = [_shoulder_twist(ctx, s, q), q[3], q[4], q[5], q[6]]
	var out := {"pose": pose, "miss": miss, "off": off, "draw": maxf(xm[7], 0.0), "slide": xo[7], "thumb": best_toward,
		"joints": joints, "item": placed}
	_keep(_aim_cache, key, out)
	return out


## Aiming an item held in one hand that says so (GarmentItem.aims: a pistol; owner, 2026-12, of four mock-ups: "A is
## good"; docs/NOTES.md, "Guns, step 3"). The figure stands POINT_TURN degrees sideways to the target the other way round
## from a rifle's: the main shoulder toward it, the arm out nearly straight. The item points at the target, level, its
## underside (+x) down, its top POINT_UP over the shoulder joint, which is a little under the eye, and its grip POINT_IN
## from the head's middle toward the main side. The head turns back to the target, bowed and tilted to it. Seated, the
## waist turns, and less far. The other arm is free, and does what the clip says. lowpoly/held.py pointed makes the same.
const POINT_TURN := 60.0         ## degrees the main shoulder is turned toward the target
const POINT_TURN_SEATED := 30.0  ## and seated, at the waist
const POINT_BOW := 8.0           ## degrees the head is bowed
const POINT_TILT := 6.0          ## and tilted toward the main side
const POINT_UP := 5.5            ## units the item's top is over the shoulder joint
const POINT_IN := 2.6            ## units its grip is from the head's middle toward the main side
const POINT_STRAIGHT := 0.05     ## what a degree of bend in the elbow costs, past AIM_ELBOW
const POINT_SEEDS := [[60.0, 20.0, 0.0, 90.0, 0.0, 0.0, 0.0], [80.0, 10.0, 0.0, 20.0, 0.0, 0.0, 0.0],
	[90.0, 60.0, 0.0, 20.0, 0.0, 0.0, 0.0]]


## How far the top of an item, its underside down, is over its grip.
static func _over_grip(item: GarmentItem) -> float:
	var top := -INF
	for q in polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			top = maxf(top, float(item.grip["position"][0]) - flat[3 * k])
	return top if top > -INF else 0.0


static func _point_key(figure: LowpolyFigure, item: GarmentItem, side: String, sits: bool) -> String:
	return "one|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [sits, figure.body_id, side, palm(figure, side), head_box(figure), figure.head_scale,
		item.grip["position"], item.grip["rotation"], _over_grip(item)]


## How a figure aims an item held in the `side` hand alone: {
##   "pose": {part: Vector3}, as poses write it: the pelvis, the chest (still), the head and the one arm; seated the chest
##           turns, and there is no pelvis;
##   "miss": how far (units) the item's top is from its height and its line, together;
##   "off": degrees the item points off the target;
##   "joints": [shoulder twist, elbow bend, forearm twist, wrist toward the palm, wrist toward the thumb], degrees;
##   "item": [A, t] taking the item's points to the figure, standing with its pelvis unturned}.
## Worked out the first time it is asked for, and kept. The item rides the hand as any one-handed item does.
static func pointed(figure: LowpolyFigure, item: GarmentItem, side: String, sits: bool = false) -> Dictionary:
	var key := _point_key(figure, item, side, sits)
	var kept := _kept(_aim_cache, key)
	if not kept.is_empty():
		return kept
	var flip := 1.0 if side == RegionMap.SIDE_RIGHT else -1.0
	var hs := figure.head_scale
	var deg := POINT_TURN_SEATED if sits else POINT_TURN
	var head := Vector3(-POINT_BOW, -flip * deg, -flip * POINT_TILT)            # as poses write it
	var r_h := Vec64.matmul(Vec64.rz(-flip * deg), Vec64.matmul(Vec64.rx(POINT_BOW), Vec64.ry(-flip * POINT_TILT)))
	var piv_h: PackedFloat64Array = figure.parts["head"]["pivot64"]
	var a := deg_to_rad(deg)
	var d := Vec64.v(-flip * sin(a), -cos(a), 0.0)
	var x := Vec64.v(0.0, 0.0, -1.0)
	var across := Vec64.mul(Vec64.cross(d, x), flip)                 # away from the main side, across the line of the aim
	var palms := {"L": palm(figure, "L"), "R": palm(figure, "R")}
	var g: Array = item.grip["position"]
	var grip := Vec64.v(float(g[0]), float(g[1]), float(g[2]))
	var ctx := {"figure": figure, "side": side, "flip": flip, "palms": palms, "boxes": figure.torso, "head_turn": r_h,
		"head_at": Vec64.sub(piv_h, Vec64.mul(Vec64.apply(r_h, piv_h), hs)), "head_scale": hs, "head_box": head_box(figure),
		"a_it": PackedFloat64Array([x[0], across[0], d[0], x[1], across[1], d[1], x[2], across[2], d[2]]),
		"in_hand": in_hand(item, palms[side], side)[0], "stage": "one", "in": across, "middle": piv_h,
		"high": figure.parts["upper_arm_" + side]["pivot64"][2] + POINT_UP - _over_grip(item)}
	var best_cost := INF
	var q := PackedFloat64Array()
	for seed in POINT_SEEDS:
		var found := _least(_aim_terms, ctx, PackedFloat64Array(seed))
		if float(found[0]) < best_cost - 1e-9:
			best_cost = float(found[0])
			q = found[1]
	var arm := _aim_arm(ctx, side, q)
	var held := _aim_hand(ctx, side, arm)
	var turned := Vec64.matmul(held[1], ctx["in_hand"])
	var way := Vector3(0.0, flip * deg, 0.0)                          # the hips' turn, the chest held still; seated, the chest's
	var pose := {"chest": way, "head": head} if sits else {"pelvis": way, "chest": Vector3.ZERO, "head": head}
	pose["upper_arm_" + side] = limb_angles("upper_arm_" + side, q[0], q[1], flip * q[2])
	pose["forearm_" + side] = hand_angles(arm[2])
	pose["hand_" + side] = hand_angles(arm[1])
	var out := {"pose": pose,
		"miss": Vector2(held[0][2] - float(ctx["high"]), _dot(Vec64.sub(held[0], piv_h), across) + POINT_IN).length(),
		"off": rad_to_deg(acos(clampf(_dot(_column(turned, 2), d), -1.0, 1.0))),
		"joints": [_shoulder_twist(ctx, side, q), q[3], q[4], q[5], q[6]],
		"item": [turned, Vec64.sub(held[0], Vec64.apply(turned, grip))]}
	_keep(_aim_cache, key, out)
	return out


## Carrying an item that aims in one hand, when it is not aimed (owner, 2026-12, of two mock-ups: "Build carry B"): the elbow
## bent, the fist by the waist, the item ahead and a little down, the arm held still through every clip. Hanging, a long
## pistol was in the floor on a short body, and pointed at its holder's face in a run. _aim_arm's q, the same on every body.
## As lowpoly/held.py READY_ARM.
const READY_ARM := [-10.0, 12.0, 0.0, 75.0, 0.0, 0.0, 0.0]


## {"pose": the arm's three parts}; the item stands in the hand by its grip.
static func at_ready(figure: LowpolyFigure, side: String) -> Dictionary:
	var ctx := {"figure": figure, "side": side, "flip": 1.0 if side == RegionMap.SIDE_RIGHT else -1.0,
		"palms": {"L": palm(figure, "L"), "R": palm(figure, "R")}}
	return {"pose": _arm_pose(ctx, side, PackedFloat64Array(READY_ARM))}


## The bare head's corners, standing: [the lowest corner of the box round them, the highest].
static func head_box(figure: LowpolyFigure) -> Array:
	var lo := Vec64.v(INF, INF, INF)
	var hi := Vec64.v(-INF, -INF, -INF)
	for poly in figure.polygons:
		if String(poly["part"]) != "head" or String(poly["piece"]) != "head" \
				or not String(poly.get("by", "")).is_empty():
			continue
		for k in poly["corners"]:
			var p := figure.point64(k)
			for i in 3:
				lo[i] = minf(lo[i], p[i])
				hi[i] = maxf(hi[i], p[i])
	return [lo, hi]


## Where the butt of what a figure aims goes, standing: in front of the shoulder joint and a little in from it, on the
## bare body (AIM_BUTT). Measured as a figure is made (LowpolyFigure.pockets), as its torso is.
static func pocket(figure: LowpolyFigure, side: String) -> PackedFloat64Array:
	var j: PackedFloat64Array = figure.parts["upper_arm_" + side]["pivot64"]
	var x := j[0] + (float(AIM_BUTT[0]) if side == RegionMap.SIDE_RIGHT else -float(AIM_BUTT[0]))
	var z := j[2]
	var front := j[1]
	for poly in figure.polygons:
		var part := String(poly["part"])
		if not (part == "chest" or part.begins_with("clavicle_") or part.begins_with("upper_arm_")) \
				or not String(poly.get("by", "")).is_empty():
			continue
		var corners: PackedInt32Array = poly["corners"]
		var a := figure.point64(corners[0])
		for i in range(1, corners.size() - 1):
			var b := figure.point64(corners[i])
			var c := figure.point64(corners[i + 1])
			var det := (a[0] - c[0]) * (b[2] - c[2]) - (b[0] - c[0]) * (a[2] - c[2])
			if absf(det) < 1e-9:
				continue
			var u := ((x - c[0]) * (b[2] - c[2]) - (b[0] - c[0]) * (z - c[2])) / det
			var v := ((a[0] - c[0]) * (z - c[2]) - (x - c[0]) * (a[2] - c[2])) / det
			if minf(minf(u, v), 1.0 - u - v) >= -1e-9:
				front = minf(front, u * a[1] + v * b[1] + (1.0 - u - v) * c[1])
	return Vec64.v(x, front + float(AIM_BUTT[1]), z)


## The middle of the item's back end (its least z), in the item's space: what goes to the shoulder. AIM_PULL holds how
## far behind the grip it is; on an item that reaches further back, it is on the line through the grip.
static func item_butt(item: GarmentItem) -> PackedFloat64Array:
	var g: Array = item.grip["position"]
	var back := INF
	var corners: Array = polygons(item, {})
	for q in corners:
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			back = minf(back, flat[3 * k + 2])
	var x := float(g[0])
	var y := float(g[1])
	var far := float(g[2]) - float(AIM_PULL[1])
	if back >= far and back < INF:
		var ends := PackedFloat64Array([INF, -INF, INF, -INF])
		for q in corners:
			var flat: PackedFloat64Array = q["pts"]
			for k in flat.size() / 3:
				if flat[3 * k + 2] < back + 0.05:
					ends = PackedFloat64Array([minf(ends[0], flat[3 * k]), maxf(ends[1], flat[3 * k]),
						minf(ends[2], flat[3 * k + 1]), maxf(ends[3], flat[3 * k + 1])])
		x = 0.5 * (ends[0] + ends[1])
		y = 0.5 * (ends[2] + ends[3])
	return Vec64.v(x, y, minf(maxf(back, far), float(g[2]) - float(AIM_PULL[0])))


## A turn as its axis times its angle in degrees (the least turn's).
static func rotation_degrees(r: PackedFloat64Array) -> PackedFloat64Array:
	var ang := acos(clampf((r[0] + r[4] + r[8] - 1.0) / 2.0, -1.0, 1.0))
	if ang < 1e-9:
		return Vec64.v(0.0, 0.0, 0.0)
	var v := Vec64.v(r[7] - r[5], r[2] - r[6], r[3] - r[1])
	var n := Vec64.norm(v)
	if n < 1e-9:                                         # half a turn: the axis from the turn's diagonal
		var k := 0
		for i in [1, 2]:
			if r[4 * i] > r[4 * k]:
				k = i
		v = _column(r, k)
		v[k] += 1.0
		n = Vec64.norm(v)
	return Vec64.mul(v, rad_to_deg(ang) / n)


## [A, t] of the item drawn in by k, straight back.
static func _item_at(ctx: Dictionary, k: float) -> Array:
	var p := Vec64.add(ctx["place"], Vec64.v(0.0, maxf(k, 0.0), 0.0))
	return [ctx["a_it"], Vec64.sub(p, Vec64.apply(ctx["a_it"], ctx["butt"]))]


## An arm at q (fwd, side, turn of the shoulder, elbow bend, forearm twist, wrist toward the palm, toward the thumb):
## [its upper arm and forearm (_arm), the hand's turn at the wrist, the forearm's turn].
static func _aim_arm(ctx: Dictionary, s: String, q: PackedFloat64Array) -> Array:
	var figure: LowpolyFigure = ctx["figure"]
	var flip := float(ctx["flip"])
	var el: PackedFloat64Array = figure.parts["forearm_" + s]["pivot64"]
	var fore_axis := Vec64.sub(figure.parts["hand_" + s]["pivot64"], el)
	var r_fo := Vec64.matmul(Vec64.rx(-q[3]), spin(fore_axis, flip * q[4]))
	var h := hand_frame(s)
	var w := Vec64.matmul(h, Vec64.matmul(Vec64.ry(q[6]), Vec64.matmul(Vec64.rz(q[5]), Vec64.transpose(h))))
	return [_arm(figure, s, [q[0], q[1], flip * q[2]], [], r_fo), w, r_fo]


## [where the palm is, the hand's turn], standing.
static func _aim_hand(ctx: Dictionary, s: String, arm: Array) -> Array:
	var figure: LowpolyFigure = ctx["figure"]
	var a_fo: PackedFloat64Array = arm[0][1][0]
	var t_fo: PackedFloat64Array = arm[0][1][1]
	var hp: PackedFloat64Array = figure.parts["hand_" + s]["pivot64"]
	var w: PackedFloat64Array = arm[1]
	var at := Vec64.add(Vec64.apply(a_fo, Vec64.add(Vec64.apply(w, Vec64.sub(ctx["palms"][s], hp)), hp)), t_fo)
	return [at, Vec64.matmul(a_fo, w)]


static func _shoulder_twist(ctx: Dictionary, s: String, q: PackedFloat64Array) -> float:
	var figure: LowpolyFigure = ctx["figure"]
	var up_axis := Vec64.sub(figure.parts["forearm_" + s]["pivot64"], figure.parts["upper_arm_" + s]["pivot64"])
	return twist_about(_limb_turn("upper_arm_" + s, q[0], q[1], float(ctx["flip"]) * q[2]), up_axis)


## How far a point is inside the head (a rounded box round the bare head, grown by margin): > 0 inside.
static func _head_depth(ctx: Dictionary, p: PackedFloat64Array, margin: float) -> float:
	var q := Vec64.div(Vec64.apply(Vec64.transpose(ctx["head_turn"]), Vec64.sub(p, ctx["head_at"])), float(ctx["head_scale"]))
	var lo: PackedFloat64Array = ctx["head_box"][0]
	var hi: PackedFloat64Array = ctx["head_box"][1]
	var r := 0.0
	var least := INF
	for i in 3:
		var h := 0.5 * (hi[i] - lo[i]) + margin
		r += pow(absf(q[i] - 0.5 * (lo[i] + hi[i])) / h, TORSO_ROUND)
		least = minf(least, h)
	return (1.0 - pow(r, 1.0 / TORSO_ROUND)) * least


## How far an arm is past what it can do, and into the torso or the head: the search's terms.
static func _aim_limits(ctx: Dictionary, s: String, q: PackedFloat64Array, arm: Array) -> PackedFloat64Array:
	var figure: LowpolyFigure = ctx["figure"]
	var tw := _shoulder_twist(ctx, s, q)
	var r := PackedFloat64Array([0.6 * maxf(0.0, AIM_ELBOW - q[3]), 0.6 * maxf(0.0, q[3] - 140.0),
		0.3 * maxf(0.0, -15.0 - q[1]) + 0.3 * maxf(0.0, q[1] - 100.0),
		0.3 * maxf(0.0, -60.0 - q[0]) + 0.3 * maxf(0.0, q[0] - 150.0),
		0.6 * maxf(0.0, absf(tw) - SHOULDER_TWIST), 0.6 * maxf(0.0, absf(q[4]) - FOREARM_TWIST),
		0.6 * maxf(0.0, absf(q[5]) - WRIST_PALM), 0.6 * maxf(0.0, absf(q[6]) - WRIST_BEND),
		0.02 * tw, 0.02 * q[4], 0.04 * q[5], 0.04 * q[6]])
	for p in _elbow_to_wrist(figure, s, arm[0]):
		r.push_back(3.0 * maxf(0.0, torso_depth(ctx["boxes"], p, 0.3)))
		r.push_back(3.0 * maxf(0.0, _head_depth(ctx, p, 0.3)))
	return r


## What the search makes small: the one arm's terms (pointed), the main arm's terms (x: its seven angles, then how far the item is drawn in), or the
## other arm's (its seven angles, then where its palm is along the item from the second grip).
static func _aim_terms(ctx: Dictionary, x: PackedFloat64Array) -> PackedFloat64Array:
	var s := String(ctx["side"])
	var q := x.slice(0, 7)
	var arm := _aim_arm(ctx, s, q)
	var held := _aim_hand(ctx, s, arm)
	var r := PackedFloat64Array()
	if ctx["stage"] == "one":                            # an item aimed in one hand (pointed): its height and its line
		var off := rotation_degrees(Vec64.matmul(Vec64.transpose(ctx["a_it"]), Vec64.matmul(held[1], ctx["in_hand"])))
		r = PackedFloat64Array([1.5 * off[0], 1.5 * off[1], 1.5 * off[2], 3.0 * (held[0][2] - float(ctx["high"])),
			3.0 * (_dot(Vec64.sub(held[0], ctx["middle"]), ctx["in"]) + POINT_IN), POINT_STRAIGHT * (q[3] - AIM_ELBOW)])
		r.append_array(_aim_limits(ctx, s, q, arm))
		return r
	if ctx["stage"] == "main":
		var placed := _item_at(ctx, x[7])
		var miss := Vec64.sub(held[0], Vec64.add(Vec64.apply(placed[0], ctx["grip"]), placed[1]))
		var off := rotation_degrees(Vec64.matmul(Vec64.transpose(placed[0]), Vec64.matmul(held[1], ctx["in_hand"])))
		r = PackedFloat64Array([60.0 * miss[0], 60.0 * miss[1], 60.0 * miss[2], 1.5 * off[0], 1.5 * off[1], 1.5 * off[2]])
		r.append_array(_aim_limits(ctx, s, q, arm))
		r.push_back(AIM_DRAW * x[7])
		r.push_back(5.0 * maxf(0.0, -x[7]))
		return r
	var goal := Vec64.add(Vec64.apply(ctx["item_turn"], Vec64.add(ctx["second"], Vec64.v(0.0, 0.0, x[7]))), ctx["item_at"])
	var miss := Vec64.sub(held[0], goal)
	var ahead := Vec64.sub(Vec64.apply(held[1], _column(hand_frame(s), 2)), Vec64.mul(ctx["line"], float(ctx["toward"])))
	r = PackedFloat64Array([20.0 * miss[0], 20.0 * miss[1], 20.0 * miss[2], 10.0 * ahead[0], 10.0 * ahead[1], 10.0 * ahead[2],
		0.3 * x[7], 5.0 * maxf(0.0, absf(x[7]) - AIM_SLIDE)])
	r.append_array(_aim_limits(ctx, s, q, arm))
	return r


## The damped least-squares search (lowpoly/held.py least) from x, for the x at which the squares of terms(ctx, x) add
## up to the least: [what they add up to, where it ended].
static func _least(terms: Callable, ctx: Dictionary, x: PackedFloat64Array) -> Array:
	var n := x.size()
	var lam := 1e-2
	var r: PackedFloat64Array = terms.call(ctx, x)
	var cost := _dot(r, r)
	for _i in REACH_STEPS:
		var cols: Array = []
		for k in n:
			var xk := x.duplicate()
			xk[k] += 1e-3
			var rk: PackedFloat64Array = terms.call(ctx, xk)
			var col := PackedFloat64Array()
			col.resize(r.size())
			for j in r.size():
				col[j] = (rk[j] - r[j]) / 1e-3
			cols.append(col)
		var jtj := PackedFloat64Array()
		jtj.resize(n * n)
		var jtr := PackedFloat64Array()
		jtr.resize(n)
		for a in n:
			jtr[a] = -_dot(cols[a], r)
			for b in n:
				jtj[n * a + b] = _dot(cols[a], cols[b]) + (lam if a == b else 0.0)
		var step := solve4(jtj, jtr)
		var x_try := x.duplicate()
		for k in n:
			x_try[k] += step[k]
		var r_try: PackedFloat64Array = terms.call(ctx, x_try)
		var cost_try := _dot(r_try, r_try)
		if cost_try < cost:
			x = x_try
			r = r_try
			cost = cost_try
			lam *= 0.5
		else:
			lam *= 4.0
		if sqrt(_dot(step, step)) < 1e-6:
			break
	return [cost, x]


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
## a glove meets a bare forearm) and the fist is drawn in their color (skin, or a glove's), riding the hand as a held
## item does: the block and the thumb, each a closed piece whose polygons share their corners (smooth shading rounds
## them), and a lid over the wrist inside the block (on corners of its own; lid: true), so that nothing shows
## through, whatever the block misses. The block's top face, up inside the wrist, and the lid follow the wrist as the
## hand's top ring of corners does (fist_shares), so that a hand turned at the wrist bends there as an open one does. A hidden polygon is a hidden copy (a figure copy shares its polygons with the figure:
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
		hidden["closed"] = true                      # the wrist is shaded as over an open hand (LowpolyRig._arrays_of)
		figure.polygons[i] = hidden
	figure.fists.append(side)

	var mirrored := side == RegionMap.SIDE_LEFT
	var part := "hand_" + side
	var at_wrist: Dictionary = (figure.weights[ring[0]] as Dictionary).duplicate()
	var add := func(corners: PackedInt32Array) -> void:
		if mirrored:
			corners.reverse()
		figure.polygons.append({"corners": corners, "color": first["color"], "region": first["region"], "part": part,
			"piece": FIST_PIECE, "hidden": false, "by": first["by"], "at": side})
	var solids := fist_solids(wrist, x_end)
	for s in solids.size():
		var solid: Array = solids[s]
		var made := PackedInt32Array()
		var x_top := INF
		for q in solid[0]:
			x_top = minf(x_top, float(q[0]))
		for q in solid[0]:
			var up_in_wrist := s == 0 and float(q[0]) <= x_top + 1e-9
			made.push_back(figure.add_point(Vec64.add(Vec64.apply(frame, q), at),
				at_wrist.duplicate() if up_in_wrist else {part: 1.0}))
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


# --------------------------------------------------------------------------------- hands on an object's grips ---

## A person at an object's spot with their hands on it (a gunner: MountedGun; SPEC.md section 7.10, "Hands"). The object
## says where each palm goes and which way the thumbs point, for each of a few places the gun is tilted to; the arms are
## found for each, one after the other from the first, each starting from the one before it, so that Godot can blend from
## one to the next. Who stands takes a step nearer where an arm is too short. As lowpoly/held.py gripped.
const GRIP_REACH := 0.95         ## a shoulder is at most this share of the arm's full length from its grip
const GRIP_ELBOW := 15.0         ## degrees the elbow is bent at least
const GRIP_CLEAR := 0.5          ## units the arm keeps from the torso
const GRIP_TURN := 2.0           ## what a fist not quite along its handle costs: a wrist gives before the feet do
const GRIP_LOOK := 0.6           ## the head goes up and down this share of the way the object points
const GRIP_NEAR := 0.1           ## units a palm may be from its grip; while it is more, who stands steps
const GRIP_STEP := 0.5           ## this much nearer (units)
const GRIP_STEPS := 8            ## and at most this many times
const GRIP_SEEDS := [[30.0, 15.0, 0.0, 90.0, 0.0, 0.0, 0.0], [50.0, 25.0, 30.0, 60.0, 0.0, 0.0, 0.0],
	[70.0, 20.0, -30.0, 40.0, 0.0, 0.0, 0.0]]


## How far ahead (units, toward -y) a standing figure steps so that a shoulder is within reach of its grip.
static func grip_step(figure: LowpolyFigure, side: String, goal: PackedFloat64Array) -> float:
	var sh: PackedFloat64Array = figure.parts["upper_arm_" + side]["pivot64"]
	var el: PackedFloat64Array = figure.parts["forearm_" + side]["pivot64"]
	var full := GRIP_REACH * (Vec64.norm(Vec64.sub(el, sh)) + Vec64.norm(Vec64.sub(palm(figure, side), el)))
	var d := Vec64.sub(goal, sh)
	return maxf(0.0, -d[1] - sqrt(maxf(0.0, full * full - d[0] * d[0] - d[2] * d[2])))


## places: for each place of the object, the first the one to start from, {"R": [where the palm goes, the thumb's way],
## "L": the same (Vec64), "up": degrees it points up}, as the figure standing at the spot sees them, in its own units;
## chest: [A, t] of its chest in the pose it sits in ([]: standing); steps: whether it may step nearer. For each place
##   "pose": {part: Vector3}: both arms, the chest (standing: held still) and the head;
##   "step": how far ahead it has stepped (units);
##   "miss": how far (units) the worse palm is from its grip.
## Kept, as the other holds are.
static func gripped(figure: LowpolyFigure, places: Array, chest: Array = [], steps: bool = true) -> Array:
	var key := _grip_key(figure, places, chest)
	var kept := _kept(_reach_cache, key)
	if kept.is_empty():
		kept = {"all": _gripped(figure, places, chest, steps)}
		_keep(_reach_cache, key, kept)
	return kept["all"]


static func is_gripped(figure: LowpolyFigure, places: Array, chest: Array = []) -> bool:
	return _has(_reach_cache, _grip_key(figure, places, chest))


static func _grip_key(figure: LowpolyFigure, places: Array, chest: Array) -> String:
	return "grips|%s|%s|%s|%s|%s" % [figure.body_id, palm(figure, "L"), palm(figure, "R"), places, chest]


static func _gripped(figure: LowpolyFigure, places: Array, chest: Array, steps: bool) -> Array:
	var a: PackedFloat64Array = Vec64.transpose(chest[0]) if not chest.is_empty() else Vec64.identity()
	var t: PackedFloat64Array = chest[1] if not chest.is_empty() else Vec64.v(0.0, 0.0, 0.0)
	var ahead := Vec64.apply(a, Vec64.v(0.0, -1.0, 0.0))
	var palms := {"L": palm(figure, "L"), "R": palm(figure, "R")}
	var ctx := {}
	for s: String in ["R", "L"]:
		ctx[s] = {"figure": figure, "side": s, "flip": 1.0 if s == "R" else -1.0, "palms": palms, "boxes": figure.torso,
			"elbow": GRIP_ELBOW, "clear": GRIP_CLEAR, "turn": GRIP_TURN}
	var out: Array = []
	var before := {}
	var last := {}
	for place: Dictionary in places:
		var goals := {}
		var step := 0.0
		for s: String in ["R", "L"]:
			goals[s] = Vec64.apply(a, Vec64.sub(place[s][0], t))
			ctx[s]["way"] = Vec64.apply(a, place[s][1])
			if steps:
				step = maxf(step, grip_step(figure, s, goals[s]))
		var found := {}
		var miss := 0.0
		for _i in GRIP_STEPS + 1:
			miss = 0.0
			var same: bool = not last.is_empty() and place["R"] == last["R"] and place["L"] == last["L"]
			for s: String in ["R", "L"]:
				ctx[s]["goal"] = Vec64.sub(goals[s], Vec64.mul(ahead, step))
				found[s] = before[s] if same else _grip_arm(ctx[s], before.get(s, PackedFloat64Array()))
				miss = maxf(miss, Vec64.norm(Vec64.sub(_aim_hand(ctx[s], s, _aim_arm(ctx[s], s, found[s]))[0], ctx[s]["goal"])))
			if miss <= GRIP_NEAR or not steps:
				break
			step += GRIP_STEP
		before = found
		last = place
		var pose := {"head": Vector3(GRIP_LOOK * float(place["up"]), 0.0, 0.0)}
		if chest.is_empty():
			pose["chest"] = Vector3.ZERO
		for s: String in ["R", "L"]:
			pose.merge(_arm_pose(ctx[s], s, found[s]))
		out.append({"pose": pose, "step": step, "miss": miss})
	return out


## The arm for one grip: from the place before, or with none the best of the starts.
static func _grip_arm(ctx: Dictionary, before: PackedFloat64Array) -> PackedFloat64Array:
	if not before.is_empty():
		return _least(_hold_terms, ctx, before)[1]
	var cost := INF
	var q := PackedFloat64Array()
	for start: Array in GRIP_SEEDS:
		var found := _least(_hold_terms, ctx, PackedFloat64Array(start))
		if float(found[0]) < cost - 1e-9:
			cost = float(found[0])
			q = found[1]
	return q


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
## pauldrons, a lowered hood), not hair (a ponytail, a beard).
const CARRY_NOT_CLEAR_OF: Array[String] = ["shape:ponytail", "shape:beard", "shape:bun", "shape:horns", "shape:hair"]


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
	_hang(figure, item, colors, part, placed[0], placed[1], mirrored, spot)
	if figure.hung_only:
		return
	for q in polygons(item, colors):
		var flat: PackedFloat64Array = q["pts"]
		var corners := PackedInt32Array()
		for k in flat.size() / 3:
			corners.push_back(figure.add_point(Vec64.add(Vec64.apply(placed[0], Vec64.at(flat, k)), placed[1]), {part: 1.0}))
		if mirrored:
			corners.reverse()
		figure.polygons.append({"corners": corners, "color": q["color"], "region": "", "part": part,
			"piece": CARRY_PIECE, "hidden": false, "by": item.id, "at": spot})
