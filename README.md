# ActionAdventureVoxel

A voxel action RPG in Godot 4.7. So far there is a world to walk around in and tools to
build it. There is no combat or other gameplay yet.

## Run it

1. Open Godot 4.7 and import the `project.godot` in this folder.
2. Press Play (F5).

The first start generates a town and saves it as your map. After that, the same map opens.

## Three modes

Switch with the keys, or in the **Mode** menu.

| Key | Mode | What it is for |
|---|---|---|
| F1 | Explore | Walk around as the character, seen from above |
| F2 | Build | Place and remove blocks, in first person |
| F3 | God | Fly freely and shape the world with tools |

## Controls

**Walking (Explore and Build)**

| | Keyboard | Gamepad |
|---|---|---|
| Move | WASD or arrow keys | Left stick |
| Run | Hold Shift | Right trigger |
| Jump | Space | Bottom button (A) |
| Draw what is at the left hip (or on the back), or put it back (the flashlight, to start) | F | Top button (Y) |
| Inventory: open or close | I | |
| Open or close a door | E | Left button (X) |
| Start or stop an engine | E | Left button (X) |
| Connect a belt from a belt wheel, or take it off | E | Left button (X) |
| Change the pictures on a sweep board | E | Left button (X) |
| Turn the camera (Explore) | | Right stick |
| Camera Tuner: angle, zoom, sun | L | |
| Movement sliders: speed, turning, jump | M | |

**Build**

| | |
|---|---|
| See which block that is, and where (the Look tool, which the mode starts with) | Left click |
| Put a marker on a block, with the Look tool | Double-click |
| Take a marker away, with the Look tool | Right click on it |
| Choose a block or an object to place, or the Delete tool | Tab |
| Place or remove a block | Left click |
| Put that away, back to the Look tool | Right click |
| Copy the block or object you look at | Hold Tab |
| Turn the block | R |
| Choose which way is up | Hold R, then the arrow keys |
| Start an engine, connect a belt or take it off | Point at it and press E |
| Start or stop flying | Double-tap Space (gamepad: A) |
| Up / down, while flying | Hold Space / C (gamepad: A / B) |
| Faster, while flying | Hold Shift |
| Free the mouse for the menus | Esc |

**God**

| | |
|---|---|
| Use the tool | Left click |
| Look and fly | Hold right click, then WASD |
| Up / down | Space / Ctrl, while flying |
| Faster | Shift, while flying |
| Fly speed | Mouse wheel, while flying |
| Hide the floors above | Page Up / Page Down |

**Any mode:** Ctrl+S saves the map. The File menu has New, Open and Save As.
New asks what to generate: hills, a lake, a river, a town, trees, ore boulders, a mine, caves. Nothing checked is flat grass.
Ctrl+Z undoes, and Ctrl+Shift+Z redoes.

## Editing the map with Claude Desktop

Set up once, in this folder. Then quit Claude Desktop fully and start it again:

```bash
python3 tools/map_mcp.py --setup
```

After that:

1. Start the game from Godot, then talk to Claude Desktop.
2. In Build mode double-click a block to put a marker on it (or press **Tab**, pick **Marker Tool**, and click). It gets a number. Right click on a marker takes it away.
3. Say what you want: "Put a well at mark 1", "Build a wall from mark 2 to mark 3".

- Your marks are blue. Claude's are yellow and say "Claude".
- The Delete tool takes a marker away, and Ctrl+Z brings it back.
- God mode's **Marks** tool puts them down too, and lists them: name one, fly to it, or take it away.
- Say "remove my marks" and they are gone. This has no undo.
- Say "take me to mark 4" and Claude stands your character there.
- Ctrl+Z takes back what Claude did. Claude cannot save: Ctrl+S is yours.
- It can stand objects there too: "Put a telephone on the table at mark 4".
- The ground is solid stone down to y -128. Say "dig a mine entrance at mark 1", then "take it deeper and end in a T".

How it works is in `docs/claude-map-editing.md`.

## Where things are

| Folder | What is in it |
|---|---|
| `scenes/`, `scripts/`, `ui/` | The game: player, cameras, modes, tools, menus |
| `addons/voxel_engine/` | The world: blocks, map files, the town generator |
| `shaders/` | How blocks are drawn |
| `shapes/`, `materials/` | The blocks, exported from VoxelCharacterMaker's editor |
| `core/`, `runtime/`, `assets/` | The character system, copied from VoxelCharacterMaker. Never edit it here |
| `tools/` | Tests, and the script that copies the character system in |
| `docs/` | Designs, and what was done and why. Start with `docs/INTEGRATION.md` |

`CLAUDE.md` says who owns what, and how work is done here.

## Tests

Each prints "all checks passed" at the end.

```bash
godot --headless --fixed-fps 60 --path . --script res://tools/walk_test.gd
```

`map_file_test.gd`, `paint_test.gd` and `map_link_test.gd` run the same way. `block_shader_test.gd` draws, so
it needs a screen: leave out `--headless`.

## What comes next, roughly in build order

1. ~~Movement and camera feel~~ (done)
2. ~~Real voxel character model and simple animation~~ (done)
3. Zelda-style combat (one clear action at a time)
4. The defeat → capture state transition
5. One captivity scenario end-to-end (the shared "captivity spine")
6. Generalize the spine into prison / slavery / ransom configurations

Each is meant to be something you can run and react to before moving on.
