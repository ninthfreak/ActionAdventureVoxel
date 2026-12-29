class_name OldBlocks
## The blocks as they were named until 2026-12-29, "material.shape", as blocks of today.
## For the map generator until its names are written out (docs/INTEGRATION.md, phase 1,
## step 5), and for maps saved before then: once none are left, this file goes.

## Shapes that were renamed or retired. "" is air: `opening` was a block with a hole
## through it, for windows, and leaves a hole. The owner retired both; what stands in for
## them is for the owner to confirm (docs/INTEGRATION.md, phase 1, "Still open").
const SHAPES := {"octagon": "octagon-full", "stairs-2": "stairs-4", "opening": ""}
## Materials the editor's set names otherwise, or does not have: wood is the nearest to
## the tree trunks.
const MATERIALS := {"brick-grey": "brick-gray", "oak": "wood", "birch": "wood"}

## Vector2i(shape, material), air for "air" and for a retired shape with nothing in its
## place, and Vector2i(-1, -1) for a name nothing is known by.
static func find(old_name: String) -> Vector2i:
	var shape := old_name.get_slice(".", 1)
	var material := old_name.get_slice(".", 0)
	shape = SHAPES.get(shape, shape)
	if old_name == "air" or shape.is_empty():
		return Blocks.AIR
	var out := Vector2i(ShapeRegistry.get_id(shape), MaterialRegistry.get_id(MATERIALS.get(material, material)))
	return out if out.x >= 0 and out.y >= 0 else Vector2i(-1, -1)

static func of(old_name: String) -> Vector2i:
	var out := find(old_name)
	if out.x < 0:
		push_error("no block is known by the old name %s" % old_name)
		return Blocks.AIR
	return out
