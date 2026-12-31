class_name Car
extends VehicleBody3D
## A car to drive, for trying distances out (docs/driving-strip.md): the editor's car on Godot's own
## vehicle body and wheels. W and S go and brake, or back up once it stands; A and D steer; Space is the
## hand brake; E gets out, once it is nearly still.
##
## It goes by its engine's power, as real ones do: the push is the power shared out over the speed, and what
## holds it back grows with the speed. So a weak engine is not only slower but also slow to get going.

## [name, kW]. The right one does 80 km/h on the flat, where a quarter of it does 45 (docs/world-scale.md).
const ENGINES := [["Too small", 7.5], ["Right size", 30.0], ["Oversized", 120.0]]
const WEIGHT := 1000.0                                ## kg
const ROLLING := 253.0                                ## N, at any speed
const AIR := 2.2                                      ## N for each (m/s)^2
## Under this speed (m/s) an engine pushes no harder, and none of them spins the wheels.
const LOW_GEAR := 6.0
const MOST_PUSH := 7000.0
const BRAKES := 7000.0                                ## N, all four wheels together
const BACK_UP := 4.0                                  ## m/s
const STEER_MOST := deg_to_rad(30.0)
const STEER_FAST := 1.6                               ## how fast it turns the wheels, radians a second
const TURN_PULL := 6.0                                ## m/s^2 sideways at most: it steers less the faster it goes
const AXLES := 2.333                                  ## meters between them
const WHEEL := 0.2917                                 ## the wheels' radius
const TALL := 1.5
const REACH := 2.6                                    ## how near to get in
const OUT_SPEED := 2.0
## The camera: meters behind and over it, what it looks at, and seconds it takes to swing round behind.
const BEHIND := 7.5
const OVER := 3.0
const LOOK_AT := 1.3
const SWING := 0.35

var driver: CharacterBody3D
var engine := 1
var _model: Node3D
var _camera: Camera3D
var _camera_before: Camera3D
var _heading := 0.0
var _seat: Node3D

func _init() -> void:
	add_to_group("cars")
	mass = WEIGHT
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE  # ROLLING and AIR are all that holds it back
	linear_damp = 0.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.3, 0.0)
	collision_layer = PlacedObjects.LARGE
	collision_mask = 1 | PlacedObjects.LARGE
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 0.9, 3.8)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = 0.8
	add_child(shape)
	_model = ObjectRegistry.make("car")
	add_child(_model)
	for piece: Dictionary in ObjectRegistry.facts("car")["pieces"]:
		if piece["motion"] == "spin":
			_add_wheel(piece)
	for spot: Dictionary in ObjectRegistry.spots_of("car"):
		if spot["name"] == "Driver":
			_seat = _model.get_node(NodePath(spot["path"]))
	_camera = Camera3D.new()
	_camera.top_level = true
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.fov = 65.0
	_camera.far = 9000.0
	add_child(_camera)

## Godot's wheel, with the car's own drawn under it: so it turns, steers and rides as that does.
func _add_wheel(piece: Dictionary) -> void:
	var wheel := VehicleWheel3D.new()
	var at := Vector3(piece["pivot"][0], piece["pivot"][1], piece["pivot"][2])
	wheel.wheel_radius = WHEEL
	wheel.wheel_rest_length = 0.15
	wheel.suspension_travel = 0.15
	wheel.suspension_stiffness = 45.0
	wheel.damping_compression = 3.0
	wheel.damping_relaxation = 4.5
	wheel.suspension_max_force = WEIGHT * 20.0
	wheel.wheel_friction_slip = 3.0
	wheel.wheel_roll_influence = 0.1
	wheel.position = at + Vector3.UP * 0.1            # the springs take up most of the rest under its weight
	wheel.use_as_steering = at.z < 0.0
	wheel.use_as_traction = at.z > 0.0
	add_child(wheel)
	var drawn: Node3D = _model.get_node(NodePath(piece["path"]))
	drawn.owner = null                                # the .glb's, which it leaves
	drawn.reparent(wheel, false)
	drawn.transform = Transform3D.IDENTITY

func is_beside(who: Vector3) -> bool:
	return driver == null and who.distance_to(global_position) < REACH

func take(who: CharacterBody3D) -> void:
	driver = who
	who.get_in(self, _seat)
	_heading = global_rotation.y
	_camera_before = get_viewport().get_camera_3d()
	_place_camera(0.0)
	_camera.make_current()

## The driver out, whatever it is doing: a mode or the map is changed.
func let_out() -> void:
	var who := driver
	driver = null
	engine_force = 0.0
	steering = 0.0
	var side := -1.6                                  # by the driver's door, or the other if that is against something
	if test_move(global_transform, -global_basis.x * 0.8):
		side = 1.6
	var at := global_transform * Vector3(side, 0.0, 0.0)
	who.get_out(Vector3(at.x, maxf(at.y, 0.0), at.z), global_rotation.y)
	if _camera_before:
		_camera_before.make_current()

func speed() -> float:
	return linear_velocity.dot(-global_basis.z)

func can_get_out() -> bool:
	return linear_velocity.length() < OUT_SPEED

func _unhandled_input(event: InputEvent) -> void:
	if driver == null or not driver.control_enabled or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		if can_get_out():
			let_out()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("next_engine"):
		engine = (engine + 1) % ENGINES.size()
		get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	var driven: bool = driver != null and driver.control_enabled
	var go := Input.get_axis("move_down", "move_up") if driven else 0.0
	var turn := Input.get_axis("move_right", "move_left") if driven else 0.0
	var now := speed()
	var push := 0.0
	var hold := 0.0 if driven else 0.3
	if go > 0.0 and now > -0.5:
		push = go * minf(ENGINES[engine][1] * 1000.0 / maxf(now, LOW_GEAR), MOST_PUSH)
	elif go < 0.0 and now < 0.5:
		push = go * 2500.0 if now > -BACK_UP else 0.0
	else:
		hold = absf(go)
	if driven and Input.is_action_pressed("jump"):
		hold = 1.0
	# a wheel's force is for each that drives; a wheel's brake is a push for each tick, for all four
	engine_force = -push / 2.0
	brake = hold * BRAKES * delta / 4.0
	if linear_velocity.length() > 0.2:
		apply_central_force(-linear_velocity.normalized() * (ROLLING + AIR * linear_velocity.length_squared()))
	var most := minf(STEER_MOST, atan(AXLES * TURN_PULL / maxf(now * now, 1.0)))
	steering = move_toward(steering, turn * most, STEER_FAST * delta)

func _process(delta: float) -> void:
	if driver:
		_place_camera(delta)

## `delta` 0: at once.
func _place_camera(delta: float) -> void:
	var its := get_global_transform_interpolated()
	var to := its.basis.get_euler().y
	_heading = to if delta == 0.0 else lerp_angle(_heading, to, 1.0 - exp(-delta / SWING))
	var at := its.origin
	_camera.global_position = at + Basis(Vector3.UP, _heading) * Vector3(0.0, OVER, BEHIND)
	_camera.look_at(at + Vector3.UP * LOOK_AT)
