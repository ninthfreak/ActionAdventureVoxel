@tool
class_name EngineShape
extends RefCounted

## An engine, made from a handful of values (SPEC.md section 7.16; owner, 2026-12: "a parametric way to build them"). It is
## an object (ObjectShape), of a kind that keeps its values (GarmentItem.engine) and has its parts, moving pieces, clip and
## exhausts made from them by one rule, here, each time a value changes or a game file is read: none is moved by hand.
##
##   layout     inline, vee or flat (horizontally opposed)
##   cylinders  COUNTS: as many as that layout is made with
##   bore       how wide a cylinder is, in cm (BORES): everything is measured in it, so a size is the same engine bigger. A
##              single as wide as OPEN_WHEELS has two open flywheels, a smaller one a fan in a cover and a pull start
##   valves     pushrod (a narrow cover; the rods show on air cooling), sohc (a cam over each bank: a cover all along it, and
##              a case for its chain up the front) or dohc (two of them side by side, the plugs down the middle)
##   cooling    air (fins) or water (a smooth block, hoses; a single has a hopper of water round its cylinder)
##   fuel       the grade: standard, spec or duty (compression: no plugs), its cap in the grade's color and shape
##   feed       injection, or a carburetor, which duty oil never has
##   mount      feet (its own tank, and a radiator if it is water cooled), or bare, to go in a machine
##
## Made round its crank, which lies along y, the pulleys (a small single's fan) at the front, then set in the middle of its
## blocks: where the crank is then is its piece "Crank". Its shaft comes out at the back, farther than anything else of it: the
## shaft's end is the point it is mounted by (its outlet "shaft"). Its clip "Running" is one whole cycle, two turns of the
## crank, and does not run by itself: the game starts it (EngineMount).
##
## It is one of five sizes (ROOMS; owner, 2026-12: small, medium, large, huge; 2027-01: giant, for what stays where it is built), worked out, never chosen: the smallest whose
## room it does not stick out of. A room is a box back from the shaft's end, the shaft in the middle of its width and "up" over
## its floor. A mount in equipment has a size too, and takes an engine of that size or any smaller one. On feet, an engine
## stands as high as its size's shaft does; bare, the game's stand makes up what is left.
##
## Wider than 30 cm (HOUSE), it is an engine house's: on feet it stands on a solid base down to the floor, and it is set in its blocks by
## its shaft, whose end is the end of them, in the middle of an odd number of blocks, so that it meets a shaft in a wall. None of that
## touches a smaller engine, one of the size "giant" too: maps hold their codes.

const INLINE := "inline"
const VEE := "vee"
const FLAT := "flat"
const LAYOUTS: Array[String] = [INLINE, VEE, FLAT]
const COUNTS := {INLINE: [1, 2, 3, 4, 5, 6, 8], VEE: [2, 4, 6, 8, 10, 12], FLAT: [2, 4, 6, 8, 12]}
const BORES: Array = [5.0, 6.5, 8.0, 9.0, 10.0, 11.5, 13.0, 16.0, 20.0, 25.0, 30.0, 45.0, 60.0]
const HOUSE := 30.0                   ## cm of bore: wider, it is built in an engine house
const MOST_BLOCKS := 11               ## an engine is this many blocks each way at most (any other object ObjectShape.MAX_BLOCKS)
const VALVES: Array[String] = ["pushrod", "sohc", "dohc"]
const COOLINGS: Array[String] = ["air", "water"]
const FUELS: Array[String] = ["standard", "spec", "duty"]
const FEEDS: Array[String] = ["injection", "carburetor"]
const MOUNTS: Array[String] = ["feet", "bare"]
const CHOICES := {"layout": LAYOUTS, "bore": BORES, "valves": VALVES, "cooling": COOLINGS, "fuel": FUELS, "feed": FEEDS, "mount": MOUNTS}
const START := {"layout": INLINE, "cylinders": 1, "bore": 6.5, "valves": "pushrod", "cooling": "air", "fuel": "standard", "feed": "carburetor", "mount": "feet"}
const PLACE_NAME := "Engine"            ## a mount for one, in another object
const SIZES := EngineMount.SIZES
const SIZE_LABELS := {"small": "Small", "medium": "Medium", "large": "Large", "huge": "Huge", "giant": "Giant"}
## Each size's room, in meters: how wide, how deep back from the shaft's end, how tall, and how far up the shaft is in it.
const ROOMS := {"small": {"wide": 0.56, "deep": 0.55, "tall": 0.59, "up": 0.19}, "medium": {"wide": 0.9, "deep": 1.33, "tall": 0.97, "up": 0.3},
	"large": {"wide": 1.56, "deep": 2.43, "tall": 1.6, "up": 0.6}, "huge": {"wide": 2.22, "deep": 4.4, "tall": 3.2, "up": 0.9},
	"giant": {"wide": 5.8, "deep": 11.0, "tall": 6.1, "up": 2.5}}
const MOST_TURNS := 1000.0
const MOST_KW := 5000.0
## The power rules (owner, 2026-12: "simple engine power rules. We'll revise them later"): all of them are these numbers.
## The people of this world are the best there are at engines, the air is 30% oxygen (a third more fuel burned to the liter), and Spec is a
## fuel better than any of ours: engines here match today's best and pass them. Never measure them against the 1940s.
## How fast the pistons go at full power, in meters a second, by the valves; a single is a slow, steady utility motor, and Duty oil burns
## slowly: times these. How hard each fuel pushes on the pistons, in bar, over the whole cycle. How fast they go when it idles.
const PISTON_SPEED := {"pushrod": 17.0, "sohc": 19.0, "dohc": 21.0}
const SINGLE_SPEED := 0.4
const DUTY_SPEED := 0.6
const PRESSURE := {"standard": 13.0, "spec": 16.0, "duty": 14.0}
const IDLE_SPEED := 2.5
const HP := 1.341                     ## to a kW
const OPEN_WHEELS := 9.0              ## cm of bore
const CODE := "engine-"               ## how an engine's code begins (code_of), and its letter for each layout
const KINDS := {INLINE: "i", VEE: "v", FLAT: "f"}
const CRANK := "Crank"
const FAN := "Fan"
const MAGNETO := "Magneto"
const RUN := "Running"
const MADE: Array[String] = ["parts", "pieces", "clips", "outlets", "spots", "blocks_size"]    ## what of an item is made here
const MOST_KEPT := 200
const RUN_TIME := 1.2                 ## seconds (so 100 rpm), and how many times each goes round in it: a whole four-stroke cycle
const TURNS := {CRANK: 2, FAN: 3, MAGNETO: 4}
const PAINT := {"iron": "cool gray 3", "paint": "brown 3", "steel": "sage 2", "bright": "cool gray 4", "exhaust": "warm gray 3", "rubber": "sage 1", "slots": "warm gray 1", "lead": "brown 5"}
const CAPS := {"standard": ["standard cap", "blue 5"], "spec": ["spec cap", "purple 2"], "duty": ["duty cap", "green 4"]}
const BOLD := 1.1                     ## an engine is drawn this much bigger than its bore makes it (owner, 2027-01: "10% larger than real-world
                                      ## scale"), and its covers, fan, rails, pipes, hoses and filters are bigger still, to read from afar
const DECK := 2.45                    ## bores from the crank to the top of the block
const HEAD := 3.2                     ## to the top of the head
const COVER := 3.97                   ## and of its cover
static var _made := {}                 ## an engine's values, as text -> MADE, as made from them, and its "size" and "over"

static var _lock := Mutex.new()

var it: GarmentItem
var v: Dictionary
var b: float                          ## the bore
var m: int                            ## cylinders in a bank
var pitch: float
var long: float                       ## the block's length
var lift: float                       ## the crank's height
var ends := []                        ## its lowest and highest corners
var on := ""                          ## the piece the parts being made are in
var air: bool
var feet: bool
var house: bool                       ## wider than HOUSE

static func make(id: String, name: String, raw: Dictionary = START) -> GarmentItem:
	var item := ObjectShape.make(id, name)
	item.palettes = {GarmentItem.DEFAULT_PALETTE: {}}
	item.engine = clean(raw)
	build(item)
	return item


## An engine's values as the file keeps them, whatever was read: each one of those there are, and none that do not go
## together (a count its layout has not: the nearest it has; duty oil is injected).
static func clean(raw: Variant) -> Dictionary:
	var from: Dictionary = raw if raw is Dictionary else {}
	var out := {}
	for key: String in CHOICES:
		var value: Variant = from.get(key, START[key])
		if key == "bore":
			out[key] = nearest(BORES, float(value) if value is float or value is int else float(START[key]))
		else:
			out[key] = String(value) if value is String and String(value) in CHOICES[key] else String(START[key])
	var n: Variant = from.get("cylinders", START["cylinders"])
	out["cylinders"] = int(nearest(COUNTS[out["layout"]], float(n) if n is float or n is int else 1.0))
	if out["fuel"] == "duty":
		out["feed"] = "injection"
	return out


## The one of these nearest a number; of two as near, the greater.
static func nearest(list: Array, to: float) -> Variant:
	var out: Variant = list[0]
	for value: Variant in list:
		if absf(float(value) - to) <= absf(float(out) - to):
			out = value
	return out


## A mount in an object (GarmentItem.engines), as the file keeps it, whatever was read: the biggest size it takes, the engine it
## comes with ("": none), in which of its palettes ("": its first), the piece it is on ("": the body), where the end of an
## engine's shaft comes, in the figure's units, which way the engine's front goes, by quarter turns (as a spot's facing: the
## shaft points the other way), which of the object's clips the engine drives ("": none), how many turns of the shaft one
## round of that clip takes, and how much power it takes to move it.
static func clean_place(raw: Dictionary) -> Dictionary:
	var size := String(raw.get("size", ""))
	return {"size": size if size in SIZES else "medium", "engine": String(raw.get("engine", "")), "palette": String(raw.get("palette", "")),
		"on": String(raw.get("on", "")), "place": HeldItemShape._numbers(raw.get("place"), [0.0, 0.0, 0.0]),
		"facing": ObjectShape.wrap_facing(snappedf(ObjectShape._number(raw.get("facing"), 0.0), 90.0)), "clip": String(raw.get("clip", "")),
		"turns": clampf(ObjectShape._number(raw.get("turns"), 1.0), 0.1, MOST_TURNS),
		"needs_kw": snappedf(clampf(ObjectShape._number(raw.get("needs_kw"), 0.0), 0.0, MOST_KW), 0.1)}


## Set an object's mounts right: a clip is driven by one of them, goes round and round, and does not run by itself.
static func tidy_mounts(item: GarmentItem) -> void:
	var driven := {}
	for mount in item.engines:
		var k := ObjectClips.clip_index(item, String(mount["clip"]))
		if k < 0 or driven.has(k):
			mount["clip"] = ""
			continue
		driven[k] = true
		item.clips[k]["loop"] = true
		item.clips[k]["runs"] = false


## The size of an engine: the smallest it fits. "" for one that is too big for any.
static func size_of(item: GarmentItem) -> String:
	return String(_made_of(item)["size"])


## What keeps an engine from the size below its own ("12 cm too wide"), or, with no size, from the biggest: "" for a small one.
static func over_of(item: GarmentItem) -> String:
	return String(_made_of(item)["over"])


## Where the end of an engine's shaft is, in its own units; and in another object, as an engine's node there goes by it.
static func shaft_of(item: GarmentItem) -> Vector3:
	for outlet in item.outlets:
		if String(outlet["kind"]) == ItemPoints.SHAFT:
			return ItemPoints.place_of(outlet)
	return Vector3.ZERO


## Whether a mount takes an engine: one of its own size or smaller.
static func takes(mount: Dictionary, engine: GarmentItem) -> bool:
	return EngineMount.fits({"size": mount["size"]}, {"engine": {"size": size_of(engine)}})


## The corners of a size's room from the shaft's end, in the figure's units, the engine's front at -y: [lowest, highest].
static func room(size: String) -> Array:
	var r: Dictionary = ROOMS[size]
	return [Vector3(-0.5 * r["wide"], -r["deep"], -r["up"]) / FigureAxes.UNIT, Vector3(0.5 * r["wide"], 0.0, r["tall"] - r["up"]) / FigureAxes.UNIT]


## How many of an object's parts are in the room a mount keeps for its engine, everything at rest.
static func in_room(item: GarmentItem, mount: Dictionary) -> int:
	const TOUCH := 0.1                                       # what only touches the room is not in it
	var ends := room(String(mount["size"]))
	var turn := Basis(Vector3(0, 0, 1), deg_to_rad(float(mount["facing"])))
	var middle: Vector3 = ObjectShape.place_of(mount) + turn * (0.5 * (ends[0] + ends[1]))
	var half: Vector3 = 0.5 * (ends[1] - ends[0]) - Vector3.ONE * TOUCH
	var planes: Array[Plane] = []
	for k in 3:
		for s: float in [-1.0, 1.0]:
			var way := Vector3.ZERO
			way[k] = s
			planes.append(Plane(turn * way, middle + turn * (way * half[k])))
	var out := 0
	for part in item.parts:
		for flat: PackedFloat64Array in HeldItemShape.part_polygons(part):
			var left := PackedVector3Array()
			for k in range(0, flat.size(), 3):
				left.append(Vector3(flat[k], flat[k + 1], flat[k + 2]))
			for plane in planes:
				left = Geometry3D.clip_polygon(left, plane) if left.size() > 2 else PackedVector3Array()
			if left.size() > 2:
				out += 1
				break
	return out


## Each place's node's name, in their order: "Engine", "Engine 2", ..., none of them a piece's or a spot's.
static func place_names(it: GarmentItem) -> Array[String]:
	var out: Array[String] = []
	for _place in it.engines:
		var name := PLACE_NAME
		var n := 2
		while out.has(name) or ObjectShape.piece_index(it, name) >= 0 or ObjectShape.spot_index(it, name) >= 0:
			name = "%s %d" % [PLACE_NAME, n]
			n += 1
		out.append(name)
	return out


## What it sweeps, in liters: its stroke is its bore.
static func liters(values: Dictionary) -> float:
	return PI / 4.0 * pow(float(values["bore"]), 3.0) * int(values["cylinders"]) / 1000.0


## How fast it turns at full power, in rpm.
static func rpm_of(values: Dictionary) -> float:
	var speed: float = PISTON_SPEED[values["valves"]]
	if int(values["cylinders"]) == 1:
		speed *= SINGLE_SPEED
	if values["fuel"] == "duty":
		speed *= DUTY_SPEED
	return _rpm_at(values, speed)


## How fast it turns when it idles, in rpm.
static func idle_of(values: Dictionary) -> float:
	return _rpm_at(values, IDLE_SPEED)


## The turns a minute that take its pistons at this speed: its stroke is its bore, there and back in a turn.
static func _rpm_at(values: Dictionary, speed: float) -> float:
	return snappedf(60.0 * speed / (2.0 * 0.01 * float(values["bore"])), 50.0)


## Its full power, in kW: a four-stroke fills every other turn.
static func power_of(values: Dictionary) -> float:
	return snappedf(PRESSURE[values["fuel"]] * liters(values) * rpm_of(values) / 1200.0, 0.1)


## Whether an engine is strong enough for what a mount moves.
static func moves(mount: Dictionary, engine: GarmentItem) -> bool:
	return power_of(engine.engine) >= float(mount["needs_kw"])


## How wide, long and tall it is, in the figure's units: [lowest corner, highest corner].
static func bounds(item: GarmentItem) -> Array:
	return _made_of(item)["ends"]


func _bounds() -> Array:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for p in it.parts:
		for flat: PackedFloat64Array in HeldItemShape.part_polygons(p):
			for k in range(0, flat.size(), 3):
				var q := Vector3(flat[k], flat[k + 1], flat[k + 2])
				lo = lo.min(q)
				hi = hi.max(q)
	return [lo, hi]


## Make all of an engine that goes by its values: its parts and pieces, its clip, its exhausts, the blocks it takes, and its
## color roles (a palette keeps the colors it has for them).
static func build(item: GarmentItem) -> void:
	var made := _made_of(item)
	for what: String in MADE:
		(item.get(what) as Array).assign((made[what] as Array).duplicate(true))
	_colors(item)


static func _made_of(item: GarmentItem) -> Dictionary:
	var key := str(item.engine)
	_lock.lock()                                          # every undo reads the whole game file again: each made once
	var made: Dictionary = _made.get(key, {})
	_lock.unlock()
	if made.is_empty():
		var one := GarmentItem.new()
		one.engine = item.engine
		var maker := EngineShape.new()
		maker._make(one)
		var ends := maker.ends
		var over := []
		for size in SIZES:
			over.append(maker._over(size))
		var fits := over.find("")
		var size: String = SIZES[fits] if fits >= 0 else ""
		if maker.feet and not size.is_empty() and (size != SIZES[-1] or maker.house) and ROOMS[size]["up"] / FigureAxes.UNIT > maker.lift:
			maker = EngineShape.new()
			maker._make(one, ROOMS[size]["up"] / FigureAxes.UNIT)
			ends = maker.ends
		made = {"ends": ends, "size": size, "over": over[fits - 1] if fits != 0 else ""}      # with no size, the last: the biggest
		for what: String in MADE:
			made[what] = (one.get(what) as Array).duplicate(true)
		_lock.lock()
		if _made.size() >= MOST_KEPT:
			_made.clear()
		_made[key] = made
		_lock.unlock()
	return made


## The name of a kind of engine: "Single", "Inline 4", "V8", "Flat 4".
static func kind_of(values: Dictionary) -> String:
	var n: int = values["cylinders"]
	match String(values["layout"]):
		VEE: return "V%d" % n
		FLAT: return "Flat %d" % n
	return "Single" if n == 1 else "Inline %d" % n


## The same with its cams, if it has them over its heads: "V8 DOHC".
static func full_kind_of(values: Dictionary) -> String:
	return kind_of(values) + ("" if values["valves"] == "pushrod" else " " + String(values["valves"]).to_upper())


## An engine's code: all its values in one short id, "engine-v8-100-dohc-water-spec-injection-bare" (the bore in mm). The game
## keeps it where it would keep an object's id, and builds the engine from it (docs/ENGINE_CODES.md): none has to be saved.
## Maps hold codes, so what one means never changes: no word of CHOICES is renamed, and a value added later is left out of the
## code of an engine that has the first of its choices.
static func code_of(raw: Dictionary) -> String:
	var values := clean(raw)
	return CODE + "-".join([KINDS[values["layout"]] + str(values["cylinders"]), str(roundi(10.0 * float(values["bore"]))), values["valves"],
		values["cooling"], values["fuel"], values["feed"], values["mount"]])


## The values a code says; {} for what is not exactly an engine's code.
static func from_code(code: String) -> Dictionary:
	if not code.begins_with(CODE):
		return {}
	var words := code.trim_prefix(CODE).split("-")
	if words.size() != 7 or words[0].length() < 2:
		return {}
	var layout: Variant = KINDS.find_key(words[0][0])
	if layout == null:
		return {}
	var values := clean({"layout": layout, "cylinders": words[0].substr(1).to_int(), "bore": words[1].to_int() / 10.0,
		"valves": words[2], "cooling": words[3], "fuel": words[4], "feed": words[5], "mount": words[6]})
	return values if code_of(values) == code else {}


## The engine a code says, its code for its id, named for people; null for what is no code.
static func make_coded(code: String) -> GarmentItem:
	var values := from_code(code)
	return null if values.is_empty() else make(code, name_of(values), values)


## An engine's name by its values: "V8 DOHC, 10 cm".
static func name_of(values: Dictionary) -> String:
	return "%s, %s cm" % [full_kind_of(values), str(float(values["bore"])).trim_suffix(".0")]


## How far it sticks out of a size's room, in words: "" if it does not.
func _over(size: String) -> String:
	var shaft := shaft_of(it)
	var r: Dictionary = ROOMS[size]
	var lo: Vector3 = (ends[0] - shaft) * FigureAxes.UNIT
	var hi: Vector3 = (ends[1] - shaft) * FigureAxes.UNIT
	var out: Array[String] = []
	for what: Array in [[2.0 * maxf(-lo.x, hi.x) - r["wide"], "wide"], [-lo.y - r["deep"], "long"],
			[maxf(hi.z - (r["tall"] - r["up"]), -lo.z - r["up"]), "tall"]]:
		if what[0] > 0.0005:
			out.append("%d cm too %s" % [ceili(100.0 * what[0]), what[1]])
	return ", ".join(out)


## `up`: at least how high its shaft is over the floor, in units.
func _make(item: GarmentItem, up: float = 0.0) -> void:
	it = item
	v = it.engine
	it.parts.clear()
	it.pieces.clear()
	it.outlets.clear()
	it.clips.clear()
	it.spots.clear()
	b = 0.24 * BOLD * float(v["bore"])
	air = v["cooling"] == "air"
	feet = v["mount"] == "feet"
	house = v["bore"] > HOUSE
	var n: int = v["cylinders"]
	m = n if v["layout"] == INLINE else n / 2
	pitch = (1.72 if air else 1.28) * b
	long = m * pitch + (0.0 if m == n or air else 0.3 * b) + (0.25 * b if not air else 0.0)
	var true_b := b / BOLD                                                         # the shaft is no higher for being drawn bold: maps and mounts go by it
	lift = (1.75 if n == 1 else 2.45) * true_b
	if feet:
		lift += 0.45 * true_b
	if big_wheel():
		lift = maxf(lift, 2.75 * true_b)
	lift = maxf(lift, up)
	_turning(CRANK, at(0, 0, 0))
	if n > 1:
		_turning(FAN, at(0, 0, 1.95 if v["layout"] != FLAT else 1.75))
		_turning(MAGNETO, at(-1.2, 0, 0.95))
	_bottom()
	for bank in _banks():
		_bank(bank)
	_intake()
	_front()
	_back()
	if feet:
		_feet()
	_shaft()
	_settle()
	var keys := {}
	for piece in it.pieces:
		keys[piece["name"]] = [[0.0, 0.0], [RUN_TIME, 360.0 * TURNS[piece["name"]]]]
	it.clips = [ObjectClips.clean_clip({"name": RUN, "length": RUN_TIME, "loop": true, "keys": keys})]


func _turning(name: String, pivot: Array) -> void:
	it.pieces.append(ObjectShape._piece(name, "", pivot, ObjectShape.SPIN, "deep"))


static func _colors(item: GarmentItem) -> void:
	var usual := PAINT.duplicate()
	var cap: Array = CAPS[item.engine["fuel"]]
	usual[cap[0]] = cap[1]
	item.roles.assign(usual.keys())
	for name in item.palettes:
		var had: Dictionary = item.palettes[name]
		var now := {}
		for role: String in usual:
			now[role] = had.get(role, usual[role])
		item.palettes[name] = now
	item.finishes = LightSettings.clean_finishes(item.finishes, item.roles)


## Set it in the middle of the fewest blocks that hold it; an engine house's by its shaft, in the middle of an odd number of them across,
## its end at the end of them.
func _settle() -> void:
	var lo: Vector3 = ends[0]
	var hi: Vector3 = ends[1]
	var by := -0.5 * (lo + hi)
	var size := (hi - lo) / BlockShape.CELL
	if house:
		size.x = 2.0 * maxf(-lo.x, hi.x) / BlockShape.CELL
		size.x = 2.0 * ceilf(0.5 * (size.x - 0.01 - 1.0)) + 1.0
		by = Vector3(0.0, 0.5 * ceilf(size.y - 0.01) * BlockShape.CELL - hi.y, 0.0)
	ends = [lo + Vector3(by.x, by.y, 0.0), hi + Vector3(by.x, by.y, 0.0)]
	for list: Array in [[it.parts, "position"], [it.pieces, "pivot"], [it.outlets, "place"]]:
		for thing: Dictionary in list[0]:
			var p: Array = thing[list[1]]
			thing[list[1]] = [_r(float(p[0]) + by.x), _r(float(p[1]) + by.y), _r(float(p[2]))]
	it.blocks_size = ObjectShape.clean_size([ceili(size.x - 0.01), ceili(size.y - 0.01), ceili(hi.z / BlockShape.CELL - 0.01)], MOST_BLOCKS)


static func _r(x: float) -> float:
	return snappedf(x, 0.0001)


func _add(part: Dictionary) -> void:
	if not on.is_empty():
		part["piece"] = on
	it.parts.append(part)


func _exhaust_at(place: Array, way: String) -> void:
	it.outlets.append(ItemPoints.clean_outlet({"kind": ItemPoints.EXHAUST, "place": place, "way": way}))


func big_wheel() -> bool:
	return v["cylinders"] == 1 and v["bore"] >= OPEN_WHEELS


## How far each bank leans, in degrees.
func _lean() -> float:
	if v["layout"] == INLINE:
		return 0.0
	if v["layout"] == FLAT:
		return 90.0
	return {2: 22.5, 6: 30.0, 12: 30.0}.get(int(v["cylinders"]), 45.0)


## Each bank: how it leans, which way its outside is, and how far along the crank from the middle.
func _banks() -> Array:
	if v["layout"] == INLINE:
		return [[0.0, 1.0, 0.0]]
	return [[_lean(), 1.0, 0.15 * b], [-_lean(), -1.0, -0.15 * b]]


## Where cylinder k of a bank is along it.
func _ys(k: int) -> float:
	return (k - 0.5 * (m - 1)) * pitch


# ------------------------------------------------------------------------------------------------ parts ---
# On the crank's line: x across and z up in bores, y along in units; or on a leaning bank's own, w across it and u up it.

func at(x: float, y: float, z: float) -> Array:
	return [x * b, y, lift + z * b]


func tilted(w: float, y: float, u: float, lean: float) -> Array:
	var a := deg_to_rad(lean)
	return at(w * cos(a) + u * sin(a), y, -w * sin(a) + u * cos(a))


func box(role: String, x: Array, y: Array, z: Array) -> void:
	_add(ObjectShape._box(role, [x[0] * b, x[1] * b], y, [lift + z[0] * b, lift + z[1] * b]))


func bar(role: String, from: Array, to: Array, wide: float, sides: int = 8) -> void:
	_add(StarterWorks._bar(role, "cylinder", from, to, wide * b, sides))


func beam(role: String, from: Array, to: Array, wide: float) -> void:
	_add(StarterWorks._bar(role, "box", from, to, wide * b))


func pipe(role: String, points: Array, wide: float, sides: int = 8) -> void:
	for k in points.size() - 1:
		bar(role, points[k], points[k + 1], wide, sides)


func spin(role: String, from: Array, to: Array, wide: float, points: Array, sides: int = 12) -> void:
	var p := StarterWorks._bar(role, "spin", from, to, wide * b, sides)
	p["points"] = points
	_add(p)


## A shape drawn from the front, as long as `y`.
func outline(role: String, x: Array, y: Array, z: Array, points: Array, lean: float = 0.0) -> void:
	var p := ObjectShape._part("outline", role, tilted(0.5 * (x[0] + x[1]), 0.5 * (y[0] + y[1]), 0.5 * (z[0] + z[1]), lean),
		[(x[1] - x[0]) * b, y[1] - y[0], (z[1] - z[0]) * b], [0.0, lean, 0.0])
	p["points"] = points
	_add(p)


## A box on a leaning bank.
func lbox(role: String, w: Array, y: Array, u: Array, lean: float) -> void:
	_add(ObjectShape._part("box", role, tilted(0.5 * (w[0] + w[1]), 0.5 * (y[0] + y[1]), 0.5 * (u[0] + u[1]), lean),
		[absf(w[1] - w[0]) * b, y[1] - y[0], (u[1] - u[0]) * b], [0.0, lean, 0.0]))


## A flat strap between two places, its width along y.
func strap(role: String, from: Array, to: Array, thick: float, wide: float) -> void:
	var p := StarterWorks._bar(role, "box", from, to, thick * b)
	p["size"] = [thick * b, wide * b, p["size"][2]]
	_add(p)


## The fuel's cap: its grade by its shape and its color (the owner's board: never by color alone).
func _cap(place: Array, wide: float) -> void:
	var role: String = CAPS[v["fuel"]][0]
	var mid := [place[0], place[1], place[2] + 0.12 * b]
	match v["fuel"]:
		"spec":
			_add(ObjectShape._part("box", role, mid, [0.8 * wide * b, 0.8 * wide * b, 0.35 * b], [0.0, 0.0, 45.0]))
		"duty":
			_add(ObjectShape._part("box", role, mid, [wide * b, wide * b, 0.35 * b]))
		_:
			bar(role, [place[0], place[1], place[2] - 0.05 * b], [place[0], place[1], place[2] + 0.28 * b], wide, 10)


# ------------------------------------------------------------------------------------------- the engine ---

const LID := [[0, 0], [16, 0], [16, 9], [12, 16], [4, 16], [0, 9]]
const EIGHT := [[3, 0], [13, 0], [16, 4], [16, 12], [13, 16], [3, 16], [0, 12], [0, 4]]


func _bottom() -> void:
	var e := 0.5 * long
	if v["cylinders"] == 1:
		spin("iron", at(0, -0.85 * b, 0), at(0, 0.85 * b, 0), 2.7, [[13, 0], [16, 2], [16, 14], [13, 16]], 10)
		box("iron", [-0.95, 0.95], [-0.8 * b, 0.8 * b], [-1.5, 0.0])
		box("steel", [-1.05, 1.05], [-0.95 * b, 0.95 * b], [-1.75 / BOLD, -1.4])
		bar("slots", at(0.9, 0.5 * b, -0.9), at(1.25, 0.5 * b, -0.75), 0.4, 6)      # where its oil goes in
		return
	if v["layout"] == FLAT:
		outline("iron", [-1.25, 1.25], [-e, e], [-1.25, 1.15], EIGHT)
		outline("steel", [-1.0, 1.0], [-e + 0.1 * b, e - 0.1 * b], [-1.9 / BOLD, -1.2], [[3, 0], [13, 0], [16, 16], [0, 16]])
	else:
		outline("iron", [-1.15, 1.15], [-e, e], [-1.0, 1.15], [[0, 0], [16, 0], [16, 10], [13, 16], [3, 16], [0, 10]])
		if v["layout"] == VEE:
			box("iron", [-0.62, 0.62], [-e, e], [1.0, 1.75])
		box("steel", [-1.25, 1.25], [-e, e], [-1.12, -0.98])                       # the oil pan and its lip
		outline("steel", [-1.05, 1.05], [-e + 0.1 * b, e - 0.1 * b], [-2.3 / BOLD, -1.1],
			[[3, 0], [13, 0], [16, 10], [16, 16], [0, 16], [0, 10]])
	for k in m + 1:                                                                # ribs down the crankcase
		var y := lerpf(-e + 0.08 * b, e - 0.08 * b, k / float(m))
		for s: float in [-1.0, 1.0]:
			box("iron", [minf(s * 1.1, s * 1.3), maxf(s * 1.1, s * 1.3)], [y - 0.07 * b, y + 0.07 * b], [-0.98, 0.4])
	var oil := -e + 0.5 * b
	spin("paint", at(1.2, oil, -0.35), at(1.95, oil, -0.35), 0.92, [[16, 0], [16, 13], [12, 16]], 10)


## A bank of cylinders: its block and head in one, or a finned cylinder and head for each.
func _bank(bank: Array) -> void:
	var lean: float = bank[0]
	var o: float = bank[1]
	var off: float = bank[2]
	var e := 0.5 * (m * pitch)
	var ends := [off - e, off + e]
	var twin: bool = v["valves"] == "dohc"
	if not air:
		lbox("iron", [-0.68, 0.68], ends, [0.4, DECK], lean)
		lbox("slots", [-0.73, 0.73], [ends[0] - 0.02 * b, ends[1] + 0.02 * b], [DECK, DECK + 0.07], lean)
		var half := 1.0 if twin else 0.76
		lbox("iron", [-half, half], ends, [DECK + 0.07, HEAD], lean)
		if v["valves"] == "pushrod":
			outline("paint", [-0.66, 0.66], [ends[0] + 0.08 * b, ends[1] - 0.08 * b], [HEAD, COVER], LID, lean)
		if o > 0.0:
			var oil: float = ends[0] + 0.5 * b
			var cw := 0.56 if twin else 0.0
			bar("slots", tilted(cw, oil, COVER - 0.05, lean), tilted(cw, oil, COVER + 0.26, lean), 0.62, 8)
		if v["cylinders"] == 1:                                                    # a hopper: water round it, that boils away
			outline("iron", [-1.0, 1.0], [-0.95 * b, 0.95 * b], [0.9, 2.3], [[2, 0], [14, 0], [16, 4], [16, 16], [0, 16], [0, 4]])
			box("steel", [-1.08, 1.08], [-1.03 * b, 1.03 * b], [2.2, 2.34])
		elif absf(lean) < 40.0:
			for k in m:                                                            # plugs along the block
				bar("steel", tilted(o * 0.6, off + _ys(k), 1.35, lean), tilted(o * 0.73, off + _ys(k), 1.35, lean), 0.55, 8)
	if v["valves"] != "pushrod":
		_cams(bank, ends, twin)
	var plug_y := 0.25 * b if air and not twin else 0.0
	var tip_at := _plug_tip(o)
	var w := tip_at.x
	var u := tip_at.y
	for k in m:
		var y := off + _ys(k)
		if air:
			_finned(y, lean, o)
		var foot := tilted(0.0 if twin else (-o * 0.35 if air else o * 0.62), y + plug_y, HEAD - 0.05 if air or twin else HEAD - 0.2, lean)
		var tip := tilted(w, y + plug_y, u, lean)
		if v["fuel"] == "duty":                                                    # an injector, or a plug and its lead
			bar("bright", foot, tip, 0.38, 6)
		else:
			var mid := [lerpf(foot[0], tip[0], 0.5), lerpf(foot[1], tip[1], 0.5), lerpf(foot[2], tip[2], 0.5)]
			bar("bright", foot, mid, 0.3, 6)
			bar("rubber", mid, tip, 0.4, 6)
	if v["fuel"] != "duty" and m > 1:                                              # the leads, gathered in a tube
		bar("lead", tilted(w, off + _ys(0) + plug_y, u, lean), tilted(w, off + _ys(m - 1) + plug_y, u, lean), 0.26, 6)
	_exhaust(lean, o, off)


## Where the top of a plug is on its bank, across it and up it: down the middle, between two cams; on the inside of a finned
## one; else on the outside.
func _plug_tip(o: float) -> Vector2:
	if v["valves"] == "dohc":
		return Vector2(0.0, COVER + 0.22)
	return Vector2(-o * 0.86, HEAD + 0.62) if air else Vector2(o * 1.16, HEAD + 0.26)


## A cam or two over a bank: a cover all along it for each, its round end showing at the front, and the case their chain runs
## up in from the crank (at the front, behind the pulleys; at the back of a single, whose front has a fan or a flywheel).
func _cams(bank: Array, ends: Array, twin: bool) -> void:
	var lean: float = bank[0]
	var y: Array = [-0.5 * long - 0.26 * b, ends[0] + 0.12 * b]
	if v["cylinders"] == 1:
		y = [0.72 * b, (0.94 if big_wheel() else 1.02) * b]
	var half := 0.52 if air else 0.68
	var top := COVER - 0.05
	outline("steel", [-half, half], y, [0.7, HEAD], [[0, 0], [16, 0], [16, 16], [0, 16]], lean)
	if twin:                                                                       # wider where it reaches the two
		outline("steel", [-1.03, 1.03], y, [DECK - 0.15, top], [[3, 0], [13, 0], [16, 5], [16, 12], [14, 16], [2, 16], [0, 12], [0, 5]], lean)
	else:
		outline("steel", [-half - 0.06, half + 0.06], y, [HEAD - 0.1, top], LID, lean)
	for w: float in [-0.56, 0.56] if twin else [0.0]:
		var wide := 0.41 if twin else half
		outline("paint", [w - wide, w + wide], [ends[0] + 0.1 * b, ends[1] - 0.06 * b], [HEAD, COVER], LID, lean)
		if v["cylinders"] > 1:
			bar("bright", tilted(w, y[0] + 0.05 * b, HEAD + 0.2, lean), tilted(w, y[0] - 0.08 * b, HEAD + 0.2, lean), 0.5, 10)


func _finned(y: float, lean: float, o: float) -> void:
	bar("iron", tilted(0, y, 0.9, lean), tilted(0, y, DECK, lean), 1.12, 10)
	for f in 5:
		bar("iron", tilted(0, y, 1.25 + 0.25 * f, lean), tilted(0, y, 1.37 + 0.25 * f, lean), 1.62, 10)
	lbox("iron", [-0.6, 0.6], [y - 0.6 * b, y + 0.6 * b], [DECK, HEAD], lean)
	for f in 3:
		lbox("iron", [-0.85, 0.85], [y - 0.8 * b, y + 0.8 * b], [DECK + 0.05 + 0.25 * f, DECK + 0.18 + 0.25 * f], lean)
	if v["valves"] != "pushrod":
		return
	outline("paint", [-0.66, 0.66], [y - 0.66 * b, y + 0.66 * b], [HEAD, HEAD + 0.58], LID, lean)
	for q: float in [-0.3, 0.3]:                                                   # its push rods
		bar("bright", tilted(o * 0.86, y + q * b, 0.8, lean), tilted(o * 0.72, y + q * b, DECK + 0.1, lean), 0.17, 6)


## A pipe out of each cylinder into one that runs back and down; a single has a muffler on it.
func _exhaust(lean: float, o: float, off: float) -> void:
	var u := DECK + 0.38
	if v["cylinders"] == 1:
		bar("exhaust", at(0.5, 0, u), at(1.45, 0, u), 0.5, 8)
		if big_wheel():                                                            # up in the air
			bar("exhaust", at(1.4, 0, u - 0.15), at(1.4, 0, u + 0.9), 0.5)
			var less := 0.35 if house else 0.0                                     # under the roof
			bar("exhaust", at(1.4, 0, u + 0.8), at(1.4, 0, u + 2.4 - less), 1.0, 10)
			bar("slots", at(1.4, 0, u + 2.35 - less), at(1.4, 0, u + 2.9 - less), 0.42, 8)
			_exhaust_at(at(1.4, 0, u + 2.9 - less), "+z")
			return
		spin("exhaust", at(1.65, -0.85 * b, u), at(1.65, 0.85 * b, u), 1.15, [[13, 0], [16, 2], [16, 14], [13, 16]], 8)
		for k in 4:
			box("slots", [2.2, 2.27], [(-0.6 + 0.36 * k) * b, (-0.45 + 0.36 * k) * b], [u - 0.3, u + 0.3])
		bar("slots", at(1.65, 0.7 * b, u), at(1.65, 1.15 * b, u), 0.35, 8)
		_exhaust_at(at(1.65, 1.15 * b, u), "+y")
		return
	var out := o * 1.3
	for k in m:
		var y := off + _ys(k)
		pipe("exhaust", [tilted(o * 0.7, y, u, lean), tilted(o * 1.05, y, u, lean), tilted(out, y + 0.2 * b, u - 0.35, lean)], 0.52, 6)
	var back := off + _ys(m - 1) + 0.75 * b
	bar("exhaust", tilted(out, off + _ys(0) - 0.05 * b, u - 0.42, lean), tilted(out, back, u - 0.42, lean), 0.7, 8)
	var from := tilted(out, back - 0.1 * b, u - 0.42, lean)
	var end := [from[0], back + 1.1 * b, from[2]]
	if v["layout"] == FLAT:
		bar("exhaust", from, end, 0.62)
	else:
		end[2] = lift - 1.05 * b
		pipe("exhaust", [from, [from[0], back + 0.25 * b, from[2] - 0.35 * b], [from[0], back + 0.35 * b, lift - 0.9 * b], end], 0.62)
	bar("steel", [end[0], end[1] - 0.1 * b, end[2]], [end[0], end[1] + 0.05 * b, end[2]], 0.88, 8)
	_exhaust_at([end[0], end[1] + 0.05 * b, end[2]], "+y")


## Air in: a plenum with a pipe to each cylinder, and a filter; and the fuel, injected from a pump or drawn through a
## carburetor.
func _intake() -> void:
	var carb: bool = v["feed"] == "carburetor"
	var u := DECK + 0.45
	if v["cylinders"] == 1:
		bar("iron", at(-0.5, 0, u), at(-1.2, 0, u), 0.45, 8)
		if carb:
			box("bright", [-1.6, -1.1], [-0.3 * b, 0.3 * b], [u - 0.35, u + 0.3])
			bar("bright", at(-1.35, 0, u - 0.7), at(-1.35, 0, u - 0.3), 0.5, 8)
		else:
			_pump(-1.25, 0.55 * b, -0.2, 1)
		if big_wheel():
			pipe("iron", [at(-1.2, 0, u), at(-1.55, 0, u + 0.3)], 0.45)
			spin("paint", at(-1.55, 0, u + 0.2), at(-1.55, 0, u + 1.9), 1.15, [[10, 0], [16, 3], [16, 13], [12, 16]], 10)
		else:
			spin("rubber", at(-1.95, -0.65 * b, u + 0.1), at(-1.95, 0.65 * b, u + 0.1), 1.1, [[14, 0], [16, 2], [16, 14], [14, 16]], 10)
		return
	var banks := _banks()
	var port := func(bank: Array, y: float) -> Array: return tilted(-bank[1] * 0.7, y, u, bank[0])
	var port_z: float = (port.call(banks[0], 0.0)[2] - lift) / b
	var x := 0.0
	var z := port_z + 0.35
	if v["layout"] == INLINE:
		x = -1.55
		z = port_z + 0.2
	elif v["layout"] == FLAT:
		z = 1.95
	elif _lean() < 40.0:
		z = port_z + (0.6 if house else 0.75)                                      # a house has a roof
	var half := 0.42 if v["layout"] == VEE else 0.38
	var end := 0.5 * m * pitch - 0.25 * pitch
	if carb and v["layout"] != INLINE:
		end *= 0.72
	outline("iron", [x - half, x + half], [-end, end], [z - 0.3, z + 0.35],
		[[2, 0], [14, 0], [16, 5], [16, 11], [13, 16], [3, 16], [0, 11], [0, 5]])
	for bank: Array in banks:
		var side: float = 1.0 if v["layout"] == INLINE else bank[1]
		for k in m:
			var y: float = bank[2] + _ys(k)
			var path := [at(x + side * half * 0.8, clampf(y, -end + 0.2 * b, end - 0.2 * b), z)]
			if v["layout"] == FLAT:
				path.append(at(bank[1] * (u - 0.25), y, z - 0.25))
			path.append(port.call(bank, y))
			pipe("iron", path, 0.52, 6)
	if carb:
		box("bright", [x - 0.42, x + 0.42], [-0.42 * b, 0.42 * b], [z + 0.3, z + 0.95])
		bar("bright", at(x, -0.4 * b, z + 0.55), at(x, -0.75 * b, z + 0.55), 0.3, 6)
		if not feet:
			_cap(at(x, -0.75 * b, z + 0.62), 0.45)
		bar("steel", at(x, 0, z + 0.9), at(x, 0, z + 1.05), 0.8, 10)
		spin("paint", at(x, 0, z + 1.05), at(x, 0, z + 1.7), 2.8, [[15, 0], [16, 3], [16, 13], [14, 16]], 14)
		bar("slots", at(x, 0, z + 1.68), at(x, 0, z + 1.87), 0.42, 6)
		return
	if feet:                                                                       # the filter stands up, clear of the tank
		var y := end - 0.4 * b
		bar("steel", at(x, y, z + 0.3), at(x, y, z + 0.6), 0.55, 8)
		spin("rubber", at(x, y, z + 0.55), at(x, y, z + 1.9), 1.45, [[12, 0], [16, 2], [16, 14], [12, 16]], 10)
	else:                                                                          # or lies behind, over the gearbox
		bar("steel", at(x, end - 0.1 * b, z), at(x, end + 0.45 * b, z), 0.55, 8)
		spin("rubber", at(x, end + 0.4 * b, z), at(x, end + 1.85 * b, z), 1.45, [[12, 0], [16, 2], [16, 14], [12, 16]], 10)
	for bank: Array in banks:                                                      # the rail, and an injector for each
		var w: float = -bank[1] * _rail_w()
		var ru := HEAD + 0.28 if v["valves"] != "dohc" else HEAD + 0.1
		bar("bright", tilted(w, bank[2] + _ys(0) - 0.25 * b, ru, bank[0]), tilted(w, bank[2] + _ys(m - 1) + 0.25 * b, ru, bank[0]), 0.38, 8)
		for k in m:
			bar("bright", tilted(w * 0.92, bank[2] + _ys(k), HEAD - 0.2, bank[0]), tilted(w, bank[2] + _ys(k), ru, bank[0]), 0.42, 6)
	if v["layout"] == INLINE:
		_pump(-1.05, -0.12 * long, 0.75, mini(m, 6))
	else:
		_pump(-1.6, -0.5 * long + 0.7 * b, -0.45, mini(m, 6))


## How far from the middle of a head its fuel rail is: beside its covers.
func _rail_w() -> float:
	return 1.2 if v["valves"] == "dohc" else 0.9


## The pump that injects the fuel, a row of plungers, and the lines from it.
func _pump(x: float, y: float, z: float, n: int) -> void:
	var l := (0.28 * n + 0.2) * b
	var plunger := func(k: int, up: float) -> Array: return at(x, y + (k - 0.5 * (n - 1)) * 0.28 * b, z + up)
	box("steel", [x - 0.32, x + 0.32], [y - 0.5 * l, y + 0.5 * l], [z - 0.4, z + 0.25])
	for k in n:
		bar("bright", plunger.call(k, 0.2), plunger.call(k, 0.5), 0.23, 6)
	if v["cylinders"] == 1:
		pipe("bright", [at(x, y, z + 0.45), at(x - 0.05, y, 2.0), at(-0.72, 0.3 * b, HEAD + 0.5)], 0.18, 5)
		return
	box("steel", [x - 0.2, x + 0.2], [y + 0.5 * l - 0.05 * b, y + 0.5 * l + 0.55 * b], [z - 0.3, z + 0.12])
	if not feet:
		_cap(at(x, y + 0.5 * l + 0.28 * b, z + 0.12), 0.5)
	if v["layout"] == INLINE:
		for k in n:
			pipe("bright", [plunger.call(k, 0.45), at(-0.95, _ys(k) - 0.15 * b, DECK - 0.2), at(-_rail_w(), _ys(k) - 0.15 * b, HEAD + 0.28)], 0.17, 5)
		return
	for bank: Array in _banks():
		pipe("bright", [at(x, y - 0.5 * l + 0.2 * b, z + 0.45), at(-0.95, -0.5 * long - 0.12 * b, 0.6),
			tilted(-bank[1] * _rail_w(), bank[2] + _ys(0) - 0.2 * b, HEAD + 0.28, bank[0])], 0.22, 5)


func _front() -> void:
	var f := -0.5 * long
	if v["cylinders"] == 1:
		if big_wheel():
			_wheel(-0.85 * b, -1.0)
			on = CRANK
			bar("steel", at(0, -1.5 * b, 0), at(0, -2.0 * b, 0), 0.5, 8)
			on = ""
			return
		f = -0.8 * b                                                               # its flywheel is its fan, in a cover
		spin("paint", at(0, f, 0), at(0, f - 0.95 * b, 0), 3.16, [[16, 0], [16, 11], [13, 16]], 14)
		if air:                                                                    # which leads its air up to the fins
			outline("paint", [-0.95, 0.95], [f - 0.5 * b, f + 0.1 * b], [1.0, DECK + 0.35], [[0, 0], [16, 0], [14, 16], [2, 16]])
		bar("slots", at(0, f - 0.9 * b, 0), at(0, f - 1.0 * b, 0), 2.1, 12)
		on = CRANK                                                                 # seen turning through its screen
		for k in 5:
			var a := TAU * k / 5.0
			beam("bright", at(0.5 * cos(a), f - 1.0 * b, 0.5 * sin(a)), at(0.98 * cos(a), f - 1.0 * b, 0.98 * sin(a)), 0.14)
		on = ""
		bar("rubber", at(0, f - 0.95 * b, 0), at(0, f - 1.2 * b, 0), 1.25, 10)      # the pull start
		beam("slots", at(0.35, f - 1.12 * b, 0.7), at(1.15, f - 1.12 * b, 0.7), 0.22)
		return
	var cover := [[2, 0], [14, 0], [16, 4], [13, 16], [3, 16], [0, 4]]
	if v["layout"] == FLAT:
		outline("steel", [-1.1, 1.1], [f - 0.3 * b, f], [-1.1, 1.0], EIGHT)
	else:
		outline("steel", [-1.0, 1.0], [f - 0.3 * b, f], [-0.95, 1.9], cover)
	var fan_z := 1.95 if v["layout"] != FLAT else 1.75
	for pulley: Array in [[CRANK, 0.0, 0.0, 1.5], [FAN, 0.0, fan_z, 0.95], [MAGNETO, -1.2, 0.95, 0.7]]:
		on = pulley[0]
		spin("bright", at(pulley[1], f - 0.3 * b, pulley[2]), at(pulley[1], f - 0.72 * b, pulley[2]), pulley[3],
			[[16, 0], [16, 4], [13, 8], [16, 12], [16, 16]], 12)
		var bolts: int = 3 if on != MAGNETO else 2
		for k in bolts if on != FAN else 0:                                        # what shows it turning
			var a := TAU * k / bolts
			var r: float = 0.29 * pulley[3]
			bar("slots", at(pulley[1] + r * cos(a), f - 0.7 * b, pulley[2] + r * sin(a)),
				at(pulley[1] + r * cos(a), f - 0.78 * b, pulley[2] + r * sin(a)), 0.16 * pulley[3], 6)
	on = ""
	bar("steel", at(0, f, fan_z), at(0, f - 0.3 * b, fan_z), 0.75, 8)
	bar("rubber", at(-1.2, f + 0.8 * b, 0.95), at(-1.2, f - 0.32 * b, 0.95), 0.86, 10)
	var y := f - 0.51 * b                                                          # the belt round the three
	strap("slots", at(0.72, y, 0.1), at(0.45, y, fan_z + 0.08), 0.17, 0.32)
	strap("slots", at(-0.3, y, fan_z + 0.42), at(-1.42, y, 1.22), 0.17, 0.32)
	strap("slots", at(-1.5, y, 0.8), at(-0.62, y, -0.42), 0.17, 0.32)
	on = FAN
	var fy := f - 0.95 * b
	bar("steel", at(0, f - 0.7 * b, fan_z), at(0, fy - 0.12 * b, fan_z), 0.75, 8)
	for k in 6:
		var a := TAU * (k + 0.25) / 6.0
		_add(ObjectShape._part("box", "paint", at(1.12 * cos(a), fy, fan_z + 1.12 * sin(a)), [1.76 * b, 0.1 * b, 0.74 * b], _twisted(a)))
	on = ""
	if not air:
		_hoses(f)
	if v["fuel"] != "duty":                                                        # the leads to the magneto
		for bank: Array in _banks():
			var tip := _plug_tip(bank[1])
			var w := tip.x
			var u := tip.y
			if v["valves"] == "dohc":                                              # over the inner cam and down behind the case
				var over := 1.12 if v["layout"] == FLAT and bank[1] < 0.0 else -1.12
				var first: float = bank[2] + _ys(0)
				pipe("lead", [tilted(0, first, u, bank[0]), tilted(over, first - 0.2 * b, u, bank[0]), tilted(over, first - 0.3 * b, HEAD - 0.3, bank[0]),
					at(-1.2, f + 0.3 * b, 1.25)], 0.24, 6)
				continue
			pipe("lead", [tilted(w, bank[2] + _ys(0) + (0.25 * b if air else 0.0), u, bank[0]), tilted(w, f - 0.1 * b, u - 0.5, bank[0]),
				at(-1.2, f + 0.3 * b, 1.25)], 0.24, 6)


## The water out of each head; on feet, to a radiator in front of the fan, and back from it.
func _hoses(f: float) -> void:
	var top := 4.25                                                                # over the fan
	for bank: Array in _banks():
		var y: float = bank[2] - 0.5 * m * pitch
		var path := [tilted(0, y + 0.1 * b, HEAD - 0.35, bank[0]), tilted(0, y - (0.4 if v["valves"] == "pushrod" else 0.62) * b, HEAD - 0.35, bank[0])]
		if v["layout"] == INLINE:
			path.append(at(0.3, f - 0.4 * b, top if feet else HEAD + 0.3))
		elif v["layout"] == VEE:
			path.append(at(0.45 * bank[1], f - 0.4 * b, top if feet else 3.0))
		else:
			path.append(at(0.3 * bank[1], f - 0.2 * b, 1.75))
		if feet and v["layout"] != FLAT:
			path.append(at(path[-1][0] / b, f - 1.7 * b, top))
		pipe("rubber", path, 0.6, 8)
	if not feet:
		return
	var r := f - 1.65 * b
	var bottom := -1.5
	box("slots", [-1.95, 1.95], [r - 0.32 * b, r - 0.08 * b], [bottom, top])        # the radiator
	for k in 7:
		var x := lerpf(-1.8, 1.8, k / 6.0)
		box("steel", [x - 0.09, x + 0.09], [r - 0.38 * b, r], [bottom, top])
	for z: float in [bottom, top]:
		box("iron", [-2.05, 2.05], [r - 0.5 * b, r + 0.05 * b], [z - 0.25, z + 0.25])
	bar("bright", at(0, r - 0.22 * b, top + 0.2), at(0, r - 0.22 * b, top + 0.45), 0.5, 8)
	for s: float in [-1.0, 1.0]:
		box("steel", [minf(s * 1.3, s * 1.55), maxf(s * 1.3, s * 1.55)], [r - 0.35 * b, r - 0.05 * b], [-lift / b + 0.2, bottom])
	if v["layout"] == FLAT:
		pipe("rubber", [at(1.1, r, top), at(1.1, f - 0.4 * b, top), at(1.1, f - 0.3 * b, 1.0)], 0.5, 8)
	bar("rubber", at(0.95, r - 0.05 * b, bottom), at(0.95, f - 0.1 * b, -0.6), 0.45, 8)


## A blade's angles: out at `a` round the crank's line, and turned about its own length to push the air.
static func _twisted(a: float) -> Array:
	var q := Basis(Vector3(0, 1, 0), -a) * Basis(Vector3(1, 0, 0), deg_to_rad(32.0))
	return [rad_to_deg(atan2(q.y.z, q.z.z)), rad_to_deg(asin(clampf(-q.x.z, -1.0, 1.0))), rad_to_deg(atan2(q.x.y, q.x.x))]


## A heavy open flywheel, with spokes, on the crank at `y`, going out `way`.
func _wheel(y: float, way: float) -> void:
	on = CRANK
	var mid := y + way * 0.42 * b
	bar("iron", at(0, y, 0), at(0, y + way * 0.75 * b, 0), 0.95, 10)
	for k in 14:
		var a := TAU * k / 14.0
		var c := TAU * (k + 1) / 14.0
		var p := StarterWorks._bar("paint", "box", at(2.254 * cos(a), mid, 2.254 * sin(a)), at(2.254 * cos(c), mid, 2.254 * sin(c)), 0.4 * b)
		p["size"] = [0.4 * b, 0.62 * b, p["size"][2] + 0.1 * b]
		_add(p)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		beam("paint", at(0.3 * cos(a), mid, 0.3 * sin(a)), at(2.15 * cos(a), mid, 2.15 * sin(a)), 0.3)
	on = ""


## The back: the second wheel of a big single, or the flywheel a gearbox bolts to.
func _back() -> void:
	var y := 0.5 * long
	if v["cylinders"] == 1:
		if big_wheel():
			_wheel(0.85 * b, 1.0)
	else:
		spin("iron", at(0, y, 0), at(0, y + 0.35 * b, 0), 3.0, [[13, 0], [16, 8], [16, 16]], 14)
		spin("steel", at(0, y + 0.35 * b, 0), at(0, y + 0.5 * b, 0), 3.1, [[16, 0], [16, 16]], 14)
		on = CRANK
		spin("iron", at(0, y + 0.5 * b, 0), at(0, y + 0.85 * b, 0), 2.7, [[16, 0], [16, 12], [14, 16]], 14)
		for k in 5:
			var a := TAU * k / 5.0
			bar("slots", at(0.85 * cos(a), y + 0.83 * b, 0.85 * sin(a)), at(0.85 * cos(a), y + 0.93 * b, 0.85 * sin(a)), 0.26, 6)
		on = ""
		bar("rubber", at(1.45, maxf(y - 1.1 * b, -y + 0.95 * b), -0.45), at(1.45, y + 0.35 * b, -0.45), 0.84, 10)    # the starter
		bar("bright", at(1.45, y + 0.3 * b, -0.45), at(1.45, y + 0.5 * b, -0.45), 0.5, 8)


## What drives: the shaft, with a key in it. Its end is as far back as anything of the engine, so that all of it is on one side.
func _shaft() -> void:
	var y := 0.5 * long
	var end := y + 1.35 * b
	if v["cylinders"] == 1:
		y = 0.85 * b
		end = y + (1.6 if big_wheel() else 0.95) * b
	ends = _bounds()
	end = maxf(end, (ends[1] as Vector3).y)
	ends[1].y = end
	on = CRANK
	bar("bright", at(0, y, 0), at(0, end, 0), 0.5, 8)
	box("slots", [-0.07, 0.07], [end - 0.45 * b, end - 0.05 * b], [0.18, 0.31])
	on = ""
	it.outlets.append(ItemPoints.clean_outlet({"kind": ItemPoints.SHAFT, "place": at(0, end, 0), "way": "+y"}))


## What an engine house's stands on: a bed of cast iron from the floor up to its crankcase, under its radiator and its tank too, with a
## door to each crank in its sides. Under a big single it is low where its wheels turn.
func _base(front: float, back: float, z: float) -> void:
	var one: bool = v["cylinders"] == 1
	var top := -2.65 if one else -1.75
	var wide := 1.95 if one else 1.7
	if one:
		front = -1.8 * b
		back = 1.8 * b
		outline("iron", [-1.45, 1.45], [-0.8 * b, 0.8 * b], [top - 0.05, -1.55], [[0, 0], [16, 0], [13, 16], [3, 16]])
	else:
		outline("iron", [-1.6, 1.6], [-0.5 * long, 0.5 * long], [top - 0.05, -1.0], [[0, 0], [16, 0], [14, 16], [2, 16]])
	box("iron", [-wide, wide], [front + 0.1 * b, back - 0.1 * b], [z, top])
	box("steel", [-wide - 0.2, wide + 0.2], [front, back], [z, z + 0.2])
	for s: float in [-1.0, 1.0]:
		for k in m:
			var y := _ys(k)
			box("steel", [minf(s * wide, s * (wide + 0.08)), maxf(s * wide, s * (wide + 0.08))], [y - 0.44 * b, y + 0.44 * b], [z + 0.4, top - 0.2])
			bar("slots", at(s * wide, y, 0.5 * (z + top) + 0.1), at(s * (wide + 0.16), y, 0.5 * (z + top) + 0.1), 0.3, 8)


## Two rails to stand on, and its own tank.
func _feet() -> void:
	var one: bool = v["cylinders"] == 1
	var z := -lift / b
	var e := 0.95 * b if one else 0.5 * long
	var front := -e - 0.35 * b
	var back := e + 0.35 * b
	if not one:
		back = 0.5 * long + 1.5 * b
		if not air:
			front = -0.5 * long - 2.2 * b
	var top := -1.6 if one else -0.9
	if house:
		_base(front, back, z)
	for s: float in [-1.0, 1.0] if not house else []:
		var x := [minf(s * 0.75, s * 1.35), maxf(s * 0.75, s * 1.35)] if one else [minf(s * 1.15, s * 1.6), maxf(s * 1.15, s * 1.6)]
		box("steel", x, [front, back], [z, z + 0.35])
		for q: float in [-1.0, 1.0]:
			box("steel", x, [q * (e - 0.25 * b) - 0.2 * b, q * (e - 0.25 * b) + 0.2 * b], [z + 0.3, top + 0.12])
	var round_box := [[2, 0], [14, 0], [16, 3], [16, 11], [13, 16], [3, 16], [0, 11], [0, 3]]
	if big_wheel():
		outline("paint", [-2.3, -1.15], [-0.75 * b, 0.75 * b], [0.55, 1.75], EIGHT)
		beam("steel", at(-0.9, 0.0, -0.4), at(-1.7, 0.0, 0.65), 0.35)
		_cap(at(-1.95, -0.4 * b, 1.75), 0.55)
	elif one:
		var by := 0.0 if v["valves"] == "pushrod" else 0.27 * b                    # behind the cam's chain
		outline("paint", [-1.5, 1.0], [0.75 * b + by, 2.0 * b + by], [1.55, 2.95], round_box)
		box("steel", [-0.8, 0.4], [0.6 * b, 1.7 * b + by], [1.2, 1.6])
		beam("steel", at(-0.2, 0.7 * b, 0.5), at(-0.2, 1.2 * b + by, 1.4), 0.5)
		_cap(at(-0.25, 1.35 * b + by, 2.95), 0.7)
	else:                                                                          # over the flywheel, the shaft clear under it
		for s: float in [-1.0, 1.0]:
			box("steel", [minf(s * 1.2, s * 1.45), maxf(s * 1.2, s * 1.45)], [back - 0.45 * b, back - 0.2 * b], [z + 0.3, 1.85])
		outline("paint", [-1.5, 1.5], [0.5 * long + 0.2 * b, back], [1.75, 2.95], round_box)
		_cap(at(-0.6, 0.5 * long + 0.85 * b, 2.95), 0.7)
