class_name FigureBuilder
extends RefCounted

## Figures built off the main thread (owner, 2026-12), by Godot's own WorkerThreadPool: what GameCharacter.setup_later
## and its like ask for. Working a person out takes about 200 ms (a container's processor); here the game goes on
## meanwhile, and the main thread only makes the nodes and hands Godot the finished numbers.
##
## Two are worked out at once at most (one on a machine with two processors), the rest wait their turn, in the order
## asked for; the finished are handed over one a frame. Somebody freed, or asked for again, before their turn is passed
## over. The library and the game file are only read here: the game must not change the game file's items meanwhile.
## What building keeps for next time has a lock where it is kept (LowpolyLibrary.body and head, HeldItemShape's holds).

## One person being built.
class Job:
	var who: GameCharacter = null
	var request: CharacterRequest = null             ## as asked for when its turn came
	var flat := false                                ## LowpolyRig.flat_shading
	var dressed: Array = []                          ## LowpolyAssembler.dress; given already, it is only faced
	var figure: LowpolyFigure = null
	var meshes: Dictionary = {}                      ## LowpolyRig.meshes_of
	## Instead of a figure: how a body as dressed holds these, [[item, side, way], ...] (HeldItemShape.way_of), worked out
	## so that HeldItemShape has them kept (GameCharacter.hold_later, aim_later, shoulder_later, prepare_holds)
	var holds: Array = []
	## Or the arms of a body as dressed with its hands on an object: what HeldItemShape.gripped is asked, [places, chest,
	## steps], one for each run from the level place out; and `gripped` what it said (GameCharacter.lay_hands)
	var grips: Array = []
	var gripped: Array = []
	var task := -1
	var landed := false

	func wanted() -> bool:
		return is_instance_valid(who) and not who.is_queued_for_deletion() and who.is_waiting_for(self)

## Stands under the tree's root, which it leaves only when the game quits: Godot must not take its scripts down while
## another thread is in one (it crashed), so the figures under way are waited for, a fifth of a second, and the rest dropped.
class Keeper:
	extends Node

	func _exit_tree() -> void:
		FigureBuilder.drop_all()

static var _keeper: Keeper = null
static var _waiting: Array[Job] = []
static var _running: Array[Job] = []
static var _finished: Array[Job] = []
static var _called := false                          # a frame's end will hand one over


static func at_once() -> int:
	return clampi(OS.get_processor_count() / 2, 1, 2)


static func add(job: Job) -> void:
	if not is_instance_valid(_keeper):
		_keeper = Keeper.new()
		_keeper.name = "FigureBuilder"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_keeper, false, Node.INTERNAL_MODE_BACK)
	_waiting.append(job)
	_start()


## How many people are still to come.
static func left() -> int:
	return _waiting.size() + _running.size() + _finished.size()


## Wait here until everybody asked for is built and shown: the end of a loading screen, say.
static func finish() -> void:
	while left() > 0:
		if not _running.is_empty():
			_land(_running[0])
		while not _finished.is_empty():
			_hand_over()
		_start()


## Nobody is wanted any more: the ones under way are waited for and thrown away.
static func drop_all() -> void:
	_waiting.clear()
	for job in _running:
		job.landed = true
		WorkerThreadPool.wait_for_task_completion(job.task)
	_running.clear()
	_finished.clear()


static func _start() -> void:
	while _running.size() < at_once() and not _waiting.is_empty():
		var job: Job = _waiting.pop_front()
		if not job.wanted():
			continue
		job.request = job.who._request()
		if not job.holds.is_empty():                 # the clothes may be others by now
			job.dressed = job.who._dressed
		job.flat = job.who.rig.flat_shading
		job.landed = false
		GameColors.names()                           # its list is made before anybody else reads it
		_running.append(job)
		job.task = WorkerThreadPool.add_task(_work.bind(job), true, "a character's figure")


# On another thread: it touches nothing but the job, and reads the library and the game file.
static func _work(job: Job) -> void:
	var library := GameCharacter.library()
	for h in job.holds:
		HeldItemShape.held_in(job.dressed[0], h[0], h[1], h[2])
	for g in job.grips:
		job.gripped.append(HeldItemShape.gripped(job.dressed[0], g[0], g[1], g[2]))
	if not job.holds.is_empty() or not job.grips.is_empty():
		_land.call_deferred(job)
		return
	if job.dressed.is_empty():
		job.dressed = LowpolyAssembler.dress(library, job.request)
	if not job.dressed.is_empty():
		job.figure = LowpolyAssembler.face_on(library, job.dressed, job.request)
		job.meshes = LowpolyRig.meshes_of(job.figure, job.flat)
	_land.call_deferred(job)


static func _land(job: Job) -> void:
	if job.landed:
		return
	job.landed = true
	WorkerThreadPool.wait_for_task_completion(job.task)       # it is done, or finish() waits for it
	_running.erase(job)
	_finished.append(job)
	_start()
	_call()


# One a frame: Godot's own timer of no seconds ends in the next frame.
static func _call() -> void:
	if not _called and not _finished.is_empty():
		_called = true
		(Engine.get_main_loop() as SceneTree).create_timer(0.0).timeout.connect(_next)


static func _next() -> void:
	_called = false
	while not _finished.is_empty() and not _hand_over():      # one nobody wants any more takes no time
		pass
	_call()


static func _hand_over() -> bool:
	var job: Job = _finished.pop_front()
	if not job.wanted():
		return false
	if not job.grips.is_empty():
		job.who.take_grips(job)
	elif job.holds.is_empty():
		job.who.take_built(job)
	else:
		job.who.take_holds(job)
	return true
