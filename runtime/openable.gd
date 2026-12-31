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
##
## Godot's own AnimationPlayer (the one in the .glb) moves it and says when it is done (`player_of(door).animation_finished`).
## What blocks the way is the game's: a collider put under the moving piece's node ("Door") goes with it.

const OPEN := "Open"
const _META := &"is_open"


## The player that has its Open clip, or null: it does not open.
static func player_of(object: Node) -> AnimationPlayer:
	for player: AnimationPlayer in object.find_children("*", "AnimationPlayer", true, false):
		if player.has_animation(OPEN):
			return player
	return null


static func is_open(object: Node) -> bool:
	return bool(object.get_meta(_META, false))


## Open it or close it. False if it is not a thing that opens.
static func set_open(object: Node, open: bool = true, at_once: bool = false) -> bool:
	var player := player_of(object)
	if player == null:
		return false
	var was := is_open(object)
	object.set_meta(_META, open)
	if at_once:
		player.stop(true)
		player.assigned_animation = OPEN
		player.seek(player.get_animation(OPEN).length if open else 0.0, true)
	elif open != was:
		if open:
			player.play(OPEN)
		else:
			player.play_backwards(OPEN)
	return true


static func toggle(object: Node) -> bool:
	return set_open(object, not is_open(object))
