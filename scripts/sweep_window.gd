class_name SweepWindow
extends PopupPanel
## What is on a sweep board: the sign at the top, as it will be, and every icon there is under it. Pick an
## icon, then click where it goes; the carriage sets it at once. As the editor's own page for it works.

const HELP := "Pick a picture, then click where it goes on the sign.   E or Esc closes."
const BY_ITSELF := "This sign changes by itself. Stop that to put pictures on it.   E or Esc closes."
const TILE := Vector2(104.0, 124.0)
const COLUMNS := 8
const GRID_HIGH := 270.0
const SIGN_WIDE := 860.0
const BLOCK_MOST := 150.0                             ## how large a block of the sign is, at most

var _world: Node
var _cells: Array[Vector3i] = []
var _face: Face
var _sizes := {}                                      ## "small", "large" -> Button
var _tiles := {}                                      ## icon -> Button
var _grid: GridContainer
var _help: Label
var _stop: Button
var _clear: Button
var _showing: Array = []                              ## the pictures of its blocks
var size_now := SweepIcons.SMALL
var icon_now := SweepBoards.BLANK

## The sign, with a frame around the slot the mouse is over.
class Face:
	extends Control
	signal picked(block: int, slot: int)
	var blocks := 1
	var small := true
	var pickable := true
	var picture: Texture2D
	var _over := Vector2i(-1, 0)                       # block, slot

	func _init() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_exited.connect(func() -> void:
			_over.x = -1
			queue_redraw())

	func spot_at(at: Vector2) -> Vector2i:
		var side := size.y
		var block := int(at.x / side)
		if at.x < 0.0 or at.y < 0.0 or at.y >= side or block >= blocks:
			return Vector2i(-1, 0)
		var half := side / 2.0
		return Vector2i(block, (int(at.y / half) * 2 + int((at.x - block * side) / half)) if small else 0)

	func rect_of(spot: Vector2i) -> Rect2:
		var side := size.y
		if not small:
			return Rect2(spot.x * side, 0, side, side)
		return Rect2(spot.x * side + (spot.y % 2) * side / 2.0, (spot.y / 2) * side / 2.0, side / 2.0, side / 2.0)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			_over = spot_at(event.position)
			queue_redraw()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var spot := spot_at(event.position)
			if spot.x >= 0:
				picked.emit(spot.x, spot.y)
			accept_event()

	func _draw() -> void:
		draw_texture_rect(picture, Rect2(Vector2.ZERO, size), false)
		for block in range(1, blocks):
			draw_line(Vector2(block * size.y, 0), Vector2(block * size.y, size.y), Color(1, 1, 1, 0.3), 1.0)
		if _over.x >= 0 and pickable:
			var around := rect_of(_over).grow(-2.0)
			draw_rect(around, Color.BLACK, false, 5.0)
			draw_rect(around, Color.WHITE, false, 2.0)

func _ready() -> void:
	theme_type_variation = "BlocksPanel"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 10)
	add_child(rows)
	rows.add_child(_label("Sweep board", "GroupTitle"))
	_help = _label(HELP, "PickerHelp")
	rows.add_child(_help)
	_face = Face.new()
	_face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_face.picked.connect(put)
	rows.add_child(_face)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 6)
	rows.add_child(choices)
	var group := ButtonGroup.new()
	for size_name: String in [SweepIcons.SMALL, SweepIcons.LARGE]:
		var button := _button("Small: four to a block" if size_name == SweepIcons.SMALL else "Large: one to a block")
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = size_name == size_now
		button.pressed.connect(choose_size.bind(size_name))
		choices.add_child(button)
		_sizes[size_name] = button
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	choices.add_child(space)
	_stop = _button("Stop changing by itself")
	_stop.pressed.connect(stop)
	choices.add_child(_stop)
	_clear = _button("Clear the sign")
	_clear.pressed.connect(clear)
	choices.add_child(_clear)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2((TILE.x + 4.0) * COLUMNS + 10.0, GRID_HIGH)
	rows.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	scroll.add_child(_grid)
	ObjectRegistry.names()                            # the icons are read with them
	var icons := ButtonGroup.new()
	for icon: String in [SweepBoards.BLANK] + SweepBoards.icons():
		var tile := _button("Blank" if icon == SweepBoards.BLANK else icon.capitalize())
		tile.toggle_mode = true
		tile.button_group = icons
		tile.custom_minimum_size = TILE
		tile.icon = SweepBoards.texture_of(SweepIcons.bitmap(icon, 32), 32)
		tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tile.expand_icon = true
		tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		tile.add_theme_constant_override("icon_max_width", 80)
		tile.clip_text = true
		tile.tooltip_text = tile.text
		tile.pressed.connect(choose_icon.bind(icon))
		_grid.add_child(tile)
		_tiles[icon] = tile
	choose_icon(SweepBoards.icons()[0] if SweepBoards.icons() else SweepBoards.BLANK)

func _label(text: String, look: String) -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = look
	return out

func _button(text: String) -> Button:
	var out := Button.new()
	out.text = text
	out.theme_type_variation = "BlockButton"
	out.focus_mode = Control.FOCUS_NONE
	return out

func open(world: Node, at: Vector3i) -> void:
	_world = world
	_cells = SweepBoards.sign_at(world.objects, at)
	if not world.objects_changed.is_connected(_look_again):
		world.objects_changed.connect(_look_again)
	_look_again()
	reset_size()
	popup_centered()

func choose_icon(icon: String) -> void:
	icon_now = icon
	_tiles[icon].set_pressed_no_signal(true)

func choose_size(size_name: String) -> void:
	size_now = size_name
	_sizes[size_name].set_pressed_no_signal(true)
	_face.small = size_name == SweepIcons.SMALL
	_face.queue_redraw()

## The chosen icon goes in this slot of this block, counted from the left.
func put(block: int, slot: int) -> void:
	if changes():
		return
	var at := _cells[block]
	_world.set_pictures({at: SweepBoards.with_icon(SweepBoards.pictures_of(_world.objects[at]), size_now, slot, icon_now)})

func changes() -> bool:
	return _cells.any(func(at: Vector3i) -> bool: return _world.objects[at].has("loop"))

## It keeps what it shows now. A step of the history: a list of pictures is work to make.
func stop() -> void:
	var still := {}
	for at in _cells:
		still[at] = SweepBoards.with(_world.objects[at], SweepBoards.pictures_of(_world.objects[at]))
	_world.edit("Stop a sign", {}, still)

func clear() -> void:
	var none := {}
	for at in _cells:
		none[at] = SweepBoards.pictures_of({})
	_world.set_pictures(none)

## The sign changed, or is gone: taken away meanwhile, or longer than it was.
func _look_again() -> void:
	if not _cells:
		return
	if SweepBoards.sign_at(_world.objects, _cells[0]) != _cells:
		_cells = []
		hide()
		return
	_help.text = BY_ITSELF if changes() else HELP
	_stop.disabled = not changes()
	_clear.disabled = changes()
	_face.pickable = not changes()
	_face.blocks = _cells.size()
	_showing = _shown_now()
	_face.picture = SweepBoards.texture_of(SweepBoards.joined(_showing.map(SweepBoards.bits_of)), SweepBoards.pixels() * _cells.size())
	var side := minf(BLOCK_MOST, floorf(SIGN_WIDE / _cells.size()))
	_face.custom_minimum_size = Vector2(side * _cells.size(), side)
	_face.queue_redraw()

func _shown_now() -> Array:
	return _cells.map(func(at: Vector3i) -> Dictionary: return SweepBoards.pictures_of(_world.objects[at]))

func _process(_delta: float) -> void:
	if visible and _cells and _showing != _shown_now():  # it changed by itself
		_look_again()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo():
		hide()
		set_input_as_handled()
