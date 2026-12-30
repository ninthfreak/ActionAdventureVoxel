extends SceneTree
## The mines of File > New (addons/voxel_engine/mine_maker.gd), over 128 maps. Headless; each kind
## of map can be checked by itself, by its number after -- (0 to 4), at the same time as others:
##   godot --headless --path . --script tools/mine_test.gd [-- 0]

var _failed := 0

func _init() -> void:
	_check_mines(OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else "")
	print("mines: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	quit(mini(_failed, 1))

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

## A world that is not drawn: only its blocks.
class Undrawn extends "res://addons/voxel_engine/voxel_world.gd":
	func rebuild_all() -> void:
		pass

## In every one, from the middle of the map to the end of each tunnel and back on foot, a step
## up or down of a block at most, and the torches only near the entrance.
func _check_mines(part: String) -> void:
	var kinds := [[["mine"], 96], [["mine", "hills", "trees"], 160], [["mine", "town", "hills", "lake", "river", "trees"], 160],
		[["mine", "town", "lake", "river"], 96], [["mine", "town", "hills", "lake", "river", "boulders"], 256]]
	for k in kinds.size():
		if part and int(part) != k:
			continue
		var kind: Array = kinds[k]
		var began := Time.get_ticks_msec()
		var bad: Array[String] = []
		var many: int = 30 if kind[1] < 256 else 8
		var longest := 0
		for number in many:
			var features: Array[String] = []
			features.assign(kind[0])
			var world := Undrawn.new()
			var maker := MapGenerator.new()
			maker.p = MapGenParams.for_map(features, kind[1], number)
			maker._run(world)
			var wrong := "no mine" if maker.mine == null else _walk(world, maker)
			if wrong:
				bad.append("seed %d: %s" % [number, wrong])
			else:
				longest = maxi(longest, maker.mine._covered)
			world.free()
		_expect(bad.is_empty(), "%d mines, %d m, %s: all to be walked, sheds up to %d m, %d ms each %s" % [many, kind[1], ", ".join(kind[0]), longest, (Time.get_ticks_msec() - began) / many, bad.slice(0, 4)])

func _walk(world: Node, maker: MapGenerator) -> String:
	var solid := func(at: Vector3i) -> bool: return Blocks.is_solid(world.get_block(at.x, at.y, at.z))
	var stands := func(at: Vector3i) -> bool:
		return solid.call(at + Vector3i.DOWN) and not solid.call(at + Vector3i.UP) and world.get_block(at.x, at.y, at.z).x in [ShapeRegistry.AIR,
			ShapeRegistry.get_id("stairs-4"), ShapeRegistry.get_id("ramp")]
	var ends := {}
	for one: Array in maker.mine.tunnels:
		ends[one[1]] = true
	var first := Vector3i(0, maker._get_h(0, 0), 0)
	var seen := {first: true}
	var next: Array[Vector3i] = [first]
	var by_path := {}                                 # the ground is only looked at along the path
	for c in maker.mine._path:
		for x in range(-3, 4):
			for z in range(-3, 4):
				by_path[c + Vector2i(x, z)] = true
	for along in 24:                                  # and down the stairs, that may begin up a hill
		var c := maker.mine._column(Vector2i(maker.mine.start.x, maker.mine.start.z), maker.mine.way, along, 0)
		by_path[c] = true
	while next:
		var at: Vector3i = next.pop_back()
		ends.erase(at)
		if ends.is_empty():
			break
		for way: Vector3i in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			for up: int in [0, 1, -1]:
				var to := at + way + Vector3i.UP * up
				var c := Vector2i(to.x, to.z)
				if not seen.has(to) and (to.y < 0 or by_path.has(c) or maker.mine._is_road(c)) and stands.call(to):
					seen[to] = true
					next.append(to)
	if ends:
		return "cannot get to %s from the middle; the doorway %s %s" % [ends.keys()[0], maker.mine.start, "is reached" if seen.has(maker.mine.start) else "is not"]
	var torches: Dictionary = maker._objects
	if torches.size() < 6 or torches.size() > 10:
		return "%d torches" % torches.size()
	var foot: Vector3i = maker.mine.tunnels[0][0]
	for at: Vector3i in torches:
		if Vector2(at.x - foot.x, at.z - foot.z).length() > 22.0 + maker.mine.start.y:
			return "a torch far in, %s" % at
	return ""
