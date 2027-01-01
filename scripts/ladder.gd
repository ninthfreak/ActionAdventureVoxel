class_name Ladder
extends RefCounted
## A ladder to climb: objects with a spot named "Climb" (VoxelCharacterMaker's editor makes them),
## one over the other and facing the same way. The rungs are 25 cm apart, on from one block to the
## next, the lowest half of that over the floor (its core/starter_works.gd).

const RUNG := 0.25
const FIRST := 0.148                                  ## the top of the lowest rung
const OFF := 0.26                                     ## the body is this far out from the rails
const TO_RUNG := 0.05                                 ## and the rungs this much further in
## On the lowest rungs the body is further out, clear of the ladder: there it steps on and off.
const CLEAR := 0.12
const SOLE := 0.06                                    ## a foot's rung is this far over the body's feet, at least

static var _known := {}                               ## object -> [how far its front is, the way one faces, how high it reaches], or []

## In the middle at its foot, where the body is as it climbs; and the way it faces.
var foot := Vector3.ZERO
var into := Vector3.ZERO
var top := 0.0
## From there to the wall behind it.
var wall := 0.0

func right() -> Vector3:
	return into.cross(Vector3.UP)

## The feet's lowest place on it.
func low() -> float:
	return foot.y + FIRST - SOLE

## And the highest, for hands that hold so far over the feet.
func high(hands: float) -> float:
	return maxf(top - RUNG + FIRST - hands, low())

## Where the feet are, so high up.
func place(height: float) -> Vector3:
	var out := CLEAR * (1.0 - clampf((height - low()) / RUNG, 0.0, 1.0))
	return Vector3(foot.x, height, foot.z) - into * out

## The ladder steered onto from here: up it from in front, or down it from the floor at its top.
static func near(world: Node, feet: Vector3, toward: Vector3, on_floor: bool) -> Ladder:
	for y in [floori(feet.y + 0.9), floori(feet.y + 0.1), floori(feet.y - 0.6)]:
		for x in range(roundi(feet.x) - 1, roundi(feet.x) + 2):
			for z in range(roundi(feet.z) - 1, roundi(feet.z) + 2):
				var found := at(world, Vector3i(x, y, z))
				if found and (found.is_before(feet, toward) or on_floor and found.is_over(feet, toward)):
					return found
	return null

func is_before(feet: Vector3, toward: Vector3) -> bool:
	var ahead := (feet - foot).dot(into)
	return toward.dot(into) > 0.7 and absf((feet - foot).dot(right())) < 0.35 and ahead > -0.25 and ahead < 0.3 \
		and feet.y > foot.y - 0.9 and feet.y < top - 0.3

## On the floor at its top, going out over the edge there.
func is_over(feet: Vector3, toward: Vector3) -> bool:
	var ahead := (feet - foot).dot(into)
	return toward.dot(into) < -0.7 and absf((feet - foot).dot(right())) < 0.4 and ahead > 0.0 \
		and ahead < wall + (0.35 if feet.y < top - 0.3 else 0.2) and feet.y > top - 1.3 and feet.y < top + 0.6

## The ladder one of whose pieces is in this cell, or null.
static func at(world: Node, cell: Vector3i) -> Ladder:
	var here: Variant = world.object_at(cell)
	if here == null or _facts(world.objects[here]["id"]).is_empty():
		return null
	var from: Vector3i = here
	var to: Vector3i = here
	while _goes_on(world, from, from + Vector3i.DOWN):
		from = world.object_at(from + Vector3i.DOWN)
	while _goes_on(world, to, to + Vector3i.UP * _tall(world, to)):
		to += Vector3i.UP * _tall(world, to)
	var one: Dictionary = world.objects[here]
	var facts := _facts(one["id"])
	var stands := ObjectRegistry.transform_of(one["id"], from, one["turn"])
	var found := Ladder.new()
	found.into = (stands.basis * (facts[1] as Vector3)).normalized()
	found.foot = stands.origin + found.into * (float(facts[0]) - OFF)
	found.top = to.y + float(_facts(world.objects[to]["id"])[2])     # a half or a quarter one ends within its block
	found.wall = 0.5 - float(facts[0]) + OFF
	return found

static func _goes_on(world: Node, one: Vector3i, next: Vector3i) -> bool:
	var there: Variant = world.object_at(next)
	return there != null and there.x == one.x and there.z == one.z and not _facts(world.objects[there]["id"]).is_empty() \
		and world.objects[there]["turn"] == world.objects[one]["turn"]

static func _tall(world: Node, one: Vector3i) -> int:
	return ObjectRegistry.size_of(world.objects[one]["id"]).y

static func _facts(object: String) -> Array:
	if not _known.has(object):
		_known[object] = []
		for spot: Dictionary in ObjectRegistry.spots_of(object):
			if spot.get("name") != "Climb":
				continue
			var facing := Basis(Vector3.UP, deg_to_rad(float(spot["facing"]))) * Vector3.FORWARD
			var front := INF
			var high := 0.0
			var one := ObjectRegistry.make(object)
			for found: Array in ObjectRegistry.meshes(one):
				var box: AABB = found[1] * found[0].get_aabb()
				for i in 8:
					front = minf(front, box.get_endpoint(i).dot(facing))
					high = maxf(high, box.get_endpoint(i).y)
			one.free()
			_known[object] = [front, facing, high]
	return _known[object]

## The edge of the floor at its top, to climb over onto; null if there is none, or no room.
func edge_at_top(world: Node, body: CharacterBody3D) -> Ledge:
	var space := body.get_world_3d().direct_space_state
	var over := Vector3(foot.x, top + 0.6, foot.z) + into * (wall + Ledge.STAND_IN)
	var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(over, over + Vector3.DOWN * 1.9, 1, [body.get_rid()]))
	if down.is_empty() or down.normal.y < Ledge.LEVEL:
		return null
	var edge := Ledge.new()
	edge.out = -into
	edge.edge = Vector3(foot.x, down.position.y, foot.z) + into * wall
	var from := Vector3(foot.x, down.position.y - 0.1, foot.z)
	var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + into * (wall + 0.5), 1, [body.get_rid()]))
	if side:
		edge.edge += into * ((side.position - edge.edge).dot(into))
	var capsule := (body.get_node("Collision") as CollisionShape3D).shape as CapsuleShape3D
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = capsule
	room.collision_mask = 1
	room.exclude = [body.get_rid()]
	room.transform.origin = edge.stand() + Vector3.UP * (capsule.height * 0.5 + 0.05)
	if not space.intersect_shape(room, 1).is_empty():
		return null
	for place_over: Vector3 in [edge.stand(), foot]:   # blocks are hollow to a shape wholly inside one
		for y in [0.1, 1.1]:
			var cell := Orientations.cell_at(Vector3(place_over.x, down.position.y + y, place_over.z))
			if Blocks.is_solid(world.get_block(cell.x, cell.y, cell.z)) and not (place_over != foot and y < 1.0):
				return null
	return edge

## Whether a body so tall has no block over it with its feet here.
func is_clear(world: Node, height: float, tall: float) -> bool:
	var cell := Orientations.cell_at(Vector3(foot.x, height + tall, foot.z))
	return not Blocks.is_solid(world.get_block(cell.x, cell.y, cell.z))
