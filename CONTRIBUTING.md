# Contributing

There are three ways to contribute, and they're deliberately independent:

| You want to… | Touch | Don't touch |
|---|---|---|
| **Add to the universe** (stations, regions, hazards, pirate zones, salvage, rumours) | a new file in `ee/ragtag/verse/extensions/` | scenarios, `drift.lua` |
| **Write a scenario or campaign** | a folder in `scenarios/` | the universe |
| **Add a story arc, job type or world plugin** to The Drift | a file in `ee/ragtag/missions/`, `jobs/` or `world/`, its test in `tests/` | core and the universe (register what you need: below) |
| **Improve the framework or director** | `ee/ragtag/*.lua`, `director/`, `tools/` | — (but keep the contracts below) |

Using Claude Code? The repo's `CLAUDE.md` and the project skill in `.claude/skills/` give it the
context; ask it things like "add a universe extension with a smugglers' moon near Cinder" or
"add a new mission type to the sandbox campaign".

## Setup
- EmptyEpsilon EE-2026.09.22PR or newer (only tested on that pre-release).
- Python 3.11+, and Lua 5.4 for the tools (`apt install lua5.4`, `brew install lua`, `scoop install lua`).
- `python tools/install.py --ee <your EmptyEpsilon folder> --link` installs everything as symlinks, so edits show up after restarting the scenario.

## Adding to the universe
1. Copy `docs/examples/extension_example.lua` into `ee/ragtag/verse/extensions/<your_name>.lua`.
2. Give it a unique `id`; add what you like. Field formats match `ee/ragtag/verse/drift.lua`.
3. `python tools/check.py --fix` validates it and regenerates the GM map, the extension index and the director's world description.
4. Fly it: install, start any scenario, and look around (`docs/verse_map.svg` shows where your additions landed).

Extensions **only add**. If you think the base map itself should change (moving or renaming a place),
open an issue first: scenarios depend on those names, and `check.py` will list each one you'd break.
Keep new stations and asteroid fields at least 4u apart, and dangerous garrisons off the trade routes
unless ambushing freighters is the point.

## Writing a scenario
1. Make `scenarios/<campaign>/` (a one-shot can be a campaign of one).
2. Start from `scenarios/_template/scenario_99_template.lua`; rename to `scenario_NN_<name>.lua` with a free number (below).
3. Call `RT.useCampaign("<campaign>")`, `VERSE.build{session = N}`, and list every universe place you use in
   `VERSE.requirePlaces{...}`. Place your own objects with `VERSE.at("Place", dx, dy)`, never fixed coordinates
   for universe places, and don't recreate stations the universe has.
4. Optional: `scenarios/<campaign>/bible.md` gives the AI director your story (cast, secrets, tone). The universe
   description is added automatically.
5. Beats are scripted (`RT.defineBeat` / `RT.fireBeat`); the AI director only observes. The scenario must play
   the same with Director=Off.
6. `python tools/check.py`, then play it or run `tools/ci_headless.sh` with `SCENARIO=scenario_NN_<name>.lua`.

### Scenario numbers
Stock EmptyEpsilon uses 00–62, 74, 79, 81, 88 and 99. Reserved here:

| Numbers | For |
|---|---|
| 90–94 | Reserved for future campaign |
| 63–69, 71–73 | Community one-shots |
| 75–78, 80, 82–87 | Community campaigns (claim a block in your PR) |
| 89, 95–98 | Spare |

Taken: 65 (the Combat Arena), 66 (the Maw Lab), 67 (Whale Range), 80 (The Drift), 81 (The Short Haul: shares 81 with stock EE's PvP scenario on
purpose, listed in `STOCK_NUMBER_OK` in `check.py`; a new scenario should still avoid stock numbers). The parked
labs in `scenarios/_battlelab/` hold 63, 64 and 89.

## Adding a story arc, job type or world plugin
- A story arc: `.claude/skills/sandbox-missions/SKILL.md` (the steps) and its `references/missions_api.md`. Every arc
  has a test (`tests/arcs/<arc>.lua`) and a GM guide (`docs/GM_<ARC>_MISSION.md`); a new arc or a changed gate also
  updates `docs/MISSION_FLOW.md`.
- A job type or world plugin: `.claude/skills/empty-epsilon-scenarios/references/jobs_api.md` / `world_api.md`, with
  a test in `tests/jobs/` or `tests/world/`.
- Story content is registered, not added to the layers below: a faction with `VERSE.addFaction`, a gift upgrade with
  `RT.registerUpgrade`, a person or secret in the Science database in `missions/_people.lua` / `_lore.lua`, an arc's
  aftermath news as `M.news`. Use other modules' public calls, never their `_private` tables (`check.py` enforces it
  for arcs). The table is in `docs/architecture.md`.
- `python tools/check.py` and `python3 tools/game_tests.py --ee <EmptyEpsilon dir>` before the PR.

## Framework and director changes
- Director actions live in two places that must match: `DIR.ACTIONS` in `ee/ragtag/director/actions/*.lua` (the
  safety boundary: validate and clamp everything) and `director/actions.py` (what the model is told). The director
  is observation-only: only `gm_note` and `noop` are open to the model; every other action is GM-only on both
  sides (`check.py` enforces the match and the guard). Add a smoke-test case.
- Game code never names `DIR`: report what happened with `RT.emit(type, data, priority)`.
- Credits, standing and upgrades are per ship. Outside story arcs, pass the ship to `RT.addCredits`,
  `RT.addReputation` and `RT.grantUpgrade` (`check.py` enforces it).
- Keep the entity of anything you spawn; don't find it again by callsign.
- Python stays standard-library only, so lab PCs need nothing but Python.
- Read `.claude/skills/empty-epsilon-scenarios/references/api_notes.md` before writing EE Lua; most bugs
  this project hit are listed there.

## Pull requests
CI runs `tools/check.py`, starts the director against a mock game, and builds EmptyEpsilon to run a headless
smoke test and the in-game regression tests (`tools/game_tests.py`). Say in your PR what you tested by hand and
what you didn't.

## License
The repository is GPL-2.0-or-later ([LICENSE](LICENSE), README "License"). By opening a pull request you agree that
your contribution is licensed the same way. Only contribute what you wrote yourself or may license under GPL-2.0 or
later: code or art taken from EmptyEpsilon (GPL-2.0) is fine with its origin noted; code under a GPL-compatible
license (MIT, BSD) keeps its notice.
