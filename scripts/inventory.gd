class_name Inventory
extends CanvasLayer
## What the player has with them, and where: held items, by id. One can be in each hand, at each hip and
## on the back (the character system's own places); the rest are in the pack. The window (InventoryWindow,
## key I) moves them; F draws what is at the left hip, or puts back what is in the hand.
## An item held in both hands empties the other, and never hangs at a hip: the back is its place. An item that gives light gives it in the hand.
## For now the player has one of every held item there is: the character's game file's, and those of
## the game files in `items/`.
## The hands are needed to hang from an edge and climb: meanwhile what they held hangs at a free place, still lit.

signal changed

const RIGHT := RegionMap.SIDE_RIGHT
const LEFT := RegionMap.SIDE_LEFT
const HANDS: Array[String] = [RIGHT, LEFT]
const DRAW_FROM := HeldItemShape.SPOT_LEFT_HIP       ## F draws from here, or with nothing here from the back
const BACK := HeldItemShape.SPOT_BACK
const HIPS: Array[String] = [HeldItemShape.SPOT_LEFT_HIP, HeldItemShape.SPOT_RIGHT_HIP]
const SPOTS: Array[String] = [RIGHT, LEFT, HeldItemShape.SPOT_LEFT_HIP, HeldItemShape.SPOT_RIGHT_HIP, HeldItemShape.SPOT_BACK]
const PACK := ""                                     ## on nobody: only in the window
const ITEMS := "res://items"
const ICON := 48.0
## A beam comes from the hand but points where the player faces, this far down (degrees). By the
## arm alone it was level in a walk, 32 degrees down in a run, and went all round in a roll.
const BEAM_DOWN := 10.0
const EYES := Vector3(0.0, 1.4, 0.0)                 ## from the feet: a beam starts on this side of a wall

@export var player_path: NodePath
@export var mode_manager_path: NodePath
@export var at_start := {"hip_L": "mantle_torch"}    ## spot -> item

var items: Array[String] = []                        ## all of them, wherever they are
var equipped := {}                                   ## spot -> item: no key, nothing there

var _player: CharacterBody3D
var _modes: Node
var _character: GameCharacter
var _stowed := false                                 ## the hands are needed for something else
var _pictures := {}                                  ## item -> Texture2D
var _bar: HBoxContainer
var _draw_button: Button
var _window: InventoryWindow
var _eye_light: Light3D                              ## in Build mode, where the body is not drawn

func _ready() -> void:
	_player = get_node(player_path)
	_modes = get_node(mode_manager_path)
	_character = _player.get_node_or_null("Character")
	if _character == null:
		return
	_character.light_shadows = true                  # or the beam would go through walls
	_gather()
	_build_bar()
	_window = InventoryWindow.new()
	_window.inventory = self
	_window.popup_hide.connect(_on_window_closed)
	add_child(_window)
	_modes.mode_changed.connect(_on_mode)
	for spot: String in at_start:
		put(at_start[spot], spot)
	_show()

## One of every held item.
func _gather() -> void:
	var game := _character.game_file
	for file in DirAccess.get_files_at(ITEMS):
		if file.get_extension() != "chargame":
			continue
		var more := GameCharacter.load_game(ITEMS.path_join(file))
		if more == null:
			continue
		for item: GarmentItem in more.items.values():
			if item.is_held() and not game.items.has(item.id):
				game.items[item.id] = item
	for item: GarmentItem in game.items.values():
		if item.is_held():
			items.append(item.id)

func item_of(id: String) -> GarmentItem:
	return _character.game_file.item(id) if id else null

## What is at a place, or "".
func at(spot: String) -> String:
	return equipped.get(spot, "")

## Where an item is: a spot, or PACK.
func where(id: String) -> String:
	var spot: Variant = equipped.find_key(id)
	return spot if spot != null else PACK

func takes_both_hands(id: String) -> bool:
	return HeldItemShape.two_handed(item_of(id))

## Whether an item may be at a place. Owner, 2026-12-31: "No two handed items can be stored on the hips/belt."
func fits(id: String, spot: String) -> bool:
	return not (spot in HIPS and takes_both_hands(id))

## Put an item at a place, or in the PACK. What was there goes where the item came from; if it does not
## fit there, onto the back if that is free, else into the pack. An item held in both hands and one in
## the other hand cannot be: the other goes into the pack.
func put(id: String, spot: String) -> void:
	if not id in items or spot != PACK and not spot in SPOTS:
		push_warning("inventory: no item '%s' to put at '%s'" % [id, spot])
		return
	var from := where(id)
	if from == spot or not fits(id, spot):
		return
	var there := at(spot)
	equipped.erase(from)
	if spot != PACK:
		equipped[spot] = id
		if there and from != PACK:
			if fits(there, from):
				equipped[from] = there
			elif at(BACK) == "":
				equipped[BACK] = there
	if at(LEFT) and at(RIGHT) and (takes_both_hands(at(LEFT)) or takes_both_hands(at(RIGHT))):
		var stays := spot if spot in HANDS else from
		equipped.erase(LEFT if stays == RIGHT else RIGHT)
	_show()
	changed.emit()

## What F puts back: what is in the right hand, or in both by the left.
func in_hand() -> String:
	return at(LEFT) if at(RIGHT) == "" and at(LEFT) and takes_both_hands(at(LEFT)) else at(RIGHT)

## The key F: draw what is at the left hip, and put what was in the hand back there; an item for both
## hands goes onto the back, and is drawn from there when nothing is at the hip.
func draw() -> void:
	var held := in_hand()
	if at(DRAW_FROM):
		if held and not fits(held, DRAW_FROM):
			put(held, BACK if at(BACK) == "" else PACK)
		put(at(DRAW_FROM), RIGHT)
	elif held:
		put(held, DRAW_FROM if fits(held, DRAW_FROM) else BACK)
	elif at(BACK):
		put(at(BACK), RIGHT)

## Its picture. A gun is long and thin, and stands barrel up as it is made: it is seen from its side
## and slanted, which fills the square and tells one from another.
func picture(id: String) -> Texture2D:
	if not _pictures.has(id):
		var one := PlacedItem.scene_of(item_of(id), HeldItemShape.HELD)
		_pictures[id] = ObjectRegistry.picture_of(one, Vector3.RIGHT, Vector3(0.0, 1.0, 1.0)) \
			if item_of(id).points.has(ItemPoints.MUZZLE) else ObjectRegistry.picture_of(one)
	return _pictures[id]

func _unhandled_input(event: InputEvent) -> void:
	if _character == null or not _player.control_enabled or event.is_echo():
		return
	if event.is_action_pressed("use_item"):
		draw()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("inventory"):
		open()
		get_viewport().set_input_as_handled()

func open() -> void:
	_modes.set_frozen(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_window.popup_centered()

func _on_window_closed() -> void:
	_modes.set_frozen(false)
	if _modes.mode == _modes.Mode.BUILD:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(_delta: float) -> void:
	if _character and _stowed != _player.needs_hands():
		_show()

func _process(_delta: float) -> void:
	if _character == null or not _character.is_visible_in_tree() or _character.rig == null:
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

## Where things are on the body now: spot -> item. As equipped, but for hands that are needed.
func _on_body() -> Dictionary:
	var now := equipped.duplicate()
	if not _stowed:
		return now
	for hand in HANDS:
		if not now.has(hand):
			continue
		var id: String = now[hand]
		now.erase(hand)
		for place in HeldItemShape.SPOTS:                 # left hip, right hip, back
			if not now.has(place) and fits(id, place):
				now[place] = id
				break                                          # with none free it is out of sight meanwhile
	return now

func _show() -> void:
	if _character == null:
		return
	_stowed = _player.needs_hands()
	var now := _on_body()
	for spot in HeldItemShape.SPOTS:
		var id: String = now.get(spot, "")
		_character.set_lit(id != "" and where(id) in HANDS, spot)
		if _character.carried_at(spot) == id:
			continue
		if id:
			_character.carry(id, spot)
		else:
			_character.uncarry(spot)
	for hand in HANDS:                               # emptied first: an item for both hands empties the other
		if _character.held_in(hand) and _character.held_in(hand) != now.get(hand, ""):
			_character.release(hand)
	for hand in HANDS:
		if now.has(hand) and _character.held_in(hand) != now[hand]:
			_character.hold(now[hand], hand)
	_show_bar()
	_light_the_view()

## In Build mode the light goes with the eyes.
func _light_the_view() -> void:
	if _eye_light:
		_eye_light.queue_free()
		_eye_light = null
	if _modes.mode != _modes.Mode.BUILD:
		return
	for hand in HANDS:
		var item := item_of(at(hand))
		if item == null or item.light.is_empty():
			continue
		_eye_light = ItemLight.make(item.light, true)
		_eye_light.position = Vector3(0.25 if hand == RIGHT else -0.25, -0.25, 0.0)
		_player.get_node(_player.fps_camera_path).add_child(_eye_light)
		return

func _on_mode(mode: int) -> void:
	visible = mode != _modes.Mode.GOD
	_show()

## At the bottom of the screen: what F draws or puts back, and the way into the window.
func _build_bar() -> void:
	_bar = HBoxContainer.new()
	_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bar)
	_draw_button = _bar_button(draw)
	_draw_button.toggle_mode = true                  # a yellow frame around what is in the hand
	_draw_button.add_theme_constant_override("icon_max_width", int(ICON))
	_draw_button.tooltip_text = "Draw what is at the left hip, or put it back"
	var bag := _bar_button(open)
	bag.text = "Inventory  [I]"

func _bar_button(pressed: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = "BlockButton"
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, ICON + 12)
	button.pressed.connect(pressed)
	_bar.add_child(button)
	return button

func _show_bar() -> void:
	var id := in_hand()
	for spot: String in [DRAW_FROM, BACK]:
		id = id if id else at(spot)
	_draw_button.disabled = id == ""
	_draw_button.icon = picture(id) if id else null
	_draw_button.text = (item_of(id).name if id else "Nothing to draw") + "  [F]"
	_draw_button.set_pressed_no_signal(in_hand() != "")
