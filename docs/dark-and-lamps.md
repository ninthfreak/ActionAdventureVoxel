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

## The three lights

Made in VoxelCharacterMaker (its SPEC.md 7.15), in the game since 2026-12-30.

| | Where | Light |
|---|---|---|
| Torch | on a wall or the floor | orange, flickers, 5.5 m |
| Kerosene lamp | on the floor or hung from the ceiling | amber, 3.5 m |
| Mantle torch | the player's: at the hip, or in the hand (F) | a white beam, 14 m |

- The torch and the lamp are placed like objects (`objects.md`), from `placed/`. The export makes a
  `.glb` for each way they can be there, and the game takes the one for where you point.
- The mantle torch is in the player's inventory (`scripts/inventory.gd`), which is a list of held
  items of the game file and a bar with a button for each. Owner, 2026-12: "an inventory item for the
  player to optionally hold".
- Its beam starts at the hand but goes where the player faces. By the arm alone it was level in a
  walk, 32 degrees down in a run, and went all round in a roll.
- Hanging and climbing take both hands: it is at the hip meanwhile, still lit.
- In Build mode, where the body is not drawn, its light goes with the eyes.
- Shadows cost about five times the light (measured in VoxelCharacterMaker), and without them light
  goes through walls. So the six placed lamps nearest the player have them (`PlacedObjects.SHADOWS`),
  and the player's own. What that costs on the owner's graphics card is not measured yet.

## Night

Owner, 2026-12-31: the sun "should be able to be set to 'set.'" The Sun slider (L) goes on past dusk
to its end, where it reads "set (Night)". `scripts/sun.gd`:

- It gets darker from 165 degrees and is night at 180. The one light is then the moon, from high up.
- Blocks have `MOONLIGHT` in `voxel_blocks.gdshaderinc`; people, objects and the sky have
  `MOON_BRIGHT` and `NIGHT_SKY` in `sun.gd`. Those three are what to change for a darker night.
- God mode and Claude's pictures stay lit as by day, to work in.
- The sun is not saved with a map, and does not move by itself.
- A kerosene lamp reaches 3.5 m, so a street lit by them alone stays dark.
- Owner, the same day: "I'd like night to be darker." It is a third or less of what it was: seen by, but
  only just. The sky is much like Earth's (`night-sky.md`).
