# Mines and caves: the plan

Owner, 2026-12-30: "Plan mines and caves". For File > New (`scripts/new_map_dialog.gd`). **Steps 1
and 2 are built** (`addons/voxel_engine/mine_maker.gd`, checked over 128 maps by `tools/mine_test.gd`); the rest is a plan.

## In short

Two more checkboxes, each by itself or both:

- **Mine**: dug by people. Straight, timbered, with stairs, side tunnels and ore.
- **Caves**: natural. Winding, uneven, with large chambers and pools.

With both checked they meet in one place.

## Mine

| Part | How |
|---|---|
| Entrance | Outside the town, 12 m or more from water. Down stairs under a timber shed. The generator's hills are too low to go straight into: on them the shed only comes out shorter. A gravel path to a road, or to the middle of a map without a town |
| Levels | 1 on a small map, 2 on a medium one, 3 on a large one, 12 m apart, joined by stairs |
| Each level | One main tunnel, 3 wide and 3 high; 3 to 6 side tunnels off it at T intersections; one loop, so that not every way back is the way in. The stairs to the next level go down from the end of a tunnel |
| Ends | A dead end, or a dug-out room, 7 by 7 and 4 high: one or two on each level |
| Ore | Much in the rooms, a little in the tunnels: coal and iron high up, copper and gold deep. **Decoration only** (owner, 2026-12-30: "ore isn't going to be a thing in this game like in Minecraft, it'll more be just decoration for mines"): it is never mined, collected or used up |
| Timber | A frame every 4 m |
| Light | Torches at the doorway, down the stairs and along the first 15 m; dark beyond (owner, 2026-12-30: of near the entrance, all the way or none, "1 is fine") |

## Caves

| Part | How |
|---|---|
| Ways | A hollow 3 to 6 m wide that wanders and goes down, with 2 to 4 branches |
| Chambers | 3 to 8, up to about 25 m across and 10 high |
| Water | A pool in the lowest chamber |
| Entrance | A mouth in a hillside, or a hole in the ground with a way down |
| Light | None |

## Rules for both

- Everything can be walked to and out of again: no step up of more than one block, no hole that
  cannot be climbed out of. Checked over 100 seeds by filling the map from the entrance.
- Nothing is dug less than 4 m under the town, a lake or the river. (The tunnels of step 1 are at y -12; the
  stairs keep clear of water and the town.)
- The same seed is the same mine.
- The digging is that of Claude's steps `tunnel` and `cave` (`scripts/map_edit.gd`), moved to where the
  generator can use it too. The wandering ways are new.

## Measured

A medium map with hills, a town and trees, and mines of about the planned size dug by those steps
(cloud container, without a graphics card):

| | No mine | 1 level, 2 caves | 3 levels, 6 caves |
|---|---|---|---|
| Blocks dug | 0 | 7,800 | 22,900 |
| Time to dig | 0 | 0.2 s | 0.5 s |
| Blocks drawn | 41,300 | 47,000 | 58,100 |
| Saved file | 161 KB | 165 KB | 173 KB |

Not measured: the frame rate on the owner's graphics card, with torches.

## Steps

| | What | Difficulty | Confidence |
|---|---|---|---|
| 1 | **Built.** A mine of one level: entrance, main tunnel, side tunnels, light. The checkbox | Medium | High |
| 2 | **Built.** More levels, the loop, rooms and ore | Low to medium | High |
| 3 | Caves | Medium to high | Medium |
| 4 | Mine and caves meet | Low | High |

The owner plays the mine before the caves are begun: that is the test of the frame rate and of the view underground.

## What may go wrong

- **The view in caves.** In Explore everything above the player is taken away. That works in a level
  tunnel. Where a cave's floor goes up and down it may be hard to read. Not tried.
- **Villagers** can walk down the stairs of a mine, and may wander in.

## Left out for now

Enemies and treasure (combat is postponed), rails and carts, elevators, falling rock.
