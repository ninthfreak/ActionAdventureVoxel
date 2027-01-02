class_name Belts
## Belts between two wheels: which objects have a wheel, which two can be joined, and what the belt
## looks like (docs/belts.md). The editor makes the wheels, the game the belts. What turns with what
## is PowerLines'.
##
## A belt is kept on both of its wheels, each naming the other's cell: VoxelWorld.objects[at]["belt"].
## So a wheel has one belt at most, and it goes with either wheel.

const UNIT := 1.0 / 24.0                             ## the editor's, in meters
## The objects with a wheel: where its middle is, from the object's own origin, and how large the
## groove is that the belt lies in. Its axle is along the object's x; "through": that shaft goes from side
## to side of its block, so that others can be joined to it. As the editor was told to make them.
const WHEELS := {
	"belt-wheel-small": {"middle": Vector3(0.0, 12.0, 0.0) * UNIT, "radius": 5.0 * UNIT, "through": true},
	"belt-wheel-big": {"middle": Vector3(0.0, 12.0, 0.0) * UNIT, "radius": 10.0 * UNIT, "through": true},
	"belt-generator": {"middle": Vector3(0.0, 12.0, 12.0) * UNIT, "radius": 5.0 * UNIT},
	"belt-washer": {"middle": Vector3(0.0, 12.0, 12.0) * UNIT, "radius": 10.0 * UNIT},
	"belt-pump": {"middle": Vector3(0.0, 12.0, 12.0) * UNIT, "radius": 10.0 * UNIT},
	"belt-grindstone": {"middle": Vector3(0.0, 12.0, 12.0) * UNIT, "radius": 10.0 * UNIT},
}
const RIM := 1.0 * UNIT                              ## how far a rim stands out of the groove
const REACH := 8.0                                   ## meters, from middle to middle
const GAP := 0.04                                    ## at least, between two rims
const THICK := 1.0 * UNIT
const HALF_WIDE := 2.75 * UNIT                       ## the groove is 6 wide: a hair less, so their sides do not flicker
const CLEAR := 0.004                                 ## over the groove, whose corners would poke through
const ARC := PI / 18.0
const MATERIAL := "rubber-black"
## A belt is sewn together of lengths of about this, with a steel clasp at each joint: by those it is seen to move.
const LENGTH := 2.5
const CLASP := Vector3(HALF_WIDE * 1.7, 0.012, 0.05)
const _WAY := &"way"                                 ## on a belt's node: the Curve3D its clasps go along
const _GONE := &"gone"                               ## and how far they have, in meters
const _AXLE := &"axle"

static var _solids := {}                             ## a shape's number, an object's name, or [its name] without its wheel -> TriangleMesh

static func is_wheel(id: String) -> bool:
	return WHEELS.has(id)

## Where the wheel's middle is in the world.
static func middle_of(at: Vector3i, object: Dictionary) -> Vector3:
	return ObjectRegistry.transform_of(object["id"], at, object["turn"]) * (WHEELS[object["id"]]["middle"] as Vector3)

static func axle_of(object: Dictionary) -> Vector3:
	return Vector3.RIGHT if object["turn"] % 2 == 0 else Vector3.BACK

## Why these two cannot be joined, or "". `block_at`: a cell -> Vector3i(shape, material, rot).
## `object_at`: a cell -> [where the object in it is, the object], or [].
static func trouble(a: Vector3i, one: Dictionary, b: Vector3i, other: Dictionary, block_at: Callable, object_at: Callable) -> String:
	if not is_wheel(one["id"]) or not is_wheel(other["id"]):
		return "not a belt wheel"
	if a == b:
		return "that is the same wheel"
	if one.has("belt") or other.has("belt"):
		return "it has a belt already"
	var axle := axle_of(one)
	if axle != axle_of(other):
		return "the wheels face different ways"
	var from := middle_of(a, one)
	var to := middle_of(b, other)
	var off := absf((to - from).dot(axle))
	if off > 0.01:
		return "not lined up: %s to the side" % blocks_text(off)
	var far := from.distance_to(to)
	if far > REACH + 0.01:
		return "too far: %s, and %d is the most" % [blocks_text(far), REACH]
	if far < WHEELS[one["id"]]["radius"] + WHEELS[other["id"]]["radius"] + 2.0 * RIM + GAP:
		return "too close together"
	var why := _in_the_way(a, one, b, other, block_at, object_at)
	if why == "" and PowerLines.would_jam(a, one, b, other, object_at):
		why = "the shafts would jam: they are joined already, at another speed"
	return why

static func blocks_text(meters: float) -> String:
	var said := ("%.1f" % meters).trim_suffix(".0")
	return "%s block%s" % [said, "" if said == "1" else "s"]

## What the two straight sides of the belt would go through, or "".
static func _in_the_way(a: Vector3i, one: Dictionary, b: Vector3i, other: Dictionary, block_at: Callable, object_at: Callable) -> String:
	var axle := axle_of(one)
	var ends := loop(middle_of(a, one), WHEELS[one["id"]]["radius"], middle_of(b, other), WHEELS[other["id"]]["radius"], axle)
	var last: int = ends["last_of_first"]
	for side: Array in [[last, last + 1], [ends["points"].size() - 1, 0]]:
		for edge: float in [-HALF_WIDE, HALF_WIDE]:
			var from: Vector3 = ends["points"][side[0]] + ends["out"][side[0]] * THICK * 0.5 + axle * edge
			var to: Vector3 = ends["points"][side[1]] + ends["out"][side[1]] * THICK * 0.5 + axle * edge
			var seen := {}
			var tested := {}
			var steps := ceili(from.distance_to(to) / 0.05)
			for i in steps + 1:
				var cell := Orientations.cell_at(from.lerp(to, float(i) / steps))
				if seen.has(cell):
					continue
				seen[cell] = true
				var found: Array = object_at.call(cell)
				if found:
					var id: String = found[1]["id"]
					if not tested.has(found[0]):
						tested[found[0]] = true
						var its := ObjectRegistry.transform_of(id, found[0], found[1]["turn"])
						if _hits(_solid_object(id, found[0] in [a, b]), its, from, to):
							return "the %s is in the way" % ObjectRegistry.label(ObjectRegistry.chosen_as(id)).to_lower()
					continue
				var block: Vector3i = block_at.call(cell)
				if block.x != ShapeRegistry.AIR and MaterialRegistry.collides(block.y) \
						and _hits(_solid_block(block.x), Orientations.block_transform(block.z, Vector3(cell)), from, to):
					return "a block is in the way, at %d, %d, %d" % [cell.x, cell.y, cell.z]
	return ""

static func _hits(solid: TriangleMesh, its: Transform3D, from: Vector3, to: Vector3) -> bool:
	var back := its.affine_inverse()
	return solid != null and not solid.intersect_segment(back * from, back * to).is_empty()

static func _solid_block(shape: int) -> TriangleMesh:
	if not _solids.has(shape):
		_solids[shape] = ShapeRegistry.get_mesh(shape).generate_triangle_mesh()
	return _solids[shape]

## An object's triangles. Of the belt's own two, all but the wheel: it may not go through the
## generator's box, and always touches the wheel.
static func _solid_object(id: String, its_own: bool) -> TriangleMesh:
	var key: Variant = [id] if its_own else id
	if not _solids.has(key):
		var one := ObjectRegistry.make(id)
		var faces := PackedVector3Array()
		for found: Array in ObjectRegistry.meshes(one):
			faces.append_array(found[1] * found[0].mesh.get_faces())
		one.free()
		if its_own:
			var middle: Vector3 = WHEELS[id]["middle"]
			var round_it: float = WHEELS[id]["radius"] + RIM + 0.05
			var near := func(point: Vector3) -> bool: return Vector2(point.y - middle.y, point.z - middle.z).length() < round_it
			var rest := PackedVector3Array()
			for i in range(0, faces.size(), 3):
				if not (near.call(faces[i]) and near.call(faces[i + 1]) and near.call(faces[i + 2])):
					rest.append_array(faces.slice(i, i + 3))
			faces = rest
		var solid: TriangleMesh = null
		if faces:
			solid = TriangleMesh.new()
			solid.create_from_faces(faces)
		_solids[key] = solid
	return _solids[key]

## The inside of the belt, once around: {"points", "out": which way is outward at each, "last_of_first":
## the last point on the first wheel}. It lies on the far half of each, a little more on the larger.
static func loop(from: Vector3, from_radius: float, to: Vector3, to_radius: float, axle: Vector3) -> Dictionary:
	var along := (to - from).normalized()
	var up := axle.cross(along)
	var leaves := acos((from_radius - to_radius) / from.distance_to(to))
	var points := PackedVector3Array()
	var out := PackedVector3Array()
	var last := 0
	for wheel: Array in [[from, from_radius, leaves, TAU - leaves], [to, to_radius, TAU - leaves, TAU + leaves]]:
		var steps := ceili((wheel[3] - wheel[2]) / ARC)
		for i in steps + 1:
			var angle := lerpf(wheel[2], wheel[3], float(i) / steps)
			out.append(along * cos(angle) + up * sin(angle))
			points.append(wheel[0] + out[-1] * (wheel[1] + CLEAR))
		if last == 0:
			last = points.size() - 1
	return {"points": points, "out": out, "last_of_first": last}

## The belt of these two, to put in the scene. Its node is at the higher wheel, which is what a cut
## through a house goes by. Godot has CSGPolygon3D for this, which makes its mesh anew whenever it is touched.
static func make(a: Vector3i, one: Dictionary, b: Vector3i, other: Dictionary) -> MeshInstance3D:
	var axle := axle_of(one)
	var from := middle_of(a, one)
	var to := middle_of(b, other)
	var around := loop(from, WHEELS[one["id"]]["radius"], to, WHEELS[other["id"]]["radius"], axle)
	var points: PackedVector3Array = around["points"]
	var out: PackedVector3Array = around["out"]
	var at := from if from.y >= to.y else to
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := axle * HALF_WIDE
	var gone := 0.0
	for i in points.size():
		var next := (i + 1) % points.size()
		var far := gone + points[i].distance_to(points[next])
		var inner := [points[i] - at, points[next] - at]
		var outer := [inner[0] + out[i] * THICK, inner[1] + out[next] * THICK]
		var ways := [out[i], out[next]]
		_strip(tool, outer[0] - wide, outer[1] - wide, outer[1] + wide, outer[0] + wide, ways, gone, far, 2.0 * HALF_WIDE)
		_strip(tool, inner[0] - wide, inner[1] - wide, inner[1] + wide, inner[0] + wide, [-ways[0], -ways[1]], gone, far, 2.0 * HALF_WIDE)
		_strip(tool, inner[0] + wide, inner[1] + wide, outer[1] + wide, outer[0] + wide, [axle, axle], gone, far, THICK)
		_strip(tool, inner[0] - wide, inner[1] - wide, outer[1] - wide, outer[0] - wide, [-axle, -axle], gone, far, THICK)
		gone = far
	var belt := MeshInstance3D.new()
	belt.name = "Belt"
	belt.mesh = tool.commit()
	belt.material_override = BlockTable.material_of(MATERIAL)
	belt.position = at
	var way := Curve3D.new()
	way.bake_interval = 0.05
	for i in points.size() + 1:
		way.add_point(points[i % points.size()] + out[i % points.size()] * THICK - at)
	belt.set_meta(_WAY, way)
	for i in maxi(1, roundi(gone / LENGTH)):
		var clasp := MeshInstance3D.new()
		clasp.mesh = BoxMesh.new()
		clasp.mesh.size = CLASP
		clasp.material_override = BlockTable.material_of("steel")
		belt.add_child(clasp)
	belt.set_meta(_AXLE, axle)
	move(belt, 0.0)
	return belt

## Move a belt on by this many meters: more than 0 is the way it goes when its wheels turn forward about their axle.
static func move(belt: MeshInstance3D, by: float) -> void:
	var way: Curve3D = belt.get_meta(_WAY)
	var axle: Vector3 = belt.get_meta(_AXLE)
	var long := way.get_baked_length()
	var gone := fposmod(belt.get_meta(_GONE, 0.0) + by, long)
	belt.set_meta(_GONE, gone)
	var count := belt.get_child_count()
	for i in count:
		var on := fposmod(gone + long * i / count, long)
		var here := way.sample_baked(on)
		var ahead := (way.sample_baked(fposmod(on + 0.02, long)) - here).normalized()
		(belt.get_child(i) as Node3D).transform = Transform3D(Basis(axle, ahead.cross(axle), -ahead), here)

## Four corners: here, further on, further on across, here across. `ways`: the normals here and further on.
static func _strip(tool: SurfaceTool, p: Vector3, q: Vector3, r: Vector3, s: Vector3, ways: Array, from: float, to: float, across: float) -> void:
	var corners := [[p, ways[0], Vector2(from, 0.0)], [q, ways[1], Vector2(to, 0.0)], [r, ways[1], Vector2(to, across)], [s, ways[0], Vector2(from, across)]]
	var order := [0, 1, 2, 0, 2, 3]
	if (q - p).cross(r - p).dot(ways[0]) > 0.0:        # Godot's fronts go clockwise
		order.reverse()
	for i: int in order:
		tool.set_normal(corners[i][1])
		tool.set_uv(corners[i][2])
		tool.add_vertex(corners[i][0])

## Take off the belts that lack one of their wheels. The objects are changed, not the dictionaries in
## them, which the history may hold as well.
static func tidy(objects: Dictionary) -> void:
	for at: Vector3i in objects:
		if objects[at].has("belt"):
			var other: Dictionary = objects.get(objects[at]["belt"], {})
			if other.get("belt") != at or not is_wheel(objects[at]["id"]) or not is_wheel(other["id"]) or objects[at]["belt"] == at:
				objects[at] = without(objects[at])

static func without(object: Dictionary) -> Dictionary:
	var out := object.duplicate()
	out.erase("belt")
	return out

static func with(object: Dictionary, other: Vector3i) -> Dictionary:
	var out := object.duplicate()
	out["belt"] = other
	return out
