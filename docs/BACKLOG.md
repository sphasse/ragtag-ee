# Backlog

Refinements we've decided are worth doing, but not yet. Story arcs and their plans live in
`scenarios/sandbox/plan.md`; this file is for polish and mechanics. Each item says why, what we know, and how to
start, so it can be picked up cold. Remove an item when it's built (the commit says so).

## The docked Finch shown on the Magpie's hull (added 2026-12-20)

**Why:** a launch riding the clamp is hidden today (no model, blip, name, exhaust or impulse engine; the carrier's
radar icon shows it instead: `RT.SHUTTLE.hide`, `ICONS`). Showing its 3D model on the Magpie's stern, alongside the
hull like a Firefly's shuttles, would look better on the main screen.

**What the engine allows** (EmptyEpsilon EE-2026.09.22PR, `src/systems/docking.cpp`):
- Docking completes on contact; the docked offset is the launch's position relative to the carrier's centre at that
  moment (plus 2 units), in the carrier's frame. Scripts can't set the offset (`docked_offset` is not bound), but it
  follows wherever the launch touches.
- Every frame a docked ship is placed at carrier + offset and **turned to face straight away from the carrier's
  centre** (line 58). Its rotation can't be set.
- `mesh_render.mesh_offset` is scriptable, synced to clients, and applied after the rotation
  (`rendering.cpp`, `calculateModelMatrix`): it moves the model, not the ship.

**The approach:** seat the launch on the bow, on the centreline (back it into the nose), so "facing away from the
centre" is the carrier's own heading; then slide only its model back to the stern flank with `mesh_offset`. The docking
system moves it in the same frame as the carrier, so no lag at warp. Keep everything else hidden (blip, callsign,
exhaust, impulse engine, beam), and decide whether the radar icon stays.

**Open points:**
- A pilot who docks from another angle leaves it skewed: re-seat it (undock, place at the bow, dock again) while its
  model is still hidden.
- Two launches (the heavy frame) both seated on the bow, models on opposite flanks: check the overlapping bodies don't
  jitter.
- Its invisible body sits at the bow: something flying into the nose touches the launch, not the Magpie.
- Placement is by eye: add temporary GM buttons to nudge the model's offset during a session, then bake the numbers.
  The extra half-turn in `calculateModelMatrix` flips the offset's sign: check which way is aft.
- Tests: the docked offset points dead ahead after docking (and after a re-seat); `mesh_offset` set while docked and
  zero after launch; `tests/core/shuttle.lua`, `tests/core/frame.lua`.
