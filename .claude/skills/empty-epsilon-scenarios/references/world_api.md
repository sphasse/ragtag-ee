# World plugin API reference

The WORLD engine hosts ambient, persistent session features — things that run
the whole time, independent of story arcs (MISSIONS) or player-triggered jobs
(JOBS). Load everything with `require("ragtag/world.lua")`.

---

## Authoring a world plugin

Create `ee/ragtag/world/<name>.lua`. At the bottom call `WORLD.register(_P)`.
Add `require("ragtag/world/<name>.lua")` to `ee/ragtag/world.lua`.

### Module interface

| Field | Type | Notes |
|---|---|---|
| `P.id` | string | Unique key, e.g. `"defenders"` |
| `P.name` | string | Human-readable name for logs |
| `P.defaults` | table | Default config values — overridable at runtime via `WORLD.set` |
| `P.default_enabled` | bool | `false` = starts disabled (default: true) |
| `P.init(state)` | function | Called once before the first update tick |
| `P.update(state, delta, now)` | function | Called every frame while enabled and at least one player ship is alive |
| `P.shipsLost(state, now)` | function | Optional. Called every frame instead of `update` once no player ship is left (the session is ending): close what was open for a ship and record it as lost. Must be safe to call repeatedly. The Pit closes its bout, `combat` its field fights (playtest 2026-12-28: a death in the Pit was never logged) |
| `P.cleanup(state)` | function | Called when disabled mid-session |

`state` is a fresh Lua table owned by the engine; use it for all mutable plugin state.

### Rules for plugin code

- **Keep the entities you spawn** in `state` (a patrol's `group.ships`, a defender's `slot.ship`)
  and use those. Never keep callsigns and look the ships up again: two ships can share a name,
  and a plugin would then steer or despawn the wrong one.
- **Name the ship** in `RT.addCredits`, `RT.addReputation` and `RT.grantUpgrade` (the ship that
  picked the pod up, paid the fine, asked in comms). Credits, standing and upgrades are per ship;
  `check.py` rejects the call without it.
- **Report with `RT.emit(type, data, priority)`.** A plugin never names `DIR`.
- **Every plugin has a regression test**, `tests/world/<name>.lua` (`check.py` enforces it), run
  by `tools/game_tests.py`. Start it with `T.suite("world")`; a test of the patrols themselves
  uses `T.suite("world", {proximity = true})` (other tests run with patrols off). `T.world(id)`
  is the plugin's state table. Bring a periodic check forward (`state.next_check = 0`) instead of
  waiting for it, and say at the top of the file what the test does not cover.

### Example skeleton

```lua
local _P = {}
_P.id   = "my_plugin"
_P.name = "My Plugin"
_P.defaults = { some_value = 42 }

function _P.init(state)
    state.counter = 0
end

function _P.update(state, delta, now)
    state.counter = state.counter + delta
    local cfg = WORLD.get("my_plugin", "some_value", 42)
    -- ...
end

WORLD.register(_P)
```

---

## Engine API

```lua
WORLD.register(P)              -- called by each plugin at load time (a second load of the same id only replaces the module)
WORLD.get(id, key, fallback)   -- read config (runtime override > defaults > fallback)
WORLD.set(id, key, value)      -- write a runtime config override
WORLD.enable(id)               -- enable plugin (re-inits state)
WORLD.disable(id)              -- disable + call cleanup
WORLD.update(delta)            -- call every frame from scenario update()
```

---

## Scenario wiring

```lua
-- In scenario file top:
require("ragtag/world.lua")   -- after core/verse/jobs/missions

-- In update(delta):
WORLD.update(delta)
```

No `PROX.init()` or `PROX.update()` calls needed — the proximity plugin is
handled automatically by `WORLD.update()`.

---

## Registered plugins (current)

In load order (`ee/ragtag/world.lua`); each has `tests/world/<id>.lua`.

| id | Name | Notes |
|---|---|---|
| `sciencedb` | Science Database | The Drift's Science database (regions and maps, ports, ship upgrades, people, records, briefings, the field guides, achievements), following the campaign flags; other layers add to it (`SCIDB.addSection`, `defineProfile`, `defineLore`, `onSync`) |
| `rumors` | Rumors | What stations and ships say when hailed for news; arcs inject and remove hooks by category |
| `defenders` | Station Defenders | One MT52 Hornet per Concord/Independent station; respawns on death. Also walks the lane pickets (garrisons with `beat_u`) round their posts |
| `proximity` | Proximity Spawns | Ambient faction patrols; zone-based; GM-controllable spawn mode |
| `salvage` | Salvage | Debris clusters with density and reward settings; never within 20U of a station |
| `traffic` | Station Traffic | Freighters on their routes, with a density setting |
| `combat` | Combat | Loads and ticks BOUT, MATCH, TRIM, TUNE and ENCOUNTER (`world/combat/`): the fight log, matched opponents, enemy tuning, every fight rated |
| `pit` | The Pit | The fighting ring south of the Deep Shroud: bouts for purses, three offers from MATCH |
| `whales` | Whales | Space whales (Kuri148): sent by the GM (by a ship, near it, passing it, migrations), the Wildlife faction, songs on the server or clients, Science's Fauna entry; drawn by `FLIPBOOK` (`world/shared/flipbook.lua`) |

---

## Defenders plugin

Each Concord and Independent station gets one `MT52 Hornet` defender.
The defender idles near the station on `orderDefendTarget`. When killed,
a new one spawns after a 120s cooldown.

### Config

| Key | Default | Effect |
|---|---|---|
| `template` | `"MT52 Hornet"` | Ship template for all defenders |
| `respawn_secs` | `120` | Cooldown after death |
| `orbit_range_ku` | `3` | Base spawn/orbit distance from station in kU (actual: +0-2kU random) |
| `order_radius_u` | `20000` | Meters searched when ordered to attack a target |
| `factions` | `{"Concord","Independent"}` | Which station factions get defenders |

| `picket_dwell_secs` | `45` | How long a lane picket holds each corner of its beat |
| `picket_arrive_u` | `600` | Meters: this close to a corner counts as there |

Override at runtime: `WORLD.set("defenders", "respawn_secs", 60)`

### Lane pickets

Universe garrisons with a `beat_u` in the verse data (`VERSE.PICKETS`, built by `verse.lua`: today the
three Concord lane pickets, not tied to a port) walk a square of that radius round their post. The
lead flies to a corner (`orderFlyTowards`, so it still engages enemies on the way), holds it for
`picket_dwell_secs` (`orderDefendLocation`), then goes on; the rest of the group keeps formation on
the lead (700 m apart), and a new lead takes over if it dies. Plugin off: they hold their post.
A garrison can name every ship with `callsigns = {...}` (or the first with `callsign`).

### Name pools

Independent defenders draw from ~35 scrappy frontier callsigns (Dusthawk,
Freehold, Grey Sovereign, …). Concord defenders draw from ~20 `CPV <Name>`
patrol designations (CPV Longwatch, CPV Vigil, …). Names are de-duplicated
across live defenders.

### Player-order hook

Defenders accept player orders if a flag is set:

```lua
RT.flag("defender_cmds_independent", true)  -- Indie defenders accept orders
RT.flag("defender_cmds_concord",     true)  -- Concord defenders accept orders
```

When the flag is set, the defender's comms offer three choices:
1. **Attack nearest hostile** — `orderAttack` on the closest enemy within 20U
2. **Defend our ship** — `orderDefendTarget(player)`
3. **Return to station** — `orderDefendTarget(station)` (reset to default)

These flags are `false` by default and intended to be set by a future mission
arc that grants the player local military authority.

### Comms tone

- Independent: casual, hired-gun flavour — *"Station keeps me fed; I keep trouble off their hull."*
- Concord: curt, institutional — *"You are being logged. State your business."*

---

## Proximity plugin

Zone-based ambient patrol spawns that create predictable risk zones players
learn to navigate. Ships spawn ahead of a player ship, leash to their region,
and despawn when no player ship is left in it.

With several player ships, each group hunts one ship, `group.target` (the ship that drew it), and
judges it by that ship's own standing: strength, shake-down or hostile, the fine, standing changes,
jammers, attack orders and log lines all go to that ship. Another ship hailing a shake-down is told
to keep clear. If the target dies or leaves the zone while another player ship is in it, the group
takes the nearest one. Cooldowns and caps are per zone, shared by every ship: a zone sends at most
one patrol per check. `PROX.tickCombatJammers(holder, ships, player, now [, trigger_u])` still takes the ship
to brake (arcs pass `ARC.player()`); `trigger_u` overrides the 5U drop range (the Ledger auditors jam from 11U).

### Spawn mode (GM control)

The scenario's GM button cycles four modes via `PROX.cycleMode()` / `PROX.getModeName()`:

| Mode | Freq | Max ships | Density cap |
|---|---|---|---|
| None | 0 | 0 | 0 |
| Low | 0.5x | 6 | 3 |
| Medium (default) | 1.0x | 12 | 6 |
| High | 2.0x | 24 | 12 |

### Zone definitions (`PROX.zones`)

| Region | Faction | Comms |
|---|---|---|
| the Concord Core | Concord | shakedown |
| the Arbiter Line | Concord | shakedown |
| the Escrow Marches | Concord | shakedown |
| the Shroud | Shroud Raiders | taunt |
| Halcyon Rest | Shroud Raiders | taunt |
| the Deep Shroud | Shroud Raiders | taunt |
| the Gauntlet | Corsairs | taunt |
| Blackwater Reach | Corsairs | taunt |
| the Boneyard | Relic | silent |
| the Maw | Hollow | silent |

Hollow patrols are named by Pale Sun colony registry ("PSC-0213") from a fixed pool of 24 (`HOLLOW.poolPick`,
`ee/ragtag/world/shared/hollow.lua`): a registry flying now is taken, and when all 24 are out the Maw sends no patrol until one
dies or despawns (the List arc pays per new registry, so the Maw is finite). Once the Maw arc is done, the Maw zone
stays suspended.

### Shakedown (Concord)

Concord patrols in non-wanted mode open comms and request inspection rather
than attacking. Players can submit, declare clean cargo, or refuse. Refusing
issues a `wanted` flag; submitting or complying may levy a fine scaled to
current credits.

### Config defaults

| Key | Default | Effect |
|---|---|---|
| `check_interval` | `8` | Seconds between proximity checks |
| `global_cooldown` | `120` | Min seconds between any spawn (scaled by mode freq) |
| `station_exclusion_u` | `20` | No spawns within this radius of any station |
| `recall_timeout` | `120` | Seconds before a recalled group despawns |
| `spawn_mode_idx` | `3` | Starting mode index (1=None, 2=Low, 3=Medium, 4=High) |

Override: `WORLD.set("proximity", "global_cooldown", 60)`

### The world on hold

While the world is held (`RT.held()`, core.lua: an arc with `M.locks_jobs`, The Short Haul before its start), new
spawns are suppressed but the watchdog still cleans up existing groups. A world plugin never reads the job board
for this (`check.py` `LAYER_MODULES`: world plugins don't name JOBS); when it needs something from a layer above,
it asks a service (`RT.ask`, `core/events.lua`).

### PROX shims

The `PROX` global still exists for GM-menu compatibility:

```lua
PROX.getModeName()             -- returns current mode name string
PROX.cycleMode()               -- advances to next mode
PROX.addExclusion(cs, r_u)     -- adds a no-spawn bubble around station 'cs'
PROX.zones                     -- zone configuration table (read/write)
```
