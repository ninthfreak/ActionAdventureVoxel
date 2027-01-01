# Tables (2027-01-01)

The editor's table (`BlockTable`, VoxelCharacterMaker's SPEC.md 7.14) in the game.

- **A table in the map is one object for each block of it** (`table`), as a chair is. Tables that are side by
  side on one floor, of the same materials, are drawn as one: legs at the outside corners only. Nothing
  about the joining is saved, so placing, deleting and Undo need nothing of their own.
- **Its materials are its palette**: `fiberglass/steel/steel` is top, frame and legs; `steel` is all three.
- **In Build mode** (Tab, Objects, Table) ten tops can be chosen (`ObjectRegistry.TABLES`). Claude can use any
  material the game has.
- **Solid as it looks**, and townspeople walk around it.
- The usual one is what `table.json` says, unless that is of oak or walnut: then it is steel
  (`ObjectRegistry.NOT_HERE`).

| File | What |
|---|---|
| `addons/voxel_engine/object_registry.gd` | That there is a table, and its materials |
| `scripts/placed_objects.gd` | Joins, draws, and gives them bodies |
| `tools/table_test.gd` | Checks it, headless |
