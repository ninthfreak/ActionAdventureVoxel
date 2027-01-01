class_name GameMapsDialog
extends ConfirmationDialog
## File > Open and Save As, for the maps in the shared game file (GamePackage): a list of them by name,
## and, to save, a name for it. "Other File" goes to the files on the disk.

signal open_chosen(path: String)
signal save_chosen(path: String, map_name: String)
signal other_chosen

const NEW_NOTE := "Saved as a new map."

var _saving := false
var _package := ""
var _found := {}                                     ## GamePackage.read_index
var _maps := []                                      ## GamePackage.maps_in
var _where: Label
var _list: ItemList
var _name_row: HBoxContainer
var _name: LineEdit
var _note: Label

func _init() -> void:
	min_size = Vector2i(460, 420)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	add_child(page)
	_where = Label.new()
	page.add_child(_where)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(_on_selected)
	_list.item_activated.connect(func(_i: int) -> void:
		if not _saving and not get_ok_button().disabled:
			hide()
			_choose())
	page.add_child(_list)
	_name_row = HBoxContainer.new()
	var label := Label.new()
	label.text = "Name"
	_name_row.add_child(label)
	_name = LineEdit.new()
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_changed.connect(func(_text: String) -> void: _update())
	_name_row.add_child(_name)
	page.add_child(_name_row)
	register_text_enter(_name)
	_note = Label.new()
	page.add_child(_note)
	add_button("Other File…", false, "other")
	custom_action.connect(func(_action: StringName) -> void:
		hide()
		other_chosen.emit())
	confirmed.connect(_choose)

## Show the maps of a game file, to open one or (with the name to begin with) to save as one. "" or why it cannot be read.
func ask(package: String, saving: bool, map_name := "") -> String:
	_found = GamePackage.read_index(package)
	if _found.has("error"):
		return _found["error"]
	_package = package
	_saving = saving
	_maps = GamePackage.maps_in(package).get("maps", [])
	title = "Save Map As" if saving else "Open Map"
	_where.text = "Maps in %s" % package.get_file().get_basename()
	_list.clear()
	for map: Array in _maps:
		var i := _list.add_item(map[1] if map[2] else "%s  (its map is missing)" % map[1])
		_list.set_item_disabled(i, not map[2] and not saving)
	_name_row.visible = saving
	_name.text = map_name
	_update()
	popup_centered()
	if saving:
		_name.grab_focus()
		_name.select_all()
	return ""

func _on_selected(i: int) -> void:
	if _saving:
		_name.text = _maps[i][1]
	_update()

## The map there that a save under this name would replace: "" if none.
func replaces() -> String:
	for map: Array in _maps:
		if map[1].nocasecmp_to(_name.text.strip_edges()) == 0:
			return map[0]
	return ""

func _update() -> void:
	if _saving:
		var there := replaces()
		ok_button_text = "Replace" if there else "Save"
		_note.text = "Replaces the map that has this name." if there else NEW_NOTE
		get_ok_button().disabled = _name.text.strip_edges().is_empty()
	else:
		ok_button_text = "Open"
		_note.text = "" if _maps else "There are no maps in it yet."
		get_ok_button().disabled = _list.get_selected_items().is_empty()

func _choose() -> void:
	if _saving:
		var map_name := _name.text.strip_edges()
		save_chosen.emit(GamePackage.path_of(_package, GamePackage.id_for(_found, map_name)), map_name)
	else:
		open_chosen.emit(GamePackage.path_of(_package, _maps[_list.get_selected_items()[0]][0]))
