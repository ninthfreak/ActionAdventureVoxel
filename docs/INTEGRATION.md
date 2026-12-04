# Integration plan: bringing in VoxelCharacterMaker and PrismCraft

This repo is the game. The characters come from **VoxelCharacterMaker**, the block
shapes from **PrismCraft**. This is the phased plan for adopting both, and where it
stands. See `../CLAUDE.md` for who owns what.

## Status at a glance

| Phase | What it does | Status |
|---|---|---|
| 0 | Get ready: Godot 4.7, ownership written down | **Done** |
| 1 | The block rework: PrismCraft v2 shapes, materials of our own ([design](voxel-renderer-rework.md)) | **Not started** — its own session |
| 2 | Copy the character system in; player becomes a `GameCharacter` | **Done** (copy now at VoxelCharacterMaker `994be22`) |
| 3 | New animation clips | **Done, in VoxelCharacterMaker** (`c5617c7`) |
| 4 | Cleanup | **Optional, not started** |

Phases 1 and 2 are each a session of their own. Do not start either while doing the
other: they touch the same scene from opposite ends.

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

The upgrade was clean: no code, scene or shader change was needed. What did change,
and what to watch, is in "Notes from the 4.7 upgrade" at the bottom.

## Phase 1 — The block rework: PrismCraft v2 shapes, materials of our own

**The design is [`docs/voxel-renderer-rework.md`](voxel-renderer-rework.md).** Read
it first, all of it. This section says only where phase 1 stands, the order to do
it in, and what has been decided or checked since.

**The format changed underneath us.** v1 files carried their textures; v2 is
**shapes only — no UVs, no textures, no vertex colors**. PrismCraft's README is the
contract; this repo must stop expecting anything else.

In the design, **shapes and materials are separate.** A shape is one mesh from
PrismCraft, geometry only; a material is a tiling PNG of ours with a small JSON
record; a placed block is a shape, a material and a rotation. There are no
`<material>.<shape>.glb` files any more: shapes go in `shapes/` under their
PrismCraft names (`cube.glb`, `slab-half.glb`), materials in `materials/`, and the
shape set is whatever files are in `shapes/`, never a list in code.

What this repo has today, and why it has to change:

- `blocks/` holds 115 **v1** exports, one per material and shape, that bake each
  32x32 texture *as geometry*: a cube is 1,272 to 9,132 triangles, against 12.
- `addons/voxel_engine/block_registry.gd` works around that at load time
  (`_adopt_textured_mesh`, `_build_cube_proxy`, or the raw vertex-colored mesh).
  With v2 files none of these apply: there is no texture to adopt and no vertex
  color to extract.

### Build order

The design's own steps (its section 10), in this order. Each ends in a game that
runs; stop and report at each one. (The design calls these phases too; here they
are steps of phase 1.)

1. **Prove the shader.** One cube, three material PNGs, a `Texture2DArray`,
   world-space UVs, an 8x8 wall of mixed materials in one MultiMesh. A gate:
   everything else depends on it, and nothing else starts first.
2. **Data model.** `ChunkData` as three arrays (shape, material, rotation), the
   new MultiMesh group key, save format v3, a loader for today's v2 saves.
3. **Full shape set.** Every shape PrismCraft exports, into `shapes/`. Collision
   from the shape alone; re-check that stairs and ramps are walkable. Delete
   `blocks/`, the v1 workarounds and `docs/prismcraft-export-spec.md`.
4. **Editor.** Two independent pickers (shape, material), texture swatches,
   paint modes (both, material only, shape only), a text label on every entry.
5. **Map generator.** The `legacy()` shim first, an identical map, then explicit
   constants.
6. **Repetition breaking and tuning.** Per-block hash jitter; tune each
   material by eye.

### Decided

- **`opening` and `stairs-2` were retired on purpose** (owner, 2026-12). Remove
  them from this game — the map generator, the block registry (including the
  `.opening` box collision) and `blocks/` — and do not bring them back. In the
  generator today `opening` is every building's window block and `wood.stairs-2`
  the stairs inside buildings (the design's section 8 lists them). The demo map is
  scratch, so those uses are removed, not replaced like for like.
- **`octagon` is now `octagon-full`.** Today it is `oak.octagon`, the tree trunks.

### Still open, for the owner

At the top of the design: what a v2 save's retired-shape blocks become on load,
and the texture resolution (512 is only the design's example).

### Checked on 2026-12-04

- **Orientation agrees.** In PrismCraft's export, `ramp` and `stairs-4` rise
  toward +X and the `gable` ridge runs along Z, as in the old `blocks/` and as
  `map_generator.gd` assumes. Placement code needs no change.
- **The 4.7 glTF warning is fixed at the source.** PrismCraft now declares
  `byteStride` (its commit `1e6f8ae`), so the verbose-only warning goes once the
  shapes are re-exported from it.
- **Stand-in art lives only in `blocks/`** for 27 of 30 materials (as vertex
  colors). Extract what is wanted as PNGs before step 3 deletes it.
- The design's other statements about this repo were checked against the code;
  what was out of date is corrected there and listed at its top.

### Watch out for

- **Collision comes from this repo, not PrismCraft.** Today `get_collision_shape()`
  gives a box for `.cube`/`.opening`, a hand-built wedge for `.stairs*` (stair
  meshes have riser lips a capsule cannot climb), and a convex hull otherwise.
  Convex hulls are derived from the mesh, so new geometry changes collision —
  re-check that stairs and ramps are still walkable.
- **The cutaway stays.** Blocks run an opaque shader and switch to a translucent
  twin while the indoor cutaway or underwater reveal shows (`player.gd` calls
  `BlockRegistry.set_translucent_pipeline()`). The design's render passes do not
  replace that; each pass still needs it (design, sections 4 and 6).
- `project.godot` declares the shader globals the block shader reads
  (`voxel_cutaway`, `voxel_player_pos`, `voxel_cut_height`, `voxel_cut_radius`,
  `voxel_cut_soft`, `voxel_water_reveal`). Keep them in step with the shader.

## Phase 2 — Copy the character system in; the player becomes a `GameCharacter` (done)

VoxelCharacterMaker's `core/`, `runtime/` and `assets/lowpoly/` are copied into
this repo **at the same paths**, and the player's body is one of its
`GameCharacter`s. The copy is of commit `994be22` (VoxelCharacterMaker's main,
2026-12, with the ankle joint from `6ef9484`: thirteen body parts, each foot
turning on its own); `CHARACTER_SYSTEM_VERSION` always has the commit. It was first
copied at `c5617c7`, before the ankle.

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
- copies the three folders, `.uid` files included, and deletes files in them here
  that the source no longer has;
- writes the commit to `CHARACTER_SYSTEM_VERSION`;
- changes nothing at all if the source cannot be read in full, and refuses this
  repo itself as the source.

After a copy, let Godot see new classes: open the editor once, or
`godot --headless --path . --import`.

### The player

`scripts/player.gd` builds a `GameCharacter` while the game runs:

- **Exports** `wardrobe_path` (`""` = the character system's starter wardrobe) and
  `character_id` (`traveler` for now). The game's own wardrobe file goes in
  `characters/` once one is made in VoxelCharacterMaker's editor; then set
  `wardrobe_path` to it.
- **Feet** go on the bottom of the collision capsule, read from the `Collision`
  node, so they follow the capsule if it changes. The node's origin is still 0.15 m
  above the floor, as before; nothing in the movement code changed.
- **Facing.** `GameCharacter` faces -Z. Third person now turns the node's -Z toward
  the movement (it turned +Z before, which suited the Mixamo body). First person
  was already -Z forward, so switching to it now looks where the character faced.
- **Clips:** idle, walk, run, jump, fall, land. Jump plays at takeoff, fall in the
  air (after 0.12 s, so a frame off a slope or a step down shows nothing), land on
  touching down, then a 0.2 s blend into idle, walk or run. Which of those is
  chosen by velocity, with the old thresholds (above 0.7 × `run_speed` runs, above
  0.5 m/s walks).
- **Walk and run play at the player's real speed**: how far it really moved over
  the ground (walls, step-ups and slopes included), times the clip's length,
  over `GameCharacter.cycle_distance()`.
- **First person** hides the character, as it hid the old body.
- **Shading** is the character system's own shader, as it is. `cel.gdshader` is not
  applied to it (and is kept, though nothing uses it now). The character does not
  react to the world's light yet; shading is to be decided later.

Kept as it was: movement and acceleration, `floor_max_angle`/`floor_snap_length`,
the `_try_step_up` ledge climb, first/third-person switching, the cutaway and
water-reveal globals, and `walk_speed`/`run_speed`.

Removed: `bodies/` (the Mixamo body and its 22 clips), the hand-built skinning and
its 27 bone names and inverse bind matrices, the `.dae` clip loading, and applying
`cel.gdshader` to the body.

### Measured (phase 2, again after the ankle)

All eight bodies, the five heads, and the four starter characters dressed, at rest
and through every clip. Full-size bodies are 1.75 m bare, short ones 1.50 m.

| | Full-size bodies (6) | Short bodies (2) | Capsule |
|---|---|---|---|
| Height, bare / with hair | 1.75 / up to 1.79 m | 1.50 / up to 1.54 m | 1.70 m |
| Chest, width × depth | 0.30–0.61 × 0.26–0.39 m | 0.46–0.58 × 0.36–0.37 m | 0.70 m across |
| Head, width × depth | 0.67–0.75 × 0.585 m | the same heads | |

- **The capsule fits the torso of every body.** The widest chest (heavy male,
  0.61 × 0.38 m) reaches 0.36 m from the center at its corners, against a 0.35 m
  radius.
- **The head is taller and wider than the capsule on the full-size bodies.** It
  rises 5 cm above the capsule bare and 9 cm with hair, and the heads are 0.67–0.75 m
  wide against 0.70 m. The short bodies have 16–20 cm of room above.
- **Arms, hair and clothes reach out of it**, as expected. Dressed and at rest,
  the widest is 0.93 m across (the farmer) and the traveler's ponytail and cloak
  reach 0.53 m behind the center. The fall and land clips raise the arms to
  0.89 m from the center.
- **Clips at 6 and 12 m/s.** One walk cycle carries a full-size body 0.85 m
  (short: 0.57 m); one run cycle 1.37–1.43 m (short: 1.09–1.11 m). At speed 1 that is
  about 0.85 m/s walking and 2.0 m/s running, so at 6 and 12 m/s the traveler's
  walk plays 7.1 times its own pace and the run 6.1 times. `walk_speed` and
  `run_speed` are the owner's to set. (Before the ankle a walk cycle was 1.09–1.12 m
  and the walk played at 5.5 times: the heel strike and the push off the ball
  changed where the foot is planted.)
- **The planted foot** drifted about 0.12 m/s walking at 6 m/s and 0.64 m/s running
  at 12 m/s (2% and 5% of the speed; before the ankle, 8% and 6%), measured on the
  foot each clip stands on, as `cycle_distance` measures it. At these speeds a walk
  cycle is about 8 frames, so that is a thin sample; check again at the final
  speeds.
- **Feet on the ground:** standing, walking, running and landing, the lowest corner
  of the figure is at the floor (0.000 m; 1 mm under it at most). Before the ankle,
  a foot reached 2–9 cm under the floor mid-stride, because a foot with no ankle
  dipped its toe whenever its shin leaned back. The jump clip still reaches up to
  12 cm below where the feet stand at rest, but only in the air.

### To watch

- Landing while running plays the whole 0.4 s land clip, which does not travel,
  while the player keeps moving. The feet slide for that moment.
- While control is off (a file dialog open), the clip that was playing keeps
  playing, as the Mixamo clips did.

## Phase 3 — New animation clips (done)

**Done, in VoxelCharacterMaker** (commit `c5617c7`; every clip was keyed again for
the ankle in `6ef9484`). The game's six clips are
`idle`, `walk`, `run`, `jump`, `fall` and `land` (`runtime/animations.gd`). They are
part of the character system, so they arrive with the phase 2 copy. This repo does
not author or store character animations.

## Phase 4 — Cleanup (optional)

Only after 1 and 2 are both in and working:

- Drop the v1 block workarounds if phase 1 left any behind.
- ~~Drop `bodies/` and the Mixamo-era skinning code~~: phase 2 removed both.
- The project is still named "Voxel Action RPG Prototype" in `project.godot`, and
  `README.md` still describes "Prototype Slice 1: movement + camera" with a
  placeholder box character. Both predate blocks, god mode and the map editor.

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
