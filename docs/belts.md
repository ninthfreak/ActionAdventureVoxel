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
| `scripts/interact.gd`, `scripts/belt_window.gd` | E on a wheel, and its window |
| `scripts/map_edit.gd` | Claude's step `belt` |
| `tools/belts_test.gd` | Checks all of it, and that the exported wheels are the size the belts take them to be |

## By hand

Owner, 2027-01-01, on the B key there was: "I don't like the dedicated key. I think it's something that
pops up when you activate (e key) an empty belt wheel and it will check what other wheels are in range and
aligned that it can connect to."

- **E on a wheel without a belt** opens a window with the wheels it can be connected to, nearest first. Each
  has its number over it in the world. With the mouse on one the belt shows; a click puts it on.
- Up to four near ones that it cannot be connected to are there too, grayed, and say why.
- **E on a wheel with a belt** takes it off. Both are steps of Undo.
- In Build mode it is the wheel in the middle of the view, up to 6 m away. Otherwise the nearest one beside
  the player, up to 3 blocks over the feet, as high as the shaft of a giant engine on its base.

## Rules

- The wheels: `belt-wheel-small`, `belt-wheel-big`, and those on `belt-generator` and on the machines
  `belt-washer`, `belt-pump` and `belt-grindstone`. Their sizes are in
  `Belts.WHEELS`, as the editor was told to make them. A new one needs a line there.
- Two can be joined if their axles point the same way and they are in line, at any slant, up to 8 blocks
  from middle to middle, with no block or object where the belt would go.
- One belt to a wheel. For more, put wheels side by side on the shaft.
- The belt goes when either wheel goes, and Undo brings both back.
- A block put in a belt's way later does not take it off.
- Nobody bumps into a belt, and a click goes through it.

## Left for later

- Power: wheels and belts turn since 2027-01-01, with an engine that runs (`docs/power.md`), and so do a washer,
  a pump and a grindstone, but nothing comes of it yet.
- The same way of connecting two points would do for hanging wires between poles.
