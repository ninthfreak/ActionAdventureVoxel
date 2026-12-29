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

**Debug > Visible Collision Shapes** draws from collision nodes, so the chunks draw their
own blocks' lines when it is on, with the same lines and color (`chunk_node.gd`).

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

**The rest of the game's list** (2026-12-29):

| What | Godot's feature | Result |
|---|---|---|
| Undo in Build and God mode | `UndoRedo`, `PopupMenu` shortcuts | Edit menu, Ctrl+Z, Ctrl+Y or Ctrl+Shift+Z. One click is one step, Regenerate World too. 500 steps; New and Open start afresh |
| Maps | `open_compressed`, `store_var` | 1,994 KB to 36 KB; read in 2 ms, was 39. Old maps still open, and change when saved |
| Block sounds | `AudioStreamPlayer3D` | From where the block is; as loud as before up to 6 m, then fading |
| Panels, text sizes and colors | A `Theme` (`ui/theme.tres`) | The same to the pixel. Spacing stays in the code, beside each layout |
| The block shaders' shared half | `#include` (now `voxel_blocks.gdshaderinc`) | The same to the pixel |
| The wall tool's lines | `Geometry2D.bresenham_line` | The same cells in 1,681 lines |

What to know when adding things:

- **A change the player makes goes through `VoxelWorld.edit`**, with every block of the
  step at once; `set_block` is not undone. A God tool gets this from `_put` and `_flush`.
- **A look is a type in `ui/theme.tres`**: set `theme_type_variation`, not an override.
  It opens in Godot's theme editor.
- **A new map file is not JSON.** A game from before this cannot open one.

## Not done

Nothing in the game itself. What is left is in VoxelCharacterMaker:

| What | Godot's feature | Measured | Difficulty | Confidence |
|---|---|---|---|---|
| Each character built from scratch | One kept as a scene file, or built on another thread | 211 to 226 ms, against 1.5 to load one (its notes) | Medium | Medium |
| Characters ignore the sun and shadows | Godot's lights | | A choice of look | |

Its own list has three smaller ones (its `docs/NOTES.md`, the audit).

## Looked at and left alone

- **GridMap.** The same picture, but 21% more triangles (it keeps buried blocks), and it
  has nowhere to keep a material per block, which the phase 1 design needs.
- **Jolt**, Godot's newer physics engine: too close to today's to call a gain.
- **Threads** for the world: 1,356 to 1,052 ms on the old search. The better loop took
  90 ms on one thread.
- **Climbing steps:** `CharacterBody3D` does not do it, so `_try_step_up` stays.
