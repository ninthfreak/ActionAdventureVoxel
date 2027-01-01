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

static func is_missing(block: Vector2i) -> bool:
	return ShapeRegistry.is_missing(block.x) or MaterialRegistry.is_missing(block.y)

## The material's number that the shaders draw it by: one whose shape is missing is checkered too.
static func drawn_as(block: Vector2i) -> int:
	return MaterialRegistry.CHECKERED if ShapeRegistry.is_missing(block.x) else block.y

## For people: "Brick, Slab Half".
static func label(block: Vector2i) -> String:
	if block.x == ShapeRegistry.AIR:
		return "Air"
	return "%s, %s" % [MaterialRegistry.label(block.y), ShapeRegistry.label(block.x)]
