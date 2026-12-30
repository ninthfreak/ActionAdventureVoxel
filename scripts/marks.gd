class_name Marks
extends Node3D
## The marks on the map: numbered spots to talk about with Claude ("put a well at mark 3").
## K marks the block pointed at, in any mode, or takes its mark away. The marks themselves
## are the world's (VoxelWorld.marks) and saved with the map; this draws them.

const MINE := Color(0.25, 0.6, 1.0, 0.35)             # blue
const CLAUDES := Color(1.0, 0.8, 0.1, 0.35)           # yellow, and it says "Claude" too

const LETTERS := 0.009                                ## meters a pixel of the numbers

@export var voxel_world_path: NodePath
@export var god_path: NodePath
@export var player_path: NodePath

var _world: Node
var _box := BoxMesh.new()

func _ready() -> void:
	_world = get_node(voxel_world_path)
	_box.size = Vector3.ONE * 1.06
	_world.marks_changed.connect(_draw_marks)
	_draw_marks()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mark_spot") and not event.is_echo():
		get_viewport().set_input_as_handled()
		var hit := pointed_at()
		if not hit.is_empty():
			_world.toggle_mark(cell_of(hit))

static func cell_of(hit: Dictionary) -> Vector3i:
	return Orientations.cell_at(hit["position"] - hit["normal"] * 0.05)

## The block under the mouse, or in the middle of the view while the mouse is captured.
## What is cut away from view does not count.
func pointed_at() -> Dictionary:
	var god := get_node_or_null(god_path)
	if god and god.active:
		return god._raycast()
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return {}
	var on_screen := get_viewport().get_visible_rect().size * 0.5 if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		else get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(on_screen)
	var way := camera.project_ray_normal(on_screen)
	var player := get_node_or_null(player_path) as Node3D
	var cut := INF
	if player and not player.first_person and player._cutaway > 0.5:
		cut = floorf(player.global_position.y + 0.1) + 1.0
	for i in 32:
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * 500.0, 1,
			[player.get_rid()] if player is CollisionObject3D else []))
		if hit.is_empty():
			return {}
		var at: Vector3 = hit["position"]
		if at.y <= cut + 0.05 or Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() > player.cut_radius():
			return hit
		from = at + way * 0.05
	return {}

func _draw_marks() -> void:
	for old in get_children():
		old.queue_free()
	for id: int in _world.marks:
		var mark: Dictionary = _world.marks[id]
		var claudes: bool = mark["by"] == "Claude"
		var look := StandardMaterial3D.new()
		look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		look.no_depth_test = true                       # seen through walls
		look.albedo_color = CLAUDES if claudes else MINE
		var box := MeshInstance3D.new()
		box.mesh = _box
		box.material_override = look
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box.position = Vector3(mark["at"]) + Vector3.UP * 0.5
		add_child(box)
		var label := Label3D.new()
		label.text = text_of(id, mark)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 64
		label.outline_size = 20
		label.pixel_size = LETTERS
		label.position = Vector3.UP * 1.0
		box.add_child(label)

## How large the numbers are, for a picture that shows much of the map.
func enlarge(times: float) -> void:
	for box in get_children():
		(box.get_child(0) as Label3D).pixel_size = LETTERS * times

static func text_of(id: int, mark: Dictionary) -> String:
	return "%s%d%s" % ["Claude " if mark["by"] == "Claude" else "", id, ": " + mark["name"] if mark["name"] else ""]
