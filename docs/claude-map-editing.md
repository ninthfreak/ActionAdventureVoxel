# Editing the map with Claude Desktop

Asked for by the owner on 2026-12-30: an MCP server, so that Claude Desktop can make big
changes to a map, and a way to mark spots in the game for both to point at. How to set it up
and use it is in the README.

## The parts

```
Claude Desktop  --stdin/stdout, MCP-->  tools/map_mcp.py  --port 47810-->  the running game
```

| File | What it does |
|---|---|
| `tools/map_mcp.py` | The bridge Claude Desktop starts. Describes the tools to Claude and passes calls on. Plain Python, nothing to install |
| `scripts/map_link.gd` | Listens in the game, and does what is asked |
| `scripts/map_edit.gd` | Works out a list of steps (boxes, hills, houses, copies) into blocks |
| `scripts/marks.gd` | Draws the marks |
| `scripts/god_tools/mark_tool.gd` | God mode's Marks tool: puts markers down and lists them |
| `tools/map_link_test.gd` | Checks all of it but the bridge and the pictures |

## What Claude can do

- **Look:** `map_info`, `list_blocks`, `picture`, `read_heights`, `read_blocks`
- **Change:** `edit_map`, `undo_edit`. A step `belt` joins two belt wheels (`docs/belts.md`),
  and `sign` sets what a sweep board shows (`docs/sweep-boards.md`)
- **Point:** `list_marks`, `put_mark`, `remove_mark`, `show_place`
- **Move the player:** `move_player` stands the character in a cell, facing something. Refused in a wall or in midair.

## Choices made

- **The running game does the work**, not a program that changes map files: the owner sees
  each change at once, and there is one piece of code that knows what a block is.
- **One `edit_map` is one step of Undo**, through `VoxelWorld.edit`. A mistake in any of its
  steps changes nothing, and Claude is told which step and why.
- **Claude cannot save, open or make maps,** or take back the owner's own changes.
  It takes away the owner's marks only when asked to, and has to say so (`person_asked`).
- **A mark is a marker block** that the owner puts down with a double-click on a block in Build mode, or its Marker tool (owner, 2027-01-01: "where you lay
  down a marker block rather than select an existing block"; it was the K key, on the block pointed at). It takes the
  cell a block would, and nobody bumps into it. It is saved in the map file (`marks`). The Delete tool takes it away. Undo
  takes back what the owner did to marks, not what Claude did.
- **Only this computer can connect**, and only to a game started from Godot, not an exported one.
  Any program on this computer could connect, though: there is no password.
- Houses and trees are the map generator's own (`MapGenerator._place_building`).

## Policies and archetypes (2027-01-01)

With a map of a shared game file open, Claude can also work on that file's policies, archetypes and facts
(`scripts/people_link.gd`; what they are and how they are saved: `docs/shared-game-file.md`).

| Tool | What |
|---|---|
| `list_people` | What there is, what each aspect of a person can be, or the clothes and held items |
| `get_policy`, `set_policy` | Read, make or change a policy |
| `set_archetype`, `set_facts`, `delete_people` | The rest |
| `roll_people` | Roll up to 500 and count what comes up |
| `save_people` | Save them; asks the person when the editor changed the same thing |
| `drop_people_changes` | Forget what is not saved. There is no undo step by step |

The editor's own connection can do the same, and also shows pictures of the people.

## Under the ground (2026-12-30)

Every map is solid stone from its crust down to y -128 (`Floors.LOWEST_Y`), so that mines and
caverns can be dug anywhere, by hand or by Claude. Minecraft's goes about as far under its sea level (126 blocks).

- `VoxelWorld.fill_under` lays it, for generated and new maps. A map saved before has no `depth`
  in its file and gets it when it is opened; what was built there stays.
- Rock costs next to nothing until it is dug: a block with full blocks on all six sides is neither
  drawn nor collided with, across chunks too (`chunk_node.gd`). The town draws 47,000 blocks this
  way, where it drew 87,000 with the thin crust and the chunks' edges.
- The outer side and the underside of the map are not drawn: nobody is ever there.
- Digging: the steps `tunnel` (a path of points, stairs where it goes down, wooden frames; a T is a
  second tunnel that starts in the middle of the first) and `cave`.
- In Explore, under the ground, all above the player is taken away for 60 m around and the sky is
  black (`player.gd`, `_under`); the soft cutaway of houses left the ground over a mine in the way.
- God mode's floor slider goes down to the bottom.
- It is dark down there: `docs/dark-and-lamps.md`. Claude's pictures show it lit, so that it can see what it digs.

## Limits

- 300,000 blocks changed in one edit. 280,000 took 3 seconds on the cloud container, and the
  game stands still meanwhile.
- A picture with `hide_above` cuts the game's own view too, for one frame.
- God mode opens with no tool picked, so a click there changes nothing until one is (the terrain brush raised
  mounds by accident). Clicking the picked tool again puts it away.
- The Marks list is in God mode only. Markers are put down in Build mode and God mode.
- Only one running game can be reached: a second one finds the port taken, and says so in the
  output.
- Checked with the official MCP client (Python, 2.4.1), in the 2026-07-28 protocol and the
  one before. Not checked with Claude Desktop itself: the cloud container has none.
