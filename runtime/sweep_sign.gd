class_name SweepSign
extends Node3D

## A sweep board: a sign of two-color flip pixels, set by a carriage that slides on a track behind the face (owner,
## 2026-12; SPEC.md section 7.11). It is placed like a block, and blocks of it side by side join into one sign with
## one carriage. A game copies this file, sweep_icons.gd and sweep_pixels.gdshader in, as it copies GameCharacter.
##
##   SweepSign.make(3)              a sign three blocks long, with the default settings (or make(3, {...}))
##   set_content(bitmap)            what the sign should show: blocks * ppb wide, ppb tall, a row after another from
##                                  the top; 0 (or false) is color A, 1 (or true) color B
##   set_icons(["arrow", "A"], SweepIcons.SMALL)   the same, from icons by id (two rows of two a block, or one a
##                                  block; SweepIcons.load_roster first loads the game's icons)
##   set_icon(3, "fire")            one slot's icon, the others as they were asked for (a command switching one)
##   clear()                        the same, all color A
##   join(right)                    take in the sign that touches this one's right end (the caller frees it)
##   split_at(block)                the block was broken: this sign keeps the blocks left of it and the sign of the
##                                  ones right of it (or null) is returned, to be added beside this one
##   to_dict() / from_dict(d)       what the game saves: the pixels, the target and where the carriage is, so a sign
##                                  saved mid-update goes on after loading
##
## Each of the three only sets the target; the carriage brings the face to it. An update blanks from the park side
## (the right) to the leftmost column that differs, turns around, and writes back to the park side. Content set while
## the carriage runs waits, the newest only, and is written after. A sign that is not updating does no work.
##
## The node's origin is at the middle of the floor of the sign's first block, the one at the viewer's left. The sign
## looks toward Godot -z and stands at the back of its block, DEPTH deep, touching the block behind: it hangs on a wall
## (owner, 2027-01). Further blocks go toward -x, a block a meter. Nothing is an object a pixel: the face is one MultiMesh, and a pixel's flip is worked out in the shader from when it starts.
##
## Everything it draws is in one child node, Parts, and a build (a join, a split, a new setting) makes only that
## again: what the game adds to the node (a collider, a light) stays. The node can move or change length on a join
## or a split, so fitting such a thing to it is the game's.

signal carriage_started
signal carriage_stopped
signal turned_around
signal column_passed(column: int, flipped: int, pins: int)

const DEFAULTS := {
	"pixels_per_block": 32,
	"carriage_speed": 40.0,     # columns a second
	"carriage_accel": 120.0,    # columns a second a second
	"turnaround_pause": 0.25,   # seconds
	"flip_time": 0.08,          # seconds
	"row_jitter": 0.006,        # each pixel's flip starts up to this much late, at random
	"park_side": "right",       # or "left": the mirror of everything here
	"max_merge": 16,            # blocks in one sign at most
	"color_a": "warm gray 1",   # names of the game's colors (GameColors)
	"color_b": "flame 5",
	"sound": true,              # the sign makes its sounds (SweepSound)
	"sound_volume_db": -6.0,
	"sound_bus": "Master",
}
const VERSION := 1
const PARTS := "Parts"                  ## the one child it draws into

enum Phase { IDLE, BLANK, TURN, WRITE }
const PHASE_NAMES := ["idle", "blank", "turn", "write"]

## The face's height in a block (a frame band above and below), and the gap round a tile, as a part of a row's height: the
## same across and down, 5.6 mm at 32 pixels a block (owner, 2027-01: 2 mm is "far too precise for such crude machinery").
const FACE_HEIGHT := 0.9
const GAP := 0.2
const DEPTH := 0.426               ## from the front of the frame to the back of the block (a game's collider: this deep)
const STRAP := 0.016               # the straps and rivets on the back of the frame, which touch the wall
const SET_BACK := 1.0 - DEPTH      # how far back Parts stands: in it, the front of the frame is at z -0.5
const TILE_Z := -0.44              # the face, in Parts
const FACE_Z := TILE_Z + SET_BACK  ## the face, in the sign's own space
const STEP := 1.0 / 120.0          # advance() moves in steps no longer than this
const PIN_TIME := 0.05             # how long the pins stay out after a write

## The mechanism at the back (Godot meters, in Parts; z grows toward the back, which is at DEPTH - 0.5). It is drawn only: nothing in it changes what
## the sign does.
const COILS := 8                   # solenoid coils on the carriage, each firing a share of the rows
const PLUNGER_Z := -0.19
const COIL_TOP := 0.66            # the coils stand between the rails, below the motor
const COIL_BOTTOM := 0.16
const CARRIAGE_END := 0.064        # the carriage's center is drawn no nearer an end than this
const SCREW_Y := 0.84
const SCREW_Z := -0.15
const SCREW_LEAD := 0.4            # meters the carriage moves a turn of the screw
const GEAR_R := 0.055
const GEAR_RATIO := 2.2            # the motor turns this many times a turn of the screw
const GEAR_D := 0.025              # the gears' face, from the park end
const ROLLER_R := 0.015
const CHAIN_Y := 0.0825            # the lower run's middle
const CHAIN_R := 0.04              # the radius of the chain's turn
const CHAIN_Z := -0.155
const CHAIN_LINK := 0.04
const CHAIN_ANCHOR := 0.05
const FRAME_COLOR := "warm gray 2"
const IRON_COLOR := "sage 2"
const DARK_IRON_COLOR := "sage 1"
const BRASS_COLOR := "warm gray 5"
const COPPER_COLOR := "brown 3"

const SHADER := preload("res://runtime/sweep_pixels.gdshader")

var settings: Dictionary = DEFAULTS.duplicate()
var blocks := 1
var ppb := 32
var width := 32

## The pixels as they are (a flip already started counts as done), the content the carriage is bringing them to,
## and content set while it runs (empty: none).
var shown := PackedByteArray()
var target := PackedByteArray()
var pending := PackedByteArray()

var phase: int = Phase.IDLE
## The carriage's center, in columns from the left end of the face (column c's center is at c + 0.5); its speed.
var carriage := 0.0
var speed := 0.0
## The column the blank sweep runs to, and the time left in the turnaround.
var frontier := -1
## The icons last asked for, a slot each ("" blank), and their layout; icon_layout is "" when the content was given as
## pixels (set_content), not icons. Saved; kept, each in its block, when signs join or split.
var icons: Array[String] = []
var icon_layout := ""
var pause_left := 0.0

## The sign's own clock, which runs only while it is busy (the shader's "clock").
var clock := 0.0
var _flips_end := 0.0
var _pins_until := -1.0
var _pins_out := PackedByteArray()
var _rng := RandomNumberGenerator.new()
var _awake := false

var _tiles: MultiMesh
var _material: ShaderMaterial
var _carriage_node: Node3D
var _pins: MultiMesh
var _frame: Node3D
var _parts: Node3D                         # everything it draws, in one child: a build frees only this
var _screw: Node3D
var _motor_shaft: Node3D
var _needle: Node3D
var _rollers: Array = []
var _plungers: Array = []
var _chain: MultiMesh
var _drawn_d := NAN
var _drawn_speed := 0.0
var _sound: SweepSound


static func make(block_count: int = 1, with: Dictionary = {}) -> SweepSign:
	var made := SweepSign.new()
	made.configure(with, block_count)
	return made


func _init() -> void:
	name = "SweepSign"
	_rng.seed = 1
	set_process(false)


func _ready() -> void:
	set_process(_awake)                          # Godot starts it for any node with a _process: a still sign does no work


## New settings (merged with the defaults) and a length in blocks; the face starts blank and the carriage parked.
func configure(with: Dictionary = {}, block_count: int = -1) -> void:
	settings = DEFAULTS.duplicate()
	for key in with:
		if settings.has(key):
			settings[key] = with[key]
	ppb = clampi(int(settings.pixels_per_block), 4, 64) / 2 * 2
	settings.pixels_per_block = ppb
	settings.max_merge = maxi(1, int(settings.max_merge))
	if block_count > 0:
		blocks = clampi(block_count, 1, int(settings.max_merge))
	_resize(blocks)
	shown = _blank()
	target = _blank()
	pending = PackedByteArray()
	icons = []
	icon_layout = ""
	phase = Phase.IDLE
	carriage = _park()
	speed = 0.0
	clock = 0.0
	_flips_end = 0.0
	_build()


func height() -> int:
	return ppb


func _resize(block_count: int) -> void:
	blocks = block_count
	width = blocks * ppb


func _blank() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(width * ppb)
	out.fill(0)
	return out


func _park_right() -> bool:
	return String(settings.park_side) != "left"


func _park() -> float:
	return float(width) if _park_right() else 0.0


func is_busy() -> bool:
	return phase != Phase.IDLE


func phase_name() -> String:
	return PHASE_NAMES[phase]


# ---------------------------------------------------------------------------------------------------- the three calls

## What the sign should show (see the top). A bitmap of the wrong size is refused (false).
func set_content(bitmap) -> bool:
	var grid := _grid_of(bitmap)
	if grid.size() == width * ppb:
		icons = []
		icon_layout = ""
	return _aim(grid)


## Head for this grid: now, or after the update under way.
func _aim(grid: PackedByteArray) -> bool:
	if grid.size() != width * ppb:
		push_error("SweepSign: content is %d pixels, the sign has %d (%d by %d)" % [grid.size(), width * ppb,
			width, ppb])
		return false
	if phase == Phase.IDLE:
		target = grid
		_begin()
	else:
		pending = grid
	return true


func set_icons(ids: Array, layout: String = SweepIcons.SMALL) -> bool:
	var lay := SweepIcons.LARGE if layout == SweepIcons.LARGE else SweepIcons.SMALL
	var kept: Array[String] = []
	for i in mini(ids.size(), SweepIcons.slots(lay, blocks)):
		kept.append(String(ids[i]))
	while not kept.is_empty() and kept[-1].is_empty():
		kept.pop_back()
	icons = kept
	icon_layout = lay
	return _aim(SweepIcons.compose(icons, lay, blocks, ppb))


## One slot's icon ("" blanks it); the other slots keep the icons last asked for. In another layout than those (or
## after pixels were given), the others are blank. False for a slot the sign does not have.
func set_icon(slot: int, id: String, layout: String = "") -> bool:
	var lay := layout if not layout.is_empty() else (icon_layout if not icon_layout.is_empty() else SweepIcons.SMALL)
	if slot < 0 or slot >= SweepIcons.slots(lay, blocks):
		return false
	var ids: Array[String] = []
	if lay == icon_layout:
		ids.assign(icons)
	while ids.size() <= slot:
		ids.append("")
	ids[slot] = id
	return set_icons(ids, lay)


## The icon last asked for in a slot ("" for none).
func icon_at(slot: int) -> String:
	return icons[slot] if slot >= 0 and slot < icons.size() else ""


func clear() -> bool:
	return set_content(_blank())


## The icons asked for, block by block: four a block in the small layout (top left, top right, bottom left, bottom
## right), one in the large; [] when the content was not icons.
func _icons_by_block() -> Array:
	var out := []
	if icon_layout.is_empty():
		return out
	for b in blocks:
		if icon_layout == SweepIcons.SMALL:
			out.append([icon_at(2 * b), icon_at(2 * b + 1), icon_at(2 * blocks + 2 * b), icon_at(2 * blocks + 2 * b + 1)])
		else:
			out.append([icon_at(b)])
	return out


## The icons from block by block (as _icons_by_block gives them), for a sign as long as the list, in `layout`.
func _icons_from_blocks(per_block: Array, layout: String) -> void:
	icon_layout = layout if not per_block.is_empty() else ""
	var ids: Array[String] = []
	var n := per_block.size()
	ids.resize(SweepIcons.slots(layout, n) if not per_block.is_empty() else 0)
	ids.fill("")
	for b in n:
		var mine: Array = per_block[b]
		if layout == SweepIcons.SMALL:
			ids[2 * b] = mine[0]
			ids[2 * b + 1] = mine[1]
			ids[2 * n + 2 * b] = mine[2]
			ids[2 * n + 2 * b + 1] = mine[3]
		else:
			ids[b] = mine[0]
	while not ids.is_empty() and ids[-1].is_empty():
		ids.pop_back()
	icons = ids


func _grid_of(bitmap) -> PackedByteArray:
	var out := PackedByteArray()
	if bitmap is PackedByteArray:
		out = bitmap.duplicate()
	elif bitmap is Array:
		out.resize(bitmap.size())
		for i in bitmap.size():
			out[i] = 1 if bitmap[i] else 0
	for i in out.size():
		out[i] = 1 if out[i] else 0
	return out


## The column farthest from the park side where the face and the target differ (-1: none).
func _frontier_of(from: PackedByteArray, to: PackedByteArray) -> int:
	var found := -1
	for c in width:
		var col := c if _park_right() else width - 1 - c
		for r in ppb:
			if from[r * width + col] != to[r * width + col]:
				found = col
				break
		if found >= 0:
			return found
	return -1


## Start an update toward the target, if the face differs from it.
func _begin() -> void:
	frontier = _frontier_of(shown, target)
	if frontier < 0:
		return
	phase = Phase.BLANK
	speed = 0.0
	carriage_started.emit()
	_wake()


func _wake() -> void:
	_awake = true
	set_process(true)


# ---------------------------------------------------------------------------------------------------- running

func _process(delta: float) -> void:
	advance(delta)


## Move the sign on by dt seconds (the game's frame calls this; so do tests, with any dt).
func advance(dt: float) -> void:
	var before := clock
	var left := maxf(dt, 0.0)
	while left > 0.0:
		var step := minf(left, STEP)
		_step(step)
		left -= step
	_show()
	if _sound:
		_sound.frame(before, maxf(dt, 0.0))
	if _awake and phase == Phase.IDLE and clock >= _flips_end and clock >= _pins_until \
			and (not _sound or _sound.is_quiet()):
		_rest()


func _step(dt: float) -> void:
	var start := clock
	clock += dt
	match phase:
		Phase.BLANK:
			var goal := float(frontier) if _park_right() else float(frontier + 1)
			if _move_to(goal, dt, start):
				phase = Phase.TURN
				pause_left = float(settings.turnaround_pause)
				turned_around.emit()
		Phase.TURN:
			pause_left -= dt
			if pause_left <= 0.0:
				pause_left = 0.0
				phase = Phase.WRITE
		Phase.WRITE:
			if _move_to(_park(), dt, start):
				phase = Phase.IDLE
				carriage_stopped.emit()
				if not pending.is_empty():
					target = pending
					pending = PackedByteArray()
					_begin()


## Move the carriage toward a goal for dt (speeding up, keeping to its top speed, and slowing to stop there), acting
## on each column whose center it crosses. True when it is there.
func _move_to(goal: float, dt: float, start: float) -> bool:
	var remaining := absf(goal - carriage)
	if remaining <= 0.0:
		speed = 0.0
		return true
	var accel := float(settings.carriage_accel)
	speed = minf(minf(speed + accel * dt, float(settings.carriage_speed)), sqrt(2.0 * accel * remaining))
	var travel := minf(speed * dt, remaining)
	var way := signf(goal - carriage)
	var from := carriage
	var to := carriage + way * travel
	if remaining - travel < 1e-6:
		to = goal
	# The columns whose centers are crossed, in the order the carriage meets them.
	var lo := minf(from, to)
	var hi := maxf(from, to)
	var cols: Array[int] = []
	for c in range(maxi(0, floori(lo - 0.5)), mini(width, ceili(hi + 0.5))):
		var x := c + 0.5
		if (way < 0.0 and from > x and x >= to) or (way > 0.0 and from < x and x <= to):
			cols.append(c)
	if way < 0.0:
		cols.reverse()
	for c in cols:
		var at := start + dt * absf(c + 0.5 - from) / maxf(travel, 1e-9)
		_act(c, at)
	carriage = to
	if to == goal:
		speed = 0.0
		return true
	return false


## The carriage's center crosses a column: on the blank sweep its pixels go to A; on the write sweep the pins fire
## for the rows that should be B, and those go to B.
func _act(c: int, at: float) -> void:
	var flipped := 0
	var pins := 0
	if phase == Phase.BLANK:
		for r in ppb:
			if shown[r * width + c] == 1:
				_flip(c, r, 0, at)
				flipped += 1
	else:
		if _pins_out.size() != ppb:
			_pins_out.resize(ppb)
		_pins_out.fill(0)
		for r in ppb:
			var i := r * width + c
			if target[i] == 1:
				pins += 1
				_pins_out[r] = 1
			if shown[i] != target[i]:
				_flip(c, r, target[i], at)
				flipped += 1
		if pins > 0:
			_pins_until = at + PIN_TIME
	column_passed.emit(c, flipped, pins)


func _flip(c: int, r: int, to: int, at: float) -> void:
	shown[r * width + c] = to
	var begin := at + _rng.randf() * float(settings.row_jitter)
	_flips_end = maxf(_flips_end, begin + float(settings.flip_time))
	if _tiles:
		_tiles.set_instance_custom_data(r * width + c, Color(begin, to, 0.0, 0.0))


## Done and still: the clock goes back to 0 (every flip long over), so it never grows large, and the sign stops.
func _rest() -> void:
	clock = 0.0
	_flips_end = 0.0
	_pins_until = -1.0
	_set_all_tiles()
	_show()
	_awake = false
	set_process(false)


# ---------------------------------------------------------------------------------------------------- joining

## Take in the sign touching this one's right end (the same pixels a block; this one's length plus its, at most
## max_merge). Both keep what they show; the joined sign's carriage is parked and runs to the newer content of each.
## The caller frees the other sign. False if they cannot join.
func join(right: SweepSign) -> bool:
	if right == null or right == self or right.ppb != ppb:
		return false
	if blocks + right.blocks > int(settings.max_merge):
		return false
	var mine_next := _newest()
	var theirs_next := right._newest()
	var new_width := width + right.width
	var next_shown := _side_by_side(shown, width, right.shown, right.width)
	var next_target := _side_by_side(mine_next, width, theirs_next, right.width)
	# The icons asked for, each staying in its block; if the two were not both icons in one layout, there are none.
	var same := icon_layout == right.icon_layout and not icon_layout.is_empty()
	var per: Array = _icons_by_block() + right._icons_by_block() if same else []
	var layout := icon_layout
	_resize(blocks + right.blocks)
	assert(width == new_width)
	_settle(next_shown, next_target)
	_icons_from_blocks(per, layout)
	return true


## The block at this index was broken. This sign keeps the blocks left of it; the blocks right of it become a new
## sign (returned, or null if there are none), placed where they were under this one's parent (the caller adds it
## beside this one). Each keeps what it shows and goes on to its share of the newest content. Breaking the only block
## leaves this sign as it is: the caller frees it.
func split_at(block: int) -> SweepSign:
	if block < 0 or block >= blocks or blocks == 1:
		return null
	var next := _newest()
	var old_width := width
	var per := _icons_by_block()
	var layout := icon_layout
	var right: SweepSign = null
	if block + 1 < blocks:
		right = SweepSign.new()
		right.configure(settings, blocks - block - 1)
		right._settle(_cut(shown, old_width, (block + 1) * ppb, old_width),
			_cut(next, old_width, (block + 1) * ppb, old_width))
		right._icons_from_blocks(per.slice(block + 1), layout)
		right.transform = transform * Transform3D(Basis(), Vector3(-(block + 1), 0, 0))
	if block == 0:
		# The left end went: what is left is the right part, so this sign becomes it.
		if right:
			var keep_shown := right.shown
			var keep_target := right.target
			var keep_pending := right.pending
			_resize(right.blocks)
			_settle(keep_shown, keep_pending if not keep_pending.is_empty() else keep_target)
			_icons_from_blocks(per.slice(1), layout)
			transform = right.transform
			right.free()
		return null
	var left_shown := _cut(shown, old_width, 0, block * ppb)
	var left_next := _cut(next, old_width, 0, block * ppb)
	_resize(block)
	_settle(left_shown, left_next)
	_icons_from_blocks(per.slice(0, block), layout)
	return right


## The content this sign is heading for: what waits, else the target.
func _newest() -> PackedByteArray:
	return pending if not pending.is_empty() else target


## Show these pixels at once with the carriage parked, and go on to the content given (rebuilding the face).
func _settle(now: PackedByteArray, next: PackedByteArray) -> void:
	shown = now
	target = shown.duplicate()
	pending = PackedByteArray()
	phase = Phase.IDLE
	carriage = _park()
	speed = 0.0
	clock = 0.0
	_flips_end = 0.0
	_pins_until = -1.0
	_awake = false
	set_process(false)
	_build()
	_aim(next)


func _side_by_side(a: PackedByteArray, wa: int, b: PackedByteArray, wb: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((wa + wb) * ppb)
	for r in ppb:
		for c in wa:
			out[r * (wa + wb) + c] = a[r * wa + c]
		for c in wb:
			out[r * (wa + wb) + wa + c] = b[r * wb + c]
	return out


func _cut(grid: PackedByteArray, w: int, from_col: int, to_col: int) -> PackedByteArray:
	var cw := to_col - from_col
	var out := PackedByteArray()
	out.resize(cw * ppb)
	for r in ppb:
		for c in cw:
			out[r * cw + c] = grid[r * w + from_col + c]
	return out


# ---------------------------------------------------------------------------------------------------- saving

## What the game saves for this sign (with its settings, which a game keeps once for all its signs).
func to_dict() -> Dictionary:
	return {
		"version": VERSION, "blocks": blocks, "pixels_per_block": ppb,
		"shown": _pack(shown), "target": _pack(target), "pending": _pack(pending) if not pending.is_empty() else "",
		"phase": PHASE_NAMES[phase], "carriage": carriage, "speed": speed, "frontier": frontier,
		"pause_left": pause_left, "icons": Array(icons), "icon_layout": icon_layout,
	}


## Put a saved sign back as it was, the carriage where it was; it goes on from there. Settings come from configure.
func from_dict(d: Dictionary) -> bool:
	var count := int(d.get("blocks", 0))
	if int(d.get("pixels_per_block", 0)) != ppb or count < 1 or count > int(settings.max_merge):
		return false
	_resize(count)
	var s := _unpack(String(d.get("shown", "")), width * ppb)
	var t := _unpack(String(d.get("target", "")), width * ppb)
	if s.is_empty() or t.is_empty():
		return false
	shown = s
	target = t
	pending = _unpack(String(d.get("pending", "")), width * ppb)
	phase = maxi(0, PHASE_NAMES.find(String(d.get("phase", "idle"))))
	carriage = clampf(float(d.get("carriage", _park())), 0.0, float(width))
	speed = maxf(0.0, float(d.get("speed", 0.0)))
	frontier = clampi(int(d.get("frontier", -1)), -1, width - 1)
	pause_left = maxf(0.0, float(d.get("pause_left", 0.0)))
	icon_layout = String(d.get("icon_layout", ""))
	if not icon_layout in [SweepIcons.SMALL, SweepIcons.LARGE]:
		icon_layout = ""
	icons = []
	if not icon_layout.is_empty() and d.get("icons") is Array:
		for id in (d["icons"] as Array).slice(0, SweepIcons.slots(icon_layout, blocks)):
			icons.append(String(id))
	if phase != Phase.IDLE and frontier < 0:
		phase = Phase.IDLE
	if phase == Phase.IDLE:
		carriage = _park()
		speed = 0.0
	clock = 0.0
	_flips_end = 0.0
	_pins_until = -1.0
	_build()
	if phase != Phase.IDLE:
		_wake()
	elif not pending.is_empty():
		target = pending
		pending = PackedByteArray()
		_begin()
	return true


## A grid as bits, eight pixels a byte, in base64.
static func _pack(grid: PackedByteArray) -> String:
	return SweepIcons.pack_bits(grid)


static func _unpack(text: String, count: int) -> PackedByteArray:
	return SweepIcons.unpack_bits(text, count)


# ---------------------------------------------------------------------------------------------------- the look

## Where a column's center is across the sign, in meters (Godot x).
func column_x(c: float) -> float:
	return 0.5 - c / float(ppb)


func row_y(r: float) -> float:
	var pitch := FACE_HEIGHT / ppb
	return 1.0 - (1.0 - FACE_HEIGHT) / 2.0 - (r + 0.5) * pitch


## The pixel (column, row) at a point of the face, in the sign's own space; (-1, -1) off the face.
func pixel_at(point: Vector3) -> Vector2i:
	var c := floori((0.5 - point.x) * ppb)
	var r := floori(((1.0 - (1.0 - FACE_HEIGHT) / 2.0) - point.y) / (FACE_HEIGHT / ppb))
	if c < 0 or c >= width or r < 0 or r >= ppb:
		return Vector2i(-1, -1)
	return Vector2i(c, r)


## The pixel a ray meets on the face, the ray in the sign's parent's space (a pointer's, from the camera); (-1, -1)
## if it misses or comes from behind the face.
func pixel_on_ray(from: Vector3, along: Vector3) -> Vector2i:
	var into := transform.affine_inverse()
	var o := into * from
	var d := into.basis * along
	if d.z <= 0.000001 or o.z > FACE_Z:
		return Vector2i(-1, -1)
	return pixel_at(o + d * ((FACE_Z - o.z) / d.z))


func _build() -> void:
	# Only its own parts: what the game hung on the node (a collider) stays.
	if _parts:
		remove_child(_parts)
		_parts.free()
	_parts = Node3D.new()
	_parts.name = PARTS
	_parts.position.z = SET_BACK
	add_child(_parts)
	var col_pitch := 1.0 / ppb
	var row_pitch := FACE_HEIGHT / ppb
	var gap := row_pitch * GAP
	var tile := row_pitch - gap
	var a := GameColors.color(String(settings.color_a))
	var b := GameColors.color(String(settings.color_b))
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("color_a", a)
	_material.set_shader_parameter("color_b", b)
	_material.set_shader_parameter("color_edge", a.darkened(0.4))
	_material.set_shader_parameter("flip_time", float(settings.flip_time))
	_material.set_shader_parameter("cell", Vector2(col_pitch, row_pitch))
	_material.set_shader_parameter("gap", gap)
	_material.set_shader_parameter("clock", clock)
	_tiles = MultiMesh.new()
	_tiles.transform_format = MultiMesh.TRANSFORM_3D
	_tiles.use_custom_data = true
	_tiles.mesh = _tile_mesh(Vector3(col_pitch - gap, tile, tile * 0.18))
	_tiles.instance_count = width * ppb
	for r in ppb:
		for c in width:
			_tiles.set_instance_transform(r * width + c,
				Transform3D(Basis(), Vector3(column_x(c + 0.5), row_y(r), TILE_Z)))
	_set_all_tiles()
	var face := MultiMeshInstance3D.new()
	face.name = "Face"
	face.multimesh = _tiles
	face.material_override = _material
	_parts.add_child(face)
	# A board behind the tiles, clear of their turning: it hides the carriage from the front and shows it at the back.
	var board_z := TILE_Z + maxf(0.03, tile * 0.6)
	_parts.add_child(_box("Board", Vector3(blocks, FACE_HEIGHT, 0.01), Vector3(0.5 - blocks / 2.0, 0.5,
		board_z + 0.005), a.darkened(0.4)))
	_build_frame()
	_build_drive()
	_build_carriage(tile)
	_sound = null
	if bool(settings.sound):
		_sound = SweepSound.new()
		_parts.add_child(_sound)
		_sound.attach(self)
	_show()


## Every tile at rest in the state it shows.
func _set_all_tiles() -> void:
	if not _tiles:
		return
	for i in width * ppb:
		_tiles.set_instance_custom_data(i, Color(-10.0, shown[i], 0.0, 0.0))


## Each frame: the shader's clock, the carriage and the pins, and the drive that moves with the carriage.
func _show() -> void:
	if _material:
		_material.set_shader_parameter("clock", clock)
	if not _carriage_node:
		return
	var d := _carriage_d()
	_carriage_node.position.x = _px(d)
	var out := clock < _pins_until
	var kicked := []
	kicked.resize(COILS)
	kicked.fill(false)
	for r in ppb:
		var z := 0.0
		if out and r < _pins_out.size() and _pins_out[r] == 1:
			z = -0.025
			kicked[r * COILS / ppb] = true
		_pins.set_instance_transform(r, Transform3D(Basis(), Vector3(0, row_y(r), TILE_Z + 0.07 + z)))
	for g in _plungers.size():
		_plungers[g].position.z = PLUNGER_Z + (0.012 if kicked[g] else 0.0)
	if is_equal_approx(d, _drawn_d) and is_equal_approx(speed, _drawn_speed):
		return
	_drawn_d = d
	_drawn_speed = speed
	var way := 1.0 if _park_right() else -1.0
	var turn := d / SCREW_LEAD * TAU * way
	_screw.rotation.x = turn
	_motor_shaft.rotation.x = -turn * GEAR_RATIO
	for roller in _rollers:
		roller.rotation.z = -d / ROLLER_R * way
	var fraction := clampf(speed / maxf(float(settings.carriage_speed), 0.001), 0.0, 1.0)
	_needle.rotation.z = deg_to_rad(120.0 - 240.0 * fraction)
	_lay_chain(d)


## The sign's sounds (null when its "sound" setting is off).
func sound() -> SweepSound:
	return _sound


## Where the carriage is drawn across the sign (Godot x).
func carriage_x() -> float:
	return _px(_carriage_d())


## Where the motor is, at the park end (in Parts).
func motor_at() -> Vector3:
	return Vector3(_px(GEAR_D + 0.08), SCREW_Y - GEAR_R - GEAR_R / GEAR_RATIO, SCREW_Z)


## Where the carriage is drawn, as a distance in meters from the park end. Its travel is drawn a little short of the
## ends, so the carriage stays inside the frame's end caps; the column it acts on is at most two columns away there,
## behind the board.
func _carriage_d() -> float:
	var from_park := float(width) - carriage if _park_right() else carriage
	return CARRIAGE_END + from_park / float(width) * (float(blocks) - 2.0 * CARRIAGE_END)


## A Godot x for a distance from the park end into the sign.
func _px(d: float) -> float:
	return 0.5 - float(blocks) + d if _park_right() else 0.5 - d


## The drag chain: fixed at the far end, its lower run lying in the tray, a half turn, its upper run back to the
## carriage. Its length stays the same; the turn moves half as far as the carriage.
func _lay_chain(d_c: float) -> void:
	var d_a := float(blocks) - CHAIN_ANCHOR
	var travel := float(blocks) - 2.0 * CHAIN_ANCHOR
	var d_b := (d_a + d_c - travel) / 2.0
	var lower := d_a - d_b
	var bend := PI * CHAIN_R
	var upper := d_c - d_b
	var total := lower + bend + upper
	var way := 1.0 if _park_right() else -1.0
	for i in _chain.instance_count:
		var u := (i + 0.5) * CHAIN_LINK
		var d := d_c
		var y := CHAIN_Y + 2.0 * CHAIN_R
		var slope := Vector2(1, 0)                # the way along the chain, as (d, y)
		if u <= lower:
			d = d_a - u
			y = CHAIN_Y
			slope = Vector2(-1, 0)
		elif u <= lower + bend:
			var a := (u - lower) / CHAIN_R         # 0 at the bottom of the turn, PI at its top
			d = d_b - sin(a) * CHAIN_R
			y = CHAIN_Y + CHAIN_R - cos(a) * CHAIN_R
			slope = Vector2(-cos(a), sin(a))
		elif u <= total:
			d = d_b + (u - lower - bend)
		var basis := Basis(Vector3(0, 0, 1), atan2(slope.y, slope.x * way))
		_chain.set_instance_transform(i, Transform3D(basis, Vector3(_px(d), y, CHAIN_Z)))


## The frame: a band above and below the face, deep enough to hold the mechanism between them, open at the back (it is
## seen through a window behind it, or on poles), riveted, with a strap at each block's seam; a cap at each end hiding
## the track's ends; the two rails; and the tray the drag chain lies in.
func _build_frame() -> void:
	_frame = Node3D.new()
	_frame.name = "Frame"
	_parts.add_child(_frame)
	var dark := GameColors.color(FRAME_COLOR)
	var iron := GameColors.color(IRON_COLOR)
	var brass := GameColors.color(BRASS_COLOR)
	var band := (1.0 - FACE_HEIGHT) / 2.0
	var long := float(blocks)
	var mid_x := 0.5 - long / 2.0
	var depth := DEPTH - STRAP
	var mid_z := -0.5 + depth / 2.0
	var back := -0.5 + depth
	_frame.add_child(_box("Top", Vector3(long, band, depth), Vector3(mid_x, 1.0 - band / 2.0, mid_z), dark))
	_frame.add_child(_box("Bottom", Vector3(long, band, depth), Vector3(mid_x, band / 2.0, mid_z), dark))
	var cap := 0.04
	for end in 2:
		var x := 0.5 - cap / 2.0 if end == 0 else 0.5 - long + cap / 2.0
		_frame.add_child(_box("Cap%d" % end, Vector3(cap, FACE_HEIGHT, 0.21), Vector3(x, 0.5, -0.325), dark))
	for y in [band + 0.04, 1.0 - band - 0.04]:
		_frame.add_child(_box("Rail", Vector3(long, 0.025, 0.025), Vector3(mid_x, y, -0.27), iron))
	# A strap over each seam and at each end, on the back of both bands: what touches the wall.
	for i in blocks + 1:
		var x := clampf(0.5 - i, 0.5 - long + 0.03, 0.47)
		for y in [band / 2.0, 1.0 - band / 2.0]:
			_frame.add_child(_box("Strap", Vector3(0.06, band + 0.01, STRAP), Vector3(x, y, back + STRAP / 2.0), iron))
	# Rivets along the back of both bands, an eighth of a meter apart.
	var rivets := MultiMesh.new()
	rivets.transform_format = MultiMesh.TRANSFORM_3D
	var head := BoxMesh.new()
	head.size = Vector3(0.012, 0.012, 0.008)
	rivets.mesh = head
	var every := 8 * blocks
	rivets.instance_count = every * 2
	for i in every:
		for k in 2:
			var y := band / 2.0 if k == 0 else 1.0 - band / 2.0
			rivets.set_instance_transform(i * 2 + k, Transform3D(Basis(), Vector3(0.5 - (i + 0.5) / 8.0, y,
				back + STRAP - 0.004)))
	var rivet_node := MultiMeshInstance3D.new()
	rivet_node.name = "Rivets"
	rivet_node.multimesh = rivets
	rivet_node.material_override = _flat(brass)
	_frame.add_child(rivet_node)
	# The chain's tray: a floor and a lip, along the bottom behind the carriage.
	_frame.add_child(_box("Tray", Vector3(long - 0.02, 0.01, 0.06), Vector3(mid_x, 0.055, CHAIN_Z), iron))
	_frame.add_child(_box("Lip", Vector3(long - 0.02, 0.03, 0.008), Vector3(mid_x, 0.07, CHAIN_Z + 0.03), iron))


## The drive: a lead screw along the top that the carriage's nut rides, held in a bearing at each end, turned through
## a pair of gears by a finned motor at the park end; a speed gauge beside it; and the drag chain carrying the
## carriage's cable.
func _build_drive() -> void:
	var drive := Node3D.new()
	drive.name = "Drive"
	_parts.add_child(drive)
	var iron := GameColors.color(IRON_COLOR)
	var dark_iron := GameColors.color(DARK_IRON_COLOR)
	var brass := GameColors.color(BRASS_COLOR)
	var long := float(blocks)
	var mid_x := 0.5 - long / 2.0
	_screw = Node3D.new()
	_screw.name = "Screw"
	_screw.position = Vector3(mid_x, SCREW_Y, SCREW_Z)
	drive.add_child(_screw)
	var length := long - 0.02
	_screw.add_child(_cyl("Shaft", 0.012, length, 6, Vector3.ZERO, Vector3(0, 0, 90), iron))
	# Thread: a collar every 5 cm, tilted, so the screw is seen to turn.
	var thread := MultiMesh.new()
	thread.transform_format = MultiMesh.TRANSFORM_3D
	var collar := CylinderMesh.new()
	collar.top_radius = 0.02
	collar.bottom_radius = 0.02
	collar.height = 0.006
	collar.radial_segments = 6
	collar.rings = 1
	thread.mesh = collar
	thread.instance_count = int(length / 0.05)
	var tilt := Basis(Vector3(0, 1, 0), deg_to_rad(20)) * Basis(Vector3(0, 0, 1), PI / 2.0)
	for i in thread.instance_count:
		thread.set_instance_transform(i, Transform3D(tilt, Vector3(-length / 2.0 + (i + 0.5) * 0.05, 0, 0)))
	var thread_node := MultiMeshInstance3D.new()
	thread_node.name = "Thread"
	thread_node.multimesh = thread
	thread_node.material_override = _flat(iron)
	_screw.add_child(thread_node)
	var big := _gear(GEAR_R, 14, 0.015, brass)
	big.position = Vector3(_px(GEAR_D) - mid_x, 0, 0)
	_screw.add_child(big)
	for d in [0.012, long - 0.012]:
		drive.add_child(_box("Bearing", Vector3(0.024, 0.18, 0.08), Vector3(_px(d), SCREW_Y + 0.07, -0.16),
			dark_iron))
	# The motor below the big gear, its small gear on the same face.
	var motor_y := SCREW_Y - GEAR_R - GEAR_R / GEAR_RATIO
	_motor_shaft = Node3D.new()
	_motor_shaft.name = "MotorShaft"
	_motor_shaft.position = Vector3(_px(GEAR_D), motor_y, SCREW_Z)
	drive.add_child(_motor_shaft)
	_motor_shaft.add_child(_gear(GEAR_R / GEAR_RATIO, 7, 0.015, brass))
	var way := 1.0 if _park_right() else -1.0
	var body_d := GEAR_D + 0.08
	drive.add_child(_cyl("Motor", 0.04, 0.12, 8, Vector3(_px(body_d), motor_y, SCREW_Z), Vector3(0, 0, 90),
		dark_iron))
	for k in 4:
		drive.add_child(_cyl("Fin", 0.048, 0.008, 8, Vector3(_px(body_d - 0.045 + k * 0.03), motor_y, SCREW_Z),
			Vector3(0, 0, 90), iron))
	drive.add_child(_box("MotorFoot", Vector3(0.1, 0.03, 0.07), Vector3(_px(body_d), motor_y - 0.05, SCREW_Z),
		dark_iron))
	# The speed gauge, on a bracket at the motor's far end, facing the back.
	var gauge_at := Vector3(_px(body_d + 0.095), motor_y, -0.12)
	drive.add_child(_box("GaugeArm", Vector3(0.04, 0.02, 0.02), Vector3(_px(body_d + 0.07), motor_y, SCREW_Z),
		dark_iron))
	drive.add_child(_box("GaugePlate", Vector3(0.08, 0.08, 0.05), gauge_at + Vector3(0, 0, -0.02), dark_iron))
	drive.add_child(_cyl("GaugeRim", 0.036, 0.012, 10, gauge_at + Vector3(0, 0, 0.008), Vector3(90, 0, 0), brass))
	drive.add_child(_cyl("GaugeFace", 0.03, 0.006, 10, gauge_at + Vector3(0, 0, 0.013), Vector3(90, 0, 0),
		GameColors.color("cool gray 4")))
	_needle = Node3D.new()
	_needle.name = "Needle"
	_needle.position = gauge_at + Vector3(0, 0, 0.018)
	drive.add_child(_needle)
	_needle.add_child(_box("Hand", Vector3(0.004, 0.026, 0.003), Vector3(0, 0.011, 0), GameColors.color("warm gray 1")))
	# The drag chain.
	_chain = MultiMesh.new()
	_chain.transform_format = MultiMesh.TRANSFORM_3D
	var link := BoxMesh.new()
	link.size = Vector3(CHAIN_LINK * 0.85, 0.022, 0.03)
	_chain.mesh = link
	_chain.instance_count = int(ceil((long - 2.0 * CHAIN_ANCHOR + PI * CHAIN_R) / CHAIN_LINK))
	var chain_node := MultiMeshInstance3D.new()
	chain_node.name = "Chain"
	chain_node.multimesh = _chain
	chain_node.material_override = _flat(dark_iron)
	drive.add_child(chain_node)
	drive.add_child(_box("ChainAnchor", Vector3(0.04, 0.04, 0.05), Vector3(_px(long - CHAIN_ANCHOR + 0.01), CHAIN_Y,
		CHAIN_Z), iron))
	_drawn_d = NAN


## The carriage: an upright bar on the rails with rollers above and below each rail, a pin a row on its face side, a
## bank of solenoid coils on its back whose plungers kick when their pins fire, an arm up to the nut on the screw,
## and a bracket down to the drag chain.
func _build_carriage(tile: float) -> void:
	_carriage_node = Node3D.new()
	_carriage_node.name = "Carriage"
	_parts.add_child(_carriage_node)
	var steel := GameColors.color("cool gray 3")
	var iron := GameColors.color(IRON_COLOR)
	var dark_iron := GameColors.color(DARK_IRON_COLOR)
	var brass := GameColors.color(BRASS_COLOR)
	var copper := GameColors.color(COPPER_COLOR)
	var bar_w := 0.044
	_carriage_node.add_child(_box("Bar", Vector3(bar_w, FACE_HEIGHT, 0.05), Vector3(0, 0.5, -0.32), steel))
	_rollers = []
	for y in [(1.0 - FACE_HEIGHT) / 2.0 + 0.04, 1.0 - (1.0 - FACE_HEIGHT) / 2.0 - 0.04]:
		for side in [-1.0, 1.0]:
			var roller := _cyl("Roller", ROLLER_R, 0.012, 8, Vector3(0, y + side * (0.0125 + ROLLER_R), -0.27),
				Vector3(90, 0, 0), dark_iron)
			roller.add_child(_box("Spoke", Vector3(0.024, 0.004, 0.004), Vector3(0, 0.007, 0), brass))
			_carriage_node.add_child(roller)
			_rollers.append(roller)
	_plungers = []
	_carriage_node.add_child(_box("CoilPlate", Vector3(0.03, COIL_TOP - COIL_BOTTOM + 0.04, 0.04),
		Vector3(0, (COIL_TOP + COIL_BOTTOM) / 2.0, -0.275), iron))
	var pitch := (COIL_TOP - COIL_BOTTOM) / COILS
	for g in COILS:
		var y := COIL_TOP - (g + 0.5) * pitch
		_carriage_node.add_child(_cyl("Coil", 0.022, 0.05, 8, Vector3(0, y, -0.23), Vector3(90, 0, 0), copper))
		_carriage_node.add_child(_cyl("CoilEnd", 0.025, 0.006, 8, Vector3(0, y, -0.204), Vector3(90, 0, 0), iron))
		var plunger := _cyl("Plunger", 0.009, 0.03, 6, Vector3(0, y, PLUNGER_Z), Vector3(90, 0, 0), brass)
		_carriage_node.add_child(plunger)
		_plungers.append(plunger)
	# The arm up to the nut, and the nut around the screw.
	_carriage_node.add_child(_box("Arm", Vector3(0.03, 0.03, SCREW_Z + 0.295), Vector3(0, SCREW_Y,
		(SCREW_Z - 0.295) / 2.0), iron))
	_carriage_node.add_child(_box("Nut", Vector3(0.035, 0.05, 0.05), Vector3(0, SCREW_Y, SCREW_Z), brass))
	# The bracket down to the chain's end.
	var chain_top := CHAIN_Y + 2.0 * CHAIN_R
	_carriage_node.add_child(_box("Bracket", Vector3(0.03, 0.02, CHAIN_Z + 0.26), Vector3(0, chain_top,
		(CHAIN_Z - 0.26) / 2.0), iron))
	_pins = MultiMesh.new()
	_pins.transform_format = MultiMesh.TRANSFORM_3D
	var pin := BoxMesh.new()
	pin.size = Vector3(tile * 0.3, tile * 0.3, 0.06)
	_pins.mesh = pin
	_pins.instance_count = ppb
	var pins := MultiMeshInstance3D.new()
	pins.name = "Pins"
	pins.multimesh = _pins
	pins.material_override = _flat(GameColors.color("cool gray 4"))
	_carriage_node.add_child(pins)


## A gear turning about its own x axis: a disc and its teeth.
func _gear(radius: float, teeth: int, thick: float, color: Color) -> Node3D:
	var gear := Node3D.new()
	gear.name = "Gear"
	gear.add_child(_cyl("Disc", radius, thick, teeth, Vector3.ZERO, Vector3(0, 0, 90), color))
	var teeth_mm := MultiMesh.new()
	teeth_mm.transform_format = MultiMesh.TRANSFORM_3D
	var tooth := BoxMesh.new()
	tooth.size = Vector3(thick, radius * 0.3, TAU * radius / teeth * 0.5)
	teeth_mm.mesh = tooth
	teeth_mm.instance_count = teeth
	for i in teeth:
		var a := TAU * i / teeth
		teeth_mm.set_instance_transform(i, Transform3D(Basis(Vector3(1, 0, 0), a),
			Vector3(0, cos(a), sin(a)) * radius * 1.05))
	var node := MultiMeshInstance3D.new()
	node.name = "Teeth"
	node.multimesh = teeth_mm
	node.material_override = _flat(color)
	gear.add_child(node)
	gear.add_child(_box("Hub", Vector3(thick * 1.6, radius * 0.35, radius * 0.35), Vector3.ZERO,
		GameColors.color(DARK_IRON_COLOR)))
	return gear


## A low-poly cylinder (its axis up, then turned by degrees about x, y and z).
func _cyl(label: String, radius: float, height: float, sides: int, at: Vector3, degrees: Vector3,
		color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = at
	node.rotation_degrees = degrees
	node.material_override = _flat(color)
	return node


func _box(label: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = at
	node.material_override = _flat(color)
	return node


## A plain material of one color, one for each color and shared by every part and every sign (they are never changed
## after: a sign is built again instead), so a sign's hundred-odd parts use the few materials of its few colors.
static var _flats := {}


static func _flat(color: Color) -> StandardMaterial3D:
	if not _flats.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.8
		_flats[color] = m
	return _flats[color]


## A tile: a thin box, its front (-z) face marked 0 (color A), its back marked 1 (color B), its edges 0.5, in the red
## of its vertex color; the shader turns it a half turn about its upright axis to flip it.
static func _tile_mesh(size: Vector3) -> ArrayMesh:
	var h := size / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each side: its normal, two axes across it, and its mark.
	var sides := [
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0), 0.0],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), 1.0],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), 0.5],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.5],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.5],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.5],
	]
	for side in sides:
		var n: Vector3 = side[0]
		var u: Vector3 = side[1]
		var v: Vector3 = side[2]
		var corners := []
		for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			corners.append((n + u * k[0] + v * k[1]) * h)
		st.set_color(Color(side[3], 0, 0))
		st.set_normal(n)
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_color(Color(side[3], 0, 0))
			st.set_normal(n)
			st.add_vertex(corners[idx])
	return st.commit()
