class_name ObjectCrew
extends Node

## People at an object's spots with their hands on its grips (ObjectGlb; SPEC.md section 7.10, "Hands"): what a gun that stands
## in the world (MountedGun) and a vehicle's driver (Cockpit) have in common. The hands follow what they are on as it moves: the
## arms are worked out ahead for some places of it, and Godot blends between them, with no script.

var object: Node3D = null
var facts: Dictionary = {}
var _pieces := {}                    ## name -> what the facts say of it
var _crew := {}                      ## GameCharacter -> {"spot": its spot's facts, "heard": its signals connected}


func _be(p_object: Node3D, p_facts: Dictionary) -> void:
	object = p_object
	facts = p_facts
	for piece: Dictionary in p_facts.get("pieces", []):
		_pieces[piece["name"]] = piece


## The values of what the hands are on that the arms are worked out for, rising, and the one it has now.
func _places_at() -> Array:
	return [0.0]


func _now() -> float:
	return 0.0


## How far up whoever is there looks at one of them, in degrees.
func _looks_up(_value_there: float) -> float:
	return 0.0


## Where a point of a piece at rest is, at one of those values.
func _moved(_name: String, _value_there: float) -> Transform3D:
	return Transform3D.IDENTITY


## Somebody's hands are on.
func _follow() -> void:
	for who: GameCharacter in _crew:
		if not who.animator.grips.is_empty():
			who.animator.tree.set(RigAnimator.GRIP_AT, _now())


# -------------------------------------------------------------------------------------- who stands at it ---

## Put a character at one of the object's spots ("": the first nobody is at), its hands on the grips there. A gun's post is
## slid, or the seat, so that whoever it is looks over it as an average person does. False if there is no such spot,
## or somebody is at it.
func take(who: GameCharacter, spot_name: String = "") -> bool:
	for spot: Dictionary in facts.get("spots", []):
		if not (spot_name.is_empty() or spot["name"] == spot_name) or not at_spot(spot["name"]) in [null, who]:
			continue
		leave(who)
		var node := object.get_node_or_null(NodePath(spot["path"])) as Node3D
		if node == null:
			return false
		if spot["kind"] == ObjectShape.SEAT:
			who.sit_on(node, spot)
		elif spot["kind"] == ObjectShape.LIE:
			who.lie_on(node)
		else:
			who.stand_at(node)
		_crew[who] = {"spot": spot, "heard": [[who.built, _lay.bind(who)], [who.hands_on, _follow], [who.tree_exiting, leave.bind(who)]]}
		for h: Array in _crew[who]["heard"]:
			(h[0] as Signal).connect(h[1])
		_lay(who)
		return true
	return false


## The hands off it: the game puts them somewhere else (reparent, stand_at). Moved away by itself, it lets go too.
func leave(who: GameCharacter) -> void:
	if _crew.has(who):
		for h: Array in _crew[who]["heard"]:
			(h[0] as Signal).disconnect(h[1])
		_crew.erase(who)
		who.let_go()


## Who is at a spot, or null.
func at_spot(spot_name: String) -> GameCharacter:
	for who: GameCharacter in _crew:
		if _crew[who]["spot"]["name"] == spot_name:
			return who
	return null


## Set it for how tall somebody is, and tell them where their hands go: now, and again in other clothes, or once there
## (setup_later).
func _lay(who: GameCharacter) -> void:
	var f := who.rig.body_figure() if who.rig != null else null
	if f == null:
		return
	var spot: Dictionary = _crew[who]["spot"]
	var hands: Dictionary = spot.get("hands", {})
	_fit(f, spot, _chain(String(hands.get("on", ""))))
	if hands.is_empty():
		return
	var at := _places_at()
	var places: Array = []
	for value: float in at:
		var seen := (_moved(spot["on"], value) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(spot["facing"])))
			* Basis(Vector3.RIGHT, deg_to_rad(float(spot.get("lean", 0.0)))), _v(spot["place"])) * who.transform).affine_inverse() * _moved(hands["on"], value)
		var place := {"up": _looks_up(value) - float(spot.get("lean", 0.0))}
		for side: String in ["R", "L"]:
			var way := seen.basis * _v(hands[side]["thumb"])
			place[side] = [Vec64.of(FigureAxes.godot_to_point(seen * _v(hands[side]["place"]) / f.scale)),
				Vec64.of(Vector3(-way.x, way.z, way.y).normalized())]
		places.append(place)
	who.lay_hands(at, places, _now())


## Slide what the hands are on (a gun's post) or the seat, whichever there is, by how much shorter or taller somebody is
## than whom it is made for, as far as it goes (as ObjectShape.fitted).
func _fit(f: LowpolyFigure, spot: Dictionary, held: Array[String]) -> void:
	var short := ObjectShape.short_by(f, spot["kind"])
	var under := _chain(spot["on"])
	for name in held + under:
		var piece: Dictionary = _pieces[name]
		if piece["motion"] != ObjectShape.SLIDE or absf(_v(piece["axis"]).y) < 0.5 or (held.has(name) and under.has(name)):
			continue
		var by := clampf((-short if held.has(name) else short) * FigureAxes.UNIT, float(piece["low"]), float(piece["high"]))
		_node(name).position = _rest(name) + _v(piece["axis"]) * by


# ------------------------------------------------------------------------------------------------ pieces ---

static func _v(three: Array) -> Vector3:
	return Vector3(float(three[0]), float(three[1]), float(three[2]))


## A piece and what it sits on, up to the body.
func _chain(name: String) -> Array[String]:
	var out: Array[String] = []
	while not name.is_empty() and not out.has(name):
		out.append(name)
		name = _pieces[name]["on"]
	return out


func _node(name: String) -> Node3D:
	return object.get_node(NodePath(_pieces[name]["path"])) as Node3D


## A piece's node's place at rest.
func _rest(name: String) -> Vector3:
	var on: String = _pieces[name]["on"]
	return _v(_pieces[name]["pivot"]) - (_v(_pieces[on]["pivot"]) if not on.is_empty() else Vector3.ZERO)
