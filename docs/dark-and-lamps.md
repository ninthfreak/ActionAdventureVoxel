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
- What is left of the light on blocks, on people and objects, and of the sky is in `DARK_NIGHT` and
  `GIANT_NIGHT` in `sun.gd`: change those for a darker or a brighter night.
- God mode and Claude's pictures stay lit as by day, to work in.
- The sun is not saved with a map, and does not move by itself.
- A kerosene lamp reaches 3.5 m, so a street lit by them alone stays dark.
- Owner, the same day: "I'd like night to be darker." It is a third or less of what it was: seen by, but
  only just. The sky is much like Earth's (`night-sky.md`).

### The gas giant is up

Owner, 2026-12-31: "Add the brighter 'giant is up' night, and could we also see it in the sky?" A box
under the Sun slider (L), "Gas giant is up", gray until the sun is set. About as bright as night was
before it was made darker, with less blue and longer shadows. It is a choice for now: nothing counts
the 2.6 years, and it is not saved with a map.

- It stands where its light comes from, 38 degrees up toward the south, with its rings and the home
  world as a bright star beside it (`shaders/gas_giant.gdshader`, on the `GasGiant` node).
- **Seen in Build mode only.** Explore's camera looks down at the ground. God mode has the day.
- **Drawn 12 times as wide as it would be** (`GIANT_DRAWN`; its distance to the star grows with it). As
  it is, 0.23 degrees (`night-sky.md`), it is a few dots on the screen. Decided (owner, the same day:
  "Keep it at 12."): with its rings it is about 12 of our moons wide.
- A square with a shader, and not Godot's sky: its sky draws a sun as a plain disk, and a picture laid
  on the whole sky would be too coarse for something this small.
