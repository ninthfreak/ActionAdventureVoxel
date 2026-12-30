extends SceneTree
## The caves of File > New (addons/voxel_engine/cave_maker.gd), over 158 maps. Headless; each kind
## of map can be checked by itself, by its number after -- (0 to 4), at the same time as others:
##   godot --headless --path . --script tools/cave_test.gd [-- 0]

var _failed := 0

## A world that is not drawn: only its blocks.
class Undrawn extends "res://addons/voxel_engine/voxel_world.gd":
	func rebuild_all() -> void:
		pass

func _init() -> void:
	var part := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	var kinds := [[["caves"], 96], [["caves", "hills", "trees"], 160], [["caves", "mine", "town", "hills", "lake", "river", "trees"], 160],
		[["caves", "mine", "town", "river"], 96], [["caves", "mine", "town", "hills", "lake", "river", "boulders"], 256]]
	for k in kinds.size():
		if part and int(part) != k:
			continue
		var kind: Array = kinds[k]
		var bad: Array[String] = []
		var many: int = {96: 50, 160: 25, 256: 8}[kind[1]]
		var pools := 0
		var floor_sum := 0
		var deepest := 0
		var took := 0
		var away := 0.0
		for number in many:
			var features: Array[String] = []
			features.assign(kind[0])
			var world := Undrawn.new()
			var maker := MapGenerator.new()
			maker.p = MapGenParams.for_map(features, kind[1], number)
			var began := Time.get_ticks_msec()
			maker._run(world)
			took += Time.get_ticks_msec() - began
			var wrong := "no cave" if maker.caves == null else _look(world, maker)
			if wrong:
				bad.append("seed %d: %s" % [number, wrong])
			if maker.caves:
				pools += int(not maker.caves.pool.is_empty())
				away += Vector2(maker.caves.mouth).length()
				floor_sum += maker.caves.floors.size()
				deepest = mini(deepest, maker.caves.floors.values().min())
			world.free()
		var ok := bad.is_empty() and pools >= many * 0.8
		print("  ok      " if ok else "  FAILED  ", "%d caves, %d m, %s: all to be walked; %d with a pool, %d m2 of floor, the deepest %d, the mouth %d m from the middle, %d ms each %s" % [
			many, kind[1], ", ".join(kind[0]), pools, floor_sum / many, deepest, away / many, took / many, bad.slice(0, 4)])
		_failed += int(not ok)
	print("caves: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

## From the blocks alone: from the mouth over all its floor without a jump, no way into the
## mine, and nothing over the way in.
func _look(world: Node, maker: MapGenerator) -> String:
	var caves := maker.caves
	var ramp := ShapeRegistry.get_id("ramp")
	var free := func(at: Vector3i) -> bool: return not Blocks.is_solid(world.get_block(at.x, at.y, at.z)) and world.get_block(at.x, at.y, at.z) != Blocks.of("cube", "water")
	var is_ramp := func(at: Vector3i) -> bool: return world.get_block(at.x, at.y, at.z).x == ramp
	var stands := func(at: Vector3i) -> bool:
		return not free.call(at + Vector3i.DOWN) and not is_ramp.call(at + Vector3i.DOWN) and world.get_block(at.x, at.y - 1, at.z) != Blocks.of("cube", "water") \
			and (free.call(at) or is_ramp.call(at)) and free.call(at + Vector3i.UP) and free.call(at + Vector3i.UP * 2)
	var rises: Array[Vector3i] = [Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.LEFT, Vector3i.BACK]
	var first := Vector3i(caves.mouth.x, maker._get_h(caves.mouth.x, caves.mouth.y), caves.mouth.y)
	var seen := {first: true}
	var next: Array[Vector3i] = [first]
	var over := 0
	while next:
		var at: Vector3i = next.pop_back()
		for way: Vector3i in rises:
			for up: int in [0, 1, -1]:
				var to := at + way + Vector3i.UP * up
				if seen.has(to) or to.y >= first.y and not caves.floors.has(Vector2i(to.x, to.z)) or not stands.call(to):
					continue
				var here: Variant = rises[world.get_rot(at.x, at.y, at.z)] if is_ramp.call(at) else null
				var there: Variant = rises[world.get_rot(to.x, to.y, to.z)] if is_ramp.call(to) else null
				if up == 1 and here != way or up == -1 and there != -way:
					continue
				if up == 0 and (here != null and here != -way and here != there or there != null and there != way and there != here):
					continue
				seen[to] = true
				next.append(to)
	for c: Vector2i in caves.floors:
		if not caves.pool.has(c) and not seen.has(Vector3i(c.x, caves.floors[c], c.y)):
			return "cannot walk to %s at %d" % [c, caves.floors[c]]
		if caves._is_open(c):
			over += int(range(caves.floors[c] + 3, 30).any(func(y: int) -> bool: return Blocks.is_solid(world.get_block(c.x, y, c.y))))
	if over:
		return "%d columns of the way in have something over them" % over
	var boulders := 0
	for x in range(-8, 9):
		for z in range(-8, 9):
			var c := caves.mouth + Vector2i(x, z)
			boulders += int(world.get_block(c.x, maker._get_h(c.x, c.y) + 1, c.y) == Blocks.of("cube", "stone"))
	if boulders < 6:
		return "%d high boulders at the mouth" % boulders
	for c in caves.approach.slice(0, 14):
		if world.get_block(c.x, maker._get_h(c.x, c.y), c.y) == Blocks.of("cube", "stone"):
			return "a boulder on the way to the mouth, %s" % c
	if maker.mine:
		for one: Array in maker.mine.tunnels:
			if seen.has(one[1]):
				return "it runs into the mine"
	return ""
