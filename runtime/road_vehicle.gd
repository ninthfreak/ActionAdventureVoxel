class_name RoadVehicle
extends RefCounted

## A vehicle on its wheels (SPEC.md section 7.17): its frame, a body on it, and Godot's own VehicleBody3D and VehicleWheel3D to
## drive it by. The editor writes a vehicle as `<name>-frame.glb`, `<name>-body.glb` and `<name>.json`; a game copies this file in:
##
##   var car := RoadVehicle.make(frame, body, facts)          facts: what the .json says. Another vehicle's body on it:
##                                                            RoadVehicle.make(frame, other_body, facts, other_facts)
##   RoadVehicle.fits(facts, other_facts)                     whether that body goes on that frame: its size, wheels and engine
##   RoadVehicle.drive(car, 4000.0, 10.0, 0.0)                pushed ahead with so many newtons, the front wheels turned so many degrees
##                                                            to the right, braked so hard: each until it is said again
##
##   RoadVehicle.cockpit_of(car).take(who)                    somebody gets in: the driver first, hands on the wheel (Cockpit)
##   Openable.set_open(car, true, false, "left")              its left door; "right": the other one
##
## The engine goes in as in any object (EngineMount.put_in, called on the frame). What an engine's power comes to, gears, sound and damage are the game's. Nothing here runs each frame: Godot's
## physics turns the wheels, steers them and moves them on their springs.

const STIFF := 40.0                     ## how stiff the springs are: standing, each gives G / (4 * STIFF), 6 cm
const G := 9.8
const GRIP := 2.2                       ## of a tire on dry ground; how it slips on sand and in mud is the game's
const ROLL := 0.15                      ## how much a turn leans it: 1 tips it over as a real one, 0 not at all


static func fits(facts: Dictionary, body_facts: Dictionary) -> bool:
	var frame: Dictionary = facts["vehicle"]["frame"]
	var body: Dictionary = body_facts["vehicle"]["body"]
	var shaft := _v(frame["shaft"]) - _v(frame["body_at"])
	if String(frame["size"]) != String(body["frame"]) or absf(shaft.z - float(body["shaft"][1])) > 0.3 or shaft.y > float(body["shaft"][0]) + 0.05:
		return false
	for wheel: Dictionary in frame["wheels"]:                       # each wheel inside its arch, with a little air
		var arch: Array = body["arches"][0 if float(wheel["place"][2]) < 0.0 else 1]
		var over := float(wheel["place"][1]) - float(frame["body_at"][1]) - float(arch[1])
		if float(wheel["radius"]) + absf(over) + 0.03 > float(arch[0]):
			return false
	return true


## The frame and the body become the car's children; put the car in the world with the ground at its origin.
static func make(frame: Node3D, body: Node3D, facts: Dictionary, body_facts: Dictionary = {}) -> VehicleBody3D:
	var says: Dictionary = facts["vehicle"]
	var whose: Dictionary = (body_facts if not body_facts.is_empty() else facts)["vehicle"]["body"]
	var car := VehicleBody3D.new()
	car.mass = float(says["kg"])
	car.add_child(frame)
	(frame.find_child("Body", true, false) as Node3D).add_child(body)
	var up := _v(says["frame"]["body_at"])
	car.add_child(Cockpit.make(body, body_facts if not body_facts.is_empty() else facts))
	for box: Dictionary in whose["boxes"]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = _v(box["size"])
		shape.position = up + _v(box["middle"])
		car.add_child(shape)
	car.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	car.center_of_mass = up                                         # the frame, its engine and axles are the heavy part
	for says_wheel: Dictionary in says["frame"]["wheels"]:
		var wheel := VehicleWheel3D.new()
		var travel := float(says_wheel["travel"])
		wheel.name = String(says_wheel["name"])
		var radius := float(says_wheel["radius"])
		var length := travel + G / (4.0 * STIFF)                        # standing, a wheel is where the frame's file has it
		# Godot puts a wheel lower than where its ray meets the ground, by its spring's give times radius / (radius + length)
		# (measured in 4.7, 2026-12: 4 cm): so much bigger, it stands on the ground as drawn
		wheel.wheel_radius = radius + G / (4.0 * STIFF) * radius / (radius + length)
		wheel.suspension_travel = travel
		wheel.wheel_rest_length = length
		wheel.position = _v(says_wheel["place"]) + Vector3(0, travel, 0)
		wheel.suspension_stiffness = STIFF
		wheel.suspension_max_force = car.mass * 60.0
		wheel.damping_compression = 0.3 * 2.0 * sqrt(STIFF)
		wheel.damping_relaxation = 0.5 * 2.0 * sqrt(STIFF)
		wheel.wheel_friction_slip = GRIP
		wheel.wheel_roll_influence = ROLL
		wheel.use_as_steering = bool(says_wheel["steers"])
		wheel.use_as_traction = bool(says_wheel["drives"])
		car.add_child(wheel)
		var shown := frame.find_child(String(says_wheel["name"]), true, false) as Node3D
		shown.get_parent().remove_child(shown)
		for node: Node in [shown] + shown.find_children("*", "", true, false):
			node.owner = null
		shown.transform = Transform3D.IDENTITY
		wheel.add_child(shown)
	return car


static func drive(car: VehicleBody3D, push: float, right: float = 0.0, brake: float = 0.0) -> void:
	var driven := 0
	for wheel in car.get_children():
		if wheel is VehicleWheel3D and wheel.use_as_traction:
			driven += 1
	car.engine_force = -push / maxi(1, driven)                       # Godot's vehicles go toward +z; ours face -z, as its models' cameras do
	car.steering = -deg_to_rad(right)
	car.brake = brake
	car.sleeping = false
	cockpit_of(car).steer(right)


static func cockpit_of(car: VehicleBody3D) -> Cockpit:
	return car.get_node(^"Cockpit") as Cockpit


static func _v(raw: Array) -> Vector3:
	return Vector3(raw[0], raw[1], raw[2])
