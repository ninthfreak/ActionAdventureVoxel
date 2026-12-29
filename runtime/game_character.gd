@tool
class_name GameCharacter
extends Node3D

## A character in the game: a saved one built by its id from a game file (CharacterDef), or a person of an archetype
## rolled from a number (Archetype), through the same assembler the editor uses, and shown by a LowpolyRig under
## this node. The node's origin is at the figure's feet.
##
##   setup(game file, "farmer")        build a character (or set game_path and character_id, and add it to a tree)
##   setup_later(game file, "farmer") the same, worked out on another thread while the game goes on (about a fifth of a
##                                    second): `built` is sent when they are there, `waiting` is true till then.
##                                    setup_rolled_later, wear_later and wear_outfit_later are the same for theirs
##   setup_rolled(game file, "villager", 7)   build villager number 7: the same number is the same person, so the
##                                    game keeps the number, not the character (or set archetype_id and number)
##   set_expression("angry", "frown") eyelids and mouth; the clothes are not dressed again
##   prepare_faces(["blink"])         a face made ready, so that the first time waits for nothing
##   blinks = false                   no more blinking by itself (it does, every 2 to 6 seconds)
##   set_look(-1.0)                   the eyes turned that many of their rows toward the screen's left (+ its right)
##                                    beyond what the lids say; a portrait looks at the viewer with it (Portrait)
##   set_pose("mid_stride")           a pose from runtime/poses.gd (stops any animation); the cloth follows its bones
##   play("walk")                     an animation from runtime/animations.gd, blended in from the pose it has
##                                    (Godot's own AnimationTree plays it: animator.tree)
##   play_over("wave")                an animation on the upper body only, over the one that plays or a pose; or on one
##                                    arm: play_over("reload", "left arm"). play_over("recoil") kicks as a gun goes off
##   moment.connect(on_moment)        hears "foot_L" and "foot_R" as the feet come down, and the moments a clip names
##   prepare_clips(["walk", "run"])   while a level loads: clips made ready, so that nobody waits for one later
##   cycle_distance("run")            how far one cycle of a clip that travels carries this character, in meters:
##                                    play it at animator.speed = meters per second * length / that, and the foot on
##                                    the ground keeps pace with the node
##   wear_outfit("traveling")        other clothes for this character, here only: the game file is not changed
##   hold("short_sword", "R")          a held item in the right hand ("L" the left); the clothes are not dressed again
##   release("R")                      empty that hand
##   aim(true)                         aim what is held in both hands (a rifle) at what is straight ahead of where
##                                    the character stands; aim(false) carries it again
##   sit_on(spot)                     sit on an object's seat: the character is put under the spot's node (the
##                                    .glb's; ObjectGlb), so it moves with the object, facing the spot's way, in the
##                                    Sitting pose, its thighs on the seat whatever its size (ObjectShape.seat_point)
##   stand_at(spot)                   stand at an object's spot the same way, its feet on the spot, at rest
##
## A new face, something else in a hand or other clothes keep the rig's skeleton (LowpolyRig.build): what the game
## hangs on a bone (a BoneAttachment3D under rig.skeleton) stays on it, and the hair swings on. Another body or size
## makes a skeleton of its own, and what hung on the old one goes with it.
##
## The low-poly library (the bodies and heads) is read once and shared by every GameCharacter; so is a game file read
## from a file.

signal built
## A moment in a clip this character plays: "foot_L" or "foot_R" as a foot comes down (worked out for every clip), or one
## the clip has by name ("hit"). For a sound, dust, a shot (RigAnimator.moment).
signal moment(what: String, clip_name: String)

## The game file the character is in, a .chargame; "" = the starter game file (GameFile.create_default()). Its
## animation clips are the ones played (MotionClips.use; one game file to a game).
@export var game_path: String = ""
## The saved character's id in that game file.
@export var character_id: String = ""
## With no character_id: an archetype's id in that game file, and which of its people this is.
@export var archetype_id: String = ""
@export var number: int = 0
@export var pose: String = Poses.REST
## An animation to play from the start ("" = none: hold the pose). Cleared when it stops: stop(), set_pose, or the
## end of a clip that does not loop.
@export var animation: String = ""
## Blinks by itself: its eyes shut for a moment every few seconds, each character in its own time. Its expression (lids),
## `figure` and `built` know nothing of it. Eyes that are shut already stay shut.
@export var blinks := true: set = set_blinks
## The world's light falls on it, and the shadows of what stands about (LowpolyRig.world_light). Off, it is lit the same
## everywhere, as in the editor.
@export var world_light := true:
	set(on):
		world_light = on
		if rig != null:
			rig.world_light = on
const BLINK_EVERY := Vector2(2.0, 6.0)               ## seconds from one to the next, at random between these
const BLINK_SHUT := 0.12                             ## seconds the eyes stay shut
const SHUT := "blink"                                ## the eyelids that are shut (EyeLids)

var game_file: GameFile = null
## The character as built: a copy of the saved one (or the rolled one), so what the game changes here (wear_outfit)
## stays here.
var definition: CharacterDef = null
## Whether an item held in both hands is aimed (aim).
var aiming := false
var lids: String = EyeLids.DEFAULT
var mouth: String = Mouths.DEFAULT
## Where the eyes look beyond what the lids say (CharacterRequest.look).
var look := 0.0
## Whether the game set the expression (set_expression): setup then keeps it, rather than the definition's.
var _expression_set := false
## The figure as it is now. After a change of face it is made again when it is asked for (LowpolyRig.figure).
var figure: LowpolyFigure:
	get:
		return rig.figure if rig != null else null
var rig: LowpolyRig = null
var animator: RigAnimator = null
## Godot's Timer, which waits for the next blink, then for its end: no script runs in between.
var _blinker: Timer = null
var _shut := false                                   # in the middle of a blink
## its own numbers: a game that seeds Godot's randf gets the same ones with characters about or without
static var _chance := RandomNumberGenerator.new()

## Being worked out on another thread (setup_later, wear_later): `built` is sent when it is there.
var waiting: bool:
	get:
		return _job != null
var _job: FigureBuilder.Job = null
var _somebody_else := false                          # _job is another person than the one shown
var _seat: Node3D = null                             # sat down on it before there was a figure to seat

var _dressed: Array = []
## The faces made so far for this dressing, each a small mesh: "lids|mouth|look|flat" -> ArrayMesh. A face shown again is
## Godot swapping one mesh for another. For the face as LowpolyAssembler.face_key says (_faces_of).
var _faces: Dictionary = {}
var _faces_of: Array = []
const FACES_KEPT := 64
## The hands' meshes made so far for this dressing: which are closed, flat or smooth -> ArrayMesh.
var _hands: Dictionary = {}
var _hands_of: Array = []
var _shown_held: Array = [[], [], false]             # what the figure shown holds, carries, aims (_shown_request)
var _prepare: Array = []                             # prepare_holds, asked before there was a figure
## cycle_distance's answers for the dressing they were worked out on (_dressed: the legs, the scale)
var _distances: Dictionary = {}
var _distances_of: Array = []

static var _library: LowpolyLibrary = null
static var _game_files: Dictionary = {}


## The bodies and heads, read once for every character.
static func library() -> LowpolyLibrary:
	if _library == null:
		var lib := LowpolyLibrary.new()
		if not lib.load_all():
			push_error("low-poly library: %s" % ", ".join(lib.errors))
			return null
		_library = lib
	return _library


## A game file by its file, read once ("" = the starter game file). Null if the file cannot be read.
static func load_game(path: String) -> GameFile:
	if not _game_files.has(path):
		var w := GameFile.create_default() if path.is_empty() else GameFile.load_from(path)
		if w == null:
			push_error("cannot read the game file %s" % path)
			return null
		_game_files[path] = w
	return _game_files[path]


func _ready() -> void:
	if definition == null and not character_id.is_empty():
		setup(load_game(game_path), character_id)
	elif definition == null and not archetype_id.is_empty():
		setup_rolled(load_game(game_path), archetype_id, number)


## Build a saved character. Returns false, and builds nothing, if the game file or the character is missing or its
## body or head is not in the library.
func setup(p_game_file: GameFile, p_character_id: String) -> bool:
	return _be_saved(p_game_file, p_character_id) and _dress()


## Build a person of an archetype: the one of this number, the same each time (GameFile.roll). Returns false, and
## builds nothing, if the game file or the archetype is missing.
func setup_rolled(p_game_file: GameFile, p_archetype_id: String, p_number: int) -> bool:
	return _be_rolled(p_game_file, p_archetype_id, p_number) and _dress()


## setup, without the wait: the figure is worked out on another thread (FigureBuilder) and is there a few frames later,
## when `built` is sent; until then this node shows whoever it showed before, or nobody. What the game asks of it
## meanwhile (play, set_pose, sit_on, set_expression, hold) it does once it is there. Returns false as setup does. The
## first of all waits for the library: call GameCharacter.library() while a level loads.
func setup_later(p_game_file: GameFile, p_character_id: String) -> bool:
	return _be_saved(p_game_file, p_character_id) and _dress_later(true)


## setup_rolled, without the wait (setup_later).
func setup_rolled_later(p_game_file: GameFile, p_archetype_id: String, p_number: int) -> bool:
	return _be_rolled(p_game_file, p_archetype_id, p_number) and _dress_later(true)


func _be_saved(p_game_file: GameFile, p_character_id: String) -> bool:
	var who := p_game_file.character(p_character_id) if p_game_file != null else null
	if who == null:                                  # nothing changed: the clips and the figure stay as they were
		push_error("no character '%s' in the game file" % p_character_id)
		return false
	_be(p_game_file, who.duplicate_as(who.id, who.name))
	character_id = p_character_id
	archetype_id = ""
	return true


func _be_rolled(p_game_file: GameFile, p_archetype_id: String, p_number: int) -> bool:
	var who := p_game_file.roll(p_archetype_id, p_number) if p_game_file != null else null
	if who == null:
		push_error("no archetype '%s' in the game file" % p_archetype_id)
		return false
	_be(p_game_file, who)
	character_id = ""
	archetype_id = p_archetype_id
	number = p_number
	return true


func _be(p_game_file: GameFile, who: CharacterDef) -> void:
	game_file = p_game_file
	MotionClips.use(game_file)                       # its animation clips are the ones played
	definition = who
	_take_expression()


## The definition's eyelids and mouth, unless the game set its own (set_expression, before setup too).
func _take_expression() -> void:
	if not _expression_set:
		lids = definition.lids
		mouth = definition.mouth


## Eyelids (EyeLids) and mouth (Mouths). Only the face's own mesh changes: made the first time this character has this
## face (prepare_faces does it ahead), swapped after that. Kept when the character is set up again (reload).
func set_expression(p_lids: String, p_mouth: String = "") -> void:
	_expression_set = true
	lids = p_lids
	if not p_mouth.is_empty():
		mouth = p_mouth
	_show_face()


## Faces made ahead, so that a blink never waits for one: each of these eyelids with each of these mouths (none given:
## the mouth it has now). After setup, and again after other clothes.
func prepare_faces(some_lids: Array, some_mouths: Array = []) -> void:
	if not _can_change():
		return
	for m: String in (some_mouths if not some_mouths.is_empty() else [mouth]):
		for l: String in some_lids:
			_face(l, m, look)


## Whether there is a figure to change, and it is this person's: with another on the way, that one will have the change.
func _can_change() -> bool:
	return not _dressed.is_empty() and rig != null and rig.body_figure() != null and not (waiting and _somebody_else)


func _show_face() -> void:
	if not _can_change():
		return
	rig.show_face(_face_now(), func() -> LowpolyFigure:
		return LowpolyAssembler.face_on(library(), _dressed, _shown_request()))
	built.emit()


## The face to show: the expression, or in the middle of a blink the same mouth under shut eyes (where they look does
## not show then).
func _face_now() -> ArrayMesh:
	return _face(SHUT, mouth, 0.0) if _shut else _face(lids, mouth, look)


func set_blinks(on: bool) -> void:
	blinks = on
	if _blinker != null:
		_blinker.paused = not on
		if _shut and not on:
			_blink()


## The timer ran out: shut the eyes, or open them again and wait for the next time.
func _blink() -> void:
	_shut = not _shut and lids != SHUT and rig.face_instance != null and _can_change()
	if rig.face_instance != null and _can_change():
		rig.show_face(_face_now())
	_wait()


func _wait() -> void:
	_blinker.wait_time = BLINK_SHUT if _shut else _chance.randf_range(BLINK_EVERY.x, BLINK_EVERY.y)
	if _blinker.is_inside_tree():                    # else it starts when it comes into one (autostart)
		_blinker.start()


func _face(p_lids: String, p_mouth: String, p_look: float) -> ArrayMesh:
	var key := _face_name(p_lids, p_mouth, p_look)
	if not _faces.has(key):
		var request := _request()
		request.lids = p_lids
		request.mouth = p_mouth
		request.look = p_look
		if _faces.size() >= FACES_KEPT:              # eyes turned a little further every time
			_faces.clear()
		_faces[key] = rig.face_mesh(LowpolyAssembler.face_alone(library(), _dressed, request))
	return _faces[key]


func _face_name(p_lids: String, p_mouth: String, p_look: float) -> String:
	return "%s|%s|%s|%s" % [p_lids, p_mouth, p_look, rig.flat_shading]


## The eyes turned `rows` of the eye's rows toward the screen's right (negative: its left) beyond what the lids say;
## 0 puts them back. Only the face's own mesh changes, as for set_expression.
func set_look(rows: float) -> void:
	look = rows
	_show_face()


func set_pose(p_pose: String) -> void:
	pose = p_pose
	animation = ""
	if animator != null:
		animator.stop()
	if rig != null and rig.body_figure() != null:
		rig.apply_pose(pose)


## Sit on a seat of an object (a spot's node in its .glb): put under it, facing its way, in the Sitting pose, with
## its seat (ObjectShape.seat_point) on the spot. The game takes it off by putting it somewhere else.
func sit_on(spot: Node3D) -> void:
	_put_under(spot)
	set_pose(Poses.SITTING)
	_seat = spot if rig == null or rig.body_figure() == null else null
	transform = Transform3D(Basis.IDENTITY, -ObjectShape.seat_point(rig.body_figure() if rig != null else null))


## Stand at a spot of an object: put under it, facing its way, its feet on it, at rest.
func stand_at(spot: Node3D) -> void:
	_put_under(spot)
	set_pose(Poses.REST)
	transform = Transform3D.IDENTITY


func _put_under(spot: Node3D) -> void:
	if get_parent() == spot:
		return
	if get_parent() != null:
		reparent(spot, false)
	else:
		spot.add_child(self)


## Work clips out ahead (ClipBaker): the first character to play a clip waits about 30 ms for it (a container's
## processor), the others about 2. While a level loads, once the game file is open: prepare_clips(["walk", "run"]), or
## every clip with no list, about a second for a new game's 28.
static func prepare_clips(ids: Array = []) -> void:
	ClipBaker.prepare(ids if not ids.is_empty() else Animations.all_names() + [Animations.RECOIL])


## Play an animation (Animations), blending in from the pose the figure has over `crossfade` seconds.
func play(clip_name: String, crossfade: float = 0.2) -> void:
	animation = clip_name
	if animator != null:
		animator.play(clip_name, crossfade)


## Play an animation on some of the body only, over whatever it is doing (a walk, a pose, sitting), blending in and out:
## `moves` is RigAnimator.UPPER (the usual), LEFT_ARM or RIGHT_ARM. It ends by itself (animator.over_finished); one that
## loops goes on until stop_over. What is held in both hands stays in its main hand, and an arm the animation moves lets
## go of it meanwhile. False if there is no such animation, or this character is not there yet (setup_later).
func play_over(clip_name: String, moves: String = "", crossfade: float = 0.15) -> bool:
	return animator != null and animator.play_over(clip_name, moves, crossfade)


## End it before its time.
func stop_over(crossfade: float = 0.15) -> void:
	if animator != null:
		animator.stop_over(crossfade)


## How far one cycle of a clip that travels (walk, run) carries this character, in meters; 0 for a clip that does not
## travel. Its own legs set it (Animations.cycle_distance): a short body's is shorter. Worked out once per figure.
func cycle_distance(clip_name: String) -> float:
	var f: LowpolyFigure = rig.body_figure() if rig != null else null
	if f == null:
		return 0.0
	if not is_same(_dressed, _distances_of):          # a new face keeps the legs: worked out again only when dressed
		_distances = {}
		_distances_of = _dressed
	if not _distances.has(clip_name):
		_distances[clip_name] = Animations.cycle_distance(clip_name, f) * f.scale   # the rig draws it f.scale big
	return float(_distances[clip_name])


## Which way a cycle carries it: Vector2(to its left, forward), meters. A keyed clip goes straight ahead; a clip
## from a motion file may be a sidestep (Animations.cycle_travel).
func cycle_travel(clip_name: String) -> Vector2:
	var f: LowpolyFigure = rig.body_figure() if rig != null else null
	if f == null:
		return Vector2.ZERO
	var v := Animations.cycle_travel(clip_name, f)
	return Vector2(v[0], v[1]) * f.scale


## Stop the animation; the figure keeps the pose it has.
func stop() -> void:
	animation = ""
	if animator != null:
		animator.stop()


## A held item in a hand ("R" the right, "L" the left), in a palette ("" = its first), for this character here.
## Whatever that hand held is put down; an item with a second grip is held in both hands, so whatever the other hand
## held is put down too, as is an item held in both hands when one of them takes something else. Returns false, and
## changes nothing, if the game file has no such held item. The body is not built again: it takes a few thousandths of a
## second, but for an item with a second grip that this body has never held, about 0.2 s once (hold_later, prepare_holds).
func hold(item_id: String, side: String = RegionMap.SIDE_RIGHT, palette: String = "") -> bool:
	if not _take(item_id, side, palette):
		return false
	_held_changed()
	return true


## hold, without ever a wait: where the hold has to be worked out first, that is done on another thread (FigureBuilder)
## and the item is there a moment later, when `built` is sent.
func hold_later(item_id: String, side: String = RegionMap.SIDE_RIGHT, palette: String = "") -> bool:
	if not _take(item_id, side, palette):
		return false
	_change_later()
	return true


func _take(item_id: String, side: String, palette: String) -> bool:
	var it := game_file.item(item_id) if game_file != null else null
	if definition == null or it == null or not it.is_held() or not (side in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT]):
		push_error("no held item '%s' to hold in the %s hand" % [item_id, side])
		return false
	var other := HeldItemShape.other_side(side)
	if HeldItemShape.two_handed(it) or HeldItemShape.two_handed(game_file.item(held_in(other))):
		_put(other, "", "")
	_put(side, item_id, palette)
	return true


## Aim what this character holds in both hands, or carry it again (false): HeldItemShape.aimed. The figure turns
## its hips sideways and its head back, so that the item points straight ahead of where the node faces (-y in the
## figure's axes), level; the arms hold it through every pose, as they carry it. The first aim with an item on a body
## takes a moment (about a second) and is kept: prepare_holds does it ahead, aim_later without a wait. Holding nothing
## in both hands it does nothing but remember it, for the next item held so. Returns whether an item is aimed now.
func aim(on: bool = true) -> bool:
	if aiming != on:
		aiming = on
		_held_changed()
	return is_aiming()


## aim, without ever a wait (hold_later): the first aim with an item on a body is there about a second later, unless
## prepare_holds did it ahead; every other at once.
func aim_later(on: bool = true) -> void:
	if aiming != on:
		aiming = on
		_change_later()


## Work out ahead, on another thread, how this body holds these items (ids; none given: what it holds now) in both hands,
## carried and aimed, so that hold and aim are at once from then on. When somebody is given a rifle, say. An item held in
## one hand needs none of it.
func prepare_holds(item_ids: Array = [], side: String = RegionMap.SIDE_RIGHT) -> void:
	if not _can_change():
		_prepare = [item_ids, side]                  # once there is a figure
		return
	var wanted: Array = []                           # [item, side]
	for id: String in item_ids:
		wanted.append([game_file.item(id), side])
	if item_ids.is_empty():
		for s in [RegionMap.SIDE_RIGHT, RegionMap.SIDE_LEFT]:
			wanted.append([game_file.item(held_in(s)), s])
	var job := FigureBuilder.Job.new()
	for w in wanted:
		if w[0] != null and HeldItemShape.two_handed(w[0]):
			job.holds.append_array([[w[0], w[1], false], [w[0], w[1], true]])
	if job.holds.is_empty():
		return
	job.who = self
	job.dressed = _dressed
	FigureBuilder.add(job)


## Whether an item held in both hands is aimed now.
func is_aiming() -> bool:
	if not aiming or definition == null or game_file == null:
		return false
	for side in [RegionMap.SIDE_RIGHT, RegionMap.SIDE_LEFT]:
		if HeldItemShape.two_handed(game_file.item(held_in(side))):
			return true
	return false


## Empty a hand ("R" or "L").
func release(side: String = RegionMap.SIDE_RIGHT) -> void:
	if definition != null:
		_put(side, "", "")
		_held_changed()


## What a hand holds: the item's id, or "".
func held_in(side: String) -> String:
	if definition == null:
		return ""
	return definition.left_hand_id if side == RegionMap.SIDE_LEFT else definition.right_hand_id


## Something else in the hands or on the belt, or aimed: only the hands' small mesh and the items' own nodes change.
func _held_changed() -> void:
	if definition == null or not _can_change():
		return
	if waiting and not _job.holds.is_empty():        # hold_later's: what it was for is here
		_job = null
	var request := _request()
	_shown_held = [request.held, request.carried, request.aiming]
	var held := LowpolyAssembler.held_alone(_dressed, request)
	for warning in held.warnings:
		push_warning("%s: %s" % [definition.id, warning])
	if not is_same(_hands_of, _dressed):
		_hands = {}
		_hands_of = _dressed
	var key := _hands_name(held)
	if not _hands.has(key):
		_hands[key] = rig.hands_mesh(held)
	rig.show_held(held, _hands[key], func() -> LowpolyFigure:
		return LowpolyAssembler.face_on(library(), _dressed, _shown_request()))
	built.emit()


func _hands_name(of: LowpolyFigure) -> String:
	return "%s|%s|%s" % [of.fists.has(RegionMap.SIDE_LEFT), of.fists.has(RegionMap.SIDE_RIGHT), rig.flat_shading]


func _change_later() -> void:
	if definition == null or not _can_change() or (waiting and _job.holds.is_empty()):
		return                                       # whoever is on the way will have it
	var job := FigureBuilder.Job.new()
	for side in [RegionMap.SIDE_RIGHT, RegionMap.SIDE_LEFT]:
		var it := game_file.item(held_in(side))
		if it != null and HeldItemShape.two_handed(it) and not HeldItemShape.is_solved(_dressed[0], it, side, aiming):
			job.holds.append([it, side, aiming])
	if job.holds.is_empty():
		_held_changed()
		return
	job.who = self
	job.dressed = _dressed
	_job = job
	_somebody_else = false
	FigureBuilder.add(job)


## How something is held is worked out (FigureBuilder). What the hands hold may have changed again meanwhile.
func take_holds(job: FigureBuilder.Job) -> void:
	if _job == job:
		_job = null
		_change_later()
	elif waiting and not _job.holds.is_empty() and _job.holds.all(func(h: Array) -> bool:
			return HeldItemShape.is_solved(_dressed[0], h[0], h[1], h[2])):
		_held_changed()                              # prepare_holds came to it first


func _put(side: String, item_id: String, palette: String) -> void:
	if side == RegionMap.SIDE_LEFT:
		definition.left_hand_id = item_id
		definition.left_hand_palette = palette
	else:
		definition.right_hand_id = item_id
		definition.right_hand_palette = palette


## Hang a held item at a carry spot ("hip_L", "hip_R" or "back": HeldItemShape.SPOTS), in a palette ("" = its first),
## for this character here. Whatever hung there is taken off. Returns false, and changes nothing, if the game file has
## no such held item.
func carry(item_id: String, spot: String, palette: String = "") -> bool:
	var it := game_file.item(item_id) if game_file != null else null
	if definition == null or it == null or not it.is_held() or not (spot in HeldItemShape.SPOTS):
		push_error("no held item '%s' to carry at '%s'" % [item_id, spot])
		return false
	_set_spot(spot, item_id, palette)
	return true


## Take off whatever hangs at a carry spot.
func uncarry(spot: String) -> void:
	if definition != null and spot in HeldItemShape.SPOTS:
		_set_spot(spot, "", "")


## What hangs at a carry spot: the item's id, or "".
func carried_at(spot: String) -> String:
	if definition == null:
		return ""
	for s in CharacterDef.CARRIED:
		if String(s[2]) == spot:
			return String(definition.get(s[0]))
	return ""


func _set_spot(spot: String, item_id: String, palette: String) -> void:
	for s in CharacterDef.CARRIED:
		if String(s[2]) == spot:
			definition.set(s[0], item_id)
			definition.set(s[1], palette)
	_held_changed()


## Other clothes, for this character here: Array of {"item": id, "palette": name}.
func wear(worn: Array) -> bool:
	if definition == null:
		return false
	definition.worn = worn.duplicate(true)
	return _dress()


func wear_outfit(outfit_name: String) -> bool:
	if game_file == null or not game_file.outfit_names().has(outfit_name):
		push_error("no outfit '%s' in the game file" % outfit_name)
		return false
	return wear(game_file.outfit(outfit_name))


## Other clothes without the wait (setup_later): the ones it has stay on until the new ones are there.
func wear_later(worn: Array) -> bool:
	if definition == null:
		return false
	definition.worn = worn.duplicate(true)
	return _dress_later(waiting and _somebody_else)


func wear_outfit_later(outfit_name: String) -> bool:
	if game_file == null or not game_file.outfit_names().has(outfit_name):
		push_error("no outfit '%s' in the game file" % outfit_name)
		return false
	return wear_later(game_file.outfit(outfit_name))


## Build again from the saved character, or the archetype and the number, as the game file has it now (after the
## game file was changed).
func reload() -> bool:
	if character_id.is_empty() and not archetype_id.is_empty():
		return setup_rolled(game_file, archetype_id, number)
	return setup(game_file, character_id)


func _request() -> CharacterRequest:
	var request := definition.make_request(game_file)
	request.lids = lids
	request.mouth = mouth
	request.look = look
	request.aiming = aiming
	return request


## The request for the figure as it is shown: what is held may still be on its way (hold_later).
func _shown_request() -> CharacterRequest:
	var request := _request()
	request.held = _shown_held[0]
	request.carried = _shown_held[1]
	request.aiming = _shown_held[2]
	return request


func _dress() -> bool:
	var lib := library()
	if lib == null:
		return false
	_job = null                                      # whatever was on the way is not wanted now
	var request := _request()
	_dressed = LowpolyAssembler.dress(lib, request)
	if _dressed.is_empty():
		push_error("%s: no low-poly body '%s' or head '%s'" % [definition.id, request.body_id, request.head_shape])
		return false
	return _show(request)


func _dress_later(somebody_else: bool) -> bool:
	if library() == null:                            # read here, once: the other threads only look at it
		return false
	_make_rig()                                      # its animator is there to be asked, and listened to
	_job = FigureBuilder.Job.new()
	_job.who = self
	_somebody_else = somebody_else
	FigureBuilder.add(_job)
	return true


## Whether a figure being built is still the one wanted (FigureBuilder).
func is_waiting_for(job: FigureBuilder.Job) -> bool:
	return _job == job or (not job.holds.is_empty() and is_same(job.dressed, _dressed))      # prepare_holds: this body yet


## The figure is there (FigureBuilder). If the game changed something about the character meanwhile it is worked out once
## more, all but its dressing where only what it holds changed; another face is only shown.
func take_built(job: FigureBuilder.Job) -> void:
	if job.dressed.is_empty():
		_job = null
		push_error("%s: no low-poly body '%s' or head '%s'" % [definition.id, job.request.body_id, job.request.head_shape])
		return
	var changed := CharacterRequest.differences(job.request, _request())
	if changed.any(func(n: String) -> bool: return not n in ["lids", "mouth", "look"]):
		if not changed.all(func(n: String) -> bool: return n in ["lids", "mouth", "look", "held", "carried", "aiming"]):
			job.dressed = []
		FigureBuilder.add(job)
		return
	_job = null
	_dressed = job.dressed
	var now := [lids, mouth, look]
	lids = job.request.lids
	mouth = job.request.mouth
	look = job.request.look
	if changed.is_empty():
		_show(job.request, job)
		return
	set_block_signals(true)                          # `built` once, with the face it has now
	_show(job.request, job)
	set_block_signals(false)
	lids = now[0]
	mouth = now[1]
	look = now[2]
	_show_face()


func _make_rig() -> void:
	if rig != null:
		return
	rig = LowpolyRig.new()
	rig.name = "Figure"
	rig.world_light = world_light
	add_child(rig)
	animator = RigAnimator.make(rig)
	add_child(animator)
	animator.finished.connect(_on_finished)
	animator.moment.connect(moment.emit)
	_blinker = Timer.new()
	_blinker.name = "Blink"
	_blinker.one_shot = true
	_blinker.autostart = true
	_blinker.paused = not blinks
	_blinker.timeout.connect(_blink)
	_wait()
	add_child(_blinker)


func _show(request: CharacterRequest, job: FigureBuilder.Job = null) -> bool:
	var made := job.figure if job != null else LowpolyAssembler.face_on(library(), _dressed, request)
	for warning in made.warnings:
		push_warning("%s: %s" % [definition.id, warning])
	_make_rig()
	_shown_held = [request.held, request.carried, request.aiming]
	var face_of := [_dressed, LowpolyAssembler.face_key(request)]
	if _faces_of.is_empty() or not is_same(face_of[0], _faces_of[0]) or face_of[1] != _faces_of[1]:
		_faces = {}
		_faces_of = face_of
	var playing := animator.playing
	# built again in the pose it had (stopped, or at a clip's end, it keeps it), the first time in its named pose
	rig.build(made, null if rig.body_figure() != null else Poses.get_pose(pose),
		job.meshes if job != null else {})
	if rig.face_instance != null:                    # this face too is kept: a blink comes back to it
		_faces[_face_name(lids, mouth, look)] = rig.face_instance.mesh
	_hands = {_hands_name(made): rig.hands_instance.mesh} if rig.hands_instance != null else {}
	_hands_of = _dressed
	if _shut:                                        # built in the middle of a blink: its eyes are open again
		_shut = false
		_wait()
	if not playing and not animation.is_empty():
		animator.play(animation, 0.0)
	if is_instance_valid(_seat) and get_parent() == _seat and pose == Poses.SITTING:      # it still sits there
		transform = Transform3D(Basis.IDENTITY, -ObjectShape.seat_point(rig.body_figure()))
	_seat = null
	if not _prepare.is_empty():
		var ahead := _prepare
		_prepare = []
		prepare_holds.callv(ahead)
	built.emit()
	return true


func _on_finished(clip_name: String) -> void:
	if clip_name == animation:
		animation = ""                                # it holds its last pose, and is not played again
