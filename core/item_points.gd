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
##
## An object has any number of them, its outlets (GarmentItem.outlets; SPEC.md section 7.10, "Muzzles"), in the order they
## fire: each {"kind", "on" (the piece it moves with, "" the body), "place" [x, y, z] in the figure's units, "way"}. The
## muzzles of a gun with more than one barrel lean in by themselves to meet GarmentItem.meets meters ahead (0: they go
## straight on). A "hose" is where a hose goes on, for the air a gun fires by. They are dragged on the Objects tab's Gun page; in the .glb each is an empty node facing out (its
## -z), named by outlet_names, and MountedGun gives them to the game.

const MUZZLE := "muzzle"
const EXHAUST := "exhaust"
const HOSE := "hose"                   ## an object's only: where a hose goes on (AirHose)
const SHAFT := "shaft"                 ## an engine's only: the end of its shaft, which it is mounted by (EngineShape)
const KINDS: Array[String] = [MUZZLE, EXHAUST]
const OUTLET_KINDS: Array[String] = [MUZZLE, EXHAUST, HOSE, SHAFT]
const OUTLET_LABELS: Array[String] = ["Muzzle", "Exhaust", "Hose", "Shaft"]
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


# --------------------------------------------------------------------------------------- an object's outlets ---

const MOST_MEETS := 1000.0            ## meters


## An outlet as the file keeps it, whatever was read.
static func clean_outlet(raw: Dictionary) -> Dictionary:
	var kind := String(raw.get("kind", MUZZLE))
	var way: Variant = raw.get("way")
	return {"kind": kind if kind in OUTLET_KINDS else MUZZLE, "on": String(raw.get("on", "")),
		"place": HeldItemShape._numbers(raw.get("place"), [0.0, 0.0, 0.0]),
		"way": String(way) if way is String and String(way) in WAYS else "-y"}


## Each outlet's node's name, in their order: "Muzzle", "Muzzle 2", "Exhaust" ..., none of them a piece's or a spot's.
static func outlet_names(it: GarmentItem) -> Array[String]:
	var out: Array[String] = []
	for outlet in it.outlets:
		var base := OUTLET_LABELS[OUTLET_KINDS.find(String(outlet["kind"]))]
		var name := base
		var n := 2
		while out.has(name) or ObjectShape.piece_index(it, name) >= 0 or ObjectShape.spot_index(it, name) >= 0:
			name = "%s %d" % [base, n]
			n += 1
		out.append(name)
	return out


## Which way an outlet goes out, in the figure's units, its pieces at rest: along its axis; and a muzzle, of more than one
## that go the same way, toward the point `meets` meters ahead of the middle of them.
static func outlet_way(it: GarmentItem, i: int) -> Vector3:
	var outlet: Dictionary = it.outlets[i]
	var ahead := way_of(outlet)
	if String(outlet["kind"]) != MUZZLE or it.meets <= 0.0:
		return ahead
	var middle := Vector3.ZERO
	var count := 0
	for other in it.outlets:
		if String(other["kind"]) == MUZZLE and String(other["way"]) == String(outlet["way"]):
			middle += place_of(other)
			count += 1
	return (middle / count + ahead * it.meets / FigureAxes.UNIT - place_of(outlet)).normalized()


## A new outlet: half way up the object's front, on its body.
static func new_outlet(it: GarmentItem, kind: String) -> Dictionary:
	var room := ObjectShape.space(it)
	return clean_outlet({"kind": kind, "place": [0.0, (room[0] as Vector3).y, 0.5 * (room[1] as Vector3).z],
		"way": "+z" if kind == EXHAUST else "-y"})
