# Belts between wheels

Owner, 2027-01-01: "I think we need flexible placement, like you place two belt drive wheels, and as long
as they are lined up and within range you can connect them. The connecting belt is created upon this
connection. Maybe wheels of different sizes?" And on whether they carry power: "Just for looks for now.
Maybe we'll enhance it later."

The editor makes the wheels, as objects. The game makes the belts.

## Parts

| File | What it does |
|---|---|
| `addons/voxel_engine/belts.gd` | Which objects have a wheel, which two can be joined, the belt's shape |
| `VoxelWorld.objects` | Each of the two wheels has `belt`: the other's cell. `add_belt`, `remove_belt`, with Undo |
| `scripts/placed_objects.gd` | Draws them |
| `scripts/block_editor.gd` | The B key in Build mode |
| `scripts/map_edit.gd` | Claude's step `belt` |
| `tools/belts_test.gd` | Checks all of it, and that the exported wheels are the size the belts take them to be |

## Rules

- The wheels: `belt-wheel-small`, `belt-wheel-big`, and the one on `belt-generator`. Their sizes are in
  `Belts.WHEELS`, as the editor was told to make them. A new one needs a line there.
- Two can be joined if their axles point the same way and they are in line, at any slant, up to 8 blocks
  from middle to middle, with no block or object where the belt would go.
- One belt to a wheel. For more, put wheels side by side on the shaft.
- The belt goes when either wheel goes, and Undo brings both back.
- A block put in a belt's way later does not take it off.
- Nobody bumps into a belt, and a click goes through it.

## Left for later

- Power: wheels and belts turn since 2027-01-01, with an engine that runs (`docs/power.md`), but no machine
  needs them to yet.
- The same way of connecting two points would do for hanging wires between poles.
