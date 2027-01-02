# Power: engines, shafts and belts

Owner, 2027-01-01: "I do in fact want a power transfer mechanic in the game. Part of this will involve
animating the belt drive wheels. Belts from wheel to wheel will be one way to transfer power. Another
will be with drive shafts." And: "Engine cranks will need to be able to connect end-to-end with a
driveshaft, or with a belt to a wheel."

## What is there now: lines that turn

| File | What it does |
|---|---|
| `addons/voxel_engine/power_lines.gd` | What is joined to what, and how fast each part turns |
| `scripts/placed_objects.gd` | Turns them (`_turn_lines`, `_process`) |
| `addons/voxel_engine/belts.gd` | The belt's shape, and its steel clasps, which are seen to move (`docs/belts.md`) |
| `tools/power_lines_test.gd` | Checks all of it |

- **Shafts join by themselves** when their ends meet in a straight line: a belt wheel's, which goes
  through its block, a driveshaft's, and an engine's, at its back. Ends may be 12 cm apart, and 8 cm to the side.
- **Driveshafts** are objects of one block, from the editor: `driveshaft`, `driveshaft-bearing` (on a stand
  to the floor) and `driveshaft-wall` (fills a wall's block). Objects, not blocks: blocks are baked into the
  map and cannot turn. What turns of them, and of the wheels and the generator, is their piece "Turn".
- **Couplings** are as few as can be, at most 3 blocks apart: the editor's rule, `runtime/shaft_run.gd`
  (`ShaftRun`), which the game runs whenever objects change (`PowerLines.couplings`). Only looks; nothing is saved.
- **The machines at the homes** (`belt-washer`, `belt-pump`, `belt-grindstone`; they took the place of the generators,
  since electricity at every home is not canon) have a big wheel, so they turn as fast as the shaft over them. What the
  wheel drives is their "Turn 2", at the same speed. The pump's rod, "Stroke", goes up and down with the pin on it.
- **A gearbox** (`gearbox`) joins shafts on all four of its sides, at one speed: corners, tees and crossings.
  Its second shaft is the piece "Turn 2". Both turn the same way round, seen along x and along z, so a
  street of them cannot jam over the direction.
- **A belt** turns both its wheels. Big to small goes twice as fast, small to big half as fast.
- All that is joined is **one line**. It turns if an engine in it runs (`runs`). Nothing else does.
- **E** by an engine that stands by itself starts or stops it (`runs`), and with it its line. That is saved,
  but no step of Undo, as with doors.
- **Speed on screen:** the engine at 100 rpm, as when it is alone, and the rest by their wheels. If the
  fastest part would go over 300, all of the line goes slower: faster looks as if it stood still.
- Two engines on one shaft turn it one way. If they face each other, one of them goes backward.
- An engine that is stopped is turned over by a line that turns.
- **A jam:** two ways around that do not agree on the speed. A belt that would make one is refused. If it
  comes about anyway, by a wheel put between, all of that line stands still, and `read_blocks` says "jammed".
- Nothing is saved but the objects, the belts and `runs`: lines are worked out when something changes.
- Engines' clips are played by Godot's AnimationPlayer. Wheels have no clip, and their speed is their
  line's, so a line of script turns them, those within 70 m of the camera. 856 driveshafts, wheels and generators,
  all turning, made a frame 2.2 ms instead of 0.9 (1.7 with all of them still).

## Limits

- Only engines whose shaft ends in the middle of a block's side meet a wheel. Those of the size "giant" do,
  on a base one block high. The others need a stand or a gear case.
- Objects do not tip over, so there are no upright shafts.

## Next, as proposed (not decided)

1. **Power:** a line's engines add up what they give, its machines what they need. If that is more, the
   whole line stops. Engines have `power_kw`; machines have `needs_kw` in their
   `.json` (the generator 5, the pump 1, the washer and the grindstone 0.5: the editor's suggestions).
2. Upright shafts.
