# Engines: what the game needs from the editor

For the VoxelCharacterMaker session that builds the engine builder. Nothing of this is built in the
game yet.

**Decided** (owner, 2026-12-31):

- Engines will be a major thing. Equipment with a motor mated to it has a slot for one, like an
  inventory slot, and the engine that is in it is seen on it.
- Engines that are swapped come in four mount sizes: **small, medium, large, huge**. An engine goes only
  on a mount that takes its size.
- **Every vehicle can take a medium engine. Only large vehicle chassis can take a large one** as well.
- Huge is for things bigger than vehicles.
- **Tiny** engines exist too, but are built into their item. They cannot be swapped and use none of what
  is written here: no mount, no slot, no engine facts, no power check.
- Later, probably: a check that the engine is powerful enough.

**Everything else here is a proposal**, names and numbers too. Change what does not suit the editor,
and say so in the handoff note.

## The one rule that makes swapping work

A mount size is a **standard**, not a label. For each size these are the same on every engine and every
piece of equipment:

- where the engine sits: one point, one facing;
- **where the shaft comes out, from that point**, and which way it points;
- **the room**: a box no engine of that size sticks out of, and all equipment leaves free.

Then any engine lines up with any equipment of its size, and neither needs to know the other. The
editor can show the box and the shaft while either is built, and say what sticks out.

The uses, ways of moving and rooms below are proposals, but for what is decided above. Settle the rooms
with the owner, on real engines in the editor, **before many are built**, as changing one later means
going over every engine and mount of that size.

| Size | Id | For | How it is moved | Room: wide, deep, tall |
|---|---|---|---|---|
| Small | `small` | generators, compressors, winches | both hands | 0.6, 0.8, 0.6 m |
| Medium | `medium` | every vehicle; the pump jack | a cart or a hoist | 1, 1.5, 1.2 m |
| Large | `large` | large vehicle chassis | a hoist | 1.4, 2.2, 1.5 m |
| Huge | `huge` | bigger than vehicles: engine houses, factories | stays where it is built | 2, 4, 3 m |

**A mount can take more than one size**, one engine at a time: a large chassis takes medium or large. It
then says for each size where that engine sits, as their shafts come out in different places. Most
mounts take one size. Nothing fits by being smaller: a small engine does not go on a car.

## An engine's facts (its .json)

An engine is an object, exported as objects are, with this besides:

```json
"engine": {
  "mount": "medium",
  "power_kw": 7.5,
  "rpm": 600,
  "idle_rpm": 200,
  "cylinders": 1,
  "firing": [0.0],
  "weight_kg": 140
}
```

- `power_kw` and `rpm`: worked out by the editor from the parts, so that a bigger engine is a stronger
  one. The game only compares. The editor may show horsepower. Both numbers from the first, though
  power is all that is checked at first: an engine can be strong enough and too slow.
- `firing`: when each cylinder fires, as parts of one full cycle, 0 to 1. For the sound, the smoke and
  the shake.
- **Its mount point is the object's origin**, facing -z like every object. If that is awkward in the
  editor, an empty node named `Mount` instead.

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
| `shaft` | where it drives; checked against the mount size's |
| `starter` | where a hand goes: a crank, a rope, a button |
| `fuel` | where it is filled |

## A piece of equipment's facts

A list, as something may have two:

```json
"engine_mounts": [{
  "name": "Engine",
  "fits": {
    "medium": {"on": "", "path": "Engine mount medium", "place": [0.0, 0.5, 2.6], "way": [0.0, 0.0, -1.0]}
  },
  "needs_kw": 5.0, "needs_rpm": 0,
  "clip": "Pump", "turns": 60.0,
  "comes_with": "single_cylinder"
}]
```

- `fits`: each size it takes, and where that size sits. A large chassis has `"medium"` and `"large"` here;
  any other vehicle has `"medium"`.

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
| Showing what does not fit while building | Refusing an engine of another size, and saying why |
| Working out power from the parts | Whether it is enough, and what happens if not |
| | Starting, stopping, speed, sound, smoke |

## Not now, but leave room

Fuel type and use, heat, wear, damage, tuning. Extra keys in `"engine"` do no harm: the game reads
only those it knows.

## In what order

1. The mount sizes, as a standard, with the box and the shaft shown in the editor.
2. One engine and the pump jack with a mount. That is enough for the game to build the slot.
3. A large vehicle chassis that takes medium and large.
4. Power from the parts, points, firing order.
5. Small engines carried by hand.
