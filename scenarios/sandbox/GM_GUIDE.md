# The Drift — GM Guide

## Quick Start

Needs Empty Epsilon **EE-2026.09.22PR or newer** (only tested on the EE-2026.09.22PR pre-release).

1. **Install**: unzip a release zip into your EmptyEpsilon folder (on macOS,
   `EmptyEpsilon.app/Contents/Resources`), or from the repository: `python tools/install.py --ee <EmptyEpsilon folder>`
2. **Start EmptyEpsilon server** (with `httpserver=8080` in options.ini)
3. **Select scenario**: "The Drift"
4. **Optional**: Start AI director on GPU PC: `cd director && python main.py`
5. **Crew connects** to their stations

## Scenario Settings

### Campaign
- **Continue** (default): Keeps credits and upgrades from previous sessions
- **Fresh start**: Wipes save, resets to stock ship

### Starting Credits (Fresh start only)
- **Modest (200)**: Enough for small repairs or one basic upgrade
- **Comfortable (500)**: Can buy a decent upgrade immediately
- **Well-off (1000)**: Multiple upgrades immediately

### Director
- **On** (default): the game reports events to the AI director, if one is running. The director
  observes and keeps notes for you; it does not change the game.
- **Off**: nothing is reported. The game plays exactly the same.

## Which Ships Fly

The Magpie starts at Port Vesper and is the only ship in the story arcs. On the ship selection
screen, **Create player ship** lists one entry per named freighter ("Light Freighter: Raven",
"Light Freighter: Jackdaw", ...): pick the ships of the crews playing tonight. Each entry's
description shows that ship's saved credits and upgrades; the same entry next session brings
them back. A lost Magpie is rebuilt by picking "Light Freighter: Magpie". However a freighter is
made, it starts with the same stock loadout (no nuke or mines, 2 homing missiles, 2 engineering
crew) before its own upgrades go on. Details: `docs/GM_SHIP_MANAGEMENT.md`.

## What Players Can Do

### Explore
- **18 stations** across 5 suns (The Drift universe map is in `docs/verse_map.svg`)
- **Regions**: Safe (Core, Border, Rim) → Risky (Gauntlet, Deep Shroud, the Pit) → Dangerous (Blackwater, Boneyard) → Deadly (Maw).
  The Shroud and Halcyon Rest are rated safe (no danger pay) but Shroud Raiders patrol them.
- Scanning objects reveals salvage, derelicts, interesting details

### Trade
- **Hail freighters** for rumours about profitable routes
- **Hail stations** for local news and "any jobs?" opportunities

### Salvage
- **Debris fields** in every region — scan pods to reveal value (5–20 cr each, higher in dangerous zones)
- **Combat drops** — destroyed enemy ships leave 1–3 salvage pods; value scales with zone danger
- **Derelict ships** have logs (scan fully to read them)
- Salvage supplements missions rather than replacing them

### Upgrade
- **38 upgrades** in 12 component lines (hull, shields, beams, missiles, tubes, engines,
  thrusters, reactor (with coolant: Coolant I 300 cr, 110%; Coolant II 800 cr, 125%), repair drones,
  sensors, probes, shuttle bay), from 150 to 2,500 credits, and the heavy freighter frame at 20,000; the top levels
  escalate (sensors 500 / 1,000 / 2,000, turn 200 / 800 / 2,000, acceleration 300 / 1,000 / 2,500,
  Shield IV 1,800, Armour III 1,100). Full list: `ee/ragtag/core/upgrades.lua`.
- **Handling** (each level needs the one before; the stock Light Freighter turns at 10°/s and
  accelerates at 10, forward and reverse; the top levels reach turn 18, above every stock frigate's 15
  and below the fighters', and acceleration 20, double the stock):

  | Upgrade | Line | Cost | Effect | Where |
  |---|---|---|---|---|
  | Re-bored maneuvering jets (Turn I) | thrusters | 200 | turn 10 → 13°/s | Ostia Highport, Hob's Landing |
  | Twin-nozzle thruster clusters (Turn II) | thrusters | 800 | turn 13 → 16°/s | Ostia Highport, Hob's Landing |
  | Vectored thruster array (Turn III) | thrusters | 2,000 | turn 16 → 18°/s | Ostia Highport, Hob's Landing |
  | Rewound impulse coils (Accel I) | engines | 300 | acceleration 10 → 13 | Ostia Highport, Port Vesper, Hob's Landing |
  | High-flow plasma injectors (Accel II) | engines | 1,000 | acceleration 13 → 16 | Ostia Highport, Port Vesper, Hob's Landing |
  | Courier-grade impulse drive (Accel III) | engines | 2,500 | acceleration 16 → 20 | Ostia Highport, Port Vesper, Hob's Landing |

  They sit in the existing thruster and engine lines, so they are sold where those lines already
  are (a shipwright sells every level of its lines). Combat thrusters (boost and strafe, 300) and the
  two engine tunes (top impulse) are separate chains in the same lines.
- Each shipwright is a **base for some lines** and fits every level of them. Science's database lists
  them in each **Ports** entry (the Shipwright field, e.g. "hull, reactor, beam", or "6 upgrade lines"
  with the list in the description).
- **Repair drones** (the repair line: "A pair of repair drones", "Another pair of drones", "Full drone
  complement"): Engineering's repair crew are small tracked robots (2026-12-21), 150 cr for two, up to 8. Ragtag's
  interface theme draws them as robots on Engineering's ship plan: on each PC, **Options → Interface theme →
  ragtag** (installed to `scripts/gui/`, also in the client zip; a PC on the default theme shows people). **Probes**: 60 → 120 → 180 U a minute (200, 250 cr): level 1 keeps pace with the ship at warp 4 (120 U a minute), level 2 outruns it.
- **The killdeer** (probe line, 300 cr): named for the bird that drags a wing as if broken to lead predators from its
  nest. Relay links a probe to Science and presses "Killdeer": a fake distress call for 90 s, once per probe.
  Concord patrols, port guards and lane pickets within 20U go to look for a minute (never ships an arc spawned,
  pirates, or a Concord ship already fighting or holding the crew); the ship within 8U when they arrive: -50 Concord.
  Code: `ee/ragtag/core/killdeer.lua`; details in `docs/GM_GUIDE.md`.
- **The launch and the heavy frame**: the shuttle bay (1,200 cr: Port Vesper, Hob's Landing, Dustmote Salvage) gives the ship a launch, the Finch (lost, it is bought again for 800 cr),
  flown from its own screens; the heavy freighter frame (20,000 cr, hull shipwrights) rebuilds the ship bigger with
  room for a second, the Linnet. Docked launches show on the ship's radar icon (the client zip's pictures). Details
  in `docs/GM_GUIDE.md` ("Launches and the heavy frame").
- **Hob's Landing (the Hob Works)** is the independent science and engineering port: sensors,
  engines, thrusters, reactor, shields and probes, everything Ostia Highport's yard fits, with no
  Concord papers. No upgrade is sold only at Concord ports. (In the Hob Works arc it builds Lullaby, the
  beacon the Maw arc tows in.)
- **Heavy bow tube**: 5,000 cr wherever torpedo tubes are sold, only for a ship on the heavy freighter frame. The bow
  tube fires large missiles (double damage and blast, half speed and turn). (Until 2026-12-23 it was the Road to
  Ostia's gift at Arbiter; the Republic gives no upgrades now.)
- **Fake transponder code** (availability earned in-game): 500 cr, sold only at the Hob Works once the
  crew has paid for Lullaby (Marchetti offers it at the end of the Hob Works arc). A consumable, not a
  component: each code is one press of Engineering's "Change transponder", and for 10 minutes the
  Concord reads the ship as clean (a wanted ship's patrols find nothing to stop it for; port guards and
  lane pickets let it pass). Its real standing is unchanged. Unused codes stay with the ship. Science
  DB: Ship Upgrades > Fake transponder. Code: `ee/ragtag/core/transponder.lua`.
- There is no warp upgrade (removed 2026-11-18).
- Upgrades belong to the ship that bought them: a second player ship has its own credits,
  standing, upgrades and job tier
- **Mission tiers are gated by a ship's total upgrade investment**, not upgrade count:
  - **<500cr invested** — delivery, salvage, escort and towing only (tier 0; tows get rarer at higher tiers)
  - **500–999cr invested** — hacking and tailing unlock (tier 1)
  - **1000cr+ invested** — boarding and destroy unlock (tier 2)
- Check current investment in the **Campaign Status** GM button

### Jobs

Dock at any friendly station and ask "Any work available?" — the station offers one to three
contracts, depending on its size and the ship's standing there. A ship can hold two at a time.
Types:

| Type | Pay range | Faction rep |
|---|---|---|
| **Delivery** | 50–130 cr | +reward with origin faction on complete; −reward on fail/expire |
| **Salvage** | 60–155 cr | Same; urgent salvage pays 1.5× |
| **Hacking** | 85–215 cr | Rep-neutral (relay hack is undetected) |
| **Destroy** | 100–250 cr | +reward with origin on complete (the target has turned Corsair and hostile by then: no kill penalty) |
| **Boarding** | 115–285 cr | −100 Corsairs on disable; +reward with origin on complete |
| **Escort** | 90–230 cr | +reward with origin on complete |
| **Tailing** | tier 1+ | +reward with origin on complete; −2× reward if the target is lost to the clock |
| **Tow** | like salvage (1.2×) | +reward with origin on complete; −reward on expire |

**Tow specifics:** "We got a call..." A broken-down ship is waiting somewhere quiet (no danger, no patrols), within
60U. Within 2U of it, Engineering gets "Attach tow beam"; the ship trails 1.5U behind on a visible pale blue tow beam (a 3 degree cone), hauling costs up to 3 energy a
second, and anything faster than half of warp 1 (15U a minute) snaps the line: warp 1 with Engineering's warp power at
about 50%, Science reading "Tow speed". Bring it within 4U of the port, then dock: "Got 'em home".
Common at tier 0, rarer as the crew moves up. Achievements: We Got a Call (first tow), Recovery Crew (ten).
Once the ship has upgraded, some tows say **"Raiders about."** (tier 1: up to one raider, tier 2: up to two; +15% pay
each, plus 100 cr for missiles). The raiders (Shroud Raiders posing as rival recovery outfits, "Jake's Towing & Salvage", "Interspace AAA" and the like: an Adder MK5 and an MT52 Hornet, with impulse 20% above the tow line's limit, 18U a minute, so a tow can't outrun them) show up 10U out just after the line first goes on;
their leader hails the crew to cut her loose, and they attack at once. They break off once the tow is home.

Time limits scale with distance. Failing or letting a mission expire costs the crew the **full reward amount** in reputation with the issuing faction.

**Hacking specifics:** The target is a stationary, armed comms relay (Relic, beam arcs with gaps between them, indestructible until hacked). Relay must hack any system to 75% (Relay's hacking screen counts up, "hacked 75%"; the brief says "up to 75% hacked"). Active relays jam scan probes within 5U.

**On Relay**, each job is one short line saying what to do next ("Deliver to Halcyon", "Destroy Iron
Gull", "Return to Vesper"); arc objectives are one short line each too.

### Combat
- **Corsairs** ambush in the Gauntlet and Blackwater
- **Shroud Raiders** (Corsairs who never answered to Blackwater) ambush in the Shroud, Halcyon Rest and the Deep
  Shroud: always hostile, whatever the Corsair standing, and no standing lost for destroying them
- **Relic drones** guard the Boneyard (war machines, hostile to all), with three old **gun platforms**
  (two lances, one barrage) well away from the Ashgrave Annex. The platforms fire HVLI shells at any
  crew in range (6-7U), can be destroyed, and come back each session. The Boneyard arc's Annex hack
  quiets them with the drones for the rest of the arc; once the crew has left after it, the Boneyard turns
  hostile again, drones and guns alike (`docs/GM_BONEYARD_MISSION.md`). Hailed, drones and platforms answer in
  base64 (decode it).
- **Hollow ships** in the Maw (deadly — avoid early game)
- **Concord patrols** do inspections when rep ≥ −200; below that threshold they spawn as hostile and attack on sight
- **The Pit** (south of the Deep Shroud, nearer it than the Maw; `ee/ragtag/world/pit.lua`): an unsanctioned
  fighting ring, a 15U loop of dense asteroids with one opening on the west, by the pit boss's station. Rumors point
  crews at it roughly. Tier 2 ships only (1,000 cr of upgrades). Relay talks to the pit boss and picks one of three
  opponents (easy, a good match, hard: the Drift's own enemy types, matched by time-to-kill), each with a purse that
  grows with how tough they are: the opponents' threat × `PIT.PURSE_RATE` (1.0) × the card's premium (`PIT.PREMIUM`:
  easy 1.0, good match 1.3, hard 1.7), within 300–9,000 cr; roughly 450 / 1,000 / 1,000+ cr for a new tier-2
  ship, more as its Pit skill brings tougher cards (lowered 2026-12-10: bouts were paying several times what jobs
  do). The opponents
  appear across the ring, hostile, holding their ground (eight luxury yachts, Independent and Concord, parked in
  small parties of three, two, two and one round the outside, watch: scans say they are there to watch and bet; they can't be destroyed); the crew has 60 s to get in through the opening. Lose by
  not getting in, leaving the ring, yielding or being destroyed; win when every opponent is down or one leaves the
  ring. When it's over, the pit boss hails the crew with the result (a win and its purse, a runner, a forfeit for
  leaving the ring or never coming in; held until Relay's channel is free). After a bout that was fought, the same
  hail asks the crew how it was, with the five ratings (1 far too easy ... 5 far too hard) as replies, so every fight
  is rated. Left unanswered, the question opens the crew's next call to the pit boss (and he hails once more about
  1.5 minutes later); a yield mid-fight is asked on the same channel. The rating goes in the fight log and sets the
  ship's skill, so the next card follows it. No standing is lost for anything that
  dies in there. One bout at a time; 2 min before the same ship fights
  again. The pit boss's station is a port: docked there a ship is repaired (1 hull a second),
  recharged and sold missiles (15 cr each). Every bout is logged in the fight log (`BOUT`, source "pit"). GM: World Plugins... → The Pit...: the bout
  in progress, End bout (no result), Refill the ring, crew numbers for the fight log, and each ship's **skill** with
  a 1-5 rating for its last fight (for a GM playing alone; the crew is asked by the pit boss's hail, and Relay also keeps five rating buttons until the fight is rated). Skill is
  each ship's own rating for the Pit (saved with the ship): wins that cost little raise it and the next three
  cards get tougher (and pay more); hard fights and losses lower it. It learns from the 1-5 rating when given,
  else from hull lost (above all), the lowest shields and energy. The pit boss is Sione Taufa.
  The Pit's station has no station-defender fighter (`no_defender` in the verse data), so nothing else flies
  through the ring.
- **Destroying a ship that was not your enemy costs −200 rep with that ship's faction (Independent, Concord or Corsairs; a friendly Corsair counts as Corsairs), charged to the ship that made the kill. Enemies cost nothing (Corsair patrols and raiders, hostile Concord ships, job targets that turned on the crew), nor do ships in a story-arc fight, Relic or Hollow ships**

### Space whales
- **Leviathans** (`world/whales.lua`, Kuri148's): harmless giants, the neutral Wildlife faction. On their own, a
  rogue passes a ship in quiet space about once an hour and a pod migrates past about every two hours (each at a
  random time; ports carry a rumor while a pod crosses). The GM sends more from World Plugins → Whales (by a ship
  for demos, near or passing a ship, migrations) and switches "On their own" off. Any ship can target one; hurt, it
  flees. Science's Fauna entry has their lore. Details: `docs/GM_GUIDE.md`, "World Plugins: Whales".
- **The Crossing** (after two board jobs): Dr. Ilse Marrow at Halcyon Rest charters a survey of a pod, then a whaler
  comes for a calf. `docs/GM_CROSSING_MISSION.md`.

## GM Tools (Buttons)

The GM screen's buttons, top to bottom:

- **Campaign Status**: the primary ship's credits, upgrades (with investment and job tier) and
  reputation; a line for every other player ship; then statistics, story arcs and achievements
- **Reputation...**: a ship's standing per faction, with what each level means (with several ships,
  pick the ship first). Select a faction to adjust it by +50 or −50
- **World Plugins...**: switch each ambient system on or off and tune it: Proximity Spawns
  (per-zone None / Low / Medium / High, "Trigger Spawn Now", "Faction zones: ON/OFF": the faint faction colour over
  each faction's patrol zones on Relay's and Science's long-range radar, on by default; the same switch is at the top of
  World Plugins...), Station Defenders, Salvage Clusters, The Pit
  (density, reward), Station Traffic (density), Rumors, Science Database
- **Jobs...**: work cooldown on/off, job distance (short / medium / long), credits +50 / −50 (a pair
  of buttons per ship when there are several), and GM-written jobs:
  - **New delivery...** builds a delivery job. **From** / **To**: select a port on the map and press
    **Use map selection**, or pick it from the list. **Cargo**: Random (picked when posted, to suit the
    starting port) or one of the board's cargoes, which brings its own briefing and arrival lines (the GM
    screen has no text box, so there is no typed description; play the briefing over comms if you want).
    **Time** and **Pay** start at what the board would offer (marked *suggested*) and follow the ports
    until you change them. **Kind**: `[SPECIAL]` (outside the 2-job cap, no standing lost if it fails) or
    normal work (counts toward the cap, costs standing if it fails, looks like any other job). **For**:
    each ship in turn, then any ship.
  - **Post at <port>** puts it on the starting port's board for that ship (or every ship) until taken.
    **Assign now** hands it straight to the ship, wherever it is (a normal job needs a free slot). The
    draft is kept, so posting a second similar job is quick; **Clear draft** starts over.
  - **Posted GM jobs...** lists them: **Withdraw** one still on a board; a taken one shows who has it.
    A GM job is never re-offered after it is delivered or fails. Posted jobs last for the session only.
- **Ship Upgrades...**: pick a ship, then grant or revoke upgrades on **that ship** and view its
  status sheet (see `docs/GM_SHIP_MANAGEMENT.md`)
- **Missions...**: the twenty-three story arcs (listed, with when each starts and a link to its GM guide, in
  `docs/GM_GUIDE.md`; the order as a flowchart in `docs/MISSION_FLOW.md`), each marked ■ finished, ▶ running,
  □ available or × not available: trigger conditions, state, "→" buttons to jump an arc to any phase, phase
  helpers (e.g. the Ledger's "+100 energy", and "Satisfy done jobs" while it waits for its two board jobs) and
  "Ship → <place>" travel shortcuts. Each arc's buttons are in its GM guide
  (`docs/GM_<ARC>_MISSION.md`). **Mission criteria** shows what the arc is,
  each condition, "Result: ALL MET" or "do not start", and once the arc is over "Mission completed" and
  its outcome. The state the arc is in now shows "▶" instead of "→" (none while waiting or disabled).
  **Disable / Enable** (on any arc, running or finished) first resets the
  arc to "never happened": every flag of the arc, its done flag included, and its state
- **Backup campaign / Restore campaign**: six numbered save slots (see Saving, below)
- **Sounds...**: sound cues on or off, with test buttons

## AI Director Console (Browser)

If the director is running, open `http://<director-pc>:8765/`. **The director is
observation-only**: the model watches the session and can write you private notes. It cannot
hail the crew, spawn anything, or change credits, standing or the story.

- **Live view**: the event feed, the ships' state, active jobs, beats, the model's notes
- **GM instructions / standing directives**: tell the model what to watch for or summarise
  ("keep a running tally of what the crew promised to whom")
- **Say (from NPC)**: you speak to the crew as a station or ship. The model can help draft the
  line; you send it. Arrives as a real hail when the speaker is a callsign in the game
- **Set objective / Rename ship / Restore campaign**: GM-only console actions

Requests like "spawn two Corsair scouts" do nothing: there is no such action. Use the World
Plugins menu ("Trigger Spawn Now") or EmptyEpsilon's own GM tools to create ships.

## Session Flow

### Opening (5-10 min)
1. Crew spawns docked at Port Vesper
2. Hailing Port Vesper the first time gets the dockmaster's welcome and warning
3. Crew can buy upgrades, hail for rumours, check credits
4. Crew undocks when ready

### Middle (30-60 min)
Crew decides what to do: jobs from the station boards, salvage, exploration. Encounters come from the world itself (patrols by zone, see the Proximity plugin) and from the story arcs as their conditions are met. The AI director, if on, keeps notes for you.

### Closing (5-10 min)
1. Crew docks at any friendly station
2. Optionally press **Backup campaign** and pick a slot to keep a restore point (the campaign also autosaves every minute and on every story or credit event), then quit
3. Credits, upgrades, reputation, stats and story flags persist
4. Can start a new session anytime with **Campaign: Continue**

## Tips for Great Sessions

### For First-Time Crews
- Use **Starting Credits: Comfortable (500)** — enough for a first upgrade right away
- Give them 10 minutes docked to explore the station menu
- Suggest they "hail Port Vesper for rumours" to get hooks
- Point out the danger zones on the map (Relay shows region names)

### Using the AI Director Effectively
- **Start with standing directives**: tell it the session length and what you want tracked
- **Read its notes at quiet moments**: it summarises where the crew is, what changed, and what is open
- **Build on previous sessions**: it keeps a summary of each session for the next one
- **Speak through it**: use "Say" on the console to voice a station or ship yourself

### Without the AI Director
- Nothing in the game depends on it: jobs, patrols, arcs and saves all work the same
- Use the GM buttons to give credits, adjust standing, tune patrols and drive the story arcs
- Hail the crew as NPCs yourself (EmptyEpsilon's GM hail)

### Pacing
- **30-minute session**: One goal (visit station X, salvage the Gauntlet, escort a freighter)
- **60-minute session**: Multiple activities, 1-2 encounters, exploration
- **2-3 hour session**: Epic journey, multiple jobs, character development

### Upgrade Progression

| Investment | Typical point | Mission tier | Notes |
|---|---|---|---|
| 0–499cr | Session 1 | Tier 0 | Delivery, salvage, escort and towing |
| 500–999cr | Session 2–3 | Tier 1 | Hacking and tailing available |
| 1000cr+ | Session 3–4 | Tier 2 | Boarding and destroy available |

### Region Recommendations by Investment
- **Stock / <300cr**: Core, Border, Rim safe zones
- **300–600cr**: Gauntlet (risky but good salvage), Shroud edge
- **600–1000cr**: Deep Shroud, Boneyard (dangerous but valuable)
- **1000cr+**: Blackwater Reach, the Pit (tier 2 only), Maw approaches (deadly)

## Troubleshooting

### "AI director offline" on GM screen
- Director isn't running, or can't reach EmptyEpsilon server
- Check `director/config.toml` has correct `[ee] url`
- Ensure `httpserver=8080` in EmptyEpsilon `options.ini`
- The game is unaffected: the director only observes

### Crew is overwhelmed by enemies
- **World Plugins... → Proximity Spawns → Spawn Zones...**: set the zone to Low or None
- Or switch Proximity Spawns off for a while (existing patrols are removed)
- Or manually destroy some enemies (GM → click ship → destroy)

### Concord turns hostile mid-session
- Concord spawns hostile when reputation drops below −200
- Rep drops from: failed inspections (−100 to −150), jammer destruction (−50), killing a Concord ship that was not hostile (−200)
- Raise rep via Concord Waypoint Galen donations (+50/100cr) or completing jobs with Concord-aligned stations
- GM can manually adjust rep via the **Reputation...** button

### Saving
- There is no End session or Save campaign button: the campaign autosaves every minute and on every story, reputation, credit and job event
- **Backup campaign** copies the campaign into one of 6 numbered slots (labelled with play time and credits); pressing a slot again saves over it
- **Restore campaign** replaces the live save with a slot after a confirmation, then asks you to restart the scenario and choose Continue. Saving is paused until you restart, and your previous save is kept under `<campaign key>.before_restore`
- **Campaign Status** shows credits, upgrades, reputation, stats, story arcs and achievements

## Files

- **Scenario**: `scenarios/sandbox/scenario_80_ragtag.lua` (The Short Haul, the competition:
  `scenarios/shorthaul/scenario_81_shorthaul.lua`, see `docs/GM_GUIDE.md`)
- **Campaign save**: Server's `scriptstorage.json`, key `ragtag.campaign.sandbox`
- **Director memory**: `director/director_memory.json`
- **Bible**: `scenarios/sandbox/bible.md` (context for AI director)
- **Other ships' records**: in the same save, under `extra_ships` (one per ship, by callsign)
