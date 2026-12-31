class_name Sun
extends DirectionalLight3D
## Where the sun is, from low in the morning to set. When it has set, this same light is the
## moon, dim and blue from high up; or the gas giant, brighter and warmer, on the nights it is up
## (`giant`, docs/night-sky.md). God mode and Claude's pictures have the day, to work in (`lit`).

const DUSK := 165.0                                   ## from here on it gets darker,
const SET := 180.0                                    ## until here
const LOWEST := 175.0                                 ## it shines from no lower: shadows without end
const MOON := Vector3(-55.0, 40.0, 0.0)
## The two nights: `on_blocks` is what is left of the day's light on blocks; `color` and `bright` are
## the light on people and objects; `sky` is what is left of the sky.
const DARK_NIGHT := {on_blocks = Vector3(0.04, 0.054, 0.09), color = Color(0.62, 0.74, 1.0), bright = 0.08, sky = 0.015}
const GIANT_NIGHT := {on_blocks = Vector3(0.2, 0.21, 0.25), color = Color(0.92, 0.93, 1.0), bright = 0.24, sky = 0.05}
const GIANT := Vector3(-38.0, 40.0, 0.0)              ## lower than the moon: long shadows
const GIANT_WIDTH := 0.23                             ## degrees, the ball without its rings (docs/night-sky.md)
const GIANT_DRAWN := 12.0                             ## times that wide in the game: as it is, it is a few dots

## Degrees over the ground, from the one side to the other.
var angle := 60.0:
	set(value):
		angle = value
		_shine()
## The gas giant is up, when it is night.
var giant := false:
	set(value):
		giant = value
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
	var look: ShaderMaterial = $GasGiant.material_override
	look.set_shader_parameter("toward", Basis.from_euler(GIANT * (PI / 180.0)).z)
	look.set_shader_parameter("radius", deg_to_rad(GIANT_WIDTH * GIANT_DRAWN / 2.0))
	angle = -rotation_degrees.x

## 0 by day, 1 when it has set.
func night() -> float:
	return 0.0 if lit else smoothstep(DUSK, SET, angle)

## What is left of the day's sky, and of its light on people and objects.
func sky_left() -> float:
	return lerpf(1.0, _night().sky, night())

func light_left() -> float:
	return lerpf(1.0, _night().bright, night())

func _night() -> Dictionary:
	return GIANT_NIGHT if giant else DARK_NIGHT

func is_set() -> bool:
	return angle >= SET

func _shine() -> void:
	var dark := night()
	if dark >= 1.0:
		rotation_degrees = GIANT if giant else MOON
	else:
		rotation_degrees = Vector3(-minf(angle, LOWEST), _day_way, 0.0)
	light_color = _day_color.lerp(_night().color, dark)
	light_energy = _day_energy * light_left()
	RenderingServer.global_shader_parameter_set("voxel_day_left", Vector3.ONE.lerp(_night().on_blocks, dark))
	var ball: MeshInstance3D = $GasGiant
	ball.visible = giant and dark > 0.0
	ball.set_instance_shader_parameter("shown", dark)
