class_name MapLink
extends Node
## Lets Claude Desktop see and change the map of the running game, and its policies (PeopleLink). Claude Desktop starts
## tools/map_mcp.py, which passes each request on to here: a line of JSON over a connection
## within this computer only, {"tool": name, "args": {...}}, answered by a line {"ok": bool,
## "text": what to tell Claude, "image": a JPEG in base64, if there is one}.
##
## Not in an exported game, nor headless (the tests start it themselves).

const PORT := 47810
const MINE := "Claude: "                              ## what its steps in the history begin with
const LONGEST := 4000000                              ## bytes in a request
const MOST_READ := 30000                              ## blocks in one read_blocks
const SIGNS := "#abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+*=%@&$?!<>"
const VIEWS := {"south": 0.0, "east": 90.0, "north": 180.0, "west": 270.0}

@export var voxel_world_path: NodePath
@export var player_path: NodePath
@export var mode_manager_path: NodePath
@export var god_camera_path: NodePath
@export var marks_path: NodePath

var _world: Node
var _player: Node3D
var _modes: Node
var _god_camera: Camera3D
var _marks: Marks
var _server := TCPServer.new()
var _peers: Array[StreamPeerTCP] = []
var _heard := {}                                      # peer -> the bytes of a line not all here yet
var _people := PeopleLink.new()
var _busy := false                                    # one at a time: a picture takes a few frames

func _ready() -> void:
	_world = get_node(voxel_world_path)
	_people.world = _world
	_player = get_node(player_path)
	_modes = get_node(mode_manager_path)
	_god_camera = get_node(god_camera_path)
	_marks = get_node(marks_path)
	if OS.is_debug_build() and DisplayServer.get_name() != "headless":
		listen(PORT)

func listen(port: int) -> Error:
	var err := _server.listen(port, "127.0.0.1")
	if err != OK:
		print("Claude cannot reach this game: port %d is taken, perhaps by another one that is running" % port)
	return err

func _process(_delta: float) -> void:
	while _server.is_connection_available():
		var peer := _server.take_connection()
		_peers.append(peer)
		_heard[peer] = PackedByteArray()
	for peer: StreamPeerTCP in _peers.duplicate():
		if _busy:
			return
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_drop(peer)
			continue
		var waiting := peer.get_available_bytes()
		if waiting > 0:
			_heard[peer].append_array(peer.get_data(waiting)[1])
		var end: int = _heard[peer].find(10)
		if end < 0:
			if _heard[peer].size() > LONGEST:
				_drop(peer)
			continue
		var line: String = _heard[peer].slice(0, end).get_string_from_utf8()
		_heard[peer] = _heard[peer].slice(end + 1)
		var json := JSON.new()
		if json.parse(line) != OK or not (json.data is Dictionary) or not (json.data.get("args") is Dictionary):
			_drop(peer)                                      # not from the bridge: a web page trying ports, say
			continue
		_busy = true
		var answer: Dictionary = await answer_to(str(json.data.get("tool")), json.data["args"])
		_busy = false
		peer.put_data((JSON.stringify(answer) + "\n").to_utf8_buffer())

func _drop(peer: StreamPeerTCP) -> void:
	peer.disconnect_from_host()
	_peers.erase(peer)
	_heard.erase(peer)

# --- The tools (described to Claude in tools/map_mcp.py) ----------------------

func answer_to(tool: String, args: Dictionary) -> Dictionary:
	if tool in PeopleLink.TOOLS:
		var answer := _people.answer_to(tool, args)
		if tool == "save_people" and answer["ok"]:
			get_tree().call_group("of_the_game_file", "look_again")
		return answer
	match tool:
		"map_info": return _good(_map_info())
		"list_blocks": return _good(_list_blocks())
		"read_blocks": return _read_blocks(args)
		"read_heights": return _read_heights(args)
		"picture": return await _picture(args)
		"edit_map": return _edit_map(args)
		"undo_edit": return _undo_edit()
		"list_marks": return _good(_list_marks())
		"put_mark": return _put_mark(args)
		"remove_mark": return _remove_mark(args)
		"show_place": return _show_place(args)
		"move_player": return await _move_player(args)
	return _bad("The game has no tool called %s. It may be older than the bridge." % tool)

static func _good(text: String) -> Dictionary:
	return {"ok": true, "text": text}

static func _bad(text: String) -> Dictionary:
	return {"ok": false, "text": text}

func _map_info() -> String:
	var low := Vector3i.MAX
	var high := Vector3i.MIN
	for ck: Vector3i in _world.get_chunk_keys():
		low = low.min(ck * ChunkData.SIZE)
		high = high.max(ck * ChunkData.SIZE + Vector3i.ONE * (ChunkData.SIZE - 1))
	var here := Orientations.cell_at(_player.global_position + Vector3.UP * (_player._feet_height() + 0.1))
	return "\n".join([
		"Map: %s" % _world.display_name(),
		"Blocks lie between %s and %s (rounded out to 16s)." % [_text(low), _text(high)] if low != Vector3i.MAX else "The map is empty.",
		"The player's feet are in cell %s; the view is in %s mode." % [_text(here), ["Explore", "Build", "God"][_modes.mode]],
		_list_marks()] + ([] if _world.missing.is_empty() else [
		"Blocks that are not in the game now, kept and drawn checkered (replace can change them, by these names): %s." % ", ".join(
			_world.missing.keys().map(func(what: String) -> String: return "%d %s" % [_world.missing[what], what]))]))

func _list_blocks() -> String:
	var objects := ObjectRegistry.names().map(func(id: String) -> String:
		var size := ObjectRegistry.size_of(id, 2)
		var places := ObjectRegistry.places_of(id)
		var palettes := ObjectRegistry.palettes_of(id)
		if ObjectRegistry.is_table(id):
			return "%s (1 x 1 x 1; those side by side of one palette are one long table; palette: any material for all of it, or three: top/frame/legs, as fiberglass/steel/steel; %s if not named)" % [
				id, ObjectRegistry.usual_palette(id)]
		if ObjectRegistry.is_board(id):
			return "%s (1 x 1 x 1; those side by side that face the same way are one sign, %d blocks at most; for the step sign. Icons: %s)" % [
				id, int(SweepBoards.setting("max_merge")), ", ".join(SweepBoards.icons())]
		return "%s (%d x %d x %d: x, y, z, facing south%s%s%s)" % [id, size.x, size.y, size.z,
			"; a belt wheel, its axle along x" if Belts.is_wheel(id) else "; a driveshaft, along x, joined to what meets its ends" if PowerLines.is_shaft(id) else "; a gearbox, joined to what meets any of its four sides" if id == PowerLines.GEARBOX else "",
			"; on: %s" % " or ".join(places) if places else "",
			"; palette: %s, or %s if not named" % [", ".join(palettes), ObjectRegistry.usual_palette(id)] if palettes.size() > 1 else ""])
	return "Shapes: %s\nObjects, for the step object: %s\n%s\nMaterials: %s (water, and what else can be walked through: %s)" % [", ".join(MapEdit._shapes()),
		", ".join(objects) if objects else "none yet", _engine_codes(),
		", ".join(MapEdit._materials()), ", ".join(range(MaterialRegistry.known()).filter(
			func(id: int) -> bool: return not MaterialRegistry.collides(id)).map(MaterialRegistry.get_name_of))]

static func _engine_codes() -> String:
	var counts: Array = EngineShape.COUNTS.keys().map(func(layout: String) -> String:
		return "%s %s" % [EngineShape.KINDS[layout], "/".join(EngineShape.COUNTS[layout])])
	var words: Array = ["valves", "cooling", "fuel", "feed", "mount"].map(func(part: String) -> String: return "/".join(EngineShape.CHOICES[part]))
	return "Engines by code, objects too: engine-<layout and cylinders>-<bore in mm>-<valves>-<cooling>-<fuel>-<feed>-<mount>, as %s. Layout: %s (inline, vee, flat); bore: %s; then %s. duty is always with injection; feet stands by itself, bare goes in a machine" % [
		EngineShape.code_of({"layout": "vee", "cylinders": 8, "bore": 10.0, "cooling": "water"}), ", ".join(counts),
		"/".join(EngineShape.BORES.map(func(bore: float) -> String: return str(roundi(bore * 10.0)))), "; ".join(words)]

static func _shown(pictures: Dictionary) -> String:
	return "%s: %s" % [pictures["size"], ", ".join(pictures["icons"].map(func(icon: String) -> String: return icon if icon else "blank"))]

func _read_blocks(args: Dictionary) -> Dictionary:
	var from := MapEdit.read_spot(args.get("from"))
	var to := MapEdit.read_spot(args.get("to"))
	if from == MapEdit.NOWHERE or to == MapEdit.NOWHERE:
		return _bad("from and to have to be [x, y, z] on the map.")
	var box := MapEdit.AABB3i.new(from, to)
	if box.volume() > MOST_READ:
		return _bad("That is %d blocks; at most %d at a time." % [box.volume(), MOST_READ])
	var signs := {}                                    # what -> its sign
	var layers: Array[String] = []
	var last := box.end - Vector3i.ONE
	for y in range(last.y, box.position.y - 1, -1):
		var rows: Array[String] = []
		var empty := true
		for z in range(box.position.z, box.end.z):
			var row := ""
			for x in range(box.position.x, box.end.x):
				var block: Vector2i = _world.get_block(x, y, z)
				if block == Blocks.AIR:
					row += "."
					continue
				empty = false
				var what := Vector3i(block.x, block.y, _world.get_rot(x, y, z))
				if ShapeRegistry.is_full_cube(block.x):
					what.z = 0
				if not signs.has(what):
					if signs.size() == SIGNS.length():
						return _bad("There are too many kinds of block there to show: read a smaller part.")
					signs[what] = SIGNS[signs.size()]
				row += signs[what]
			rows.append("%4d %s" % [z, row])
		layers.append("y %d: nothing" % y if empty else "y %d:\n%s" % [y, "\n".join(rows)])
	var legend: Array[String] = [". air"]
	for what: Vector3i in signs:
		legend.append("%s %s %s%s" % [signs[what], MaterialRegistry.get_name_of(what.y), ShapeRegistry.get_name_of(what.x),
			"" if ShapeRegistry.is_full_cube(what.x) else " rot %d" % what.z])
	var speeds := PowerLines.speeds(_world.objects, _world.object_in)
	for at: Vector3i in _world.objects:
		var object: Dictionary = _world.objects[at]
		var its := ObjectRegistry.cells_of(at, object)
		if its.any(box.has):
			legend.append("object %s, in %s to %s (shown as air), faces %s" % [ObjectRegistry.chosen_as(object["id"]) +
				(" on the %s" % ObjectRegistry.is_on(object["id"]) if ObjectRegistry.is_on(object["id"]) else ""), _text(its[0]), _text(its[-1]),
				ObjectRegistry.FACES[object["turn"]] + (", open" if object.get("open") else "") + (", runs" if object.get("runs") else "") +
				("" if not speeds.has(at) else ", jammed" if speeds[at] == 0.0 else "" if object.get("runs") else ", turns") +
				(", palette %s" % object["palette"] if object.has("palette") else "") +
				(", belt to the one at %s" % _text(object["belt"]) if object.has("belt") else "") +
				(", shows %s" % _shown(object["pictures"]) if object.has("pictures") else "") +
				(", goes through: %s" % "; ".join(object["loop"].map(func(each: Dictionary) -> String:
					return "%d s %s" % [each["seconds"], _shown(each)])) if object.has("loop") else "")])
	return _good("Each row is a z (the number before it), north at the top; its letters are x %d to %d.\n%s\n\n%s" % [
		box.position.x, last.x, "\n".join(legend), "\n".join(layers)])

func _read_heights(args: Dictionary) -> Dictionary:
	var ends: Array[Vector3i] = []
	for what: String in ["from", "to"]:
		var sent: Variant = args.get(what)
		ends.append(MapEdit.read_spot([sent[0], 0, sent[1]]) if sent is Array and sent.size() == 2 else MapEdit.NOWHERE)
	if MapEdit.NOWHERE in ends:
		return _bad("from and to have to be [x, z] on the map.")
	var box := MapEdit.AABB3i.new(ends[0], ends[1])
	var step := maxi(1, ceili(maxf(box.size.x, box.size.z) / 64.0))
	var signs := {}
	var rows: Array[String] = []
	for z in range(box.position.z, box.end.z, step):
		var row := "%4d" % z
		for x in range(box.position.x, box.end.x, step):
			var y: int = _world.surface_y(x, z, MapEdit.HIGHEST, MapEdit.LOWEST)
			if y == _world.NO_SURFACE:
				row += "   . "
				continue
			var mat: int = _world.get_block(x, y, z).y
			# water lies on its bed: say it is there
			if _world.get_block(x, y + 1, z).x != ShapeRegistry.AIR:
				mat = _world.get_block(x, y + 1, z).y
			if not signs.has(mat):
				signs[mat] = SIGNS[1 + signs.size()]
			row += "%4d%s" % [y, signs[mat]]
		rows.append(row)
	var legend := signs.keys().map(func(mat: int) -> String: return "%s %s" % [signs[mat], MaterialRegistry.get_name_of(mat)])
	return _good("The y of the highest solid block (roofs and treetops count), and a letter for what is on top. Each row is a z (first number), north at the top; across is x from %d, every %d. A dot: nothing there.\n%s\n\n%s" % [
		box.position.x, step, ", ".join(legend), "\n".join(rows)])

func _picture(args: Dictionary) -> Dictionary:
	if DisplayServer.get_name() == "headless":
		return _bad("The game is running without a screen, so it cannot draw.")
	var at := MapEdit.read_spot(args.get("at"))
	var view: String = str(args.get("from", "south"))
	if at == MapEdit.NOWHERE or not (view == "above" or VIEWS.has(view)):
		return _bad("It needs at as [x, y, z] on the map, and from as above, south, east, north or west.")
	var across := clampf(float(args.get("across", 30.0)), 4.0, 200.0)
	var window := SubViewport.new()
	window.size = Vector2i(1024, 768)
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(window)
	var camera := Camera3D.new()
	window.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = across
	camera.far = 400.0
	# the usual sky and light, without the mist: the camera is far off
	var sky: WorldEnvironment = _world.get_parent().get_node_or_null("WorldEnvironment")
	if sky:
		camera.environment = sky.environment.duplicate()
		camera.environment.fog_enabled = false
		camera.environment.background_energy_multiplier = 1.0   # dark while the player is in a mine
		camera.environment.ambient_light_energy = _modes._player.AMBIENT
	camera.rotation = Vector3(-PI * 0.5, 0.0, 0.0) if view == "above" else Vector3(deg_to_rad(-40.0), deg_to_rad(VIEWS[view]), 0.0)
	camera.position = Vector3(at) + Vector3.UP * 0.5 + camera.basis.z * 150.0
	camera.current = true
	# the first frame makes it ready; what is drawn in the second is kept
	var cut: Variant = args.get("hide_above")
	_marks.enlarge(maxf(across / 30.0, 1.0))
	await RenderingServer.frame_post_draw
	var slice := _slice.bind(float(cut) if cut is float or cut is int else INF)
	RenderingServer.frame_pre_draw.connect(slice, CONNECT_ONE_SHOT)
	await RenderingServer.frame_post_draw
	var image := window.get_texture().get_image()
	window.queue_free()
	_unslice()
	if not image or image.is_empty():
		return _bad("The game could not draw it.")
	return {"ok": true, "text": "%s, seen from %s, %d blocks across.%s" % [_text(at), view, roundi(across),
		" North is up, east is right." if view == "above" else ""], "image": Marshalls.raw_to_base64(image.save_jpg_to_buffer(0.85))}

## Hide what is above a height, for one frame (in the game's own view too), whatever the
## mode hides now.
func _slice(above: float) -> void:
	MaterialRegistry.set_translucent_pipeline(false)
	if above == INF:
		Cutaway.none()
	else:
		Cutaway.cut(1.0, above + 1.0, 1e6, false, Vector3.ZERO, 0.0)
	RenderingServer.global_shader_parameter_set("voxel_dark", 0.0)
	_set_day(true)

## Back to what the mode hides. In Explore and Build the player sets it every frame.
func _unslice() -> void:
	_marks.enlarge(1.0)
	_modes._reset_shader_globals()
	_set_day(_modes.mode == _modes.Mode.GOD)
	var god: Node = _modes._god
	if god and god.active:
		god._apply_slice()

func _set_day(on: bool) -> void:
	var sun := _modes.get_node_or_null("../Sun") as Sun
	if sun:
		sun.lit = on

func _edit_map(args: Dictionary) -> Dictionary:
	if not (args.get("steps") is Array) or args["steps"].is_empty():
		return _bad("It needs steps, a list.")
	var edit := MapEdit.new(_world)
	var done := edit.run(args["steps"])
	var cells := edit.cells
	var objects := edit.objects
	var joined := edit.joined
	var belts := edit.belts
	var signs := edit.signs
	var error := edit.error
	edit.free()
	if not done:
		return _bad(error)
	var changed := 0
	var low := Vector3i.MAX
	var high := Vector3i.MIN
	for at: Vector3i in cells:
		var block: Vector2i = _world.get_block(at.x, at.y, at.z)
		if Vector3i(block.x, block.y, _world.get_rot(at.x, at.y, at.z)) != cells[at]:
			changed += 1
			low = low.min(at)
			high = high.max(at)
	var before: Dictionary = _world.objects
	var step_name: String = str(args.get("name", "")).left(40)
	_world.edit(MINE + (step_name if step_name else "Edit"), cells, objects.merged(joined))
	var gone := before.keys().filter(func(at: Vector3i) -> bool: return not _world.objects.has(at)).size()
	if changed == 0 and objects.is_empty() and belts == 0 and signs == 0 and gone == 0:
		return _good("Nothing to change: the map was like that already.")
	var freed := _free_player()
	var what := "Changed %d blocks, between %s and %s." % [changed, _text(low), _text(high)] if changed else "Changed no blocks."
	if objects:
		what += " Put %d objects." % objects.size()
	if signs:
		what += " Set %d signs." % signs
	if belts:
		what += " Put on or took off %d belts." % belts
	if gone:
		what += " %d objects that stood there are gone." % gone
	return _good("%s It is one step for undo_edit, and for Ctrl+Z in the game. Not saved: that is up to the person (Ctrl+S).%s" % [
		what, " The player was inside it, and was put on top." if freed else ""])

## Put the player on top if there is a block where it stands now.
func _free_player() -> bool:
	var feet: Vector3 = _player.global_position + Vector3.UP * (_player._feet_height() + 0.1)
	var at := Orientations.cell_at(feet)
	var in_object: Variant = null
	for cell: Vector3i in [at, at + Vector3i.UP]:
		if _world.object_at(cell) != null and PlacedObjects.collision_of(_world.objects[_world.object_at(cell)]["id"])[1]:
			in_object = _world.object_at(cell)
	if in_object == null and not Blocks.is_solid(_world.get_block(at.x, at.y, at.z)) and not Blocks.is_solid(_world.get_block(at.x, at.y + 1, at.z)):
		return false
	var top: int = _world.surface_y(at.x, at.z, MapEdit.HIGHEST, MapEdit.LOWEST)
	if in_object != null:
		top = maxi(top, in_object.y + ObjectRegistry.size_of(_world.objects[in_object]["id"]).y - 1)
	_player._put_feet(Vector3(feet.x, top + 1.02, feet.z))
	_player.reset_physics_interpolation()
	return true

## Only its own: what the owner did since is not Claude's to take back.
func _undo_edit() -> Dictionary:
	var history: UndoRedo = _world.history
	var last := history.get_action_name(history.get_current_action()) if history.has_undo() else ""
	if not last.begins_with(MINE):
		return _bad("The last change to the map was not yours%s, so it stays." % (" but \"%s\"" % last if last else ""))
	history.undo()
	return _good("Took back \"%s\"." % last.trim_prefix(MINE))

func _list_marks() -> String:
	if _world.marks.is_empty():
		return "There are no marks. The person puts one down in Build mode: a double-click on a block with the Look tool, or Tab, then Marker Tool."
	var out: Array[String] = ["Marks:"]
	for id: int in _world.marks:
		var mark: Dictionary = _world.marks[id]
		var at: Vector3i = mark["at"]
		var block: Vector2i = _world.get_block(at.x, at.y, at.z)
		out.append("%d%s, put by %s: in %s, which is %s" % [id, " \"%s\"" % mark["name"] if mark["name"] else "",
			"you" if mark["by"] else "the person", _text(at), _named(block) if block != Blocks.AIR else
			"air, over %s" % _named(_world.get_block(at.x, at.y - 1, at.z))])
	return "\n".join(out)

static func _named(block: Vector2i) -> String:
	return "air" if block == Blocks.AIR else "%s %s" % [MaterialRegistry.get_name_of(block.y), ShapeRegistry.get_name_of(block.x)]

func _put_mark(args: Dictionary) -> Dictionary:
	var at := MapEdit.read_spot(args.get("at"))
	if at == MapEdit.NOWHERE:
		return _bad("at has to be [x, y, z] on the map.")
	return _good("Put mark %d at %s. The person sees it in yellow, as \"Claude\" and its number." % [
		_world.add_mark(at, str(args.get("name", "")).left(40), "Claude"), _text(at)])

## One mark, or several at once: all of them or, if something is wrong, none. The person's own only once they asked.
func _remove_mark(args: Dictionary) -> Dictionary:
	var asked: Variant = args.get("numbers", [args.get("number")])
	if not asked is Array or asked.is_empty():
		return _bad("numbers has to be a list of marks' numbers.")
	var ids: Array[int] = []
	for number: Variant in asked:
		var id := int(number) if number is float or number is int else 0
		if not _world.marks.has(id):
			return _bad("There is no mark %s. Nothing was taken away." % [id if id else number])
		if not _world.marks[id]["by"] and args.get("person_asked") != true:
			return _bad("Mark %d is the person's. It goes only if they asked for that: then say so with person_asked. Nothing was taken away." % id)
		if id not in ids:
			ids.append(id)
	for id in ids:
		_world.remove_mark(id)
	return _good("Took away mark%s %s." % ["" if ids.size() == 1 else "s", ", ".join(ids.map(func(id: int) -> String: return str(id)))])

func _show_place(args: Dictionary) -> Dictionary:
	var at := MapEdit.read_spot(args.get("at"))
	if at == MapEdit.NOWHERE:
		return _bad("at has to be [x, y, z] on the map.")
	if _modes.mode != _modes.Mode.GOD:
		_modes.set_mode(_modes.Mode.GOD)
	_god_camera.look_at_spot(Vector3(at))
	return _good("The game's view now looks at %s, in God mode." % _text(at))

## The person's character, stood in a cell. What was just built is solid only from the next tick on.
func _move_player(args: Dictionary) -> Dictionary:
	var at := MapEdit.read_spot(args.get("at"))
	if at == MapEdit.NOWHERE:
		return _bad("at has to be [x, y, z] on the map: the cell the feet go in.")
	var toward := MapEdit.NOWHERE
	if args.get("look_at") != null:
		toward = MapEdit.read_spot(args["look_at"])
		if toward == MapEdit.NOWHERE:
			return _bad("look_at has to be [x, y, z] on the map.")
	if _world.strip:
		return _bad("The driving strip is open, not a map of blocks.")
	for i in 2:
		await get_tree().physics_frame
	var feet := _standing_in(at)
	if feet == Vector3.INF:
		return _bad("Nobody can stand in %s: it takes a floor at its bottom, and room for 1.7 m. Nothing was moved." % _text(at))
	if _player.car:
		_player.car.let_out()
	if _modes.mode == _modes.Mode.GOD:
		_modes.set_mode(_modes.Mode.EXPLORE)
	_player.stand_at(feet, Vector3(toward) + Vector3.UP * 0.5 if toward != MapEdit.NOWHERE
		else feet - _player.global_basis.z * 5.0 + _player._eyes - Vector3.UP * _player._feet_height())
	return _good("The player stands in %s now%s, in %s mode." % [_text(at),
		", facing %s" % _text(toward) if toward != MapEdit.NOWHERE else "", ["Explore", "Build", "God"][_modes.mode]])

## Where the player's feet would be in this cell, or Vector3.INF if it cannot stand there.
func _standing_in(at: Vector3i) -> Vector3:
	var space := _player.get_world_3d().direct_space_state
	var mask: int = _player.collision_mask & ~(1 << (Townsperson.LAYER - 1))      # people step aside
	var down := PhysicsRayQueryParameters3D.create(Vector3(at) + Vector3.UP * 0.95, Vector3(at) + Vector3.DOWN * 0.1, mask, [_player.get_rid()])
	down.hit_from_inside = true
	var floor_hit := space.intersect_ray(down)
	if floor_hit.is_empty() or floor_hit["normal"].y < 0.5:      # in midair, or in something
		return Vector3.INF
	var body: CollisionShape3D = _player.get_node("Collision")
	var room := PhysicsShapeQueryParameters3D.new()
	room.shape = body.shape
	room.collision_mask = mask
	room.exclude = [_player.get_rid()]
	for up: float in [0.05, 0.25, 0.5]:                          # higher on stairs
		var feet: Vector3 = floor_hit["position"] + Vector3.UP * up
		room.transform = Transform3D(Basis.IDENTITY, feet - Vector3.UP * _player._feet_height() + body.position)
		if space.intersect_shape(room, 1).is_empty():
			return feet
	return Vector3.INF

static func _text(at: Vector3i) -> String:
	return "[%d, %d, %d]" % [at.x, at.y, at.z]
