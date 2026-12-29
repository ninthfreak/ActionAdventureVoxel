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

## Two buttons that show the block's shape and material and open the picker; `chosen` is
## called with the block at each change. Returns the picker's say in which of them count:
## call it with (shape, material).
func _add_block_picker(container: VBoxContainer, block: Vector2i, chosen: Callable) -> Callable:
	var picker := BlockPicker.new()
	picker.visible = false
	container.add_child(picker)
	var shape := _add_pick_button(container, picker)
	var material := _add_pick_button(container, picker)
	var show := func(now: Vector2i) -> void:
		shape.icon = ShapeRegistry.get_icon(now.x)
		shape.text = ShapeRegistry.label(now.x)
		material.icon = MaterialRegistry.get_icon(now.y)
		material.text = MaterialRegistry.label(now.y)
	picker.block = block
	show.call(block)
	picker.chosen.connect(show)
	picker.chosen.connect(chosen)
	return func(uses_shape: bool, uses_material: bool) -> void:
		picker.set_used(uses_shape, uses_material)
		shape.disabled = not uses_shape
		material.disabled = not uses_material

func _add_pick_button(container: VBoxContainer, picker: BlockPicker) -> Button:
	var button := Button.new()
	button.add_theme_constant_override("icon_max_width", 40)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(picker.popup_centered)
	container.add_child(button)
	return button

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
