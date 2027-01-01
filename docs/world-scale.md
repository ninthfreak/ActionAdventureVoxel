# The size of the world

How big the world and its cities are, and how they fit together. A design from a talk with the owner,
2026-12-31. **Nothing of it is built** but a strip to try the distances on (`docs/driving-strip.md`).

## In short

One flat, open land made of blocks, about 40 to 50 km across, that you drive over. About two dozen
cities, 5 to 10 minutes apart by car. You park at a city's gate, and inside it is one connected place,
on foot.

## Decided (owner)

- **Not islands.** Cities as separate maps joined only by rail are out: "We need to use the space
  between cities. A car driving mechanic is something the game will have."
- **The open world is made of blocks**, "but will be largely smooth and flat by design for practical
  reasons".
- **The player does not dig or build.** "This isn't Minecraft." Blocks are for making the world. A few
  particular places may allow it, "the exception not the rule".
- **Cities on the open map are not their true size**, nor near it, but "still need to be huge on the map,
  and somewhat representative of their size". They stand for 250,000 to 1.5 million people.
- **Cars park at the gate.** Cities are on foot inside.
- **A city is one connected place**, not districts one rides between. Its districts may be maps of their own, with
  a short load at the gates between them (2026-12-31: "Short loads are fine"). One still walks from one to the next.
  How maps are grouped and joined: `docs/shared-game-file.md`, "How maps fit together".
- **5 to 10 minutes' drive between neighboring cities.** An engine too small for the car makes it longer.
- **Without a car one is out in the wild.** That may be tedious; it is for the game's design to give ways
  out of it, and things to do.
- How the game loads today is no rule. Loading in chunks is fine.

## The target (owner: "More than a lean. Anything could change of course, but for now C is the direction")

**The open land is continuous, and each city is a map of its own behind its gate, with a short load.**
The others talked over, if this one does not hold up: one continuous world with the cities in it; large
regions side by side; corridors along the roads; a travel map; endless generated wilderness.

## Proposed (Claude): change freely

### The land

- 80 km/h in a car with the right engine makes 5 to 10 minutes 7 to 13 km. For about 24 cities spread
  evenly that is a world 33 to 65 km across, so 40 to 50 km in the middle.
- Uneven on purpose: 2 to 3 minutes between cities that work together, 10 or more to the far oil fields.
- **Detail along the roads, rails and pipelines**, emptiness between. At 33 km across it is already near 30
  times the land of Skyrim (38 km2 by players' estimates), and cannot be filled as Skyrim is. Something to
  notice every 30 to 60 seconds of driving.
- **A step of 1 m is a wall to a car.** A change of height has a ramp, or is meant to stop cars: ditches,
  berms and mesa edges steer drivers with no invisible walls.
- Flat land hides nothing, so dust, heat haze and smog cover where far land appears.
- One **master map**, drawn by hand, says where cities, roads, rails, oil and high ground are. The land is
  generated from it, and places made by hand are set on it.
- For those on foot: shelter (relay huts, pump stations, camps) spaced along the routes, rail lines to
  follow, small engines to salvage.

### A city from outside

- **A shell**: simple buildings, seen and never entered. All cities shrunk alike, to about a sixth of their
  width, so that a bigger one looks bigger:

  | People | Real width (20,000 to a km2) | On the map |
  |---|---|---|
  | 250,000 | 3.5 km | 0.6 km |
  | 1 million | 7 km | 1.2 km |
  | 1.5 million | 8.7 km | 1.5 km |

- Height does more than width: stacks and towers of 100 m, smoke by day, furnace glow by night.
- **The outskirts are real, with no load**: shanties, scrapyards, rail yards, truck stops, before the gate.
- Small towns, camps and oil fields stand in the open land with no load at all.

### At the gate

- The garage: parking, fuel, repairs, a hoist to change engines (`docs/engines.md`). A small engine can be
  carried in by hand.
- Gates and landmarks are on the same side and in the same places outside and in. Nobody gets over the wall
  without the load. Trains need a way in that hides it too: a tunnel, or a station.

### A city inside

- About 500 m to 1 km across. 800 m is near 3 minutes at a steady run.
- Tight and tall: alleys, stairs, roofs, pipe bridges, sunken levels, for the climbing, ledges and rolls.
- A few landmark places made by hand, the streets between from the street builder and building kits. Most
  buildings are not entered.
- Closed gates and guarded works hint at more city, and can open later as more is built.
- Trams as a short cut. 50 to 100 people near the player (12 today; more is not tried).

## How it could be made to run

As the player does not change the world, it can be **prepared ahead of time**: the maker works with
blocks as now, and a step after turns them into finished pieces. Places where digging is allowed stay live.

| Part | How hard | What |
|---|---|---|
| Preparing the map | Medium | Blocks into merged surfaces with simpler ones for far off, and where people can walk, worked out once |
| Loading at a car's speed | Medium | By pieces, on other threads |
| Seeing far | Medium | The simpler pieces, and haze. On open flat land the least certain part |
| Far from the middle | Medium | Godot's positions get coarse some kilometers out: move the world back round the player, by whole texture tiles so that nothing shifts |
| Cars | Medium | A first one, on the driving strip only |
| People far off | Medium | Kept as plain data until the player is near |
| Saved games | Low to medium | Only what has changed: doors, things, vehicles |

These are judgments; none has been tried.

### What there is today, measured

2026-12-31, whole map at once, no graphics, in Claude's container (not the owner's computer):

| Town map | Made in | Memory | People's paths |
|---|---|---|---|
| 128 m | 0.7 s | 24 MB | 0.7 s |
| 256 m | 2.8 s | 80 MB | 1.3 s |
| 512 m | 9.6 s | 251 MB | 8.4 s |

So a city 1 km across would take some 40 s and 1 GB, and must load by pieces or be prepared.

### A weak engine

Rough: with a quarter of the right power a car does about 45 km/h for 80 on the flat, so a 7 minute drive
takes 12. It pulls away four times slower, and may not manage ramps, soft ground or towing.

## Not settled

- The exact size of the world, the cities outside and in, and the car's usual speed.
- Whether trains are ridden in real time, and how they go in through a gate.
- What the player can do when stranded.
- How many cities the first version has. The World board has 21 to 26.

## Cheap to try first

1. **A long flat strip and a simple car**: how 5 and 10 minutes feel, and how often something must go by. **Built**:
   File > New > Driving strip (`docs/driving-strip.md`).
2. **A shell on the horizon**: whether 1.2 km with tall stacks looks like a million people.
3. One piece of land prepared ahead of time, and measured against today's.
