# ragtag-ee — EmptyEpsilon sandbox campaign

> **For players**: This document is for developers and server operators. If you're playing the campaign, see **[The Drift: Player Guide](docs/PLAYER_INTRO.md)** for universe lore, factions, and regions.
>
> **For GMs**: See **[GM Operations Guide](docs/GM_GUIDE.md)** for session pacing, the story arcs, and Director tips.

**Space-western at the edge of settled space.** Command a ragtag freighter making your way in a frontier cluster of five suns—trade, fight, explore, and survive in a living universe of trade lanes, frontier stations, and pirate havens.

Ragtag is a custom scenario script for [Empty Epsilon](https://github.com/daid/EmptyEpsilon), the open-source spaceship bridge simulator, with an optional AI director: a local language model that watches the session and keeps notes and summaries for the GM. It observes only; it does not change the game.

> **Requires Empty Epsilon EE-2026.09.22PR or newer.** It has only been tested on the EE-2026.09.22PR pre-release.

Two scenarios: **The Drift**, the persistent campaign, and **The Short Haul**, a timed race between
crews to make the most money (15, 30 or 60 minutes; nothing saved). Player and GM guides are in [docs/](docs/).

For developers there are two labs, left out of releases and installed only with `install.py --labs`: the
**Combat Arena**, a GM's balancing range (fit the crews' upgrades, pick the enemies and their distance, spawn
them frozen and start the fight when everyone is ready; [scenarios/arena/README.md](scenarios/arena/README.md)),
and the **Maw Lab**, a test bed for one of the campaign's set pieces
([scenarios/mawlab/README.md](scenarios/mawlab/README.md); spoilers).

![The Drift](docs/verse_map.svg)

---

## What's Provided

### A Rich Sandbox Universe
**The Drift** — a persistent, data-driven universe with:
- **18 stations** across 5 suns, from rich Concord Core worlds to lawless Rim outposts
- **23 regions** with varying danger levels (safe, risky, dangerous, deadly)
- **Dynamic trade traffic**: AI freighters following trade routes, docking and departing
- **Salvage economy**: 25+ salvage clusters (credits, missiles, hull patches) respawn each session
- **Progressive upgrades**: 38 upgrades in 12 lines (hull, shields, beams, missiles, tubes, engines, thrusters, reactor and coolant, repair drones, sensors, probes, shuttle bay), each line sold at the shipwrights that specialise in it, up to the heavy freighter frame (20,000 cr: the whole ship rebuilt bigger, every upgrade carried over), plus a fake transponder code (a 500 cr consumable; availability earned in-game)
- **The killdeer**: a probe upgrade that lets Relay make a probe fake a distress call, drawing Concord patrols, port guards and lane pickets off to look (named for the bird that drags a wing as if broken to lead predators from its nest)
- **Launches**: a shuttle bay gives the ship a small launch, the Finch, flown from its own screens (the heavy frame has room for a second, the Linnet); it can buy supplies for the ship at ports, and the ship's radar icon shows its launches clamped at the stern (the client zip's pictures)
- **Engineering presets** (save and restore three power and coolant setups) and an **end-of-session report** the GM shows on every console
- **Proximity spawn system**: faction patrols that scale with player strength, region danger, and reputation (see below)
- **Gun platforms** (contributed by Kuri148): old Relic guns standing in the Boneyard
- **The doors**: three pairs of hidden folds in space, far apart across the Drift. Science spots one as an odd spike on
  its signal bands, and a close scan reads the one frequency it resonates at. How to open it, briefly, into a passage
  to its partner is for the crew to work out (the GM guide has the answer). They wake once the crew has found its
  first ancient artifact
- **Space whales** (contributed by Kuri148): animated giants that drift near a ship, pass by, or cross the Drift
  in migrations, on their own now and then or when the GM sends them; they shy away from ships and sing (on the server's speakers or every
  client). Wildlife, at war with nobody, but any ship can target them. The client zip carries their models and songs
- **Repair drones**: Engineering's repair crew are small tracked robots. Ragtag's interface theme draws them on the
  ship plan (on each PC: **Options → Interface theme → ragtag**; installed with the game and in the client zip)
- **The Pit**: a fighting ring south of the Deep Shroud, where crews fight matched opponents for a purse
- **A Science database** that grows with the campaign: maps of every region, ports and their shipwrights, the ship
  upgrades, the ship's own manual (presets, the tow beam, the launch, the killdeer, as the ship gains them), the
  people the crew has met, mission briefings, achievements, field guides to Concord patrols and Shroud Raiders, and
  the ancient alien artifacts the crew finds, and the Drift's fauna (the space leviathans: their migrations, their
  song, and the lone rogues seen without a pod)
- **Twenty-three story arcs** for the campaign ship, unlocked by standing, upgrade investment and earlier arcs, building to
  a two-part finale, with a chain of four Shroud bounties and a long-running mystery beside them (the flowchart:
  [docs/MISSION_FLOW.md](docs/MISSION_FLOW.md); spoilers)

### Six Factions
- **Concord**: Government military. Patrol the trade lanes, enforce the law, winners of the Settlement War
- **Independents**: Traders, salvagers, drifters—people making their way
- **Corsairs**: Pirates and raiders out of Blackwater Reach. Fast ships, ambush tactics, fortified haven
- **Shroud Raiders**: Corsair crews who never answered to Blackwater. Always hostile, no standing to win
- **Relic Drones**: Automated war machines from 20 years ago, still guarding the Boneyard (with its old gun platforms)
- **The Hollow**: Unknown faction from the Maw. Extremely hostile. Don't go there.

### Nine Job Types
Stations offer paid contracts ("Any work available?"). Pay scales with the type:

1. **Delivery** (1.0x pay): Ferry cargo between stations. Baseline income, safest option.
2. **Salvage** (1.2x pay): Recover cargo pods from coordinates. Moderate risk.
3. **Hacking** (1.4x pay): Breach a comms relay for intelligence. Technical challenge.
4. **Destroy** (1.6x pay): Eliminate a hostile target. Combat-focused.
5. **Boarding** (1.8x pay): Disable and board a target ship. Highest difficulty and reward.

plus **Escort** (bring a convoy through an ambush), **Tailing** (shadow a ship to a covert meeting), **Tow**
(bring a broken-down ship home on a tow line) and **Passenger** (1.3x: carry people between ports; most have a request,
in a hurry, no Concord space, a calm flight or a sight on the way, and how the trip goes changes the fare).
Which types a ship is offered depends on how much that ship has invested in upgrades.

**Dynamic Compensation**: Rewards scale with distance and the danger level of the region.

**Several ships**: more than one player ship can work the board. A job belongs to the ship that
took it; each ship has its own credits, standing, upgrades and two-job limit. Story arcs belong to
the primary ship.

### Proximity Spawn System

Ambient faction patrols are driven by `ee/ragtag/world/proximity.lua`, not hard-coded encounter tables. Every 8 seconds the system checks which zone each player ship is in and whether conditions allow a new spawn. A patrol hunts the ship that drew it and judges it by that ship's own standing; zone cooldowns are shared, so ships flying together draw no more patrols than one ship.

**Spawn strength** is the sum of two numbers:
- **Player tier**: 0 (0–1 upgrades) · 1 (2–4 upgrades) · 2 (5+ upgrades)
- **Zone modifier**: +0 (danger 0) · +1 (danger 1) · +2 (danger 2–3)

Combined tier maps to a ship group: scout → light → medium → heavy (capped at heavy). Concord zones always send a single Atlantis X23.

**Zone table:**

| Region | Faction | Behavior | Cooldown |
|---|---|---|---|
| Concord Core | Concord | Comms-first shake-down (see below) | 10 min |
| Arbiter Line, Escrow Marches | Concord | Comms-first shake-down | 12 min |
| the Shroud, Halcyon Rest, the Deep Shroud | Shroud Raiders (hostile whatever the Corsair standing; no standing of their own) | Attack | 4 min |
| the Gauntlet, Blackwater Reach | Corsairs | Attack | 3 min |
| the Boneyard | Relic | Attack on sight, don't negotiate, WX-Lindworm/Stalker templates | 3 min |
| the Maw | Hollow | Attack on sight, no comms | 2 min |

**Throttles** (per zone; the GM sets each zone to None / Low / Medium / High, default Medium):
the zone's cooldown (halved on High, doubled on Low) · a cap on patrol ships alive in the zone
(6 / 12 / 24; Concord zones: 1) · no spawn when enough hostiles are already within 10U (3 / 6 / 12)
· one patrol per 18U map cell · no spawn within 15U of any station.

**Leash system (station safety):** Spawned ships are leashed to their region. When no player ship is left in the region, the group is ordered back to its spawn point; after 120s without one returning it despawns. Any patrol ship that comes within 15U of a friendly station is despawned immediately.

**Concord shake-down:** the patrol approaches without attacking. Within 5U it drops a warp jammer behind the ship (2U range, 30 hull), brakes it to a stop, and hails. Relay has one minute to answer; each of two stalling replies buys another minute. What happens next depends on Concord standing:

| Concord standing | Outcome |
|---|---|
| ≥ 500 | Callsign recognised: clean pass with a compliment |
| ≥ 200 | Clean pass |
| ≥ 0 | "Nothing flagged. Move along." |
| ≥ −200 | A 100-credit fine (+100 standing if paid; refusing turns the patrol hostile) |
| < −200 | No shake-down: patrols spawn hostile |

Ignoring the hail (−100), fleeing past 10U (−100), destroying the jammer (−50) or telling them where to file it (−150) all cost standing; the first and last turn the patrol hostile. Hostile Concord ships drop combat warp jammers on the ship when within 5U (one per ship at a time, two minutes each).

**Reputation effects on cooldowns:** Corsair standing ≤ −200 shortens Corsair cooldowns by 30%, ≤ −400 by 50%.

**When spawns are suppressed:**
- A story arc has suspended the zone (`PROX.suspendZone`) or locked the job board
- The GM has set the zone to None, or switched the plugin off (World Plugins menu)
- The zone's ship cap, hostile-density limit or cooldown says no; or the spawn point falls inside a station's 15U exclusion

**Events:** each spawn emits a `prox_spawned` event and each cleared group `prox_cleared` (`RT.emit`); the AI director, if running, hears them.

---

### Reputation System
Standing with each faction, kept per ship (see [docs/REPUTATION.md](docs/REPUTATION.md)):
- Completing a job: + the job's reward, with the faction of the station that posted it
- Failing or abandoning a job: − the job's reward
- Destroying a ship that wasn't your enemy: −200 with its faction (fighting off attackers costs nothing)
- Standing below 0 with a faction means fewer job offers at its stations; below −400, none
- Concord standing decides how its patrols treat the ship (above)

### Persistent Campaign
- **Credits, standing and upgrades** carry between sessions, per ship
- **Campaign saves** per campaign, stored in EmptyEpsilon's script storage; six GM backup slots
- **Multi-session progression**: start with a basic freighter, work your way to military-grade

---

## Installation

### Requirements
- Empty Epsilon **EE-2026.09.22PR or newer** (only tested on the EE-2026.09.22PR pre-release)
- For the repository tools and the optional AI director: Python 3.11+, Lua 5.4

### From a release (players and GMs)

1. Download the latest `ragtag-N.zip` from [Releases](https://github.com/sphasse/ragtag-ee/releases).
2. Unzip it into your EmptyEpsilon folder (on macOS: `EmptyEpsilon.app/Contents/Resources`), merging
   its `scripts/` folder. Upgrading? Delete the old `scripts/ragtag` folder first (your campaign save
   is not in it).
3. On **every bridge PC** (client), also unzip `ragtag-client-N.zip` from the same release into its
   EmptyEpsilon folder (or the shared folder your clients copy from). EmptyEpsilon sends clients no files,
   and they draw these themselves: the stations' radar icons, the Science database's pictures, the space
   whales and their songs, and the repair-drone theme. Without it a client shows magenta squares for the
   stations, blank pictures and no whales.
4. Start EmptyEpsilon and pick **The Drift** or **The Short Haul** on the server.

### From the repository (server operators and developers)

1. **Install the framework and scenarios:**
   ```bash
   python tools/install.py --ee /path/to/EmptyEpsilon
   ```
   The path should contain the `scripts/` folder. Re-run after pulling updates. This installs The Drift
   and The Short Haul; add `--labs` for the Combat Arena, the Maw Lab and Whale Range. It also puts Ragtag's
   interface theme in `scripts/gui/` (Options → Interface theme → ragtag: Engineering's repair drones). Run it
   on every bridge PC too (or give them the release's client zip): clients draw the radar icons, pictures,
   whales and theme from their own copy.

2. **Enable HTTP API** (required for AI director, optional otherwise):
   - Edit `options.ini` and set `httpserver=8080`
   - Windows: `options.ini` is in the EmptyEpsilon folder
   - Linux/macOS: `~/.emptyepsilon/options.ini`

3. **Start EmptyEpsilon** and select **The Drift** (or **The Short Haul**) from the scenario list

4. **Configure campaign settings:**
   - Campaign: Continue (preserves credits/upgrades) or Fresh start
   - Starting Credits: Modest (200cr), Comfortable (500cr), or Well-off (1000cr)
   - Director: On (report events to the AI director if it is running) or Off. The game plays the same either way.

---

## Optional: AI Director

An AI director on a separate PC watches the session through the game's HTTP API and helps the
GM keep track of it. **It only observes**: it writes the GM private notes and, at the end of each
session, a summary and a "Last time..." recap for the campaign log. Nothing goes back to the game:
it cannot hail the crew, spawn anything or change the campaign, and neither can its console.

### AI PC Setup

1. **Install a local model server** ([Ollama](https://ollama.com) recommended):
   ```bash
   ollama pull qwen2.5:14b  # or llama3.1, mistral, etc.
   ```

2. **Configure context length** (critical):
   ```bash
   export OLLAMA_CONTEXT_LENGTH=8192
   ollama serve
   ```

3. **Configure the director:**
   ```bash
   cd director
   cp config.example.toml config.toml
   # Edit config.toml: set EE server URL and model name
   ```

4. **Test connections:**
   ```bash
   python main.py --probe
   ```

5. **Run the director:**
   ```bash
   python main.py
   ```
   Open `http://localhost:8765/` for the GM console.

### Director Features
- **A live view of the session**: events, the ship's state, what's nearby, every GM status screen (**Game status**)
- **Notes for the GM**: the model notes what is happening; ask it a question ("who have they angered tonight?")
- **Session summaries**: every event and note of a session is kept (`director/sessions/`); when the GM shows the
  end-of-session report it writes the session's summary and recap (`<campaign>-s<NNN>.md`), kept in the campaign
  log for the next session. **Summarise now** writes a partial one during play

---

## Running a Session

### For the GM
- **Campaign buttons**: Campaign Status, Session report, Reputation, Jobs, Ship Upgrades (per ship), World Plugins, Missions (story arcs), campaign backup and restore (slots labelled with the session and time they were made)
- **Job generation**: Stations offer procedural contracts weighted by type and by the asking ship's tier
- **Encounter spawns**: Patrols spawn by zone (see Proximity Spawn System)
- **Director console** (if running): the session at a glance, the model's notes and session summaries, and every GM
  status screen full height (**Game status**); read-only (see the GM guide)

### For the Crew
- **Station docking**: Request work, buy upgrades, hear rumors
- **Jobs**: up to two contracts at a time per ship, listed on Relay (each with a "Time left" countdown under it)
- **Credits**: each ship's balance is a `Credits: N` line on Relay and Operations
- **Reputation tracking**: changes are logged to the ship's log; the full picture is on the GM Campaign Status screen
- **Persistent progress**: Credits and upgrades carry between sessions

---

## File Structure

| Path | What | Who edits |
|---|---|---|
| `ee/ragtag/` | Lua framework (installed to `scripts/ragtag/`) | Framework contributors |
| `ee/ragtag/core/` | Core pieces: ship records and upgrades, reputation, stations, the event bus | Framework contributors |
| `ee/ragtag/jobs/`, `missions/`, `world/` | Job types, story arcs, world plugins (patrols, defenders, salvage, traffic, rumors, Science DB) | Contributors |
| `ee/ragtag/director.lua` | The AI director's mailbox (listens to the event bus; observation only) | Framework contributors |
| `ee/ragtag/verse/drift.lua` | Base universe data | Rarely (see CONTRIBUTING.md) |
| `ee/ragtag/verse/extensions/` | Community universe additions | Anyone |
| `scenarios/sandbox/` | Sandbox campaign scenario | Contributors |
| `director/` | AI director (Python, stdlib only) | Contributors |
| `tests/` | In-game regression tests: `arcs/`, `jobs/`, `world/`, `core/` | Contributors |
| `tools/` | Validation, installation, testing tools | Contributors |
| `docs/` | Player guides, setting lore, GM references | Contributors |
| `.claude/skills/` | Claude Code skill with EE scripting knowledge | Maintainers |

**Separation of concerns**: Universe data (stations, regions, factions) is decoupled from scenarios. Scenarios reference universe places by name. `tools/check.py` validates that no universe change breaks existing scenarios.

---

## Testing

```bash
# Validate everything
python tools/check.py

# Full headless test (Linux)
tools/ci_headless.sh

# Smoke test: start a headless game with a throwaway save, test it, stop it (any platform)
python3 tools/smoke_test.py --launch <EmptyEpsilon dir>

# Smoke test against a server that is already running
python tools/smoke_test.py --ee http://localhost:8080

# In-game regression tests: story arcs, jobs, world plugins, core
# (starts its own headless EmptyEpsilon per test file, in parallel; a couple of minutes)
python3 tools/game_tests.py --ee <EmptyEpsilon dir>
python3 tools/game_tests.py --ee <EmptyEpsilon dir> world          # one folder
python3 tools/game_tests.py --ee <EmptyEpsilon dir> world/proximity -v
```

Against a running server (`--ee`) the smoke test modifies that server's campaign save, so don't
point it at your real campaign. `--launch` and the game tests use a throwaway save of their own.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `--probe`: EmptyEpsilon not reachable | Check `httpserver=8080` in `options.ini`, restart server, check firewall |
| Director says "scenario mailbox empty" | Start a scenario with Director setting set to On |
| GM screen says "AI director offline" | Director not running or can't reach server |
| Director connected but writes no notes | Check console for model errors, verify context length ≥8192 |
| Log shows "model asked for ... ignored" | Expected: the director only writes notes; anything else the model asks for goes nowhere |
| Model replies cut off or ignore rules | Increase context length or use larger model |
| LUA-Error in EmptyEpsilon | Check `EmptyEpsilon.log` for file/line number |

---

## Contributing

Universe extensions, new scenarios, and mission types are welcome.

**Start here:**
- [CONTRIBUTING.md](CONTRIBUTING.md) — Guidelines and conventions
- [docs/architecture.md](docs/architecture.md) — System design
- [CLAUDE.md](CLAUDE.md) — If using Claude Code

**Key principle**: Universe changes must not break existing scenarios (`check.py` enforces this).


---

## License

Copyright (C) 2026 Scott Hasse and contributors.

This program is free software; you can redistribute it and/or modify it under the terms of the GNU General Public
License as published by the Free Software Foundation; either version 2 of the License, or (at your option) any later
version (SPDX: `GPL-2.0-or-later`). It is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See [LICENSE](LICENSE) for
the full text of the GNU General Public License, version 2.

This covers everything in the repository: the Lua, the director, the tools, the documentation and the art (portraits,
maps, glyphs, radar icons, sound effects). Until 2026-12-19 the README said MIT; the gun platforms
(`ee/ragtag/world/shared/platforms.lua`, contributed by Kuri148 in PR #1) are included under GPL-2.0-or-later with
their agreement, as are the space whales (Kuri148, PR #2: the model and song generators, the whale's movement and
songs, the Whale Range lab).

EmptyEpsilon is a separate project, also GPL-2.0: https://daid.github.io/EmptyEpsilon/
