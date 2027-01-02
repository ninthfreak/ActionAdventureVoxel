@tool
class_name BlockMaterial
extends RefCounted

## A material for blocks (owner, 2026-12; SPEC.md section 7.9): what the game puts on a block's shape where it
## places it. Shape and material are apart: a block is a bare shape (BlockShape), a material is one tiling picture and
## a few settings, and a placed block in the game is (shape, material, turn). The editor owns the materials (owner:
## "Editor owns them"): they are kept in the game file and exported into the game's `materials/` folder, as its
## renderer plan reads them (`docs/voxel-renderer-rework.md` in the game, sections 3 and 6):
##
##   materials/materials.json   {"texture_resolution": N, "materials": [{"name", "world_size", "uv_mode", "pass",
##                               "variation", "collides"}]}
##   materials/<name>.png       one square tiling picture each, all N by N
##
## A material is a flat color (one of the game's 64, by name: written as a plain picture of it) or a texture (a PNG
## brought in, kept in the game file's ZIP). Its id is what the game calls it ("name" in materials.json), and its picture's
## file there; the game's saved maps hold it, so it stays as it is once the game can have seen it
## (GameFile.rename_material). Its name is what the editor shows, and can change at any time.

## How many meters one repeat of the picture spans. The game needs a power of two, 16 at most (its section 6.4).
const SIZES: Array[int] = [1, 2, 4, 8, 16]
## Which of the game's three draws it is in.
const KINDS: Array[String] = ["opaque", "cutout", "transparent"]
const KIND_LABELS := {"opaque": "Solid", "cutout": "Cutout", "transparent": "See-through"}
## How much each block's shade is jittered, to break up the repeat (the game's section 6.5).
const VARIATIONS: Array[float] = [0.0, 0.15, 0.3]
const VARIATION_LABELS: Array[String] = ["None", "A little", "More"]
## The smallest picture the export writes (a game of flat colors alone).
const MIN_RESOLUTION := 16
## The game's starting materials (owner, 2026-12: "We need some starter textures for the game"; "Start with all 28";
## then fifteen for the owner's first setting, a dry red world of plastic houses),
## drawn by tools/starter_textures.py: a PNG each in STARTER_FOLDER, named for its id, 512 pixels over 4 m. Each has a
## flat color too, near its picture's, used where its PNG is not there (a copy of core/ without the editor's assets).
## Settings not named are a new material's; snow, the sands, salt, water, brine, plastics, fiberglass and glass have no variation,
## which shows as squares on them.
const STARTERS: Array[Dictionary] = [
	{"id": "asphalt", "color": "sage 1"},
	{"id": "bitumen", "color": "olive 1"},
	{"id": "black-plastic-panel", "color": "sage 1"},
	{"id": "brick", "color": "red 1"},
	{"id": "brick-gray", "color": "warm gray 3"},
	{"id": "brick-yellow", "color": "warm gray 5"},
	{"id": "brine", "color": "sage 3", "kind": "transparent", "collides": false, "variation": 0.0},
	{"id": "cobble", "color": "warm gray 3"},
	{"id": "concrete", "color": "cool gray 3"},
	{"id": "concrete-block", "color": "cool gray 2"},
	{"id": "concrete-stained", "color": "warm gray 5"},
	{"id": "concrete-sulfur", "color": "sage 5"},
	{"id": "dirt", "color": "olive 1"},
	{"id": "fiberglass", "color": "cool gray 4", "variation": 0.0},
	{"id": "grass", "color": "olive 2"},
	{"id": "gravel", "color": "warm gray 5"},
	{"id": "ice", "color": "cool gray 3"},
	{"id": "leaves", "color": "olive 2", "kind": "cutout"},
	{"id": "mud", "color": "olive 1"},
	{"id": "oak-plank", "color": "olive 1"},
	{"id": "plastic-green", "color": "green 1", "variation": 0.0},
	{"id": "plastic-orange", "color": "brown 3", "variation": 0.0},
	{"id": "plastic-violet", "color": "purple 3", "variation": 0.0},
	{"id": "red-dirt", "color": "brown 2"},
	{"id": "red-rock", "color": "brown 1"},
	{"id": "red-sand", "color": "brown 3", "variation": 0.0},
	{"id": "salt-crust", "color": "cool gray 4", "variation": 0.0},
	{"id": "sand", "color": "warm gray 5", "variation": 0.0},
	{"id": "slate", "color": "warm gray 3"},
	{"id": "snow", "color": "cool gray 4", "variation": 0.0},
	{"id": "steel", "color": "cool gray 2"},
	{"id": "steel-corrugated", "color": "cool gray 2"},
	{"id": "steel-grating", "color": "cool gray 2", "kind": "cutout"},
	{"id": "steel-rusted", "color": "warm gray 4"},
	{"id": "stone", "color": "warm gray 3"},
	{"id": "stone-block", "color": "warm gray 3"},
	{"id": "stone-flecked-coal", "color": "sage 2"},
	{"id": "stone-flecked-copper", "color": "warm gray 3"},
	{"id": "stone-flecked-gold", "color": "warm gray 3"},
	{"id": "stone-flecked-iron", "color": "sage 2"},
	{"id": "water", "color": "blue 2", "kind": "transparent", "collides": false, "variation": 0.0},
	{"id": "window-glass", "color": "blue 5", "kind": "transparent", "variation": 0.0},
	{"id": "wood", "color": "warm gray 4"},
]
const STARTER_FOLDER := "res://assets/materials"
const STARTER_SIZE := 4
## The four flat starters a game had until 2026-12, and their colors.
const FORMER_STARTERS := {"stone": "cool gray 3", "grass": "green 3", "wood": "brown 2", "sand": "brown 5"}

## A starter's picture and its key, by id: read once, as a new game file is made often (in the tests most of all).
static var _starter_pictures := {}

var id := ""
## What the editor shows; the id until it is given another.
var name := ""
## One of the game's 64 colors by name, for a flat color; "" for a texture.
var color := ""
## The key of its picture in the game file (GameFile.textures), for a texture; "" for a flat color.
var texture := ""
var world_size := 1
## Laid on by the block (it turns with the block: "object" in the game) rather than across blocks ("world").
var by_block := false
var kind := "opaque"
var variation := 0.15
var collides := true


static func make(p_id: String, p_color: String) -> BlockMaterial:
	var m := BlockMaterial.new()
	m.id = p_id
	m.name = p_id
	m.color = p_color
	return m


func is_texture() -> bool:
	return not texture.is_empty()


func duplicate_as(new_id: String) -> BlockMaterial:
	var m := BlockMaterial.from_json(new_id, to_json())
	m.name = new_id
	return m


func to_json() -> Dictionary:
	var out := {"name": name, "world_size": world_size, "uv_mode": "object" if by_block else "world", "pass": kind,
		"variation": variation, "collides": collides}
	if is_texture():
		out["texture"] = texture
	else:
		out["color"] = color
	return out


static func from_json(p_id: String, data: Dictionary) -> BlockMaterial:
	var m := BlockMaterial.new()
	m.id = p_id
	m.name = str(data.get("name", p_id))                     # version 63; before, the id was the name
	m.texture = String(data.get("texture", ""))
	m.color = "" if m.is_texture() else String(data.get("color", GameColors.DEFAULT))
	m.world_size = int(data.get("world_size", 1)) if int(data.get("world_size", 1)) in SIZES else 1
	m.by_block = String(data.get("uv_mode", "world")) == "object"
	m.kind = String(data.get("pass", "opaque")) if String(data.get("pass", "opaque")) in KINDS else "opaque"
	m.variation = nearest_variation(float(data.get("variation", 0.15)))
	m.collides = bool(data.get("collides", true))
	return m


static func nearest_variation(v: float) -> float:
	var best := VARIATIONS[0]
	for step in VARIATIONS:
		if absf(step - v) < absf(best - v):
			best = step
	return best


## The starters as materials, each a texture with its picture put in `game` (GameFile.textures), or its flat color
## where the picture is not there.
static func starters(game: GameFile) -> Array[BlockMaterial]:
	var out: Array[BlockMaterial] = []
	for entry in STARTERS:
		var m := make(String(entry["id"]), String(entry["color"]))
		m.world_size = STARTER_SIZE
		m.kind = String(entry.get("kind", m.kind))
		m.collides = bool(entry.get("collides", m.collides))
		m.variation = float(entry.get("variation", m.variation))
		var picture := _starter_picture(m.id)
		if not picture.is_empty():
			m.texture = String(picture["key"])
			m.color = ""
			game.textures[m.texture] = picture["png"]
		out.append(m)
	return out


## {"png", "key"} of a starter's picture, or {} if its PNG is not there.
static func _starter_picture(p_id: String) -> Dictionary:
	if not _starter_pictures.has(p_id):
		var png := FileAccess.get_file_as_bytes(STARTER_FOLDER.path_join(p_id + ".png"))
		_starter_pictures[p_id] = {} if png.is_empty() else {"png": png, "key": key_of(png)}
	return _starter_pictures[p_id]


## The starters a game file lacks, by id: those it has no material named for, and the former flat starters still just
## as they came (FORMER_STARTERS; one changed in any way is the owner's and is kept).
static func missing_starters(game: GameFile) -> Array[String]:
	var out: Array[String] = []
	for entry in STARTERS:
		var p_id := String(entry["id"])
		var had := game.material(p_id)
		var former := had != null and FORMER_STARTERS.has(p_id) \
			and had.to_json() == make(p_id, String(FORMER_STARTERS[p_id])).to_json()
		if (had == null or former) and not _starter_picture(p_id).is_empty():
			out.append(p_id)
	return out


## Put the missing starters (missing_starters) in a game file. Returns their ids.
static func add_starters(game: GameFile) -> Array[String]:
	var missing := missing_starters(game)
	for m in starters(game):
		if m.id in missing:
			game.materials[m.id] = m
	return missing


## A name as the game can use it: lowercase letters, digits and hyphens (it is a file's name there too).
static func clean_id(text: String) -> String:
	var out := ""
	for ch in text.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif out.length() > 0 and not out.ends_with("-"):
			out += "-"
	return out.trim_suffix("-")


## The key a picture is kept under: what is in it, so the same picture is kept once.
static func key_of(png: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(png)
	return ctx.finish().hex_encode()


## The picture a material is drawn with: its texture, or a plain square of its color. Null for a texture not in the
## game file.
func image(game: GameFile, side: int = MIN_RESOLUTION) -> Image:
	if is_texture():
		var png: PackedByteArray = game.textures.get(texture, PackedByteArray())
		var img := Image.new()
		if png.is_empty() or img.load_png_from_buffer(png) != OK:
			return null
		img.convert(Image.FORMAT_RGBA8)
		return img
	var plain := Image.create(side, side, false, Image.FORMAT_RGBA8)
	plain.fill(GameColors.color(color) if GameColors.has(color) else Color.MAGENTA)
	return plain


## What is wrong with a PNG brought in as a texture, or "". The game reads square pictures, all of one size; a
## square one of any size is taken (the export brings them all to one size).
static func why_not_texture(img: Image) -> String:
	if img == null or img.is_empty():
		return "it is not a PNG this can read"
	if img.get_width() != img.get_height():
		return "it is %d by %d: a material's picture is square" % [img.get_width(), img.get_height()]
	if img.get_width() > 1024:
		return "it is %d pixels across: 1024 at most" % img.get_width()
	return ""


## Every material of a game file into `<folder>/materials/`: materials.json and a PNG each, all one size (the largest
## texture's, rounded up to a power of two; a smaller texture is scaled up pixel for pixel, so pixel art stays
## sharp). The picture of a material no longer in the game file that an export wrote is taken away (ExportLedger).
## Returns {"written": [file names], "refused": [what was wrong], "removed": [file names]}.
static func export_all(game: GameFile, folder: String) -> Dictionary:
	var written: Array[String] = []
	var refused: Array[String] = []
	var into := folder.path_join("materials")
	DirAccess.make_dir_recursive_absolute(into)
	var side := MIN_RESOLUTION
	var ids := game.material_ids()
	game.settle_materials()                                  # the game has these ids from now on
	for id in ids:
		var img := (game.materials[id] as BlockMaterial).image(game)
		if img != null and (game.materials[id] as BlockMaterial).is_texture():
			side = maxi(side, nearest_po2(img.get_width()))
	var listed: Array = []
	var keep: Array[String] = []
	var pictures: Array[String] = []
	for id in ids:
		keep.append(id + ".png")
		var m: BlockMaterial = game.materials[id]
		var img := m.image(game, side)
		if img == null:
			refused.append("%s: its picture is missing from the game file" % m.name)
			continue
		if img.get_width() != side:
			img.resize(side, side, Image.INTERPOLATE_NEAREST)
		var err := img.save_png(into.path_join(id + ".png"))
		if err != OK:
			refused.append("%s: could not write its picture (%s)" % [m.name, error_string(err)])
			continue
		written.append(id + ".png")
		pictures.append(id + ".png")
		listed.append({"name": id, "world_size": float(m.world_size), "uv_mode": "object" if m.by_block else "world",
			"pass": m.kind, "variation": m.variation, "collides": m.collides})
	var file := FileAccess.open(into.path_join("materials.json"), FileAccess.WRITE)
	if file == null:
		refused.append("could not write materials.json (%s)" % error_string(FileAccess.get_open_error()))
	else:
		file.store_string(JSON.stringify({"texture_resolution": side, "materials": listed}, "  ") + "\n")
		file.close()
		written.append("materials.json")
	return {"written": written, "refused": refused, "removed": ExportLedger.prune(into, keep, pictures)}
