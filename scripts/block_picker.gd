class_name BlockPicker
extends PopupPanel
## Chooses a block: its shape on one side, its material on the other, each on its own.
## A click chooses, and the panel stays open for the other; a click beside it, Esc or Tab
## closes it. Build mode and the God tools all choose with it.

signal chosen(block: Vector2i)
## Only with the page of objects (add_objects): a click chooses one and closes the picker.
signal object_chosen(object: String)

const SHAPE_TILE := Vector2(88.0, 84.0)
const MATERIAL_TILE := Vector2(98.0, 104.0)
const PICTURE := 44
const OBJECT_COLUMNS := 9
const HELP := "Click a shape and a material. Click outside to close."
const SHAPE_COLUMNS := 3
const MATERIAL_COLUMNS := 7
const HEIGHT := 452.0                                ## of the grids: today's set fits without scrolling

var block := Blocks.AIR: set = _set_block

var _shapes: Array[Button] = []                      ## by id, from 1: 0 is air
var _materials: Array[Button] = []                   ## by id
var _shape_title: Label
var _material_title: Label
var _header := HBoxContainer.new()
var _help := Label.new()
var _rows := VBoxContainer.new()
var _blocks_page := HBoxContainer.new()
var _objects := {}                                   ## name -> Button
var _tabs: TabBar

func _init() -> void:
	theme_type_variation = "BlocksPanel"
	_rows.add_theme_constant_override("separation", 8)
	add_child(_rows)

	_header.add_theme_constant_override("separation", 16)
	_rows.add_child(_header)
	_help.text = HELP
	_help.theme_type_variation = "PickerHelp"
	_help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header.add_child(_help)

	var sides := _blocks_page
	sides.add_theme_constant_override("separation", 20)
	_rows.add_child(sides)
	_shape_title = Label.new()
	var shape_grid := _add_side(sides, _shape_title, SHAPE_COLUMNS)
	_material_title = Label.new()
	var material_grid := _add_side(sides, _material_title, MATERIAL_COLUMNS)

	for id in range(1, ShapeRegistry.count()):
		_shapes.append(_add_tile(shape_grid, SHAPE_TILE, ShapeRegistry.label(id), ShapeRegistry.get_icon(id),
			func() -> void: _choose(Vector2i(id, block.y))))
	for id in MaterialRegistry.count():
		_materials.append(_add_tile(material_grid, MATERIAL_TILE, MaterialRegistry.label(id), MaterialRegistry.get_icon(id),
			func() -> void: _choose(Vector2i(block.x, id))))
	set_used(true, true)
	about_to_popup.connect(_shade)

## A button of the owner's own, at the top right.
func add_action(button: Button) -> void:
	_header.add_child(button)

## A second page, of the objects (ObjectRegistry): Build mode's.
func add_objects() -> void:
	_tabs = TabBar.new()
	_tabs.clip_tabs = false                            # both in view, however long the help
	_tabs.add_tab("Blocks")
	_tabs.add_tab("Objects")
	_tabs.focus_mode = Control.FOCUS_NONE
	_header.add_child(_tabs)
	_header.move_child(_tabs, 0)
	var page := HBoxContainer.new()
	page.visible = false
	_rows.add_child(page)
	var title := Label.new()
	title.text = "Object" if ObjectRegistry.names() else "No objects yet: they come from the editor's Export blocks and objects"
	var grid := _add_side(page, title, OBJECT_COLUMNS)
	(grid.get_parent() as Control).custom_minimum_size.x = (MATERIAL_TILE.x + 4.0) * OBJECT_COLUMNS
	for object in ObjectRegistry.names():
		_objects[object] = _add_tile(grid, MATERIAL_TILE, ObjectRegistry.label(object), ObjectRegistry.get_icon(object),
			func() -> void:
				object_chosen.emit(object)
				hide())
	_tabs.tab_changed.connect(func(tab: int) -> void:
		_blocks_page.visible = tab == 0
		page.visible = tab == 1
		_help.text = HELP if tab == 0 else "Click an object. Click outside to close.")

## The page to open at, and the object that is chosen now ("": a block is).
func show_object(object: String) -> void:
	_tabs.current_tab = 1 if object else 0
	for each: String in _objects:
		_objects[each].set_pressed_no_signal(each == object)

## Which halves count now; one that does not is grayed out, and its title says so.
func set_used(shape: bool, material: bool) -> void:
	_shape_title.text = "Shape" if shape else "Shape: each block keeps its own"
	_material_title.text = "Material" if material else "Material: each block keeps its own"
	for button in _shapes:
		button.disabled = not shape
	for button in _materials:
		button.disabled = not material

## A shade over the rest of the window, which also takes the click that closes the picker:
## Godot passes that click on, and it would paint or build.
func _shade() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	get_parent().add_child(layer)
	popup_hide.connect(layer.queue_free, CONNECT_ONE_SHOT)

func _choose(to: Vector2i) -> void:
	block = to
	chosen.emit(to)

func _set_block(to: Vector2i) -> void:
	block = to
	for i in _shapes.size():
		_shapes[i].set_pressed_no_signal(i + 1 == to.x)
	for i in _materials.size():
		_materials[i].set_pressed_no_signal(i == to.y)

func _add_side(sides: HBoxContainer, title: Label, columns: int) -> GridContainer:
	var side := VBoxContainer.new()
	sides.add_child(side)
	title.theme_type_variation = "GroupTitle"
	side.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = HEIGHT
	side.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid)
	return grid

func _add_tile(grid: GridContainer, tile: Vector2, text: String, icon: Texture2D, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.icon = icon
	button.toggle_mode = true
	button.theme_type_variation = "BlockButton"
	button.custom_minimum_size = tile
	button.add_theme_constant_override("icon_max_width", PICTURE)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(pressed)
	grid.add_child(button)
	return button

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("block_selector"):
		hide()
		set_input_as_handled()
