extends CanvasLayer
## Tab block selector for Build mode. Left column lists materials (plus the
## Delete tool); the grid shows every shape in the chosen material. Picking a block selects it and switches to the Place tool.

@export var editor_path: NodePath
@export var mode_manager_path: NodePath

var _editor: Node
var _mode_manager: Node
var _panel: PanelContainer
var _material_list: VBoxContainer
var _grid: GridContainer
var _grid_title: Label
var _open := false

var _current_material := -1

func _ready() -> void:
	_editor = get_node(editor_path)
	_mode_manager = get_node_or_null(mode_manager_path)
	_editor.selector_requested.connect(_toggle)
	_build_ui()
	visible = false

## Tap-Tab opening is driven by the editor's selector_requested signal (the
## editor owns Tab so holding it can open the copy menu instead). While open,
## this consumes Tab/Esc/any outside click — including right-click — to close.
func _unhandled_input(event: InputEvent) -> void:
	if not _editor.active or not _open:
		return
	if event.is_action_pressed("block_selector") or event.is_action_pressed("ui_cancel"):
		_toggle()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		# clicked outside the panel (RMB cancels, LMB outside closes too)
		_toggle()
		get_viewport().set_input_as_handled()

func _toggle() -> void:
	_open = not _open
	visible = _open
	if _mode_manager:
		_mode_manager.set_frozen(_open)
	if _open:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _current_material < 0:
			_show_material(_editor.selected.y)
	else:
		# back to the captured first-person cursor if we're still in Build
		if _mode_manager and _mode_manager.mode == 1:  # Mode.BUILD
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _show_material(mat: int) -> void:
	_current_material = mat
	_grid_title.text = MaterialRegistry.get_name_of(mat).capitalize()
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	for shape in range(1, ShapeRegistry.count()):     # 0 is air
		var btn := Button.new()
		btn.text = ShapeRegistry.get_name_of(shape)
		btn.icon = MaterialRegistry.get_icon(mat)
		btn.expand_icon = true
		btn.custom_minimum_size = Vector2(96, 88)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.theme_type_variation = "BlockButton"
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func():
			_editor.select_block(Vector2i(shape, mat))
			_toggle())
		_grid.add_child(btn)

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -380.0
	_panel.offset_right = 380.0
	_panel.offset_top = -250.0
	_panel.offset_bottom = 250.0
	_panel.theme_type_variation = "BlocksPanel"
	add_child(_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 12)
	_panel.add_child(hbox)

	# left: delete tool + material list
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 170.0
	hbox.add_child(left)

	var title := Label.new()
	title.text = "BLOCKS  [Tab]"
	title.theme_type_variation = "PanelTitle"
	left.add_child(title)

	var del_btn := Button.new()
	del_btn.text = "✖ Delete Tool"
	del_btn.focus_mode = Control.FOCUS_NONE
	del_btn.theme_type_variation = "DeleteButton"
	del_btn.pressed.connect(func():
		_editor.set_tool(1)  # Tool.DELETE
		_toggle())
	left.add_child(del_btn)

	left.add_child(HSeparator.new())

	var mat_scroll := ScrollContainer.new()
	mat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(mat_scroll)

	_material_list = VBoxContainer.new()
	_material_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_material_list.add_theme_constant_override("separation", 2)
	mat_scroll.add_child(_material_list)

	for mat in MaterialRegistry.count():
		var btn := Button.new()
		btn.text = MaterialRegistry.get_name_of(mat).capitalize()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_show_material.bind(mat))
		_material_list.add_child(btn)

	# right: shape grid for the chosen material
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	hbox.add_child(right)

	_grid_title = Label.new()
	_grid_title.theme_type_variation = "GroupTitle"
	right.add_child(_grid_title)

	var grid_scroll := ScrollContainer.new()
	grid_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(grid_scroll)

	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	grid_scroll.add_child(_grid)
