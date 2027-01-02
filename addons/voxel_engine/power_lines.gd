class_name PowerLines
## What turns with what (docs/power.md). Shafts that meet end to end in a straight line turn as one: a belt wheel's, which
## goes through its block from side to side, a driveshaft's, and an engine's, at its back. A belt turns both its wheels, the smaller
## one faster. All that is joined is one line, and a line with a running engine in it turns.
##
## Nothing of this is saved: it is worked out from what stands where (VoxelWorld.objects), when that changes.

## The driveshafts, of one block each, and how far up their line is. It is along the object's x, from side to side.
const SHAFTS: Array[String] = ["driveshaft", "driveshaft-bearing", "driveshaft-wall"]
const SHAFT_UP := 0.5
## Two shafts that cross in one block, with an end on all four sides: for corners, tees and crossings. Its gears are
## 1 to 1, and both its shafts turn the same way round, one as seen along x and one as seen along z. So no way around
## a street of them can disagree about the direction.
const GEARBOX := "gearbox"
const ALONE := 100.0                                 ## rpm an engine is shown at, as its clip is made
const MOST := EngineMount.SHOWN_MOST                 ## rpm the fastest of a line is shown at: with it, all go slower
## How far apart two ends may be: along the shaft, and to the side. An engine's is not quite at the side of its block.
const GAP := 0.12
const ASIDE := 0.08
## Seen from behind, the way its shaft points, an engine turns this way about it. The editor's clip does.
const ENGINE_WAY := 1.0

static func is_engine(object: Dictionary) -> bool:
	return ObjectRegistry.is_ready(object) and ObjectRegistry.facts(object["id"]).has("engine")

static func is_shaft(id: String) -> bool:
	return id in SHAFTS

## Whether it is all shafts, and turns with what meets its ends.
static func carries(id: String) -> bool:
	return is_shaft(id) or id == GEARBOX

## Where a thing's shaft can be joined to another's: [[the end, which way it points], ...].
static func ends_of(at: Vector3i, object: Dictionary) -> Array:
	var id: String = object["id"]
	if id == GEARBOX:
		return [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD].map(func(way: Vector3) -> Array:
			return [Vector3(at) + Vector3.UP * SHAFT_UP + way * 0.5, way])
	if is_shaft(id) or Belts.is_wheel(id):
		var middle := Vector3(at) + Vector3.UP * SHAFT_UP if is_shaft(id) else Belts.middle_of(at, object)
		var axle := Belts.axle_of(object)
		return [[middle + axle * 0.5, axle], [middle - axle * 0.5, -axle]] if is_shaft(id) or Belts.WHEELS[id].get("through", false) else []
	if not is_engine(object):
		return []
	var its := ObjectRegistry.transform_of(id, at, object["turn"])
	var out := []
	for outlet: Dictionary in ObjectRegistry.facts(id).get("outlets", []):
		if outlet["kind"] == ItemPoints.SHAFT:
			out.append([its * _vector(outlet["place"]), (its.basis * _vector(outlet["way"])).normalized()])
	return out

static func _vector(from: Array) -> Vector3:
	return Vector3(from[0], from[1], from[2])

## All that turns with the thing at `start`: {"rates": its cell -> how fast, where that one is 1, less than 0 if the other
## way round, as seen along x or z; "jammed": whether two ways around it do not agree}.
## `object_at`: a cell -> [where the object in it is, the object], or [].
static func line_from(start: Vector3i, object: Dictionary, object_at: Callable) -> Dictionary:
	var rates := {start: 1.0}
	var jammed := false
	var next := [[start, object]]
	while next:
		var here: Array = next.pop_back()
		var at: Vector3i = here[0]
		for found: Array in _joined_to(at, here[1], object_at):
			var rate: float = rates[at] * found[2]
			if not rates.has(found[0]):
				rates[found[0]] = rate
				next.append([found[0], found[1]])
			elif absf(rates[found[0]] - rate) > 0.01 * absf(rate):
				jammed = true
	return {"rates": rates, "jammed": jammed}

## Its neighbors: [[where, the object, how fast for one turn of this], ...].
static func _joined_to(at: Vector3i, object: Dictionary, object_at: Callable) -> Array:
	var out := []
	for end: Array in ends_of(at, object):
		var found := _met_by(end, at, object_at)
		if found:
			out.append([found[0], found[1], 1.0])
	if object.has("belt"):
		var found: Array = object_at.call(object["belt"])
		if found and found[0] == object["belt"] and Belts.is_wheel(found[1]["id"]):
			out.append([found[0], found[1], Belts.WHEELS[object["id"]]["radius"] / Belts.WHEELS[found[1]["id"]]["radius"]])
	return out

## What has a shaft's end at this end of the one at `at`: [where, the object], or [].
static func _met_by(end: Array, at: Vector3i, object_at: Callable) -> Array:
	var found: Array = object_at.call(Orientations.cell_at(end[0] + end[1] * 0.3))
	if found.is_empty() or found[0] == at:
		return []
	for other: Array in ends_of(found[0], found[1]):
		var off: Vector3 = other[0] - end[0]
		var along := off.dot(end[1])
		if end[1].dot(other[1]) < -0.99 and absf(along) < GAP and (off - end[1] * along).length() < ASIDE:
			return found
	return []

## Which couplings each driveshaft shows (the editor's rule, ShaftRun): its cell -> what is at its two sides.
## Gearboxes and engines are bolted on; through a bearing, a wall or a wheel the shaft goes bare.
static func couplings(objects: Dictionary, object_at: Callable) -> Dictionary:
	var shafts := {}
	for at: Vector3i in objects:
		if is_shaft(objects[at]["id"]):
			shafts[at] = [Vector3i(Belts.axle_of(objects[at]).abs().round()), objects[at]["id"] == SHAFTS[0]]
	return ShaftRun.faces(shafts, func(at: Vector3i, way: Vector3i) -> bool:
		var found := _met_by([Vector3(at) + Vector3.UP * SHAFT_UP + Vector3(way) * 0.5, Vector3(way)], at, object_at)
		return found and (found[1]["id"] == GEARBOX or is_engine(found[1])))

## Whether a belt between these two would join shafts that are joined already, and turn at other speeds.
static func would_jam(a: Vector3i, one: Dictionary, b: Vector3i, other: Dictionary, object_at: Callable) -> bool:
	var joined := {a: Belts.with(one, b), b: Belts.with(other, a)}
	return line_from(a, joined[a], func(cell: Vector3i) -> Array:
		var found: Array = object_at.call(cell)
		for at: Vector3i in joined:
			if cell == at or found and found[0] == at:
				return [at, joined[at]]
		return found)["jammed"]

## All that turns: its cell -> rpm to show it at, less than 0 if the other way round about x or z. 0 for what has an engine
## running and is jammed.
static func speeds(objects: Dictionary, object_at: Callable) -> Dictionary:
	var out := {}
	for at: Vector3i in objects:
		if not objects[at].get("runs", false) or out.has(at) or not is_engine(objects[at]):
			continue
		var line := line_from(at, objects[at], object_at)
		var fastest := 0.0
		for rate: float in line["rates"].values():
			fastest = maxf(fastest, absf(rate))
		var rpm := 0.0 if line["jammed"] else minf(ALONE, MOST / fastest) * engine_way(at, objects[at])
		for other: Vector3i in line["rates"]:
			out[other] = rpm * line["rates"][other]
	return out

## Which way round an engine turns when it goes forward, about x or z: 1 or -1.
static func engine_way(at: Vector3i, object: Dictionary) -> float:
	var ends := ends_of(at, object)
	return 1.0 if ends.is_empty() else ENGINE_WAY * signf(ends[0][1].dot(Vector3.ONE))
