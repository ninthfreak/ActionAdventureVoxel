# The driving strip

Owner, 2026-12-31: "The test strip sounds good. It should be a separate map that needs to be loaded
while in game, not the default one that loads." It is for feeling how far apart cities should be
(`docs/world-scale.md`).

File > New > **Driving strip**. Saved like any map, and opened again with File > Open.

- 13.3 km of straight road past three cities. **At 80 km/h it is 5 minutes from one to the next**: 5:02
  from a standstill, measured. The whole of it is the 10 minute drive.
- Something to see every 37 seconds, and telegraph poles every 48 m.
- One of each of the editor's vehicles stands at the start: the pony car on the road, the others in a row to
  the right. **E** gets in and out; W, S, A, D drive; **Space** is the hand brake; **Q**, in one that stands
  or beside it, opens its engine: drag in another. Each says how fast it would go in this vehicle.
- The panel times the vehicle that is driven; getting into another starts again.

Owner, 2027-01-01, of the first car: "That feels pretty decent driving." And: "We replaced the old car with
new cars... let's get an engine option that can do 120 mph." With the engines they come with:

| Vehicle | Engine | Top speed | To 60 mph | A leg takes about |
|---|---|---|---|---|
| Kei car | 82 hp | 67 mph | 7 s | 3:50 |
| Ute | 188 hp | 88 mph | | 2:50 |
| Truck | 381 hp | 99 mph | 5 s | 2:35 |
| **Pony car** | 531 hp | **127 mph** | 4 s | 2:00 |
| Muscle car | 1796 hp | 181 mph | 4 s | 1:25 |

The V8 takes the pony car to 121 mph, the small utility engine the ute to 28. The five minutes were
for 50 mph (80 km/h), which took 40 hp: **no engine of the editor's is that weak but the two that do about 30
mph**. Owner, 2027-01-01,
asked whether to move the cities apart or slow the engines: "This is a decent starting point, don't alter the
distances." Both stay as they are.

## How it is made

| What | Where |
|---|---|
| Blocks: poles and sights | `addons/voxel_engine/strip_maker.gd` |
| Land, road, cities, the panel | `scripts/drive_strip.gd` |
| How a vehicle drives, on VoxelCharacterMaker's `RoadVehicle` (Godot's `VehicleBody3D`) | `scripts/car.gd` |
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
- It has no sound, and nothing breaks. An engine weighs nothing yet, and neither does what is bolted on.
- Engines push by their power alone: no gears. What holds a vehicle back is its weight and its front (`ROLLING`
  and `AIR` in `car.gd`).
- Nobody mans the gun on the gun truck yet, and there are no passengers.
- Vehicles drive only on this map. One placed as an object elsewhere is parked, though its engine can be changed (E).
