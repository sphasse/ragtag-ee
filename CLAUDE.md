# ragtag-ee — notes for Claude Code

EmptyEpsilon (bridge simulator) scenarios built on a shared universe, with an
optional local-LLM "director" that watches the session over EE's HTTP API and keeps notes for the GM
(observation only: it does not change the game).
Contributors add **universe extensions** and **scenarios** independently.

## Layout
One line per module: **the file's own header comment is where its detail lives** (what it does, its API, its
tuning, the playtest history). Read the header before changing a module, and keep it current when you do; don't
copy the detail back here. The layers and how they talk: `docs/architecture.md`.

**`ee/ragtag/`** — the Lua framework, installed to EmptyEpsilon `scripts/ragtag/`. Layers, lowest first (`check.py`
`LAYER_MODULES`: a file names only its own layer's module globals and those below; jobs and world never name each other):

*Core* (loaded by `core.lua`):
- `core.lua` — RT: campaign saves, flags, per-ship records, credits, player ships, objectives, timers, `RT.hold`
- `core/events.lua` — the event bus (`RT.emit` / `RT.on`), services (`RT.provide` / `RT.ask`), beats, state providers
- `core/sound.lua` — `RT.sound`: cues on the server's speakers or every client
- `core/reputation.lua` — standing, `RT.onKill`, kill tracking
- `core/upgrades.lua` — the upgrade catalogue (`RT.UPGRADES`), applying them, the heavy frame, a ship's tier (`RT.tier`)
- `core/stations.lua` — station comms, the shipwright, restocking, station hooks
- `core/transponder.lua` — the fake transponder code (`RT.concordSees`)
- `core/killdeer.lua` — RT.KILLDEER: a probe's fake distress call
- `core/gm_tools.lua` — campaign backup / restore
- `core/names.lua` — `RT.pickName` (ship names from a shuffled deck), the Corsair names (`RT.corsairName`)
- `core/presets.lua` — RT.PRESETS: Engineering's Save / Restore buttons
- `core/shuttle.lua` — RT.SHUTTLE: the launch (Finch, Linnet), a craft that keeps its carrier's books
- `core/aim.lua` — `RT.orderAttack` / RT.AIM: every attack on a player ship, its launches included
- `stats.lua` — STATS / ACH: persistent statistics and achievements
- `verse.lua` + `verse/schema.lua` — VERSE: builds the universe from data; `VERSE.extend`, validation
- `verse/drift.lua` — the base universe **data** (no engine calls); `verse/extensions/*.lua` community additions (`index.lua` generated)
- `world/shared/` — pieces several layers use: `tow` (TOW), `hollow` (HOLLOW), `platforms` (PLATFORMS, `docs/PLATFORMS.md`),
  `battle` (BATTLE), `voice` (`RT.voice`), `parley` (PARLEY: pirate tolls, halts, surrender), `pickup` (PICKUP: every
  pickup outside the arcs), `flipbook` (FLIPBOOK: animated models)

*Jobs*: `jobs.lua`, `jobs/_engine.lua` (JOBS: the board, offers, injected jobs), one file per job type.

*World plugins* (`world/_engine.lua`, WORLD): `proximity` (PROX: patrols; its pieces in `world/proximity/`),
`defenders`, `salvage`, `traffic`, `rumors`, `sciencedb` (SCIDB, the engine; its pages in `world/sciencedb/pages.lua`),
`combat` (loads `world/combat/`: BOUT, MATCH, TRIM, TUNE, ENCOUNTER; PILOT for the Arena), `pit` (the Pit),
`whales` (WHALES), `doors` (DOORS).

*Missions* (`missions.lua` requires every arc): `missions/_engine.lua` (MISSIONS), `_helpers.lua` (ARC),
`_aftermath.lua` (AFTERMATH), `_factions.lua`, `_people.lua`, `_lore.lua` (the story's content, registered into the
layers below), one file per arc, and an arc's own extra files in `missions/<arc>/`. Each arc's GM guide is
`docs/GM_<ARC>_MISSION.md`; the whole map is `docs/MISSION_FLOW.md` and `docs/GM_GUIDE.md`. Arcs belong to the
primary ship only (`ARC.player()`) and declare their flags (`M.flags` / `M.reads`).

*Top*: `gm_console.lua` (GMCONSOLE, loaded by the scenario), `race.lua` (RACE, The Short Haul), `director.lua` (DIR:
the director's mailbox, a listener only), `experiments/<lab>/` (files only a lab uses).

Assets, client-side (in the client zip, `CLIENT_FOLDERS` in `tools/package.py`): `img/`, `sfx/`, `models/<model>/`
(generated poses, `models/README.md`), `gui/ragtag.theme.txt` (the interface theme: repair drones).

**Elsewhere**
- `scenarios/<campaign>/scenario_NN_name.lua` (+ `bible.md`, `plan.md`); `scenarios/_template/` is not installed.
  The sandbox: `scenarios/sandbox/`. The Short Haul: `scenarios/shorthaul/` (number 81 shared with stock on purpose,
  `STOCK_NUMBER_OK`). Labs, installed only with `--labs` and never released: `scenarios/arena/` (Combat Arena, its
  README), `scenarios/mawlab/`, `scenarios/whale_range/`. Parked: `scenarios/_battlelab/` (rename to `battlelab` and
  reinstall to bring it back)
- `director/` — Python 3.11+ stdlib-only AI director and its browser GM console (read-only), per-session records in
  `director/sessions/` (gitignored); unit tests `director/test_sessions.py`
- `tests/` — in-game regression tests (`tools/game_tests.py`): `_harness.lua`, `arcs/<arc>.lua`, `jobs/<type>.lua`,
  `world/<plugin>.lua`, `core/*.lua`; never installed into a played game
- `tools/` — `check.py`, `install.py`, `package.py`, `release.py`, `smoke_test.py`, `game_tests.py`, `combat_lab.py`,
  `ci_headless.sh`, and the generators (maps, sounds, portraits, glyphs, the whale, the repair drones, radar icons),
  each described in its own docstring
- `docs/` — `architecture.md` (layers, interfaces), `GM_GUIDE.md`, the GM guides, `MISSION_FLOW.md`, `BACKLOG.md`
  (refinements decided but not built: check it when asked what's next, add to it when the user says "backlog",
  remove an item once built)
- `.claude/skills/empty-epsilon-scenarios/` — EE scripting knowledge and gotchas. **Read it before writing EE Lua.**
  `.claude/skills/sandbox-missions/` — adding or changing a story arc.

**Gateways `check.py` enforces** (one place each, so a rule can't be skipped):
- every attack order on a ship: `RT.orderAttack` (`core/aim.lua`); no bare `:orderAttack(`
- every pickup outside the arcs: `PICKUP.spawn`; no bare `:onPickUp(`
- what a console notices: a pop-up on that console, `RT.popup(ship, console, text)` / `ARC.popup(console, text)`
  ("Science sensors show ..."); no log line "from" a console (`"[Science] ..."`), nothing for the obvious, no advice
- credits, standing and upgrades outside the arcs name the ship (`RT.addCredits(amount, reason, ship)`, ...)
- a module's `_private` fields only from its own files (`PRIVATE_OWNERS`); dependencies only downward (`LAYER_MODULES`)
- arc flags declared; doc paths and the arc and job-type counts in the docs true to the code (`check_docs`)

## Commands
- `python3 tools/check.py` (add `--fix` to regenerate generated files) — run after every change
- `python3 tools/install.py --ee <EmptyEpsilon dir> [--link] [--labs]` — install into a game. Only The Drift and The Short
  Haul by default; `--labs` adds the labs (`LAB_SCENARIOS` in `install.py`: the Combat Arena, the Maw Lab, Whale Range), which are never
  released. The game tests don't need them
- `python3 tools/package.py --version N` — player release zip in `dist/` (unzip into the EmptyEpsilon folder),
  and `ragtag-client-N.zip` for every bridge PC, what clients draw and play (`ee/ragtag/img/`, `models/`, `sfx/`, `CLIENT_FOLDERS`,
  and the interface theme `scripts/gui/ragtag.theme.txt`, also in the main zip): EmptyEpsilon can't send files to clients
- `python3 tools/release.py [--dry-run] [--notes FILE] [--draft]` — numbered GitHub release (next number after the
  highest numeric tag): builds the zip, tags, publishes with `gh`. Needs a clean, pushed main and `gh auth login`.
  The stations' radar icons are Ragtag's own (`VERSE.STATION_ICONS`, `ee/ragtag/img/radar/<size>station.png`, the
  user's art), set on each station by the universe: nothing stock is replaced (`--radar-icons`, which overwrote
  EmptyEpsilon's `resources/radar/`, was retired 2026-12-22)
- `EE_DIR=<EmptyEpsilon checkout with _build/EmptyEpsilon> tools/ci_headless.sh` — headless run + smoke test (Linux).
  Without `EE_DIR` it builds EmptyEpsilon at the pinned commits into `.ee-build/` (~20 min first time).
- `python3 tools/combat_lab.py --ee <EmptyEpsilon dir> [--kind mirror|singles|spread] [--dials 0.8,1.0,1.25,1.5]
  [--repeats N] [--pilot veteran] [--jobs N]` — the combat lab: unattended arena fights in several headless games,
  rows saved in `lab_runs/`, a summary per matchup and dial (see `scenarios/arena/README.md`)
- `python3 tools/smoke_test.py --launch <EmptyEpsilon dir>` — smoke test in one command on any platform: installs, starts the
  sandbox headless with its own empty save, checks the universe and the director bridge, fails on any `LUA-Error`, stops the game.
- `python3 tools/game_tests.py --ee <EmptyEpsilon dir> [name | folder/name | arcs | jobs | world | core ...] [-v]` —
  in-game regression tests: each story arc, job type and world plugin, and the core systems, played headless through
  their real comms (a couple of minutes, in parallel). `salvage` is in two folders: say `jobs/salvage` or `world/salvage`.
  Run after any change to an arc, a job, a world plugin, the missions or jobs engine, `core.lua` / `core/*.lua` or `director.lua`.
  A game that crashes in its first seconds (EmptyEpsilon's occasional startup segfault, seen on CI) is retried once and its log
  kept as `<test>.crash.log`; `EE_WRAPPER="gdb -batch ... --args"` runs every game under gdb and prints a crash's backtrace.
  CI does that, builds EE with debug symbols (`RelWithDebInfo`), runs the smoke game under gdb too (its log kept as
  `smoke_test.log`), turns any core dump into a backtrace on the runner (`<core>.bt.txt`), and uploads it all (artifact
  `game-logs`). The startup crashes (2026-12-17, 2026-12-23) were a port that couldn't be bound: a headless EE then
  segfaults in `GameGlobalInfo::reset (this=0x0)` instead of saying so. So every tool's game ports sit below 32768
  (Linux's ephemeral range): `game_tests.py`'s `Ports` from 20000, each checked free (TCP and UDP), a retry on a new
  port; the combat lab from 21000; the smoke test 22990/22991; `ci_headless.sh` 22666.
- `cd director && python3 main.py --mock --mock-llm` — director + GM console without game or model
- Requires `lua5.4`/`luac5.4` for the tools (`check.py` also accepts a plain `luac`, and falls back to a pure-Python
  parser for the universe data).

## Contracts (don't break these)
1. **Scenarios never rebuild or hard-code the universe.** They call `VERSE.build`, place their own objects with
   `VERSE.at("Place", dx, dy)`, and list every universe place they rely on in `VERSE.requirePlaces{...}`.
2. **Extensions only add.** Renaming/removing a place in `drift.lua` is a breaking change; `check.py` lists every scenario it breaks.
3. **Nothing goes back to the game from the director.** Its side of the mailbox is a heartbeat (`{proto, run, hb,
   event_ack, gm}`); the game reads nothing else from it. No commands, no action whitelist (removed 2026-12-27; `check.py`
   refuses `cmds` / `DIR.ACTIONS` / `DIR.execute` in `ee/ragtag/director.lua` and `director/*.py`).
4. **The director only observes** (notes only since 2026-10-29, no actions at all since 2026-12-27). The model writes
   notes for the GM; the director keeps them with the session's events and writes each session's summary. Beats are
   scripted (`RT.defineBeat` / `RT.fireBeat`); there is no `ai = true`.
5. **Each campaign has its own save** via `RT.useCampaign("<folder name>")` and its own `scenarios/<campaign>/bible.md`.
6. Scenario numbers must not collide with stock EmptyEpsilon or each other (`check.py` enforces; ranges in CONTRIBUTING.md).
7. Generated files (`extensions/index.lua`, `director/generated/world.md`, `docs/verse_map.svg`,
   `docs/verse_control_map.svg`, `ee/ragtag/ships_used.lua`, the map SVGs and PNGs in `assets/maps/` and `ee/ragtag/img/`)
   come from `check.py --fix`; never hand-edit. Likewise the Twelve Fragments' `missions/fragments/data.lua` and
   `ee/ragtag/img/fragments/*.png` come from `tools/make_glyphs.py` (`check.py` fails when they are stale), the
   whale's poses `ee/ragtag/models/whale/*.obj` from `tools/make_space_whale.py` (`check.py` checks them, `--fix`
   rewrites them; its textures, radar icon and Fauna portrait from the same tool), and the repair drones'
   `ee/ragtag/img/crew/robot*.png` from `tools/make_crew_robots.py`.
8. **Game code never names `DIR`.** Core, jobs, world plugins and arcs report with `RT.emit(type, data, priority)`
   (`core/events.lua`); the director's mailbox is one listener (`RT.on`). Only `director.lua`, `director/`, `gm_console.lua`
   and scenarios may reference `DIR` (`check.py` enforces). The game must play the same with no director.
9. **One record per ship.** Credits, standing and upgrades live in `RT.shipRecord(ship)` (the primary ship's record is the
   campaign table; others are in `campaign.extra_ships`). Outside `ee/ragtag/missions/`, `RT.addCredits`, `RT.addReputation`
   and `RT.grantUpgrade` must be given the ship (`check.py` enforces); "no ship" means the primary ship and is for arcs only.
10. **A callsign is a name, not an identity.** Keep the entity of whatever you spawn (`m.target`, `group.ships`, `slot.ship`)
    and never find it again by callsign; `RT.find` is for universe places and names a person typed. An entity reaches Lua as
    a light userdata of its id, so every handle to one ship is `==` and the same table key: keying a table by ship is fine
    (a destroyed ship's id is never reused for another).
11. **Saves move forward with migrations.** `campaign.version` is the save format (`RT.SAVE_VERSION`, `core.lua`). A change that
    would make an older save load wrongly (a save field, upgrade id or flag renamed or removed, a value whose meaning
    changes) bumps `RT.SAVE_VERSION` and adds `RT.MIGRATIONS[n] = function(c, say)` turning a version n-1 save into n; loading
    runs the missing steps in order and saves. Adding a field needs nothing (`defaultCampaign()` fills it). A save from a newer
    framework is loaded read-only. Pattern and test: `tests/core/save_version.lua`.
12. **Story content lives with the story.** Core, the universe, world plugins and `world/shared/` hold none of the
    story's factions, upgrades, people, lore, news or set pieces; they offer a registration call (`VERSE.addFaction`,
    `RT.registerUpgrade`, `SCIDB.defineProfile` / `defineLore` / `defineReveal`, `M.news`) and the missions layer
    registers its own at load (`missions/_factions.lua`, `_people.lua`, `_lore.lua`, `missions/<arc>/`). Every file
    uses other modules only through public calls (`MISSIONS.stateOf`, `JOBS.module`, `WORLD.state`, `SCIDB.has`, ...),
    never their `_private` fields: `NAME._x` belongs to the files that define `NAME` (`check.py`: `PRIVATE_OWNERS`; a
    module missing from it isn't checked, so add new ones). Table and details: `docs/architecture.md`, the
    sandbox-missions skill.
13. **Dependencies point down.** A file names only the module globals of its own layer and those below
    (`check.py`: `LAYER_MODULES`; add a new module global there). When a lower layer needs something from above it
    emits an event (`RT.emit`), asks a service (`RT.ask`; the upper layer `RT.provide`s it, listed in
    `core/events.lua`) or is told at registration. Never `X and X.y` guards to reach up. Details: `docs/architecture.md`.

## Engine gotchas that have bitten this project
(Details in the skill's `references/api_notes.md`.)
- `/exec.lua` runs in a separate Lua environment (no scenario globals, no utils.lua) and must return a string.
- `ship:getDockedWith()` returns `false`, not nil, when undocked — test truthiness.
- Losing a player ship costs its record half its credits (`RT.DEATH_PENALTY`, `RT.chargeLoss`), once; upgrades and standing are kept.
- Universe ports (every station but Corsair/Hollow ones) are indestructible (`verse.lua`): job and arc fights come to them.
  A station that dies emits `station_destroyed`. An arc that needs a hostile station to survive sets that itself.
- `getTypeName()` errors on non-ships; filter with `obj.components.typename ~= nil`. Unknown component names raise errors.
  It returns the ship's TEMPLATE name ("MT52 Hornet"), never "CpuShip": use `isObjectType()` to test what something is.
- Freighter impulse is ~0.05u/s; AI traffic on this map needs warp, a spawn on the destination side of stations, 4u clearance, and the stall watchdog.
- `setWeaponTubeCount` resets all tubes; `sendCommsMessage` fails when comms are busy (use `RT.hail`).
- A CpuShip built from a player template ("Player Fighter") keeps a `comms_transmitter`: answering its hail opens a
  player-to-player chat (a blank window) instead of showing the text. Set `components.comms_transmitter = nil`.
- Headless EE: start detached (`setsid nohup ...`) and poll; one server per port.
- **`debug` library not available**: EmptyEpsilon Lua doesn't have `debug.traceback()`. Use `pcall` and `tostring(err)` for error handling.
- **`sendCommsMessage` logs twice**: Once when sent, again when accepted in Relay. Use direct `RT.shipLog()` if you need single-log behavior.
- **`playSoundFile` is server-only** (plays on the server machine, never on clients). Use `RT.sound(id)` for cues; client/positional sound needs an `sfx` entity and the file on every client. Music can't be driven from Lua.
- A Lua `local` is visible only below where it is declared: a function above it sees a global (nil) of that name.

## Definition of done
`python3 tools/check.py` passes, and for Lua changes a headless run shows no `LUA-Error`, the smoke test passes
and `tools/game_tests.py` passes. A change to an arc's, job's or world plugin's behaviour comes with a change to its test
(`tests/arcs/<arc>.lua`, `tests/jobs/<type>.lua`, `tests/world/<plugin>.lua`), and an arc's also with a change to its GM guide
(`docs/GM_<ARC>_MISSION.md`), and a new arc or a changed gate (`M.triggers`) with a change to the mission
flowchart (`docs/MISSION_FLOW.md`, Mermaid); a change to core ownership or the event
bus with a change to `tests/core/`. A changed module keeps its header comment current.
Say plainly in PR descriptions what was and wasn't tested.

---

## Mission System Architecture (Sandbox Campaign)

### Job Types with Progressive Compensation

(Nine job modules in `ee/ragtag/jobs/`, each setting its own `M.type_mult`.)

**Base multipliers** (delivery = 1.0x baseline):
1. **Delivery** (1.0x): Ferry cargo between stations. Safest, baseline income. The Pit has deliveries of its own
   (the dead and the hurt). Every job type picks its archetype with `JOBS.pickArchetype`: `tier_min`, a faction's
   ports (`fac`), one port (`port = <callsign>`, offered there `JOBS.PORT_BIAS` (75%) of the time, nowhere else).
2. **Salvage** (1.2x): Recover cargo pods from coordinates. Moderate risk.
3. **Hacking** (1.4x): Breach comms relay systems (75% hack threshold). Technical challenge.
4. **Destroy** (1.6x): Eliminate hostile targets completely. Combat-focused.
5. **Boarding** (1.8x): Disable and board target ships. Highest difficulty.
6. **Escort** (1.5x, +90 cr munitions allowance): Shepherd a convoy to its destination; the convoy takes orders from its escort.
7. **Tailing** (1.4x): Shadow a ship to a covert meeting and scan both vessels.
8. **Tow** (1.2x): Bring a broken-down ship home on a tow line (`TOW`, `ee/ragtag/world/shared/tow.lua`: a tow beam; the broken-down ship is kept off Relay's map, `RT.hideFromRelay`). Basic work: common at tier 0, rarer as the tier rises; after the first upgrade tier some tows draw Shroud Raiders (up to one at tier 1, two at tier 2).
9. **Passenger** (1.3x): Carry people between ports; each fare has a request that changes the pay en route (`m.reward`,
   also the standing it gives): in a hurry (urgent), no Concord space (-40% if the ship enters a Concord region; never
   offered at Concord ports), a calm flight (-30% on a hull hit), a sight to see on the way (+30% within 6U), or none.
   The passengers chatter in the log. `M.weight` 5 at every tier.

**Dynamic scaling**:
- Distance bonus: 0–30%, scaled across the board's distance range (`JOBS.calcReward`)
- Danger bonus: +15% per danger level (0-4: safe/risky/dangerous/deadly)
- Final reward rounded to nearest 5 credits

**Example**: A boarding mission (1.8x) 30U away in danger level 2 space pays:
`base * 1.8 * (1 + 20% distance) * (1 + 30% danger) ≈ 2.8x base reward`

### Several ships

The board works for more than one player ship. A job belongs to the ship that took it: only that ship advances,
completes and is paid for it, and gains or loses standing; each ship has its own 2-job cap, credits, standing, upgrades
and tier (`RT.tier(ship)`, by its upgrade spend; `JOBS.maxTier` is the board's alias). Story arcs, and every job an arc injects (story contracts and seeds), are for the primary ship only. Job modules use
`JOBS.owner/ships/log/hail/rep`, never `RT.players` / `RT.shipLog`, and keep the entities they spawn on the job record
(`m.target`, `m.convoy`, ...). Everything a ship owns is in its record (`RT.shipRecord(ship)`: credits, reputation,
upgrades); credits show as a `Credits: N` line on Relay and Operations: use
`RT.credits(ship)` / `RT.addCredits(amount, reason, ship)`. An upgrade is bought by, applied to and saved for one ship
(`RT.installUpgrade` / `RT.grantUpgrade` / `RT.revokeUpgrade(id, ship)`). EE's own reputation points are per faction (shared by all
player ships), so they are unused and held at 0; nothing outside `core.lua` may call the `ReputationPoints` methods. Details: `jobs_api.md`, "Ownership".
Patrols and shakedowns (`PROX`) hunt one ship each (`group.target`, the ship that drew them) and judge it by its own
standing; only that ship is stopped, fined, jammed and attacked. Zone cooldowns and caps are shared by all ships.

### Mission Generation Flow

1. **Station offers 1–3 jobs** (by station size, less with poor standing) when a ship docks and hails "Any work available?".
   `JOBS.board(cs, ship)` decides the offers (no comms calls; testable); `_showBoard` renders them.
2. **Type selection** via weighted random, by the asking ship's tier:
   - tier 0: delivery 15, salvage 7, tow 6 · tier 1 adds hacking (tow 4) · tier 2 adds destroy and boarding (tow 2) (`_TIER_WEIGHTS`);
     a type the table does not list (escort, tailing: 3; passenger: 5) uses its module's `M.weight` at every tier from its `tier_min`
3. **Archetype selection** from each job module's `_ARCHETYPES` table (tier-gated)
4. **Legacy intercept fields** in archetypes (`intercept_types`, `intercept_chance`) are no longer used as of 2026-10-29 (proximity spawn system replaced mission-specific intercepts)
5. **Nearby stations** calculated for boarding/destroy (50U radius) → stored as `target_dest`
6. **Mission record created** with all fields, added to offers list

### Story arcs and the job board

Arcs seed station boards with `JOBS.inject{category, priority, origin, when, record}` (priority 3 = filler,
5 = `story` contract tagged `[SPECIAL]`, bypassing the 2-job cap with no failure penalty). Injected jobs are
offered to the primary ship only (`any_ship = true` opens one to every ship; not for arcs). Build records
with `JOBS.build("delivery"|"salvage"|"passenger", opts)` (a passenger fare's `late_grace`: late, not lost, half the
fare); remove by category in `M.on_unload`/phase `exit`; `JOBS.cancel(m)` drops an arc's own job with no pay or penalty.
An arc with `M.locks_jobs` holds the world while it runs (`RT.hold`: no work, no new patrols). Details:
`.claude/skills/empty-epsilon-scenarios/references/jobs_api.md`.

### Proximity Spawn System (Replaced Intercepts)

**Ambient faction patrols** spawn based on player location, not mission progress. System in `ee/ragtag/world/proximity.lua`.

**Zone-based spawns**:
- **Concord Core / Arbiter Line / Escrow Marches**: Concord shake-downs (comms-first, not immediate attack)
- **Gauntlet / Blackwater**: Corsairs (70% stop for a toll first, none once Corsair standing is -400 or less; else attack)
- **Shroud / Halcyon Rest / Deep Shroud**: Shroud Raiders (Corsairs who never answered to Blackwater: hostile whatever
  the Corsair standing, no standing of their own; 50% stop for a toll first, else attack)
- Pirate gangs talk (`PARLEY`, `ee/ragtag/world/shared/parley.lua`, loaded by core; test `tests/core/parley.lua`; idea
  from Frontier Reach, MIT): a toll gang flies over and stops 7U out under the "Parley" faction (a white flag at war
  with nobody, `VERSE.setupFactions`), hails, and the crew pays, haggles, threatens (odds from the "fight_odds" service:
  MATCH's R, provided by the combat plugin), bluffs,
  calls in Blackwater's friendship (Corsairs 200+) or refuses; mid-fight a losing gang may offer to pay its way out,
  a winning one to leave for a price, and a hailed gang may surrender (prisoners for credits and Concord standing, or
  let go for Corsair standing). PROX calls `PARLEY.attach` at spawn and `PARLEY.tick` every frame, and leaves a
  group's orders alone while `PARLEY.holds(group)`. GM switch: Proximity Spawns → "Pirate parley: ON/OFF"
- **Boneyard**: Relic war drones (no comms, attack)
- **Maw**: Hollow (no comms, attack; named by colony registry from a pool of 24, `HOLLOW`: none left, no patrol; off for good once the Maw arc is done)

**Spawn conditions** (checked every 8 s, for each player ship, in the zone that ship is deepest in; per-zone GM mode None/Low/Medium/High;
a zone sends at most one patrol per check, after one ship picked at random, so ships flying together draw no more patrols than one):
- Zone cooldown expired (Concord 600/720 s, Corsairs 180 s, Shroud Raiders 240 s, Boneyard 180 s, Maw 120 s; divided by the mode's frequency,
  shorter with bad Corsair standing)
- Zone ship cap not reached (mode: 6 / 12 / 24; Concord zones: 1)
- Fewer hostiles within 10U than the mode's density limit (3 / 6 / 12)
- No other patrol in the same 18U map cell
- Zone not suspended by an arc, the world not on hold (`RT.held()`: an arc with `M.locks_jobs`, the Short Haul before its start)
- An arc can put a zone on a chase (`PROX.chaseZone(zone, cooldown, max_ships)` / `PROX.endChase`): a patrol every
  `cooldown` s whatever the GM mode's frequency, up to `max_ships`, even in a busy grid cell (the Hob Works heist's way home)
- Spawn point outside every station's 15U exclusion zone

A patrol group keeps its ship ENTITIES (`group.ships`), never callsigns: two patrols can draw the same name.

**Combat warp jammers**: hostile Concord ships (patrols spawned hostile by reputation, shakedowns gone
hostile, and arc fleets that call `PROX.tickCombatJammers`) drop a warp jammer on the player when within 5U.
Like the shakedown jammer it has 2U range and brakes the ship (rides 0.25U behind, impulse forced to 0
each tick until stopped, then stays put). One per ship at a time; it expires after 2 min and the ship
can drop the next 2 min after the last.
All Concord jammers (including the shakedown one) have 30 hull: five 6-damage beam hits (playtest 2026-12-20: was
10 hull and 1U, one-shot). Tuning: `PROX.JAMMER`; the Concord guide's numbers come from it.

**Several ships**: a patrol hunts its `group.target` and judges it by that ship's own standing (strength, shake-down or
hostile, fine, standing changes, jammers, attack orders, log lines). Another ship that hails a shake-down is told to keep
clear. If the target dies or leaves the zone while another player ship is in it, the patrol takes the nearest one (a new
shake-down target is stopped from scratch; a hostile patrol stays hostile).

**Leash system**: Ships recall to spawn point when no player ship is left in the region, despawn after 120s if none returns.

**Reputation effects**:
- Corsairs ≤ −200 rep: 30% shorter cooldowns; ≤ −400: 50% shorter (hunt you)
- Concord shakedown outcomes (rep thresholds): ≥500 callsign recognised (clean pass with compliment); ≥200 clean pass; ≥0 nothing flagged; ≥−200 fine offer; <−200 detention threat → Concord Ops hostile

**Control tint**: each faction's patrol zones are tinted faintly on the long-range radars (Relay, Science, Operations, GM):
`PROX.showControl` draws one engine `Zone` per faction outline (`PROX.controlOutlines`: overlapping same-faction
zones merged), colours `PROX.CONTROL_COLORS` (muted: the engine fills at a fixed alpha), on by default (`control_tint`).

**GM control**: World Plugins... → Proximity Spawns: on/off, "Faction zones: ON/OFF" (the tint; also at the top of World Plugins...), "Trigger Spawn Now", and a mode per zone
(`PROX.setZoneMode(zone, 1..4)`: None / Low / Medium / High).

**Key insight**: Danger is now location-based (enter the Gauntlet → Corsairs spawn) rather than mission-based (intercept at 40% route progress). Creates predictable risk zones players learn to navigate.

### More detail lives with each system

- Job types (boarding/destroy targets, the hacking relay, debugging a job type, picking archetypes with
  `JOBS.pickArchetype`): the skill's `references/jobs_api.md`.
- Identifying entity types (`isObjectType`, never `getTypeName()` on non-ships): `references/api_notes.md`.
- The plugin interfaces (job type, world plugin, arc) and the public views other layers use: `docs/architecture.md`.
- Port Vesper's first-hail welcome is the sandbox scenario's own (`S.vesper_first_hail`, `scenario_80_ragtag.lua`).
