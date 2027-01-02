class_name PlacedObjects
extends Node3D
## The objects that stand in the world, drawn and to bump into. Which there are, and where, is
## the world's (VoxelWorld.objects), saved with the map and undone with its edits.

## Physics layers: what is large enough to bump into, and what is not (a telephone, a torch on
## a wall), which can only be pointed at. What looks for blocks (layer 1) finds neither.
const LARGE := 4
const SMALL := 8
const SMALL_SIZE := 0.5                              ## meters across and deep

## A light all around that throws shadows costs about five times one that does not (measured in
## VoxelCharacterMaker), and one that does not shines through walls. So this many throw them,
## the nearest to the player, looked for this often (seconds).
const SHADOWS := 6
const LOOK_EVERY := 0.25
## Lamps fade out this far from the camera, over this many meters.
const FADE_FROM := 60.0
const FADE_OVER := 15.0
const TURNS_WITHIN := 70.0                           ## meters from the camera: farther, nobody sees a shaft turn
const TURN := "Turn"                                 ## the piece of an object that turns with its shaft
const TURN_2 := "Turn 2"                             ## and a gearbox's other one, front to back; or what a belt machine drives, across
const STROKE := "Stroke"                             ## the rod of a pump, which a pin on its "Turn 2" moves up and down

@export var voxel_world_path: NodePath
@export var player_path: NodePath

## What the key E does with a thing (Interact).
enum Use { OPEN, MOUNT, ENGINE, WHEEL, BOARD }

var _world: Node
var _nodes := {}                                     ## cell -> [the object's name, its turn, its node, its palette, its engines]
var _tables := {}                                    ## [its materials, its lowest cell, its cells] -> a BlockTable: those side by side are one
var _belts := {}                                     ## [a wheel's cell, its id, its turn, the other's...] -> the belt's node
var _boards := {}                                    ## [a sweep board's turn, its cells] -> its SweepSign
var _showing := {}                                   ## the same -> the pictures of its cells
var _opens := {}                                     ## cell -> what of it moves: [[its body, its box], ...]
var _moving := {}                                    ## those whose moving pieces are not in the way just now
var _lights: Array[Light3D] = []
var _look_in := 0.0
var _speeds := {}                                    ## cell -> rpm, of all that turns (PowerLines)
var _wheels := []                                    ## [[what turns of a belt wheel or a driveshaft, its rpm, about its own: 0 x, 2 z, and a pump's rod, its middle, its reach], ...]
var _uses := {}                                      ## cell -> [the Use of it, the box it stands in], of all but boards that have one
var _near_wheels := []                               ## those of them that are seen to turn: near enough
var _near_belts := []
var _moving_belts := []                              ## [[its node, meters a second], ...]
static var _collisions := {}                         ## name -> [Shape3D, is it large]

func _ready() -> void:
	add_to_group("cut_away")
	_world = get_node(voxel_world_path)
	_world.objects_changed.connect(_put_up)
	_world.runs_changed.connect(_turn_lines)
	_put_up()

func _put_up() -> void:
	for at: Vector3i in _nodes.keys():
		var now: Dictionary = _world.objects.get(at, {})
		if now.get("id") != _nodes[at][0] or now.get("turn") != _nodes[at][1] or now.get("palette", "") != _nodes[at][3] \
				or now.get("engines", {}) != _nodes[at][4]:
			_nodes[at][2].queue_free()
			_nodes.erase(at)
			_opens.erase(at)
			_moving.erase(at)
	_put_up_tables()
	_put_up_belts()
	_put_up_boards()
	for at: Vector3i in _world.objects:
		var id: String = _world.objects[at]["id"]
		if _nodes.has(at) or ObjectRegistry.is_table(id) or ObjectRegistry.is_board(id) or not ObjectRegistry.is_ready(_world.objects[at]):
			continue
		var turn: int = _world.objects[at]["turn"]
		var palette: String = _world.objects[at].get("palette", "")
		var one := ObjectRegistry.make(id, palette)
		one.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # its clips move it every frame
		one.transform = ObjectRegistry.transform_of(id, at, turn)
		if Openable.player_of(one):
			_opens[at] = _give_bodies(id, one)
		else:
			one.add_child(_body(id, collision_of(id)[0]))
		ObjectRegistry.fit_engines(one, _world.objects[at])
		for engine in EngineMount.engines_in(one):
			engine.add_child(_body(id, _shape_of(engine)))
		add_child(one)
		Running.start(one, ObjectRegistry.facts(id))
		if not ObjectRegistry.is_vehicle(id):           # parked
			EngineMount.start(one, ObjectRegistry.facts(id))
		for light: Light3D in one.find_children("*", "Light3D", true, false):
			light.distance_fade_enabled = true
			light.distance_fade_begin = FADE_FROM
			light.distance_fade_length = FADE_OVER
		_nodes[at] = [id, turn, one, palette, _world.objects[at].get("engines", {})]
	for at: Vector3i in _opens:
		var open: bool = _world.objects[at].get("open", false)
		if Openable.is_open(_nodes[at][2]) != open:
			Openable.set_open(_nodes[at][2], open, true)
	_uses.clear()
	for at: Vector3i in _nodes:
		var box := AABB(Vector3(at) - Vector3(0.5, 0.0, 0.5), size_of(at))
		if Belts.is_wheel(_nodes[at][0]):
			_uses[at] = [Use.WHEEL, box]
		elif ObjectRegistry.facts(_nodes[at][0]).has("engine"):
			_uses[at] = [Use.ENGINE, box]
		elif ObjectRegistry.mounts_of(_nodes[at][0]):
			_uses[at] = [Use.MOUNT, box]
		elif _opens.has(at):
			_uses[at] = [Use.OPEN, box]
	_turn_lines()
	_lights.clear()
	for at: Vector3i in _nodes:
		for light: Light3D in _nodes[at][2].find_children("*", "Light3D", true, false):
			_lights.append(light)
	_look_in = 0.0
	apply_cut()

## Tables of the same materials that are side by side on one floor are one table.
func _put_up_tables() -> void:
	var alike := {}                                     # [palette, y] -> its cells
	for at: Vector3i in _world.objects:
		if ObjectRegistry.is_table(_world.objects[at]["id"]):
			var made := ObjectRegistry.table_materials(_world.objects[at].get("palette", ""))
			alike.get_or_add([made, at.y], []).append(Vector2i(at.x, at.z))
	var now := {}
	for kind: Array in alike:
		for cells: Array in BlockTable.groups(alike[kind]):
			cells.sort()
			now[[kind[0], Vector3i(cells[0].x, kind[1], cells[0].y), cells]] = true
	for one: Array in _tables.keys():
		if not now.has(one):
			_tables[one].queue_free()
			_tables.erase(one)
	for one: Array in now:
		if _tables.has(one):
			continue
		var from := Vector2i(one[1].x, one[1].z)
		var table := BlockTable.make(one[2].map(func(cell: Vector2i) -> Vector2i: return cell - from), one[0])
		table.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		table.position = one[1]
		table.add_child(_body(ObjectRegistry.TABLE, _shape_of(table)))
		add_child(table)
		_tables[one] = table

## Sweep boards side by side are one sign. A block that was there goes on from what it showed, in a longer
## sign or a shorter one; a new one shows its pictures at once; and a change is swept in.
func _put_up_boards() -> void:
	var now := {}
	for sign_there: Array in SweepBoards.signs_in(_world.objects):
		now[sign_there] = true
	var shown := {}                                     # [turn, cell] -> its pixels
	for key: Array in _boards.keys():
		if now.has(key):
			continue
		for i in key[1].size():
			shown[[key[0], key[1][i]]] = SweepBoards.part_of(_boards[key].shown, i, key[1].size())
		_boards[key].queue_free()
		_boards.erase(key)
		_showing.erase(key)
	for key: Array in now:
		var cells: Array = key[1]
		var pictures := cells.map(func(at: Vector3i) -> Dictionary: return SweepBoards.pictures_of(_world.objects[at]))
		if _showing.get(key) == pictures:
			continue
		_showing[key] = pictures
		var wanted := pictures.map(SweepBoards.bits_of)
		var goal := SweepBoards.joined(wanted)
		if not _boards.has(key):
			var from := range(cells.size()).map(func(i: int) -> PackedByteArray: return shown.get([key[0], cells[i]], wanted[i]))
			var made := SweepBoards.make(cells.size(), SweepBoards.joined(from))
			made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			made.transform = ObjectRegistry.transform_of(SweepBoards.ID, cells[0], key[0])
			var box := BoxShape3D.new()
			box.size = Vector3(cells.size(), 1.0, SweepBoards.DEEP)
			var body := _body(SweepBoards.ID, box)
			body.position = Vector3(0.5 - cells.size() * 0.5, 0.5, (1.0 - SweepBoards.DEEP) * 0.5)
			made.add_child(body)
			add_child(made)
			_boards[key] = made
		var sign_now: SweepSign = _boards[key]
		if (sign_now.pending if sign_now.pending else sign_now.target) != goal:
			sign_now.set_content(goal)

## A cell of each sign, the one nearest to a place.
func boards_near(to: Vector3) -> Array:
	return _boards.keys().map(func(key: Array) -> Vector3i:
		return key[1].reduce(func(a: Vector3i, b: Vector3i) -> Vector3i:
			return a if to.distance_squared_to(a) < to.distance_squared_to(b) else b))

## Nobody bumps into a belt, and a click goes through it: what it is on is what there is to point at.
func _put_up_belts() -> void:
	var now := {}
	for at: Vector3i in _world.objects:
		var other: Variant = _world.objects[at].get("belt")
		if other != null and at < other:                # once for the two
			var one: Dictionary = _world.objects[at]
			var its: Dictionary = _world.objects[other]
			now[[at, one["id"], one["turn"], other, its["id"], its["turn"]]] = [at, one, other, its]
	for key: Array in _belts.keys():
		if not now.has(key):
			_belts[key].queue_free()
			_belts.erase(key)
	for key: Array in now:
		if not _belts.has(key):
			var belt: MeshInstance3D = Belts.make.callv(now[key])
			belt.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
			add_child(belt)
			_belts[key] = belt

func _process(delta: float) -> void:
	SweepBoards.clock += delta
	for wheel: Array in _near_wheels:
		wheel[0].rotation[wheel[2]] = fposmod(wheel[0].rotation[wheel[2]] + wheel[1] * TAU / 60.0 * delta, TAU)
		if wheel.size() > 3:                             # the pin is straight out to the front when it has not turned
			wheel[3].position.y = wheel[4] + wheel[5] * sin(wheel[0].rotation.x)
	for belt: Array in _near_belts:
		Belts.move(belt[0], belt[1] * delta)
	_look_in -= delta
	if _look_in > 0.0:
		return
	_look_in = LOOK_EVERY
	_look_what_is_near()
	if _boards.keys().any(func(key: Array) -> bool: return key[1].any(func(at: Vector3i) -> bool: return _world.objects[at].has("loop"))):
		_put_up_boards()
	if _lights.is_empty():
		return
	var player: Node3D = get_node_or_null(player_path)
	if player == null:
		return
	var near := func(light: Light3D) -> float: return light.global_position.distance_squared_to(player.global_position)
	_lights.sort_custom(func(a: Light3D, b: Light3D) -> bool: return near.call(a) < near.call(b))
	for i in _lights.size():
		_lights[i].shadow_enabled = i < SHADOWS

# --- Engines ------------------------------------------------------------------

## Set what turns turning: engines, wheels and belts, each as fast as its line has it. The engines' clips are played by
## Godot's AnimationPlayer. Wheels have no clip: a wheel's speed is its line's, so each is turned a little every frame.
func _turn_lines() -> void:
	var was := _speeds
	_speeds = PowerLines.speeds(_world.objects, _world.object_in)
	_wheels.clear()
	_moving_belts.clear()
	for at: Vector3i in was:                             # engines that no longer turn
		if _speeds.get(at, 0.0) == 0.0 and _nodes.has(at) and ObjectRegistry.facts(_nodes[at][0]).has("engine"):
			for player: AnimationPlayer in EngineMount.own(_nodes[at][2], "*", "AnimationPlayer"):
				player.pause()
	for at: Vector3i in _speeds:
		if _speeds[at] == 0.0 or not _nodes.has(at):
			continue
		var one: Node3D = _nodes[at][2]
		if not (Belts.is_wheel(_nodes[at][0]) or PowerLines.carries(_nodes[at][0])):
			_run_alone(one, ObjectRegistry.facts(_nodes[at][0]), _speeds[at] * PowerLines.engine_way(at, _world.objects[at]))
			continue
		var turning := _turning_of(_nodes[at][0], one)
		if turning:
			_wheels.append([turning, _speeds[at] * signf(one.basis.x.dot(Vector3.ONE)), 0])
		if _nodes[at][0] == PowerLines.GEARBOX:
			_wheels.append([one.find_child(TURN_2, true, false), _speeds[at] * signf(one.basis.z.dot(Vector3.ONE)), 2])
		elif Belts.is_wheel(_nodes[at][0]) and one.find_child(TURN_2, true, false):
			var drives := [one.find_child(TURN_2, true, false), _speeds[at] * signf(one.basis.x.dot(Vector3.ONE)), 0]
			for piece: Dictionary in ObjectRegistry.facts(_nodes[at][0]).get("pieces", []):
				if piece["name"] == STROKE:
					drives.append_array([one.find_child(STROKE, true, false), piece["pivot"][1], piece["high"]])
			_wheels.append(drives)
	for key: Array in _belts:
		var rpm: float = _speeds.get(key[0], 0.0)
		if rpm != 0.0:
			_moving_belts.append([_belts[key], rpm * TAU / 60.0 * Belts.WHEELS[key[1]]["radius"]])
	_look_what_is_near()

func _look_what_is_near() -> void:
	var camera := get_viewport().get_camera_3d()
	var near := func(its: Array) -> bool:
		return camera == null or camera.global_position.distance_squared_to(its[0].global_position) < TURNS_WITHIN * TURNS_WITHIN
	_near_wheels = _wheels.filter(near)
	_near_belts = _moving_belts.filter(near)

## What of a belt wheel or a driveshaft turns: its piece "Turn". One the editor exported before there was such a piece is
## all turned, if it is nothing but a wheel on its shaft. null for a generator without one: its box would turn as well.
static func _turning_of(id: String, one: Node3D) -> Node3D:
	var found := one.find_child(TURN, true, false) as Node3D
	if found or not Belts.WHEELS.get(id, {}).get("through", false):
		return found
	found = Node3D.new()
	found.name = TURN
	found.position = Belts.WHEELS[id]["middle"]
	for child in one.get_children():
		if child is MeshInstance3D:
			one.remove_child(child)
			child.owner = null
			child.position -= found.position
			found.add_child(child)
	one.add_child(found)
	return found

## An engine that stands by itself turns over, at so many rpm, backward if less than 0.
static func _run_alone(engine: Node3D, facts: Dictionary, rpm: float) -> void:
	Running.start(engine, {"clips": facts.get("clips", []).filter(func(clip: Dictionary) -> bool: return clip.has("turns")).map(
		func(clip: Dictionary) -> Dictionary: return clip.merged({"runs": true}, true))})
	for player: AnimationPlayer in EngineMount.own(engine, "*", "AnimationPlayer"):
		player.speed_scale = rpm / PowerLines.ALONE

## Cell -> [what E does with the thing there, the box it stands in], of all there are but sweep boards, which are found by boards_near.
func uses() -> Dictionary:
	return _uses

func use_of(at: Vector3i) -> Use:
	return _uses[at][0] if _uses.has(at) else Use.BOARD

## Where its engines' shafts are, there or not.
func mounts_at(at: Vector3i) -> Array:
	return ObjectRegistry.mounts_of(_nodes[at][0]).map(func(mount: Dictionary) -> Vector3:
		return (_nodes[at][2].get_node(NodePath(mount["path"])) as Node3D).global_position)

## An engine or a table as it stands, for people to bump into; an engine's wheels turn within that.
func _shape_of(engine: Node3D) -> Shape3D:
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_faces_of(engine))
	return shape

static func _faces_of(one: Node3D) -> PackedVector3Array:
	var faces := PackedVector3Array()
	for found: Array in ObjectRegistry.meshes(one):
		faces.append_array(found[1] * found[0].mesh.get_faces())
	return faces

# --- What opens ---------------------------------------------------------------

func opens(at: Vector3i) -> bool:
	return _opens.has(at)

func is_open(at: Vector3i) -> bool:
	return Openable.is_open(_nodes[at][2])

func size_of(at: Vector3i) -> Vector3i:
	return ObjectRegistry.size_of(_nodes[at][0], _nodes[at][1])

## The middle of its floor.
func middle_of(at: Vector3i) -> Vector3:
	return _nodes[at][2].position

## Open it or close it. What moves is in nobody's way until it has stopped and the player is
## out of it: so nobody is pushed, or shut in a door.
func toggle(at: Vector3i) -> void:
	var one: Node3D = _nodes[at][2]
	Openable.toggle(one)
	_world.set_open(at, Openable.is_open(one))
	for piece: Array in _opens[at]:
		piece[0].collision_layer = 0
	_moving[at] = true

func _physics_process(_delta: float) -> void:
	for at: Vector3i in _moving.keys():
		if Openable.player_of(_nodes[at][2]).is_playing():
			continue
		var player: CollisionObject3D = get_node_or_null(player_path)
		if player and _opens[at].any(func(piece: Array) -> bool: return _touches(player, piece)):
			continue
		for piece: Array in _opens[at]:
			piece[0].collision_layer = _layer(_nodes[at][0])
		_moving.erase(at)

## Whether the player is in this piece's box, or as good as.
func _touches(player: CollisionObject3D, piece: Array) -> bool:
	const AROUND := 0.4                               # the player's radius and a little
	var at: Vector3 = piece[0].global_transform.affine_inverse() * player.global_position
	return (piece[1] as AABB).grow(AROUND).has_point(at) \
		or (piece[1] as AABB).grow(AROUND).has_point(at + Vector3.UP * 1.2)

## A body for what stands still, and one on each piece that moves, which goes with it.
func _give_bodies(id: String, one: Node3D) -> Array:
	var still := PackedVector3Array()
	var pieces := {}                                   # node -> its faces
	for found: Array in ObjectRegistry.meshes(one):
		var mesh: MeshInstance3D = found[0]
		var on := mesh.get_parent() as Node3D
		if on == one:
			still.append_array(found[1] * mesh.mesh.get_faces())
		else:
			var faces: PackedVector3Array = pieces.get(on, PackedVector3Array())
			faces.append_array(mesh.transform * mesh.mesh.get_faces())
			pieces[on] = faces
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(still)
	one.add_child(_body(id, shape))
	var out := []
	for on: Node3D in pieces:
		shape = ConcavePolygonShape3D.new()
		shape.set_faces(pieces[on])
		var body := _body(id, shape)
		on.add_child(body)
		var box := AABB(pieces[on][0], Vector3.ZERO)
		for point: Vector3 in pieces[on]:
			box = box.expand(point)
		out.append([body, box])
	return out

func _body(id: String, shape: Shape3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	var its := CollisionShape3D.new()
	its.shape = shape
	body.collision_layer = _layer(id)
	body.collision_mask = 0
	body.add_child(its)
	return body

func _layer(id: String) -> int:
	return LARGE if collision_of(id)[1] else SMALL

## [its shape, just as it looks, and whether it is large]: made once for each object.
static func collision_of(object: String) -> Array:
	if not _collisions.has(object):
		var one := ObjectRegistry.make(object)        # without its engine: that has a body of its own
		var faces := PackedVector3Array()
		var box := AABB()
		for found: Array in ObjectRegistry.meshes(one):
			faces.append_array(found[1] * found[0].mesh.get_faces())
			var its: AABB = found[1] * found[0].get_aabb()
			box = its if box.size == Vector3.ZERO else box.merge(its)
		one.free()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		_collisions[object] = [shape, maxf(box.size.x, box.size.z) >= SMALL_SIZE]
	return _collisions[object]

## What of them people walk around, and how it stands: as long as this is the same, so is faces_in.
static func in_the_way(objects: Dictionary) -> Dictionary:
	var out := {}
	for at: Vector3i in objects:
		var id: String = objects[at]["id"]
		if ObjectRegistry.is_ready(objects[at]) and collision_of(id)[1]:
			out[at] = [id, objects[at]["turn"], objects[at].get("engines", {})]
	return out

## The triangles of all the large ones, for who has to walk around them (Walkable).
static func faces_in(objects: Dictionary) -> Array:
	var out := []
	for at: Vector3i in objects:
		var id: String = objects[at]["id"]
		if not ObjectRegistry.is_ready(objects[at]):    # the world says when it is
			continue
		var found := collision_of(id)
		if found[1]:
			out.append([_faces_with_engines(objects[at]) if ObjectRegistry.mounts_of(id) else (found[0] as ConcavePolygonShape3D).get_faces(), ObjectRegistry.transform_of(id, at, objects[at]["turn"])])
	return out

static var _with_engines := {}                       ## [name, its engines] -> triangles

static func _faces_with_engines(object: Dictionary) -> PackedVector3Array:
	var key := [object["id"], object.get("engines", {})]
	if not _with_engines.has(key):
		var one := ObjectRegistry.make(object["id"])
		ObjectRegistry.fit_engines(one, object)
		_with_engines[key] = _faces_of(one)
		one.free()
	return _with_engines[key]

## Those above a cut are not drawn. They stay where they are, and a lamp stays lit.
func apply_cut() -> void:
	for one: Node3D in _nodes.values().map(func(its: Array) -> Node3D: return its[2]) + _tables.values():
		var shown := not Cutaway.hides(one.position)
		if one.get_meta("shown", true) != shown:
			one.set_meta("shown", shown)
			for found: Array in ObjectRegistry.meshes(one):
				found[0].visible = shown
	for board: SweepSign in _boards.values():
		board.visible = not Cutaway.hides(board.position)
	for belt: MeshInstance3D in _belts.values():
		belt.visible = not Cutaway.hides(belt.position)
