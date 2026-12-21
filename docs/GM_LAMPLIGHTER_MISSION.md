# The Lamplighter — GM guide

The second of the Shroud bounties in The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from
players. Module: `ee/ragtag/missions/lamplighter.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

Freighters on the Halcyon run keep straying into Shroud Raider ambushes. Somebody has been moving the navigation buoys
and spoofing their beacons, and the raiders pay her for it: Petra Corran. Halcyon Rest, whose mess-hall wall of names
has three new entries, posts a bounty. Corran hides among the buoys she tampers with, her ship running a buoy's beacon.

Where it sits in the campaign:

- **It is the second Shroud bounty.** The series: [The Bounty](GM_BOUNTY_MISSION.md) (Dustmote), The Lamplighter
  (Halcyon Rest), [The Claim Jumper](GM_CLAIMJUMPER_MISSION.md) (Breaker's Claim), [The Raider
  Captain](GM_DUNMORE_MISSION.md) (Saint Brennan's). Each opens once the one before is over.
- **It names the raiders' captain**, Cass Dunmore of the Gallows Bird: the last bounty. How Saint Brennan's knows his
  name there follows this one's outcome (`lamplighter_arc_done`).

## Triggers

- **The Bounty over**, any outcome (`bounty_arc_done`), then **2 board jobs** by the primary ship.
- It starts on its own in the hook: three seed rumors at Independent ports; the notice rumor sets the objective
  "Bounty at Halcyon".

## Phases

```
hook ─► hunt ─► deliver ─► done (bounty | released | dead | lost)
```

### Hook

Docked at **Halcyon Rest**, **[SPECIAL] Bounty: Petra Corran**: the notice (2,000 cr alive, 1,000 dead), then
**Where is she?** (among the buoys, hiding as one; tampered buoys pay 50 each; she drops mines; engines and rear shield
together, then dock). **We'll take it.** → hunt; **Not right now.** stays in the hook.

### Hunt

- Ten **Nav Buoy** contacts in the Shroud west of its heart, around (54, -12). One is the **Lamplight**, wearing a
  buoy's name and blip and not hostile. Four of the nine real buoys are tampered with.
- **A full scan of a tampered buoy** resets it: Halcyon pays **50 cr** at once (the log says which).
- **The Lamplight unmasked**: a full scan of it, or coming within **2U**. It takes its own name, turns Fugitive,
  hails, runs across the Shroud and drops a **mine 1.2U behind it every 15 s** (six at most). Objective "Disable
  Lamplight".
- **Disabled** when its impulse and rear shield are down together (90% hacked on Relay, or under 10% health): it
  stops, nobody's enemy. **Dock** with it to take Corran → deliver (alive).
- **Destroyed** (it can be): → deliver (dead), with its beacon log as proof.

### Deliver

- **Alive**: objective "Deliver Corran". A few seconds in, Corran's offer (a hail; "Petra Corran's side" in Mission
  Briefings): she names **Cass Dunmore** and offers his ambush schedule.
  - Docked at **Halcyon Rest**: **Hand Corran to Halcyon** → **Yes, hand her over.** → **bounty**: 2,000 cr, Independent +100.
  - Docked at **Dustmote Salvage**: **Let Corran off here** → **Yes, let her go.** → **released**: 800 cr from the haulers, Independent +150.
  - Each asks "Are you sure?" first; **No, go back** backs out (playtest, 2026-12-20).
- **Dead**: objective "Proof to Halcyon". Docked at Halcyon: **Hand over the Lamplight's log** → **dead**: 1,000 cr,
  Independent +50. No release.
- The Magpie lost with Corran aboard → **lost**.

### Done

The Lamplight and any mines are removed two minutes later. News follows the outcome.

## GM console

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start again |
| `→ Hook` / `→ Hunt` / `→ Deliver` | The phase (Deliver: Corran alive aboard) |
| `→ Done: Bounty` / `Released` / `Dead` / `Lost` | End the arc |

Helpers: **Satisfy done jobs** (waiting: the two board jobs counted as done), **Ship → Halcyon** (hook, deliver),
**Ship → Lamplight** (hunt), **Ship → Dustmote** (deliver), **Unmask Lamplight** and **Disable Lamplight** (hunt).

## Exports

| Flag | Values |
|---|---|
| `lamplighter_arc_done` | `"bounty"` / `"released"` / `"dead"` / `"lost"`; read by The Claim Jumper (its gate) and The Raider Captain (how the Mission knows Dunmore's name) |

Rewards once (`lamplighter_rewarded`), plus 50 cr per tampered buoy. Achievement **Lights Out** (bounty). Science DB:
"Bounty: Petra Corran" and "Petra Corran's side" (Mission Briefings).

## Design notes

- State: `ship`, `buoys`, `spoofed` (buoy → not yet reset), `disguise` (the buoy number it wears), `found`,
  `disabled`, `dead`, `mines`, `trace` (its own radar trace while it wears a buoy's).
- Flags: `lamplighter_jobs_base` (kept by resets: the gate's job count start), `_briefed`, `_found`, `_fixed` (buoys
  reset), `_captured` ("alive" | "dead"), `_offered`, `_rewarded`, `_arc_done`.
- The buoys are Artifacts with no physics; the Lamplight is a Phobos T3 (hull 250, shields 120, impulse 60) whose
  `radar_trace` is swapped for the buoys' (a plain blip, `color_by_faction` off) until unmasked.
- Mines were first dropped on her own position, where her own ship set them off: now 1.2U behind (`MINE_BEHIND`).
- Rumor category `LAMPLIGHTER_SEED`. Tuning at the top of the file.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/lamplighter` (`tests/arcs/lamplighter.lua`). Not covered: a real fight
(systems are set), the scan minigame (scans are set), a real dock (forced).
