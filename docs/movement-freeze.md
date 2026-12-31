# The player held fast by a corner (fixed)

Owner, 2026-12-31: "Fix the freeze". At the corner of a wall where blocks of the floor meet, the player
sometimes could not walk, whichever way.

- **Why:** a flaw in Godot's own physics. In a band a few tenths of a millimeter wide the capsule rests
  on the floor's seam and the wall's corner at once, and every try of `move_and_slide`, even away from
  the wall, ends on the floor with nothing moved. 2 mm higher it is free.
- **Cure:** `player.gd`, `_unstick`. When the player walks, touches only floor and got nowhere, it is
  lifted 4 mm and the step is made again in the same tick; the floor snap puts it back down. No other
  step is changed.
- **Checked:** `tools/freeze_test.gd` walks off from 180 exact places round the street's corner. With the
  cure off 44 are held fast, with it none. `tools/street_test.gd` failed up to half its runs at "behind
  the row"; 20 of 20 pass.

Tried and not taken:

- A wider `safe_margin`, 2 mm to 1 cm: moves the band, does not close it.
- **Jolt**, Godot's other physics engine: no freeze, and most tests pass, but on `stairs-4` the player
  leaves the ground going down, and cannot climb while pushing into a wall alongside
  (`tools/walk_test.gd`). It would change how all movement feels.

The townsfolk use the same physics and have no such cure; none has been seen held fast.

Not this: `tools/townsfolk_test.gd` fails now and then at "nobody off the ground" (1 run of 6, a few
looks of 6480), before this change too. Not looked into.
