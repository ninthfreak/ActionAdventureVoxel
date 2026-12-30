class_name Ledge
extends RefCounted
## Finds an edge the player can hang from and climb onto, with Godot's own ray and shape
## queries (of the blocks, not of people): a wall in front, a level top in reach of the hands, and room to stand on it.

## How far into the top the hands and the feet go, from the edge.
const HANDS_IN := 0.02
const STAND_IN := 0.32
## A top this level or more can be stood on (the y of its normal).
const LEVEL := 0.95

## On the edge, in front of the body.
var edge := Vector3.ZERO
## Out of the wall, level.
var out := Vector3.ZERO

## Where the feet are once up.
func stand() -> Vector3:
	return edge - out * STAND_IN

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

## The same edge further along (`by`, level), if it goes on there as straight and as high, under
## the hand that goes first too; or null.
func along(body: CharacterBody3D, by: Vector3, hand: float) -> Ledge:
	var from := edge + out * 0.3 + by
	var further := find(body, from, -out, 0.5, edge.y - 0.05, edge.y + 0.05)
	var held := edge_at(body, from + by.normalized() * hand, -out, 0.5, edge.y - 0.05, edge.y + 0.05)
	for each: Ledge in [further, held]:
		if not each or each.out.dot(out) < 0.95:
			return null
	return further

## Whether it is there still, with a top to stand on and room for the body, on it and on the way up.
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
	for place: Vector3 in [stand(), edge + out * (capsule.radius + 0.02)]:
		room.transform.origin = place + Vector3.UP * (capsule.height * 0.5 + 0.05)
		if not space.intersect_shape(room, 1).is_empty():
			return false
	return true

static func _down(space: PhysicsDirectSpaceState3D, skip: Array[RID], at: Vector3, lowest: float,
		highest: float) -> Dictionary:
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, highest, at.z),
		Vector3(at.x, lowest, at.z), 1, skip))
	return hit if not hit.is_empty() and hit.normal.y >= LEVEL else {}
