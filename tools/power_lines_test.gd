extends SceneTree
## What turns with what (addons/voxel_engine/power_lines.gd): engines, shafts, belts. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/power_lines_test.gd

const SMALL := "belt-wheel-small"
const BIG := "belt-wheel-big"
const GENERATOR := "belt-generator"
const ENGINE := "engine-i6-300-pushrod-air-duty-injection-feet"

var _failed := 0
var _world: Node
var _objects: PlacedObjects
var _link: MapLink

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _ticks(count: int) -> void:
	for i in count:
		await process_frame

func _put(objects: Dictionary) -> void:
	var all := {}
	for at: Vector3i in _world.objects:
		all[at] = {}
	all.merge(objects, true)
	_world.edit("put", {}, all)

func _speeds() -> Dictionary:
	return PowerLines.speeds(_world.objects, _world.object_in)

func _near(a: float, b: float) -> bool:
	return absf(a - b) < 0.01 * maxf(absf(b), 1.0)

## An engine whose shaft ends at the middle of the face of `cell` that `turn`'s back points to, moved up or aside to fit:
## real ones are moved by whole blocks only, so here the wheels are put where the shaft is.
func _engine(turn: int) -> Array:
	var object := {"id": ENGINE, "turn": turn, "runs": true}
	var at := Vector3i(0, 1, 0)
	var end: Array = PowerLines.ends_of(at, object)[0]
	return [at, object, Orientations.cell_at(end[0] + end[1] * 0.3), end]

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_objects = main.get_node("Objects")
	_link = main.get_node("MapLink")
	_world.new_map(48)
	ObjectRegistry.facts(ENGINE)                         # built now, not meanwhile
	# An engine of this size has its shaft between two blocks: here it is taken to be in the middle of one.
	for turn in 4:
		var found := _engine(turn)
		print("  (facing %s its shaft ends at %s, going %s)" % [ObjectRegistry.FACES[turn], found[3][0], found[3][1]])
	_fit_the_engine()
	await _ticks(5)
	await _check_engine()
	_check_rates()
	_check_jams()
	await _check_shafts()
	await _check_gearbox()
	await _check_couplings()
	await _check_machines()
	await _check_drawn()
	await _check_claude()
	await _check_e(main)
	_check_cost()
	print("power lines: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

## Its outlet is what the lines go by, so that is what is moved: to the middle of a block, a little short of its side.
func _fit_the_engine() -> void:
	for outlet: Dictionary in ObjectRegistry.facts(ENGINE)["outlets"]:
		if outlet["kind"] == ItemPoints.SHAFT:
			var size: Dictionary = ObjectRegistry.facts(ENGINE)["size"]
			outlet["place"] = [0.5 if int(size["across"]) % 2 == 0 else 0.0, 0.5, 0.5 * float(size["deep"]) - 0.06]

func _check_engine() -> void:
	for turn in 4:
		var found := _engine(turn)
		var wheel: Vector3i = found[2]
		var side: int = 1 if turn % 2 == 0 else 0        # its axle the way the shaft goes
		_put({found[0]: found[1], wheel: {"id": BIG, "turn": side}})
		var speeds := _speeds()
		_expect(speeds.size() == 2 and _near(absf(speeds[wheel]), 100.0), "facing %s: a wheel at the end of its shaft turns with it" % ObjectRegistry.FACES[turn])
		await _ticks(2)
		var crank: Node3D = _objects._nodes[found[0]][2].find_child("Crank", true, false)
		var rim: Node3D = _objects._nodes[wheel][2].find_child("Turn", true, false)
		var was := [crank.global_basis, rim.global_basis]
		await _ticks(3)
		var ways := [crank.global_basis * was[0].inverse(), rim.global_basis * was[1].inverse()].map(func(by: Basis) -> Vector3:
			return by.get_rotation_quaternion().get_axis() * by.get_rotation_quaternion().get_angle())
		_expect(ways[0].length() > 0.2 and ways[0].distance_to(ways[1]) < 0.12, "the same way round, and as fast (%s, %s)" % ways)
		_put({found[0]: found[1], wheel: {"id": BIG, "turn": 1 - side}})
		_expect(_speeds().size() == 1, "one across its shaft does not")
		_put({found[0]: found[1], wheel + Vector3i.UP: {"id": BIG, "turn": side}})
		_expect(_speeds().size() == 1, "nor one that is a block higher")
		var still: Dictionary = found[1].duplicate()
		still.erase("runs")
		_put({found[0]: still, wheel: {"id": BIG, "turn": side}})
		_expect(_speeds().is_empty(), "with the engine stopped nothing turns")

## Engine, big wheel; a belt to a small one, a big one beside that, a belt to another small one.
func _chain() -> Dictionary:
	var found := _engine(1)                              # faces west: its shaft goes east
	var a: Vector3i = found[2]
	var b := a + Vector3i(0, 0, 4)
	var c := b + Vector3i(1, 0, 0)
	var d := c + Vector3i(0, 0, 4)
	return {"objects": {found[0]: found[1], a: {"id": BIG, "turn": 0, "belt": b}, b: {"id": SMALL, "turn": 2, "belt": a},
		c: {"id": BIG, "turn": 0, "belt": d}, d: {"id": SMALL, "turn": 0, "belt": c}}, "at": [found[0], a, b, c, d]}

func _check_rates() -> void:
	var chain := _chain()
	_put(chain["objects"])
	var speeds := _speeds()
	var its: Array = chain["at"].map(func(at: Vector3i) -> float: return absf(speeds.get(at, 0.0)))
	_expect(_near(its[0], 75.0) and _near(its[1], 75.0) and _near(its[2], 150.0) and _near(its[3], 150.0) and _near(its[4], 300.0),
		"each belt from big to small doubles it, and the fastest is at 300 (%s)" % [its])
	_world.remove_belt("off", chain["at"][4])
	speeds = _speeds()
	_expect(speeds.size() == 4 and _near(absf(speeds[chain["at"][2]]), 200.0), "without the last belt, the rest at the engine's own speed")
	_world.history.undo()
	_expect(_speeds().size() == 5, "undone")
	# a second engine at the other end of a shaft, facing the first: they drive one line, one of them backward
	var found := _engine(1)
	var far := _engine(3)
	var wheel: Vector3i = found[2]
	var other: Vector3i = far[0] + (wheel + Vector3i.RIGHT - far[2])
	_put({found[0]: found[1], wheel: {"id": BIG, "turn": 0}, wheel + Vector3i.RIGHT: {"id": SMALL, "turn": 0}, other + Vector3i.ZERO: far[1]})
	speeds = _speeds()
	_expect(speeds.size() == 4 and _near(speeds[found[0]], speeds[other]), "two engines on one shaft turn it one way")

func _check_jams() -> void:
	var found := _engine(1)
	var a: Vector3i = found[2]
	var objects := {found[0]: found[1], a: {"id": BIG, "turn": 0}, a + Vector3i(1, 0, 0): {"id": SMALL, "turn": 0},
		a + Vector3i(0, 0, 4): {"id": SMALL, "turn": 0}, a + Vector3i(1, 0, 4): {"id": BIG, "turn": 0}}
	_put(objects)
	_world.add_belt("one", a, a + Vector3i(0, 0, 4))
	_expect(_world.belt_trouble(a + Vector3i(1, 0, 0), a + Vector3i(1, 0, 4)).contains("jam"), "a second belt at another speed is refused: %s" %
		_world.belt_trouble(a + Vector3i(1, 0, 0), a + Vector3i(1, 0, 4)))
	_world.add_belt("anyway", a + Vector3i(1, 0, 0), a + Vector3i(1, 0, 4))
	_expect(_speeds().size() == 5 and _speeds().values().all(func(rpm: float) -> bool: return rpm == 0.0), "if it comes about, all of it stands still")
	objects[a + Vector3i(1, 0, 0)] = {"id": BIG, "turn": 0}
	objects[a + Vector3i(1, 0, 4)] = {"id": SMALL, "turn": 0}
	_put(objects)
	_world.add_belt("one", a, a + Vector3i(0, 0, 4))
	_expect(_world.belt_trouble(a + Vector3i(1, 0, 0), a + Vector3i(1, 0, 4)) == "", "one at the same speed is fine")

## The editor's driveshafts, and a giant engine as it is, on them.
func _check_shafts() -> void:
	const GIANT := "engine-i6-600-pushrod-water-duty-injection-feet"
	var facts := ObjectRegistry.facts(GIANT)
	_expect(facts["engine"]["size"] == "giant" and ObjectRegistry.size_of(GIANT) == Vector3i(3, 6, 8), "the giant engine, 3 wide, 6 tall, 8 deep (%s)" % ObjectRegistry.size_of(GIANT))
	for turn in 4:
		var engine := {"id": GIANT, "turn": turn, "runs": true}
		var at := Vector3i(0, 1, 0)
		var end: Array = PowerLines.ends_of(at, engine)[0]
		_expect(_near(end[0].y, 3.5), "facing %s: its shaft is 3.5 up on a base of one block" % ObjectRegistry.FACES[turn])
		var on := Vector3i(end[1].round())
		var side: int = 1 if turn % 2 == 0 else 0
		var cell := Orientations.cell_at(end[0] + end[1] * 0.3)
		var all := {at: engine}
		for id: String in PowerLines.SHAFTS:
			all[cell] = {"id": id, "turn": side}
			cell += on
		all[cell] = {"id": BIG, "turn": side + 2}
		_put(all)
		_expect(_speeds().size() == 5, "it turns the three driveshafts on its shaft, and a wheel on the last")
	await _ticks(2)
	_expect(_objects._wheels.size() == 4, "all four are turned")
	var ways := {}
	for wheel: Array in _objects._wheels:
		var was: Basis = wheel[0].global_basis
		wheel[0].rotate_x(signf(wheel[1]) * 0.1)
		ways[((wheel[0].global_basis * was.inverse()).get_rotation_quaternion().get_axis()).round()] = true
		_expect(wheel[0].name == "Turn" and wheel[0].get_parent().find_children("*", "StaticBody3D", false, false).size() == 1, "by the editor's piece, and its body stands still")
	_expect(ways.size() == 1, "one way round, also the one that faces the other way")
	var lone := Vector3i(9, 0, 9)
	_put({lone: {"id": "driveshaft", "turn": 0}, lone + Vector3i.RIGHT: {"id": "driveshaft", "turn": 1}})
	_expect(PowerLines.line_from(lone, _world.objects[lone], _world.object_in)["rates"].size() == 1, "two that cross do not join")
	# the generator's wheel turns too
	var found := _engine(1)
	var wheel: Vector3i = found[2]
	var far := wheel + Vector3i(0, 0, 4)
	_put({found[0]: found[1], wheel: {"id": BIG, "turn": 0, "belt": far}, far: {"id": GENERATOR, "turn": 2, "belt": wheel}})
	await _ticks(2)
	_expect(_objects._wheels.size() == 2, "a generator's wheel turns by its belt")

## Around corners: an engine, a gearbox, a shaft from each of its sides, and a square of them back to where it began.
func _check_gearbox() -> void:
	var found := _engine(1)
	var box: Vector3i = found[2]
	for turn in 4:
		_put({found[0]: found[1], box: {"id": "gearbox", "turn": turn}, box + Vector3i.RIGHT: {"id": "driveshaft", "turn": 0},
			box + Vector3i.BACK: {"id": "driveshaft", "turn": 1}, box + Vector3i.FORWARD: {"id": "driveshaft", "turn": 3}, box + Vector3i.UP: {"id": "driveshaft", "turn": 0}})
		_expect(_speeds().size() == 5, "turned %d, it drives a shaft on each side, and none over it" % turn)
		await _ticks(2)
		var ways := {}
		var moved := {}
		for at: Vector3i in [box, box + Vector3i.RIGHT, box + Vector3i.BACK, box + Vector3i.FORWARD]:
			for piece: String in ["Turn", "Turn 2"]:
				var node := _objects._nodes[at][2].find_child(piece, true, false) as Node3D
				if node:
					moved[[at, piece]] = [node, node.global_basis]
		await _ticks(3)
		for key: Array in moved:
			var by: Quaternion = (moved[key][0].global_basis * moved[key][1].inverse()).get_rotation_quaternion()
			ways[(by.get_axis() * by.get_angle()).snapped(Vector3.ONE * 0.05)] = true
		_expect(moved.size() == 5 and ways.size() == 2, "its two shafts turn as those they meet do (%s)" % [ways.keys()])
	var all := {found[0]: found[1]}
	for i in 5:
		for side: Array in [[Vector3i(i, 0, 0), 0], [Vector3i(i, 0, 4), 0], [Vector3i(0, 0, i), 1], [Vector3i(4, 0, i), 1]]:
			all[box + side[0]] = {"id": "driveshaft", "turn": side[1]} if i % 4 else {"id": "gearbox", "turn": 0}
	_put(all)
	_expect(_speeds().size() == 17 and not _speeds().values().has(0.0), "a square of shafts turns and does not jam")

## Where couplings are seen along z or x, in half blocks from the middle of `from`. Both halves of one are in one place.
func _seen(from: Vector3i, along: Vector3i) -> Array:
	var out := {}
	for at: Vector3i in _objects._nodes:
		for half: String in [ShaftRun.LEFT, ShaftRun.RIGHT]:
			var node := _objects._nodes[at][2].find_child(half, true, false) as Node3D
			if node and node.is_visible_in_tree():
				var box := node.global_transform * (node as MeshInstance3D).get_aabb() if node is MeshInstance3D else AABB(node.global_position, Vector3.ZERO)
				for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
					box = mesh.global_transform * mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mesh.global_transform * mesh.get_aabb())
				var place := (box.get_center() - Vector3(from) - Vector3.UP * 0.5).dot(Vector3(along))
				out.get_or_add(roundi(place * 2.0), []).append(half)
	var places := out.keys()
	places.sort()
	return places

## As few couplings as there can be, whichever way round each shaft was put, and at once when a run changes.
func _check_couplings() -> void:
	var from := Vector3i(3, 2, 3)
	for side in 2:
		var on := Vector3i(1, 0, 0) if side == 0 else Vector3i(0, 0, 1)
		for about in 2:
			var all := {from - on: {"id": "driveshaft-bearing", "turn": side}, from + on * 10: {"id": BIG, "turn": side}}
			for i in 10:
				all[from + on * i] = {"id": "driveshaft", "turn": side + 2 * (i % 2 if about else 0)}
			_put(all)
			await _ticks(2)
			_expect(_seen(from, on) == [3, 9, 15], "10 shafts in a line have 3 couplings, 2, 3, 3 and 2 apart, and none at a bearing or a wheel (%s)" % [_seen(from, on)])
		_world.remove_object("cut", from + on * 7)
		await _ticks(2)
		_expect(_seen(from, on) == [3, 9], "with one taken out, 7 have 2, and the 2 past it none (%s)" % [_seen(from, on)])
		_world.history.undo()
		await _ticks(2)
		_expect(_seen(from, on) == [3, 9, 15], "undone, as before")
		var few := {from + on * 5: {"id": "gearbox", "turn": 0}}
		for i in 5:
			few[from + on * i] = {"id": "driveshaft", "turn": side}
		_put(few)
		await _ticks(2)
		_expect(_seen(from, on) == [4, 9], "5 have theirs in the middle block, and one where a gearbox is bolted on (%s)" % [_seen(from, on)])
		Cutaway.cut(1.0, 1.0, 1e6, false, Vector3.ZERO, 0.0)
		_expect(_seen(from, on) == [], "cut away from above, none of it is seen")
		Cutaway.none()
		_expect(_seen(from, on) == [4, 9], "and then the same as before (%s)" % [_seen(from, on)])
	var found := _engine(1)
	_put({found[0]: found[1], found[2]: {"id": "driveshaft", "turn": 0}})
	await _ticks(2)
	_expect(_seen(found[2], Vector3i.RIGHT) == [-1], "and one where an engine is (%s)" % [_seen(found[2], Vector3i.RIGHT)])
	var many := {}
	for i in 700:
		many[Vector3i(i % 35, 0, i / 35)] = {"id": "driveshaft", "turn": 0}
	var t := Time.get_ticks_usec()
	PowerLines.couplings(many, func(at: Vector3i) -> Array: return [at, many[at]] if many.has(at) else [])
	print("  (700 shafts worked out in %.1f ms)" % ((Time.get_ticks_usec() - t) / 1000.0))

## The machines at the homes: each turns as fast as the wheel over it, what it drives too, and the pump's rod stays on its pin.
func _check_machines() -> void:
	for turn in 4:
		var found := _engine((turn + 1) % 4)             # its shaft goes front to back, a wheel's across
		var over: Vector3i = found[2] + Vector3i.UP * 3
		for id: String in ["belt-washer", "belt-pump", "belt-grindstone"]:
			# its wheel is in its back block, which is to be right under the other wheel
			var at: Vector3i = found[2]
			for cell in ObjectRegistry.cells_of(Vector3i.ZERO, {"id": id, "turn": turn}):
				if (Belts.middle_of(Vector3i.ZERO, {"id": id, "turn": turn}) - Vector3(cell)).length() < 0.6:
					at = over + Vector3i.DOWN * 3 - cell
			var wheel := {"id": BIG, "turn": turn}
			var machine := {"id": id, "turn": turn}
			_expect(Belts.trouble(over, wheel, at, machine, func(_cell: Vector3i) -> Vector3i: return Vector3i.ZERO,
				func(_cell: Vector3i) -> Array: return []) == "", "%s, turned %d, takes a belt" % [id, turn])
			_put({at: Belts.with(machine, over), over: Belts.with(wheel, at)})
			await _ticks(2)
			_expect(_speeds().is_empty(), "and stands still with no engine")
			var one: Node3D = _objects._nodes[at][2]
			var turns := one.find_child("Turn", true, false) as Node3D
			var drives := one.find_child("Turn 2", true, false) as Node3D
			var rod := one.find_child("Stroke", true, false) as Node3D
			_expect(turns != null and drives != null and (rod != null) == (id == "belt-pump"), "it has its pieces")
			_put({at: Belts.with(machine, over), over: Belts.with(wheel, at), found[0] + Vector3i.UP * 3: found[1]})
			await _ticks(2)
			var speed: float = _speeds().get(at, 0.0)
			_expect(_near(absf(speed), 100.0) and _near(speed, _speeds().get(over, 0.0)), "%s turns as its wheel does, %.1f rpm" % [id, speed])
			var before := [turns.rotation.x, drives.rotation.x]
			var low := INF
			var high := -INF
			var off := 0.0
			for i in 40:
				await _ticks(1)
				if rod:
					var pin := drives.transform * Vector3(0.0, 0.0, -4.0 / 24.0)
					off = maxf(off, absf(pin.y - rod.position.y))
					low = minf(low, rod.position.y)
					high = maxf(high, rod.position.y)
			_expect(not is_equal_approx(turns.rotation.x, before[0]) and not is_equal_approx(drives.rotation.x, before[1]), "its wheel and what it drives are seen to turn")
			if rod:
				_expect(off < 0.001 and high - low > 0.32, "the rod follows its pin, %.2f m up and down (off by %.4f)" % [high - low, off])

func _check_drawn() -> void:
	var chain := _chain()
	_put(chain["objects"])
	await _ticks(2)
	_expect(_objects._wheels.size() == 4 and _objects._moving_belts.size() == 2, "four wheels and two belts move")
	var key: Array = _objects._belts.keys().filter(func(one: Array) -> bool: return chain["at"][1] in [one[0], one[3]])[0]
	var belt: MeshInstance3D = _objects._belts[key]
	var its: Array = _objects._moving_belts.filter(func(one: Array) -> bool: return one[0] == belt)[0]
	var clasp: Node3D = belt.get_child(0)
	var was := clasp.position
	var rim: Node3D = _objects._wheels[0][0]
	var body: Node3D = _objects._nodes[chain["at"][1]][2].find_children("*", "StaticBody3D", true, false)[0]
	_expect(not rim.is_ancestor_of(body), "what one bumps into does not turn")
	await _ticks(1)
	# on top of its wheel, or anywhere: the clasp goes the way the wheel's rim does there
	var axle := Belts.axle_of(_world.objects[chain["at"][1]])
	var at: Vector3i = chain["at"][1]
	var spin := axle * signf(_objects._speeds[at])
	var middle := (Belts.middle_of(at, _world.objects[at]) + Belts.middle_of(chain["at"][2], _world.objects[chain["at"][2]])) / 2.0
	var out := belt.position + was - middle
	_expect((clasp.position - was).dot(spin.cross(out)) > 0.0, "the belt goes round as its wheels do")
	var radius: float = Belts.WHEELS[BIG]["radius"]
	_expect(_near(absf(its[1]), absf(_objects._speeds[at]) * TAU / 60.0 * radius), "as fast as the rim of its wheel")
	var fast: float = absf(_objects._speeds[chain["at"][2]]) * Belts.WHEELS[SMALL]["radius"]
	_expect(_near(fast, absf(_objects._speeds[at]) * radius), "and of the other one")
	_world.remove_object("gone", chain["at"][1])
	var left: Node3D = _objects._nodes[chain["at"][2]][2].find_child("Turn", true, false)
	var turned := left.rotation.x
	await _ticks(3)
	_expect(_objects._wheels.is_empty() and left.rotation.x == turned, "with the first wheel gone the rest stands still")
	var engine: AnimationPlayer = _objects._nodes[chain["at"][0]][2].find_children("*", "AnimationPlayer", true, false)[0]
	_expect(engine.is_playing() and _near(absf(engine.speed_scale), 1.0), "and the engine runs on by itself")
	_world.history.undo()
	await _ticks(2)
	_expect(_objects._wheels.size() == 4, "undone, it turns again")
	# an engine that does not run, turned over by one that does, stops with it
	var found := _engine(1)
	var far := _engine(3)
	var wheel: Vector3i = found[2]
	var other: Vector3i = far[0] + (wheel - far[2])
	far[1].erase("runs")
	_put({found[0]: found[1], wheel: {"id": BIG, "turn": 0}, other: far[1]})
	await _ticks(2)
	engine = _objects._nodes[other][2].find_children("*", "AnimationPlayer", true, false)[0]
	_expect(engine.is_playing(), "a stopped engine on a turning shaft is turned over")
	_world.remove_object("gone", wheel)
	await _ticks(2)
	_expect(not engine.is_playing(), "and stops when the shaft is gone")

func _check_claude() -> void:
	var chain := _chain()
	_put(chain["objects"])
	var d: Vector3i = chain["at"][4]
	var read: Dictionary = await _link.answer_to("read_blocks", {"from": [float(d.x), float(d.y), float(d.z)], "to": [float(d.x), float(d.y), float(d.z)]})
	_expect(read["text"].contains(", turns"), "read_blocks says what turns")
	_put({d: {"id": BIG, "turn": 0}})
	read = await _link.answer_to("read_blocks", {"from": [float(d.x), float(d.y), float(d.z)], "to": [float(d.x), float(d.y), float(d.z)]})
	_expect(not read["text"].contains("turns"), "and not of one that stands still")

## E starts and stops an engine, and what it turns.
func _check_e(main: Node) -> void:
	var interact: Interact = main.get_node("Interact")
	var player: CharacterBody3D = main.get_node("Player")
	var chain := _chain()
	var at: Vector3i = chain["at"][0]
	chain["objects"][at].erase("runs")
	_put(chain["objects"])
	var cells := {}
	for cell in ObjectRegistry.cells_of(at, chain["objects"][at]):
		if cell.y == at.y:
			cells[cell + Vector3i.DOWN] = Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("concrete"), 0)
	_world.edit("base", cells)
	player._put_feet(Vector3(at) + Vector3(0.0, -0.98, -1.2))
	player.reset_physics_interpolation()
	for i in 5:
		await physics_frame
	await process_frame
	_expect(interact.target() == at and interact._text.text == "E   Start the engine", "beside an engine on its base the note says E starts it (%s, %s)" % [interact.target(), interact._text.text])
	var node: Node3D = _objects._nodes[at][2]
	var engine: AnimationPlayer = node.find_children("*", "AnimationPlayer", true, false)[0]
	await _press_e()
	_expect(_world.objects[at].get("runs") == true and engine.is_playing() and _objects._wheels.size() == 4, "E starts it, and its line turns")
	_expect(interact._text.text == "E   Stop the engine", "then E stops it")
	var crank: Node3D = node.find_child("Crank", true, false)
	await _press_e()
	var was := crank.transform
	await _ticks(3)
	_expect(not _world.objects[at].has("runs") and _objects._wheels.is_empty() and crank.transform == was, "all of it stands still")
	_expect(_objects._nodes[at][2] == node, "and it is the same engine, stopped where it was")
	await _press_e()
	_world.save_map("user://power_lines_test.vxel")
	_world.load_map("user://power_lines_test.vxel")
	await _ticks(2)
	_expect(_objects._wheels.size() == 4, "a map saved with it running opens so")
	DirAccess.remove_absolute("user://power_lines_test.vxel")

func _press_e() -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_E
		key.pressed = pressed
		Input.parse_input_event(key)
		await _ticks(3)

## Two shafts of 20 wheels, and 20 belts between them.
func _check_cost() -> void:
	var found := _engine(1)
	var all := {found[0]: found[1]}
	for i in 20:
		all[found[2] + Vector3i(i, 0, 0)] = {"id": BIG, "turn": 0, "belt": found[2] + Vector3i(i, 0, 3)}
		all[found[2] + Vector3i(i, 0, 3)] = {"id": BIG, "turn": 0, "belt": found[2] + Vector3i(i, 0, 0)}
	_put(all)
	var t := Time.get_ticks_usec()
	var turns := _speeds().size()
	print("  (%d things worked out in %.2f ms" % [turns, (Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	for i in 100:
		_objects._process(0.016)
	print("   %d wheels and %d belts: %.3f ms a frame)" % [_objects._wheels.size(), _objects._moving_belts.size(), (Time.get_ticks_usec() - t) / 100000.0])
	_expect(turns == 41, "20 belts between two shafts at one speed all turn")
