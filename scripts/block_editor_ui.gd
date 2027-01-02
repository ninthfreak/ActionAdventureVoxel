extends CanvasLayer

@export var editor_path: NodePath

var _panel: PanelContainer
var _block_label: Label
var _mode_label: Label
var _editor: Node
var _crosshair: Control

## Simple + reticle with a dark backing line so it reads on any surface.
class Crosshair:
	extends Control

	func _draw() -> void:
		var c := size * 0.5
		var arms := [
			[Vector2(-13, 0), Vector2(-4, 0)], [Vector2(4, 0), Vector2(13, 0)],
			[Vector2(0, -13), Vector2(0, -4)], [Vector2(0, 4), Vector2(0, 13)],
		]
		for a: Array in arms:
			draw_line(c + a[0], c + a[1], Color(0, 0, 0, 0.8), 4.0)
		for a: Array in arms:
			draw_line(c + a[0], c + a[1], Color(1, 1, 1, 0.95), 2.0)

func _ready() -> void:
	_editor = get_node(editor_path)
	_editor.editor_toggled.connect(_on_editor_toggled)
	_editor.block_selected.connect(_on_block_selected)
	_editor.tool_changed.connect(_on_tool_changed)
	_editor.fits_changed.connect(_update_block_label)
	_editor.looked_changed.connect(_update_block_label)
	_editor.get_node(_editor.voxel_world_path).marks_changed.connect(_update_block_label)
	_build_ui()
	_panel.visible = false

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH   # stays in the middle, however wide
	_panel.offset_left = -120.0
	_panel.offset_right = 120.0
	_panel.offset_top = 44.0                          # below the menu bar

	_panel.theme_type_variation = "BuildPanel"

	var vbox := VBoxContainer.new()
	_panel.add_child(vbox)

	_mode_label = Label.new()
	_mode_label.text = "BLOCK EDITOR"
	_mode_label.theme_type_variation = "PanelTitle"
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_mode_label)

	_block_label = Label.new()
	_block_label.theme_type_variation = "BlockName"
	_block_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_block_label)

	var help := Label.new()
	help.text = "Tab: blocks, objects (hold: copy)  R: rotate (hold: orient)  LMB: apply  RMB: put away  Ctrl+Z: undo  L: camera"
	help.theme_type_variation = "BuildHelp"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(help)

	var mark_help := Label.new()
	mark_help.text = "E: use what you point at  Look Tool: double-click puts a marker, RMB takes one away"
	mark_help.theme_type_variation = "BlockName"
	mark_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(mark_help)

	add_child(_panel)

	_crosshair = Crosshair.new()
	_crosshair.set_anchors_preset(Control.PRESET_FULL_RECT)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.visible = false
	add_child(_crosshair)

## The crosshair is there while the middle of the view aims: not while the mouse is free
## (Esc, the block list), nor under the menus that open in the middle.
func _process(_delta: float) -> void:
	_crosshair.visible = _editor.aiming()

func _on_editor_toggled(is_active: bool) -> void:
	_panel.visible = is_active
	if is_active:
		_update_block_label()

func _on_block_selected(_block: Vector2i) -> void:
	_update_block_label()

func _on_tool_changed(_tool: int) -> void:
	_update_block_label()

func _update_block_label() -> void:
	if _editor.tool == 2:  # Tool.LOOK
		_block_label.text = _editor.looked_text() if _editor.looked_text() else "Look: click a block to see where it is, double-click to put marker %d on it" % _editor.next_marker()
		_block_label.theme_type_variation = "BlockName"
	elif _editor.tool == 3:  # Tool.MARK
		_block_label.text = "Marker: click to put down marker %d. The Delete tool takes one away" % _editor.next_marker()
		_block_label.theme_type_variation = "BlockName"
	elif _editor.tool == 1:  # Tool.DELETE
		_block_label.text = "DELETE MODE"
		_block_label.theme_type_variation = "DeleteName"
	else:
		_block_label.text = "Place: " + (Blocks.label(_editor.selected) if not _editor.selected_object else
			ObjectRegistry.label(_editor.selected_object) + (", " + ObjectRegistry.palette_label(_editor.selected_object, _editor.selected_palette).to_lower() if _editor.selected_palette else "") + ("  (%s)" % _editor.object_trouble() if _editor.object_trouble() else ""))
		_block_label.theme_type_variation = "BlockName"
