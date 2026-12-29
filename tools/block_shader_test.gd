extends SceneTree
## Checks the block shader (shaders/voxel_blocks_opaque.gdshader) and takes pictures of
## it: phase 1, step 1 in docs/INTEGRATION.md. Needs a screen (or xvfb-run), not
## --headless, which draws nothing. From this project's folder:
##
##   godot --path . --script res://tools/block_shader_test.gd -- <folder for the pictures>
##
## The checks draw a block of 8 x 8 x 8 cubes straight on, with the light off and one
## pixel to a texel. Each side must then be the PNG itself, repeated 2 x 2: that is
## the repeat, the way up, no mirroring and no seam between blocks, all at once.

const SHADER := "res://shaders/voxel_blocks_opaque.gdshader"
const MAX_MATERIALS := 128
const SIDES := {"+X": Vector3.RIGHT, "-X": Vector3.LEFT, "+Y": Vector3.UP,
	"-Y": Vector3.DOWN, "+Z": Vector3.BACK, "-Z": Vector3.FORWARD}
## The wall in the pictures, from the top row down: b brick, s stone, o oak.
const WALL: Array[String] = ["bbbbbbbb", "bbbbbsbb", "bssbbbbb", "bsssbbob",
	"bbssbooo", "bbbbbooo", "sbbbbboo", "ssssssss"]
const NEW_NAMES := {"b": "brick", "s": "stone-block", "o": "oak-plank", "g": "grass"}
const OLD_NAMES := {"b": "brick.cube", "s": "stone.cube", "o": "oak-plank.cube", "g": "grass.cube"}

var _cube: Mesh
var _failed := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args() else ""
	var scene := (load("res://shapes/cube.glb") as PackedScene).instantiate()
	_cube = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	scene.free()

	await _check_sides()
	await _check_ids()
	await _check_shades()
	await _check_light()
	print("block shader: ", "all checks passed" if _failed == 0 else "%d FAILED" % _failed)
	if folder:
		DirAccess.make_dir_recursive_absolute(folder)
		await _take_pictures(folder)
	quit(mini(_failed, 1))

func _expect(ok: bool, what: String) -> void:
	print("  ok      " if ok else "  FAILED  ", what)
	if not ok:
		_failed += 1

# --- checks -----------------------------------------------------------------

func _check_sides() -> void:
	var noise := _noise(256)
	var expected := Image.create(512, 512, false, Image.FORMAT_RGB8)
	for at: Vector2i in [Vector2i(0, 0), Vector2i(256, 0), Vector2i(0, 256), Vector2i(256, 256)]:
		expected.blit_rect(noise, Rect2i(0, 0, 256, 256), at)
	var look := {"world_size": 4.0}
	for turned in [false, true]:
		for side: String in SIDES:
			var got := await _side(_material([noise], [look], true), _solid(turned), side)
			_expect(_worst(got, expected) <= 3, "%s side is the PNG, 2 x 2%s (worst pixel off by %d of 255)" % [
				side, ", every block turned" if turned else "", _worst(got, expected)])
	# The same check must fail for the design's own formula, or it checks nothing.
	var as_written := _material([noise], [look], true, func(code: String) -> String:
		return code.replace(", -p.y)", ", p.y)"))
	var wrong := await _side(as_written, _solid(false), "+Z")
	wrong.flip_y()
	_expect(_worst(wrong, expected) <= 3, "the design's formula as written is upside down")

func _check_ids() -> void:
	var pictures: Array[Image] = []
	var looks: Array[Dictionary] = []
	var cells: Array[Dictionary] = []
	for id in MAX_MATERIALS:
		var picture := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		picture.fill(Color8(id * 2, 255 - id * 2, id * 37 % 256))
		pictures.append(picture)
		looks.append({})
		cells.append({"cell": Vector3i(id % 16 - 8, id / 16, 3), "mat": id})
	var got := await _side(_material(pictures, looks, true), cells, "+Z", 16.0)
	var wrong := 0
	for id in MAX_MATERIALS:
		# 32 pixels a block; the view's middle is 4 m up and half a block left
		var c := got.get_pixel(id % 16 * 32 + 16, 256 + 4 * 32 - (id / 16 * 32 + 16))
		var want := pictures[id].get_pixel(0, 0)
		if maxi(absi(c.r8 - want.r8), maxi(absi(c.g8 - want.g8), absi(c.b8 - want.b8))) > 2:
			wrong += 1
	_expect(wrong == 0, "material numbers 0 to %d reach the shader whole (%d wrong)" % [MAX_MATERIALS - 1, wrong])

func _check_shades() -> void:
	var white := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	white.fill(Color(0.5, 0.5, 0.5))
	var mat := _material([white], [{"variation": 1.0}], true)
	var straight := await _side(mat, _solid(false), "+Z")
	var turned := await _side(mat, _solid(true), "+Z")
	_expect(_worst(straight, turned) == 0, "a block's shade does not change when it is turned")
	# 12% either way of this gray is only about 15 steps of 255, so 64 blocks share them
	var uneven := 0
	var shades := {}
	for y in 8:
		for x in 8:
			var block := straight.get_region(Rect2i(x * 64 + 1, y * 64 + 1, 62, 62))
			var flat := block.duplicate() as Image
			flat.fill(block.get_pixel(0, 0))
			uneven += 1 if _worst(block, flat) > 0 else 0
			shades[block.get_pixel(0, 0).r8] = true
	_expect(uneven == 0 and shades.size() > 8, "one shade to a block, %d shades in 64 blocks" % shades.size())

## In the light's brightest band a color must come out as itself, times lit_tint.
func _check_light() -> void:
	var worst := 0
	for color: Color in [Color8(128, 78, 64), Color8(60, 60, 60), Color8(210, 213, 218)]:
		var picture := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		picture.fill(color)
		var mat := _material([picture], [{}])
		mat.set_shader_parameter("lit_tint", Color.WHITE)
		var got := (await _side(mat, _solid(false), "+Z", 8.0, true)).get_pixel(256, 256)
		worst = maxi(worst, maxi(absi(got.r8 - color.r8), maxi(absi(got.g8 - color.g8), absi(got.b8 - color.b8))))
	_expect(worst <= 2, "fully lit, a color is drawn as it is in its PNG (off by %d of 255)" % worst)

## Every cell of an 8 x 8 x 8 solid, its blocks all one way up or each turned another way.
func _solid(turned: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in 512:
		out.append({"cell": Vector3i(i % 8 - 4, i / 64, i / 8 % 8 - 4), "mat": 0,
			"rot": i * 7 % Orientations.COUNT if turned else 0})
	return out

## The solid seen straight on from one side, `meters` across, with walls the right way up.
func _side(mat: ShaderMaterial, cells: Array[Dictionary], side: String, meters := 8.0,
		sun := false) -> Image:
	var view := _view(Vector2i(512, 512))
	view.add_child(_blocks(cells, mat))
	var dir: Vector3 = SIDES[side]
	var up := Vector3.UP
	if dir.y != 0.0:
		up = Vector3.FORWARD if dir.y > 0.0 else Vector3.BACK
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = meters
	var middle := Vector3(-0.5, 4.0, -0.5)
	camera.look_at_from_position(middle + dir * 20.0, middle, up)
	if sun:                                    # shining the way the camera looks
		var light := DirectionalLight3D.new()
		view.add_child(light)
		light.basis = camera.basis
	return await _shot(view)

func _noise(side: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var bytes := PackedByteArray()
	for i in side * side * 3:
		bytes.append(rng.randi() % 256)
	return Image.create_from_data(side, side, false, Image.FORMAT_RGB8, bytes)

## The largest difference in any channel of any pixel, 0 to 255.
func _worst(a: Image, b: Image) -> int:
	return int(a.compute_image_metrics(b, false)["max"])

# --- pictures ---------------------------------------------------------------

func _take_pictures(folder: String) -> void:
	var pictures: Array[Image] = []
	var looks: Array[Dictionary] = []
	var order := NEW_NAMES.keys()
	for key: String in order:
		pictures.append((load("res://materials/%s.png" % NEW_NAMES[key]) as Texture2D).get_image())
		looks.append(_settings(NEW_NAMES[key]))
	var mat := _material(pictures, looks)
	var wall: Array[Dictionary] = []
	for y in 8:
		for x in 8:
			wall.append({"cell": Vector3i(x - 4, 7 - y, 0), "mat": order.find(WALL[y][x])})
	var from := Vector3(-3.2, 5.2, 10.5)
	var middle := Vector3(-0.4, 3.9, 0.0)
	await _picture(folder, "wall_new", [_blocks(wall, mat)], from, middle)
	await _picture(folder, "wall_new_close", [_blocks(wall, mat)], Vector3(-1.6, 4.6, 4.6), Vector3(0.0, 4.0, 0.0))

	await _picture(folder, "wall_old", [_old_blocks(wall, order)], from, middle)

	# A corner of a yard through the game's own camera (CameraRig in main.tscn).
	var yard: Array[Dictionary] = []
	for x in range(-13, 14):
		for z in range(-13, 13):
			var floor_of := "o" if x > -5 and x < 6 and z > -6 and z < 2 else "g"
			yard.append({"cell": Vector3i(x, 0, z), "mat": order.find(floor_of)})
	for x in range(-5, 7):
		for y in range(1, 5):
			yard.append({"cell": Vector3i(x, y, -6), "mat": order.find("s" if y == 1 else "b")})
	for z in range(-5, 2):
		for y in range(1, 3):
			yard.append({"cell": Vector3i(-5, y, z), "mat": order.find("s" if y == 1 else "b")})
	var out := Vector3(0.0, sin(deg_to_rad(35.0)), cos(deg_to_rad(35.0)))
	await _picture(folder, "yard_new", [_blocks(yard, mat)], out * 18.0, Vector3.ZERO, Vector2i(1600, 900), 0.0)
	await _picture(folder, "yard_old", [_old_blocks(yard, order)], out * 18.0, Vector3.ZERO, Vector2i(1600, 900), 0.0)

	# One sign over each side of a cube of 2 x 2 x 2 blocks, all six sides in two views.
	var sign_mat := _material([_sign_picture()], [{"world_size": 2.0}])
	var cube: Array[Dictionary] = []
	for i in 8:
		cube.append({"cell": Vector3i(i % 2, i / 4, i / 2 % 2), "mat": 0, "rot": i * 7 % Orientations.COUNT})
	var center := Vector3(0.5, 1.0, 0.5)
	await _picture(folder, "sign_above", [_blocks(cube, sign_mat)], center + Vector3(-3.1, 2.7, 3.6), center)
	await _picture(folder, "sign_below", [_blocks(cube, sign_mat)], center + Vector3(3.1, -2.7, -3.6), center)

	# The same six turned blocks, with the material laid across blocks and laid on each.
	for on_block in [false, true]:
		var row: Array[Dictionary] = []
		for i in 6:
			row.append({"cell": Vector3i(i - 3, 0, 0), "mat": 0, "rot": [0, 16, 4, 20, 8, 12][i]})
		var turn_mat := _material([_sign_picture()], [{"world_size": 1.0, "on_block": on_block}])
		await _picture(folder, "turned_on_block" if on_block else "turned_world",
			[_blocks(row, turn_mat)], Vector3(-1.6, 1.9, 6.0), Vector3(-0.5, 0.5, 0.0), Vector2i(1500, 480), 24.0)

## The same blocks as the game draws them today, from blocks/. Goes when blocks/ does.
func _old_blocks(cells: Array[Dictionary], order: Array) -> Node3D:
	var out := Node3D.new()
	for block in cells:
		var one := MeshInstance3D.new()
		one.mesh = BlockRegistry.get_mesh(BlockRegistry.get_id(OLD_NAMES[order[block["mat"]]]))
		one.position = Vector3(block["cell"])
		out.add_child(one)
	return out

## A picture in the game's own sun and sky, taken from its main scene. With `fov` 0 it is
## flat, 14 m tall, as the game's camera is.
func _picture(folder: String, title: String, things: Array, from: Vector3, to: Vector3,
		size := Vector2i(1200, 1000), fov := 50.0) -> void:
	var view := _view(size)
	view.msaa_3d = Viewport.MSAA_4X
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	for part in ["WorldEnvironment", "Sun"]:
		var node := game.get_node(part)
		node.owner = null
		game.remove_child(node)
		view.add_child(node)
	game.free()
	for thing: Node3D in things:
		view.add_child(thing)
	var camera := Camera3D.new()
	view.add_child(camera)
	if fov > 0.0:
		camera.fov = fov
	else:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 14.0
	camera.look_at_from_position(from, to)
	(await _shot(view)).save_png(folder.path_join(title + ".png"))

## An F and an arrow up on a pale tile: anything mirrored, turned or upside down shows.
func _sign_picture() -> Image:
	var img := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	img.fill(Color8(70, 90, 140))
	img.fill_rect(Rect2i(16, 16, 480, 480), Color8(225, 220, 205))
	var ink := Color8(40, 40, 60)
	img.fill_rect(Rect2i(80, 100, 56, 312), ink)
	img.fill_rect(Rect2i(80, 100, 170, 56), ink)
	img.fill_rect(Rect2i(80, 226, 130, 52), ink)
	var arrow := Color8(200, 110, 30)
	img.fill_rect(Rect2i(342, 200, 48, 212), arrow)
	for y in 110:
		img.fill_rect(Rect2i(366 - y * 3 / 4, 100 + y, y * 3 / 2, 1), arrow)
	return img

func _settings(material_name: String) -> Dictionary:
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://materials/materials.json"))
	for entry: Dictionary in file["materials"]:
		if entry["name"] == material_name:
			return {"world_size": entry["world_size"], "on_block": entry["uv_mode"] == "object",
				"variation": entry["variation"]}
	return {}

# --- drawing ----------------------------------------------------------------

## The shader with a layer for each picture. A look may have world_size, on_block and
## variation. `unlit` leaves the light out, so what is drawn is the material's own color.
func _material(pictures: Array[Image], looks: Array[Dictionary], unlit := false, change := Callable()) -> ShaderMaterial:
	var layers: Array[Image] = []
	for picture in pictures:
		var layer := picture.duplicate() as Image
		layer.convert(Image.FORMAT_RGBA8)
		layer.generate_mipmaps()
		layers.append(layer)
	var array := Texture2DArray.new()
	array.create_from_images(layers)
	var scale := PackedFloat32Array()
	var on_block := PackedFloat32Array()
	var variation := PackedFloat32Array()
	for list: PackedFloat32Array in [scale, on_block, variation]:
		list.resize(MAX_MATERIALS)
	for i in looks.size():
		scale[i] = 1.0 / float(looks[i].get("world_size", 1.0))
		on_block[i] = 1.0 if looks[i].get("on_block", false) else 0.0
		variation[i] = looks[i].get("variation", 0.0)
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER)
	if unlit or change.is_valid():
		var code := mat.shader.code
		if unlit:
			code = code.replace("ambient_light_disabled;", "ambient_light_disabled, unshaded;").replace("for_light(", "(")
		if change.is_valid():
			var inc := (load("res://shaders/voxel_blocks.gdshaderinc") as ShaderInclude).code
			code = code.replace("#include \"res://shaders/voxel_blocks.gdshaderinc\"", change.call(inc))
		mat.shader = Shader.new()
		mat.shader.code = code
	mat.set_shader_parameter("shadow_strength", 0.4)       # as BlockRegistry sets it
	mat.set_shader_parameter("mat_albedo", array)
	mat.set_shader_parameter("mat_uv_scale", scale)
	mat.set_shader_parameter("mat_uv_object", on_block)
	mat.set_shader_parameter("mat_variation", variation)
	return mat

## Cubes in one MultiMesh, each {"cell", "mat", "rot" (0 if not given)}.
func _blocks(cells: Array[Dictionary], mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _cube
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, Orientations.block_transform(cells[i].get("rot", 0), Vector3(cells[i]["cell"])))
		mm.set_instance_custom_data(i, Color(float(cells[i]["mat"]), 0.0, 0.0, 0.0))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = mat
	return out

func _view(size: Vector2i) -> SubViewport:
	var view := SubViewport.new()
	view.size = size
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	return view

func _shot(view: SubViewport) -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	view.queue_free()
	return img
