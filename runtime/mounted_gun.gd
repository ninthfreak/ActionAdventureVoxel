class_name MountedGun
extends Node

## A gun that stands in the world (an object with muzzles: ObjectGlb; SPEC.md section 7.10, "Hands" and "Muzzles"), aimed
## and manned. A game copies this file in and gives it the object's node (its .glb, put in the world) and its facts (its
## .json, read):
##
##   var gun := MountedGun.make(node, facts)
##   gun.take(who, "Gunner")        a GameCharacter at one of its spots: standing, or on its seat, the hands on the grips; the
##                                  gun is set for how tall they are (its post, or the seat). With no name, the first free spot
##   gun.leave(who)                 the hands off again; then put them somewhere else
##   gun.aim_at(target)             turn toward a point in the world, at `speed` degrees a second, as far as the gun goes; true
##                                  if it can point there. Say it again whenever the target has moved, each frame if you like
##   gun.is_on(target, 1.0)         whether it points within so many degrees of that now: fire
##   gun.level()                    back to straight ahead and level
##   gun.muzzles(), gun.exhausts()  its nodes, in the order they fire, each facing out (its -z): put the flash, the shot and the
##                                  smoke at their global_transform. The barrels of one gun meet some way ahead by themselves
##
## The clip "Fire", in the object's own AnimationPlayer, kicks the barrels. Godot's Tween turns the gun, and the same Tween moves
## the gunners' hands between the places worked out for them: no script runs while it turns. It works as well for anything else
## with hands at its spots and nothing to aim (a car's wheel, a pump's handle).

## It has come to where it was asked to point, or as near as it goes.
signal aimed

const PLACES_EVERY := 6.0            ## degrees of tilt from one place the arms are worked out for to the next

var object: Node3D = null
var facts: Dictionary = {}
## Degrees a second, as the object says (its "turns_at").
var speed := GarmentItem.USUAL_TURNS_AT
var _pieces := {}                    ## name -> what the facts say of it
var _turn := ""                      ## the piece that turns it about up, and the one that tilts it ("": none)
var _tilt := ""
var _middle := Vector3.ZERO          ## where its shots leave, all together, from the tilt's pivot, and which way
var _ahead := Vector3.FORWARD
var _crew := {}                      ## GameCharacter -> {"spot": its spot's facts, "heard": its signals connected}
var _going: Tween = null
var _to := Vector2.ZERO              ## the turn and tilt it goes to


static func make(p_object: Node3D, p_facts: Dictionary) -> MountedGun:
	var gun := MountedGun.new()
	gun.name = "MountedGun"
	gun.object = p_object
	gun.facts = p_facts
	gun.speed = float(p_facts.get("turns_at", GarmentItem.USUAL_TURNS_AT))
	for piece: Dictionary in p_facts.get("pieces", []):
		gun._pieces[piece["name"]] = piece
	var from := Vector3.ZERO
	var way := Vector3.ZERO
	var count := 0
	for o: Dictionary in p_facts.get("outlets", []):
		if o["kind"] != ItemPoints.MUZZLE:
			continue
		if count == 0:
			for name in gun._chain(o["on"]):         # the nearest under the barrel that tilts, and that turns
				var piece: Dictionary = gun._pieces[name]
				if piece["motion"] == ObjectShape.SLIDE:
					continue
				if absf(_v(piece["axis"]).x) > 0.5 and gun._tilt.is_empty() and gun._turn.is_empty():
					gun._tilt = name
				elif absf(_v(piece["axis"]).y) > 0.5 and gun._turn.is_empty():
					gun._turn = name
		from += _v(o["place"])
		way += _v(o["way"])
		count += 1
	if count > 0:
		var on: String = gun._tilt if not gun._tilt.is_empty() else gun._turn
		gun._middle = from / count - (_v(gun._pieces[on]["pivot"]) if not on.is_empty() else Vector3.ZERO)
		gun._ahead = way.normalized()
	p_object.add_child(gun)
	return gun


# ------------------------------------------------------------------------------------------------- aiming ---

func can_aim() -> bool:
	return not (_turn.is_empty() and _tilt.is_empty())


## Turn toward a point in the world. True if the gun can point there; if not it goes as near as it can.
func aim_at(target: Vector3) -> bool:
	if not can_aim():
		return false
	var to := _angles_to(target)
	var turn_to := _within(_turn, to.x)
	var tilt_to := _within(_tilt, to.y)
	_go(turn_to, tilt_to)
	return is_equal_approx(turn_to, to.x) and is_equal_approx(tilt_to, to.y)


## Back to straight ahead and level.
func level() -> void:
	if can_aim():
		_go(0.0, 0.0)


## Stop where it is.
func hold() -> void:
	if _going != null:
		_going.kill()
		_going = null


## Whether its shots go within so many degrees of a point in the world, as it points now.
func is_on(target: Vector3, within: float = 1.0) -> bool:
	if not can_aim():
		return false
	var on: String = _tilt if not _tilt.is_empty() else _turn
	var frame := _node(on).global_transform
	return rad_to_deg((frame.basis * _ahead).angle_to(target - frame * _middle)) <= within


## Its turn and its tilt now, in degrees, as its pieces have them.
func angles() -> Vector2:
	return Vector2(_value(_turn), _value(_tilt))


## What the turn and the tilt have to be for its shots, all together, to go to a point: Vector2(turn, tilt), degrees.
func _angles_to(target: Vector3) -> Vector2:
	var turner := _node(_turn) if not _turn.is_empty() else _node(_tilt)
	var frame := (turner.get_parent() as Node3D).global_transform * Transform3D(Basis.IDENTITY, turner.position)
	var at := frame.affine_inverse() * target
	var pivot := Vector3.ZERO                        # the tilt's from the turn's: a post between them may have slid
	if not _turn.is_empty() and not _tilt.is_empty():
		pivot = turner.global_transform.affine_inverse() * _node(_tilt).global_position
	var heading := 0.0
	var up := 0.0
	var was_heading := atan2(-_ahead.x, -_ahead.z)
	var was_up := asin(clampf(_ahead.y, -1.0, 1.0))
	for _i in 5:                                     # the muzzles move as it turns: each time a hundredth as far off
		var from := Basis(Vector3.UP, heading) * (pivot + Basis(Vector3.RIGHT, up) * _middle)
		var way := (at - from).normalized()
		heading = atan2(-way.x, -way.z) - was_heading
		up = asin(clampf(way.y, -1.0, 1.0)) - was_up
	heading = wrapf(heading, -PI, PI)
	return Vector2(rad_to_deg(heading) * _sign(_turn), rad_to_deg(up) * _sign(_tilt))


func _go(turn_to: float, tilt_to: float) -> void:
	hold()
	_to = Vector2(turn_to, tilt_to)
	_going = create_tween().set_parallel()
	for one: Array in [[_turn, turn_to], [_tilt, tilt_to]]:
		if one[0] == "":
			continue
		var node := _node(one[0])
		var from := _value(one[0])
		var to: float = one[1]
		if _pieces[one[0]]["motion"] == ObjectShape.SPIN:       # round and round: the short way
			to = from + wrapf(to - from, -180.0, 180.0)
		var takes := absf(to - from) / maxf(speed, 0.001)
		_going.tween_property(node, "rotation:" + _letter(one[0]), deg_to_rad(to) * _sign(one[0]), takes)
		if one[0] == _tilt:
			for who: GameCharacter in _crew:
				if not who.animator.grips.is_empty():
					_going.tween_property(who.animator.tree, RigAnimator.GRIP_AT, to, takes)
	_going.chain().tween_callback(func() -> void: aimed.emit())


# -------------------------------------------------------------------------------------- who stands at it ---

## Put a character at one of the gun's spots ("": the first nobody is at), its hands on the grips there. The gun's post is
## slid, or the seat, so that whoever it is looks over the gun as an average person does. False if there is no such spot,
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
			who.sit_on(node)
		else:
			who.stand_at(node)
		_crew[who] = {"spot": spot, "heard": [[who.built, _lay.bind(who)], [who.hands_on, _follow], [who.tree_exiting, leave.bind(who)]]}
		for h: Array in _crew[who]["heard"]:
			(h[0] as Signal).connect(h[1])
		_lay(who)
		return true
	return false


## The hands off the gun: the game puts them somewhere else (reparent, stand_at). Moved away by itself, it lets go too.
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


## Set the gun for how tall somebody is, and tell them where their hands go: now, and again in other clothes, or once there
## (setup_later).
func _lay(who: GameCharacter) -> void:
	var f := who.rig.body_figure() if who.rig != null else null
	if f == null:
		return
	var spot: Dictionary = _crew[who]["spot"]
	var hands: Dictionary = spot.get("hands", {})
	_fit(f, spot, _chain(hands["on"]) if not hands.is_empty() else [])
	if hands.is_empty():
		return
	var at: Array = [0.0]
	if not _tilt.is_empty() and _pieces[_tilt]["motion"] == ObjectShape.HINGE:
		var low := float(_pieces[_tilt]["low"])
		var high := float(_pieces[_tilt]["high"])
		var count := maxi(1, ceili((high - low) / PLACES_EVERY))
		at = range(count + 1).map(func(i: int) -> float: return lerpf(low, high, float(i) / count))
	var places: Array = []
	for tilt: float in at:
		var seen := (_moved(spot["on"], tilt) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(spot["facing"]))), _v(spot["place"]))
			* who.transform).affine_inverse() * _moved(hands["on"], tilt)
		var place := {"up": tilt * _sign(_tilt)}
		for side: String in ["R", "L"]:
			var way := seen.basis * _v(hands[side]["thumb"])
			place[side] = [Vec64.of(FigureAxes.godot_to_point(seen * _v(hands[side]["place"]) / f.scale)),
				Vec64.of(Vector3(-way.x, way.z, way.y).normalized())]
		places.append(place)
	who.lay_hands(at, places, _value(_tilt))


## Slide what the hands are on (a gun's post) or the seat, whichever there is, by how much shorter or taller somebody is
## than whom the gun is made for, as far as it goes (as ObjectShape.fitted).
func _fit(f: LowpolyFigure, spot: Dictionary, held: Array[String]) -> void:
	var short := ObjectShape.short_by(f, spot["kind"])
	var under := _chain(spot["on"])
	for name in held + under:
		var piece: Dictionary = _pieces[name]
		if piece["motion"] != ObjectShape.SLIDE or absf(_v(piece["axis"]).y) < 0.5 or (held.has(name) and under.has(name)):
			continue
		var by := clampf((-short if held.has(name) else short) * FigureAxes.UNIT, float(piece["low"]), float(piece["high"]))
		_node(name).position = _rest(name) + _v(piece["axis"]) * by


## Somebody's hands are on: if the gun is on its way, they go with it.
func _follow() -> void:
	for who: GameCharacter in _crew:
		if not who.animator.grips.is_empty():
			who.animator.tree.set(RigAnimator.GRIP_AT, _value(_tilt))
	if _going != null and _going.is_running():
		_go(_to.x, _to.y)


# ------------------------------------------------------------------------------------- muzzles and smoke ---

## The nodes shots leave from, in the order they fire, each facing out.
func muzzles() -> Array[Node3D]:
	return _outlets(ItemPoints.MUZZLE)


## And smoke.
func exhausts() -> Array[Node3D]:
	return _outlets(ItemPoints.EXHAUST)


func _outlets(kind: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for o: Dictionary in facts.get("outlets", []):
		if o["kind"] == kind:
			out.append(object.get_node(NodePath(o["path"])))
	return out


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


## Which way round Godot's own axis a piece's turn goes (across goes the other way: a gun's muzzle down), and that axis.
func _sign(name: String) -> float:
	var axis := _v(_pieces[name]["axis"]) if not name.is_empty() else Vector3.ONE
	return -1.0 if axis[axis.abs().max_axis_index()] < 0.0 else 1.0


func _letter(name: String) -> String:
	return "xyz"[_v(_pieces[name]["axis"]).abs().max_axis_index()]


## Where a hinge or a spin is now, in degrees.
func _value(name: String) -> float:
	if name.is_empty():
		return 0.0
	return rad_to_deg(_node(name).rotation[_v(_pieces[name]["axis"]).abs().max_axis_index()]) * _sign(name)


func _within(name: String, value: float) -> float:
	if name.is_empty():
		return 0.0
	return value if _pieces[name]["motion"] == ObjectShape.SPIN else clampf(value, float(_pieces[name]["low"]), float(_pieces[name]["high"]))


## Where a point of a piece at rest is, with the gun tilted so, straight ahead, and its slides as they are.
func _moved(name: String, tilt: float) -> Transform3D:
	var out := Transform3D.IDENTITY
	for one in _chain(name):
		var pivot := _v(_pieces[one]["pivot"])
		if one == _tilt:
			out = Transform3D(Basis(_v(_pieces[one]["axis"]), deg_to_rad(tilt)), pivot) * Transform3D(Basis.IDENTITY, -pivot) * out
		elif _pieces[one]["motion"] == ObjectShape.SLIDE:
			out = Transform3D(Basis.IDENTITY, _node(one).position - _rest(one)) * out
	return out
