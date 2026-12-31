# The driving strip

Owner, 2026-12-31: "The test strip sounds good. It should be a separate map that needs to be loaded
while in game, not the default one that loads." It is for feeling how far apart cities should be
(`docs/world-scale.md`).

File > New > **Driving strip**. Saved like any map, and opened again with File > Open.

- 13.3 km of straight road past three cities. **At 80 km/h it is 5 minutes from one to the next**: 5:02
  from a standstill, measured. The whole of it is the 10 minute drive.
- Something to see every 37 seconds, and telegraph poles every 48 m.
- The car stands ahead of the player. **E** gets in and out; W, S, A, D drive; **Space** is the hand brake;
  **Q** changes the engine.

| Engine | Power | Top speed | To 40 km/h | A leg takes about |
|---|---|---|---|---|
| Too small | 7.5 kW (10 hp) | 45 km/h | 15 s | 9 min |
| Right size | 30 kW (40 hp) | 80 km/h | 3 s | 5 min |
| Oversized | 120 kW (160 hp) | 133 km/h | 2 s | 3 min |

## How it is made

| What | Where |
|---|---|
| Blocks: poles and sights | `addons/voxel_engine/strip_maker.gd` |
| Land, road, cities, the panel | `scripts/drive_strip.gd` |
| The car, on Godot's `VehicleBody3D` | `scripts/car.gd` |
| Its checks | `tools/drive_test.gd` |

- **The land is not blocks**, but large flat faces drawn by the block shader, which lays the pictures on by
  where they are in the world and so looks the same. It is a first try of land "prepared ahead of
  time": the map is made in 0.3 s in Claude's container, where blocks would take minutes.
- So the ground cannot be dug here, and what is built on it is saved as ever.
- The road's middle is the middle of the world, to keep both ends within 7 km of it.
- Nobody walks about on it, and daylight is not worked out: it is all under the open sky.

## Placeholders

- The cities are plain boxes with a wall and stacks, 1.2 km wide. Their gates do not open.
- The car's handling, the camera behind it and the haze are first guesses.
- It has no sound, and nothing breaks. Its glass is not see-through, and the driver's elbow comes a little
  through the door: both are the editor's to change.
- It is only on this map. A car placed as an object elsewhere stands still, as before.
