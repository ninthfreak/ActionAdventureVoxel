class_name Car
extends VehicleBody3D
## A vehicle to drive (docs/driving-strip.md): one of the editor's, put on Godot's own vehicle body and wheels
## by its RoadVehicle, with its engine in it. W and S go and brake, or back up once it stands; A and D steer;
## Space is the hand brake; E gets out and Q opens the engine's window, once it is nearly still.
##
## It goes by its engine's power, as real ones do: the push is the power shared out over the speed, and what
## holds it back grows with the speed, its weight and how wide and tall it is. So a weak engine is not only
## slower but also slow to get going.

const MPH := 2.237                                    ## in a m/s
## What holds it back: for each kg at any speed, and for each m^2 of its front and (m/s)^2. Set so that a small
## car needs 30 kW for 80 km/h (docs/world-scale.md): far more than a real one does.
const ROLLING := 0.253
const AIR := 0.62
## Under this speed (m/s) an engine pushes no harder, and none pushes faster than this (m/s^2): the tires hold.
const LOW_GEAR := 6.0
const MOST_PUSH := 7.0
const BRAKES := 7.0                                   ## m/s^2
const BACK_UP := 4.0                                  ## m/s
const STEER_MOST := 30.0                              ## degrees
const STEER_FAST := 90.0                              ## how fast it turns the wheels, degrees a second
const TURN_PULL := 6.0                                ## m/s^2 sideways at most: it steers less the faster it goes
const REACH := 1.5                                    ## how near to its side to get in
const STILL := 2.0
## The camera: meters behind its back and over its roof, what it looks at, and seconds it takes to swing round behind.
const BEHIND := 5.6
const OVER := 1.5
const LOOK_AT := 1.3
const SWING := 0.35

var object := {}                                      ## {id, turn, engines}, as one in VoxelWorld.objects
var facts := {}
var driver: CharacterBody3D
var wide := 0.0
var tall := 0.0
var long := 0.0
var _axles := 0.0                                     ## meters between them
var _kw := 0.0                                        ## its engine's
var _held := Vector2.ZERO                             ## as _holds says
var _steer := 0.0                                     ## degrees to the right
var _camera: Camera3D
var _camera_before: Camera3D
var _heading := 0.0

static func make(id: String) -> Car:
	var halves := ObjectRegistry.halves_of(id)
	var its := ObjectRegistry.facts(id)
	var body := RoadVehicle.make(halves[0], halves[1], its)
	body.set_script(Car)                              # RoadVehicle makes the body itself
	var car := body as Car
	car.object = {"id": id, "turn": 0}
	car.facts = its
	car._set_up()
	return car

func _set_up() -> void:
	add_to_group("cars")
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE  # ROLLING and AIR are all that holds it back
	linear_damp = 0.0
	collision_layer = PlacedObjects.LARGE
	collision_mask = 1 | PlacedObjects.LARGE
	var size := _size(facts)
	wide = size.x
	tall = size.y
	long = size.z
	_axles = facts["vehicle"]["frame"]["wheelbase"]
	ObjectRegistry.bolt_on(self, object["id"])
	ObjectRegistry.fit_engines(self, object)
	_kw = _power()
	_held = _holds(facts)
	_camera = Camera3D.new()
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.fov = 65.0
	_camera.far = 9000.0
	add_child(_camera)

## How wide a vehicle is, how high its roof, and how long, by the boxes it is bumped into with.
static func _size(its: Dictionary) -> Vector3:
	var out := Vector3.ZERO
	for box: Dictionary in its["vehicle"]["body"]["boxes"]:
		out = out.max(Vector3(box["size"][0], its["vehicle"]["frame"]["body_at"][1] + box["middle"][1] + box["size"][1] * 0.5, box["size"][2]))
	return out

## Newtons that hold it back: [at any speed, for each (m/s)^2].
static func _holds(its: Dictionary) -> Vector2:
	var size := _size(its)
	return Vector2(ROLLING * its["vehicle"]["kg"], AIR * size.x * (size.y - its["vehicle"]["frame"]["clearance"]))

## How fast it goes on the flat with so much power, in m/s.
static func top_speed(its: Dictionary, kw: float) -> float:
	var holds := _holds(its)
	var low := 0.0
	var high := 200.0
	for i in 24:
		var middle := (low + high) * 0.5
		if (holds.x + holds.y * middle * middle) * middle < kw * 1000.0:
			low = middle
		else:
			high = middle
	return low

func _power() -> float:                               # kW
	var out := 0.0
	for mount: Dictionary in facts["engine_mounts"]:
		out += ObjectRegistry.facts(ObjectRegistry.engine_at(object, mount)).get("engine", {}).get("power_kw", 0.0)
	return out

func engine_says() -> String:
	var engine := ObjectRegistry.engine_at(object, facts["engine_mounts"][0])
	return "%s, up to %d mph" % [ObjectRegistry.label(engine), roundi(top_speed(facts, _kw) * MPH)] if engine else "none"

## Another engine at a mount, "" for none.
func set_engine(mount: String, engine: String) -> void:
	if not object.has("engines"):
		object["engines"] = {}
	object["engines"][mount] = engine
	var was := EngineMount.take_out(self, mount)
	if was:
		was.queue_free()
	ObjectRegistry.fit_engines(self, object)
	_kw = _power()
	if driver:
		EngineMount.start(self, facts)

## How far somebody is from its sides, over the ground.
func away(who: Vector3) -> float:
	var at := global_transform.affine_inverse() * who
	return Vector2(maxf(absf(at.x) - wide * 0.5, 0.0), maxf(absf(at.z) - long * 0.5, 0.0)).length()

func is_beside(who: Vector3) -> bool:
	return driver == null and away(who) < REACH and absf(who.y - global_position.y) < 2.5

func take(who: CharacterBody3D) -> void:
	driver = who
	who.get_in(self)
	_shut_door("left")
	EngineMount.start(self, facts)
	_heading = global_rotation.y
	_camera_before = get_viewport().get_camera_3d()
	_place_camera(0.0)
	_camera.make_current()

## A door swings shut behind whoever went through it.
func _shut_door(side: String) -> void:
	Openable.set_open(self, true, true, side)
	Openable.set_open(self, false, false, side)

## The driver out, whatever it is doing: a mode or the map is changed.
func let_out() -> void:
	var who := driver
	driver = null
	_steer = 0.0
	RoadVehicle.drive(self, 0.0)
	EngineMount.stop(self)
	var side := -1.0                                  # by the driver's door, or the other if that is against something
	if test_move(global_transform, -global_basis.x * 0.8):
		side = 1.0
	_shut_door("left" if side < 0.0 else "right")
	var at := global_transform * Vector3(side * (wide * 0.5 + 0.6), 0.0, 0.0)
	who.get_out(Vector3(at.x, maxf(at.y, 0.0), at.z), global_rotation.y)
	if _camera_before:
		_camera_before.make_current()

func speed() -> float:
	return linear_velocity.dot(-global_basis.z)

## Enough to get out of it, or at its engine.
func is_still() -> bool:
	return linear_velocity.length() < STILL

func _unhandled_input(event: InputEvent) -> void:
	if driver == null or not driver.control_enabled or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		if is_still():
			let_out()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	var driven: bool = driver != null and driver.control_enabled
	var go := Input.get_axis("move_down", "move_up") if driven else 0.0
	var turn := Input.get_axis("move_left", "move_right") if driven else 0.0
	var now := speed()
	var push := 0.0
	var hold := 0.0 if driven else 0.3
	if go > 0.0 and now > -0.5:
		push = go * minf(_kw * 1000.0 / maxf(now, LOW_GEAR), MOST_PUSH * mass)
	elif go < 0.0 and now < 0.5:
		push = go * minf(_kw * 1000.0 / LOW_GEAR, 2.5 * mass) if now > -BACK_UP else 0.0
	else:
		hold = absf(go)
	if driven and Input.is_action_pressed("jump"):
		hold = 1.0
	if linear_velocity.length() > 0.2:
		apply_central_force(-linear_velocity.normalized() * (_held.x + _held.y * linear_velocity.length_squared()))
	var most := minf(STEER_MOST, rad_to_deg(atan(_axles * TURN_PULL / maxf(now * now, 1.0))))
	_steer = move_toward(_steer, turn * most, STEER_FAST * delta)
	# a wheel's brake is a push for each tick, for all four
	RoadVehicle.drive(self, push, _steer, hold * BRAKES * mass * delta / 4.0)

func _process(delta: float) -> void:
	if driver:
		_place_camera(delta)

## `delta` 0: at once.
func _place_camera(delta: float) -> void:
	var its := get_global_transform_interpolated()
	var to := its.basis.get_euler().y
	_heading = to if delta == 0.0 else lerp_angle(_heading, to, 1.0 - exp(-delta / SWING))
	var at := its.origin
	_camera.global_position = at + Basis(Vector3.UP, _heading) * Vector3(0.0, tall + OVER, long * 0.5 + BEHIND)
	_camera.look_at(at + Vector3.UP * LOOK_AT)
