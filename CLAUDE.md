# Project: ActionAdventureVoxel — a voxel action RPG

The game. It builds its world from block meshes and its characters from a character
system, and both of those come from other repos of the owner's. Read
`docs/INTEGRATION.md` for the phased plan that brings them in, and which phase is
live right now.

Engine: Godot 4.7, GDScript, **Forward+** (chosen on purpose; `project.godot` pins
`renderer/rendering_method="forward_plus"` rather than leaning on the engine default).

## Who owns what

Three repos, three jobs. Each decision belongs to exactly one of them.

| Owner | Owns |
|---|---|
| **VoxelCharacterMaker** | The character system: all character code, and the definitions its editor writes. |
| **PrismCraft** | Block shapes, and the export format they arrive in. |
| **This repo** | Gameplay, the world, block textures, the block shader, and the game's content files. |

**VoxelCharacterMaker** (`github.com/ninthfreak/VoxelCharacterMaker`) owns the
character system. Its `core/`, `runtime/` and `assets/lowpoly/` folders are copied
into this repo at the same paths, and the player is one of its `GameCharacter`s. Its
editor authors the character definitions — the wardrobe file — and the game builds
characters from those definitions **while it runs**. It never exports finished
models, so there is no character mesh to check in.

**PrismCraft** (`github.com/ninthfreak/PrismCraft`) owns block shapes and their
format. Its v2 export is **shapes only: no UVs, no textures** — see PrismCraft's
README for the export contract, which is the one authority on it. Nothing in this
repo describes that format; `docs/prismcraft-export-spec.md` is a pointer, not a spec.

**This repo** owns everything the game is: gameplay, the world and its generation,
the block textures, the block shader, and the game's content files — the exported
shapes and the wardrobe file. Because PrismCraft v2 ships geometry with no UVs, the
texturing is entirely ours: the block shader computes UVs from world position, and
the textures it samples are ours to author.

## The copied folders are never edited here

`core/`, `runtime/` and `assets/lowpoly/` are copies. Treat them as read-only.

A bug in character code is fixed **in VoxelCharacterMaker**, and the folders are
copied in again with `tools/sync_character_system.gd` (`docs/INTEGRATION.md`,
phase 2); `CHARACTER_SYSTEM_VERSION` holds the commit they came from. Never patch a copy in place: the next copy silently reverts it, and
the fix never reaches the editor that shares the same code. If a fix is needed and
VoxelCharacterMaker is not at hand, say so and stop rather than editing here.

The same goes for block shapes: a wrong shape is fixed in PrismCraft and re-exported.

## Conventions

- **American spelling, everywhere**: color, gray, armor, center — in docs, code,
  comments, UI text and commit messages. (Existing block *filenames* such as
  `brick-grey.cube.glb` are data: leave them alone until they are re-exported.)
- Content files are data, not code: exported shapes in `blocks/`, the wardrobe file
  from VoxelCharacterMaker's editor. Regenerate them at the source; do not hand-edit.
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
- **American spelling, everywhere**: color, gray, armor, center, and so on, in the editor's text, the docs, code,
  comments and commit messages. The owner is American and says so plainly ("I also very much support Webster's
  improvements like dropping extra u's"). The British spellings this project was full of ("colour", "armour",
  "grey", "centre") came from an early Claude session and were copied ever since; they were never the owner's. They
  were converted in 2026-12 (docs/NOTES.md 4zu); wardrobe files written before then still open.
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
