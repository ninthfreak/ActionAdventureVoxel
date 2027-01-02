class_name Interact
extends CanvasLayer
## What the player can do with the thing beside them, by the key E: open and close what opens
## (Openable: a door, a valve), change its engine, start and stop one that
## stands by itself, put a belt on a belt wheel or take it off, change what is on a sweep board, and get into a car. A note over the thing says which.

const REACH := 1.7                                    ## from the player's middle to its middle, level
const OVER := 0.35                                    ## the note is this far above it

@export var player_path: NodePath
@export var objects_path: NodePath
@export var mode_manager_path: NodePath

## From the player's middle to where an engine's shaft is.
const ENGINE_REACH := 2.2
## To a sweep board: level, and how far over the feet its block may be.
const BOARD_REACH := 2.5
const BOARD_OVER := 3.1
## To the side of the blocks a belt wheel or an engine is in: level, and how far over the feet a wheel's may start. A large
## engine's shaft is 3.5 m up, and so is the wheel on it.
const MACHINE_REACH := 1.3
const WHEEL_OVER := 3.1
const POINT_REACH := 6.0                              ## what is pointed at in Build mode, from the eyes
const NOTE_UP := 1.9                                  ## the note by a tall engine, over the feet

var _player: CharacterBody3D
var _objects: PlacedObjects
var _modes: Node
var _note: PanelContainer
var _text: Label
var _engines: EngineWindow
var _signs: SweepWindow
var _belts: BeltWindow
var _sfx: BlockSfx

func _ready() -> void:
	_player = get_node(player_path)
	_objects = get_node(objects_path)
	_modes = get_node(mode_manager_path)
	layer = 0                                         # panels go over it
	_note = PanelContainer.new()
	_note.theme_type_variation = "TunerPanel"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_text = Label.new()
	_note.add_child(_text)
	add_child(_note)
	_engines = EngineWindow.new()
	_engines.popup_hide.connect(_on_window_closed)
	add_child(_engines)
	_signs = SweepWindow.new()
	_signs.popup_hide.connect(_on_window_closed)
	add_child(_signs)
	_belts = BeltWindow.new()
	_belts.popup_hide.connect(_on_window_closed)
	_belts.connected.connect(func(at: Vector3i) -> void: _sfx.play_place(Belts.middle_of(at, _objects._world.objects[at])))
	add_child(_belts)
	_sfx = BlockSfx.new()
	add_child(_sfx)

func _on_window_closed() -> void:
	_modes.set_frozen(false)
	if _modes.mode == _modes.Mode.BUILD:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _open_engines(at: Vector3i) -> void:
	var world: Node = _objects._world
	var id: String = world.objects[at]["id"]
	_open_window(world.objects[at], func(mount: String, engine: String) -> void: world.set_engine(at, mount, engine),
		func() -> bool: return world.objects.get(at, {}).get("id") == id)

func _open_engines_of(car: Car) -> void:
	_open_window(car.object, car.set_engine, func() -> bool: return is_instance_valid(car) and car.is_inside_tree())

func _open_window(object: Dictionary, put: Callable, is_there: Callable) -> void:
	_modes.set_frozen(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_engines.open(object, put, is_there)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("engine") and not event.is_echo():
		var its: Car = _player.car if _player.car and _player.control_enabled and _player.car.is_still() else _car()
		if its:
			_open_engines_of(its)
			get_viewport().set_input_as_handled()
	if event.is_action_pressed("interact") and not event.is_echo():
		var car := _car()
		if car:
			car.take(_player)
			get_viewport().set_input_as_handled()
			return
		var at: Variant = target()
		if at != null:
			if _is_board(at):
				_modes.set_frozen(true)
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_signs.open(_objects._world, at)
			elif _objects.belt_wheels().has(at):
				_use_wheel(at)
			elif _objects.engines_alone().has(at):
				_objects._world.set_runs(at, not _runs(at))
			elif _objects.with_engines().has(at):
				_open_engines(at)
			else:
				_objects.toggle(at)
			get_viewport().set_input_as_handled()

func _runs(at: Vector3i) -> bool:
	return _objects._world.objects[at].get("runs", false)

func _use_wheel(at: Vector3i) -> void:
	var world: Node = _objects._world
	if world.objects[at].has("belt"):
		_sfx.play_break(Belts.middle_of(at, world.objects[at]))
		world.remove_belt("Remove Belt", at)
	else:
		_modes.set_frozen(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_belts.open(world, at)

func _process(_delta: float) -> void:
	var car := _car()
	var at: Variant = null if car else target()
	_note.visible = at != null or car != null
	if not _note.visible:
		return
	var above: Vector3
	if car:
		_text.text = "%s\nE   Drive      Q   Engine" % ObjectRegistry.label(car.object["id"])
		above = car.global_position + Vector3.UP * (car.tall + OVER)
	elif _is_board(at):
		_text.text = "E   Change the sign"
		above = Vector3(at) + Vector3.UP * (1.0 + OVER)
	elif _objects.belt_wheels().has(at):
		_text.text = "E   %s" % ("Take the belt off" if _objects._world.objects[at].has("belt") else "Connect a belt")
		above = Belts.middle_of(at, _objects._world.objects[at]) + Vector3.UP * (0.5 + OVER)
	elif _objects.engines_alone().has(at):
		_text.text = "E   %s the engine" % ("Stop" if _runs(at) else "Start")
		var feet := _feet()
		above = _nearest_in(at, feet)
		above.y = minf(feet.y + NOTE_UP, at.y + _objects.size_of(at).y + OVER)
	elif _objects.with_engines().has(at):
		_text.text = "E   Engine"
		above = _nearest_mount(at) + Vector3.UP * (0.6 + OVER)
	else:
		_text.text = "E   %s" % ("Close" if _objects.is_open(at) else "Open")
		above = _objects.middle_of(at)
		above.y = at.y + _objects.size_of(at).y + OVER
	var camera := get_viewport().get_camera_3d()
	if camera.is_position_behind(above):
		_note.visible = false
		return
	var room := get_viewport().get_visible_rect().size - _note.size
	_note.position = (camera.unproject_position(above) - _note.size * Vector2(0.5, 1.0)).clamp(Vector2(0, 40), room)

## The car that E gets into, or null. In the Explore mode only: the camera behind it is one of that.
func _car() -> Car:
	if _player.control_enabled and _modes.mode == _modes.Mode.EXPLORE and not _player.needs_hands():
		var beside := get_tree().get_nodes_in_group("cars").filter(func(car: Car) -> bool: return car.is_beside(_player.global_position))
		if beside:
			return beside.reduce(func(a: Car, b: Car) -> Car:
				return a if a.away(_player.global_position) < b.away(_player.global_position) else b)
	return null

## The cell of what E works on now, or null: the nearest, more so in front of the player.
func target() -> Variant:
	if not _player.control_enabled or _modes.mode == _modes.Mode.GOD or _player.needs_hands():
		return null
	if _player.first_person:
		var pointed: Variant = _pointed_at()
		if pointed != null:
			return pointed
	var feet := _feet()
	var ahead: Vector3 = -_player.global_transform.basis.z
	var best: Variant = null
	var least := INF
	for at: Vector3i in _objects.that_open():
		if feet.y > at.y + _objects.size_of(at).y - 0.1 or feet.y < at.y - 1.2:
			continue
		var to := _objects.middle_of(at) - feet
		to.y = 0.0
		if to.length() > REACH:
			continue
		var facing := ahead.dot(to.normalized())
		if _player.first_person and to.length() > 0.6 and facing < 0.5:
			continue                                  # it is not in view
		var far := to.length() * (1.5 - 0.5 * facing)
		if far < least:
			least = far
			best = at
	for at: Vector3i in _objects.with_engines():
		var to := _nearest_mount(at) - feet
		if to.y < -1.0 or to.y > 2.0:
			continue
		to.y = 0.0
		var facing := ahead.dot(to.normalized())
		if to.length() > ENGINE_REACH or _player.first_person and to.length() > 0.6 and facing < 0.5:
			continue
		var far := to.length() * (1.5 - 0.5 * facing)
		if far < least:
			least = far
			best = at
	for at: Vector3i in _objects.boards_near(feet):
		var to := Vector3(at) - feet
		if to.y < -1.2 or to.y > BOARD_OVER:
			continue
		to.y = 0.0
		var facing := ahead.dot(to.normalized())
		if to.length() > BOARD_REACH or _player.first_person and to.length() > 0.6 and facing < 0.5:
			continue
		var far := to.length() * (1.5 - 0.5 * facing)
		if far < least:
			least = far
			best = at
	for at: Vector3i in _objects.belt_wheels() + _objects.engines_alone():
		var over := WHEEL_OVER if _objects.belt_wheels().has(at) else 1.2
		if feet.y > at.y + _objects.size_of(at).y - 0.1 or feet.y < at.y - over:
			continue
		var to := _nearest_in(at, feet) - feet
		to.y = 0.0
		var facing := ahead.dot(to.normalized())
		if to.length() > MACHINE_REACH or _player.first_person and to.length() > 0.1 and facing < 0.5:
			continue
		var far := (to.length() + 0.5) * (1.5 - 0.5 * facing)     # the others are measured to their middles
		if far < least:
			least = far
			best = at
	return best

func _feet() -> Vector3:
	return _player.global_position + Vector3.UP * _player._feet_height()

## Where in the blocks of an object is nearest to a place.
func _nearest_in(at: Vector3i, to: Vector3) -> Vector3:
	var low := Vector3(at) - Vector3(0.5, 0.0, 0.5)
	return to.clamp(low, low + Vector3(_objects.size_of(at)))

## The belt wheel or engine in the middle of the view: wheels side by side on a shaft are told apart by it.
func _pointed_at() -> Variant:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return null
	var from := camera.global_position
	var way := -camera.global_basis.z
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * POINT_REACH,
		1 | PlacedObjects.LARGE | PlacedObjects.SMALL))
	if hit.is_empty():
		return null
	var at: Variant = _objects._world.object_at(Orientations.cell_at(hit["position"] + way * 0.02 - hit["normal"] * 0.03))
	return at if at != null and (_objects.belt_wheels().has(at) or _objects.engines_alone().has(at)) else null

func _is_board(at: Vector3i) -> bool:
	return ObjectRegistry.is_board(_objects._world.objects[at]["id"])

func _nearest_mount(at: Vector3i) -> Vector3:
	var from := _player.global_position
	return _objects.mounts_at(at).reduce(func(a: Vector3, b: Vector3) -> Vector3:
		return a if a.distance_squared_to(from) < b.distance_squared_to(from) else b)
