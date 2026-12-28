@tool
class_name SweepIcons
extends RefCounted

## Icons for a sweep board (SweepSign), and how they are laid out on one.
##
## The game's icons are a roster (owner, 2026-12: "a roster of possible icons, dozens, maybe a couple hundred", each
## switched to by a command): made from PNGs on the editor's Misc tab, kept in the game file and exported as
## sweep_icons.json, which the game loads once (load_roster). An icon is named by its id, which never changes: the
## game's code asks for it. An icon is drawn at the size it was made; in a slot of another size it is scaled pixel for
## pixel. An id that is not in the roster is drawn from the placeholders below (a ring, a cross, an arrow, a 5 by 7
## letter A or B, at any size), or left blank.
##
## A bitmap is a PackedByteArray, a row after another from the top, 1 for a pixel set (color B) and 0 for one at its
## base (color A).
##
## Layouts: SMALL, two rows of two icons a block, each half a block square, in slots numbered along the top row from
## the left, then along the bottom row; LARGE, one icon filling each block, numbered from the left.

const SMALL := "small"
const LARGE := "large"
const IDS: Array[String] = ["arrow", "circle", "cross", "A", "B"]

## The letters, 5 wide and 7 tall, a row a string ("#" set).
const LETTERS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
}


## The roster: id -> {"size": its side in pixels, "bits": size * size, a row after another from the top, 1 lit}.
static var roster: Dictionary = {}
## What the editor exports and the game loads.
const ROSTER_FILE := "sweep_icons.json"
const ROSTER_VERSION := 1
## An icon's side, in pixels, at least and at most.
const MIN_SIZE := 4
const MAX_SIZE := 64
## The roster a new game starts with: the placeholders, drawn at 32 (id -> placeholder).
const STARTERS := {"arrow": "arrow", "circle": "circle", "cross": "cross", "letter_a": "A", "letter_b": "B"}


## Load the roster the editor exported (sweep_icons.json), in place of the one there was. How many icons it has, or
## -1 if the file could not be read.
static func load_roster(path: String) -> int:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not data is Dictionary:
		return -1
	roster = roster_from_json(data)
	return roster.size()


## A roster from its file's form ({"version", "icons": {id: {"size", "bits": base64}}}); an icon that is not sound is
## left out.
static func roster_from_json(data: Dictionary) -> Dictionary:
	var out := {}
	var icons: Variant = data.get("icons", {})
	if not icons is Dictionary:
		return out
	for id in icons:
		var raw: Variant = icons[id]
		if not raw is Dictionary or not valid_id(String(id)):
			continue
		var size := int(raw.get("size", 0))
		var bits := unpack_bits(String(raw.get("bits", "")), size * size)
		if size >= MIN_SIZE and size <= MAX_SIZE and not bits.is_empty():
			out[String(id)] = {"size": size, "bits": bits}
	return out


static func roster_to_json(icons: Dictionary) -> Dictionary:
	var out := {}
	var ids: Array = icons.keys()
	ids.sort()
	for id in ids:
		out[String(id)] = {"size": int(icons[id]["size"]), "bits": pack_bits(icons[id]["bits"])}
	return {"version": ROSTER_VERSION, "icons": out}


## The roster a new game starts with.
static func starters() -> Dictionary:
	var out := {}
	for id in STARTERS:
		out[id] = {"size": 32, "bits": bitmap(String(STARTERS[id]), 32, false)}
	return out


## An id: small letters, digits and _, as a clip's.
static func valid_id(id: String) -> bool:
	if id.is_empty():
		return false
	for ch in id:
		if not ((ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_"):
			return false
	return true


## An id from a file's name ("Fire Hazard.png" -> "fire_hazard").
static func id_from(text: String) -> String:
	var out := ""
	for ch in text.get_basename().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.is_empty() and not out.ends_with("_"):
			out += "_"
	out = out.trim_suffix("_")
	return out if not out.is_empty() else "icon"


## An icon from a picture: {"icon": {"size", "bits"}} or {"why": what is wrong}. It must be square, MIN_SIZE to
## MAX_SIZE pixels. A picture with see-through pixels is lit where it is solid (alpha at least a half); one with none
## is lit where it is dark (lightness under a half).
static func icon_from_image(image: Image) -> Dictionary:
	if image == null or image.is_empty():
		return {"why": "it is not a picture that can be read"}
	var w := image.get_width()
	var h := image.get_height()
	if w != h:
		return {"why": "it is %d by %d pixels: an icon is square" % [w, h]}
	if w < MIN_SIZE or w > MAX_SIZE:
		return {"why": "it is %d pixels square: an icon is %d to %d" % [w, MIN_SIZE, MAX_SIZE]}
	var img := image.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var clear_seen := false
	for y in h:
		for x in w:
			if img.get_pixel(x, y).a < 0.5:
				clear_seen = true
	var bits := PackedByteArray()
	bits.resize(w * h)
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var lit := c.a >= 0.5 if clear_seen else c.get_luminance() < 0.5
			bits[y * w + x] = 1 if lit else 0
	return {"icon": {"size": w, "bits": bits}}


## An icon as a picture: lit pixels black, the rest see-through (icon_from_image reads it back the same).
static func icon_to_image(icon: Dictionary) -> Image:
	var size := int(icon["size"])
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bits: PackedByteArray = icon["bits"]
	for i in bits.size():
		if bits[i]:
			img.set_pixel(i % size, i / size, Color.BLACK)
	return img


## A square of bits at another size, pixel for pixel (the nearest).
static func scaled(bits: PackedByteArray, from: int, to: int) -> PackedByteArray:
	if from == to:
		return bits.duplicate()
	var out := PackedByteArray()
	out.resize(to * to)
	for y in to:
		for x in to:
			out[y * to + x] = bits[(y * from / to) * from + x * from / to]
	return out


## Bits, eight a byte, in base64.
static func pack_bits(grid: PackedByteArray) -> String:
	var bytes := PackedByteArray()
	bytes.resize((grid.size() + 7) / 8)
	bytes.fill(0)
	for i in grid.size():
		if grid[i]:
			bytes[i / 8] |= 1 << (i % 8)
	return Marshalls.raw_to_base64(bytes)


static func unpack_bits(text: String, count: int) -> PackedByteArray:
	if text.is_empty() or count <= 0:
		return PackedByteArray()
	var bytes := Marshalls.base64_to_raw(text)
	if bytes.size() != (count + 7) / 8:
		return PackedByteArray()
	var out := PackedByteArray()
	out.resize(count)
	for i in count:
		out[i] = (bytes[i / 8] >> (i % 8)) & 1
	return out


## An icon drawn size pixels square: the roster's (scaled to the size if it was made at another), else a placeholder
## (`from_roster` false: the placeholder even if the roster has the id), else blank ("" or an unknown id).
static func bitmap(id: String, size: int, from_roster: bool = true) -> PackedByteArray:
	if from_roster and roster.has(id):
		return scaled(roster[id]["bits"], int(roster[id]["size"]), size)
	var out := PackedByteArray()
	out.resize(size * size)
	out.fill(0)
	var margin := maxi(1, roundi(size / 8.0))
	var thick := maxf(1.0, size / 8.0)
	var c := (size - 1) / 2.0
	var reach := size / 2.0 - margin
	for y in size:
		for x in size:
			var dx := x - c
			var dy := y - c
			var on := false
			match id:
				"circle":
					var d := sqrt(dx * dx + dy * dy)
					on = d <= reach and d > reach - thick
				"cross":
					on = absf(dx) <= reach and absf(dy) <= reach and (absf(dx - dy) < thick * 0.75
						or absf(dx + dy) < thick * 0.75)
				"arrow":                                 # pointing right: a shaft and a head
					var head := dx >= 0.0 and absf(dy) <= reach - dx + 0.5 and dx <= reach
					var shaft := dx >= -reach and dx < 0.5 and absf(dy) < thick * 0.75
					on = head or shaft
			if on:
				out[y * size + x] = 1
	if LETTERS.has(id):
		var rows: Array = LETTERS[id]
		var box := size - 2 * margin
		var scale := mini(box / 5, box / 7)
		if scale < 1:                            # too small for a margin: the letter goes to the edge
			scale = mini(size / 5, size / 7)
		if scale < 1:
			return out
		var left := (size - 5 * scale) / 2
		var top := (size - 7 * scale) / 2
		for gy in 7:
			for gx in 5:
				if String(rows[gy])[gx] != "#":
					continue
				for sy in scale:
					for sx in scale:
						out[(top + gy * scale + sy) * size + left + gx * scale + sx] = 1
	return out


## How many icons a sign holds in a layout.
static func slots(layout: String, blocks: int) -> int:
	return blocks * 4 if layout == SMALL else blocks


## The slot a pixel of the sign is in (column, row), in a layout; -1 off the sign.
static func slot_at(pixel: Vector2i, layout: String, blocks: int, ppb: int) -> int:
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= blocks * ppb or pixel.y >= ppb:
		return -1
	if layout != SMALL:
		return pixel.x / ppb
	var size := ppb / 2
	return (pixel.y / size) * (blocks * 2) + pixel.x / size


## A whole sign's bitmap (blocks * ppb wide, ppb tall) of icons in a layout; slots past the list are blank.
static func compose(ids: Array, layout: String, blocks: int, ppb: int) -> PackedByteArray:
	var width := blocks * ppb
	var out := PackedByteArray()
	out.resize(width * ppb)
	out.fill(0)
	var size := ppb / 2 if layout == SMALL else ppb
	var across := width / size
	var slots := across * (2 if layout == SMALL else 1)
	for i in mini(ids.size(), slots):
		var icon := bitmap(String(ids[i]), size)
		var ox := (i % across) * size
		var oy := (i / across) * size
		for y in size:
			for x in size:
				out[(oy + y) * width + ox + x] = icon[y * size + x]
	return out
