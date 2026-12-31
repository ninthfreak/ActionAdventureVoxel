class_name AirHose
extends Node3D

## An air hose from one object to another (SPEC.md section 7.10, "Hoses"): the air BAR and its charging pod, wherever the
## two are put. Each has a hose end (ItemPoints.HOSE, on the Objects tab's Gun page), in its .glb an empty node named
## "Hose" facing the way the hose leaves it.
##   var hose := AirHose.new()
##   truck.add_child(hose)           what both stand on, so that it goes along
##   hose.lay(gun, pod)              the two objects' nodes, from their .glb files, where they stand
##   hose.lay(gun, pod, [edge])      over a roof's edge: places it goes over on the way, in this node's own space
## It lies on what each object stands on. Ask again when one of them has been moved.
##
## The shape is Godot's: a Curve3D, and a CSGPolygon3D along it, which builds its mesh once, by the next frame, and does
## nothing after. No script runs each frame.

const RADIUS := 0.021                 ## meters: a 25 mm bore in steel wire and rubber
const SIDES := 8
const RING_EVERY := 0.12              ## meters from one band to the next
const RUBBER := "warm gray 1"
const BAND := "cool gray 1"
const REACH := 0.26                   ## how far from its end a hose is down on the floor, at most
const BEND := 0.35                    ## how wide it swings where it turns, at most
const END := "Hose"                   ## the node (ItemPoints.outlet_names)

var path: Path3D = null
var tube: CSGPolygon3D = null


## Whether both have a hose end, and all three are in the scene: else nothing is laid.
func lay(from: Node3D, to: Node3D, over: PackedVector3Array = PackedVector3Array()) -> bool:
	var ends: Array = []
	for object: Node3D in [from, to]:
		var end := object.find_child(END, true, false) as Node3D if object != null else null
		if end == null or not end.is_inside_tree() or not is_inside_tree():
			return false
		var here := global_transform.affine_inverse()
		var at := here * end.global_transform
		ends.append([at.origin, -at.basis.z.normalized(), (here * object.global_position).y])
	if tube == null:
		_make()
	path.curve = curve(ends[0], ends[1], over)
	return true


## The hose's line, in one space, y up, between two ends, each [place, way out, how high the floor under it is].
static func curve(a: Array, b: Array, over: PackedVector3Array = PackedVector3Array()) -> Curve3D:
	var flat := Vector3(1, 0, 1)
	var points: Array[Vector3] = [a[0]]
	var next: Vector3 = over[0] if not over.is_empty() else b[0]
	var last: Vector3 = over[-1] if not over.is_empty() else a[0]
	points.append(_down(a, next))
	for p in over:
		points.append(p + Vector3.UP * RADIUS)
	points.append(_down(b, last))
	points.append(b[0])
	var out := Curve3D.new()
	var end := points.size() - 1
	for i in points.size():
		if i == 0 or i == end:
			var way: Vector3 = (a if i == 0 else b)[1]
			var hold := way * 0.5 * points[i].distance_to(points[1 if i == 0 else end - 1])
			out.add_point(points[i], hold if i == end else Vector3.ZERO, hold if i == 0 else Vector3.ZERO)
			continue
		# level where it lies, so that it is never under the floor
		var before := points[i] - points[i - 1]
		var after := points[i + 1] - points[i]
		var along := ((before * flat).normalized() + (after * flat).normalized())
		along = along.normalized() if along.length() > 0.05 else (before * flat).normalized().rotated(Vector3.UP, 0.5 * PI)
		out.add_point(points[i], -along * minf(0.36 * before.length(), BEND), along * minf(0.36 * after.length(), BEND))
	return out


## Where a hose is down on the floor by one of its ends: out the way it leaves, or toward where it goes if that is up or down.
static func _down(end: Array, toward: Vector3) -> Vector3:
	var at: Vector3 = end[0]
	var gap := (toward - at) * Vector3(1, 0, 1)
	var way: Vector3 = end[1] * Vector3(1, 0, 1)
	if way.length() < 0.2:
		way = gap
	var out := at + way.normalized() * minf(REACH, 0.3 * gap.length())
	out.y = float(end[2]) + RADIUS
	return out


func _make() -> void:
	path = Path3D.new()
	add_child(path)
	tube = CSGPolygon3D.new()
	var ring := PackedVector2Array()
	for k in SIDES:
		ring.append(Vector2.from_angle(TAU * k / SIDES) * RADIUS)
	tube.polygon = ring
	tube.mode = CSGPolygon3D.MODE_PATH
	tube.path_interval_type = CSGPolygon3D.PATH_INTERVAL_DISTANCE
	tube.path_interval = 0.06
	tube.path_simplify_angle = 2.0
	tube.path_rotation = CSGPolygon3D.PATH_ROTATION_PATH_FOLLOW
	tube.path_local = true
	tube.path_u_distance = RING_EVERY
	var bands := Image.create(8, 1, false, Image.FORMAT_RGB8)
	for x in 8:
		bands.set_pixel(x, 0, GameColors.color(BAND if x == 0 else RUBBER))
	var look := StandardMaterial3D.new()
	look.albedo_texture = ImageTexture.create_from_image(bands)
	look.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	look.roughness = 1.0
	look.metallic_specular = 0.0
	tube.material = look
	add_child(tube)
	tube.path_node = tube.get_path_to(path)
