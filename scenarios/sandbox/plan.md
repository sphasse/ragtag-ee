# The Drift — five-arc story plan (plus an optional sixth)

The sandbox campaign's story layer: five arcs on top of the open-play job loop, with an
optional sixth serial that unlocks after the finale (Arc 6, below).
This is the master plan — detailed enough to rebuild any arc from scratch.
Built arcs have authoritative GM guides in `docs/GM_<ARC>_MISSION.md`; this
file holds the connective tissue, the unbuilt arc specs, and the cross-arc state
contract.

Status at last update (2026-12-03):

| # | Arc | Status | Module |
|---|-----|--------|--------|
| 1 | Rezkov Arc | **BUILT** | `ee/ragtag/missions/rezkov.lua` + `docs/GM_REZKOV_MISSION.md` |
| 2 | Ledger Arc (accounting AI) | **BUILT** | `ee/ragtag/missions/ledger.lua` + `docs/GM_LEDGER_MISSION.md` |
| 3 | Boneyard Arc | **BUILT** | `ee/ragtag/missions/boneyard.lua` + `docs/GM_BONEYARD_MISSION.md` |
| 4 | Corsair Arc (redemption) | **BUILT** | `ee/ragtag/missions/corsair.lua` + `docs/GM_CORSAIR_MISSION.md` |
| 5a | The Hob Works (engineering and heist) | **BUILT** (2026-11-23) | `ee/ragtag/missions/hob.lua` + `docs/GM_HOB_WORKS_MISSION.md` |
| — | Cold Chain (one-off contract) | **BUILT** (2026-11-24) | `ee/ragtag/missions/coldchain.lua` + `docs/GM_COLD_CHAIN_MISSION.md` |
| — | The Bounty (one-off contract) | **BUILT** (2026-11-24) | `ee/ragtag/missions/bounty.lua` + `docs/GM_BOUNTY_MISSION.md` |
| — | The Holdout (one-off contract) | **BUILT** (2026-11-24) | `ee/ragtag/missions/holdout.lua` + `docs/GM_HOLDOUT_MISSION.md` |
| — | Ice Haul (one-off contract) | **BUILT** (2026-11-24) | `ee/ragtag/missions/icehaul.lua` + `docs/GM_ICEHAUL_MISSION.md` |
| 5 | Maw Arc: tow Lullaby in, put the Hollow to sleep, wake them | **BUILT** (2026-12-01) | `ee/ragtag/missions/maw.lua` + `docs/GM_MAW_MISSION.md` |
| — | The List (Sauvola's side mission) | **BUILT** (2026-12-02) | `ee/ragtag/missions/list.lua` + `docs/GM_LIST_MISSION.md` |
| — | The Collection (Concord one-off 1, Calder's Reach) | **BUILT** (2026-12-03) | `ee/ragtag/missions/collection.lua` + `docs/GM_COLLECTION_MISSION.md` |
| — | Repo (Concord one-off 2, Halcyon Rest; planned as "Customs Cutter") | **BUILT** (2026-12-03) | `ee/ragtag/missions/repo.lua` + `docs/GM_REPO_MISSION.md` |
| 6a | The Broadcast (Rezkov, Kael or her deputy) | **BUILT** (2026-12-03, "The finale" below) | `ee/ragtag/missions/broadcast.lua` + `docs/GM_BROADCAST_MISSION.md` |
| 6b | Road to Ostia (Kael to the capital) | **BUILT** (2026-12-09, "The finale" below) | `ee/ragtag/missions/ostia.lua` + `docs/GM_OSTIA_MISSION.md` |
| — | The Twelve Fragments (standalone, long-running) | **BUILT** (2026-12-14, "The Twelve Fragments" below) | `ee/ragtag/missions/fragments.lua` + `docs/GM_FRAGMENTS_MISSION.md` |
| — | The Lamplighter (Shroud bounty 2, Halcyon Rest) | **BUILT** (2026-12-14) | `ee/ragtag/missions/lamplighter.lua` + `docs/GM_LAMPLIGHTER_MISSION.md` |
| — | The Claim Jumper (Shroud bounty 3, Breaker's Claim; never with the Holdout) | **BUILT** (2026-12-14) | `ee/ragtag/missions/claimjumper.lua` + `docs/GM_CLAIMJUMPER_MISSION.md` |
| — | The Raider Captain (Shroud bounty 4, Saint Brennan's; planned as "Rook") | **BUILT** (2026-12-14) | `ee/ragtag/missions/dunmore.lua` + `docs/GM_DUNMORE_MISSION.md` |
| — | Thin Air (a fare that goes wrong; needs the launch) | **BUILT** (2026-12-19, "Thin Air" below) | `ee/ragtag/missions/thinair.lua` + `docs/GM_THINAIR_MISSION.md` |
| — | The Crossing (survey a leviathan pod; then a whaler) | **BUILT** (2026-12-22) | `ee/ragtag/missions/crossing.lua` + `docs/GM_CROSSING_MISSION.md` |
| — | The Lone Survivor (a derelict's survivor cons the crew and steals the Finch) | **BUILT** (2026-12-22) | `ee/ragtag/missions/survivor.lua` + `docs/GM_SURVIVOR_MISSION.md` |
| — | Rigged (Sloane at the Pit: throw a bout for three times the purse; he never pays) | **BUILT** (2026-12-28) | `ee/ragtag/missions/rigged.lua` + `docs/GM_RIGGED_MISSION.md` |

## Shape of the campaign

```
            ┌─> 2. Ledger (evidence thread) ──────────────────┐
1. Rezkov ──┼─> 3. Boneyard (science thread) ─> 5a. Hob Works ─┼─> 5. Maw ─> 6a. The Broadcast ─> 6b. Kael to the capital
            └─> 4. Corsair (ally thread) ─────────────────────┘
   (two Concord heavy-ship one-offs open on the way, so the crew has fought the Concord before 6b)
```

- **Rezkov is the gate**: it establishes the crew as serious independent
  operators and plants the seed for the Ledger arc (the M2 "traffic log" hack
  actually installed a rogue AI in Concord's accounting systems — that line is
  already in the built arc's ship log).
- **Arcs 2–4 run in any order.** Each one surfaces a different facet of the same
  secret — Project Ashgrave Synthesis — and each exports one *thread* the finale
  consumes: evidence, science, allies. Two arcs being eligible at once is fine
  (it thins the rumor pressure and gives the crew a choice).
- **The Maw arc pays everything off, and requires all three** (the Boneyard thread through the
  Hob Works, which builds the broadcast beacon). It is a deploy-and-defend: carry the beacon in,
  place it, hold it while the cure takes hold (revised 2026-11-21; was one warhead). The *how* of
  each earlier arc (did the ledger survive, did the Corsairs become allies,
  were the drones flipped) shapes the run and the ending; the arcs themselves
  are hard prerequisites. No in-Maw fallback for a missing thread.
- **The Hollow are people.** They are victims, not a boss. The finale is built so
  the crew never has to grind through them: as the broadcast strengthens, Hollow ships go
  dormant, so the fight gets quieter the better the crew does.
- Director stays observation-only. All beats are scripted; no `ai = true`.

The through-line, in one sentence: *the Concord engineered the Hollow, buried
it, and twenty years of the Drift's misery — the drones, the sealed Maw, the
tariffs, the battle groups — is the cost of keeping it buried.*

---

## Arc 1 — Rezkov Arc (BUILT)

Full detail: `docs/GM_REZKOV_MISSION.md`. Summary of what matters downstream.

- **Trigger**: Independent rep ≥ +500, upgrade spend ≥ 600cr, not declined/done.
  Concord rep ≥ 0 required at M1 accept (Rezkov won't use a flagged crew).
- **Structure**: hook (Dustmote rumors → Thresh) → m1_navigate (meet Rezkov at
  hidden waypoint) → m2_active (hack Waypoint Galen frontshield to 100%) →
  m2_deliver (card to Thresh) → m3_active (intercept CWS Meridian) →
  m3_deliver / done.
- **The M3 choice** (Commander Kael — she/her — Concord Intelligence, aboard
  the disabled Meridian): cooperate with Concord, or wipe the surveillance data.
- **Exports** (long-term flags):
  - `rezkov_arc_done` = `"concord_won"` | `"data_delivered"` |
    `"meridian_destroyed"` | `"meridian_escaped"`
  - `kael_alive` = true unless the Meridian was destroyed
- **Kael downstream**: a Concord officer who turns out to be a force for good.
  She has a small information role in the finale's staging (below) and is the
  natural lead for a post-campaign follow-on (Kael rises in the Concord;
  relations normalise). Keep her alive-by-default in writing: only the
  `meridian_destroyed` path kills her.

## Arc 2 — Ledger Arc (accounting AI) (BUILT)

Built 2026-11-13; full design in `docs/GM_LEDGER_MISSION.md`. Summary:

- **Premise.** The Galen hack planted an AI in the Concord books. It found the twenty-year
  black budget ("Maw containment", "Ashgrave remediation"), split itself into three fragments
  inside Concord space, and needs a pickup.
- **Trigger.** Upgrades ≥ 800, Rezkov arc finished or declined, then 2 board jobs by the primary ship, `ledger_arc_done` unset.
  Briefing variant on `rezkov_ai_planted` ("you planted it" vs "I had a crew plant it").
- **Flow.** Vague rumors → Thresh at Dustmote → Rezkov's station (briefing) → fly into three
  data cores near Valcourt, Ostia and Waypoint Galen → the assembled AI drains 3 energy/s and
  60 s later a three-ship Concord Audit Service fleet spawns ahead → dock at Rezkov's station.
  Concord hostility comes from the crew's own reputation (no override).
- **Exports.** `ledger_arc_done` = `"full"` | `"lost"` (energy hit zero, or surrendered to the
  audit fleet); `ledger_evidence` on full; 600 cr, Concord −200, Independent +200 on full.
  SCIDB Records "The Containment Ledger" (`ledger_findings`) names the signatories: Voss
  (Treasury), Hale (Fleet Logistics), Tan (Applied Research), the Council's Standing Committee.
- **Rezkov holds the ledger.** He will not release it until it cannot be buried; the Maw
  finale's aftermath is where it goes public.

## Arc 3 — Boneyard Arc (BUILT)

Full detail: `docs/GM_BONEYARD_MISSION.md`. Summary of what matters downstream.

- **Trigger**: upgrade spend ≥ 800cr, Rezkov arc finished or declined (`requires`), not done.
  Rezkov is the gate for every Phase II arc (Ledger, Boneyard, Corsair).
- **Structure**: hook (battle-group rumors; the Annex spawns when the survivors are brought home to the rescue job's station, or at 8U from Ashgrave without them) →
  annex_hack (Relay hacks frontshield to
  100%, no hints given; drones go idle, later ones too; the Annex becomes dockable) →
  annex_control (docked only, one operation at a time: archive download that stops on undocking,
  5 min while the fleet is out and 1 min once it is gone (compressed), 60s drone reprogram, 60s
  station defense lasers; leaving the Boneyard, 20U outside it, ends it with whatever the crew has; the first docking brings a
  7-ship Concord Hostile battle group 15U out; the reprogram launches 24 fast drones from
  two nebulae; no warp jammer; CNS Vanguard fights like any other ship) → report (archive
  in and fleet gone: talk with the lifeboat survivors, docked at the rescue job's station) → done.
  Without the survivors, the won fight with the archive is the end.
- **Exports**:
  - `boneyard_arc_done`; `boneyard_hack_done` (archive downloaded);
    `boneyard_drone_flip` (drones now `Relic Active`, hostile to Concord);
    `boneyard_battlegroup_destroyed` (CNS Vanguard killed)
  - SCIDB unlocks on data: `hollow_true_nature`, `ashgrave_research`,
    `synthesis_details` — these contain the finale's core mechanic, as written:
    *a broadcast at the documented frequency, within range, ~90 seconds to start the
    dormancy cascade*. The Hob Works builds it as a station (Arc 5a); no rewrite needed.
  - The survivors (2026-11-21): Dr. Mara Quill, senior researcher on the reversal program, and
    three catalogue technicians. At the report Quill says the Concord was very close to a cure but
    the political fallout was too great, and that they are headed to Hob's Landing (the Arc 5a
    hook). Without the survivors, the archive download logs the same pointer.
  - Rep: Concord -300 (-500 with drone flip); Corsairs +150 with drone flip.
    Credits 600 (data) + 200 (flip).

## Arc 4 — Corsair Arc (redemption) — BUILT 2026-11-15 (details: `docs/GM_CORSAIR_MISSION.md`)

**Premise.** A Concord battle fleet (seeded by the Boneyard hook rumors: two groups left Lumen; never
numbered, since the crew may meet them in either order) is coming for Blackwater Reach, to settle the Corsair problem quietly while the Drift
is distracted. Many Corsairs are Settlement War Free Ship veterans and their children, pushed into
raiding by the "transitional" tariffs. A raider who has been watching the crew brings them in;
the crew raids a Concord forward depot so the Corsairs can thicken Blackwater's mine ring with its
mines, then stands in the Corsair line when the fleet arrives. Linear: defend, or don't do it.

**Trigger:** upgrades >= 1000, Rezkov arc finished or declined, `corsair_arc_done` unset; then the Greywater barkeep's message.

**Phases:** `hook` -> `escort` -> `briefing` -> `raid` -> `return` -> `battle` -> `done`
1. `hook` — rumors point to Greywater Depot, where the barkeep passes a message: *Long Memory*
   waits at the Gauntlet's edge (the only way it appears). Replies: Follow / Not right
   now (hook stays open, re-offered after 10 min) / Tell your people to forget us (`declined`).
   The raider closes without attacking and hails:
   "We watch things in the Drift, and we know you are someone who is not intimidated by the Concord.
   Somebody at Blackwater wants to talk to you. Follow us." Follow / Not interested
   (-> `declined`). Only this hook (no distress call, no Saint Brennan's hook).
2. `escort` — follow the *Long Memory* to Blackwater. Corsair territory is temporarily friendly
   (garrisons + Blackwater), Corsair PROX spawns suspended. Straying > ~8U: warning hail, guide waits.
3. `briefing` — docked at Blackwater, quartermaster **Reva Okonkwo** (ex-Free Ship gunnery chief):
   "We have some fierce fighters out in the Drift and guarding Blackwater, but most of the ships
   here are families." The Corsair tax: "we only take back what the tariffs took, and only from
   Concord hulls or to defend our territory." The Concord has provisioned a forward depot for the
   invasion between Cinder and Tamsin (~(-60, 62)): mines and missiles, guarded by two Concord ships. Reva gives the crew two decent Corsair ships to take it.
4. `raid` — the two Corsair ships are commanded through comms like escort-job ships, with the
   orders unlocking in sequence: "Form up on me" -> (within ~5U of the depot) "Attack the Concord
   defenders" -> (defenders dead) "Board the depot and take the weapons". The crew does not
   board: the Corsairs dock, dwell 15 s loading, then hail: "...we hit the jackpot. Mines, missiles,
   the lot, all aboard. Heading back to Blackwater. Meet you there." Defenders are `Concord Hostile` (no auto rep penalty; the arc applies its own).
5. `return` — dock at Blackwater. Reva thanks the crew: every mine from the haul is going into
   Blackwater's mine ring, thick enough that only a few lanes are open (no jammers, no mines for
   the crew). Then: "And just in time too. News is the Concord attack fleet was just detected at
   <grid> and is closing fast. … will you fly out and join our defense?" Join / Decline
   (-> `failed`: the defense started without them).
6. `battle` — reworked 2026-11-18 after the Battle Lab: a set piece with its rules
   (`ee/ragtag/world/shared/battle.lua`). 7 Concord ships and 12 Corsairs in two lines 25U west of Blackwater,
   frozen until any player ship comes within 5U of either line; then fought over five combat points.
   All 7 Concord destroyed -> `defended`; the crew's ship destroyed -> `failed` (the Corsairs may
   all be lost). Details: `docs/GM_CORSAIR_MISSION.md`, "The battle" and "The mine ring".

**Flags:** `corsair_hook`, `corsair_briefed`, `corsair_raid_done`, `corsair_joined`,
`corsair_arc_done`, `corsair_battlegroup_destroyed`, `corsair_ally`, `corsair_rewarded`,
`corsair_met_reva` (new SCIDB profile via `SCIDB.meet`).

**Exports / outcomes (`corsair_arc_done`):**
- `"defended"` — `corsair_ally` (Corsairs `Corsair Friendly` for the crew; Blackwater dockable
  staging for the Maw run) and `corsair_battlegroup_destroyed` (Arc 6 trigger input).
  Corsairs +400, Concord -300.
- `"failed"` — Blackwater falls, or the crew declined the final battle after the raid. No ally,
  no Arc 6.
- `"declined"` — turned down the hook. No ally.
- Rumor category `CORSAIR_DONE` seeds the finale either way.

**Decided (2026-11-15):**
1. One prep mission: the depot raid only.
2. Each raid escort lost is replaced at once: Reva hails with the lost ship's and the new ship's
   names (changed 2026-11-18 from "losing both restarts the raid").
3. Declining the final battle after the raid counts as `"failed"` (the defense started and did
   not finish successfully); `"declined"` only comes from turning down the hook.

## Arc 5a — The Hob Works (engineering and heist) — BUILT 2026-11-23 (details: `docs/GM_HOB_WORKS_MISSION.md`)

The design below is the plan it was built from; the GM guide is the authority on what was built.

**Premise.** The Boneyard's lifeboat survivors, led by **Dr. Mara Quill** (senior researcher on the
reversal program until the Concord shut it down), take the crew's archive to Hob's Landing, where
the Hob Works' chief engineer, **Anton Marchetti** (young, about thirty; his father, a Free Ship engineer,
was killed in the Settlement War, and he grew up in the Works' test bays) can build what the Concord would not.

**Seeded already (2026-11-21, built):** Quill introduces herself in the survivors' pickup hail and
records; at the report she says the Concord was very close to a cure, "but the political fallout
from building and deploying it would have been too great", and that they are headed to Hob's Landing
("We heard they have some exceptional engineers there"). A crew that never rescued them gets the same
pointer as a Science log line when the archive download completes. Hob's Landing's lore names the
Works' chief engineer (since 2026-11-24: young, orphaned by the war; no longer ex-Applied Research). Thresh does not broker any of it.

**Trigger** (revised 2026-11-23): Rezkov over, and **all three Phase II arcs over**, any outcome:
Ledger (`ledger_arc_done`), Boneyard (`boneyard_arc_done`, **as long as the lifeboat survivors were
rescued**: `boneyard_buoy_found`) and Corsair (`corsair_arc_done`). Then **5 board jobs** by the primary
ship after the last of the three ended (the Ledger hook's job count: a saved starting point, the
ship's `jobs_done`, a GM "Satisfy done jobs" helper). Waiting for Corsair too settles both fleet fights
before the heist backstory (the Concord rebuilding at Sentinel) and keeps the arcs from overlapping.

**Hook** (decided 2026-11-23): **port news, no hail.** Going somewhere to talk with someone is the
dynamic; map-wide hails make less sense. A priority-5 rumor limited to Independent ports
(`RUMORS.add{faction = "Independent"}`), so "Any news?" there tells it first: "Mara Quill left a message
for your crew. Something about a breakthrough at the Works. She asked you to come by Hob's Landing when
you can." Hearing it sets the objective **"Meet Quill at Hob's Landing"**. It stays on offer until they
meet.

**Shape:**
1. `meeting` (docked at Hob's Landing): Quill and Chief Engineer Marchetti. **Three or four short comms
   pages** joined by "Go on." (comms overlays the main screen and can't scroll: each page fits with room
   to spare): (1) context, Quill: what the archive showed; (2) the breakthrough, Marchetti; (3) the goal
   and the problem, the price; (4) the pitch (below). Replies: **Interested** → the convoy brief; **Not
   right now** → the offer stays open, re-offered on the next docking there. No permanent decline: the
   finale needs the beacon.
   - **The pitch** (the user's line, 2026-11-23): "…Which brings us to you. We think we've got a creative
     way to get the cash. Your friend Rezkov is a supporter of our research and he said your crew is one
     of the few capable of pulling off this job. Interested in learning more?" **Rezkov only refers the
     crew** (he holds the Ledger and wants the cover-up made unburiable; a cure does that); no side quest,
     no other part in the mission. Variants: Rezkov arc `concord_won` (the crew sold him out): "Rezkov
     hasn't forgotten the Meridian business, but he still says…"; Ledger `lost`: "…even after the Lumen
     business". The crew always met Rezkov in the Ledger arc.
   Plain exposition: the Maw was caused by a Concord program to make the population docile; a station
   broadcasting the right frequency throughout the Maw can reverse it; the Works can build it; parts
   cost **10,000 cr** (decided 2026-11-22; **20,000** from 2026-12-22, 25,000 without the archive, the boarded haul
   25,000 and the wreck 12,000: `docs/GM_HOB_WORKS_MISSION.md`) and the work is stalled. **Without the archive**
   (`boneyard_hack_done` unset) the research comes from the survivors' own notes, the work is harder
   and the price is **15,000 cr**: the ~12,000 haul does not cover it and the crew makes up the rest. New Science DB entry for the device, Records →
   **"Lullaby (Phase II reversal beacon)"** (decided 2026-11-23: the formal name is the **Phase II
   reversal transmitter**, after the archive's "Phase II reversal protocol"; the Works call it
   **Lullaby**, because the first thing it does is put the Hollow to sleep), that **covers everything the briefing said**, so a crew that skimmed the comms can
   read it again: what the Maw program was, what the beacon does, why the Concord never built it (very
   close, but the political fallout of building and deploying it was too great), that it must run
   within range of the Maw for some minutes while protected, and the price and why. Every database
   change now pops up on Science, Operations and Single Pilot (built 2026-11-23).
2. `heist` (revised 2026-11-22): **a train job.** The crew intercepts a moving Concord convoy carrying
   the money from **Lumen Exchange to Sentinel Fleet Yard**: the escort job turned around (we are the
   interceptors). The crew does it themselves: **the Ledger AI plays no part.**
   - **Backstory** (the engineer's briefing, and a rumor or two at Core-facing ports): with the
     Concord's battle groups destroyed, the Concord is pouring money and resources into Sentinel
     Fleet Yard to rebuild its fleet. Hitting the payroll convoy pays for the beacon *and* sets the
     rebuild back. Variant text if neither battle group died (`boneyard_battlegroup_destroyed`,
     `corsair_battlegroup_destroyed`): "reinforcing", not "rebuilding".
   - **The convoy:** one large Treasury freighter with minimal defenses (the prize; disabled and
     boarded, not destroyed, like the boarding job) and **two fairly tough escort fighters** the crew
     has to dispatch first.
     - **Escorts: 2 × Adder MK8** (recommended 2026-11-22). The toughest stock Adder: 50 shields,
       900-unit front beam, fast turn, so they read as fighters (fighter radar trace) but not as the
       Adder MK5 the crew meets on every patrol and job. Stock hull is only 50, so raise it to ~100
       (and tune) for "fairly tough"; two of them against one Light Freighter is a real fight. Not a
       Phobos/Atlantis: those are the battle groups' and patrols' warships, and too slow to be escorts.
     - **The prize: an Equipment Freighter 5** (stock: hull 100, shields 50/50, no weapons, evasion AI,
       the largest transport model; NOT the Jump variant, which could jump away). Give it one weak rear
       beam for "minimal defenses". Callsigns in the Concord's style, e.g. CTS *Tithe* (Treasury) with CNS
       escorts.
     - **The run** (decided 2026-11-23): the transport **keeps going at 7.5U a minute** (125 units/s,
       a quarter of warp 1) whatever happens; the fighters peel off to engage, but the transport does not
       stop or turn to fight. To slow it the crew has to **hack and/or shoot its impulse drive**, then
       disable and board it. Lumen to Sentinel (59U) takes **about 8 minutes**: the intercept window. The
       crew catches it easily at warp 1 (30U a minute). (First set at half warp, 15U a minute, ~4 min;
       slowed the same day for a roughly 8-minute intercept.) Implementation note: run it on
       *impulse* set to that speed (script-driven, like the Corsair guide), not on a warp drive, so that
       hacking or damaging the impulse system actually slows it (EE scales impulse by the system's
       health and hack level; a warp drive would ignore an impulse hack). The escorts need at least the
       same speed to stay with it. **Tune in a playtest** (decided 2026-11-23): during the intercept the GM
       screen has **Transport faster / Transport slower** buttons (and shows the current speed), so the run
       can be adjusted live.
     - **Getting the cash** (decided 2026-11-23): the transport carries **four cash boxes of 3,000 cr**.
       **Disable and board** is the intended way (the boarding job's and the Meridian's mechanic): all four,
       **12,000 cr**. **Destroying the transport** is a partial success: its debris holds **three** boxes to
       pick up (**9,000 cr**; the fourth was lost in the explosion), as `Artifact` pickups like the Ledger's
       data cores. Letting it reach Sentinel loses everything: see "one chance" below. Short of the price
       (9,000 vs 10,000; or vs 15,000 without the archive), the crew makes up the rest on the job boards
       (more lucrative small missions may come later).
     - **Disabled means** (decided 2026-11-23: "harder" than the Meridian's hull < 25% or impulse < 30%):
       **impulse under 10%** *and* a second hackable system. Options:
       (a) **rear shield** under 10%: "engines dead and the shield down, so you can board" (shields block
       boarding; the rear arc faces a pursuer; hack or shoot it); (b) **maneuvering** under 10%: it can no
       longer steer, dead in space; (c) **reactor** under 10%: no power anywhere, the most work.
       **Decided (2026-11-23): (a) the rear shield**: it explains why boarding needs it, Relay can hack it while Weapons work on
       the engines, and the crew can also shoot it down, so a crew bad at hacking still has a way. **Revised
       2026-11-23:** a system is down when Relay's hacking screen shows it **90% hacked** or Science shows its
       **health under 10%** (the numbers the crew can see; real power was invisible and a hack alone never
       got it under 10%). Both at once: divide and conquer. Until it is disabled the ship can't
       be boarded; the impulse drive slows it as it falls (EE scales impulse by the system's power).
     - **Then home to Hob's Landing** with the cash: see "Delivering the cash" below.
     - **Insider intel in the briefing** (decided 2026-11-23): the Works give a detailed, insider-style
       rundown of the three ships, not exact stats but a real sense of what the crew is up against:
       speed, hull and shields, armament, and how each behaves (the escorts will come for you; the
       transport will not stop, so go for its engines). Draft, to tune with the numbers:
       - CTS *Tithe*, Treasury transport: "a big, slow-turning hauler, armoured like a vault and about as
         nimble. One small beam aft to discourage tailgaters. It won't stop for anything: steady speed, all
         the way to Sentinel. Kill its engines and drop its rear shield and you can board it. Blow it up
         and you'll be picking cash boxes out of the wreckage, if they survive."
       - Two CNS escort fighters: "fast, well shielded for their size, a heavy forward beam each. They
         hunt in a pair and they'll break off the convoy to come for you. Don't let them pin you while
         the transport gets away. Their sensors reach about 15U: sit inside that without a good code and
         they'll see you."
       The same intel goes into its **own** Science database entry (decided 2026-11-23), e.g. Mission Briefings →
       "Convoy intel: CTS Tithe", separate from the Lullaby entry: the three ships and the escorts' 15U
       scan range, written (as the beacon briefing does), so Science can check
       it against their own scans at Lumen Exchange.
   - **Getting into position: the fake transponder** (idea 2026-11-21; **made by the Works' engineers**,
     not Rezkov, decided 2026-11-23). Sending them off, the chief
     engineer: "Your crew has all the skills to pull this mission off, but the Concord is really on
     the lookout for the Magpie. Our engineers can make a fake transponder that should be able to
     work for long enough for you to pull it off. Just act normal and don't run from any patrols."
     - **What it is for** (decided 2026-11-23): getting close to the convoy **while it waits docked at
       Lumen Exchange, to scan it before it leaves**. Once the run starts the crew is fighting anyway and
       the gig is up. (The 2026-11-21 idea, fooling Concord shakedowns, is dropped: ambient patrols are
       off during the heist, and so is the `PROX.standingFor` hook it needed.)
     - **One button, one use** (decided 2026-11-23): **"Change transponder"** on Engineering (and
       Engineering+). The swap is immediate and starts a **10:00 countdown visible on Engineering** (a
       custom info line). No "Restore transponder": the premise is that the code works because of the
       Concord's rotating encryption keys, so switching it on and off makes no sense. At zero the key has
       rotated and the code no longer checks out.
     - **Without a valid code** (decided 2026-11-23): the escorts' **scan range is 15U** (scripted: a
       distance check on the escorts, not EE's own radar). A player ship inside it without a valid code
       before departure is spotted, and the escorts come out to fight it. **The convoy still leaves on
       schedule and the battles still happen**: the crew just has to dodge or fight its way to its scans.
       The transponder is the "cloak" that lets them sit inside 15U unseen; a crew without one stays
       outside 15U until the run starts. The briefing gives the 15U figure so the crew knows the line.
     - **The first time the escorts spot the ship** (decided 2026-11-23; with no code, or when the code
       lapses inside 15U) they hail it with a warning, as if they know the ship by reputation: "We see you,
       Magpie. Head the other direction or you are in for trouble. This is a fight you cannot win." (the
       ship's own name). Once only; after that they come out to fight it.
     - Don't change the ship's callsign: per-ship records are keyed by callsign, and a rename would save
       the record under the fake name. Primary ship only.
   - **A scheduled run, not a proximity trigger** (decided 2026-11-23). At the briefing in Hob's Landing:
     a big one-time transfer **leaves Lumen Exchange in 15 minutes** (decided 2026-11-23; was 30). That
     starts an objective with a **countdown to departure** (the per-job countdown pattern: a "Time left
     m:ss" line on Relay and Operations, at most 20 characters). Hob's Landing to Lumen Exchange is ~249U:
     ~8.3 min at warp 1, ~4.2 at warp 2, leaving ~7 or ~11 minutes to pick an ambush point and
     **pre-scan**. The 10-minute fake code can cover most of that wait. The
     convoy **waits docked at Lumen Exchange** (decided 2026-11-23), where the fake transponder lets the
     crew come close enough for Science to scan the escorts and the transport; fast probes can watch the
     lane. At zero the convoy undocks and runs to Sentinel whatever the crew is doing.
   - **One chance** (decided 2026-11-23): this is a **one-time, bigger transfer** to get ships built to
     replace the Concord's Boneyard and Corsair losses (if they happened; "reinforcing" otherwise). Miss
     it or let it reach Sentinel and the heist is over: there is no later run (destroying it still leaves
     the three cash boxes). Whatever the heist leaves short, the crew **pays from its own credits**, earned on the job boards (decided
     2026-11-23); until it can, the beacon is stalled. Something else may be set up later.
   - **Ambient Concord patrols** (decided 2026-11-23, revised 2026-11-24): normal until 5 minutes before the
     convoy leaves, then suspended (`PROX.suspendZone`) until the heist ends; then a chase (`PROX.chaseZone`:
     a patrol every 30 s, up to 4 per zone) until the Magpie is out of Concord space, then normal. The danger is the arc's own: the escorts, then the response force.
   - **Real battles, one or two:** (1) the intercept itself, the two escorts then the freighter;
     (2) the way home: **a chase of proximity intercepts every 30 s** until out of Concord space (2026-11-24); more after the
     next playtest, once the user has seen how crews handle the Ledger arc's Audit Service stop. Options
     kept for then: Concord forces that
     sortie from Sentinel and Lumen and chase the crew out of the Core (`BATTLE` waves, combat warp
     jammers); a picket line to slip past or break through at the edge of the Escrow Marches or the
     Arbiter Line; a jammer stop like the audit fleet's; or nothing beyond the convoy fight.
   - **The haul:** **12,000 cr** boarded, **9,000 cr** from the wreck. **Concord standing: −800 if the
     transport survives (boarded), −1,000 if it is destroyed** (decided 2026-11-23). No Audit Service.
   - **Delivering the cash** (decided 2026-11-23): the money **counts only when delivered to Hob's
     Landing**. Taking it starts a **15-minute delivery countdown** (objective line, e.g. "Deliver by
     14:59"). Docked there, the crew gets the cash as credits and a button **"Deliver 10,000 cr to the
     engineers"** (15,000 without the archive; offered while they can afford it); the rest is theirs.
     Not delivered in time: the arc stays open, the crew's **Independent standing is set to −100**,
     whatever it was (decided 2026-11-23), the Works pester them for a while (port news at Independent
     ports) for **30 minutes**, and then the arc ends without the beacon (decided 2026-11-23). **A late
     delivery is accepted** during those 30 minutes, and the messages push for it: they try to **shame
     the crew into bringing the money in** (e.g. "Mara Quill says the Works are still waiting on the
     Magpie. Twenty years those people have been Hollow, and the Magpie is sitting on their cure money.").
   - **The way home** (decided 2026-11-23): **just the ordinary proximity intercepts for now**: once the
     crew has the cash, the arc resumes the Concord PROX zones it suspended, so the Core, Arbiter Line and
     Escrow Marches patrols are back on the way out. More may come after the audit playtest.
   - **Who the escorts care about** (decided 2026-11-23): **only the Magpie** (the arc ship). Another
     player ship is just another Independent ship: the escorts ignore it but defend themselves. Once
     they have spotted the Magpie they keep fighting it.
   - **Losing the Magpie** during the heist ends the one chance (decided 2026-11-23).
   - **Numbers** (decided 2026-11-23): start with the planned ones (escorts Adder MK8 with hull ~100;
     the transport an Equipment Freighter 5, hull 100, shields 50/50, one weak rear beam) and playtest.
   - **The fake code's countdown** on Engineering reads like **"Code valid 9:59"** (decided 2026-11-23).
   - **The arc ends at payment** (decided 2026-11-23, playtest; replaces a 10-minute build): "These
     credits will get us what we need, but it is going to take some time. We'll reach out again when we
     have results." `hob_arc_done = "funded"`. Lullaby is picked up in a **later mission** (to plan),
     which owns the beacon-ready state the Maw finale needs.
   - **Aftermath rumors** (decided 2026-11-23): news of the robbery in the shared aftermath list
     (`missions/_aftermath.lua`), tied to Concord instability (e.g. the Fleet Yard's rebuild stalled for
     want of pay, questions in the Senate about a Treasury convoy lost inside the Core).
   - **GM helpers** (decided 2026-11-23): **Transport faster / slower**, **Depart now**, **Disable
     transport**, **Kill escorts**, **Give cash**.
   - **The Escrow Marches** (built 2026-11-23): a permanent Concord region south of the Core and the Arbiter
     Line, centre (-155, 32), radius 72, closing the gap where they met and stopping ~3U short of the Cinder
     Fields; patrols and shakedowns as on the Arbiter Line. Sentinel Fleet Yard stays in the Core (the
     smaller region wins), but a crew leaving it to the south now crosses Concord space all the way to the
     Cinder Fields: the escape after the heist runs through it.
   - **Sentinel Fleet Yard moved** (built 2026-11-22): 25U south, to (-159, -22), now 59U from Lumen
     Exchange (~8 min at convoy speed; it was 38U, ~5 min). The Concord Core's radius went 55 -> 66 so
     the yard is still in Core space. The optional Arc 6 uses Sentinel; a robbed payroll fits it.
3. Pay at Hob's Landing: the arc ends `funded`. Lullaby is picked up in a later mission.

Open: hull and speed numbers for the convoy (playtest).

---

## One-off contracts — PLANNED (2026-11-24)

Two money jobs for the stretch before the Lullaby pickup, inspired by Firefly, Andor and The
Mandalorian. Each is a small one-time arc for the primary ship (`missions/<id>.lua`, a GM guide, a
test), started by a [SPECIAL] contract on one port's board, with seed rumors from the moment it is
available. The job board stays open (`locks_jobs = false`). Defaults taken where the user did not
change them: the payouts below, a clean crew at Ostia pays for being seen, a 15-minute spoil timer,
one-time only.

### Cold Chain (`coldchain`) — BUILT 2026-11-24 (details: `docs/GM_COLD_CHAIN_MISSION.md`)

**Premise.** A fever is spreading through Tamsin Hollow, the farm depot that feeds half the Border.
The cure exists, but the only stock is in the Concord's medical depot at Ostia Highport, and the
Concord won't release it to an Independent port.

**Trigger.** The Hob Works funded (`hob_arc_done = "funded"`: fake transponder codes are on sale),
then a few board jobs. It is the first job built around the codes.

**Seed rumors** (priority 3, Independent ports, from the moment it is available): the fever ("Tamsin
Hollow's turning ships away. Some fever in the farm crews."), the cure ("The Concord's got the cure
sitting in a depot at Ostia, they say. Not for Rim folk."), the doctor asking for help.

**Hook.** A [SPECIAL] contract on Tamsin Hollow's board, "Medical run: Ostia Highport". Taking it opens
a short brief from the depot's doctor, **Dr. Nell Varga** (new, with a Science DB profile): the depot's
release orders are on Ostia's own systems; dock, have Relay break in, and the serum is loaded as an
approved order. "If they see who took it, they'll come for you. If they don't…"

**Phases.**
1. `approach`: fly to Ostia Highport (about 166U from Tamsin, deep in the Concord Core). A wanted crew
   needs a fake code to get within the port guard's 5U; a clean crew does not, but see 3.
2. `lift`: docked at Ostia, Relay hacks the port itself (a station's shields are hackable systems)
   to 75%, the hacking job's bar. Only a hack completed while docked counts (Relay could hack it from
   range). The release order goes through and the serum is loaded.
3. Who saw it, decided at the moment the serum is loaded:
   - a fake code running: the theft is put down to "an unknown freighter": no Concord standing loss,
     no chase;
   - no code: the Magpie is identified: Concord −300, and the Concord zones go into the 30-second
     chase (`PROX.chaseZone`) until it is out of Concord space.
4. `run`: a spoil timer on Relay, "Serum good for 14:59", back to Tamsin.
5. Delivery at Tamsin Hollow: in time, 3,000 cr and Independent +150; spoiled, 1,000 cr ("some of it
   is still good").

**Fail.** The Magpie lost with the serum: the job ends, and Varga's last line goes into the port news.

**Extras.** Achievements: "Cold Chain" (in time) and a hidden one for a clean lift with a code running.
Science DB: the fever. Aftermath rumors: the Concord depot theft.

**To verify when building:** a station's shield hack level (`components.shields.front_hacked_level` /
`rear_hacked_level`) rises from Relay's hack and is readable from Lua; a wanted ship can dock at a
Concord port (factions are not enemies; only the guard reacts).

### The Bounty (`bounty`) — BUILT 2026-11-24 (details: `docs/GM_BOUNTY_MISSION.md`)

**Premise.** **Pell Ashby**, the bookkeeper of an Independent shipping guild, disappeared with the
guild's payroll. The guild posts a bounty: alive, no exceptions. His side, which comes out later: the
guild had been skimming its own crews' pay for years.

**Trigger.** Boarding jobs unlocked (1,000 cr of upgrades) and Rezkov over; before or after the heist.

**Where.** Out of the way: the bounty is posted at **Dustmote Salvage** (Thresh's scrapyard and black
market, on the far east of the Rim), and Ashby hides in the **Deep Shroud**, the biggest nebula (42U,
with the black hole and the rift in it). **Seed rumors** (priority 3, Independent ports) get the crew
there: a guild bounty on a bookkeeper, posted at Dustmote; a ship seen running into the Deep Shroud.

**Phases.**
1. `hook`: a [SPECIAL] contract on Dustmote's board, "Bounty: Pell Ashby, alive". Thresh adds the
   trail: Ashby's ship went into the Deep Shroud.
2. `hunt`: **Long Odds** and two escorts are somewhere in the Deep Shroud, which blinds long-range
   radar. Science finds them with probes and scans; once found, they run.
   - **Long Odds is tough** and must be taken alive: it cannot be destroyed. It is disabled by the
     heist's rule (impulse and rear shield both down at once: 90% hacked or under 10% health).
   - **Two escorts**, less tough, can be destroyed.
3. `capture`: Long Odds disabled, the crew docks: Ashby is aboard. The escorts, if any are left, break
   off.
4. **His offer.** In the brig he asks to talk. He has moved the payroll into crypto credits and
   memorized the keys: "The Independents can probably beat it out of me, but none of us want to see
   that happen..." Two replies:
   - **"Take him in."** Deliver to Dustmote Salvage: 3,000 cr, Independent +100.
   - **"Hear him out."** He offers 4,500 cr of it to be dropped at **Saint Brennan's Mission** (neutral
     ground, where the order shelters him): 4,500 cr, Independent −150 (the guild hears).
5. Delivery at the chosen port ends it.

**Fail.** The Magpie lost with Ashby aboard: the contract is void.

**Extras.** Hidden achievements: "Bring Him In" and "Everyone Has a Price". Science DB: the bounty
notice, then Ashby's side of the story. Aftermath rumors by choice (the guild's books opened, or
"Ashby was seen at Saint Brennan's").

**Later (kept, not built now):** a rival bounty hunter (Cass Dunmore in the Last Word) who hails on the
way to the drop: "Hand him over and nobody gets hurt", fought or bribed (1,000 cr).

**Numbers for playtest:** Long Odds' template, hull and shields (tough: something like a Phobos T3
with more hull); the escorts (two lighter ships, e.g. Adder MK5s); how fast they run once found.

### The Holdout (`holdout`) — BUILT 2026-11-24 (details: `docs/GM_HOLDOUT_MISSION.md`)

**Premise** (The Mandalorian's "Sanctuary", Seven Samurai). The Shroud Raiders mean to take Breaker's
Claim, a mining camp on the southern edge of the Shroud, for good. Foreman Ines Calloway hires the crew
to stand with the camp through the raid. Just a fight for now: no negotiation.

**Where.** **Breaker's Claim**, a new permanent Independent port (`verse/drift.lua`, 80, 27) on the
rocks south of the Shroud, in the Rim. The raiders come out of the Shroud's nebulae from two gates
about 19U north.

**Flow.** `hook` (seed rumors at Independent ports; docked at the Claim, Calloway's [SPECIAL] offer,
two pages) → `defend` (a minute to get in position; three waves, the next 45 s after the last raider
of a wave is gone; half of each wave goes for the Claim, half for the Magpie; the Claim reinforced to
500 hull with two cutting lasers) → `done`: **defended** (3,000 cr, Independent +150), **fallen**
(the Claim's hull at 15%), **lost** (the Magpie).

**Trigger.** Rezkov over and 1,500 cr of upgrades (a ship with some fight in it).

**Later (kept, not built now):** negotiating with the raiders (half the ore for a peaceful leave).

### Ice Haul (`icehaul`) — BUILT 2026-11-24 (details: `docs/GM_ICEHAUL_MISSION.md`)

**Premise.** Hob's Landing's water reclaimers are failing; a comet broke up passing Kestrel. The
water office pays the crew to tow the biggest piece home. A short job that tried out the **tow line**
(the engine's orbit component, `setOrbit(ship, 0)`); since 2026-11-25 two raiders come for the ice when
the line first goes on (`TOW.intercept`).

**Flow.** `hook` (a seed rumor; docked at Hob's Landing, the water office's [SPECIAL] offer, two
pages) → `haul` (the ice drifts round Kestrel, 16U out; within 2U Engineering attaches the line, the
ice trails 1.5U behind, moving it drains up to 3 energy/s; it holds at half of warp 1 (warp power ~50%, Science reads the tow speed), faster snaps the line) → `done`: **delivered** (the ice within 4U
of Hob's Landing: 2,000 cr, Independent +75), **lost** (the Magpie).

**Trigger.** Rezkov over.

Built since: the tow job on the board, and the raiders.

### Thin Air (`thinair`) — BUILT 2026-12-19 (the user: a Firefly "Out of Gas" kind of mission; details: `docs/GM_THINAIR_MISSION.md`)

**Premise.** A charter fare across a long empty stretch, paying well over the odds. Halfway, the reactor's power bus
fails: every system limps along on a trickle (5%), the warp drive is dead, and the air scrubbers on the same bus fail.
The nearest yard with a bus regulator is too far for a dead ship, but not for its launch. Some of the crew take the
launch, fly to the yard, buy the part with the ship's money and race back before the air runs out on everyone who
stayed aboard. Halfway there, a towing outfit finds the dark ship and wants to know why it is sitting still. Its own
story and names (not the show's): the part is a power bus regulator, the yard is one of the Drift's ports, the
towers are the Drift's own recovery outfits.

**Trigger.** The primary ship has a launch: the shuttle bay or the heavy frame, and its launch alive this session
(`RT.SHUTTLE.of(ARC.player())`); Rezkov over; then 2 board jobs. One-time (the user, 2026-12-19).

**The fare (it looks like a passenger job, but pays like a charter).** A priority-3 seed with `ensure` on one port's
board, not tagged [SPECIAL]: a passenger fare whose route crosses open space with no port near its middle (picked from
the universe: the longest legs between ports, the breakdown point at least 40U from any port; e.g. Port Vesper to
Ostia Highport the long way round, or Halcyon Rest to Breaker's Claim). It pays a good deal more than the board's
fares, so the crew takes it (the user, 2026-12-19): about twice a passenger fare, "a party who wants to travel quietly
and pays for it". Its clock is long (about twice the board's for that distance) and **keeps running** through the
breakdown: a crew that dawdles delivers late (half the fare). Needs `JOBS.build("passenger", ...)` (the passenger job
has no hand-built form yet: add `M.build` like delivery's).

**Flow.**
`hook` (the seed on the board) → `transit` (the fare taken; past the route's halfway point, out of sight of ports,
**the breakdown**) → `stranded` (the run for the part; the towers come) → `fit` (the part aboard) → `done`.

- **The breakdown: the power bus (the user, 2026-12-19: every system at 5%, the warp drive dead).** Engineering's
  alarm, a bang, the lights flicker. Every system gets a health maximum of 5% (`ship:setSystemHealthMax(system,
  0.05)`): reactor, beams, missiles, maneuvering, impulse, jump drive, both shields; and **warp 0**. The repair crews
  cannot lift a maximum (a damaged system they could). What that does: the ship **creeps** (impulse 5%) and **turns
  very slowly** (maneuvering 5%), so it can inch a beam arc round or crawl to look alive; its **shields and weapons are
  nearly useless**, so it cannot win a fight on its own; the **reactor's trickle** makes energy scarce (Engineering
  chooses what little to run). What is not a system keeps working in full: **Science's scans** and **Relay's comms,
  probes and hacking**: the crew's real tools while stranded. The diagnostic in the log names the part and the yard
  that has one (the nearest port with a shipwright, chosen at the breakdown, 45-60U away: at the launch's warp 1, 30U
  a minute, about two minutes each way). The passengers' chatter turns anxious.
- **The air.** A life support countdown, `LIFE_SECS` (default 10 minutes), on every console of the ship (custom info,
  Engineering's in big type) and in the log at 5, 2 and 1 minute. It slows when Engineering cuts the load (the less the
  reactor feeds, the slower: crawling and firing cost air), and it is the whole ship's air: it counts for everyone
  aboard, the passengers included.
- **The run.** One or more of the crew take the launch (its own Helm, Weapons and the rest, or Single Pilot): the
  players choose how to split themselves between the two ships, so both can be worked as hard as the crew can manage
  (the user: "more than one player can take the launch if we want to squeeze performance"). At the yard the launch
  docks and the yard's new comms option sells it the regulator for credits from the ship's account (the launch shares
  it: `RT.credits(launch)` is the ship's): a price with one haggle, more for a rush job, refused when the ship cannot
  pay (the GM can lend). The part rides home in the launch's hold (`RT.toHold`): docking back hands it over.
- **Fit.** Engineering fits it: a 30 s task with a readout on Engineering (the coupler's pattern; the reactor is on its
  trickle, so not "power to 100%": hold the reactor's coolant and power steady while the bus comes back). Every
  system's maximum goes back to 1, warp included; the air stops falling and recovers.

**The towers (a salvage crew; the user, 2026-12-19).** When the launch is **halfway to the yard** (too late to turn
back with nothing), a recovery outfit drops out of warp near the dark ship: a tug and one or two armed escorts,
named from the tow job's deck of outfits (`TOW.INTERCEPT_NAMES`, dealt by `RT.pickName`, so the same names never
turn up twice in a row across the two: "Jake's Towing & Salvage", "Lien Machine", "Possession Is Nine"...). They are
not hostile yet. Their captain hails: "Saw you sitting dark out here. Everything all right over there?"

- **The bluff: cat and mouse over comms.** They suspect the ship is disabled; the crew must convince them it is not.
  A **suspicion** score (0-100, starting about 40) decides it; the captain's lines show it ("Uh huh." / "Funny, your
  drive's reading cold."). It rises while the ship sits still (they watch: every 30 s it has not moved), when they
  scan it and see the shields down (once), with a weak or repeated answer, and when Relay is silent too long. It
  falls with a good answer, each once: "Running a cold drive test, leave us to it", "Our escort is two minutes out"
  (better with a Concord or Corsair ship within 20U, PARLEY's bluff odds), a Relay stall in the Concord stop's style,
  or a threat ("Our guns are hot") that lands only if their ships sit inside the crew's beam arcs (the ship turns too
  slowly to cover them quickly: Helm, Weapons and Relay together; at 5% the guns could not back it up, so it is a pure
  bluff). Creeping helps: a ship that is moving, however slowly, does not count as sitting still. The crew may also
  **ask for the part** ("You wouldn't carry a bus regulator?"): that gives it away at once (suspicion 100), the price
  for a chance at a closer part (see the drop).
- **At 100 they move in to tow.** The escorts open fire to break the ship down, not to kill it (they stop at about
  40% hull); the tug closes and puts a tow line on (the engine's orbit component, as `TOW` uses, or a drag each tick)
  and hauls the ship away toward their yard (Blackwater or the Deep Shroud) at a crawl. The line breaks if the tug is
  destroyed (in practice by the launch: the ship's own guns are at 5%), or if Relay **hacks** its impulse or
  maneuvering to half: a reason to hack. A ship towed far away is harder for the launch to reach, and the countdown
  keeps running.
- **If the bluff holds** until the part is fitted and the ship moves, they give up: "Huh. Guess you're fine. Fly safe."
- **The tug carries a regulator.** Destroyed, it drops one (`PICKUP.spawn` with `goods`): it lands by the wreck, out of
  the dead ship's reach; only the launch can collect it. Picked up and docked before the fix: the fix without the
  yard. Picked up after the fix, Relay's log says "Good to have a spare one of these..." (flag `thinair_spare`).

**Done:** *saved* (the fare delivered on time: the charter fare, a tip from shaken passengers, Independent standing);
*saved late* (delivered after its clock ran out: half the fare); *towed* (the tug reached its yard with the ship: a
ransom); *out of air* (the crew aboard die: below).

**When the air runs out, the crew aboard die (the user, 2026-12-19).** No other way out: only the yard's regulator or
the tug's (the user: no stripping the launch, no passing freighter). At zero the ship goes dark for good: everyone
aboard, crew and passengers, is lost, and the ship with them (destroyed: the usual loss, `RT.chargeLoss`, half the
ship's credits). Whoever is out in the launch survives and limps home; the next session the campaign's name comes
back on a new hull (`RT.promotePrimary`, as any lost primary ship). The passengers' deaths are news (an `M.news`
rumor). Towed off before that: the outfit reaches its yard, restores the air (a dead hull is worth nothing to them)
and names a ransom (up to the ship's half); the fare is lost.

**The regulator's page in the ship's manual.** At the breakdown Engineering's diagnostic adds "Power Bus Regulator"
under the ship's systems section (`SCIDB.SHIP_SYSTEMS`, "Magpie Systems", built 2026-12-19): what it does, why the
ship dies without it, and the yard that sells one (not before: a crew cannot buy a spare in advance and skip the
scene). After the fix it gains "Always keep a spare aboard", and, with the tug's spare collected (`thinair_spare`),
"A spare is stowed in the hold".

**What it needs outside the arc.**
- **The launch in arc dialogs.** Arcs talk only to the primary ship (`ARC.isArcShip`, `ARC.comms`, `ARC.docked`), and
  the launch is its own ship. Add an opt-in: the primary ship's own launch counts as the arc ship for a dialog that
  asks for it (`ARC.comms(fn, other, {craft = true})`, `ARC.docked(src, tgt, msg, {craft = true})`), so no other
  arc changes. The shipwright's refusal ("We fit the ship, not its launch") stays: the regulator is the yard's
  counter, not an upgrade.
- `JOBS.build("passenger", ...)` (above), with a time limit the arc sets.
- The breakdown uses the engine's `ship:setSystemHealthMax(system, max)`: 0.05 for "reactor", "beamweapons",
  "missilesystem", "maneuver", "impulse", "jumpdrive", "frontshield", "rearshield", and 0 for "warp" (bound in EE's
  `scripts/api/entity/spaceship.lua`, checked 2026-12-19); every maximum back to 1 when the part is fitted. (The user,
  2026-12-19, chose this over an earlier draft that killed movement, turning and shields outright and left weapons
  whole: at 5% the ship still creeps and turns, and its guns cannot win the fight. A playtest check: how a 5% reactor
  feels, and whether 5% is the right trickle.)
- An NPC towing a player ship: new (TOW tows things behind a player ship); the orbit component may serve, else a
  scripted drag.

**Tuning.** `LIFE_SECS` 600; every system's maximum `TRICKLE` 0.05 (warp 0); the yard 45-60U away; the regulator 400-600 cr (rush +200); the fare about twice a
passenger fare, plus a 300-500 cr tip when saved; the towers arrive at the launch's halfway point; suspicion starts at
40, +10 per 30 s still, +20 for the shields scan, -15 to -25 for a good answer; escorts break off at 40% hull. The run
should be tight but doable for a crew that moves at once: launch, two minutes out, dock and buy (one minute), two
minutes back, dock, fit 30 s, leaving three or four minutes; the towers make it harder, the dropped part easier.

**Test.** `tests/arcs/thinair.lua`: the seed on the board (paying over a normal fare); the breakdown past halfway
(every system's maximum 5%, warp's 0, Science and Relay unaffected, the countdown on); the launch flown to the yard and the
part bought from the ship's account; the towers at the launch's halfway point; the bluff (suspicion up while still,
down with an answer, 100 when the part is asked for); the move-in and the tow line, broken by a hack and by the tug's
destruction; the dropped part collected by the launch, before the fix (the fix) and after it (the spare's log line);
the fit; the regulator's page (added at the breakdown, the spare advice after the fix); *saved*, *saved late*,
*towed*, *out of air* (the ship lost, the launch's crew alive).

**Decided (2026-12-19).** The towers are the complication; out of air kills everyone aboard (the ship lost); no way
out but the yard's part or the tug's; one-time.

---

## Arc 5 — Maw Arc (finale) — BUILT 2026-12-01 (`ee/ragtag/missions/maw.lua`, GM guide `docs/GM_MAW_MISSION.md`)

What was built follows "Decisions made (2026-12-01)" below; the original plan is kept for its history.
(Revised 2026-11-21: a broadcast station, not a warhead.)

**Premise.** The Hollow are the Pale Sun colonists, changed by the Concord's Ashgrave Synthesis
compound. The archive's Phase II reversal is a broadcast at a documented frequency that induces
dormancy within range (the Synthesis entry already says *broadcast, in range, 90 s*). The Works'
beacon (Arc 5a) is that broadcast as a station. The crew carries it into the Maw, deploys it, and
defends it while it takes effect.

**Why the station replaced the warhead (2026-11-21):** it matches what players have already read;
it drops the riskiest engine work (EMP hit detection on a hull, wormhole timing); every thread gets a
defensive role; it reuses BATTLE and the Annex's hold-a-station timer; and the fight gets quieter as
the cure works, which keeps "the Hollow are people" honest. Removed: the EMP rack (`maw_warhead`), the
rift entity, the wormhole exit and the second-warhead rule.

**Shape:**
1. `hook`: Lastchance (stationmaster **Marit Sauvola**, whose parents stayed on a Pale Sun colony)
   calls for the crew once the beacon is ready. Sauvola asks the question the arc is about: *"Can you
   bring them back?"*
2. `staging` (Lastchance): the beacon is loaded (or delivered from Hob's Landing); Kael's intel (if
   `kael_alive`, through Rezkov) on where to deploy and what will come; the Corsair wing joins if
   `corsair_ally`. Restart point for every failure.
3. `approach`: suspend the Maw PROX zone and replace its garrisons with the arc's own. Science scans
   three EM anomalies to find the collective's focus: deploying near it makes the broadcast stronger
   and faster; deploying short of it works, more slowly.
4. `deploy`: the beacon unfolds (a held operation, the Annex pattern).
5. `defend`: the broadcast ramps up. Hollow waves come at the beacon; as it strengthens, Hollow
   ships go dormant (`Derelict`, idle) in widening rings, so the fight gets quieter as it works. The
   Corsair wing and, if `boneyard_drone_flip`, the Relic Active drone wing help defend. Beacon
   destroyed = fail, restart `staging` (the Works rebuilds it at a cost).
6. `aftermath`: Sauvola on comms. If `ledger_evidence`, Rezkov releases the Containment Ledger and
   it is transmitted to every station (from the beacon or Lastchance). Kael, if alive, heads for
   Ostia with it (the optional Arc 6 hook). Resolve.

**Superseded in part (2026-12-01):** the sneak replaces approach/deploy/defend, the Ledger's transmission is its
own later mission, the Lullaby is picked up at Hob's Landing, and failure keeps the arc open (a new Lullaby for
5,000 cr). Sauvola no longer hooks the arc: her "Can you bring them back?" ends her own side mission, The List.
See "Decisions made (2026-12-01)" below.

**Thread effects:** Ledger (`ledger_evidence`) — the transmission and the two best endings;
Corsairs (`corsair_ally`) — the escort/defense wing; drones (`boneyard_drone_flip`) — a defense
wing; Kael (`kael_alive`) — deploy intel and the Arc 6 hook. Concord is absent from the climax.

**Endings** (flags + a Hollow kill tally via `RT.onKill` through approach–defend):

| `ledger_evidence` | Hollow destroyed | `maw_arc_done` | Ending |
|---|---|---|---|
| yes | ≤ threshold (tune; ~6) | `"liberation"` | The Pale Sun wakes up human; the cover-up is public; Concord in crisis |
| yes | > threshold | `"mercy"` | The truth is out, but the Pale Sun is mostly a graveyard |
| no (ledger lost) | any | `"quiet"` | The Hollow are dormant; Concord calls it a "stabilisation"; only the crew knows |
| beacon destroyed / ship lost | — | unset, restart `staging` | the Works rebuilds the beacon (cost TBD) |

- SCIDB: unlock `maw_full`; rewrite the Hollow / Maw entries after the broadcast.
- Rep: Independent +500 on any success; Concord −500 (liberation/mercy), −200 (quiet); Corsairs
  +200 if the wing flew. Credits 1000.
- **World after**: Hollow garrisons spawn as dormant hulks; the Maw PROX zone is off; region danger
  3 → 1; the Maw station becomes Independent and dockable; on `liberation` Concord shakedowns in the
  Core stop. Rumor category `MAW_DONE`.

**Trigger**: upgrades ≥ 1500 AND Lullaby picked up (the later Lullaby mission; `hob_arc_done = "funded"` first) AND `ledger_arc_done` (any) AND
`corsair_arc_done` (any), `not_flagged = {maw_arc_done}`.

---

## The finale: the Broadcast and the capital — DECIDED 2026-12-03 (to be built after the Maw playtest)

The Maw wakes the Hollow; the campaign ends when the Drift learns why there were Hollow at all, and the
Concord splits over it. Two arcs and two one-offs, decided with the user on 2026-12-03 (answers in brackets).
This replaces "The Concord's fracture" and reshapes Arc 6 below (whose wings and big fleet are dropped).

### Before them: two Concord heavy-ship one-offs [two; open early; the crew must fight, not run]

The capital is a long, hard fight. Until now the crew mostly runs from the Concord or fights beside allies.
Two one-off contracts (the Cold Chain / Bounty pattern: a hook rumor, one job, a GM guide) teach them to
fight one heavy Concord ship and its screen alone. They open early (around Rezkov over and job tier 2, to
be tuned), not after the Maw. **Running must not be an answer**: each is built so leaving means failing
(the objective is the fight, the opponent jams warp, and a fake transponder code does not call it off:
these are orders, not a stop-and-search). Opponents fixed per mission and tuned with the Combat Arena's
tools (BOUT, MATCH, TRIM).

**One-off 1: The Collection** (`collection`, decided 2026-12-03, the user's design; set at Calder's Reach
to spread the wealth: Tamsin Hollow already has Cold Chain). **BUILT 2026-12-03** as refined by the user:
no offer to accept; docking at the Reach springs it: a 20U Concord warp jammer, the Foreman's "bad news",
then one heavy and two lighter collectors, faster than the Magpie, hailing "Stand down and prepare to be
collected", attacking the crew. Authoritative: `docs/GM_COLLECTION_MISSION.md` (the notes below are the
first design).
- **Seeds** (priority 2, the seed tier, Independent ports): low-key rumors that lead to Calder's Reach, e.g.
  "Calder's Reach is having some tax collector problems and could use some muscle." / "The miners at Calder's
  Reach paid their taxes. The Concord says they didn't." / "The Foreman at Calder's Reach is asking which
  crews can handle themselves against a Concord cutter."
- **The hook**: docked at **Calder's Reach** (the refinery on the dead moon Shale; its miners "have long
  memories of Concord surveyors who came to 'assess' their claims": drift.lua), the Foreman (a new
  character, a People entry; the station's lore already names the post) says they have paid their taxes,
  every credit, and a Concord collection crew is on its way **right now** to collect again, by force.
  "[SPECIAL]" reply: help defend the station.
- **The fight**: a Concord collection crew (a heavy and a small screen, tuned with the Arena's tools)
  arrives within a minute or two. **They target the crew primarily** (attack orders on the player ship;
  only once the crew is gone or away do they turn on the station). Fake transponder codes do nothing: the
  crew has declared itself by staying. Standing: the Concord takes it badly (a hit, to be tuned), Tamsin
  and the Independents remember it well.
- **No running**: leaving the station's area (some U) while the collectors are there means they take the
  depot: the mission is lost (the station itself is indestructible as every port: "lost" is a hull line on
  its own, as the Holdout's Claim, or the collectors docking unopposed).
- **Win**: the collection crew destroyed (or broken off at low hull, if a non-lethal end fits better:
  decide when built). Pay from the miners (credits; the Reach sells hull plating, so maybe a discount
  there), the Foreman's thanks; aftermath news.
- **Gate**: early (around Rezkov over and job tier 2). (Rezkov only sends a cover delivery to the Reach:
  no clash.)

**One-off 2**: also "fight, don't run":
- **Customs Cutter** — **CHOSEN and BUILT 2026-12-03**, named **Repo** by the user (`repo`, `docs/GM_REPO_MISSION.md`): sprung by
  docking at Halcyon Rest (a mayday, a call for immediate help); the cutter tows the Grey Heron to Concord
  Station Arbiter with her crew aboard; disable its engines (surrender ends it; no boarding).
  The first idea: a Concord customs cruiser has seized an Independent freighter and is towing it to
  the Arbiter Line. Disable the cruiser (not destroy: the freighter's crew is aboard it) and free the freighter.
- **Picket Breaker**: a heavy and two escorts close a lane the Rim needs; a convoy waits. Clear it.
- **The Tax Run**: a Treasury courier, heavily escorted, carries a payroll the Rim says is stolen.

### 6a. The Broadcast [Kael's deputy if she is dead; the broadcast always works]

Designed with the user, 2026-12-03, and built the same day (`ee/ragtag/missions/broadcast.lua`, GM guide
`docs/GM_BROADCAST_MISSION.md`; the guide is the source of truth for what was built). Below, "Kael" means Kael or, with `kael_alive` false, her
deputy Haddad: the same mission, her lines and her ship differ. Kael's side is **the Republic** everywhere
(text, faction, People entries); the rest of the Concord becomes "the Imperials" in text from 6b on.

**Phases**: `hook` (Thresh's hail) → `meet` (Rezkov's station) → `relays` (three hacks, any order) → `done`
(the broadcast starts). Reporting back at the forward base is 6b's hook, not part of 6a.

- **Trigger**: the Maw done and celebrated (`maw_celebrated`). Once the Magpie has undocked from Hob's Landing
  and is **10U** from it, Thresh hails:
  > "Well, friends, interesting things do seem to happen when you are around. Big things are happening fast
  > now, and the boss wants a word. You know where. Save all of your ship logs from the Pale Sun waking. You
  > might find that a Concord transponder changer will come in handy."

  Objective **"Meet Rezkov"**. **Rezkov's station** appears again at its place in the nebula (~115, -72; the
  Rezkov and Ledger arcs' spot: the Ledger removes it when it ends, and 6a spawns its own, so they never
  overlap). Kael's ship is parked beside it: **CWS Meridian** with Kael, a small Concord courier with Haddad
  (name TBD), both now the **Concord Republic** faction.
- **The meeting** (dock at Rezkov's station). Rezkov:
  > "Welcome, my talented friends. You are probably surprised to see a Concord officer as my guest here. Let
  > me explain. This is Commander Kael. She has a close view of the corrupt Concord leadership. With all the
  > lost Concord ships creating economic and political pressure, things are at a critical inflection point.
  > [evidence lines, below] Kael is here as an ally of ours, interested in seeing the Concord become a force
  > for good in the Drift. She's brought key information about how best to broadcast the damning
  > information we have to all of the citizens of the Concord."

  Then the brief: three broadcast relays, one in each Concord region, away from the main ports, each with an
  armed guard and a rotating laser defence. "And that is where you come in. We need you to sneak through
  Concord lines, hack each of those relays, and initiate the broadcast." Where the relays are and the rest go
  into a Mission Briefing entry (**"The Broadcast"**), and Rezkov says it has been updated. Objective
  **"Hack the relays (0/3)"**. Haddad's People entry unlocks here (only with Kael dead).

  **Lines by outcome** (all variants written; the user, 2026-12-03):
  - *Kael alive*: "This is Commander Kael." / *dead*: "This is Lieutenant Commander Haddad. She served with
    Commander Kael, and she has Kael's files." (and Haddad's first line, under "The deputy" below).
  - *The Rezkov arc ended `concord_won`* (the crew sided with the Concord): Rezkov, dry: "Yes, I know whose
    side you took at Dustmote. So does she. It turns out the three of us wanted the same thing." With
    `data_delivered` / `meridian_escaped`: no remark. `meridian_destroyed`: "I'm sorry about the Meridian. We
    all are. Her deputy came to me." `rezkov_declined`: "You turned Thresh down once. I'm glad you didn't
    twice."
  - *The evidence*, each piece present or missing (`broadcast_strength` = the number present, 1-3):
    - the Ledger (`ledger_evidence`): "I've been holding the irregular accounting information you brought me
      for a time like this," / lost (`ledger_arc_done` = "lost"): "We lost the Ledger's accounts, but Kael
      has enough of her own to show the money moved,"
    - the Boneyard archive (`boneyard_hack_done`): "and the Ashgrave archive shows what the money was for." /
      without it: "Without the Ashgrave archive they'll call it bookkeeping."
    - the Pale Sun testimony: always present (6a needs the Maw done): "and when we combine that with
      irrefutable evidence of the atrocities the Concord leadership perpetrated and hid at the Pale Sun, your
      own logs of the waking, it might be enough of a push to tip things in a much better direction." With
      the Maw's "mercy" ending (many Hollow killed): the same line plus "Not all of them woke. The
      leadership will say that was you. We'll say who put them there."
    - closing line by strength: 3 "It will be enough." / 2 "It may be enough." / 1 "It's what we have."
- **The relays** (`relays` phase): spawned at the meeting. Each is the hacking job's **Defense platform**
  (named "Concord Broadcast Relay <region>", can't be destroyed), six 30° arcs at 5U with 30° gaps, spinning,
  at **2x damage: 20 per hit** (the job's is 10). Hostile to the crew whatever its Concord standing (a
  classified installation), with its **guard**, a different one at each (harder deeper in; tune in play):

  | Relay | Where (U, proposed) | Why there | Guard |
  |---|---|---|---|
  | Arbiter Line | (-40, -70) | between Galen (-75,-52) and the Boneyard, ~40U from Galen and Arbiter | two Phobos-class pickets |
  | Escrow Marches | (-180, 55) | the Marches' far west, ~80U from Sentinel Fleet Yard | one Atlantis X23 |
  | Concord Core | (-175, -120) | behind Lumen, ~60U from Lumen Exchange and Ostia Highport | an Atlantis X23 and a Phobos escort |

  (Check against the map when building: inside its region, clear of stations, planets and the stars.)
  - **Hack** any system to **75%** (the hacking job's rule). Then hailing the relay (no docking) offers
    **"Disable defense lasers"** (its beams off) and, on the first two hacked, **"Upload the broadcast and
    wait for broadcast initiation"**; on the third, **"Upload the broadcast and initiate the broadcast"**.
    Any order: whichever is uploaded third initiates. Objective counts the uploads.
  - **Getting there**: Concord space, patrols at their **normal rate** the whole time, but **no patrol
    spawns near a relay** while it waits to be hacked and uploaded (a PROX no-spawn zone around each, ~20U,
    removed when it is uploaded; `PROX.addExclusion` takes a station's callsign today: give it a position
    and a way to remove it). The guards are the fight at each relay; the flying between is sneaking.
  - **The fake transponder code**: Thresh's tip. **One code in all** (the user, 2026-12-03: "more sneaking
    between battles is not necessarily bad"): the usual rules, one held at a time, bought at the Hob Works;
    nobody in 6a hands out more. Firing on the Concord ends the cover, as ever, so it covers one leg.
- **The broadcast starts** (the third upload) → `done`:
  - The arc ends. The Concord stays hostile as before, at the regular rate.
  - **Rezkov's station moves** to its forward base **~10U from Port Vesper**, with Kael's ship and **one
    Republic escort** (the same entities moved, or despawned and spawned there; the station is the arc's,
    handed to 6b). The briefing said they would: "Rezkov and Kael will set up a forward base near Port
    Vesper. Report there when the broadcast is running."
  - Objective **"Report to Rezkov"** (near Port Vesper). Docking there and reporting is **6b's hook**: the
    final mission is presented.
  - Exports: `broadcast_arc_done` (true), `broadcast_strength` (1-3); news (AFTERMATH, told once): the
    broadcast on every Concord channel, by strength.
- **The Concord Republic**: a new faction (FactionInfo, like the Pit's), friendly to the crew and
  Independents, enemy of the Concord. The Concord faction itself stays the engine's Concord (patrols,
  standing, fines and the transponder are built on it); "Imperial" is a text name from 6b.

  **The deputy: Lieutenant Commander Noor Haddad** (she/her; name proposed 2026-12-03, change freely).
  Portrait: `tools/portraits/portraits.json`, `who = "haddad"` (a different face from Kael's: a different
  person; same navy uniform, a black mourning band).
  - *Who she is*: Kael's analyst and second for eight years, a desk officer, not a pilot. She was ashore at
    Concord Intelligence when the Meridian was lost, holding copies of Kael's files: Kael never sailed
    without leaving a copy with someone she trusted. Since the Meridian she has been reassigned twice and is
    being watched; she knows who destroyed Kael's ship, and does not blame the crew for it as much as the
    orders that put them there.
  - *Voice*: quiet, exact, a little formal; she quotes Kael without saying so. Where Kael was amused, she
    is tired. She keeps her word to the letter.
  - *First line* (Rezkov patches her through): "Lieutenant Commander Haddad. I kept Commander Kael's files.
    She told me that if anything happened to her I would know who to give them to. I didn't expect it to be
    you."
  - *People entry (draft, lock key `haddad_profile`)*: "Concord Intelligence, Special Operations
    Investigations. Commander Kael's analyst and deputy for eight years, and the keeper of her files. A
    desk officer with a reputation for reading everything twice. Since the loss of CWS Meridian she has
    been moved to a records post and is, by her own account, being watched." KV: Service: Concord
    Intelligence; Post: Records (reassigned); Formerly: Deputy to Cmdr. Kael; Reputation: Reads everything
    twice.
  - *Only when the Meridian was destroyed* (`kael_alive` false), and not before the crew meets her in 6a
    (the user, 2026-12-03): no rumors, no People entry, no mention until Rezkov patches her through; her
    People entry unlocks then (`SCIDB.meet`, as Kael's does). With Kael alive she never appears.
- **The broadcast always works**; how many pieces of evidence it carries (`broadcast_strength`) decides **how
  much of the Concord goes Republic (with Kael) and how much stays Imperial**: which stations and ships side
  with whom in 6b. The Pale Sun testimony is the crew's own logs of the waking (no collecting step).
- **Outcome**: the evidence airs; the Concord begins to split (rumors, news, the world after). Sets up 6b.

### 6b. Kael to the capital [a long, hard battle for the crew, not a large fleet; options to play with]

**"The Road to Ostia".** Designed with the user 2026-12-08/09; **built 2026-12-09** without a lab (the user: the
GM screen is the playtest): `ee/ragtag/missions/ostia.lua`, GM guide `docs/GM_OSTIA_MISSION.md` (the source of
truth for what was built). Rewritten as one
outline 2026-12-09 (the review); the paragraphs after this outline are the detail behind it.

**"Kael"** below means Kael, or Haddad when Kael is dead (`kael_alive` false): every line, hail and briefing
has Haddad's version, and "cannot die" applies to her ship (the user, 2026-12-09).

*Outline*
- **Why**: the crew coming into its own in the best five-station play, combat. Three or four really tough
  fights the crew wins itself, over one or two sessions, taking down Concord resources. Running out of
  missiles is the pacing. No cavalry.
- **Start**: report at the forward base near Port Vesper (6a's end). Kael briefs the push on Ostia. Objective
  "Take Arbiter".
- **The road**, by the broadcast (`broadcast_strength` 1-3: the pieces of evidence it carried): **strong
  (3: all three)**: Arbiter → Galen → Ostia, three fights; Lumen stays neutral and converts when Ostia falls.
  **Weak (1 or 2)**: Arbiter → Galen → Lumen → Ostia, four. (Strength 2 does not skip Lumen: the user,
  2026-12-09.)
- **Every port**: (1) a huge jammer reaching halfway back to the previous stop, and a ring of gun
  emplacements; (2) one really tough fight, the guard ships and the guns, sized to the crew; (3) the Imperial
  forces destroyed: the port hails its support for the Republic, the jammer drops, the crew docks for free
  missiles and repairs (taken ports only), a saved checkpoint; (4) Kael hails and moves up with her guards
  (she cannot die); (5) a new objective and Kael's briefing on the next port (also a Mission Briefings entry);
  (6) before the crew leaves, the taken port offers help: "Hail us if we can help during the fighting" (the
  supply drop, below).
- **Crew roles**: hack an emplacement (down ~2 min) and kill it, or shoot it; Science scans Imperial ships for
  a dossier and Relay hails with the line that fits: a hurt ship stands down and withdraws as Republic (Vane's
  flagship never); Engineering busiest at Ostia.
- **The ports**: Arbiter the opener; Galen the gun ring; Lumen (weak only) the most ships to turn; Ostia, Vane's
  flagship and the biggest jam: Vane goes down with his ship.
- **Gifts** (removed 2026-12-23, the user: the heavy bow tube is now bought, 5,000 cr with the heavy frame, and the
  fuel is gone): Arbiter, the large bow tube (installed if the Magpie has none); Galen, military fuel and coolant
  (50% more efficient until the end).
- **Sieges**: the crew may pull back mid-fight (on impulse under the jam) to resupply; surviving enemies stay,
  unrepaired. Or hail the last taken port for a **supply drop**.
- **The Magpie lost**: the usual loss (half the credits), it comes back at **Port Vesper** (close to the road),
  and the port it was attacking resets its defences.
- **Sentinel stays home**: Kael says why: the Corsairs, either way (below).
- **The end**: 5,000 cr, the Republic's thanks, Concord standing set to +1000, a victory screen while play
  goes on; then the GM asks the players how they want to go on.
- **First**: a Siege Lab.

*What it's for.* The crew coming into its own: the best five-station collaborative play is combat, so the
finale is **three or four really tough fights** that the crew wins itself, over a long mission (one or two
sessions), taking down Concord resources. They will run out of missiles; that is the pacing, not a failure.
No outside cavalry: the Corsairs and the Boneyard drones do not fight beside them.

*The shape: take the ports on the road.* From the forward base near Port Vesper (6a's end) Kael's Republic
moves on Ostia Highport through the Concord's own ports. Each port is a leg:
1. **The approach.** The Imperials have blanketed their own space: every port sits under a **huge warp
   jammer** (the Concord "fortifying its own space"; a Collection-style jam, no running) and a ring of **gun
   emplacements**. The crew flies in and fights.
2. **One really tough fight**: the port's guard ships and its guns together. Sized to the crew, not a fleet:
   `MATCH` (opponents by the crew's learned skill; the "hard" offer), `TRIM` (enemy levers; mercy as the hull
   goes), logged by `BOUT`, so playtests tune it.
3. **The Imperial forces round the port are destroyed** (its guard ships and its emplacements): the port
   **hails the crew: it supports the Republic** (the user, 2026-12-08). It turns **Concord Republic** (teal
   on the GM screen) and the jammer goes down. The crew can **dock for supplies and repairs**: a resupply
   point where **missiles cost 0** (the user: at the ports the crew takes, only; not the forward base. Today
   `RT.restockMenu` charges 15 cr a missile at every port: give it a per-station price, 0 at taken ports).
   It is a **saved checkpoint**: a session can end between legs and resume there.
4. **Kael hails**: congratulations, and the Republic is pushing up to that port. Her ship moves up to it
   (with its guard ships). She is never in the fight's line of fire and **cannot die** (the user: Kael should
   not be in a position to die): her ship and her guards are indestructible, and she only moves to a port
   the crew has taken.
5. **A new objective and Kael's guidance for the next port** (the user, 2026-12-08): after each win the
   objective names the next port (e.g. "Take Galen", "Take Ostia"), and Kael's hail (or a second one once the
   crew has docked and resupplied) briefs it: where it is, what defends it (the guard ships, how many
   emplacements, how big the jammer), what to watch for (Galen: hack the guns; Lumen: the most ships to turn;
   Ostia: Vane's flagship won't turn, and the biggest jam), and a word on resupplying first. The same brief
   goes into the Science DB as a Mission Briefings entry per port, so the crew can reread it.

*The Republic's first gift: a heavy bow tube* (the user, 2026-12-08; superseded 2026-12-23: now a bought upgrade that
needs the heavy frame, `core/upgrades.lua`). When **Arbiter** (the first port) falls,
its armoury refits the Magpie's **bow tube to the large size** (and **installs one if the Magpie has none**:
the Light Freighter starts with only a stern tube, the bow tube being the 350 cr "Bow torpedo tube" upgrade;
the user, 2026-12-09); the stern and broadside tubes stay medium (big
hits forward, the agility of the smaller missiles to the sides; Weapons chooses which tube). Per the engine
(`missilesystem.cpp`), a large tube's missile has **double damage and blast radius, half the speed and turn
rate, double the lifetime** (the same reach): hard on the slow heavy Imperials, easier for nimble ships to
dodge. Build it as a granted upgrade in `RT.UPGRADES` (saved per ship, in the Science DB's Ship Upgrades),
applied with `setTubeSize`. Catch: `setWeaponTubeCount` rebuilds every tube (the bow and broadside tube
upgrades call it), so the refit must be re-applied after any tube-count change. MATCH learns the crew's kill
speed, so the fights after it scale up to match.

*The jammers reach halfway* (the user, 2026-12-09). Each port's huge jammer is centred on the port and reaches
**halfway back to the previous stop** on the road; when the crew takes the port, its jammer goes down, so the
crew can warp out as far as the halfway point to the next port, where that port's jam begins. Radii (U):
Arbiter ~17 (the forward base ~33 away), Galen ~30 (Arbiter ~60), Ostia ~31 on the strong road (Galen ~61);
on the weak road Lumen ~31 (Galen ~62) and Ostia ~18 (Lumen ~37). A neutral Lumen has no jammer. Leave the
engine's range circle showing (the Collection hid it): it shows the crew where their warp ends.

*The Republic's second gift: military-grade reactor fuel and coolant* (removed 2026-12-23, the user; proposed as
**Galen's** reward, Arbiter's being the bow tube). **50% more efficient until the mission ends**: every
system draws two-thirds of its usual power (`setSystemPowerFactor`), heats a third slower
(`setSystemHeatRate`) and takes coolant half as fast again (`setSystemCoolantRate`). So the battery lasts half
as long again and Engineering can hold systems overpowered (to 300%) far longer: sustained overpowered beams,
shields or impulse in the fights after it. Re-applied each session (the engine sets these at spawn) and
removed when 6b ends; it multiplies whatever the upgrades set rather than overwriting it. Tune in the lab.

*The road* (the user, 2026-12-08), by the broadcast's strength:
- **Strong broadcast**: **Arbiter** (-21, -27) → **Waypoint Galen** (-75, -52) → **Ostia Highport**
  (-109, -103): three fights. **Lumen Exchange** (-133, -75) stays **neutral** (no fight, no help) and
  **converts to the Republic once Ostia falls**.
- **Weak broadcast**: Lumen holds for the Imperials and has to be fought too: Arbiter → Galen → Lumen →
  Ostia, four fights.
- Strong is `broadcast_strength` 3, the full evidence; weak is 1 or 2 (the user, 2026-12-09: strength 2
  does not skip Lumen).

*The guns: shoot them, or hack one down for a while and kill it* (the user, 2026-12-08). Today's gun
platforms (`PLATFORMS`, `world/shared/platforms.lua`) are destructible stations: they can be shot down
already. They **can't be hacked**: EE's hacking works on ship systems and a station has none. So the
emplacements need a hackable body: a ship-type platform ("Defense platform", as the hacking job's relay and
6a's relays are) driven by the PLATFORMS gun logic. **A hack shuts an emplacement down for about two
minutes** (it stops firing and turning): time for the crew to close in and destroy it. **Only emplacements**:
hacking a Concord ship does not shut it down (that would be overpowered; the user). To build and tune in the
lab: what "hacked" is (e.g. any system at 75%+, as the relays), the shutdown's length, how long a hack takes
under fire, the emplacement's hull.

*Different work for each station's crew member at each port*, so it is not one fight four times:
- **Arbiter**: the opener. Pickets and a heavy, the first emplacements.
- **Galen**: the emplacement ring is the threat: Relay hacks them down while Weapons kills them.
- **Lumen** (a weak broadcast only): the most ships of any port, and so the most to turn (Science and
  Relay, below).
- **Ostia**: the finale. Marshal Vane's flagship and the heaviest emplacements, under the biggest jammer:
  the longest fight, with Engineering busiest (power, repairs, coolant). **Vane goes down with his ship**
  (the user, 2026-12-08: no surrender, no prison; this wraps the world up).

*Science and Relay: turning ships* (the user, 2026-12-08; after Artemis, where scans gave intelligence that
made comms surrender likelier, "in a more nuanced way"; replaces the hidden command ship). Science gets a
real job in every fight:
- **Kael tells the crew** (the user, 2026-12-08), as the first fight opens (Arbiter): "I know some of these
  crews. They may be able to be turned with the right persuasion." With a hint of how: scan them first. (With
  Haddad, the same line in her voice: "Kael knew some of these crews...".)
- **Science full-scans an Imperial ship** (EE's second scan level) and its scan description shows a short
  **dossier** on ship and crew, dealt from a table at spawn: e.g. "Crew pay withheld eleven weeks:
  'transitional budget'." (grievance: **pay**), "Captain's family is from the Border; transfer requested twice,
  denied." (**home**), "Two officers flagged by Internal Affairs for watching the broadcast." (**the
  broadcast**), "Political officer aboard. Loyalty: high." (**won't turn**: the scan says don't bother).
- **Relay hails it** and picks one of a few lines, only one of which fits the dossier: "When did the
  Concord last pay you?" / "You could be home by the end of the week." / "You saw the broadcast. You know what
  they did at the Pale Sun." / a plain "Stand down." Without the scan Relay is guessing. One hail: Relay acts
  on Science's intelligence rather than taking on a second job beside hacking.
- **The right line, on a ship already hurt** (e.g. under half hull): it **stands down**. The wrong line, or a
  healthy ship: it fights on, and won't listen again for a while. Weapons still matters: persuasion shortens
  a fight, it doesn't replace it.
- **A ship that stands down turns Concord Republic and withdraws** to the nearest Republic port. It does not
  join the fight (that would be the cavalry the user didn't want).
- **Some never turn**: political officers, and **Vane's flagship**, always: Ostia ends in a fight to the end.
- **The broadcast's strength** deals more "the broadcast" dossiers, so more ships are easier to turn.
- Possibly a small reward or standing for ships turned rather than destroyed (the restraint thread of Repo
  and the Maw's Liberation / Mercy).
- Engine: full scans and per-scan-state descriptions are stock EE; the dossiers, the hail and the stand-down
  are arc scripting like Repo's surrender. Tune in the lab: the hull threshold, the wait before another try,
  how often each dossier comes up.

*Kael's escort*: her ship has a couple of guard ships of her own (Republic) that hold position with her.
**No escort fighters for the crew** (the user: try it without).

*Sieges: pulling back, and the supply drop* (the user, 2026-12-09: "it is a siege"; the supply drop removed
2026-12-23, the user: the launch flies back to a taken port for free supplies instead). Under a port's jam the
crew can still fly out on impulse to the last taken port, resupply and come back: the fight's surviving
enemies stay where they are, **not repaired**, so it's a tactic, not a reset. Or, without leaving the fight:
before the crew sets out, the taken port says **"Hail us if we can help during the fighting."** Hailing it
mid-fight (Relay, any range) sends a **supply ship** out to the Magpie, which drops **missiles, energy and a
hull repair** (a supply drop, like the salvage pods). Proposed: once per port fight, the ship takes a while
to arrive (it has to fly out), and it can be shot down if the crew lets the fight reach it. Tune in the lab.

*The Magpie lost* (the user, 2026-12-09): the usual loss (half the credits, `RT.DEATH_PENALTY`; upgrades and
standing kept). It comes back at **Port Vesper**, as ever (close to the road), not at a taken port. The port it
was attacking resets its defences (guards, emplacements, jam); taken ports stay taken. The session does not
end, even with no ship left (the user, 2026-12-30): the crew picks "Light Freighter: Magpie" on the ship screen and
plays on (`scenario_80_ragtag.lua`, "The campaign ship lost").

*The end* (the user, 2026-12-08), once Ostia falls and Vane's flagship is gone:
- **5,000 credits** and the thanks of the newly formed **Concord Republic** (Kael's hail; Lumen converts if
  it sat out).
- **Concord standing set to +1000**, whatever it was before (the Concord is the Republic now).
- **A victory screen**, shown while the crew can **keep playing** afterwards (not EE's `victory()`, which
  ends the scenario: a message on every station's screen and the GM's, then play goes on). Then the GM asks
  the players if and how they want to go on: the world is wrapped up, and an open-ended Republic sandbox is
  not planned.

*The Corsairs and the drones, off-stage.* The Corsairs are **tying up Sentinel Fleet Yard**, which is why
the Imperials' main fleet never sails at the crew (Sentinel sits west of the road, by the Marches: it fits
the map). Kael tells the crew so, by how the Corsair arc went (the user, 2026-12-09):
- **The crew defended Blackwater** (`corsair_arc_done` "defended"): "Once they heard the Magpie was involved,
  they were in."
- **Otherwise** (failed, declined, never played): Kael negotiated it herself: "They stand to be treated a lot
  better under a Concord Republic." (the user, 2026-12-09)
The **Boneyard drones are out of the finale**: after the Boneyard arc the Boneyard turns hostile again and the
news says the drones think for themselves and worship the Annex as a god (built 2026-12-09).

*Built from*: `MATCH`/`TRIM`/`BOUT` (the fights), `PLATFORMS` (the guns, made hackable), the Collection's
jammer, `RT.restockMenu` (resupply), the Concord Republic faction (6a), 6a's forward base (the start).

*A lab first* ("Siege Lab", like the Battle Lab and the Combat Arena): the GM sets up one port's defence
(guards, emplacements, the jammer) and plays it again and again to tune the fight's size, length and
missile use before the arc is built.

*Open*: the supply drop's limits (in the lab); the hackable emplacement's details (in the lab); the victory
screen's text; the news and rumors of the world after (the Republic's Drift, Kael in office).

*Seeded in the built game* (2026-12-09, the user): **Marshal Irenaeus Vane** is set up early as the long-arc
villain: five background rumors (Fleet Command at Ostia, the Concord line at Ashgrave in the war, "the Border is
unfinished business"), the Boneyard survivors' briefing (the battle group came on his orders) and its Senate
news, the Corsair fleet's challenge ("By order of Marshal Vane") and two Corsair news lines, the Hob Works
convoy (his fleet rebuild at Sentinel) and its news, and Kael's plan in 6a ("Marshal Vane will call it
treason"). **The Boneyard drones** are out of the finale: after the Boneyard arc the Boneyard turns hostile
again, and the news says the drones think for themselves and worship the Annex as a god.

---

## The Concord's fracture — REPLACED by "The finale" above (2026-12-03)

Seeded so far: the Ledger's signatories (Voss, Hale, Tan) and Rezkov holding it; both battle
fleets can die; and (2026-11-21, built) Rezkov's hand-over of the AI, when Kael is alive, passes on
her back-channel help ("She managed to bury the Audit Service's report on you… our interests might
now be more aligned than we thought. Potentially big changes in the Concord…").

Next, after the weekend playtest: a short mission that triggers when **all three parallel arcs
succeeded** (Ledger `full`, Boneyard with the archive, Corsair `defended`) and seeds Concord-
instability rumors (Senate questions, recalled squadrons, Treasury resignations, a named hardliner).
Arc 6 below stays an **option, not a commitment**.

---

## Arc 6 — The Concord Republic (optional serial after Arc 5) — RESHAPED 2026-12-03 as 6b (see "The finale")

(The earlier option, kept for its parts: the factions, Kael's backstory, Vane, the world after. The trigger,
the three wings, the muster and the fleet-sized legs are superseded by 6a/6b above.)

**Premise.** The Maw cover-up is public. Concord's two battle groups are gone (the
Boneyard group and the Blackwater strike group) and the government has split. Loyalist
hardliners under **Marshal Irenaeus Vane** (proposed name) call themselves the *Concord
Imperial* forces and hold the capital. Commander **Kael** (she/her) leads the reformers,
the *Concord Republic*, but she is trapped on a remote Concord station and cannot reach
the seat of government to take control and turn the Concord into a force for good. The
crew must rally Corsair, Ashgrave and Independent forces and escort Kael's ship from
station to station through Imperial-held space, then hold her at the capital while she
takes the government.

It is the escort job at campaign scale: the job template (`jobs/escort.lua`: one slow
convoy ship, impulse only, a couple of escorts, two intercept waves) becomes a multi-leg
convoy with several rallied wings and a fierce, scripted opponent.

**Kael's backstory (her Science DB entry).** She was a fighter pilot on the Concord side
of the Settlement War who questioned her superiors' orders, went on to become a
Concord special-operations investigator, and has spent twenty years trying to find the
truth about what was buried. The entry (lock key `kael_profile`) is unlocked in the
Rezkov arc as soon as the crew meets her at M3 and `kael_alive` is set, whichever choice
they make, including "Let the Concord go". **Built** (2026-11-12): `SCIDB.addProfile("kael_profile")` in `sciencedb.lua`, called when the Kael
comms opens, flag `rezkov_met_kael` (via `SCIDB.meet`) keeps it each session. The shipped text is a
character sketch only (capable officer; no hint of her later role), shorter than the
draft below:

> **Commander Kael** — *Concord Intelligence, Special Operations Investigations.*
> Flew in the Settlement War on the Concord side, and was one of a handful of officers
> who put their doubts about the orders in writing. She was not punished; she was moved.
> After the war she transferred to special-operations investigation, where for twenty years
> she has followed the gaps in the official record. Colleagues describe her as patient,
> precise and unwilling to let a file close. Key values: Service: Concord Intelligence;
> War record: fighter pilot, Settlement War; Reputation: asks the questions nobody wants asked.

**Trigger — a bonus arc, earned by how the earlier arcs played out.** All of:
`maw_arc_done` ∈ {`liberation`, `mercy`} (the cover-up is public; `quiet` leaves Concord
intact, so no split), `kael_alive`, `boneyard_battlegroup_destroyed` (the Boneyard fleet),
`corsair_battlegroup_destroyed` (the Blackwater strike group, new flag written by the
Corsair arc when the crew kills the vanguard at the Veil), and
`not_flagged = {republic_arc_done}`. If any is missing the arc simply never fires and the
campaign ends at the Maw: that is intended, not a gap to patch. Upgrade spend is already
≥ 1500 by the Maw. Because the two fleets are really gone (the crew destroyed them), the
Imperial forces in Arc 6 are the loyalist remnant and recalled home squadrons, and the
Kael hook can say "your handiwork" without caveats.

**The factions.** Two new factions (defined in `VERSE.setupFactions`, alongside Concord
Hostile / Corsair Friendly / Relic Active):
- **Concord Imperial** — the loyalists. Hostile to the player, Corsair Friendly, Relic Active
  and Concord Republic. Friendly to `Concord` (the legacy faction on the stations).
- **Concord Republic** — Kael's side. Friendly to the player, Independent, Corsair Friendly
  and Relic Active; hostile to Concord Imperial. Reputation for it is an alias of `Concord`
  (add `RT.repAlias["Concord Republic"] = "Concord"`; today `RT.getReputation` returns 0
  for any faction without a table entry).

**Seeding (before it triggers).** Arc 5's resolve injects ~10 vague seed rumors (`REPUBLIC_SEED`,
priority 3: "the Concord senate hasn't sat in weeks", "Sentinel Fleet Yard is taking orders
from nobody the Magistrate knows") so the world already feels split. Kael's hook is an
`RT.voice` hail from nobody-in-particular (an artifact with no position: never on radar), not a rumor.

**Structure** (phases; each has a GM skip button, ≤ 18 chars):
1. `hook` — Kael hails the crew by voice from Concord Waypoint Galen: the Imperials sealed her
   in, she needs an escort to Ostia Highport. Accept by flying to Galen (the station where the
   crew started the Rezkov chain: pay it off). Docking at Galen opens her briefing and the
   rally plan.
2. `rally` — three wings, in any order, each its own mini-arc and each yielding a named
   escort squadron. The crew needs at least two to proceed; the third is the difference
   between the good ending and the narrow one.
   - **Corsair wing** (Blackwater; Reva Okonkwo from Arc 4): 6 raiders, `Corsair Friendly`.
     Requires `corsair_ally`. Reva wants proof Kael is serious: a story delivery
     (`JOBS.inject`, priority 5, `story = true`) carries Kael's signed amnesty writ for the
     Free Ship veterans from Galen to Blackwater. She holds the writ up and commits the wing.
     (Always available: the trigger already requires the `defended` path.)
   - **Ashgrave wing** (the Annex): 8 war drones refitted with warp drives, `Relic Active`.
     Requires `boneyard_hack_done` (the crew has the Annex's access codes). The arc respawns
     the Annex (the Boneyard arc destroys it in `_clearState`, so `_spawnAnnex` must be
     exported or copied). Retasking the drone net is a 45-second hold under attack by an
     Imperial raider squadron (comms-as-timer, like the Boneyard download). If the survivors
     were rescued (`boneyard_buoy_found`) they staff the console and vouch.
   - **Independent wing** (the stations): 6 gunships. Not a reputation check: the crew
     carries Kael's charter to Port Vesper, Calder's Reach and Halcyon Rest (three `story`
     deliveries injected at Galen), and each station contributes two ships. Reputation
     only changes how many extras show up; Rezkov's `concord_won` path leaves Independent
     reputation at -1000 and it must not lock the wing out.
   - The Republic loyalists already at Galen (4 ships) and Kael's flagship round out the
     escort: ~24 escorts at full strength.
3. `muster` — at Galen. The wings arrive over a minute or two, Kael's ship (the Meridian,
   or her replacement) stands by, and the crew gets **wing orders** via comms with each wing's
   lead (Screen / Hunt / Hold). Break the Galen siege to leave. **Restart point for every
   fail.**
4. `leg_1` — Galen to Lumen Exchange (~63U). Kael's ship is impulse-only (~125 u/s, about
   eight minutes). Imperial pickets (4 ships) and a Sentinel Fleet Yard sortie midway
   (a command Phobos and five escorts). Lumen flips to `Concord Republic` on arrival and
   becomes a dockable repair and rearm stop. No sabotage or assault objective: the loyalist
   fleet is finite and the crew wins by exhausting it (Sentinel's sortie and the pickets are
   ships that will not be there for leg 2). The escort is the challenge, not a side objective.
5. `leg_2` — Lumen to Ostia Highport (~37U): Marshal Vane's main fleet. This is the fierce
   one: two Atlantis X23, a Phobos T3 flagship, and fighter screens, plus a minefield the
   hardliners laid. About 18 ships, spawned in two surges so the entity count stays sane.
6. `ostia` — break the station's defense platforms and the last fleet, dock Kael, and hold
   60 seconds while she broadcasts to the government (comms-as-timer, the Boneyard control
   pattern) with the Imperial flagship still contesting. Destroying or disabling it, or
   surviving the hold, ends the battle. Vane stands down.
7. `done` — resolve: Kael takes the seat; the Concord becomes a force for good.

**Failure.** Kael's ship destroyed: restart from the last station checkpoint (`muster` if before
Lumen, `leg_2` start if after). Wings re-form at full strength at the checkpoint; only the
Imperials reset. No reputation penalty.

**Stats, voice and jobs hooks.** Wings are `RT.voice` leads (Reva, the Annex console, the
Vesper militia captain) and Marshal Vane taunts by voice during the legs; the writ and
charter run as story jobs; `STATS.arcEvent` and a handful of `ACH` entries ("Standing
Beside Kael", "No Wing Left Behind", "Three Wings") track it.

**Exports**:
- `republic_arc_done` = `"ascendant"` (all three wings, Kael's ship above 50% hull at the end)
  | `"coalition"` (two wings, or a battered Kael) — success either way; failure restarts.
- `republic_wings` (count), `republic_corsair`, `republic_ashgrave`, `republic_independent`
  (bools).
- Rep: Concord (and so Concord Republic) reset to at least +300 at the hook and to +500 on
  success; Independent +300; Corsairs +200 per Corsair wing that flew. Credits ~1500.
- SCIDB: unlock a locked Records entry **"The Concord Republic"** (lock key `republic_formed`):
  who won, the first acts (tariffs that finally transition, the Core's shakedowns ended).

**World after** (integration outside the arc module, like Arc 5): `Concord Imperial` is gone;
Concord stations stay faction `Concord` but Concord shakedown spawns stop for good (they
already stop on `liberation`; on `mercy` this finishes the job); Core prices drop (the
"transitional" tariffs); Concord ports offer full job access again; rumor category
`REPUBLIC_DONE`. On `ascendant` Sentinel Fleet Yard sells a Republic shipwright upgrade
(design TBD) as the campaign's last reward.

### What changes in the built arcs (small retrofits)

- **Rezkov**: add the **Commander Kael** SCIDB entry (above) in `sciencedb.lua` and unlock
  it from the M3 comms where `kael_alive` is set (all alive outcomes). No other change.
- **Boneyard**: export `_spawnAnnex` (or a thin `BONEYARD.spawnAnnex()`), so Arc 6 can
  respawn it. Nothing else; `boneyard_hack_done` already means "has the codes".
- **Maw (planned)**: change the aftermath Kael beat (done above) and seed Arc 6's rumors in
  `M.resolve`; set `maw_arc_done` before the seeds so Arc 6's `on_load` sees it.
- **Factions / core**: the two new factions and the `RT.repAlias` lookup (see above).

### Where the current plot does not support this (and the plan for each)

1. **"Both fleets destroyed" is not guaranteed.** `boneyard_battlegroup_destroyed` is only
   set if the crew kills CNS Vanguard, and the Corsair arc has no equivalent flag yet.
   *Decision (user, 2026-11-12):* Arc 6 is a bonus; it requires both fleets destroyed. The
   Corsair arc must write `corsair_battlegroup_destroyed` when the vanguard dies at the
   Veil (only the `defended` path fights it). Otherwise Arc 6 does not happen.
2. **The Maw `quiet` ending has no split.** The ledger is not public, so Concord is intact.
   *Plan:* Arc 6 only triggers on `liberation`/`mercy`. `quiet` ends the campaign (a GM
   override can force it).
3. **Kael may be dead.** `meridian_destroyed` sets `kael_alive = false`. *Decision:* no
   Arc 6 in that case (trigger requires `kael_alive`).
4. **The Maw aftermath sent Kael to the senate.** That contradicted her being trapped.
   *Plan:* fixed in the Maw section above (she is intercepted and cornered at Galen).
5. **Independent reputation can be deeply negative.** Rezkov `concord_won` is -1000.
   *Plan:* the Independent wing is a task chain, not a reputation gate.
6. **The Corsair ally may not exist.** `corsair_ally` is false on `failed`/`declined`, but
   Arc 6 needs `corsair_battlegroup_destroyed`, which only the `defended` path sets, so
   `corsair_ally` is always true when Arc 6 runs. The Corsair wing is always available.
7. **The Annex is destroyed when the Boneyard arc ends.** *Plan:* respawn it for Arc 6
   (export `_spawnAnnex`); drone flip is not required, since the Annex visit performs it.
8. **Drones are slow and the Core is ~145U from the Boneyard.** The Ashgrave wing needs
   warp. *Plan:* the Annex refit gives them a warp drive and a throttle to match Kael's
   impulse speed while escorting.
9. **No faction fits.** `Concord Hostile` is a targetable-law stand-in. *Plan:* the two
   new factions above, plus reputation aliasing. Stations stay `Concord` (the Imperials
   treat them as friendly); they flip to `Concord Republic` only on arrival, so
   `JOBS.stationFaction` and rep lookups keep working.
10. **The escort job is too small.** One convoy ship, two escorts, two waves, a single
    destination. *Plan:* a new arc-owned convoy with checkpoints, wing orders, scripted waves
    and a hard entity budget (stay under ~45 active `CpuShip`s; spawn by leg, retire
    beaten waves, two-surge spawns for leg 2).
11. **The Core is "safe" (danger 0, shakedowns only).** The arc makes it a war zone. *Plan:*
    suspend the Core/Arbiter PROX zones (`PROX.suspendZone`) for the whole arc; region
    danger is cosmetic and left alone.
12. **The Maw aftermath said the Concord "stops shaking down".** That holds on `liberation` but
    not `mercy`. *Plan:* Arc 6 finishes it in the world-after step.

---

## Idea: a whale hunt (the user, 2026-12-21; not planned yet)

(The Crossing, built 2026-12-22, introduces the whalers: one, the Bone Harvest, comes for a calf after Dr. Marrow's
survey. A full hunt would follow it.)

Someone is hunting the space whales (WHALES, `ee/ragtag/world/whales.lua`), and the crew has to stop them. What the
whales give an arc already:
- **Neutral and targetable:** they are the Wildlife faction, at war with nobody, with a hull, so a hunter ship given
  `orderAttack(whale.body)` hits one (`tests/world/whales.lua`).
- **Fleeing:** a hurt whale flees whoever hurt it.
- **Killed:** a dead whale emits `whale_killed` {calf, region, by_player, by}.
- **Placing them:** an arc can send a migration (`WHALES.migrate` / `migrateRoute`) and keep its pod's entities.

Open questions:
- Who hunts them and why: a trade in whale parts, a Concord specimen order?
- Should killing a whale cost the crew something?
- Should the hunters carry a whale off on a tow line (`TOW`)?

## The Twelve Fragments: a long-running side mission — BUILT 2026-12-14

**Built** as `ee/ragtag/missions/fragments.lua` (GM guide: `docs/GM_FRAGMENTS_MISSION.md`, which is current; this
section is the design as planned). Changes from the plan below: the hub is at **(31, 8)**, just past the belt's end
(the lab look found a belt rock 1.45U from (24, 4)); the anomalies are not marked on Relay's map after the
breakthrough (that would give every spot away; the guide beam guides); the glyphs and phrase come from
`tools/make_glyphs.py`.

Standalone (nothing to do with the Hollow or the Pale Sun). Twelve fragments of an alien machine lie scattered round
the Drift; collected and seated in a dormant hub, they open a **gate**. Flying through it ends the session and hands off
to a new scenario (what lies beyond is decided much later). The aliens are never named. Planning map, glyph sample and
candidate tables: the artifact page "The Twelve Fragments" (2026-12-14); the scoring script that drew it is to become a
tool when this is built.

**One long-running arc** (`fragments`), active from the first session alongside every other arc (the engine keeps a
status per arc; nothing blocks). Primary ship's progress, campaign-wide; any player ship can pick a fragment up.

**Where they are (layout B: random picks from a vetted list).** 23 hiding places, each at least 25U from every port and
8U from every freighter lane, all over the map (Concord space, Corsair waters past Blackwater, the Boneyard, the Shroud
and the Deep Shroud including the rocks round the black hole, the Maw's edge at Bleak, the corona of Cinder, the dark
past the charts). At the first session the campaign draws and saves:
- **8 early** spots from 17 (`pocket_west, shale_rocks, arbiter_north, cinder_corona, south_empty, veil, rock_east,
  event_horizon, smoke, ashgrave, shroud_heart, deep_shroud, north_dark, calder_south, halcyon_north, escrow_south,
  bleak`): at most two per region, every quarter of the map, a mix of quiet and dangerous;
- **3 late** spots from 6 (`lumen_corona, valcourt, core_west, pale_sun, far_east, ostia_high`): their fragments only
  appear once the Road to Ostia is complete (the Core is safe to wander then, the Maw quiet);
- **the twelfth** is not in space: Professor Lisk's, in the Academy of Ostia's vaults (below).
- **The hub** at about (24, 4), the end of the Vesper Drift asteroid belt, 24U from Port Vesper: it has been beside home
  port all along, taken for a rock. (Its pull would slowly draw the belt's rocks in: keep its range small or move it
  just clear of the belt; settle in a lab look.)

**Anomalies.** Every chosen spot (the 8, the 3 still empty, the hub) has a **weak pull and a faint ring on radar**: an
engine `gravity` component (damage off, no wormhole target, force ~0.5, range a few U; the engine draws its range as a
faint circle on every radar, client and server, and Science sees a gravity signature). Seen only when a ship passes
nearby. Scanning one: "gravimetric shear, source unresolved".

**Finding a fragment.** On radar it is "Unknown salvage", like the salvage pods. A simple scan: "unidentified material,
no known alloy"; only a **full scan** shows an ancient artifact, and then the crew can take it aboard by flying into it.
Its database entry records **where it was found and its bearing**: every fragment lies with its marked (hollow-tipped)
stroke pointing at the hub, and Science notes it ("recovered at F7 (-62, 28), lying at 104°, the hollow-tipped stroke
foremost"). **Layer 2 of the glyph puzzle:** lines drawn on Relay's map from two or three finds cross at the hub, so a
sharp crew can find it before Lisk explains it (an achievement, e.g. "We Read It First"); they can scan it but nothing
works there yet (below).

**Before the Road to Ostia: chance only.** No hooks, no beam, no guidance. Fragments are found by stumbling on unknown
salvage; a few seed rumors name regions only ("a salvager hauled something out of the Cinder Fields that hums").

**The Ancient Alien Artifacts database** (a new top-level Science section, from the first find): one entry per fragment
with its **glyph image** (the alien script, drawn by a script: a ring broken by gaps, strokes reaching in, inner arcs, a
centre mark; some marks recur and are "translated" as more are found) and its find location and bearing, plus an
**Analysis** entry that is rewritten as the count grows. **The images need the client install** (the release-7 client
zip; memory: project-client-zip): EmptyEpsilon cannot send files to clients.

**The hook, after the Road to Ostia (`ostia_arc_done`).** At **Ostia Highport**, the Academy of Ostia on its upper
rings, opened by the Republic: **Professor Teodora Lisk** (People entry and portrait), a Concord-era scholar whose
survey of the anomalies the Concord classified twenty years ago. Her survey recovered one fragment, kept in the vaults:
the twelfth. She hails or a hook rumor sends the crew (hooks at the 30% chance); her line knows how many they hold ("I
have one of my own. Bring yours." / "Bring them, all of them.").

**The breakthrough** (docked at Ostia Highport with her): she sets the fragments' emissions against her survey.
- The rock off Port Vesper is the **hub**; it is marked for the crew.
- Science can **read the anomalies** from now on: the faint rings grow clearer and are marked on Relay's map.
- **The last three fragments appear** in the three empty anomalies ("never empty, only out of phase").
- She hands over **hers** ("It was always meant to go back").
- She fits **her resonance coupler**: a gift upgrade (`gift = true`: never sold, in the GM's Ship Upgrades, kept), which
  gives Engineering the hub buttons below.

**The hub.** A ring about 1U across with twelve sockets, each shaped to one fragment (a plain fit; the puzzle is the
phrase, below). Science's full scan describes the sockets (also in the hub's database entry). Before the breakthrough it is **dormant**: no coupler, no buttons, "the
sockets are cold".
- **Helm** brings the ship within **1.5U** and holds it there.
- **Relay** hails the hub: "Present a fragment" (the fragments aboard) -> it finds its own socket: "It turns, and
  catches. The socket is drawing power."
- **Engineering** (the coupler's button, only within 1.5U):
  - **Power the socket** (a fragment presented and caught): a held-lit beam from the ship to the socket (the tow beam's
    `beam_effect` way), about 15 energy a second; after about 20 s of steady power the fragment **locks**, its segment of
    the ring lights (main screen and radar), its database entry is marked seated, the analysis gains a line.
  - **Power the hub** (nothing presented): the same beam to the hub, which then fires its **guide beam toward the nearest
    fragment still out there for 20 seconds** (a long visible beam, and a wedge on Relay's map that narrows as more are
    seated), then it goes off. **Once per seated piece** (the user, 2026-12-14): each fragment seated earns one look; the
    hub stays dark until the next is seated.
  - Leaving 1.5U cuts the beam and the drain.
- Several fragments can be seated in one visit.

**The glyph puzzle (decided 2026-12-14).** Each fragment's glyph is two **Cistercian numerals** (medieval monks' numbers:
one staff, a digit 1-9 as a small stroke at a corner; units top right, tens top left, hundreds bottom right, thousands
bottom left; an empty corner is zero) inside the gate's broken ring: a short staff, its **place** in the phrase (1-12),
and a tall staff, its **word**: a place 0-2047 in the **BIP-39 word list**. Ordered by place, the twelve words are a
**valid BIP-39 seed phrase** made from 128 random bits and its checksum (the user: random words, not a sentence; never
funded, no address, purely a puzzle). The phrase is chosen once at build time and is the same in every campaign (the
glyphs are image files, so they cannot change per campaign; the spots and bearings do). The crew: decode the staves
(the shapes read many ways at first), recognise the word numbers, order by place, and **speak the phrase at the gate**
(after the twelve are seated, the hub's hail asks for the words one at a time, each step offering a few words from the
list; wrong resets with no loss). The sockets are a plain shape fit (each socket shaped like its fragment's ring), so
seating needs no puzzle. Lisk is a hint ladder, never the answer: "these are counts" -> "the corners are places" -> "the
tall staff is a place in a list". **The word list: both** (the user, 2026-12-14): a crew that recognises the numbers as
BIP-39 word places can look the list up out of game and solve the early eight before Ostia; everyone gets **Lisk's
Lexicon** in the Science database at the breakthrough (her survey found the anomalies' emissions cycle through exactly
2,048 tones, and she paired each with a word): the 2,048 words in order, numbered, split over a few entries (e.g. eight
of 256: "Lexicon 0-255", ...) so Science can find a number quickly. The BIP-39 English list is under the BIP's
2-clause BSD licence: credit it in the source. A first sample sheet is on the planning page.

**Twelve seated: the gate opens** (a WormHole-like effect at the hub with spectacle), once the phrase is spoken, and
only with **a much larger drain** (the user, 2026-12-14): Engineering's **Open the gate** holds the beam for a long, heavy draw (first guess about
1,000 energy over 60 seconds, near a stock ship's whole reserve: full batteries, power to the reactor, Helm holding
within 1.5U the whole minute; falling out of range or running dry fails it, try again). Flying in ends the session (an
ending screen) and sets a campaign flag a future scenario reads.

**GM:** the arc's usual Mission criteria, states and helpers: show every fragment and anomaly, give or seat a fragment,
place the late three, Ship -> hub / Ship -> Ostia Highport travel shortcuts, open the gate.

---

## The doors: the makers' wormholes — BUILT 2026-12-25

Built as planned: `ee/ragtag/world/doors.lua` (DOORS, the `doors` world plugin), test `tests/world/doors.lua`, GM
guide section "World Plugins: Doors" in `docs/GM_GUIDE.md`. As built: the three pairs below (Calder ↔ Rim, Cinder ↔
Lastchance, Halcyon ↔ Marches), 3 right-note hits within 30 s, a door within 5U is an enemy of the crew (the "Fold"
faction) so player beams fire on it, grow 12 s / open 60 s (30 s since 2026-12-26) / shrink 10 s / cooldown 60 s, a crossing takes 0.15 from
impulse, maneuvering, warp and reactor health. Changed 2026-12-26 (the user): no label until found (the radars drew
"Unknown" over the empty spot, a giveaway); the glow from 4U, brightening to full at 2U, and 4U for the note and the
beams too; the gateway 1U across with no gravity (nothing pulled or moved; fly into the disc to cross), open 30 s; no
text tells the crew to use the beams (the scan says it resonates at one frequency; the lasers are theirs to work out,
"Wrong frequency" the hint if they shoot). Then (the same day): "An unusual fold in space." until a full scan, a triple
scan (three passes, no simple stage) that gives the frequency from any range; 4U is now only the glow and the beams;
the glow heats violet → red → orange → near white with the right-frequency hits, cooling as they leave the window.
2026-12-27: no log line on a hit (no "n of 3", no "Wrong frequency", no "opening"): the colour is the only progress.
Then: the far door opens too, on the same clock ("it is strange to jump to a dot"); a ship comes out 1-1.3U ahead of
the far gateway along its heading, outside its disc, and a quick crew can go back before it closes. Probes cross
too: as far past the far gateway as they were sent past the near one (aimed at it: just outside the far disc), a
scout's look through before committing. Then: both doors vanish the moment the gateways start to open (the cooldown's
hiding, early), so there is nothing left to target; the cooldown still counts from the close. Open after a playtest: whether 5U is close enough to feel like a find,
and whether the Science signal spike reads clearly enough without a hint.

The user, 2026-12-25 (after brainstorming out-of-the-box ideas: "an unstable wormhole network, or something the players
can do to open a wormhole if they work it out"). Tied to the fragments' lore, lightly: the fragments' makers also left
**doors**, folds in space that open briefly into a wormhole to a partner door. No more tie to the fragments than that
(the user: "no real need to tie the doors to the artifacts more than necessary").

**A world plugin** (the user: "a world plugin that can be enabled/disabled, or tuned"): `world/doors.lua` (`DOORS`,
registered with WORLD), on or off from World Plugins -> Doors, with live settings in the GM menu: the cooldown, the open
time, the grow and shrink times, the seconds of hits that wake a door, how hard a transit shakes, the scan's "close
enough" range, and whether the doors are awake. Its own test, `tests/world/doors.lua`. It holds no story (contract 12):
the door places are its data, its Science DB text is plain, and it never reads a story flag.

**When:** the doors are asleep (not in the world at all) until something wakes them: the plugin offers `DOORS.wake()`
(public, idempotent, remembered in the campaign save), and the fragments arc calls it when the crew takes its first
ancient artifact aboard. A GM can wake them from the plugin's menu, and another scenario could call it at start, so the
plugin works without the fragments. A long-running side thread: never "done". The fragments arc may add its own lore line
to the doors' Science DB section (`SCIDB.defineLore`), the story's content registered from the story's layer.

**Seeing one (Science):** a door has no radar blip and no 3D model, only a radar signature: a blend nothing else has,
gravity and electrical together, so on Science's long-range radar the blue and red signal bands spike together in its
direction (the bands come from any object's signature, blip or not: the engine's `rawScannerDataRadarOverlay.cpp`).
Science clicks where the spike points to select it (the radar selects anything with a scan state or description, no
blip needed: `targetsContainer.cpp`) and scans it. Far off, the scan reads only "Unresolved: a fold in space. Closer."
Within about 5U a full scan gives its note: the beam frequency that wakes it (the scan alone is the clue: the user).

**Opening one (Weapons):** set the beams to the door's frequency and fire into it. Player beams fire only at an enemy
with a hull (`beamweapon.cpp`), so a door has a hull and is an enemy only within about 5U of the crew's ship (the stolen
Finch's switch, `survivor.lua`), and nobody else ever fires on it. The right frequency: it shudders and brightens; a few
seconds of hits wake it. A wrong one: a brief jolt, nothing else (a crew could find the note by trying, slowly).

**The wormhole:** the engine's WormHole is components a script can change each frame (`gravity.range`,
`gravity.wormhole_target`, `billboard_render.size`, `radar_trace`), so it **grows** from nothing over about 10-15 s
(pull and image swelling, on every radar), **holds** about a minute (anything reaching its heart comes out at the partner
door, scattered within 0.5U; `on_teleportation` fires for each), **shrinks** away over about 10 s. Each transit shakes
the ship a little (a small hit to systems), logs, and counts.

**Patrols follow** (the user): the engine pulls in everything near an open door (patrols, missiles, salvage), and a
pursuer that reaches its heart comes out at the partner door too. No special handling.

**Cooldown** (the user): once a door has shrunk away, **both doors of the pair** are completely hidden for about a minute
(a plugin setting): no signature, not selectable, not openable. Then both quietly return.

**Pairs and placement** (the user: "save a good distance across the Drift, but not be game breaking"):
- Three pairs to start, each linking distant parts of the Drift (a pair's doors at least about 100U apart).
- No door near a port (at least about 25U from any station), a planet or sun, or the hub; not inside a minefield. Fixed
  spots in the plugin's data, checked against the universe at load (`check.py` or the test fails a door too close to
  a port), so they're the same every campaign and the maps can be drawn from them.
- A first guess at the three: one across the middle (Vesper side to the Rim), one along the south (the Cinder Fields to
  the Gauntlet's far side), one between the Shroud and the Escrow Marches. Tuned so a trip saves a long warp but still
  leaves the crew a flight at each end.

**Science DB** (the user: "updated as they are found"): a section, "The doors": an entry for each door the crew has
found (scanned: where it is, its note once known), and its partner named once the crew has been through. A map that
fills in as doors are found. The plugin's text is plain ("A fold in space"); the fragments arc can add a lore line
("It hums like the shard you carry"), nothing that spoils the fragments' ending.

**GM (World Plugins -> Doors):** on/off; wake or put to sleep; the tuning settings above; reveal a door (or all), open
or close one, end a cooldown; Ship -> door travel shortcuts; a status line ("3 of 6 found, the Rim door cooling 40 s").

**Open (to settle when built):** the frequency per door (fixed or dealt per campaign); the first-guess defaults of the
settings (hits about 4 s, open about 60 s, cooldown about 60 s); whether a door should also show to a probe's raw radar
(the engine draws the bands on Science's probe view too); whether the doors play in The Short Haul race (a big
shortcut there).

---

## Cross-arc state contract

Flags any future arc may rely on (never rename these):

| Flag | Written by | Values |
|---|---|---|
| `rezkov_arc_done` | Rezkov | `concord_won` / `data_delivered` / `meridian_destroyed` / `meridian_escaped` |
| `kael_alive` | Rezkov | true / false |
| `rezkov_ai_planted` | Rezkov | true when the Galen hack installed the AI (Ledger briefing variant) |
| `ledger_arc_done`, `ledger_evidence` | Ledger | `full` / `lost`; bool |
| `boneyard_arc_done`, `boneyard_hack_done`, `boneyard_drone_flip`, `boneyard_battlegroup_destroyed` | Boneyard | bool |
| `corsair_arc_done`, `corsair_ally`, `corsair_battlegroup_destroyed` | Corsair | outcome string / bool / bool |
| `hob_arc_done`, `hob_paid` | Hob Works | `funded` / `abandoned`; bool (the Lullaby pickup mission's input) |
| `maw_arc_done` | Maw | `liberation` / `mercy` / `quiet` |
| `republic_arc_done`, `republic_wings`, `republic_corsair`, `republic_ashgrave`, `republic_independent` | Republic | `ascendant` / `coalition`; count; bools |

SCIDB lock keys: `hollow_true_nature`, `ashgrave_research`, `synthesis_details`
(Boneyard); `maw_full` (Maw); `ledger_findings` (Ledger, built in `ee/ragtag/world/sciencedb.lua`); `kael_profile` (Rezkov M3, to be added) and
`republic_formed` (Republic, to be added).

Rumor categories: `<ARC>_HOOK` injected in hook enter / removed in hook exit;
`<ARC>_DONE`: the news of an arc's outcome, listed in `ee/ragtag/missions/_aftermath.lua` (AFTERMATH) with a
condition on saved flags; back every session, each line told once. Rumors that need two arcs go there too.

World-state readers (not arcs) that consume these flags: `VERSE` build and the
PROX zone table read `maw_arc_done` (dormant Maw, danger, Concord shakedowns);
(`maw_warhead` and the EMP rack were dropped on 2026-11-21 with the warhead.)

## Rebuild notes

If an arc module is lost, rebuild against these rails:

- **Engine**: MISSIONS phase machine — `ee/ragtag/missions/_engine.lua`,
  reference docs in `.claude/skills/sandbox-missions/references/missions_api.md`
  (authoritative; checklist in that skill's SKILL.md). Reference
  implementations: `rezkov.lua` (comms/choice-heavy), `boneyard.lua`
  (combat/timer-heavy).
- **Integration surface per arc**: one module file + one design md in
  `ee/ragtag/missions/`, one `require` line in `ee/ragtag/missions.lua`
  (`check.py` errors if forgotten), `MISSIONS.register(M)` at the bottom.
  Retired arcs go to `ee/ragtag/missions/attic/`.
- **Key patterns**: `PROX.suspendZone`/`resumeZone` when an arc owns a region;
  `RT.onKill` for all destruction hooks (never `entity:onDestruction`);
  `SCIDB.unlock`/`SCIDB.addEntry` from `M.resolve`; comms-as-timer for held
  operations; `RT.flag`/`RT.clearFlag` for cross-session state; GM skip action
  per phase, each calling `_clearState` first.
- **Factions available**: `Concord Hostile` (targetable law), `Corsair
  Friendly` (allied pirates), `Relic Active` (reprogrammed drones, anti-Concord), `Concord
  Surrendered` (a Concord post that gave up: nobody's enemy, so allies can board it)
  — all defined in `VERSE.setupFactions()`.
- **One-shot story weapons**: a flag read at player spawn, not an `RT.UPGRADES`
  entry (upgrades re-apply every session and show in the shipwright). Fit with
  `setWeaponStorageMax`/`setWeaponStorage`; revoke by setting the max to 0 the
  frame storage hits 0, so docking can't refill it. Missile types: Homing,
  Nuke, Mine, EMP, HVLI.
- **Arc-owned regions**: suspend the PROX zone, destroy the verse garrisons in
  the region on phase enter, and place the arc's own; restore nothing on
  resolve (the next session rebuilds the verse), but `on_cancel` must clean up
  what the arc spawned.
- Run `python tools/check.py` after every change; headless smoke test before
  calling an arc done.

## Decisions made (2026-12-01): the Maw finale, first pass (still being planned)

- **The look of the cure is settled** (the Maw Lab, scenario 66, `ee/ragtag/missions/maw/cure.lua`): the broadcast spreads
  from the beacon; the main screen's sky crossfades as the front passes (a Zone skybox), Relay/Science get a
  filled area, every radar a swirl on the front, pulses at the beacon, Hollow going Derelict with a flash.
- **The beacon is towed in** by the Magpie (the tow beam), released where the crew chooses, then the crew
  **docks to start it**: "The broadcast will start in 20 seconds", and it runs on its own while the crew is away
  (the effect is better seen from a distance).
- **No drone wing.** Not an overwhelming force: the finale is problem solving.
- **The Hollow hunt by electromagnetic energy** (fits the cure acting on them too): the arc owns the Maw's Hollow
  and scripts their attention. A ship is noticed within a range that grows with what it puts out (impulse,
  warp, beams, shields, the tow beam; to be tuned); nebulae shrink it. Engineering runs the ship quiet, Helm
  threads the nebulae, Science reads the Hollow's movements.
- **Decoy probes:** the Hob Works' engineers outfit the ship's probes to read like a ship. **8 decoys**; a Hollow
  ship that reaches one destroys it. Relay throws them to pull the Hollow off the route. Being heard means drop
  the beacon, lead them off or go quiet, and come back for it, not a fight: Hollow killed count against the ending.
  - **Stock probes, no new hardware** (decided): the arc raises the probe count to 8 (`setMaxScanProbeCount`), and
    `onProbeLaunch` makes each one loud and short-lived (stock lifetime is 600 s; a decoy burns out sooner, its
    power going into the decoy signal). It still scans as normal. Probes are targetable by the engine's AI (they
    have a 1-point hull and the launching ship's faction), so the Hollow kill them with stock behaviour.
  - **Noise is the ship's energy draw** (decided after the first Maw Lab tries): Engineering's own figure, the
    power sliders plus shields up and warp, so shutting things down quiets the ship at the cost of
    danger. Heard within 6U at 120/min (the Light Freighter at 100%; `ee/ragtag/missions/maw/hunt.lua`). The tow beam's drain
    is not counted (it made a tow too loud to sneak at any speed); the range shows as a ring round the ship.
  - **Herding** (decided after the second tries): a hunter that loses the ship (out of its ring) or its decoy
    patrols a loop round where it last heard it, for good. The crew moves the Hollow out of the way.
  - **Noise is the EM signature.** The Hollow sit idle and listen: each second, anything loud within a hearing
    radius that scales with its loudness (nebulae muffle it) draws an attack order; the engine AI does the chase.
    The arc writes each ship's loudness into its `dynamic_radar_signature` (electrical), which this engine version
    no longer computes itself, so Science's raw scanner shows the same number the Hollow hear. Engineering gets an
    "EM output" readout.
  - The beacon does not restock probes, so the 8 are the run's; Lastchance does, for a crew that falls back.
- **The Maw becomes Hollow-dense** (the players have not been there yet): the arc's own garrisons replace the
  verse's, enough that the sneak and the decoys matter.
- **No Concord strike group** (decided after the Maw Lab tries): the sneak in is the mission's challenge.
- **Sleeping Hollow are the Pale Sun** (a faction, `verse.lua`, enemy of nobody), not Derelict; hailed, next to
  nothing ("No response.": `CURE.SLEEP_HAILS`).
- **Where to release it** (decided): within **5U of the Maw's heart**. The heart shows on every radar as a named
  marker ("Release point", never radar-blocked, so Relay's map shows it from anywhere) with a dotted 5U circle; an
  info line gives the beacon's distance; further out the Lullaby won't start and says why. No waypoint
  (`CURE.markHeart`, `CURE.canRelease`).
  - **The heart is the Maw region's centre, (156, 109)**, not the Maw station (151, 114: about 7U off-centre,
    left where it is; it is a landmark inside the broadcast like everything else).
  - **The broadcast covers the whole Maw from anywhere in the release circle**: `CURE.cfg.max_u` = the region's
    radius + the release radius (39 + 5 = **44U**, so 45U), over about **240 s** (`CURE.cfg.secs`) so the front
    stays watchable. So the arc places its Hollow anywhere in the Maw (dense near the heart, thinner at the
    edges) with no coverage limit, and herding or decoys can't move one out of reach while it stays in the Maw.
    (The Maw Lab does the same at its scale: field 25U + 5U = a 30U broadcast.)
  - **Stragglers stay hostile** (decided): a Hollow chasing the crew outside the broadcast's reach (out of the
    Maw) is not put to sleep and stays Hollow. No sweep at 100%.
- **Waking them: a second phase at the Lullaby** (built in the Maw Lab, `CURE.wake`). At full strength the beacon
  needs a sampling of the sleepers: **3 deep scans** of sleeping ships (scans are cleared as they fall asleep).
  Then dock and "Wake them": the broadcast clears **from the inside out** (the fill and sky draw back from the
  beacon, a warm swirl spreads over the cleared area) and each sleeper wakes as the front reaches it, **scanned
  for every faction** (friendly on every screen), with people answering hails again. As built (2026-12-01): waking
  is always the goal; the endings are by kills only, Liberation (6 or fewer killed by the crew) or Mercy.
- **The Ledger's transmission is its own shorter mission** after the Maw (decided): it sets up the Concord's
  collapse (the deferred "Concord's fracture", Arc 6). The Maw arc no longer transmits anything.
- **The Lullaby pickup** (decided): once it is built, news from the Hob Works' staff (a hail, not a board job)
  asks the crew to come back to Hob's Landing. There they take it on the tow beam and haul it to the Maw
  (Hob's Landing to Lastchance is about 53U, Lastchance to the heart about 49U: warp most of the way, quiet once
  inside). This is where the 8 decoy probes are fitted and the how-to is given in person (Marchetti).
- **Failure keeps the mission open** (decided). The crew can **release the Lullaby anywhere**, retreat to
  Lastchance to repair and restock probes (Lastchance restocks; the beacon does not), come back and pick it up
  where they left it. A Lullaby left behind is silent (folded: the Hollow do not hunt it) and stays on Relay's
  map from anywhere (never radar-blocked), so it can be found again. **If the Lullaby is lost, the Works build
  another for 5,000 cr** and the run starts again from Hob's Landing. As built: it is lost when it is
  destroyed (crossfire, mines: it is not indestructible until the broadcast is at full strength) or when the
  Magpie is destroyed with it on the tow beam; lost mid-broadcast, the sleepers wake up Hollow again. The field
  then stands down (back to its posts) for the rest of the session.

### The List: Marit Sauvola's side mission (decided 2026-12-01; BUILT: `ee/ragtag/missions/list.lua`, `docs/GM_LIST_MISSION.md`)

A small, skippable side mission. Sauvola runs Lastchance. Twenty years ago she was sixteen, sent out on the last
shuttle before the Pale Sun went quiet; her parents, **Ilse and Tomas Sauvola**, stayed aboard the colony tender
**Kittiwake** (registry **PSC-0417**) to get the last families out. She thinks they are still out there, and she
is looking for their ship. Nothing else depends on it: the Maw arc plays the same without it; done, it adds depth.

- **Trigger:** after the Boneyard arc (any ending). Rumors lead the crew to Lastchance ("Lastchance's
  stationmaster is paying for scans of Hollow ships. Don't ask her why.").
- **The first job (the arc's own):** hail Sauvola docked. She tells them straight away: her parents' ship, its
  registry, that she thinks they are still out there, and that every Hollow ship carries a registry number. She
  pays **50 cr for each Maw ship fully scanned**, **up to 200 cr a job** ("I only have 200 credits right now, so
  that's the most I can pay."). Return and dock to be paid, with a line per ship ("Not her." / "That one was a
  grain hauler. Forty families.").
- **Then a recurring special job:** Lastchance offers "The list" again now and then, at random (she has had to
  earn the money to hire them again), the same terms. Injected as a `[SPECIAL]` job for the primary ship.
- **Only new ships pay.** Each Hollow ship carries a registry, and the campaign saves the registries already
  paid for (across jobs and sessions); a scan of one already on the list pays nothing ("Got that one.").
  Scans are recorded when they happen (the job polls the Hollow ships the crew has fully scanned and keeps their
  registries on the job record), so a ship destroyed or despawned before the crew gets home still counts.
- **The end:** PSC-0417 sits **deep on the far side of the Maw** from Lastchance (south-east of the heart). Scanning
  it and reporting it at Lastchance ends the list jobs; Sauvola asks *"Can you bring them back?"*, and the mission
  ends there (`list_arc_done = "found"`).
- **After the Maw:** if the list mission ended with that ask and the crew has woken the Pale Sun, the **next docking
  at Lastchance** gets a message from Sauvola thanking them for all they did to reunite her with her family. No
  reunion is shown.

**Registries and names (decided):** every Hollow ship's callsign is just a registry number ("PSC-0213"). When the
wake reaches a ship and it is scanned, its callsign changes to a friendlier name ("Kittiwake", "Long Furrow",
"Seventh Harvest"...), from a registry-to-name table. Registries are stable across sessions: the verse's Hollow
garrisons get fixed registries by slot, PSC-0417 is a fixed placement of its own, and patrols (PROX) draw from a
fixed pool, so the same ship keeps its number and the saved list stays meaningful. In the Maw arc, PSC-0417 is
among the arc's Hollow and **can be caught in the crossfire** (decided: no protection); destroying it costs the
thank-you (and a sadder line from Sauvola instead: to write).

**A finite Maw (decided): the list can't be farmed.** Every payable Hollow ship comes from one fixed set of
registries, so the most The List can ever pay is that set x 50 cr:
- the Maw garrisons' 9 ships (fixed registries by slot; the two defense platforms carry none and don't pay:
  something the Hollow built, not a colony ship),
- **a pool of 24 registries for the Maw's proximity patrols**: each spawned patrol ship takes a registry from
  the pool that is not alive at the moment (paid or not, at random), and when every one is out the zone sends
  no more until one dies or despawns,
- PSC-0417 on its own (never in the pool).
That is 34 ships, at most **1,700 cr** over the whole campaign, and fewer every time the crew comes back. The
pool and the paid list are both by registry, so destroying a ship doesn't free a new payable one: its
registry comes back in a later patrol, already paid. (The pool size is a tuning knob; the patrol cap per mode
already limits how many fly at once.)

Flags (to add): `list_arc_done` (`"found"`), `list_paid` (the registries paid for, a saved set),
`list_thanked` (the thank-you given).

## Decisions made (2026-11-24)

- **The Shroud Raiders** are a separate Corsair faction: the crews of the Shroud and the Deep Shroud who
  never took Blackwater's terms. Blackwater can become the crew's friend (the Corsair arc); these
  can't. Always hostile, not a faction with standing (destroying one costs nothing; Corsair standing
  doesn't change their patrol rate). The Shroud, Halcyon Rest and (new) the Deep Shroud patrol zones
  send them. Not strictly separate in the lore: they are Corsairs by origin.
- **The Holdout** is built as just a fight (no negotiation yet), at a new port, **Breaker's Claim**.
- **Orbits.** The engine's orbit component (`setOrbit`) works on anything. First uses: a ring of
  asteroids round the Deep Shroud's black hole (asteroid field kind `"ring"`), and **Ice Haul**, a
  short unopposed tow of a comet fragment to Hob's Landing, to try the tow line before it becomes a job
  type. Ports stay put (scenarios place things at offsets from them).
- **The tow job** is on the board (`jobs/tow.lua`): "We got a call...", a broken-down ship somewhere quiet,
  towed home on the shared tow line (`TOW`, `ee/ragtag/world/shared/tow.lua`, also used by Ice Haul); the acknowledge
  button reads "We'll get 'em home". Basic work: weight 6 / 4 / 2 by tier. Achievements: We Got a Call,
  Recovery Crew. **Raiders** (2026-11-25): once the crew has upgraded, a tow may draw Shroud Raiders who want the
  salvage (none at tier 0, up to one at tier 1, up to two at tier 2; hazard pay, flagged on the board). They show up
  10U out just after the line first goes on, hail to cut her loose, and attack (`TOW.intercept`, shared with Ice Haul).

- **Marchetti is no longer ex-Concord.** He is a young, brilliant engineer (about thirty) whose father,
  a Free Ship engineer, was killed in the Settlement War; the Works raised him. A better persona for
  the players. The Applied Research / Director Tan link is dropped (the Ledger guide, the plan, the
  bible, his profile and the Hob's Landing lore). Quill still speaks for the Works; he speaks once.
- **Fake transponder codes are for sale** once the Works are paid: Marchetti offers them ("If you ever
  need one of these for a future job, stop by and I'll hook you up for 500"). 500 cr, Hob's Landing
  only, one use per purchase; for 10 minutes the Concord reads a wanted ship as clean (patrols,
  shake-downs, port guards, lane pickets: `RT.concordSees`). Engineering gets a pop-up explaining the
  button, both for the heist's code and for a bought one. Science DB: Ship Upgrades > Fake transponder.
- **Achievements are announced** in the ship log (Relay), and a top-level **Achievements** Science DB
  entry lists every one, earned or not (hidden ones show as ??? until earned). New: **Nothing to See
  Here** (swap in a fake transponder code).

## Decisions made (2026-11-23)

- Built: **the Escrow Marches**, a permanent Concord buffer region south of the Core and the Arbiter Line
  (centre -155, 32, r 72), patrolled like the Arbiter Line, nearly reaching the Cinder Fields.
- Heist: the fake transponder is one button on **Engineering**, "Change transponder": immediate, one use,
  a 10:00 countdown on Engineering (the Concord rotates its encryption keys). It lets the crew close on the
  convoy docked at Lumen Exchange and scan it before the run; once the run starts the gig is up. No
  "Restore transponder".
- Heist: one chance. The convoy is a one-time bigger transfer to replace the Concord's losses; missing it,
  letting it reach Sentinel or destroying the transport ends the heist.
- Heist: the transport keeps going at 7.5U a minute (~8 min Lumen to Sentinel); the fighters engage, the transport doesn't stop; the crew
  hacks and shoots its impulse drive to slow it. The briefing gives insider intel on all three ships.
- Heist: the escorts' scan range is 15U (given in the briefing). Inside it without a valid code before
  departure, the escorts come out to fight; the convoy still leaves on schedule. A missed convoy means the
  crew pays the Works from its own credits. The GM screen gets Transport faster / slower for playtesting.
- Heist: the convoy runs **on a schedule**, not on proximity: the briefing says the next big transfer
  leaves Lumen Exchange in 15 minutes, with a countdown objective; time to get in place and pre-scan.
- Heist: ambient Concord patrols are suspended from the briefing until the heist ends.

- Hob Works trigger: Rezkov over and all three Phase II arcs over (Ledger, Boneyard with the survivors
  rescued, Corsair), then 5 board jobs after the last of them.
- Hook: port news at Independent ports ("Mara Quill left a message for your crew…"), no hail; hearing it
  sets the objective "Meet Quill at Hob's Landing".
- Briefing: three or four short comms pages (context, breakthrough, goal and the cash problem, the pitch);
  Rezkov only refers the crew to the Works; the beacon's Science DB entry covers everything the briefing
  says.
- The fake transponder is made by the Works' engineers, not Rezkov.
- Built: every Science DB change pops up on Science, Operations and Single Pilot, entries within a second
  sharing one pop-up (players missed the "[Science]" log lines).

## Decisions made (2026-11-22)

- **The Hob Works heist is a train job:** intercept a Treasury convoy from Lumen Exchange to
  Sentinel Fleet Yard (the escort job reversed): two fairly tough escort fighters and a large,
  lightly defended freighter to disable and board. Backstory: with the battle groups gone, the
  Concord is pouring money into Sentinel to rebuild its fleet. The players do it, not the Ledger AI.
  Regular Concord forces respond (no Audit Service: its records were purged); the arc should bring
  a real battle or two. The fake transponder stays (getting into position). Haul ~12,000 cr.
  Sentinel Fleet Yard may move further from Lumen Exchange.
- The chief engineer is **Anton Marchetti** (male, for balance: the cast already has Quill, Kael and Sauvola); the beacon costs **10,000 cr** (the ~12,000 haul leaves
  ~2,000 for upgrades); the Hob Works waits for the Ledger arc (`ledger_arc_done`, any outcome).
  Convoy ships (recommended): 2 × Adder MK8 escorts (hull raised to ~100), an Equipment Freighter 5
  prize with one weak rear beam.
- Sentinel Fleet Yard moved 25U south (Core radius 55 -> 66 to keep it inside). The Hob Works
  starts after any Boneyard ending if the lifeboat survivors were rescued; without the archive the
  research is the survivors' and the beacon costs 15,000 cr.

## Decisions made (2026-11-21)

- **The cure** goes through the lifeboat survivors and the Hob Works, not Thresh: Dr. Mara Quill
  (senior researcher on the reversal program) and the Works' chief engineer (ex-Applied Research).
  New Arc 5a (meeting, heist, build). Seeds built now: Quill named in the pickup hail and records;
  her report line ("The Concord was very close to a cure, but the political fallout…"; "We're headed
  to Hob's Landing… exceptional engineers"); the no-survivors pointer; the chief engineer in Hob's
  Landing lore.
- **The finale** is a broadcast station deployed and defended in the Maw, not a warhead into a rift.
- **Kael** returns through Rezkov's hand-over of the AI (Ledger, if `kael_alive`): she buried the
  Audit Service's report; "our interests might now be more aligned than we thought".
- **The Concord's fracture** waits for a mission after the playtest (all three parallel arcs
  succeeded); Arc 6 is an option, not a commitment.

## Decisions made (2026-11-10)

- The Maw arc hard-requires all three Phase II arcs; no in-Maw fallback.
- ~~The finale's objective is one warhead into the rift~~ — superseded 2026-11-21: a broadcast
  station deployed and defended (see Arc 5).
  The 90 seconds is the escape (`cascade`).
- Concord is absent from the climax; Kael (she/her) is a small staging beat and
  the follow-on lead.
- Corsair `failed`/`declined` costs the escort wing only; no hunters in the finale (2026-11-15: the betrayal branch was dropped).
- Fail state restarts from `staging`, never `hook`.
- Two arcs eligible at once is acceptable; no trigger staggering.
- The verse's Maw garrisons are cleared and replaced by the arc's own.

## Decisions made (2026-11-15)

- Corsair arc reworked: single hook (non-hostile raider hail on entering the Gauntlet), escort to
  Blackwater, Reva's briefing, a forward-depot raid with commandable Corsair escorts, and the
  battle. No betrayal branch: defend or decline. (The mine wall, its gap and corridor were replaced
  on 2026-11-18 by a thickened ring round Blackwater and a Battle Lab set piece.)
- Corsair arc: one prep mission (the raid); each raid escort lost is replaced from Blackwater; declining
  the final battle after the raid is `failed`, only a refused hook is `declined`.

## Decisions made (2026-11-13)

- **Arcs are linear.** One phase path; from a phase an arc goes to the next phase, to `done`
  with an outcome flag, or back to an earlier phase (failure restart). Decisions end the arc or
  continue it; variation lives inside phases as flags. Rule and engine warning: missions_api.md,
  "Linear arcs".
- Corsair arc: Defend is the single path (superseded 2026-11-15 by the Corsair design: no
  betrayal branch; defend or decline).
- Ledger arc built: rumor → Thresh → Rezkov → three fragments → power drain + audit fleet →
  Rezkov holds the ledger. The audit sweep and `partial` outcome were dropped.

## Decisions made (2026-11-12)

- Arc 6 (the Concord Republic) is an optional serial after the finale. It requires `liberation`
  or `mercy` and a living Kael; `quiet` ends the campaign.
- The two factions are `Concord Imperial` (loyalists, hostile) and `Concord Republic` (Kael's
  side, friendly); Republic reputation aliases Concord.
- The rally is three wings (Corsair, Ashgrave, Independent), at least two required. The
  Independent wing is a task chain, never a reputation check.
- The convoy is an arc-owned multi-leg escort, not the stock escort job.
- Kael's Science DB entry: Settlement War fighter who questioned her superiors, then a Concord
  special-operations investigator seeking the truth; unlocked at Rezkov M3.
- Fail restarts from the last station, with no penalty.

## Open questions / tuning

- ~~Who takes the Boneyard data to the Hob Works~~ — decided 2026-11-21: the survivors go there
  themselves; Arc 5a is the crew's beat at Hob's Landing. Thresh does not broker it.

- ~~Arc 6, 1: Kael dead~~ — decided 2026-11-12: Arc 6 does not happen (no deputy).
- ~~Arc 6, 2: no Corsair ally~~ — decided 2026-11-12: Arc 6 requires both fleets destroyed,
  which implies the Corsair `defended` path, so the ally always exists.
- **Arc 6, 3: which station is the seat of government?** The plan uses Ostia Highport (the
  Core's largest port) as the final fight and Lumen Exchange (the trading floor, where the
  Magistrate sat) as the mid-route stop. Confirm.
- ~~Arc 6, 3: seat of government~~ — confirmed: Ostia Highport final, Lumen Exchange mid-route.
- ~~Arc 6, 4: Sentinel Fleet Yard~~ — decided 2026-11-12: no hack and no assault. The Imperial
  fleet is a finite pool; the crew exhausts it by destroying each wave. The escort itself is
  the challenge. Tune by wave size and Kael's hull, not by side objectives.

- ~~Boneyard trigger gate~~ — decided: gated on `rezkov_arc_done` (or `rezkov_declined`). Phase II arcs load ~10 vague seed rumors (priority 2) via `M.on_load` while waiting, and 3 actionable hooks (priority 5) once started.
- ~~Rift anchor / EMP hit detection~~ — moot since 2026-11-21 (no warhead).
- Liberation kill threshold, anchor platform strength, wave sizes, and whether
  three anomaly scans is too slow for Science under fire — playtest numbers.
- Does the player template's tube accept EMP without `weaponTubeAllowMissle`?
  Verify on the actual `Flavia P.Falcon` template.
- Ledger arc: drain rate (3/s after the 2026-11-17 playtest; was 5), audit fleet delay (60 s) and size, and whether energy-zero
  should be instant loss — playtest numbers. (The audit sweep was dropped 2026-11-13.)
- Follow-on arc (Kael / normalisation): in scope for this campaign or a new one?
