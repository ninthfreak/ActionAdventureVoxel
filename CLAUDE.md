# Project: ActionAdventureVoxel — a voxel action RPG

The game. It builds its world from block meshes and its characters from a character
system, and both of those come from other repos of the owner's. Read
`docs/INTEGRATION.md` for the phased plan that brings them in, and which phase is
live right now.

Engine: Godot 4.7, GDScript, **Forward+** (chosen on purpose; `project.godot` pins
`renderer/rendering_method="forward_plus"` rather than leaning on the engine default).

## Who owns what

Two repos, two jobs. Each decision belongs to exactly one of them.

| Owner | Owns |
|---|---|
| **VoxelCharacterMaker** | The character system: all character code, and the game file its editor writes. Since 2026-12 also the blocks and textures: their shapes, their materials, and the format they are exported in. |
| **This repo** | Gameplay, the world, the block shader, and the game's content files. |

**VoxelCharacterMaker** (`github.com/ninthfreak/VoxelCharacterMaker`) owns the
character system. Its `core/`, `runtime/`, `assets/lowpoly/`, `assets/sweep/` and
`assets/materials/` folders are copied into this repo at the same paths, and the player is one of its
`GameCharacter`s. Its editor authors the character definitions — the game file, a
`.chargame` (it was the "wardrobe file" until 2026-12) — and the game builds
characters from those definitions **while it runs**. It never exports finished
models, so there is no character mesh to check in.

It also makes the **blocks** now (owner, 2026-12, in VoxelCharacterMaker's docs/NOTES.md
4zzzzx and 4zzzzy and its SPEC.md 7.9: "The block editor will be integrated into this
project"; of the materials, "Editor owns them"). A block is a shape only; a material is a flat color
or a tiling PNG with how the game lays it on. Its File > Export blocks and objects
writes the shapes into `shapes/` and the materials into `materials/`
(`materials.json` and a PNG each). This came after the block rework design
(`docs/voxel-renderer-rework.md`), which still has PrismCraft making shapes and this
repo authoring the materials; phase 1 follows the new owners. The textures are drawn at
real-world scale, 128 pixels to a meter on blocks of 1 m (its `docs/TEXTURES.md`): never
resize them to taste here.

The export format is VoxelCharacterMaker's too (its SPEC.md 7.9; written by
`core/block_glb.gd`): **shapes only, no UVs, no textures**. Nothing in this repo
describes it.

**PrismCraft** (`github.com/ninthfreak/PrismCraft`), the owner's block tool before
this, is **no longer part of the game** (owner, 2026-12-28: "The editor now handles
all the blocks and textures for the game, PrismCraft is no longer part of this").
What came from it lives on in the editor: its fourteen shapes are the editor's stock
shapes, and its validator is copied into `core/block_glb.gd`. Do not look to
PrismCraft for anything; its old v1 files (`blocks/`) were deleted in 2026-12.

**This repo** owns everything the game is: gameplay, the world and its generation,
the block shader, and the game's content files — the exported shapes and materials,
and the game file. Because the shapes have no UVs, the block shader computes UVs
from world position.

## The copied folders are never edited here

`core/`, `runtime/`, `assets/lowpoly/`, `assets/sweep/` and `assets/materials/` are copies. Treat them as read-only.

A bug in character code is fixed **in VoxelCharacterMaker**, and the folders are
copied in again with `tools/sync_character_system.gd` (`docs/INTEGRATION.md`,
phase 2); `CHARACTER_SYSTEM_VERSION` holds the commit they came from. Never patch a copy in place: the next copy silently reverts it, and
the fix never reaches the editor that shares the same code. If a fix is needed and
VoxelCharacterMaker is not at hand, say so and stop rather than editing here.

The same goes for blocks: a wrong shape or material is fixed in VoxelCharacterMaker's
editor and exported again.

## Conventions

- **American spelling, everywhere**: color, gray, armor, center — in docs, code,
  comments, UI text and commit messages. (Existing block *filenames* such as
  `brick-grey.cube.glb` are data: leave them alone until they are re-exported.)
- Content files are data, not code: exported blocks and objects (`shapes/`, `materials/`,
  `objects/` and `placed/`, from VoxelCharacterMaker's editor), the game file from VoxelCharacterMaker's editor.
  Regenerate them at the source; do not hand-edit.
- **Godot's own features first** (owner, 2026-12-28: native Godot functions are to
  be used as often as possible). Where Godot has a node or resource that does the
  job (AnimationPlayer, SpringBoneSimulator3D, MultiMesh, its physics), use it
  before writing the same in GDScript, and say so when choosing not to. Our own
  animation playback was 65 to 75 times slower than Godot's (`docs/INTEGRATION.md`).
- Tests and checks run headless where they can.
- **Design documents live in `docs/` in this repo, never only in a chat.** A design
  that stays in a chat is lost (the block rework design, `docs/voxel-renderer-rework.md`,
  was written in July and only reached the repo in December).

The section below is copied word for word from VoxelCharacterMaker's `CLAUDE.md`.
If it changes there, re-copy it here rather than editing this copy.

## Working with the owner
- They assess risk and tradeoffs themselves. Give accurate feasibility reads, keep uncertainty visible, rate
  difficulty and confidence explicitly, and state recommendations as recommendations, never as decisions.
- Ask when a choice is genuinely theirs (style, look, scope). Make the call on routine engineering.
- When an answer is needed, ask it as one clearly marked question at the very end of the message. A question inside a
  report gets missed. One question at a time.
- They are red/green color blind, dyslexic and have ADHD: no red-vs-green-only signals in UI or debug views, short
  clear labels, readable text, summaries before detail.
- Show visual results (screenshots/renders) for anything that changes how characters look.
- **Pull requests are the owner's** (owner, 2026-12: "I never have you do the PRs"). Commit and push to the branch, say it
  is pushed, and do not offer to open one.
- **American spelling, everywhere**: color, gray, armor, center, and so on, in the editor's text, the docs, code,
  comments and commit messages. The owner is American and says so plainly ("I also very much support Webster's
  improvements like dropping extra u's"). The British spellings this project was full of ("colour", "armour",
  "grey", "centre") came from an early Claude session and were copied ever since; they were never the owner's. They
  were converted in 2026-12 (docs/NOTES.md 4zu); game files written before then still open.
- **Words for color** (owner, 2026-12). The game's **colors** are one fixed list of 64 (Resurrect 64;
  `core/game_colors.gd`), each with a name ("blue 1"); nothing adds one, removes one or mixes one, and a file never
  holds a color's value. A **palette** is one of an item's sets of colors: a color for each of its **color roles**.
  Do not call the list of colors "the palette" (it was called that before), and do not bring back "colorway".
- **What belongs to the person is chosen for the person**: skin, hair color, eye color are the character's, each a
  short list of natural colors or any of the 64. A part never carries one (a hair style had hair colors until
  2026-12; the owner: "That was a terrible way to implement"). Before giving a part a property, ask whose it is.
- **A few values on the character beat a maker.** Facial hair is four lengths on the character (mustache,
  sideburns, goatee, cheeks), not an item made on a page of its own (it was, until 2026-12; the owner: "you made
  a beard maker which is unnecessary when each character can just have those values"). Hair is the same since
  2026-12: a length for each of four areas of the scalp, a front, a back and something on top, with stock styles
  that are nothing but named sets of those values (it was an item made on a Hair tab by painting the head's
  regions, and every style came out a helmet). Only clothes and held items are made in the editor. Before building
  a page that makes a kind of thing, ask how many of them there will ever be, and whether a handful of values on
  the character says the same.
- **A detail on the body suits every body with one rule, or it is left out** (owner, 2026-12, on the skin marks'
  abs and hip lines: "they don't scale to different body types well and I don't want a lot of special rules so get
  rid of them"; and then: "Ideally I'd like a single skin that works on all body types"). The skin marks ask
  nothing about the body type: no mark, size or shade for a bust or for a flat chest. Look at a detail on the slim
  and heavy bodies of each body type before keeping it.
- **Nothing comes and goes.** A control that does not apply now is grayed out where it stands, and says why; it is
  not hidden. A choice made on one tab is still made after a visit to another.
- Anything the owner edits must be edited by hand: click, drag, handles in the view. Number boxes are for fine work
  and exact places only, never the main way in (owner, on the first Items tab: "I'm not a machine like you").
- Use the conventions every program uses before borrowing one tool's own: Ctrl+C / Ctrl+V / Ctrl+X, Ctrl+Z, Delete.
  (Ctrl+D for "duplicate", taken from a CAD tool, was rightly thrown out.)
- Keep tools small. Items are a handful of parts and small in the game; fine detail is not worth controls. One way
  to do each thing, no modes or options for precision nobody will see, and no control that does nothing yet.
- Check the editor the way a person meets it before calling it done: start it as the app starts (its own window
  size, no file), go through the pages, and do the job with real mouse events. A test that calls a panel's method
  passes while the button for it is two screens down. The rules that came out of doing this are in SPEC.md
  section 8 ("How the tabs are laid out"): a page starts with its job; no list that scrolls inside a page that
  scrolls; a note is one line; a click acts and a drag turns the view; a color is a square of it beside its name.
