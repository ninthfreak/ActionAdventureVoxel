@tool
class_name VehicleShape
extends RefCounted

## Vehicles (owner, 2026-12-31; SPEC.md section 7.17): a body on a frame, made from a few values and one side outline
## (GarmentItem.vehicle), as an engine is made from its values (EngineShape). An object that is one has its parts, wheels, seats,
## exhausts and engine mount made here; its file holds only the values. No Python twin: it makes no character shape.
##
## The FRAME sets how far apart the axles are, how wide it is and the biggest engine it takes. A body is made from the frame's top,
## wherever the wheels and the ride put that, so it goes on another frame of that size if its arches clear the wheels there and its
## hood is over the engine (RoadVehicle.fits). The wheels are plain pressed steel, five sizes for every frame.
##
## The OUTLINE is eight points in the side view, in meters: how far back of the front axle, and how high over the frame. The rule
## gives it its width, cuts the wheel arches, sets the cabin on top and the seats in it. What the points must keep to (room for
## the heads, the wheels under the hood) is `settled`: a point too low is put up, and the file keeps where the person had it.
##
## Made in meters: x across, y up, s back from the front axle; `_face` turns them into an item's units and axes.

const FRAMES: Array[String] = ["tiny", "small", "medium", "large"]
const FRAME_LABELS: Array[String] = ["Tiny", "Small", "Medium", "Large"]
## Meters: between the axles, half the body's width, from the middle to each rail; the biggest engine; the wheels it takes, cm; kg.
const FRAME := {
	"tiny": {"base": 2.0, "half": 0.94, "rails": 0.38, "engine": "medium", "wheels": [60, 70], "kg": 300.0},
	"small": {"base": 2.5, "half": 0.95, "rails": 0.42, "engine": "medium", "wheels": [60, 70, 80, 92], "kg": 550.0},
	"medium": {"base": 2.8, "half": 1.05, "rails": 0.45, "engine": "medium", "wheels": [70, 80, 92], "kg": 650.0},
	"large": {"base": 3.9, "half": 1.22, "rails": 0.5, "engine": "large", "wheels": [80, 92, 104], "kg": 1400.0},
}
const WHEELS: Array[int] = [60, 70, 80, 92, 104]          ## across, cm
const TIRES: Array[String] = ["road", "wide", "knobby", "wide knobby"]
## How far the frame is over the middle of the wheels, and how far the springs let a wheel go, in meters.
const RIDE := {"low": -0.03, "usual": 0.1, "high": 0.4}
const TRAVEL := {"low": 0.1, "usual": 0.16, "high": 0.24}
const BODY_KG := 60.0                                       ## a square meter of plastic body, seats and glass and all
const CHOICES := {"frame": FRAMES, "ride": ["low", "usual", "high"], "front_tires": TIRES, "rear_tires": TIRES,
	"back": ["closed", "bed", "flatbed"], "hood": ["shut", "scoop", "open"], "sides": ["plain", "hips"], "arches": ["body", "flared"],
	"bumpers": ["slim", "heavy"], "face": ["slot", "bars", "wide"], "stripe": ["none", "band", "low", "hood"],
	"exhaust": ["back", "sides", "stack"], "extra": ["none", "roll bar", "spoiler"], "hitch": ["none", "ball"]}
const POINTS: Array[String] = ["nose", "hood", "cowl", "roof_front", "roof_back", "deck", "tail", "sill"]
const HEAD := 1.38                      ## a sitting person's head over the seat, and a little air
const LOW_HEAD := 1.32                  ## the same, leaning back
const LEAN := 17.0                      ## how far a low seat leans back, in degrees
const FLOOR := 0.04                     ## the floor over the middle of the frame
const DEEP := 0.42                      ## how far in a wheel arch goes
const MADE: Array[String] = ["parts", "pieces", "clips", "outlets", "spots", "blocks_size", "surfaces"]
const OF_FRAME := "frame"               ## a part's "of": what it is written with
const OF_BODY := "body"
const WHEEL_NAMES: Array[String] = ["Wheel front left", "Wheel front right", "Wheel rear left", "Wheel rear right"]
## The steering wheel for the lowest seat and for the highest: how far its face points up (degrees); how far its middle is over the
## seat, and ahead of the hips (meters). And from its middle to its rim.
const WHEEL_TIPS: Array[float] = [22.0, 50.0]
const WHEEL_UP: Array[float] = [0.45, 0.4]
const WHEEL_AHEAD: Array[float] = [0.245, 0.34]
const WHEEL_WIDE := 0.167
const WHEEL_TURNS := 1.3                ## degrees it turns for one of the front wheels'
## A tow ball: how high its middle is over the ground, on every vehicle, so that one trailer goes on them all; how far behind the body;
## and its size, a real one's (50 mm) and a little more, to be seen.
const HITCH_UP := 0.45
const HITCH_BACK := 0.22
const HITCH_BALL := 0.035
const DOOR_NAMES: Array[String] = ["Door left", "Door right"]
const DOOR_CLIPS: Array[String] = ["Open left", "Open right"]          ## Openable: set_open(body, true, false, "left")
const DOOR_OPENS := 65.0                ## degrees
const DOOR_TIME := 0.5
const DOOR_FOOT := 0.07                 ## how far it ends over the body's foot
const STEERING := "Steering wheel"
const _DOORS := "doors"                 ## (while it is made: the left one or the right one, whichever side a face is on)
const PAINT := {"paint": "flame 3", "stripe": "warm gray 1", "roof": "flame 3", "trim": "sage 1", "bright": "cool gray 3", "glass": "blue 5",
	"lamp": "olive 5", "tail lamp": "red 2", "inside": "warm gray 2", "seat": "brown 1", "frame": "warm gray 2", "metal": "cool gray 2",
	"wheel": "cool gray 3", "tire": "warm gray 1", "tank": "blue 3"}
const MOST_KEPT := 60

## Five to start from, one of each kind the owner named (2026-12-31).
const STOCK := {
	"kei": {"frame": "tiny", "ride": "low", "front_wheels": 60, "rear_wheels": 60, "stripe": "band",
		"points": {"nose": [-0.5, 0.66], "hood": [-0.25, 0.75], "cowl": [-0.02, 0.8], "roof_front": [0.45, 1.68], "roof_back": [2.18, 1.68],
			"deck": [2.43, 0.82], "tail": [2.5, 0.8], "sill": [0.0, -0.06]}},
	"ute": {"frame": "small", "front_wheels": 80, "rear_wheels": 80, "front_tires": "knobby", "rear_tires": "knobby", "back": "bed", "arches": "flared",
		"bumpers": "heavy", "face": "bars", "stripe": "band", "extra": "roll bar", "hitch": "ball",
		"points": {"nose": [-0.72, 0.71], "hood": [-0.2, 0.77], "cowl": [0.28, 0.8], "roof_front": [0.7, 1.67], "roof_back": [1.44, 1.67],
			"deck": [1.6, 0.81], "tail": [3.23, 0.81], "sill": [0.0, -0.08]}},
	"pony": {"frame": "medium", "ride": "low", "front_wheels": 80, "rear_wheels": 80, "rear_tires": "wide", "hood": "scoop", "sides": "hips",
		"face": "wide", "stripe": "hood", "extra": "spoiler",
		"points": {"nose": [-0.95, 0.58], "hood": [0.0, 0.71], "cowl": [1.0, 0.77], "roof_front": [1.71, 1.38], "roof_back": [2.47, 1.38],
			"deck": [3.55, 0.83], "tail": [3.85, 0.84], "sill": [0.0, -0.1]}},
	"muscle": {"frame": "large", "ride": "low", "front_wheels": 80, "rear_wheels": 92, "rear_tires": "wide", "hood": "open", "sides": "hips",
		"face": "wide", "stripe": "band", "exhaust": "sides",
		"points": {"nose": [-1.15, 0.72], "hood": [0.0, 0.82], "cowl": [1.77, 0.89], "roof_front": [2.35, 1.47], "roof_back": [3.17, 1.47],
			"deck": [3.83, 0.92], "tail": [5.15, 0.9], "sill": [0.0, -0.08]}},
	"truck": {"frame": "large", "ride": "high", "front_wheels": 104, "rear_wheels": 104, "rear_tires": "wide knobby", "back": "flatbed", "arches": "flared",
		"bumpers": "heavy", "face": "bars", "stripe": "band", "exhaust": "stack", "hitch": "ball",
		"points": {"nose": [-1.15, 0.76], "hood": [0.0, 0.84], "cowl": [0.37, 0.87], "roof_front": [0.61, 1.68], "roof_back": [1.71, 1.68],
			"deck": [1.75, 0.86], "tail": [5.85, 0.9], "sill": [0.0, -0.2]}},
}

const STOCK_NAMES := {"kei": "Kei car", "ute": "Ute", "pony": "Pony car", "muscle": "Muscle car", "truck": "Truck"}
## And their colors, where they are not PAINT's.
const STOCK_PAINT := {
	"kei": {"paint": "blue 5", "stripe": "white", "roof": "white", "seat": "blue 2"},
	"ute": {"paint": "brown 2", "stripe": "brown 5", "roof": "brown 2", "seat": "olive 1"},
	"pony": {"paint": "flame 3", "stripe": "warm gray 1", "roof": "flame 3", "seat": "warm gray 1"},
	"muscle": {"paint": "purple 2", "stripe": "warm gray 1", "roof": "warm gray 1", "seat": "warm gray 1"},
	"truck": {"paint": "flame 5", "stripe": "flame 5", "roof": "flame 5", "seat": "brown 1"},
}
const BED := 1.3                        ## how long a bed is that takes the place of a closed back

static var _made := {}
static var _lock := Mutex.new()

var it: GarmentItem
var v: Dictionary                       ## its values
var p: Dictionary                       ## its outline, settled: name -> Vector2(s, y over the frame)
var base: float                         ## between the axles
var half: float                         ## half the body's width
var rail: float                         ## how high the frame is
var r := [0.0, 0.0]                     ## the wheels' radii, front and rear
var arches: Array = []                  ## each [s, y, radius], y over the ground
var ends_at: float                      ## where the body ends (a truck's: its cab)
var _top: Array = []                    ## the body's lines, each [s, height or width], in order along it
var _shoulder: Array = []
var _sill: Array = []
var _plan: Array = []
var _inset := 0.08                      ## how far in the top edge is from the shoulder, and the foot
var _tuck := 0.07
var _faces := {}                        ## [of, piece, role] -> its polygons
var _of := OF_FRAME
var _piece := ""
var _cab: Array = []                    ## the cabin's hole in the body, as in `_wells`
var _doorway := PackedVector2Array()    ## a door below its window, seen from the side: (s, y)


static func make(id: String, name: String, raw: Dictionary = STOCK["kei"]) -> GarmentItem:
	var item := ObjectShape.make(id, name)
	item.palettes = {GarmentItem.DEFAULT_PALETTE: {}}
	item.vehicle = clean(raw)
	build(item)
	return item


## One of STOCK, in its own colors.
static func stock(id: String, name: String, kind: String) -> GarmentItem:
	var item := make(id, name, STOCK[kind])
	(item.palettes[GarmentItem.DEFAULT_PALETTE] as Dictionary).merge(STOCK_PAINT[kind], true)
	return item


# --------------------------------------------------------------------------------------------- values ---

## A vehicle's values as the file keeps them, whatever was read.
static func clean(raw: Variant) -> Dictionary:
	var from: Dictionary = raw if raw is Dictionary else {}
	var out := {}
	for key: String in CHOICES:
		var value: Variant = from.get(key)
		out[key] = String(value) if value is String and String(value) in CHOICES[key] else String(
			"usual" if key == "ride" else CHOICES[key][0])
	for key: String in ["front_wheels", "rear_wheels"]:
		out[key] = int(EngineShape.nearest(FRAME[out["frame"]]["wheels"], ObjectShape._number(from.get(key), 80.0)))
	out["rows"] = clampi(int(ObjectShape._number(from.get("rows"), 1.0)), 1, 2) if out["frame"] != "tiny" else 1       # its engine is there
	var points: Dictionary = from["points"] if from.get("points") is Dictionary else {}
	out["points"] = {}
	for name in POINTS:
		var at := HeldItemShape._numbers(points.get(name), STOCK[stock_for(out)]["points"][name])
		out["points"][name] = [snappedf(clampf(at[0], -2.0, 8.0), 0.01), snappedf(clampf(at[1], -0.6, 3.0), 0.01)]
	return out


## The one of STOCK whose outline a vehicle starts with, by its frame and its back.
static func stock_for(values: Dictionary) -> String:
	if values["back"] == "flatbed":
		return "truck" if values["frame"] == "large" else "ute"
	return {"tiny": "kei", "small": "ute", "medium": "pony", "large": "muscle"}[values["frame"]]


## The values with one of them another, and the outline taken along: on a longer frame it is that much longer behind the front
## axle; a bed in place of a closed back gets some length.
static func with(values: Dictionary, key: String, value: Variant) -> Dictionary:
	var out := values.duplicate(true)
	var points: Dictionary = out["points"]
	out[key] = value
	if key == "frame":
		var longer: float = FRAME[value]["base"] / FRAME[values["frame"]]["base"]
		for name in POINTS:
			if points[name][0] > 0.0:
				points[name][0] *= longer
	elif key == "back" and value != "closed" and values["back"] == "closed" and points["tail"][0] - points["deck"][0] < BED:
		points["deck"][0] = points["tail"][0] - BED
		points["roof_back"][0] = minf(points["roof_back"][0], points["deck"][0] - 0.16)
	return clean(out)


## The values with one of the outline's points moved to `to` (meters: back from the front axle, over the frame), or as near as it
## can go.
static func with_point(values: Dictionary, name: String, to: Vector2) -> Dictionary:
	var out := values.duplicate(true)
	out["points"][name] = [to.x, to.y]
	out = clean(out)
	var at: Vector2 = settled(out)[name]
	out["points"][name] = [snappedf(at.x, 0.01), snappedf(at.y, 0.01)]
	return out


## What keeps a point from going on where it was dragged: "" if nothing does.
static func stopped_by(values: Dictionary, name: String, to: Vector2) -> String:
	var out := values.duplicate(true)
	out["points"][name] = [to.x, to.y]
	out = clean(out)
	var at := settled(out)
	var got: Vector2 = at[name]
	if got.y > to.y + 0.02:
		if name.begins_with("roof"):
			return "the heads need the room" if FLOOR + 0.08 + LOW_HEAD >= maxf(at["cowl"].y, at["deck"].y) + 0.3 else "the glass needs the room"
		if name == "sill":
			return "the ground is near"
		return "a bed has sides" if values["back"] == "bed" and name in ["deck", "tail"] and is_equal_approx(got.y, bed_floor(values) + 0.12) else "the wheel is under it" if name != "deck" or got.y > at["sill"].y + 0.41 else "the doors need the room"
	if got.y < to.y - 0.02:
		return "no higher than the frame" if name == "sill" else "as high as it goes"
	if name != "sill" and absf(got.x - to.x) > 0.02:
		return "as far as it goes"
	return ""


## Where a point of the outline is on the vehicle, in meters and Godot's axes; and the way back.
static func place_of(values: Dictionary, name: String) -> Vector3:
	var at: Vector2 = settled(values)[name]
	var long: float = FRAME[values["frame"]]["base"]
	if name == "sill":                                    # at its side, between the wheels
		return Vector3(-FRAME[values["frame"]]["half"], rail_of(values) + at.y, 0.0)
	return Vector3(0.0, rail_of(values) + at.y, at.x - 0.5 * long)


static func point_at(values: Dictionary, place: Vector3) -> Vector2:
	return Vector2(place.z + 0.5 * float(FRAME[values["frame"]]["base"]), place.y - rail_of(values))


## How high a bed's floor is over the frame: on a tiny frame the engine is under it, one like an inline four of 8 cm at most.
static func bed_floor(values: Dictionary) -> float:
	return 0.46 if values["frame"] == "tiny" else 0.24


## How far an engine in it is under the hood (on a tiny frame, under a bed's floor), in meters; under 0, that much of it is out of it.
## INF where there is neither over it.
static func hood_room(item: GarmentItem, engine: GarmentItem) -> float:
	var values := item.vehicle
	var tiny: bool = values["frame"] == "tiny"
	if (tiny and values["back"] == "closed") or (not tiny and values["hood"] == "open"):
		return INF
	if tiny:
		return bed_floor(values) - (ObjectShape.place_of(item.engines[0]).z + EngineShape.bounds(engine)[1].z - EngineShape.shaft_of(engine).z) * FigureAxes.UNIT + rail_of(values)
	var at := settled(values)
	var line := [[at["nose"].x, at["nose"].y - 0.15], [at["nose"].x + 0.1, at["nose"].y], [at["hood"].x, at["hood"].y], [at["cowl"].x, at["cowl"].y]]
	var from := (ObjectShape.place_of(item.engines[0]) - EngineShape.shaft_of(engine)) * FigureAxes.UNIT
	var least := INF
	for part: Dictionary in engine.parts:
		for flat in HeldItemShape.part_polygons(part):
			for k in range(0, flat.size(), 3):
				var s: float = flat[k + 1] * FigureAxes.UNIT + from.y + 0.5 * float(FRAME[values["frame"]]["base"])
				least = minf(least, _on(line, s) + rail_of(values) - flat[k + 2] * FigureAxes.UNIT - from.z)
	return least


## Where the middle of a tow ball is, in meters and Godot's axes.
static func hitch_of(values: Dictionary) -> Vector3:
	return Vector3(0.0, HITCH_UP, settled(values)["tail"].x + HITCH_BACK - 0.5 * float(FRAME[values["frame"]]["base"]))


## How high the middle of the frame is over the ground, in meters.
static func rail_of(values: Dictionary) -> float:
	return 0.0025 * (float(values["front_wheels"]) + float(values["rear_wheels"])) + float(RIDE[values["ride"]])


static func wheel_width(cm: int, tires: String) -> float:
	return snappedf(0.01 * cm * (0.45 if tires.begins_with("wide") else 0.32), 0.01)


static func arch_radius(wheel: float) -> float:
	return 1.1 * wheel + 0.045


## The outline as it is made: name -> Vector2, the points put where there is room for the wheels, the engine and the heads.
static func settled(values: Dictionary) -> Dictionary:
	var out := {}
	for name in POINTS:
		out[name] = Vector2(values["points"][name][0], values["points"][name][1])
	var long: float = FRAME[values["frame"]]["base"]
	var at := rail_of(values)
	var rf := 0.005 * float(values["front_wheels"])
	var rr := 0.005 * float(values["rear_wheels"])
	var af := arch_radius(rf)
	var ar := arch_radius(rr)
	var flat: bool = values["back"] == "flatbed"
	var end := 0.5 * long + 0.5 * ObjectShape.MAX_BLOCKS - 0.1            # an object is 8 blocks long at most
	out["sill"] = Vector2(0.0, clampf(out["sill"].y, 0.12 - at, 0.0))
	out["nose"].x = clampf(out["nose"].x, -1.6, -af - 0.08)
	if flat:                                              # the cab is ahead of the rear wheels
		var most := long - rr - 0.12
		for name: String in ["deck", "roof_back", "roof_front", "cowl", "hood"]:
			out[name].x = minf(out[name].x, most)
			most -= {"deck": 0.04, "roof_back": 0.7, "roof_front": 0.1, "cowl": 0.1, "hood": 0.0}[name]
	out["hood"].x = clampf(out["hood"].x, out["nose"].x + 0.2, end - 2.2)
	out["cowl"].x = clampf(out["cowl"].x, out["hood"].x + 0.1, end - 2.0)
	out["roof_front"].x = clampf(out["roof_front"].x, out["cowl"].x + 0.1, end - 1.8)
	out["roof_back"].x = clampf(out["roof_back"].x, out["roof_front"].x + 0.7, end - 1.06)
	out["deck"].x = clampf(out["deck"].x, out["roof_back"].x + 0.04, end - 1.0)
	out["tail"].x = maxf(minf(out["tail"].x, end), maxf(long + ar + 0.08, out["deck"].x + {"closed": 0.06, "bed": 0.6, "flatbed": 1.0}[values["back"]]))
	# over the wheels
	for name: String in ["nose", "hood", "cowl"]:
		out[name].y = maxf(out[name].y, rf + af + 0.05 - at)
	if not flat:
		out["tail"].y = maxf(out["tail"].y, rr + ar + 0.05 - at)
		if out["deck"].x > long - ar:
			out["deck"].y = maxf(out["deck"].y, rr + ar + 0.05 - at)
	else:
		out["tail"].y = maxf(out["tail"].y, 2.0 * rr + 0.4 - at)
	out["deck"].y = maxf(out["deck"].y, out["sill"].y + 0.4)
	if values["back"] == "bed":                            # it has sides
		for name: String in ["deck", "tail"]:
			out[name].y = maxf(out[name].y, bed_floor(values) + 0.12)
	var low := maxf(FLOOR + 0.08 + LOW_HEAD, maxf(out["cowl"].y, out["deck"].y) + 0.3)
	for name: String in ["roof_front", "roof_back"]:
		out[name].y = clampf(out[name].y, low, 3.0)
	return out


## Where the seats are: {"rows", "s": the front row's, "y": over the frame, "floor": the cabin's, "x", "low": whether they lean back}.
static func seats_of(values: Dictionary) -> Dictionary:
	var at := settled(values)
	var roof: float = minf(at["roof_front"].y, at["roof_back"].y)
	var long: float = at["roof_back"].x - at["roof_front"].x
	var two: bool = int(values["rows"]) == 2 and long >= MIN_FOR_TWO
	var y := roof - HEAD
	var low := y < FLOOR + 0.2
	var sits := maxf(FLOOR + 0.08, roof - LOW_HEAD) if low else minf(y, FLOOR + 0.42)
	return {"rows": 2 if two else 1, "s": at["roof_front"].x + (0.28 if two else clampf(0.42 * long, 0.28, 0.6)), "low": low,
		"y": sits, "floor": maxf(FLOOR, sits - SEAT_HIGH), "x": SIDE_BY_SIDE + 0.7 * maxf(0.0, float(FRAME[values["frame"]]["half"]) - 1.05)}


const SEAT_HIGH := 0.16                 ## over the floor, at most: an average person's feet are on it
const MIN_FOR_TWO := 1.15               ## the roof's length two rows of seats need
const SIDE_BY_SIDE := 0.385             ## from the middle to a seat: heads are up to 78 cm wide
const ROW := 0.9                        ## from one row to the next


## Its weight without an engine, in kg: a guess to drive with, to be revised.
static func weight_of(values: Dictionary) -> float:
	var at := settled(values)
	return snappedf(FRAME[values["frame"]]["kg"] + BODY_KG * 2.0 * FRAME[values["frame"]]["half"] * (at["tail"].x - at["nose"].x), 10.0)


# --------------------------------------------------------------------------------------------- making it ---

## Make an item's parts, wheels, seats, exhausts and mount again from its values. The engine in the mount is kept.
static func build(item: GarmentItem) -> void:
	var key := str(item.vehicle)
	_lock.lock()                                          # every undo reads the whole game file again: each made once
	var made: Dictionary = _made.get(key, {})
	_lock.unlock()
	if made.is_empty():
		var one := GarmentItem.new()
		one.vehicle = item.vehicle
		VehicleShape.new()._make(one)
		for what: String in MADE + (["engines"] as Array[String]):
			made[what] = (one.get(what) as Array).duplicate(true)
		_lock.lock()
		if _made.size() >= MOST_KEPT:
			_made.clear()
		_made[key] = made
		_lock.unlock()
	for what in MADE:                                     # its polygons are never written to: not copied each time
		(item.get(what) as Array).assign((made[what] as Array).duplicate(what != "parts"))
	var mount: Dictionary = (made["engines"][0] as Dictionary).duplicate(true)
	if not item.engines.is_empty():
		mount["engine"] = String(item.engines[0].get("engine", ""))
		mount["palette"] = String(item.engines[0].get("palette", ""))
	item.engines = [mount]
	item.roles.assign(PAINT.keys())
	for name in item.palettes:
		var had: Dictionary = item.palettes[name]
		var now := {}
		for role: String in PAINT:
			now[role] = had.get(role, PAINT[role])
		item.palettes[name] = now
	item.finishes = LightSettings.clean_finishes({"glass": LightSettings.GLASS}, item.roles)


func _make(item: GarmentItem) -> void:
	it = item
	v = it.vehicle
	p = settled(v)
	base = FRAME[v["frame"]]["base"]
	half = FRAME[v["frame"]]["half"]
	rail = rail_of(v)
	r = [0.005 * float(v["front_wheels"]), 0.005 * float(v["rear_wheels"])]
	var flat: bool = v["back"] == "flatbed"
	ends_at = p["deck"].x + 0.02 if flat else p["tail"].x
	it.clips.clear()
	it.surfaces.clear()
	arches = [[0.0, r[0], arch_radius(r[0])]]
	if not flat:
		arches.append([base, r[1], arch_radius(r[1])])
	_lines()
	_doorway = _door_outline()
	_of = OF_FRAME
	_frame()
	for i in 4:
		_wheel(i)
	_of = OF_BODY
	_body()
	_doors()
	_cabin()
	_surfaces()
	_dash()
	_steering()
	_front()
	_rear()
	_trim()
	_seats()
	if flat:
		_flatbed()
	_mount()
	for key: Array in _faces:
		var part := HeldItemShape.new_part("faces", key[2])
		part["faces"] = _faces[key]
		part["of"] = key[0]
		if not String(key[1]).is_empty():
			part["piece"] = key[1]
		it.parts.append(part)
	var tall := rail + maxf(p["roof_front"].y, p["roof_back"].y) + 0.05
	it.blocks_size = ObjectShape.clean_size([ceili(2.0 * half), ceili(2.0 * maxf(p["tail"].x + (HITCH_BACK + 0.07 if v["hitch"] == "ball" else 0.0) - 0.5 * base, 0.5 * base - p["nose"].x)), ceili(tall)])


## A place in meters (x across, y up, s back from the front axle) in the item's units and axes. Its origin is on the ground, midway
## between the axles.
func _at(x: float, y: float, s: float) -> Vector3:
	return Vector3(x, s - 0.5 * base, y) / FigureAxes.UNIT


# --------------------------------------------------------------------------------------------- faces ---

## A flat piece of surface with this outline (x, y, s), its corners put in the order that has it face `out`.
func _face(role: String, corners: Array, out: Vector3) -> void:
	var normal := Vector3.ZERO                            # Newell's
	for k in corners.size():
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % corners.size()]
		normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	if normal.length() < 1e-7:
		return
	var turned := normal.dot(out) > 0.0                   # up and back trade places in the item's axes: the order does too
	var flat := PackedFloat64Array()
	for k in corners.size():
		var c: Vector3 = corners[corners.size() - 1 - k if turned else k]
		var q := _at(c.x, c.y, c.z)
		flat.append_array(PackedFloat64Array([q.x, q.y, q.z]))
	var key := [_of, _piece, role]
	if not _faces.has(key):
		_faces[key] = []
	(_faces[key] as Array).append(flat)


## The same on both sides of the middle: `corners` on the +x side.
func _pair(role: String, corners: Array, out: Vector3) -> void:
	const OVER := Vector3(-1, 1, 1)
	var was := _on_door(1.0)
	_face(role, corners, out)
	_piece = was
	_on_door(-1.0)
	_face(role, corners.map(func(c: Vector3) -> Vector3: return c * OVER), out * OVER)
	_piece = was


## What is made for the doors, on the +x side (1) or the other, is the left door's or the right one's. What _piece was.
func _on_door(side: float) -> String:
	var was := _piece
	if _piece == _DOORS:
		_piece = DOOR_NAMES[0 if side > 0.0 else 1]
	return was


## A block: its middle, its size, tipped back by so many degrees, its top this much of its foot.
func _box(role: String, middle: Vector3, size: Vector3, tip: float = 0.0, top := Vector2.ONE, bottom := true) -> void:
	var turn := Basis(Vector3.RIGHT, deg_to_rad(tip))
	var c: Array[Vector3] = []
	for y: float in [-0.5, 0.5]:
		for way: Array in [[-0.5, -0.5], [0.5, -0.5], [0.5, 0.5], [-0.5, 0.5]]:
			var by := top if y > 0.0 else Vector2.ONE
			c.append(middle + turn * (size * Vector3(way[0] * by.x, y, way[1] * by.y)))
	for f: Array in [[4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]] + ([[0, 1, 2, 3]] if bottom else []):
		var q: Array = f.map(func(k: int) -> Vector3: return c[k])
		_face(role, q, (q[0] + q[1] + q[2] + q[3]) / 4.0 - middle)


func _boxes(role: String, middle: Vector3, size: Vector3, tip: float = 0.0, top := Vector2.ONE) -> void:
	for x: float in [middle.x, -middle.x]:
		var was := _on_door(x)
		_box(role, Vector3(x, middle.y, middle.z), size, tip, top)
		_piece = was


## Round about an axis: rings of [how far along, radius], and the role of what is between each two.
func _round(roles: Array, from: Vector3, axis: Vector3, rings: Array, sides: int, turn: float = 0.5) -> void:
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := axis.cross(u)
	var ring := func(k: int, i: int) -> Vector3:
		var a := TAU * (i + turn) / sides
		return from + axis * float(rings[k][0]) + (u * cos(a) + w * sin(a)) * float(rings[k][1])
	for k in rings.size() - 1:
		var along := float(rings[k + 1][0]) - float(rings[k][0])
		var wider := float(rings[k + 1][1]) - float(rings[k][1])
		var role: String = roles[k % roles.size()]
		if absf(along) < 1e-6 and minf(rings[k][1], rings[k + 1][1]) < 1e-6:            # a flat end, in one piece
			var disk := []
			for i in sides:
				disk.append(ring.call(k if wider < 0.0 else k + 1, i))
			_face(role, disk, axis * -signf(wider))
			continue
		for i in sides:
			var a := TAU * (i + 0.5 + turn) / sides
			var away := (u * cos(a) + w * sin(a)) * along - axis * wider
			var q := [ring.call(k, i), ring.call(k, i + 1), ring.call(k + 1, i + 1), ring.call(k + 1, i)]
			if float(rings[k][1]) < 1e-6:
				q.remove_at(0)
			elif float(rings[k + 1][1]) < 1e-6:
				q.remove_at(2)
			_face(role, q, away)


func _rod(role: String, from: Vector3, to: Vector3, thick: float, sides: int = 8) -> void:
	_round([role], from, (to - from).normalized(), [[0.0, 0.0], [0.0, thick], [from.distance_to(to), thick], [from.distance_to(to), 0.0]], sides)


# --------------------------------------------------------------------------------------------- the frame ---

func _frame() -> void:
	var x: float = FRAME[v["frame"]]["rails"]
	var s0: float = p["nose"].x + 0.15
	var s1: float = p["tail"].x - 0.15
	_boxes("frame", Vector3(x, rail, 0.5 * (s0 + s1)), Vector3(0.08, 0.14, s1 - s0))
	for i in 5:
		_box("frame", Vector3(0, rail - 0.01, lerpf(s0 + 0.05, s1 - 0.05, i / 4.0)), Vector3(2.0 * x - 0.08, 0.1, 0.09))
	for k in 2:
		var s := base * k
		_rod("metal", Vector3(-half + 0.2, r[k], s), Vector3(half - 0.2, r[k], s), 0.045)
		for i in 3:                                       # leaf springs, and what they hang from
			_boxes("metal", Vector3(x + 0.13, r[k] + 0.07 + 0.035 * i, s), Vector3(0.07, 0.03, 0.95 - 0.27 * i))
		for e: float in [-0.45, 0.45]:
			_boxes("frame", Vector3(x + 0.1, 0.5 * (rail + r[k]) + 0.03, s + e), Vector3(0.12, absf(rail - r[k]) + 0.12, 0.05))
	_round(["frame", "metal"], Vector3(0, r[1], base), Vector3(0, 0, 1),
		[[-0.2, 0.0], [-0.16, 0.08], [-0.05, 0.17], [0.09, 0.17], [0.16, 0.09], [0.17, 0.0]], 8)
	var from := _shaft_end()
	if v["frame"] == "tiny":                              # the engine is behind the seats, over the rear axle
		_box("metal", Vector3(0, from.y, from.z - 0.16), Vector3(0.3, 0.26, 0.3))
	else:                                                 # a gearbox, and a shaft to the rear axle
		_round(["metal"], from, Vector3(0, 0, 1), [[0.02, 0.0], [0.02, 0.2], [0.2, 0.14], [0.55, 0.1], [0.55, 0.0]], 8)
		_rod("metal", from + Vector3(0, 0, 0.5), Vector3(0, r[1], base - 0.15), 0.035, 6)
		var top: float = rail + minf(0.55, p["nose"].y - 0.05)                                         # its radiator
		_box("tire", Vector3(0, top - 0.25, p["nose"].x + 0.3), Vector3(0.75, 0.5, 0.08))
	if v["back"] == "flatbed":
		var deep := minf(0.42, rail - 0.05)               # its tanks, off the ground
		_boxes("metal", Vector3(half - 0.24, rail + 0.07 - 0.5 * deep, ends_at + 0.75), Vector3(0.42, deep, 0.95))
	elif v["frame"] == "tiny":
		_box("tank", Vector3(0, rail + 0.02, 0.05), Vector3(0.6, 0.2, 0.3))
	else:
		var back := minf(base + 0.7, p["tail"].x - 0.05)       # behind the axle, and not out of a short tail
		var ahead := maxf(base + 0.19, back - 0.4)
		_box("tank", Vector3(0, rail + 0.03, 0.5 * (ahead + back)), Vector3(0.75, 0.22, back - ahead))
	if v["hitch"] == "ball":
		_hitch()


## A tow ball on a plate behind the body: a bar out from the frame, and a plate down, or up, to the ball's height.
func _hitch() -> void:
	var s: float = p["tail"].x + HITCH_BACK
	var from := rail - 0.03
	var shelf := HITCH_UP - 0.075
	_box("metal", Vector3(0, from, s - 0.29), Vector3(0.09, 0.07, 0.5))
	_box("metal", Vector3(0, 0.5 * (from + shelf), s - 0.06), Vector3(0.13, absf(from - shelf) + 0.07, 0.05))
	_box("metal", Vector3(0, shelf, s), Vector3(0.13, 0.03, 0.13))
	_round(["bright"], Vector3(0, HITCH_UP, s), Vector3.UP, [[-0.06, 0.0], [-0.06, 0.018], [-0.03, 0.018], [-0.012, HITCH_BALL], [0.014, HITCH_BALL],
		[HITCH_BALL, 0.0]], 6)


## Where the end of an engine's shaft comes, in meters.
func _shaft_end() -> Vector3:
	var size: String = FRAME[v["frame"]]["engine"]
	var y := rail + (0.1 if size != "large" else 0.25 if v["hood"] == "open" else 0.16)
	if v["hood"] == "open":                               # to be seen
		y += 0.16
	if v["frame"] == "tiny":
		return Vector3(0, y, float(seats_of(v)["s"]) + 0.42)
	var deep: float = EngineShape.ROOMS[size]["deep"]
	var cowl: float = p["cowl"].x
	return Vector3(0, y, minf(maxf(cowl - 0.15, p["nose"].x + 0.1 + deep), cowl + 0.25))


func _mount() -> void:
	var at := _at(0, _shaft_end().y, _shaft_end().z)
	it.engines = [EngineShape.clean_place({"size": FRAME[v["frame"]]["engine"], "place": [_r(at.x), _r(at.y), _r(at.z)],
		"facing": 180.0 if v["frame"] == "tiny" else 0.0})]


## One wheel, a piece that spins: a tire and a plain pressed steel wheel in it, with round holes near its edge and five nuts.
func _wheel(i: int) -> void:
	var k := i / 2
	var g := 1.0 if i % 2 == 0 else -1.0                    # +x is the driver's left
	var tires: String = v["front_tires" if k == 0 else "rear_tires"]
	var radius: float = r[k]
	var wide := wheel_width(roundi(200.0 * radius), tires)
	var middle := Vector3(g * (half - 0.01 - 0.5 * wide), radius, base * k)
	var pivot := _at(middle.x, middle.y, middle.z)
	_piece = WHEEL_NAMES[i]
	it.pieces.append(ObjectShape._piece(_piece, "", [_r(pivot.x), _r(pivot.y), _r(pivot.z)], ObjectShape.SPIN, "across"))
	var out := Vector3(g, 0, 0)
	var h := 0.5 * wide
	var rim := 0.64 * radius
	_round(["tire", "tire", "tire", "tire", "tire", "wheel", "wheel", "wheel", "wheel", "metal", "metal"], middle, out,
		[[-h, 0.0], [-h, 0.9 * radius], [-0.75 * h, radius], [0.75 * h, radius], [h, 0.91 * radius], [h, rim], [h - 0.05, 0.9 * rim], [h - 0.05, 0.6 * rim],
			[h - 0.02, 0.5 * rim], [h - 0.05, 0.38 * rim], [h - 0.05, 0.0]], 16)
	for j in 8:
		_spot_on(middle, g, h - 0.045, TAU * (j + 0.5) / 8.0, 0.75 * rim, 0.1 * rim, 6, "tire")
	for j in 5:
		_spot_on(middle, g, h - 0.04, TAU * j / 5.0, 0.24 * rim, 0.05 * rim, 5, "frame")
	_spot_on(middle, g, h - 0.035, 0.0, 0.0, 0.12 * rim, 8, "frame")
	if tires.ends_with("knobby"):
		for j in 16:
			var a := TAU * (j + 0.5) / 16.0
			var way := Vector3(0, cos(a), sin(a))
			var along := Vector3(0, -sin(a), cos(a)) * 0.09 * radius
			var side := Vector3(0.47 * wide, 0, 0)
			var low := middle + way * 0.97 * radius
			var top := middle + way * 1.035 * radius
			_face("tire", [top - side - along, top + side - along, top + side + along, top - side + along], way)
			for e: float in [-1.0, 1.0]:
				_face("tire", [low - side + along * e, low + side + along * e, top + side + along * e, top - side + along * e], along * e)
				_face("tire", [low + side * e - along, low + side * e + along, top + side * e + along, top + side * e - along], side * e)
	_piece = ""


## A flat many-sided spot on a wheel's outer side: this far out, at this turn and this far from its middle.
func _spot_on(middle: Vector3, g: float, out: float, a: float, far: float, size: float, sides: int, role: String) -> void:
	var c := middle + Vector3(g * out, far * cos(a), far * sin(a))
	var q := []
	for i in sides:
		q.append(c + Vector3(0, size * cos(TAU * i / sides), size * sin(TAU * i / sides)))
	_face(role, q, Vector3(g, 0, 0))


# --------------------------------------------------------------------------------------------- the body ---

## The body's lines along it, over the ground: its top edge, its shoulder, its foot, and how wide it is.
func _lines() -> void:
	var nose: Vector2 = p["nose"]
	var sill: float = rail + p["sill"].y
	var tall: float = p["nose"].y - p["sill"].y
	var hips: bool = v["sides"] == "hips"
	var flat: bool = v["back"] == "flatbed"
	_top = [[nose.x, rail + nose.y - minf(0.17 * tall, 0.16)], [nose.x + 0.1, rail + nose.y]]
	for name: String in ["hood", "cowl", "deck"]:
		_top.append([p[name].x, rail + p[name].y])
	if flat:
		_top.append([ends_at, rail + p["deck"].y])
	else:
		if p["tail"].x - 0.12 > p["deck"].x + 0.02:
			_top.append([p["tail"].x - 0.12, rail + p["tail"].y])
		_top.append([p["tail"].x, rail + p["tail"].y - (0.0 if v["back"] == "bed" else 0.08)])
	_sill = [[nose.x, sill + 0.08], [nose.x + 0.15, sill], [ends_at - 0.25, sill], [ends_at, sill + (0.0 if flat else 0.12)]]
	_plan = [[nose.x, half - 0.16], [nose.x + 0.13, half - 0.06], [minf(-0.05, nose.x + 0.6), half]]
	if hips:
		_plan.append_array([[0.45 * base, half - 0.08], [base - 0.1, half]])
	if flat:
		_plan.append([ends_at, half])
	elif p["deck"].x > ends_at - 0.3:                       # a cabin to the very back stays wide: for shoulders
		_plan.append_array([[ends_at - 0.2, half], [ends_at - 0.05, half - 0.02], [ends_at, half - 0.09]])
	else:
		_plan.append_array([[ends_at - 0.45, half], [ends_at - 0.14, half - 0.05], [ends_at, half - 0.12]])
	_plan.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_inset = 0.13 if hips else 0.06 if half < 1.0 else 0.085          # a narrow body's glass is as far out as it goes: for shoulders
	_tuck = 0.09 if hips else 0.07
	_shoulder = []
	var at: Array[float] = []
	for line: Array in [_top, _plan]:
		for e: Array in line:
			at.append(e[0])
	at.append_array([0.0, 0.45 * base, base])
	at.sort()
	for s in at:
		if s >= nose.x and s <= ends_at and (_shoulder.is_empty() or s > _shoulder[-1][0] + 0.001):
			var top := _on(_top, s)
			var deep := 0.15 * (top - _on(_sill, s))
			if hips:
				deep += 0.1 * maxf(0.0, 1.0 - absf(s - 0.45 * base) / (0.5 * base))
			_shoulder.append([s, top - deep])


## A line's height, or width, at a place along it.
static func _on(line: Array, s: float) -> float:
	if s <= line[0][0]:
		return line[0][1]
	for i in range(1, line.size()):
		if s <= line[i][0]:
			return lerpf(line[i - 1][1], line[i][1], (s - line[i - 1][0]) / maxf(line[i][0] - line[i - 1][0], 1e-6))
	return line[-1][1]


## The body's side at a place along it: its foot, its shoulder, its top edge, each (x, y).
func _ring(s: float) -> Array[Vector2]:
	var x := _on(_plan, s)
	return [Vector2(x - _tuck, _on(_sill, s)), Vector2(x, _on(_shoulder, s)), Vector2(x - _inset, _on(_top, s))]


func _side_x(s: float, y: float) -> float:
	var q := _ring(s)
	if y <= q[1].y:
		return lerpf(q[0].x, q[1].x, clampf((y - q[0].y) / (q[1].y - q[0].y), 0.0, 1.0))
	return lerpf(q[1].x, q[2].x, clampf((y - q[1].y) / (q[2].y - q[1].y), 0.0, 1.0))


## Where the body's surface bends, along it.
func _stations(more: Array = []) -> Array[float]:
	var all := more.duplicate()
	for line: Array in [_top, _shoulder, _sill, _plan]:
		for e: Array in line:
			all.append(e[0])
	all.sort()
	var out: Array[float] = []
	for s: float in all:
		if s >= p["nose"].x - 1e-6 and s <= ends_at + 1e-6 and (out.is_empty() or s > out[-1] + 0.004):
			out.append(s)
	out[-1] = ends_at
	return out


func _arch(a: Array, more: float = 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var far: float = a[2] + more
	for i in 9:
		out.append(Vector2(a[0] - far * cos(PI * i / 8.0), a[1] + far * sin(PI * i / 8.0)))
	out.append(Vector2(a[0] + far, a[1] - 1.0))
	out.append(Vector2(a[0] - far, a[1] - 1.0))
	return out


## Some of the body's sides, both, less the wheel arches: what is in `want` (empty: all of them), less what is in `less`; this
## far out from them.
func _side(role: String, want := PackedVector2Array(), out: float = 0.0, less: Array = []) -> void:
	var at := _stations()
	for i in at.size() - 1:
		var r0 := _ring(at[i])
		var r1 := _ring(at[i + 1])
		for k in 2:
			var band := PackedVector2Array([Vector2(at[i], r0[k].y), Vector2(at[i + 1], r1[k].y), Vector2(at[i + 1], r1[k + 1].y), Vector2(at[i], r0[k + 1].y)])
			var left: Array = [band] if want.is_empty() else Geometry2D.intersect_polygons(band, want)
			for cut: PackedVector2Array in arches.map(_arch) + less:
				var next: Array = []
				for q: PackedVector2Array in left:
					next.append_array(Geometry2D.clip_polygons(q, cut))
				left = next
			for q: PackedVector2Array in left:
				var three := Geometry2D.triangulate_polygon(q)
				for t in range(0, three.size(), 3):
					var corners := []
					for j in 3:
						var c := q[three[t + j]]
						var f := (c.x - at[i]) / (at[i + 1] - at[i])
						var low := r0[k].lerp(r1[k], f)
						var high := r0[k + 1].lerp(r1[k + 1], f)
						corners.append(Vector3(lerpf(low.x, high.x, clampf((c.y - low.y) / maxf(high.y - low.y, 1e-5), 0.0, 1.0)) + out, c.y + (out if k == 1 else 0.0), c.x))
					_pair(role, corners, Vector3(1, 0.3 if k == 1 else 0.0, 0))


## The box between two places along the sides and two heights, as `_side` has it.
static func _strip(s0: float, s1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(s0, y0), Vector2(s1, y0), Vector2(s1, y1), Vector2(s0, y1)])


## The holes in the body's top: [from, to, half as wide, how low, its floor's role].
func _wells() -> Array:
	var seats := seats_of(v)
	var last: float = seats["s"] + ROW * (int(seats["rows"]) - 1)
	var out := []
	if v["hood"] == "open" and v["frame"] != "tiny":
		out.append([maxf(p["nose"].x + 0.25, p["cowl"].x - 1.95), p["cowl"].x - 0.14, minf(0.5, _ring(p["cowl"].x)[2].x - 0.2), rail - 0.05, "tire"])
	var to: float = p["deck"].x - 0.06
	if v["frame"] == "tiny" and v["back"] == "closed":
		to = minf(to, last + 0.42)
	elif v["back"] == "closed":
		to = minf(to, last + 0.9)
	out.append([p["cowl"].x + 0.3, to, _cabin_halves().min() - 0.03, rail + float(seats["floor"]), "inside"])
	if v["back"] == "bed":
		out.append([p["deck"].x + 0.07, p["tail"].x - 0.08, half - 0.15, rail + bed_floor(v), "inside"])
	for well: Array in out:                               # never wider than the body is there; the cabin's goes on under the dashboard
		var from: float = minf(_foot_at(), _door()[0]) if well == out[_cab_in(out)] else well[0]
		for s in _stations([from, well[1]]):
			if s >= from - 0.001 and s <= well[1] + 0.001:
				well[2] = minf(well[2], _ring(s)[2].x - 0.03)
	return out


func _cab_in(wells: Array) -> int:
	return 1 if v["hood"] == "open" and v["frame"] != "tiny" else 0


## Where the room for the feet ends, under the dashboard: behind the engine.
func _foot_at() -> float:
	return p["cowl"].x + 0.02 if v["frame"] == "tiny" else clampf(_shaft_end().z + 0.03, p["cowl"].x + 0.02, p["cowl"].x + 0.28)


## How low the dashboard comes.
func _dash_foot() -> float:
	return maxf(rail + float(seats_of(v)["floor"]) + 0.3, _on(_top, p["cowl"].x + 0.3) - 0.27)


## Half the cabin's width at its foot, at the cowl and at the deck: as wide as the body lets it be all the way between them.
func _cabin_halves() -> Array[float]:
	var out: Array[float] = [_ring(p["cowl"].x)[2].x, _ring(p["deck"].x)[2].x]
	var over := 0.0
	for s in _stations():
		if s > p["cowl"].x and s < p["deck"].x:
			over = maxf(over, lerpf(out[0], out[1], (s - p["cowl"].x) / (p["deck"].x - p["cowl"].x)) - _ring(s)[2].x)
	return [out[0] - over - 0.01, out[1] - over - 0.01]


func _body() -> void:
	var foot: float = rail + p["sill"].y
	var deep: float = p["cowl"].y - p["sill"].y
	var band := PackedVector2Array()
	if v["stripe"] == "band":
		band = _strip(-9.0, 12.0, foot + 0.42 * deep, foot + 0.55 * deep)
	elif v["stripe"] == "low":
		band = _strip(0.0, base if v["back"] != "flatbed" else 12.0, foot + 0.1 * deep, foot + 0.17 * deep)
	var door := _door()
	var doorway := _strip(door[0], door[1], foot + DOOR_FOOT, 9.0)
	for on: String in ["", _DOORS]:
		_piece = on
		var want := doorway if on == _DOORS else PackedVector2Array()
		var less := [] if on == _DOORS else [doorway]
		_side("paint", want, 0.0, less + ([band] if not band.is_empty() else []))
		if not band.is_empty():
			for some: PackedVector2Array in [band] if want.is_empty() else Geometry2D.intersect_polygons(band, want):
				_side("stripe", some, 0.0, less)
	_piece = ""
	var wells := _wells()
	_cab = wells[_cab_in(wells)]
	var cuts := [p["cowl"].x, p["deck"].x, door[0], door[1]]
	for well: Array in wells:
		cuts.append_array([well[0], well[1]])
	var at := _stations(cuts)
	for i in at.size() - 1:
		var r0 := _ring(at[i])
		var r1 := _ring(at[i + 1])
		var mid := 0.5 * (at[i] + at[i + 1])
		var role := "inside" if mid > p["cowl"].x and mid < p["deck"].x else "paint"
		var hole := 0.0
		for well: Array in wells:
			if mid > well[0] and mid < well[1]:
				hole = well[2]
		if hole > 0.0:
			if mid > door[0] and mid < door[1]:
				_piece = _DOORS
			_pair(role, [Vector3(hole, r0[2].y, at[i]), Vector3(r0[2].x, r0[2].y, at[i]), Vector3(r1[2].x, r1[2].y, at[i + 1]), Vector3(hole, r1[2].y, at[i + 1])], Vector3.UP)
			_piece = ""
		elif mid > door[0] and mid < door[1]:                 # the dashboard's top, between the doors
			var x: float = _cab[2]
			_face(role, [Vector3(-x, r0[2].y, at[i]), Vector3(x, r0[2].y, at[i]), Vector3(x, r1[2].y, at[i + 1]), Vector3(-x, r1[2].y, at[i + 1])], Vector3.UP)
			_piece = _DOORS
			_pair(role, [Vector3(x, r0[2].y, at[i]), Vector3(r0[2].x, r0[2].y, at[i]), Vector3(r1[2].x, r1[2].y, at[i + 1]), Vector3(x, r1[2].y, at[i + 1])], Vector3.UP)
			_piece = ""
		else:
			_face(role, [Vector3(-r0[2].x, r0[2].y, at[i]), Vector3(r0[2].x, r0[2].y, at[i]), Vector3(r1[2].x, r1[2].y, at[i + 1]), Vector3(-r1[2].x, r1[2].y, at[i + 1])], Vector3.UP)
	at = _stations()
	for i in at.size() - 1:                               # its underside, between the wheels only
		var mid := 0.5 * (at[i] + at[i + 1])
		var x0 := _ring(at[i])[0]
		var x1 := _ring(at[i + 1])[0]
		var over := arches.any(func(a: Array) -> bool: return absf(mid - a[0]) < a[2])
		var by := DEEP if over else 0.0
		_face("trim", [Vector3(by - x0.x, x0.y, at[i]), Vector3(x0.x - by, x0.y, at[i]), Vector3(x1.x - by, x1.y, at[i + 1]), Vector3(by - x1.x, x1.y, at[i + 1])], Vector3.DOWN)
	for end: Array in [[p["nose"].x, -1.0], [ends_at, 1.0]]:
		var q := _ring(end[0])
		_face("paint", [Vector3(q[0].x, q[0].y, end[0]), Vector3(q[1].x, q[1].y, end[0]), Vector3(q[2].x, q[2].y, end[0]),
			Vector3(-q[2].x, q[2].y, end[0]), Vector3(-q[1].x, q[1].y, end[0]), Vector3(-q[0].x, q[0].y, end[0])], Vector3(0, 0, end[1]))
	for well: Array in wells:
		if well == _cab:
			_cab_walls()
		else:
			_well(well)
	for a: Array in arches:
		_arch_lining(a)


## A door below its window, from the side: between its two edges, from over the body's foot to its top edge, less a wheel arch.
func _door_outline() -> PackedVector2Array:
	var at := _door()
	var out := PackedVector2Array([Vector2(at[0], rail + p["sill"].y + DOOR_FOOT), Vector2(at[1], rail + p["sill"].y + DOOR_FOOT), Vector2(at[1], _on(_top, at[1]))])
	for i in range(_top.size() - 1, -1, -1):
		if _top[i][0] > at[0] + 0.004 and _top[i][0] < at[1] - 0.004:
			out.append(Vector2(_top[i][0], _top[i][1]))
	out.append(Vector2(at[0], _on(_top, at[0])))
	for a: Array in arches:
		var left := Geometry2D.clip_polygons(out, _arch(a))
		if not left.is_empty():
			out = left[0]
	return out


## Some of a plane across the car, x out from the middle, on both sides.
func _plate(role: String, shape: PackedVector2Array, x: float, out: Vector3) -> void:
	var three := Geometry2D.triangulate_polygon(shape)
	for t in range(0, three.size(), 3):
		_pair(role, [0, 1, 2].map(func(j: int) -> Vector3: return Vector3(x, shape[three[t + j]].y, shape[three[t + j]].x)), out)


## The inside of the cabin: its floor, its walls but for the doors, and the dashboard's face with room for the feet under it.
func _cab_walls() -> void:
	var x: float = _cab[2]
	var y: float = _cab[3]
	var s0: float = _cab[0]
	var s1: float = _cab[1]
	var foot := _foot_at()
	var low := _dash_foot()
	var top0 := _on(_top, s0)
	var top1 := _on(_top, s1)
	_face("inside", [Vector3(-x, y, foot), Vector3(x, y, foot), Vector3(x, y, s1), Vector3(-x, y, s1)], Vector3.UP)
	_face("inside", [Vector3(-x, y, s1), Vector3(x, y, s1), Vector3(x, top1, s1), Vector3(-x, top1, s1)], Vector3.FORWARD)
	_face("trim", [Vector3(-x, low, s0), Vector3(x, low, s0), Vector3(x, top0, s0), Vector3(-x, top0, s0)], Vector3.BACK)
	_face("inside", [Vector3(-x, low, foot), Vector3(x, low, foot), Vector3(x, low, s0), Vector3(-x, low, s0)], Vector3.DOWN)
	_face("inside", [Vector3(-x, y, foot), Vector3(x, y, foot), Vector3(x, low, foot), Vector3(-x, low, foot)], Vector3.BACK)
	var room := PackedVector2Array([Vector2(foot, y), Vector2(s1, y), Vector2(s1, top1)])
	for i in range(_top.size() - 1, -1, -1):
		if _top[i][0] > s0 + 0.001 and _top[i][0] < s1 - 0.001:
			room.append(Vector2(_top[i][0], _top[i][1]))
	room.append_array([Vector2(s0, top0), Vector2(s0, low), Vector2(foot, low)])
	for q: PackedVector2Array in Geometry2D.clip_polygons(room, _doorway):
		_plate("inside", q, x, Vector3.LEFT)
	for q: PackedVector2Array in Geometry2D.clip_polygons(_doorway, room):       # beside a dashboard and a floor, a door open
		_plate("inside", q, x, Vector3.RIGHT)


## The doors below their windows: what is inside of their skin, and the edges, the body's facing them. Each hangs from its front edge.
func _doors() -> void:
	var x: float = _cab[2]
	var at := _door()
	_piece = _DOORS
	_plate("inside", _doorway, x, Vector3.LEFT)
	var edge := PackedVector2Array()                      # with a corner where the side bends
	for i in _doorway.size():
		var c := _doorway[i]
		var d := _doorway[(i + 1) % _doorway.size()]
		edge.append(c)
		var cuts: Array[Vector2] = []
		if absf(c.x - d.x) < 1e-4:
			cuts.append(Vector2(c.x, _ring(c.x)[1].y))
		elif absf(c.y - d.y) < 1e-4:
			for s in _stations():
				cuts.append(Vector2(s, c.y))
			if d.x < c.x:
				cuts.reverse()
		for m in cuts:
			var f := (m - c).dot(d - c) / (d - c).length_squared()
			if f > 0.01 and f < 0.99:
				edge.append(m)
	for i in edge.size():
		var c := edge[i]
		var d := edge[(i + 1) % edge.size()]
		if c.y > _on(_top, c.x) - 0.003 and d.y > _on(_top, d.x) - 0.003:
			continue                                          # its top is made with the body's
		var q := [Vector3(x, c.y, c.x), Vector3(x, d.y, d.x), Vector3(_side_x(d.x, d.y), d.y, d.x), Vector3(_side_x(c.x, c.y), c.y, c.x)]
		var way := Vector3(0, -(d.x - c.x), d.y - c.y)
		var mid := 0.5 * (c + d) + Vector2(way.z, way.y).normalized() * 0.004
		if Geometry2D.is_point_in_polygon(mid, _doorway):
			way = -way
		_piece = _DOORS
		_pair("paint", q, way)
		_piece = ""
		_pair("paint", q, -way)
	_piece = _DOORS
	_boxes("trim", Vector3(x - 0.03, _dash_foot() - 0.02, at[1] - 0.3), Vector3(0.06, 0.05, 0.3))       # to rest an arm on, and pull it to by
	_piece = ""
	for i in 2:
		var g := 1.0 if i == 0 else -1.0
		var pivot := _at(g * _side_x(at[0], _ring(at[0])[1].y), rail + p["sill"].y + DOOR_FOOT, at[0])
		var ends := [-DOOR_OPENS, 0.0] if i == 0 else [0.0, DOOR_OPENS]
		it.pieces.append(ObjectShape.clean_piece({"name": DOOR_NAMES[i], "pivot": [_r(pivot.x), _r(pivot.y), _r(pivot.z)], "motion": ObjectShape.HINGE,
			"axis": "up", "low": ends[0], "high": ends[1]}))
		it.clips.append(ObjectClips.clean_clip({"name": DOOR_CLIPS[i], "length": DOOR_TIME, "keys": {DOOR_NAMES[i]: [[0.0, 0.0], [DOOR_TIME, -g * DOOR_OPENS]]}}))


## A hole's floor and walls, facing into it.
func _well(well: Array) -> void:
	var x: float = well[2]
	var y: float = well[3]
	var s0: float = well[0]
	var s1: float = well[1]
	var role: String = well[4]
	_face(role, [Vector3(-x, y, s0), Vector3(x, y, s0), Vector3(x, y, s1), Vector3(-x, y, s1)], Vector3.UP)
	var at: Array[float] = [s0]
	for e: Array in _top:
		if e[0] > s0 + 0.001 and e[0] < s1 - 0.001:
			at.append(e[0])
	at.append(s1)
	for i in at.size() - 1:
		_pair(role, [Vector3(x, y, at[i]), Vector3(x, y, at[i + 1]), Vector3(x, _on(_top, at[i + 1]), at[i + 1]), Vector3(x, _on(_top, at[i]), at[i])], Vector3.LEFT)
	for e: Array in [[s0, 1.0], [s1, -1.0]]:
		var top := _on(_top, e[0])
		_face(role, [Vector3(-x, y, e[0]), Vector3(x, y, e[0]), Vector3(x, top, e[0]), Vector3(-x, top, e[0])], Vector3(0, 0, e[1]))


## A wheel arch: its lining, seen from the wheel and from a bed over it, and its lip.
func _arch_lining(a: Array) -> void:
	var edge := _arch(a)
	var flared: bool = v["arches"] == "flared"
	var lip := _arch(a, 0.085 if flared else 0.045)
	var role := "trim" if flared else "paint"
	var foot := _on(_sill, a[0])
	for arc: PackedVector2Array in [edge, lip]:              # down to the body's foot
		arc[0].y = minf(arc[0].y, foot)
		arc[8].y = minf(arc[8].y, foot)
	var x := _side_x(a[0], a[1]) - DEEP
	var inner := []
	for i in 9:
		inner.append(Vector3(x, edge[i].y, edge[i].x))
	_pair("trim", inner, Vector3.RIGHT)
	_pair("trim", inner.map(func(c: Vector3) -> Vector3: return c - Vector3(0.012, 0, 0)), Vector3.LEFT)
	const OUT := 0.03
	for i in 8:
		var c := edge[i]
		var d := edge[i + 1]
		var in_way := Vector3(0, a[1] - 0.5 * (c.y + d.y), a[0] - 0.5 * (c.x + d.x))
		if absf(d.x - c.x) < 1e-6:
			in_way = Vector3(0, 0, a[0] - c.x)
		var xc := _side_x(c.x, c.y)
		var xd := _side_x(d.x, d.y)
		var strip := [Vector3(x, c.y, c.x), Vector3(x, d.y, d.x), Vector3(xd, d.y, d.x), Vector3(xc, c.y, c.x)]
		_pair("trim", strip, in_way)
		var above := in_way.normalized() * -0.012
		_pair("trim", [strip[0] + above, strip[1] + above, strip[2] + above - Vector3(0.05, 0, 0), strip[3] + above - Vector3(0.05, 0, 0)], -in_way)
		var e := lip[i]
		var f := lip[i + 1]
		_pair(role, [Vector3(xc + OUT, c.y, c.x), Vector3(xd + OUT, d.y, d.x), Vector3(_side_x(f.x, f.y) + 0.008, f.y, f.x), Vector3(_side_x(e.x, e.y) + 0.008, e.y, e.x)], Vector3(1, 0.2, 0))
		_pair(role, [Vector3(xc + OUT, c.y, c.x), Vector3(xd + OUT, d.y, d.x), Vector3(xd - 0.02, d.y, d.x), Vector3(xc - 0.02, c.y, c.x)], in_way)


# --------------------------------------------------------------------------------------------- the cabin ---

## The cabin: four sloped sides of posts and glass under a roof, seen from inside too.
func _cabin() -> void:
	var x := _cabin_halves()
	var tall: float = p["roof_front"].y - p["cowl"].y
	var lean := 0.13 if v["sides"] == "hips" else (0.04 if v["frame"] == "tiny" else 0.08) * clampf(tall / 0.85, 0.5, 1.2)
	var xf := x[0] - lean
	var xb := x[1] - lean
	var foot := [Vector3(-x[0], _on(_top, p["cowl"].x) - 0.005, p["cowl"].x), Vector3(x[0], _on(_top, p["cowl"].x) - 0.005, p["cowl"].x),
		Vector3(x[1], _on(_top, p["deck"].x) - 0.005, p["deck"].x), Vector3(-x[1], _on(_top, p["deck"].x) - 0.005, p["deck"].x)]
	var yf: float = rail + p["roof_front"].y
	var yb: float = rail + p["roof_back"].y
	var roof := [Vector3(-xf, yf, p["roof_front"].x), Vector3(xf, yf, p["roof_front"].x), Vector3(xb, yb, p["roof_back"].x), Vector3(-xb, yb, p["roof_back"].x)]
	const EDGE := 0.09
	var top := [roof[0] + Vector3(EDGE, 0.05, EDGE), roof[1] + Vector3(-EDGE, 0.05, EDGE), roof[2] + Vector3(-EDGE, 0.05, -EDGE), roof[3] + Vector3(EDGE, 0.05, -EDGE)]
	_face("roof", top, Vector3.UP)
	_surface(BoltedThings.ROOF, [Vector2(top[0].z, top[0].y), Vector2(top[3].z, top[3].y)], minf(top[1].x, top[2].x))
	_face("inside", roof, Vector3.DOWN)
	var post := 0.08 if v["sides"] == "hips" else 0.07
	for side in 4:
		var next := (side + 1) % 4
		var out: Vector3 = [Vector3(0, 0, -1), Vector3.RIGHT, Vector3(0, 0, 1), Vector3.LEFT][side]
		_face("roof", [roof[side], roof[next], top[next], top[side]], out + Vector3.UP)
		var cuts: Array[float] = [0.0, 1.0]
		var door := -1                                    # which of them is a door's window
		if side % 2 == 1:                                 # a post before the doors and behind, where there is glass enough
			var long: float = p["deck"].x - p["cowl"].x
			var ends := _door()
			door = 0
			if p["deck"].x - ends[1] > 0.35:
				cuts.insert(1, (ends[1] - p["cowl"].x) / long)
			if ends[0] - p["cowl"].x > 0.25:
				cuts.insert(1, (ends[0] - p["cowl"].x) / long)
				door = 1
			if side == 3:                                   # this side goes from the back to the front
				cuts.assign(cuts.map(func(u: float) -> float: return 1.0 - u))
				cuts.reverse()
				door = cuts.size() - 2 - door
		var spot := func(u: float, w: float) -> Vector3:
			return ((foot[side] as Vector3).lerp(foot[next], u)).lerp((roof[side] as Vector3).lerp(roof[next], u), w)
		var pu: float = post / (foot[side] as Vector3).distance_to(foot[next])
		var pw: float = 0.06 / (foot[side] as Vector3).distance_to(roof[side])
		for n in cuts.size() - 1:
			var u0: float = cuts[n]
			var u1: float = cuts[n + 1]
			var w0 := u0 + pu * (1.0 if n == 0 else 0.5)
			var w1 := u1 - pu * (1.0 if n == cuts.size() - 2 else 0.5)
			if w1 < w0 + 0.01:
				w0 = 0.5 * (u0 + u1)
				w1 = w0
			var a := [spot.call(u0, 0.0), spot.call(u1, 0.0), spot.call(u1, 1.0), spot.call(u0, 1.0)]
			var b := [spot.call(w0, 0.6 * pw), spot.call(w1, 0.6 * pw), spot.call(w1, 1.0 - pw), spot.call(w0, 1.0 - pw)]
			for j in 4:
				var q := [a[j], a[(j + 1) % 4], b[(j + 1) % 4], b[j]]
				if n == door and j == 0:                    # under its window, a door's own
					_piece = DOOR_NAMES[0 if side == 1 else 1]
				_face("paint", q, out)
				_face("inside", q.map(func(c: Vector3) -> Vector3: return c - out * 0.015), -out)
				_piece = ""
			if w1 > w0:
				if n == door:                               # a door has a frame about its glass, which goes with it
					_piece = DOOR_NAMES[0 if side == 1 else 1]
					var du := minf(0.3 * (w1 - w0), 0.35 * pu)
					var dw := 0.4 * pw
					var c := [spot.call(w0 + du, 0.6 * pw), spot.call(w1 - du, 0.6 * pw), spot.call(w1 - du, 1.0 - pw - dw), spot.call(w0 + du, 1.0 - pw - dw)]
					for j in [1, 2, 3]:
						var q := [b[j], b[(j + 1) % 4], c[(j + 1) % 4], c[j]]
						_face("trim", q.map(func(k: Vector3) -> Vector3: return k - out * 0.004), out)
						_face("trim", q.map(func(k: Vector3) -> Vector3: return k - out * 0.016), -out)
					b = c
				_face("glass", b.map(func(c: Vector3) -> Vector3: return c - out * 0.008), out)
				_piece = ""


## Where on it something can be bolted: its hood, and its back, the floor of a bed or the lid of a trunk (the roof, as it is made).
func _surfaces() -> void:
	var outside := func(name: String, from: float, to: float) -> void:
		var at := _stations([from, to]).filter(func(s: float) -> bool: return s >= from - 0.001 and s <= to + 0.001)
		_surface(name, at.map(func(s: float) -> Vector2: return Vector2(s, _on(_top, s))), at.map(func(s: float) -> float: return _ring(s)[2].x).min())
	outside.call(BoltedThings.HOOD, p["nose"].x + 0.1, p["cowl"].x - 0.03)
	match String(v["back"]):
		"bed":
			var bed: Array = _wells()[-1]
			_surface(BoltedThings.BACK, [Vector2(bed[0], bed[3]), Vector2(bed[1], bed[3])], bed[2], true)
		"flatbed":
			var y := _flat_floor() + 0.06
			_surface(BoltedThings.BACK, [Vector2(ends_at + 0.29, y), Vector2(p["tail"].x - 0.05, y)], half - 0.03, true)
		"closed":
			if p["tail"].x - p["deck"].x > 0.45:
				outside.call(BoltedThings.BACK, p["deck"].x + 0.03, p["tail"].x - 0.12)


## A line from front to back, (s, y), and half the width there.
func _surface(name: String, line: Array, wide: float, walls: bool = false) -> void:
	it.surfaces.append({"on": name, "line": PackedVector2Array(line.map(func(at: Vector2) -> Vector2: return Vector2(at.x - 0.5 * base, at.y))),
		"half": wide, "walls": walls})


## Where the doors are along the sides: [from, to].
func _door() -> Array[float]:
	var from := maxf(p["cowl"].x + 0.12, arches[0][2] + 0.09)
	var to := float(seats_of(v)["s"]) + 0.4
	return [from, minf(maxf(to, from + 0.6), p["deck"].x - 0.06)]


## The dashboard: a lip along its top, two dials before the driver, knobs, and a glove box before the passenger.
func _dash() -> void:
	var s: float = _cab[0]
	var x: float = _cab[2]
	var top := _on(_top, s)
	var low := _dash_foot()
	var far: float = seats_of(v)["x"]
	_box("trim", Vector3(0, top + 0.012, s - 0.02), Vector3(2.0 * x - 0.02, 0.05, 0.1))
	var dials := Vector3(far, top + 0.06, s - 0.03)
	_box("trim", dials, Vector3(0.4, 0.13, 0.14), -12.0)
	var turn := Basis(Vector3.RIGHT, deg_to_rad(-12.0))
	for g: float in [-1.0, 1.0]:
		_round(["bright", "bright", "tire"], dials + turn * Vector3(g * 0.09, 0.0, 0.07), turn * Vector3(0, 0, 1), [[0.0, 0.052], [0.008, 0.052], [0.008, 0.043], [0.002, 0.0]], 8)
	var y := 0.5 * (top - 0.02 + low)
	_box("inside", Vector3(-far, y, s + 0.004), Vector3(0.42, 0.62 * (top - low), 0.012))
	_box("bright", Vector3(-far, y + 0.22 * (top - low), s + 0.014), Vector3(0.08, 0.018, 0.015))
	for i in 3:
		_round(["bright"], Vector3(0.07 * (i - 1), y, s), Vector3(0, 0, 1), [[0.0, 0.017], [0.022, 0.017], [0.022, 0.0]], 6)


## Where the steering wheel is: {"middle", "way": out of it, toward the driver, "radius", "tip": how far that points up, in degrees}.
## The lower the seat, the more upright the wheel, and the nearer, its driver leaning back.
func _wheel_at() -> Dictionary:
	var at := seats_of(v)
	var f := clampf((float(at["y"]) - FLOOR - 0.08) / 0.34, 0.0, 1.0)         # from the lowest seat to the highest
	var tip := lerpf(WHEEL_TIPS[0], WHEEL_TIPS[1], f)
	return {"middle": Vector3(at["x"], rail + float(at["y"]) + lerpf(WHEEL_UP[0], WHEEL_UP[1], f), float(at["s"]) - lerpf(WHEEL_AHEAD[0], WHEEL_AHEAD[1], f)),
		"way": Vector3(0, sin(deg_to_rad(tip)), cos(deg_to_rad(tip))), "radius": WHEEL_WIDE if f < 0.5 else WHEEL_WIDE + 0.02, "tip": tip}


## The steering wheel, a piece that turns about its column, and the column to the dashboard.
func _steering() -> void:
	var at := _wheel_at()
	var c: Vector3 = at["middle"]
	var n: Vector3 = at["way"]
	var up := Vector3.RIGHT.cross(n) * -1.0
	var far: float = at["radius"]
	var pivot := _at(c.x, c.y, c.z)
	it.pieces.append(ObjectShape.clean_piece({"name": STEERING, "pivot": [_r(pivot.x), _r(pivot.y), _r(pivot.z)], "motion": ObjectShape.SPIN, "axis": "deep", "tip": at["tip"]}))
	_rod("metal", c - n * 0.03, c - n * minf((c.z - _foot_at()) / n.z, (c.y - float(_cab[3])) / maxf(n.y, 0.01)), 0.028, 6)
	_piece = STEERING
	const SIDES := 14
	const THICK := 0.017
	var ring := func(i: int, k: int) -> Vector3:
		var a := TAU * i / SIDES
		var b := TAU * k / 5.0
		return c + (Vector3.RIGHT * cos(a) + up * sin(a)) * (far + THICK * cos(b)) + n * THICK * sin(b)
	for i in SIDES:
		var mid := c + (Vector3.RIGHT * cos(TAU * (i + 0.5) / SIDES) + up * sin(TAU * (i + 0.5) / SIDES)) * far
		for k in 5:
			var q := [ring.call(i, k), ring.call(i + 1, k), ring.call(i + 1, k + 1), ring.call(i, k + 1)]
			_face("tire", q, (q[0] + q[1] + q[2] + q[3]) / 4.0 - mid)
	_round(["trim"], c - n * 0.045, n, [[0.0, 0.0], [0.0, 0.045], [0.04, 0.045], [0.05, 0.03], [0.05, 0.0]], 8)
	for a: float in [0.0, PI, -0.5 * PI]:                    # its spokes
		var way := Vector3.RIGHT * cos(a) + up * sin(a)
		var wide := n.cross(way) * 0.014
		for side: float in [1.0, -1.0]:
			var off := n * (0.005 * side - 0.012)
			_face("bright", [c + way * 0.035 + wide + off, c + way * far + wide + off, c + way * far - wide + off, c + way * 0.035 - wide + off], n * side)
	_piece = ""


func _seats() -> void:
	var at := seats_of(v)
	var wheel := _wheel_at()
	var y: float = rail + at["y"]
	var tip := LEAN if at["low"] else 8.0
	var wide := minf(0.62, 1.4 * float(at["x"]))
	var names := ["Driver", "Passenger", "Back left", "Back right"]
	for row in int(at["rows"]):
		var s: float = at["s"] + ROW * row
		for g: float in [1.0, -1.0]:                      # +x is the driver's left, where the wheel is
			var x: float = g * at["x"]
			_box("seat", Vector3(x, y - 0.07, s - 0.05), Vector3(wide, 0.14, 0.52))
			_box("seat", Vector3(x, y + 0.26, s + 0.27), Vector3(wide, 0.6, 0.12), tip)
			var place := _at(x, y, s)
			var spot := {"name": names[2 * row + (0 if g > 0.0 else 1)], "kind": ObjectShape.SEAT, "place": [_r(place.x), _r(place.y), _r(place.z)],
				"floor": _r((float(at["y"]) - float(at["floor"])) / FigureAxes.UNIT), "lean": LEAN if at["low"] else 0.0}
			if row == 0 and g > 0.0:                      # the driver's hands, left and right on the wheel's rim
				spot["hands"] = {"on": STEERING, "tip": wheel["tip"]}
				for side: String in ["R", "L"]:
					var hand := _at((wheel["middle"] as Vector3).x + (float(wheel["radius"]) if side == "L" else -float(wheel["radius"])), (wheel["middle"] as Vector3).y, (wheel["middle"] as Vector3).z)
					spot["hands"][side] = [_r(hand.x), _r(hand.y), _r(hand.z)]
			it.spots.append(ObjectShape.clean_spot(spot))


# --------------------------------------------------------------------------------------------- what is on it ---

func _front() -> void:
	var s: float = p["nose"].x
	var foot: float = rail + p["sill"].y
	var tall: float = p["nose"].y - p["sill"].y
	var x := half - 0.16
	var y := foot + tall * clampf(0.68 - 2.0 * (tall - 0.8), 0.48, 0.68)
	match String(v["face"]):
		"slot":
			_lamps(0.72 * x, y, s, 0.1)
			_box("tire", Vector3(0, y - 0.02, s - 0.005), Vector3(0.62 * x, 0.1, 0.05))
		"bars":
			var high := clampf(0.68 * tall - 0.2, 0.2, 0.62)
			var mid := foot + 0.8 * tall - 0.5 * high
			_lamps(0.82 * x, mid if tall < 0.85 else y, s, 0.12)
			_box("tire", Vector3(0, mid, s), Vector3(1.1 * x, high, 0.05))
			for i in 7:
				_box("bright", Vector3((i - 3.0) / 3.0 * 0.46 * x, mid, s - 0.035), Vector3(0.045, 0.94 * high, 0.03))
		"wide":
			y = foot + 0.6 * tall
			_box("tire", Vector3(0, y, s - 0.005), Vector3(1.9 * x, 0.24, 0.07))
			for far: float in [0.8, 0.55]:
				_lamps(far * x, y, s - 0.03, 0.095)
			for i in 3:
				_box("bright", Vector3(0, y - 0.06 + 0.06 * i, s - 0.045), Vector3(0.7 * x, 0.018, 0.02))
	var heavy: bool = v["bumpers"] == "heavy"
	var thick := Vector3(2.0 * half - (0.12 if heavy else 0.24), 0.2 if heavy else 0.1, 0.15 if heavy else 0.11)
	_box("trim" if heavy else "bright", Vector3(0, foot + (0.12 if heavy else 0.27) * tall, s - 0.06), thick)
	if v["back"] != "flatbed":
		_box("trim" if heavy else "bright", Vector3(0, foot + (0.16 if heavy else 0.3) * tall, ends_at + 0.04), thick * Vector3(1, 0.8, 0.8))


func _lamps(x: float, y: float, s: float, size: float) -> void:
	for g: float in [-1.0, 1.0]:
		_round(["bright", "bright", "lamp"], Vector3(g * x, y, s), Vector3(0, 0, -1), [[-0.05, 1.15 * size], [0.03, 1.15 * size], [0.03, 0.87 * size], [0.045, 0.0]], 8)


func _rear() -> void:
	var s := ends_at
	var q := _ring(s)
	if v["back"] == "flatbed":
		return
	var y := lerpf(q[0].y, q[1].y, 0.72)
	if v["face"] == "wide":                               # three each side, or one wide one on a large car
		if v["frame"] == "large":
			_boxes("tail lamp", Vector3(0.6 * q[1].x, y, s + 0.005), Vector3(0.5 * q[1].x, 0.13, 0.05))
		else:
			for i in 3:
				_boxes("tail lamp", Vector3((0.45 + 0.17 * i) * q[1].x, y, s + 0.005), Vector3(0.1, 0.17, 0.05))
	else:
		_boxes("tail lamp", Vector3(q[1].x - 0.12, y - 0.04, s + 0.005), Vector3(0.12, 0.19, 0.05))
	if v["extra"] == "spoiler" and v["back"] == "closed":
		_box("paint", Vector3(0, rail + p["tail"].y + 0.05, s - 0.18), Vector3(2.0 * q[2].x, 0.035, 0.24), 10.0)
		_boxes("paint", Vector3(0.7 * q[2].x, rail + p["tail"].y + 0.01, s - 0.18), Vector3(0.05, 0.08, 0.14))


func _trim() -> void:
	var door := _door()
	var foot: float = rail + p["sill"].y
	const WIDE := 0.018
	_piece = _DOORS
	for s: float in [door[0], door[1] - WIDE]:                 # the doors' seams, handles and mirrors
		_side("tire", _strip(s, s + WIDE, foot + DOOR_FOOT, 9.0), 0.005)
	_side("tire", _strip(door[0], door[1], foot + DOOR_FOOT, foot + DOOR_FOOT + WIDE), 0.005)
	var y := _ring(door[1])[1].y - 0.03
	_boxes("bright", Vector3(_side_x(door[1] - 0.14, y) + 0.01, y, door[1] - 0.14), Vector3(0.03, 0.03, 0.15))
	var by := maxf(p["cowl"].x + 0.3, door[0] + 0.05)
	_boxes("paint", Vector3(_ring(by)[2].x + 0.07, _on(_top, by) + 0.07, by), Vector3(0.17, 0.11, 0.07))
	_piece = ""
	var cowl: Vector2 = p["cowl"]
	if v["stripe"] == "hood":
		var from: float = p["nose"].x + 0.1
		var to: float = cowl.x
		if v["hood"] == "scoop":                            # as far as what is on the hood
			to = maxf(from + 0.1, cowl.x - 0.7)
		elif v["hood"] == "open" and v["frame"] != "tiny":
			to = _wells()[0][0]
		var at := _stations([from, to]).filter(func(s: float) -> bool: return s >= from - 0.001 and s <= to + 0.001)
		for i in at.size() - 1:
			var y0 := _on(_top, at[i]) + 0.005
			var y1 := _on(_top, at[i + 1]) + 0.005
			_pair("stripe", [Vector3(0.08, y0, at[i]), Vector3(0.3, y0, at[i]), Vector3(0.3, y1, at[i + 1]), Vector3(0.08, y1, at[i + 1])], Vector3.UP)
	if v["hood"] == "scoop":
		var s := cowl.x - 0.4
		var slope := rad_to_deg(atan2(_on(_top, s - 0.2) - _on(_top, s + 0.2), 0.4))
		_box("paint", Vector3(0, _on(_top, s) + 0.035, s), Vector3(0.62, 0.12, 0.75), slope, Vector2(0.8, 0.75))
		_box("tire", Vector3(0, _on(_top, s - 0.36) + 0.05, s - 0.335), Vector3(0.48, 0.06, 0.05), slope)
	if v["extra"] == "roll bar" and v["back"] == "bed":
		var top: float = rail + p["roof_back"].y + 0.06
		var s: float = p["deck"].x + 0.2
		var x := half - 0.2
		for g: float in [-1.0, 1.0]:
			_rod("metal", Vector3(g * x, rail + bed_floor(v), s), Vector3(g * x, top, s), 0.035, 6)
		_rod("metal", Vector3(-x - 0.03, top, s), Vector3(x + 0.03, top, s), 0.035, 6)
	_exhausts()


## Its exhaust pipes, each with the point its smoke comes out at.
func _exhausts() -> void:
	var foot: float = rail + p["sill"].y
	match String(v["exhaust"]):
		"back":
			var s: float = p["tail"].x
			var y := maxf(0.14, minf(foot + 0.02, rail - 0.05))
			for g: float in ([1.0, -1.0] if v["frame"] in ["medium", "large"] else [-1.0]):
				_rod("metal", Vector3(g * 0.55 * half, y, s - 0.5), Vector3(g * 0.55 * half, y, s + 0.13), 0.04)
				_outlet(Vector3(g * 0.55 * half, y, s + 0.13), "+y")
		"sides":
			var s0: float = arches[0][2] + 0.12
			var s1: float = base - arch_radius(r[1]) - 0.1
			for g: float in [1.0, -1.0]:
				var x := g * (half - 0.03)
				for k in 3:
					_rod("bright", Vector3(x - g * 0.1, foot + 0.38 - 0.05 * k, s0 + 0.2 * k), Vector3(x, foot + 0.03, s0 + 0.3 + 0.12 * k), 0.045, 6)
				_rod("bright", Vector3(x, foot + 0.01, s0 + 0.2), Vector3(x, foot + 0.01, s1), 0.07)
				_outlet(Vector3(x, foot + 0.01, s1), "+y")
		"stack":
			var s: float = ends_at + 0.12 if v["back"] != "closed" else p["cowl"].x - 0.12
			var x := -(half - 0.17)
			var y: float = rail + maxf(p["roof_back"].y, p["roof_front"].y) + 0.4
			if v["back"] == "bed":
				s = p["deck"].x + 0.14
			_rod("metal", Vector3(x, rail, s), Vector3(x, y, s), 0.06)
			_rod("bright", Vector3(x, rail + 0.6, s), Vector3(x, y - 0.55, s), 0.1)
			_outlet(Vector3(x, y, s), "+z")


func _outlet(at: Vector3, way: String) -> void:
	var q := _at(at.x, at.y, at.z)
	it.outlets.append(ItemPoints.clean_outlet({"kind": "exhaust", "on": "", "place": [_r(q.x), _r(q.y), _r(q.z)], "way": way}))


func _flat_floor() -> float:
	return maxf(rail + (bed_floor(v) if v["frame"] == "tiny" else 0.2), 2.0 * r[1] + 0.1)


## A truck's bed: its floor over the wheels, its sides as high as the outline's tail.
func _flatbed() -> void:
	var s0 := ends_at + 0.24
	var s1: float = p["tail"].x
	var y0 := _flat_floor()
	var y1: float = maxf(rail + p["tail"].y, y0 + 0.2)
	var x := half + 0.02
	var mid := 0.5 * (s0 + s1)
	var y := 0.5 * (y0 + y1)
	_box("inside", Vector3(0, y0 + 0.03, mid), Vector3(2.0 * x, 0.06, s1 - s0))
	_boxes("trim", Vector3(FRAME[v["frame"]]["rails"], 0.5 * (rail + 0.07 + y0), mid), Vector3(0.08, maxf(0.02, y0 - rail - 0.07), s1 - s0 - 0.1))
	_boxes("trim", Vector3(x - 0.025, y, mid), Vector3(0.05, y1 - y0, s1 - s0))
	for s: float in [s0 + 0.025, s1 - 0.025]:
		_box("trim", Vector3(0, y, s), Vector3(2.0 * x - 0.1, y1 - y0, 0.05))
	var posts := maxi(3, roundi((s1 - s0) / 0.75) + 1)
	for i in posts:
		_boxes("metal", Vector3(x + 0.02, y, lerpf(s0 + 0.04, s1 - 0.04, i / float(posts - 1))), Vector3(0.05, y1 - y0 + 0.02, 0.07))
	if v["stripe"] in ["band", "low"]:
		_boxes("stripe", Vector3(x + 0.002, y0 + 0.45 * (y1 - y0), mid), Vector3(0.012, 0.24 * (y1 - y0), s1 - s0 - 0.01))
	_boxes("tail lamp", Vector3(x - 0.15, y0 + 0.1, s1 + 0.005), Vector3(0.22, 0.1, 0.04))


static func _r(x: float) -> float:
	return snappedf(x, 0.001)


# --------------------------------------------------------------------------------------------- for the game ---

## The frame, or the body, alone, as an object of its own (ObjectGlb writes each): the frame with its wheels and mount, the body
## with its seats and exhausts, from the point it sits on the frame by.
static func half_of(item: GarmentItem, which: String) -> GarmentItem:
	var out := GarmentItem.new()
	out.id = item.id + "_" + which
	out.name = item.name
	out.slot = GarmentItem.OBJECT
	out.roles = item.roles
	out.palettes = item.palettes
	out.finishes = item.finishes
	var down := 0.0 if which == OF_FRAME else rail_of(item.vehicle) / FigureAxes.UNIT
	for part: Dictionary in item.parts:
		if part["of"] != which:
			continue
		var mine := part.duplicate()
		if down != 0.0:
			mine["faces"] = (part["faces"] as Array).map(func(flat: PackedFloat64Array) -> PackedFloat64Array:
				var moved := flat.duplicate()
				for k in range(2, moved.size(), 3):
					moved[k] -= down
				return moved)
		out.parts.append(mine)
	for piece: Dictionary in item.pieces:
		if (String(piece["name"]) in WHEEL_NAMES) == (which == OF_FRAME):
			var mine := piece.duplicate(true)
			mine["pivot"][2] -= down
			out.pieces.append(mine)
	if which == OF_FRAME:
		out.engines = item.engines
	else:
		out.clips = item.clips
		for list: Array in [[item.spots, out.spots], [item.outlets, out.outlets]]:
			for thing: Dictionary in list[0]:
				var mine := thing.duplicate(true)
				mine["place"][2] -= down
				if mine.has("hands"):
					for side: String in ["R", "L"]:
						mine["hands"][side][2] -= down
				list[1].append(mine)
	return out


## What the .json says of a vehicle beyond an object's facts, in meters and kg and Godot's axes: "frame", what the frame's file is and
## how it stands on its wheels, and "body", what the body's file is, the frames it goes on (their size; each wheel arch's radius, front and
## rear, and how high its middle is over the frame; where the engine's shaft ends, over the frame and along it), and boxes to bump into.
static func facts_of(item: GarmentItem) -> Dictionary:
	var values := item.vehicle
	var at := settled(values)
	var long: float = FRAME[values["frame"]]["base"]
	var high := rail_of(values)
	var wheels := []
	for i in 4:
		var front := i < 2
		var cm: int = values["front_wheels" if front else "rear_wheels"]
		var tires: String = values["front_tires" if front else "rear_tires"]
		wheels.append({"name": WHEEL_NAMES[i], "place": ObjectGlb._three(ObjectGlb.to_godot(ObjectShape.pivot_of(item.pieces[i]))), "radius": 0.005 * cm,
			"width": wheel_width(cm, tires), "tires": tires, "steers": front, "drives": not front or values["ride"] == "high", "travel": TRAVEL[values["ride"]]})
	var name := ObjectGlb.base_name(item.id)
	var frame := {"file": name + "-frame", "size": values["frame"], "wheelbase": long, "body_at": [0.0, ObjectGlb._r(high), 0.0],
		"clearance": ObjectGlb._r(high + at["sill"].y), "shaft": ObjectGlb._three(ObjectGlb.to_godot(ObjectShape.place_of(item.engines[0]))), "wheels": wheels}
	if values["hitch"] == "ball":
		frame["hitch"] = ObjectGlb._three(hitch_of(values))
	var box := func(s0: float, s1: float, y0: float, y1: float, wide: float) -> Dictionary:
		return {"middle": [0.0, ObjectGlb._r(0.5 * (y0 + y1)), ObjectGlb._r(0.5 * (s0 + s1 - long))], "size": [ObjectGlb._r(wide), ObjectGlb._r(y1 - y0), ObjectGlb._r(s1 - s0)]}
	var half_wide: float = FRAME[values["frame"]]["half"]
	var radii := [0.005 * float(values["front_wheels"]), 0.005 * float(values["rear_wheels"])]
	var body := {"file": name + "-body", "frame": values["frame"], "arches": radii.map(func(r0: float) -> Array: return [ObjectGlb._r(arch_radius(r0)), ObjectGlb._r(r0 - high)]),
		"shaft": [ObjectGlb._r(ObjectGlb.to_godot(ObjectShape.place_of(item.engines[0])).y - high), ObjectGlb._r(ObjectGlb.to_godot(ObjectShape.place_of(item.engines[0])).z)], "steers": WHEEL_TURNS,
		"boxes": [box.call(at["nose"].x, at["tail"].x, at["sill"].y, maxf(at["cowl"].y, at["deck"].y), 2.0 * half_wide),
			box.call(at["roof_front"].x - 0.15, at["roof_back"].x + 0.05, at["cowl"].y, at["roof_back"].y + 0.05, 2.0 * half_wide - 0.3)]}
	return {"kg": weight_of(values), "frame": frame, "body": body}
