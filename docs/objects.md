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

## Not there yet

- An object's other palettes: each is drawn in its first.
- Its moving pieces, clips and spots (doors, driving, sitting down).
