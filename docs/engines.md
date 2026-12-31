# Engines: what the game needs from the editor

For the VoxelCharacterMaker session that builds the engine builder. Nothing of this is built in the
game yet.

**Decided** (owner, 2026-12-31):

- Engines will be a major thing. Equipment with a motor mated to it has a slot for one, like an
  inventory slot, and the engine that is in it is seen on it.
- Engines that are swapped come in four sizes: **small, medium, large, huge**.
- **A small engine goes in anything.** "The only question will be if it has enough power to actually move
  it."
- **Every vehicle can take a medium engine. Only large vehicle chassis can take a large one.**
- Huge is for things bigger than vehicles.
- **Tiny** engines exist too, but are built into their item. They cannot be swapped and use none of what
  is written here: no mount, no slot, no engine facts, no power check.
- So power decides: an engine that fits may still be too weak to move the thing.

**Everything else here is a proposal**, names and numbers too. Change what does not suit the editor,
and say so in the handoff note.

## The one rule that makes swapping work

**A mount has one size: the biggest engine it takes. Every smaller one goes in it too.** (Decided for
small engines, and for medium ones in vehicles. That a medium or a large one also goes in a huge mount
follows the same rule, and is proposed.)

So that any engine lines up with any mount, **they meet at the shaft**, not at the bolts:

- on an engine, the end of its shaft is the mount point: one point, one way out;
- on the equipment, the mount is where a shaft has to come in, and which way;
- the engine lies back from there, on its side of the shaft.

A smaller engine has its shaft lower, so its feet would hang in the air over a bed made for a bigger
one. So each size has a **standard height from its feet to its shaft**, and the gap is filled with a
stand, as people would build one. Proposed: the game makes the stand, a plain steel frame as high as the
difference; no engine or equipment is made with one.

Each size also has a **room**: a box, back from the shaft, that no engine of that size sticks out of and
that equipment with a mount of that size leaves free. The editor can show the box and the shaft while
either is built, and say what sticks out.

The uses, ways of moving and rooms below are proposals, but for what is decided above. Settle the rooms
with the owner, on real engines in the editor, **before many are built**, as changing one later means
going over every engine and mount of that size.

| Size | Id | A mount of this size is on | How the engine is moved | Room: wide, deep, tall | Feet to shaft |
|---|---|---|---|---|---|
| Small | `small` | generators, compressors, winches | both hands | 0.6, 0.8, 0.6 m | 0.25 m |
| Medium | `medium` | every vehicle but the large; the pump jack | a cart or a hoist | 1, 1.5, 1.2 m | 0.5 m |
| Large | `large` | large vehicle chassis | a hoist | 1.4, 2.2, 1.5 m | 0.6 m |
| Huge | `huge` | bigger than vehicles: engine houses, factories | stays where it is built | 2, 4, 3 m | 1.2 m |

## An engine's facts (its .json)

An engine is an object, exported as objects are, with this besides:

```json
"engine": {
  "size": "medium",
  "power_kw": 7.5,
  "rpm": 600,
  "idle_rpm": 200,
  "cylinders": 1,
  "firing": [0.0],
  "weight_kg": 140
}
```

- `power_kw` and `rpm`: worked out by the editor from the parts, so that a bigger engine is a stronger
  one. **These matter most of all here**: they are what stops a small engine from doing a big one's work.
  The editor may show horsepower.
- `weight_kg`: a vehicle has to move its engine too.
- `firing`: when each cylinder fires, as parts of one full cycle, 0 to 1. For the sound, the smoke and
  the shake.
- Its mount point is the end of its shaft: an empty node named `Shaft` in the .glb, facing out along it
  (its -z), and a point of the kind `shaft` below.

## An engine's moving pieces

- **One clip, "Running", of exactly one full cycle**, looping without a jump. The game plays it faster or
  slower with `AnimationPlayer.speed_scale`. A four-stroke's cycle is two turns of the shaft, so also
  `"turns": 2` on that clip.
- **Not marked "runs by itself"**: the game starts and stops it.
- Pieces that move for themselves: flywheel, pistons and rods, fan, valves.

## An engine's points

As a gun's outlets are: a `kind`, a `place`, a `way`, a node in the .glb.

| Kind | For |
|---|---|
| `exhaust` | smoke and sound (there is one already, for guns) |
| `shaft` | the end of the shaft: its mount point |
| `starter` | where a hand goes: a crank, a rope, a button |
| `fuel` | where it is filled |

## A piece of equipment's facts

A list, as something may have two:

```json
"engine_mounts": [{
  "name": "Engine",
  "size": "medium", "on": "", "path": "Engine mount",
  "place": [0.0, 0.5, 2.6], "way": [0.0, 0.0, -1.0],
  "needs_kw": 5.0, "needs_rpm": 0,
  "clip": "Pump", "turns": 60.0,
  "comes_with": "single_cylinder"
}]
```

- `size`: the biggest it takes. A large chassis has `"large"`, any other vehicle `"medium"`.
- `place` and `way`: where the shaft comes in, and which way it points as it does.
- `needs_kw`: under this it does not move at all, and the game says so. For something that stands still
  that is the whole check.
- A **vehicle** has `"weight_kg"` in its facts besides. The game works out from power and weight how
  fast it goes and what hills it climbs, so between "will not move" and "goes well" there is "crawls".
- `name`: what the slot is called on the screen.
- `path`: an empty node in the .glb, which the game puts the engine under. If it is on a moving
  piece, `on` says which, as for spots.
- `clip` and `turns`: what the engine drives, and how many turns of the shaft one round of that clip
  takes. So the pump and its engine stay in step at any speed. With an engine mount that clip should
  **not** run by itself: no engine, no movement.
- `comes_with`: the id of the engine it has when it is placed, or "" for none.
- **It must look right with the mount empty.** The pump jack's engine is part of its body now, so it has
  to come off and become an engine of its own, and the pump jack needs a mount. It is a good first pair
  to try all this with.

## An engine in the hands

Only small ones are carried (proposed).

- An engine keeps **one id for good**, whatever it is renamed: saved maps and inventories hold it.
- How it is carried follows from its size (the table above), so it needs no setting of its own.
- One that is carried needs what held items have: grips, and a hang point for the back.
  **An open point for the editor**: a thing is an object or a held item today, and an engine is both.
  A torch has `placed` ways to stand in the world, which may be the pattern.
- Its picture for the inventory the game makes.

## Who owns what

| The editor | The game |
|---|---|
| Shapes, mounts, shafts, power, clips, points | Which engine is in which slot, and saving it |
| Showing what does not fit while building | Refusing an engine that is too big, and saying why; the stand under a small one |
| Working out power from the parts | Whether it is enough, and what happens if not |
| | Starting, stopping, speed, sound, smoke |

## Not now, but leave room

Fuel type and use, heat, wear, damage, tuning. Extra keys in `"engine"` do no harm: the game reads
only those it knows.

## In what order

1. The sizes, as a standard, with the box and the shaft shown in the editor.
2. One engine and the pump jack with a mount. That is enough for the game to build the slot.
3. Power from the parts, and a small engine beside it, too weak for the pump jack: the case that matters.
4. A vehicle, then a large chassis. Points, firing order.
5. Small engines carried by hand.
