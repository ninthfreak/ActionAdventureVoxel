# Inventory

A first version, for testing. Owner, 2026-12-31: "Pressing a key will bring up an outline of a human
with boxes on equipment spots. Each hand, two on the belt, one on the back to start. Next to it in the
same popup window will be a grid that holds the items the player is carrying."

- **I** opens and closes it, in Explore and Build. The world goes on; the player stands still.
- **Drag** an item: grid to box, box to box (the two change places), box to grid (put away).
- The person is seen **from behind**, as in play, so their right hand is on the right.
- An item keeps its square in the grid. In a box, the square is dimmed and says where the item is.
- **F** draws what is at the left hip, or puts back what is in the hand. A two-handed item goes onto the
  back instead (into the pack if the back is full), and F draws it from there when the hip is empty.

## Items

- The player has one of every held item there is: the three of the character system's own game file
  (torch, kerosene lamp, mantle torch), and those in the game files in `items/`.
- `items/Guns.chargame` is VoxelCharacterMaker's `examples/Guns.chargame`, unchanged (its commit is
  `CHARACTER_SYSTEM_VERSION`). For more items, save a game file from the editor into `items/`.
- Clothes are not in it: they are worn, not held. Guns do nothing yet but be carried.
- The nine large guns and their parts in `Guns.chargame` (cannons, radials, the Bam, the Air BAR) are
  objects, not held items, so they are not in the inventory. They are not in the block menu either.

## Places

- The five boxes are the character system's own places (`HeldItemShape.SPOTS` and the hands). The
  editor sets no limits; the game sets one. Owner, 2026-12-31: "No two handed items can be stored on
  the hips/belt." While one is dragged the hip boxes are dimmed, and the top line says why.
- An item with a second grip (seven of the ten guns) takes both hands: the other hand's box shows it
  dimmed, and what that hand had goes into the pack.
- How an item hangs is its **hang point**, set in the editor's Hang page. The guns have none yet, so
  they hang by the grip with the barrel up.
- Lights are lit in a hand, and out at a hip or on the back.
- On a ladder or a ledge both hands are needed: what they held hangs at a free place meanwhile (a
  two-handed one only on the back), still lit. With no free place it is out of sight until after.

## Not there yet

Saving what is equipped, a gamepad's way to use the window, dropping and picking up, stacks, weight.

Code: `scripts/inventory.gd` (what is where), `scripts/inventory_window.gd` (the window). Test:
`tools/inventory_test.gd`.
