# GM Operations Guide — The Drift

Running a session of The Drift: free exploration, job contracts, faction consequences, and wrap-up.
For the competition scenario, see **The Short Haul** below.

> Ragtag needs Empty Epsilon **EE-2026.09.22PR or newer** and has only been tested on the
> EE-2026.09.22PR pre-release. Install from a release zip: unzip it into your EmptyEpsilon folder
> (on macOS, `EmptyEpsilon.app/Contents/Resources`). More detail: `scenarios/sandbox/GM_GUIDE.md`
> (buttons and settings), [GM_SHIP_MANAGEMENT.md](GM_SHIP_MANAGEMENT.md) (several ships),
> [REPUTATION.md](REPUTATION.md).

---

## Before You Start

**Every bridge PC needs the client zip** (`ragtag-client-N.zip`, from the same release as the server's). Clients
draw the stations' radar icons (Ragtag's own, by station size), the Science database's pictures, the space whales
and their songs, and the repair-drone theme from their own copy. A PC without it shows a magenta square for every
station, blank pictures and no whales. For the robot crew on Engineering, pick **ragtag** in that PC's **Options →
Interface theme**.

### Scenario settings

| Setting | Recommendation | Notes |
|---|---|---|
| **Campaign** | Continue *or* Fresh start | Continue carries credits and upgrades from prior sessions. Fresh start for a new group. |
| **Starting Credits** | Comfortable (500 cr) | Lets the crew take their first mission and buy one upgrade without waiting. Modest (200 cr) works for a grittier feel. |
| **Director** | On | With a model running, the Director watches the session and keeps notes and summaries for you. It observes only: the game plays the same with it On, Off or not running. |

### What the GM screen shows

- **Campaign Status** — credits, reputation per faction, upgrades purchased
- **Active Jobs** — current mission type, tier, and phase
- **Session Info** — session number, time exploring, encounters, visited regions
- **GM Buttons** — Campaign Status, Session report, Reputation, World Plugins, Jobs, Ship Upgrades (per ship), Missions (story arcs), campaign backup / restore
- **Session report...** — the end-of-session report, for closing the night: **Preview (GM only)**, then **Show the
  crew** puts it on every crew console of every ship (a message to dismiss) and notes it in the ship log. It covers
  this session only: each ship's credits and their change, money earned and spent, jobs done by type (and failed),
  story arcs finished (with their outcome) or moved on past their hook, new achievements, new places, ships destroyed
  by faction, and standing changes. It names no arc the crew hasn't reached (the Twelve Fragments stays quiet until
  Lisk). Its **FIGHTS** section lists every fight of the session, rated by its numbers: *Brutal* (the ship lost, or
  under 25% hull), *Hard* (under 50%, or 40% of the hull lost), *Solid* (10% lost) or *Easy*, with the enemies, where,
  how long, how low the hull went, kills, and the odds (favoured / even / outmatched). Every fight is noticed, whoever
  started it (patrols, job targets, arc fleets, the Pit): `ENCOUNTER`, `world/combat/encounter.lua`. Every fight
  outside the Pit is also kept in the fight log as a **field** row, with the Concord's warp jammers (dropped near the
  ship, shot down, seconds braked) and the crew's 1-5 rating buttons on Relay afterwards (as the Pit's are): read
  them with `python3 tools/fight_stats.py scriptstorage.json --source field`.
- **The Pit aims for hard fights** (2026-12-20): a *Good match* should feel *hard*. Rated 4 it holds; rated 3 (a
  good fight) the next offers get harder; only 5 (far too hard) eases them (`PIT.EXPECT`).
  With the AI director running, **Show the crew** also ends the session for it: it writes the session's summary and
  a "Last time..." recap from the report, the fights and everything it saw that session, and saves them in
  `director/sessions/` (`sandbox-s012.md` and `.summary.json`). A session closed without the report is summarised when
  the next one starts.

> **Director tip:** Open the GM console at `http://localhost:8765/` on a second screen to see event summaries and track what's happening.

---

## Session Flow

### Opening (5-10 min)

Crew spawns docked at Port Vesper. Let them explore the station menu, buy a first upgrade if they have the credits, and hail for rumours before undocking.

### Middle (30-60 min)

Crew runs jobs, explores regions, and accumulates credits and rep. Encounters come from the zone the ship is in (the Proximity plugin) and from the story arcs. Watch for:

- **First docking** — crew learns the comms flow (hail → job board → accept). Let it happen naturally.
- **First combat** — a proximity spawn in the Shroud or Gauntlet. Good moment to let it breathe.
- **Concord inspection** — if they wander into the Core, the Arbiter Line or the Escrow Marches (south of both) with middling rep, Concord will warp-jam and hail. The relay officer has 60 seconds to respond. Their choice.
- **Pirates who talk** — Corsair gangs (Gauntlet, Blackwater) and Shroud Raiders often come in under a white flag
  (the "Parley" faction: nobody's beams fire), stop 7U out and demand a toll. Relay has 45 seconds: pay, haggle once,
  threaten (works when the crew clearly outguns them), bluff that the Concord is coming (better near a Concord ship or
  port), say they're friends of Blackwater (Corsair standing 200+), or refuse and fight. Corsairs at -400 standing
  demand nothing: they attack. In any pirate fight, a gang that's losing may halt and offer to pay the crew to let it
  go, one that's winning may offer to leave for a price, and the crew can hail them to demand a surrender (likelier the
  more damaged they are). Surrendered crews wait: hail within 3U to take them prisoner (a bounty, Concord standing up,
  Corsair down) or let them go (the Corsairs remember). Destroying a surrendered ship costs Corsair and Concord
  standing. Firing on a gang under a white flag breaks the deal (after a 4-second grace for shots in flight).
  **World Plugins... → Proximity Spawns → Pirate parley: ON/OFF** switches all of it off (pirates attack on sight).
- **Rep consequences** — the Relay console logs every rep change and flags threshold crossings. Good moments for a line from you (a GM hail).

### Story arcs

The story arcs (the table below, from Rezkov to the finale's Road to Ostia) unlock as the **primary ship** (the
Magpie) earns standing and invests in upgrades;
other ships work the job boards only. **Missions...** on the GM screen shows each arc's conditions
(**Mission criteria**: what the arc is in a sentence or two, then each condition met or not, "Result: ALL
MET / do not start", and once it is over, whether it was completed and how), its state, and its state
buttons in order: "→ Hook" jumps there, and the state the arc is in now shows "▶" instead (none while it
waits for its conditions or is disabled). **Disable** resets the arc and keeps it off; **Enable** resets it
and lets it start on its own again. Helpers for the current phase come last.
In every phase that sends the crew somewhere there is a travel shortcut, **Ship → <place>** (e.g. **Ship →
Hob's**): it puts the Magpie 5U from the place, undocked and stopped, so a playtest can skip the flight.

The order at a glance, as a flowchart of what opens when and what depends on what:
[MISSION_FLOW.md](MISSION_FLOW.md).

| Arc | Starts when | What it is | GM guide |
|---|---|---|---|
| Rezkov | Independent standing 500+ and 600 cr of upgrades | A fixer's job that turns political | [GM_REZKOV_MISSION.md](GM_REZKOV_MISSION.md) |
| Ledger | Rezkov over (or declined), 800 cr of upgrades, 2 board jobs since | A data heist in Concord space, and an audit | [GM_LEDGER_MISSION.md](GM_LEDGER_MISSION.md) |
| Boneyard | Rezkov over (or declined), 800 cr of upgrades | A rescue that leads to a Concord archive and a fleet battle | [GM_BONEYARD_MISSION.md](GM_BONEYARD_MISSION.md) |
| Corsair | Rezkov over, 1000 cr of upgrades | Blackwater asks for help against a Concord fleet | [GM_CORSAIR_MISSION.md](GM_CORSAIR_MISSION.md) |
| Hob Works | Ledger, Boneyard (survivors rescued) and Corsair over, then 5 board jobs | The cure gets designed; the crew robs a Treasury convoy to pay for it | [GM_HOB_WORKS_MISSION.md](GM_HOB_WORKS_MISSION.md) |
| Cold Chain | The Hob Works funded, then 3 board jobs | One-off money job: lift the Tamsin fever cure from Ostia's depot (3,000 cr) | [GM_COLD_CHAIN_MISSION.md](GM_COLD_CHAIN_MISSION.md) |
| The Bounty | Rezkov over, 1,000 cr of upgrades | One-off money job: catch a fugitive bookkeeper in the Deep Shroud, alive (2,000 cr, or 3,000 to let him go); the first Shroud bounty | [GM_BOUNTY_MISSION.md](GM_BOUNTY_MISSION.md) |
| The Lamplighter | The Bounty over, then 2 board jobs | Shroud bounty 2: Petra Corran hides among the Shroud's buoys, disguised as one; scan to find her (and reset tampered buoys, 50 cr each); she drops mines as she runs. Halcyon (2,000 cr alive, 1,000 dead) or let her go at Dustmote for the raiders' schedule (800 cr) | [GM_LAMPLIGHTER_MISSION.md](GM_LAMPLIGHTER_MISSION.md) |
| The Claim Jumper | The Lamplighter over, then 2 board jobs; never alongside The Holdout | Shroud bounty 3: Juno Marsh's stolen ore hauler dark among mined rocks; disable it, take her, tow it home to Breaker's Claim past her partners (2,500 cr), or hand her to Blackwater's cutter (1,800 cr) | [GM_CLAIMJUMPER_MISSION.md](GM_CLAIMJUMPER_MISSION.md) |
| The Raider Captain | The Claim Jumper over, then 2 board jobs | Shroud bounty 4: Saint Brennan's warrant for Cass Dunmore; beat the Gallows Bird and its wing in the Shroud's heart until he strikes; the Mission (3,000 cr) or Blackwater's cutter (3,500 cr) | [GM_DUNMORE_MISSION.md](GM_DUNMORE_MISSION.md) |
| Thin Air | Rezkov over, the ship has a launch, then 2 board jobs | A charter fare (twice a fare) across empty space; the power bus fails halfway (every system 5%, warp dead, the air running out): the launch buys a regulator at the nearest yard while a towing outfit circles (bluff them, or fight the tug: it carries a regulator); out of air, everyone aboard dies | [GM_THINAIR_MISSION.md](GM_THINAIR_MISSION.md) |
| The Holdout | Rezkov over, 1,500 cr of upgrades; never alongside The Claim Jumper | One-off money job: hold Breaker's Claim against three waves of Shroud Raiders (3,000 cr) | [GM_HOLDOUT_MISSION.md](GM_HOLDOUT_MISSION.md) |
| The Collection | Rezkov over, 1,000 cr of upgrades | One-off fight: docked at Calder's Reach, the Concord warp-jams 20U round it and a collection crew (an Atlantis and two Phobos) comes for the Magpie; no running (2,500 cr) | [GM_COLLECTION_MISSION.md](GM_COLLECTION_MISSION.md) |
| Repo | Rezkov over, 1,000 cr of upgrades | One-off fight: docked at Halcyon Rest, a mayday: a Concord customs cutter (an Atlantis, with a Phobos escort) tows the Grey Heron to Arbiter with her crew aboard; disable it (don't destroy it), board it, return her crew to the Heron (500 cr from them) | [GM_REPO_MISSION.md](GM_REPO_MISSION.md) |
| The Crossing | 2 board jobs | Short side job to show off the whales: Dr. Ilse Marrow at Halcyon Rest charters the crew to survey a leviathan pod (scan an adult and a calf, record two songs, don't spook them); then a whaler comes for a calf (400 cr, 600 with no whale startled or lost) | [GM_CROSSING_MISSION.md](GM_CROSSING_MISSION.md) |
| The Lone Survivor | A shuttle bay; then within 30U of the derelict (between Hob's and Lastchance) with a Finch (aboard or out) and over 500 cr | A derelict with one life sign; the survivor, Jarek Sloane, pays for passage to Tamsin Hollow, then cripples the ship, takes every credit and steals the Finch for Halcyon Rest. Disable and dock to get it all back, plus a 1,500 cr bounty at Hob's | [GM_SURVIVOR_MISSION.md](GM_SURVIVOR_MISSION.md) |
| Rigged | The Lone Survivor over with Sloane caught or escaped, the news of his escape heard, then 2 board jobs | Sloane, on a yacht at the Pit, offers three times the purse to throw the next bout convincingly (a shield to zero, a quarter of the hull gone, then run out of the ring). He bets against them and never pays, and jump-drives out every way; a dive that fools nobody gets them barred from the Pit for 30 min. Win anyway: he blames them to the Lady Fortune syndicate, whose stake he lost, and its enforcers (the hard card) jump them 20U out under an indestructible warp jammer | [GM_RIGGED_MISSION.md](GM_RIGGED_MISSION.md) |
| Ice Haul | Rezkov over | One-off money job: tow a comet fragment, with two raiders coming for it, from round Kestrel to Hob's Landing (1,000 cr); the first tow line | [GM_ICEHAUL_MISSION.md](GM_ICEHAUL_MISSION.md) |
| The List | Boneyard over | Small side mission: Marit Sauvola at Lastchance pays for scans of Hollow ships' registries (100 cr each, 400 a job), looking for her parents' ship, the Kittiwake; ends when the crew finds it | [GM_LIST_MISSION.md](GM_LIST_MISSION.md) |
| The Maw | The Hob Works funded, then 10 board jobs, and one set of scans reported to Sauvola (The List) | Tow Lullaby past Hollow that hunt by EM noise to the Maw's release zone, broadcast, sample three sleepers, wake the Pale Sun (Liberation, or Mercy if too many were killed) | [GM_MAW_MISSION.md](GM_MAW_MISSION.md) |
| The Broadcast | The Maw done and celebrated at Hob's; Thresh hails 10U out | The finale, part 1: Rezkov and Kael (or her deputy Haddad); hack three guarded broadcast relays in Concord space and air the evidence; its strength (1-3) sets how much of the Concord goes Republic | [GM_BROADCAST_MISSION.md](GM_BROADCAST_MISSION.md) |
| The Twelve Fragments | From the first session (Lisk once the Road to Ostia is won) | Long-running side mission, standalone: twelve alien fragments in faint gravitational anomalies; found by chance, then with Professor Lisk at Ostia Highport; seated in the hub off Vesper, answered with the phrase their glyphs spell (Cistercian numerals, BIP-39 words), they open a gate; flying through ends the session. Glyph images need the client install | [GM_FRAGMENTS_MISSION.md](GM_FRAGMENTS_MISSION.md) |
| Road to Ostia | The Broadcast done; report at the forward base | The finale, part 2: take the Concord's ports one hard fight at a time (Arbiter, Galen, Lumen if the broadcast was weak, Ostia): jammers, hackable guns, guards to scan and turn; free missiles at taken ports, and the launch fetches free supplies from them mid-fight; Vane goes down with his ship (5,000 cr, Concord standing +1000, a victory screen) | [GM_OSTIA_MISSION.md](GM_OSTIA_MISSION.md) |

Each arc's GM guide (spoilers) covers its premise and place in the campaign, triggers, phases, GM
buttons and what it leaves for later arcs, with design notes at the end. Arc objectives show as one
short line on Relay and Operations.

### Closing (5-10 min)

Close the night with **Session report...** → **Show the crew**: this session's money, jobs, story, achievements,
places, kills, standing and fights on every crew console (Preview it first). With the director running, that is also
when it writes and saves the session's summary and "Last time..." recap (`director/sessions/`). GM quits any time (the campaign autosaves; use
**Backup campaign** for a restore point). Resume with Continue next session.

Backup slots are labelled with when they were made: **"2: S12 1h05 4200cr"** is slot 2, saved in session 12, an
hour and five minutes into it, with 4,200 credits (balances over 10,000 show as "12k"). EmptyEpsilon's scripts have no
access to the real date or time, so the session and the time into it stand in. **Restore campaign** shows a slot's
details (its session, the time into it, the campaign's total play time then, the credits) before you confirm.

---

## Quick Reference

### Reputation effects

See **[REPUTATION.md](REPUTATION.md)** for the full mechanics reference — reward formula, all thresholds, Concord inspection flow, and donation opportunities.

**Quick summary:** Rep is unbounded. Changes log to Relay immediately with current standings. Destroying a ship that was not your enemy costs −200 rep with that ship's faction (Independent, Concord or Corsairs; a friendly Corsair counts as Corsairs), charged to the ship that made the kill. Enemies cost nothing (Corsair patrols and raiders, hostile Concord ships, job targets that turned on the crew), nor do ships in a story-arc fight, Relic or Hollow ships; failed or expired jobs cost −(reward amount).

- **Concord:** inspections at rep ≥ −200; spawn hostile at rep < −200. Below −200 the Concord port guards (one defender per Concord port) also attack a ship that comes within 5U of them, and stand down once it is 10U from the port or its standing recovers. The lane pickets do the same within 10U of them, chasing to 20U from their post before resuming their beat. Raise rep via Concord Waypoint Galen donations or Concord-faction jobs.
- **Independent:** job board thins below 0, goes dark below −400. Raise via Saint Brennan's Mission donations or any job completion.
- **Corsairs:** patrol frequency scales with rep; job board same thresholds as Independent.

> Watch the Relay console for threshold-crossing alerts — good moments to lean in with a hail of your own.

### Danger by zone

| Zone | Threat | Max spawn |
|---|---|---|
| Safe (Core, Border, Rim safe zones) | Concord inspections only | Scout |
| Risky — the Gauntlet | Corsairs | Medium (with upgrades) |
| Risky — the Shroud, Halcyon Rest, the Deep Shroud | Shroud Raiders (Corsairs who never answered to Blackwater: always hostile, no standing) | Medium (with upgrades) |
| Dangerous — Blackwater, Boneyard | Corsairs / Relic drones (and three old gun platforms in the Boneyard) | Heavy |
| Deadly — the Maw | Hollow | Heavy (always) |

### Upgrade tiers

| Investment | Mission tier | Unlocks |
|---|---|---|
| 0–499 cr | Tier 0 | Delivery, salvage, escort, towing (fewer tows as the tier rises), passengers |
| 500–999 cr | Tier 1 | Hacking, tailing |
| 1000 cr+ | Tier 2 | Boarding, destroy |

### Launches and the heavy frame

- **Shuttle bay** (1,200 cr at Port Vesper, Hob's Landing and Dustmote Salvage; on sale only once the campaign has
  **20 jobs done**, every session counted (the count the job achievements use), and the heavy frame likewise, since it brings launches: until then the shipwright lists it with
  "not yet" and the count, as a line in its text, with no Buy button; the GM's Ship Upgrades menu grants it regardless.
  The count is for a ship's first bay only: a ship that has ever had the bay or the frame can buy it again whatever the
  count, so taking it off and selling it back works) gives a ship the **Finch**: a small launch (one forward laser, one
  forward tube with three HVLI, warp 1, one repair drone) that is built straight into the clamp once the ship is in open space. A crew
  member flies it by picking it on the ship list. It keeps its carrier's books (credits and standing) and
  never takes the carrier's upgrades. Out flying in a fight it is a target too (since 2026-12-28): an enemy sent after
  the ship (the Pit's opponents, patrols, pirates, job and story fights) goes for the ship or a launch within 6U of it,
  more often the nearer, and picks again every 20 s; in the Pit only a launch inside the ring. Destroyed in a fight, it leaves **Crew remains** where it died, named for the players
  who were at its stations ("Crew remains: Ana, Ben"; three names at most, the scan lists them all). Those are the names
  each PC gives on EmptyEpsilon's main menu: a PC never given one goes by its computer login, so have the players type
  theirs. Flown into, the remains bring its hold's cargo home (no credits); the first one lost earns the **Man Overboard** achievement. Lost, it stays lost (in the save) until one of those three shipwrights sells a
  replacement (**Replace the Finch**, 800 cr; the clamp survives). The GM can replace it free: **Ship Upgrades →
  <ship> → Replace Finch** (or Linnet). To make the crew buy one, for a loss the save never recorded (one lost before
  these rules came back the next session) or a story reason, use **Ship Upgrades → <ship> → Finch lost** (not
  while it is out flying: dock it first): its launch leaves the clamp and the three yards offer the replacement.
  It lives and dies with its carrier (since 2026-12-30): when the ship is lost, its launch goes with it, in the clamp
  or out flying (not "lost": no crew remains, no replacement to buy, anything in a flying one's hold gone), and the
  rebuilt ship has it back in the clamp. One already lost stays lost.
  Don't take the bay off for that: that takes the clamp too. Lost with the ship itself, it comes back with the ship. While it rides the
  clamp the main screen shows it (a small tug) on the ship's stern flank (the Linnet on the other flank), but it has no blip, name
  or beam arc on any radar and patrols ignore it; launched, it reappears. (The engine turns a docked ship to face away
  from its carrier's centre, so the launch actually docks on the bow and only its model is drawn on the stern. A launch
  docked from any angle is reseated there. **Ship Upgrades → <ship> → Launch placement...** nudges the model aft,
  out, up and its size live; **Show numbers** gives the values to keep.) The ship list shows it as "Independent
  Launch Finch" either way. With launches in the clamp, the ship's
  radar icon shows them on the outside of its hull at the stern (one, or one on each flank with the heavy frame); the
  bridge PCs need the client zip for that icon (without it they show a small magenta square for the ship).
  What it picks up counts for the ship: the ship's salvage-job cargo and story pickups (fragments, cash boxes) at once;
  salvage credits (since 2026-12-28; shown on the launch as "Salvage aboard: N cr"), munitions crates, hull patch kits
  and the Ledger's power cells ride home in its hold and go to the ship when it docks (the GM status sheet lists the
  hold; lost with the launch, its crew remains bring it home). Spending is always from the ship's account.
- **Heavy freighter frame** (20,000 cr, hull shipwrights): the end-game hull. The ship's model changes; hull x1.5,
  shields x1.3, energy x1.25, racks x1.5, one more repair drone, a third beam mount and a rear mine tube (four mines,
  restocked at ports), for 10% less speed and 15% less turn. Room for two launches: the Finch and the **Linnet**.
  Every upgrade carries over, whenever it was bought.
- GM: both are in **Ship Upgrades** (Hull and Shuttle); the ship's status sheet lists its launches (aboard or out,
  hull, HVLI). Taking the frame off removes the Linnet; taking the bay off (without the frame) removes the Finch.

### the killdeer

- **Distress-call spoofer** (300 cr, sold where probe upgrades are). Relay selects a probe and presses **Link to
  Science**; Relay (and Operations) then has **Killdeer**. Pressed, the linked probe fakes a distress call for 90
  seconds (once per probe). Concord patrols, Concord port guards and lane pickets within 20U go to look, search about
  a minute, then go back to work; each answers a call once. Ships an arc spawns never answer, nor do pirates, a
  Concord ship already fighting the crew (its target within 5U), or one with a ship stopped for inspection.
- **Caught**: if the crew's ship is within 8U of the probe when the searchers get there, -50 Concord standing.
- It has a page in the ship's systems ("Killdeer") and a section in the Bootlegger's Guide to Concord Patrols.
- GM: in **Ship Upgrades** (Probes, "Killdeer").

### World Plugins: Whales

Space whales (contributed by Kuri148) turn up on their own now and then (rogues and the odd migration, see **On their
own** below), and whenever you send them, from **World Plugins... → Whales**. They are
harmless: no weapons, ships pass through them, and they turn away and swim off faster when a ship comes within
1.5U. While a ship is within 10U they sing now and then. They carry no name on the radar (Science reads
"Space whale"). They belong to the **Wildlife** faction, at war with nobody:
- **Targeting:** any ship can target one. It has a hull: 400 for an adult, 160 for a calf.
- **AI ships** leave them alone unless ordered to attack. For a whale hunt, select a ship and order it to attack a
  whale.
- **Hurt:** a whale flees whoever hurt it for 30 seconds. With the **Temper** at **grudge** (below), a clear attack
  does more.
- **Rocks and mines:** asteroids and mines go off when a whale touches them, so whales swim round them (and round
  planets, black holes and stations), slowing down to thread a dense belt like the Gauntlet. Playtest 2026-12-28: a
  whale swam straight into an asteroid field and died; **Avoid rocks: ON/OFF** switches this.
- **Killed:** the director hears of it (a `whale_killed` event). Killing one costs no standing. It leaves two casks of **Whale oil** and two slabs of **Blubber** where it died,
  100-200 cr in all (a calf half), paid to whichever ship flies into each (a launch's take to its carrier).
- **Ambergris:** one lump per migration, worth 200 cr. One adult in each pod carries it; a minute or more into the
  crossing, the first time a player ship is within singing range (10U), it lets it go in its wake. If that whale is
  killed first, the ambergris is among its spoils. Never more than one per pod. The buttons act on the player ship you have selected on
the map, or the campaign's ship:

- **Whale status**: how many are swimming, each migration and how long it has been under way, each lone whale's region
  and depth.
- **Whale by ship** (for testing and demos): a whale 2.5U dead ahead of the ship, crossing its bow, so the main
  screen shows it at once; just outside the 1.5U where it would shy away. It lingers like the next one.
- **Whale near ship**: a whale 6U from the ship that drifts round there for the **Linger** time (5, 10 or 20 min,
  or always), then swims off and is gone 40U on.
- **Whale passing ship**: a whale that comes from 20U away, passes about 3U from the ship and swims on out of sight.
- **Migration...**: a pod (**Adults** 2-8, **Calves** 0-3, swimming beside them) at a **Speed** of 0.1-0.4U/s
  (0.15 by default: 100U in about 11 minutes). **Past the ship** sends one across the ship's position, 40U each way;
  the routes (**Deep Shroud→Cinder**, **Rim→Arbiter Line**, **Brennan's→Gauntlet**) cross the Drift from beyond one
  region to beyond the other, through the regions between. The pod is gone at the far end. **As if on its own** starts
  the kind the whales choose themselves (below), port rumor and all.
- **Songs: server / client / off**: **server** (the default) plays them on the server machine's speakers, like every
  other sound cue; **client** plays them on every connected screen, louder the nearer the ship, which suits remote
  crews (each client needs the client zip, which carries the songs); **off** silences them.
- **On their own: ON/OFF** (**on** by default since 2026-12-22):
  - **Rogues:** about once an hour (any time from 30 to 90 minutes after the last), a lone whale passes a ship in
    quiet space (danger 0).
  - **Migrations:** about every two hours (1 to 3 hours after the last), and never while another pod is out (yours or The
    Crossing's), a pod of 4 adults and 2 calves crosses. It passes a ship in quiet space, so a crew sees it, or takes
    one of the Drift routes when no ship is in quiet space. While it swims, ports pass on a rumor saying where
    ("Haulers say there's a pod of leviathans crossing near the Rim. Nobody saw this one coming either."), gone with
    the pod.
  - Switch it off for a session where whales would get in the way.
- **Avoid rocks: ON/OFF** (on by default): whales steer round asteroids, mines, planets, black holes and stations.
- **Depth: random / above / below / level**: how far off the plane whales swim. **random** (the default) is anywhere
  up to 180 m above or below; **above** and **below** keep them 60-180 m off it; **level** puts them on the plane.
  Each whale slowly rises or dives (1.2 m/s) toward a new depth every minute or so, and a pod keeps together round one
  depth. Whales already out swim into a new setting. Only the 3D views (the main screen, Single Pilot) show it: on the
  radars and to everything else a whale is where it always was. **Whale by ship** starts within 50 m of the plane so
  the main screen sees it at once. **Whale status** shows each lone whale's depth. (2026-12-29: the first try went
  ten times as far, 1.8U, and was too much up and down.)
- **Temper: grudge / peaceful** (**grudge** by default since 2026-12-30): what whales do about a ship that attacks
  them.
  - **peaceful**: a hurt whale only flees, as ever.
  - **grudge**: a ship (or its launch) that does 40 damage to whales in a session, or kills one, is marked for good.
    The mark is saved on that ship's record, so it lasts across sessions. Less than that (a stray shot, missile
    splash) only gets a warning: the whale's song turns sharp. From then on every adult whale that
    comes within 10U of a marked ship hunts it (calves never do). The ship's launch shares the mark and is hunted
    out flying, but never while it rides the clamp: there the whale goes for the carrier (playtest 2026-12-30: it
    picked the Finch in the clamp and killed it first, so the rebuilt Magpie had none). The status lists the
    grudge once, under the ship. It closes in, circles about 2U out and sings at
    the ship. Each song is an EMP pulse that takes 20 off every shield segment every 6 seconds and never touches the
    hull. It always sings first: three pulses (about 18 seconds) before its first charge and one between charges,
    even at a ship with its shields off (playtest 2026-12-30: a crew with shields off was rammed on sight). After
    that, once the shields are off or every segment is at a quarter or less, it rams: a charge at 0.7U/s, far faster
    than a ship on impulse, turning hard, 60 hull damage on contact. Then it swims on through, comes round and
    starts singing again. It gives up a hunt beyond 15U. A ramming whale goes straight, rocks or no rocks, so a crew
    could lead one into a field. The whales still show as neutral on the radars (the engine's hostility is faction
    against faction, and every player ship shares one), so Weapons' "next enemy" skips them. The pod in **The
    Crossing** hunts a marked ship too. Science's Fauna entry warns of it.
  - **What the crew is told:** what Science's sensors pick up comes as a pop-up on Science, Operations and Single
    Pilot, not as a ship's log line: the warning ("the whale's song has turned sharp and loud. It knows who fired."),
    the mark ("...They will remember the Magpie."), the first pulse ("Science sensors show the whale songs have
    changed and are now targeted at us.") and a charge ("...It is coming straight at us."). Nothing about shields,
    and nothing in the ship's log (a ram is obvious when it happens).
  - Switching back to **peaceful** calls every hunt off but keeps the marks. **Whale status** lists the marked ships
    and how many whales are hunting each.
- **Forgive ship**: clears the selected ship's mark (or the campaign ship's).
- **Remove all whales**.

**Moving a whale on the map.** Drag it like anything else and it stays where you put it. A lingering whale makes
that its new home; a travelling one swims on from there. Each whale is drawn by 25 objects at one spot: its radar
body plus 24 poses, one per frame of the fin stroke. So a box selection over a whale lists all of them, and a click
may pick a pose rather than the body. Either way, dragging moves the whale. Deleting the selection removes it; deleting
only a pose does no harm (it's made again).

Science's database has a **Fauna** section from the start, with a **Space leviathans** entry: what spacers know
and tell each other, which fits whatever you send. Pods cross the Drift now and then, with no pattern anyone has
found, coming out of the Deep Shroud along the same old roads (the Migration... routes). Their song carries 10U, and the Deep Shroud's "tones that
aren't quite noise" may be leviathans singing. Lone **rogues** turn up without a pod, nobody knows why (a Whale near
ship or Whale passing ship). There's talk of a quiet trade in leviathan oil and bone where the Concord doesn't reach.

Every client draws the whales from its own copy of the client zip (`scripts/ragtag/models/`): a bridge PC without it
shows a whale's radar blip but nothing on the main screen. Nothing about the whales is saved between sessions. The
**Whale Range** lab (`install.py --labs`) is a test range with the same menu.

### World Plugins: Doors

**The doors** (`world/doors.lua`) are the fragments' makers' other work: four pairs of folds in space, each pair far
apart (150U or more), every door 25U or more from a port. One, **the Vesper Road door**, sits on the straight line
from Port Vesper to Hob's Landing in the Rim, so a crew on that lane flies past it; its partner, **the Galen door**,
is a back door into the Arbiter Line toward Ostia. They sleep until the crew takes its **first ancient
artifact** aboard (the fragments arc wakes them), then stay for good.

How the crew finds and opens one:
1. **Science sees it.** A door has no radar blip and no 3D model. On Science's long-range radar its gravity and electrical
   signature makes the **blue and red signal bands spike together** in its direction. Science clicks there to select it
   (no blip needed). Before a scan it reads only "An unusual fold in space." The scan is a **triple scan** (three
   passes, no simple stage), and from any range Science can scan it gives its **resonance** (a frequency, e.g. 540 THz:
   "It resonates sharply at a single frequency... as if energy tuned to it could excite it"); the door is logged in
   the Science DB (**The doors**).
2. **Close in (4U), carrying an artifact.** A door answers the artifacts: only the ship with a fragment aboard (found
   and not yet seated in the hub) makes it show. That's the crew's main ship, or the Finch while one it picked up rides
   in it (until it docks back in its clamp), or the main ship with Lisk's coupler fitted. Other ships fly past unseen.
   **Science's reading hints at it:** within 20U of that ship the door's description gains a line, "From the artifacts
   in the Magpie's hold, a faint warmth answers it.", a low hum at 10U, a strong thrum at 4U, a clear tone at 2U (before
   a scan too, so it helps the crew find one). It shimmers onto short-range radar as a faint violet dot that brightens as the ship closes, full
   at 2U, and it counts as an enemy so Weapons can target it and the beams fire on it.
3. **The crew works out the rest.** Nothing tells them to shoot it: the scan gives only the frequency. The answer is
   the beam lasers, whose frequency Weapons sets (the same 400-800 THz scale): tuned to the resonance, three hits
   within 30 s open it. Nothing is logged on a hit, right or wrong: each right hit **heats its glow** on the radar,
   violet through red and orange to near white as it nears opening, cooling back to violet as the hits fade out of
   the 30 s, and that colour is the only sign of progress. A beam at the wrong frequency does nothing. If a table is
   stuck, a nudge from you: "lasers have a frequency too".
4. **The gateways:** the far door opens too, on the same clock, and both doors themselves vanish the moment they
   start to open (nothing left to target or scan: only the gateways, which can't be targeted), so both ends grow to 1U across over about 12 s, hold
   30 s, and shrink away over about 10 s together. They have no gravity: they pull and move nothing, so Helm has to fly
   into a disc. Any ship that does comes out of the other gateway, about 1-1.3U ahead of it along its heading
   (outside that disc, so it isn't sent straight back), keeping its speed: the crew (systems shaken a little: impulse,
   maneuvering, warp and reactor) and any patrol on their tail. A quick crew can turn round and go back through
   before it closes. The Science DB then names where it leads. **Probes cross too:** a probe Relay sends into a
   gateway comes out of the far one on the same heading and goes as far past it as it was sent past the near one
   (clicked 5U beyond, it stops 5U beyond the far gateway); one sent right at the gateway stops just outside the far
   disc. Linked to Science, it's a look at the far side before the crew commits.
5. **Cooldown:** gone since they opened, both doors of that pair stay away for a minute after the gateways close, then
   quietly return.

The pairs: the Calder door (past Calder's Reach) and the Rim door; the Cinder door (beyond the Cinder Fields) and the
Lastchance door; the Halcyon door (south of Halcyon Rest) and the Marches door (the Escrow Marches). What the crew has
found, read and crossed is kept in the save. The first crossing earns the hidden achievement **The Long Way Round**.

A door has **no label** on the radar or on Science until the crew has scanned it (the radars would draw any name over
the empty spot), then its name ("Calder door"); a door first reached by crossing to it is named too.

**World Plugins → Doors**: Door status (every door's state, note and what the crew knows); Awake ON/OFF (wake them
early, or put them to sleep); Reveal all doors (everything known in the Science DB); Forget all doors (back to
undiscovered, for testing: nothing found, read or crossed, the Science DB section gone, every door unscanned and
unlabelled again; they stay awake, and The Long Way Round stays earned); Open a door... / Close a door...;
End cooldowns; Ship to a door... (8U east of it, outside the glow); and the tuning: Cooldown (30/60/120/300 s), Open time (15/30/60/120 s), Hits to wake
(1/2/3/5), Shake (0/0.1/0.15/0.3). Switching the plugin off takes the doors out of the world.

### World Plugins: Rumors, Combat and the Pit

- **Combat...**: **Combat status** pops up the fight log's size and, for each ship, its crew number, Pit skill and
  the fights it had this run (won, rated). **Combat tuning...** tunes the enemies near the crews while they fight:
  - It lists every enemy ship within 20U of any player ship, nearest first (**Show:** switches to the ships you
    have selected on the map). Each line: callsign, type, distance, its **dial** and its **AI**.
  - **The dial** (0.8 to 1.5, 1 = as built) is how hard a ship fights: top speed, beam fire rate and missile
    reload by the dial, acceleration by its square root, turn rate and missile agility by half its change. Beam
    range and damage per hit never change, so nothing on the crews' screens gives it away.
  - **The AI**: as built, base (closes to beam range and brawls), fighter (strafing passes), missile volley (lines
    up missile shots from long range) or evasion (keeps its distance).
  - Press a ship for **Dial - / Dial + / Dial 1** and **AI: ...** (cycles); **All: dial - / +** and **All: ... AI**
    act on every ship listed.
  - **New enemies: - / +** sets the dial every enemy gets the first time it turns up hostile near the crews
    (patrols, the Pit's opponents, arc fleets, your own spawns). 1.00, the default, leaves them as built; a ship
    you tuned by hand keeps its own. Fights in the fight log record the enemies' dial (`en_dial`).
  - **AI by hull: ON/OFF** (on by default): at the same first sight, the fast, forward-armed light hulls (MT52
    Hornet, Adder MK5 and MK8, WX-Lindworm) fly as fighters, making strafing passes; every other hull keeps the
    base AI. The middle frigates (Phobos, Stalker, Nirvana) stay on the base AI until the combat lab says
    otherwise. A ship you gave an AI by hand keeps it. The Pit's opponents fly the same way, but they stay in the ring
    (playtest, 2026-12-20: they ran at the start): invisible markers round the rocks and across the opening make the
    AI plan its routes inside, as it steers round mines, and an invisible wall just inside the rocks catches any that
    still try. The crew's ship comes and goes through the opening as before.
  The fight log (BOUT), the opponent offers (MATCH), the dial (TRIM) and the tuning (TUNE) live in
  `ee/ragtag/world/combat/`, with PILOT, which only the Combat Arena uses so far.

- **Rumors...**: **Rumors: ON/OFF**; **Rumor status** pops up every rumor an "any news?" can turn up now,
  by priority: its category, where it is told (any station, or one faction's stations), and its chance per
  ask (hooks, priority 5+, a story arc's way in, are told on 30% of asks, so an arc can take a few visits
  to turn up and the crew has the open Drift meanwhile; on the other asks, below that a tier is
  drawn by its weight among those with something to tell at that port, then a rumor in it: leads 4 weigh 21,
  news 3 13 (each aftermath line told once, then gone), seeds 2 8, flavor 1 2 (the Pit) and the background pool 0 8, so how many rumors a tier holds does not
  change its odds; they share a 5-minute cooldown per ship). Each tier's line shows its chance per ask. The
  background pool is one `<random>` line at priority 0.
  **Clear injected** drops every arc and plugin rumor for the session.
- **The Pit...**: **The Pit: OPEN/CLOSED** removes the Pit altogether for this session (the pit boss's
  station, the asteroid ring, the yachts, its rumors and any bout) and puts it all back. **Pit status** pops
  up whether it is open and, for each ship, its upgrades against the 1,000 cr (tier 2) the pit boss
  books at, and what else stands in the way (a bout running, a cooldown, too far from the ring). While it is
  open, the station and the ring are on the map whatever the ships' upgrades; only booking a fight waits for tier 2.
  The Pit's job board has deliveries of its own, three in four of its deliveries: a fighter's remains or ashes, a
  dead fighter's purse or belongings, a death notice, a flight recorder for a family that doubts the fight, and
  (urgent) a hurt fighter in a stasis pod or, from tier 1, donor organs (`port = "The Pit"` in `jobs/delivery.lua`).

### The director console (a browser, beside the GM screen)

The director watches the session and keeps notes and summaries for you; it only observes (since 2026-12-27 its
console sends nothing to the game either: a typed job is the in-game **Jobs... → New delivery...**). Run it
(`cd director && python3 main.py`; add `--mock-llm` to run it with no language model) and open the address it
prints, on a second screen or a tablet. Two tabs:

- **Notes**: the model's notes on what is happening, with the events behind them; **Ask** puts a question to it
  ("what did they do in the last half hour?", "who have they angered?"), answered in its next note; **Pause notes**
  stops the notes (it still records every event). **Session summaries**: each session's summary and "Last time..."
  recap, newest first. **Summarise now** writes this session's so far (marked partial).
- **Game status**: every status screen the GM menus pop up, full height and refreshed every few seconds:
  Campaign status; for each ship its jobs (and the GM jobs posted), standing and ship sheet; each story arc's
  state and trigger criteria; Rumors, the Pit and Combat. **Find** narrows the list to the panels whose title or
  text has what you type, and marks it in the text. The game only builds these while the console is open.

**The session summary.** Every event of a session and every note the model made is kept in
`director/sessions/<campaign>-s<NNN>.events.jsonl`. When you show the end-of-session report (Campaign → Session
report), the director writes the session's summary from those facts, the report and its fights:
`<campaign>-s<NNN>.md` (title, "Last time..." recap to read at the next session's start, what happened, the fights,
the report) and `.summary.json`, and adds it to the campaign log the model reads next time. A session closed
without the report (or with only a Summarise now) is summarised when the next one starts.

---

## If Something Breaks

- **Director offline** — nothing in the game depends on it. It only observes.
- **Player ship destroyed** — its crew loses half its credits (upgrades and standing are kept). The session goes on, even when every ship is lost (the GM screen says how to rebuild it); the crew is sent back to the ship screen. Rebuild a lost ship by picking its name on the **Create player ship** list: the Magpie comes back at Port Vesper (see [GM_SHIP_MANAGEMENT.md](GM_SHIP_MANAGEMENT.md)).
- **Concord patrol stuck or hostile** — raising rep with the **Reputation...** button stops new hostile patrols but does not call off one already there. **World Plugins... → Proximity Spawns**: switch it off and on again to remove every patrol.
- **LUA-Error in log** — check `EmptyEpsilon.log` for file and line number. Most errors are API calls on invalid objects after a ship is destroyed.

---

## The Short Haul

A one-shot competition (scenario 81, in the same release). Every crew flies a stock Light Freighter
with 200 credits; the richest ship when the clock runs out wins. Score is **net worth**: credits plus
the list price of the ship's upgrades. Nothing is saved, and The Drift's campaign is never touched.

- **Setting: Length** — 15 minutes, 30 minutes (default) or 1 hour.
- **Ships:** the Magpie starts at Port Vesper; other crews pick a named Light Freighter on
  **Create player ship**. Every ship starts with the same loadout and credits.
- **Start the clock** (GM button) when every crew is in: the job boards stay shut until then.
- During the race a **live leaderboard** (time left, the top five, your own place, at most 20 characters
  a line) shows on Relay, Operations, Tactical, Engineering+, Single Pilot and the alt Relay. No pop-ups.
- **At zero** (or **End the competition now**) the final standings pop up on every console and go in the
  ship logs; the leaderboard and clock go away and the ships fly on, on their own.
- Same universe, jobs, rewards, upgrade prices and reputation as The Drift; no story arcs, no survey
  pay. A taken job is replaced on the board at once, and boards favour short runs (**Jobs...** can change
  the distance). A lost ship costs half its credits, as in The Drift.
- GM buttons: **Start the clock**, **Standings** (each ship's credits and upgrade value), **End the
  competition now**, plus Reputation, Jobs (including **New delivery...**, a GM-written job: see the
  sandbox GM guide) and Ship Upgrades.
