class_name MaterialRegistry
## The block materials: materials/materials.json and a PNG each, exported by
## VoxelCharacterMaker's editor. Every PNG is a layer of one texture array, so blocks of
## any material share a draw (shaders/voxel_blocks.gdshaderinc). A PNG that
## materials.json does not name gets the default settings.
## Ids are given in the names' order each time the game starts; a saved map keeps names.
## A material a map has and materials/ does not gets an id after those (stand_in), so that the
## map keeps it: solid, checkered, and never offered to build with.

const FOLDER := "res://materials"
const MOST := 128                                    ## MAX_MATERIALS in the shader
const SIZES: Array[float] = [1.0, 2.0, 4.0, 8.0, 16.0]   ## meters a repeat: chunks are 16 across
## Drawn for what is missing: the last layer of the array, which every number past it shows too
## (a layer's number is clamped). No material has this number.
const CHECKERED := MOST - 1
enum Pass { SOLID, CUTOUT, SEE_THROUGH }
const MISSING := {"world_size": 1.0, "on_block": false, "pass": Pass.SOLID, "variation": 0.0, "collides": true}
const PASS_NAMES := {"opaque": Pass.SOLID, "cutout": Pass.CUTOUT, "transparent": Pass.SEE_THROUGH}

static var _names: Array[String] = []                ## by id
static var _ids := {}
static var _known := 0                               ## how many are in materials/; stand-ins come after
static var _settings: Array[Dictionary] = []         ## by id: world_size, on_block, pass, variation, collides
static var _tables := {}                             ## tables()
static var _icons: Array[Texture2D] = []             ## by id
static var _uniforms := {}                           ## what every block shader is given
static var _pass_materials := {}                     ## Pass -> ShaderMaterial

static func _ready_up() -> void:
	if not _names.is_empty():
		return
	var found: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "/materials.json"))
	var file: Dictionary = found if found is Dictionary else {}
	if file.is_empty():
		push_error("materials.json: missing or not JSON")
	var listed := {}
	for entry: Dictionary in file.get("materials", []):
		listed[entry["name"]] = entry
	for picture in ShapeRegistry._files(FOLDER, ".png"):
		if not listed.has(picture):
			listed[picture] = {}
	var names := listed.keys()
	names.sort()
	if names.size() > CHECKERED:
		push_error("%d materials: the block shader has room for %d, the rest are left out" % [names.size(), CHECKERED])
		names.resize(CHECKERED)
	var side := int(file.get("texture_resolution", 512))
	var layers: Array[Image] = []
	for material_name: String in names:
		_ids[material_name] = _names.size()
		_names.append(material_name)
		_settings.append(_checked(material_name, listed[material_name]))
		layers.append(_picture(material_name, side))
		var icon := layers[-1].duplicate() as Image
		icon.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		_icons.append(ImageTexture.create_from_image(icon))
	_known = _names.size()
	layers.append(_checkers(side))
	_uniforms = _make_uniforms(layers)

static func _checked(material_name: String, entry: Dictionary) -> Dictionary:
	var size := float(entry.get("world_size", 1.0))
	if not size in SIZES:
		push_error("material %s: world_size %s is not 1, 2, 4, 8 or 16; drawn at 1" % [material_name, size])
		size = 1.0
	var kind := String(entry.get("pass", "opaque"))
	if not PASS_NAMES.has(kind):
		push_error("material %s: no pass called %s; drawn solid" % [material_name, kind])
		kind = "opaque"
	return {"world_size": size, "on_block": entry.get("uv_mode", "world") == "object",
		"pass": PASS_NAMES[kind], "variation": float(entry.get("variation", 0.15)),
		"collides": bool(entry.get("collides", true))}

## A material's PNG as a layer: magenta, with an error, when it cannot be one.
static func _picture(material_name: String, side: int) -> Image:
	var path := "%s/%s.png" % [FOLDER, material_name]
	var texture := load(path) as Texture2D if ResourceLoader.exists(path) else null
	var img := texture.get_image() if texture else null
	if img and img.is_compressed():
		img.decompress()
	if not img or img.get_size() != Vector2i(side, side):
		push_error("material %s: its PNG is %s, not %d x %d; drawn magenta" % [
			material_name, "missing" if not img else "%d x %d" % [img.get_width(), img.get_height()], side, side])
		img = Image.create(side, side, false, Image.FORMAT_RGBA8)
		img.fill(Color.MAGENTA)
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return img

## Black and magenta squares, 4 to a meter: told from any material by their pattern, not by color alone.
static func _checkers(side: int) -> Image:
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK)
	var square := side / 4
	for x in 4:
		for y in 4:
			if (x + y) % 2:
				img.fill_rect(Rect2i(x * square, y * square, square, square), Color.MAGENTA)
	img.generate_mipmaps()
	return img

static func _make_uniforms(layers: Array[Image]) -> Dictionary:
	var array := Texture2DArray.new()
	array.create_from_images(layers)
	var scale := PackedFloat32Array()
	var on_block := PackedFloat32Array()
	var variation := PackedFloat32Array()
	for list: PackedFloat32Array in [scale, on_block, variation]:
		list.resize(MOST)
	scale.fill(1.0)
	for id in _settings.size():
		scale[id] = 1.0 / _settings[id]["world_size"]
		on_block[id] = 1.0 if _settings[id]["on_block"] else 0.0
		variation[id] = _settings[id]["variation"]
	return {"mat_albedo": array, "mat_uv_scale": scale, "mat_uv_object": on_block, "mat_variation": variation}

## How many ids there are, the stand-ins' included.
static func count() -> int:
	_ready_up()
	return _names.size()

## How many of them there are materials for: what there is to build with.
static func known() -> int:
	_ready_up()
	return _known

static func is_missing(id: int) -> bool:
	return id >= known()

## The id of a material there is no picture for.
static func stand_in(material_name: String) -> int:
	_ready_up()
	if not _ids.has(material_name):
		_ids[material_name] = _names.size()
		_names.append(material_name)
		_settings.append(MISSING)
		_tables = {}
	return _ids[material_name]

## -1 when there is no such material.
static func get_id(material_name: String) -> int:
	_ready_up()
	return _ids.get(material_name, -1)

static func get_name_of(id: int) -> String:
	_ready_up()
	return _names[id]

## For people: "Stone Block".
static func label(id: int) -> String:
	return get_name_of(id).capitalize() + (" (missing)" if is_missing(id) else "")

## What a chunk asks of every block, as tables by id: each material's pass, 1 for one that
## is solid to the touch, and 1 for one a full cube of which hides what is behind it.
static func tables() -> Dictionary:
	_ready_up()
	if _tables.is_empty():
		var passes := PackedByteArray()
		var solid := PackedByteArray()
		var hiding := PackedByteArray()
		for of in _settings:
			passes.append(of["pass"])
			solid.append(1 if of["collides"] else 0)
			hiding.append(1 if of["collides"] and of["pass"] == Pass.SOLID else 0)
		_tables = {"passes": passes, "solid": solid, "hiding": hiding}
	return _tables

static func collides(id: int) -> bool:
	_ready_up()
	return _settings[id]["collides"]

## Its picture, small, for a button. None for a stand-in.
static func get_icon(id: int) -> Texture2D:
	return null if is_missing(id) else _icons[id]

# --- drawing ----------------------------------------------------------------

## A material that draws blocks with one of the block shaders: the blocks' own number
## (INSTANCE_CUSTOM.x) says which of these materials each is in.
static func make(shader: String) -> ShaderMaterial:
	_ready_up()
	var out := ShaderMaterial.new()
	out.shader = load("res://shaders/%s.gdshader" % shader)
	for uniform: String in _uniforms:
		out.set_shader_parameter(uniform, _uniforms[uniform])
	return out

## What draws every block of a pass.
static func pass_material(kind: Pass) -> ShaderMaterial:
	if _pass_materials.is_empty():
		_pass_materials[Pass.SOLID] = make("voxel_blocks_opaque")
		_pass_materials[Pass.CUTOUT] = make("voxel_blocks_opaque")
		_pass_materials[Pass.CUTOUT].set_shader_parameter("cutout", true)
		# See-through blocks draw twice: how near they are, then their color, which so
		# shows only the nearest of their faces and none of those between two of them.
		# Below 0, so that anything else see-through is drawn over them, and above the
		# soft cutaway's walls, which are seen through them.
		var depth := make("voxel_blocks_depth")
		depth.render_priority = -2
		depth.next_pass = make("voxel_blocks_see_through")
		depth.next_pass.render_priority = -1
		_pass_materials[Pass.SEE_THROUGH] = depth
	return _pass_materials[kind]

## Solid and cutout blocks are drawn in the opaque pipeline as a rule, and in the
## see-through one only while the soft cutaway shows. What a material is set to stays.
static func set_translucent_pipeline(on: bool) -> void:
	var shader := load("res://shaders/%s.gdshader" % ("voxel_blocks_soft" if on else "voxel_blocks_opaque")) as Shader
	for kind: Pass in [Pass.SOLID, Pass.CUTOUT]:
		var mat := pass_material(kind)
		if mat.shader != shader:
			mat.shader = shader
			mat.render_priority = -3 if on else 0
