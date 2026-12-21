# The Claim Jumper — GM guide

The third of the Shroud bounties in The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from
players. Module: `ee/ragtag/missions/claimjumper.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

Juno Marsh killed the four-person crew of the ore hauler Honest Day on their own seam and took the hauler, ore and all.
Foreman Ines Calloway of Breaker's Claim wants Marsh alive and the Honest Day home intact: the ore is all the dead
crew's families have left. Marsh hides the hauler dark among mined rocks; her partners want the ore.

Where it sits in the campaign:

- **It is the third Shroud bounty**, after [The Lamplighter](GM_LAMPLIGHTER_MISSION.md) and before [The Raider
  Captain](GM_DUNMORE_MISSION.md).
- **It never runs alongside [The Holdout](GM_HOLDOUT_MISSION.md)**, the other Breaker's Claim mission: neither starts
  while the other is active, hook included.
- Selling Marsh to Blackwater wins Corsair standing and costs Independent standing.

## Triggers

- **The Lamplighter over**, any outcome (`lamplighter_arc_done`), then **2 board jobs** by the primary ship.
- **The Holdout not running.**
- It starts on its own in the hook: three seed rumors at Independent ports; the notice rumor sets "Bounty at Breaker's".

## Phases

```
hook ─► hunt ─► tow ─► done (delivered | sold | lost)
```

### Hook

Docked at **Breaker's Claim**, **[SPECIAL] Bounty: Juno Marsh**: the notice (2,500 cr for Marsh alive and the
hauler home), then **Where's the hauler?** (dark in the rocks east of the Gauntlet, near the sector named; mined; look
for the gap; engines and rear shield; then tow it home). **We'll take it.** → hunt.

### Hunt

- The **Honest Day** sits still in the lone rocks east of the Gauntlet (one of three spots round (125, 78), each 10U
  or more from the Twelve Fragments' rock_east spot), shields held at zero and a faint radar signature until found.
- A **ring of mines 3U out** with a gap of two places (ten mines).
- **Found** within **4U** or by a full scan: its shields come up, Marsh hails. Objective "Disable Honest Day".
- It **cannot be destroyed**. **Disabled** when impulse and rear shield are down together (90% hacked or under 10%
  health). **Dock** to take Marsh → tow.

### Tow

- Objective "Pick up Honest Day". Engineering's **tow beam** (TOW: within 2U; 15U a minute at most, warp 1 at half
  power). The first time it goes on, **her two partners** come for the ore 10U out (TOW.intercept), attacking at once.
- A few seconds in, **Marsh's offer** (a hail; "Juno Marsh's offer" in Mission Briefings), and Blackwater's cutter
  **Black Ferry** appears, waiting at **(72, 68)**, east of the Gauntlet's end. It is "Corsair Friendly": dockable
  whatever the crew's Corsair standing.
- The hauler within **5U of Breaker's Claim** → **delivered**: Calloway hails, 2,500 cr, Independent +100.
- **Dock with the Black Ferry**, then hail it (the log says so). **Hand Marsh across** → "Are you sure?" → **Yes, hand her across.** →
  **sold**: the hauler is cut loose for her partners, 1,800 cr, Corsairs +100, Independent -150. (Docking alone
  decides nothing, and **No, go back** backs out: playtest, 2026-12-20, the decisions that end an arc are confirmed.)
- The Magpie lost → **lost**.
- Next session: the hauler is back where Marsh hid it (disabled), the mines with it; the cutter waits again if the
  offer was made.

### Done

The hauler, mines, cutter and partners are removed a minute later. News follows the outcome.

## GM console

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start again |
| `→ Hook` / `→ Hunt` / `→ Tow` | The phase (Tow: Marsh aboard, the hauler disabled) |
| `→ Done: Delivered` / `Sold` / `Lost` | End the arc |

Helpers: **Satisfy done jobs** (waiting), **Ship → Breaker's** (hook, tow), **Ship → Honest Day** (hunt, tow), **Ship
→ Black Ferry** (tow), **Disable Honest Day** (hunt), **Clear the mines** (hunt, tow), **Attach the beam** (tow).

## Exports

| Flag | Values |
|---|---|
| `claimjumper_arc_done` | `"delivered"` / `"sold"` / `"lost"`; The Raider Captain's gate |

Rewards once (`claimjumper_rewarded`). Achievement **An Honest Day's Work** (delivered). Science DB: "Bounty: Juno
Marsh" and "Juno Marsh's offer" (Mission Briefings).

## Design notes

- State: `hauler`, `mines`, `hide_x/y`, `found`, `disabled`, `towing`, `raided`, `raiders`, `cutter`.
- Flags: `claimjumper_jobs_base` (kept by resets), `_briefed`, `_found`, `_captured`, `_offered`, `_rewarded`,
  `_arc_done`.
- The hauler is an Equipment Freighter 3 (hull 300, shields 60). Its shields recharge by themselves, so the hunt
  holds them at zero until it is found.
- The Holdout lock: `M.holdoutRunning()` in this arc's `requires`, and `MISSIONS.statusOf("claimjumper")` in The
  Holdout's.
- The handover was first a dock at Blackwater, which only the Corsair arc makes friendly: now a cutter
  (`ARC.meetingShip`).
- Rumor category `CLAIMJUMPER_SEED`.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/claimjumper` (`tests/arcs/claimjumper.lua`), including the Holdout lock both
ways. Not covered: a real fight, flying the gap in the mines, the tow flown by hand.
