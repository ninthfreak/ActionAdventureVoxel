class_name Sun
extends DirectionalLight3D
## Where the sun is, from low in the morning to set. When it has set, this same light is the
## moon, dim and blue from high up: Godot's sky draws it, and the block shader is told by
## `voxel_night`. God mode and Claude's pictures have the day, to work in (`lit`).

const DUSK := 165.0                                   ## from here on it gets darker,
const SET := 180.0                                    ## until here
const LOWEST := 175.0                                 ## it shines from no lower: shadows without end
const MOON := Vector3(-55.0, 40.0, 0.0)
const MOONLIGHT := Color(0.62, 0.74, 1.0)
## On people and objects, and of the sky, compared with day. The blocks have theirs in the shader.
const MOON_BRIGHT := 0.08
const NIGHT_SKY := 0.015

## Degrees over the ground, from the one side to the other.
var angle := 60.0:
	set(value):
		angle = value
		_shine()
## As by day whatever the angle is.
var lit := false:
	set(value):
		if lit != value:
			lit = value
			_shine()

var _day_color := light_color
var _day_energy := light_energy
var _day_way := 0.0

func _ready() -> void:
	_day_color = light_color
	_day_energy = light_energy
	_day_way = rotation_degrees.y
	angle = -rotation_degrees.x

## 0 by day, 1 when it has set.
func night() -> float:
	return 0.0 if lit else smoothstep(DUSK, SET, angle)

func is_set() -> bool:
	return angle >= SET

func _shine() -> void:
	var dark := night()
	if dark >= 1.0:
		rotation_degrees = MOON
	else:
		rotation_degrees = Vector3(-minf(angle, LOWEST), _day_way, 0.0)
	light_color = _day_color.lerp(MOONLIGHT, dark)
	light_energy = _day_energy * lerpf(1.0, MOON_BRIGHT, dark)
	RenderingServer.global_shader_parameter_set("voxel_night", dark)
