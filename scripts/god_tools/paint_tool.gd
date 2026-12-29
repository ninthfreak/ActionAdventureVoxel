class_name PaintTool
extends GodTool
## Repaint the blocks in a circular brush: the top of the ground, or the face of a wall
## when one is clicked. It changes their shape and material, or only one of the two.

enum What { BOTH, MATERIAL, SHAPE }
const WHAT_NAMES := {What.BOTH: "Both", What.MATERIAL: "Material", What.SHAPE: "Shape"}
const WHAT_NOTES := {What.BOTH: "Changes shape and material.", What.MATERIAL: "Each block keeps its shape.",
	What.SHAPE: "Each block keeps its material."}

var _radius := 2
var _block := Blocks.of("cube", "asphalt")
var _what := What.BOTH

func get_display_name() -> String:
	return "Surface Paint"

func get_help() -> String:
	return "LMB: paint the ground or a wall. Right-drag to fly."

func build_options(container: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	container.add_child(row)
	var note := Label.new()
	note.theme_type_variation = "GodHelp"
	container.add_child(note)
	var set_used := _add_block_picker(container, _block, func(block: Vector2i) -> void: _block = block)
	var choose := func(what: What) -> void:
		_what = what
		note.text = WHAT_NOTES[what]
		set_used.call(what != What.MATERIAL, what != What.SHAPE)
	var group := ButtonGroup.new()
	for what: What in WHAT_NAMES:
		var button := Button.new()
		button.text = WHAT_NAMES[what]
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = what == _what
		button.theme_type_variation = "ModeButton"
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(choose.bind(what))
		row.add_child(button)
	choose.call(_what)

	var rlabel := Label.new()
	rlabel.text = "Radius: %d" % _radius
	container.add_child(rlabel)
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 8
	slider.step = 1
	slider.value = _radius
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(func(v):
		_radius = int(v)
		rlabel.text = "Radius: %d" % _radius)
	container.add_child(slider)

func on_primary(hit: Dictionary) -> void:
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"]
	var middle := Orientations.cell_at(hit["position"] - normal * 0.02)
	# a ramp counts as ground
	if absf(normal.y) < 0.5:
		_paint_wall(middle, normal)
	else:
		_paint_ground(middle)
	_flush()

func _paint_ground(middle: Vector3i) -> void:
	for off: Vector2i in _disk(_radius):
		var x := middle.x + off.x
		var z := middle.z + off.y
		var top: int = world.surface_y(x, z)
		if top != world.NO_SURFACE:
			_paint(Vector3i(x, top, z))

## The blocks level with the clicked one, but those another whole block covers.
func _paint_wall(middle: Vector3i, normal: Vector3) -> void:
	var out := Vector3i(signi(roundi(normal.x)), 0, 0) if absf(normal.x) > absf(normal.z) \
		else Vector3i(0, 0, signi(roundi(normal.z)))
	var along := Vector3i(out.z, 0, out.x)
	for off: Vector2i in _disk(_radius):
		var at := middle + along * off.x + Vector3i.UP * off.y
		var before := at + out
		var cover: Vector2i = world.get_block(before.x, before.y, before.z)
		if Blocks.is_solid(world.get_block(at.x, at.y, at.z)) \
				and not (Blocks.is_solid(cover) and ShapeRegistry.is_full_cube(cover.x)):
			_paint(at)

func _paint(at: Vector3i) -> void:
	var was: Vector2i = world.get_block(at.x, at.y, at.z)
	match _what:
		What.BOTH:
			_put(at.x, at.y, at.z, _block)
		What.MATERIAL:
			_put(at.x, at.y, at.z, Vector2i(was.x, _block.y), world.get_rot(at.x, at.y, at.z))
		What.SHAPE:
			_put(at.x, at.y, at.z, Vector2i(_block.x, was.y), world.get_rot(at.x, at.y, at.z))
