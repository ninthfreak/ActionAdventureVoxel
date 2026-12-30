class_name MarkTool
extends GodTool
## The marks on the map (scripts/marks.gd): click a block to mark it, or its mark away.
## The list names them, flies to them and takes them away.

var _camera: Camera3D
var _list: VBoxContainer

func _init(voxel_world: Node, camera: Camera3D) -> void:
	super(voxel_world)
	_camera = camera
	world.marks_changed.connect(_fill_list)

func get_display_name() -> String:
	return "Marks"

func get_help() -> String:
	return "LMB: mark a block, or take its mark away. K does the same in every mode. Tell Claude \"at mark 1\"."

func build_options(container: VBoxContainer) -> void:
	_list = VBoxContainer.new()
	container.add_child(_list)
	_fill_list()

func on_deactivate() -> void:
	super.on_deactivate()
	_list = null

func on_primary(hit: Dictionary) -> void:
	if not hit.is_empty():
		world.toggle_mark(Marks.cell_of(hit))

func _fill_list() -> void:
	if not is_instance_valid(_list):
		return
	for old in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	if world.marks.is_empty():
		var none := Label.new()
		none.text = "No marks yet."
		none.theme_type_variation = "Status"
		_list.add_child(none)
	for id: int in world.marks:
		var mark: Dictionary = world.marks[id]
		var row := HBoxContainer.new()
		_list.add_child(row)
		var go := Button.new()
		go.text = str(id)
		go.tooltip_text = "Fly there"
		go.focus_mode = Control.FOCUS_NONE
		go.pressed.connect(func() -> void: _camera.look_at_spot(Vector3(mark["at"])))
		row.add_child(go)
		var name_box := LineEdit.new()
		name_box.text = mark["name"]
		name_box.placeholder_text = "Claude's" if mark["by"] == "Claude" else "Name"
		name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_box.text_submitted.connect(func(_text: String) -> void: name_box.release_focus())
		name_box.focus_exited.connect(func() -> void:
			if world.marks.has(id):
				world.name_mark(id, name_box.text))
		row.add_child(name_box)
		var away := Button.new()
		away.text = "X"
		away.tooltip_text = "Take the mark away"
		away.focus_mode = Control.FOCUS_NONE
		away.pressed.connect(func() -> void: world.remove_mark(id))
		row.add_child(away)
