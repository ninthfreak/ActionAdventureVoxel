# Mines and caves: the plan

Owner, 2026-12-30: "Plan mines and caves". For File > New (`scripts/new_map_dialog.gd`). **Steps 1
to 3 are built**: the mine (`addons/voxel_engine/mine_maker.gd`, checked over 128 maps by `tools/mine_test.gd`)
and the caves (`addons/voxel_engine/cave_maker.gd`, over 158 by `tools/cave_test.gd`). Step 4 is a plan.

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
| Chambers | 3 or 4 on a small map, up to 6 on a medium one and 8 on a large one; up to about 25 m across and 10 high |
| Ways | 3 to 6 m wide, wandering from chamber to chamber, with one loop |
| Water | A pool, one deep, in the lowest chamber with a level place for it, with a way around |
| Floor | Stone, with patches of gravel and dirt |
| Entrance | A way like the others that begins at the surface: where the rock over it gets thin it is open to the sky |
| Finding it | The mouth is as near the middle of the map or the edge of the town as there is room for a cave, in a ring of boulders up to 3 high (owner, 2026-12-30: "Easier to find") |
| Light | None |

### The method: a cave is drawn like a map

Tried 2026-12-30, on a map of 96 m, before anything was built; the owner on it: "Its fine as-is", so all of a
cave can be walked and no place needs a jump. In Explore all that is more than 1 m over the
player's feet is cut away, so a floor that rises 2 m is not seen, and nor is a way that goes over another.

| | Floor that can be walked to, there and back | Looks in Explore |
|---|---|---|
| **Random noise** (hollow where 3D noise is high, much like Minecraft's caves) | Many pieces; in the one looked at closely the largest was 12% of the floor | Loose pieces in the dark |
| **Wandering diggers** (a ball that digs as it wanders) | 35%, 2% at worst | Ledges and pits: hard to tell what is floor |
| **Like a map** (one floor and one roof for each column) | 98% or more | The whole chamber, its edge and its ways |

So each cave has **one floor height and one roof height for each column of the map**, and never crosses over
itself. In order:

1. Chambers: places at least 6 m apart, their edges bent by noise.
2. Join each to the nearest that is joined already, 2 to 6 m deeper, and one more join for a loop.
3. The ways between: `AStarGrid2D`, with noise as the cost, so that they wander. Their width changes too.
4. The floor: the chambers' heights, a little noise, evened out, and then **nowhere steeper than 1 m in 3**.
5. Only now round it to blocks. Ramps, two wide, where a step is in the way between two places.
6. The roof: a dome in a chamber, 3 m or more in a way.
7. What cannot be walked to is filled in again.

Step 4 is what makes it work. Tried on 100 caves: without the limit up to 89% of a cave needed a jump to get
to; with it 99.5% or more of every one is walked without a jump. They took about 0.2 s each and went down to
between y -30 and -38.

As built, besides: the first chamber is as far from the mouth as the slope needs. The way in keeps from the town,
the roads and the water until it is deep enough to go under them. A cave keeps 5 m from the mine, to all sides
and at every depth; if the mine leaves no room for it, the mine goes elsewhere.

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
| 3 | **Built.** Caves | Medium to high | Medium |
| 4 | Mine and caves meet | Low | High |

The owner plays the mine before the caves are begun: that is the test of the frame rate and of the view underground.

## What may go wrong

- **The view in caves.** In Explore everything above the player is taken away. That works in a level
  tunnel. The method above is chosen for it: walked from the mouth to the pool by a script with the keys, and not yet played.
- **Villagers** can walk down the stairs of a mine, and may wander in.

## Left out for now

Enemies and treasure (combat is postponed), rails and carts, elevators, falling rock.
