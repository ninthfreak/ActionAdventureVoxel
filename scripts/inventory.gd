class_name Inventory
extends CanvasLayer
## What the player has with them, and the bar that shows it: held items of the game file, by id.
## One can be in the right hand. A click on it, or the key for the first, takes it in hand or
## puts it away; put away, it hangs at the hip. An item that gives light gives it in the hand.
## The hands are needed to hang from an edge and climb: meanwhile it is at the hip, still lit.

signal changed

const SPOT := "hip_L"
const ICON := 48.0
## A beam comes from the hand but points where the player faces, this far down (degrees). By the
## arm alone it was level in a walk, 32 degrees down in a run, and went all round in a roll.
const BEAM_DOWN := 10.0
const EYES := Vector3(0.0, 1.4, 0.0)                 ## from the feet: a beam starts on this side of a wall

@export var player_path: NodePath
@export var mode_manager_path: NodePath
@export var items: Array[String] = ["mantle_torch"]

var held := ""                                       ## the item in the hand, or ""

var _player: CharacterBody3D
var _modes: Node
var _character: GameCharacter
var _stowed := false                                 ## held, but the hands are needed
var _buttons := {}                                   ## item -> Button
var _eye_light: Light3D                              ## in Build mode, where the body is not drawn

func _ready() -> void:
	_player = get_node(player_path)
	_modes = get_node(mode_manager_path)
	_character = _player.get_node_or_null("Character")
	if _character == null:
		return
	_character.light_shadows = true                  # or the beam would go through walls
	items = items.filter(func(id: String) -> bool:
		var item := _character.game_file.item(id)
		if item == null or not item.is_held():
			push_warning("inventory: no held item '%s' in the game file" % id)
			return false
		return true)
	_build_bar()
	_modes.mode_changed.connect(_on_mode)
	_show()

## Take an item in hand, or put it away if it is there.
func toggle(item: String) -> void:
	if not item in items:
		return
	held = "" if held == item else item
	_show()
	changed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("use_item") and items and _player.control_enabled:
		toggle(held if held else items[0])
		get_viewport().set_input_as_handled()

func _physics_process(_delta: float) -> void:
	if _character and held and _stowed != _player.needs_hands():
		_show()

func _process(_delta: float) -> void:
	if _character == null or held == "" or not _character.is_visible_in_tree() or _character.rig == null:
		return
	var stands := _player.get_global_transform_interpolated()
	for light in _character.rig.lights():
		if not light is SpotLight3D:
			continue
		if not light.top_level:
			light.set_meta("place", light.position)
			light.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			light.top_level = true
		var from: Vector3 = stands * (EYES + Vector3.UP * _player._feet_height())
		var at: Vector3 = (light.get_parent() as Node3D).get_global_transform_interpolated() * (light.get_meta("place") as Vector3)
		var hit := _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, at, 1))
		if hit:
			at = hit["position"] + (from - at).normalized() * 0.1
		light.global_transform = Transform3D(stands.basis * Basis(Vector3.RIGHT, deg_to_rad(-BEAM_DOWN)), at)

func _show() -> void:
	if _character == null:
		return
	_stowed = held != "" and _player.needs_hands()
	var in_hand := held if not _stowed else ""
	var at_hip := held if _stowed else ""
	for id in items:                                 # there is one place at the hip: the first not in the hand
		if at_hip == "" and id != held:
			at_hip = id
	_character.set_lit(_stowed, SPOT)
	if _character.carried_at(SPOT) != at_hip:
		if at_hip:
			_character.carry(at_hip, SPOT)
		else:
			_character.uncarry(SPOT)
	if _character.held_in("R") != in_hand:
		if in_hand:
			_character.hold(in_hand)
		else:
			_character.release()
	for id: String in _buttons:
		_buttons[id].set_pressed_no_signal(id == held)
	_light_the_view()

## In Build mode the light goes with the eyes.
func _light_the_view() -> void:
	if _eye_light:
		_eye_light.queue_free()
		_eye_light = null
	var item := _character.game_file.item(held) if held else null
	if _modes.mode != _modes.Mode.BUILD or item == null or item.light.is_empty():
		return
	_eye_light = ItemLight.make(item.light, true)
	_eye_light.position = Vector3(0.25, -0.25, 0.0)
	_player.get_node(_player.fps_camera_path).add_child(_eye_light)

func _on_mode(mode: int) -> void:
	visible = mode != _modes.Mode.GOD
	_show()

func _build_bar() -> void:
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(bar)
	for id in items:
		var item := _character.game_file.item(id)
		var button := Button.new()
		button.theme_type_variation = "BlockButton"           # a yellow frame around what is held
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.icon = ObjectRegistry.picture_of(PlacedItem.scene_of(item, HeldItemShape.HELD))
		button.add_theme_constant_override("icon_max_width", int(ICON))
		button.custom_minimum_size = Vector2(0, ICON + 12)
		button.text = item.name + ("  [F]" if id == items[0] else "")
		button.tooltip_text = "Take it in hand, or put it away"
		button.pressed.connect(toggle.bind(id))
		bar.add_child(button)
		_buttons[id] = button
