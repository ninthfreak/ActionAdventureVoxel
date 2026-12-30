class_name MovementSettings
extends Resource
## How the player moves. The game's numbers are in scenes/player_movement.tres, which the
## Movement panel (movement_tuner.gd) changes while the game runs, and saves.

## Meters a second.
@export var walk_speed := 2.0
@export var run_speed := 5.0
## How quickly the speed changes, in meters a second gained or lost each second: toward
## where the player steers, and to a stand once it does not steer.
@export var speed_up := 20.0
@export var slow_down := 20.0
## How quickly the character turns to face where it goes.
@export var turn_speed := 12.0
## Meters, from the ground to the top of a jump with the button held all the way up, and of
## one with the button only tapped. Let go on the way up, it is in between.
@export var jump_height := 2.1
@export var tap_height := 1.1
## How quickly steering changes the speed in the air, in meters a second each second.
@export var air_steer := 20.0
## Meters a second gained each second in the air: more is a quicker, heavier jump and fall.
@export var gravity := 24.0
## At the run speed; none at the walk speed, and part of it in between. How far the body
## leans forward (degrees), and how much of the way the feet slide over the ground instead of
## stepping (percent), which keeps the legs from going round too fast.
@export var run_lean := 14.0
@export var run_slide := 15.0

## Upward speed at takeoff that reaches jump_height.
func jump_speed() -> float:
	return sqrt(2.0 * gravity * jump_height)

## Gravity on the way up once the jump button is let go: a jump let go at once reaches tap_height.
func let_go_gravity() -> float:
	return gravity * maxf(jump_height / tap_height, 1.0)
