class_name EngineWindow
extends GameWindow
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
	_closed_by = [&"interact", &"engine"]
	var rows := rows_in(self)
	_title = new_label("", "GroupTitle")
	rows.add_child(_title)
	_help = new_label(HELP, "PickerHelp")
	rows.add_child(_help)
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 20)
	rows.add_child(sides)
	_side = VBoxContainer.new()
	_side.custom_minimum_size.x = 250.0
	sides.add_child(_side)
	var grid := grid_in(sides, COLUMNS, Vector2((TILE.x + GAP) * COLUMNS + 10.0, (TILE.y + GAP) * ROWS))
	(grid.get_parent() as Control).set_drag_forwarding(Callable(), _can_take_out, _take_out)
	for engine in ObjectRegistry.engines():
		var tile := square(TILE, "BlockButton", 118)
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
		var box := square(BOX, "SlotButton", 150)
		box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.set_drag_forwarding(_drag_out.bind(mount, box), _can_drop.bind(mount), _drop.bind(mount))
		_side.add_child(box)
		var says := Label.new()
		says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_side.add_child(says)
		_boxes[mount["name"]] = [mount, box, says]
	reset_size()
	popup_centered()
	_show()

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

func _drag(_where: Vector2, engine: String, from: String, out_of: Button) -> Variant:
	if not engine or out_of.disabled:
		return null
	out_of.set_drag_preview(dragged(ObjectRegistry.get_icon(engine), 96.0))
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
