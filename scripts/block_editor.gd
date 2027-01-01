extends Node
## Block editing for Build mode (first person, screen-center aim; also works
## with mouse aim). Explicit tools, chosen via the Tab block selector:
##   LOOK   — what the mode starts with, and right-click goes back to. LMB tells
##            which block that is and where, outlines it, and changes nothing.
##   PLACE  — LMB places the selected block; a full-color translucent ghost
##            previews the exact cell and rotation before you click.
##   DELETE — LMB removes the targeted block, which is shown with a bright
##            outline. Right-click never deletes.
## R taps spin the pending block 90°; holding R opens an orientation picker
## covering all 24 orientations: Up/Down arrows choose which way the block's
## top faces, Left/Right spin it, release R to confirm.
## The selector has objects too (ObjectRegistry). One stands upright, so R only turns it; and
## against a wall it turns its back to that. Where there is no room its ghost is dark.
## B on a belt wheel (Belts) shows which others a belt can go to; a click on one of them joins the
## two. B on a wheel that has a belt takes it off.

enum Tool { PLACE, DELETE, LOOK }

@export var voxel_world_path: NodePath
@export var camera_path: NodePath
@export var mode_manager_path: NodePath

var active := false
## Aim from the screen center (first person) instead of the mouse cursor.
var aim_from_center := false
var tool: int = Tool.LOOK
var _looked: Variant = null                          ## the cell that was clicked with LOOK, or null
var _looked_text := ""
var selected := Blocks.AIR
var selected_palette := ""                           ## of that object; "": its usual one
var selected_object := ""                            ## placed instead of the block, if there is one
var object_turn := 0
var cursor_rot := 0

var _world: Node
var _camera: Camera3D
var _mode_manager: Node
var _sfx: BlockSfx

var _ghost: MultiMeshInstance3D                      ## of one block, as a block's material rides on a MultiMesh
var _outline: MeshInstance3D
var _object_ghost: Node3D
var _object_trouble := ""                            ## why it cannot go where it is aimed
var _ghost_id := ""
var _belt_from: Variant = null                       ## the cell of the wheel a belt is being put on, or null
var _belt_to := {}                                   ## the wheels it can go to: cell -> true
var _belt_hints: Node3D                              ## their outlines and how far they are
var _belt_said := ""                                 ## for the panel
var _belt_said_for := 0.0                            ## seconds it still shows, when no belt is being put on
var _ghost_look := StandardMaterial3D.new()          ## of an object with no room: dark, whatever its colors

# hold-R orientation picker (all 24 orientations)
var _rotate_held := false
var _rotate_hold_time := 0.0
var _picker_open := false
var _picker_prev_rot := 0
var _picker_had_capture := false
var _picker_layer: CanvasLayer
var _picker_buttons: Array[Button] = []
var _up_label: Label
const BLOCK_MIDDLE := Vector3(0.0, 0.5, 0.0)         ## from the middle of its bottom, which its cell is named by
const HOLD_THRESHOLD := 0.32
const SPIN_NAMES := ["0°", "90°", "180°", "270°"]

# hold-Tab copy menu (tap Tab = block selector, via selector_requested)
var _tab_held := false
var _tab_hold_time := 0.0
var _copy_open := false
var _copy_layer: CanvasLayer
var _copy_title: Label
var _copy_labels: Array[Label] = []
var _copy_choice := 2
var _copy_block := Blocks.AIR
var _copy_rot := 0
var _copy_object := ""
var _copy_palette := ""
const COPY_OPTIONS := ["Copy It", "Copy Orientation", "Copy Both"]

signal editor_toggled(is_active: bool)
signal block_selected(block: Vector2i)
signal tool_changed(tool: int)
signal selector_requested
signal looked_changed
signal fits_changed                                   ## whether the object has room where it is aimed

func _ready() -> void:
	_world = get_node(voxel_world_path)
	_camera = get_node_or_null(camera_path)
	_mode_manager = get_node_or_null(mode_manager_path)
	selected = Blocks.of("cube", "grass")
	_sfx = BlockSfx.new()
	add_child(_sfx)

	_ghost = MultiMeshInstance3D.new()
	_ghost.multimesh = MultiMesh.new()
	_ghost.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_ghost.multimesh.use_custom_data = true
	_ghost.multimesh.instance_count = 1
	_ghost.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
	_ghost.material_override = MaterialRegistry.make("ghost")
	_ghost.visible = false
	_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # jumps from cell to cell
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().root.add_child.call_deferred(_ghost)

	_outline = MeshInstance3D.new()
	_outline.visible = false
	_outline.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_outline.mesh = _build_outline_mesh()
	get_tree().root.add_child.call_deferred(_outline)

	_ghost_look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_look.albedo_color = Color(0.0, 0.0, 0.0, 0.6)

	_world.objects_changed.connect(_stop_belt)
	_build_picker_ui()
	_build_copy_ui()
	_refresh_ghost_mesh()

func set_active(v: bool) -> void:
	if active == v:
		return
	active = v
	set_tool(Tool.LOOK)
	if not active:
		if _ghost:
			_ghost.visible = false
		if _outline:
			_outline.visible = false
		if _object_ghost:
			_object_ghost.visible = false
		_close_picker()
		_close_copy()
		_stop_belt()
		_say_belt("")
	editor_toggled.emit(active)

## Whether the middle of the view is what a click or K would act on.
func aiming() -> bool:
	return active and aim_from_center and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		and not _picker_open and not _copy_open

func set_camera(cam: Camera3D) -> void:
	_camera = cam

func select_object(object: String, palette := "") -> void:
	_stop_belt()
	selected_object = object
	selected_palette = palette
	_make_ghost(object)
	_object_trouble = ""
	set_tool(Tool.PLACE)
	block_selected.emit(selected)

func _make_ghost(object: String) -> void:
	if _object_ghost:
		_object_ghost.queue_free()
	_ghost_id = object
	_object_ghost = ObjectRegistry.make(object, selected_palette)
	ObjectRegistry.fit_engines(_object_ghost, {"id": object})
	_object_ghost.visible = false
	_object_ghost.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for found: Array in ObjectRegistry.meshes(_object_ghost):
		found[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		found[0].transparency = 0.35
	add_child(_object_ghost)

func select_block(block: Vector2i) -> void:
	_stop_belt()
	selected = block
	selected_object = ""
	if _object_ghost:
		_object_ghost.queue_free()
		_object_ghost = null
	set_tool(Tool.PLACE)
	_refresh_ghost_mesh()
	block_selected.emit(block)

func set_tool(t: int) -> void:
	if tool == t:
		return
	_stop_belt()
	_look_at(null)
	tool = t
	tool_changed.emit(tool)

# --- input ---------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return

	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_B \
			and not (event.ctrl_pressed or event.alt_pressed or event.meta_pressed):
		if not (_picker_open or _copy_open or aim_from_center and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED):
			_belt_key()
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("editor_rotate") and not event.is_echo() and tool != Tool.LOOK:
		_rotate_held = true
		_rotate_hold_time = 0.0
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("editor_rotate"):
		if _picker_open:
			_close_picker()
		elif _rotate_held:
			# short tap: next spin around the current up axis
			if _is_placing_object():
				object_turn = (object_turn + 1) % 4
			else:
				_set_rot(Orientations.make(Orientations.up_index(cursor_rot), Orientations.spin(cursor_rot) + 1))
		_rotate_held = false
		get_viewport().set_input_as_handled()
		return

	# Tab: tap opens the block selector, holding opens the copy menu
	if event.is_action_pressed("block_selector") and not event.is_echo():
		_tab_held = true
		_tab_hold_time = 0.0
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("block_selector"):
		if _copy_open:
			_apply_copy()
			_close_copy()
		elif _tab_held:
			selector_requested.emit()
		_tab_held = false
		get_viewport().set_input_as_handled()
		return

	if _picker_open and event is InputEventKey and event.pressed:
		var up := Orientations.up_index(cursor_rot)
		var sp := Orientations.spin(cursor_rot)
		match event.keycode:
			KEY_UP:
				_set_rot(Orientations.make(up - 1, sp))
			KEY_DOWN:
				_set_rot(Orientations.make(up + 1, sp))
			KEY_RIGHT:
				_set_rot(Orientations.make(up, sp + 1))
			KEY_LEFT:
				_set_rot(Orientations.make(up, sp - 1))
			_:
				return
		get_viewport().set_input_as_handled()
		return

	if _copy_open and event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_UP:
				_copy_choice = posmod(_copy_choice - 1, COPY_OPTIONS.size())
			KEY_DOWN:
				_copy_choice = posmod(_copy_choice + 1, COPY_OPTIONS.size())
			_:
				return
		_update_copy_labels()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if _belt_from != null:
			_stop_belt()
			get_viewport().set_input_as_handled()
			return
		# right-click cancels either held menu without applying
		if _copy_open:
			_close_copy()
			_tab_held = false
			get_viewport().set_input_as_handled()
			return
		if _picker_open:
			_set_rot(_picker_prev_rot)
			_close_picker()
			_rotate_held = false
			get_viewport().set_input_as_handled()
			return
		if aim_from_center and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		set_tool(Tool.LOOK)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _picker_open or _copy_open:
			return
		# in first person (center aim) only act while the mouse is captured, so
		# clicks meant for the released-cursor menus don't edit blocks
		if aim_from_center and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			return
		if _belt_from != null:
			_join_belt()
		elif tool == Tool.PLACE:
			_place_block()
		elif tool == Tool.LOOK:
			var found := _raycast_cursor()
			_look_at(null if found.is_empty() else _get_remove_position(found))
		else:
			_delete_block()
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not active:
		return

	if _rotate_held and not _picker_open and not _is_placing_object():
		_rotate_hold_time += delta
		if _rotate_hold_time >= HOLD_THRESHOLD:
			_open_picker()

	if _tab_held and not _copy_open:
		_tab_hold_time += delta
		if _tab_hold_time >= HOLD_THRESHOLD:
			_try_open_copy()

	if _belt_said_for > 0.0:
		_belt_said_for -= delta
		if _belt_said_for <= 0.0 and _belt_from == null:
			_say_belt("")

	var result := _raycast_cursor()
	if _object_ghost:
		_object_ghost.visible = false
	if _belt_from != null:
		_ghost.visible = false
		_outline.visible = false
		_aim_belt(result)
		return
	if _is_placing_object():
		_ghost.visible = false
		_outline.visible = false
		if not result.is_empty():
			_show_object_ghost(result)
	elif tool == Tool.PLACE:
		_outline.visible = false
		if result.is_empty():
			_ghost.visible = false
			return
		var pos := _get_place_position(result)
		_ghost.transform = Orientations.block_transform(cursor_rot, Vector3(pos))
		_ghost.visible = true
	elif tool == Tool.LOOK:
		_ghost.visible = false
		if _looked == null:
			_outline.visible = false
		elif _is_air(_looked):                         # it was taken away since
			_look_at(null)
		else:
			_outline_cell(_looked)
	else:
		_ghost.visible = false
		if result.is_empty() or _is_air(_get_remove_position(result)):
			_outline.visible = false
			return
		_outline_cell(_get_remove_position(result))

func _is_air(at: Vector3i) -> bool:
	return _world.object_at(at) == null and _world.get_block(at.x, at.y, at.z) == Blocks.AIR

func _outline_cell(pos: Vector3i) -> void:
	var object: Variant = _world.object_at(pos)
	_outline.position = Vector3(pos)
	_outline.scale = Vector3.ONE
	if object != null:                            # around all of it
		var size := ObjectRegistry.size_of(_world.objects[object]["id"], _world.objects[object]["turn"])
		_outline.scale = Vector3(size)
		_outline.position = Vector3(object) + Vector3(size.x - 1, 0, size.z - 1) * 0.5
	_outline.visible = true

# --- looking -------------------------------------------------------------

## For the panel: what was clicked and where. "" for nothing.
func looked_text() -> String:
	return _looked_text

func _look_at(at: Variant) -> void:
	_looked = null if at == null or _is_air(at) else at
	_looked_text = ""
	if _looked != null:
		var object: Variant = _world.object_at(_looked)
		_looked_text = "[%d, %d, %d]   %s" % [_looked.x, _looked.y, _looked.z, Blocks.label(_world.get_block(_looked.x, _looked.y, _looked.z))
			if object == null else ObjectRegistry.label(_world.objects[object]["id"])]
	elif _outline:
		_outline.visible = false
	looked_changed.emit()

# --- belts ---------------------------------------------------------------

const BELT_SAID := 4.0                               ## seconds

## For the panel, instead of what there is to place. "" while it has nothing to do with belts.
func belt_said() -> String:
	return _belt_said

func _say_belt(what: String) -> void:
	_belt_said_for = BELT_SAID if what else 0.0
	if what != _belt_said:
		_belt_said = what
		fits_changed.emit()

## The cell of the wheel pointed at, or null.
func _wheel_at(result: Dictionary) -> Variant:
	var at: Variant = null if result.is_empty() else _world.object_at(_get_remove_position(result))
	return at if at != null and Belts.is_wheel(_world.objects[at]["id"]) else null

func _belt_key() -> void:
	if _belt_from != null:
		_join_belt()
		return
	var at: Variant = _wheel_at(_raycast_cursor())
	if at == null:
		_say_belt("Belt: point at a belt wheel, then press B")
	elif _world.objects[at].has("belt"):
		_world.remove_belt("Remove Belt", at)
		_sfx.play_break(Belts.middle_of(at, _world.objects[at]))
		_say_belt("Belt removed")
	else:
		_start_belt(at)

func _start_belt(at: Vector3i) -> void:
	_belt_to = {}
	_belt_hints = Node3D.new()
	_belt_hints.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var from := Belts.middle_of(at, _world.objects[at])
	_belt_hint(at, "from here")
	for other: Vector3i in _world.objects:
		if other == at or not Belts.is_wheel(_world.objects[other]["id"]):
			continue
		var far := from.distance_to(Belts.middle_of(other, _world.objects[other]))
		if far <= Belts.REACH + 0.01 and _world.belt_trouble(at, other) == "":
			_belt_to[other] = true
			_belt_hint(other, Belts.blocks_text(far))
	if _belt_to.is_empty():
		_belt_hints.free()
		_belt_hints = null
		_say_belt("No wheel to join: one has to be lined up, within %d blocks" % Belts.REACH)
		return
	add_child(_belt_hints)
	_belt_from = at
	_say_belt(BELT_CHOOSE)

const BELT_CHOOSE := "Belt: click an outlined wheel  (right click: stop)"

func _belt_hint(at: Vector3i, text: String) -> void:
	var size := ObjectRegistry.size_of(_world.objects[at]["id"], _world.objects[at]["turn"])
	var box := MeshInstance3D.new()
	box.mesh = _outline.mesh
	box.scale = Vector3(size)
	box.position = Vector3(at) + Vector3(size.x - 1, 0, size.z - 1) * 0.5
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_belt_hints.add_child(box)
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 48
	label.outline_size = 16
	label.pixel_size = 0.005
	label.position = Belts.middle_of(at, _world.objects[at]) + Vector3.UP * 0.75
	_belt_hints.add_child(label)

func _aim_belt(result: Dictionary) -> void:
	var at: Variant = _wheel_at(result)
	if at == null or at == _belt_from or _belt_to.has(at):
		_say_belt(BELT_CHOOSE)
	else:
		_say_belt("Belt: " + _world.belt_trouble(_belt_from, at))

func _join_belt() -> void:
	var at: Variant = _wheel_at(_raycast_cursor())
	if at == _belt_from:
		_stop_belt()
	elif at != null and _belt_to.has(at):
		_world.add_belt("Connect Belt", _belt_from, at)
		_sfx.play_place(Belts.middle_of(at, _world.objects[at]))
		_say_belt("Belt connected")

func _stop_belt() -> void:
	if _belt_from == null:
		return
	_belt_from = null
	_belt_to = {}
	_belt_hints.queue_free()
	_belt_hints = null
	_say_belt("")

# --- editing -------------------------------------------------------------

func _place_block() -> void:
	var result := _raycast_cursor()
	if result.is_empty():
		return
	if _is_placing_object():
		var wanted := _object_place(result)
		if _trouble_at(wanted) == "":
			var object := {"id": wanted[2], "turn": wanted[1]}
			if selected_palette:
				object["palette"] = selected_palette
			_world.edit("Place %s" % ObjectRegistry.label(selected_object), {}, {wanted[0]: object})
			_sfx.play_place(ObjectRegistry.transform_of(wanted[2], wanted[0], wanted[1]).origin + BLOCK_MIDDLE)
		return
	var pos := _get_place_position(result)
	if _world.object_at(pos) != null:
		return
	_world.edit("Place Block", {pos: Vector3i(selected.x, selected.y, cursor_rot)})
	_sfx.play_place(Vector3(pos) + BLOCK_MIDDLE)

func _delete_block() -> void:
	var result := _raycast_cursor()
	if result.is_empty():
		return
	var pos := _get_remove_position(result)
	var object: Variant = _world.object_at(pos)
	if object != null:
		_world.remove_object("Delete %s" % ObjectRegistry.label(_world.objects[object]["id"]), object)
		_sfx.play_break(Vector3(pos) + BLOCK_MIDDLE)
	elif _world.get_block(pos.x, pos.y, pos.z) != Blocks.AIR:
		_world.edit("Delete Block", {pos: Vector3i.ZERO})
		_sfx.play_break(Vector3(pos) + BLOCK_MIDDLE)

func _is_placing_object() -> bool:
	return tool == Tool.PLACE and selected_object != ""

## [the cell of its lowest corner, its turn, its id in the world ("": it cannot be there)] for the object where the view points: standing in
## the middle of what is pointed at, or with its back against a wall.
func _object_place(result: Dictionary) -> Array:
	var at := _get_place_position(result)
	var out := at - _get_remove_position(result)      # away from the face that was hit
	var turn := object_turn
	if out.y == 0:
		turn = {Vector3i.FORWARD: 0, Vector3i.LEFT: 1, Vector3i.BACK: 2, Vector3i.RIGHT: 3}[out]
	var beside: Variant = _world.object_at(_get_remove_position(result))
	if beside != null and ObjectRegistry.is_board(selected_object) and ObjectRegistry.is_board(_world.objects[beside]["id"]):
		turn = _world.objects[beside]["turn"]          # to go on with that sign
	var size := ObjectRegistry.size_of(selected_object, turn)
	for axis: int in [0, 2]:
		if out[axis] == 0:
			at[axis] -= (size[axis] - 1) / 2
		elif out[axis] < 0:
			at[axis] -= size[axis] - 1
	if out.y < 0:
		at.y -= size.y - 1
	var on := "wall" if out.y == 0 else "floor" if out.y > 0 else "ceiling"
	return [at, turn, ObjectRegistry.placed_as(selected_object, on)]

## Why the object cannot go there, or "".
func _trouble_at(wanted: Array) -> String:
	if wanted[2] == "":
		return "goes on: %s" % ", ".join(ObjectRegistry.places_of(selected_object))
	return "" if _object_has_room(wanted[0], wanted[1]) else "no room here"

## Room in the world, and the player not in the way.
func _object_has_room(at: Vector3i, turn: int) -> bool:
	if not _world.has_room(at, {"id": selected_object, "turn": turn}):
		return false
	var player: Node3D = _mode_manager._player if _mode_manager else null
	if not player or not PlacedObjects.collision_of(_ghost_id)[1]:
		return true
	var feet: Vector3 = player.global_position + Vector3.UP * player._feet_height()
	return not AABB(Vector3(at) - Vector3(0.5, 0.0, 0.5), Vector3(ObjectRegistry.size_of(selected_object, turn))).intersects(
		AABB(feet - Vector3(0.35, 0.0, 0.35), Vector3(0.7, 1.7, 0.7)))

func _show_object_ghost(result: Dictionary) -> void:
	var wanted := _object_place(result)
	var id: String = wanted[2] if wanted[2] else ObjectRegistry.placed_as(selected_object, ObjectRegistry.places_of(selected_object)[0])
	if id != _ghost_id:
		_make_ghost(id)
	_object_ghost.transform = ObjectRegistry.transform_of(id, wanted[0], wanted[1])
	_object_ghost.visible = true
	var trouble := _trouble_at(wanted)
	for found: Array in ObjectRegistry.meshes(_object_ghost):
		found[0].material_override = null if trouble == "" else _ghost_look
	if trouble != _object_trouble:
		_object_trouble = trouble
		fits_changed.emit()

func object_trouble() -> String:
	return _object_trouble

func _raycast_cursor() -> Dictionary:
	if not _camera:
		return {}
	var screen := _camera.get_viewport().get_visible_rect().size * 0.5 if aim_from_center \
		else _camera.get_viewport().get_mouse_position()
	var origin := _camera.project_ray_origin(screen)
	var direction := _camera.project_ray_normal(screen)
	var space := _camera.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 200.0,
		1 | PlacedObjects.LARGE | PlacedObjects.SMALL)   # not people
	var result := space.intersect_ray(query)
	if not result.is_empty():
		result["dir"] = direction
	return result

## The cell the ray actually hit. Stepping slightly ALONG THE RAY (not the
## normal) is what makes this reliable on ramps/stairs, whose surface
## normals are diagonal and used to flip the selection into neighbor cells.
func _get_remove_position(result: Dictionary) -> Vector3i:
	var hit: Vector3 = result["position"]
	var n: Vector3 = result["normal"]
	var dir: Vector3 = result.get("dir", -n)
	var inside := hit + dir * 0.02 - n * 0.03
	var cell := Orientations.cell_at(inside)
	if _world.get_block(cell.x, cell.y, cell.z) != Blocks.AIR or _world.object_at(cell) != null:
		return cell
	# grazing hit fell just outside — fall back to the half-normal step
	return Orientations.cell_at(hit - n * 0.5)

## Place into the cell face-adjacent to the hit cell along the dominant
## normal axis — guaranteed to be a neighbor, immune to float jitter.
func _get_place_position(result: Dictionary) -> Vector3i:
	var n: Vector3 = result["normal"]
	var axis := Vector3i.ZERO
	var ax := absf(n.x)
	var ay := absf(n.y)
	var az := absf(n.z)
	if ax >= ay and ax >= az:
		axis = Vector3i(1 if n.x > 0.0 else -1, 0, 0)
	elif ay >= az:
		axis = Vector3i(0, 1 if n.y > 0.0 else -1, 0)
	else:
		axis = Vector3i(0, 0, 1 if n.z > 0.0 else -1)
	return _get_remove_position(result) + axis

# --- ghost preview -------------------------------------------------------

## Ghost = the real shape in its real material, drawn with the see-through ghost shader.
func _refresh_ghost_mesh() -> void:
	_ghost.multimesh.mesh = ShapeRegistry.get_mesh(selected.x)
	_ghost.multimesh.set_instance_custom_data(0, Color(Blocks.drawn_as(selected), 0.0, 0.0, 0.0))

func _set_ghost_alpha(a: float) -> void:
	(_ghost.material_override as ShaderMaterial).set_shader_parameter("alpha", a)

## Bright edge box marking the block DELETE will remove.
func _build_outline_mesh() -> ArrayMesh:
	var half := 0.512  # slightly larger than the cell so lines don't z-fight
	var lo := Vector3(-half, 0.5 - half, -half)
	var hi := Vector3(half, 0.5 + half, half)
	var corners := [
		Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z),
		Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z),
		Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z),
		Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z),
	]
	var edges := [0, 1, 1, 2, 2, 3, 3, 0, 4, 5, 5, 6, 6, 7, 7, 4, 0, 4, 1, 5, 2, 6, 3, 7]
	var pts := PackedVector3Array()
	for e in edges:
		pts.append(corners[e])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	mat.no_depth_test = false
	mesh.surface_set_material(0, mat)
	return mesh

# --- copy menu (hold Tab) --------------------------------------------------

## Samples the aimed block when the hold threshold fires. Stays pending (and
## keeps trying) while the crosshair is over air.
func _try_open_copy() -> void:
	var result := _raycast_cursor()
	if result.is_empty():
		return
	var pos := _get_remove_position(result)
	var block: Vector2i = _world.get_block(pos.x, pos.y, pos.z)
	var object: Variant = _world.object_at(pos)
	if object == null and block == Blocks.AIR:
		return
	_copy_object = _world.objects[object]["id"] if object != null else ""
	_copy_palette = _world.objects[object].get("palette", "") if object != null else ""
	_copy_block = block
	_copy_rot = _world.objects[object]["turn"] if object != null else _world.get_rot(pos.x, pos.y, pos.z)
	_copy_choice = 2  # block + orientation is the common case
	_copy_open = true
	_copy_title.text = ObjectRegistry.label(_copy_object) if _copy_object else Blocks.label(block)
	_update_copy_labels()
	_copy_layer.visible = true
	if _mode_manager:
		_mode_manager.set_frozen(true)  # arrows navigate the menu

func _apply_copy() -> void:
	if _copy_object:
		if _copy_choice != 0:
			object_turn = _copy_rot
		if _copy_choice != 1:
			select_object(ObjectRegistry.chosen_as(_copy_object), _copy_palette)
		return
	match _copy_choice:
		0:
			select_block(_copy_block)
		1:
			_set_rot(_copy_rot)
		2:
			select_block(_copy_block)
			_set_rot(_copy_rot)

func _close_copy() -> void:
	if not _copy_open:
		return
	_copy_open = false
	_copy_layer.visible = false
	if _mode_manager:
		_mode_manager.set_frozen(false)

func _update_copy_labels() -> void:
	for i in _copy_labels.size():
		var current := i == _copy_choice
		_copy_labels[i].theme_type_variation = "ChoiceNow" if current else "Choice"
		_copy_labels[i].text = ("»  %s  «" if current else "%s") % COPY_OPTIONS[i]

func _build_copy_ui() -> void:
	_copy_layer = CanvasLayer.new()
	_copy_layer.visible = false
	add_child(_copy_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -150.0
	panel.offset_right = 150.0
	panel.offset_top = -90.0
	panel.offset_bottom = 90.0
	panel.theme_type_variation = "HoldMenuPanel"
	_copy_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	_copy_title = Label.new()
	_copy_title.theme_type_variation = "GroupTitle"
	_copy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_copy_title)

	vbox.add_child(HSeparator.new())

	for i in COPY_OPTIONS.size():
		var lbl := Label.new()
		lbl.theme_type_variation = "Choice"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(lbl)
		_copy_labels.append(lbl)

	var hint := Label.new()
	hint.text = "↑/↓ choose — release Tab to apply — RMB cancels"
	hint.theme_type_variation = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)

# --- orientation picker (hold R) --------------------------------------------
## A 6x4 grid (top-face rows x spin columns). Hovering a cell applies that
## orientation to the in-world ghost immediately — the ghost IS the preview.
## Click or release R to confirm; RMB restores the previous orientation.

func _open_picker() -> void:
	_picker_open = true
	_picker_prev_rot = cursor_rot
	_picker_layer.visible = true
	_set_ghost_alpha(0.22)  # wireframe-ish: mostly see-through with edges
	_outline.position = _ghost.position
	_outline.visible = tool == Tool.PLACE and _ghost.visible
	_update_picker_labels()
	_picker_had_capture = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if _picker_had_capture:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _mode_manager:
		_mode_manager.set_frozen(true)  # arrows/mouse must not move the character

func _close_picker() -> void:
	if not _picker_open:
		return
	_picker_open = false
	_picker_layer.visible = false
	_set_ghost_alpha(0.55)
	if tool == Tool.PLACE:
		_outline.visible = false
	if _picker_had_capture:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _mode_manager:
		_mode_manager.set_frozen(false)

func _set_rot(r: int) -> void:
	cursor_rot = clampi(r, 0, Orientations.COUNT - 1)
	_update_picker_labels()

func _update_picker_labels() -> void:
	if not _up_label:
		return
	_up_label.text = "%s  ·  %s" % [
		Orientations.UP_NAMES[Orientations.up_index(cursor_rot)],
		SPIN_NAMES[Orientations.spin(cursor_rot)],
	]
	for r in _picker_buttons.size():
		_picker_buttons[r].set_pressed_no_signal(r == cursor_rot)

func _build_picker_ui() -> void:
	_picker_layer = CanvasLayer.new()
	_picker_layer.visible = false
	add_child(_picker_layer)

	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -190.0
	panel.offset_right = 190.0
	panel.offset_top = -150.0
	panel.offset_bottom = 150.0
	panel.theme_type_variation = "HoldMenuPanel"
	_picker_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "ORIENTATION"
	title.theme_type_variation = "SmallTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	_up_label = Label.new()
	_up_label.theme_type_variation = "PanelTitleGold"
	_up_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_up_label)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(grid)

	# header row: corner blank + spin columns
	grid.add_child(Control.new())
	for s in 4:
		var head := Label.new()
		head.text = SPIN_NAMES[s]
		head.theme_type_variation = "GridHeading"
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.custom_minimum_size.x = 58.0
		grid.add_child(head)

	_picker_buttons.resize(Orientations.COUNT)
	for u in Orientations.UPS.size():
		var row_head := Label.new()
		row_head.text = Orientations.UP_NAMES[u]
		row_head.theme_type_variation = "GridHeading"
		grid.add_child(row_head)
		for s in 4:
			var rot := Orientations.make(u, s)
			var btn := Button.new()
			btn.toggle_mode = true
			btn.focus_mode = Control.FOCUS_NONE
			btn.custom_minimum_size = Vector2(58.0, 26.0)
			btn.text = "·"
			# hovering previews the orientation live on the ghost
			btn.mouse_entered.connect(func(): _set_rot(rot))
			btn.pressed.connect(func():
				_set_rot(rot)
				_close_picker()
				_rotate_held = false)
			grid.add_child(btn)
			_picker_buttons[rot] = btn

	var hint := Label.new()
	hint.text = "hover to preview — click or release R to confirm\narrows also work — RMB cancels"
	hint.theme_type_variation = "Hint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(hint)
