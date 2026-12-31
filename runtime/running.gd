class_name Running
extends RefCounted

## What moves by itself in the world: an object with a clip marked "Runs by itself" on the Clips page (SPEC.md section 7.10),
## such as a mill's. A game copies this file in, and calls it with the object's node (its .glb) and its facts (its
## .json), when it puts the object in the world:
##
##   Running.start(mill, facts)       it runs, round and round; false if nothing of it runs by itself
##   Running.stop(mill)               it stops where it is; start goes on from there
##
## Two of a kind side by side are not in step: each starts at a place in its clip that goes by where it stands, the same
## each time the game is loaded. Godot's own AnimationPlayer, the one in the .glb, does the moving.

const _META := &"runs"


## The clip that runs by itself, as the .json has it, or {}.
static func clip_of(facts: Dictionary) -> Dictionary:
	for clip: Dictionary in facts.get("clips", []):
		if bool(clip.get("runs", false)):
			return clip
	return {}


static func start(object: Node3D, facts: Dictionary) -> bool:
	var name := String(clip_of(facts).get("name", ""))
	for player: AnimationPlayer in EngineMount.own(object, "*", "AnimationPlayer"):
		if not name.is_empty() and player.has_animation(name):
			var clip := player.get_animation(name)
			clip.loop_mode = Animation.LOOP_LINEAR                  # a .glb does not say
			player.play(name)
			if not object.has_meta(_META):
				object.set_meta(_META, name)
				var at := object.global_position if object.is_inside_tree() else object.position      # an engine is at 0 in its truck
				player.seek(fposmod(0.37 * at.x + 0.61 * at.z, 1.0) * clip.length, true)
			return true
	return false


static func stop(object: Node3D) -> void:
	for player: AnimationPlayer in EngineMount.own(object, "*", "AnimationPlayer"):
		if object.has_meta(_META) and player.current_animation == String(object.get_meta(_META)):
			player.pause()
