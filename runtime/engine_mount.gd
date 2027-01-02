class_name EngineMount
extends RefCounted

## The engines in an object: a truck's, a pump's (SPEC.md section 7.16). An engine is an object of its own, with its own .glb and
## .json; the object it is in has only a mount: an empty node where the end of the engine's shaft comes ("Engine", "Engine 2"),
## and in its .json ("engine_mounts") the biggest size it takes, the engine it comes with, and the clip the engine drives. So
## the game can put another in, or take it out. A game copies this file in, and calls it with the object's node (its .glb) and
## its facts (its .json):
##
##   EngineMount.put_in(truck, facts, load)       every engine it comes with, in its place. `load` is the game's own way to get
##                                                an object: called with a file's name ("v8"), it gives [its node, its facts]
##   EngineMount.fits(mount, engine_facts)        whether it goes in that mount: one of its size or any smaller one
##   EngineMount.put(truck, "Engine", v8, v8_facts, "blue")   this one there, in this palette; what was there is taken away
##   EngineMount.gap_under(mount, engine_facts)   how far over the floor it hangs then, in meters: the game's stand is that high
##   EngineMount.moves(mount, engine_facts)       whether it is strong enough for what is there
##   EngineMount.start(truck, facts)              its engines run, and what they drive goes with them, at its own speed or as fast as
##                                                the engine can. One too weak runs, and moves nothing. start(truck, facts, 600)
##                                                for that many turns of the shaft a minute; again, to change it
##   EngineMount.stop(truck)                      stopped where they are, with what they drive
##   EngineMount.take_out(truck, "Engine")        out of its place, and given back, stopped (null if there is none)
##   EngineMount.engines_in(truck)                their nodes; an engine's "Exhaust" nodes are where its smoke comes out
##
## start and stop take a mount's name last, for that one alone. Running, Openable, ObjectPalette and ItemLight, called on the
## truck, leave its engines alone (own). Godot's own AnimationPlayer does the moving, one in each engine and the object's own:
## nothing here runs each frame.

const SIZES: Array[String] = ["small", "medium", "large", "huge", "giant"]
## An engine is shown turning no faster than this, in rpm: faster, a spoked wheel seems to stand still or go backward at 60
## frames a second. What it drives goes at its true speed.
const SHOWN_MOST := 300.0

const _FACTS := &"engine_facts"        ## on an engine's node, once it is in something: what its .json says
const _DRIVES := &"engine_drives"      ## on a mount's node: the clip its engine is driving


## Returns the engines put in, in the object's order.
static func put_in(object: Node3D, facts: Dictionary, load: Callable) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for mount: Dictionary in facts.get("engine_mounts", []):
		if String(mount["comes_with"]).is_empty():
			continue                                              # an empty mount
		var got: Variant = load.call(String(mount["comes_with"]))
		if got is Array and got.size() == 2 and got[0] is Node3D \
				and put(object, String(mount["name"]), got[0], got[1], String(mount["palette"])):
			out.append(got[0])
	return out


static func fits(mount: Dictionary, engine_facts: Dictionary) -> bool:
	var size := SIZES.find(String(engine_facts.get("engine", {}).get("size", "")))
	return size >= 0 and size <= SIZES.find(String(mount["size"]))


static func moves(mount: Dictionary, engine_facts: Dictionary) -> bool:
	return float(engine_facts.get("engine", {}).get("power_kw", 0.0)) >= float(mount.get("needs_kw", 0.0))


## How fast an engine's shaft goes at a mount, in rpm: as what is there wants, or all the engine has if that is less.
static func speed_at(mount: Dictionary, engine_facts: Dictionary) -> float:
	var most := float(engine_facts.get("engine", {}).get("rpm", SHOWN_MOST))
	var wants := float(mount.get("rpm", 0.0))
	return minf(most, wants) if wants > 0.0 else most


static func gap_under(mount: Dictionary, engine_facts: Dictionary) -> float:
	return maxf(0.0, float(mount["up"]) - float(engine_facts["engine"]["shaft_up"]))


## False, and nothing is done, if the object has no such mount. Whether it fits is asked first (fits).
static func put(object: Node3D, place: String, engine: Node3D, facts: Dictionary, palette: String = "") -> bool:
	var at := _place(object, place)
	if at == null:
		return false
	var was := take_out(object, place)
	if was != null and was != engine:
		was.queue_free()
	ObjectPalette.wear_or_first(engine, facts, palette)
	engine.set_meta(_FACTS, facts)
	var shaft := own(engine, "Shaft", "Node3D")
	engine.transform = (shaft[0] as Node3D).transform.affine_inverse() if not shaft.is_empty() else Transform3D.IDENTITY
	at.add_child(engine)
	return true


static func take_out(object: Node3D, place: String) -> Node3D:
	var at := _place(object, place)
	for child in at.get_children() if at != null else []:
		if child.has_meta(_FACTS):
			_halt(object, at)
			child.remove_meta(_FACTS)
			at.remove_child(child)
			return child
	return null


static func engines_in(object: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in object.find_children("*", "Node3D", true, false):
		if node.has_meta(_FACTS) and _whose(object, node):
			out.append(node)
	return out


static func start(object: Node3D, facts: Dictionary, rpm: float = 0.0, place: String = "") -> void:
	for mount: Dictionary in facts.get("engine_mounts", []):
		var at := _place(object, String(mount["name"]))
		var engine := _engine_at(at)
		if engine == null or not place in ["", String(mount["name"])]:
			continue
		var its: Dictionary = engine.get_meta(_FACTS)
		var speed := rpm if rpm > 0.0 else speed_at(mount, its)
		for clip: Dictionary in its.get("clips", []):
			if clip.has("turns"):
				_play(engine, String(clip["name"]), minf(speed, SHOWN_MOST) / float(clip["turns"]))
		var driven := String(mount["clip"])
		if not driven.is_empty() and moves(mount, its):
			_play(object, driven, speed / float(mount["turns"]))
			at.set_meta(_DRIVES, driven)


static func stop(object: Node3D, place: String = "") -> void:
	for engine in engines_in(object):
		var at := engine.get_parent() as Node3D
		if place in ["", String(at.name)]:
			_halt(object, at)


## Play a clip over and over, this many times a minute, from where it was stopped.
static func _play(object: Node3D, name: String, rounds: float) -> void:
	for player: AnimationPlayer in own(object, "*", "AnimationPlayer"):
		if player.has_animation(name):
			var clip := player.get_animation(name)
			clip.loop_mode = Animation.LOOP_LINEAR                  # a .glb does not say
			var fresh := player.assigned_animation != name
			player.play(name)
			player.speed_scale = rounds / 60.0 * clip.length
			if fresh:                                               # two alike side by side are not in step, as Running's are not
				var at := object.global_position if object.is_inside_tree() else object.position
				player.seek(fposmod(0.37 * at.x + 0.61 * at.z, 1.0) * clip.length, true)


## The engine at a mount, and what it drives, stopped where they are.
static func _halt(object: Node3D, at: Node3D) -> void:
	for player: AnimationPlayer in own(_engine_at(at), "*", "AnimationPlayer"):
		player.pause()
	for player: AnimationPlayer in own(object, "*", "AnimationPlayer") if at.has_meta(_DRIVES) else []:
		if player.assigned_animation == String(at.get_meta(_DRIVES)):
			player.pause()
			player.speed_scale = 1.0                                # for the object's other clips
	if at.has_meta(_DRIVES):
		at.remove_meta(_DRIVES)


static func _engine_at(at: Node3D) -> Node3D:
	for child in at.get_children() if at != null else []:
		if child.has_meta(_FACTS):
			return child as Node3D
	return null


## An object's own nodes, by name and kind as Node.find_children has them: not those of the engines in it, nor of what is
## bolted on it (BoltedOn).
static func own(object: Node, pattern: String, type: String) -> Array[Node]:
	return object.find_children(pattern, type, true, false).filter(func(node: Node) -> bool:
		return not node.has_meta(_FACTS) and _whose(object, node))


## Whether a node, or an engine's, is the object's: in no engine in it, and in nothing bolted on it.
static func _whose(object: Node, node: Node) -> bool:
	var at := node
	while at != null and at != object:
		if at.has_meta(BoltedOn.FACTS) or (at != node and at.has_meta(_FACTS)):
			return false
		at = at.get_parent()
	return true


## A node's place in one it is under, whether or not they are in the world yet.
static func way_to(object: Node3D, node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	var at: Node = node
	while at != null and at != object:
		if at is Node3D:
			out = (at as Node3D).transform * out
		at = at.get_parent()
	return out


static func _place(object: Node3D, name: String) -> Node3D:
	var found := own(object, name, "Node3D")
	return found[0] as Node3D if not found.is_empty() else null
