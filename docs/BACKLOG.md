# Backlog

Refinements we've decided are worth doing, but not yet. Story arcs and their plans live in
`scenarios/sandbox/plan.md`; this file is for polish and mechanics. Each item says why, what we know, and how to
start, so it can be picked up cold. Remove an item when it's built (the commit says so).

## Look at the whales on a real screen (added 2026-12-21)

The whales came in from Kuri148's PR #2 lighter than submitted, with 2,016 triangles and 24 poses a stroke instead of
5,920 and 48. Renders of the lighter mesh matched the original; 24 poses is the user's pick, to see whether it looks
smooth enough. A headless game draws and plays nothing, so nobody has yet seen them in EmptyEpsilon itself. At a
session:
- **Main screen.** Send one with **World Plugins → Whales → Whale near ship** and watch it on the main screen. If the
  stroke steps, raise `FRAMES` in `tools/make_space_whale.py` and `frames` in `FLIPBOOK.define("whale", ...)`
  (`ee/ragtag/world/whales.lua`) to 32 or 48, then run `check.py --fix`. It costs about 120 KB a pose.
- **Songs.** Hear them on the server, then switch **Songs** to client and check a second PC that has the client zip.
- **Hitch.** Watch for a stutter the first time a whale comes into view; every pose loads then.

## One entity per animated model: an EmptyEpsilon change (added 2026-12-21)

`FLIPBOOK` gives each pose its own entity because `MeshRenderComponent::getMesh()` (EmptyEpsilon
`src/components/rendering.cpp`) caches the mesh pointer and never looks at the name again. A script's change of
`mesh_render.mesh` replicates to clients as the new name only, so nothing reloads. If the engine remembered the name
it loaded and reloaded when it differs (a few lines), one entity per model would do: 24 poses drawn would become 1.
This is a candidate for the upstream contributions, on hold until after the Sunday playtest. Once an engine with it is
pinned, switch `FLIPBOOK.setPhase` to set the mesh name on one entity; the plugins using it need no change.

## Bake the docked launch's placement (added 2026-12-20)

The docked Finch (and Linnet) is now seated on the bow and its model drawn on the stern flank (`RT.SHUTTLE.seat` /
`place`, built 2026-12-20). Seen on screen 2026-12-20: the location and the small tug's size (`S.MODEL` "space_tug"
at `S.MINI` 0.35) are right; it sat a little below the Magpie's centreline, so `up` went from 0 to 15 (an estimate:
about 1.2 times the tug's height), not yet seen. `RT.SHUTTLE.PLACE` in `ee/ragtag/core/shuttle.lua` (aft 40, out 30,
up 15, size x1.0) still wants a look with the heavy frame. At a session, open the GM's **Ship
Upgrades → <ship> → Launch placement...**, nudge until it sits right on the hull (with the Light Freighter and with the
heavy frame, whose hull is bigger), press **Show numbers**, and put those values in `S.PLACE` (one set per frame if
they differ: the heavy frame may want its own).
