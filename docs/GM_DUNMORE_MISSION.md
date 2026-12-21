# The Raider Captain — GM guide

The last of the Shroud bounties in The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from
players. Module: `ee/ragtag/missions/dunmore.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

Last winter the Shroud Raiders burned Saint Brennan's relief convoy in the Shroud: eleven dead, and the food for three
settlements. Their captain is Cass Dunmore, who flies the Gallows Bird with its hull painted with the names of ships it
has taken. The Mission, which has never issued a warrant before, issues one now. Once he is taken, Blackwater offers
more to have him: the Shroud Raiders never answered to the Corsairs.

Where it sits in the campaign:

- **It is the last Shroud bounty**, after [The Claim Jumper](GM_CLAIMJUMPER_MISSION.md). Petra Corran named Dunmore in
  [The Lamplighter](GM_LAMPLIGHTER_MISSION.md); the warrant says how the Mission knows, by that arc's outcome.
- **Justice or Blackwater**: Independent standing, or Corsair standing and more money.
- Achievement **The Shroud's Bounty Hunter** for closing all four.

## Triggers

- **The Claim Jumper over**, any outcome (`claimjumper_arc_done`), then **2 board jobs** by the primary ship.
- It starts on its own in the hook: three seed rumors at Independent ports; the notice rumor sets "Warrant at Brennan's".

## Phases

```
hook ─► hunt ─► deliver ─► done (justice | blackwater | lost)
```

### Hook

Docked at **Saint Brennan's Mission**, **[SPECIAL] Warrant: Cass Dunmore** (Sister Aud): the warrant (3,000 cr,
alive), with how they know his name (Corran's trial / the Lamplight's log / the schedule the haulers traced / every
crew that came out alive), then **Where is he?** (the heart of the Shroud; break the Gallows Bird and he strikes).
**We'll take it.** → hunt.

### Hunt

- The **Gallows Bird** (Shroud Raiders) and its wing, **Carrion**, **Gibbet** and **Tar Bucket** (two Adders and a
  Hornet), hold the heart of the Shroud near one of three spots round (68, -8). **Ambient Shroud raider patrols are
  suspended** for the hunt.
- **Found** within **8U** or by a full scan: the flagship and wing attack. Objective "Beat Gallows Bird".
- The Gallows Bird **cannot be destroyed**. At **35% hull** Dunmore **strikes his colours**: it stops, turns nobody's
  enemy, and his wing runs. Objective "Dock: Gallows Bird". **Dock** to take him → deliver.

### Deliver

- Objective "Deliver Dunmore". Shroud patrols resume. A few seconds in, **Blackwater's offer** (a hail; "Blackwater's
  offer" in Mission Briefings), and its cutter **Black Tithe** appears at **(72, 68)**, east of the Gauntlet's end.
  It is "Corsair Friendly": dockable whatever the crew's standing.
- Docked at **Saint Brennan's**: **Hand Dunmore to the Mission** → "Are you sure?" → **Yes, hand him over.** →
  **justice**: 3,000 cr, Independent +150.
- **Dock with the Black Tithe**, then hail it (the log says so). **Hand Dunmore across** → **Yes, hand him across.** → **blackwater**:
  3,500 cr, Corsairs +200, Independent -100. (Docking alone decides nothing; **No, go back** backs out of either:
  playtest, 2026-12-20.)
- The Magpie lost → **lost**.

### Done

The Gallows Bird, the wing and the cutter are removed a minute later. News follows the outcome.

## GM console

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start again |
| `→ Hook` / `→ Hunt` / `→ Deliver` | The phase (Deliver: Dunmore aboard) |
| `→ Done: Justice` / `Blackwater` / `Lost` | End the arc |

Helpers: **Satisfy done jobs** (waiting), **Ship → Brennan's** (hook, deliver), **Ship → Gallows** (hunt),
**Ship → Black Tithe** (deliver), **Strike his colours** (hunt), **Kill the wing** (hunt, deliver).

## Exports

| Flag | Values |
|---|---|
| `dunmore_arc_done` | `"justice"` / `"blackwater"` / `"lost"` |

Rewards once (`dunmore_rewarded`). Achievements **The Eleven** (justice), **The Shroud's Bounty Hunter** (all four
bounties closed). Science DB: "Warrant: Cass Dunmore" and "Blackwater's offer" (Mission Briefings).

## Design notes

- State: `flag` (the Gallows Bird), `wing`, `hide_x/y`, `found`, `struck`, `cutter`.
- Flags: `dunmore_jobs_base` (kept by resets), `_briefed`, `_found`, `_captured`, `_offered`, `_rewarded`, `_arc_done`.
- The Gallows Bird is a Phobos T3 with hull 450 and shields 200 (`HULL`, `SHIELDS`, `STRIKE_AT`). The fight is the
  series' set piece: the first playtest will say whether a crew at this point can take it; tune the hull or the wing
  (`WING`).
- `PROX.suspendZone("the Shroud")` for the hunt, resumed on leaving it, on reset and at the end.
- Named Dunmore, not "Rook" (the plan's name): a traffic captain is already Rook Farren.
- Rumor category `DUNMORE_SEED`.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/dunmore` (`tests/arcs/dunmore.lua`). Not covered: a real fight (hull is set),
a real dock (forced).
