class_name Ledge
extends RefCounted
## Finds an edge the player can hang from and climb onto, with Godot's own ray and shape
## queries (of the blocks, not of people): a wall in front, a level top in reach of the hands, and room to stand on it.

## How far into the top the hands and the feet go, from the edge.
const HANDS_IN := 0.02
const STAND_IN := 0.32
## The body starts to turn this far from a corner; nearer than this to one it is kept in mind;
## and corners are looked for this far off.
const BEND := 0.25
const NEAR := 0.42
const LOOK := 0.6
## At an outside corner the body is this share as far off as from a wall: any further, and the
## arms do not reach around it.
const TIGHT := 0.8
## Looked for this far in from the edge, so a cut as small as a chamfered block's is no gap.
const CUT := 0.15
## A top this level or more can be stood on (the y of its normal).
const LEVEL := 0.95

## On the edge, in front of the body.
var edge := Vector3.ZERO
## Out of the wall, level.
var out := Vector3.ZERO

## Around the corner, once one is near: the edge there, which way it is (1 to the right as the
## player hangs, -1 to the left), where, and whether it is an outside one.
var beyond: Ledge
var beyond_side := 0
var corner := Vector3.ZERO
var outside := false

## Along the edge, to the right of who hangs from it.
func right() -> Vector3:
	return Vector3.UP.cross(out).normalized()

func to_corner() -> float:
	return (corner - edge).dot(right()) * beyond_side if beyond else INF

## How far into the bend of a corner this is: 0 before it, 1 at the corner.
func bend() -> float:
	return clampf(1.0 - to_corner() / BEND, 0.0, 1.0) if beyond else 0.0

## Which way the body is from the edge: out of the wall, and turning around a corner.
func normal() -> Vector3:
	return out.slerp((out + beyond.out).normalized(), bend()) if bend() > 0.0 else out

## A place on the edge so far to the right (-: left), around the corner too, and `into` the top.
func point(along_it: float, into: float) -> Vector3:
	var over := along_it * beyond_side - to_corner() if beyond else -1.0
	if over > 0.0:
		return corner + beyond.right() * beyond_side * over - beyond.out * into
	return edge + right() * along_it - out * into

## Where the body is, so far off the wall, at the height of the edge.
func hang(off: float) -> Vector3:
	if bend() <= 0.0:
		return edge + out * off
	var middle := (out + beyond.out).normalized()
	var before := out * off - right() * beyond_side * BEND                  # from the corner, as the bend starts
	var at_corner := middle * (off * TIGHT if outside else off / middle.dot(out))
	return corner + before.lerp(at_corner, bend())                          # straight: an arc swings the shoulders away

## Where the feet are once up.
func stand() -> Vector3:
	var clear := maxf(STAND_IN - to_corner(), 0.0) if outside else 0.0
	return edge - out * STAND_IN - right() * beyond_side * clear

## The edge ahead (`toward`, level) whose top is between two heights, or null.
static func find(body: CharacterBody3D, feet: Vector3, toward: Vector3, reach: float, lowest: float,
		highest: float) -> Ledge:
	var found := edge_at(body, feet, toward, reach, lowest, highest)
	return found if found and found.holds(body) else null

## The same, whether or not there is room to stand on it.
static func edge_at(body: CharacterBody3D, feet: Vector3, toward: Vector3, reach: float, lowest: float,
		highest: float) -> Ledge:
	var space := body.get_world_3d().direct_space_state
	var skip: Array[RID] = [body.get_rid()]
	# the top first, just past where the wall would be
	var top := _down(space, skip, feet + toward * reach, lowest, highest)
	if top.is_empty():
		return null
	# then the wall under it, and which way it faces
	var from := Vector3(feet.x, top.position.y - 0.1, feet.z)
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + toward * reach,
		1, skip))
	if wall.is_empty() or absf(wall.normal.y) > 0.3:
		return null
	var found := Ledge.new()
	found.out = Vector3(wall.normal.x, 0.0, wall.normal.z).normalized()
	found.edge = Vector3(wall.position.x, top.position.y, wall.position.z)
	return found if toward.dot(-found.out) >= 0.5 else null

## The edge further along, `by` meters to the right (-: left), and around corners; or null where
## it does not go on, or not at this height, under the hand that goes first too.
func along(body: CharacterBody3D, by: float, hand: float) -> Ledge:
	var side := 1 if by > 0.0 else -1
	if beyond and side == beyond_side and absf(by) >= to_corner():
		var around := _copy_of(beyond)
		around.edge = corner + around.right() * side * (absf(by) - to_corner())
		around._join(_copy_of(self), corner, -side, outside)
		return around

	var further := _copy_of(self)
	further.edge += right() * by
	if beyond and (side == beyond_side or to_corner() + absf(by) < NEAR):
		further._join(beyond, corner, beyond_side, outside)
		return further if further.is_there(body) else null
	further.beyond = null
	further.beyond_side = 0
	further.outside = false
	if further._look_around(body, side):
		return further if further.is_there(body) else null
	if not further.is_there(body) or not further.holds(body):
		return null
	for reach: float in [hand, hand + CUT * 2.0]:                          # the second: over a small cut
		var held := edge_at(body, further.edge + out * 0.3 + right() * side * reach, -out, 0.5, edge.y - 0.05, edge.y + 0.05)
		if held and held.out.dot(out) > 0.95 and absf((held.edge - edge).dot(out)) < 0.05:
			return further
	return null

static func _copy_of(from: Ledge) -> Ledge:
	var copy := Ledge.new()
	copy.edge = from.edge
	copy.out = from.out
	return copy

func _join(to: Ledge, at: Vector3, side: int, is_outside: bool) -> void:
	beyond = to
	corner = at
	beyond_side = side
	outside = is_outside

## Look for a corner a little further that way, with an edge as high around it that one can
## hang from; and join it.
func _look_around(body: CharacterBody3D, side: int) -> bool:
	var way := right() * side
	var space := body.get_world_3d().direct_space_state
	var from := edge + out * 0.15 - Vector3.UP * 0.1
	var ahead := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * LOOK, 1, [body.get_rid()]))
	var found: Ledge
	if ahead:                                        # a wall in the way: an inside corner
		found = edge_at(body, edge + out * 0.15, way, from.distance_to(ahead.position) + 0.1, edge.y - 0.05, edge.y + 0.05)
	elif _down(space, [body.get_rid()], edge + way * LOOK - out * CUT, edge.y - 0.05, edge.y + 0.05).is_empty():
		found = edge_at(body, edge + way * LOOK - out * CUT, -way, LOOK, edge.y - 0.05, edge.y + 0.05)
	if not found or absf(found.out.dot(out)) > 0.3:       # only square ones: slanted faces are too short to hang from
		return false
	# where the two edges meet
	var along_it := (found.edge - edge).dot(found.out) / way.dot(found.out)
	_join(found, edge + way * along_it, side, not ahead)
	var after := _copy_of(found)
	after.edge = corner + found.right() * side * NEAR
	after.edge.y = edge.y
	if after.holds(body):
		return true
	beyond = null
	beyond_side = 0
	outside = false
	return false

## Whether it is there still.
func is_there(body: CharacterBody3D) -> bool:
	return not _down(body.get_world_3d().direct_space_state, [body.get_rid()], edge - out * CUT \
		- right() * beyond_side * 0.05, edge.y - 0.05, edge.y + 0.05).is_empty()

## Whether it has a top to stand on and room for the body, on it and (but in a corner) on the way up.
func holds(body: CharacterBody3D) -> bool:
	var space := body.get_world_3d().direct_space_state
	var skip: Array[RID] = [body.get_rid()]
	if _down(space, skip, stand(), edge.y - 0.05, edge.y + 0.05).is_empty():
		return false
	var col := body.get_node("Collision") as CollisionShape3D
	var capsule := col.shape as CapsuleShape3D
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = capsule
	room.collision_mask = body.collision_mask
	room.exclude = skip
	# blocks are hollow to a shape wholly inside one: the top is asked for as well
	if not beyond and not space.intersect_ray(PhysicsRayQueryParameters3D.create(hang(capsule.radius) + Vector3.UP * 0.5,
			hang(capsule.radius) - Vector3.UP * 0.5, 1, skip)).is_empty():
		return false
	for place: Vector3 in [stand()] if beyond else [stand(), hang(capsule.radius + 0.02)]:
		room.transform.origin = place + Vector3.UP * (capsule.height * 0.5 + 0.05)
		if not space.intersect_shape(room, 1).is_empty():
			return false
	return true

static func _down(space: PhysicsDirectSpaceState3D, skip: Array[RID], at: Vector3, lowest: float,
		highest: float) -> Dictionary:
	for aside: float in [0.0, 0.01]:                       # a ray right on the seam of two blocks can slip through
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x + aside, highest, at.z + aside),
			Vector3(at.x + aside, lowest, at.z + aside), 1, skip))
		if not hit.is_empty():
			return hit if hit.normal.y >= LEVEL else {}
	return {}
