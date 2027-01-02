@tool
class_name ObjectShape
extends RefCounted

## An object in the world (SPEC.md section 7.10): a thing that is neither a block nor held by a person -- a vehicle,
## an appliance, a gun on a mount, a telephone -- made of a few parts (HeldItemShape's), in colors (its roles and
## palettes, as a held item's: a red car and a blue car are one object), taking a space of one block or more: its
## size in blocks, across, deep and tall (GarmentItem.blocks_size).
##
## Kept as a GarmentItem of the slot OBJECT, so that the Items tab's handles, panels, palettes and undo work on it as
## they do on a held item.
##
## Its space, in the figure's units (24 a meter; SPEC.md section 2): x across from -12 * across to 12 * across, y front
## to back the same by its depth, z up from 0 to 24 * tall. The origin is the middle of its floor, and its front faces
## -y, as a figure's does: in Godot, -z. The game reads it as a .glb and a .json beside it (ObjectGlb).
##
## Moving pieces (owner, 2026-12): a piece is some of the object's parts that move together, one way: a hinge turns
## about its pivot between two ends (a door, a gun's barrel), a slide moves along its axis between two ends (a
## drawer), a spin turns all the way round (a wheel, a dial). The axis is one of the object's three: across, deep or
## up. A piece sits on the body (the parts in no piece, which never move) or on another piece, and moves with it: a
## car's front wheel spins on a steering hinge. As built, every piece is at rest, at 0; a hinge's ends are in degrees,
## a slide's in the figure's units. The game moves them: ObjectGlb writes each piece as a node at its pivot.
##
## Spots (owner, 2026-12): where a person stands to use the object (STAND: the floor in front of a telephone, a car's
## door), sits on it (SEAT: a car's driver) or lies on it, on their back (LIE: a bed), each with a name the game asks for it by, a place, and a facing, a turn
## about up only (0: facing the object's front, -y; 90: its left, +x). A stand spot's place is where the feet stand; a
## seat's is on the seat, where the hips sit (seat_point: every body sits on it, whatever its size); a
## lie spot's is on the mattress, under the middle of the head, and its facing is the way the feet point. A spot sits on the
## body or on a piece, and moves with it: a gunner's seat turns with the gun.
##
## Keyed clips (owner, 2026-12): its pieces moved over time, played by name (ObjectClips).

const MAX_BLOCKS := 8                   ## the most blocks an object takes each way
const OUTSIDE_BY := 0.01                ## how far past its space a corner may be before a part is said to reach out
const AXES: Array[String] = ["Across", "Deep", "Tall"]

const HINGE := "hinge"
const SLIDE := "slide"
const SPIN := "spin"
const MOTIONS: Array[String] = [HINGE, SLIDE, SPIN]
const MOTION_LABELS: Array[String] = ["Hinge", "Slide", "Spin"]
## The ways a piece moves along or about: the object's across (x), deep (y, the front is -) and up (z).
const PIECE_AXES: Array[String] = ["across", "deep", "up"]
const PIECE_AXIS_LABELS: Array[String] = ["Across", "Deep", "Up"]
const HINGE_ENDS: Array[float] = [0.0, 90.0]    ## a new hinge's ends, in degrees
const SLIDE_ENDS: Array[float] = [0.0, 12.0]    ## a new slide's, in units (half a meter)
const HINGE_REACH := 180.0                      ## a hinge's ends are within this many degrees of rest
const PIECE_NAME := "Piece"
## What a piece's name may not hold (it is a node's name in the game, and Godot will not have these in one).
const NOT_IN_NAME: Array[String] = [".", ":", "@", "/", "\\", "\"", "%"]
## The name of every mesh in the exported scene: no piece or spot is given it (ObjectGlb.SHAPE).
const SHAPE_NAME := "shape"
## What else a node of an exported object may be called, and so no piece or spot is.
const TAKEN: Array[String] = [SHAPE_NAME, ItemLight.LIGHT, ItemLight.GLOW, ItemLight.FLICKER]

const STAND := "stand"
const SEAT := "seat"
const LIE := "lie"
const SPOT_KINDS: Array[String] = [STAND, SEAT, LIE]
const SPOT_KIND_LABELS: Array[String] = ["Stand", "Seat", "Lie"]
const SPOT_NAME := "Spot"
const FACING_STEP := 15.0                       ## a facing dragged in the view goes by this many degrees

## The starter objects: id -> name. A new game starts with these, to start from and to see what an object is.
const STARTERS: Array[String] = ["telephone", "chair", "door", "window", "window_four_pane", "ladder", "ladder_half", "ladder_quarter", "fuel_drum",
	"pipe", "pipe_corner", "pipe_valve", "pump_jack"]
const STARTER_NAMES := {"telephone": "Telephone", "chair": "Chair", "door": "Door", "window": "Window",
	"window_four_pane": "Window, four panes"}
## The palettes the starter furniture shares, so that a room of it can match: the wood of each. Oak is first by name too, so
## it is the one shown first.
const WOODS := {"oak": "warm gray 5", "walnut": "olive 1", "white": "cool gray 4"}
## And its skins that are not wood (owner, 2026-12: "steel and various plastic skins for the door", then for the chair and the
## windows): what is wood in the others, and the door's frame and its knob. The plastics are the first setting's division colors, as near the plastic textures' as the 64 come.
const GLASS_COLOR := "blue 5"
const SKINS := {"steel": ["cool gray 3", "cool gray 2", "warm gray 1"],
	"plastic black": ["sage 1", "warm gray 1", "cool gray 3"], "plastic violet": ["purple 3", "purple 2", "cool gray 4"],
	"plastic rust brown": ["brown 2", "brown 1", "cool gray 4"], "plastic orange": ["brown 3", "brown 2", "warm gray 1"],
	"plastic magenta": ["pink 1", "rose 3", "cool gray 4"], "plastic green": ["green 1", "sage 1", "cool gray 4"],
	"plastic pale blue": ["blue 5", "blue 4", "warm gray 1"]}


## The blocks an object takes, [across, deep, tall]: an engine may take more than any other.
static func blocks_of(it: GarmentItem) -> Array:
	return clean_size(it.blocks_size, EngineShape.MOST_BLOCKS if it.is_engine() else MAX_BLOCKS)


## A size in blocks from a file or a click: three whole numbers from 1 to `most`.
static func clean_size(raw: Variant, most: int = MAX_BLOCKS) -> Array:
	var out: Array = [1, 1, 1]
	if raw is Array:
		for i in mini(3, (raw as Array).size()):
			var v: Variant = raw[i]
			if v is int or v is float:
				out[i] = clampi(int(v), 1, most)
	return out


## A new object: one box, a block's size, standing in the middle of one block, in two roles.
static func make(id: String, name: String) -> GarmentItem:
	var it := GarmentItem.create(id, name, "object")
	it.slot = GarmentItem.OBJECT
	it.roles = ["main", "detail"]
	it.palettes = {GarmentItem.DEFAULT_PALETTE: GarmentItem.HELD_START_COLORS.duplicate()}
	var box := HeldItemShape.new_part("box", "main")
	box["position"] = [0.0, 0.0, 6.0]
	box["size"] = [12.0, 12.0, 12.0]
	it.parts = [box]
	it.blocks_size = [1, 1, 1]
	return it


## A free name for a new object ("Object", "Object 2", ...).
static func free_name(game: GameFile, base: String = "Object", maker: String = GarmentItem.OBJECT) -> String:
	var taken := {}
	for id in game.item_ids_made_on(maker):
		taken[game.item(id).name] = true
	if not taken.has(base):
		return base
	var n := 2
	while taken.has("%s %d" % [base, n]):
		n += 1
	return "%s %d" % [base, n]


static func starters() -> Array[GarmentItem]:
	var out: Array[GarmentItem] = []
	for id in STARTERS:
		out.append(starter(id))
	return out


static func starter(id: String) -> GarmentItem:
	var it := make(id, String(STARTER_NAMES.get(id, StarterWorks.NAMES.get(id, id))))
	if id in StarterWorks.IDS:
		StarterWorks.build(it)
		return it
	match id:
		"telephone":                    # a desk telephone with a dial, about 25 cm across, on the floor of its block
			it.roles = ["body", "dial"]
			it.palettes = {"black": {"body": "warm gray 1", "dial": "cool gray 4"},
				"red": {"body": "red 2", "dial": "cool gray 4"}}
			it.parts = [_part("box", "body", [0.0, 0.5, 1.25], [6.0, 7.0, 2.5]),
				_part("cylinder", "dial", [0.0, -1.4, 2.75], [3.6, 3.6, 0.5], [0.0, 0.0, 0.0], 12),
				_part("box", "body", [0.0, 1.6, 3.3], [7.0, 1.8, 1.4]),
				_part("box", "body", [-3.0, 1.6, 2.8], [1.6, 2.2, 1.4]),
				_part("box", "body", [3.0, 1.6, 2.8], [1.6, 2.2, 1.4])]
			it.parts[1]["piece"] = "Dial"   # the dial spins (it lies flat: a piece turns about one of three axes)
			it.pieces = [_piece("Dial", "", [0.0, -1.4, 2.75], SPIN, "up")]
			it.spots = [_spot("Caller", STAND, "", [0.0, -20.0, 0.0], 180.0)]      # in front of it, facing it
			# a number dialed: the dial turned clockwise, seen from above (the left-hand way about up), and back
			it.clips = [ObjectClips.clean_clip({"name": "Dial", "length": 1.5,
				"keys": {"Dial": [[0.0, 0.0], [0.5, -270.0], [1.5, 0.0]]}})]
		"chair":                        # a real one's size: its seat 45 cm high (the table's 75 suits it), 87 cm in all
			_woods(it, "wood", {})
			add_skins(it)
			it.parts = [_box("wood", [-5.0, 5.0], [-4.2, 5.0], [9.8, 10.8])]                       # the seat
			for x: Array in [[-4.8, -3.6], [3.6, 4.8]]:
				it.parts.append(_box("wood", x, [-4.0, -2.8], [0.0, 9.8]))                         # a front leg
				it.parts.append(_box("wood", x, [3.8, 5.0], [0.0, 20.8]))                          # a back one, up to the top
				it.parts.append(_box("wood", x, [-2.8, 3.8], [8.2, 9.8]))                          # the rail between them
			for z: Array in [[17.6, 20.2], [13.4, 15.4]]:                                          # the back
				it.parts.append(_box("wood", [-3.6, 3.6], [4.1, 4.7], z))
			it.parts.append(_box("wood", [-3.6, 3.6], [-3.7, -3.1], [8.2, 9.8]))
			it.spots = [_spot("Seat", SEAT, "", [0.0, -0.6, 10.8], 0.0)]
		"door":                         # 1 block across and 2 tall. Shut, it is at the front; it opens back into its own space
			it.blocks_size = [1, 1, 2]
			_woods(it, "door", {"frame": "", "metal": "warm gray 1"})
			for wood: Array in [["oak", "olive 1"], ["walnut", "warm gray 5"], ["white", "cool gray 3"]]:
				it.palettes[wood[0]]["frame"] = wood[1]
			add_skins(it)
			it.parts = [_box("frame", [-12.0, -11.0], [-12.0, -9.6], [0.0, 48.0]),
				_box("frame", [11.0, 12.0], [-12.0, -9.6], [0.0, 48.0]),
				_box("frame", [-11.0, 11.0], [-12.0, -9.6], [47.0, 48.0])]
			var leaf: Array = [_box("door", [-7.9, 7.9], [-10.85, -10.55], [5.2, 43.5]),           # its two panels, set back
				_box("door", [-11.0, -7.9], [-11.4, -10.0], [0.0, 47.0]), _box("door", [7.9, 11.0], [-11.4, -10.0], [0.0, 47.0]),
				_box("door", [-7.9, 7.9], [-11.4, -10.0], [0.0, 5.2]), _box("door", [-7.9, 7.9], [-11.4, -10.0], [20.5, 23.5]),
				_box("door", [-7.9, 7.9], [-11.4, -10.0], [43.5, 47.0])]
			for y: Array in [[-11.6, -11.4], [-10.0, -9.8]]:                                       # a plate and a knob, each side
				leaf.append(_box("metal", [8.7, 10.1], y, [21.8, 25.4]))
			for y in [-11.5, -9.5]:
				leaf.append(_part("sphere", "metal", [9.4, y, 23.9], [1.4, 1.0, 1.4], [0.0, 0.0, 0.0], 6))
			for part: Dictionary in leaf:
				part["piece"] = "Door"
			it.parts.append_array(leaf)
			it.pieces = [_piece("Door", "", [-11.0, -10.0, 0.0], HINGE, "up")]                     # 0 to 90: its back edge
			it.clips = [ObjectClips.clean_clip({"name": Openable.OPEN, "length": 0.6, "keys": {"Door": [[0.0, 0.0], [0.6, 90.0]]}})]
		"window", "window_four_pane":   # a block across and tall, the glass in the middle of the wall: the same from both sides
			_woods(it, "frame", {"glass": GLASS_COLOR})
			add_skins(it)
			it.finishes = {"glass": LightSettings.GLASS}
			it.parts = [_box("frame", [-12.0, 12.0], [-2.4, 2.4], [0.0, 1.4]),                     # the sill
				_box("frame", [-12.0, 12.0], [-1.4, 1.4], [22.6, 24.0]),
				_box("frame", [-12.0, -10.6], [-1.4, 1.4], [1.4, 22.6]), _box("frame", [10.6, 12.0], [-1.4, 1.4], [1.4, 22.6]),
				_box("glass", [-10.6, 10.6], [-0.1, 0.1], [1.4, 22.6])]
			if id == "window_four_pane":
				it.parts.append_array([_box("frame", [-0.5, 0.5], [-0.8, 0.8], [1.4, 22.6]),
					_box("frame", [-10.6, -0.5], [-0.8, 0.8], [11.5, 12.5]), _box("frame", [0.5, 10.6], [-0.8, 0.8], [11.5, 12.5])])
	return it


## The skins that are not wood, for the starter door, chair and windows, but for a name the item already has. Only for one
## with the starter's own roles.
static func add_skins(it: GarmentItem) -> void:
	if not Array(it.roles) in [["door", "frame", "metal"], ["wood"], ["frame", "glass"]]:
		return
	for skin: String in SKINS:
		if it.palettes.has(skin):
			continue
		var colors := {it.roles[0]: SKINS[skin][0]}                # the chair, the window's frame, the door's leaf
		if it.roles.has("door"):
			colors["frame"] = SKINS[skin][1]
			colors["metal"] = SKINS[skin][2]
		if it.roles.has("glass"):
			colors["glass"] = GLASS_COLOR
			if skin in ["steel", "plastic pale blue"]:             # too near the glass: as the door's frame is
				colors["frame"] = SKINS[skin][1]
		it.palettes[skin] = colors


## The starter furniture's roles and palettes: a role of wood, and others, the same in every palette.
static func _woods(it: GarmentItem, role: String, others: Dictionary) -> void:
	it.roles = [role]
	it.roles.append_array(others.keys())
	it.palettes = {}
	for wood in WOODS:
		it.palettes[wood] = {role: WOODS[wood]}
		(it.palettes[wood] as Dictionary).merge(others)


## A box from one corner to the other: its two ends across, deep and up.
static func _box(role: String, x: Array, y: Array, z: Array) -> Dictionary:
	var place := []
	var size := []
	for ends: Array in [x, y, z]:                        # rounded: 1.4 and not 1.3999999, which a file does not give back
		place.append(roundf(500.0 * (ends[0] + ends[1])) / 1000.0)
		size.append(roundf(1000.0 * (ends[1] - ends[0])) / 1000.0)
	return _part("box", role, place, size)


static func _part(kind: String, role: String, position: Array, size: Array, rotation: Array = [0.0, 0.0, 0.0],
		sides: int = 8) -> Dictionary:
	var p := HeldItemShape.new_part(kind, role)
	p["position"] = position
	p["size"] = size
	p["rotation"] = rotation
	p["sides"] = sides
	return p


static func _piece(name: String, on: String, pivot: Array, motion: String, axis: String) -> Dictionary:
	return clean_piece({"name": name, "on": on, "pivot": pivot, "motion": motion, "axis": axis})


static func _spot(name: String, kind: String, on: String, place: Array, facing: float) -> Dictionary:
	return clean_spot({"name": name, "kind": kind, "on": on, "place": place, "facing": facing})


## The object's space in the figure's units: [lowest corner, highest corner].
static func space(it: GarmentItem) -> Array:
	var s := blocks_of(it)
	var half_x: float = BlockShape.HALF * float(s[0])
	var half_y: float = BlockShape.HALF * float(s[1])
	return [Vector3(-half_x, -half_y, 0.0), Vector3(half_x, half_y, BlockShape.CELL * float(s[2]))]


## The parts (by number) that reach outside the object's space. It is said, not refused: the space is what the object
## takes in the world, and a mirror or an aerial may stand out of it.
static func parts_outside(it: GarmentItem) -> Array:
	var room := space(it)
	var lo: Vector3 = room[0] - Vector3.ONE * OUTSIDE_BY
	var hi: Vector3 = room[1] + Vector3.ONE * OUTSIDE_BY
	var out: Array = []
	for q in HeldItemShape.polygons(it, {}):
		var i := int(q["part"])
		if i in out:
			continue
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
			if p.x < lo.x or p.y < lo.y or p.z < lo.z or p.x > hi.x or p.y > hi.y or p.z > hi.z:
				out.append(i)
				break
	out.sort()
	return out


## Its triangles, all told.
static func triangle_count(it: GarmentItem) -> int:
	var n := 0
	for q in HeldItemShape.polygons(it, {}):
		n += (q["pts"] as PackedFloat64Array).size() / 3 - 2
	return n


# ------------------------------------------------------------------------------------------- moving pieces ---

## A piece as the file keeps it, whatever was read: every field there, of its type, within its limits. A new hinge or
## slide has the ends HINGE_ENDS or SLIDE_ENDS. Low is never above high.
static func clean_piece(raw: Dictionary) -> Dictionary:
	var motion := String(raw.get("motion", HINGE))
	if not (motion in MOTIONS):
		motion = HINGE
	var axis := String(raw.get("axis", "up"))
	if not (axis in PIECE_AXES):
		axis = "up"
	var ends := SLIDE_ENDS if motion == SLIDE else HINGE_ENDS
	var low := _number(raw.get("low"), ends[0])
	var high := _number(raw.get("high"), ends[1])
	var pivot: Array = []
	var raw_pivot: Variant = raw.get("pivot", [])
	for i in 3:
		pivot.append(_number((raw_pivot as Array)[i] if raw_pivot is Array and i < (raw_pivot as Array).size()
			else 0.0, 0.0))
	var out := {"name": clean_name(String(raw.get("name", PIECE_NAME))), "on": String(raw.get("on", "")),
		"pivot": pivot, "motion": motion, "axis": axis, "low": minf(low, high), "high": maxf(low, high)}
	if not is_zero_approx(_number(raw.get("tip"), 0.0)):      # a steering wheel's axis, tipped up (VehicleShape); no tab sets it
		out["tip"] = float(raw["tip"])
	return out


## The power an object needs, in kW, from a file or a box: to a tenth, 0 for none.
static func clean_kw(raw: Variant) -> float:
	return snappedf(clampf(_number(raw, 0.0), 0.0, EngineShape.MOST_KW), 0.1)


static func _number(v: Variant, fallback: float) -> float:
	return float(v) if (v is float or v is int) and is_finite(float(v)) else fallback


## A name a piece may have: what Godot will not have in a node's name taken out, the ends trimmed; "Piece" for none.
static func clean_name(raw: String, none: String = PIECE_NAME) -> String:
	var out := raw
	for c in NOT_IN_NAME:
		out = out.replace(c, "")
	out = out.strip_edges()
	return out if not out.is_empty() else none


## The number of the piece of this name (-1: none; "" is the body, never a piece).
static func piece_index(it: GarmentItem, name: String) -> int:
	for i in it.pieces.size():
		if String(it.pieces[i]["name"]) == name:
			return i
	return -1


## The piece a part moves with ("": the body).
static func piece_of_part(part: Dictionary) -> String:
	return String(part.get("piece", ""))


## The parts (by number) of a piece ("": the body's).
static func parts_of(it: GarmentItem, name: String) -> Array:
	var out: Array = []
	for i in it.parts.size():
		if piece_of_part(it.parts[i]) == name:
			out.append(i)
	return out


## The pieces that sit on this one ("": on the body), in their order.
static func pieces_on(it: GarmentItem, name: String) -> Array:
	var out: Array = []
	for piece in it.pieces:
		if String(piece["on"]) == name:
			out.append(String(piece["name"]))
	return out


## Every piece, each after what it sits on: [[name, depth]], the body's first, each followed by those on it.
static func piece_tree(it: GarmentItem) -> Array:
	var out: Array = []
	_tree_under(it, "", 0, out)
	return out


static func _tree_under(it: GarmentItem, name: String, depth: int, out: Array) -> void:
	for child in pieces_on(it, name):
		out.append([child, depth])
		_tree_under(it, child, depth + 1, out)


## Whether a piece sits on another, or on one that does, and so on (every piece is under the body, "").
static func is_under(it: GarmentItem, name: String, above: String) -> bool:
	var at := name
	for _guard in it.pieces.size() + 1:
		var i := piece_index(it, at)
		if i < 0:
			return false
		at = String(it.pieces[i]["on"])
		if at == above:
			return true
	return false


## Set an object's pieces and spots right, whatever a file held: names unique among both (a second "Door" is
## "Door 2"; none is "shape", the meshes' name), each piece on the body or on a piece it has (never on itself, nor on
## one that sits on it), each part in a piece it has or in none, and each spot on the body or on a piece it has.
static func tidy(it: GarmentItem) -> void:
	var seen := {}
	var taken := {}
	for name in TAKEN:
		taken[name] = true
	for piece in it.pieces:
		piece["name"] = _unique(clean_name(String(piece["name"])), taken)
		seen[piece["name"]] = true
	for spot in it.spots:
		spot["name"] = _unique(clean_name(String(spot["name"]), SPOT_NAME), taken)
		if not seen.has(String(spot["on"])):
			spot["on"] = ""
		if spot.has("hands") and not seen.has(String(spot["hands"]["on"])):
			spot["hands"]["on"] = ""
	for outlet in it.outlets:
		if not seen.has(String(outlet["on"])):
			outlet["on"] = ""
	for engine in it.engines:
		if not seen.has(String(engine["on"])):
			engine["on"] = ""
	for piece in it.pieces:
		var on := String(piece["on"])
		if not seen.has(on) or on == String(piece["name"]):
			piece["on"] = ""
	for piece in it.pieces:                    # pieces sitting on each other in a ring: this one put on the body
		var at := String(piece["on"])
		for _guard in it.pieces.size() + 1:
			if at.is_empty():
				break
			if at == String(piece["name"]):
				piece["on"] = ""
				break
			at = String(it.pieces[piece_index(it, at)]["on"])
	for part in it.parts:
		if (part as Dictionary).has("piece") and not seen.has(String(part["piece"])):
			(part as Dictionary).erase("piece")
	if not it.light.is_empty() and not seen.has(String(it.light["on"])):
		it.light["on"] = ""
	ObjectClips.tidy(it)
	EngineShape.tidy_mounts(it)


## base, or "base 2", "base 3" ... if that is taken; the name is then taken.
static func _unique(base: String, taken: Dictionary) -> String:
	var name := base
	var n := 2
	while taken.has(name):
		name = "%s %d" % [base, n]
		n += 1
	taken[name] = true
	return name


## A free name for a new piece ("Piece", "Piece 2", ...), or base's: one no piece and no spot has.
static func free_piece_name(it: GarmentItem, base: String = PIECE_NAME) -> String:
	var first := clean_name(base)
	var name := first
	var n := 2
	while piece_index(it, name) >= 0 or spot_index(it, name) >= 0 or name in TAKEN:
		name = "%s %d" % [first, n]
		n += 1
	return name


## A piece's axis as a way in the figure's units.
static func axis_way(piece: Dictionary) -> Vector3:
	var way := Vector3(0, 0, 1)
	match String(piece["axis"]):
		"across": way = Vector3(1, 0, 0)
		"deep": way = Vector3(0, 1, 0)
	return Basis(Vector3(1, 0, 0), deg_to_rad(float(piece["tip"]))) * way if piece.has("tip") else way


static func pivot_of(piece: Dictionary) -> Vector3:
	return Vector3(float(piece["pivot"][0]), float(piece["pivot"][1]), float(piece["pivot"][2]))


## How far a piece may be tried, and its ends set: [least, most]. A hinge or a spin a half turn each way; a slide as
## far as the object reaches along its axis, each way.
static func try_reach(it: GarmentItem, piece: Dictionary) -> Array:
	if String(piece["motion"]) != SLIDE:
		return [-HINGE_REACH, HINGE_REACH]
	var room := space(it)
	var far: float = ((room[1] as Vector3) - (room[0] as Vector3))[PIECE_AXES.find(String(piece["axis"]))]
	return [-far, far]


## A piece's own move at a value (degrees for a hinge or a spin, units for a slide), in the figure's units: about its
## pivot, or along its axis. A turn goes the right-hand way about the axis.
static func own_move(piece: Dictionary, value: float) -> Transform3D:
	var way := axis_way(piece)
	if String(piece["motion"]) == SLIDE:
		return Transform3D(Basis.IDENTITY, way * value)
	var pivot := pivot_of(piece)
	var turn := Basis(way, deg_to_rad(value))
	return Transform3D(turn, pivot - turn * pivot)


## Where a piece is moved to at these values (name -> value; 0 for one not named): its own move after those of what
## it sits on, all the way down to the body. The body ("") does not move.
static func moved(it: GarmentItem, name: String, values: Dictionary) -> Transform3D:
	var out := Transform3D.IDENTITY
	var at := name
	for _guard in it.pieces.size() + 1:
		var i := piece_index(it, at)
		if i < 0:
			break
		var piece: Dictionary = it.pieces[i]
		out = own_move(piece, float(values.get(at, 0.0))) * out
		at = String(piece["on"])
	return out


## Each part's move at these values (part number -> Transform3D, the figure's units); parts that stay are left out.
static func part_moves(it: GarmentItem, values: Dictionary) -> Dictionary:
	var out := {}
	if values.is_empty():
		return out
	var by_piece := {}
	for i in it.parts.size():
		var name := piece_of_part(it.parts[i])
		if name.is_empty():
			continue
		if not by_piece.has(name):
			by_piece[name] = moved(it, name, values)
		if not (by_piece[name] as Transform3D).is_equal_approx(Transform3D.IDENTITY):
			out[i] = by_piece[name]
	return out


# ---------------------------------------------------------------------------------------------------- spots ---

## A spot as the file keeps it, whatever was read: every field there, of its type; the facing from 0 up to 360.
static func clean_spot(raw: Dictionary) -> Dictionary:
	var kind := String(raw.get("kind", STAND))
	if not (kind in SPOT_KINDS):
		kind = STAND
	var out := {"name": clean_name(String(raw.get("name", SPOT_NAME)), SPOT_NAME), "kind": kind,
		"on": String(raw.get("on", "")), "place": _three(raw.get("place", [])),
		"facing": wrap_facing(_number(raw.get("facing"), 0.0))}
	for key: String in ["lean", "floor"]:                     # how a vehicle's seat is sat on (sitting; VehicleShape); no tab sets them
		if kind == SEAT and not is_zero_approx(_number(raw.get(key), 0.0)):
			out[key] = float(raw[key])
	var held: Variant = raw.get("hands")
	if held is Dictionary and not (held as Dictionary).is_empty() and kind != LIE:
		var thumbs := String(held.get("thumbs", THUMBS[0]))
		out["hands"] = {"on": String(held.get("on", "")), "R": _three(held.get("R", [])), "L": _three(held.get("L", [])),
			"thumbs": thumbs if thumbs in THUMBS else THUMBS[0]}
		if not is_zero_approx(_number(held.get("tip"), 0.0)):   # what they hold is tipped, a steering wheel, and the thumbs with it
			out["hands"]["tip"] = float(held["tip"])
	return out


## Which way the thumbs of a person with their hands on an object point: a spot may have "hands" ({"on": the piece they
## hold, "R" and "L": where each palm goes, in the figure's units with every piece at rest, "thumbs": one of these, as the
## person sees it}): a gun's handles have the thumbs up, a bar held from above has them in, a barrow's has them ahead.
const THUMBS: Array[String] = ["up", "in", "ahead"]
const THUMB_LABELS: Array[String] = ["Up", "In", "Ahead"]


## The way a hand's ("R", "L") thumb points at a spot, in the figure's units, the pieces at rest.
static func thumb_way(spot: Dictionary, side: String) -> Vector3:
	var way := Vector3(0, 0, 1)
	match String(spot["hands"]["thumbs"]):
		"in": way = Vector3(1.0 if side == "R" else -1.0, 0, 0)
		"ahead": way = Vector3(0, -1, 0)
	way = Basis(Vector3(1, 0, 0), deg_to_rad(float(spot["hands"].get("tip", 0.0)))) * way
	return Basis(Vector3(0, 0, 1), deg_to_rad(float(spot["facing"]))) * way


static func hand_place(spot: Dictionary, side: String) -> Vector3:
	var p: Array = spot["hands"][side]
	return Vector3(float(p[0]), float(p[1]), float(p[2]))


## Where the hands of a figure at a spot go, as HeldItemShape.gripped asks for it, the pieces at these values and the
## figure put there by its feet (or its seat, seat_point).
static func grip_place(it: GarmentItem, figure: LowpolyFigure, spot: Dictionary, values: Dictionary = {}) -> Dictionary:
	var seat := seat_point(figure) if String(spot["kind"]) == SEAT else Vector3.ZERO
	var seen := spot_frame(it, spot, values).affine_inverse() * moved(it, String(spot["hands"]["on"]), values)
	var out := {"up": 0.0}
	for side: String in ["R", "L"]:
		var from := FigureAxes.point_to_godot(seen * hand_place(spot, side)) - FigureAxes.point_to_godot(Vector3.ZERO)
		out[side] = [Vec64.of(FigureAxes.godot_to_point((from + seat) / figure.scale)), Vec64.of(seen.basis * thumb_way(spot, side))]
	return out


## Who an object with grips is made for: how high (units) the joint of an average person's head is, standing, and over the
## seat, sitting.
const MADE_FOR := {STAND: 25.5, SEAT: 17.0}


## How much shorter than that a figure is at a spot of this kind (below 0: taller).
static func short_by(figure: LowpolyFigure, kind: String) -> float:
	var head: PackedFloat64Array = figure.parts["head"]["pivot64"]
	if kind != SEAT:
		return MADE_FOR[STAND] - head[2] * figure.scale
	var t := LowpolyPose.transforms(Poses.get_pose(Poses.SITTING), figure.parts, figure.head_scale)
	var up: float = Vec64.add(Vec64.apply(t["chest"][0], head), t["chest"][1])[2]
	return MADE_FOR[SEAT] - (up - FigureAxes.godot_to_point(seat_point(figure) / figure.scale).z) * figure.scale


## An object set for a figure with its hands on it at a spot: slides' values. What the hands are on (a gun's post) goes down
## for a short one, or the seat goes up, whichever slides up and down, as far as it does.
static func fitted(it: GarmentItem, spot: Dictionary, figure: LowpolyFigure) -> Dictionary:
	var out := {}
	if not spot.has("hands") or figure == null:
		return out
	var short := short_by(figure, String(spot["kind"]))
	for piece in it.pieces:
		var name := String(piece["name"])
		var held: bool = String(spot["hands"]["on"]) == name or is_under(it, String(spot["hands"]["on"]), name)
		var under: bool = String(spot["on"]) == name or is_under(it, String(spot["on"]), name)
		if String(piece["motion"]) == SLIDE and String(piece["axis"]) == "up" and held != under:
			out[name] = clampf(-short if held else short, float(piece["low"]), float(piece["high"]))
	return out


## Hands for a spot that has none yet: at a standing or sitting person's elbows' height, in front of them.
static func new_hands(spot: Dictionary) -> Dictionary:
	var turned := Basis(Vector3(0, 0, 1), deg_to_rad(float(spot["facing"])))
	var out := {"on": String(spot["on"]), "thumbs": THUMBS[0]}
	for side: String in ["R", "L"]:
		var at := place_of(spot) + turned * Vector3(-3.0 if side == "R" else 3.0, -8.0, 22.0 if String(spot["kind"]) == STAND else 8.0)
		out[side] = [snappedf(at.x, 0.05), snappedf(at.y, 0.05), snappedf(at.z, 0.05)]
	return out


static func _three(raw: Variant) -> Array:
	var out: Array = []
	for i in 3:
		out.append(_number((raw as Array)[i] if raw is Array and i < (raw as Array).size() else 0.0, 0.0))
	return out


## A facing in degrees from 0 up to 360.
static func wrap_facing(deg: float) -> float:
	var out := fposmod(deg, 360.0)
	return 0.0 if is_equal_approx(out, 360.0) else out


## The number of the spot of this name (-1: none).
static func spot_index(it: GarmentItem, name: String) -> int:
	for i in it.spots.size():
		if String(it.spots[i]["name"]) == name:
			return i
	return -1


## A free name for a new spot ("Spot", "Spot 2", ...), or base's: one no spot and no piece has.
static func free_spot_name(it: GarmentItem, base: String = SPOT_NAME) -> String:
	var first := clean_name(base, SPOT_NAME)
	var name := first
	var n := 2
	while spot_index(it, name) >= 0 or piece_index(it, name) >= 0 or name in TAKEN:
		name = "%s %d" % [first, n]
		n += 1
	return name


static func place_of(spot: Dictionary) -> Vector3:
	return Vector3(float(spot["place"][0]), float(spot["place"][1]), float(spot["place"][2]))


## The way a spot faces, in the figure's units: its facing turned from the front (-y), the right-hand way about up.
static func facing_way(spot: Dictionary) -> Vector3:
	var a := deg_to_rad(float(spot["facing"]))
	return Vector3(sin(a), -cos(a), 0.0)


## Where a spot is, and which way it faces, with its pieces at these values (ObjectShape.moved): a frame in the
## figure's units whose -y is the spot's facing (as a figure's front is), its origin the place.
static func spot_frame(it: GarmentItem, spot: Dictionary, values: Dictionary = {}) -> Transform3D:
	var own := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(float(spot["facing"]))) * Basis(Vector3(1, 0, 0), -deg_to_rad(float(spot.get("lean", 0.0)))), place_of(spot))
	return moved(it, String(spot["on"]), values) * own


## Where a figure sitting on a seat has its seat, in its own space (Godot's axes and meters, from its feet, at its
## scale): its hips' middle, across and deep, at the height of the underside of its thighs in the Sitting pose. A
## character sits on a seat spot with this point on the spot's place (GameCharacter.sit_on), so every body, short or
## tall, slim or heavy, has its thighs on the seat. Worked out from the figure as dressed: trousers count.
static func seat_point(figure: LowpolyFigure) -> Vector3:
	if figure == null:
		return Vector3.ZERO
	var t := LowpolyPose.transforms(Poses.get_pose(Poses.SITTING), figure.parts, figure.head_scale)
	var low := INF
	var seen := {}
	for poly in figure.polygons:
		if not String(poly["part"]).begins_with("thigh_"):
			continue
		for k in (poly["corners"] as PackedInt32Array):
			if seen.has(k):
				continue
			seen[k] = true
			low = minf(low, LowpolyPose.bend(t, figure.point64(k), figure.weights[k])[2])
	var hip := LowpolyPose.hip_point(figure.parts)
	if low == INF:
		low = hip[2]
	return FigureAxes.point_to_godot(Vector3(hip[0], hip[1], low)) * figure.scale


## How a figure sits on a seat (owner, 2026-12: the low cars' driving pose): the Sitting pose, and with a floor under the seat
## its feet on that floor: the lower the seat, the higher the knees and, REACH times as much, the further ahead the shins. On a seat
## too high for its legs they hang. floor: how far under the seat it is, in units (0: none said, the shins straight down); lean: how far back the
## whole of it leans (the spot's own turn), in degrees: it looks ahead all the same. One rule for every body and seat.
static func sitting(figure: LowpolyFigure, floor: float = 0.0, lean: float = 0.0) -> Dictionary:
	var out := Poses.get_pose(Poses.SITTING)
	if lean != 0.0:
		out["head"] = Vector3(-HeldItemShape.GRIP_LOOK * lean, 0, 0)
	if figure == null or floor <= 0.0:
		return out
	var hip: float = LowpolyPose.hip_point(figure.parts)[2]
	var knee: float = figure.parts["shin_L"]["pivot64"][2]
	var ankle: float = figure.parts["foot_L"]["pivot64"][2]
	var over := FigureAxes.godot_to_point(seat_point(figure) / figure.scale).z      # of its rest, where its seat is
	var high := floor / figure.scale + (hip - over) * cos(deg_to_rad(lean))         # its hips over the floor
	var low := 0.0
	var most := 90.0 / REACH
	for _i in 20:                                         # how far the thighs go up, for the feet to come down on it
		var up := 0.5 * (low + most)
		var foot := high + (hip - knee) * sin(deg_to_rad(up)) - (knee - ankle) * cos(deg_to_rad(REACH * up)) - ankle
		if foot < 0.0:
			low = up
		else:
			most = up
	for side: String in ["L", "R"]:
		out["thigh_" + side] = Vector3(90.0 + low - lean, 0, -4.0 if side == "L" else 4.0)
		out["shin_" + side] = Vector3((REACH - 1.0) * low - 90.0, 0, 0)
		out["foot_" + side] = Vector3(-FOOT * REACH * low, 0, 0)
		var flip := 1.0 if side == "L" else -1.0              # and the hands on the thighs, the elbows clear of a door
		out["upper_arm_" + side] = Vector3(LAP.x, LAP.y * flip, LAP.z * flip)
		out["forearm_" + side] = Vector3(LAP_BEND, 0, 0)
	return out


## How a figure lies on its back (owner, 2027-01): {"pose": how it is posed, "at": where it goes, for a spot whose place is on the
## mattress under the middle of its head, and whose facing is the way its feet point}. One rule for every body, as it is dressed: its back (the
## furthest back of the body, hips and thighs) is on the mattress; the head comes forward until its back is PILLOW over that; the legs go back
## until the heels are as low. Hair is not counted: it sinks into the pillow.
static func lying(figure: LowpolyFigure) -> Dictionary:
	if figure == null:
		return {"pose": {}, "at": Transform3D.IDENTITY}
	var back := -INF
	var heel: PackedFloat64Array = [0.0, -INF, 0.0]
	var seen := {}
	var head := PackedInt32Array()
	for poly in figure.polygons:
		var piece := String(poly["piece"])
		if bool(poly["hidden"]) or not (piece in ["skin", "head"] or piece.begins_with("foot")):       # not shapes: a cape, a skirt
			continue
		for k in (poly["corners"] as PackedInt32Array):
			if seen.has(k):
				continue
			seen[k] = true
			if piece == "head":
				head.append(k)
				continue
			var p := figure.point64(k)
			if String(poly["part"]).begins_with("foot_"):
				heel = p if p[1] > heel[1] else heel
			elif not String(poly["part"]).begins_with("arm_"):
				back = maxf(back, p[1])
	var hip := LowpolyPose.hip_point(figure.parts)
	var down := rad_to_deg(atan2(back - heel[1], hip[2] - heel[2]))
	var pose := {"head": Vector3.ZERO}
	for side: String in ["L", "R"]:
		pose["thigh_" + side] = Vector3(-down, 0, 3.0 if side == "L" else -3.0)
		pose["upper_arm_" + side] = Vector3(-down, 0, 6.0 if side == "L" else -6.0)
	var low := 0.0
	var most := NOD
	var seat := Vector2.ZERO                                 # the head once it has come forward: its back, and its middle's height
	for _i in 12:
		var nod := 0.5 * (low + most)
		pose["head"] = Vector3(-nod, 0, 0)
		seat = _head_lying(figure, head, pose)
		if seat.x > back - PILLOW:
			low = nod
		else:
			most = nod
	var s := figure.scale * FigureAxes.UNIT
	return {"pose": pose, "at": Transform3D(Basis(Vector3.RIGHT, 0.5 * PI), Vector3(0, (back - CENTER) * s, -seat.y * s))}


const PILLOW := 2.0                     ## how far over the mattress the back of a head lies, in units
const NOD := 45.0                       ## and how far it comes forward for that, at most
const CENTER := 12.0                    ## a figure's own middle, across and deep


static func _head_lying(figure: LowpolyFigure, head: PackedInt32Array, pose: Dictionary) -> Vector2:
	var t := LowpolyPose.transforms(pose, figure.parts, figure.head_scale)
	var far := -INF
	var lo := INF
	var hi := -INF
	for k in head:
		var p := LowpolyPose.bend(t, figure.point64(k), figure.weights[k])
		far = maxf(far, p[1])
		lo = minf(lo, p[2])
		hi = maxf(hi, p[2])
	return Vector2(far, 0.5 * (lo + hi))


const REACH := 3.0
const LAP := Vector3(10, -34, -6)       ## the left upper arm, and how far the elbows bend
const LAP_BEND := 46.0
const FOOT := 0.6                       ## how much of its shin's slant a foot takes back: the rest of it the toes are up
