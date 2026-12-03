@tool
class_name MaskPaint
extends RefCounted

## A painted texture for the full-face mask (owner, 2026-12: "textures for plain face mask"; made on the editor's Misc
## tab): a grid of squares over the mask's front, ROWS rows of COLUMNS, each square CELL wide (2 cm: "Build it as shown
## with B"), each bare or one of the texture's own colors. The mask is the character's mask color under it.
##
## Kept in the wardrobe by name (Wardrobe.mask_textures) as {"colors": [color names], "rows": [ROWS strings of COLUMNS
## characters]}: "." a bare square, "1" to "9" the texture's first to ninth color. The top row first, the figure's
## right (across < 0) at the left of each row, as the mask is seen from the front. The fold between the plates runs
## between the middle two columns.
##
## LowpolyMask paints it (and lowpoly/mask.py, the same way, corner for corner): each row's squares of one color side
## by side on one plate are one run, a rectangle, cut to the plate's front where it is not wholly on it, never into the
## eye holes.

## The grid, in the plates' flat terms (across from the middle, height): the whole front inside it.
const CELL := 0.5
const LEFT := -8.0
const TOP := 40.0
const COLUMNS := 32
const ROWS := 30
const BARE := "."
## A texture has at most this many colors (one digit each).
const MAX_COLORS := 9
## A color that is not one of the game's is painted in this.
const FALLBACK_COLOR := "warm gray 1"
## A square can be painted when at least this much of it is on the mask's front (not over an eye hole, not off the
## edge): the editor's rule. What is painted is cut to the front all the same.
const PAINTABLE := 0.2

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

static var _paintable: PackedByteArray = PackedByteArray()


## The textures a new wardrobe starts with.
static func starters() -> Dictionary:
	return {"Skull": clean({"colors": ["warm gray 1"], "rows": SKULL}),
		"War paint": clean({"colors": ["blue 3", "red 2"], "rows": WAR_PAINT})}


## A texture with nothing painted and no colors.
static func blank() -> Dictionary:
	var rows: Array = []
	for r in ROWS:
		rows.append(BARE.repeat(COLUMNS))
	return {"colors": [], "rows": rows}


## A texture as it is kept: at most MAX_COLORS colors, each one of the game's (else FALLBACK_COLOR); ROWS rows of
## COLUMNS squares, each bare or the number of one of its colors (anything else bare).
static func clean(raw: Variant) -> Dictionary:
	var given: Dictionary = raw if raw is Dictionary else {}
	var colors: Array = []
	var raw_colors: Variant = given.get("colors", [])
	if raw_colors is Array:
		for c in raw_colors:
			if colors.size() < MAX_COLORS:
				colors.append(String(c) if GameColors.has(String(c)) else FALLBACK_COLOR)
	var rows: Array = []
	var raw_rows: Variant = given.get("rows", [])
	for r in ROWS:
		var line := String(raw_rows[r]) if raw_rows is Array and r < (raw_rows as Array).size() else ""
		var out := ""
		for c in COLUMNS:
			var ch := line[c] if c < line.length() else BARE
			out += ch if ch.is_valid_int() and int(ch) >= 1 and int(ch) <= colors.size() else BARE
		rows.append(out)
	return {"colors": colors, "rows": rows}


## The color of a square, "" for bare.
static func at(paint: Dictionary, col: int, row: int) -> String:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS:
		return ""
	var ch := String(paint["rows"][row])[col]
	return "" if ch == BARE else String(paint["colors"][int(ch) - 1])


## Paint a square with the texture's color number `index` (from 1), or bare it with 0. Whether it changed.
static func put(paint: Dictionary, col: int, row: int, index: int) -> bool:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS or index < 0 or index > (paint["colors"] as Array).size():
		return false
	var line := String(paint["rows"][row])
	var ch := BARE if index == 0 else str(index)
	if line[col] == ch:
		return false
	line[col] = ch
	paint["rows"][row] = line
	return true


## The square opposite, across the fold.
static func mirror_column(col: int) -> int:
	return COLUMNS - 1 - col


## How many squares are painted, in all or (`index` from 1) in one color.
static func painted(paint: Dictionary, index: int = -1) -> int:
	var n := 0
	for line in paint["rows"]:
		for ch in String(line):
			if ch != BARE and (index < 0 or int(ch) == index):
				n += 1
	return n


## Add a color to the texture. Its number (from 1); the number it already has if it has it; 0 if it is full.
static func add_color(paint: Dictionary, color: String) -> int:
	var colors: Array = paint["colors"]
	var have := colors.find(color)
	if have >= 0:
		return have + 1
	if colors.size() >= MAX_COLORS:
		return 0
	colors.append(color)
	return colors.size()


## Change one of the texture's colors (number `index`, from 1): every square painted in it follows. A color it already
## has elsewhere: the two become one. The number the squares have now.
static func change_color(paint: Dictionary, index: int, color: String) -> int:
	var colors: Array = paint["colors"]
	var other := colors.find(color) + 1
	if other == index or other == 0:
		colors[index - 1] = color
		return index
	_renumber(paint, index, other)
	remove_color(paint, index)
	return other if other < index else other - 1


## Take a color out of the texture: the squares painted in it are bare, and the colors after it move up one.
static func remove_color(paint: Dictionary, index: int) -> void:
	var colors: Array = paint["colors"]
	if index < 1 or index > colors.size():
		return
	_renumber(paint, index, 0)
	for k in range(index + 1, colors.size() + 1):
		_renumber(paint, k, k - 1)
	colors.remove_at(index - 1)


static func _renumber(paint: Dictionary, from: int, to: int) -> void:
	var a := str(from)
	var b := BARE if to == 0 else str(to)
	for r in ROWS:
		paint["rows"][r] = String(paint["rows"][r]).replace(a, b)


## Whether a square can be painted: enough of it on the mask's front (PAINTABLE), the same on every head.
static func paintable(col: int, row: int) -> bool:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS:
		return false
	if _paintable.is_empty():
		_paintable.resize(COLUMNS * ROWS)
		var parts := LowpolyMask.half(MirrorCuts.CX)
		var outline: Array = parts[0]
		var hole: Array = (parts[1] as Array)[0]
		var flip := func(poly: Array) -> Array:
			var out: Array = []
			for i in range(poly.size() - 1, -1, -1):
				out.append([-float(poly[i][0]), float(poly[i][1])])
			return out
		for r in ROWS:
			for c in COLUMNS:
				var x0 := LEFT + c * CELL
				var z1 := TOP - r * CELL
				var right := x0 >= 0.0
				var ring: Array = flip.call(outline) if right else outline
				var h: Array = flip.call(hole) if right else hole
				var on := absf(LowpolyMask._area2(LowpolyMask._clip(ring, x0, x0 + CELL, z1 - CELL, z1))) * 0.5
				on -= absf(LowpolyMask._area2(LowpolyMask._clip(h, x0, x0 + CELL, z1 - CELL, z1))) * 0.5
				_paintable[r * COLUMNS + c] = 1 if on >= PAINTABLE * CELL * CELL else 0
	return _paintable[row * COLUMNS + col] == 1
