class_name MirrorCuts
extends RefCounted
## Symmetric cuts (owner, 2026-12: "Do what needs to be done to fix symmetry").
##
## A polygon of more than three corners is drawn as a fan of triangles from its first corner (LowpolyRig), so where it
## is not flat its first corner decides its shape: a ridge one way, a valley the other. Pieces are built on the
## figure's left (x > CX) and mirrored by reversing their corners, which moves the first corner, so the right side
## was cut the other way and the figure was lopsided by up to a few millimeters. Each polygon on the right that has a
## mirror twin on the left (the same kind and number of corners, every corner the mirror of one of the twin's) is
## started at the mirror of its twin's first corner. Turning the corners round keeps the polygon's facing. The left
## side is kept as it was; a polygon on the middle, a triangle, or one with no twin (an item worn on one side) is left
## alone. lowpoly/symmetry.py holds the same rule; the head and body files are made this way (lowpoly/body.py
## mirror_cuts).

const CX := 12.0
## how close a corner must be to the mirror of its twin's, in the files' units (24 to the meter)
const TOLERANCE := 1e-4
## the grid the twins are looked up in: a polygon's middle, in cells this wide
const CELL := 0.01


## For each polygon (an Array of corners, each a PackedFloat64Array x, y, z) and its kind (only polygons of one kind
## twin): how many corners its start moves by, 0 for most. The first twin, by order, if there are several.
static func shifts(polys: Array, kinds: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(polys.size())
	out.fill(0)
	var middles: Array = []
	var grid := {}
	for i in polys.size():
		var pts: Array = polys[i]
		var m := _middle(pts)
		middles.append(m)
		if pts.size() >= 4 and m[0] > CX + 1e-6:
			var key := _cell(m)
			if not grid.has(key):
				grid[key] = []
			(grid[key] as Array).append(i)
	if grid.is_empty():
		return out
	for i in polys.size():
		var pts: Array = polys[i]
		var m: PackedFloat64Array = middles[i]
		if pts.size() < 4 or m[0] >= CX - 1e-6:
			continue
		var mm := Vec64.v(2.0 * CX - m[0], m[1], m[2])
		var c := _cell(mm)
		var twin := -1
		var shift := 0
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for j in grid.get(Vector3i(c.x + dx, c.y + dy, c.z + dz), []):
						if twin >= 0 and j > twin:
							continue
						if kinds[j] != kinds[i] or (polys[j] as Array).size() != pts.size():
							continue
						if Vec64.norm(Vec64.sub(middles[j], mm)) >= TOLERANCE:
							continue
						var s := _start(pts, polys[j])
						if s >= 0:
							twin = j
							shift = s
		out[i] = shift
	return out


## The figure's polygons from `start` on, each on the right started where its mirror twin on the left starts. Kinds:
## piece (an arm's or foot's without its side: arm_L twins arm_R), the item that made it, and whether it is hidden.
static func figure(f: LowpolyFigure, start: int = 0) -> void:
	var polys: Array = []
	var kinds: Array = []
	for i in range(start, f.polygons.size()):
		var p: Dictionary = f.polygons[i]
		var corners: PackedInt32Array = p["corners"]
		var pts: Array = []
		if corners.size() >= 4:
			for k in corners:
				pts.append(f.point64(k))
		polys.append(pts)
		var piece := String(p.get("piece", ""))
		if piece.ends_with("_L") or piece.ends_with("_R"):
			piece = piece.left(-2)
		kinds.append("%s|%s|%s" % [piece, p.get("by", ""), bool(p.get("hidden", false))])
	var s := shifts(polys, kinds)
	for i in s.size():
		if s[i] != 0:
			var p: Dictionary = f.polygons[start + i]
			p["corners"] = turned(p["corners"], s[i])
			if p.has("uv"):                      # a corner's place in a picture goes round with it
				p["uv"] = turned(p["uv"], s[i])


## Pieces ([[corners, role], ...], corners an Array of PackedFloat64Array), each on the right started where its
## mirror twin on the left starts; kinds are the roles.
static func pieces(made: Array) -> Array:
	var polys: Array = []
	var kinds: Array = []
	for piece in made:
		polys.append(piece[0])
		kinds.append(String(piece[1]))
	var s := shifts(polys, kinds)
	for i in s.size():
		if s[i] != 0:
			made[i] = [turned(made[i][0], s[i]), made[i][1]]
	return made


## The same for pieces whose corners are flat (x, y, z of each in turn): hanging cloth laid standing
## (LowpolyCloth.lay).
static func flat_pieces(made: Array) -> Array:
	var polys: Array = []
	var kinds: Array = []
	for piece in made:
		var flat: PackedFloat64Array = piece[0]
		var pts: Array = []
		for i in flat.size() / 3:
			pts.append(Vec64.at(flat, i))
		polys.append(pts)
		kinds.append(String(piece[1]))
	var s := shifts(polys, kinds)
	for i in s.size():
		if s[i] != 0:
			var flat: PackedFloat64Array = made[i][0]
			made[i] = [flat.slice(3 * s[i]) + flat.slice(0, 3 * s[i]), made[i][1]]
	return made


## The same for pieces whose corners are numbers into flat points: hanging cloth bound standing (LowpolyCloth.bind).
static func numbered(made: Array, points: PackedFloat64Array) -> Array:
	var polys: Array = []
	var kinds: Array = []
	for piece in made:
		var pts: Array = []
		for k in (piece[0] as PackedInt32Array):
			pts.append(Vec64.at(points, k))
		polys.append(pts)
		kinds.append(String(piece[1]))
	var s := shifts(polys, kinds)
	for i in s.size():
		if s[i] != 0:
			made[i] = [turned(made[i][0], s[i]), made[i][1]]
	return made


## A list started `s` along: its corner s first.
static func turned(a: Variant, s: int) -> Variant:
	if a is PackedInt32Array:
		var p: PackedInt32Array = a
		return p.slice(s) + p.slice(0, s)
	if a is PackedVector2Array:
		var v: PackedVector2Array = a
		return v.slice(s) + v.slice(0, s)
	var l: Array = a
	return l.slice(s) + l.slice(0, s)


## Where a polygon starts to mirror its twin: the corner at the mirror of the twin's first, with every corner after
## it the mirror of the twin's before; -1 if they do not mirror.
static func _start(pts: Array, twin: Array) -> int:
	var n := pts.size()
	for s in n:
		var ok := true
		for k in n:
			var t: PackedFloat64Array = twin[(n - k) % n]
			if Vec64.norm(Vec64.sub(pts[(s + k) % n], Vec64.v(2.0 * CX - t[0], t[1], t[2]))) >= TOLERANCE:
				ok = false
				break
		if ok:
			return s
	return -1


static func _middle(pts: Array) -> PackedFloat64Array:
	var m := Vec64.v(0.0, 0.0, 0.0)
	if pts.is_empty():
		return m
	for q in pts:
		m = Vec64.add(m, q)
	return Vec64.div(m, float(pts.size()))


static func _cell(m: PackedFloat64Array) -> Vector3i:
	return Vector3i(floori(m[0] / CELL), floori(m[1] / CELL), floori(m[2] / CELL))
