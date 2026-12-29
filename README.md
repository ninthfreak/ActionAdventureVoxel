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
| Turn the camera (Explore) | | Right stick |
| Camera Tuner: angle, zoom, sun | L | |
| Movement sliders: speed, turning, jump | M | |

**Build**

| | |
|---|---|
| Place or remove a block | Left click |
| Choose a block, or the Delete tool | Tab |
| Copy the block you look at | Hold Tab |
| Turn the block | R |
| Choose which way is up | Hold R, then the arrow keys |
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
Ctrl+Z undoes, and Ctrl+Shift+Z redoes.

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

`map_file_test.gd` and `paint_test.gd` run the same way. `block_shader_test.gd` draws, so
it needs a screen: leave out `--headless`.

## What comes next, roughly in build order

1. ~~Movement and camera feel~~ (done)
2. ~~Real voxel character model and simple animation~~ (done)
3. Zelda-style combat (one clear action at a time)
4. The defeat → capture state transition
5. One captivity scenario end-to-end (the shared "captivity spine")
6. Generalize the spine into prison / slavery / ransom configurations

Each is meant to be something you can run and react to before moving on.
