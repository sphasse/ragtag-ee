---
name: empty-epsilon-scenarios
description: Design, write, debug and test EmptyEpsilon (bridge simulator) Lua scenarios, including multi-session campaigns with persistent progress and the Long Haul AI-director framework where a local LLM drives NPCs and pacing through EmptyEpsilon's HTTP API. Use this whenever the user mentions EmptyEpsilon, Empty Epsilon, EE scenarios, bridge simulator missions, scenario_XX.lua files, the GM screen, the Long Haul campaign, the ragtag/Magpie campaign, or the AI director, even if they just say "write the next session" or "add an enemy wave" or "why is my scenario erroring".
---

# EmptyEpsilon scenarios

EmptyEpsilon scenarios are Lua files in the game's `scripts/` folder. The engine changed a lot in the 2024 ECS rewrite, and much of the scripting knowledge online (and in model training data) predates it. **Don't write API calls from memory.** Check `references/api_signatures.md` (generated from the engine source) and `references/api_notes.md` (behaviours verified on a running server) first.

## Pick the right path

1. **A Long Haul campaign session** (the user's ragtag freighter campaign, or "the next session"): use the framework. Read `references/framework.md` and `scenarios/longhaul/plan.md`, start from `scenarios/_template/scenario_99_template.lua`, and copy the Session 1 conventions. Sessions are stories layered on the shared universe (`ee/ragtag/verse.lua`): don't rebuild stations or regions the verse already has, and place new objects with `VERSE.at(...)`.
5. **Changing the universe itself** (new stations, regions, routes, danger zones, salvage): add an extension file in `ee/ragtag/verse/extensions/` (see "Universe changes" below). Every scenario picks it up. Keep asteroid fields clear of stations and run the traffic check below.
2. **A standalone scenario**: plain EE Lua. You can still require the framework for its helpers (stations, objectives, timers, AI director), or write without it.
3. **Debugging an existing scenario**: get the `LUA-Error` line and traceback from the log, then check `references/api_notes.md` section 4 first. Most ECS-era crashes are a method called on an entity that lacks the component.
4. **Extending the AI director** (new actions, different prompts): `references/framework.md` sections 3–4, plus the Python in `director/`.
6. **Adding a story mission / arc** (a modular multi-phase story arc layered on top of the sandbox): use the **`sandbox-missions` skill** — it has the full contributor guide and API reference. `references/missions_api.md` is here as a fallback if you need it inline.
7. **Adding an ambient world feature** (persistent session behaviours like station defenders, spawn systems, patrols): read `references/world_api.md`. The WORLD engine runs plugins every frame; `defenders.lua` is the reference implementation.
8. **Unsure which expansion layer to use** (jobs, missions, or world plugins) or how they fit together: read `references/expansion_model.md` for a concise decision guide.

## Writing a scenario

### Structure
- Header comments: `-- Name:`, `-- Description:`, `-- Type:`, and `-- Setting[...]` blocks (format in api_notes.md §1). Campaign sessions use `-- Type: Long Haul Campaign` and the Campaign / Difficulty / Director settings from the template.
- `init()` builds the map, spawns the player, defines beats, adds GM buttons and ends with `DIR.init(...)` when the scenario lets the AI director listen.
- `update(delta)` calls `RT.update(delta)`, `VERSE.update(delta)` and `DIR.update(delta)` first, then advances a phase machine (`S.phase = "loading" | "hauling" | ...`) with all mutable state in one table `S`.
- Time everything with `getScenarioTime()`. Never count frames.

### Story beats and the director
Model the story as named beats with `RT.defineBeat(id, {desc, fn})` and fire each once with `RT.fireBeat(id, source)`.
- All beats are scripted: fired from `update()` on distance, elapsed time or progress, or by a GM button.
- **The AI director is observation-only.** It hears what the game reports (`RT.emit`) and writes notes for the GM. It fires no beats, spawns nothing and cannot speak to the crew; there is no `ai = true`. A scenario plays the same with Director=On, Off, or no director running.
- Report what happens with `RT.emit(type, data, priority)`. Never call `DIR` from game code (`check.py` rejects it outside scenarios and the director's own files).
- Write `desc` for a reader who has never seen the script: the GM and the director see this text.

The session dictionary in `DIR.init` is the director's briefing. Use exact callsigns in each cast member's `where` (the GM's "say" from the console then arrives as a hail from the right ship). Put what to watch for and summarise in `director_guidance`.

### Ships, ownership and identity
- Credits, standing and upgrades are per ship (`RT.shipRecord(ship)`). Outside story arcs, always pass the ship: `RT.addCredits(n, reason, ship)`, `RT.addReputation(faction, n, reason, ship)`, `RT.grantUpgrade(id, reason, ship)`. In a comms callback that is the `source` argument. Leaving it out means "the primary ship", which is only right in an arc (`check.py` enforces this).
- A callsign is a name, not an identity. Keep the entity of anything you spawn (in a local, a state table, a job record) and never find it again with `RT.find`; use `RT.find` only for universe places and names a person typed.

### Crew engagement
Aim for something for every station every few minutes: Helm (hazards, chases, docking), Weapons (fights), Engineering (damage, power juggling), Science (scans that unlock story via `setDescriptions` and `isFullyScannedBy`), Relay (comms choices with `addCommsReply`). Offer one real choice per session, record it with `RT.flag`, and pay it off later.

**Pop-ups to the console, not log lines from it.** What a console would notice (a scan result, a contact, a reading on
Engineering's board, a message Relay picks up) goes to **that console** as a pop-up, `RT.popup(ship, console, text)`
(`ARC.popup(console, text)` in an arc), worded as what it shows ("Science sensors show ...", "Engineering's board
shows ..."), so the person there tells the others. Never a ship's-log line "from" a console (`"[Science] ..."`:
`check.py` refuses it): nobody but Relay watches the log, and passing the news on is not Relay's job (the user,
2026-12-30). Nothing at all for what is obvious when it happens (a ram, the lights going out, the button the console
just pressed), and no advice ("raise shields"). A countdown is an info line (`addCustomInfo`). Consoles: `"helm"`,
`"weapons"`, `"engineering"`, `"science"`, `"relay"`, or a list; each also reaches Tactical, Operations or Single Pilot
(`RT.CONSOLE_SCREENS`, `core.lua`). Tests read `RT.popups`. A character speaking stays a hail (`RT.hail`).

### Robustness checklist
Before handing a scenario over, check each item:
- [ ] No `getTypeName()` or other component-specific call on entities that might lack the component (asteroids, nebulae, artifacts).
- [ ] Every `sendCommsMessage` has a fallback (use `RT.hail`), because it fails when comms are busy.
- [ ] Story-critical entities have `setCanBeDestroyed(false)`.
- [ ] Every beat is fired by the script; the GM has buttons to fire key beats and to end the session.
- [ ] Credits / reputation / upgrade calls outside arcs name the ship; spawned entities are kept, not re-found by callsign.
- [ ] `setWeaponTubeCount` is followed by `setWeaponTubeDirection` for every tube.
- [ ] Callbacks use their parameters (`function(source, target)`), not `comms_source` globals.
- [ ] Session end saves via `RT.completeSession`, emits `session_end`, and delays `victory()` ~12 s so the director can read it.
- [ ] A player-ship-destroyed path exists.
- [ ] Session objects use campaign factions (Concord, Corsairs, Unknown...), not Human Navy/Exuari/Ghosts.
- [ ] Nothing story-critical sits inside a hostile garrison's zone by accident.
- [ ] `catchUpCampaign()` gives sane defaults if earlier sessions were skipped.

## Testing
Test as far as the environment allows, and tell the user what was and wasn't verified.
1. **Syntax**: `luac5.4 -p file.lua` (install with `apt-get install lua5.4` if needed).
2. **Headless run** (strongly preferred, catches real API errors): build or install EmptyEpsilon, copy the scripts into its `scripts/` folder, and run `SDL_VIDEODRIVER=dummy SDL_AUDIODRIVER=dummy EmptyEpsilon headless=scenario_NN.lua httpserver=8080`. Watch the log for `LUA-Error`. Building from source on Linux needs the EmptyEpsilon and SeriousProton repos, `cmake`, `ninja-build`, `libsdl2-dev`, then `cmake .. -G Ninja -DSERIOUS_PROTON_DIR=../SeriousProton && ninja`. It takes about 20 minutes on one core.
3. **Drive it**: `tools/smoke_test.py --launch <EmptyEpsilon dir>` tests the universe and the director bridge; `tools/game_tests.py --ee <EmptyEpsilon dir>` plays every story arc, job type, world plugin and the core systems headless through their real comms (`tests/arcs`, `tests/jobs`, `tests/world`, `tests/core`; harness in `tests/_harness.lua`). A new arc, job type or world plugin needs its own test file (`check.py` enforces it).
4. Stop the director before running the smoke test; both write the same mailbox key.
5. **Traffic check** after changing routes or the map: sample freighter positions every 10 s for 5 minutes over HTTP and confirm ships dock (`getDockedWith()`), depart, and none hover near the same point. Keep each command under a few minutes: start EE detached (`setsid nohup ...`) and log samples to a file rather than running one long blocking command.

## Delivering
- Install with `python3 tools/install.py --ee <EmptyEpsilon folder>` on the **server** machine only; clients don't need the scripts.
- The server needs `httpserver=8080` in `options.ini` for the director.
- When writing a new session, also update `scenarios/<campaign>/bible.md` if new cast or secrets were introduced, and keep `scenarios/longhaul/plan.md` in sync with what was actually built.

## Where things are (in the ragtag-ee repo)
- `references/api_notes.md`: verified behaviours and gotchas. Read before writing any EE code.
- `references/api_signatures.md`: every API function with arguments, generated from engine source. Grep it.
- `references/framework.md`: RT, VERSE and DIR libraries, events, mailbox protocol, adding director actions.
- `references/jobs_api.md`: job board system, economy, faction filtering, reputation.
- `references/missions_api.md`: MISSIONS phase-machine engine for story arcs. **Duplicated** in `.claude/skills/sandbox-missions/references/missions_api.md` — update both when this file changes.
- `references/world_api.md`: WORLD plugin engine for ambient session features; defenders and proximity plugins documented.
- `references/expansion_model.md`: developer overview of all three expansion layers (JOBS types, MISSIONS arcs, WORLD plugins) and when to use each.
- `CLAUDE.md` and `CONTRIBUTING.md` at the repo root: layout, contracts, scenario numbering, commands.
- `scenarios/_template/scenario_99_template.lua`: tested skeleton for a new scenario.
- `scenarios/longhaul/plan.md`: plans for Long Haul sessions 2–5; `scenarios/longhaul/bible.md`: its story bible.
- `docs/examples/extension_example.lua`: a complete universe extension.

## Reputation consequences — the reactive contract

All faction reputation consequences must be **reactive** (computed live from the current rep value each time they are needed) rather than **sticky** (a separate flag that must be manually reconciled). This ensures that any rep change — GM adjustment, mission reward, donation — immediately produces the correct game state without extra cleanup steps.

**Current consequences and how they are wired:**

| Faction | Consequence | How wired |
|---|---|---|
| Concord | Inspection tier (compliment / clean pass / fine / detention / hostile) | Read live in proximity shakedown comms |
| Concord | `wanted` flag (patrols attack on sight) | The one exception — a sticky flag. Auto-cleared in `_P.update` when rep ≥ 0. `PROX.clearWantedStatus()` is the central clear function; also exposed as "Clear Wanted Now" in the GM Concord detail for force-override. |
| Corsairs | Patrol spawn frequency (cooldown scaling) | Read live in `_P.update` spawn loop |
| Any faction | Job board slot penalty (0/1/2/closed) | Read live at job-generation time from the docked station's faction rep |
| Hollow / Relic | Always hostile | No rep effects; nothing to wire |

**Rule for new consequences:** prefer reading `RT.getReputation(faction)` at the point of use. If you must write a flag (e.g., because an event needs to outlast the rep change that caused it), you must also add an auto-clear trigger — either in `_P.update` or in a comparable always-running tick — that fires when rep crosses back above the relevant threshold. Never rely on the GM to clear it manually.

## Universe changes
Add content as a new file in `ee/ragtag/verse/extensions/` (copy the example); edit `ee/ragtag/verse/drift.lua`
only to change the base map, and never rename or remove places scenarios depend on. Always finish with
`python3 tools/check.py --fix`, which validates data, scenario dependencies and regenerates derived files.
