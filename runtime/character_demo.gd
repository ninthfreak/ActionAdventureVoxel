@tool
class_name CharacterDemo
extends Node3D

## The game-side path, shown on its own: saved characters, each a GameCharacter built by its id from the game file,
## standing in a row, walking on the spot (or, with no animation, going through the test poses). With an
## archetype_id it is a row of that archetype's people instead, each rolled from its number.
##
## This is here to make one thing plain: the game builds a character through exactly the same calls as the editor.
## Nothing in this file knows about dressing or cloth -- GameCharacter asks LowpolyAssembler for a figure and hands
## it to a LowpolyRig (SPEC.md section 9).

## The game file; "" = the starter game file.
@export var game_path: String = ""
## The characters to show, by id; empty = every saved character in the game file.
@export var character_ids: Array[String] = []
## An archetype's id: show `count` of its people, numbers `first_number` and up, instead of the saved characters.
@export var archetype_id: String = ""
@export var count: int = 8
@export var first_number: int = 1
@export var spacing: float = 0.9
## An animation every character plays (Animations); "" = cycle the test poses instead.
@export var animation: String = Animations.WALK
@export var cycle_poses: bool = true
@export var seconds_per_pose: float = 1.6

var characters: Array[GameCharacter] = []

var _elapsed := 0.0
var _pose_index := 0


func _ready() -> void:
	var game_file := GameCharacter.load_game(game_path)
	if game_file == null:
		return
	var ids: Array[String] = character_ids if not character_ids.is_empty() else game_file.character_ids()
	if not archetype_id.is_empty():
		ids = []
		for i in maxi(count, 0):
			ids.append("%s_%d" % [archetype_id, first_number + i])
	for i in ids.size():
		var who := GameCharacter.new()
		who.name = ids[i]
		who.position = Vector3((i - 0.5 * (ids.size() - 1)) * spacing, 0, 0)
		add_child(who)
		var is_built := who.setup_rolled(game_file, archetype_id, first_number + i) if not archetype_id.is_empty() \
			else who.setup(game_file, ids[i])
		if is_built:
			characters.append(who)
			if not animation.is_empty():
				who.play(animation, 0.0)
				who.animator.time = 0.37 * i               # out of step with each other
	if not Engine.is_editor_hint():
		_add_camera_and_light(ids.size())


func _process(delta: float) -> void:
	if not animation.is_empty() or not cycle_poses or characters.is_empty() or Engine.is_editor_hint():
		return
	_elapsed += delta
	if _elapsed < seconds_per_pose:
		return
	_elapsed = 0.0
	var names := Poses.names()
	_pose_index = (_pose_index + 1) % names.size()
	for who in characters:
		who.set_pose(names[_pose_index])


func _add_camera_and_light(count: int) -> void:
	# The figures face -Z, so a camera on -Z sees their faces (SPEC section 2).
	var camera := Camera3D.new()
	camera.fov = 35.0
	camera.position = Vector3(0.6, 1.1, -2.2 - 0.9 * count)
	add_child(camera)
	camera.look_at(Vector3(0, 0.8, 0), Vector3.UP)

	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color8(32, 36, 46)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	environment.environment = env
	add_child(environment)

	# the characters take the world's light (GameCharacter.world_light): with none they would be black
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	sun.look_at_from_position(Vector3(1.6, 2.4, -3.0), Vector3.ZERO, Vector3.UP)
