class_name Blocks
## A block is a shape and a material, by their ids: Vector2i(shape, material). Where one is
## placed it has a turn too (Orientations): Vector3i(shape, material, turn).

const AIR := Vector2i.ZERO

## A block by name; air, and an error, if there is no such shape or material.
static func of(shape: String, material: String) -> Vector2i:
	var out := Vector2i(ShapeRegistry.get_id(shape), MaterialRegistry.get_id(material))
	if out.x < 0 or out.y < 0:
		push_error("no block of shape %s in %s" % [shape, material])
		return AIR
	return out

static func is_solid(block: Vector2i) -> bool:
	return block.x != ShapeRegistry.AIR and MaterialRegistry.collides(block.y)

## For people: "Brick, slab-half".
static func label(block: Vector2i) -> String:
	if block.x == ShapeRegistry.AIR:
		return "Air"
	return "%s, %s" % [MaterialRegistry.get_name_of(block.y).capitalize(), ShapeRegistry.get_name_of(block.x)]
