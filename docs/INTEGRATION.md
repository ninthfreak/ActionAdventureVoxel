# Integration plan: bringing in VoxelCharacterMaker

This repo is the game. The characters come from **VoxelCharacterMaker**, and since
2026-12 so do the blocks and textures: their shapes, their materials and the format
they are exported in. **PrismCraft**, the owner's block tool before, is no longer
part of this (owner, 2026-12-28). This is the phased plan for adopting them, and where it stands. See
`../CLAUDE.md` for who owns what.

## Status at a glance

| Phase | What it does | Status |
|---|---|---|
| 0 | Get ready: Godot 4.7, ownership written down | **Done** |
| 1 | The block rework: shapes and materials apart ([design](voxel-renderer-rework.md)) | **Done** (2026-12-29): the game draws `shapes/` and `materials/`, the old blocks are gone, shape and material are picked apart, and the map generator names them so. Step 6 needs no change: the textures are drawn to scale. Its content is in: `shapes/` and `materials/`, exported from the editor |
| 2 | Copy the character system in; player becomes a `GameCharacter` | **Done** (copy now at VoxelCharacterMaker `dbdbf87`) |
| 3 | New animation clips | **Done, in VoxelCharacterMaker** (`c5617c7`) |
| 4 | Cleanup | **Done** (2026-12-29) |

Every phase is done. What comes next is gameplay: the build order in `../README.md`.

---

## Phase 0 — Get ready (done)

Groundwork only. No gameplay, block or player behavior was changed.

- Upgraded the project from Godot 4.3 to **4.7**, which VoxelCharacterMaker needs.
  Forward+ kept, and now pinned explicitly in `project.godot`.
- Wrote `CLAUDE.md`: who owns what, and the rule that copied folders are never
  edited here.
- Wrote this file.
- Replaced the old v1 `docs/prismcraft-export-spec.md` with a pointer to
  PrismCraft's README, which is now the only description of the export format.
  (Deleted 2026-12-28, when PrismCraft stopped being part of this.)

The upgrade was clean: no code, scene or shader change was needed. What did change,
and what to watch, is in "Notes from the 4.7 upgrade" at the bottom.

## Phase 1 — The block rework: shapes and materials apart

**The design is [`docs/voxel-renderer-rework.md`](voxel-renderer-rework.md).** Read
it first, all of it. This section says only where phase 1 stands, the order to do
it in, and what has been decided or checked since.

**The blocks have a new owner (2026-12).** VoxelCharacterMaker's editor now makes
both the shapes and the materials (owner: "Editor owns them"; its SPEC.md 7.9, its
docs/NOTES.md 4zzzzx and 4zzzzy). The design predates that: where it has PrismCraft
exporting the shapes, or this repo authoring `materials/` and `materials.json`, read
VoxelCharacterMaker's File > Export blocks and objects instead. It writes `shapes/`
(one `.glb` per shape, checked by the validator in `core/block_glb.gd`, which came
from PrismCraft)
and `materials/` (`materials.json` with the design's fields, and one PNG per
material, all the same size). The shader, the data model and the rest stay this
repo's. Points from its notes to settle when phase 1 starts, not before:

- **Pictures on walls come out upside down** with the design's `project_dominant`
  as written. The editor's preview negates it on the x and z sides, and the game
  should do the same, or the preview and the game disagree (its NOTES 4zzzzy).
- **Its shapes are a little off the old ones** (PrismCraft's, in `blocks/`) where a
  drawn outline sits on its 16-step grid: the diagonal wall is 1/4 thick (7/32
  before), the octagons
  are regular, the pipe bend is 1/16 thick. Its stairs and cross keep faces inside
  the block where parts overlap: allowed by the contract, but drawn for nothing.
- **A material's id is its name**, and placed blocks name it: renaming a material
  after blocks use it loses them.
- **The texture resolution** is now the editor's: every PNG is
  exported at the largest texture's size, a power of two, at least 16.

**Exported and checked in (2026-12-28).** `shapes/` and `materials/` hold the
editor's export of its starter game file (VoxelCharacterMaker `12ed8b4`; the player's
character comes from the same file), written by the editor's own export code
(`BlockGlb.export_all`, `BlockMaterial.export_all`):

- `shapes/`: the fourteen shapes, 8 to 48 triangles each, positions and normals
  only, `byteStride` declared.
- `materials/`: 28 textures, every one 512 x 512, drawn at real-world scale (512
  pixels over 4 m: `world_size` 4 for all); `leaves` is cutout and `water`
  transparent and not solid. Their names are `materials.json`'s.
- **The game draws them** since step 2 (2026-12-29). To bring in a newer set: in the
  editor, File > Export blocks and objects, and choose this repo's folder.
- `assets/materials/` (the editor's starter PNGs, copied by the sync tool) is what a
  new game file's materials are made from, so the game's starter game file has them
  as the editor does. It duplicates `materials/` for now (6.3 MB each).

**The format changed underneath us.** v1 files carried their textures; v2 is
**shapes only — no UVs, no textures, no vertex colors**. VoxelCharacterMaker's
SPEC.md 7.9 is the contract now; this repo must stop expecting anything else.

In the design, **shapes and materials are separate.** A shape is one mesh from
VoxelCharacterMaker's editor, geometry only; a material is a tiling PNG of ours with a small JSON
record; a placed block is a shape, a material and a rotation. There are no
`<material>.<shape>.glb` files any more: shapes go in `shapes/` under the
names the editor gives them (`cube.glb`, `slab-half.glb`), materials in `materials/`, and the
shape set is whatever files are in `shapes/`, never a list in code.

What this repo had, and why it had to change (deleted in step 3):

- `blocks/` held 115 **v1** exports, one per material and shape, that bake each
  32x32 texture *as geometry*: a cube is 1,272 to 9,132 triangles, against 12.
- `addons/voxel_engine/block_registry.gd` worked around that at load time
  (`_adopt_textured_mesh`, `_build_cube_proxy`, or the raw vertex-colored mesh).
  With v2 files none of these apply: there is no texture to adopt and no vertex
  color to extract.

### Build order

The design's own steps (its section 10), in this order. Each ends in a game that
runs; stop and report at each one. (The design calls these phases too; here they
are steps of phase 1.)

1. **Prove the shader.** One cube, three material PNGs, a `Texture2DArray`,
   world-space UVs, an 8x8 wall of mixed materials in one MultiMesh. A gate:
   everything else depends on it, and nothing else starts first. **Done 2026-12-29**,
   see "Step 1" below.
2. **Data model.** `ChunkData` as three arrays (shape, material, rotation), the
   new MultiMesh group key, save format v3. **Done 2026-12-29**, see "Step 2"
   below. (A loader for v2 maps was built too; it was not needed, see "Old maps"
   below.)
3. **Full shape set.** Every shape in `shapes/`. Collision
   from the shape alone; re-check that stairs and ramps are walkable. Delete
   `blocks/` and the v1 workarounds. **Done 2026-12-29**, see "Step 3" below.
4. **Editor.** Two independent pickers (shape, material), texture swatches,
   paint modes (both, material only, shape only), a text label on every entry.
   **Done 2026-12-29**, see "Step 4" below.
5. **Map generator.** The `legacy()` shim first, an identical map, then explicit
   constants. **Done 2026-12-29**, see "Step 5" below.
6. **Repetition breaking and tuning.** Per-block hash jitter; tune each
   material by eye.

### Step 1: the shader test (2026-12-29)

`shaders/voxel_blocks_opaque.gdshader` and `voxel_blocks.gdshaderinc`, checked by
`tools/block_shader_test.gd` (its header has the command; it needs a screen).

It works. All six sides of 512 cubes in one MultiMesh, drawn straight on, are the PNG
to within 1 of 255, repeated 2 x 2, with every block turned another way too. So
`repeat_enable` works on a `sampler2DArray` in 4.7 (no `textureGrad` needed), nothing
is mirrored and there are no seams. Material numbers 0 to 127 reach the shader whole.
That is on a software Vulkan device; not run on a real graphics card yet.

Where the shader differs from the design's example, and why:

- **`-p.y` on the walls**, as expected above. As written the design is upside down.
- **Half a block is added to x and z.** The game's cells are centered on whole
  numbers, so without it a repeat starts in the middle of a block. The editor's
  preview does the same.
- **The cell comes from the block's middle**, not its origin: the origin moves to
  another side of the cell when a block is turned, and its shade would change.
- **`source_color` on the array, and a square root before `light()`.** `light()`
  multiplies by `ALBEDO` and Godot does again after it, so every color is drawn
  squared. The old blocks hide it: their sRGB colors are never decoded, and squaring
  nearly is that. PNGs decoded properly came out far too dark. The square root
  (`for_light`) undoes it, and `light()` is untouched, as the design asks.
- **45 degree faces have a rule** (up wins, then x). They are a tie, which rounding
  could settle differently for each turn of a ramp.

### Step 2: the data model (2026-12-29)

A block is a shape, a material and a turn, a byte each (`chunk_data.gd`). In code it is
`Vector2i(shape, material)`, with the turn beside it (`blocks.gd`). The new group key
draws by shape, so the game changed over to `shapes/` and `materials/` with this step,
and `ShapeRegistry` and `MaterialRegistry` replace `BlockRegistry`. Collision comes from the shape alone already.

| Same map, same views | Before | After |
|---|---|---|
| Triangles, the start view | 1,508,000 | 241,000 |
| Draw calls, the start view / the town | 251 / 1,304 | 147 / 663 |
| Rebuild the whole map (186 chunks) | about 155 ms | about 177 ms |

- **Maps are saved as version 3**, and version 2 maps open, JSON ones too
  (`tools/map_file_test.gd`, headless). The generator's own map, saved by the version
  before: all 132,357 blocks come back under their names but the 598 whose name
  changed, and the generator makes the same map cell for cell.
- **An old map is kept** when it is saved over, as `<name> (old blocks).vxel` beside it,
  since loading swaps its retired shapes (`old_blocks.gd`).
- `GEN_VERSION` is not raised: that would make `world.vxel` anew at the start, and
  the owner's edits in it with it.
- **Water is see-through** now, as its material says. It is drawn twice, depth and then
  color, so the faces between water blocks do not show. What is see-through behind a
  water surface (Build mode's ghost, glasses) is hidden by it.
- **Leaves have holes**, and no longer hide the blocks behind them.
- **The see-through pipeline** is used for the soft cutaway only; water has its own
  shader, so going under water no longer switches every block over.
- **The pickers** offer every shape in every material. The God tools have a list for
  each (one picker for all of them since step 4).
- **Tree trunks are `wood`**: the editor's set has no `oak` or `birch`.

### Step 3: the old blocks are gone (2026-12-29)

- **Deleted**: `blocks/` (115 files, 19 MB), `block_registry.gd` and the
  `cel_blocks*` shaders. What the block shaders still used of those, the light and the
  cutaway settings, is in `voxel_blocks.gdshaderinc`. Four pictures (indoors, under
  water, the lake, a tree) are the same to the pixel before and after.
- **Stairs and ramps are walkable**: `tools/walk_test.gd` (headless, about 10 s) drives
  the player up and down both, all four ways, walking and running; over a gable and
  slabs; and up every staircase in three generated towns. The old blocks gave the same
  results.
- **Fixed: the player shot up stairs and ramps** (owner's go-ahead, 2026-12-29), 4 m
  in 0.12 s, walking or running. It was older than the rework. A slope halves the speed
  over the ground, which `player.gd` took for being stopped by a ledge, so
  `_try_step_up` lifted it a step every tick. It now lifts only at a wall
  (`is_on_wall()`). 4 m up takes 1.27 s walking and 0.63 s running, about half the
  speed on the level; `walk_test.gd` checks it.

### Step 4: the editor (2026-12-29)

- **One picker** (`scripts/block_picker.gd`, a `PopupPanel`) for Build mode's Tab and the
  God tools Surface Paint and Wall: shapes on the left, materials on the right, each
  with a picture and a name, the chosen ones in a yellow frame. It stays open after a
  click, so both can be picked; a click outside, Esc or Tab closes it. That closing
  click does nothing else (Godot passes it on, so a shade takes it).
- **Shape pictures** are drawn from the shapes themselves, once, by one `SubViewport`
  (`ShapeRegistry.get_icon()`), so a new shape gets its own.
- **Surface Paint changes Both, only the Material, or only the Shape.** What it leaves
  alone is grayed out. With one of the two, each block keeps its turn as well.
- **Surface Paint paints walls**: a click on a block's side paints the face of that
  wall. Before, it only ever reached the top block of each column. Checked by
  `tools/paint_test.gd` (headless).

### Step 5: the map generator (2026-12-29)

`map_generator.gd` names every block by its shape and its material
(`Blocks.of("cube", "grass")`); step 2 had already put the old names through a stand-in.
The maps are the same, block for block and turn for turn: ten seeds, which between them
have every building style, both kinds of roof and both trees. So `GEN_VERSION` stays.
The old names are left only in `old_blocks.gd`, for opening maps saved before the rework.

### Step 6: tuning the materials (2026-12-29)

- **The size of a texture is not tuned.** Every texture is drawn at real-world scale,
  128 pixels to a meter: 512 pixels over 4 m, on blocks of 1 m (owner, 2026-12:
  "Things like bricks should be drawn to real brick scale"; VoxelCharacterMaker's
  `docs/TEXTURES.md`). So `world_size` is 4, which all 28 materials have, and a brick
  comes out 22 cm long. A different `world_size` makes the picture the wrong size for
  the world. Bigger sizes were suggested here by eye, before that was read, and were
  wrong. The design's "tune `world_size` by eye" is out of date for the same reason.
- **The shade that differs from block to block** is built (step 1). `variation` stays
  as exported (0.15; none on sand, snow and water): even 1.0 is hardly seen but on
  concrete, which it checkers.

### Decided

- **Stand-ins for the retired shapes** (owner, 2026-12-29), in old maps
  (`old_blocks.gd`) and in the generator: `stairs-2` is `stairs-4`, and `opening` is an empty
  cell, so windows are holes.

- **`opening` and `stairs-2` were retired on purpose** (owner, 2026-12). Remove
  them from this game — the map generator, the block registry (including the
  `.opening` box collision) and `blocks/` — and do not bring them back. In the
  generator today `opening` is every building's window block and `wood.stairs-2`
  the stairs inside buildings (the design's section 8 lists them). The demo map is
  scratch, so those uses are removed, not replaced like for like.
- **`octagon` is now `octagon-full`.** Today it is `oak.octagon`, the tree trunks.
- **Old maps do not matter** (owner, 2026-12-29: "Old maps are irrelevant, all maps
  are being remade"). This was missed when step 2 was built, so the game has a loader
  for v2 maps that nothing needs.

### Checked on 2026-12-04

- **Orientation agrees.** In PrismCraft's export, `ramp` and `stairs-4` rise
  toward +X and the `gable` ridge runs along Z, as in the old `blocks/` and as
  `map_generator.gd` assumes. Placement code needs no change. VoxelCharacterMaker's
  export agrees (checked 2026-12-28).
- **The 4.7 glTF warning is gone at the source.** VoxelCharacterMaker's export
  declares `byteStride` (checked 2026-12-28), so the verbose-only warning goes with
  `blocks/`.
- **Stand-in art lives only in `blocks/`** for 27 of 30 materials (as vertex
  colors). No longer needed (2026-12-28): the editor's 28 starter textures were
  drawn new, not taken from it.
- The design's other statements about this repo were checked against the code;
  what was out of date is corrected there and listed at its top.

### Watch out for

- **Collision comes from this repo, not the editor.** `ShapeRegistry.get_collision()`
  gives a box for `cube`, a hand-built wedge for `stairs-*` (stair
  meshes have riser lips a capsule cannot climb), and a convex hull otherwise.
  Convex hulls are derived from the mesh, so new geometry changes collision —
  run `tools/walk_test.gd` after bringing in new shapes.
- **Chunks are built with Godot's server calls** (2026-12-29,
  [`native-features.md`](native-features.md)). When step 2 changes the group key, keep
  the rest of `chunk_node.gd` as it is: the search over the raw bytes, one
  `MultiMesh.buffer` per group (custom data adds four floats a block to it) and one
  `PhysicsServer3D` body per chunk with no collision nodes.
- **The cutaway stays.** Blocks run an opaque shader and switch to a translucent
  twin while the indoor cutaway or underwater reveal shows (`player.gd` calls
  `MaterialRegistry.set_translucent_pipeline()`). The design's render passes do not
  replace that; each pass still needs it (design, sections 4 and 6).
- `project.godot` declares the shader globals the block shader reads
  (`voxel_cutaway`, `voxel_player_pos`, `voxel_cut_height`, `voxel_cut_radius`,
  `voxel_cut_soft`, `voxel_water_reveal`). Keep them in step with the shader.

## Phase 2 — Copy the character system in; the player becomes a `GameCharacter` (done)

VoxelCharacterMaker's `core/`, `runtime/`, `assets/lowpoly/`, `assets/sweep/` and
`assets/materials/` are copied into this repo **at the same paths**, and the
player's body is one of its `GameCharacter`s. The copy is of commit `dbdbf87`
(VoxelCharacterMaker's main, 2026-12-29); `CHARACTER_SYSTEM_VERSION` always has the
commit. Earlier copies: `c5617c7` (the first), `994be22` (the ankle joint),
`51cd476` (the game file), `12ed8b4` (the starter textures), `0c648f2` (Godot plays
the clips).

What came in with `07f976b`, since `0c648f2`:

- **Characters take the world's light:** sun, shade, cast shadows and lamps
  (`GameCharacter.world_light`, on by itself). In the shade of a building the player
  now goes cool and dim as the blocks do. In the sun it is a little brighter than
  the blocks beside it, as they leave out the sun's strength (1.2).
- **Godot's `AnimationTree` plays the clips**, where it was an `AnimationPlayer`.
  Checked by driving the player through every state in the old copy and the new: the
  same path, the same states, no bone more than a few mm off once a shift of one or
  two frames is allowed for (the new one is ahead). 30 characters running cost
  0.58 ms a frame, 0.54 before, the same day.
- **There, but not used by the game yet:** a clip over another (`play_over`), moments
  in a clip such as a footstep (`moment`), characters built on another thread
  (`setup_later`), and held items that hang on the hand (`hold`, `hold_later`).

No change to `player.gd` was needed.

What came in with `0c648f2`, since `12ed8b4`:

- **Godot plays the clips** (`AnimationPlayer`), from animations worked out ahead by
  `runtime/clip_baker.gd`. No script runs each frame while a character moves.
- **A new face is one small mesh swapped for another**, not the whole figure built
  again (0.006 ms, was 20 to 23, by its own notes).
- **Characters blink by themselves**, every 2 to 6 seconds; `blinks = false` turns it
  off for one.

What came in with `12ed8b4`, since `51cd476`: the 28 starter textures
(`assets/materials/`, a folder new to the sync), which a new game file's materials
are made from. Nothing in the character code changed that the game uses; the
player drives as before.

What came in with `51cd476`, since `994be22`:

- **The game file.** The wardrobe file is now a game file, a `.chargame` (a ZIP of
  `game.json` and the game's animation clips); `Wardrobe` is `GameFile`,
  `load_wardrobe` is `load_game`, `wardrobe_path` is `game_path`. An old wardrobe
  JSON still opens, with the starter clips.
- **Look:** heads drawn at 90%, new body shapes (a third body type, androgynous; a
  child; a scale of -2 to 2), hands that turn at the wrist, a shoulder shrug, hair
  and ponytails that swing, skin marks, age lines, more ears, eyes and facial hair.
- **Clips from motion files:** the 22 Mixamo clips the old body had, fitted to these
  bodies, are in the starter game file (`assets/lowpoly/animations/`) and play by
  name (`play("running")`). The player still plays the six keyed clips.
- **New pieces for the world**, copied but not used by the game yet: archetypes
  (`setup_rolled`: a villager rolled from a number), aiming an item held in both
  hands, sitting on and standing at an object's spot, the sweep board, the static
  sign and portraits. Objects and signs come from the editor's export; nothing
  places them in the world yet.
- **A check there that this copy stands alone.** At `b87b993` the copy did not
  compile here: `core/object_glb.gd` called the editor's `BlockThumb`. Fixed in
  `3eaa252`, which also added tests in VoxelCharacterMaker that compile `core/`
  and `runtime/` without `editor/`.

### Copying it in again

The copies are read-only here. A fix goes to VoxelCharacterMaker, is committed
there, and is copied in again (`CLAUDE.md`). From this project's folder, with only
Godot and git:

```bash
godot --headless --path . --script res://tools/sync_character_system.gd -- ../VoxelCharacterMaker
```

The folder is a VoxelCharacterMaker checkout; a commit can follow it (default: what
it has checked out). The tool:

- takes the files from git at that commit (`git archive`), so changes there that
  are not committed are never copied;
- copies the four folders (`assets/sweep/` holds the sweep board's sounds), `.uid`
  and `.import` files included, and deletes files in them here that the source no
  longer has;
- writes the commit to `CHARACTER_SYSTEM_VERSION`;
- changes nothing at all if the source cannot be read in full, and refuses this
  repo itself as the source.

After a copy, let Godot see new classes: open the editor once, or
`godot --headless --path . --import`.

### The player

`scripts/player.gd` builds a `GameCharacter` while the game runs:

- **Exports** `game_path` (`""` = the character system's starter game file) and
  `character_id` (`traveler` for now). The game's own game file goes in
  `characters/` once one is made in VoxelCharacterMaker's editor; then set
  `game_path` to it. Its animation clips are the ones played.
- **Feet** go on the bottom of the collision capsule, read from the `Collision`
  node, so they follow the capsule if it changes. The node's origin is still 0.15 m
  above the floor, as before; nothing in the movement code changed.
- **Facing.** `GameCharacter` faces -Z. Third person now turns the node's -Z toward
  the movement (it turned +Z before, which suited the Mixamo body). First person
  was already -Z forward, so switching to it now looks where the character faced.
- **Six states:** idle, walk, run, jump, fall, land. Jump plays at takeoff, fall in
  the air (after 0.12 s, so a frame off a slope or a step down shows nothing), land
  on touching down, then a 0.2 s blend into idle, walk or run. Which of those is
  chosen by velocity (above halfway from the walk's speed to the run's it runs, above
  0.5 m/s walks).
- **The clips are the motion-file ones** (owner, 2026-12-28, after a side-by-side
  video against the keyed clips): `idle_2`, `walking`, `running`, `jumping_up` and
  `falling_idle`, from the game file in use. Each state's clip is an export in the
  player's Clips group, so another (`idle_3` to `idle_6`, or a keyed one: `idle`,
  `walk`, `run`, `jump`, `fall`) is a change in the Inspector. A name the game file
  does not have falls back to the keyed clip, with a warning.
- **Two landings** (owner, 2026-12-28: "Hard on big falls"). The keyed `land`
  (0.4 s) after an ordinary drop or jump; `hard_landing` (2 s, on all fours) after
  a fall of `hard_fall_height` or more, 2.5 m, measured from where the player left
  the floor to where it lands, so a jump's own height does not count. Walking or
  jumping off 3 blocks plays `hard_landing`; off 2 blocks, the game's start
  (0.85 m) and a standing jump play `land`. Walking off 3 blocks measures 2.90 m,
  as the floor snap holds the first 10 cm, which is why the threshold is 2.5 and
  not 3.
- **Walk and run play at the player's real speed**: how far it really moved over
  the ground (walls, step-ups and slopes included), times the clip's length,
  over `GameCharacter.cycle_distance()`.
- **First person** hides the character, as it hid the old body.
- **Shading** is the character system's own shader, as it is. It takes the
  world's light since `07f976b`.

**Faster without hurried legs (2026-12-29).** The owner found 1 and 2.5 m/s the only
speeds that looked right, and too slow to play. The game now walks at 2 m/s and runs
at 5. The walk and run clips take strides 60% longer (a setting of the clip, on
VoxelCharacterMaker's Animations tab). In a run the game adds a 14 degree forward lean (the owner's choice) from the
waist (`scripts/run_lean.gd`, a Godot `SkeletonModifier3D`: the feet stay where the clip
has them) and lets the feet slide 15% of the way. Both have a slider in the Movement
panel. Past about 6 m/s the legs hurry again; that wants a recorded sprint.

**Weight in starting, stopping and turning (2026-12-30).** Speed is gained and lost at
20 m/s each second (60 before), so a run takes a quarter of a second to reach or stop.
Let go of a run and the character skids to a stand (`run_to_stop`); steer back the way it
came and it braces with the start of that clip, still facing ahead, then spins and pushes
off (`Skid` in `scripts/player.gd`). Steering ends a stop at once, and a jump ends any of
them. Walking has none of this, nor has first person.
`tools/walk_test.gd` checks all three.

**The jump (2026-12-30).** Held, it rises 2.1 m as before; let go on the way up, gravity
is stronger until the top, and a tap reaches 1.1 m, enough for one block. The button
counts 0.12 s before landing and 0.1 s after running off an edge. Steering in the air has
its own rate. Landing while steering goes straight on into the walk or run: the landing
clip slid along for 2 m before (a hard landing's for 10 m; now cut after 0.4 s). Not
built: a long jump, a side flip out of the turnaround; both want clips of their own.

**Edges are caught and climbed (2026-12-30).** Falling past an edge while steering at its
wall, the player catches it (`scripts/ledge.gd` finds it with ray and shape queries).
Steering on at the wall, or a jump, climbs; letting go of the keys hangs; steering away
drops. A full jump reaches the top of a 3-block wall, not of a 4-block one. Third person
only. There are no clips made for it: Godot's `TwoBoneIK3D` puts the hands on the edge
(`scripts/ledge_hands.gd`), `scripts/hanging_legs.gd` lets the legs dangle over `idle`,
and the end of `hard_landing` gets the player up. `hang_clip` and `get_up_clip` on the
player take clips made for it; with a hanging clip, `hanging_legs.gd` can go. See below for moving
along an edge.

**A big fall is rolled out of (2026-12-30).** Landing from more than `hard_fall_height`
(2.5 m) while steering plays the rolling part of `falling_to_roll` (0.1 to 1.15 s of it) at
twice its speed, and goes on into the run. It rolls the way the player faces, at 4 m/s or
more, and turns less than a run does; a jump ends it. Not steering, or in first person, the
hard landing is as it was. A cape or a ponytail goes into the floor for a moment.

**The camera follows smoothly (2026-12-30).** It was locked to the player, so that the world
went down when the player jumped. Now it keeps the height of the floor jumped from, eases
to a new one, and never lets the player near the top or bottom of the screen; over the
ground it trails by 0.1 s. A player put somewhere else is gone to at once. Three sliders in
the Camera Tuner (L), one a look ahead that is off, save to `scenes/camera_follow.tres`.
`Camera3D` has no smoothing of Godot's to use (`Camera2D` has), so `camera_rig.gd` does it.

**People walk about town (2026-12-30).** Twelve villagers, rolled from the starter game
file's "villager" archetype, others each time the game starts. Each goes to a place within
32 m of the middle of town, stands there 2 to 8 seconds and goes to another, at 0.9 to
1.5 m/s. How many, which kind and how far are set on `Townsfolk` in `scenes/main.tscn`.

- The way there and keeping clear of each other are Godot's: `scripts/walkable.gd` bakes a
  navigation mesh from the blocks when the game starts and after they change, off the main
  thread, and each person has a `NavigationAgent3D` (`scripts/townsperson.gd`).
- They wait for the player to get out of the way, and cannot be walked through. They are on
  physics layer 2: what looks for blocks (an edge to grab, the building tools) asks for
  layer 1 only.
- Somebody walled in, or on ground that is taken away, is put somewhere else in town.
- They are built on other threads, and cost about 1 ms a tick for all twelve on the cloud
  container. Drawing them was not measured: it has no graphics card.
- `tools/townsfolk_test.gd` follows them for 90 seconds of the game. The people are left out
  of `walk_test.gd`.
- Not built: talking, homes, a day's routine, opening the way for somebody in a doorway.

**Along an edge, and up beside a wall (2026-12-30).** Hanging, steering along the edge moves
along it at 0.75 m/s, hand over hand (`LedgeHands.follow`), as far as the edge goes on as
high with room to stand on it, and around square corners, outside and inside ones. The edge is
a line that bends there, and the body and both hands go along it (`Ledge.point`, `hang`);
holding one key goes all the way around a house. It slows at an outside corner to 40 %, and
hangs closer and 8 cm higher, for the arms to reach around. A cut as small as a chamfered
block's is reached across; it stops at deeper ones and slanted faces (`cross`), and where the
next wall is higher or lower. The villager archetypes' hands were not measured; the elder's
come up to 11 cm off the edge at an outside corner. What was steered as the edge was caught still means "climb" until it changes, so that running at a wall aslant
climbs. In the air facing a wall, the player stretches up along it with its hands on it
(`_stretch_up` in `player.gd`): the hunched jump and fall put its head half a meter into
the wall. Left: standing pressed against a wall, the face is still up to 14 cm in it.

Kept as it was: movement and acceleration, `floor_max_angle`/`floor_snap_length`,
the `_try_step_up` ledge climb, first/third-person switching, the cutaway and
water-reveal globals, and `walk_speed`/`run_speed`. (Speeds, turning and the jump are in
`scenes/player_movement.tres` since 2026-12-29: the owner sets them with the Movement
panel, M in the running game, whose Save writes that file.)

Removed: `bodies/` (the Mixamo body and its 22 clips), the hand-built skinning and
its 27 bone names and inverse bind matrices, the `.dae` clip loading, and applying
`cel.gdshader` to the body.

### Measured (again at `51cd476`)

The four starter characters, and each of the twelve bodies (three body types, each
slim, average, heavy and short) and the child with the traveler's look on it, at
rest and through the six clips. Heights include the traveler's hair. Every head is
drawn at 90% since VoxelCharacterMaker's `96bf49f`, so figures are 7 cm shorter than
at `994be22`.

| | Full-size bodies (9) | Short bodies (3) | Child | Capsule |
|---|---|---|---|---|
| Height, with hair | 1.72 m (was 1.79) | 1.47 m (was 1.54) | 1.39 m | 1.70 m |
| Chest, bare, width × depth | 0.30–0.61 × 0.23–0.39 m | 0.46–0.58 × 0.31–0.36 m | | 0.70 m across |
| Head width | 0.73 m | 0.73 m | 0.65 m | |
| Walk / run cycle | 0.85 / 1.37–1.43 m | 0.57 / 1.09–1.11 m | 0.64 / 1.03 m | |

- **The capsule fits the torso of every body.** The widest chest (heavy masculine,
  0.61 × 0.35 m) reaches 0.36 m from the center at its corners, against a 0.35 m
  radius, as before.
- **The head now rises 2 cm above the capsule** on the full-size bodies (it was
  9 cm), and is 0.73 m wide against 0.70 m. Short bodies have 23 cm of room above,
  the child 31 cm.
- **A character's scale** (-2 to 2, 4% a step) changes this: the traveler is
  1.58 m at -2 and 1.85 m at +2, 15 cm above the capsule, and its head is
  0.67–0.79 m wide. The player is at 0.
- **Arms, hair and clothes reach out of it**, as expected: up to 0.63 m from the
  center at rest (the short masculine body, dressed as the traveler) and 0.90 m in
  the fall and land clips (the farmer).
- **Clips at 6 and 12 m/s.** One `walking` cycle carries the traveler 0.77 m in
  1.03 s and one `running` cycle 1.31 m in 0.70 s, so at 6 and 12 m/s the walk plays
  at 8.1 times its own pace and the run at 6.4 (the keyed walk and run: 7.1 and 6.1).
  `walk_speed` and `run_speed` are the owner's to set.
- **The planted foot** drifts 0.42 m/s walking at 6 m/s and 0.92 m/s running at
  12 m/s (7% and 8%; the keyed clips 2% and 5%). Measured from the clip the
  animator is playing, as `cycle_distance` measures it.
- **Feet on the ground:** standing, walking, running and landing, the lowest corner
  is at most 3 mm under the floor on the full-size bodies. The short bodies and the
  elder reach 1.3–1.9 cm under it in the run, as they did before (1–2 cm at
  `994be22`). The jump clip reaches lower, in the air only. In the motion landings
  the figure goes into the floor: a hand 13.6 cm under it in `hard_landing`, the back
  and cloak 35 cm in `falling_to_roll`, because a clip is stood on the ground by the
  foot it stands on and these put the weight on the hands or the back. That rule is
  the character system's.
- **What a character costs** (on this container's processor, which is slower than
  the owner's): building one takes about 260 ms, once; it is then two skinned meshes
  (the traveler: 1,974 triangles) on 30 bones, and is never built again while it
  plays. Since `0c648f2` Godot turns the bones, about 0.013 ms a character a frame
  (it was 0.5 to 0.8 of script), the graphics card bends the mesh, and the face is a
  third small mesh. Other clothes rebuild the figure (about 270 ms).

### To watch

- **Many characters at once** is no longer held back by the clips: Godot plays them
  since `0c648f2` (2026-12-29; `tools/bench_native_animation.gd`). 30 characters
  running cost 0.4 ms a frame here, against 16.3 before (0.013 against 0.54 ms each).
  What is left is building each one (about 0.2 s) and drawing it.
- **A clip is worked out the first time it plays**, up to 78 ms in one frame here for
  the player's first walk. `player.gd` does its seven, and the shut eyes of a blink,
  while the game loads (`_prepare`): no frame above 1.4 ms after that, for about 0.4 s
  more at the start. Anybody else who joins the world needs the same
  (`GameCharacter.prepare_clips`, `prepare_faces`).
- **Idle to walk blends faster than it did:** in about 0.07 s, not 0.2. A blend is
  counted in the clip's own time, and the walk starts slow and speeds up to 8 times its
  own pace. No bone turns faster in it than in a stride. If it ever shows, the fix is
  in VoxelCharacterMaker (`RigAnimator`).
- **The motion-file clips** ("running", "jumping_up", "hard_landing", "run_to_stop",
  the turns and the idles) are in the starter game file and play by name. The
  player uses five of them, and the keyed `land` (owner, 2026-12-28).
- **A hard landing plays whole: 2 s, on all fours.** It does not travel, so a
  player who moves on after a big fall slides along bent over for the rest of it.
- While control is off (a file dialog open), the clip that was playing keeps
  playing, as the Mixamo clips did.

## Phase 3 — New animation clips (done)

**Done, in VoxelCharacterMaker** (commit `c5617c7`; every clip was keyed again for
the ankle in `6ef9484`). The game's six clips are
`idle`, `walk`, `run`, `jump`, `fall` and `land` (`runtime/animations.gd`). They are
part of the character system, so they arrive with the phase 2 copy. Since 2026-12 a
game's clips also live in its game file, made from motion files on the editor's
Animations tab. This repo does not author or store character animations.

## Phase 4 — Cleanup (done 2026-12-29)

- **The project is named `ActionAdventureVoxel`**, as the repo is. Godot keeps saved
  maps in a folder named for the project, so `project.godot` holds it to the old one
  (`custom_user_dir_name`: `app_userdata/Voxel Action RPG Prototype`): maps saved
  before the rename still open. On Linux that folder's `godot` is lower case, hence the
  second line. Tried on Linux only.
- **`README.md` is written new.** The owner's build order for gameplay, from the old
  one, is kept in it.
- **Gone, as nothing used them:** `shaders/cel.gdshader`, the `editor_toggle`
  key (E), and three functions and a constant of the block code. (`ghost.gdshader` went
  too, by mistake, and is back: Build mode's preview uses it. `MaterialRegistry.make`
  puts shader names together, so a search for a file's name does not find its use.)
- **Kept: `old_blocks.gd`** and the part of `voxel_save.gd` that calls it. They open maps
  saved before 2026-12-29. They go when the owner has no such maps left.
- `bodies/` and the Mixamo-era skinning code went in phase 2.

**Found, and left as it is (owner, 2026-12-29: no need, as no other saved town is
ever overwritten):** the starting town, `maps/world.vxel`, is made
again and saved over at the start when `GEN_VERSION` or the generator's settings have
changed (`voxel_world.gd`, `_ready`). Blocks the owner put in it are lost then, without a
word. Maps saved under another name are safe.

---

## Notes from the 4.7 upgrade

Measured by importing the project under both 4.3 and 4.7 and comparing the results,
not from release notes.

**Nothing needed fixing.** No script, scene or shader change. The 4.7 editor opens
the project with no errors, no warnings and no deprecations; the game runs, and
Forward+ comes up on a real Vulkan device.

What is different:

1. **`.uid` files are new and are now committed.** Godot 4.4 added a `.uid`
   sidecar per script; there are 31. They are in version control on purpose — the
   editor writes `uid://` references into scenes it saves, and uncommitted `.uid`
   files would mean a different UID in every clone. Today's scenes still reference
   scripts by path, so nothing depends on them yet.
   The 139 `*.import` files are committed for the same reason: each carries its
   asset's UID, and they pin the import settings 4.7 generates (notably
   `gltf/naming_version=2`), so every clone imports identically instead of from
   scratch. Before this they were never in version control.
2. **Block meshes have fewer vertices, and identical triangles.** 21 of the
   45-degree shapes (`diagwall`, `diamond`, `ramp`, `gable`, `octagon-half`) import
   with 10-20% fewer vertices — `brick-grey.diagwall` goes from 6,196 to 4,913.
   This is index deduplication, not a geometry change: an order-independent
   fingerprint over every triangle's positions, normals and vertex colors is
   **identical** between 4.3 and 4.7, as is the surface format. Triangle counts,
   collision shapes and the registry's derived meshes are unchanged. Nothing looks
   different; the meshes are just better indexed.
3. **A new verbose-only glTF warning.** 4.7 prints "Buffer view byte stride should
   be declared for vertex attributes. Assuming packed data and reading anyway." —
   464 times on a full import, and only with `--verbose`. 4.3 printed it zero times.
   It is harmless, and the fingerprint above proves the data is read correctly. The
   fix belongs in the exporter: **PrismCraft should declare `byteStride` on its
   glTF buffer views**. It does now (PrismCraft `1e6f8ae`, 2026-12); the warning
   goes once phase 1 re-exports the shapes.
4. **Pre-existing and unchanged:** the Collada importer emits "Joint has no rest"
   732 times for `bodies/`, in 4.3 and 4.7 alike. Phase 2 removed `bodies/`, and
   with it the warning.
5. The player's skeleton is **bit-identical** across the upgrade — bone count,
   names, order and rest transforms, the skinned mesh, and every animation's length,
   track count and loop mode. `player.gd`'s hardcoded bone list still lines up, so
   the character looks and animates exactly as it did on 4.3.
