class_name Marks
extends Node3D
## The marks on the map: numbered spots to talk about with Claude ("put a well at mark 3").
## Each is a marker block, put in an empty cell with Build mode's Look (a double-click) or Marker tool, or God mode's Marks tool. The marks
## themselves are the world's (VoxelWorld.marks) and saved with the map; this draws them.

const MINE := Color(0.25, 0.6, 1.0, 0.35)             # blue
const CLAUDES := Color(1.0, 0.8, 0.1, 0.35)           # yellow, and it says "Claude" too

const LETTERS := 0.009                                ## meters a pixel of the numbers

@export var voxel_world_path: NodePath

var _world: Node

func _ready() -> void:
	_world = get_node(voxel_world_path)
	_world.marks_changed.connect(_draw_marks)
	_draw_marks()

## The marker that is aimed at from here, this way: [its cell, the way out of the face that is hit], or [] if there is none
## or something else, `far` away, is before it. Nobody bumps into markers, so no ray of the physics' finds them.
static func aimed_at(world: Node, from: Vector3, way: Vector3, far: float) -> Array:
	var out := []
	for id: int in world.marks:
		var at: Vector3i = world.marks[id]["at"]
		var box := AABB(Vector3(at) - Vector3(0.5, 0.0, 0.5), Vector3.ONE)
		var hit: Variant = null if box.has_point(from) else box.intersects_ray(from, way)
		if hit == null or from.distance_to(hit) > far + 0.01:
			continue
		far = from.distance_to(hit)
		var off: Vector3 = hit - box.get_center()
		var axis := off.abs().max_axis_index()
		var face := Vector3i.ZERO
		face[axis] = 1 if off[axis] > 0.0 else -1
		out = [at, face]
	return out

func _draw_marks() -> void:
	for old in get_children():
		old.queue_free()
	for id: int in _world.marks:
		var mark: Dictionary = _world.marks[id]
		var claudes: bool = mark["by"] == "Claude"
		var box := block(text_of(id, mark), claudes)
		box.position = Vector3(mark["at"]) + Vector3.UP * 0.5
		add_child(box)

## A marker block, with its number over it.
static func block(text: String, claudes := false) -> MeshInstance3D:
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.no_depth_test = true                           # seen through walls
	look.albedo_color = CLAUDES if claudes else MINE
	var box := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3.ONE * 1.06
	box.mesh = shape
	box.material_override = look
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 64
	label.outline_size = 20
	label.pixel_size = LETTERS
	label.position = Vector3.UP * 1.0
	box.add_child(label)
	return box

## How large the numbers are, for a picture that shows much of the map.
func enlarge(times: float) -> void:
	for box in get_children():
		(box.get_child(0) as Label3D).pixel_size = LETTERS * times

static func text_of(id: int, mark: Dictionary) -> String:
	return "%s%d%s" % ["Claude " if mark["by"] == "Claude" else "", id, ": " + mark["name"] if mark["name"] else ""]
