class_name BoltedOn
extends RefCounted

## The things bolted on a vehicle (SPEC.md section 7.17): guns, drums, whatever the Objects tab makes. Each is an object of its own, with
## its own .glb and .json; the vehicle's body has only a place for it: an empty node ("Bolted", "Bolted 2"), and in the vehicle's .json
## ("bolted") what is there from the start. So the game can put another there, or take it off. A game copies this file in, and calls it
## with the car (RoadVehicle.make) or its body's node, and the body's facts:
##
##   BoltedOn.put_on(car, facts, load)            everything it comes with, each in its place. `load` is the game's own way to get an
##                                                object: called with a file's name ("fuel-drum"), it gives [its node, its facts]
##   BoltedOn.places(facts)                       its places' names
##   BoltedOn.put(car, "Bolted", gun, gun_facts, "black")     this one there, in this palette; what was there is taken away
##   BoltedOn.at(car, "Bolted")                   what is there (null: nothing); BoltedOn.facts_at(car, "Bolted"): its facts
##   BoltedOn.take_off(car, "Bolted")             off, and given back (null if there is nothing)
##
## It rides along, and is used as if it stood in the world: a gun's crew is MountedGun.make(gun, gun_facts), take, aim_at. Said of the
## car, Openable, ObjectPalette, EngineMount and ItemLight leave what is bolted on it alone. On a car (a physics body) it gets a box to
## bump into, about what of it does not move. It weighs nothing: objects have no weight yet. Nothing here runs each frame.

const FACTS := &"bolted_facts"         ## on a thing's node, once it is on something: what its .json says
const _BOX := &"bolted_box"            ## and its box, among the car's


## Returns the things put on, in the vehicle's order.
static func put_on(car: Node3D, facts: Dictionary, load: Callable) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for one: Dictionary in facts.get("bolted", []):
		if String(one["comes_with"]).is_empty():
			continue                                              # an empty place
		var got: Variant = load.call(String(one["comes_with"]))
		if got is Array and got.size() == 2 and got[0] is Node3D and put(car, String(one["name"]), got[0], got[1], String(one["palette"])):
			out.append(got[0])
	return out


static func places(facts: Dictionary) -> Array[String]:
	var out: Array[String] = []
	out.assign((facts.get("bolted", []) as Array).map(func(one: Dictionary) -> String: return one["name"]))
	return out


## False, and nothing is done, if the vehicle has no such place.
static func put(car: Node3D, place: String, thing: Node3D, facts: Dictionary, palette: String = "") -> bool:
	var on := _place(car, place)
	if on == null:
		return false
	var was := take_off(car, place)
	if was != null and was != thing:
		was.queue_free()
	ObjectPalette.wear_or_first(thing, facts, palette)
	thing.set_meta(FACTS, facts)
	thing.transform = Transform3D.IDENTITY
	on.add_child(thing)
	if car is CollisionObject3D:
		var shapes := EngineMount.own(thing, "*", "MeshInstance3D")
		var still := shapes.filter(func(shape: Node) -> bool: return shape.get_parent() == thing)
		var room := AABB()
		for shape: MeshInstance3D in still if not still.is_empty() else shapes:
			var its := EngineMount.way_to(thing, shape) * shape.mesh.get_aabb()
			room = room.merge(its) if room.size != Vector3.ZERO else its
		if room.size != Vector3.ZERO:
			var box := CollisionShape3D.new()
			box.shape = BoxShape3D.new()
			(box.shape as BoxShape3D).size = room.size
			box.transform = EngineMount.way_to(car, thing) * Transform3D(Basis.IDENTITY, room.get_center())
			car.add_child(box)
			thing.set_meta(_BOX, box)
	return true


static func take_off(car: Node3D, place: String) -> Node3D:
	var thing := at(car, place)
	if thing == null:
		return null
	if thing.has_meta(_BOX):
		if is_instance_valid(thing.get_meta(_BOX)):
			(thing.get_meta(_BOX) as Node).free()
		thing.remove_meta(_BOX)
	thing.remove_meta(FACTS)
	thing.get_parent().remove_child(thing)
	return thing


static func at(car: Node3D, place: String) -> Node3D:
	var on := _place(car, place)
	for child in on.get_children() if on != null else []:
		if child.has_meta(FACTS):
			return child as Node3D
	return null


static func facts_at(car: Node3D, place: String) -> Dictionary:
	var thing := at(car, place)
	return thing.get_meta(FACTS) if thing != null else {}


static func _place(car: Node3D, name: String) -> Node3D:
	var found := EngineMount.own(car, name, "Node3D")
	return found[0] as Node3D if not found.is_empty() else null
