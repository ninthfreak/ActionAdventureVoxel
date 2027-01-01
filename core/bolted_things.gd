@tool
class_name BoltedThings
extends RefCounted

## Things from the Objects tab bolted on a vehicle (GarmentItem.bolted; SPEC.md section 7.17): guns, drums, whatever there is. Each is
## linked, not copied, as an engine is, and stands on one of the vehicle's surfaces (VehicleShape makes them, GarmentItem.surfaces): the
## hood, the roof, or the back (a bed's floor, a closed back's lid). The file keeps how far it is across, and back from the surface's front,
## so that it goes along when the body gets another shape; what would then be off the surface is kept on it. One with no object in it is an
## empty place, for the game to put something on (BoltedOn).

const HOOD := "hood"
const ROOF := "roof"
const BACK := "back"
const SURFACES: Array[String] = [HOOD, ROOF, BACK]
const PLACE_NAME := "Bolted"
const FOOT := 0.3                       ## meters: what is lower than this is what a thing stands on
const CREW := 0.17                      ## and somebody standing at it takes this much each way
const MOST := 12                        ## on one vehicle
const SPAN := 8.0


## One as the file keeps it, whatever was read: the object ("": none), in which of its palettes ("": its first), what it is on,
## where ([to the vehicle's right, back from the surface's front], meters), and which way its front is (degrees: 0 the vehicle's, 90 its left).
static func clean(raw: Dictionary) -> Dictionary:
	var on := _word(raw.get("on"))
	var at: Array = raw["at"] if raw.get("at") is Array and (raw["at"] as Array).size() == 2 else [0.0, 0.0]
	return {"object": _word(raw.get("object")), "palette": _word(raw.get("palette")), "on": on if on in SURFACES else ROOF,
		"at": at.map(func(n: Variant) -> float: return snappedf(clampf(ObjectShape._number(n, 0.0), -SPAN, SPAN), 0.01)),
		"facing": ObjectShape.wrap_facing(snappedf(ObjectShape._number(raw.get("facing"), 0.0), 90.0))}


static func clean_all(raw: Variant) -> Array:
	return (raw as Array).filter(func(one: Variant) -> bool: return one is Dictionary).slice(0, MOST).map(clean) if raw is Array else []


static func _word(raw: Variant) -> String:
	return raw if raw is String else ""


## A vehicle's surface by name: {"on", "line": its middle from front to back (Vector2(z, y), Godot's meters), "half": its width's half,
## "walls": whether it has sides}. {} if it has none: a tiny car has no room for a trunk's lid.
static func surface(car: GarmentItem, on: String) -> Dictionary:
	for one: Dictionary in car.surfaces:
		if one["on"] == on:
			return one
	return {}


## The one a thing is on now: its own, or the roof, which there always is.
static func surface_of(car: GarmentItem, one: Dictionary) -> Dictionary:
	var own := surface(car, one["on"])
	return own if not own.is_empty() else surface(car, ROOF)


## How much floor a thing takes, with whoever stands at it (a gunner), about its origin: Rect2 over (x, z) in Godot's meters, its front at -z. No size, for none.
static func foot_of(it: GarmentItem) -> Rect2:
	var out := Rect2()
	var any := false
	for part: Dictionary in it.parts if it != null else []:
		for flat: PackedFloat64Array in HeldItemShape.part_polygons(part):
			for k in range(0, flat.size(), 3):
				if flat[k + 2] * FigureAxes.UNIT < FOOT:
					var at := Vector2(-flat[k], flat[k + 1]) * FigureAxes.UNIT
					out = out.expand(at) if any else Rect2(at, Vector2.ZERO)
					any = true
	for spot: Dictionary in it.spots if any else []:
		if spot["kind"] == ObjectShape.STAND:
			var at := Vector2(-float(spot["place"][0]), float(spot["place"][1])) * FigureAxes.UNIT
			out = out.merge(Rect2(at - Vector2.ONE * CREW, Vector2.ONE * 2.0 * CREW))
	return out


## The same, turned as the thing is.
static func turned(foot: Rect2, facing: float) -> Rect2:
	var out := Rect2()
	for i in 4:
		var at := foot.position + foot.size * Vector2(i & 1, i >> 1)
		var to := Basis(Vector3.UP, deg_to_rad(facing)) * Vector3(at.x, 0, at.y)
		out = out.expand(Vector2(to.x, to.z)) if i > 0 else Rect2(Vector2(to.x, to.z), Vector2.ZERO)
	return out


## Where it stands on its surface, (x, z) in the vehicle's meters: where it was put, or as near as the surface lets it. In a bed all
## of its foot stays between the sides, if it goes in.
static func stands(car: GarmentItem, one: Dictionary, foot: Rect2) -> Vector2:
	var on := surface_of(car, one)
	var line: PackedVector2Array = on["line"]
	return within(on, Vector2(one["at"][0], line[0].x + float(one["at"][1])), turned(foot, one["facing"]))


static func within(on: Dictionary, at: Vector2, foot: Rect2) -> Vector2:
	var line: PackedVector2Array = on["line"]
	var room := Rect2(-on["half"], line[0].x, 2.0 * on["half"], line[-1].x - line[0].x)
	for k in 2:
		var low := room.position[k]
		var high := room.end[k]
		if on["walls"] and foot.size[k] <= room.size[k]:
			low -= foot.position[k]
			high -= foot.end[k]
		at[k] = clampf(at[k], low, high)
	return at


## Where that is in the vehicle, on its surface, which it leans with.
static func frame_of(car: GarmentItem, one: Dictionary, foot: Rect2) -> Transform3D:
	var at := stands(car, one, foot)
	var up := height(surface_of(car, one), at.y)
	return Transform3D(Basis(Vector3.RIGHT, -atan(up.y)) * Basis(Vector3.UP, deg_to_rad(float(one["facing"]))), Vector3(at.x, up.x, at.y))


## A surface's height at a place along it, and how much it rises to the back there.
static func height(on: Dictionary, z: float) -> Vector2:
	var line: PackedVector2Array = on["line"]
	var i := 1
	while i < line.size() - 1 and z > line[i].x:
		i += 1
	var slope := (line[i].y - line[i - 1].y) / maxf(line[i].x - line[i - 1].x, 1e-6)
	return Vector2(line[i - 1].y + slope * (z - line[i - 1].x), slope)


## How far its foot goes over each edge of what it is on, in meters: {"front", "back", "left", "right"}, those that do.
static func over(car: GarmentItem, one: Dictionary, foot: Rect2) -> Dictionary:
	var on := surface_of(car, one)
	var line: PackedVector2Array = on["line"]
	var at := stands(car, one, foot)
	var mine := turned(foot, one["facing"])
	var by := {"front": line[0].x - at.y - mine.position.y, "back": at.y + mine.end.y - line[-1].x,
		"left": -float(on["half"]) - at.x - mine.position.x, "right": at.x + mine.end.x - float(on["half"])}
	for side: String in by.keys():
		if by[side] < 0.015:
			by.erase(side)
	return by


## Each one's node's name, in their order: "Bolted", "Bolted 2", ...
static func place_name(i: int) -> String:
	return PLACE_NAME if i == 0 else "%s %d" % [PLACE_NAME, i + 1]


## The nodes for a body's scene, from the point it sits on the frame by, and what the .json says of each. A thing's own shape
## says how it stands in a bed: `game` has the objects.
static func nodes(car: GarmentItem, game: GameFile) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var down := Vector3(0, VehicleShape.rail_of(car.vehicle), 0)
	for i in car.bolted.size():
		var node := Node3D.new()
		node.name = place_name(i)
		node.transform = frame_of(car, car.bolted[i], foot_of(_object(car.bolted[i], game)))
		node.position -= down
		out.append(node)
	return out


static func facts_of(car: GarmentItem) -> Array:
	var out := []
	for i in car.bolted.size():
		var one: Dictionary = car.bolted[i]
		out.append({"name": place_name(i), "on": surface_of(car, one)["on"], "comes_with": ObjectGlb.base_name(String(one["object"])), "palette": one["palette"]})
	return out


static func _object(one: Dictionary, game: GameFile) -> GarmentItem:
	return game.item(String(one["object"])) if game != null else null
