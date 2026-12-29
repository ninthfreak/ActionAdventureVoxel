# Godot's own features: what the game does not use yet

An audit asked for by the owner (2026-12-28), after our own animation playback turned
out 65 to 75 times slower than Godot's (`INTEGRATION.md`, phase 2, "to watch").
Times are from a cloud container (a 2.1 GHz Xeon), so compare them with each other, not
with a real computer.

## Done

**Character animation** (2026-12-29, in VoxelCharacterMaker, `0c648f2`). Godot's
`AnimationPlayer` plays the clips. 30 characters running cost 0.4 ms a frame, where they
cost 16.3. The details are in `INTEGRATION.md`, phase 2.

**World building** (2026-12-29, `addons/voxel_engine/chunk_node.gd`). Each block's
collision was a node of its own. Now each chunk has one body on Godot's physics server
(`PhysicsServer3D`), each MultiMesh is filled in one piece (`MultiMesh.buffer`), and the
search for exposed blocks reads the blocks' bytes directly. The search was most of the
time, and that part is a better loop, not a native feature.

| | Before | After |
|---|---|---|
| Rebuild the whole map | 1,547 ms | 153 ms |
| Start the game (map already saved) | 3.9 s | 2.7 s |
| Nodes in the game | 79,946 | 1,524 |
| Extra time in the tick that places a block | 5 to 9 ms | about 1 ms |

Checked against the version before: three views the same to the pixel (Explore, the
see-through cutaway, the whole map from above), 4,000 rays with the same hits, the same
landings, and blocks placed and deleted in Build mode with real clicks.

One thing is lost: **Debug > Visible Collision Shapes no longer shows the blocks**,
since Godot draws that from collision nodes.

**Motion smoothing** (2026-12-29): physics interpolation is on (`project.godot`). The
player still moves in 60 physics ticks a second, and Godot draws it between two of them.
At 144 frames a second the player used to stand still in 84 of 144 frames; now it, the
follow camera and the first-person camera move the same 4.2 cm in every one. It is drawn
up to one tick (17 ms) behind; mouse look is not.

What to know when adding things:

- **What moves every frame has it off:** the camera rig, the first-person and God cameras,
  Build mode's ghost and outline. The world has it off too, since it does not move.
- **What follows the player every frame** asks for `get_global_transform_interpolated()`,
  not `global_position`, or it shakes against the player (1.7 pixels in a test at 640 x 360,
  against 0.04).
- **What is put somewhere else at once** (a respawn, a teleport) calls
  `reset_physics_interpolation()` after, or it is drawn on the way there.

## Not done

| What | Godot's feature | Measured | Difficulty | Confidence |
|---|---|---|---|---|
| Maps saved as JSON with base64 | `FileAccess.open_compressed` and `store_var` | 1,994 KB to 35 KB; reading about 80 ms to 1.5 ms | Low. Fits phase 1's save format v3 (the design, 2.3, has JSON) | High |
| Each character built from scratch, about 170 ms | Finished meshes saved and loaded as resources | The meshes load in under 1 ms; the rest is untested | Medium, in VoxelCharacterMaker | Medium |
| No undo in Build or God mode | `UndoRedo` | | Medium | High |
| Block sounds have no place in the world | `AudioStreamPlayer3D` | | Low | High |
| 8 panel styles and 61 overrides made in code | A `Theme` | | Low | High |
| The two block shaders hold the same `light()` | A shader include | | Low; phase 1 rewrites them | High |
| The wall tool's own line drawing | `Geometry2D.bresenham_line` | | Low | High |
| Characters ignore the sun and shadows | Godot's lights | | A choice of look, in VoxelCharacterMaker | |

## Looked at and left alone

- **GridMap.** The same picture, but 21% more triangles (it keeps buried blocks), and it
  has nowhere to keep a material per block, which the phase 1 design needs.
- **Jolt**, Godot's newer physics engine: too close to today's to call a gain.
- **Threads** for the world: 1,356 to 1,052 ms on the old search. The better loop took
  90 ms on one thread.
- **Climbing steps:** `CharacterBody3D` does not do it, so `_try_step_up` stays.
