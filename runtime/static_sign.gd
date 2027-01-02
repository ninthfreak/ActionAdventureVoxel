class_name StaticSign
extends Node3D

## A static sign: a painted board, placed like a block, and blocks of it side by side join into one sign (owner,
## 2026-12: "a static version of the sweep sign, where if you put them together they form a big sign"; SPEC.md
## section 7.12). It has no mechanism. It shows the sweep board's icons by the same names, drawn finer (SignIcons),
## in the same slots, in two colors: the paint where the drawing is (the foreground) and the ground round it (the
## background), the sign's, or each slot's own (owner, 2026-12: "Two colors need to be defined, the negative space and
## the positive space. Background and foreground."). It is
## stenciled, hand painted or crudely painted (its look): each icon is drawn for each look. A game copies this file, sign_icons.gd,
## sign_paint.gdshader and sweep_icons.gd (for the slots) in.
##
##   StaticSign.make(3)             a sign three blocks long, with the default settings (or make(3, {...}))
##   set_icons(["arrow", "cross"], SweepIcons.SMALL, ["", "red 2"], ["blue 1"])   icons by id in a layout, the
##                                  paint of each and its ground by name ("" or none: the sign's)
##   set_icon(3, "fire_hazard", "red 2", "flame 5")   one slot's icon, paint and ground, the others as they were
##                                  (a slot with no icon and a ground of its own is a plain panel of that color)
##   set_look(SignIcons.CRUDE)      stenciled, hand painted or crudely painted (STENCIL, PAINTED, CRUDE)
##   set_colors("white", "blue 1")  the ground and the paint the slots without their own take
##   clear()                        no icons
##   join(right) / split_at(block)  as the sweep board's: the joined sign is one board, with this one's ground, paint
##                                  and look
##   to_dict() / from_dict(d)       what the game saves
##
## A change shows at once; a sign does nothing each frame. The node's origin is at the middle of the floor of the
## sign's first block, the one at the viewer's left. The sign looks toward Godot -z and stands at the back of its block,
## DEPTH deep, touching the block behind, as the sweep board does: it hangs on a wall (owner, 2027-01). Further blocks
## go toward -x, a block a meter.
##
## Everything it draws is in one child node, Parts, and a build (a join, a split, a new setting) makes only that
## again: what the game adds to the node (a collider, a light) stays. The node can move or change length on a join
## or a split, so fitting such a thing to it is the game's.

const DEFAULTS := {
	"ground": "cool gray 4",
	"paint": "warm gray 1",
	"look": SignIcons.STENCIL,
	"max_merge": 16,
}
const VERSION := 1
const PARTS := "Parts"                  ## the one child it draws into
const FACE_HEIGHT := 0.9                 # as the sweep board's, so the two line up side by side
const DEPTH := 0.12                      ## from the front of the frame to the back of the block (a game's collider: this deep)
const FRONT := 0.5 - DEPTH               # the front of the frame
const FACE_Z := FRONT + 0.06
const BOARD := 0.03                      # the board's thickness, behind the face
const BAND := 0.05                       # the frame above and below the face
const CAP := 0.03                        # the frame at each end
const FRAME_COLOR := "warm gray 2"
const BACKING_COLOR := "warm gray 3"     # the board's back and edges; its face is all slots
const SHADER := preload("res://runtime/sign_paint.gdshader")

var settings: Dictionary = DEFAULTS.duplicate()
var _parts: Node3D                         # everything it draws, in one child: a build frees only this
var blocks := 1
var layout: String = SweepIcons.SMALL
var icons: Array[String] = []
var colors: Array[String] = []          # each slot's own paint ("" for the sign's)
var grounds: Array[String] = []         # each slot's own ground ("" for the sign's)

var _slots: Array[MeshInstance3D] = []


static func make(block_count: int = 1, with: Dictionary = {}) -> StaticSign:
	var made := StaticSign.new()
	made.configure(with, block_count)
	return made


func _init() -> void:
	name = "StaticSign"
	set_process(false)


## New settings (merged with the defaults) and a length in blocks; the sign starts with no icons.
func configure(with: Dictionary = {}, block_count: int = -1) -> void:
	settings = DEFAULTS.duplicate()
	for key in with:
		if settings.has(key):
			settings[key] = with[key]
	settings.max_merge = maxi(1, int(settings.max_merge))
	if not String(settings.look) in SignIcons.LOOKS:
		settings.look = SignIcons.STENCIL
	if block_count > 0:
		blocks = clampi(block_count, 1, int(settings.max_merge))
	layout = SweepIcons.SMALL
	icons = []
	colors = []
	grounds = []
	_build()


func look() -> String:
	return String(settings.look)


# ---------------------------------------------------------------------------------------------------- the calls

## Icons by id in a layout (two rows of two a block, or one a block), and each one's paint and ground by name ("" for
## the sign's). Slots past the list are blank, in the sign's colors.
func set_icons(ids: Array, in_layout: String = SweepIcons.SMALL, paint: Array = [], ground: Array = []) -> void:
	var lay := SweepIcons.LARGE if in_layout == SweepIcons.LARGE else SweepIcons.SMALL
	var n := mini(maxi(ids.size(), ground.size()), SweepIcons.slots(lay, blocks))
	var kept_ids: Array[String] = []
	var kept_colors: Array[String] = []
	var kept_grounds: Array[String] = []
	for i in n:
		kept_ids.append(String(ids[i]) if i < ids.size() else "")
		kept_colors.append(String(paint[i]) if i < paint.size() and GameColors.has(String(paint[i])) else "")
		kept_grounds.append(String(ground[i]) if i < ground.size() and GameColors.has(String(ground[i])) else "")
	var rebuild := lay != layout
	layout = lay
	icons = kept_ids
	colors = kept_colors
	grounds = kept_grounds
	_trim()
	if rebuild:
		_build()
	else:
		_paint_all()


## One slot's icon ("" blanks it), paint and ground ("" for the sign's); the other slots keep theirs. In another
## layout than the sign's, the others are blank. False for a slot the sign does not have.
func set_icon(slot: int, id: String, color: String = "", ground: String = "", in_layout: String = "") -> bool:
	var lay := in_layout if not in_layout.is_empty() else layout
	if slot < 0 or slot >= SweepIcons.slots(lay, blocks):
		return false
	var ids: Array = []
	var paint: Array = []
	var under: Array = []
	if lay == layout:
		ids = Array(icons)
		paint = Array(colors)
		under = Array(grounds)
	while ids.size() <= slot:
		ids.append("")
		paint.append("")
		under.append("")
	ids[slot] = id
	paint[slot] = color
	under[slot] = ground
	set_icons(ids, lay, paint, under)
	return true


func icon_at(slot: int) -> String:
	return icons[slot] if slot >= 0 and slot < icons.size() else ""


## A slot's own paint color ("" when it takes the sign's).
func color_at(slot: int) -> String:
	return colors[slot] if slot >= 0 and slot < colors.size() else ""


## The color a slot is painted in, by name.
func paint_of(slot: int) -> String:
	var own := color_at(slot)
	return own if not own.is_empty() else String(settings.paint)


## A slot's own ground ("" when it takes the sign's).
func ground_at(slot: int) -> String:
	return grounds[slot] if slot >= 0 and slot < grounds.size() else ""


## The color round a slot's drawing, by name.
func ground_of(slot: int) -> String:
	var own := ground_at(slot)
	return own if not own.is_empty() else String(settings.ground)


func set_look(to: String) -> void:
	if to in SignIcons.LOOKS and to != look():
		settings.look = to
		_paint_all()


## The ground, and the paint color of the slots without their own, by name; a name that is not one of the game's
## colors is left as it was.
func set_colors(ground: String, paint: String = "") -> void:
	if GameColors.has(ground):
		settings.ground = ground
	if GameColors.has(paint):
		settings.paint = paint
	_build()


func clear() -> void:
	set_icons([], layout)


func _trim() -> void:
	while not icons.is_empty() and icons[-1].is_empty() and grounds[-1].is_empty():
		icons.pop_back()
		colors.pop_back()
		grounds.pop_back()


# ---------------------------------------------------------------------------------------------------- join and split

## Take in the sign that touches this one's right end; the caller frees it. The joined sign is one board in this
## one's ground, paint and look; the other's slots keep their blocks, icons and colors if it is in the same layout, and are
## left off if not. False if the two would be longer than max_merge.
func join(right: StaticSign) -> bool:
	if right == null or right == self:
		return false
	if blocks + right.blocks > int(settings.max_merge):
		return false
	var theirs := right._by_block() if right.layout == layout else []
	if theirs.is_empty():
		for b in right.blocks:
			theirs.append(_empty_block())
	var per := _by_block() + theirs
	blocks += right.blocks
	_from_blocks(per)
	_build()
	return true


## The block at this index was broken. This sign keeps the blocks left of it; the blocks right of it become a new
## sign (returned, or null if there are none), placed where they were under this one's parent. Breaking the only block
## leaves this sign as it is: the caller frees it.
func split_at(block: int) -> StaticSign:
	if block < 0 or block >= blocks or blocks == 1:
		return null
	var per := _by_block()
	var right: StaticSign = null
	if block + 1 < blocks:
		right = StaticSign.new()
		right.settings = settings.duplicate()
		right.blocks = blocks - block - 1
		right.layout = layout
		right._from_blocks(per.slice(block + 1))
		right.transform = transform * Transform3D(Basis(), Vector3(-(block + 1), 0, 0))
		right._build()
	if block == 0:
		# The left end went: what is left is the right part, so this sign becomes it.
		if right:
			blocks = right.blocks
			_from_blocks(per.slice(1))
			transform = right.transform
			right.free()
			_build()
		return null
	blocks = block
	_from_blocks(per.slice(0, block))
	_build()
	return right


## The slots block by block: [ids, paints, grounds] a block, four a block in the small layout (top left, top right, bottom
## left, bottom right), one in the large.
func _by_block() -> Array:
	var out := []
	for b in blocks:
		var which := _block_slots(b, blocks)
		var ids := []
		var paint := []
		var under := []
		for s in which:
			ids.append(icon_at(s))
			paint.append(color_at(s))
			under.append(ground_at(s))
		out.append([ids, paint, under])
	return out


func _empty_block() -> Array:
	var n := 4 if layout == SweepIcons.SMALL else 1
	var ids := []
	ids.resize(n)
	ids.fill("")
	return [ids, ids.duplicate(), ids.duplicate()]


func _from_blocks(per: Array) -> void:
	var n := per.size()
	var count := SweepIcons.slots(layout, n)
	icons = []
	colors = []
	grounds = []
	icons.resize(count)
	colors.resize(count)
	grounds.resize(count)
	icons.fill("")
	colors.fill("")
	grounds.fill("")
	for b in n:
		var which := _block_slots(b, n)
		for k in which.size():
			icons[which[k]] = String(per[b][0][k])
			colors[which[k]] = String(per[b][1][k])
			grounds[which[k]] = String(per[b][2][k])
	_trim()


## The slots of block b of a sign `count` blocks long, in the sign's layout.
func _block_slots(b: int, count: int) -> Array:
	if layout == SweepIcons.SMALL:
		return [2 * b, 2 * b + 1, 2 * count + 2 * b, 2 * count + 2 * b + 1]
	return [b]


# ---------------------------------------------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {
		"version": VERSION, "blocks": blocks, "layout": layout, "icons": Array(icons), "colors": Array(colors),
		"grounds": Array(grounds),
		"ground": settings.ground, "paint": settings.paint, "look": settings.look,
	}


## Put a saved sign back. Settings other than the colors and the look come from configure.
func from_dict(d: Dictionary) -> bool:
	var count := int(d.get("blocks", 0))
	if count < 1 or count > int(settings.max_merge):
		return false
	blocks = count
	if GameColors.has(String(d.get("ground", ""))):
		settings.ground = String(d.ground)
	if GameColors.has(String(d.get("paint", ""))):
		settings.paint = String(d.paint)
	if String(d.get("look", "")) in SignIcons.LOOKS:
		settings.look = String(d.look)
	var ids: Array = d.get("icons", []) if d.get("icons") is Array else []
	var paint: Array = d.get("colors", []) if d.get("colors") is Array else []
	var under: Array = d.get("grounds", []) if d.get("grounds") is Array else []
	layout = ""     # so set_icons builds the sign afresh, at its new length
	set_icons(ids, SweepIcons.LARGE if String(d.get("layout", "")) == SweepIcons.LARGE else SweepIcons.SMALL, paint,
		under)
	return true


# ---------------------------------------------------------------------------------------------------- where things are

## A slot's rectangle on the face: its center (Godot x, y) and its size, in meters.
func slot_rect(slot: int) -> Rect2:
	if layout == SweepIcons.LARGE:
		return Rect2(Vector2(-0.5 - slot, 0.5 - FACE_HEIGHT / 2.0), Vector2(1.0, FACE_HEIGHT))
	var across := 2 * blocks
	var col := slot % across
	var row := slot / across
	var top := 0.5 + FACE_HEIGHT / 2.0
	return Rect2(Vector2(0.5 - (col + 1) * 0.5, top - (row + 1) * FACE_HEIGHT / 2.0), Vector2(0.5, FACE_HEIGHT / 2.0))


## The slot at a point of the face, in the sign's own space; -1 off the face.
func slot_at(point: Vector3) -> int:
	var c := floori((0.5 - point.x) * (2 if layout == SweepIcons.SMALL else 1))
	var top := 0.5 + FACE_HEIGHT / 2.0
	var r := floori((top - point.y) / FACE_HEIGHT * (2 if layout == SweepIcons.SMALL else 1))
	var across := 2 * blocks if layout == SweepIcons.SMALL else blocks
	var rows := 2 if layout == SweepIcons.SMALL else 1
	if c < 0 or c >= across or r < 0 or r >= rows:
		return -1
	return r * across + c


## The slot a ray meets on the face, the ray in the sign's parent's space; -1 if it misses or comes from behind.
func slot_on_ray(from: Vector3, along: Vector3) -> int:
	var into := transform.affine_inverse()
	var o := into * from
	var d := into.basis * along
	if d.z <= 0.000001 or o.z > FACE_Z:
		return -1
	return slot_at(o + d * ((FACE_Z - o.z) / d.z))


# ---------------------------------------------------------------------------------------------------- the look

func _build() -> void:
	# Only its own parts: what the game hung on the node (a collider) stays.
	if _parts:
		remove_child(_parts)
		_parts.free()
	_parts = Node3D.new()
	_parts.name = PARTS
	add_child(_parts)
	_slots = []
	var long := float(blocks)
	var mid_x := 0.5 - long / 2.0
	var frame := GameColors.color(FRAME_COLOR)
	# The board, its face just behind the slots (which cover it all).
	_parts.add_child(_box("Board", Vector3(long, FACE_HEIGHT, BOARD), Vector3(mid_x, 0.5, FACE_Z + BOARD / 2.0 + 0.001),
		GameColors.color(BACKING_COLOR)))
	# The frame: a band above and below and a cap at each end, standing proud of the face and back to the wall.
	var mid_z := FRONT + DEPTH / 2.0
	_parts.add_child(_box("Top", Vector3(long, BAND, DEPTH), Vector3(mid_x, 1.0 - BAND / 2.0, mid_z), frame))
	_parts.add_child(_box("Bottom", Vector3(long, BAND, DEPTH), Vector3(mid_x, BAND / 2.0, mid_z), frame))
	for end in 2:
		var x := 0.5 - CAP / 2.0 if end == 0 else 0.5 - long + CAP / 2.0
		_parts.add_child(_box("Cap%d" % end, Vector3(CAP, FACE_HEIGHT, DEPTH), Vector3(x, 0.5, mid_z), frame))
	# Two battens across the back, holding the boards together.
	var back := FACE_Z + BOARD + 0.001
	for y in [0.27, 0.73]:
		_parts.add_child(_box("Batten", Vector3(long - 2.0 * CAP, 0.07, 0.025), Vector3(mid_x, y, back + 0.0125), frame))
	for slot in SweepIcons.slots(layout, blocks):
		var rect := slot_rect(slot)
		var quad := QuadMesh.new()
		quad.size = rect.size
		var node := MeshInstance3D.new()
		node.name = "Slot%d" % slot
		node.mesh = quad
		# A quad faces +z; turned round it faces the front, its left edge at the viewer's left.
		node.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(rect.get_center().x, rect.get_center().y, FACE_Z))
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var side := minf(rect.size.x, rect.size.y)
		material.set_shader_parameter("square", Vector2(side / rect.size.x, side / rect.size.y))
		node.material_override = material
		_parts.add_child(node)
		_slots.append(node)
	_paint_all()


## Each slot's drawing, paint and ground.
func _paint_all() -> void:
	for slot in _slots.size():
		var material := _slots[slot].material_override as ShaderMaterial
		var tex := SignIcons.texture(icon_at(slot), look()) if not icon_at(slot).is_empty() else null
		material.set_shader_parameter("has_drawing", tex != null)
		material.set_shader_parameter("drawing", tex)
		material.set_shader_parameter("paint", GameColors.color(paint_of(slot)))
		material.set_shader_parameter("ground", GameColors.color(ground_of(slot)))


## Show the drawings again (after the roster changed).
func refresh() -> void:
	_paint_all()


func _box(label: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	node.material_override = m
	return node
