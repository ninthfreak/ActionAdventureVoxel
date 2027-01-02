extends CanvasLayer
## Top menu bar for the map editor: File (New/Open/Save/Save As/Quit), Edit
## (Undo/Redo) and Mode (Explore/Build/God). Drives the VoxelWorld's file operations and the
## ModeManager. Shows the current map name on the right.

@export var voxel_world_path: NodePath
@export var mode_manager_path: NodePath

enum FileItem { NEW, OPEN, SAVE, SAVE_AS, QUIT }
enum EditItem { UNDO, REDO }

var _world: Node
var _modes: Node
var _title: Label
var _edit_menu: PopupMenu
var _new_dialog: NewMapDialog
var _open_dialog: FileDialog
var _save_dialog: FileDialog
var _maps_dialog: GameMapsDialog
## The shared game file (GamePackage) that Open and Save As show the maps of; "" if there is none.
var _package := ""

func _ready() -> void:
	_world = get_node_or_null(voxel_world_path)
	_modes = get_node_or_null(mode_manager_path)
	_build_bar()
	_build_dialogs()
	if _world:
		_world.connect("map_changed", _on_map_changed)
		_world.connect("save_as_requested", _prompt_save_as)
		_world.connect("save_failed", func(why: String) -> void: _say("Not Saved", why + "\n\nThe map is still open here, and the file is as it was."))
		_on_map_changed(_world.display_name())
		_world.history.version_changed.connect(_update_edit_menu)
		_tell_missing.call_deferred()
	_update_edit_menu()

func _build_bar() -> void:
	var bar := PanelContainer.new()
	bar.anchor_right = 1.0
	bar.offset_bottom = 36.0
	bar.theme_type_variation = "MenuBarPanel"
	add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 2)
	bar.add_child(hbox)

	var file_btn := MenuButton.new()
	file_btn.text = "File"
	file_btn.focus_mode = Control.FOCUS_NONE
	var fp := file_btn.get_popup()
	fp.add_item("New…", FileItem.NEW)
	fp.add_item("Open…", FileItem.OPEN)
	fp.add_separator()
	fp.add_item("Save", FileItem.SAVE)
	fp.add_item("Save As…", FileItem.SAVE_AS)
	fp.add_separator()
	fp.add_item("Quit", FileItem.QUIT)
	fp.id_pressed.connect(_on_file_item)
	hbox.add_child(file_btn)

	var edit_btn := MenuButton.new()
	edit_btn.text = "Edit"
	edit_btn.focus_mode = Control.FOCUS_NONE
	_edit_menu = edit_btn.get_popup()
	_edit_menu.add_shortcut(_shortcut("ui_undo"), EditItem.UNDO, false, true)
	_edit_menu.add_shortcut(_shortcut("ui_redo"), EditItem.REDO, false, true)
	_edit_menu.id_pressed.connect(_on_edit_item)
	hbox.add_child(edit_btn)

	var mode_btn := MenuButton.new()
	mode_btn.text = "Mode"
	mode_btn.focus_mode = Control.FOCUS_NONE
	var mp := mode_btn.get_popup()
	mp.add_item("Explore  (F1)", 0)
	mp.add_item("Build  (F2)", 1)
	mp.add_item("God  (F3)", 2)
	mp.id_pressed.connect(_on_mode_item)
	hbox.add_child(mode_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(spacer)

	_title = Label.new()
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.theme_type_variation = "MapName"
	hbox.add_child(_title)

func _build_dialogs() -> void:
	_package = _package_in(_maps_folder())
	_maps_dialog = GameMapsDialog.new()
	_maps_dialog.open_chosen.connect(_on_open_selected)
	_maps_dialog.save_chosen.connect(func(path: String, map_name: String) -> void:
		if _world:
			_world.save_map(path, map_name))
	_maps_dialog.other_chosen.connect(func() -> void:
		(_save_dialog if _maps_dialog.title == "Save Map As" else _open_dialog).popup_centered())
	_maps_dialog.visibility_changed.connect(func(): _freeze(_maps_dialog.visible))
	add_child(_maps_dialog)

	_new_dialog = NewMapDialog.new()
	_new_dialog.chosen.connect(_on_new_chosen)
	_new_dialog.visibility_changed.connect(func(): _freeze(_new_dialog.visible))
	add_child(_new_dialog)

	_open_dialog = FileDialog.new()
	_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_open_dialog.current_dir = _maps_folder()
	_open_dialog.filters = PackedStringArray(["*.vxel, *.chargame ; Maps and Game Files"])
	_open_dialog.title = "Open Map"
	_open_dialog.size = Vector2i(680, 460)
	_open_dialog.file_selected.connect(_on_open_selected)
	_open_dialog.visibility_changed.connect(func(): _freeze(_open_dialog.visible))
	add_child(_open_dialog)

	_save_dialog = FileDialog.new()
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.current_dir = _maps_folder()
	_save_dialog.filters = PackedStringArray(["*.vxel, *.chargame ; Maps and Game Files"])
	_save_dialog.title = "Save Map As"
	_save_dialog.size = Vector2i(680, 460)
	_save_dialog.file_selected.connect(_on_save_selected)
	_save_dialog.visibility_changed.connect(func(): _freeze(_save_dialog.visible))
	add_child(_save_dialog)

## Where Open and Save As begin: the folder of the owner's game, beside this project
## (docs/shared-game-file.md); where there is none, the game's own.
static func _maps_folder() -> String:
	var shared := ProjectSettings.globalize_path("res://").path_join("../Diesel_world").simplify_path()
	return shared if DirAccess.dir_exists_absolute(shared) else ProjectSettings.globalize_path("user://maps")

## The game file in a folder, the first by name; "" if there is none.
static func _package_in(folder: String) -> String:
	for file in DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray():
		if file.ends_with(GamePackage.ENDING):
			return folder.path_join(file)
	return ""

## Ask which of the game file's maps, or which file when there is no game file.
func _ask(saving: bool) -> void:
	_release_mouse()
	if _package.is_empty() or not FileAccess.file_exists(_package):
		_package = _package_in(_maps_folder())
	if _package.is_empty():
		(_save_dialog if saving else _open_dialog).popup_centered()
		return
	var why := _maps_dialog.ask(_package, saving, "" if _world.current_path.is_empty() else _world.display_name())
	if why:
		_say("Open Failed" if not saving else "Not Saved", why)

func _on_file_item(id: int) -> void:
	match id:
		FileItem.NEW:
			_release_mouse()
			_new_dialog.popup_centered()
		FileItem.OPEN:
			_ask(false)
		FileItem.SAVE:
			if _world and not _world.save_current():
				_prompt_save_as()
		FileItem.SAVE_AS:
			_prompt_save_as()
		FileItem.QUIT:
			get_tree().quit()

## The keys of one of Godot's own actions (Ctrl+Z, Ctrl+Y and Ctrl+Shift+Z), for a
## menu item: the menu shows them and answers to them while it is closed.
func _shortcut(action: String) -> Shortcut:
	var out := Shortcut.new()
	out.events = InputMap.action_get_events(action)
	return out

func _on_edit_item(id: int) -> void:
	if not _world:
		return
	if id == EditItem.UNDO:
		_world.history.undo()
	else:
		_world.history.redo()

## What would be undone and redone, by name; gray when there is nothing.
func _update_edit_menu() -> void:
	var history: UndoRedo = _world.history if _world else null
	var can_undo := history != null and history.has_undo()
	var can_redo := history != null and history.has_redo()
	var now := history.get_current_action() if history else -1
	_edit_menu.set_item_text(EditItem.UNDO, "Undo " + history.get_action_name(now) if can_undo else "Nothing to Undo")
	_edit_menu.set_item_text(EditItem.REDO, "Redo " + history.get_action_name(now + 1) if can_redo else "Nothing to Redo")
	_edit_menu.set_item_disabled(EditItem.UNDO, not can_undo)
	_edit_menu.set_item_disabled(EditItem.REDO, not can_redo)

func _on_mode_item(id: int) -> void:
	if _modes:
		_modes.set_mode(id)

func _prompt_save_as() -> void:
	_ask(true)

func _on_new_chosen(params: MapGenParams) -> void:
	if _world:
		_world.generate_map(params)
	if _modes:
		_modes.put_player_at_start()

func _on_open_selected(path: String) -> void:
	if not _world:
		return
	if path.ends_with(GamePackage.ENDING):
		_package = path
		_ask(false)
		return
	var err: Error = _world.load_map(path)
	if err == OK and _world.strip and _modes:
		_modes.put_player_at_start()                 # where the car is, kilometers from anywhere else
	if err == OK:
		_tell_missing()
	if err != OK:
		_say("Open Failed", open_trouble(path, err))

## Why a map could not be opened, for people.
static func open_trouble(path: String, err: Error) -> String:
	var its := GamePackage.name_of(path) if GamePackage.holds(path) else path.get_file()
	if err == ERR_OUT_OF_MEMORY:                     # VoxelSave.has_room
		return "\"%s\" has too many kinds of shapes or materials that are not in the game now.\nIt was not opened, so that none of its blocks are lost.\n\nExport them from the editor again, then open it. The current map is unchanged." % its
	return "Could not open \"%s\"\n(%s). The current map is unchanged." % [its, error_string(err)]

func _say(title: String, text: String) -> void:
	var alert := AcceptDialog.new()
	alert.title = title
	alert.dialog_text = text
	add_child(alert)
	alert.popup_centered()
	alert.confirmed.connect(alert.queue_free)
	alert.canceled.connect(alert.queue_free)

## Which blocks of the map just opened there is no shape or no material for, if any.
func _tell_missing() -> void:
	if not _world or _world.missing.is_empty():
		return
	const MOST := 12
	var lines: Array = _world.missing.keys().map(func(what: String) -> String: return "%d  %s" % [_world.missing[what], what])
	if lines.size() > MOST:
		lines = lines.slice(0, MOST) + ["and %d other kinds" % (lines.size() - MOST)]
	_say("Missing Blocks", "This map has blocks that are not in the game now:\n\n%s\n\nThey are kept, and drawn in black and magenta checkers.\nExport them from the editor again to have them back." % "\n".join(lines))

func _on_save_selected(path: String) -> void:
	if path.ends_with(GamePackage.ENDING):           # one of its maps, not the file itself
		_package = path
		_ask(true)
		return
	if path.get_extension().to_lower() != "vxel":
		path += ".vxel"
	if _world:
		_world.save_map(path)

func _on_map_changed(display_name: String) -> void:
	if _title:
		_title.text = display_name + "   "

## A file dialog needs the cursor; free it if Build mode had it captured.
func _release_mouse() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Freeze/unfreeze player control while a modal dialog is up.
func _freeze(is_frozen: bool) -> void:
	if _modes:
		_modes.set_frozen(is_frozen)
