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
##                                    game keeps the number, not the character (or set archetype_id and number).
##                                    What the game knows of them goes last: {"job": "miner", "city": "frostport"}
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
##   put_on("cloak", "rust")          one more thing worn, in a palette; take_off("cloak") takes it off again; both here
##                                    only. The rest stays on, and what it is doing goes on. put_on_later and
##                                    take_off_later do it without a wait
##   set_mask("gas"), set_glasses("round")   a mask or glasses put on, or "none"
##   hold("short_sword", "R")          a held item in the right hand ("L" the left); the clothes are not dressed again
##   release("R")                      empty that hand
##   hold_later, aim_later, shoulder_later   without a wait: `held` is sent when it is in the hands
##   set_lit(false, "R")              put out the light that hand holds (a torch, a lamp: LightSettings), or light it
##                                    again (true); by itself it is lit in a hand, and out on a hip or the back ("hip_L")
##   light_shadows = true             the light it holds casts shadows (it does not by itself: they cost the most)
##   aim(true)                         aim what is held in both hands (a rifle) at what is straight ahead of where
##                                    the character stands; aim(false) carries it again
##   set_seated_hold("upright")       how it holds what is held in both hands when it sits: "lap" (by itself), "chest" or
##                                    "upright" (standing on the floor, in one hand)
##   An item held in both hands follows what the character does by itself: low across the thighs, on the lap when it sits,
##   across the chest in a clip that carries things high (sneaking; the Animations tab), where nothing is over a shoulder
##   sit_on(spot)                     sit on an object's seat: the character is put under the spot's node (the
##                                    .glb's; ObjectGlb), so it moves with the object, facing the spot's way, in the
##                                    Sitting pose, its thighs on the seat whatever its size (ObjectShape.seat_point)
##   lie_on(spot)                     lie on an object's lie spot, a bed's, the same way: on its back, its head on the spot, its
##                                    feet the way the spot faces, whatever its size (ObjectShape.lying). Asleep: lids = "blink"
##   stand_at(spot)                   stand at an object's spot the same way, its feet on the spot, at rest
##   To man a gun, or anything with grips at its spot: MountedGun.take(character, "Gunner")
##
## A new face, something else in a hand or other clothes keep the rig's skeleton (LowpolyRig.build): what the game
## hangs on a bone (a BoneAttachment3D under rig.skeleton) stays on it, and the hair swings on. Another body or size
## makes a skeleton of its own, and what hung on the old one goes with it.
##
## The low-poly library (the bodies and heads) is read once and shared by every GameCharacter; so is a game file read
## from a file.

## A figure is there: built, dressed, or with a mask or glasses on or off, at once or by a _later call. Not for a new face,
## nor for something in a hand. What a handler does to this character at once (hold, put_on) is not told of again.
signal built
## What was asked for with hold_later, aim_later, shoulder_later or set_seated_hold is in the hands.
signal held
## Its hands are on an object's grips (lay_hands).
signal hands_on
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
## What the game knows of that person: {"job": "miner", "city": "frostport"} (PersonRoll). What is left out is rolled.
@export var facts: Dictionary = {}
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
## The light of what it holds casts shadows, of all but itself (LowpolyRig.light_shadows). Off by itself: a light all around
## with shadows draws what is near it again, six times, whenever something moves there.
@export var light_shadows := false:
	set(on):
		light_shadows = on
		if rig != null:
			rig.light_shadows = on
const BLINK_EVERY := Vector2(2.0, 6.0)               ## seconds from one to the next, at random between these
const BLINK_SHUT := 0.12                             ## seconds the eyes stay shut
const SHUT := "blink"                                ## the eyelids that are shut (EyeLids)

var game_file: GameFile = null
## The character as built: a copy of the saved one (or the rolled one), so what the game changes here (wear_outfit)
## stays here.
var definition: CharacterDef = null
## Whether an item held in both hands is aimed (aim).
var aiming := false
## The hands ("R", "L") whose item is carried over the shoulder (shoulder).
var shouldering: Array[String] = []
## How it holds what is held in both hands when it sits (set_seated_hold): one of HeldItemShape.SEATED_HOLDS.
var seated_hold: String = HeldItemShape.LAP
## The clip whose end it stands in, or was stopped in; "" while one plays or it is in a pose.
var _ended_in := ""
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
var _open: ArrayMesh = null                          # the face it came from
## its own numbers: a game that seeds Godot's randf gets the same ones with characters about or without
static var _chance := RandomNumberGenerator.new()

## Being worked out on another thread (setup_later, wear_later): `built` is sent when it is there.
var waiting: bool:
	get:
		return _job != null
var _job: FigureBuilder.Job = null
var _somebody_else := false                          # _job is another person than the one shown
var _seat: Node3D = null                             # the spot it was sat on, and where that put it
var _seat_says: Dictionary = {}                      # and what the object's .json says of it
var _seat_at := Transform3D.IDENTITY
var _bed: Node3D = null                              # the spot it was laid on, and where that put it
var _bed_at := Transform3D.IDENTITY
var _held_later := false                             # `held` is to be sent
var _telling: Array[StringName] = []                 # signals being sent (_tell)
var _warned := {}                                  # what its figures have warned of already (_warn)

var _dressed: Array = []
## The faces made so far for this dressing, each a small mesh: "lids|mouth|look|flat" -> ArrayMesh. A face shown again is
## Godot swapping one mesh for another. For the face as LowpolyAssembler.face_key says (_faces_of).
var _faces: Dictionary = {}
var _faces_of: Array = []
const FACES_KEPT := 64
## The hands' meshes made so far for this dressing: which are closed, flat or smooth -> ArrayMesh.
var _hands: Dictionary = {}
var _hands_of: Array = []
var _shown_held: Array = [[], [], false, HeldItemShape.STANDING, HeldItemShape.LAP]             # what the figure shown holds, carries, aims (_shown_request)
var gripping := false                                # its hands are on an object (lay_hands)
var _grip_job: FigureBuilder.Job = null
var _laid: Array = []                                # what lay_hands was last told: said again, nothing is done
var _prepare: Array = []                             # prepare_holds' calls, asked before there was a figure
## Animations.cycle_travel's answers for the dressing they were worked out on (_dressed: the legs)
var _travels: Dictionary = {}
var _travels_of: Array = []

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
		setup_rolled(load_game(game_path), archetype_id, number, facts)


## Build a saved character. Returns false, and builds nothing, if the game file or the character is missing or its
## body or head is not in the library.
func setup(p_game_file: GameFile, p_character_id: String) -> bool:
	return _be_saved(p_game_file, p_character_id) and _dress()


## Build a person of an archetype: the one of this number, the same each time (GameFile.roll). Returns false, and
## builds nothing, if the game file or the archetype is missing.
func setup_rolled(p_game_file: GameFile, p_archetype_id: String, p_number: int, p_facts: Dictionary = {}) -> bool:
	return _be_rolled(p_game_file, p_archetype_id, p_number, p_facts) and _dress()


## setup, without the wait: the figure is worked out on another thread (FigureBuilder) and is there a few frames later,
## when `built` is sent; until then this node shows whoever it showed before, or nobody. What the game asks of it
## meanwhile (play, set_pose, sit_on, set_expression, hold) it does once it is there. Returns false as setup does. The
## first of all waits for the library: call GameCharacter.library() while a level loads.
func setup_later(p_game_file: GameFile, p_character_id: String) -> bool:
	return _be_saved(p_game_file, p_character_id) and _dress_later(true)


## setup_rolled, without the wait (setup_later).
func setup_rolled_later(p_game_file: GameFile, p_archetype_id: String, p_number: int, p_facts: Dictionary = {}) -> bool:
	return _be_rolled(p_game_file, p_archetype_id, p_number, p_facts) and _dress_later(true)


func _be_saved(p_game_file: GameFile, p_character_id: String) -> bool:
	var who := p_game_file.character(p_character_id) if p_game_file != null else null
	if who == null:                                  # nothing changed: the clips and the figure stay as they were
		push_error("no character '%s' in the game file" % p_character_id)
		return false
	_be(p_game_file, who.duplicate_as(who.id, who.name))
	character_id = p_character_id
	archetype_id = ""
	return true


func _be_rolled(p_game_file: GameFile, p_archetype_id: String, p_number: int, p_facts: Dictionary) -> bool:
	var who := p_game_file.roll(p_archetype_id, p_number, p_facts) if p_game_file != null else null
	if who == null:
		push_error("no archetype '%s' in the game file" % p_archetype_id)
		return false
	_be(p_game_file, who)
	character_id = ""
	archetype_id = p_archetype_id
	number = p_number
	facts = p_facts.duplicate()
	return true


func _be(p_game_file: GameFile, who: CharacterDef) -> void:
	game_file = p_game_file
	MotionClips.use(game_file)                       # its animation clips are the ones played
	definition = who
	_warned = {}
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
	var was := _shut
	_shut = not _shut and lids != SHUT and rig.face_instance != null and _can_change()
	if rig.face_instance != null:
		if _shut:
			_open = rig.face_instance.mesh
		if _can_change():
			rig.show_face(_face_now())
		elif was:                                    # somebody else is on the way: the one still shown opens their eyes
			rig.show_face(_open)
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
	let_go(0.0)
	pose = p_pose
	animation = ""
	_ended_in = ""
	if animator != null:
		animator.stop()
	if rig != null and rig.body_figure() != null:
		rig.apply_pose(pose)
	_hold_as_it_stands()


## Lay the hands on an object's grips (MountedGun does it; the game calls that): at[i] is a place of the object (a gun's
## tilt, rising), places[i] where the hands go there (HeldItemShape.gripped), as this figure sees them in its own units.
## The arms are worked out on another thread, a moment, and are kept on the object by Godot from then on, through every
## clip: animator.tree's RigAnimator.GRIP_AT says between which places. What the hands held is out of sight till let_go.
func lay_hands(at: Array, places: Array, now: float) -> void:
	if not _can_change():
		return
	var level := 0
	for i in at.size():
		if absf(float(at[i])) < absf(float(at[level])):
			level = i
	var up := places.slice(0, level + 1)
	up.reverse()
	var chest: Array = []
	if pose == Poses.SITTING:
		var f: LowpolyFigure = _dressed[0]
		chest = LowpolyPose.transforms(Poses.get_pose(Poses.SITTING), f.parts, f.head_scale)["chest"]
	var job := FigureBuilder.Job.new()
	job.who = self
	job.dressed = _dressed
	job.grips = [[places.slice(level), chest, chest.is_empty()], [up, chest, chest.is_empty()]]
	job.gripped = [at, now]
	if gripping and not animator.grips.is_empty() and _laid == job.grips:
		return
	_laid = job.grips
	_grip_job = job
	if job.grips.all(func(g: Array) -> bool: return HeldItemShape.is_gripped(_dressed[0], g[0], g[1])):
		for g in job.grips:                          # found before: at once
			job.gripped.append(HeldItemShape.gripped(_dressed[0], g[0], g[1], g[2]))
		take_grips(job)
		return
	FigureBuilder.add(job)


## The arms are worked out (FigureBuilder).
func take_grips(job: FigureBuilder.Job) -> void:
	_grip_job = null
	var down: Array = job.gripped[3].slice(1)
	down.reverse()
	var held: Array = down + job.gripped[2]
	for h: Dictionary in held:
		if float(h["miss"]) > HeldItemShape.SHORT_OF_GRIP and not _warned.has("grip"):
			_warned["grip"] = true
			push_warning("%s: a hand falls %.1f units short of the grip" % [definition.id, float(h["miss"])])
	var again := gripping                            # they were on it already: other clothes
	if not gripping:
		gripping = true
		_held_changed()
	animator.grip(job.gripped[0], held, float(job.gripped[1]), 0.0 if again else 0.25)
	_tell(hands_on)


## Take the hands off the object again.
func let_go(crossfade: float = 0.25) -> void:
	_grip_job = null
	if animator != null:
		animator.let_go(crossfade)
	if gripping:
		gripping = false
		_held_changed()


## Sit on a seat of an object (a spot's node in its .glb): put under it, facing its way, in the Sitting pose, with
## its seat (ObjectShape.seat_point) on the spot. The game takes it off by putting it somewhere else. facts: what the
## object's .json says of the spot, for a seat with a floor under it, as a vehicle's (ObjectShape.sitting; Cockpit says it).
func sit_on(spot: Node3D, facts: Dictionary = {}) -> void:
	_put_under(spot)
	set_pose(Poses.SITTING)
	_bed = null
	_seat = spot
	_seat_says = facts
	_be_seated()


## Its seat on the spot. Again for each figure it is built as while it sits there (_show): another body sits otherwise.
func _be_seated() -> void:
	var f := rig.body_figure() if rig != null else null
	transform = Transform3D(Basis.IDENTITY, -ObjectShape.seat_point(f))
	_seat_at = transform
	if f != null and animation.is_empty() and (_seat_says.has("floor") or _seat_says.has("lean")):
		rig.apply_pose_values(ObjectShape.sitting(f, float(_seat_says.get("floor", 0.0)) / FigureAxes.UNIT, float(_seat_says.get("lean", 0.0))))


## Stand at a spot of an object: put under it, facing its way, its feet on it, at rest.
func stand_at(spot: Node3D) -> void:
	_put_under(spot)
	set_pose(Poses.REST)
	_seat = null
	_bed = null
	transform = Transform3D.IDENTITY


## Lie on a lie spot of an object (a bed's), on its back: put under it, its head on the spot and its feet the way it faces.
## The game takes it off by putting it somewhere else, as from a seat.
func lie_on(spot: Node3D) -> void:
	_put_under(spot)
	set_pose(Poses.REST)
	_seat = null
	_bed = spot
	_be_lying()


## Again for each figure it is built as while it lies there (_show), as _be_seated.
func _be_lying() -> void:
	var how := ObjectShape.lying(rig.body_figure() if rig != null else null)
	transform = how["at"]
	_bed_at = transform
	if rig != null and animation.is_empty():
		rig.apply_pose_values(how["pose"])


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


## Play an animation (Animations), blending in from the pose the figure has over `crossfade` seconds. One there is not
## changes nothing, but for an error in the log.
func play(clip_name: String, crossfade: float = 0.2) -> void:
	if animator == null or animator.play(clip_name, crossfade):      # (before setup nobody knows which there are)
		animation = clip_name
		_ended_in = ""
		_hold_as_it_stands()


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
	return Animations.distance_of(Animations.clip(clip_name), _travel_of(clip_name, f)) * f.scale   # the rig draws it f.scale big


## Animations.cycle_travel, kept: about 40 ms (a container's processor) the first time.
func _travel_of(clip_name: String, f: LowpolyFigure) -> PackedFloat64Array:
	if not is_same(_dressed, _travels_of):            # a new face keeps the legs: worked out again only when dressed
		_travels = {}
		_travels_of = _dressed
	if not _travels.has(clip_name):
		_travels[clip_name] = Animations.cycle_travel(clip_name, f)
	return _travels[clip_name]


## Which way a cycle carries it: Vector2(to its left, forward), meters. A keyed clip goes straight ahead; a clip
## from a motion file may be a sidestep (Animations.cycle_travel). Worked out once per figure, as cycle_distance.
func cycle_travel(clip_name: String) -> Vector2:
	var f: LowpolyFigure = rig.body_figure() if rig != null else null
	if f == null:
		return Vector2.ZERO
	var v := _travel_of(clip_name, f)
	return Vector2(v[0], v[1]) * f.scale


## Stop the animation; the figure keeps the pose it has.
func stop() -> void:
	if not animation.is_empty():
		_ended_in = animation
	animation = ""
	if animator != null:
		animator.stop()


## A held item in a hand ("R" the right, "L" the left), in a palette ("" = its first), for this character here.
## Whatever that hand held is put down; an item with a second grip is held in both hands, so whatever the other hand
## held is put down too, as is an item held in both hands when one of them takes something else. Returns false, and
## changes nothing, if the game file has no such held item. The body is not built again: it takes a few thousandths of a
## second, but for a way of holding that is new to this body (in both hands, over the shoulder), about 0.03 s more once (hold_later, prepare_holds).
func hold(item_id: String, side: String = RegionMap.SIDE_RIGHT, palette: String = "") -> bool:
	if not _take(item_id, side, palette):
		return false
	_held_changed()
	return true


## hold, without ever a wait: where the hold has to be worked out first, that is done on another thread (FigureBuilder)
## and the item is there a moment later, when `held` is sent.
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


## Carry what a hand holds ("R" the right, "L" the left) over that shoulder, as on a march, or as it is made to be held
## again (false): HeldItemShape.over_shoulder. Any held item, an item held in both hands too: it is in that one hand then,
## and the other arm is free to swing and to play a clip (it takes nothing else: the item comes back into both). Aimed, an
## item is not over the shoulder until it is no longer aimed. The first time on a body takes a moment, whatever the item
## is (hold). With nothing in that hand it is remembered, for what the hand holds next. Returns whether that hand's item
## is over the shoulder now.
func shoulder(on: bool = true, side: String = RegionMap.SIDE_RIGHT) -> bool:
	if _set_shouldering(on, side):
		_held_changed()
	return is_shouldering(side)


## shoulder, without ever a wait (hold_later).
func shoulder_later(on: bool = true, side: String = RegionMap.SIDE_RIGHT) -> void:
	if _set_shouldering(on, side):
		_change_later()


func _set_shouldering(on: bool, side: String) -> bool:
	if not side in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT] or shouldering.has(side) == on:
		return false
	if on:
		shouldering.append(side)
	else:
		shouldering.erase(side)
	return true


## Whether what a hand holds is over the shoulder now.
func is_shouldering(side: String = RegionMap.SIDE_RIGHT) -> bool:
	return _way_held(side) == HeldItemShape.OVER_SHOULDER


## How what a hand holds is held (HeldItemShape.way_of); "" with nothing in it.
func _way_held(side: String) -> String:
	return String(_ways_held(_stance()).get(side, ""))


## How what each hand holds is held, doing this (HeldItemShape.ways_of): {side: way}.
func _ways_held(stance: String) -> Dictionary:
	var sides: Array[String] = []
	var held: Array = []
	for hand in CharacterDef.HANDS:
		var it := game_file.item(held_in(hand[2])) if game_file != null else null
		if it != null:
			sides.append(hand[2])
			held.append([it, shouldering.has(hand[2])])
	var ways := HeldItemShape.ways_of(held, aiming, stance, seated_hold)
	var out := {}
	for i in sides.size():
		out[sides[i]] = ways[i]
	return out


## What it is doing, as far as holding goes (CharacterRequest.stance): the clip that plays, or that it stands in the end
## of, says; else its pose.
func _stance() -> String:
	return Animations.stance_of(animation if not animation.is_empty() else _ended_in, pose)


## It sits, stands or plays another clip: what it holds is held as that has it. Never a wait: a hold that is new to this
## body is worked out on another thread, and the item is held as before meanwhile (prepare_holds does it ahead).
func _hold_as_it_stands() -> void:
	if definition == null or _shown_held[3] == _stance():
		return
	if _ways_held(_stance()) != _ways_held(_shown_request().stance):
		_work_out_holds()
		return
	_shown_held[3] = _stance()


## How it holds what is held in both hands when it sits: on its lap ("lap", as it does by itself), across its chest
## ("chest"), or standing on the floor beside it in the one hand ("upright"). Without a wait, as hold_later. It is
## remembered while it stands. False, and nothing changed, for another word.
func set_seated_hold(how: String) -> bool:
	if not how in HeldItemShape.SEATED_HOLDS:
		push_error("no way of holding seated '%s'" % how)
		return false
	if seated_hold != how:
		seated_hold = how
		if _stance() == HeldItemShape.SEATED:
			_change_later()
	return true


## Aim what this character holds, or carry it again (false): a rifle in both hands (HeldItemShape.aimed), a pistol in the
## one, the other arm free (HeldItemShape.pointed; an item that says it is aimed so, GarmentItem.aims); a torch or a lamp
## held up in the other follows the aim. The figure turns
## its hips sideways and its head back, so that the item points straight ahead of where the node faces (-y in the
## figure's axes), level; the arms hold it through every pose, as they carry it. The first aim with an item on a body
## takes a moment (about a second) and is kept: prepare_holds does it ahead, aim_later without a wait. Holding nothing
## that can be aimed it does nothing but remember it, for the next item held so. Seated, the waist turns instead of the hips.
## Returns whether an item is aimed now.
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


## Work out ahead, on another thread, how this body holds these items (ids; none given: what it holds now): in both hands,
## aimed, sneaking and sitting, an item held in both, and over the shoulder, so that hold, aim and shoulder are at once from
## then on, and sitting down with it. When somebody is given a rifle, say. (Aimed as it sits, about a second's work: only
## while it sits.)
func prepare_holds(item_ids: Array = [], side: String = RegionMap.SIDE_RIGHT) -> void:
	if not _can_change():
		if not _prepare.has([item_ids, side]):
			_prepare.append([item_ids, side])        # once there is a figure
		return
	var wanted: Array = []                           # [item, side]
	for id: String in item_ids:
		wanted.append([game_file.item(id), side])
	if item_ids.is_empty():
		for s in [RegionMap.SIDE_RIGHT, RegionMap.SIDE_LEFT]:
			wanted.append([game_file.item(held_in(s)), s])
	var job := FigureBuilder.Job.new()
	for w in wanted:
		if w[0] == null:
			continue
		var ways := [HeldItemShape.OVER_SHOULDER]
		for stance in [HeldItemShape.STANDING, HeldItemShape.HIGH, HeldItemShape.SEATED]:
			for aims in ([false, true] if stance in [HeldItemShape.STANDING, _stance()] else [false]):
				var one := HeldItemShape.way_of(w[0], aims, false, stance, seated_hold)
				if one == HeldItemShape.RAISED and aims:        # and while the other hand aims
					one = HeldItemShape.RAISED_AIMING if stance == HeldItemShape.STANDING else HeldItemShape.RAISED_AIMING_SEATED
				if not one in ways:
					ways.append(one)
		for way in ways:
			if not HeldItemShape.is_solved(_dressed[0], w[0], w[1], way):
				job.holds.append([w[0], w[1], way])
	if job.holds.is_empty():
		return
	job.who = self
	job.dressed = _dressed
	FigureBuilder.add(job)


## Whether an item is aimed now.
func is_aiming() -> bool:
	return [_way_held(RegionMap.SIDE_RIGHT), _way_held(RegionMap.SIDE_LEFT)].any(func(way: String) -> bool:
		return way in HeldItemShape.AIMS)


## Empty a hand ("R" or "L").
func release(side: String = RegionMap.SIDE_RIGHT) -> void:
	if definition != null:
		_put(side, "", "")
		_held_changed()


## Light what a hand ("R", "L") holds or what hangs at a carry spot ("hip_L", "hip_R", "back"), or put it out: an item that
## gives light (LightSettings). It is remembered for that place, whatever is there next.
func set_lit(on: bool, where: String = RegionMap.SIDE_RIGHT) -> void:
	if not where in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT] + HeldItemShape.SPOTS:
		push_error("nothing is held at '%s'" % where)
		return
	_make_rig()
	rig.set_lit(where, on)


## Whether something there gives light now.
func gives_light(where: String = RegionMap.SIDE_RIGHT) -> bool:
	var it := game_file.item(held_in(where) if where in [RegionMap.SIDE_LEFT, RegionMap.SIDE_RIGHT]
		else carried_at(where)) if game_file != null else null
	return it != null and not it.light.is_empty() and rig != null and rig.is_lit(where)


## Where a shot leaves what a hand ("R", "L") or a carry spot holds, or its smoke does (ItemPoints.MUZZLE, EXHAUST), now:
## a Marker3D each, facing out (its -Z), its global_transform the place in the world; none if the item has no such
## point. An exhaust can be two. Ask when the shot is fired, and put the flash there in the world: a marker goes when the
## item is held another way. What was taken up or aimed this frame is in its place from the next.
##   for at in who.points_of(ItemPoints.MUZZLE): flash(at.global_transform)
func points_of(kind: String, where: String = RegionMap.SIDE_RIGHT) -> Array[Marker3D]:
	return rig.points_of(kind, where) if rig != null else ([] as Array[Marker3D])


## What a hand holds: the item's id, or "".
func held_in(side: String) -> String:
	if definition == null:
		return ""
	return definition.left_hand_id if side == RegionMap.SIDE_LEFT else definition.right_hand_id


## Something else in the hands or on the belt, or held another way: only the hands' small mesh and the items' own nodes change.
func _held_changed() -> void:
	if definition == null or not _can_change():
		return
	if waiting and not _job.holds.is_empty():        # hold_later's: what it was for is here
		_job = null
	var request := _request()
	_shown_held = [request.held, request.carried, request.aiming, request.stance, request.seated_hold]
	var held := LowpolyAssembler.held_alone(_dressed, request)
	_warn(held)
	if not is_same(_hands_of, _dressed):
		_hands = {}
		_hands_of = _dressed
	var key := _hands_name(held)
	if not _hands.has(key):
		_hands[key] = rig.hands_mesh(held)
	rig.show_held(held, _hands[key], func() -> LowpolyFigure:
		return LowpolyAssembler.face_on(library(), _dressed, _shown_request()))
	_tell_held()


## What a figure warns of, each thing once for this person, not at every change of clothes or hands.
func _warn(of: LowpolyFigure) -> void:
	for warning: String in of.warnings:
		if not _warned.has(warning):
			_warned[warning] = true
			push_warning("%s: %s" % [definition.id, warning])


## What was asked for with hold_later and its like is there, by itself or on a figure built since.
func _tell_held() -> void:
	if _held_later:
		_held_later = false
		_tell(held)


## A signal sent, but not from inside its own sending: a handler that changes this character would call itself for ever.
func _tell(what: Signal) -> void:
	if what.get_name() in _telling:
		return
	_telling.append(what.get_name())
	what.emit()
	_telling.erase(what.get_name())


func _hands_name(of: LowpolyFigure) -> String:
	return "%s|%s|%s" % [of.fists.has(RegionMap.SIDE_LEFT), of.fists.has(RegionMap.SIDE_RIGHT), rig.flat_shading]


func _change_later() -> void:
	_held_later = true
	_work_out_holds()


func _work_out_holds() -> void:
	if definition == null or not _can_change() or (waiting and _job.holds.is_empty()):
		return                                       # whoever is on the way will have it
	var job := FigureBuilder.Job.new()
	for side in [RegionMap.SIDE_RIGHT, RegionMap.SIDE_LEFT]:
		var it := game_file.item(held_in(side))
		if it != null and not HeldItemShape.is_solved(_dressed[0], it, side, _way_held(side)):
			job.holds.append([it, side, _way_held(side)])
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
		_work_out_holds()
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


## Other clothes, for this character here: Array of {"item": id, "palette": name, "symbols": {place: icon}, "open": how (wear_open), "version": which}.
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


## Put on one more thing, over or under what this character wears by its layer, for this character here: an item of
## clothing by its id, in a palette ("" = its first). What it already wears only changes palette. Nothing is taken off for
## it, a shirt under a tunic stays (the game takes it off if it wants to), but for a hat made of parts, which takes the
## place of another. The clip, what is held and the face go on as they were.
## `symbols`: what is on it, {"back": "arrow"}, by the signs' icon names (ClothSymbols.PLACES), {} for none; left out, those it has stay.
## `open`: how it is worn (wear_open); `version`: which of its versions, "" for its first; each left out, as it was.
## Returns false, and changes nothing, if the game file has no such thing to wear. It takes 90 to
## 180 ms (a container's processor); put_on_later 4 to 8 on this thread.
func put_on(item_id: String, palette: String = "", symbols: Variant = null, open: Variant = null, version: Variant = null) -> bool:
	return _put_on(item_id, palette, symbols, open, version, false)


## put_on without the wait (setup_later): it is on a moment later, when `built` is sent.
func put_on_later(item_id: String, palette: String = "", symbols: Variant = null, open: Variant = null, version: Variant = null) -> bool:
	return _put_on(item_id, palette, symbols, open, version, true)


## Open or close one thing this character wears that has a zip or buttons (ClothWear): "closed", "to_chest", "to_belly",
## "to_waist", "to_hem" (unzipped; to the waist for what has legs), or "" for as it is made; a helmet's visor, "visor_up" or "visor_down". Nothing else they wear changes.
## Returns whether anything changed. It is dressed again, as by put_on.
func wear_open(way: String, item_id: String, later: bool = false) -> bool:
	if definition == null or game_file == null:
		return false
	var worn := definition.worn.duplicate(true)
	for e: Dictionary in worn:
		if e["item"] == item_id and ClothWear.can(game_file.worn_item(e)):
			e.erase("open")
			if not ClothWear.clean(way).is_empty():
				e["open"] = way
	if worn == definition.worn:
		return false
	definition.worn = worn
	return _worn_changed(true, later)


## Take one thing off by its id. Returns whether this character wore it.
func take_off(item_id: String) -> bool:
	return _take_off(item_id, false)


func take_off_later(item_id: String) -> bool:
	return _take_off(item_id, true)


## Whether this character wears an item of clothing. One put on later counts from when it was asked for.
func is_wearing(item_id: String) -> bool:
	return definition != null and definition.worn.any(func(e: Dictionary) -> bool: return String(e.get("item", "")) == item_id)


func _put_on(item_id: String, palette: String, symbols: Variant, open: Variant, version: Variant, later: bool) -> bool:
	var it := game_file.item(item_id) if game_file != null else null
	if definition == null or it == null or it.slot != GarmentItem.CLOTHES:
		push_error("no '%s' to wear" % item_id)
		return false
	var wanted: Variant = symbols
	var way: Variant = open
	var made: Variant = version
	for e: Dictionary in definition.worn:
		if made == null and String(e.get("item", "")) == item_id:
			made = e.get("version")
		if way == null and String(e.get("item", "")) == item_id:
			way = e.get("open")
		if wanted == null and String(e.get("item", "")) == item_id:
			wanted = e.get("symbols")                      # its own stay
	var entry := ClothSymbols.entry(item_id, palette if it.has_palette(palette) else it.first_palette(), wanted, way, made)
	var worn: Array = []
	for e: Dictionary in definition.worn:
		var other := game_file.item(String(e.get("item", "")))
		if other == it:
			worn.append(entry)
		elif not (it.is_parts_hat() and other != null and other.is_parts_hat()):
			worn.append(e)
	if not worn.has(entry):
		worn.append(entry)
	var changed := worn != definition.worn
	definition.worn = worn
	return _worn_changed(changed, later)


func _take_off(item_id: String, later: bool) -> bool:
	if not is_wearing(item_id):
		return false
	definition.worn = definition.worn.filter(func(e: Dictionary) -> bool: return String(e.get("item", "")) != item_id)
	return _worn_changed(true, later)


## Dressed again if anything changed; now, it is also dressed if what was asked for later is still on its way.
func _worn_changed(changed: bool, later: bool) -> bool:
	if later:
		return not changed or _dress_later(waiting and _somebody_else)
	return (not changed and not waiting) or _dress()


## A mask, for this character here: "full_face", "gas", or "none" to take it off (MaskSettings.STYLES). `kind` is a
## full-face mask's texture ("plain", "hockey" or one of the game file's) or a gas mask's palette, `color` a full-face
## mask's color; "" keeps what this character has. Returns false, and changes nothing, if there is no such mask. What it
## wears is not dressed again, but for hair with bangs or spikes: there are none under a mask. It takes 20 to 35 ms, a gas
## mask about 100; set_mask_later does not wait.
func set_mask(style: String, kind: String = "", color: String = "") -> bool:
	return _set_mask(style, kind, color, false)


## set_mask without the wait (setup_later).
func set_mask_later(style: String, kind: String = "", color: String = "") -> bool:
	return _set_mask(style, kind, color, true)


func _set_mask(style: String, kind: String, color: String, later: bool) -> bool:
	if definition == null or not (style in MaskSettings.STYLES) or not (color.is_empty() or GameColors.has(color)) \
			or not (kind.is_empty() or (game_file.gas_palettes.has(kind) if style == MaskSettings.GAS
				else kind in MaskSettings.BUILT_IN_TEXTURES or game_file.mask_textures.has(kind))):
		push_error("no mask '%s' '%s' '%s'" % [style, kind, color])
		return false
	var was := _request()
	definition.mask = style
	if not kind.is_empty():
		definition.set("mask_palette" if style == MaskSettings.GAS else "mask_texture", kind)
	if not color.is_empty():
		definition.mask_color = color
	return _over_face_changed(was, later)


## Glasses, for this character here: "round", "square", or "none" to take them off (GlassesSettings.STYLES). `values` are
## any of "thickness", "lenses", "frame" and "lens" (the colors by name); what is not named stays as this character has it.
## Returns false, and changes nothing, if there are none such. It takes 20 to 45 ms. Under a mask they
## do not show.
func set_glasses(style: String, values: Dictionary = {}) -> bool:
	return _set_glasses(style, values, false)


## set_glasses without the wait (setup_later).
func set_glasses_later(style: String, values: Dictionary = {}) -> bool:
	return _set_glasses(style, values, true)


func _set_glasses(style: String, values: Dictionary, later: bool) -> bool:
	var right := style in GlassesSettings.STYLES
	for k: String in values:
		var v := String(values[k])
		right = right and ((k == "thickness" and v in GlassesSettings.THICKNESSES)
			or (k == "lenses" and v in GlassesSettings.LENSES) or (k in ["frame", "lens"] and GameColors.has(v)))
	if definition == null or not right:
		push_error("no glasses '%s' %s" % [style, values])
		return false
	var was := _request()
	definition.glasses = style
	for k: String in values:
		definition.set("glasses_" + k, String(values[k]))
	return _over_face_changed(was, later)


## A mask or glasses changed. They are put on with the face, so what it wears stays dressed, unless its hair is another
## under a mask.
func _over_face_changed(was: CharacterRequest, later: bool) -> bool:
	var now := _request()
	var same := was.mask == now.mask and was.glasses == now.glasses
	if later or same or waiting or was.hair != now.hair or not _can_change():
		return _worn_changed(not same, later)
	return _show(now)


## Build again from the saved character, or the archetype and the number, as the game file has it now (after the
## game file was changed).
func reload() -> bool:
	if character_id.is_empty() and not archetype_id.is_empty():
		return setup_rolled(game_file, archetype_id, number, facts)
	return setup(game_file, character_id)


func _request() -> CharacterRequest:
	var request := definition.make_request(game_file)
	request.lids = lids
	request.mouth = mouth
	request.look = look
	request.aiming = aiming
	request.stance = _stance()
	request.seated_hold = seated_hold
	request.gripping = gripping
	for h in request.held:
		if shouldering.has(String(h["side"])):
			h["over"] = true
	return request


## The request for the figure as it is shown: what is held may still be on its way (hold_later).
func _shown_request() -> CharacterRequest:
	var request := _request()
	request.held = _shown_held[0]
	request.carried = _shown_held[1]
	request.aiming = _shown_held[2]
	request.stance = _shown_held[3]
	request.seated_hold = _shown_held[4]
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
	if not job.grips.is_empty():
		return _grip_job == job
	if _job == job:
		return true
	return not job.holds.is_empty() and not _dressed.is_empty() \
		and (job.dressed[0] as LowpolyFigure).body_id == (_dressed[0] as LowpolyFigure).body_id      # prepare_holds: this body yet, in any clothes


## The figure is there (FigureBuilder). If the game changed something about the character meanwhile it is worked out once
## more, all but its dressing where only what it holds changed; another face is only shown.
func take_built(job: FigureBuilder.Job) -> void:
	if job.dressed.is_empty():
		_job = null
		push_error("%s: no low-poly body '%s' or head '%s'" % [definition.id, job.request.body_id, job.request.head_shape])
		return
	var changed := CharacterRequest.differences(job.request, _request())
	if changed.any(func(n: String) -> bool: return not n in ["lids", "mouth", "look"]):
		if not changed.all(func(n: String) -> bool: return n in ["lids", "mouth", "look", "held", "carried", "aiming",
				"stance", "seated_hold", "gripping", "mask", "glasses"]):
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
	_show(job.request, job, now)


func _make_rig() -> void:
	if rig != null:
		return
	rig = LowpolyRig.new()
	rig.name = "Figure"
	rig.world_light = world_light
	rig.light_shadows = light_shadows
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


## Show the figure of a request, made ahead or not; `face`: the lids, mouth and look it has by now, if others.
func _show(request: CharacterRequest, job: FigureBuilder.Job = null, face: Array = []) -> bool:
	var made := job.figure if job != null else LowpolyAssembler.face_on(library(), _dressed, request)
	_warn(made)
	_make_rig()
	_shown_held = [request.held, request.carried, request.aiming, request.stance, request.seated_hold]
	var face_of := [_dressed, [LowpolyAssembler.face_key(request), request.mask, request.glasses]]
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
	if not playing and not animation.is_empty() and not animator.play(animation, 0.0):
		animation = ""                                # there is none: said once, not at every change of clothes
	if is_instance_valid(_seat) and get_parent() == _seat and pose == Poses.SITTING and transform == _seat_at:
		_be_seated()                                 # it still sits there, and the game has not moved it
	if is_instance_valid(_bed) and get_parent() == _bed and pose == Poses.REST and transform == _bed_at:
		_be_lying()
	var ahead := _prepare
	_prepare = []
	for call: Array in ahead:
		prepare_holds.callv(call)
	if not face.is_empty():
		lids = face[0]
		mouth = face[1]
		look = face[2]
		_show_face()
	_tell(built)
	_tell_held()
	return true


func _on_finished(clip_name: String) -> void:
	if clip_name == animation:
		animation = ""                                # it holds its last pose, and is not played again
		_ended_in = clip_name
