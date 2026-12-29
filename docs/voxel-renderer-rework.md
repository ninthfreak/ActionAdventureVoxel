# Renderer Rework: Decoupled Shapes + Materials, World-Space Textures

> **Read with this (2026-12-28):** PrismCraft is no longer part of the game.
> VoxelCharacterMaker's editor makes the shapes *and* the materials and exports
> both into `shapes/` and `materials/` (already in this repo). Where this design
> has PrismCraft exporting shapes, or this repo authoring materials, read the
> editor instead; `docs/INTEGRATION.md` phase 1 says what that changes.

Instruction for Claude Code working in `ActionAdventureVoxel`.

> **Recovered December 2026.** This document was written on 2026-07-29 in a
> Claude chat and never reached this repository. The text below is the July
> original with the corrections listed here applied. Its statements about this
> repo's code and about the shape files were **checked on 2026-12-04** against
> the code (main at `ef5c353`) and PrismCraft (main at `457dd92`, its README and
> its exported files); the second list below is what that changed.
>
> Corrections applied:
>
> - **No fixed number of shapes.** The July text said "16 shapes" throughout.
>   The owner rejected that the same day: shapes will come and go. Nothing may
>   assume a count — no fixed-size arrays, no exhaustive `match` on shape
>   names, no UI sized to a number.
> - **The shape library is whatever PrismCraft exports.** PrismCraft's README
>   is the contract for the files. Today it ships 14 shapes.
> - **`opening` and `stairs-2` are retired on purpose.** Remove them from this
>   game; do not bring them back. **`octagon` is now `octagon-full`.**
> - **The character section (old section 9) is superseded.** The player is a
>   `GameCharacter` from VoxelCharacterMaker (see `docs/INTEGRATION.md`,
>   phase 2). Character shading is undecided and is not part of this rework.
> - **Godot is 4.7** (July: 4.3). The things section 10 says to verify still
>   need verifying on 4.7.
>
> Corrections from checking against the code and PrismCraft, 2026-12-04:
>
> - **Section 0 holds today** (115 files, none textured, all `COLOR_0`, 99 over
>   500 triangles, `dirt.cube` 9,132, `grass.cube` 8,624). Added: what the
>   files hold now, and that their 32x32 art must be extracted before
>   `blocks/` is deleted.
> - **Stand-in art (sections 0 and 3).** PrismCraft's
>   `archive/v1-full-pipeline` branch has only 18 PNGs: per-shape atlases for
>   three brick materials. The 32x32 art for the other 27 materials exists only
>   as vertex colors in `blocks/`.
> - **The pipeline swap is not about passes (sections 4 and 6).** The
>   `cel_blocks*.gdshader` pair is one material run in two pipelines, swapped
>   for the indoor cutaway and the underwater reveal. Per-pass grouping does not
>   replace that; only the `_swap_mats` list goes. The new `fragment()` must
>   keep the cutaway and water-reveal code.
> - **Icons (section 4).** Cube blocks already show their texture; only the
>   other 87 blocks get a flat square of their average color (not gray).
> - **Orientation (section 5).** PrismCraft's README does not state it.
>   Measured in its export instead: it agrees with the map generator.
> - **The picker (section 7.1)** is already two-level, materials then shapes,
>   with text labels. The flat lists are the god-mode Paint and Wall tools'
>   dropdowns.
> - **Hardcoded names (section 8):** 47 distinct names in 74 string literals,
>   64 of them in the map generator and 2 in the god tools (not ~45, not mostly
>   god tools). Where the retired shapes are used is listed.
> - **Saves (section 2.3)** also carry `gen_version` and `params_hash`; today an
>   unknown name loads silently as air.
> - **Saves are no longer JSON** (2026-12-29, `voxel_save.gd`): the same v2
>   dictionary, written with `store_var` into a compressed file, its chunks as
>   bytes by `Vector3i`. Keep that for v3: section 2.3's fields, not its JSON and
>   base64. The v2 loader has to take both, which `VoxelSave.read` already does.
> - **Precision (section 6.4).** The largest map the generator makes is 512
>   blocks across (about +/-256 m), well inside +/-2000 m.

> - **The shader is built (2026-12-29)** and differs from the examples in section 6
>   in five places; `docs/INTEGRATION.md`, phase 1, "Step 1", lists them. Follow the
>   shader, not the examples.
> - **`world_size` is not tuned by eye (sections 6 and 10).** The textures are drawn to
>   real-world scale, 512 pixels over 4 m: "Step 6" there.
> - **The generator (section 8) is moved over (2026-12-29)**: "Step 5" there.
> - **The editor (section 7) is built (2026-12-29)**: "Step 4" there.
> - **The data model is built and `blocks/` is deleted (2026-12-29)**: "Step 2" and
>   "Step 3" there. What follows about `blocks/`, `BlockRegistry` and `cel_blocks` is history.

> Still open, for the owner:
>
> - Old saves that contain retired shapes: drop those blocks on load, or
>   replace them with something? (Section 2.3.)
> - Texture resolution. The July text uses 512 as its example; it was never
>   confirmed as a decision.

---

## 0. Read this first: what you are replacing

The current block system is **not** working code that needs migrating. It is a
half-finished pipeline with a workaround holding it up. Verified state of
`blocks/` as of July 2026:

- 115 GLB files, named `<material>.<shape>.glb`.
- **0 of 115** contain an embedded texture. All are vertex-colored
  (`COLOR_0`) texel-geometry: one quad per texel of a 32x32 texture.
- **99 of 115** exceed the 500-triangle ceiling in the old export spec.
  `dirt.cube` is 9,132 triangles; `grass.cube` is 8,624. The budget for a cube
  is 12.
- `BlockRegistry._build_cube_proxy()` exists only to scrape textures back out
  of that texel-geometry for `.cube` blocks. Every other shape pays full cost.

Checked 2026-12-04: all of the above still holds. Today `blocks/` holds 30
materials and 16 shape names, three of them gone from PrismCraft: `opening`
and `stairs-2` (retired) and `octagon` (now `octagon-full`). Every face of a
cube has the same colors on average (grass is green on its sides too), so one
texture per material fits the art there is.

**Nothing in `blocks/` is worth preserving as geometry.** Do not write
migration code for it. Do not try to convert it. Delete the directory when
Phase 3 lands. Its 32x32 textures may still be useful as stand-in material
art (section 3), and for 27 of the 30 materials `blocks/` is the only place
they exist: **extract the ones wanted as PNGs before deleting it** (the cube
files are the easy source: `_build_cube_proxy()` already reads them into
32x32 tiles). After deletion they are still in git history.

---

## 1. Target architecture

Today a block is one atomic thing: `stone.ramp` is a distinct mesh file with
its color baked into geometry. Every material times every shape is a file and
a block ID.

The new model separates the two axes completely:

- **Shape** = geometry only. One mesh per shape. Position + normal. No UVs, no
  material, no texture, no color.
- **Material** = one tiling PNG plus a small config record. No geometry.
- **A placed block** = `(shape_id, material_id, rotation)`.

All material textures live in a `Texture2DArray`. A MultiMesh is grouped by
shape and render pass, not by material; the material index rides in
per-instance custom data and selects the array layer in the shader.

Consequences worth understanding before you start:

- Adding a material is "drop a PNG in `materials/` and add a JSON entry."
  Adding a shape is "add one mesh." There is no cross product, ever.
- Draw calls go **down**. A chunk containing eight stone variants and eight
  brick variants in cube form is currently 16 MultiMeshes; it becomes one.
- Textures are sampled with **world-space projected UVs**, so a brick wall
  reads as one continuous wall rather than a grid of stamped tiles. This is
  the point of the whole exercise.
- Repainting geometry becomes trivial: changing a wall from brick to stone
  touches one byte per voxel and rebuilds nothing structural.

---

## 2. Data model

### 2.1 The byte ceiling

`ChunkData.blocks` is a `PackedByteArray`. 255 IDs max. This is the hard
blocker on the current design and it must be fixed before anything else.

Replace with three parallel byte arrays:

```gdscript
class_name ChunkData

const SIZE := 16
const VOLUME := SIZE * SIZE * SIZE

var shapes := PackedByteArray()   # shape id; 0 = AIR
var mats   := PackedByteArray()   # material id; ignored when shape == AIR
var rots   := PackedByteArray()   # orientation index 0..23 (unchanged)
```

Memory goes from 2 to 3 bytes per voxel: 12 KB per chunk instead of 8 KB. At
any plausible world size this is irrelevant. Do not attempt to pack shape and
material into a single byte — 4 bits each caps you at 16 of each and defeats
the purpose.

`get_block()` / `set_block()` become `get_shape()` / `get_mat()` /
`set_voxel(x, y, z, shape, mat, rot)`. Update every call site. Keep
`BlockRegistry.AIR == 0` as the air sentinel on the shape axis.

### 2.2 MultiMesh group key

`chunk_node.gd` currently groups by `key := (id << 5) | rot`. Material is no
longer part of the key, but **render pass** must be, because opaque,
alpha-cutout, and transparent materials cannot share a draw:

```gdscript
# pass: 0 = opaque, 1 = cutout (alpha-scissor), 2 = transparent (water)
var key := (shape << 7) | (pass_id << 5) | rot
```

Pass is a property of the *material*, read from `MaterialRegistry`. Within one
group, instances may have any material id belonging to that pass.

Per instance, set custom data:

```gdscript
mm.use_custom_data = true
mm.set_instance_custom_data(i, Color(float(mat_id), 0.0, 0.0, 0.0))
```

The shader reads `int(INSTANCE_CUSTOM.x + 0.5)`. The `+ 0.5` rounding makes
this robust regardless of how Godot stores the custom-data buffer — **verify
integer round-trip once with a startup assertion** rather than assuming it.
If round-trip fails, encode as `(id + 0.5) / 256.0` and decode with
`int(INSTANCE_CUSTOM.x * 256.0)`.

### 2.3 Save format v3

```json
{
  "version": 3,
  "shape_palette": ["air", "cube", "ramp", "..."],
  "mat_palette":   ["stone", "brick", "grass", "..."],
  "chunks": { "0,0,0": "<base64 shapes>" },
  "mats":   { "0,0,0": "<base64 mats>" },
  "rots":   { "0,0,0": "<base64 rots>" }
}
```

Keep the existing palette-remapping approach so IDs staying stable across
library changes is still not required.

Today's saves (`addons/voxel_engine/voxel_save.gd`) are JSON files with the
`.vxel` extension under `user://maps/` (`world.vxel` is loaded at startup);
none are in this repository. Besides the palette and the arrays they hold
`gen_version` and `params_hash`, which `voxel_world.gd` uses to tell whether a
saved map came from the current generator. **v3 keeps both.** Today a name in
the palette that the registry does not know loads silently as air.

**Write a v2 loader.** Existing saves have a single palette of
`"material.shape"` strings. Split each on the last `.`, map both halves
through the new registries, and write into the two arrays. This is ~20 lines
and it means you don't lose existing worlds. Delete it once the owner confirms
no v2 saves remain.

A v2 save can name shapes that no longer exist (`opening`, `stairs-2`) or were
renamed (`octagon` -> `octagon-full`). Map the rename. For the retired shapes,
**ask the owner** what should happen (see "Still open" at the top); never fail
the whole load over one unknown name.

---

## 3. Asset layout

```
shapes/
  cube.glb
  ramp.glb
  slab-half.glb
  ...            one file per shape, exactly as PrismCraft exports them

materials/
  materials.json
  stone.png
  brick.png
  grass.png
  ...
```

The shape set is **whatever files are in `shapes/`**. It is discovered, never
listed in code. PrismCraft's library today, for reference only: `cube`, `ramp`,
`gable`, `diagwall`, `diamond`, `chamfered`, `cross`, `panel`, `slab-quarter`,
`slab-half`, `stairs-4`, `pipe-quarter`, `octagon-full`, `octagon-half`.

Material art belongs to this repo. Until the owner makes new textures, the old
32x32 ones can stand in. They are in the old `blocks/` files, as vertex colors
(see section 0). PrismCraft's `archive/v1-full-pipeline` branch has PNGs only
for three materials (`brick`, `brick-grey`, `brick-yellow`), and those are
per-shape atlases (`brick_chamfered_144x32.png`), not one tiling 32x32 image
each.

### 3.1 `materials.json`

```json
{
  "texture_resolution": 512,
  "materials": [
    {
      "name": "brick",
      "world_size": 2.0,
      "uv_mode": "world",
      "pass": "opaque",
      "variation": 0.15,
      "collides": true
    },
    {
      "name": "leaves",
      "world_size": 1.0,
      "uv_mode": "world",
      "pass": "cutout",
      "variation": 0.25,
      "collides": true
    },
    {
      "name": "water",
      "world_size": 4.0,
      "uv_mode": "world",
      "pass": "transparent",
      "variation": 0.0,
      "collides": false
    }
  ]
}
```

Field meanings:

- `world_size` — how many **meters** one texture repeat spans.
  **Constraint: must be a power of two, and <= 16.** See section 6.4.
- `uv_mode` — `"world"` (default, continuous across blocks) or `"object"`
  (texture locked to the block, rotates with it). See section 6.3.
- `pass` — determines which MultiMesh bucket and which shader variant.
- `variation` — 0..1 strength of per-block value jitter for repetition
  breaking. See section 6.5.
- `collides` — false only for water and similar. Collision is otherwise a
  pure function of shape.

Missing fields take defaults. A material PNG with no JSON entry gets all
defaults, so dropping in a texture and running is enough to see it.

### 3.2 Texture array construction

```gdscript
var imgs: Array[Image] = []
for m in materials:
    var img := Image.load_from_file("res://materials/%s.png" % m.name)
    if img == null or img.get_width() != RES or img.get_height() != RES:
        push_error("material %s: expected %dx%d" % [m.name, RES, RES])
        img = _magenta_placeholder(RES)
    img.convert(Image.FORMAT_RGBA8)
    img.generate_mipmaps()
    imgs.append(img)
var arr := Texture2DArray.new()
arr.create_from_images(imgs)
```

Every layer in a `Texture2DArray` must be identical in size and format. One
resolution for everything; no exceptions. A bad PNG produces a magenta
placeholder layer and a console error — it must not block boot, because during
authoring you will constantly have half-finished textures.

All layers carry RGBA even though only cutout materials use alpha. That is
fine; the cost is memory, not draws.

---

## 4. Registries

Split `BlockRegistry` into two. It currently does six unrelated jobs and it is
the main thing making this codebase hard to change.

### `ShapeRegistry`
- Discovers `shapes/*.glb`, assigns IDs alphabetically with `air` = 0.
- `get_mesh(shape_id) -> Mesh` — raw geometry, no material applied.
- `get_collision(shape_id) -> Shape3D` — box for `cube`, wedge for
  `stairs-*`, convex hull otherwise. **This no longer depends on material at
  all**, which removes the `water.cube` special case from collision.
- `is_full_cube(shape_id) -> bool` — for the exposure test.

### `MaterialRegistry`
- Parses `materials.json`, builds the `Texture2DArray`.
- `get_id(name)`, `get_name(id)`, `get_pass(id)`, `get_world_size(id)`,
  `get_uv_mode(id)`, `get_variation(id)`, `collides(id)`.
- `get_icon(id) -> Texture2D` — returns the **actual texture**, not an
  average-color swatch. Today cube blocks show the +Z tile of their recovered
  texture, but the other 87 blocks get a flat 16x16 square of their average
  vertex color: no pattern, so `brick` and `stone` of similar hue look alike.
  That fallback must go.
- Uploads the per-material uniform arrays to the shader (section 6.2).

Delete `_build_cube_proxy()`, `_adopt_textured_mesh()`, `_face_uv()`,
`_dominant_face()`, `_FACE_CORNERS`, `_FACE_NORMALS`, and the `_swap_mats`
list. (All of these exist today, as named.)

**Keep the pipeline swap itself.** `_swap_mats` only exists so that
`set_translucent_pipeline()` reaches every per-block material; with one
material per pass that list disappears. But the swap is not a stand-in for
render passes. Blocks run an opaque-pipeline shader
(`cel_blocks_opaque.gdshader`, full early-Z) and switch to the
transparent-pipeline twin (`cel_blocks.gdshader`) only while the indoor
cutaway or the underwater reveal is visible, because those make *opaque*
blocks see-through. `player.gd` calls `set_translucent_pipeline()` every
physics frame. Per-pass grouping does not replace this: the opaque and cutout
passes still need it, and `MaterialRegistry` (or whatever owns the pass
materials) takes over the call.

---

## 5. Shape mesh requirements

The shape meshes come from PrismCraft. **PrismCraft's README is the contract**
for the files. Summary of what the engine assumes:

- Unit cell: `x, z in [-0.5, 0.5]`, `y in [0, 1]`. Origin bottom-center. Y-up.
- Indexed triangles, one mesh, one node, no transform, no animation, no skin.
- Flat per-face normals. No smoothing across face edges.
- **No UV0. No materials. No textures. No vertex colors.** All of these are
  ignored if present.
- Native orientations: `ramp` / `stairs-*` rise toward +X; `gable` ridge runs
  along Z. PrismCraft's README does not state orientations. Measured on
  2026-12-04 in the files its `tools/export_shapes.gd` writes: `ramp` and
  `stairs-4` reach y = 1 at x = +0.5, and `gable`'s ridge (y = 0.5; the gable is
  half a block tall) runs at x = 0 along the whole of Z. That matches the old
  `blocks/` files and what `map_generator.gd` assumes, so placement needs no
  change. All 14 shapes are within the unit cell and pass PrismCraft's
  validator; the largest is 252 triangles.

Hard-fail loudly on a shape whose bounds fall outside the unit cell by more
than 0.001, and on any shape over 500 triangles. Silent acceptance of a
malformed shape produces bugs that look like shader bugs.

---

## 6. The shader

This is where the visual change actually lives. One shader, three variants
(opaque / cutout / transparent), sharing the same uniform set.

The existing `cel_blocks*.gdshader` pair is **not** this pattern: it is one
material in two pipelines (opaque by default, transparent while the cutaway
or water reveal shows; see section 4), with water as a flag on the same
material. Today water is opaque except while the player is underwater. Each
pass variant here still needs the opaque/translucent pair for the cutaway.

**Keep the existing cel lighting `light()` function exactly as it is.** The
banded 3-step shading with `lit_tint` / `shadow_tint` is the established look
and is not part of this change. Only `fragment()` and `vertex()` change, and
`fragment()` keeps today's cutaway and water-reveal code (the
`voxel_cutaway`, `voxel_player_pos`, `voxel_cut_height`, `voxel_cut_radius`,
`voxel_cut_soft` and `voxel_water_reveal` globals declared in
`project.godot`). The example in 6.3 leaves it out for brevity only.

### 6.1 Varyings

```glsl
varying vec3  v_world_pos;
varying vec3  v_world_normal;
varying vec3  v_object_pos;
varying vec3  v_object_normal;
varying vec3  v_cell;      // world position of the block's cell, for hashing
varying float v_mat;
```

```glsl
void vertex() {
    v_object_pos    = VERTEX;
    v_object_normal = NORMAL;
    v_world_pos     = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    v_world_normal  = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
    v_cell          = floor(MODEL_MATRIX[3].xyz);
    v_mat           = INSTANCE_CUSTOM.x;
}
```

### 6.2 Per-material uniforms

Material properties go in **uniform arrays indexed by material id**, not in
per-instance custom data. This matters: it means you can retune a material's
tiling scale or variation live in the editor without rebuilding a single
chunk. Only the material *id* needs to be per-instance.

```glsl
const int MAX_MATERIALS = 128;

uniform sampler2DArray mat_albedo : filter_linear_mipmap, repeat_enable;
uniform float mat_uv_scale[MAX_MATERIALS];   // = 1.0 / world_size
uniform float mat_uv_object[MAX_MATERIALS];  // 0.0 = world, 1.0 = object
uniform float mat_variation[MAX_MATERIALS];
```

**Verify that the `repeat_enable` hint actually applies to `sampler2DArray` in
your Godot version.** If it does not, do *not* fall back to `fract(uv)` in the
fragment shader — that creates a derivative discontinuity at every tile seam
and produces a visible line of mip-blur. The correct fallback is `fract(uv)`
combined with explicit `textureGrad()` using derivatives computed from the
unwrapped UV. Test this before building anything on top of it.

### 6.3 Dominant-axis projection

The world is ~95% axis-aligned faces. Do **not** use triplanar — three samples
blended is three times the cost to produce mush on faces that need none of it.
Pick the projection plane from the dominant normal axis and take one sample.

```glsl
vec2 project_dominant(vec3 p, vec3 n) {
    vec3 a = abs(n);
    if (a.y >= a.x && a.y >= a.z) {
        return vec2(p.x, n.y > 0.0 ? p.z : -p.z);
    }
    if (a.x >= a.z) {
        return vec2(n.x > 0.0 ? -p.z : p.z, p.y);
    }
    return vec2(n.z > 0.0 ? p.x : -p.x, p.y);
}
```

The sign flips exist so that a texture is not mirrored between a +X face and a
-X face. **Verify this visually with a directional texture** (a texture with
an obvious arrow or letter on it) before moving on — getting the signs wrong
produces mirroring that is easy to miss on stone and obvious on brick.

Also verify the V axis direction. World Y increases upward; texture V
conventionally increases downward. If bricks render upside down, negate the
`p.y` term.

The object-space branch — the "exception" case — is the **same function** fed
object-space position and normal. This is why exceptions cost almost nothing:

```glsl
void fragment() {
    int m = int(v_mat + 0.5);
    float use_obj = mat_uv_object[m];

    vec3 p = mix(v_world_pos,    v_object_pos + vec3(0.5, 0.0, 0.5), use_obj);
    vec3 n = mix(v_world_normal, v_object_normal,                    use_obj);

    vec2 uv = project_dominant(p, n) * mat_uv_scale[m];
    vec3 col = texture(mat_albedo, vec3(uv, float(m))).rgb;

    col *= mix(1.0, 0.88 + 0.24 * hash13(v_cell), mat_variation[m]);

    ALBEDO = col;
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}
```

In object mode the texture is locked to the mesh and rotates with the block —
which is the correct behavior for a decorative `cross` or `diamond` whose
motif should stay centered.

`uv_mode` lives on the **material**, not on the block instance. Do not make it
per-instance; it doubles editor complexity for something that will be used on
a handful of materials. If a specific *shape* needs to force object mode
regardless of material, add a per-shape override flag that the chunk builder
resolves at build time into which uniform index it uses — but do not build that
until a real case demands it.

### 6.4 Coordinate precision and the power-of-two constraint

At world coordinates beyond roughly +/-2000 m, float32 UV precision at 512^2
starts to shimmer. If maps stay smaller than that, ignore this section. (The
threshold was reasoned from float32 precision, not measured.) Today the
generator's largest map is 512 blocks across (`MapGenParams.world_size`, at
most 512), about +/-256 m.

If you need larger maps, the fix is to subtract a per-chunk world origin
before projecting, keeping the coordinates small. That fix imposes a
constraint: for textures to line up across a chunk boundary, the chunk size
(16 m; `ChunkData.SIZE`) must be an integer multiple of the texture's world size. Hence
**`world_size` must be a power of two <= 16**. Enforce that in
`MaterialRegistry` validation now, even before you need the offset, so you
don't have to retune every material later.

### 6.5 Repetition breaking

A 512^2 tiling texture repeats far more visibly than 32x32 pixel art did,
because the eye catches large features. Assume this will look bad by default
and budget for it.

Tier 1 (build now): hash the block cell position, jitter value slightly per
block. Cheap, and it breaks up the worst of the grid.

```glsl
float hash13(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}
```

Tier 2 (build if tier 1 is not enough): 2-3 variant layers per material,
selected by the same hash. Costs array layers and authoring time.

Tier 3: stochastic / hex tiling. Almost certainly overkill here. Do not build
it speculatively.

### 6.6 Texture authoring constraints (tell the owner, enforce nothing)

Because the cel shader does 3-band flat lighting:

- Material albedos must be **low contrast**. Detail should be carried by hue
  and pattern, not by value. High-frequency value detail under 3-band shading
  reads as noise, not richness.
- **Never bake ambient occlusion or directional lighting into a tiling
  texture.** The shader's job is value; the texture's job is color and
  pattern. Baked light plus banded light is where this look goes muddy.
- Do not add normal, roughness, or metallic maps. The cel shader ignores them
  and they are wasted authoring effort.

---

## 7. Editor and UI

### 7.1 Two-axis picker

`block_selector_ui.gd` (Build mode, Tab) is already two-level: a column of
materials, then a grid of the shapes that material has, each with a text label
(shapes also show the block's icon). What it lacks is independence: it lists
the `material.shape` files that exist, so a shape appears only for materials
that were exported in it. The god-mode **Paint** and **Wall** tools are the
flat lists: one dropdown of every block. Restructure all three into two
independent selectors:

- A **shape** strip: one entry per shape, however many there are. Generate
  icons once at startup by rendering each shape mesh into a `SubViewport` with
  a neutral material and a fixed 3/4 camera. Cache them.
- A **material** grid: shows the actual texture PNG as the swatch.

The current selection is the pair `(shape, material)`.

### 7.2 Paint tool modes

The decoupling makes a new tool behavior possible, and it's the most visible
payoff for the owner. Give the paint tool three modes:

- **Both** — replace shape and material (current behavior).
- **Material only** — repaint a wall from brick to stone, geometry untouched.
- **Shape only** — change a cube run to slabs, keeping each block's material.

### 7.3 Labels

Every material swatch must carry a **text label**, and shape icons must carry
a text label. Do not rely on color alone to distinguish entries in any picker,
palette, or debug overlay in this project. When choosing default material
colors for the starter set, separate them by **value and pattern** rather than
by hue — which is also just better art direction for a cel-shaded game.

---

## 8. Map generator migration

The code holds 47 distinct `"material.shape"` names in 74 string literals
(`"grass.cube"`, `"slate.ramp"`, and so on; counted 2026-12-04):

| File | Literals |
|---|---|
| `addons/voxel_engine/map_generator.gd` | 64 |
| `addons/voxel_engine/block_registry.gd` | 4 (`water.cube` collision and material) |
| `addons/voxel_engine/voxel_world.gd` | 2 |
| `scripts/god_tools/terrain_brush_tool.gd` | 2 |
| `scripts/block_editor.gd` | 1 |
| `scripts/player.gd` | 1 (`water.cube`, the underwater check) |

`block_registry.gd` also decides by shape suffix (`.cube`, `.opening`,
`.stairs`) for collision and `is_full_cube`.

Do **not** hand-edit 74 call sites. Add one temporary helper:

```gdscript
## Temporary migration shim. Delete once all call sites use explicit
## (shape, material) pairs.
static func legacy(name: String) -> Vector2i:
    var dot := name.rfind(".")
    return Vector2i(
        ShapeRegistry.get_id(name.substr(dot + 1)),
        MaterialRegistry.get_id(name.substr(0, dot))
    )
```

Convert every call site to `legacy("grass.cube")` mechanically first, confirm
the generator produces an identical map, then replace the shim calls with
explicit constants in a second pass. Two safe commits instead of one risky one.

The demo map is scratch for testing (owner, December 2026). Where it uses a
retired shape, remove that use; "identical map" above applies to everything
else. The uses today, all in `map_generator.gd`:

- `opening`: the window block of all five building wall styles.
- `stairs-2`: `wood.stairs-2`, the stairs inside buildings.
- `octagon`: `oak.octagon`, tree trunks. Renamed, not retired: it becomes
  `octagon-full`.

---

## 9. Character models (superseded)

The July text planned a low-poly Mixamo character here. That is not what
happened: the player is a `GameCharacter` from VoxelCharacterMaker, copied in
under `core/`, `runtime/` and `assets/lowpoly/`. See `docs/INTEGRATION.md`,
phase 2. Nothing in this rework touches the character or its shading.

---

## 10. Build order

Each phase must end in a state that runs. Stop and report at each checkpoint.
(These phase numbers are this document's own; in `docs/INTEGRATION.md` the
whole rework is "phase 1".)

**Phase 1 — prove the shader.** Do not touch `ChunkData` yet. Hardcode one
cube mesh and three material PNGs, build the `Texture2DArray`, write the
shader, render a hand-built 8x8 wall of mixed materials via a single MultiMesh
with custom data. Verify: continuous tiling across blocks, correct face
orientation with a directional test texture, no mirroring, `repeat_enable`
working, integer round-trip through `INSTANCE_CUSTOM`. **Everything else in
this document depends on this working.** This phase is a gate, not a warmup:
do not start the data model first because it is mechanical.

**Phase 2 — data model.** `ChunkData` three-array split, group key, save v3,
v2 loader. Existing worlds still load.

**Phase 3 — full shape set.** Every shape PrismCraft exports. Collision from
shape alone; re-check that stairs and ramps are still walkable. Delete
`blocks/`, `_build_cube_proxy()`, `_adopt_textured_mesh()`, `_swap_mats`, and
the old export spec stub.

**Phase 4 — editor.** Two-axis picker, texture swatches, paint tool modes,
labels.

**Phase 5 — map generator.** Shim, verify identical output, then explicit
constants.

**Phase 6 — repetition breaking and tuning.** Tier 1 hash jitter. Tune
`world_size` and `variation` per material by eye.

---

## 11. Explicit non-goals

Do not build any of these unless the owner asks:

- **A mesher.** No greedy meshing, no per-face culling, no vertex merging
  across blocks. MultiMesh-of-premade-shapes is the chosen architecture and it
  is incompatible with meshing. This is a known ceiling, accepted deliberately.
- **PBR maps.** Normal, roughness, metallic, height. The cel shader ignores
  all of them.
- **More than one texture resolution.** It splits the array and reintroduces
  the draw-call fragmentation this whole design eliminates.
- **Per-instance `uv_mode`.** Material-level only.
- **Triplanar projection.** Dominant-axis only.
- **PS1 post-effects** (affine texture warping, vertex snapping, color
  dithering). They conflict with cel shading and are a decision the owner has
  not made.
- **Preserving the geometry in `blocks/`.**
- **A fixed shape list anywhere in code.**

## 12. Verification checklist

- [ ] A brick wall 8 blocks long reads as one wall, not 8 tiles.
- [ ] A directional test texture is not mirrored on -X vs +X, or -Z vs +Z.
- [ ] Textures line up across chunk boundaries.
- [ ] A rotated block in `world` mode keeps its texture aligned with
      neighbors; in `object` mode the texture rotates with it.
- [ ] One MultiMesh per (shape, pass, rot) — confirm in the profiler that
      material count does not affect draw calls.
- [ ] Water and leaves render in the correct passes without breaking early-Z
      for opaque blocks.
- [ ] A v2 save loads and looks the same as before, apart from retired shapes.
- [ ] A malformed material PNG produces magenta and a console error, not a
      crash or a silent black block.
- [ ] Every picker entry has a text label.
- [ ] Adding or removing a file in `shapes/` needs no code change.
