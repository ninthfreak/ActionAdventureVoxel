class_name Cockpit
extends ObjectCrew

## Who is in a vehicle, and its steering wheel (SPEC.md section 7.17). RoadVehicle.make puts one on every car:
##
##   var cockpit := RoadVehicle.cockpit_of(car)
##   cockpit.take(who)                       a GameCharacter, in the first seat that is free: the driver's, and so on; or at one by
##                                           its name ("Passenger"). The driver's hands go to the wheel, and stay on it
##   cockpit.leave(who)                      the hands off; the game puts them somewhere else
##   cockpit.steer(10.0)                     the front wheels are turned so many degrees to the right: RoadVehicle.drive says it
##
## Seats lean and have a floor (ObjectShape.sitting): everybody's feet are on it. The driver's arms are worked out ahead for the wheel
## turned every PLACES_EVERY degrees, and Godot blends between them: nothing here runs each frame.

const PLACES_EVERY := 15.0
const MOST := 35.0                     ## degrees of the front wheels, to either side, that the hands follow

var _wheel := ""                       ## the steering wheel's piece
var _turns := 0.0                      ## degrees it turns for one of the front wheels'
var _at := 0.0                         ## and is turned now, to the left


static func make(body: Node3D, body_facts: Dictionary) -> Cockpit:
	var out := Cockpit.new()
	out.name = "Cockpit"
	out._be(body, body_facts)
	out._turns = float(body_facts["vehicle"]["body"].get("steers", 0.0))
	for spot: Dictionary in body_facts.get("spots", []):
		if spot.has("hands"):
			out._wheel = String(spot["hands"]["on"])
	return out


func steer(right: float) -> void:
	var to := -clampf(right, -MOST, MOST) * _turns
	if _wheel.is_empty() or is_equal_approx(to, _at):
		return
	_at = to
	_node(_wheel).basis = Basis(_v(_pieces[_wheel]["axis"]), deg_to_rad(_at))
	_follow()


func _places_at() -> Array:
	var most := MOST * _turns
	var count := 2 * maxi(1, ceili(most / PLACES_EVERY))
	return range(count + 1).map(func(i: int) -> float: return lerpf(-most, most, float(i) / count))


func _now() -> float:
	return _at


func _moved(name: String, value: float) -> Transform3D:
	if name != _wheel:
		return Transform3D.IDENTITY
	var pivot := _v(_pieces[name]["pivot"])
	return Transform3D(Basis(_v(_pieces[name]["axis"]), deg_to_rad(value)), pivot).translated_local(-pivot)
