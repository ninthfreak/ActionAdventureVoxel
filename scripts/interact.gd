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
const MOST_REACH := 3.2                               ## nothing is in reach from farther than this from the box it stands in
const POINT_REACH := 6.0                              ## what is pointed at in Build mode, from the eyes
const NOTE_UP := 1.9                                  ## the note by a tall engine, over the feet

var _player: CharacterBody3D
var _objects: PlacedObjects
var _modes: Node
var _world: Node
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
	_world = _objects.get_node(_objects.voxel_world_path)
	layer = 0                                         # panels go over it
	_note = PanelContainer.new()
	_note.theme_type_variation = "TunerPanel"
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.visible = false
	_text = Label.new()
	_note.add_child(_text)
	add_child(_note)
	_engines = EngineWindow.new()
	_signs = SweepWindow.new()
	_belts = BeltWindow.new()
	for window: GameWindow in [_engines, _signs, _belts]:
		window.modes = _modes
		add_child(window)
	_belts.connected.connect(func(at: Vector3i) -> void: _sfx.play_place(Belts.middle_of(at, _world.objects[at])))
	_sfx = BlockSfx.new()
	add_child(_sfx)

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
			_use(at)
			get_viewport().set_input_as_handled()

func _use(at: Vector3i) -> void:
	match _objects.use_of(at):
		PlacedObjects.Use.BOARD: _signs.open(_world, at)
		PlacedObjects.Use.WHEEL: _use_wheel(at)
		PlacedObjects.Use.ENGINE: _world.set_runs(at, not _runs(at))
		PlacedObjects.Use.MOUNT: _open_engines(at)
		PlacedObjects.Use.OPEN: _objects.toggle(at)

func _open_engines(at: Vector3i) -> void:
	var id: String = _world.objects[at]["id"]
	_engines.open(_world.objects[at], func(mount: String, engine: String) -> void: _world.set_engine(at, mount, engine),
		func() -> bool: return _world.objects.get(at, {}).get("id") == id)

func _open_engines_of(car: Car) -> void:
	_engines.open(car.object, car.set_engine, func() -> bool: return is_instance_valid(car) and car.is_inside_tree())

func _runs(at: Vector3i) -> bool:
	return _world.objects[at].get("runs", false)

func _use_wheel(at: Vector3i) -> void:
	if _world.objects[at].has("belt"):
		_sfx.play_break(Belts.middle_of(at, _world.objects[at]))
		_world.remove_belt("Remove Belt", at)
	else:
		_belts.open(_world, at)

func _process(_delta: float) -> void:
	var car := _car()
	var at: Variant = null if car else target()
	_note.visible = at != null or car != null
	if not _note.visible:
		return
	_text.text = "%s\nE   Drive      Q   Engine" % ObjectRegistry.label(car.object["id"]) if car else "E   " + _says(at)
	var above := car.global_position + Vector3.UP * (car.tall + OVER) if car else _over(at)
	var camera := get_viewport().get_camera_3d()
	if camera.is_position_behind(above):
		_note.visible = false
		return
	var room := get_viewport().get_visible_rect().size - _note.size
	_note.position = (camera.unproject_position(above) - _note.size * Vector2(0.5, 1.0)).clamp(Vector2(0, 40), room)

## What E would do with it.
func _says(at: Vector3i) -> String:
	match _objects.use_of(at):
		PlacedObjects.Use.BOARD: return "Change the sign"
		PlacedObjects.Use.WHEEL: return "Take the belt off" if _world.objects[at].has("belt") else "Connect a belt"
		PlacedObjects.Use.ENGINE: return "Stop the engine" if _runs(at) else "Start the engine"
		PlacedObjects.Use.MOUNT: return "Engine"
	return "Close" if _objects.is_open(at) else "Open"

## Where the note about it is.
func _over(at: Vector3i) -> Vector3:
	match _objects.use_of(at):
		PlacedObjects.Use.BOARD: return Vector3(at) + Vector3.UP * (1.0 + OVER)
		PlacedObjects.Use.WHEEL: return Belts.middle_of(at, _world.objects[at]) + Vector3.UP * (0.5 + OVER)
		PlacedObjects.Use.MOUNT: return _nearest_mount(at) + Vector3.UP * (0.6 + OVER)
	var top := at.y + _objects.size_of(at).y + OVER
	if _objects.use_of(at) == PlacedObjects.Use.OPEN:
		var middle := _objects.middle_of(at)
		return Vector3(middle.x, top, middle.z)
	var feet := _feet()
	var box: AABB = _objects.uses()[at][1]
	var nearest := feet.clamp(box.position, box.end)
	return Vector3(nearest.x, minf(feet.y + NOTE_UP, top), nearest.z)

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
	var best: Variant = null
	var least := INF
	var uses := _objects.uses()
	for at: Vector3i in uses:
		var box: AABB = uses[at][1]
		if not box.grow(MOST_REACH).has_point(feet):
			continue
		var far := INF
		if _objects.opens(at) and _is_level_with(box, feet, 1.2):
			far = _how_far(_objects.middle_of(at) - feet, REACH)
		match uses[at][0]:
			PlacedObjects.Use.MOUNT:
				var to := _nearest_mount(at) - feet
				if to.y >= -1.0 and to.y <= 2.0:
					far = minf(far, _how_far(to, ENGINE_REACH))
			PlacedObjects.Use.WHEEL, PlacedObjects.Use.ENGINE:
				if _is_level_with(box, feet, WHEEL_OVER if uses[at][0] == PlacedObjects.Use.WHEEL else 1.2):
					far = _how_far(feet.clamp(box.position, box.end) - feet, MACHINE_REACH, 0.1, 0.5)     # the others are measured to their middles
		if far < least:
			least = far
			best = at
	for at: Vector3i in _objects.boards_near(feet):
		var to := Vector3(at) - feet
		var far := _how_far(to, BOARD_REACH) if to.y >= -1.2 and to.y <= BOARD_OVER else INF
		if far < least:
			least = far
			best = at
	return best

## How far something is that is this way from the player, as E counts it: level, and nearer in front of them. INF is
## out of reach, or not in view in first person, which what is as close as `beside` always is.
func _how_far(to: Vector3, reach: float, beside := 0.6, more := 0.0) -> float:
	to.y = 0.0
	var far := to.length()
	var facing := -_player.global_transform.basis.z.dot(to.normalized())
	if far > reach or _player.first_person and far > beside and facing < 0.5:
		return INF
	return (far + more) * (1.5 - 0.5 * facing)

## Whether the feet are neither on top of it nor farther under it than this.
func _is_level_with(box: AABB, feet: Vector3, under: float) -> bool:
	return feet.y <= box.end.y - 0.1 and feet.y >= box.position.y - under

func _feet() -> Vector3:
	return _player.global_position + Vector3.UP * _player._feet_height()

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
	var at: Variant = _world.object_at(Orientations.cell_at(hit["position"] + way * 0.02 - hit["normal"] * 0.03))
	return at if at != null and _objects.use_of(at) in [PlacedObjects.Use.WHEEL, PlacedObjects.Use.ENGINE] else null

func _nearest_mount(at: Vector3i) -> Vector3:
	var from := _player.global_position
	return _objects.mounts_at(at).reduce(func(a: Vector3, b: Vector3) -> Vector3:
		return a if a.distance_squared_to(from) < b.distance_squared_to(from) else b)
