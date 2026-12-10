# Combat Arena (scenario 65)

A balancing range for multiplayer sessions: what is a fair fight for one, two or more crews with a given set
of upgrades? Open space, no universe, no jobs or arcs, nothing saved. The rules are in `ee/ragtag/experiments/arena/arena.lua`
(`ARENA`); its test is `tests/core/arena.lua`.

A lab: not in releases, and installed only when asked for: `python3 tools/install.py --ee <EmptyEpsilon dir> --labs`
(or `--only arena`). A plain install lists only The Drift and The Short Haul.

## Setting up
- Crews join from the **Create player ship** list ("Light Freighter: Raven" ...), in a line at the centre.
  A ship lost in a fight and made again under the same name keeps the upgrades the GM gave it.
- **Ship Upgrades...**: pick a ship, then grant or revoke any upgrade (the campaign's own menu; Ship Status
  shows its numbers).

## A round
1. **Enemies...**: the armed AI ship types the Drift uses (from `SCIDB.SHIPS_USED`). Pick one to add +1 / +5,
   take away -1 / -5, or None; its first button shows the type's hull, shields, speed, beams and strength
   next to your primary ship's. Up to 20 of a type.
2. **Distance - / +**: how far ahead they appear, 2U to 10U from the centre of the player ships, along the
   primary ship's heading. Rows of 8 across that line, 0.8U apart; further rows stand behind.
3. **Faction**: Corsairs, Shroud Raiders, Concord Hostile, Relic or Hollow (all hostile to the crews).
4. **Spawn enemies (frozen)**: they appear idle (no moving, no targeting, no firing). The report pops up
   with both sides' strength. Anything the crews shoot before the start is their head start.
5. **START COMBAT**: they hunt the nearest player ship. **Freeze enemies** pauses them; START carries on.
6. When every enemy (or every player ship) is gone, the report pops up: who won, the time, each crew's hull
   lost, shields and energy. **Report** shows it at any time.
7. **Restore player ships**: full hull, shields, energy, probes and missiles; every system repaired, cool,
   unhacked, at 100% power with no coolant. **Reset positions** puts the ships back at the centre, facing
   north. **Clear enemies** removes what is left.

## Trim: how hard the enemies fight
**Trim...** tunes the enemies without adding ships (hull, shields and beam arcs stay as the ship type has them).
Each lever multiplies the ship type's own value; above 1 is harder: **turn rate, acceleration, top speed, combat
boost, beam fire rate, beam damage, tube reload, missile agility, missile damage** (the missile levers are set on
each enemy missile as it launches: its homing turn rate and its blast). **Overall** multiplies them all except the
two damage levers (it already sets fire rate and reload). Steps of 0.05, from 0.5 to 1.6. Changes reach the enemies
in the arena at once and the next spawn.

**Style: lively** sets fire rate x1.5 with beam damage x0.65, and missile agility x1.6 with missile damage x0.65:
about the same damage a second in more, smaller hits, and missiles that are harder to shake but forgive one that
lands. Damage comes in steadily, so flying well (out of their arcs, away from the missiles) shows sooner.

**Reach** (as built / 80 / 85 / 90 / 95%): every enemy's beams are scaled so its longest reaches that share of the
crews' longest beam. Short-ranged ships get nearly the crews' reach, long-ranged ones lose a little; a crew that
keeps its distance, and can match their speed, hits them without being hit. Not affected by Overall or mercy.

**Mercy as hull drops** (Off / Gentle / Strong): as the worst-hit crew ship loses hull in a fight, the enemies ease
off (every lever but reach), from no easing at 10% of the hull lost to 15% (Gentle) or 30% (Strong) easier at 50%,
smoothly. It never tightens again within a fight. So a fight can open hard (Overall 1.2) and still leave room to
recover. The fight log records the trim (`trim_*`) and how far the mercy went (`trim_mercy_min`). R is reported
both as the ship types are built (`predicted_r_built`) and as they spawned with the trim (`predicted_r`). The
rules: `ee/ragtag/world/combat/trim.lua` (`TRIM`).

## Duel the pilot
**Duel the pilot...** spawns one Light Freighter flown by `PILOT` (`ee/ragtag/world/combat/pilot.lua`), a pilot written in
Lua that fights more like a crew than the engine's AI does. Choose its **Pilot** skill and its **Loadout** (the same
ones as the sim series), then **Spawn duelist (frozen)** and **START COMBAT** as usual: it is logged, reported,
trimmed and rated like any arena fight (`slot` "duel", `duel_skill`, `duel_loadout`).

What it does, every reaction time (Rookie 0.6 s, Veteran 0.3 s, Ace 0.12 s):
- **Range:** with the longer beams it sits just outside your reach and backs off on reverse impulse when you close
  (Veteran, Ace); otherwise, and always as a Rookie, it closes to 0.7 of its own reach and brawls.
- **Aim:** turns to keep you in its beams' arc, give or take an aim error (10 / 5 / 2 degrees); its beams fire
  by themselves.
- **Arcs** (Ace): strafes out of your beam arcs when you have it in them.
- **Missiles:** loads every tube and fires the one facing you, with the skill's discipline: a Rookie only inside
  2.5U, hesitating, 20 s apart at least; a Veteran inside 4U, 10 s apart; an Ace saves them for shots that are hard
  to dodge (inside 2U, or while you turn hard or use your combat thrusters) and fires one it has held 25 s anyway.
  Dodges yours sideways with the combat thrusters (25 / 55 / 85% of them).
- **Asteroids:** strafes away from one close by and will not back or drive into it.
It does not manage power, shields or repairs, and runs only as fast as the ship's own engines and thrusters.
The R reported for a duel counts the pilot: its damage a second times `MATCH.PILOT_FACTOR` (Rookie 0.8, Veteran
2.0, Ace 4.0: first guesses from one solo crew's duels, rated 2 / 3 / 4), logged as `pilot_factor`. A piloted
sim stand-in counts the same way, as the crews' skill rating.

## Sim series: unattended fights
**Sim series...** runs fights with nobody at the controls: an AI-flown Light Freighter (the stand-in) against
each matchup in turn, a few times over (**Repeats**), at the arena's distance, faction and trim, 120U south of the
player ships (which take no part). **Loadout**: Decent (the sandbox Magpie's upgrades on 2026-11-30: armor II,
heavy beams, beam coils II, engine tune, combat thrusters, reactor, missile racks), Stock, or Strong (decent plus
Shield II, Turn II, Accel II and a bow tube). **Flown by**: the engine's AI, or `PILOT` at
any skill (see Duel the pilot). **Run**: each ship type alone (ships that move: no gun platforms), the roster, or a spread of eight
groups from R 0.5 to 2.6 against the stand-in. Each fight ends when one side is gone or after 4 minutes
("timeout"); while a series runs the arena screen shows only its progress and **STOP**. At the end the GM gets a
summary (won, average time, hull lost and R for each matchup); every fight is in the fight log with source `sim`:
`python3 tools/fight_stats.py scriptstorage.json --sim`. Fights run in real time, one after another: a series
of 20 types x 3 is two to three hours, so leave it running.

What it measures: the engine's AI closes to about 0.7 of its beam range and brawls. It does not kite, manage
power or repair, so a stand-in with long beams fares far worse than a crew would (the first trial: decent loadout
against an Adder MK5 and a Phobos T3, R 4.1, lost both). Read it as which enemies and groups are stronger
than which, and whether R ranks them in the right order, not as how a crew would do.
The rules: `ee/ragtag/experiments/arena/sim.lua` (`SIM`).

## Three opponents
**Offer three opponents** builds every group of one to four ships from the arena's types and picks one near
each target: **Easy** (R about 2.0), **Good match** (1.3) and **Hard** (0.9). R is a race: the time the enemies
need to destroy the crews divided by the time the crews need to destroy them (`MATCH`, `ee/ragtag/world/combat/match.lua`:
effective hit points are hull + 1.2 x shields; damage a second is beams plus missiles; an enemy the crews
out-reach with their beams lands fewer of its beam shots, 0.6, or 0.85 when it is much faster). **Take** one to make it
the roster, then spawn as usual. Every spawn's R is reported and logged, whether it came from an offer or not.

## The fight log (for balancing)
Every fight, from START to its end (or Clear enemies, logged as "stopped"), writes one row per player ship to the
**fight log**: JSON in EmptyEpsilon's `scriptstorage.json` under the key `ragtag.fightlog`. On Windows that file
is in the EmptyEpsilon folder (next to EmptyEpsilon.exe); on macOS and Linux it is
`~/.emptyepsilon/scriptstorage.json`. It survives restarts; nothing needs stdout.
- **Crews...**: give each ship a crew number, 1 to 10, before fighting (the button says how many are
  unassigned). Rows carry it, so each group's data stays separate. Numbers are remembered by ship name.
- After each fight, Relay (and Operations / single pilot) gets five buttons: **Fight 1 Far too easy, 2 Easy,
  3 Good fight, 4 Hard, 5 Far too hard**. That rating is what the stats are measured against. **Rate last fight...** lets the GM rate too.
- A row: hull lost (and %), cumulative shield damage, cumulative system damage (damage repaired mid-fight still
  counts), fight time and time since first damage, lowest hull and shield %, seconds with a shield down, top heat
  and seconds over 90% heat, lowest energy %, missiles fired, damage dealt, kills, the enemies and their strength,
  the predicted R and the offer slot, the outcome and the rating.
- **Mobility** (each row): both sides' speed, turn rate, acceleration, combat boost and strafe, beam coverage (share
  of the circle) and reach, and their ratios; and from the fight: the share of it the crew spent inside an enemy's
  beam arc and range (`exposed_pct`) and with an enemy inside its own (`firing_pct`; `aim_edge` is the difference),
  the average distance to the nearest enemy, seconds of combat boost or strafe, missiles fired at the crew and how
  many hit (`dodge_pct`), the crew's missiles and how many landed, and the damage that landed per second each side
  could fire, beside what the model expects. Missile hits are judged approximately: a missile that vanishes within
  1.2U of its target in a half-second where the target took damage.
- **Fight log...** shows the counts by crew and the last few rows, or deletes the log (crew numbers kept).
- Read it: `python3 tools/fight_stats.py scriptstorage.json [more.json ...] [--crew N] [--csv fights.csv]
  [--correlate]`. Files from several machines merge without double counting. `--correlate` ranks every stat by
  how closely it follows the crews' rating; about 30 rated fights give a first reading.

Strength is `RT.shipStrength`: hull + shields, plus 30 x damage a second (beams, and missiles spread over
30 s). A rough guide for comparing sides, not a prediction.
