# A city street

Owner, 2026-12-31: "build a street about a block long that would fit into the setting's cities."
File > New > **City street**. It is always alone and always the same; at every size it is in the
middle, on flat red dirt. Built by `addons/voxel_engine/street_maker.gd`, checked by
`tools/street_test.gd`.

## What it is, and why (the owner's World board)

| Here | From the board |
|---|---|
| A manufacturing city, so the trim is orange | Division colors: "field" is building trim |
| Homes half under the ground | Settled as the norm; for manufacturing it is penciled in |
| A row of six in black plastic | "Black houses": poor homes, soot in the panels |
| White fiberglass below the ground | The sprayed shell |
| One home of fiberglass, one of concrete with a second roof | "Class inversion": poor, middle, rich |
| An engine house at the end of the row, a shaft on posts behind it, a takeoff to each home | "Neighborhood line shaft" |
| Wind towers on the roofs | "How the above-ground towns handle heat" (penciled in) |
| Lamps with a flame | Flame is the norm; there is no electric light |
| Sulfur concrete under the fuel depot | "Right for refinery floors" |
| Cracked, rust-streaked concrete | "The air eats it back" |

Made up here, not on the board: the canteen, the company store, the bridge with the pipe on it, and
where everything stands.

## Not there yet

- Every car and drum is blue, their first palette. The doors are orange plastic on the company's homes
  (the division's color), steel on the fiberglass one and white on the rich one: picked here.
- The shaft does not turn.
- No icons, signs or painted marks. The board has them on every wall.
- The game's people are villagers, not the city's workers.

## Known fault: the player can stick fast

Found 2026-12-31, older than the skins and the pump jack. At (-37.85, 0, -17.5), where two floor
blocks meet by the corner of a wall, the player sometimes cannot walk in any direction: every try of
`move_and_slide` hits the floor and goes nowhere. It needs the exact place, so it is rare, but any
such corner may do it. `tools/street_test.gd` fails on it in some runs, at "behind the row" (0 to 5
of 8 to 12, by the batch).

Tried: the player's `safe_margin` (1 mm now). 1 cm frees it, 12 runs of 12, but then stairs and ramps
cannot be climbed while pushing into a wall (`tools/walk_test.gd`). 5 mm passes both, but 3 mm fails
the stairs and 2 mm fails the street, so that is luck and was not kept. Not tried: Jolt, Godot's other
physics engine; whether a jump frees the player.
