extends SceneTree
## Belts between wheels (addons/voxel_engine/belts.gd): which can be joined, in Build mode and by
## Claude, undone, saved and drawn. Headless:
##   godot --headless --fixed-fps 60 --path . --script tools/belts_test.gd
## Wheels the editor has not exported yet are made up here, of the sizes it was told.

const FILE := "user://belts_test.vxel"
const SMALL := "belt-wheel-small"
const BIG := "belt-wheel-big"
const GENERATOR := "belt-generator"
var _failed := 0
var _world: Node
var _player: CharacterBody3D
var _editor: Node
var _link: MapLink
var _drawn: PlacedObjects

func _init() -> void:
	_run.call_deferred()

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

static func make_up_wheels() -> void:
	for id: String in Belts.WHEELS:
		if ObjectRegistry.has(id):
			continue
		print("  (made up: %s)" % id)
		var one := Node3D.new()
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color(0.5, 0.33, 0.24)
		var put := func(mesh: PrimitiveMesh, at: Vector3, lying: bool) -> void:
			var piece := MeshInstance3D.new()
			mesh.material = steel
			piece.mesh = mesh
			piece.position = at
			if lying:
				piece.rotation.z = PI / 2.0
			one.add_child(piece)
			piece.owner = one
		var middle: Vector3 = Belts.WHEELS[id]["middle"]
		for part: Array in [[0.0, 6.0, 0.0], [-3.5, 1.0, Belts.RIM], [3.5, 1.0, Belts.RIM]]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = Belts.WHEELS[id]["radius"] + part[2]
			wheel.bottom_radius = wheel.top_radius
			wheel.height = part[1] * Belts.UNIT
			wheel.radial_segments = 16
			put.call(wheel, middle + Vector3(part[0] * Belts.UNIT, 0, 0), true)
		var box := BoxMesh.new()
		box.size = Vector3(0.75, 0.83, 0.9) if id == GENERATOR else Vector3(1.0, 0.25, 0.25)
		put.call(box, Vector3(0, 0.42, -0.53) if id == GENERATOR else middle, false)
		var scene := PackedScene.new()
		scene.pack(one)
		one.free()
		ObjectRegistry._scenes[id] = scene
		ObjectRegistry._facts[id] = {"name": id.capitalize(), "size": {"across": 1, "tall": 1, "deep": 2 if id == GENERATOR else 1}}
		ObjectRegistry._names.append(id)

func _run() -> void:
	make_up_wheels()
	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	main.get_node("Townsfolk").count = 0
	root.add_child(main)
	_world = main.get_node("VoxelWorld")
	_player = main.get_node("Player")
	_editor = main.get_node("BlockEditor")
	_link = main.get_node("MapLink")
	for one in main.find_children("*", "", true, false):
		if one is PlacedObjects:
			_drawn = one
	_world.new_map(24)
	await _ticks(5)
	_check_sizes()
	_check_rules()
	_check_shape()
	await _check_undo()
	_check_file()
	await _check_build(main)
	await _check_claude()
	print("belts: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

## The exported wheels have to be where and as large as WHEELS says: the belt lies on that.
func _check_sizes() -> void:
	for id: String in Belts.WHEELS:
		var one := ObjectRegistry.make(id)
		var middle: Vector3 = Belts.WHEELS[id]["middle"]
		var widest := 0.0                                # of what is in the belt's way around, near the wheel
		for found: Array in ObjectRegistry.meshes(one):
			for point: Vector3 in found[0].mesh.get_faces():
				var at: Vector3 = found[1] * point - middle
				if absf(at.x) < 4.1 * Belts.UNIT and Vector2(at.y, at.z).length() < Belts.WHEELS[id]["radius"] + 0.06:
					widest = maxf(widest, Vector2(at.y, at.z).length())
		one.free()
		_expect(absf(widest - Belts.WHEELS[id]["radius"] - Belts.RIM) < 0.012, "%s is as large as the belt takes it to be (rim %.3f)" % [id, widest])

func _put(objects: Dictionary) -> void:
	_world.edit("put", {}, objects)

func _clear() -> void:
	var none := {}
	for at: Vector3i in _world.objects:
		none[at] = {}
	_world.edit("clear", {}, none)

func _wheel(id: String, turn := 2) -> Dictionary:
	return {"id": id, "turn": turn}

func _stone() -> Vector3i:
	return Vector3i(ShapeRegistry.get_id("cube"), MaterialRegistry.get_id("stone"), 0)

func _check_rules() -> void:
	var a := Vector3i(0, 4, 0)
	var why := func(other: Vector3i, object: Dictionary) -> String:
		_clear()
		_put({a: _wheel(BIG), other: object})
		return _world.belt_trouble(a, other)
	_expect(why.call(Vector3i(0, 1, 3), _wheel(SMALL)) == "", "a big wheel and a small one, at a slant")
	_expect(why.call(Vector3i(0, 4, 1), _wheel(BIG)) == "", "two big ones side by side")
	_expect(why.call(Vector3i(0, 4, 8), _wheel(SMALL)) == "", "8 blocks")
	_expect(why.call(Vector3i(0, 4, 9), _wheel(SMALL)).begins_with("too far: 9 blocks"), "not 9")
	_expect(why.call(Vector3i(1, 1, 3), _wheel(SMALL)) == "not lined up: 1 block to the side", "not one that is to the side")
	_expect(why.call(Vector3i(0, 1, 3), _wheel(SMALL, 1)) == "the wheels face different ways", "nor one that faces another way")
	_expect(why.call(Vector3i(0, 1, 3), _wheel(SMALL, 0)) == "", "one that faces the opposite way will do")
	_expect(why.call(Vector3i(0, 0, 3), _wheel(GENERATOR)) == "", "a generator with its back to it")
	_expect(why.call(Vector3i(0, 0, 3), _wheel(GENERATOR, 0)) == "the belt generator is in the way", "not through the generator itself (%s)" % why.call(Vector3i(0, 0, 3), _wheel(GENERATOR, 0)))
	_expect(why.call(Vector3i(0, 4, 4), _wheel(SMALL)) == "", "level")
	_put({Vector3i(0, 4, 2): _wheel(BIG)})
	_expect(_world.belt_trouble(a, Vector3i(0, 4, 4)).ends_with("is in the way"), "not through a wheel between")
	_clear()
	_put({a: _wheel(BIG), Vector3i(0, 4, 4): _wheel(SMALL)})
	_world.edit("stone", {Vector3i(0, 4, 2): _stone()})
	_expect(_world.belt_trouble(a, Vector3i(0, 4, 4)) == "a block is in the way, at 0, 4, 2", "not through a block")
	_world.edit("post", {Vector3i(0, 4, 2): Vector3i(ShapeRegistry.get_id("post"), _stone().y, 8)})
	_expect(_world.belt_trouble(a, Vector3i(0, 4, 4)) == "", "but around a shaft, between its two sides")
	_world.edit("air", {Vector3i(0, 4, 2): Vector3i.ZERO})
	_clear()

func _check_shape() -> void:
	var from := Vector3(0, 4.5, 0)
	var to := Vector3(0, 1.5, 3)
	var around := Belts.loop(from, 0.4, to, 0.2, Vector3.RIGHT)
	var points: PackedVector3Array = around["points"]
	var right := true
	for i in points.size():
		var mid := (points[i] + points[(i + 1) % points.size()]) / 2.0
		for wheel: Array in [[from, 0.4], [to, 0.2]]:
			right = right and points[i].distance_to(wheel[0]) >= wheel[1] and mid.distance_to(wheel[0]) >= wheel[1] - 0.001
	_expect(right, "the belt goes around both wheels, and through neither")
	var last: int = around["last_of_first"]
	for side: Array in [[last, last + 1], [points.size() - 1, 0]]:
		var way := (points[side[1]] - points[side[0]]).normalized()
		_expect(absf(way.dot(around["out"][side[0]])) < 0.001 and absf(way.dot(around["out"][side[1]])) < 0.001, "a side leaves both wheels smoothly")
	var belt := Belts.make(Vector3i(0, 4, 0), _wheel(BIG), Vector3i(0, 1, 3), _wheel(SMALL))
	var faces := belt.mesh.get_faces()
	var volume := 0.0                                  # as a closed body's: clockwise fronts make it negative
	for i in range(0, faces.size(), 3):
		volume -= faces[i].dot(faces[i + 1].cross(faces[i + 2])) / 6.0
	var long := 0.0
	for i in points.size():
		long += points[i].distance_to(points[(i + 1) % points.size()])
	var wanted := long * Belts.THICK * Belts.HALF_WIDE * 2.0
	_expect(volume > wanted * 0.85 and volume < wanted * 1.2, "its faces all look outward (%.4f, %.4f)" % [volume, wanted])
	belt.free()

func _count() -> int:
	return _drawn._belts.size()

func _check_undo() -> void:
	var a := Vector3i(0, 4, 0)
	var b := Vector3i(0, 1, 3)
	_put({a: _wheel(BIG), b: _wheel(SMALL)})
	_world.add_belt("belt", a, b)
	_expect(_world.objects[a]["belt"] == b and _world.objects[b]["belt"] == a and _count() == 1, "joined, and drawn once")
	_expect(_world.belt_trouble(a, b) == "it has a belt already", "one belt to a wheel")
	_world.history.undo()
	_expect(not _world.objects[a].has("belt") and _count() == 0, "undone")
	_world.history.redo()
	_world.remove_object("gone", b)
	_expect(not _world.objects[a].has("belt") and _count() == 0, "the belt goes with a wheel")
	_world.history.undo()
	_expect(_world.objects[a].get("belt") == b and _world.objects[b].get("belt") == a and _count() == 1, "and comes back with it")
	_world.edit("built over", {a: _stone()})
	_expect(not _world.objects[b].has("belt") and _count() == 0, "or when a block is put where a wheel is")
	_world.history.undo()
	_world.remove_belt("off", b)
	_expect(_world.objects.size() == 2 and not _world.objects[a].has("belt") and _count() == 0, "taken off, and the wheels stay")
	_world.history.undo()
	await _ticks(1)

func _check_file() -> void:
	var was: Dictionary = _world.objects.duplicate(true)
	_expect(_world.save_map(FILE), "saved")
	_world.new_map(24)
	_expect(_count() == 0, "a new map has none")
	_expect(_world.load_map(FILE) == OK and _world.objects == was and _count() == 1, "opened again with its belt")
	var in_file := VoxelSave.as_in_the_game_file({"shape_palette": [], "objects": was})
	_expect(in_file["objects"][Vector3i(0, 4, 0)] == {"id": "belt_wheel_big", "turn": 2, "belt": Vector3i(0, 1, 3)}, "and so in the shared game file")
	var half := {Vector3i(0, 4, 0): was[Vector3i(0, 4, 0)]}
	_expect(not VoxelSave._objects_in(half)[Vector3i(0, 4, 0)].has("belt"), "half a belt in a file is left out")
	DirAccess.remove_absolute(FILE)
	_clear()

func _aim(from: Vector3, to: Vector3) -> void:
	_player.set_physics_process(false)
	_player.set_process(false)
	(_player.get_node("FPSCamera") as Camera3D).look_at_from_position(from, to)
	await _ticks(2)

func _check_build(main: Node) -> void:
	var a := Vector3i(0, 4, 0)
	var b := Vector3i(0, 1, 3)
	var c := Vector3i(1, 1, 3)
	_put({a: _wheel(BIG), b: _wheel(SMALL), c: _wheel(SMALL)})
	_player.global_position = Vector3(20, 1, 20)
	main.get_node("ModeManager").set_mode(1)
	await _aim(Vector3(-4, 4.5, 0.1), Vector3(0, 4.5, 0))
	_editor._belt_key()
	_expect(_editor._belt_from == a and _editor._belt_to.keys() == [b], "B on a wheel shows the one it can go to")
	await _aim(Vector3(5, 1.5, 3.1), Vector3(1, 1.5, 3))
	await process_frame
	_expect(_editor.belt_said() == "Belt: not lined up: 1 block to the side", "pointing at another says why not (%s)" % _editor.belt_said())
	_editor._join_belt()
	_expect(_editor._belt_from == a and not _world.objects[a].has("belt"), "and a click there does nothing")
	await _aim(Vector3(-4, 1.5, 3.1), Vector3(0, 1.5, 3))
	_editor._join_belt()
	_expect(_world.objects[a].get("belt") == b and _editor._belt_from == null and _editor._belt_hints == null, "a click on the one it can go to joins them")
	_editor._belt_key()
	_expect(not _world.objects[a].has("belt") and _editor.belt_said() == "Belt removed", "B on a wheel with a belt takes it off")
	_editor._belt_key()
	_expect(_editor._belt_from == b, "and again starts one from there")
	_editor.select_object("telephone")
	_expect(_editor._belt_from == null and _editor.belt_said() == "", "picking something to place stops it")
	await _aim(Vector3(8, 4, 8), Vector3(8, 0, 9))
	_editor._belt_key()
	_expect(_editor._belt_from == null and _editor.belt_said().contains("point at"), "B elsewhere says what to do")
	# the key and the buttons themselves; headless there is no mouse to capture, so as with a free one
	_editor.aim_from_center = false
	_editor._say_belt("")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_B
	key.pressed = true
	_editor._unhandled_input(key)
	_expect(_editor.belt_said() != "", "the B key is heard")
	_editor._start_belt(a)
	var before: Dictionary = _world.objects
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_editor._unhandled_input(click)
	_expect(_editor._belt_from == a and _world.objects == before, "a click beside them places nothing meanwhile")
	click.button_index = MOUSE_BUTTON_RIGHT
	_editor._unhandled_input(click)
	_expect(_editor._belt_from == null, "a right click stops it")
	main.get_node("ModeManager").set_mode(0)
	_clear()

func _ask(steps: Array) -> Dictionary:
	return await _link.answer_to("edit_map", JSON.parse_string(JSON.stringify({"name": "Test", "steps": steps})))

func _check_claude() -> void:
	var made := await _ask([
		{"do": "object", "object": BIG, "at": [0, 3, 0], "faces": "south"},
		{"do": "object", "object": GENERATOR, "at": [0, 0, 3], "faces": "south"},
		{"do": "belt", "between": [[0, 3, 0], [0, 0, 3]]},
		{"do": "copy", "from": [0, 0, 0], "to": [0, 3, 5], "to_corner": [10, 0, 0], "turn": 1}])
	_expect(made["ok"] and _world.objects.size() == 4 and _count() == 2, "wheels, a belt and a turned copy in one edit (%s)" % made["text"])
	var whole := true
	for at: Vector3i in _world.objects:
		var other: Variant = _world.objects[at].get("belt")
		whole = whole and other != null and Belts.trouble(at, Belts.without(_world.objects[at]), other, Belts.without(_world.objects[other]),
			func(_cell: Vector3i) -> Vector3i: return Vector3i.ZERO, func(_cell: Vector3i) -> Array: return []) == ""
	_expect(whole, "the copy's belt is as right as the first")
	var off := await _ask([{"do": "belt", "remove": [0, 3, 0]}])
	_expect(off["ok"] and _count() == 1, "Claude takes one off (%s)" % off["text"])
	var on := await _ask([{"do": "belt", "between": [[0, 3, 0], [0, 0, 3]]}])
	_expect(on["ok"] and _count() == 2, "and puts one on wheels that were there (%s)" % on["text"])
	var again := await _ask([{"do": "belt", "between": [[0, 3, 0], [0, 0, 3]]}])
	_expect(not again["ok"] and again["text"].contains("has a belt already"), "not two (%s)" % again["text"])
	var bare := await _ask([{"do": "belt", "between": [[5, 0, 5], [0, 0, 3]]}])
	_expect(not bare["ok"] and bare["text"].contains("needs a belt wheel"), "nor where there is no wheel")
	var short := await _ask([{"do": "belt"}])
	_expect(not short["ok"], "nor from nothing (%s)" % short["text"])
	var over := await _ask([{"do": "belt", "remove": [0, 3, 0]}, {"do": "belt", "between": [[0, 3, 0], [0, 0, 3]]},
		{"do": "cells", "at": [[0, 3, 0]], "material": "stone"}])
	_expect(over["ok"] and _world.objects.size() == 3 and _count() == 1, "a later step over a wheel takes its belt along")
	var read := await _link.answer_to("read_blocks", {"from": [10.0, 0.0, 0.0], "to": [15.0, 3.0, 0.0]})
	_expect(read["ok"] and read["text"].contains("belt to the one at"), "read_blocks tells of belts")
