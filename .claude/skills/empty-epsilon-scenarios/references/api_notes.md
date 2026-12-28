# EmptyEpsilon scripting: verified behaviours and gotchas

Everything here was checked against the EmptyEpsilon source and a running headless server (ECS-era engine, 2024+ releases). Older pre-ECS builds differ; if the crew's version predates 2024, check before relying on these.

## Contents
1. Scenario file format
2. Lifecycle and timing
3. Environments: scenario, required files, comms, HTTP
4. Entities and components (the crash traps)
5. Ships, weapons and upgrades
6. Comms
7. Persistence (ScriptStorage)
8. JSON
9. Font and character set limitations
10. GM screen
11. Factions and templates
12. Headless testing
12b. Hacking
13. Sound

## 1. Scenario file format
- File name `scenario_NN_name.lua` in the `scripts/` folder. NN orders the list.
- Header comments are parsed by the game:
  ```
  -- Name: Long Haul 2: Salvage Rights
  -- Description: One line shown in the list.
  --- Extra description lines start with three dashes.
  -- Type: Long Haul Campaign          (groups scenarios in the list)
  -- Setting[Difficulty]: Description of the setting
  -- Difficulty[Easy]: Description
  -- Difficulty[Normal|Default]: Description    (|Default marks the default)
  ```
- Read settings with `getScenarioSetting("Difficulty")`; it returns the value string, or "" if absent.

## 2. Lifecycle and timing
- `init()` runs once. `update(delta)` runs every frame; `delta` is seconds since the last frame.
- Use `getScenarioTime()` for timers. Never count frames: a counter incremented per frame runs at different speeds on different machines. (This bug was caught in testing: a "20 second" chase timer was actually 20 frames.)
- `victory("Faction name")` ends the scenario immediately. Emit any final events and save first, then delay victory a few seconds if an external tool needs to read them.
- Errors inside `update()` are logged every frame but don't stop the game; errors in `init()` can leave the scenario half-built. Wrap risky callbacks in `pcall`.

## 3. Environments
- `require("file.lua")` runs the file with the *scenario's* environment, so globals defined in required files are scenario globals. Paths are relative to `scripts/`.
- **`require()` is idempotent**: the first call runs the file and caches the result in `package.loaded`; every subsequent call returns the cache immediately. It is always safe to `require` something that may already be loaded.
- **A `require()` failure throws and stops all subsequent requires in the same file.** When a module fails to load (Lua error at load time), every later `require()` in the caller also never runs. This means a failed sub-module can silently abort loading the scenario entirely — the player ship never spawns, the universe is empty, and the error only appears in the log.
- **Module-level code runs at require time.** Any statement outside a function body executes when the file is first required. If that code calls a global (`RUMORS.add(...)`, `WORLD.register(...)`) that hasn't been loaded yet, it raises a nil-index error and aborts the whole require chain. Rule: **never call a framework global at module level unless the caller guarantees it is loaded first.** The safe pattern: each loader file (`missions.lua`, `jobs.lua`, `world.lua`) must `require()` every global its sub-modules need before requiring those sub-modules. `require()` is idempotent, so double-requiring is free.
  ```lua
  -- missions.lua: RUMORS must come before any arc that calls RUMORS.add() at load time
  require("ragtag/world/rumors.lua")
  require("ragtag/missions/_engine.lua")
  require("ragtag/missions/rezkov.lua")
  ```
- **`local function` order matters — a forward reference silently becomes a nil global.** A function body that names a `local function` declared *later in the file* compiles that name as a global lookup; the later `local function` statement assigns a local, never the global, so the earlier body sees `nil` at call time with no error at load. Verified bite: `buildGarrisons` passed `concordPatrolComms` (declared 25 lines below it) to `setCommsFunction` — garrison comms silently never attached. Rule: declare helper `local function`s above every function that uses them, or forward-declare with `local name` at the top.
- Comms callbacks: `entity:setCommsFunction(function(comms_source, comms_target) ... end)`. Use the parameters. The old `comms_source`/`comms_target` globals exist only inside the callback and are not visible in required files. Reply callbacks get the same two parameters: `addCommsReply("Text", function(source, target) ... end)`.
- HTTP `/exec.lua` (enabled with `httpserver=8080` in `options.ini`, or as a command-line argument) runs posted code in a **separate environment built from the base API**. It can call any API function and see every entity, but it **cannot see scenario globals or functions**. Its return value must be a string (the handler converts with `run<string>`); use `return "ok"` for writes. `/get.lua` and `/set.lua` currently return "TODO".
- The only shared channel between scenario and HTTP environments, besides the entities themselves, is `getScriptStorage()`.

## 4. Entities and components (the crash traps)
- Entities are component bags. Every `Entity:` method is callable on every entity, but some index a component directly and **raise an error if it's missing**. Verified crasher: `getTypeName()` on asteroids, nebulae, artifacts and other non-ship objects (`attempt to index a nil value (field 'typename')`).
- Safe on anything: `getCallSign()` (returns "?"), `getFaction()` (returns nil), `isEnemy(x)` / `isFriendly(x)` (return false), `getPosition()`.
- When scanning objects from `getObjectsInRadius(x, y, r)`, filter to ships and stations with `obj.components.typename ~= nil`, and wrap per-object reads in `pcall`.
- **Identifying entity types**: Use `isObjectType(entity, "TypeName")` from `utils.lua` (automatically loaded). This is the correct way to identify specific entity types like scan probes, which don't have a `typename` component. Example: `if isObjectType(obj, "ScanProbe") then obj:destroy() end`. Common types: `"ScanProbe"`, `"CpuShip"`, `"PlayerSpaceship"`, `"SpaceStation"`. Reference: [EmptyEpsilon utils.lua:351](https://github.com/daid/EmptyEpsilon/blob/b492ea94326c229ec8c0047872451129c4338871/scripts/utils.lua#L351)
- **Do NOT** try to identify types with `obj:typeName()` (doesn't exist) or `obj:getTypeName()` (fails on objects without typename component) or heuristics like faction/method presence (matches unintended objects). Always use `isObjectType()`.
- `entity:isValid()` checks if an entity still exists; `entity:destroy()` removes it silently; `entity:explode()` removes it with an explosion. Entities compare with `==`.
- `onDestruction(fn(self, instigator))` fires when destroyed by damage; `onDestroyed(fn)` fires for any removal. Each holds a **single callback** — a later call replaces the earlier one. In ragtag code always register via `RT.onKill(ship, fn)` (see §5b) so rep tracking, director events, and loot drops coexist.
- Use `setCanBeDestroyed(false)` on anything the story depends on (a derelict that must be scanned, a key station). A stray missile otherwise softlocks the session.

- In `/exec.lua` and other non-scenario environments, `utils.lua` helpers (`angleHeading`, `distance`, `vectorFromAngle`...) are not loaded. Use plain math there.
- Reading a component that doesn't exist *as a component type* (e.g. `obj.components.planet`) raises "Tried to get non-existing component". Valid names come from the API files: `typename`, `pickup`, `planet_render`, `orbit`, `physics`, `impulse_engine`, ... A valid component type that the entity lacks just returns nil.
- **No `entity:setVelocity()`** — this method does not exist. `entity:getVelocity()` exists and returns vx, vy by reading `physics.velocity`. To SET velocity write directly to the component: `entity.components.physics.velocity = {0, 0}` (vec2 component members use `{x, y}` table form, not named keys). This is the ONLY way to zero a physics body's velocity from Lua. `pcall(function() e:setVelocity(0,0) end)` silently swallows a "method not found" error and does nothing.
- `FactionInfo():setName("X")` creates a custom faction at runtime (limit 32; the stock file uses 10). Call it in `init()` before any entity uses the faction. Relations: `a:setEnemy(b)` / `a:setFriendly(b)` take FactionInfo objects (`getFactionInfo("Independent")`) and are reciprocal; anything unset is neutral.

## 5. Ships, weapons and upgrades
- `PlayerSpaceship():setTemplate("Flavia P.Falcon"):setFaction("Independent"):setCallSign("Magpie"):setPosition(x, y)`.
- Units: 1u on the radar = 1000 in coordinates. Impulse speed is in coordinate units per second: a 60-speed ship covers 1u in about 17 s, and a 45-speed freighter takes over 20 minutes for a 60u leg. On maps wider than ~80u, give AI traffic a warp drive (`setWarpDrive(true)`, `setWarpSpeed(300)`); CpuShip AI uses it on long legs automatically.
- CpuShip AI pathing around stations is weak: a ship placed on the far side of a station from its destination can push against the hull indefinitely. Spawn ships on the side facing where they're going. Likewise keep asteroid fields at least ~4u clear of stations, or freighters can't reach the dock.
- Two CpuShips flying opposite directions along the same line can deadlock nose to nose at zero speed indefinitely. Any long-running AI traffic needs a stall watchdog (`ee/ragtag/verse.lua` nudges a freighter sideways if it moves under 0.8u in 60 s). Small stations dock one ship at a time; others circle and wait, which is normal.
- `orderDefendLocation(x, y)` keeps a ship near a point and engages enemies that come close: ideal for zone garrisons that shouldn't wander. `orderRoaming()` lets ships wander the whole map.
- Planets: `Planet():setPosition():setPlanetRadius(r):setPlanetSurfaceTexture("planets/planet-1.png")`, optional `setPlanetCloudTexture`, `setPlanetAtmosphereTexture("planets/atmosphere.png")` + `setPlanetAtmosphereColor(r, g, b)`, `setDistanceFromMovementPlane(-r * 0.4)`. A sun is a planet with only `setPlanetAtmosphereTexture("planets/star-1.png")` and a colour. Textures: planet-1..5, planet-earth, gas-1..3, moon-1..3, clouds-1..3, atmosphere, star-1. Avoid `setOrbit` near stations: orbiting bodies collide with whatever is on their path.
- **Orbits** (`components.orbit`, `src/systems/basicmovement.cpp`): works on ANY entity, not just planets. Every frame the
  engine puts the entity `distance` from the target (or from the fixed `center` when there is no target) along its current
  bearing, then turns it by `delta / time * 360` degrees. It moves the entity directly (no velocity), so impulse, thrust and
  collisions can't pull it off; clients run the same system, so it costs no network traffic. `setOrbit(target, time)` takes
  the distance from the current position; set the component yourself for a chosen distance or a fixed centre:
  `e.components.orbit = {center = {x, y}, distance = d, time = t}`. `time = 0` keeps the distance without circling: a
  **tow line** (the entity trails the target like a rope; `TOW` in `ee/ragtag/world/shared/tow.lua`, used by Ice Haul and the tow job). `components.orbit = nil` lets go (it stays put).
  Used for the Deep Shroud's asteroid ring (`asteroid_fields` kind `"ring"`). Test: `tests/core/orbit.lua`.
- **Zones** (`Zone():setColor(r, g, b):setPoints(x1, y1, x2, y2, ...)`, `src/systems/zone.cpp`): a polygon (any simple
  shape, triangulated) drawn on the long-range radars only (Relay, Science's long range, GM, comms), never on Helm's short
  range or in 3D. The fill is always alpha 64 and the outline 128 whatever alpha you set (alpha 0 hides it), so a faint tint
  needs a dark colour. A label is sized to the zone (huge on a big one). `Zone()` adds `never_radar_blocked`, so Relay's fog
  of war shows it. Used for the control tint (`PROX.showControl`, `world/proximity.lua`).
- **Drawn beams** (`components.beam_effect`, `src/systems/beamweapon.cpp`): what weapons fire uses, but any entity with
  `transform` + `beam_effect = {source, target, lifetime, fade_speed, fire_ring, beam_texture, beam_color = {r, g, b, a}}`
  draws a beam from `source` to `target` (both followed every frame) in 3D and on radar (a line plus a dot at the target).
  It fades by `lifetime -= delta * fade_speed` and the engine destroys it below 0: `fade_speed = 0` holds it lit.
  Textures: `texture/beam_{orange,blue,green,purple,yellow}.png`. It has no physics, so the combat-music threat estimate
  (a Box2D area query) never counts it. The tow line's visible line (`TOW`, `ee/ragtag/world/shared/tow.lua`) is one.
- Freighter templates: `"<Personnel|Goods|Garbage|Equipment|Fuel> Freighter <1-5>"` and `"... Jump Freighter <3-5>"`. Higher numbers are bigger and slower.
- `setBeamWeapon(index, arc, direction, range, cycle_time, damage)`: indices are 0-based, and setting a higher index adds new beam mounts. Direction 0 is forward, 180 rear.
- `setWeaponTubeCount(n)` **rebuilds every tube**, wiping their directions and settings. Re-apply `setWeaponTubeDirection(i, deg)` for all tubes afterwards.
- `setShieldsMax(front, rear)` is variadic; the number of arguments sets the number of shield segments.
- `setImpulseMaxSpeed(forward, reverse)`, `setJumpDrive(true)` + `setJumpDriveRange(min, max)`, `setWarpDrive(true)` + `setWarpSpeed(v)`, `setRepairCrewCount(n)`, `setLongRangeRadarRange(r)`.
- Missiles: `setWeaponStorageMax("Homing", n)` then `setWeaponStorage("Homing", n)`. Types: "Homing", "Nuke", "Mine", "EMP", "HVLI".
- System names for `getSystemHealth`/`setSystemHealth`/`hasSystem`: "reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive", "frontshield", "rearshield". Health ranges -1..1.
- Player reputation points (`getReputationPoints`, `addReputationPoints`, `setReputationPoints`) are shown on Relay, but they are stored per **faction** (`faction_info.reputation_points`), not per ship: every player ship of a faction reads and writes the same number. Fine as a currency for a single-ship scenario; ragtag keeps credits itself (`RT.credits` / `RT.addCredits`, a `Credits: N` custom info line) and holds the engine number at 0.
- A ship's custom info lines and buttons can be read back: `ship.components.custom_ship_functions` is the array itself (`#comp`, `comp[i].name`, `comp[i].caption`).
- Docking: `player:isDocked(station)`; `ship:getDockedWith()` returns the station entity, or **`false` (not nil) when undocked**. Test it with `if ship:getDockedWith() then`, never `~= nil` (older scripts, including well-known community ones, use `~= nil` and silently break on the ECS engine). `player:commandDock(station)` only works within docking range.
- Scanning: `ship:setScanningParameters(complexity, depth)`, `ship:setDescriptions(unscanned_text, scanned_text)`, `ship:isFullyScannedBy(player)`.
- **Capping a system** (2026-12-19, Thin Air): `ship:setSystemHealthMax(system, max)` limits how far repair crews can bring a system back (0..1); 0.05 leaves it on a trickle. Filter with `hasSystem` first: a Light Freighter has no jump drive.
- **What Relay has selected never reaches the scenario.** Target selection is client-side. What does: a probe Relay links to Science, `ship.components.radar_link.linked_entity` (poll it), or the single-slot `ship:onProbeLink` / `onProbeUnlink` callbacks (unlink is not called when the probe is destroyed or expires). The killdeer (`core/killdeer.lua`) polls the field. `onProbeLaunch` is single-slot too, and the probe upgrades and the Maw's hunt already use it.
- **`ScanProbe()` from Lua is broken in EE-2026.09.22PR**: its helper sets `lifetime = {lifetime = ...}`, which this engine rejects ("unknown component lifetime member"). To get a probe in a test, launch a real one (`ship:commandLaunchProbe(x, y)`) and find it near the ship (`components.allow_radar_link`); `tests/core/killdeer.lua`.
- **A missing image** (a radar icon, a database picture a client doesn't have) draws as the engine's stand-in: an 8x8 half-transparent magenta square (SeriousProton `textureManager.cpp`), with a "Failed to load texture" warning in that client's log. Nothing crashes. Radar icons are set with `ship.components.radar_trace.icon = "path.png"` and loaded by each client from its own files (EmptyEpsilon sends none): ours ship in the client zip.

## 5b. Destruction callbacks and kill tracking

- `entity:onDestruction(fn)` holds **one callback slot per entity** — a second call silently replaces the first. In this codebase, reputation tracking, director kill events, and loot drops all want that slot, so **never call `onDestruction` directly; register through `RT.onKill(ship, fn)`**, which installs a single engine callback and dispatches to every registered fn.
- Callbacks receive `fn(ship, instigator)`. `onDestruction` fires **only on damage kills** — a scripted `entity:destroy()` never fires it, so despawns are free.
- `RT.register()` on a CpuShip auto-wires a rep penalty via `RT.trackShipForReputation`, which fires **only when `RT.isPlayer(instigator)`** — NPC-vs-NPC crossfire costs the player nothing. Player ships, `Derelict`, `Unknown`, and the presentation pseudo-factions (`Concord Hostile`, `Corsair Friendly`, `Relic Active`) are never tracked.
- `RT.cancelKillTracking(ship)` marks a ship so the rep callback skips it. Scripted destroys don't need it (no event fires), but call it when an arc lets a ship **die to damage** while managing rep consequences itself — e.g. a story target whose destruction already has an explicit `RT.addReputation` outcome.

## 6. Comms
- `sender:sendCommsMessage(player, text)` opens a hail and logs the text. **It returns false if the player's comms are busy**, and the message is then lost. Always check the result and fall back to `player:addToShipLog(text, color)` or retry later (`RT.hail` does the fallback).
- **Hail from "nobody"** (a voice with no ship): an `Artifact()` with its place in space removed. **`Artifact()` is not position-less**: it is built with a `transform` (at 0, 0 unless moved), a `radar_trace` blip, a `mesh_render` model and a `physics` body, so a bare one shows its callsign on radar at the map origin (in the ragtag verse, right over Port Vesper; found in a playtest after a headless test had "verified" it). Strip them: `for _, c in ipairs({"radar_trace", "mesh_render", "physics", "transform"}) do e.components[c] = nil end`. It still hails: `v:sendCommsMessage(player, text)` returns true and opens the hail (stock `scenario_74_omicron` uses Artifacts this way). In ragtag use `RT.voice.create`, which does this; never a raw `Artifact()`. A headless test cannot see radar: assert `v.components.transform == nil` and `radar_trace == nil` instead.
- Inside a comms function: `setCommsMessage(text)` once, then any number of `addCommsReply(label, fn)`. Rebuild the menu by calling your menu function again from a reply.
- **Every `addCommsReply` callback must call `setCommsMessage` before it returns**, including terminal replies that just close the conversation. If a callback does work (phase transition, rep change, etc.) but never calls `setCommsMessage`, the channel stays open showing "???" — this is silent and easy to miss. The rule applies even when the last thing a player sees is a closing line like `"Meridian out."` — the callback for that final button still needs its own `setCommsMessage`. Exception: callbacks that immediately call a function which calls `setCommsMessage` itself (e.g. `RT.stationComms`, a local `doThreat` helper) are fine — the check is whether `setCommsMessage` will be called before the callback returns.
- Comms are menu-driven; players can't type free text to a scripted NPC. To fake live conversation, have a reply emit an event and let something answer a few seconds later with a hail.
- `player:addCustomInfo(station, key, text, order)` and `addCustomButton(station, key, label, fn, order)` put info or buttons on crew screens. Station names are lowercase: "helms", "weapons", "engineering", "science", "relay", "tactical", "engineering+", "operations", "single".
- `globalMessage(text, seconds)` shows text on all main screens.

## 7. Persistence (ScriptStorage)
- `local s = getScriptStorage()`, `s:set(key, value)`, `s:get(key)`. One process-wide store, saved to `$HOME/.emptyepsilon/scriptstorage.json` (on Windows without HOME set, `scriptstorage.json` in the working folder).
- Values are stored as JSON; tables work, but store a `toJSON(...)` string for predictable round-trips.
- **Every `set` rewrites the whole file.** Fine a few times a second, but don't call it every frame.
- It survives server restarts, which is what makes multi-session campaigns possible. It lives on the *server* machine: if the lab reimages PCs, keep a backup elsewhere (the director mirrors the campaign save).

## 8. JSON
- `toJSON(value)` and `fromJSON(string)` are globals (ECS-era builds).
- A table with keys 1..n becomes an array; anything else becomes an object. **An empty table becomes `{}`, not `[]`**, so consumers must accept either for empty lists.
- Entities and functions serialise to null. Convert to callsigns first.

## 9. Font and character set limitations

EE's built-in font covers basic ASCII only. Any character outside that set logs
`Failed to find glyph in font: 0xNNNN` and renders as a blank. **Never use
Unicode characters in any string that will be displayed in-game** — this includes
`setCommsMessage`, `addCommsReply`, `RT.shipLog`, `addGMFunction` labels,
`addCustomInfo`, and any field that ends up in a comms menu or HUD.

Characters that have caused problems in this project:

| Char | Codepoint | Notes |
|---|---|---|
| ● | U+25CF | Was used as bullet in `offerText`; replaced with `*` |

Safe alternatives for common symbols: `*` (bullet), `->` or `>` (arrow),
`--` (separator), `+`/`-` (plus/minus). Stick to letters, digits, and basic
punctuation (`! " # $ % & ' ( ) * + , - . / : ; < = > ? @ [ \ ] ^ _ \` { | } ~`).

## 10. GM screen
- `addGMFunction(label, fn)` adds a button; `removeGMFunction(label)`, `clearGMFunctions()`.
- `addGMMessage(text)` shows a dismissable message to the GM.
- Prefix button labels with the session (e.g. "S2: fire ambush") so the GM can tell campaign tools from session tools.

## 11. Factions and templates
- Factions: "Independent", "Human Navy", "Kraylor", "Arlenians", "Exuari", "Ghosts", "Ktlitans", "TSN", "USN", "CUF". Exuari are hostile to Independent; Human Navy and Ghosts are neutral to Independent.
- An Independent player ship can't be attacked by `orderAttack` from a non-hostile faction. For "the law chases you" scenes, use `orderFlyTowards`/`orderFlyTowardsBlind` toward the player and resolve the outcome with distance checks.
- Useful templates: player "Flavia P.Falcon" (rear beams, rear tube, warp), "Phobos M3P", "Atlantis". Small hostiles: "MT52 Hornet", "Adder MK5", "Piranha F12". Medium: "Phobos T3", "Stalker Q7". Heavy: "Nirvana R5", "Atlantis X23". Civilians: "Flavia", "Tug". Patrol: "Phobos M3". Stations: "Small Station", "Medium Station", "Large Station", "Huge Station".
- In this project, order an attack with `RT.orderAttack(attacker, target, only)` (`core/shuttle.lua`), not `attacker:orderAttack(target)`: on a player ship it spreads the fight over the ship and its launches out flying (a plain order for anything else; safe to call every frame). `getOrderTarget()` keeps the last target after `orderFlyTowards`/`orderIdle`: check `getOrder() == "Attack"` too.
- CpuShip orders: `orderIdle()`, `orderRoaming()`, `orderAttack(target)`, `orderDefendTarget(t)`, `orderFlyTowards(x, y)`, `orderFlyTowardsBlind(x, y)`, `orderFlyFormation(leader, dx, dy)`, `orderDock(station)`, `orderRetreat()`.

## 12. Headless testing
- Launch from the EmptyEpsilon folder: `EmptyEpsilon headless=scenario_90_longhaul_1.lua httpserver=8080`. On a machine without a display, also set `SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy`.
- Then drive it over HTTP: `curl --data 'return tostring(getScenarioTime())' http://localhost:8080/exec.lua`.
- Lua errors appear in the terminal / `EmptyEpsilon.log` as `LUA-Error:` with a traceback.
- Only one server can bind port 8080; a second launch crashes. Stop the old one first.
- `luac -p file.lua` (Lua 5.4) catches syntax errors without the game.

## 12b. Hacking (verified in engine source and a headless run, EE b492ea94)
- **Hacking is a Relay-screen function.** The only "Start hacking" button is on the Relay screen (`relayScreen.cpp`), shown when the player ship has a hacking device and enabled for any target not friendly to it. Science has no hack control: never tell "Science" to hack in player-facing text.
- Each minigame success adds the device's `effectiveness` (default 0.5) to the chosen system's `hacked_level`; it decays at 1/180 per second. So 100% needs two successes within a few minutes, and a completed hack should be latched by the arc, not re-read later.
- **Never test `>= 1.0`.** The decay runs in `ShipSystemsSystem::update` before the scenario's `update()`, so a hack that just hit 100% reads ~0.9999 when the script sees it, and an exact-1.0 check never fires (verified headless: `setSystemHackedLevel(..., 1.0)` then the next script tick reads below 1.0). Use `>= 0.99` (about a 2 s window at 1/180 per second), checked every tick.
- Stations are hackable: a Small/Medium Station has a `frontshield` system with `can_be_hacked = true` (one shield segment means front only; no rear shield), and no docking is required. Use `entity:getSystemHackedLevel("frontshield")`; note it returns 0.0 (not nil) for a system the entity lacks.

## 13. Sound (verified in engine source, EE b492ea94)
- `playSoundFile("path")` plays on the **server machine only**, never on clients (`src/script.cpp:1408`). No volume/pitch/stop/loop. It first tries `name.<language>.ext`. Paths resolve against `resources/`, `scripts/` and `~/.emptyepsilon/{resources,scripts}`, so files in `scripts/ragtag/sfx/` are `"ragtag/sfx/x.ogg"`. Formats: wav/ogg/flac.
- Client sound = an entity with an `sfx` component (`createEntity()`, `e.components = {sfx = {sound=..., volume=..., pitch=...}}`), which replicates and plays once on every machine. Without `transform` it is global on every screen; with one it is positional and only heard on screens rendering a 3D view (main screen; crew screens only with the wide side view), with falloff `400/(400+0.6·(d−400))` world units. Positional files must be mono. Destroy the entity a few seconds later — late-joining clients replay every live `sfx` entity.
- Every client needs any custom file it is asked to play; a missing file logs "Failed to load sound" and plays nothing.
- Music (ambient/combat) is chosen client-side by a threat estimator (enemy-relation armed ships within 7U, damage taken) and cannot be driven from Lua. Neutral Concord stops and warp jammers do not trigger combat music.
- `gameGlobalInfo->playSoundOnMainScreen` (shields up/down, self-destruct voice) is engine-internal, not exposed to Lua.
- In this repo use `RT.sound(id)` / `RT.soundLoop` (core.lua) rather than calling `playSoundFile` directly; cue ids and files are listed in `ee/ragtag/sfx/SOURCES.md`.

## 14. Models, animation, targeting and the client's own files (verified in engine source, EE-2026.09.22PR, 2026-12-21)

- **No model animation.** A mesh is a fixed shape; a script can move an entity, turn it about the vertical axis and
  scale it (`mesh_render.scale`, read every draw, replicated). Anything that bends is a flipbook of poses: use
  `FLIPBOOK` (`ee/ragtag/world/shared/flipbook.lua`), and see `ee/ragtag/models/README.md`.
- **A changed `mesh_render.mesh` is ignored.** `MeshRenderComponent::getMesh()` caches the pointer the first time it
  draws and never rechecks the name; clients are sent only the name (`multiplayer/rendering.cpp`), so they never
  reload either. Taking the component off and on in one frame fixes the server's own screen only. Hence one entity
  per pose. A scale-0 model is still drawn (no skip), and every pose loads the first time it comes into view.
- **Assigning a table to an existing component sets only the listed fields** (`e.components.mesh_render = {...}` on
  a ship keeps its old offset): set the component to nil first for a clean one.
- **OBJ:** the loader swaps y and z and flips v; faces need `v/vt/vn`. The binary `.model` is unindexed (every corner
  stored), so it is larger than compact OBJ text. Textures: `.png` and `.jpg` (stock EE ships station skins as JPEG).
- **Targetable means a hull.** The crews' target selection (`TargetsContainer::isValidTarget`, Targetable) accepts
  an entity only if it has a `hull` component; Science also selects anything with a scan state or description. A
  neutral faction plus a hull: anyone can target it, the Weapons "next enemy" button skips it, and AI ships ignore it
  unless ordered (`orderAttack` works on it). `e:onTakingDamage(fn)` and `RT.onKill` work on a non-ship with a hull.
- **No callsign, no radar label.** The radars draw a name only from the callsign: `setCallSign("")` hides it.
- **The repair crew's picture is a GUI theme setting** (`[ship_crew] image:` in `gui/<theme>.theme.txt`, six frames
  57 px facing +x), client-side and not scriptable. A theme inherits `default` implicitly; EE lists every
  `gui/*.theme.txt` at a resource root (so `scripts/gui/` works) in Options -> Interface theme. Ragtag's:
  `ee/ragtag/gui/ragtag.theme.txt`, installed to `scripts/gui/`.
- **Settings are per PC**: `options.ini` in `$EE_CONF_DIR`, else `$HOME/.emptyepsilon`, else the folder EE runs from
  (usually Windows). A `name=value` launch argument sets one for that run (`guitheme=ragtag`).
- **Clients read their own files**: pictures, models, sounds a client plays, themes. EE sends none, so they go in the
  client zip (`tools/package.py`, `CLIENT_FOLDERS`); a missing texture is the magenta square above.

## Science database images

A ScienceDatabase entry can show one image: `entry:setImage("ragtag/img/file.png")`. EmptyEpsilon loads it
from `resources/` or `scripts/`, so a PNG under `ee/ragtag/img/` (installed to `scripts/ragtag/img/`) works
with the normal install. It is drawn by each client from its own copy (every bridge computer needs the
install). On the Science screen the image fills the details panel above the text and shares its height;
an entry with a 3D model shows the image only as a 32 px icon. Example: the Hob Works convoy intel
(`tools/make_convoy_map.py`). `check.py` fails when a `"ragtag/img/..."` path in the Lua has no file.
