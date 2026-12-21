# The List — GM guide

A small side mission of The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from players.
Module: `ee/ragtag/missions/list.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

Marit Sauvola runs Lastchance Outpost, the last station before the Maw. Twenty years ago she was sixteen, on the
last shuttle out of the Pale Sun; her parents, Ilse and Tomas, stayed aboard the colony tender **Kittiwake**
(registry **PSC-0417**) to get the last families out. She thinks they are still out there. Every Hollow ship still
carries its Pale Sun colony registry, and she pays crews for full scans of them, matching them one by one. The crew
works her list until they find the Kittiwake on the far side of the Maw.

Where it sits in the campaign:

- **The finale waits for it.** The Maw starts only after at least one set of scans has been reported to Sauvola
  (`list_paid`); after that it is optional (if the GM disables the List, the Maw doesn't wait). Finished, it adds
  depth to the finale.
- **It introduces Marit Sauvola** (a People profile), who thanks the crew after the Maw (the Maw arc reads
  `list_arc_done`).
- **It teaches that the Hollow were people** before the finale says so outright: ships with registries, and Sauvola's
  line for each one ("That one was a grain hauler. Forty families.").
- **It rehearses the Maw's scans**: the finale asks for deep scans of three sleepers.

## Triggers

- The Boneyard arc finished (`boneyard_arc_done`). Starts on its own.
- Three rumors at Independent ports, at the **lead** tier (priority 4: drawn with the others under the same
  cooldown, but the heaviest tier, weight 21: about 72% of asks against the background alone, less while
  seeds or news are loaded), e.g. "Lastchance's stationmaster is
  paying for scans of Hollow ships. Don't ask her why." Hearing one sets the objective "Lastchance: Sauvola". A hook
  being told at that port (another arc's lead) still crowds them out.
- Docked at Lastchance, the List is offered whether or not a rumor was heard.

## Phases

```
hook ─► listing ─► done (found | thanked)
```

### Hook

Docked at Lastchance: **[SPECIAL] The stationmaster's list**. Two pages, and she is asking, not offering: she
introduces herself ("You came. Thank you. Marit Sauvola."), the Kittiwake and PSC-0417 ("I think they're still out
there. I have to think that."), then the terms: "100 credits for every Maw ship you fully scan that isn't on my list
yet. It's everything I've put by: 400 credits. That's all there is, but it's yours. Please. Bring me the registries."
**We'll do it.** → listing (the profile and the "Sauvola's list" Mission Briefing are added). **Not right now.** →
stays in the hook ("If you change your mind, I'll be here. I'm always here.").

### Listing

A job in hand (objective "Scan Hollow ships"). Every Hollow ship the Magpie **fully scans** (Science) is checked once a
second; the ship log says what happened:
- a Maw registry not on her list: "Registry PSC-0213 recorded for Sauvola's list (1 of 4)." Up to **4** (400 cr) a
  job; past that, "Sauvola can't pay for more than 4 this time: report at Lastchance." (objective "Report to Sauvola");
- one she already has: "already on Sauvola's list." (pays nothing);
- **PSC-0417**: "The Kittiwake. That's Sauvola's ship." (always recorded, objective "Tell Sauvola").

Docked at Lastchance: **[SPECIAL] Report to Sauvola**: 100 cr each, a line for each ship, "N credits. It's all I
have." The job closes; she has to earn the money again: the next job opens **15 to 30 minutes** later (the ship log:
"Sauvola has the money for another look at the Maw.") or at the next session, as **[SPECIAL] Sauvola's list** →
**We'll do it.**

The Maw is finite, so the list can't be farmed (`ee/ragtag/world/shared/hollow.lua`): the verse's 9 Maw garrison ships, a pool of
24 registries the Maw's patrols draw from (when all 24 are flying, the Maw sends no more), and the Kittiwake. During
the Maw arc, its own 40-ship field registries count too.

### Done

The report with PSC-0417 in it: **There's one more.** → Sauvola reads it three times: "Then they're out there.
Whatever they are now, they're out there... Can you bring them back?" `list_arc_done = "found"`. The jobs end.
(The Maw arc thanks the crew after the wake.)

**The Pale Sun woke while the List was still open** (a job in hand or not, the Kittiwake reported or not): the
objective becomes "Lastchance: Sauvola", the report replies go, and at the next docking at Lastchance Sauvola hails
the crew herself. Her parents are home ("The Kittiwake docked an hour ago. My mother walked off it on her own
feet... Thank you, all of you, for everything you did to bring them home."), or, if the Kittiwake was destroyed in the
run (`maw_kittiwake_lost`), "PSC-0417 isn't there... Thank you. For looking." Either way she pays for the job in hand
(50 cr each registry recorded on it, the Kittiwake too: "And I owe you for the registries you brought in. N credits.
Don't argue."). `list_arc_done = "thanked"`. The hail is tried for 30 s (comms busy) before it goes to the ship log.

The Kittiwake is a single Hollow ship at about (170, 136) U, deep on the Maw's far side from Lastchance. It can be
destroyed; the verse puts it back each session.

## GM console

**Missions… → The List**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Hook` | The rumor; nothing met |
| `→ Listing` | Met Sauvola, a job in hand (empty) |
| `→ Done: Found` | The Kittiwake reported |
| `→ Done: Thanked` | Ended after the wake: thanked at Lastchance |

Helpers, shown only in their phase:
- **Ship → Lastchance** (hook, listing), **Ship → Kittiwake** (listing).
- **Record Kittiwake** (listing): records PSC-0417 in the job (starting one if needed).
- **Reopen the list** (listing): she has the money again now.

A jump clears the arc's flags, her list included. Credits paid are not taken back.

## Exports

| Flag | Values |
|---|---|
| `list_arc_done` | `"found"` (the Maw arc: Sauvola's thanks after the wake), `"thanked"` (the List thanked the crew itself after the wake) |
| `list_paid` | registries she has paid for (the Maw arc starts only once it is not empty) |

Rewards: 100 cr a new registry, up to 400 cr a job (the Kittiwake on top). Science DB: People → Marit Sauvola;
Mission Briefings → Sauvola's list. Achievement: **Next of Kin** (hidden).

## Design notes

- Flags: `list_met` (first job taken), `list_job` (the job in hand: registries recorded, comma-separated; `""` taken,
  none yet; unset: no job; kept across sessions), `list_paid` (every registry she has paid for, comma-separated),
  `list_arc_done`, `list_met_sauvola` (profile).
- State: `st.open` (an offer open), `st.reopen_at`, `st.told` (registries already logged this job).
- Tuning: `M.PAY_EACH` 100, `M.BUDGET` 400, `M.REOPEN_MIN`/`M.REOPEN_MAX` 900/1800 s, `M.SCAN_R` 30U (scanned ships
  looked for round the Magpie).
- Registries are callsigns (`PSC-0213`), from `HOLLOW` (`ee/ragtag/world/shared/hollow.lua`); a ship's full scan description
  names it. Scans are recorded when they happen, so a ship destroyed before the crew gets home still counts.
- Rumor category `LIST_HOOK` (three texts, `M.HOOK_TEXTS`, priority 4, the lead tier, the hook phase only: a
  priority-5 hook would replace every other rumor until acted on, too much for a side mission). It was one seed
  (priority 3, about 1 ask in 80) until the Maw started waiting on a List report (2026-12-02). Rumors are drawn
  by tier weight since 2026-12-02 (`RUMORS.TIER_WEIGHTS`).
- Ships the Lullaby has woken are not recorded (they are scanned for everyone), except the Kittiwake.
- History: designed 2026-12-01 (`scenarios/sandbox/plan.md`, "The List"), replacing an earlier, longer Sauvola thread.
  2026-12-14: ships scanned at the same moment are recorded nearest first, so the budget runs out on the farthest
  (before, in the engine's entity order, which the Twelve Fragments' spawns shuffled and the test caught).
  Playtest 2026-12-02: with a List job open through the finale, Sauvola only read the list at the report (the thanks
  hidden behind "There's one more", and nothing at all without a job in hand). Now the wake ends the List: she hails
  at the next docking, thanks the crew (or grieves) and pays for the job in hand (`list_arc_done = "thanked"`).
  Playtest 2026-12-20: the crew passed the List by at first. Pay 50 → 100 a ship (the budget 200 → 400, still four
  ships a job), and Sauvola pleads (her hook, the repeat offer, the decline and the rumor that points to her).

### Testing

`tools/game_tests.py --ee <EE dir> arcs/list` (`tests/arcs/list.lua`): the gate, the hook, both pages, the budget,
only new ships, a stranger's registry, the report and reopen, a job kept across sessions, the Kittiwake ending,
every GM state and "→ Inactive". Not covered: flying to the Maw and scanning by hand (scan states are set
directly). The registries themselves: `tests/core/hollow.lua`.
