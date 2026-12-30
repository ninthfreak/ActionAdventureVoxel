class_name Cutaway
## What is cut away from view: the block shader is told, and what is not a block (objects,
## people) hides itself by the same rule (`apply_cut` of the group "cut_away").

## What stands in the player's own view stays up to this far over the cut: a lamp on a wall, a
## shelf. The next storey is further up.
const OVER := 2.0

static var _on := false
static var _height := 0.0
static var _middle := Vector3.ZERO
static var _radius := 0.0

## `soft` is the houses', thinned; the other takes away. `over` is how far above the cut
## things that are not blocks still show.
static func cut(amount: float, height: float, radius: float, soft: bool, middle: Vector3, over: float) -> void:
	var tell := RenderingServer.global_shader_parameter_set
	tell.call("voxel_cutaway", amount)
	tell.call("voxel_cut_height", height)
	tell.call("voxel_cut_radius", radius)
	tell.call("voxel_cut_soft", 1.0 if soft else 0.0)
	var was := _on
	_on = amount > 0.5
	_height = height + over
	_middle = middle
	_radius = radius
	if _on or was:
		(Engine.get_main_loop() as SceneTree).call_group("cut_away", "apply_cut")

static func none() -> void:
	cut(0.0, 100000.0, 10.0, true, Vector3.ZERO, 0.0)

## Whether something that stands here is cut away.
static func hides(at: Vector3) -> bool:
	return _on and at.y > _height - 0.05 and Vector2(at.x - _middle.x, at.z - _middle.z).length() < _radius
