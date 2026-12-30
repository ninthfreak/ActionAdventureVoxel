extends CanvasLayer
## Sliders for how the player moves, tried at once in the running game. Save writes them to
## the settings' own file, which is the game's. Press M to show/hide. Away in God mode,
## which has no player.

@export var player_path: NodePath
@export var mode_manager_path: NodePath

## [setting, what it is called, its unit, least, most, step]
const SLIDERS := [
	["walk_speed", "Walk speed", "m/s", 0.5, 10.0, 0.1],
	["run_speed", "Run speed", "m/s", 1.0, 16.0, 0.1],
	["speed_up", "Speeding up", "m/s²", 5.0, 100.0, 1.0],
	["slow_down", "Slowing down", "m/s²", 5.0, 100.0, 1.0],
	["turn_speed", "Turning", "", 2.0, 30.0, 0.5],
	["jump_height", "Jump height, held", "m", 0.5, 5.0, 0.1],
	["tap_height", "Jump height, tapped", "m", 0.3, 5.0, 0.1],
	["air_steer", "Steering in the air", "m/s²", 0.0, 100.0, 1.0],
	["gravity", "Gravity", "m/s²", 10.0, 60.0, 1.0],
	["run_lean", "Lean in a run", "degrees", 0.0, 25.0, 1.0],
	["run_slide", "Foot slide in a run", "%", 0.0, 40.0, 1.0],
]

var _player: Node
var _panel: PanelContainer
var _now: Label
var _note: Label
var _save: Button
var _back: Button
var _sliders := {}
var _labels := {}

func _ready() -> void:
	_player = get_node(player_path)
	_build_ui()
	_show_settings()
	_say_saved(true)
	var modes := get_node_or_null(mode_manager_path)
	if modes:
		modes.mode_changed.connect(func(mode: int) -> void: visible = mode != 2)  # Mode.GOD

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("toggle_movement"):
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	if visible and _panel.visible:
		_now.text = "Now: %.1f m/s, %.1f strides a second" % [_player.ground_speed(), _player.stride_rate()]

func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.offset_right = -12.0
	_panel.offset_top = 44.0                          # below the menu bar
	_panel.theme_type_variation = "TunerPanel"
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_panel.add_child(vbox)

	var title := Label.new()
	title.text = "Movement  [M]"
	title.theme_type_variation = "PanelTitle"
	vbox.add_child(title)

	for row: Array in SLIDERS:
		var label := _add_label(vbox)
		var slider := HSlider.new()
		slider.min_value = row[3]
		slider.max_value = row[4]
		slider.step = row[5]
		slider.custom_minimum_size.x = 260.0
		slider.focus_mode = Control.FOCUS_NONE       # the arrow keys walk
		slider.value_changed.connect(_on_changed.bind(row[0]))
		vbox.add_child(slider)
		_labels[row[0]] = label
		_sliders[row[0]] = slider

	var line := HSeparator.new()
	line.add_theme_constant_override("separation", 8)
	vbox.add_child(line)
	_now = _add_label(vbox)

	var buttons := HBoxContainer.new()
	vbox.add_child(buttons)
	_save = _add_button(buttons, "Save", _on_save)
	_back = _add_button(buttons, "Back to saved", _on_back)
	_note = _add_label(vbox)

func _add_label(parent: Control) -> Label:
	var label := Label.new()
	label.theme_type_variation = "SmallTitle"
	parent.add_child(label)
	return label

func _add_button(parent: Control, text: String, pressed: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE           # Space jumps
	button.pressed.connect(pressed)
	parent.add_child(button)
	return button

func _show_settings() -> void:
	for row: Array in SLIDERS:
		_sliders[row[0]].set_value_no_signal(_player.movement.get(row[0]))
		_write_label(row)

func _write_label(row: Array) -> void:
	_labels[row[0]].text = "%s: %s %s" % [row[1], String.num(_player.movement.get(row[0]), 1), row[2]]

func _on_changed(value: float, setting: String) -> void:
	_player.movement.set(setting, value)
	for row: Array in SLIDERS:
		if row[0] == setting:
			_write_label(row)
	_say_saved(false)

func _say_saved(saved: bool) -> void:
	_save.disabled = saved
	_back.disabled = saved
	_note.text = "Saved" if saved else "Not saved yet"

func _on_save() -> void:
	var err := ResourceSaver.save(_player.movement)
	_say_saved(err == OK)
	if err != OK:
		_note.text = "Could not save: %s" % error_string(err)

func _on_back() -> void:
	var movement: MovementSettings = _player.movement
	var saved := ResourceLoader.load(movement.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	for row: Array in SLIDERS:
		movement.set(row[0], saved.get(row[0]))
	_show_settings()
	_say_saved(true)
