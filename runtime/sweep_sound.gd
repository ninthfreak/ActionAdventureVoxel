class_name SweepSound
extends Node3D

## A sweep board's sounds (SPEC.md 7.11), made by the sign for itself (SweepSign, unless its "sound" setting is off)
## from what it says it does: the motor running while the carriage moves, its pitch and loudness following the
## carriage's speed; a clunk when the carriage starts and when it stops; a thunk at the turnaround; a solenoid tick
## for each column the pins fire on; and a clack for each column whose dots flip, when they land, louder for more
## dots, a little higher or lower and a little earlier or later each time. A sign that is still makes no sound.
##
## The sounds are placeholders made by tools/sweep_sounds.py into assets/sweep/; better ones can replace the files
## under the same names. Times are on the sign's own clock (SweepSign.clock).

const DIR := "res://assets/sweep/"
const ONE_SHOTS := ["start", "stop", "turn", "tick", "clack_few", "clack_many"]
const DRIVE := "drive_loop"
const MANY := 6                    # a column flipping this many dots or more clacks as many
const DRIVE_LEVEL := 0.5           # the motor under the clacks, which matter more
const POLYPHONY := {"tick": 6, "clack_few": 6, "clack_many": 6}

## Keep what is played in `log`, each [time, name, volume_db, pitch] (time in seconds of the sign's running since
## this node was made; the drive a line a frame while it runs). For tests and for hearing an update outside Godot.
var keep_log := false
var log: Array = []

var _sign: SweepSign
var _queue: Array = []             # [sign clock, name, volume_db, pitch]
var _players := {}
var _drive: AudioStreamPlayer3D
var _elapsed := 0.0
var _rng := RandomNumberGenerator.new()

static var _streams := {}


static func stream(id: String) -> AudioStream:
	if not _streams.has(id):
		_streams[id] = load(DIR + id + ".wav")      # the drive loops: its import says so
	return _streams[id]


func _init() -> void:
	name = "Sound"
	_rng.seed = 2


## Listen to a sign (it calls this when it makes this node).
func attach(sign: SweepSign) -> void:
	_sign = sign
	var bus := String(sign.settings.get("sound_bus", "Master"))
	for id in ONE_SHOTS + [DRIVE]:
		var p := AudioStreamPlayer3D.new()
		p.name = id
		p.stream = stream(id)
		p.bus = bus
		p.max_polyphony = int(POLYPHONY.get(id, 2))
		add_child(p)
		_players[id] = p
	_drive = _players[DRIVE]
	sign.carriage_started.connect(func(): _queue_now("start", 0.0, _rng.randf_range(0.97, 1.03)))
	sign.carriage_stopped.connect(func(): _queue_now("stop", 0.0, _rng.randf_range(0.97, 1.03)))
	sign.turned_around.connect(func(): _queue_now("turn", 0.0, _rng.randf_range(0.95, 1.05)))
	sign.column_passed.connect(_on_column)


func _queue_now(id: String, volume_db: float, pitch: float, later: float = 0.0) -> void:
	_queue.append([_sign.clock + later, id, volume_db, pitch])


## The solenoids tick as the pins fire (louder for more pins); the column's dots clack when they land, after a
## flip's time and a little jitter (louder for more dots, and a fuller sound for many).
func _on_column(_column: int, flipped: int, pins: int) -> void:
	var rows := float(_sign.ppb)
	if pins > 0:
		_queue_now("tick", linear_to_db(0.5 + 0.5 * pins / rows), _rng.randf_range(0.95, 1.05))
	if flipped > 0:
		var id := "clack_many" if flipped >= MANY else "clack_few"
		var loud := linear_to_db(0.35 + 0.65 * sqrt(flipped / rows))
		var later := float(_sign.settings.flip_time) + _rng.randf() * float(_sign.settings.row_jitter)
		_queue_now(id, loud, _rng.randf_range(0.85, 1.15), later)


## Nothing waiting to be played.
func is_quiet() -> bool:
	return _queue.is_empty()


## The sign has run from clock `before` for dt: play what has come due, and keep the motor's sound with the carriage.
func frame(before: float, dt: float) -> void:
	var now := before + dt
	var carriage := Vector3(_sign.carriage_x(), 0.5, -0.25)
	for id in ONE_SHOTS:
		_players[id].position = carriage
	_drive.position = _sign.motor_at()
	var later := []
	for q in _queue:
		if q[0] <= now:
			_play(q[1], q[2], q[3], _elapsed + maxf(0.0, q[0] - before))
		else:
			later.append(q)
	_queue = later
	var moving: bool = (_sign.phase == SweepSign.Phase.BLANK or _sign.phase == SweepSign.Phase.WRITE) \
		and _sign.speed > 0.01
	if moving:
		var share := clampf(_sign.speed / maxf(float(_sign.settings.carriage_speed), 0.001), 0.0, 1.0)
		var pitch := 0.7 + 0.5 * share
		var loud := linear_to_db((0.25 + 0.75 * share) * DRIVE_LEVEL) + _volume()
		_drive.pitch_scale = pitch
		_drive.volume_db = loud
		if not _drive.playing and _drive.is_inside_tree():
			_drive.play()
		if keep_log:
			log.append([_elapsed + dt, DRIVE, loud, pitch])
	elif _drive.playing:
		_drive.stop()
	_elapsed += dt


func _play(id: String, volume_db: float, pitch: float, at: float) -> void:
	var p: AudioStreamPlayer3D = _players[id]
	p.volume_db = volume_db + _volume()
	p.pitch_scale = pitch
	if p.is_inside_tree():
		p.play()
	if keep_log:
		log.append([at, id, volume_db + _volume(), pitch])


func _volume() -> float:
	return float(_sign.settings.get("sound_volume_db", 0.0))
