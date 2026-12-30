# Dark places and lamps

Owner, 2026-12-30: mines are dark, and the torches and lamps are objects made in
VoxelCharacterMaker's editor.

## Built: the dark

- `scripts/sky_light.gd` works out how much daylight gets to every cell: all of it under the open
  sky and for 10 blocks in from there, then less, and none from 22 blocks in. It is worked out on
  another thread, about 0.2 s after the blocks change.
- The block shader takes it from a 3D texture (`voxel_sky`). Where there is none, a trace of blue is
  left (`NO_LIGHT` in `voxel_blocks.gdshaderinc`), so that nobody is quite blind.
- People have Godot's own light: the sun, which the rock keeps out, and the scene's ambient light,
  which follows the daylight where the player is (`player.gd`, `_show_dark`).
- Houses stay as light as they were: in three towns no room gets less than 75%, and nearly all 100%.
- Explore and Build are dark. God mode and Claude's pictures are lit, to work in.
- Any Godot light works on blocks and people: the block shader draws it in six soft steps.
- `tools/dark_test.gd` checks it.

## Next: lamps

Wanted from the editor, for an object that gives light (its SPEC.md 7.10 has nothing for it yet):

1. **Lights on an object**, kept and placed as its spots are: a name, what it sits on (the body or
   a piece), a place, a **color** (one of the 64), a **reach** in meters (2 to 16) and **flicker** (yes
   or no). Exported as an empty node in the `.glb`, and as `"lights"` in the `.json`:
   `{"name", "on", "node", "place", "color", "value", "reach", "flicker"}`, `value` being the color's.
2. **A color role that glows**, for a flame or a lamp's glass: `"glows": true` on the role in the
   `.json`. Without it a flame is as dark as the wall it hangs on.
3. **A wall torch** is made in a space of 1 x 1 x 1 with its back on the back of the space, so that
   the game can hang it on a wall by turning it.

Then in this repo, not begun: objects read from `objects/`, put down and taken away in Build mode
with Undo, saved with the map, and a step for Claude. How many lamps with shadows can burn at
once is to be measured on the owner's graphics card.
