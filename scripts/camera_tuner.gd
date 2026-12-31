extends CanvasLayer
## In-game slider panel for tuning camera and sun parameters in real time.
## Press L to show/hide. Away in God mode, whose camera is not this one and whose tools
## are in the same corner.

@export var camera_rig_path: NodePath
@export var sun_path: NodePath
@export var mode_manager_path: NodePath

## How the camera follows: [setting, what it is called, its unit, most, step]. These have a file
## of their own (CameraFollow), which Save writes.
const FOLLOW := [
	["behind", "Camera trails by", "s", 0.5, 0.01],
	["height_behind", "Up and down trails by", "s", 1.0, 0.05],
	["look_ahead", "Looks ahead in a run", "m", 4.0, 0.1],
]

var _follow_sliders := {}
var _follow_labels := {}
var _save: Button
var _back: Button
var _note: Label
var _panel: PanelContainer
var _pitch_slider: HSlider
var _rotate_slider: HSlider
var _size_slider: HSlider
var _dist_slider: HSlider
var _sun_slider: HSlider
var _giant: CheckBox
var _pitch_label: Label
var _rotate_label: Label
var _size_label: Label
var _dist_label: Label
var _sun_label: Label

func _ready() -> void:
	_build_ui()
	_sync_from_rig()
	var modes := get_node_or_null(mode_manager_path)
	if modes:
		modes.mode_changed.connect(func(mode: int) -> void: visible = mode != 2)  # Mode.GOD

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_tuner"):
		_panel.visible = not _panel.visible
		if _panel.visible:
			_sync_from_rig()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.offset_left = 12.0
	_panel.offset_top = 44.0                          # below the menu bar

	_panel.theme_type_variation = "TunerPanel"

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "Camera Tuner  [L]"
	title.theme_type_variation = "PanelTitle"
	vbox.add_child(title)

	_pitch_label = Label.new()
	_pitch_slider = _add_slider(vbox, _pitch_label, 0.0, 90.0, 0.5)
	_pitch_slider.value_changed.connect(_on_pitch_changed)

	_rotate_label = Label.new()
	_rotate_slider = _add_slider(vbox, _rotate_label, -180.0, 180.0, 0.25)
	_rotate_slider.value_changed.connect(_on_rotate_changed)

	_size_label = Label.new()
	_size_slider = _add_slider(vbox, _size_label, 2.0, 30.0, 0.5)
	_size_slider.value_changed.connect(_on_size_changed)

	_dist_label = Label.new()
	_dist_slider = _add_slider(vbox, _dist_label, 2.0, 40.0, 0.5)
	_dist_slider.value_changed.connect(_on_dist_changed)

	var sep := HSeparator.new()
	sep.add_theme_constant_override("separation", 8)
	vbox.add_child(sep)

	_sun_label = Label.new()
	_sun_slider = _add_slider(vbox, _sun_label, 10.0, Sun.SET, 1.0)
	_sun_slider.value_changed.connect(_on_sun_changed)
	_giant = CheckBox.new()
	_giant.focus_mode = Control.FOCUS_NONE           # Space jumps
	_giant.toggled.connect(_on_giant_toggled)
	vbox.add_child(_giant)

	sep = HSeparator.new()
	sep.add_theme_constant_override("separation", 8)
	vbox.add_child(sep)
	title = Label.new()
	title.text = "Following the player"
	title.theme_type_variation = "PanelTitle"
	vbox.add_child(title)
	for row: Array in FOLLOW:
		_follow_labels[row[0]] = Label.new()
		_follow_sliders[row[0]] = _add_slider(vbox, _follow_labels[row[0]], 0.0, row[3], row[4])
		_follow_sliders[row[0]].value_changed.connect(_on_follow_changed.bind(row[0]))
	var buttons := HBoxContainer.new()
	vbox.add_child(buttons)
	_save = _add_button(buttons, "Save following", _on_save)
	_back = _add_button(buttons, "Back to saved", _on_back)
	_note = Label.new()
	_note.theme_type_variation = "SmallTitle"
	vbox.add_child(_note)
	_say_saved(true)

	add_child(_panel)

func _add_button(parent: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE           # Space jumps
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button

func _on_follow_changed(value: float, setting: String) -> void:
	_get_rig().follow.set(setting, value)
	_update_labels()
	_say_saved(false)

func _say_saved(saved: bool) -> void:
	_save.disabled = saved
	_back.disabled = saved
	_note.text = "Saved" if saved else "Not saved yet"

func _on_save() -> void:
	var err := ResourceSaver.save(_get_rig().follow)
	_say_saved(err == OK)
	if err != OK:
		_note.text = "Could not save: %s" % error_string(err)

func _on_back() -> void:
	var follow: CameraFollow = _get_rig().follow
	var saved := ResourceLoader.load(follow.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	for row: Array in FOLLOW:
		follow.set(row[0], saved.get(row[0]))
	_sync_from_rig()
	_say_saved(true)

func _add_slider(parent: VBoxContainer, label: Label, min_val: float, max_val: float, step: float) -> HSlider:
	label.theme_type_variation = "SmallTitle"
	parent.add_child(label)
	var slider := HSlider.new()
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step
	slider.custom_minimum_size.x = 240.0
	slider.focus_mode = Control.FOCUS_NONE
	parent.add_child(slider)
	return slider

func _sync_from_rig() -> void:
	var rig := _get_rig()
	if rig:
		_pitch_slider.set_value_no_signal(rig.camera_pitch_degrees)
		_rotate_slider.set_value_no_signal(rig.camera_rotate_degrees)
		_size_slider.set_value_no_signal(rig.camera_view_size)
		_dist_slider.set_value_no_signal(rig.camera_distance)
		for row: Array in FOLLOW:
			_follow_sliders[row[0]].set_value_no_signal(rig.follow.get(row[0]))
	var sun := _get_sun()
	if sun:
		_sun_slider.set_value_no_signal(sun.angle)
		_giant.set_pressed_no_signal(sun.giant)
	else:
		_sun_slider.set_value_no_signal(60.0)
	_update_labels()

func _get_rig() -> Node:
	if camera_rig_path.is_empty():
		return null
	return get_node_or_null(camera_rig_path)

func _get_sun() -> Sun:
	if sun_path.is_empty():
		return null
	return get_node_or_null(sun_path) as Sun

func _update_labels() -> void:
	for row: Array in FOLLOW:
		_follow_labels[row[0]].text = "%s: %s %s" % [row[1], String.num(_follow_sliders[row[0]].value, 2), row[2]]
	_pitch_label.text = "Pitch: %.1f°" % _pitch_slider.value
	_rotate_label.text = "Rotate: %.1f°" % _rotate_slider.value
	_size_label.text = "Zoom: %.1f" % _size_slider.value
	_dist_label.text = "Distance: %.1f" % _dist_slider.value
	var angle := _sun_slider.value
	var tod := ""
	if angle < 30.0:
		tod = "Dawn"
	elif angle < 60.0:
		tod = "Morning"
	elif angle < 120.0:
		tod = "Midday"
	elif angle < 150.0:
		tod = "Afternoon"
	else:
		tod = "Dusk"
	_sun_label.text = "Sun: set (Night)" if angle >= Sun.SET else "Sun: %.0f° (%s)" % [angle, tod]
	_giant.disabled = angle < Sun.SET
	_giant.text = "Gas giant is up (only at night)" if _giant.disabled else "Gas giant is up"

func _on_pitch_changed(value: float) -> void:
	var rig := _get_rig()
	if rig:
		rig.camera_pitch_degrees = value
	_update_labels()

func _on_rotate_changed(value: float) -> void:
	var rig := _get_rig()
	if rig:
		rig.camera_rotate_degrees = value
	_update_labels()

func _on_size_changed(value: float) -> void:
	var rig := _get_rig()
	if rig:
		rig.camera_view_size = value
	_update_labels()

func _on_dist_changed(value: float) -> void:
	var rig := _get_rig()
	if rig:
		rig.camera_distance = value
	_update_labels()

func _on_sun_changed(value: float) -> void:
	var sun := _get_sun()
	if sun:
		sun.angle = value
	_update_labels()

func _on_giant_toggled(on: bool) -> void:
	var sun := _get_sun()
	if sun:
		sun.giant = on
