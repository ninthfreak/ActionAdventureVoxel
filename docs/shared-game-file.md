# The shared game file

One file for a game, used by both this project and VoxelCharacterMaker's editor. Owner, 2026-12-31: "we need
to have a packaged saved file, that will include the definitions for maps, objects, archetypes, etc that's saved
locally, apart from what's stored in the repositories, and *shared* between both related projects."

**Built so far:** steps 1 to 4 below. The game's code for it is `addons/voxel_engine/game_package.gd`. This is the game's half; the editor's is `docs/SHARED_FILE.md` in VoxelCharacterMaker, which
agrees to it, with changes that are taken in here (2026-12-31). All of it is proposed, by Claude, but for what is quoted from
the owner and what is under "Decided".

## Decided (owner)

- **One file for the whole game**, maps included, and not maps in files of their own beside it (2026-12-31: "One file").
- **It is in `/home/sass/Documents/game_dev/Diesel_world/`**, beside the two projects and in neither repository (2026-12-31).
- **Many maps of very different sizes, joined by portals**, as in Oblivion or Fallout 3 (2026-12-31). A city's districts
  may be maps of their own, with a short load between them: "Short loads are fine".

## In short

- **The file is the editor's `.chargame`**, which is a package already (a ZIP). Maps are added to it.
- **Each program writes only its own part**, and copies the other's through as it is. The policies are both's: see
  "Policies, archetypes and facts".
- **The game's part is one folder in it, `world/`.** The rest is the editor's, but for `people.json`.
- **A player's progress is never in it.**

## Who writes what

| In the file | What | Written by |
|---|---|---|
| `game.json` | Items, objects, vehicles, engines, blocks, materials, characters, signs | Editor |
| `people.json` | Policies, archetypes and facts | **Both** |
| `animations/`, `textures/`, `sign_drawings/` | Clips and pictures | Editor |
| `world/world.json` | The list of maps, and how the game starts | **Game** |
| `world/maps/<id>.vxel` | One map each | **Game** |

Each may read all of it. The format of `world/` is described here, that of the rest in VoxelCharacterMaker's SPEC.md, section 7.

### What stays out

| What | Where it is |
|---|---|
| A player's progress | A save file of its own, not designed yet |
| Movement and camera settings | `scenes/*.tres` in this repo: they belong to the program |
| Shaders, scenes, code | This repo |

## The rules

1. **Write only your own part.** The editor leaves `world/` as it is; the game leaves all else as it is.
2. **Copy from the file on disk at the moment of saving**, not from what was read when it was opened. The other
   program may have saved since.
3. **Copy without understanding.** The bytes are passed on, so a part from a newer version is safe too.
4. **Each part has its own version number.** A newer `world/` never stops the editor from opening the file. A
   newer `game.json` never stops the game from saving a map.
5. **A save cut short leaves the last one whole.** Write beside it, then swap. Each program uses its own name for
   the file beside it. If the file changed between reading and swapping, begin the save again.
6. **Names are ids.** A map points at things by id, never by the name shown. An id is not changed once used.
   Ids are spelled as in `game.json`: see "How ids are spelled".
7. **What is missing is kept and shown**, never dropped. See "When something is missing".

8. **Copy every entry that is not under `world/`**, and not a list of known folders: the editor will add more.
9. **No empty file under `world/`.** Godot's `ZIPReader` gives nothing for a damaged entry, so an empty one looks damaged. So too
   the other way: when an entry of the editor's reads as empty, the game does not save.
10. **The editor makes the file.** One with only `world/` in it has no `game.json`, and the editor cannot open it.
11. **The game does not save through its copy of `GameFile.save_to`**: that writes the editor's part as the copy understands it.

Rules 1 and 2 are for two programs with the same file open. They do not help with two copies of the *same* program:
there the last save wins, as now.

## Policies, archetypes and facts

**Built, 2027-01-01.** Owner: "there is one thing I'm going to be having both you and the editor save, the archetype policies."
How the two are put together is the editor's design and code (`core/shared_people.gd`, `GameFile.save_people`, and the
section of this name in its `docs/SHARED_FILE.md`); the game uses its copy of that.

- **They are put together piece by piece**: a policy, an archetype, a kind of fact, a value of one. What only one
  side changed is kept, whoever's it is.
- **Both changed one piece, each its own way: nothing is saved, and the person picks.** Two changes inside one policy are never mixed.
- In the game they are changed by Claude only, over its connection (`scripts/people_link.gd`, `docs/claude-map-editing.md`).
  They are checked first: `GameFile` leaves out what it cannot understand without a word, and here that is refused instead.
- **Ctrl+S saves the map, not these.** Claude saves them with `save_people`, when asked to. Until then they are in the
  running game's memory only, and are lost when it closes.
- The daily backup is made before these are saved too.
- **The editor has to have saved the file once** since its version 69. Before that there is no `people.json`, and the game
  can read the policies but not change them.
- **The people walking about are of this file** on any of its maps (owner, 2027-01-01; `scripts/townsfolk.gd`): 12 of its
  archetype `villager`. They are made again, the same people where they stand, when Claude has saved and when the game comes to the
  front after the editor has. On another map, or with no `villager` in the file, they are the built-in ones.
- Not yet: other archetypes, how many, and facts on each map (step 5 below). The player's character, and the clips everybody
  moves by, are still the built-in ones.

Checks: `tools/people_test.gd`, with the editor saving the same file in between.

## How ids are spelled

| Kind | Spelling | Example |
|---|---|---|
| Blocks, objects, held items, archetypes, policies, characters | `_` | `slab_half` |
| Materials | `-` | `black-plastic-panel` |

The exports' file names have `-` throughout, and so do today's maps. As a map is taken into the shared file, `-` becomes `_` in
the names of its blocks and objects, and not in those of materials. A placed item is two things:
`kerosene-lamp-hang` is the held item `kerosene_lamp`, placed the way `hang`.

Until step 6 the game still finds things by the exports' names, so it turns them back as it opens a map
(`VoxelSave.as_in_the_game_file`). A map in the file says so with `"ids": "game.json"`, so it still opens when it is taken out.

## What the game needs to save

### A map

| What | Today | Change |
|---|---|---|
| Blocks: shape, material, turn | In the `.vxel`, with a list of names | None |
| Objects: id, turn, palette, engines, open or not | In the `.vxel` | None |
| Tables | In the `.vxel`: one object `table` for each block of it, with a palette `top/frame/legs` of materials (`fiberglass/steel/steel`), or one for all three (`steel`). Those side by side of the same materials are drawn as one, so nothing says which belong together | None |
| Marks | In the `.vxel` | None |
| How deep the rock goes, whether it is a driving strip | In the `.vxel` | None |
| Name shown | The file's name | In `world.json` |
| **Facts**: what is true of this place | Not there | New, such as `{"city": "coco"}` |
| **People**: who is about, how many, where | Set in the scene, the same on every map: 12 of "villager", within 32 m of the middle | New |
| **Entrances**: where one arrives, and faces | Not there | New, in the `.vxel`. See "How maps fit together" |
| **Part of**: the city or district it is in | Not there | New, in `world.json` |

**Facts and people go with the editor's new archetypes.** Those are asked for with facts
(`setup_rolled(game file, archetype, number, facts)`). So a map says once that it is Coco, and its people are
dressed for Coco with nothing set on each.

One entry of `people`:

| Field | Meaning | Example |
|---|---|---|
| `archetype` | Id of the kind of person | `"office_worker"` |
| `count` | How many | `12` |
| `middle`, `roam` | Where they keep to, in meters | `[0, 0, 19]`, `32` |
| `facts` | More facts, over the map's own | `{"job": "belt_man"}` |
| `numbers` | Only for particular people: the same number is the same person each time | `[41, 7]` |

Or `character` in place of `archetype`, for one saved character.

### How maps fit together

The owner asked for the collection, the portals and a way to group districts; how it is done here is proposed.

**Groups.** Each map says what it is `part_of`: a group, or another map. That makes a tree: an engine house in Coco's
homes, in Coco.

- A group is a name and facts, with no map of its own. Coco is one.
- Facts pass down the tree, and the nearest wins: an embassy's map in Coco can have its own city's color. When a nearer fact
  settles a farther one of another kind (a city is in a region), the farther one is dropped, or the two could contradict.
- The grouping is never read from an id or a name. So a map can be renamed or moved to another group, and
  nothing that points to it breaks.
- Groups and maps share one set of ids. A map cannot be part of itself, by any way round.

**Entrances and links.** An entrance is a named spot in a map and the way one faces there, such as `north-gate`. It is
kept in the map, so it goes where the map goes. A link joins two entrances, and is kept in `world.json`, so both
ends can be checked without reading a map.

- A link works both ways, unless it has `"one_way": true`.
- A link points to the entrance's id, not its position: a gate can be moved.
- A link whose map or entrance is gone is kept and told of, as blocks are, and its door does not open.
- Door, gate, train or tunnel: one kind of link. What it looks like is the object standing there.
- One arrives beside the door, not in it, or one would go straight back.

**Where a district is in its city.** `at` is the place of the map's own 0, 0, 0 in what it is part of, in meters. It is
not needed to play. It keeps gates and landmarks in line, makes a city map possible, and leaves the way open to
join districts with no load later.

**The open land** is on the same list, but 40 to 50 km cannot be one `.vxel` that is read whole. How it is kept is not
designed (`docs/world-scale.md`).

### `world/world.json`

```json
{
	"format": "world",
	"version": 1,
	"start": {"map": "coco-homes", "entrance": "north-gate", "character": "traveler"},
	"groups": {
		"coco": {"name": "Coco", "facts": {"city": "coco"}}
	},
	"links": [
		{"from": ["coco-homes", "engine-house"], "to": ["coco-homes-engine", "door"]}
	],
	"maps": {
		"coco-homes-engine": {"name": "Engine house", "part_of": "coco-homes"},
		"coco-homes": {
			"name": "Homes",
			"part_of": "coco",
			"at": [0, 0, 0],
			"uses": {
				"blocks": ["cube", "stairs_4"],
				"materials": ["bitumen", "concrete"],
				"objects": ["door"],
				"placed": [["kerosene_lamp", "hang"]],
				"archetypes": ["office_worker"],
				"characters": [],
				"facts": {"city": ["coco"]}
			}
		}
	}
}
```

`uses` is worked out by the game at each save. With it the editor can say "3 maps use this" before something is
deleted, without having to read a map.

## When something is missing

**Built, 2026-12-31:** a block whose shape or material is gone stays in the map under its own name, turn and all
(`ShapeRegistry.stand_in`, `MaterialRegistry.stand_in`). Before, it turned into air, and the next save made that permanent.

- It is solid, and drawn in black and magenta checkers; one without its shape is a cube.
- File > Open says which are missing and how many. So does Claude's `map_info`.
- Exported again, it is itself again the next time the game starts. Or `replace` can change it, by its old name.
- It is not among the blocks to build with.
- A map that misses more than there is room for (127 materials in all) is not opened, so that nothing is lost.
- A map with missing blocks takes longer to open: 2.4 s for Coco's homes, 0.3 s without.

An object that is gone stays in the map too, as before, and is drawn as a magenta box.

Proposed: the editor warns before it deletes what a map uses, and may still delete it.

## Traps found

| Trap | Where | What to do |
|---|---|---|
| The editor's save wrote only the parts it knew, so **`world/` would have been lost** | `GameFile.save_to` | **Done**, in the editor |
| The game can read no game file newer than its copy of the character system (75 now) | `GameFile.VERSION` | Copy it in again when the editor's goes up. Until then the game can save maps, but not read the rest: the people are the built-in ones, and Claude cannot change policies |
| Ids are spelled two ways: `slab_half` in the editor, `slab-half` in its exports and so in maps | `BlockGlb.file_name` | As the editor has them: see "How ids are spelled" |
| The map `world` is **made anew and saved over** at the start of the game when the generator has changed | `VoxelWorld._ready` | The game opens the last map, and never writes over one by itself |
| Opening a door or changing an engine in play changes the map, and is saved with it | `VoxelWorld.objects` | Once there is player progress, it belongs there |

## Where the file is

In `Diesel_world/`, beside the two projects. **Not in `user://`**: that is a different folder for each
program, and for each way of starting Godot. There are three `maps` folders of this game on the owner's computer
already, two of them in launchers' own data.

The game's File > Open and Save As list the maps in the game file there, by name; "Other File" goes to any `.vxel` or
other game file. An old map is taken in by opening it and saving it as one of the game file's. There is no way yet to rename or take
out a map.

The editor's file is `Diesel_world.chargame` (2026-12-31), with all the editor's stock items, and Coco's homes as its first map.

As it is in no repository, git does not keep old copies. So the game puts one in a `backups` folder beside it before its
first save of a day, and keeps the last 10 (built; owner, 2026-12-31). The editor does not do this. Proposed, not built: the game opens the last
map there was as it starts.

## Order of work

| Step | What | Who | Difficulty | Confidence |
|---|---|---|---|---|
| 1 | **Done.** Agree on this page | Both | Low | High |
| 2 | **Built.** Leave `world/` as it is when saving (rules 1 to 5) | Editor | Low to medium | High |
| 3 | **Built.** Open and save maps in the shared file; take old `.vxel` maps in | Game | Medium | High |
| 4 | **Built.** Blocks that are missing are kept | Game | Medium | Medium |
| 4b | Groups, entrances and links, and going from one map to another in play | Game, after step 3 | Medium | High |
| 5 | People and facts on each map | Game, when archetypes are settled | Medium | Medium |
| 6 | Blocks, materials and objects read from the file as the game runs, with no export | Game, perhaps with code of the editor's | Medium to high | Low to medium |

**Step 2 came before step 3**, or the editor's next save would have taken the maps out again. It was tried from this side too, with
Coco's homes in a file written by another program, saved again after the editor had opened it: the newest maps came through byte for byte.

Until step 6 the exported folders (`shapes/`, `materials/`, `objects/`, `placed/`) stay as they are, and a new block
still has to be exported to be seen in the game.

**Before step 6, the vehicles and engines must be in the file.** A new game in the editor has none of them, only the exports here do.
File > Bring in items takes them from `examples/Vehicles.chargame` and `examples/Engines.chargame` of VoxelCharacterMaker.

Checks for steps 2 and 3, in each repo: save with the other's part there, and compare it byte for byte; save when the
other has saved since the file was opened; save with a part from a later version.

A save by the editor takes 0.2 s with 60 maps (9 MB), by its own measure; one by the game 0.2 to 0.3 s with Coco's homes, as it reads the
new file back and compares it before it takes the old one's place. Checks: `tools/game_package_test.gd`.

## The editor's answers

In full in VoxelCharacterMaker's `docs/SHARED_FILE.md`. What matters here, beside the rules above:

- "Casts" are gone: since version 62 they are `archetypes`, with `policies` and `facts` beside them. Those names stay.
- The facts there are: `GameFile.facts`, read from the file each time, as the owner adds to them.
  `PersonRoll.values_of` lists a kind's values, `PersonRoll.wrong_facts` says what is wrong with a set.
- Most of step 6 works in memory now. What is left: what `runtime/` loads by file must take it from memory too.
- There is a moment, about 20 ms, in which a save by the game could still be lost to one by the editor. Left as it is.

## For the owner to decide

1. Whether the game and the editor become one program in time. This works either way: the parts stay apart.
2. Whether the editor makes daily backups too. The game does; the editor's save makes none.
