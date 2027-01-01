# Sweep boards

Owner, 2027-01-01: "I want to implement a SweepBoard." The sign is VoxelCharacterMaker's (its SPEC.md 7.11):
two-color flip pixels that a carriage behind the face sets, column by column, with its sounds. The game
places it, joins it, and says what is on it.

## Parts

| File | What it does |
|---|---|
| `runtime/sweep_sign.gd` and its neighbors, `assets/sweep/` | The sign, its icons and sounds. Copies: never edited here |
| `sweep_board.json`, `sweep_icons.json` | Its settings and icons, from the editor's export |
| `addons/voxel_engine/sweep_boards.gd` | Which blocks are one sign, and what is on each |
| `scripts/placed_objects.gd` | Puts the signs up, and sweeps in what changes |
| `scripts/sweep_window.gd`, `scripts/interact.gd` | E on a sign, and its window |
| `scripts/map_edit.gd` | Claude's step `sign` |
| `tools/sweep_board_test.gd` | Checks all of it |

## Rules

- A board is an object of one cell, "Sweep board" in the Tab list. Those side by side that face the same way
  are one sign, 16 blocks at most (the setting `max_merge`). One broken out of the middle leaves two.
- Put at the side, top or back of a board, another takes that one's direction.
- What is shown is kept on each block (`pictures` in `VoxelWorld.objects`), not on the sign. So joining and
  parting settle themselves, and small and large icons can be side by side.
- A change is swept in. Opening a map, joining and parting show what is there at once.
- Placing and breaking are steps of Undo. Changing the icons with E is not, as with engines; Claude's step is.
- **A sign can change by itself**: a list of pictures, each with its seconds (10 to 3600, 64 at most), one after
  another and over again (`loop` on each block, in place of `pictures`). Owner, 2027-01-01, of the sign on the
  engine house: "Just atmosphere". Nothing in the game is behind it, and nothing should depend on it.
  Claude's step `sign` sets it; the window shows it, and can only stop it, which is a step of Undo.
  All go by one clock (`SweepBoards.clock`), which starts with the game and is not saved.
- A sign saved while the carriage runs shows the finished pictures when opened.
- An icon deleted in the editor shows blank, and is back if it is exported again.
- The face is at the front of its block and the frame 30 cm deep, so against a wall there are 70 cm of air
  behind it, where the mechanism shows. The editor made it so.

## Left for later

- Signs that change by what happens in the game: `VoxelWorld.set_pictures` is the way in.
- Making such a list by hand, in the window.

## The engine house (waits for its icons)

Five blocks over the doorway: north engine, south engine, fuel grade, drum, wrench. Mostly both wheels
turn while the drum goes from full to half to empty, and is full again. Now and then one engine is stopped
and the wrench shows, then it runs again. Never both: the homes' lamps stay lit. Its icons: `wheel`,
`wheel_stopped`, `drum_full`, `drum_half`, `drum_empty`, `wrench`. Which fuel grade it burns, and
what the grades' marks look like, is open.
- The editor's painted sign (its SPEC.md 7.12), which joins the same way.
