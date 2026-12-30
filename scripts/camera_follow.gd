class_name CameraFollow
extends Resource
## How the camera follows the player. The game's numbers are in scenes/camera_follow.tres,
## which the Camera Tuner panel (camera_tuner.gd) changes while the game runs, and saves.

## Seconds the camera is behind the player over the ground (0: locked to it).
@export var behind := 0.1
## Seconds it is behind in height. It keeps the height of the floor the player last stood on,
## so that a jump is seen to go up; 0 locks it to the player, jumps too.
@export var height_behind := 0.25
## Meters it looks ahead of the player at the run speed.
@export var look_ahead := 0.0
