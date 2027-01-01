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
- A sign stands at the back of its block, 43 cm deep, and touches the block behind: it hangs on a wall (owner,
  2027-01-01). Its back is open, so the mechanism shows through a window behind it, or on poles. Put it in the
  block in front of the wall, not in place of a wall block.

## Left for later

- Signs that change by what happens in the game: `VoxelWorld.set_pictures` is the way in.
- Making such a list by hand, in the window.

## What goes on a board: the icon language

The world has no letters on its signs. Its icons and their grammar are settled (owner, 2026-12-19) on the
whiteboard "Oil colony setting overview", under "Literacy and iconography" and "Icon lexicon". Read that before
writing a message. In short: left to right, a modifier before what it changes, two icons are one word
(Plus + House = clinic); Check + thing = in stock, Not + thing = out; numerals are known by everyone.
A time is written with any icon for a time of day (Morning, Noon, Afternoon, Evening, and Lamp for night),
never as an hour (owner, 2027-01-01).
`letter_a`, `letter_b`, `circle` and `cross` in `sweep_icons.json` are placeholders and no part of it.

## The engine house

Two rows of four blocks on the outside of the west wall, a row for each engine. Owner, 2027-01-01: the icon for engine, its
numeral, then one or two icons for its state. Three messages, 20 seconds each, the
third not of the engines, for variety:

| Top row | Bottom row |
|---|---|
| Engine, 1, Check (running) | Engine, 2, Evening (runs this evening) |
| Engine, 1, Check | Engine, 2, Wrench, Hourglass (in repair, soon) |
| Danger, Gears, Not, Hand (moving parts: hands off) | Must, Ear muffs, Must, Hard hat (wear both) |

The icons' ids, as the editor makes them from the files' names: `engine`, `n1`, `n2`, `check`, `evening`,
`wrench`, `hourglass`, `danger`, `gears`, `not`, `hand`, `must`,
`earmuffs`, `hardhat`.
