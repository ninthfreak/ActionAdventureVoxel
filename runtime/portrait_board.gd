class_name PortraitBoard
extends Node3D

## A portrait hung on the wall, placed like a block, and placed portraits join into one larger one (owner, 2026-12:
## "Similar to the sign, I'd like a 1x2 (tall orientation) and 2x2 placements of these to work as a single unit,
## creating one giant portrait"; SPEC.md section 7.13). Three shapes (Portrait.SHAPES): one block, two tall, two by
## two. Each kept portrait is painted in all three (Portrait.paint), so a larger one is a painting of its own, not one
## block's picture stretched. A game copies this file in, with nothing else: the pictures are PNGs the editor exported.
##
##   PortraitBoard.load_roster("res://portraits.json")   the game: the portraits the editor exported (once)
##   PortraitBoard.use({"officer": {"1x1": png bytes, ...}})   the editor: its own pictures
##   PortraitBoard.make("officer")      one block's portrait (make("officer", "2x2") for a joined one put back)
##   join_above(top) / join_right(right)   two placed boards joined into one: one block with one above it is two
##                                  tall; two of those side by side are two by two; nothing else joins. The joined
##                                  board shows this one's portrait (the lower, or the one at the viewer's left), as
##                                  the static sign keeps its left one's settings. The caller frees the other.
##   split_at(cell)                 the block in this cell (Vector2i: across, up) was broken; what is left stays
##                                  joined where the rules allow (from two by two: the other column, two tall, and a
##                                  single block). Returns the new boards, for the caller to add; this one becomes one of the pieces.
##   to_dict() / from_dict(d)       what the game saves
##   haunted = 1; follow(player)    the eyes follow the player (0, the default, still): owner, 2026-12, "At 1, the eyes
##                                  follow the player". The editor painted the eyes at Portrait.EYE_LOOKS from the
##                                  same figure; each frame the board blends the two nearest to where the node is,
##                                  side to side only. A portrait painted without them stays still.
##
## The look is the picture panel block's (BlockShape "picture_panel") round the whole outline: a board 1/32 of a block
## thick against the back of the cell, and a raised edge 3/32 wide standing 1/32 out of it, so 6.25 cm deep, and one
## block's board looks the same as the block. The picture lies on the front of both, its painted frame on the raised
## edge (Portrait.BORDER is the edge's width). A board does nothing each frame unless it is haunted and follows a node.
##
## The node's origin is at the middle of the floor of its bottom block at the viewer's left; the board is at the
## cell's back (Godot +z), its face toward -z; further blocks go toward -x (the viewer's right, as the static sign's)
## and up, a block a meter.
##
## Everything it draws is in one child node, Parts, and a build (a join, a split, a new setting) makes only that
## again: what the game adds to the node (a collider, a light) stays. The node can move or change length on a join
## or a split, so fitting such a thing to it is the game's.

const VERSION := 1
const PARTS := "Parts"                  ## the one child it draws into
const INDEX_FILE := "portraits.json"
const FOLDER := "portraits"                    ## beside the index: portraits/<id>/<shape>.png
const EDGE := BlockShape.PICTURE_EDGE
const BOARD := BlockShape.PICTURE_BOARD
const RAISE := BlockShape.PICTURE_RAISE
## The picture to show when a portrait has none in this shape (one kept before the shapes were painted): the nearest
## shape's, cut to fit (cover: the middle across, the top down).
const NEAREST := {"1x1": ["2x2", "1x2"], "1x2": ["2x2", "1x1"], "2x2": ["1x1", "1x2"]}
const MISSING_COLOR := "warm gray 3"           ## a board whose portrait is not in the roster
const EYES_SUFFIX := "_eyes"                   ## portraits/<id>/<shape>_eyes.png: the eyes at each look, side by side
const HAUNTED_LEVELS := 2                      ## 0 still, 1 the eyes follow
## The picture with its eye patches; the patch is faded into the picture over its edge (Portrait.EYE_MARGIN pixels,
## the same in both), so its edge does not show where the picture is drawn smaller.
const SHADER := """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D eyes : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_picture = false;
uniform vec3 missing : source_color = vec3(0.5);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);
uniform bool haunted = false;
uniform vec4 eye_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 eye_pixels = vec2(1.0);
uniform float eye_margin = 3.0;
uniform float frames = 13.0;
uniform float look = 6.0;

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 color = has_picture ? texture(picture, uv).rgb : missing;
	if (has_picture && haunted) {
		vec2 e = (uv - eye_rect.xy) / eye_rect.zw;
		if (e.x >= 0.0 && e.y >= 0.0 && e.x <= 1.0 && e.y <= 1.0) {
			vec2 inside = clamp(e, 0.5 / eye_pixels, 1.0 - 0.5 / eye_pixels);
			float k = clamp(look, 0.0, frames - 1.0);
			float k0 = floor(k);
			float k1 = min(k0 + 1.0, frames - 1.0);
			vec3 a = texture(eyes, vec2((k0 + inside.x) / frames, inside.y)).rgb;
			vec3 b = texture(eyes, vec2((k1 + inside.x) / frames, inside.y)).rgb;
			vec2 edge = min(e, 1.0 - e) * eye_pixels / eye_margin;
			color = mix(color, mix(a, b, smoothstep(0.35, 0.65, k - k0)), clamp(min(edge.x, edge.y), 0.0, 1.0));
		}
	}
	ALBEDO = color;
	ROUGHNESS = 0.85;
}
"""

## id -> {shape: a PNG's bytes, or the path of one}.
static var roster: Dictionary = {}
## id -> {shape: {"strip": a PNG's bytes or the path of one, "rect": Rect2i in that shape's picture, "face": degrees}}.
static var eyes: Dictionary = {}
static var _cache: Dictionary = {}
static var _shader: Shader

var portrait := ""
var shape := "1x1"
## 0: still. 1: the eyes follow the node given to follow().
var haunted := 0:
	set(level):
		haunted = clampi(level, 0, HAUNTED_LEVELS - 1)
		_paint()
var _face: MeshInstance3D
var _parts: Node3D                         # everything it draws, in one child: a build frees only this
var _target: Node3D
var _look := -1.0                             # the frame last shown, so a still player costs nothing
var _eye := {}                                 # the shown picture's eyes: "rect" (Rect2i), "face", "size" (Vector2i)


static func make(portrait_id: String, in_shape: String = "1x1") -> PortraitBoard:
	var b := PortraitBoard.new()
	b.portrait = portrait_id
	b.shape = in_shape if in_shape in Portrait.SHAPES else "1x1"
	b._build()
	return b


## Blocks across and up.
func size() -> Vector2i:
	return Portrait.blocks_of(shape)


## The cells it covers (across, up), the bottom block at the viewer's left first.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := size()
	for up in s.y:
		for across in s.x:
			out.append(Vector2i(across, up))
	return out


## Where a cell's block is, from the origin (the middle of its floor).
static func cell_offset(cell: Vector2i) -> Vector3:
	return Vector3(-cell.x, cell.y, 0)


## Show another portrait.
func set_portrait(id: String) -> void:
	portrait = id
	_paint()


## The node the eyes follow when haunted (the player, or the camera); null for none.
func follow(target: Node3D) -> void:
	_target = target
	_paint()


## Where the eyes look (Portrait.EYE_LOOKS' place, 0 to the last, between two faded) for something at `world`:
## the face's turn against how far it is to the side, seen from the eyes on the board, side to side only. Behind
## the board: straight out.
func look_at_point(world: Vector3) -> float:
	var looks := Portrait.EYE_LOOKS
	var mid := (looks.size() - 1) / 2.0
	if _eye.is_empty():
		return mid
	var local := (global_transform if is_inside_tree() else transform).affine_inverse() * world - eye_point()
	if local.z > -0.001:
		return (Portrait.look_toward(float(_eye["face"]), 0.0) - looks[0]) / (looks[1] - looks[0])
	var toward := rad_to_deg(atan2(-local.x, -local.z))   # + toward the viewer's right (-x)
	return (Portrait.look_toward(float(_eye["face"]), toward) - looks[0]) / (looks[1] - looks[0])


## The middle of the eyes on the board, in the board's space (the front of the picture).
func eye_point() -> Vector3:
	if _eye.is_empty():
		return Vector3.ZERO
	var r: Rect2i = _eye["rect"]
	var picture: Vector2i = _eye["size"]
	var m := _material()
	var uv := (Vector2(r.position) + Vector2(r.size) / 2.0) / Vector2(picture)
	var on: Vector2 = (uv - m.get_shader_parameter("uv_offset")) / m.get_shader_parameter("uv_scale")   # on the board
	var s := size()
	return Vector3(0.5 - on.x * s.x, (1.0 - on.y) * s.y, 0.5 - BOARD)


func _process(_delta: float) -> void:
	if _eye.is_empty() or not is_instance_valid(_target):
		set_process(false)                       # Godot starts it for any node with a _process: nothing to do
		return
	if not _target.is_inside_tree() or not is_inside_tree():
		return                                   # the player is out of the scene for now: the eyes stay as they are
	var look := look_at_point(_target.global_position)
	if look != _look:
		_look = look
		_material().set_shader_parameter("look", look)


# ---------------------------------------------------------------------------------------------------- joining

## The board above this one joins it: one block and one block make two tall. False for anything else.
func join_above(top: PortraitBoard) -> bool:
	if top == null or top == self or shape != "1x1" or top.shape != "1x1":
		return false
	shape = "1x2"
	_build()
	return true


## The board at this one's right (the viewer's) joins it: two tall and two tall make two by two. False for anything
## else.
func join_right(right: PortraitBoard) -> bool:
	if right == null or right == self or shape != "1x2" or right.shape != "1x2":
		return false
	shape = "2x2"
	_build()
	return true


## The block in this cell was broken. Two tall leaves one block (this board, moved up if the bottom went); two by two
## leaves the other column two tall (this board, moved across if its first column went) and the other block of the
## broken column alone (a new board, returned, placed where it was under this one's parent; the caller adds it there, as
## for the signs). Breaking a single block leaves this board as it is: the caller frees it. The pieces keep the portrait.
func split_at(cell: Vector2i) -> Array[PortraitBoard]:
	var out: Array[PortraitBoard] = []
	if not cell in cells() or shape == "1x1":
		return out
	var was := transform
	if shape == "1x2":
		shape = "1x1"
		transform = was * Transform3D(Basis(), cell_offset(Vector2i(0, 1 - cell.y)))
		_build()
		return out
	var lone := PortraitBoard.make(portrait)
	lone.haunted = haunted
	lone.follow(_target)
	lone.transform = was * Transform3D(Basis(), cell_offset(Vector2i(cell.x, 1 - cell.y)))
	shape = "1x2"
	transform = was * Transform3D(Basis(), cell_offset(Vector2i(1 - cell.x, 0)))
	_build()
	out.append(lone)
	return out


# ---------------------------------------------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {"version": VERSION, "portrait": portrait, "shape": shape, "haunted": haunted}


func from_dict(d: Dictionary) -> bool:
	if not String(d.get("shape", "")) in Portrait.SHAPES:
		return false
	portrait = String(d.get("portrait", ""))
	shape = String(d["shape"])
	var level: Variant = d.get("haunted", 0)
	haunted = int(level) if level is int or level is float else 0
	_build()
	return true


# ---------------------------------------------------------------------------------------------------- the pictures

## Use these pictures (the editor gives the game file's: GameFile.portrait_roster) and their eyes
## (GameFile.portrait_eyes).
static func use(pictures: Dictionary, eye_patches: Dictionary = {}) -> void:
	roster = pictures
	eyes = eye_patches


## Load what the editor exported: the index (portraits.json: each id and the shapes it has, and its eyes) and, beside
## it, portraits/<id>/<shape>.png and <shape>_eyes.png, each loaded when a board first shows it. How many portraits,
## or -1 if the index could not be read.
static func load_roster(index_path: String) -> int:
	var text := FileAccess.get_file_as_string(index_path)
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not data is Dictionary or not data.get("portraits") is Dictionary:
		return -1
	var folder := index_path.get_base_dir().path_join(FOLDER)
	var out := {}
	for id in data["portraits"]:
		var shapes: Variant = data["portraits"][id]
		if not shapes is Array:
			continue
		var entry := {}
		for s in shapes:
			if String(s) in Portrait.SHAPES:
				entry[String(s)] = folder.path_join(String(id)).path_join(String(s) + ".png")
		if not entry.is_empty():
			out[String(id)] = entry
	var patches := {}
	var listed: Variant = data.get("eyes", {})
	for id in (listed if listed is Dictionary else {}):
		var entry := {}
		var shapes: Variant = listed[id]
		for s in (shapes if shapes is Dictionary else {}):
			var e: Variant = shapes[s]
			if not String(s) in Portrait.SHAPES or not e is Dictionary or not e.get("rect") is Array \
					or (e["rect"] as Array).size() != 4:
				continue
			var r: Array = e["rect"]
			entry[String(s)] = {"strip": folder.path_join(String(id)).path_join(String(s) + EYES_SUFFIX + ".png"),
				"rect": Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])), "face": float(e.get("face", 0.0))}
		if not entry.is_empty():
			patches[String(id)] = entry
	roster = out
	eyes = patches
	_cache.clear()
	return roster.size()


## The index the game loads: each id and the shapes it has, sorted; and where each one's eyes are, for those that have
## them (`eye_patches` as use() takes them): {"eyes": {id: {shape: {"rect": [x, y, w, h], "face": degrees}}}}.
static func index_of(pictures: Dictionary, eye_patches: Dictionary = {}) -> Dictionary:
	var out := {}
	var ids := pictures.keys()
	ids.sort()
	for id in ids:
		var shapes: Array[String] = []
		for s in Portrait.SHAPES:
			if (pictures[id] as Dictionary).has(s):
				shapes.append(s)
		out[id] = shapes
	var where := {}
	for id in ids:
		var entry := {}
		for s in Portrait.SHAPES:
			var e: Variant = (eye_patches.get(id, {}) as Dictionary).get(s)
			if e is Dictionary:
				var r: Rect2i = e["rect"]
				entry[s] = {"rect": [r.position.x, r.position.y, r.size.x, r.size.y], "face": float(e["face"])}
		if not entry.is_empty():
			where[id] = entry
	return {"version": VERSION, "portraits": out, "eyes": where}


## The shape whose picture a board of this shape shows: its own, else the nearest the portrait has ("" for none).
static func shape_for(id: String, in_shape: String) -> String:
	var entry: Dictionary = roster.get(id, {})
	if entry.has(in_shape):
		return in_shape
	for other in NEAREST.get(in_shape, []):
		if entry.has(other):
			return other
	return ""


static func texture(id: String, in_shape: String) -> Texture2D:
	var which := shape_for(id, in_shape)
	if which.is_empty():
		return null
	return _texture_of(id + "/" + which, roster[id][which])


## The eyes of the picture a board of this shape shows (shape_for), as eyes holds them with the strip's texture as
## "texture"; {} for none.
static func eyes_for(id: String, in_shape: String) -> Dictionary:
	var which := shape_for(id, in_shape)
	var e: Variant = (eyes.get(id, {}) as Dictionary).get(which)
	if which.is_empty() or not e is Dictionary:
		return {}
	var tex := _texture_of(id + "/" + which + EYES_SUFFIX, e["strip"])
	if tex == null:
		return {}
	return {"texture": tex, "rect": e["rect"], "face": float(e["face"]), "size": Portrait.blocks_of(which) * Portrait.SIZE}


static func _texture_of(key: String, source: Variant) -> Texture2D:
	var had: Array = _cache.get(key, [])
	if not had.is_empty() and typeof(had[0]) == typeof(source) and had[0] == source:
		return had[1]
	var made := _texture_from(source)
	if made:
		_cache[key] = [source, made]
	return made


static func _texture_from(source: Variant) -> Texture2D:
	var image: Image = null
	if source is PackedByteArray:
		image = Image.new()
		if image.load_png_from_buffer(source) != OK:
			return null
	elif source is String:
		var path := String(source)
		if path.begins_with("res://") and ResourceLoader.exists(path):
			# In an exported game a PNG under res:// is there only as the texture Godot imported, and Godot imports
			# a picture without mipmaps unless the game's import says otherwise: they are made here, so a picture
			# seen from afar does not shimmer.
			var imported := load(path) as Texture2D
			image = imported.get_image() if imported else null
			if image == null or image.has_mipmaps() or (image.is_compressed() and image.decompress() != OK):
				return imported
			image = image.duplicate()       # not the imported texture's own
		else:
			image = Image.load_from_file(path)
		if image == null:
			return null
	else:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# ---------------------------------------------------------------------------------------------------- the look

func _build() -> void:
	# Only its own parts: what the game hung on the node (a collider) stays.
	if _parts:
		remove_child(_parts)
		_parts.free()
	_parts = Node3D.new()
	_parts.name = PARTS
	add_child(_parts)
	var s := size()
	var left := 0.5                    # the viewer's left edge (Godot +x)
	var right := 0.5 - float(s.x)
	var top := float(s.y)
	var back := 0.5 - BOARD
	var front := back - RAISE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, right, left, 0.0, top, back, 0.5)                              # the board
	_box(st, right, left, top - EDGE, top, front, back)                     # the raised edge: top, bottom, the sides
	_box(st, right, left, 0.0, EDGE, front, back)
	_box(st, left - EDGE, left, EDGE, top - EDGE, front, back)
	_box(st, right, right + EDGE, EDGE, top - EDGE, front, back)
	_face = MeshInstance3D.new()
	_face.name = "Picture"
	_face.mesh = st.commit()
	_parts.add_child(_face)
	_paint()


## The picture on it: its own shape's, or the nearest cut to fit; and its eyes when haunted.
func _paint() -> void:
	if _face == null:
		return
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("missing", GameColors.color(MISSING_COLOR))
	var tex := texture(portrait, shape)
	_eye = {}
	m.set_shader_parameter("has_picture", tex != null)
	if tex != null:
		m.set_shader_parameter("picture", tex)
		var s := size()
		var want := float(s.x) / float(s.y)
		var have := float(tex.get_width()) / float(tex.get_height())
		var scale := Vector2.ONE
		var offset := Vector2.ZERO
		if have > want + 0.001:
			scale.x = want / have
			offset.x = (1.0 - scale.x) / 2.0
		elif have < want - 0.001:
			scale.y = have / want             # the top kept: the head is there
		m.set_shader_parameter("uv_scale", scale)
		m.set_shader_parameter("uv_offset", offset)
		var e := eyes_for(portrait, shape) if haunted > 0 else {}
		if not e.is_empty():
			_eye = e
			var r: Rect2i = e["rect"]
			var picture := Vector2(e["size"])
			m.set_shader_parameter("eyes", e["texture"])
			m.set_shader_parameter("eye_rect", Vector4(r.position.x / picture.x, r.position.y / picture.y,
				r.size.x / picture.x, r.size.y / picture.y))
			m.set_shader_parameter("eye_pixels", Vector2(r.size))
			m.set_shader_parameter("eye_margin", float(Portrait.EYE_MARGIN))
			m.set_shader_parameter("frames", float(Portrait.EYE_LOOKS.size()))
	m.set_shader_parameter("haunted", not _eye.is_empty())
	_face.material_override = m
	if not _eye.is_empty():
		_look = look_at_point(_target.global_position) if is_instance_valid(_target) and _target.is_inside_tree() \
			and is_inside_tree() else (Portrait.EYE_LOOKS.size() - 1) / 2.0
		m.set_shader_parameter("look", _look)
	set_process(not _eye.is_empty() and is_instance_valid(_target))


func _material() -> ShaderMaterial:
	return _face.material_override as ShaderMaterial


## A box, its picture laid on from the front (as the block's material is laid on the picture panel): across the whole
## board, its top row at the top. The sides of the raised edge take the picture's edge, as the block's do.
func _box(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	var s := size()
	var faces := [
		[Vector3(0, 0, -1), [Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0)]],
		[Vector3(0, 0, 1), [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]],
		[Vector3(1, 0, 0), [Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)]],
		[Vector3(-1, 0, 0), [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)]],
		[Vector3(0, 1, 0), [Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)]],
		[Vector3(0, -1, 0), [Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1)]],
	]
	for face in faces:
		var n: Vector3 = face[0]
		var q: Array = face[1]
		for k in [0, 2, 1, 0, 3, 2]:    # each quad is listed counterclockwise from outside; Godot's front is clockwise
			var p: Vector3 = q[k]
			st.set_normal(n)
			st.set_uv(Vector2((0.5 - p.x) / float(s.x), 1.0 - p.y / float(s.y)))
			st.add_vertex(p)
