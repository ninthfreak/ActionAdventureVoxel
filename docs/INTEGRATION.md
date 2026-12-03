# Integration plan: bringing in VoxelCharacterMaker and PrismCraft

This repo is the game. The characters come from **VoxelCharacterMaker**, the block
shapes from **PrismCraft**. This is the phased plan for adopting both, and where it
stands. See `../CLAUDE.md` for who owns what.

## Status at a glance

| Phase | What it does | Status |
|---|---|---|
| 0 | Get ready: Godot 4.7, ownership written down | **Done** |
| 1 | Move blocks to the PrismCraft v2 format | **Not started** — its own session |
| 2 | Copy the character system in; player becomes a `GameCharacter` | **Not started** — its own session |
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

## Phase 1 — Blocks to the PrismCraft v2 format

**The format changed underneath us.** v1 files carried their textures; v2 is
**shapes only — no UVs, no textures, no vertex colors**. PrismCraft's README is the
contract; this repo must stop expecting anything else.

What this repo has today, and why it has to change:

- `blocks/` holds 115 **v1** exports. They bake each 32x32 texture *as geometry*,
  one quad per texel — a plain cube is 6,544 triangles, `grass.cube` is 8,624.
- `addons/voxel_engine/block_registry.gd` works around that at load time. It has
  three paths: adopt the mesh when it carries an albedo texture
  (`_adopt_textured_mesh`), rebuild `.cube` blocks as 12-triangle textured cubes by
  re-extracting texels into an atlas (`_build_cube_proxy`), or fall back to the raw
  vertex-colored mesh. With v2 files, all three paths stop applying: there is no
  texture to adopt and no vertex color to extract.

The work:

1. Re-export the shape library from PrismCraft v2 into `blocks/`.
2. Author the block **textures** in this repo — they are ours now, not the
   exporter's.
3. Change the block shader to compute UVs from world position (PrismCraft's README
   explains why flat per-face normals are load-bearing for this: the projection
   plane is picked from the normal, so a normal shared across a face boundary would
   seam).
4. Delete the v1 workarounds in `block_registry.gd` once nothing needs them.
5. Keep the naming convention: files are `<material-variant>.<shape>.glb`, and the
   registry discovers blocks by filename and sorts them alphabetically for IDs.

Watch out for:

- **Collision comes from this repo, not PrismCraft.** `get_collision_shape()` gives
  a box for `.cube`/`.opening`, a hand-built wedge for `.stairs*` (stair meshes have
  riser lips a capsule cannot climb), and a convex hull otherwise. Convex hulls are
  derived from the mesh, so new geometry changes collision — re-check that stairs
  and ramps are still walkable.
- **Shape names must line up.** PrismCraft v2 ships 14 shapes
  (`cube`, `ramp`, `gable`, `diagwall`, `diamond`, `chamfered`, `cross`, `panel`,
  `slab_quarter`, `slab_half`, `stairs_4`, `pipe_quarter`, `octagon_full`,
  `octagon_half`), hyphenated at export. Today's `blocks/` also contains three
  that v2 does not have. **Decided (owner, 2026-12):**
  - `opening` and `stairs-2` were **retired on purpose**. Remove them from this
    game — the map generator, the block registry (including the `.opening` box
    collision above) and `blocks/` — and do not bring them back.
  - `octagon` is now called **`octagon-full`**. Rename it wherever this repo uses
    it.
- **Orientation.** The map generator depends on the native orientations it has now
  (ramps and stairs rise toward +X, gable ridge along Z; the retired opening
  pierced Z) and rotates at placement. Confirm v2 agrees, or fix the placement code.
- `project.godot` declares the shader globals the block shader reads
  (`voxel_cutaway`, `voxel_player_pos`, `voxel_cut_height`, `voxel_cut_radius`,
  `voxel_cut_soft`, `voxel_water_reveal`). Keep them in step with the shader.

## Phase 2 — Copy the character system in; the player becomes a `GameCharacter`

Copy VoxelCharacterMaker's `core/`, `runtime/` and `assets/lowpoly/` into this repo
**at the same paths**, then make the player one of its `GameCharacter`s.

- The copies are read-only here. Fixes go to VoxelCharacterMaker and are copied in
  again (`CLAUDE.md`).
- The wardrobe file is authored by VoxelCharacterMaker's editor and lives here as a
  content file. The game builds characters from it at runtime; VoxelCharacterMaker
  never exports a finished model, so no character mesh gets checked in.
- VoxelCharacterMaker is Forward+ and Godot 4.7, which this repo now matches. Its
  colors are sRGB and depend on its own shader conversion — do not route them
  through this repo's cel shader without reading its `SPEC.md` first.
- It uses its own axes (x across, y depth with front at -y, z up, 24 units per
  meter) and converts only through `FigureAxes`. Do not convert by hand.

What the player is today, and what has to go:

- `scripts/player.gd` is a `CharacterBody3D` that loads `bodies/animations/fem.dae`,
  then **rebuilds the skin by hand** (`_fix_skinning`) from 27 hardcoded
  `mixamorig_*` bone names and 27 hardcoded inverse bind matrices, and applies
  `shaders/cel.gdshader` per surface.
- All of that is replaced by the character system. `bodies/` — the Mixamo `.dae`
  body and its 23 animation clips — goes away with it.
- Keep the gameplay that is genuinely this repo's: movement and acceleration,
  `floor_max_angle`/`floor_snap_length` tuned for 45-degree ramp and stair hulls,
  the `_try_step_up` ledge climb, first/third-person switching, and the indoor
  cutaway and water-reveal globals in `_update_cutaway`.

## Phase 3 — New animation clips (done)

**Done, in VoxelCharacterMaker** (commit `c5617c7`). The game's six clips are
`idle`, `walk`, `run`, `jump`, `fall` and `land` (`runtime/animations.gd`). They are
part of the character system, so they arrive with the phase 2 copy. This repo does
not author or store character animations.

## Phase 4 — Cleanup (optional)

Only after 1 and 2 are both in and working:

- Drop the v1 block workarounds if phase 1 left any behind.
- Drop `bodies/` and the Mixamo-era skinning code if phase 2 left any behind.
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
   glTF buffer views** (worth folding into phase 1).
4. **Pre-existing and unchanged:** the Collada importer emits "Joint has no rest"
   732 times for `bodies/`, in 4.3 and 4.7 alike. Phase 2 removes `bodies/`.
5. The player's skeleton is **bit-identical** across the upgrade — bone count,
   names, order and rest transforms, the skinned mesh, and every animation's length,
   track count and loop mode. `player.gd`'s hardcoded bone list still lines up, so
   the character looks and animates exactly as it did on 4.3.
