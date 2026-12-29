@tool
class_name LowpolyLibrary
extends RefCounted

## The low-poly bodies and heads (SPEC.md section 0, lowpoly/README.md), read from assets/lowpoly/.
##
## lowpoly/body.py and lowpoly/heads.py write these files; regenerate them rather than hand-edit. Units are the old
## voxel's, 24 to the meter, in the same axes as every asset here: x across (the figure's left is +x, mirror plane
## x = 12), y depth (the figure faces -y, depth center y = 12), z up from the floor. FigureAxes converts them to Godot's.
##
## Twelve bodies (slim, average, heavy and short, for each of three body types: feminine, androgynous, masculine)
## and five heads. All twelve bodies have the same corners in the same order and the same polygons; each is the
## feminine average with its corners moved. A short body has the same bands at its own, lower heights, and its head
## is set lower by head_raise.
##
## **A body is chosen by two values and a switch** (owner, 2026-12: a slider from feminine to masculine, another from
## slim to heavy, and short as a switch): its BODY TYPE, 0 (feminine) to 100 (masculine) with the androgynous body at
## 50; its BUILD, 0 (slim) to 100 (heavy) with the average at 50; and whether it is SHORT. The twelve bodies in the
## files are the key bodies: the nine where both values are 0, 50 or 100, and the three short ones. Anywhere else the
## body is a mix of the key bodies round it (body(), _mix): every corner, pivot, band height and the head's raise is
## the same share of the way from one key body's to the next. Straight lines between key bodies, so a value bends
## where it passes one, and nothing is past the ends. A short body has no build: it is mixed along the body type alone.
## A body has one name either way (body_id_at): a key body's own, "female_slim", or "mix_25_50" in between; nothing
## of an in-between body is kept in a file. lowpoly/body.py ("bodies in between") is the same rule, sum for sum.
##
## **The child** (owner, 2026-12; SPEC.md section 0, "Children") is one more body, by the name "child", in its own file
## (body_child.json). It is not a key body and is not mixed with them: it has its own polygons. Its head is any head,
## drawn smaller still (81%: 90% of an adult's).
##
## **Every head is drawn smaller than it is made** (owner, 2026-12: 90%): each body's file says how much (head_scale),
## and the head and all that follows it are drawn that much smaller about the head's pivot (LowpolyPose.transforms,
## LowpolyRig).
##
## This class is the only place that knows the low-poly file names.

const DIR := "res://assets/lowpoly"
## The body types, as the files name them, in the order they are offered: the androgynous one between the other two.
const SEXES: Array[String] = ["female", "androgynous", "male"]
const SEX_NAMES := {"female": "feminine", "androgynous": "androgynous", "male": "masculine"}
const BUILDS: Array[String] = ["slim", "average", "heavy", "short"]
## The key bodies of a body's two values: the body type's are SEXES, at 0, 50 and 100; the build's are these.
const BUILD_KEYS: Array[String] = ["slim", "average", "heavy"]
## The first word of the name of a body in between the key bodies: "mix_<body type>_<build>", "mix_<body type>_short".
const MIX := "mix"
## The child's body: its name, and the word for it.
const CHILD := "child"
## How many in-between bodies are kept made (each a few tens of kilobytes); past it they are made again when asked for.
const MIXED_KEPT := 128
const HEAD_SHAPES: Array[String] = ["round", "boxy", "diamond", "strong", "heart"]
## A head that was replaced, and the one a character that had it now has (2026-12: the diamond took the oval's place).
const FORMER_HEADS := {"oval": "diamond"}

## The seventeen parts, each after its parent (SPEC 3.1; the feet turn at the ankle and the hands at the wrist,
## lowpoly/body.py FOLLOWS). The two clavicles come last: nothing poses them, they turn with their arms (the shoulder
## shrug, LowpolyPose.shrug_turn), and an arm's joint rides on its clavicle without being its child.
const PARTS: Array[String] = ["pelvis", "chest", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R",
	"thigh_L", "thigh_R", "shin_L", "shin_R", "foot_L", "foot_R", "hand_L", "hand_R", "clavicle_L", "clavicle_R"]

var bodies: Dictionary = {}       ## "female_average" -> LowpolyLibrary.Body: the twelve key bodies, from their files
var _mixed: Dictionary = {}       ## "mix_25_50" -> LowpolyLibrary.Body: the bodies in between asked for so far
## the region table (SPEC.md 3.4): every band, its heights and part family; the same on every body
var regions: RegionMap = null
var heads: Dictionary = {}        ## "round" -> LowpolyLibrary.Head
var _eared: Dictionary = {}       ## "round|small" -> that head with only those ears (head())
var errors: Array[String] = []
var _lock := Mutex.new()          ## over _mixed and _eared: figures are built on more than one thread (FigureBuilder)


## One body as its file has it. The head is not part of it: any head goes on any body.
class Body extends RefCounted:
	var id := ""
	## a key body's two words ("female", "slim"); "mix" and the rest of its name for a body in between
	var sex := ""
	var build := ""
	## the values it is chosen by: body type and build, each 0 to 100, and whether it is short (its build is then 50)
	var body_type := 100
	var body_build := 50
	var short := false
	## every corner, in the file's order
	var points := PackedVector3Array()
	## the same corners in full precision: x, y, z of each in turn (for dressing and cloth, as for the head)
	var points64 := PackedFloat64Array()
	## per corner: {part: share}, the parts it follows when the figure moves (at most four, adding up to one)
	var shares: Array = []
	## {corners: PackedInt32Array, region: String, part: String, piece: String, hidden: bool, patch: String}; hidden
	## polygons are ends buried inside a neighboring piece and are never drawn; patch names the dome patch a polygon is
	## in ("bust", "seat"; "" for none): rings round its own tip, whose corners are on no level ring
	var polygons: Array = []
	## part -> {"parent": String ("" for the pelvis), "pivot": Vector3, "pivot64": the pivot in full precision}
	var parts: Dictionary = {}
	## band -> Vector2(bottom, top): where each band of the region table is on this body
	var heights: Dictionary = {}
	## band -> PackedFloat64Array([bottom, top]): the same in full precision
	var heights64: Dictionary = {}
	## how far the head from the head library is moved to sit on this body's neck (0 but on a short body)
	var head_raise := 0.0
	## how big the head is drawn, about its pivot (its file's head_scale): 0.9, and 0.81 on the child
	var head_scale := 1.0
	## the child's body (LowpolyLibrary.CHILD)
	var child := false

	func display_name() -> String:
		return LowpolyLibrary.CHILD if child else LowpolyLibrary.body_name(body_type, body_build, short)


## One head as its file has it: every corner follows the head part alone.
##
## Facial hair is cut out of the head's own polygons and the face is drawn on its flat patches
## (LowpolyFacialHair, LowpolyFace). Those work in full precision, as lowpoly/ does, so the head keeps its corners
## and its rings as doubles too: Godot's vectors are single precision, and a cut made from them lands a little apart
## from the cut the Python makes.
class Head extends RefCounted:
	var shape := ""
	var points := PackedVector3Array()
	## the same corners in full precision: x, y, z of each in turn
	var points64 := PackedFloat64Array()
	## {corners: PackedInt32Array, region: String, at: Array, at_key: String, ears: String}; `at` says where on the
	## head the polygon is: ["ring", ring band, place round it], ["crown", place], ["base", quarter] or ["ear", side];
	## at_key is the same as one word ("ring|3|0"); an ear's polygon says which kind of ear it is in `ears` ("" for
	## the rest). A head as the file has it carries every kind of ear; a character's head (LowpolyLibrary.head with
	## the kind) only its own.
	var polygons: Array = []
	## the kinds of ear the file has, the usual first (lowpoly/heads.py EAR_KINDS)
	var ear_kinds: Array[String] = []
	## the kind of ear this head's polygons carry; "" for every kind, as the file has them
	var ears := ""
	## for each kind of ear, the height at which what goes over it rests on it (the arms of glasses, a gas mask's upper
	## strap): its top where it meets the head, under the point of a pointed one (lowpoly/heads.py ear_rest)
	var ear_rests: Dictionary = {}
	## the seven rings, top to bottom: each fourteen points from the front center round the figure's left, x, y, z
	## of each in turn, in full precision
	var ring_points: Array[PackedFloat64Array] = []
	## the rings' heights, top to bottom
	var ring_z := PackedFloat64Array()
	var mirror_x := 12.0
	var depth_center_y := 12.0
	## the face: flat between these heights, two patches turned outward by bend_degrees that meet down the middle,
	## where they are at depth plane_y; the eye boxes reach half_width either side of the middle
	var face_flat := PackedFloat64Array([29.0, 37.0])
	var face_half_width := 6.0
	var plane_y := 5.0
	var bend_degrees := 15.0

	## The height at which what goes over this head's ears rests on them (ear_rests; for every kind, the usual's).
	func ear_rest() -> float:
		var kind := ears if ear_rests.has(ears) else (ear_kinds[0] if not ear_kinds.is_empty() else "")
		return float(ear_rests.get(kind, 0.0))

	## How deep the face is at x (across): the depth of its patch there. lowpoly/heads.py face_y.
	func face_y(x: float) -> float:
		return plane_y + absf(x - mirror_x) * tan(deg_to_rad(bend_degrees))

	## This head with the ears of one kind only, the other kinds' polygons left out (lowpoly/heads.py with_ears): the
	## corners, rings and face are shared, not copied. A kind it does not have: its usual ears.
	func with_ears(kind: String) -> Head:
		if not (kind in ear_kinds):
			kind = ear_kinds[0] if not ear_kinds.is_empty() else ""
		var h := Head.new()
		h.shape = shape
		h.points = points
		h.points64 = points64
		h.ring_points = ring_points
		h.ring_z = ring_z
		h.mirror_x = mirror_x
		h.depth_center_y = depth_center_y
		h.face_flat = face_flat
		h.face_half_width = face_half_width
		h.plane_y = plane_y
		h.bend_degrees = bend_degrees
		h.ear_kinds = ear_kinds
		h.ear_rests = ear_rests
		h.ears = kind
		for p in polygons:
			var e := String((p as Dictionary)["ears"])
			if e.is_empty() or e == kind:
				h.polygons.append(p)
		return h


static func body_path(sex: String, build: String) -> String:
	return "%s/body_%s_%s.json" % [DIR, sex, build]


static func child_path() -> String:
	return "%s/body_%s.json" % [DIR, CHILD]


static func regions_path() -> String:
	return "%s/regions.json" % DIR


func region_map() -> RegionMap:
	return regions


static func head_path(shape: String) -> String:
	return "%s/head_%s.json" % [DIR, shape]


static func body_id(sex: String, build: String) -> String:
	return "%s_%s" % [sex, build]


## The name of the body at these values: a key body's own ("female_slim", "male_short"), or, in between,
## "mix_<body type>_<build>" ("mix_25_50"; "mix_25_short" for a short body). lowpoly/body.py body_id_at.
static func body_id_at(body_type: int, body_build: int = 50, short: bool = false) -> String:
	var t := clampi(body_type, 0, 100)
	var b := clampi(body_build, 0, 100)
	if t % 50 == 0 and (short or b % 50 == 0):
		return body_id(SEXES[t / 50], "short" if short else BUILD_KEYS[b / 50])
	return "%s_%d_%s" % [MIX, t, "short" if short else str(b)]


## The values of a body by name: {"type": 0 to 100, "build": 0 to 100, "short": bool}; {} if it names none. A short
## body's build reads as 50. lowpoly/body.py body_values.
static func body_values(id: String) -> Dictionary:
	var words := id.split("_")
	if words.size() == 2 and SEXES.has(words[0]) and BUILDS.has(words[1]):
		var is_short := words[1] == "short"
		return {"type": 50 * SEXES.find(words[0]), "build": 50 if is_short else 50 * BUILD_KEYS.find(words[1]), "short": is_short}
	if words.size() == 3 and words[0] == MIX and _digits(words[1]) and (words[2] == "short" or _digits(words[2])):
		var is_short := words[2] == "short"
		var t := int(words[1])
		var b := 50 if is_short else int(words[2])
		if t <= 100 and b <= 100:
			return {"type": t, "build": b, "short": is_short}
	return {}


static func _digits(word: String) -> bool:
	return word.is_valid_int() and not word.begins_with("-") and not word.begins_with("+")


## A body's values in words, for a status line: a key body's as its file names it ("masculine heavy", "feminine
## short"); in between, the two key bodies it is between ("feminine to androgynous, slim to average").
static func body_name(body_type: int, body_build: int, short: bool) -> String:
	var t := clampi(body_type, 0, 100)
	var b := clampi(body_build, 0, 100)
	var kind := String(SEX_NAMES[SEXES[t / 50]]) if t % 50 == 0 \
		else "%s to %s" % [SEX_NAMES[SEXES[t / 50]], SEX_NAMES[SEXES[t / 50 + 1]]]
	var size := "short" if short else BUILD_KEYS[b / 50] if b % 50 == 0 else "%s to %s" % [BUILD_KEYS[b / 50], BUILD_KEYS[b / 50 + 1]]
	return "%s %s" % [kind, size] if t % 50 == 0 and (short or b % 50 == 0) else "%s, %s" % [kind, size]


## Read every body and head. Returns false, with `errors` filled in, if any is missing or malformed.
func load_all() -> bool:
	errors.clear()
	bodies.clear()
	_mixed.clear()
	heads.clear()
	_eared.clear()
	var table := JsonIO.read_dict(regions_path())
	if String(table.get("format", "")) != "lowpoly_regions" or not table.has("regions"):
		errors.append("%s: not a region table" % regions_path())
	else:
		regions = RegionMap.from_json(table["regions"])
	for sex in SEXES:
		for build in BUILDS:
			var path := body_path(sex, build)
			var body := _read_body(JsonIO.read_dict(path), sex, build)
			if body == null:
				errors.append("%s: not a low-poly body file" % path)
			else:
				bodies[body.id] = body
	var child := _read_body(JsonIO.read_dict(child_path()), CHILD, CHILD)
	if child == null:
		errors.append("%s: not a low-poly body file" % child_path())
	else:
		bodies[CHILD] = child
	for shape in HEAD_SHAPES:
		var path := head_path(shape)
		var head := _read_head(JsonIO.read_dict(path), shape)
		if head == null:
			errors.append("%s: not a low-poly head file" % path)
		else:
			heads[shape] = head
	return errors.is_empty()


## Body ids in a fixed order: each body type's slim, average, heavy, short.
func body_ids() -> Array[String]:
	var out: Array[String] = []
	for sex in SEXES:
		for build in BUILDS:
			if bodies.has(body_id(sex, build)):
				out.append(body_id(sex, build))
	return out


func head_shapes() -> Array[String]:
	var out: Array[String] = []
	for shape in HEAD_SHAPES:
		if heads.has(shape):
			out.append(shape)
	return out


## A body by name: a key body, the child, or one in between (made when first asked for, and kept). null if `id`
## names none.
func body(id: String) -> Body:
	if bodies.has(id):
		return bodies[id] as Body
	_lock.lock()
	var made := _mixed_body(id)
	_lock.unlock()
	return made


func _mixed_body(id: String) -> Body:
	if _mixed.has(id):
		return _mixed[id] as Body
	var v := body_values(id)
	if v.is_empty():
		return null
	var name := body_id_at(int(v["type"]), int(v["build"]), bool(v["short"]))
	if name != id:
		return body(name)                                # not spelled as body_id_at spells it ("mix_50_50")
	var made := _mix(int(v["type"]), int(v["build"]), bool(v["short"]))
	if made != null:
		if _mixed.size() >= MIXED_KEPT:
			_mixed.clear()
		_mixed[id] = made
	return made


## The body at these values (body_id_at).
func body_at(body_type: int, body_build: int = 50, short: bool = false) -> Body:
	return body(body_id_at(body_type, body_build, short))


# ---------------------------------------------------------------- in between ---

## Where a value (0 to 100) is among its three key bodies: [the key body before it, how far to the next: 0 to 1].
static func _between(value: int) -> Array:
	var i := mini(value / 50, 1)
	return [i, float(value - 50 * i) / 50.0]


## Numbers of the body at these values: `numbers` gives a key body's (a PackedFloat64Array, the same length for
## every body). On a key body's own value they are that body's, untouched; in between, a + (b - a) * share, first
## along the body type (at the build's key before and its key after), then along the build: a number the key bodies
## agree on stays exactly it. lowpoly/body.py mix does the same sums in the same order, in the same doubles.
func _mix_numbers(numbers: Callable, body_type: int, body_build: int, short: bool) -> PackedFloat64Array:
	var at_type := _between(body_type)
	var i := int(at_type[0])
	var u := float(at_type[1])
	var along := func(build: String) -> PackedFloat64Array:
		if u == 0.0 or u == 1.0:
			return numbers.call(bodies[body_id(SEXES[i + int(u)], build)])
		return _lerp(numbers.call(bodies[body_id(SEXES[i], build)]), numbers.call(bodies[body_id(SEXES[i + 1], build)]), u)
	if short:
		return along.call("short")
	var at_build := _between(body_build)
	var j := int(at_build[0])
	var v := float(at_build[1])
	if v == 0.0 or v == 1.0:
		return along.call(BUILD_KEYS[j + int(v)])
	return _lerp(along.call(BUILD_KEYS[j]), along.call(BUILD_KEYS[j + 1]), v)


static func _lerp(a: PackedFloat64Array, b: PackedFloat64Array, share: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(a.size())
	for k in a.size():
		out[k] = a[k] + (b[k] - a[k]) * share
	return out


## The body in between at these values, made from the key bodies (all twelve must be here). Its polygons and its
## corners' shares are the key bodies' own (every key body has the same); its corners, pivots, heights and head's
## raise are mixed.
func _mix(body_type: int, body_build: int, short: bool) -> Body:
	for sex in SEXES:
		for build in BUILDS:
			if not bodies.has(body_id(sex, build)):
				return null
	var base: Body = bodies[body_id(SEXES[0], "short" if short else "average")]
	var b := Body.new()
	b.id = body_id_at(body_type, body_build, short)
	b.sex = MIX
	b.build = b.id.substr(MIX.length() + 1)
	b.body_type = body_type
	b.body_build = 50 if short else body_build
	b.short = short
	b.points64 = _mix_numbers(func(k: Body) -> PackedFloat64Array: return k.points64, body_type, body_build, short)
	b.points.resize(b.points64.size() / 3)
	for k in b.points.size():
		b.points[k] = Vector3(b.points64[3 * k], b.points64[3 * k + 1], b.points64[3 * k + 2])
	b.shares = base.shares
	b.polygons = base.polygons
	for part in PARTS:
		var pivot := _mix_numbers(func(k: Body) -> PackedFloat64Array: return k.parts[part]["pivot64"], body_type, body_build, short)
		b.parts[part] = {"parent": base.parts[part]["parent"], "pivot": Vector3(pivot[0], pivot[1], pivot[2]), "pivot64": pivot}
	for band in base.heights64.keys():
		var h := _mix_numbers(func(k: Body) -> PackedFloat64Array: return k.heights64[band], body_type, body_build, short)
		b.heights[band] = Vector2(h[0], h[1])
		b.heights64[band] = h
	b.head_raise = _mix_numbers(func(k: Body) -> PackedFloat64Array: return PackedFloat64Array([k.head_raise]),
		body_type, body_build, short)[0]
	b.head_scale = base.head_scale                     # the same in every key body
	return b


## A head by shape, with the ears of one kind (Head.ear_kinds; "" or one it does not have: the usual): what a
## character's figure is built from. null if there is no such head.
func head(shape: String, ears: String = "") -> Head:
	var full := heads.get(shape, null) as Head
	if full == null:
		return null
	var kind := ears if ears in full.ear_kinds else (full.ear_kinds[0] if not full.ear_kinds.is_empty() else "")
	var key := "%s|%s" % [shape, kind]
	_lock.lock()
	if not _eared.has(key):
		_eared[key] = full.with_ears(kind)
	var made := _eared[key] as Head
	_lock.unlock()
	return made


## The kinds of ear every head has, the usual first.
func ear_kinds() -> Array[String]:
	for shape in HEAD_SHAPES:
		if heads.has(shape):
			return (heads[shape] as Head).ear_kinds
	return []


## A kind of ear in words, for the editor: "Usual", "Small", "Large", "Pointed".
static func ear_words(kind: String) -> String:
	return kind.capitalize()


# ------------------------------------------------------------------- reading ---

static func _vec(v: Variant) -> Vector3:
	var a: Array = v
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


static func _points(list: Variant) -> PackedVector3Array:
	var out := PackedVector3Array()
	for v in list:
		out.push_back(_vec(v))
	return out


static func _corners(list: Variant, count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in list:
		var k := int(i)
		if k < 0 or k >= count:
			return PackedInt32Array()
		out.push_back(k)
	return out


static func _points64(list: Array) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for v in list:
		var a: Array = v
		out.append_array(PackedFloat64Array([float(a[0]), float(a[1]), float(a[2])]))
	return out


static func _read_body(data: Dictionary, sex: String, build: String) -> Body:
	if String(data.get("format", "")) != "lowpoly_body" or not data.has("vertices"):
		return null
	var b := Body.new()
	b.sex = sex
	b.build = build
	b.child = sex == CHILD
	b.id = CHILD if b.child else body_id(sex, build)
	b.body_type = 50 * maxi(0, SEXES.find(sex)) if not b.child else 50
	b.short = build == "short"
	b.body_build = 50 if b.short else 50 * maxi(0, BUILD_KEYS.find(build))
	b.points = _points(data["vertices"])
	b.points64 = _points64(data["vertices"])
	for w in data.get("shares", []):
		var shares := {}
		for part in (w as Dictionary).keys():
			shares[String(part)] = float(w[part])
		b.shares.append(shares)
	if b.shares.size() != b.points.size():
		return null
	for p in data.get("polygons", []):
		var poly: Dictionary = p
		var corners := _corners(poly.get("v", []), b.points.size())
		if corners.size() < 3:
			return null
		b.polygons.append({"corners": corners, "region": String(poly.get("region", "")),
			"part": String(poly.get("part", "")), "piece": String(poly.get("piece", "")),
			"hidden": bool(poly.get("hidden", false)), "patch": String(poly.get("patch", ""))})
	var parts: Dictionary = data.get("parts", {})
	for part in PARTS:
		if not parts.has(part):
			return null
		var entry: Dictionary = parts[part]
		var parent: Variant = entry.get("parent", null)
		var pivot: Array = entry["pivot"]
		b.parts[part] = {"parent": "" if parent == null else String(parent), "pivot": _vec(pivot),
			"pivot64": PackedFloat64Array([float(pivot[0]), float(pivot[1]), float(pivot[2])])}
	var heights: Dictionary = data.get("heights", {})
	for band in heights.keys():
		var h: Array = heights[band]
		b.heights[String(band)] = Vector2(float(h[0]), float(h[1]))
		b.heights64[String(band)] = PackedFloat64Array([float(h[0]), float(h[1])])
	b.head_raise = float(data.get("head_raise", 0.0))
	b.head_scale = float(data.get("head_scale", 1.0))
	return b


static func _read_head(data: Dictionary, shape: String) -> Head:
	if String(data.get("format", "")) != "lowpoly_head" or not data.has("vertices"):
		return null
	var h := Head.new()
	h.shape = shape
	h.points = _points(data["vertices"])
	h.points64 = _points64(data["vertices"])
	for p in data.get("polygons", []):
		var poly: Dictionary = p
		var corners := _corners(poly.get("v", []), h.points.size())
		if corners.size() < 3:
			return null
		var at: Array = poly.get("at", [])
		var words: Array[String] = []
		for k in at.size():
			words.append(String(at[k]) if k == 0 else str(int(at[k])))
		h.polygons.append({"corners": corners, "region": String(poly.get("region", "")), "at": at,
			"at_key": "|".join(words), "ears": String(poly.get("ears", ""))})
	var kinds: Dictionary = data.get("ear_kinds", {})
	for kind in kinds:
		h.ear_kinds.append(String(kind))
		h.ear_rests[String(kind)] = float((kinds[kind] as Dictionary).get("rest", 0.0))
	# A ring's corner is one of the head's corners. The file gives the rings in full and the corners to four decimals:
	# each corner on a ring is read as the ring has it, so that the head here is the head lowpoly/ cuts hair and
	# facial hair into (its own, in full). Cut along the rings from corners a hair's breadth off them, two polygons
	# that share an edge would each put a corner of its own on it, and not the same on the figure's two sides.
	for ring in data.get("ring_points", []):
		var flat := PackedFloat64Array()
		for v in ring:
			var a: Array = v
			var at := PackedFloat64Array([float(a[0]), float(a[1]), float(a[2])])
			for k in h.points64.size() / 3:
				if absf(h.points64[3 * k] - at[0]) < 1e-3 and absf(h.points64[3 * k + 1] - at[1]) < 1e-3 \
						and absf(h.points64[3 * k + 2] - at[2]) < 1e-3:
					for c in 3:
						h.points64[3 * k + c] = at[c]
					h.points[k] = Vector3(at[0], at[1], at[2])
			flat.append_array(at)
		h.ring_points.append(flat)
	for ring in data.get("rings", []):
		h.ring_z.append(float((ring as Dictionary)["z"]))
	h.mirror_x = float(data.get("mirror_plane_x", 12.0))
	h.depth_center_y = float(data.get("depth_center_y", 12.0))
	var face: Dictionary = data.get("face", {})
	if face.has("flat"):
		h.face_flat = PackedFloat64Array([float(face["flat"][0]), float(face["flat"][1])])
	h.face_half_width = float(face.get("half_width", 6.0))
	var box: Dictionary = data.get("eye_box", {})
	h.plane_y = float(box.get("plane_y", 5.0))
	h.bend_degrees = float(box.get("bend_degrees", 15.0))
	return h
