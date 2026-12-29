class_name BlockSfx
extends Node
## Short Minecraft-style place/break sounds, synthesized at startup so the
## project carries no audio assets. Each play gets a small random pitch
## wobble like Minecraft's, and comes from where the block is (AudioStreamPlayer3D).

const RATE := 22050
const VOICES := 4                                    ## sounds at once, each in its own place
const LOUDNESS_DB := 2.0                             ## a sound in a place comes out 8 dB under one without
## As loud as that up to this far away, in meters; half as loud at twice as far.
const FULL_UP_TO := 6.0

var _place: AudioStreamWAV
var _break: AudioStreamWAV
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0

func _ready() -> void:
	_place = _make_place()
	_break = _make_break()
	for i in VOICES:
		var player := AudioStreamPlayer3D.new()
		player.volume_db = LOUDNESS_DB
		player.max_db = LOUDNESS_DB                  # no louder from close by
		player.unit_size = FULL_UP_TO
		player.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # jumps from block to block
		add_child(player)
		_players.append(player)

func play_place(at: Vector3) -> void:
	_play(_place, at)

func play_break(at: Vector3) -> void:
	_play(_break, at)

func _play(stream: AudioStreamWAV, at: Vector3) -> void:
	var player := _players[_next]
	_next = (_next + 1) % VOICES
	player.global_position = at
	player.stream = stream
	player.pitch_scale = randf_range(0.88, 1.12)
	player.play()

## Soft "thock": quick downward pitch sweep with a touch of noise.
func _make_place() -> AudioStreamWAV:
	var n := int(RATE * 0.07)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var freq := lerpf(620.0, 190.0, t / 0.07)
		phase += TAU * freq / RATE
		var s := sin(phase) * exp(-t * 48.0)
		s += (randf() * 2.0 - 1.0) * 0.25 * exp(-t * 90.0)
		samples[i] = s * 0.8
	return _to_wav(samples)

## Crunchier "break": decaying noise over a low thump.
func _make_break() -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var samples := PackedFloat32Array()
	samples.resize(n)
	var phase := 0.0
	var brown := 0.0
	for i in n:
		var t := float(i) / RATE
		brown = clampf(brown + (randf() * 2.0 - 1.0) * 0.4, -1.0, 1.0)
		phase += TAU * 130.0 / RATE
		var s := brown * exp(-t * 26.0)
		s += sin(phase) * 0.45 * exp(-t * 34.0)
		samples[i] = s * 0.8
	return _to_wav(samples)

func _to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	return wav
