class_name InventoryWindow
extends PopupPanel
## The inventory: a person's outline with a box at each place an item can be, and beside it a grid of
## everything the player has. Items are dragged: grid to box, box to box (they change places), box to
## grid. The person is seen from behind, as in play, so their right hand is on the right.
## An item keeps its square in the grid when it is in a box: the square is dimmed and says where it is.

const HELP := "Drag an item to a box. Drag it back to the grid to put it away.   I or Esc closes."
const BOX := Vector2(88.0, 88.0)
const TILE := Vector2(112.0, 163.0)
const COLUMNS := 5
const ROWS := 3                                      ## at least, and as many as fit without scrolling
const FIGURE := Vector2(440.0, 500.0)
const GAP := 4.0
const LINE := Color(0.65, 0.68, 0.72)
const FILL := Color(1.0, 1.0, 1.0, 0.05)
## spot -> [the middle of its box in the figure, its name]
const PLACES := {
	"back": [Vector2(220, 160), "Back"],
	"hip_L": [Vector2(166, 292), "Left hip  [F]"],
	"hip_R": [Vector2(274, 292), "Right hip"],
	"L": [Vector2(50, 292), "Left hand"],
	"R": [Vector2(390, 292), "Right hand  [F]"],
}
## The outline: rounded bars joined into one, each [from, to, half its width].
const BODY := [
	[Vector2(220, 42), Vector2(220, 54), 28.0], [Vector2(220, 70), Vector2(220, 110), 12.0],
	[Vector2(178, 122), Vector2(262, 122), 22.0], [Vector2(192, 130), Vector2(196, 270), 28.0],
	[Vector2(248, 130), Vector2(244, 270), 28.0], [Vector2(220, 130), Vector2(220, 270), 30.0],
	[Vector2(174, 122), Vector2(118, 210), 16.0], [Vector2(118, 210), Vector2(62, 292), 13.0],
	[Vector2(266, 122), Vector2(322, 210), 16.0], [Vector2(322, 210), Vector2(378, 292), 13.0],
	[Vector2(194, 280), Vector2(188, 380), 25.0], [Vector2(188, 380), Vector2(184, 466), 18.0],
	[Vector2(246, 280), Vector2(252, 380), 25.0], [Vector2(252, 380), Vector2(256, 466), 18.0],
	[Vector2(184, 474), Vector2(170, 474), 12.0], [Vector2(256, 474), Vector2(270, 474), 12.0],
]

var inventory: Inventory

var _boxes := {}                                     ## spot -> Button
var _tiles := {}                                     ## item -> Button
var _help: Label
var _outline: PackedVector2Array

func _ready() -> void:
	theme_type_variation = "BlocksPanel"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	var help := Label.new()
	help.theme_type_variation = "PickerHelp"
	help.text = HELP
	rows.add_child(help)
	_help = help
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 20)
	rows.add_child(sides)
	sides.add_child(_build_figure())
	sides.add_child(_build_grid())
	inventory.changed.connect(_show)
	about_to_popup.connect(_on_opening)
	_show()

func _build_figure() -> Control:
	for bar: Array in BODY:
		var more := Geometry2D.offset_polyline(PackedVector2Array([bar[0], bar[1]]), bar[2],
			Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)[0]
		_outline = more if _outline.is_empty() else Geometry2D.merge_polygons(_outline, more)[0]
	_outline.append(_outline[0])
	var figure := Control.new()
	figure.custom_minimum_size = FIGURE
	figure.draw.connect(func() -> void:
		figure.draw_colored_polygon(_outline.slice(0, -1), FILL)
		figure.draw_polyline(_outline, LINE, 2.0, true))
	for spot: String in PLACES:
		var box := _square(BOX, true)
		box.position = PLACES[spot][0] - BOX * 0.5
		box.size = BOX
		box.set_drag_forwarding(_drag_from.bind(spot, box), _can_drop_at.bind(spot), _drop_at.bind(spot))
		figure.add_child(box)
		_boxes[spot] = box
		var title := Label.new()
		title.theme_type_variation = "GroupTitle"
		title.text = PLACES[spot][1]
		title.add_theme_color_override("font_outline_color", Color(0.1, 0.11, 0.13))
		title.add_theme_constant_override("outline_size", 8)   # over the outline's lines
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.size = Vector2(BOX.x + 40.0, 0.0)
		title.position = box.position + Vector2(-20.0, BOX.y + 2.0)
		figure.add_child(title)
	return figure

func _build_grid() -> Control:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2((TILE.x + GAP) * COLUMNS + 10.0, (TILE.y + GAP) * ROWS)
	scroll.set_drag_forwarding(Callable(), _can_drop, _drop_at.bind(Inventory.PACK))
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", int(GAP))
	grid.add_theme_constant_override("v_separation", int(GAP))
	scroll.add_child(grid)
	var squares := maxi(ROWS, ceili(inventory.items.size() / float(COLUMNS))) * COLUMNS
	for i in squares:
		var id := inventory.items[i] if i < inventory.items.size() else ""
		var tile := _square(TILE, false)
		tile.set_drag_forwarding(_drag_item.bind(id, tile), _can_drop, _drop_at.bind(Inventory.PACK))
		grid.add_child(tile)
		if id:
			tile.icon = inventory.picture(id)
			_tiles[id] = tile
	return scroll

func _square(at_least: Vector2, big: bool) -> Button:
	var button := Button.new()
	button.theme_type_variation = "SlotButton" if big else "BlockButton"
	button.custom_minimum_size = at_least
	button.focus_mode = Control.FOCUS_NONE
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if big else VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", 76 if big else 98)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button

func _show() -> void:
	var both := ""                                   # held in both hands
	for hand in Inventory.HANDS:
		if inventory.at(hand) and inventory.takes_both_hands(inventory.at(hand)):
			both = inventory.at(hand)
	for spot: String in _boxes:
		var box: Button = _boxes[spot]
		var id := inventory.at(spot)
		var other := both != "" and id == "" and spot in Inventory.HANDS
		box.icon = inventory.picture(both if other else id) if id or other else null
		box.text = ""
		box.disabled = other                            # dimmed: the same item, its other end
		box.tooltip_text = inventory.item_of(id).name if id else \
			"%s takes both hands" % inventory.item_of(both).name if other else "Nothing here"
	for id: String in _tiles:
		var spot := inventory.where(id)
		var item := inventory.item_of(id)
		_tiles[id].disabled = spot != Inventory.PACK
		_tiles[id].text = item.name if spot == Inventory.PACK else \
			"In both hands" if id == both else (PLACES[spot][1] as String).trim_suffix("  [F]")
		_tiles[id].tooltip_text = item.name + (" (takes both hands)" if inventory.takes_both_hands(id) else "")

func _drag_from(_at: Vector2, spot: String, box: Button) -> Variant:
	return _drag_item(_at, inventory.at(spot), box)

func _drag_item(_at: Vector2, id: String, from: Button) -> Variant:
	if id == "":
		return null
	var picture := TextureRect.new()
	picture.texture = inventory.picture(id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(72, 72)
	picture.position = -picture.size * 0.5
	var middle := Control.new()
	middle.add_child(picture)
	from.set_drag_preview(middle)
	return {"item": id}

func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("item")

func _can_drop_at(at: Vector2, data: Variant, spot: String) -> bool:
	return _can_drop(at, data) and inventory.fits(data["item"], spot)

## While an item is dragged, the boxes it cannot go in are dimmed, and the line at the top says why.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN and _can_drop(Vector2.ZERO, gui_get_drag_data()):
		var id: String = gui_get_drag_data()["item"]
		for spot: String in _boxes:
			_boxes[spot].modulate.a = 1.0 if inventory.fits(id, spot) else 0.3
		if not inventory.fits(id, Inventory.DRAW_FROM):
			_help.text = "%s takes both hands: it can go in a hand or on the back, not at a hip." % inventory.item_of(id).name
	elif what == NOTIFICATION_DRAG_END and _help:
		_help.text = HELP
		for spot: String in _boxes:
			_boxes[spot].modulate.a = 1.0

func _drop_at(_at: Vector2, data: Variant, spot: String) -> void:
	inventory.put(data["item"], spot)

## A shade over the rest of the window, which also takes the click that closes this one.
func _on_opening() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	get_parent().add_child(layer)
	popup_hide.connect(layer.queue_free, CONNECT_ONE_SHOT)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory") and not event.is_echo():
		hide()
		set_input_as_handled()
