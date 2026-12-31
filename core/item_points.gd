@tool
class_name ItemPoints
extends RefCounted

## The points of a held item that the game asks for by name (SPEC.md section 7.5, "Muzzle and exhaust"): where a shot
## leaves a gun, and where its smoke does. GarmentItem.points is {kind: point}, with only the kinds it has; a point is
##   place   [x, y, z], in the item's own units
##   way     which way it goes out, one of WAYS: along one of the item's own three axes
##   both    (an exhaust only) out the other side too: a second one across the grip from the first
##
## They are dragged by hand on the Grip page. In the game each is a Marker3D on the item (LowpolyRig.points_of), and
## GameCharacter.points_of gives them. The flash and the smoke are the game's.

const MUZZLE := "muzzle"
const EXHAUST := "exhaust"
const KINDS: Array[String] = [MUZZLE, EXHAUST]
const LABELS: Array[String] = ["Muzzle", "Exhaust"]
const WAYS: Array[String] = ["+x", "-x", "+y", "-y", "+z", "-z"]


## Points as the file keeps them, whatever was read: only the two kinds, each with a place and a way.
static func clean(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for kind in KINDS:
			var p: Variant = (raw as Dictionary).get(kind)
			if not (p is Dictionary):
				continue
			var way: Variant = p.get("way")
			out[kind] = {"place": HeldItemShape._numbers(p.get("place"), [0.0, 0.0, 0.0]),
				"way": String(way) if way is String and String(way) in WAYS else "+z"}
			if kind == EXHAUST and p.get("both") is bool and bool(p["both"]):
				out[kind]["both"] = true
	return out


static func place_of(point: Dictionary) -> Vector3:
	var p: Array = point["place"]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


## Which way a point faces, a step of 1 along one of the item's axes.
static func way_of(point: Dictionary) -> Vector3:
	return step(String(point["way"]))


static func step(way: String) -> Vector3:
	var out := Vector3.ZERO
	out["xyz".find(way[1])] = 1.0 if way[0] == "+" else -1.0
	return out


## Every place a kind of point is at on an item, the two sides of a double one: Array of [place, way], or [].
static func all_of(it: GarmentItem, kind: String) -> Array:
	if not it.points.has(kind):
		return []
	var point: Dictionary = it.points[kind]
	var at := place_of(point)
	var way := way_of(point)
	var out := [[at, way]]
	if bool(point.get("both", false)):
		var k := way.abs().max_axis_index()
		at[k] = 2.0 * float(it.grip["position"][k]) - at[k]
		out.append([at, -way])
	return out


## Where a new point goes: a muzzle at the middle of the item's top end, an exhaust at its bottom end, each facing out
## (HeldItemShape.long_way: a gun's barrel is its top).
static func start(it: GarmentItem, kind: String) -> Dictionary:
	var long := HeldItemShape.long_way(it)
	var k := int(long[0])
	var s := float(long[1]) * (1.0 if kind == MUZZLE else -1.0)
	var corners: Array[Vector3] = []
	var end := -INF
	for q in HeldItemShape.polygons(it, {}):
		var flat: PackedFloat64Array = q["pts"]
		for i in range(0, flat.size(), 3):
			corners.append(Vector3(flat[i], flat[i + 1], flat[i + 2]))
			end = maxf(end, s * corners[-1][k])
	if corners.is_empty():
		return {"place": [0.0, 0.0, 0.0], "way": "+z" if s > 0.0 else "-z"}
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for c in corners:
		if s * c[k] > end - 0.1:
			lo = lo.min(c)
			hi = hi.max(c)
	var at := 0.5 * (lo + hi)
	return {"place": [snappedf(at.x, 0.05), snappedf(at.y, 0.05), snappedf(at.z, 0.05)], "way": ("+" if s > 0.0 else "-") + "xyz"[k]}
