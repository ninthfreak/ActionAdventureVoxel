extends CanvasLayer
## Tab in Build mode: the picker of blocks and objects, with the Look, Marker and Delete tools at its top. Picking a shape
## or a material selects the block and switches to the Place tool.

@export var editor_path: NodePath
@export var mode_manager_path: NodePath

var _editor: Node
var _mode_manager: Node
var _picker: BlockPicker

## Tap-Tab opening is driven by the editor's selector_requested signal (the
## editor owns Tab so holding it can open the copy menu instead).
func _ready() -> void:
	_editor = get_node(editor_path)
	_mode_manager = get_node_or_null(mode_manager_path)
	_editor.selector_requested.connect(_open)

	_picker = BlockPicker.new()
	_picker.visible = false
	_picker.chosen.connect(_editor.select_block)
	_picker.object_chosen.connect(_editor.select_object)
	_picker.popup_hide.connect(_on_closed)
	var look := Button.new()
	look.text = "Look Tool"
	look.focus_mode = Control.FOCUS_NONE
	look.pressed.connect(func() -> void:
		_editor.set_tool(2)  # Tool.LOOK
		_picker.hide())
	_picker.add_action(look)
	var marker := Button.new()
	marker.text = "Marker Tool"
	marker.focus_mode = Control.FOCUS_NONE
	marker.pressed.connect(func() -> void:
		_editor.set_tool(3)  # Tool.MARK
		_picker.hide())
	_picker.add_action(marker)
	var delete := Button.new()
	delete.text = "✖ Delete Tool"
	delete.focus_mode = Control.FOCUS_NONE
	delete.theme_type_variation = "DeleteButton"
	delete.pressed.connect(func() -> void:
		_editor.set_tool(1)  # Tool.DELETE
		_picker.hide())
	_picker.add_action(delete)
	_picker.add_objects()
	add_child(_picker)

func _open() -> void:
	if _mode_manager:
		_mode_manager.set_frozen(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_picker.block = _editor.selected
	_picker.show_object(_editor.selected_object, _editor.selected_palette)
	_picker.popup_centered()

func _on_closed() -> void:
	if _mode_manager:
		_mode_manager.set_frozen(false)
		# back to the captured first-person cursor if we're still in Build
		if _mode_manager.mode == 1:  # Mode.BUILD
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
