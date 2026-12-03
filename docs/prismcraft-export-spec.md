# PrismCraft export format — see PrismCraft's README

**This repo does not describe the block export format.** PrismCraft owns it, and
its README is the only authority:

> https://github.com/ninthfreak/PrismCraft — "The export contract"

In short, so you know whether you need to go read it: PrismCraft v2 exports
**shapes only — no UVs, no textures, no vertex colors, no materials**. Texturing is
this repo's job, computed in-shader from world position.

## Why this file is a stub

It used to hold a v1 spec of our own, which asked PrismCraft for low-poly geometry
with the 32x32 texture embedded as a real texture. That is **out of date in both
directions**: PrismCraft moved to v2 and now exports no textures at all, and keeping
a second copy of someone else's format here is how the two drift apart. Read theirs.

The files in `blocks/` are still v1 exports with their textures baked in as
geometry. Moving them to v2 is phase 1 — see `INTEGRATION.md`.
