class_name GodTool
extends RefCounted
## Base class for God-mode tools. A tool receives the VoxelWorld on creation,
## may build an options panel, and reacts to primary (LMB) clicks in the world.
## Right mouse is reserved for the free-fly camera, so multi-step tools (e.g.
## the wall tool) chain successive primary clicks instead.

var world: Node
## The blocks this click changes so far: where -> what, a
## Vector3i(shape, material, rot).
var _cells: Dictionary = {}

func _init(voxel_world: Node) -> void:
	world = voxel_world

func get_display_name() -> String:
	return "Tool"

func get_help() -> String:
	return ""

## Populate the per-tool options area. Default: nothing.
func build_options(_container: VBoxContainer) -> void:
	pass

## Called on a left click that hit the world. `hit` has "position"/"normal",
## or is empty when the ray missed (some tools still act, e.g. Regenerate).
func on_primary(_hit: Dictionary) -> void:
	pass

## Reset any in-progress state (e.g. a pending wall start point).
func on_deactivate() -> void:
	_cells = {}

## Two lists to choose a block with, its material and its shape; `chosen` is called with
## the block at each change.
func _add_block_picker(container: VBoxContainer, block: Vector2i, chosen: Callable) -> void:
	var material := OptionButton.new()
	for id in MaterialRegistry.count():
		material.add_item(MaterialRegistry.get_name_of(id).capitalize(), id)
	material.select(material.get_item_index(block.y))
	var shape := OptionButton.new()
	for id in range(1, ShapeRegistry.count()):       # 0 is air
		shape.add_item(ShapeRegistry.get_name_of(id), id)
	shape.select(shape.get_item_index(block.x))
	for list: OptionButton in [material, shape]:
		list.focus_mode = Control.FOCUS_NONE
		list.item_selected.connect(func(_i: int) -> void:
			chosen.call(Vector2i(shape.get_selected_id(), material.get_selected_id())))
		container.add_child(list)

# --- batched editing helpers --------------------------------------------------

func _put(wx: int, wy: int, wz: int, block: Vector2i, rot: int = 0) -> void:
	_cells[Vector3i(wx, wy, wz)] = Vector3i(block.x, block.y, rot)

## Put them in the world, all at once: one step for Undo to take back.
func _flush() -> void:
	world.edit(get_display_name(), _cells)
	_cells = {}

## Integer disk of (x,z) offsets within `radius`, for brush-style tools.
func _disk(radius: int) -> Array:
	var out := []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if dx * dx + dz * dz <= radius * radius:
				out.append(Vector2i(dx, dz))
	return out
