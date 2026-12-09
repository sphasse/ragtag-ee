# Gun platforms

Stationary weapon platforms that track enemy player ships and fire HVLI shells.
Contributed by Kuri148 (PR #1). Lives in `ee/ragtag/world/shared/platforms.lua` (`PLATFORMS`, loaded by `core.lua`;
installed to `scripts/ragtag/world/shared/platforms.lua`).
Ported from the **Barrage** and **Lance** platforms in *Unstable 235*
(`scenario_69_unstable235.lua`, EE-2024.12.08) to the EE-2026.09.22PR engine.

| Kind | Barrels | Cadence | Feel |
|---|---|---|---|
| `barrage` | 3, in a tight fan 5° apart | every 4.8 s | a spread of shells sweeping ±6° across the ship |
| `lance` | 1 | every 2.8 s | one stream walked ±2° back and forth over the ship (2.2 s sweep) |

![Barrage and lance platforms firing on a ship, seen on radar](platform_radar.png)

## In the Drift

The universe places them from its `gun_platforms` data (`verse/drift.lua`; extensions can add more):
`{kind = "lance", fac = "Relic", x = 12, y = -95, max_range = 7}` (x, y and max_range in U). `VERSE.build`
spawns them and `VERSE.update` runs `PLATFORMS.update`. Three Relic platforms stand in the Boneyard, well away
from the Ashgrave Annex. Being Relic, they fire on any crew in range; they answer hails like the drones
(base64). They can be destroyed and are rebuilt every session. The Boneyard arc's Annex hack quiets them with the drones
(they turn Derelict and hold fire; a GM reset gives them back to the Relic).

## Behaviour

- **Range:** a platform fires whenever the nearest enemy player ship is within its
  `max_range`, all the way down to point blank. Getting in close doesn't help.
  To give crews a safe pocket under the guns, set `min_range_fraction`
  (e.g. `0.2` = holds fire inside 20% of range).
- **Aim:** it turns toward that ship at `turn_rate` (45°/s) and doesn't fire until
  it's pointed at it. It starts turning at 150% of range, so it's usually already
  facing the ship when the ship enters the band.
- **Hit rate** (playtest 2026-11-20): on a stationary Light Freighter 5U out, about one hit every 7-8 s from
  either kind (10 damage each). They don't lead their shots: a ship moving across the line is mostly missed.
  The PR's ±10° sweep (and 8° barrage fan) were tuned for bigger targets: a freighter was hit by about 1 shot
  in 10, and the lance's 3 s sweep fell in step with its 2.8 s cadence, missing for half a minute at a time.
- **Strafe:** while firing, the aim sweeps either side of the ship (lance ±2°, barrage ±6°; default 10°), one full sweep
  every 3 s. Ships sitting still get hit; ships moving across the line can slip between sweeps.
- Shells fly just past `max_range` (5% overshoot) and then expire. Each does 10 damage
  (stock HVLI). Platforms only shoot at factions hostile to them (`isEnemy`).

## Using it

A scenario of its own (core.lua already loads `PLATFORMS`; a scenario without the ragtag core can
`require("ragtag/world/shared/platforms.lua")`):

```lua
function init()
    VERSE.setupFactions()
    VERSE.build{session = 1}
    local x, y = VERSE.at("Some Place", 6, -3)          -- 6u east, 3u north of a universe place
    PLATFORMS.spawn{kind = "barrage", x = x, y = y, faction = "Corsairs"}
    PLATFORMS.spawn{kind = "lance",   x = x + 4000, y = y, faction = "Corsairs", max_range = 8000}
end

function update(delta)
    PLATFORMS.update(delta)
end
```

Any value in `PLATFORMS.defaults` or `PLATFORMS.kinds` can be overridden per platform:
`template`, `callsign`, `max_range`, `min_range_fraction`, `turn_rate`, `strafe_degrees`,
`strafe_period`, `barrels`, `fan_spread`, `interval`, `shell_speed`, `shell_damage`, `aim`
(starting heading). `PLATFORMS.spawn` returns the station, so `setHull`, `setShieldsMax`,
`setCanBeDestroyed`, etc. work as usual. Dead platforms drop out of the list automatically.

### Hackable emplacements

`body = "ship"` builds the platform on a ship body (the "Defense platform" hull, its own beams removed, held
still) instead of a station, so **Relay can hack it**: EE's hacking works on ship systems, and a station has
none. With `hack_secs = N`, any of its systems hacked to `hack_at` (default 0.75) shuts it down for N seconds:
no turning, no firing. The hack is used up (its levels go back to 0), so shutting it down again takes a new
hack. `on_hacked(t)` is called when it goes down; `PLATFORMS.isOff(t)` tells whether it is down;
`PLATFORMS.entry(obj)` finds a platform's entry. The Road to Ostia's port guns use it
(`ee/ragtag/missions/ostia.lua`, two minutes):

```lua
PLATFORMS.spawn{kind = "lance", body = "ship", faction = "Concord Hostile", x = x, y = y,
    max_range = 7000, hack_secs = 120, on_hacked = function(t) ... end}
```

Try it: the **Platform Range (test)** scenario (`scenarios/_battlelab/scenario_89_platform_range.lua`, parked
with the labs: rename the folder to `battlelab` to install it) puts one of each kind in front of a
Light Freighter.

## Porting notes (EE-2024.12.08 → EE-2026.09.22PR → EE-2026-10-31)

- The original fired shells with `HVLI():setPosition(...):setRotation(...):setLifetime(...)`.
  **The new engine has no `HVLI()` constructor**, so that line throws a LUA-Error on the first shot.
  `fireShell()` builds the shell from components instead (`missile_flight`, `explode_on_touch`,
  `lifetime`, `physics`, `radar_trace`, `radar_signature`, `constant_particle_emitter`, `sfx`), the same
  set and values the engine uses for a tube-fired HVLI (`MissileSystem::spawnProjectile`).
- The `lifetime` component's field is `lifetime` on EE-2026.09.22PR (what the campaign is played, released and
  tested on) and `maximum` on later development builds (2026-10-31). The shell tries `lifetime`,
  then `maximum`, so it works on both. (A fix that set only `maximum` broke every shot on EE-2026.09.22PR:
  the platforms looked as if they weren't hostile.) A shot that still fails is logged once
  (`PLATFORMS._fire_error`) and its half-built shell removed, instead of raising every time.
- The engine also gives HVLIs `destroyed_by_area_damage`, which can't be set from Lua. The only
  difference: EMP and energy blasts don't shoot these shells down.
- Shells carry `explode_on_touch.owner = platform`, so a platform can't hit itself.
  (The original relied on spawning shells 800 units out instead.)
- The original's settings (`Enemies` difficulty, the `Directorate` faction, warp-in effects,
  sector garrisons) were specific to that scenario and aren't carried over; pass `faction`
  and tune `interval`/`barrels` per platform instead.

Tested on EE-2026.09.22PR, headless (Kuri148, and `tests/core/platforms.lua`), and on a 2026-10-31 development build. Fires from point blank out to 100% of range and holds
beyond it (7.9u fires and 8.1u holds for an 8u lance). Doesn't fire until aimed. Sweep stays within ±10°
of the target bearing. Shells damage the player ship. No LUA-Errors in the log.
