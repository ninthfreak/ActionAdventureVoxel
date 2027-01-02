class_name ShaftRun
extends RefCounted

## Where a line of driveshafts has its couplings (owner, 2027-01; SPEC.md section 7.10, "What carries power"): "they would use longer
## driveshafts and fewer couplings when possible". A run is plain driveshafts end to end. Whatever is at an end of it (a gearbox, a bearing, a
## wall's housing, a belt wheel, an engine, nothing) counts as a coupling. It has the fewest couplings that leave no length over LONGEST blocks,
## and they are the same out from its middle both ways. Each shaft object has two halves of a coupling, the pieces LEFT and RIGHT, on "Turn".
## A game copies this file in, and when its objects change:
##
##   var faces := ShaftRun.faces({cell: [axis, plain], ...}, func(cell: Vector3i, way: Vector3i) -> bool: ...)
##       every shaft block there is: axis, Vector3i(1, 0, 0) or (0, 0, 1), the way it lies; plain, false for a bearing's or a wall's.
##       The callable says whether what joins it on that side is bolted on, being thicker or having a coupling of its own: a gearbox, an engine.
##   ShaftRun.dress(node, faces[cell])        for each: shows, hides or moves its two halves
##
## Nothing runs each frame: the halves turn with "Turn".

const LONGEST := 3                          ## blocks between couplings, at most
const LEFT := "Coupling left"               ## at the object's -x, in Godot
const RIGHT := "Coupling right"

const NONE := 0
const FACE := 1                             ## the half is at its side of the block
const MIDDLE := 2                           ## both halves meet in the middle of the block


## Where the couplings of a run of so many blocks are, in blocks from its start. All are between two blocks, but that the middle one of a run of
## 5, 11, 17 ... blocks is in the middle of the block there: nowhere else is the middle.
static func couplings(blocks: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var at := 0.0
	var all := lengths(blocks)
	for i in all.size() - 1:
		at += all[i]
		out.append(at)
	return out


## How long each length of shaft is, from the run's start to its end. What is short of LONGEST is at the ends, or in the middle if it is one.
static func lengths(blocks: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if blocks < 1:
		return out
	var many := ceili(float(blocks) / LONGEST)
	out.resize(many)
	out.fill(LONGEST)
	var short := many * LONGEST - blocks
	if short % 2 == 1 and many % 2 == 0:                      # the middle is a coupling: what is over one each, from both beside it
		out[many / 2 - 1] -= 0.5
		out[many / 2] -= 0.5
		short -= 1
	elif short % 2 == 1:
		out[many / 2] -= 1.0
		short -= 1
	for i in short / 2:
		out[i] -= 1.0
		out[many - 1 - i] -= 1.0
	return out


## What each shaft block shows at its two sides, the lower along its axis first: {cell: [NONE, FACE or MIDDLE, the same]}.
static func faces(shafts: Dictionary, bolted: Callable) -> Dictionary:
	var out := {}
	for cell: Vector3i in shafts:
		var axis: Vector3i = shafts[cell][0]
		out[cell] = [FACE if bolted.call(cell, -axis) else NONE, FACE if bolted.call(cell, axis) else NONE]
	for cell: Vector3i in shafts:
		var axis: Vector3i = shafts[cell][0]
		var plain := func(at: Vector3i) -> bool: return shafts.has(at) and shafts[at][0] == axis and bool(shafts[at][1])
		if not plain.call(cell) or plain.call(cell - axis):
			continue                                          # not where a run starts
		var blocks := 1
		while plain.call(cell + axis * blocks):
			blocks += 1
		for at in couplings(blocks):
			if is_equal_approx(at, roundf(at)):
				out[cell + axis * (roundi(at) - 1)][1] = FACE
				out[cell + axis * roundi(at)][0] = FACE
			else:
				out[cell + axis * floori(at)] = [MIDDLE, MIDDLE]
	return out


## A shaft object's node shown so. Turned about, its own -x may be the upper side: seen to here.
static func dress(object: Node3D, sides: Array) -> void:
	var about := object.transform.basis.x.dot(Vector3.ONE) < 0.0
	for i in 2:
		var half := object.find_child([LEFT, RIGHT][i], true, false) as Node3D
		if half == null:
			continue                                          # exported before it had them apart
		var side: int = sides[1 - i if about else i]
		half.visible = side != NONE
		half.position.x = (0.5 if i == 0 else -0.5) if side == MIDDLE else 0.0
