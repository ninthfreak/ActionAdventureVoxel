class_name SweepBoards
## The editor's sweep board in the game's world (docs/sweep-boards.md): a block of sign whose two-color
## pixels a carriage sets, column by column. The sign itself is VoxelCharacterMaker's (SweepSign, its
## SPEC.md 7.11). Here is which blocks are one sign, and what is on each.
##
## A block is an object of one cell. What it shows is its own, in VoxelWorld.objects[at]["pictures"]:
## {"size": "small", "icons": four of them, top left, top right, bottom left, bottom right} or
## {"size": "large", "icons": [one]}. So blocks join and part without anything to settle, and small and
## large can be side by side on one sign.
##
## Or it changes by itself: ["loop"] is a list of such, each with its "seconds" too, one after another and
## over again. All of them go by one clock, so the blocks of a sign change together, joined when they may be.

const ID := "sweep-board"
const SETTINGS_FILE := "res://sweep_board.json"      ## both from the editor's export
const ICONS_FILE := "res://sweep_icons.json"
const DEEP := SweepSign.DEPTH                        ## how deep a sign is, from its front to the back of its block: it hangs on the wall behind
const BLANK := ""
const SECONDS_LEAST := 10.0                          ## a long sign takes that to be swept
const SECONDS_MOST := 3600.0
const LOOP_MOST := 64

static var _settings := {}
static var clock := 0.0                              ## of the signs that change by themselves, in seconds (PlacedObjects runs it)

static func load_up() -> void:
	var made: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_FILE)) if FileAccess.file_exists(SETTINGS_FILE) else null
	_settings = made if made is Dictionary else {}
	if not FileAccess.file_exists(ICONS_FILE) or SweepIcons.load_roster(ICONS_FILE) < 0:
		SweepIcons.roster = SweepIcons.starters()

static func setting(what: String) -> Variant:
	return _settings.get(what, SweepSign.DEFAULTS[what])

static func icons() -> Array:
	return SweepIcons.roster.keys()

# --- What is on a block ---------------------------------------------------------

static func slots_in(size: String) -> int:
	return SweepIcons.slots(size, 1)

## Now.
static func pictures_of(object: Dictionary) -> Dictionary:
	if object.has("loop"):
		var loop: Array = object["loop"]
		var into := fmod(clock, loop.reduce(func(sum: float, each: Dictionary) -> float: return sum + each["seconds"], 0.0))
		for each: Dictionary in loop:
			into -= each["seconds"]
			if into < 0.0:
				return {"size": each["size"], "icons": each["icons"]}
	return object.get("pictures", {"size": SweepIcons.SMALL, "icons": [BLANK, BLANK, BLANK, BLANK]})

## As it is kept, from a file; {} if it is not in order. An icon there is no more stays, and shows blank.
static func checked(found: Variant) -> Dictionary:
	if not found is Dictionary or not found.get("size") in [SweepIcons.SMALL, SweepIcons.LARGE] or not found.get("icons") is Array:
		return {}
	var its: Array = found["icons"]
	if its.size() != slots_in(found["size"]) or not its.all(func(one: Variant) -> bool: return one is String):
		return {}
	return {"size": found["size"], "icons": its.duplicate()}

## A loop as it is kept, from a file; [] if it is not in order.
static func checked_loop(found: Variant) -> Array:
	var out := []
	if not found is Array or found.size() > LOOP_MOST:
		return []
	for each: Variant in found:
		var its := checked(each)
		if its.is_empty() or not (each.get("seconds") is float or each.get("seconds") is int) or not is_finite(each["seconds"]):
			return []
		its["seconds"] = clampf(each["seconds"], SECONDS_LEAST, SECONDS_MOST)
		out.append(its)
	return out

## The same with one icon put in a slot. In the other size, the rest of the block is blank.
static func with_icon(pictures: Dictionary, size: String, slot: int, icon: String) -> Dictionary:
	var its: Array = []
	if pictures["size"] == size:
		its = pictures["icons"].duplicate()
	else:
		its.resize(slots_in(size))
		its.fill(BLANK)
	its[slot] = icon
	return {"size": size, "icons": its}

static func with(object: Dictionary, pictures: Dictionary) -> Dictionary:
	var out := object.duplicate()
	out.erase("loop")
	out["pictures"] = pictures
	return out

static func with_loop(object: Dictionary, loop: Array) -> Dictionary:
	var out := object.duplicate()
	out.erase("pictures")
	out["loop"] = loop
	return out

# --- Which blocks are one sign --------------------------------------------------

## To the next block of a sign, as one sees it from the front: to the right.
static func onward(turn: int) -> Vector3i:
	return Vector3i((Basis(Vector3.UP, turn * PI * 0.5) * Vector3.LEFT).round())

## All signs among these objects: [[the turn, its cells from the viewer's left], ...].
static func signs_in(objects: Dictionary) -> Array:
	var out := []
	var is_there := func(at: Vector3i, turn: int) -> bool:
		var one: Variant = objects.get(at)
		return one != null and one["turn"] == turn and ObjectRegistry.is_board(one["id"])
	var most := maxi(1, int(setting("max_merge")))
	for at: Vector3i in objects:
		if not ObjectRegistry.is_board(objects[at]["id"]):
			continue
		var turn: int = objects[at]["turn"]
		var step := onward(turn)
		if is_there.call(at - step, turn):
			continue
		var cells: Array[Vector3i] = []
		while is_there.call(at, turn):
			cells.append(at)
			at += step
			if cells.size() == most:
				out.append([turn, cells])
				cells = []
		if cells:
			out.append([turn, cells])
	return out

## The cells of the sign that the board in this cell is part of, from the viewer's left. [] for none.
static func sign_at(objects: Dictionary, at: Vector3i) -> Array[Vector3i]:
	for each: Array in signs_in(objects):
		if at in each[1]:
			return each[1]
	return []

# --- Its pixels -----------------------------------------------------------------

static func pixels() -> int:
	return clampi(int(setting("pixels_per_block")), 4, 64) / 2 * 2    # as SweepSign takes it

## Of one block: a row after another from the top, 1 lit.
static func bits_of(pictures: Dictionary) -> PackedByteArray:
	return SweepIcons.compose(pictures["icons"], pictures["size"], 1, pixels())

## Blocks' pixels put side by side.
static func joined(blocks: Array) -> PackedByteArray:
	var ppb := pixels()
	var out := PackedByteArray()
	for row in ppb:
		for bits: PackedByteArray in blocks:
			out.append_array(bits.slice(row * ppb, (row + 1) * ppb))
	return out

## One block's out of a sign's.
static func part_of(bits: PackedByteArray, block: int, blocks: int) -> PackedByteArray:
	var ppb := pixels()
	var out := PackedByteArray()
	for row in ppb:
		var from := (row * blocks + block) * ppb
		out.append_array(bits.slice(from, from + ppb))
	return out

## A sign that shows these already, without a sweep.
static func make(blocks: int, shown: PackedByteArray, sound := true) -> SweepSign:
	var with_sound := _settings.duplicate()
	if not sound:
		with_sound["sound"] = false
	var made := SweepSign.make(blocks, with_sound)
	if shown.has(1):
		var state := made.to_dict()
		state["shown"] = SweepIcons.pack_bits(shown)
		state["target"] = state["shown"]
		made.from_dict(state)
	return made

## A picture of pixels, in the board's two colors.
static func texture_of(bits: PackedByteArray, wide: int) -> ImageTexture:
	var image := Image.create_empty(wide, bits.size() / wide, false, Image.FORMAT_RGB8)
	var colors := [GameColors.color(str(setting("color_a"))), GameColors.color(str(setting("color_b")))]
	for i in bits.size():
		image.set_pixel(i % wide, i / wide, colors[bits[i]])
	return ImageTexture.create_from_image(image)
