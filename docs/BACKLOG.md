# Backlog

Refinements we've decided are worth doing, but not yet. Story arcs and their plans live in
`scenarios/sandbox/plan.md`; this file is for polish and mechanics. Each item says why, what we know, and how to
start, so it can be picked up cold. Remove an item when it's built (the commit says so).

## Bake the docked launch's placement (added 2026-12-20)

The docked Finch (and Linnet) is now seated on the bow and its model drawn on the stern flank (`RT.SHUTTLE.seat` /
`place`, built 2026-12-20). Seen on screen 2026-12-20: the location and the small tug's size (`S.MODEL` "space_tug"
at `S.MINI` 0.35) are right; it sat a little below the Magpie's centreline, so `up` went from 0 to 15 (an estimate:
about 1.2 times the tug's height), not yet seen. `RT.SHUTTLE.PLACE` in `ee/ragtag/core/shuttle.lua` (aft 40, out 30,
up 15, size x1.0) still wants a look with the heavy frame. At a session, open the GM's **Ship
Upgrades → <ship> → Launch placement...**, nudge until it sits right on the hull (with the Light Freighter and with the
heavy frame, whose hull is bigger), press **Show numbers**, and put those values in `S.PLACE` (one set per frame if
they differ: the heavy frame may want its own).
