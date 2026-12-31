# Inventory

A first version, for testing. Owner, 2026-12-31: "Pressing a key will bring up an outline of a human
with boxes on equipment spots. Each hand, two on the belt, one on the back to start. Next to it in the
same popup window will be a grid that holds the items the player is carrying."

- **I** opens and closes it, in Explore and Build. The world goes on; the player stands still.
- **Drag** an item: grid to box, box to box (the two change places), box to grid (put away).
- The person is seen **from behind**, as in play, so their right hand is on the right.
- An item keeps its square in the grid. In a box, the square is dimmed and says where the item is.
- **F** swaps the right hand and the left hip: it draws what hangs there, and puts it back.

## Items

- The player has one of every held item there is: the three of the character system's own game file
  (torch, kerosene lamp, mantle torch), and those in the game files in `items/`.
- `items/Guns.chargame` is VoxelCharacterMaker's `examples/Guns.chargame`, unchanged (its commit is
  `CHARACTER_SYSTEM_VERSION`). For more items, save a game file from the editor into `items/`.
- Clothes are not in it: they are worn, not held. Guns do nothing yet but be carried.

## Places

- The five boxes are the character system's own places (`HeldItemShape.SPOTS` and the hands). Any
  held item can be at any of them; the editor sets no limits.
- An item with a second grip (seven of the ten guns) takes both hands: the other hand's box shows it
  dimmed, and what that hand had goes into the pack.
- How an item hangs is its **hang point**, set in the editor's Hang page. The guns have none yet, so
  they hang by the grip with the barrel up: fine on the back, but a long one at a hip crosses the
  chest and reaches the face.
- Lights are lit in a hand, and out at a hip or on the back.
- On a ladder or a ledge both hands are needed: what they held hangs at a free place meanwhile (a
  long item on the back if it can), still lit. With no free place it is out of sight until after.

## Not there yet

Saving what is equipped, a gamepad's way to use the window, dropping and picking up, stacks, weight.

Code: `scripts/inventory.gd` (what is where), `scripts/inventory_window.gd` (the window). Test:
`tools/inventory_test.gd`.
