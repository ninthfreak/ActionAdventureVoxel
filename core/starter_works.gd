@tool
class_name StarterWorks
extends RefCounted

## Starter objects for yards, mines and oil fields (owner, 2026-12: "ladder, fuel drum, pipe (straight, corner, valve), pump
## jack"; SPEC.md section 7.10), at their real sizes: 24 units are 1 m. ObjectShape.starter makes these with its own.
##
## The ladder and the pipes are one block each and carry on into the next: a ladder's rungs keep their 25 cm from block to
## block going up (a half and a quarter one go on top, for a roof that is not a whole block up), and every pipe's end is a flange at the middle of a side of its block, resting on the floor, so any two
## side by side join. The game turns an object about up only, so these pipes run level.
##
## The pump jack has a mount for an engine up to medium, and nods in its clip "Pump" when the engine there runs (EngineMount). It is worked out here, not keyed by hand: the crank turns evenly, and the beam, the
## arms from it to the crank, and the rod follow from their lengths (_stroke), so that the joints stay together.

const IDS: Array[String] = ["ladder", "ladder_half", "ladder_quarter", "fuel_drum", "pipe", "pipe_corner", "pipe_valve", "pump_jack"]
const NAMES := {"ladder": "Ladder", "ladder_half": "Ladder, half height", "ladder_quarter": "Ladder, quarter height", "fuel_drum": "Fuel drum", "pipe": "Pipe", "pipe_corner": "Pipe corner",
	"pipe_valve": "Pipe valve", "pump_jack": "Pump jack"}

const ENGINE := "single_cylinder"       ## the engine the pump jack comes with: an item of its own (EngineShape)
const ENGINE_AT := [54.0, 12.2]         ## where the end of its shaft comes ([y, z])
const SHAFT_TURNS := 120.0              ## of the engine's shaft to a stroke: 1200 rpm, all its own engine has, is ten strokes a minute
const NEEDS_KW := 10.0                  ## more than the small utility engine gives (7.4), a little less than its own engine (11)
const PIPE := 8.0                       ## a pipe's width: 33 cm
const FLANGE := 12.0                    ## and its flanges'
const PIPE_UP := 6.0                    ## how high its middle is: the flanges rest on the floor
## The pipes' palettes, the same in all three and in the pump jack's outlet, so that they match.
const PIPES := {"rust": {"pipe": "brown 2", "flange": "red 1"}, "steel": {"pipe": "cool gray 3", "flange": "warm gray 2"},
	"tar black": {"pipe": "warm gray 1", "flange": "warm gray 2"}}
## Palettes are listed by name and the first is the one shown: "tar black" comes last, as black is hard to see in the
## editor's dark view. A drum for each grade of fuel in the owner's first setting. Red is much darker than green: told apart without the hue.
const DRUMS := {"blue": "blue 4", "green": "green 2", "red": "red 1", "tar black": "warm gray 1", "violet": "purple 3"}

# The pump jack, in units: [y, z] of its two shafts, and its arms. y is front to back (the well is at the front, -y).
const BEAM_AT := [-9.5, 96.0]           ## the beam's bearing, 4 m up
const CRANK_AT := [42.5, 40.0]          ## the crank's shaft
const BEAM_FRONT := 62.0                ## from the bearing to the horse head's face
const BEAM_BACK := 52.0                 ## and to the arms' bearing at its tail
const CRANK := 12.0                     ## the crank's throw: a stroke of 1.2 m
const ARM := 56.0                       ## the arms' length, tail to crank
const WELL := -72.0                     ## the well: the middle of its block
const STROKE_TIME := 6.0                ## seconds: ten strokes a minute
const STROKE_KEYS := 20


## One of them, made on this new object (ObjectShape.make).
static func build(it: GarmentItem) -> void:
	match it.id:
		"ladder": _ladder(it, 24.0)
		"ladder_half": _ladder(it, 12.0)
		"ladder_quarter": _ladder(it, 6.0)
		"fuel_drum": _drum(it)
		"pipe": _pipe(it)
		"pipe_corner": _pipe_corner(it)
		"pipe_valve": _pipe_valve(it)
		"pump_jack": _pump_jack(it)


static func _roles(it: GarmentItem, palettes: Dictionary) -> void:
	it.palettes = palettes.duplicate(true)
	it.roles = []
	it.roles.append_array((palettes.values()[0] as Dictionary).keys())


## A ladder up a wall behind it, 50 cm wide, the rungs 17 cm out from it so that a boot fits. `tall`: 24 for a whole block,
## or 12 or 6 to end one below it. Its rungs are where the whole one's are, and it is held to the wall halfway up.
static func _ladder(it: GarmentItem, tall: float) -> void:
	_roles(it, {"rust": {"rails": "red 1", "rungs": "brown 2"}, "steel": {"rails": "warm gray 2", "rungs": "cool gray 3"},
		"wood": {"rails": "olive 1", "rungs": "warm gray 5"}})
	it.parts = []
	for x: Array in [[-6.0, -5.0], [5.0, 6.0]]:
		it.parts.append(ObjectShape._box("rails", x, [5.5, 8.0], [0.0, tall]))
		it.parts.append(ObjectShape._box("rails", x, [8.0, 12.0], [0.5 * tall - 1.0, 0.5 * tall + 1.0]))
	for k in int(tall / 6.0):
		var z := 3.0 + 6.0 * k
		it.parts.append(_bar("rungs", "cylinder", [-5.0, 6.75, z], [5.0, 6.75, z], 1.1, 6))
	it.spots = [ObjectShape._spot("Climb", ObjectShape.STAND, "", [0.0, -2.0, 0.0], 180.0)]


## The 200 liter drum: 58 cm across, and a whole block tall, not its real 88 cm, so that drums stack (owner, 2027-01). A beveled rim
## at each end: without the groove they make, a stack looks like one long pipe.
static func _drum(it: GarmentItem) -> void:
	var palettes := {}
	for color in DRUMS:
		palettes[color] = {"drum": DRUMS[color], "caps": "cool gray 3"}
	_roles(it, palettes)
	var drum := ObjectShape._part("spin", "drum", [0.0, 0.0, 12.0], [14.0, 14.0, 24.0], [0.0, 0.0, 0.0], 14)
	drum["points"] = [[13, 0], [16, 1], [15, 2], [15, 5], [16, 5], [16, 6], [15, 6], [15, 10], [16, 10], [16, 11], [15, 11], [15, 14],
		[16, 15], [14, 16], [13, 16], [13, 15]]
	it.parts = [drum, ObjectShape._part("cylinder", "caps", [3.6, -1.5, 22.8], [2.0, 2.0, 0.8]),
		ObjectShape._part("cylinder", "caps", [-3.6, 1.5, 22.7], [1.2, 1.2, 0.6], [0.0, 0.0, 0.0], 6)]


## A straight pipe, front to back.
static func _pipe(it: GarmentItem) -> void:
	_roles(it, PIPES)
	it.parts = [_bar("pipe", "cylinder", [0.0, -11.5, PIPE_UP], [0.0, 11.5, PIPE_UP], PIPE, 12),
		_end("flange", [0.0, -12.0], [0.0, -11.0]), _end("flange", [0.0, 12.0], [0.0, 11.0])]


## A bend from the front to the left (+x), of straight lengths: each runs on by as much as closes the bend's outside.
static func _pipe_corner(it: GarmentItem) -> void:
	_roles(it, PIPES)
	it.parts = []
	var turn := 22.5
	var half := 12.0 * tan(deg_to_rad(0.5 * turn))
	var on := 0.5 * PIPE * tan(deg_to_rad(0.5 * turn))
	var at := Vector2(0.0, -12.0)
	for k in 5:
		var way := Vector2(sin(deg_to_rad(turn * k)), cos(deg_to_rad(turn * k)))
		var to := at + way * half * (1.0 if k in [0, 4] else 2.0)
		var a := at - way * (-0.5 if k == 0 else on)             # the ends stop inside their flanges
		var b := to + way * (-0.5 if k == 4 else on)
		it.parts.append(_bar("pipe", "cylinder", [a.x, a.y, PIPE_UP], [b.x, b.y, PIPE_UP], PIPE, 12))
		at = to
	it.parts.append_array([_end("flange", [0.0, -12.0], [0.0, -11.0]), _end("flange", [12.0, 0.0], [11.0, 0.0])])


## A gate valve in a straight pipe. Its wheel turns twice round to open (its clip is "Open": Openable).
static func _pipe_valve(it: GarmentItem) -> void:
	_pipe(it)
	it.roles.append("wheel")
	for name in it.palettes:
		it.palettes[name]["wheel"] = {"rust": "warm gray 5", "steel": "red 2", "tar black": "cool gray 3"}[name]
	for y in [-6.5, 5.5]:
		it.parts.append(_bar("flange", "cylinder", [0.0, y, PIPE_UP], [0.0, y + 1.0, PIPE_UP], FLANGE - 1.0, 12))
	it.parts.append_array([ObjectShape._part("sphere", "pipe", [0.0, 0.0, PIPE_UP], [10.0, 11.0, 10.0], [0.0, 0.0, 0.0], 12),
		_bar("pipe", "cylinder", [0.0, 0.0, 8.0], [0.0, 0.0, 14.0], 5.0, 10),
		_bar("flange", "cylinder", [0.0, 0.0, 11.5], [0.0, 0.0, 12.5], 7.0, 10),
		_bar("flange", "cylinder", [0.0, 0.0, 14.0], [0.0, 0.0, 19.4], 1.2, 6)])
	var wheel: Array = [ObjectShape._box("wheel", [-4.5, 4.5], [-0.45, 0.45], [17.6, 18.4]),
		ObjectShape._box("wheel", [-0.45, 0.45], [-4.5, 4.5], [17.6, 18.4])]
	for k in 10:                                         # its rim
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		wheel.append(_bar("wheel", "box", [4.8 * cos(a), 4.8 * sin(a), 18.0], [4.8 * cos(b), 4.8 * sin(b), 18.0], 1.1))
	for part: Dictionary in wheel:
		part["piece"] = "Wheel"
	it.parts.append_array(wheel)
	it.pieces = [ObjectShape._piece("Wheel", "", [0.0, 0.0, 18.0], ObjectShape.SPIN, "up")]
	it.clips = [ObjectClips.clean_clip({"name": Openable.OPEN, "length": 1.5, "keys": {"Wheel": [[0.0, 0.0], [1.5, 720.0]]}})]
	it.spots = [ObjectShape._spot("Operator", ObjectShape.STAND, "", [18.0, 0.0, 0.0], 270.0)]


# ------------------------------------------------------------------------------------------ the pump jack ---

static func engine() -> GarmentItem:
	return EngineShape.make(ENGINE, "Single-cylinder engine", {"layout": EngineShape.INLINE, "cylinders": 1, "bore": 10.0, "fuel": "duty"})


## Where its pieces are when the crank has turned this far (degrees): {piece: value}. At 0 the beam is level.
static func _stroke(turned: float) -> Dictionary:
	var rise := CRANK * CRANK / (2.0 * ARM)                  # the crank pin above its shaft, the beam level
	var pin_at := deg_to_rad(turned) + asin(rise / CRANK)
	var beam_at := Vector2(BEAM_AT[0], BEAM_AT[1])
	var pin := Vector2(CRANK_AT[0], CRANK_AT[1]) + CRANK * Vector2(cos(pin_at), sin(pin_at))
	var low := -0.6
	var high := 0.6
	for _k in 40:                                            # the beam's turn at which its tail is an arm's length from the pin
		var mid := 0.5 * (low + high)
		if (beam_at + BEAM_BACK * Vector2(cos(mid), sin(mid))).distance_to(pin) < ARM:
			low = mid
		else:
			high = mid
	var down := pin - (beam_at + BEAM_BACK * Vector2(cos(low), sin(low)))
	var arms := down.angle() - Vector2(CRANK * cos(asin(rise / CRANK)), rise - ARM).angle()
	return {"Crank": turned, "Beam": _r(rad_to_deg(low)), "Arms": _r(rad_to_deg(arms - low)), "Rod": _r(-BEAM_FRONT * low)}


## A small one, 5 m tall and 6 long, with its well and a mount for its engine. 3 blocks across, 7 deep and 6 tall: the well and its
## outlet are in the middle of the front blocks, where a pipe joins on.
static func _pump_jack(it: GarmentItem) -> void:
	it.blocks_size = [3, 7, 6]
	var by := float(BEAM_AT[0])
	var bz := float(BEAM_AT[1])
	var cy := float(CRANK_AT[0])
	var cz := float(CRANK_AT[1])
	var tail := by + BEAM_BACK
	var cable := WELL
	_roles(it, {"rust": {"frame": "red 1", "beam": "brown 2", "weights": "warm gray 5", "gearbox": "warm gray 2", "metal": "cool gray 3"},
		"steel": {"frame": "cool gray 3", "beam": "cool gray 3", "weights": "blue 3", "gearbox": "warm gray 2", "metal": "cool gray 4"},
		"tar black": {"frame": "warm gray 2", "beam": "warm gray 1", "weights": "flame 5", "gearbox": "olive 2", "metal": "cool gray 3"}})
	var box := ObjectShape._box
	it.parts = []
	for side in [-1.0, 1.0]:                                 # the skid, the post's legs and their ties
		it.parts.append(box.call("frame", [side * 13.0 - 2.0, side * 13.0 + 2.0], [by - 28.0, 83.5], [0.0, 5.0]))
		for end in [-1.0, 1.0]:
			it.parts.append(_bar("frame", "box", [side * 13.0, by + end * 21.0, 4.0], [side * 4.5, by + end * 3.0, bz - 5.0], 3.4))
		it.parts.append(box.call("frame", [side * 9.0 - 0.8, side * 9.0 + 0.8], [by - 12.0, by + 12.0], [44.0, 47.0]))
	for end in [-1.0, 1.0]:
		it.parts.append(box.call("frame", [-9.0, 9.0], [by + end * 12.2 - 0.8, by + end * 12.2 + 0.8], [44.0, 47.0]))
	for y in [by - 26.0, by + 21.0]:
		it.parts.append(box.call("frame", [-11.0, 11.0], [y - 2.0, y + 2.0], [0.5, 4.5]))
	it.parts.append(box.call("frame", [-11.0, 11.0], [54.0, 83.0], [2.6, 5.0]))                       # what the engine stands on
	it.parts.append_array([box.call("frame", [-6.5, 6.5], [by - 5.0, by + 5.0], [bz - 6.0, bz - 2.5]),
		_bar("metal", "cylinder", [-7.0, by, bz], [7.0, by, bz], 5.0, 10),
		box.call("frame", [-10.0, 10.0], [cy - 9.0, cy + 7.0], [3.0, 30.0]),                            # the gearbox, on its stand
		box.call("gearbox", [-11.0, 11.0], [cy - 11.0, cy + 8.0], [30.0, 50.0]),
		_bar("metal", "cylinder", [-16.0, cy, cz], [16.0, cy, cz], 5.0, 10),
		_bar("metal", "cylinder", [0.0, 52.5, ENGINE_AT[1]], [0.0, ENGINE_AT[0], ENGINE_AT[1]], 5.0, 10)])     # what a shaft goes in
	var guard := ObjectShape._part("outline", "weights", [0.0, 51.7, 26.0], [13.0, 2.6, 42.0])     # the belt up from it, in a guard
	guard["points"] = [[4, 0], [12, 0], [16, 2], [16, 14], [12, 16], [4, 16], [0, 14], [0, 2]]
	it.parts.append(guard)
	it.engines = [EngineShape.clean_place({"size": "medium", "engine": ENGINE, "place": [0.0, ENGINE_AT[0], ENGINE_AT[1]], "facing": 180.0,
		"clip": "Pump", "turns": SHAFT_TURNS, "needs_kw": NEEDS_KW})]
	# the well: its outlet's flange is a pipe's, at the front face
	it.parts.append_array([_bar("metal", "cylinder", [0.0, WELL, 0.0], [0.0, WELL, 3.0], 12.0, 12),
		_bar("metal", "cylinder", [0.0, WELL, 3.0], [0.0, WELL, 19.0], 9.0, 12), _bar("metal", "cylinder", [0.0, WELL, 18.0], [0.0, WELL, 19.6], 11.0, 12),
		_bar("metal", "cylinder", [0.0, WELL, 19.0], [0.0, WELL, 27.0], 5.0, 10), _bar("weights", "cylinder", [0.0, WELL, 27.0], [0.0, WELL, 30.0], 6.4, 10),
		_bar("metal", "cylinder", [0.0, -83.5, PIPE_UP], [0.0, WELL, PIPE_UP], PIPE, 12), _end("metal", [0.0, -84.0], [0.0, -83.0])])
	# The cable comes off the horse head always at the bearing's height, straight down. So its top length stays, and the
	# rod carries the rest, long enough that the two overlap at the bottom of the stroke.
	for x in [-1.5, 1.5]:
		it.parts.append(box.call("metal", [x - 0.3, x + 0.3], [cable - 0.3, cable + 0.3], [64.3, bz]))

	var beam: Array = [box.call("beam", [-4.0, 4.0], [by - 45.0, tail + 5.0], [bz + 1.5, bz + 3.0]),
		box.call("beam", [-1.2, 1.2], [by - 45.0, tail + 5.0], [bz + 3.0, bz + 9.0]),
		box.call("beam", [-4.0, 4.0], [by - 45.0, tail + 5.0], [bz + 9.0, bz + 10.5]),
		box.call("beam", [-4.0, 4.0], [tail - 3.0, tail + 3.0], [bz - 1.5, bz + 1.5]),
		_bar("metal", "cylinder", [-22.5, tail, bz], [22.5, tail, bz], 3.4, 8)]
	var head := ObjectShape._part("outline", "weights", [0.0, by - BEAM_FRONT + 8.0, bz], [16.0, 6.0, 44.0], [0.0, 0.0, 90.0])
	head["points"] = [[4, 0], [10, 0], [16, 4], [16, 11], [10, 16], [4, 16], [2, 14], [1, 12], [0, 10], [0, 6], [1, 4], [2, 2]]
	beam.append(head)
	var pin_at := asin(CRANK / (2.0 * ARM))
	var pin := [cy + CRANK * cos(pin_at), cz + CRANK * sin(pin_at)]
	var crank: Array = []
	var arms: Array = []
	for side in [-1.0, 1.0]:
		crank.append(_along(side * 13.7, -5.0, 25.0, 6.0, 3.0, pin_at, "beam"))
		crank.append(_along(side * 16.7, 7.0, 25.0, 15.0, 3.6, pin_at, "weights"))
		crank.append(_bar("metal", "cylinder", [side * 16.0, pin[0], pin[1]], [side * 22.5, pin[0], pin[1]], 3.4, 8))
		arms.append(_bar("beam", "box", [side * 21.0, tail, bz], [side * 21.0, pin[0], pin[1]], 2.2))
	var rod: Array = [box.call("metal", [-3.5, 3.5], [cable - 1.2, cable + 1.2], [47.5, 49.8]),
		_bar("metal", "cylinder", [0.0, cable, 15.0], [0.0, cable, 52.0], 1.2, 6)]
	for x in [-1.5, 1.5]:
		rod.append(box.call("metal", [x - 0.31, x + 0.31], [cable - 0.31, cable + 0.31], [49.8, 80.0]))
	for set_of: Array in [["Beam", beam], ["Crank", crank], ["Arms", arms], ["Rod", rod]]:
		for part: Dictionary in set_of[1]:
			part["piece"] = set_of[0]
		it.parts.append_array(set_of[1])

	it.pieces = [ObjectShape._piece("Crank", "", [0.0, cy, cz], ObjectShape.SPIN, "across"),
		ObjectShape._piece("Beam", "", [0.0, by, bz], ObjectShape.HINGE, "across"),
		ObjectShape._piece("Arms", "Beam", [0.0, tail, bz], ObjectShape.HINGE, "across"),
		ObjectShape._piece("Rod", "", [0.0, cable, 48.6], ObjectShape.SLIDE, "up")]
	var keys := {}
	for piece in it.pieces:
		keys[piece["name"]] = []
	for k in STROKE_KEYS + 1:
		var at := _stroke(360.0 * k / STROKE_KEYS)
		for name in at:
			(keys[name] as Array).append([STROKE_TIME * k / STROKE_KEYS, at[name]])
	for piece in it.pieces:
		if String(piece["motion"]) != ObjectShape.SPIN:
			var values: Array = (keys[piece["name"]] as Array).map(func(key: Array) -> float: return key[1])
			piece["low"] = floorf(values.min())
			piece["high"] = ceilf(values.max())
	it.clips = [ObjectClips.clean_clip({"name": "Pump", "length": STROKE_TIME, "loop": true, "keys": keys})]


# ------------------------------------------------------------------------------------------------- parts ---

## A straight part from one point to another: a cylinder this wide, or a square bar.
static func _bar(role: String, kind: String, from: Array, to: Array, wide: float, sides: int = 8) -> Dictionary:
	var a := Vector3(from[0], from[1], from[2])
	var b := Vector3(to[0], to[1], to[2])
	var way := (b - a).normalized()
	var mid := 0.5 * (a + b)                                 # its height turned to the way: about across, then about deep
	return ObjectShape._part(kind, role, [_r(mid.x), _r(mid.y), _r(mid.z)], [wide, wide, _r(a.distance_to(b))],
		[_r(rad_to_deg(asin(clampf(-way.y, -1.0, 1.0)))), _r(rad_to_deg(atan2(way.x, way.z))), 0.0], sides)


## A pipe's end flange, its face at the first of these places ([x, y]), the bore let into it.
static func _end(role: String, face: Array, back: Array) -> Dictionary:
	var out := _bar(role, "spin", [face[0], face[1], PIPE_UP], [back[0], back[1], PIPE_UP], FLANGE, 12)
	out["points"] = [[0, 15], [9, 15], [9, 0], [16, 0], [16, 16]]
	return out


## A plate on the crank at this place across, from one distance along the crank to another.
static func _along(x: float, from: float, to: float, tall: float, thick: float, turned: float, role: String) -> Dictionary:
	var mid := 0.5 * (from + to)
	return ObjectShape._part("box", role, [x, _r(CRANK_AT[0] + mid * cos(turned)), _r(CRANK_AT[1] + mid * sin(turned))],
		[thick, to - from, tall], [_r(rad_to_deg(turned)), 0.0, 0.0])


## Rounded, so that a file gives back what was made.
static func _r(v: float) -> float:
	return roundf(1000.0 * v) / 1000.0
