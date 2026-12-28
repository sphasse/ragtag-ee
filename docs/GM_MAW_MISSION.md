# The Maw — GM guide

The finale of The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from players. Module:
`ee/ragtag/missions/maw.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

The Hob Works have built Lullaby, the Phase II reversal transmitter. The crew picks it up at Hob's Landing and tows it
into the Maw, past Hollow that hunt by electromagnetic energy, to the Maw's release zone. Docked, they start the
broadcast; every Hollow converges on Lullaby, and the crew stays close while it spreads: everything it reaches falls asleep. They deep scan three sleepers so Lullaby can tune the wake, dock
again, and wake them: the Hollow wake up as the Pale Sun colonists they were. It is problem solving, not a fight:
every Hollow the crew kills is someone who does not wake up.

Where it sits in the campaign:

- **It is the finale** of the cure thread: the Boneyard's archive and survivors, the Hob Works' design and heist.
- **It needs the Hob Works funded** (`hob_arc_done = "funded"`).
- **It pays off the List**: if the crew found the Kittiwake for Marit Sauvola (`list_arc_done = "found"`), she thanks
  them after the wake, or grieves if they destroyed it.
- **It changes the Maw for good**: no more Hollow patrols; the garrisons wake as the Pale Sun; the Maw station turns
  Independent.
- **The Ledger's transmission is not here**: a shorter mission afterwards sets up the Concord's collapse.

## Triggers

- The Hob Works funded, then **10 board jobs** by the primary ship (Lullaby takes time to build). Starts on its own.
- And **at least one set of scans reported to Sauvola** (The List: `list_paid` not empty, or the List over), so the
  crew has met the Hollow as people with registries before the finale. Waived if the GM has disabled the List.
  **Mission criteria** shows it ("now: yes/no").
- The Works hail the crew ("Lullaby is built... Come to Hob's Landing when you can."; the ship log if the hail can't
  get through), and a hook rumor at Independent ports. Objective "Hob's Landing".

## Phases

```
hook ─► haul ─► broadcast ─► sample ─► wake ─► done (liberation | mercy)
  ▲       │         │
  └───────┴─────────┘  Lullaby lost: rebuild for 5,000 cr
```

### Hook

Docked at Hob's Landing: **[SPECIAL] Lullaby is ready**. Marchetti, with Lullaby "folded up like a giant fist" behind
him: tow her into the middle of the Maw and release her **anywhere inside the release zone** (a dotted ring 5U out on
radar; "Dead centre buys you nothing"); dock and start
the broadcast to put the Hollow to sleep; deep scan three sleepers for the data, dock again and start the reversal;
drop her and come back if it goes wrong ("folded up she should be invisible to the Hollow. But when you activate
her, they will definitely see it."). Then "Quill has continued her research..." (**Let's hear it.**): Quill, two
pages: the Hollow hunt by EM; they were Pale Sun colonists, mostly farmers, who can be brought back, so keep as many
alive as you can; the Magpie's radar now shows their detection range (the ring), shut systems down to shrink the EM
footprint, out of range they stop following; **8 decoy probes** that put out a ton of EM ("Lullaby can't restock
them. Lastchance can."); "Good luck and godspeed, Magpie. All those people are counting on you." **We'll take her.**
→ haul (probes fitted, the Mission Briefing "Lullaby: into the Maw" added).

After a loss: **[SPECIAL] Rebuild Lullaby**: 5,000 cr (**Build her again**), only offered when the crew has it.

### Haul

Lullaby (a station, callsign "Lullaby") sits on the pad by Hob's Landing; Relay sees it from anywhere. Engineering's
tow beam (within 2U) takes it; the tow is limited to half of warp 1 (15U a minute). Hob's Landing to Lastchance is
about 53U, Lastchance to the heart about 49U.

The arc owns the Maw from now on: its own field of **49 Hollow plus the Kittiwake**: 36 dense near the heart and
thinner to the edge, and an outer ring of 13 spread evenly over the Maw's outer third (26U out to the edge), where the
tow comes in (about 21 out there in all), none within 22U of Lastchance, 7U of the Pale Sun or Bleak (their patrols stay clear), 4U of a station or 1U of
one of the Maw's asteroids; the verse's Maw Hollow (and platforms) removed; the Maw's patrols off.
The field patrols and listens (HUNT): a ship is heard within a radius that grows with its energy draw (6U at 120
energy a minute), shown inside the Maw (and 10U outside) as two lines on Engineering, Helm, Science and Single Pilot
("EM output", "Detected within") and an amber ring of dots round the ship. Nebulae muffle it. A hunter chases while
the ship is inside its ring; the first listen (once a second) it is outside, the hunter breaks off where it is and
patrols a 2U loop on its far side from the ship, never closer than where it lost it (the crew herds them; a decoy
that burns out: round where it was last heard). Missiles already fired still fly home. Decoy probes are heard within
10U and burn out after 150 s. **The launch** (the Finch, the Linnet) is heard the same way while it flies: its own
draw, "EM output" and "Detected within" lines and ring (a stock fighter draws about 50 a minute, 2.6U; shields up
make it loud). In its clamp it is part of the ship: no ring or lines of its own, and the Hollow don't hear it
separately (2026-12-23, the user).

The release zone is marked on every radar: a dotted blue ring 5U round the Maw's centre (156, 109) U, with the
name **Release zone** at its centre and no dot there (it used to be a "Release point" dot, which read
as the exact spot to reach). The objective is "Tow into the release zone", and Lullaby's comms say how far short of
the ring it is ("6.2U short of the release zone") or "Inside the release zone". It is inside the verse's **minefield**, a ring of 34 mines 12U round the Maw station (151, 114) with one 40°
gap to the north-north-east: the crew has to bring Lullaby (trailing 1.5U on the beam) through the gap or between
mines. Lastchance's three defense platforms stand just outside the Maw's edge on the Lastchance side (Independent:
they shoot Hollow that chase the crew out, not the crew). While the arc owns the Maw its asteroids don't explode on
touch (they are still solid), and the field's posts and patrol routes keep 1.5U from every mine and 7U from anything
armed that isn't Hollow; Hollow chasing the crew can still run into one (a death with no player
instigator does not count against the ending, and that ship is back next session). Hailed from anywhere, Lullaby gives its distance and the next step. Released within 5U and docked: **Start
the broadcast** → broadcast. Further out it explains and won't.

The crew can release Lullaby anywhere, retreat, repair and restock probes (at Lastchance), and come back: its
position is saved across sessions. Docking at Lullaby repairs, recharges and restocks nothing: it is a transmitter,
not a port.

Fails: Lullaby destroyed (it is not indestructible: crossfire), or the Magpie lost with Lullaby on the tow beam →
"The Hob Works can build another: 5,000 cr, at Hob's Landing." Back to the hook; the field stands down: nobody hunts,
each ship flies back to its post and they stay in the Maw for the session (the dead stay dead; the Maw's patrols stay
off). With the new Lullaby they listen again.

### Broadcast

"Lullaby unfolds. The broadcast will start in 20 seconds, and every Hollow in the Maw can hear her now." Folded,
Lullaby makes no noise; unfolding, she is the loudest thing in the Maw: **every Hollow still awake drops whatever it
is doing (hunting the crew, chasing a decoy, patrolling) and converges on her** (`HUNT.lure`): it flies to her blind,
never firing on her, and once unfolded **she can't be destroyed**. On the way in it still listens: a crew (or decoy) it
hears, it hunts as ever, and when it loses that it heads back for her. They meet the broadcast spreading from her
and fall asleep in it. So the crew's safe place is close to Lullaby, inside the spreading broadcast: one caught out
between her and the converging Hollow runs for it, goes quiet, or throws decoys. The objective is "Stay near
Lullaby". (Until 2026-12-03 they came with an attack order and could destroy her, which the crew could not stop.) Then it spreads on its own (45U over 4 minutes: the whole Maw from anywhere
in the release circle): the sky turns, Relay and Science get a green fill, a swirl on the front; every Hollow it
reaches falls asleep (the **Pale Sun** faction, enemy of nobody; hailed: "No response."). Hollow chasing the crew
outside its reach (out of the Maw) stay Hollow. Lost here: the sleepers wake up Hollow again, back to the hook.

The spread takes minutes, so the crew samples while it goes. As it starts Lullaby hails: "Lullaby: broadcasting.
Open comms with me for updates. Fully scan three sleeping Hollow to prepare for the next step." (objective "Scan
sleepers: 0/3", counting up; each scan that counts logs "[Lullaby] Sleeper scan received: 1/3 samples for the wake."
on Relay; hailing Lullaby gives its strength, the sleepers and the scans so far; a ship counts once it is asleep).
With three: "Enough samples. Once the broadcast is at full strength, dock with Lullaby to wake them."
(objective "Let it spread").

### Sample

Full strength: the EM readout and ring go; Lullaby can no longer be hurt. With the scans already taken: "Full
strength, and enough samples. Dock with Lullaby to wake them." Otherwise "To wake them it needs deep scans of 3
sleeping ships." (objective "Scan sleepers: 0/3", counting up, a Relay line for each), then "Enough samples. Dock with Lullaby to wake them."
(objective "Dock: wake them"); docked: **Wake them** → wake.

### Wake

The broadcast clears from the inside out (2 minutes): the fill and green sky draw back from Lullaby, a warm swirl
spreads, and each sleeper the front reaches wakes with a flash: scanned for every faction, a new description, its own
name instead of its registry ("Long Furrow", "Seventh Harvest", the **Kittiwake**), and people answering hails ("Why
is this ship armed? We grew grain."). If the crew found the Kittiwake for Sauvola: "The Kittiwake is awake."

### Done

**Liberation** (6 or fewer Hollow killed by the crew) or **Mercy** (more). 1,000 cr and Independent +500, once.
Every session afterwards: the Maw's patrols stay off, its garrisons are the Pale Sun (awake, named), its platforms
gone (and any ship the crew killed in the run, the Kittiwake included), the Maw station Independent. If
`list_arc_done = "found"`, the next time the Magpie docks at Lastchance (after being away from it: never in the same
visit as the List's own ending),
Sauvola thanks them ("The Kittiwake docked an hour ago. My mother walked off it on her own feet...") or, if the
Kittiwake was destroyed, grieves without blame. (If the List was still open at the wake, the List arc does this itself
and pays for the job in hand: `docs/GM_LIST_MISSION.md`.)

**The celebration.** As the last of them wakes the Works hail: "We saw it on the long-range. All of them, awake. We did
it! ... Stop by Hob's Landing so we can celebrate." (objective "Hob's: celebrate", every session until it happens).
Docked at Hob's Landing: **[SPECIAL] Celebrate with the Works**: the hangar party, Marchetti and Quill (Quill
acknowledges the dead after Mercy). **Thank you. All of you.** → the parts came in cheaper than they thought: **2,000
cr** left over, the crew's (`M.CELEBRATION_PAY`, once: `maw_celebrated`).

## GM console

**Missions… → The Maw**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Hook` | The hail and rumor; nothing taken |
| `→ Haul` | Briefed, probes fitted, Lullaby on the pad, the field out |
| `→ Broadcast` | Lullaby at the heart, the countdown running |
| `→ Sample` | Full strength, everything asleep |
| `→ Wake` | The wake spreading |
| `→ Done: Liberation` / `→ Done: Mercy` | End the arc |

Helpers, shown only in their phase:
- **Satisfy done jobs** (waiting): the 10 board jobs counted as done.
- **Ship → Hob's** (hook), **Ship → Lullaby** (haul to wake).
- **Lullaby → heart** (haul): Lullaby 2U from the heart, off the tow, the ship beside it.
- **Start broadcast** (haul): skips the 5U rule and the dock.
- **Full strength** (broadcast): the broadcast at 100% now.
- **Take samples** (broadcast, sample): three sleepers scanned.
- **Wake all now** (wake): the wake done now.
- **Lose Lullaby** (haul, broadcast): as if it were destroyed.

A jump clears the arc's flags (the kill count included) and rebuilds the world for the phase. Credits and reputation
are not taken back; the reward pays once.

## Exports

| Flag | Values |
|---|---|
| `maw_arc_done` | `"liberation"` / `"mercy"` |
| `maw_kittiwake_lost` | the Kittiwake was destroyed (Sauvola's line) |

Rewards, once: 1,000 cr, Independent +500. Science DB: Mission Briefings → "Lullaby: into the Maw" (the Lullaby
Records entry, from the Hob Works, has the same steps). Once the Pale Sun is awake, **Regions → The Maw** and
**Factions → Hollow** are rewritten ("There are no Hollow any more."; a sadder line for Mercy), announced at once and
in every later session; a GM rewind puts the old text back (`SCIDB.rewrite`). Achievements: **Lullaby**, **Nobody Left Behind** (no Hollow
killed), both hidden.

## Design notes

- Flags: `maw_jobs_base` (kept: the job count's start), `maw_briefed`, `maw_lost`, `maw_rebuilt` (count),
  `maw_lullaby_at` (`"x,y"`), `maw_started`, `maw_full`, `maw_dead` (registries killed by player fire,
  comma-separated: they stay dead), `maw_kittiwake_lost`, `maw_rewarded`, `maw_thanked`, `maw_celebrated`, `maw_arc_done`.
- State: `st.lullaby`, `st.field`, `st.towing`, `st.unfold_at`, `st.hailed`.
- Routing at session start: done → done; `maw_full` → sample (everything asleep again at once; samples are taken
  again); `maw_started` → broadcast (restarts it); briefed and not lost → haul; else hook.
- Tuning: `M.HEART` (156, 109) U, `M.MAW_R` 39U, `M.BROADCAST_U` 45, `M.BROADCAST_SECS` 240, `M.FIELD` 49
  (`M.FIELD_OUTER` 13 of them in the outer ring, from `M.OUTER_FROM_U` 26), `M.FIELD_MIN_U` 3, `M.CLEAR_OF_LASTCHANCE` 22U, `M.MINE_CLEAR` 1.5U, `M.GUN_CLEAR` 7U, `M.PROBES` 8, `M.UNFOLD_SECS` 20, `M.REBUILD_COST` 5000,
  `M.KILL_LIMIT` 6, `M.PAY` 1000, `M.REP` 500, `M.SHOW_U` 10. The hunt and the cure are `ee/ragtag/missions/maw/hunt.lua` and
  `ee/ragtag/missions/maw/cure.lua` (tuned in the Maw Lab, scenario 66); registries and names `ee/ragtag/world/shared/hollow.lua`.
- Only kills by a player ship count (and stay dead); a field ship something else kills is back next session.
- The thanks: a 2 s timer (`maw_thanks`) while the arc is done and `maw_thanked` unset; with `list_arc_done = "found"`
  it arms once the Magpie is seen away from Lastchance, then fires when it is docked there.
- State also keeps `st.posts` (each field ship's post and patrol route), so a stood-down field can listen again.
- Rumor categories `MAW_HOOK` (priority 5, the hook only), `MAW_DONE` (the aftermath news, `M.news`: one line for
  Liberation or one for Mercy, then the grain: prices falling at Port Vesper, the first Pale Sun grain barges at
  Lastchance), `MAW_CHATTER` (`M.chatter`, background priority: nine lines of food shortages across the Drift,
  "Grain's up a third at Port Vesper...", "the Pale Sun colonies used to feed half the Drift", from the campaign's
  start until the Maw is done, and off while the arc is disabled). The shortage sets up the Pale Sun as the Drift's
  breadbasket again; the finale's epilogue closes it (the farms feeding the Rim and half the Border).
- History (2026-12-10, the user): the food shortage. The two food lines in the background pool ("Border stations are
  stockpiling food", "a tariff on Rim grain") moved into the arc's chatter with seven new ones, and two grain news
  lines added for after the wake.
- Decided in the Maw Lab and `scenarios/sandbox/plan.md` (2026-12-01): no Concord strike, no drones; waking is always
  the goal; endings by kills only (the Ledger is its own mission).
- History (2026-12-03, playtest): the centre was hard enough but the way in was not: the outer third held about 8
  of the 36. An outer ring of 13 (`M.FIELD_OUTER`) makes it about 21, two and a half times as many; the centre is
  as it was. `HOLLOW.FIELD` grew from 40 registries to 50 (PSC-0511 to PSC-1050).
- Open playtest questions: is the outer ring the right challenge on the way in? Is 6 kills the right line for Mercy? Is the tow from Hob's Landing
  too long? Is the minefield round the heart a good puzzle or a trap for Lullaby?
- History (2026-12-02, review before the first playtest): the field spawned on and patrolled through the Maw's
  asteroids and minefield and lost several ships a minute to them (the Maw Lab has neither). Now the asteroids are
  defused while the arc runs and patrols keep clear of the mines (`M.MINE_CLEAR`) and of anything armed
(`M.GUN_CLEAR`). Lastchance's defense platforms, which ran in a line into the Maw (the last 9U from its heart), were
moved to an arc just outside its edge (`verse/extensions/lastchance_defense.lua`). A lost Lullaby used to make the
  whole field vanish; it now stands down. Field deaths are logged (`[MAW] field ship ... destroyed by ...`).
- History (2026-12-02, playtest): the sample asked for five deep scans of sleepers; with everything asleep it is
  no challenge, just a task, so it is three (`CURE.cfg.samples`). Lullaby unfolding now draws every Hollow still
  awake to her (`HUNT.lure`). Marchetti's briefing was split, with Quill briefing on the Hollow. The spread left
  the crew nothing to do for minutes: the samples are now taken while it spreads (Lullaby hails as it starts).
  The wake's warm swirl hid the ships under it on Relay and Science: it is see-through now (`CURE.cfg.wake_color`
  alpha 90). The end had no payoff with the people who built Lullaby: the Works now hail and throw a party at
  Hob's, with 2,000 cr left over from Lullaby's budget. Hollow didn't strictly drop off outside the ring: a hunter
  that lost the ship searched round the ship's last heard position, so a crew that went quiet in place had it fly
  straight back into earshot. It now searches beyond where it lost the ship (`HUNT`'s `_lostAt`).

### History

- 2026-12-28: the gate after the Hob Works was funded went from 3 board jobs to 10 (`M.JOBS_AFTER_FUNDED`), to give
  the crew open play between the heist and the Maw. A campaign already counting keeps its start point
  (`maw_jobs_base`): only the number to reach changed. Cold Chain still opens 3 jobs after funding.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/maw` (`tests/arcs/maw.lua`): the gate, the hail, Marchetti's pages, the haul's
world (field, registries, the Kittiwake, no other Hollow, patrols off), Lullaby's status from afar, the tow and
release, a kill counting and staying dead, the broadcast, sleep, samples, the wake, names and scans, the pay, Mercy,
the thanks, the three ways to lose Lullaby and the rebuild, new sessions, every GM state and "→ Inactive". The
Hollow are made deaf in the test. Not covered: sneaking by hand (`tests/core/hunt.lua`), how the broadcast and wake
look (the Maw Lab; `tests/core/cure.lua`), towing at speed (`tests/arcs/icehaul.lua`).
