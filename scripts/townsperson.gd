class_name Townsperson
extends AnimatableBody3D
## Somebody who walks about: goes to a place, stands there a while, goes to another. The way
## there and keeping clear of the others are Godot's (NavigationAgent3D). They are on physics
## layer 2, so that what looks for blocks does not find people.

const LAYER := 2
const IDLES := ["idle_2", "idle"]
const WALK := "walking"
## Meters a second, somebody slow to somebody quick.
const PACE := Vector2(0.9, 1.5)
## Seconds standing.
const STAND := Vector2(2.0, 8.0)
## Nearer to the player than this, and going toward them, they wait.
const POLITE := 0.85
## Seconds without getting on before they go somewhere else.
const PATIENCE := 2.5
## Meters that count as getting on: stepping to and fro on the spot does not.
const PROGRESS := 0.5
const RADIUS := 0.3
## Their middle keeps this far from a wall.
const CLEAR := 0.25
const HEIGHT := 1.5

## Gives the next place to go: (from: Vector3) -> Vector3, or Vector3.INF for none now.
var next_place: Callable
var player: Node3D
## Which of their kind: the same number is the same person.
var number := 0

var _character: GameCharacter
var _agent: NavigationAgent3D
var _pace := 1.2
var _stand := 0.0
var _stuck := 0.0
var _got_to := Vector3.ZERO                          ## where they last had got on to
var _speed := 0.0
var _cycle := 0.0
var _clip := ""
var _idle := "idle"
var _task := -1
var _chest := PhysicsShapeQueryParameters3D.new()

static func make(game_file: GameFile, kind: String, of_number: int) -> Townsperson:
	var who := Townsperson.new()
	who.name = "%s%d" % [kind.capitalize(), of_number]
	who.number = of_number
	who.sync_to_physics = false
	who.collision_layer = 1 << (LAYER - 1)
	who.collision_mask = 0
	who._pace = randf_range(PACE.x, PACE.y)
	who._stand = randf_range(0.0, STAND.y)

	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = HEIGHT
	body.shape = capsule
	body.position.y = HEIGHT * 0.5
	who.add_child(body)

	var ball := SphereShape3D.new()
	ball.radius = CLEAR
	who._chest.shape = ball
	who._chest.collision_mask = 1

	who._agent = NavigationAgent3D.new()
	who._agent.path_height_offset = 0.4              # the baked surface is up to half a block over the ground
	who._agent.path_desired_distance = 0.5
	who._agent.target_desired_distance = 0.6
	who._agent.path_max_distance = 1.0               # stepped aside further than this: another way
	who._agent.avoidance_enabled = true
	who._agent.radius = RADIUS + 0.1
	who._agent.neighbor_distance = 4.0
	who._agent.max_speed = PACE.y
	who._agent.velocity_computed.connect(who._go)
	who.add_child(who._agent)

	who._character = GameCharacter.new()
	who._character.visible = false                   # until it is ready
	who.add_child(who._character)
	who._character.built.connect(who._on_built, CONNECT_ONE_SHOT)
	who._character.setup_rolled_later(game_file, kind, of_number)
	var known := Animations.all_names()
	who._idle = Array(IDLES.filter(func(id: String) -> bool: return id in known) + [Animations.IDLE])[0]
	return who

## How far a walk's steps go for this body takes a while the first time, so another thread
## works it out; Animations is asked, not the character, which would do it here.
func _on_built() -> void:
	var clip := Animations.clip(WALK)
	var figure: LowpolyFigure = _character.rig.body_figure()
	_task = WorkerThreadPool.add_task(func() -> void:
		_take_cycle.call_deferred(Animations.distance_of(clip, Animations.cycle_travel(clip, figure)) * figure.scale))

func _take_cycle(meters: float) -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_cycle = meters
	_character.visible = true
	_play(_idle)
	_character.animator.advance(randf_range(0.0, 2.0))   # not all in step

func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

## Put somewhere, standing.
func put(at: Vector3) -> void:
	global_position = at
	reset_physics_interpolation()
	stop()

func stop() -> void:
	_agent.target_position = global_position
	_stand = randf_range(STAND.x, STAND.y)
	_stuck = 0.0
	_got_to = global_position

## A wall was built where they are.
func is_walled_in() -> bool:
	var query := PhysicsPointQueryParameters3D.new()
	query.position = global_position + Vector3.UP * 0.9
	query.collision_mask = 1
	if player is CollisionObject3D:
		query.exclude = [player.get_rid()]
	return not get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()

func is_standing() -> bool:
	return _stand > 0.0

func _physics_process(delta: float) -> void:
	_keep_to_ground(delta)
	if _stand > 0.0:
		_stand -= delta
		_agent.velocity = Vector3.ZERO
		if _stand <= 0.0:
			var to: Vector3 = next_place.call(global_position)
			if to == Vector3.INF or _cycle <= 0.0:
				_stand = 1.0
			else:
				# the baked surface can be too far over the ground to ever be near enough to
				var ground := _ray(to + Vector3.UP * 0.5, to + Vector3.DOWN * 1.5)
				_agent.target_position = ground["position"] if ground else to
		return
	if _agent.is_navigation_finished():
		stop()
		return
	var way := _agent.get_next_path_position() - global_position
	way.y = 0.0
	_agent.velocity = way.normalized() * _pace

## The way that keeps clear of the others, from Godot, every tick.
func _go(safe: Vector3) -> void:
	var delta := get_physics_process_delta_time()
	var to := global_position + safe * delta
	if is_standing() or _blocked(safe):
		to = global_position
	elif safe.distance_to(_agent.velocity) > 0.05 and not _has_floor(safe):
		to = global_position + _agent.velocity * delta    # aside is a drop: straight on
	var step := _step_to(to, delta)
	if step and not _is_ground(global_position + step):   # put aside over a hole, by the others or a wall
		step = _along_the_edge(delta)
	global_position += step

	_speed = lerpf(_speed, step.length() / delta, minf(delta * 8.0, 1.0))
	if step.length() > 0.2 * delta:
		rotation.y = lerp_angle(rotation.y, atan2(-step.x, -step.z), minf(delta * 7.0, 1.0))
	if not is_standing():
		_stuck += delta
		if global_position.distance_to(_got_to) > PROGRESS:
			_got_to = global_position
			_stuck = 0.0
		if _stuck > PATIENCE:
			stop()
	if _cycle > 0.0:
		_animate()

func _step_to(to: Vector3, delta: float) -> Vector3:
	return (_off_walls(to) - global_position).limit_length(PACE.y * delta)

## The way they were going, or as near to it as there is ground; else they wait.
func _along_the_edge(delta: float) -> Vector3:
	if is_standing():
		return Vector3.ZERO
	for turn: float in [0.0, 45.0, -45.0, 90.0, -90.0]:
		var way := _agent.velocity.rotated(Vector3.UP, deg_to_rad(turn))
		var step := _step_to(global_position + way * delta, delta)
		if not _blocked(way) and _is_ground(global_position + step):
			return step
	return Vector3.ZERO

## Whether there is something to stand on right there, no deeper than they can step down.
func _is_ground(at: Vector3) -> bool:
	return not _ray(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.6).is_empty()

func _has_floor(that_way: Vector3) -> bool:
	var ahead := global_position + Vector3.UP * 0.8 + that_way.normalized() * (RADIUS + 0.05)
	return not _ray(ahead, ahead + Vector3.DOWN * 1.4).is_empty()

## A place, or beside the wall it is too near to.
func _off_walls(at: Vector3) -> Vector3:
	if player is CollisionObject3D:
		_chest.exclude = [player.get_rid()]
	_chest.transform.origin = at + Vector3.UP * 0.9
	var touched := get_world_3d().direct_space_state.get_rest_info(_chest)
	if touched.is_empty():
		return at
	var away: Vector3 = _chest.transform.origin - touched.point
	away.y = 0.0
	if away.length() < 0.01:                         # its middle is in it
		return at
	return at + away.normalized() * maxf(CLEAR - away.length(), 0.0)

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	if player is CollisionObject3D:
		query.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)

func _blocked(going: Vector3) -> bool:
	if not player:
		return false
	var to := player.global_position - global_position
	return absf(to.y) < 2.0 and Vector2(to.x, to.z).length() < POLITE and going.dot(to) > 0.0

func _animate() -> void:
	var walks := _speed > (0.15 if _clip == WALK else 0.3)
	_play(WALK if walks else _idle)
	_character.animator.speed = _speed * float(Animations.clip(WALK)["length"]) / _cycle if walks else 1.0

func _play(clip: String) -> void:
	if clip != _clip:
		_clip = clip
		_character.play(clip, 0.25)

func _keep_to_ground(delta: float) -> void:
	var from := global_position + Vector3.UP * 0.8
	var hit := _ray(from, from + Vector3.DOWN * 3.0)
	if hit:
		global_position.y = move_toward(global_position.y, hit.position.y, delta * 3.0)
