@tool
class_name SignIcons
extends RefCounted

## Icons for a static sign (StaticSign): the same names as the sweep board's (SweepIcons), drawn finer (owner,
## 2026-12: "It'll use the same icons, but not so pixelated, so higher resolution textures").
##
## A drawing only says where paint goes; its color is the sign's choice (owner: "the textures will just be an
## instruction of where to draw but color will be an option"). Each icon has up to three drawings, one for each look:
## STENCIL, precise, as if sprayed through a stencil; PAINTED, by hand; CRUDE, crudely painted (the owner chose a
## drawing for each look, and added the third later). A sign of one look shows an icon's drawing for that look, or
## the nearest one it has (NEAREST).
##
## A drawing is kept as a PNG, black where paint goes, its alpha how much (0 none, 255 full): what Export PNG writes
## and what the game loads. It is square, MIN_SIZE to MAX_SIZE pixels (256 is the size asked for); a sign draws it
## square in its slot, whatever its size.
##
## The roster is id -> {look: source}, where a source is the PNG's bytes (in the editor, from the game file) or a
## path to it (in the game, from load_roster). A drawing is made into a texture the first time a sign asks for it.

const STENCIL := "stencil"
const PAINTED := "painted"
const CRUDE := "crude"
const LOOKS: Array[String] = [STENCIL, PAINTED, CRUDE]
## For each look, the others nearest first: the drawing a sign of that look shows when an icon has none for it.
const NEAREST := {STENCIL: [PAINTED, CRUDE], PAINTED: [CRUDE, STENCIL], CRUDE: [PAINTED, STENCIL]}
## How the editor and its messages say each look.
const SAID := {STENCIL: "stenciled", PAINTED: "hand painted", CRUDE: "crudely painted"}
const INDEX_FILE := "sign_icons.json"
const FOLDER := "sign_icons"
const VERSION := 1
const MIN_SIZE := 16
const MAX_SIZE := 1024
## The starters' size, and their names (the sweep board's starters have the same ids).
const STARTER_SIZE := 128
const STARTER_IDS: Array[String] = ["arrow", "circle", "cross"]

static var roster: Dictionary = {}
static var _cache: Dictionary = {}      # "id/look" -> [source, Texture2D]
static var _starters: Dictionary = {}


## Use this roster (the editor gives the game file's). Textures already made stay while their sources are the same.
static func use(icons: Dictionary) -> void:
	roster = icons


## Load the roster the editor exported: the index (sign_icons.json) and, beside it, sign_icons/<look>/<id>.png. Only
## the list is read now; a drawing is loaded when a sign first shows it. How many icons, or -1 if the index could not
## be read.
static func load_roster(index_path: String) -> int:
	var text := FileAccess.get_file_as_string(index_path)
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not data is Dictionary or not data.get("icons") is Dictionary:
		return -1
	var folder := index_path.get_base_dir().path_join(FOLDER)
	var out := {}
	for id in data["icons"]:
		var looks: Variant = data["icons"][id]
		if not valid_id(String(id)) or not looks is Array:
			continue
		var entry := {}
		for look in looks:
			if String(look) in LOOKS:
				entry[String(look)] = folder.path_join(String(look)).path_join(String(id) + ".png")
		if not entry.is_empty():
			out[String(id)] = entry
	roster = out
	_cache.clear()
	return roster.size()


## The index the game loads: each id and the looks it has, sorted.
static func index_of(icons: Dictionary) -> Dictionary:
	var out := {}
	var ids := icons.keys()
	ids.sort()
	for id in ids:
		var looks: Array[String] = []
		for look in LOOKS:
			if (icons[id] as Dictionary).has(look):
				looks.append(look)
		out[id] = looks
	return {"version": VERSION, "icons": out}


## The look an icon shows on a sign of this look: its own drawing for it, else the nearest it has ("" for no icon).
static func look_for(id: String, look: String) -> String:
	var entry: Dictionary = roster.get(id, {})
	if entry.has(look):
		return look
	for other in NEAREST.get(look, LOOKS):
		if entry.has(other):
			return other
	return ""


## The texture of an icon on a sign of this look, or null (not in the roster, or its drawing cannot be read).
static func texture(id: String, look: String) -> Texture2D:
	var which := look_for(id, look)
	if which.is_empty():
		return null
	var source: Variant = roster[id][which]
	var key := id + "/" + which
	var had: Array = _cache.get(key, [])
	if not had.is_empty() and typeof(had[0]) == typeof(source) and had[0] == source:
		return had[1]
	var made := texture_from(source)
	if made:
		_cache[key] = [source, made]
	return made


## A drawing (its PNG's bytes, or a path to it) as a texture with mipmaps; null if it cannot be read.
static func texture_from(source: Variant) -> Texture2D:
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


## An id: small letters, digits and _ (as SweepIcons, so an icon has one name on both kinds of sign).
static func valid_id(id: String) -> bool:
	return SweepIcons.valid_id(id)


static func id_from(file_name: String) -> String:
	return SweepIcons.id_from(file_name)


## A drawing from a picture: {"png": the drawing's PNG bytes, "size"} or {"why": what is wrong}. It must be square,
## MIN_SIZE to MAX_SIZE pixels. A picture with any see-through pixel paints where it is solid, as solid as it is; one
## with none paints where it is dark, as dark as it is. Its colors are not kept.
static func drawing_from_image(image: Image) -> Dictionary:
	if image == null or image.is_empty():
		return {"why": "not a picture"}
	var w := image.get_width()
	var h := image.get_height()
	if w != h:
		return {"why": "%d by %d pixels: it must be square" % [w, h]}
	if w < MIN_SIZE or w > MAX_SIZE:
		return {"why": "%d pixels square: it must be %d to %d" % [w, MIN_SIZE, MAX_SIZE]}
	var img := image.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var by_alpha := img.detect_alpha() != Image.ALPHA_NONE
	var src := img.get_data()
	var out := PackedByteArray()
	out.resize(w * h * 2)
	out.fill(0)
	if by_alpha:
		for i in w * h:
			out[i * 2 + 1] = src[i * 4 + 3]
	else:
		var gray := img.duplicate() as Image
		gray.convert(Image.FORMAT_L8)
		var lum := gray.get_data()
		for i in w * h:
			out[i * 2 + 1] = 255 - lum[i]
	var drawing := Image.create_from_data(w, h, false, Image.FORMAT_LA8, out)
	return {"png": drawing.save_png_to_buffer(), "size": w}


## The side of a drawing kept as PNG bytes (0 if it cannot be read).
static func size_of(png: PackedByteArray) -> int:
	var image := Image.new()
	return image.get_width() if image.load_png_from_buffer(png) == OK else 0


## The roster a new game starts with: an arrow, a ring and a cross, each drawn stenciled and hand painted (no crude: a crude sign shows the painted one). Made once a run.
static func starters() -> Dictionary:
	if _starters.is_empty():
		for id in STARTER_IDS:
			_starters[id] = {STENCIL: _draw(id, false), PAINTED: _draw(id, true)}
	var out := {}
	for id in _starters:
		out[id] = (_starters[id] as Dictionary).duplicate()
	return out


## A starter drawing: the shape's outline as a distance (inside below 0), its edge smoothed over a pixel. The stencil
## ring keeps two bridges across it, as a cut stencil must; the painted shapes have a wavering edge and thinner and
## thicker paint, as a brush leaves.
static func _draw(id: String, painted: bool) -> PackedByteArray:
	var n := STARTER_SIZE
	var noise := FastNoiseLite.new()
	noise.seed = hash(id)
	noise.frequency = 0.045
	var streak := FastNoiseLite.new()
	streak.seed = hash(id) + 7
	streak.frequency = 0.02
	var data := PackedByteArray()
	data.resize(n * n * 2)
	data.fill(0)
	for y in n:
		for x in n:
			var p := Vector2((x + 0.5) / n * 2.0 - 1.0, (y + 0.5) / n * 2.0 - 1.0)
			var d := _shape(id, p, painted)
			if painted:
				d += noise.get_noise_2d(x, y) * 0.035
			var px := 2.0 / n
			var cover := clampf(0.5 - d / px, 0.0, 1.0)
			if painted and cover > 0.0:
				# Brush strokes run across: thinner along some, never bare.
				cover *= 0.9 + 0.1 * clampf(streak.get_noise_2d(x * 0.25, y * 3.0) * 0.5 + 0.5, 0.0, 1.0)
			data[(y * n + x) * 2 + 1] = int(round(cover * 255.0))
	return Image.create_from_data(n, n, false, Image.FORMAT_LA8, data).save_png_to_buffer()


static func _shape(id: String, p: Vector2, painted: bool) -> float:
	match id:
		"circle":
			var ring := absf(p.length() - 0.62) - 0.16
			if not painted:
				# Two bridges, top and bottom, where the stencil holds its middle.
				ring = maxf(ring, 0.07 - absf(p.x))
			return ring
		"cross":
			var a := _segment(p, Vector2(-0.6, -0.6), Vector2(0.6, 0.6)) - 0.15
			var b := _segment(p, Vector2(-0.6, 0.6), Vector2(0.6, -0.6)) - 0.15
			return minf(a, b)
		"arrow":
			var shaft := maxf(absf(p.y) - 0.14, maxf(-0.72 - p.x, p.x - 0.15))
			# The head: a triangle pointing right, its base at x -0.05 (0.55 each way) and its tip at x 0.75.
			var head := maxf(-0.05 - p.x, (absf(p.y) + 0.6875 * p.x - 0.515625) / 1.2135)
			return minf(shaft, head)
	return 1.0


static func _segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.dot(ab), 0.0, 1.0)
	return p.distance_to(a + ab * t)
