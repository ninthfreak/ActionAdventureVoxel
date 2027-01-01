class_name EngineWindow
extends PopupPanel
## The engine in a thing: on the left a box for each place it has for one, with the engine that is there and
## what it does; on the right every engine there is. Engines are dragged: grid to box, box to grid to take
## one out. One too big is dimmed, and says so. As the inventory's window (InventoryWindow) works.
## For now there is no end of them: engines are not yet things the player has.

const HELP := "Drag an engine to the box. Drag it back to the grid to take it out.   E or Esc closes."
const BOX := Vector2(170.0, 170.0)
const TILE := Vector2(136.0, 216.0)
const COLUMNS := 4
const ROWS := 2
const GAP := 4.0
const HORSEPOWER := 1.341                             ## in a kW

var _object := {}                                     ## what holds the engine: {id, turn, engines}
var _put: Callable                                    ## puts one in: called with a mount's name and an engine, "" for none
var _is_there: Callable
var _title: Label
var _help: Label
var _side: VBoxContainer
var _boxes := {}                                      ## mount's name -> [the mount, its Button, its Label]
var _tiles := {}                                      ## engine -> Button

func _ready() -> void:
	theme_type_variation = "BlocksPanel"
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	_title = Label.new()
	_title.theme_type_variation = "GroupTitle"
	rows.add_child(_title)
	_help = Label.new()
	_help.theme_type_variation = "PickerHelp"
	_help.text = HELP
	rows.add_child(_help)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 20)
	rows.add_child(sides)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 250.0
	sides.add_child(_side)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2((TILE.x + GAP) * COLUMNS + 10.0, (TILE.y + GAP) * ROWS)
	scroll.set_drag_forwarding(Callable(), _can_take_out, _take_out)
	sides.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	scroll.add_child(grid)
	for engine in ObjectRegistry.engines():
		var tile := _square(TILE, "BlockButton", 118)
		tile.icon = ObjectRegistry.get_icon(engine)
		tile.set_drag_forwarding(_drag.bind(engine, "", tile), _can_take_out, _take_out)
		grid.add_child(tile)
		_tiles[engine] = tile

func open(object: Dictionary, put: Callable, is_there: Callable) -> void:
	_object = object
	_put = put
	_is_there = is_there
	_title.text = ObjectRegistry.label(object["id"])
	for child in _side.get_children():
		_side.remove_child(child)
		child.queue_free()
	_boxes.clear()
	for mount: Dictionary in ObjectRegistry.mounts_of(_object["id"]):
		var box := _square(BOX, "SlotButton", 150)
		box.set_drag_forwarding(_drag_out.bind(mount, box), _can_drop.bind(mount), _drop.bind(mount))
		_side.add_child(box)
		var says := Label.new()
		says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_side.add_child(says)
		_boxes[mount["name"]] = [mount, box, says]
	reset_size()
	popup_centered()
	_show()

func _square(at_least: Vector2, look: String, picture: int) -> Button:
	var button := Button.new()
	button.theme_type_variation = look
	button.custom_minimum_size = at_least
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.focus_mode = Control.FOCUS_NONE
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER if look == "SlotButton" else VERTICAL_ALIGNMENT_TOP
	button.add_theme_constant_override("icon_max_width", picture)
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return button

func _engine_at(mount: Dictionary) -> String:
	return ObjectRegistry.engine_at(_object, mount)

func _process(_delta: float) -> void:
	if visible and not _is_there.call():              # it was taken away meanwhile
		hide()

func _show() -> void:
	for place: String in _boxes:
		var mount: Dictionary = _boxes[place][0]
		var engine := _engine_at(mount)
		_boxes[place][1].icon = ObjectRegistry.get_icon(engine) if engine else null
		_boxes[place][2].text = "Takes: %s\n%s\n%s" % [_up_to(mount["size"]),
			"Needs: %s\n" % _power(mount["needs_kw"]) if mount["needs_kw"] else "", _says(mount, engine)]
	for engine: String in _tiles:
		var its: Dictionary = ObjectRegistry.facts(engine)
		var fits := _boxes.values().any(func(box: Array) -> bool: return EngineMount.fits(box[0], its))
		_tiles[engine].disabled = not fits
		_tiles[engine].text = "%s\n%s\n%s" % [ObjectRegistry.label(engine).trim_suffix(" engine"),
			(its["engine"]["size"] as String).capitalize() + ("" if fits else ": too big"), _power(its["engine"]["power_kw"])]
		if ObjectRegistry.is_vehicle(_object["id"]):
			_tiles[engine].text += "\n" + _top(its) if fits else ""

func _says(mount: Dictionary, engine: String) -> String:
	if not engine:
		return "Empty.\nIt stands still."
	var its := ObjectRegistry.facts(engine)
	if ObjectRegistry.is_vehicle(_object["id"]):
		return "%s\n%s\nTop speed %s" % [ObjectRegistry.label(engine), _power(its["engine"]["power_kw"]), _top(its)]
	var does := "Strong enough."
	if not EngineMount.moves(mount, its):
		does = "Too weak: the engine runs, but nothing else moves."
	elif EngineMount.speed_at(mount, its) < float(mount["rpm"]):
		does = "Strong enough, but slow."
	return "%s\n%s\n%s" % [ObjectRegistry.label(engine), _power(its["engine"]["power_kw"]), does]

func _top(its: Dictionary) -> String:
	return "%d mph" % roundi(Car.top_speed(ObjectRegistry.facts(_object["id"]), its["engine"]["power_kw"]) * Car.MPH)

func _up_to(size: String) -> String:
	return size if size == EngineMount.SIZES[0] else "%s or smaller" % size

func _power(kw: float) -> String:
	return "%d hp (%s kW)" % [roundi(kw * HORSEPOWER), str(snappedf(kw, 0.1)).trim_suffix(".0")]

# --- Dragging -----------------------------------------------------------------

func _drag_out(at: Vector2, mount: Dictionary, box: Button) -> Variant:
	return _drag(at, _engine_at(mount), mount["name"], box)

func _drag(_where: Vector2, engine: String, from: String, button: Button) -> Variant:
	if not engine or button.disabled:
		return null
	var picture := TextureRect.new()
	picture.texture = ObjectRegistry.get_icon(engine)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.size = Vector2(96, 96)
	picture.position = -picture.size * 0.5
	var middle := Control.new()
	middle.add_child(picture)
	button.set_drag_preview(middle)
	return {"engine": engine, "from": from}

func _can_drop(_where: Vector2, data: Variant, mount: Dictionary) -> bool:
	return data is Dictionary and data.has("engine") and EngineMount.fits(mount, ObjectRegistry.facts(data["engine"]))

## Out of another box, the one that was here goes there if it fits, or away.
func _drop(_where: Vector2, data: Variant, mount: Dictionary) -> void:
	var was := _engine_at(mount)
	if data["from"] == mount["name"]:
		return
	if data["from"]:
		var fits := was != "" and EngineMount.fits(_boxes[data["from"]][0], ObjectRegistry.facts(was))
		_put.call(data["from"], was if fits else "")
	_put.call(mount["name"], data["engine"])
	_show()

func _can_take_out(_where: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("engine") and data["from"] != ""

func _take_out(_where: Vector2, data: Variant) -> void:
	_put.call(data["from"], "")
	_show()

func _input(event: InputEvent) -> void:
	if (event.is_action_pressed("interact") or event.is_action_pressed("engine")) and not event.is_echo():
		hide()
		set_input_as_handled()
