extends SceneTree
## Engines built from their codes (ObjectRegistry.is_coded): stood on the map, run, put in things, saved, and
## built on another thread when a map opens. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/coded_engine_test.gd

const FILE := "user://coded_engine_test.vxel"
const SIX := "engine-i6-300-pushrod-water-duty-injection-feet"
const V8 := "engine-v8-100-dohc-water-spec-injection-bare"
const NONE := "engine-v7-100-dohc-water-spec-injection-bare"
const AT := Vector3i(4, 0, -6)
const JACK := Vector3i(-8, 0, -6)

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

func _ask(steps: Array) -> Dictionary:
	return await _link.answer_to("edit_map", JSON.parse_string(JSON.stringify({"name": "Test", "steps": steps})))

func _player_of(at: Vector3i) -> AnimationPlayer:
	return _objects._nodes[at][2].find_children("*", "AnimationPlayer", true, false)[0]

func _run() -> void:
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_objects = main.get_node("Objects")
	_link = main.get_node("MapLink")
	_world.new_map(48)
	await _ticks(5)
	_check_codes()
	await _check_steps()
	await _check_mounted()
	await _check_opening()
	print("coded engines: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _check_codes() -> void:
	var listed := ObjectRegistry.names().size()
	_expect(ObjectRegistry.has(SIX) and ObjectRegistry.size_of(SIX) == Vector3i(2, 3, 4) and ObjectRegistry.size_of(SIX, 1) == Vector3i(4, 3, 2),
		"a code is an object, of its size (%s, %s)" % [ObjectRegistry.label(SIX), ObjectRegistry.size_of(SIX)])
	_expect(not ObjectRegistry.has(NONE) and ObjectRegistry.facts(NONE).is_empty(), "one of no engine is none")
	var most := Vector3i.ZERO
	for kind: String in ["i8", "v12", "f12"]:
		for rest: String in ["air-standard-carburetor-feet", "water-duty-injection-feet", "air-duty-injection-bare"]:
			var its := ObjectShape.blocks_of(EngineShape.make_coded("engine-%s-%d-dohc-%s" % [kind, roundi(EngineShape.BORES.max() * 10.0), rest]))
			most = most.max(Vector3i(maxi(its[0], its[1]), its[2], maxi(its[0], its[1])))
	_expect(most == ObjectRegistry.CODED_MOST, "the largest there can be is as large as CODED_MOST (%s)" % most)
	_expect(ObjectRegistry.names().size() == listed and not SIX in ObjectRegistry.engines(), "no list has it")

func _check_steps() -> void:
	var at := [AT.x, AT.y, AT.z]
	var bad := await _ask([{"do": "object", "object": NONE, "at": at}])
	_expect(not bad["ok"] and bad["text"].contains("no such engine"), "Claude is told when there is none: %s" % bad["text"])
	bad = await _ask([{"do": "object", "object": "telephone", "at": at, "runs": true}])
	_expect(not bad["ok"], "a telephone does not run: %s" % bad["text"])
	var good := await _ask([{"do": "object", "object": SIX, "at": at, "faces": "east", "runs": true},
		{"do": "object", "object": SIX, "at": [AT.x, AT.y, AT.z + 4], "faces": "east"}])
	_expect(good["ok"] and _world.objects.size() == 2, "Claude's step stands two there: %s" % good["text"])
	await _ticks(3)
	var runs: Vector3i = _world.objects.keys().filter(func(one: Vector3i) -> bool: return _world.objects[one].get("runs", false))[0]
	var still: Vector3i = _world.objects.keys().filter(func(one: Vector3i) -> bool: return one != runs)[0]
	_expect(_player_of(runs).is_playing() and not _player_of(still).is_playing(), "the one that was to runs, the other does not")
	var crank: Node3D = _objects._nodes[runs][2].find_child("Crank", true, false)
	var was := crank.transform
	await _ticks(10)
	_expect(not crank.transform.is_equal_approx(was), "its crank turns")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(runs) + Vector3(1.5, 6, 0.5), Vector3(runs) + Vector3(1.5, 0, 0.5), PlacedObjects.LARGE)
	_expect(not _objects.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "there is something to bump into")
	var read: Dictionary = await _link.answer_to("read_blocks", {"from": [0.0, 0.0, -10.0], "to": [8.0, 3.0, 2.0]})
	_expect(read["text"].count(SIX) == 2 and read["text"].count(", runs") == 1, "read_blocks says what they are, and which runs")
	var copied := await _ask([{"do": "copy", "from": [runs.x, 0, runs.z], "to": [runs.x + 3, 2, runs.z + 1], "to_corner": [runs.x, 0, runs.z + 8]}])
	_expect(copied["ok"] and _world.objects.values().filter(func(one: Dictionary) -> bool: return one.get("runs", false)).size() == 2, "a copy of it runs too: %s" % copied["text"])
	_world.history.undo()
	_world.history.undo()
	_expect(_world.objects.is_empty(), "undone")

func _check_mounted() -> void:
	_world.edit("jack", {}, {JACK: {"id": "pump-jack", "turn": 0, "engines": {"Engine": V8}}})
	var tries := 0
	var by := Time.get_ticks_msec() + 20000           # by the clock: the other thread does not go faster when frames do
	while not _objects._nodes.has(JACK) and Time.get_ticks_msec() < by:
		tries += 1
		await process_frame
	_expect(EngineMount.engines_in(_objects._nodes[JACK][2]).size() == 1, "in the pump jack, built meanwhile (%d frames)" % tries)
	_expect(_player_of(JACK).is_playing(), "and it runs")
	_world.set_engine(JACK, "Engine", NONE)
	await _ticks(2)
	_expect(EngineMount.engines_in(_objects._nodes[JACK][2]).is_empty(), "one of no engine is an empty mount")
	_world.set_engine(JACK, "Engine", V8)

## A map with ten of them, and nothing of them built, as when the game starts.
func _check_opening() -> void:
	var codes: Array = [SIX]
	for layout: String in ["i1", "i4", "i8", "v4", "v8", "v10", "v12", "f4", "f6"]:
		codes.append("engine-%s-200-sohc-water-standard-injection-feet" % layout)
	var some := {}
	for i in codes.size():
		some[Vector3i(-20 + 4 * i, 0, 6)] = {"id": codes[i], "turn": 2, "runs": i % 2 == 0}
		if i % 2:
			some[Vector3i(-20 + 4 * i, 0, 6)].erase("runs")
	_world.edit("ten", {}, some)
	await _ticks(2)
	var was: Dictionary = _world.objects.duplicate(true)
	_world.save_map(FILE)
	_expect(VoxelSave.uses_of(VoxelSave.read(FILE))["objects"] == ["pump_jack"], "the editor is not asked for them")
	_world.new_map(48)
	await _ticks(3)
	for code: String in codes + [V8]:
		ObjectRegistry._scenes.erase(code)
		ObjectRegistry._facts.erase(code)
		PlacedObjects._collisions.erase(code)
	EngineShape._made.clear()
	_expect(_world.load_map(FILE) == OK and _world.objects == was, "a map of them saved and opened again")
	_expect(not ObjectRegistry._scenes.has(codes[9]), "with nothing waiting for them")
	var last := Vector3i(-20 + 4 * 9, 0, 6)
	_expect(_world.is_building() and not _world.has_room(last + Vector3i.UP, {"id": "telephone", "turn": 0}), "there is no room where one is still being built")
	_expect(ObjectRegistry._scenes.has(codes[9]) and not ObjectRegistry._scenes.has(codes[4]), "which has that one there at once, and not those farther off")
	var frames := 0
	var worst := 0
	var begun := Time.get_ticks_msec()
	while _world._waits and frames < 20000:
		var t := Time.get_ticks_usec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_usec() - t)
		frames += 1
	_expect(not _world._waits and _objects._nodes.size() == 11, "all there after %d ms, %d frames, the longest %d ms" % [Time.get_ticks_msec() - begun, frames, worst / 1000])
	_expect(frames > 3, "and the game went on meanwhile")
	_expect(_world.object_at(Vector3i(-20, 1, 7)) == Vector3i(-20, 0, 6), "in all their cells")
	DirAccess.remove_absolute(FILE)
