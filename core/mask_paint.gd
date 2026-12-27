@tool
class_name MaskPaint
extends RefCounted

## A painted texture for the full-face mask (owner, 2026-12: "textures for plain face mask"; kept on the editor's Misc
## tab): a picture laid over the mask's front, COLUMNS by ROWS pixels, each pixel bare or one of the texture's own
## colors. The mask is the character's mask color under it.
##
## It is drawn in a paint program and brought in as a PNG (owner, 2026-12: "The system for drawing on masks doesn't
## really work ... Maybe simple texture uploads from PNG files?"). It was a grid of 32 by 30 squares of 2 cm, each
## built as polygons; the owner, of that grain: "the exact same problems and limitations I'm trying to address", and
## "One thing I'd like to be able to do, is have a border around the mask itself, and around the eye holes. Without
## higher resolution, this is impossible." So a pixel is now a GRAIN-th of such a square each way, and the picture
## is drawn as a picture (LowpolyMask's "picture" pieces, LowpolyRig), not built: a texture costs the same few
## polygons however much is drawn, and the mask's rim and eye holes cut it exactly.
##
## Kept in the game file by name (GameFile.mask_textures) as {"colors": [color names], "runs": [ROWS strings]}: a row
## is its runs from the figure's right (across < 0, the left of the picture as the mask is seen from the front) to
## its left, each a count (left out when 1) and a symbol: "." bare, "A" the texture's first color, "B" its second
## (SYMBOLS). "62.4A62." is a row bare but for four pixels of the first color in the middle. The top row first. The
## fold between the plates runs between the middle two columns. A texture from before (game file version 29 and
## earlier: {"colors", "rows"}, 30 strings of 32 squares, "1" to "9" its colors) is read as it was painted, each
## square GRAIN by GRAIN pixels (clean).
##
## `canvas` is the picture to start one from ("an export for blank mask to give a proper canvas"): the mask's pixels
## see-through, everything off it (outside it, and over the eye holes) in SURROUND. Reading a picture, what is off
## the mask is ignored whatever is there, a see-through pixel is bare, and any other is painted in the nearest of
## the game's colors: so the file still names colors and holds no color's value.

## How many pixels to a side of one of the old 2 cm squares.
const GRAIN := 4
## The picture, in the plates' flat terms (across from the middle, height): the whole front inside it.
const CELL := 0.5 / GRAIN
const LEFT := -8.0
const TOP := 40.0
const COLUMNS := 32 * GRAIN
const ROWS := 30 * GRAIN
const BARE := "."
## A texture's colors, in order: one symbol each.
const SYMBOLS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
const MAX_COLORS := 52
## A color that is not one of the game's is painted in this.
const FALLBACK_COLOR := "warm gray 1"
## In a picture: what is off the mask (a dark slate blue, not to be taken for paint), and how solid a pixel must be
## to be paint (anything more see-through is bare).
const SURROUND := Color8(52, 60, 92)
const SOLID := 0.5
## A texture from before: squares, OLD_ROWS strings of OLD_COLUMNS, "1" to "9".
const OLD_COLUMNS := 32
const OLD_ROWS := 30

## The starter textures, as the Misc tab's mock-ups showed them (the skull's teeth evened out so that it mirrors).
const SKULL := [
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"......11111..........11111......",
	"....111111111......111111111....",
	"...111.....111....111.....111...",
	"...1.........11..11.........1...",
	"..11..........1..1..........11..",
	"..11..........1111..........11..",
	"..11..........1111..........11..",
	".111..........1111..........111.",
	".111..........1111..........111.",
	"..11..........1111..........11..",
	"..11..........1111..........11..",
	"..11..........1..1..........11..",
	"...1.........11..11.........1...",
	"...111.....111....111.....111...",
	"....111111111......111111111....",
	"......11111....11....11111......",
	"..............1111..............",
	"..............1111..............",
	"................................",
	".........11111111111111.........",
	".........1..1..11..1..1.........",
	".........1..1..11..1..1.........",
	".........11111111111111.........",
	"................................",
]
const WAR_PAINT := [
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"................................",
	"................................",
	"................................",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"................................",
	"................................",
	"................................",
	"................................",
]

static var _on_mask: PackedByteArray = PackedByteArray()


## The textures a new game file starts with (drawn as squares, before the grain: each square GRAIN by GRAIN pixels).
static func starters() -> Dictionary:
	return {"Skull": clean({"colors": ["warm gray 1"], "rows": SKULL}),
		"War paint": clean({"colors": ["blue 3", "red 2"], "rows": WAR_PAINT})}


## A texture with nothing painted and no colors.
static func blank() -> Dictionary:
	var runs: Array = []
	for r in ROWS:
		runs.append("%d%s" % [COLUMNS, BARE])
	return {"colors": [], "runs": runs}


## A texture as it is kept: at most MAX_COLORS colors, each one of the game's (else FALLBACK_COLOR); ROWS rows of
## COLUMNS pixels, each bare or one of its colors (anything else bare). A texture from before (squares) is its
## squares as pixels, where they are on the mask. A row that is already right is kept as it is, so this costs little
## on what is clean.
static func clean(raw: Variant) -> Dictionary:
	var given: Dictionary = raw if raw is Dictionary else {}
	var colors: Array = []
	var raw_colors: Variant = given.get("colors", [])
	if raw_colors is Array:
		for c in raw_colors:
			if colors.size() < MAX_COLORS:
				colors.append(String(c) if GameColors.has(String(c)) else FALLBACK_COLOR)
	var runs: Array = []
	if given.get("runs") is Array:
		var raw_runs: Array = given["runs"]
		for r in ROWS:
			var row := String(raw_runs[r]) if r < raw_runs.size() and raw_runs[r] is String else ""
			runs.append(row if _row_right(row, colors.size()) else _encode(_decode(row, colors.size()), 0))
	elif given.get("rows") is Array:
		var old: Array = given["rows"]
		for r in OLD_ROWS:
			var line := String(old[r]) if r < old.size() and old[r] is String else ""
			var wide := PackedByteArray()
			wide.resize(COLUMNS)
			for c in OLD_COLUMNS:
				var ch := line[c] if c < line.length() else BARE
				var index := int(ch) if ch.is_valid_int() and int(ch) >= 1 and int(ch) <= mini(colors.size(), 9) else 0
				for k in GRAIN:
					wide[c * GRAIN + k] = index
			for k in GRAIN:                      # a square that reached past the mask's edge: only what is on it
				var cut := wide.duplicate()
				for c in COLUMNS:
					if cut[c] != 0 and not on_mask(c, r * GRAIN + k):
						cut[c] = 0
				runs.append(_encode(cut, 0))
	else:
		return {"colors": colors, "runs": blank()["runs"]}
	return {"colors": colors, "runs": runs}


## Whether a row is written as it is kept: runs of a count and a symbol, COLUMNS pixels in all, every symbol bare or
## one of `colors` colors, and no run that could be joined to the one before.
static func _row_right(row: String, colors: int) -> bool:
	var total := 0
	var count := 0
	var counted := false
	var last := ""
	for i in row.length():
		var ch := row[i]
		var code := row.unicode_at(i)
		if code >= 48 and code <= 57:                         # a digit of the count
			if not counted and code == 48:
				return false                                  # no count starts with 0
			count = count * 10 + code - 48
			counted = true
			continue
		if ch != BARE and (SYMBOLS.find(ch) < 0 or SYMBOLS.find(ch) >= colors):
			return false
		if ch == last or (counted and count == 1):
			return false
		total += count if counted else 1
		count = 0
		counted = false
		last = ch
	return total == COLUMNS and not counted


## A row's pixels (COLUMNS of them: 0 bare, 1 the first color), from its runs; whatever is wrong in it is bare.
static func _decode(row: String, colors: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(COLUMNS)
	var at := 0
	var count := 0
	var counted := false
	for i in row.length():
		var code := row.unicode_at(i)
		if code >= 48 and code <= 57:
			count = mini(count * 10 + code - 48, COLUMNS)
			counted = true
			continue
		var index := SYMBOLS.find(row[i]) + 1
		if index > colors:
			index = 0
		for k in (count if counted else 1):
			if at < COLUMNS:
				out[at] = index
				at += 1
		count = 0
		counted = false
	return out


## The runs of COLUMNS pixels of `pixels`, from `from`.
static func _encode(pixels: PackedByteArray, from: int) -> String:
	var out := ""
	var c := 0
	while c < COLUMNS:
		var index := pixels[from + c]
		var e := c + 1
		while e < COLUMNS and pixels[from + e] == index:
			e += 1
		out += ("" if e - c == 1 else str(e - c)) + (BARE if index == 0 else SYMBOLS[index - 1])
		c = e
	return out


## A texture's pixels, COLUMNS * ROWS of them, the top row first: 0 bare, 1 its first color.
static func pixels(paint: Dictionary) -> PackedByteArray:
	var out := PackedByteArray()
	var colors: int = (paint["colors"] as Array).size()
	for row in paint["runs"]:
		out.append_array(_decode(String(row), colors))
	return out


## The texture of these colors and pixels (as `pixels` gives them).
static func from_pixels(colors: Array, p_pixels: PackedByteArray) -> Dictionary:
	var runs: Array = []
	for r in ROWS:
		runs.append(_encode(p_pixels, r * COLUMNS))
	return {"colors": colors.duplicate(), "runs": runs}


## The color of a pixel, "" for bare.
static func at(paint: Dictionary, col: int, row: int) -> String:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS:
		return ""
	var colors: Array = paint["colors"]
	var index := _decode(String(paint["runs"][row]), colors.size())[col]
	return "" if index == 0 else String(colors[index - 1])


## How many pixels are painted, in all or (`index` from 1) in one color.
static func painted(paint: Dictionary, index: int = -1) -> int:
	var n := 0
	var want := SYMBOLS[index - 1] if index >= 1 and index <= MAX_COLORS else ""
	for row in paint.get("runs", []):
		var line := String(row)
		var count := 0
		var counted := false
		for i in line.length():
			var code := line.unicode_at(i)
			if code >= 48 and code <= 57:
				count = count * 10 + code - 48
				counted = true
				continue
			if line[i] != BARE and (index < 0 or line[i] == want):
				n += count if counted else 1
			count = 0
			counted = false
	return n


## Whether a pixel is the mask's: any of it on the mask's front (not wholly over an eye hole, not wholly off the
## edge), the same on every head. What is painted there is cut to the front by the mask's own pieces; a pixel that
## is not the mask's is never seen, and is SURROUND in a picture.
static func on_mask(col: int, row: int) -> bool:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS:
		return false
	if _on_mask.is_empty():
		_on_mask.resize(COLUMNS * ROWS)
		var parts := LowpolyMask.half(MirrorCuts.CX)
		var half_columns := COLUMNS / 2
		# The front is the left plate's strips (convex, across <= 0) and their mirror images. A pixel's row is a
		# band; where a strip crosses the band it reaches from its least to its greatest across there, and every
		# place between is on it (it is convex): so a pixel touches the strip when it lies across that reach.
		for piece in LowpolyMask.strips(parts[0], parts[1]):
			var poly: Array = piece
			for r in ROWS:
				var z1 := TOP - r * CELL
				var z0 := z1 - CELL
				var lo := INF
				var hi := -INF
				for i in poly.size():
					var a: Array = poly[i]
					var b: Array = poly[(i + 1) % poly.size()]
					var az := float(a[1])
					var bz := float(b[1])
					if az > z0 + 1e-9 and az < z1 - 1e-9:
						lo = minf(lo, float(a[0]))
						hi = maxf(hi, float(a[0]))
					for edge in [z0 + 1e-9, z1 - 1e-9]:
						var z: float = edge
						if (az - z) * (bz - z) < 0.0:
							var x: float = float(a[0]) + (z - az) / (bz - az) * (float(b[0]) - float(a[0]))
							lo = minf(lo, x)
							hi = maxf(hi, x)
				if hi < lo:
					continue
				for c in half_columns:
					var x0 := LEFT + c * CELL
					if x0 + CELL > lo + 1e-9 and x0 < hi - 1e-9:
						_on_mask[r * COLUMNS + c] = 1
						_on_mask[r * COLUMNS + COLUMNS - 1 - c] = 1
	return _on_mask[row * COLUMNS + col] == 1


# ------------------------------------------------------------ as a picture --

## A texture as the rig draws it, COLUMNS by ROWS pixels: a painted pixel its color, a bare one see-through.
static func picture(paint: Dictionary) -> Image:
	var image := Image.create(COLUMNS, ROWS, false, Image.FORMAT_RGBA8)
	var shades: Array = (paint["colors"] as Array).map(func(n: String) -> Color: return GameColors.color(n))
	var all := pixels(paint)
	for r in ROWS:
		for c in COLUMNS:
			var index := all[r * COLUMNS + c]
			if index > 0:
				image.set_pixel(c, r, shades[index - 1])
	return image


## A texture as a picture to work on in a paint program: as `picture`, with what is off the mask SURROUND.
## `blank()`'s is the canvas.
static func to_image(paint: Dictionary) -> Image:
	var image := picture(paint)
	for r in ROWS:
		for c in COLUMNS:
			if not on_mask(c, r):
				image.set_pixel(c, r, SURROUND)
	return image


## The picture to start a texture from: nothing painted.
static func canvas() -> Image:
	return to_image(blank())


## A picture as a texture: {"paint": the texture ({} if it cannot be one), "why": why not ("" if it can), "said":
## what became of its colors ("" if they are as drawn)}. The picture is COLUMNS by ROWS pixels. A pixel off the mask
## is ignored; one more see-through than SOLID is bare; any other is painted in the nearest of the game's colors.
## The colors are numbered as they are met, the top row first. More than MAX_COLORS: the most used are kept (of two
## used as much, the one met first), and the pixels of the others take the nearest kept.
static func from_image(image: Image) -> Dictionary:
	if image == null or image.is_empty():
		return {"paint": {}, "why": "That file is not a picture that can be read.", "said": ""}
	if image.get_width() != COLUMNS or image.get_height() != ROWS:
		return {"paint": {}, "why": "That picture is %d by %d pixels. A texture is %d by %d: start from Export blank PNG."
			% [image.get_width(), image.get_height(), COLUMNS, ROWS], "said": ""}
	var names: Array = []          # the colors met, in order
	var used: Array = []           # how many pixels of each
	var by_value := {}             # a pixel's color (rgba32) -> its number in `names`, from 1
	var off_list := 0              # the picture's colors that are not the game's
	var grid := PackedByteArray()
	grid.resize(COLUMNS * ROWS)
	for r in ROWS:
		for c in COLUMNS:
			if not on_mask(c, r):
				continue
			var px := image.get_pixel(c, r)
			if px.a < SOLID:
				continue
			var solid := Color(px.r, px.g, px.b)
			var key := solid.to_rgba32()
			if not by_value.has(key):
				var name := GameColors.nearest(solid)
				if GameColors.color(name).to_rgba32() != key:
					off_list += 1
				if not names.has(name):
					names.append(name)
					used.append(0)
				by_value[key] = names.find(name) + 1
			var index: int = by_value[key]
			used[index - 1] += 1
			grid[r * COLUMNS + c] = index
	var kept: Array = names.duplicate()
	var renumber := PackedByteArray()          # a color's number as met -> its number as kept
	renumber.resize(names.size() + 1)
	if names.size() > MAX_COLORS:
		var order: Array = range(names.size())
		order.sort_custom(func(a: int, b: int) -> bool: return used[a] > used[b] or (used[a] == used[b] and a < b))
		order.resize(MAX_COLORS)
		order.sort()
		kept = order.map(func(i: int) -> String: return names[i])
	for i in names.size():
		var index := kept.find(names[i])
		renumber[i + 1] = (index if index >= 0 else kept.find(GameColors.nearest(GameColors.color(names[i]), kept))) + 1
	for i in grid.size():
		grid[i] = renumber[grid[i]]
	var said: Array = []
	if off_list > 0:
		said.append("%d of its colors %s not the game's: each became the nearest." % [off_list, "is" if off_list == 1 else "are"])
	if names.size() > MAX_COLORS:
		said.append("It has %d colors and a texture holds %d: the least used became their nearest." % [names.size(), MAX_COLORS])
	return {"paint": from_pixels(kept, grid), "why": "", "said": " ".join(said)}


## Whether two textures paint the same pixels in the same colors (their colors may be numbered differently).
static func same(a: Dictionary, b: Dictionary) -> bool:
	var pa := pixels(a)
	var pb := pixels(b)
	var ca: Array = a["colors"]
	var cb: Array = b["colors"]
	for i in pa.size():
		if (ca[pa[i] - 1] if pa[i] > 0 else "") != (cb[pb[i] - 1] if pb[i] > 0 else ""):
			return false
	return true
