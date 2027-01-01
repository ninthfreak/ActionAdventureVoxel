class_name Openable
extends RefCounted

## Whether an object of the world is open, and opening and closing it (owner, 2026-12: "do we currently have a system to
## support open/closed states?"; SPEC.md section 7.10). For anything with a clip named "Open" that ends open: a door, a
## fridge, a hatch. The clip played forward opens it and played backward closes it, so there is one clip to make. A game
## copies this file in, and calls it with the object's node (its .glb, put in the world):
##
##   Openable.set_open(door, true)          open it; false closes it. Half way, it turns back from where it is
##   Openable.set_open(door, true, true)    at once: a saved game being loaded
##   Openable.is_open(door)                 what it is now, or is on its way to: what the game saves
##   Openable.toggle(door)                  the other one
##   Openable.set_open(car, true, false, "left")      one of several, each with its own clip, "Open left" and "Open right": a car's doors
##
## Godot's own AnimationPlayer (the one in the .glb) moves it and says when it is done (`player_of(door).animation_finished`).
## What blocks the way is the game's: a collider put under the moving piece's node ("Door") goes with it.

const OPEN := "Open"
const _META := "is_open"


## The player that plays its Open clip, or null: it does not open. A part has a player of its own, made the first time, with the
## same clips: an AnimationPlayer plays one at a time, and two doors open at once.
static func player_of(object: Node, part: String = "") -> AnimationPlayer:
	for player: AnimationPlayer in EngineMount.own(object, "*", "AnimationPlayer"):
		if not player.has_animation(clip_of(part)):
			continue
		var own := player if part.is_empty() else player.get_parent().get_node_or_null(NodePath(clip_of(part))) as AnimationPlayer
		if own == null:
			own = AnimationPlayer.new()
			own.name = clip_of(part)
			for library in player.get_animation_library_list():
				own.add_animation_library(library, player.get_animation_library(library))
			player.add_sibling(own)
			own.root_node = player.root_node
		return own
	return null


static func clip_of(part: String) -> String:
	return (OPEN + " " + part).strip_edges()


static func is_open(object: Node, part: String = "") -> bool:
	return bool(object.get_meta(_meta(part), false))


static func _meta(part: String) -> StringName:
	return StringName((_META + "_" + part.to_snake_case().validate_node_name()).trim_suffix("_"))


## Open it or close it. False if it is not a thing that opens.
static func set_open(object: Node, open: bool = true, at_once: bool = false, part: String = "") -> bool:
	var player := player_of(object, part)
	if player == null:
		return false
	var clip := clip_of(part)
	var was := is_open(object, part)
	object.set_meta(_meta(part), open)
	if at_once:
		player.stop(true)
		player.assigned_animation = clip
		player.seek(player.get_animation(clip).length if open else 0.0, true)
	elif open != was:
		if open:
			player.play(clip)
		else:
			player.play_backwards(clip)
	return true


static func toggle(object: Node, part: String = "") -> bool:
	return set_open(object, not is_open(object, part), false, part)
