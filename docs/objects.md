# Objects in the world

Owner, 2026-12-30: "Build object placing". Objects are made on the Objects tab of VoxelCharacterMaker's
editor (its SPEC.md 7.10) and come with File > Export blocks and objects, into `objects/`: a `.glb`
and a `.json` each. The telephone and the car there now are the editor's own starters, written by
its export code (`core/object_glb.gd`); the owner's next export replaces them.

## Parts

| File | What it does |
|---|---|
| `addons/voxel_engine/object_registry.gd` | Reads `objects/` and `placed/`: names, sizes, pictures |
| `VoxelWorld.objects` | Which stand where, saved with the map; `edit()` changes them, with Undo |
| `scripts/placed_objects.gd` | Draws them, and gives them something to bump into |
| `scripts/block_editor.gd` | Puts them down and takes them away in Build mode |
| `scripts/map_edit.gd` | Claude's step `object` |
| `scripts/cutaway.gd` | One place for what is cut from view, so objects and people hide too |
| `scripts/engine_window.gd` | Which engine is in a thing |
| `tools/objects_test.gd` | Checks all of it |

## Rules

- An object takes up whole cells, turned by quarters. No two share a cell, nor an object and a block.
- In Build mode it stands on what is pointed at, turned with R. Pointed at a wall, it has its back to
  that. With no room its ghost is dark and the panel says so.
- What an edit puts in an object's cell, air too, takes the object away: Claude's steps, God mode's
  tools. In Build mode a block cannot be put there.
- Taking away the block under or behind an object leaves it where it is, as with blocks.
- One of half a meter or more across or deep is bumped into, and people walk around it. A smaller
  one (a telephone, a torch) is not in anybody's way. Nobody hangs from an object's edge.
- Torches and lamps come from `placed/`, one `.glb` for each way they can be there; the map has which
  ("torch-wall"). One that does not go where you point says where it does.
- An object there is no more stays in the map, as a magenta box.

## What opens

Owner, 2026-12-31: "Make the doors open. "E" is a pretty standard activation key."

- Whatever has a clip named "Open" (doors, the pipe valve) is opened and closed with E, or X on a
  gamepad, from up to 1.7 m. A note over it says which. `scripts/interact.gd` picks the thing,
  `PlacedObjects.toggle` moves it, with VoxelCharacterMaker's `Openable` and Godot's AnimationPlayer.
- The piece that moves has a body of its own. It is in nobody's way while it moves, nor until the
  player is out of it, so nobody is pushed or shut in a door.
- Which are open is saved with the map. It is not a step of Undo.
- The townsfolk go through no door, open or shut: to them it is always shut (`Walkable`).
- `tools/interact_test.gd` checks it.

## What runs

Owner, 2026-12-31: "we need the pump jack to have movement". A clip marked "Runs by itself" in the
editor is started when the object is put up (VoxelCharacterMaker's `Running`, Godot's AnimationPlayer).
Two side by side are out of step. What the player bumps into does not move with it.

The pump jack does not run by itself any more: its engine drives it.

## Engines

Brought in 2026-12-31 from VoxelCharacterMaker (its `docs/HANDOFF_engine_mounts.md`; what the owner decided
is in `docs/engines.md`). An engine is an object of its own. What holds one has a mount in its `.json`
(`engine_mounts`), and VoxelCharacterMaker's `EngineMount` puts engines in and runs them, with Godot's
AnimationPlayer. The pump jack has a mount, and every vehicle (for those, `docs/driving-strip.md`).

- By an engine, or its empty place, **E** opens a window (`scripts/engine_window.gd`). Engines are dragged in
  and out. One too big is dimmed and says so; one too weak runs, and the pump stands still.
- The window offers every engine there is, without end. Engines are not things the player has yet.
- An engine whose feet do not reach the floor gets a stand of two steel rails, made here
  (`ObjectRegistry.fit_engines`).
- An object in `VoxelWorld.objects` has `"engines"` only where they were changed: `{"Engine": "v8"}`, `""` for
  none. Saved with the map, not a step of Undo. Claude's step `copy` keeps them; Build mode's Tab held does not.
- Every number is read from the `.json`: the power rules will change.
- The engines are the editor's examples (`examples/Engines.chargame`, `Vehicles.chargame`) and the pump jack's own,
  less three that were the same as another under a second name (Big single, Inline six, V12).
- `tools/engine_test.gd` checks it.

### Engines from a code

Owner, 2027-01-01: the game builds engines itself, rather than have all 11,880 saved. A code such as
`engine-i6-300-pushrod-water-duty-injection-feet` is an object's id like any other (VoxelCharacterMaker's
`docs/ENGINE_CODES.md` says what its parts are). `ObjectRegistry.is_coded` knows one.

- No list has them: not Build mode's, not the engine window's. Claude's step `object` takes one, and
  `list_blocks` says how a code is made up. `uses_of` leaves them out: the editor has nothing to export.
- One takes 0.03 to 0.15 s to build. When a map opens they are built on another thread, one after another
  (`ObjectRegistry.is_ready`), and until then there is nothing where they stand. One that is needed at once,
  as when Claude puts it there, or something is to be built where it may be (`VoxelWorld.build_near`), is built there and then.
- **Nobody waits for that thread**: it needs the main thread to make a mesh. Quitting does see it through
  (`stop_building`), or the game would hang.
- `"runs": true` on an object that is an engine: it turns over, at 100 rpm, and whatever is joined to its shaft turns with it (`docs/power.md`).
  Saved with the map, and a step of Undo. Without it an engine stands still, as they all did.
- `tools/coded_engine_test.gd` checks it.
- **Left for later**: a page "Build one" in the engine window, to choose the parts of one. How it looks is the
  owner's to decide.

## Vehicles

Owner, 2027-01-01: "We replaced the old car with new cars". Six from the editor's `examples/Vehicles.chargame`. Each
is a frame and a body in files of their own (`pony-frame.glb`, `pony-body.glb`, `pony.json`); `ObjectRegistry.make`
puts them together, with what is bolted on. An old map's "car" is a kei car now (`VoxelSave.RENAMED`), which fits in its room.

## Skins

Owner, 2026-12-31: "we need steel and various plastic skins for the door." An object in
`VoxelWorld.objects` may have a `"palette"`; `ObjectRegistry.make` puts it in that (`ObjectPalette`).

- The door, chair and windows have steel, white and seven plastics, the colors of the divisions: black
  oil, violet refining, rust brown mining, orange manufacturing, magenta polymer, green food, pale
  blue water.
- There is no oak or walnut in this world, so they are not offered (`ObjectRegistry.NOT_HERE`). They
  are still in the files, and first: with no palette named such an object is drawn in **steel**.
- In Build mode (Tab, Objects) an object that has several is chosen in two clicks: the object, then
  its color, a square with its name. Owner, 2026-12-31: "Swatches in the picker". A click outside
  instead of the second keeps the color shown. The picker remembers each object's last color.
- It is saved with the map, undone, and copied with the object, by Tab held and by Claude's step
  `copy`. Claude's step `object` takes a `palette`.

## Ladders

Owner, 2026-12-31: "Ladders should be climbable." Any object with a spot named "Climb" is one
(`scripts/ladder.gd`); pieces over each other, turned alike, are one ladder.

- Walk at it, or jump at it, to get on. Up and down are the up and down keys whichever way it faces;
  the key that got on goes on the same way until it is let go. No keys: it stays where it is.
- At the top it climbs over onto the floor there. Walking off that edge gets back on, and down.
- A jump leaps off, away from the wall. A block over the ladder stops the head.
- 1.2 m/s (`LADDER_SPEED` in `player.gd`). Build mode too; the flashlight hangs at the hip, lit.
- There is no clip made for it: `scripts/ladder_grip.gd` is Godot's `TwoBoneIK3D`, and puts hands and
  feet on the rungs, 25 cm apart as VoxelCharacterMaker makes them. Other spacing needs `Ladder.RUNG`.
- From the top of one that stands up past the floor, the player goes through its rails to get on.
- The townsfolk do not climb. `tools/ladder_test.gd` checks the rest.

## Not there yet

- Spots (driving, sitting down).
