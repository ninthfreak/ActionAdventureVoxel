class_name BeltWindow
extends GameWindow
## Where a belt can go from a wheel that has none: each wheel it can be joined to has a button here, and its
## number over it in the world. While the mouse is on a button, the belt is there to see; a click puts it on.
## Wheels close by that cannot be joined are there too, grayed out, and say why.

const HELP := "Click the wheel to connect it to.   E or Esc closes."
const NONE := "No wheel can be connected. One has to be in line with this one,\nface the same way, and be within %d blocks.   E or Esc closes."
const WIDE := 330.0
const MOST_GRAYED := 4
const FROM_LEFT := 24.0

signal connected(at: Vector3i)

var _world: Node
var _at := Vector3i.ZERO
var _id := ""
var _title: Label
var _help: Label
var _list: VBoxContainer
var _hints: Node3D                                    ## the numbers, in the world
var _shown: MeshInstance3D                            ## the belt there would be

func _ready() -> void:
	_closed_by = [&"interact"]
	var rows := rows_in(self)
	_title = new_label("", "GroupTitle")
	rows.add_child(_title)
	_help = new_label("", "PickerHelp")
	rows.add_child(_help)
	_list = VBoxContainer.new()
	rows.add_child(_list)
	_hints = Node3D.new()
	_hints.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	popup_hide.connect(_clear)

## At the left, so that the wheels are in view.
func open(world: Node, at: Vector3i) -> void:
	_world = world
	_at = at
	_id = world.objects[at]["id"]
	if _hints.get_parent() == null:
		world.add_child(_hints)
		world.objects_changed.connect(_look_again)
	_fill()
	reset_size()
	popup()
	position = Vector2i(FROM_LEFT, maxi(0, (get_tree().root.get_visible_rect().size.y - size.y) / 2.0))

func _exit_tree() -> void:
	if is_instance_valid(_hints) and _hints.get_parent() == null:
		_hints.free()

## Something was changed meanwhile, by Claude or by Undo.
func _look_again() -> void:
	if not visible:
		return
	var its: Dictionary = _world.objects.get(_at, {})
	if its.get("id") != _id or its.has("belt"):
		hide()
	else:
		_fill()
		reset_size()

func _clear() -> void:
	show_belt_to(null)
	for child in _hints.get_children():
		_hints.remove_child(child)
		child.queue_free()

func _fill() -> void:
	_clear()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_title.text = ObjectRegistry.label(_id)
	var others: Array = _world.belts_from(_at)
	var can := others.filter(func(other: Dictionary) -> bool: return other["trouble"] == "")
	_help.text = HELP if can else NONE % Belts.REACH
	for i in can.size():
		var other: Dictionary = can[i]
		var row := _row("%d   %s, %s away\n%s" % [i + 1, _name_of(other["at"]), Belts.blocks_text(other["far"]), _speed_of(other["at"])])
		row.pressed.connect(connect_to.bind(other["at"]))
		row.mouse_entered.connect(show_belt_to.bind(other["at"]))
		row.mouse_exited.connect(show_belt_to.bind(null))
		_number(i + 1, other["at"])
	for other: Dictionary in others.filter(func(one: Dictionary) -> bool: return one["trouble"] != "").slice(0, MOST_GRAYED):
		_row("%s, %s away\nNo: %s" % [_name_of(other["at"]), Belts.blocks_text(other["far"]), other["trouble"]]).disabled = true

func _name_of(at: Vector3i) -> String:
	return ObjectRegistry.label(_world.objects[at]["id"])

func _speed_of(at: Vector3i) -> String:
	var rate: float = Belts.WHEELS[_id]["radius"] / Belts.WHEELS[_world.objects[at]["id"]]["radius"]
	if is_equal_approx(rate, 1.0):
		return "Turns as fast as this one"
	return "Turns %s as fast as this one" % ("twice" if is_equal_approx(rate, 2.0) else "half" if is_equal_approx(rate, 0.5) else "%.1f times" % rate)

func _row(text: String) -> Button:
	var row := new_button(text)
	row.add_theme_font_size_override("font_size", 15)
	row.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.custom_minimum_size = Vector2(WIDE, 54.0)
	_list.add_child(row)
	return row

func _number(number: int, at: Vector3i) -> void:
	var number_there := Label3D.new()
	number_there.text = str(number)
	number_there.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	number_there.no_depth_test = true
	number_there.font_size = 96
	number_there.outline_size = 32
	number_there.pixel_size = 0.005
	number_there.position = Belts.middle_of(at, _world.objects[at]) + Vector3.UP * 0.75
	_hints.add_child(number_there)

## The belt there would be to this wheel, or none for null.
func show_belt_to(at: Variant) -> void:
	if _shown:
		_shown.queue_free()
		_shown = null
	if at != null:
		_shown = Belts.make(_at, _world.objects[_at], at, _world.objects[at])
		_shown.transparency = 0.4
		_hints.add_child(_shown)

func connect_to(at: Vector3i) -> void:
	if _world.belt_trouble(_at, at) == "":
		_world.add_belt("Connect Belt", _at, at)      # and with that the window closes
		connected.emit(at)
