# Playtest checklist

Covers what the headless tests (`tools/game_tests.py`) cannot play: real fights and hacks, several
clients, and the numbers left for a playtest. Tick items off, and note what felt wrong and *where*
(grid, phase, which station). Last updated 2026-12-18: Session 7 (everything since release 7: the launches reworked,
fragment polish, the Pit's deliveries, rated fights and the director's session summaries, and a regression pass over
the week's architecture clean-up) is the new, unplayed work; Session 6 (the Shroud bounties, the Twelve Fragments, the
Finch) and Session 5 (the finale) before it. Sessions 1–4 cover what was built from 2026-11-19 to 2026-11-25; the sections after them
were played in RC1/RC2 and are regression checks if time allows. The List, the Maw, the Collection and Repo were
played in early December; their GM guides keep their open questions ("Open for playtest" / Design notes).

GM shortcuts: **Missions...** → an arc → `→ <phase>` jumps straight to a phase; the helper buttons
(e.g. **Kill fleet**) skip a fight. In any phase that sends the crew somewhere, **Ship → <place>** (e.g.
**Ship → Hob's**) puts the Magpie 5U from it, undocked and stopped, to skip the flight. Use them to get to a
section, then play the section for real.

## Order of play

| Session | What | Sections |
|---|---|---|
| 1 | The Hob Works heist, with fake transponder codes | 1a, 1b |
| 2 | Tow jobs at tier 0 and tier 2 (raiders), then Ice Haul with its raiders | 2a, 2b |
| 3 | The one-off jobs: Cold Chain, The Bounty (and the asteroid ring), The Holdout | 3a–3d |
| 4 | The sniper beam, the Combat Arena, the Pit, the faction-zone tint and the other world changes | 4a–4d |
| 5 | The finale (The Broadcast, then the Road to Ostia) and the latest world changes | 5a–5c |
| 6 | The Shroud bounties, the Twelve Fragments, the Finch, the heavy frame, passengers, the session report | N1–N4 |
| 7 | Since release 7: the launches reworked, fragment polish, the Pit's deliveries, rated fights and session summaries; then a regression pass over the architecture clean-up | S1–S6 |
| Later | Regression: two ships, the older arcs, every job type | R1–R6 |

Already flown in spot checks: the tow line itself (it played well), the faction-zone tint, Ice Haul before its raiders
and the half-warp limit, the Boneyard fixes.

## Before you start

- [ ] Install into the play build: `python3 tools/install.py --ee <EmptyEpsilon>/_build/EmptyEpsilon.app/Contents/Resources`
- [ ] **Backup campaign** (GM main screen) so a bad session can be undone with **Restore campaign**
- [ ] Two player ships: the Magpie plus one picked by name on "Create player ship" (e.g. "Light Freighter: Raven")
- [ ] GM screen open on a separate machine or window; the director is optional
- [ ] For session 2's raiders, the ship needs tier 1+ (an upgrade bought); GM **Upgrades...** can grant one

---

# Session 1: the heist

## 1a. Hob Works Arc (after Ledger, Boneyard with survivors, Corsair; then 5 board jobs; or GM jump)

Details: [GM_HOB_WORKS_MISSION.md](GM_HOB_WORKS_MISSION.md).
- [ ] The hook: an Independent port's news leads with Quill's message; hearing it sets "Meet Quill at Hob's".
      Does the crew go to Hob's Landing on their own?
- [ ] The briefing at Hob's Landing: the four pages, then the four convoy pages. Does each fit the comms
      window without scrolling? Is the cash problem and the plan clear? The Lullaby and convoy-intel Science
      DB entries pop up on Science; the route map image in the convoy entry is readable
- [ ] The 15-minute countdown: enough time to reach Lumen, pick a spot and scan? Too much?
- [ ] The fake transponder ("Change transponder" on Engineering, "Code valid 9:59"): does Engineering notice
      it? Do they time it to the departure? Inside 15U without it, the escorts' warning hail, then a fight
- [ ] The run: the transport at 7.5U a minute (GM **Transport faster / slower** to tune). Does it feel like
      chasing a train?
- [ ] Disabling it: impulse **and** rear shield both down at once, each 90% hacked (Relay) or under 10%
      health (Science). Do they divide and conquer before the hack fades (~18 s from 100%)? Too hard?
      Does Relay hack while Weapons shoot? Docking to board
- [ ] Destroying it: the three cash boxes. Does the crew find and collect them?
- [ ] The escorts (Adder MK8, hull 100): a real fight? Do they leave a second player ship alone?
- [ ] The way home with the cash: a Concord patrol every 30 s until out of Concord space (normal patrols until
      5 minutes before the convoy leaves). The 15-minute delivery: tight or easy?
- [ ] Paying: "We have the cash." (Quill: "...the other 2,000 is yours for the trouble.") then "Deliver 10,000 cr
      to the engineers" ends the arc ("...it is going to take some time. We'll reach out again..."). Clear?
- [ ] A missed delivery (GM: let it lapse): Independent standing to -100, the shaming port news for 30 min,
      the late delivery accepted
- [ ] Rumors afterwards: the robbery and the Concord fallout (the yard layoffs, the Senate), each told once

## 1b. Wanted by the Concord, and the fake transponder

- [ ] Fake transponder codes (after paying the Hob Works): Marchetti's offer, the 500 cr code at the Hob Works
      shipwright, the pop-up on Engineering, "Change transponder" and "Code valid 9:59". With Concord standing
      below -200, do port guards, pickets and patrols really let the ship pass for the 10 minutes?
- [ ] With Concord standing below −200, a Concord port's guard ("CPV …") turns hostile once the ship is within
      5U of it ("…you are wanted by the Concord…" in the log), and gives up 10U from the port. Is 5U the right
      radius? Can a wanted crew still slip in and out of a Concord port?
- [ ] The Concord lane pickets (CPV Vigilant, CPV Temperance, CNS Lawgiver and CPV Forbearance) walk a
      slow beat round their posts and read as pickets ("Concord lane picket…"), not lost defenders
- [ ] The same pickets when wanted: hostile within 10U, they chase to 20U from their post and then go back to
      their beat. Too much on the lanes?

---

# Session 2: towing

Both use the same tow line (`ee/ragtag/world/shared/tow.lua`): its numbers apply to each.

## 2a. Tow jobs (the board; common at tier 0, rarer later)

- [ ] "We got a call..." details, then the "We'll get 'em home" button: reads right?
- [ ] The broken-down ship is somewhere quiet (no patrols), within 60U: easy to find from the grid?
- [ ] Engineering's "Attach tow line" within 2U; the pale blue line from the ship to the tow (main screen and
      radar), fading when it lets go. Still readable among weapons fire?
- [ ] **The half-warp limit**: the line takes half of warp 1 (15U a minute): warp 1 with Engineering's warp power
      at ~50%, Science (or Operations) reading "Tow speed: X of 15 U/min". Do the two stations find it together?
      Full-power warp 1 snaps it: clear? fair?
- [ ] The energy drain while towing (up to 3 energy/s at full impulse or warp): noticeable, not stranding?
- [ ] Home within 4U of the port, then dock: "Got 'em home". Pay right for the effort (like salvage, 1.2×)?
- [ ] How often they show up: common at tier 0, fewer at tiers 1 and 2? None with raiders at tier 0
- [ ] After upgrading: "Raiders about." tows; the brief warns ("expect company", hazard pay, 100 cr for missiles).
      The raiders show up 10U out just after you first hook up (rival-tow names: "Interspace AAA"...), their
      leader tells you to cut her loose, and they attack. Fair at one raider (tier 1) and two (tier 2)?
      They fly 20% faster than the line allows (18U a minute), so a tow can't outrun them: tense rather than
      hopeless? Cast off to fight, then re-attach: no new raiders. Hazard pay (+15% a raider, +100 cr) enough?
- [ ] Achievements: We Got a Call (first tow), Recovery Crew (ten); Jack of All Trades now needs a tow too

## 2b. Ice Haul (Rezkov over; or GM jump)

Details: [GM_ICEHAUL_MISSION.md](GM_ICEHAUL_MISSION.md).
- [ ] The seed rumor sets "Hob's Landing"; the water office's two pages (now warning about the raiders and
      half warp). Is the ice easy to find (a sector name; pale blue on radar, drifting round Kestrel)?
- [ ] Does the tow feel like towing (1.5U line, turning with 40,000 tonnes behind)?
- [ ] Two raiders 10U out the first time the line goes on (hail, then attack at 18U a minute). Too much right
      after Rezkov? Do they break off on delivery?
- [ ] The half-warp limit over a long haul (about 19U): tedious, or a good two-station job?
- [ ] "Release tow line" leaves the ice where it is
- [ ] The ice within 4U of Hob's Landing: 1,000 cr, Independent +75. Right pay with the two raiders?

---

# Session 3: the one-off jobs

## 3a. Cold Chain (the Hob Works funded, then 3 board jobs; or GM jump)

Details: [GM_COLD_CHAIN_MISSION.md](GM_COLD_CHAIN_MISSION.md).
- [ ] The seed rumors at Independent ports (the fever, the cure, Varga asking): hearing Varga's sets
      "Dr. Varga at Tamsin". Does the crew go?
- [ ] Varga's three pages at Tamsin Hollow: is the plan (dock at Ostia, Relay hacks the port to 75%) clear?
- [ ] At Ostia: does Relay find the port's shields on its hacking screen while docked? Does a wanted crew
      use a fake code to get past the port guard, and time it?
- [ ] With a code: "an unknown freighter", no chase. Without: Concord -300 and a patrol every 30 s until out
      of Concord space
- [ ] "Serum good for 14:59" on Relay: is 15 minutes tight or easy? Delivery at Tamsin: 3,000 cr in time,
      1,000 spoiled

## 3b. The Bounty (Rezkov over, 1,000 cr of upgrades; or GM jump)

Details: [GM_BOUNTY_MISSION.md](GM_BOUNTY_MISSION.md).
- [ ] The seed rumors: hearing the Dustmote notice sets "Bounty at Dustmote". Does the crew go that far east?
- [ ] Thresh's two pages: the notice, then the trail (a real sector in the Deep Shroud) and how to stop Long Odds
- [ ] Finding Long Odds in the nebula: probes and Science? Found within 8U: it runs, the escorts attack
- [ ] Long Odds (Phobos T3, 300 hull, 150 shields) can't be destroyed: impulse and rear shield both down at once
      stops it. Tough enough? Too like the heist? The escorts (Adder MK5s) a real fight?
- [ ] Ashby's offer (crypto credits, the keys in his head): do they read it? Do they argue? Dustmote for 2,000 and
      Independent +100, or Saint Brennan's for 3,000 and Independent -150

## 3c. The Deep Shroud's asteroid ring (during the Bounty)

- [ ] Rocks circling the black hole (7-13U out, about 3.7U a minute on the inside): visible, a hazard
      worth flying round, fun in the Bounty's hunt? Too many, too fast?

## 3d. The Holdout (Rezkov over, 1,500 cr of upgrades; or GM jump)

Details: [GM_HOLDOUT_MISSION.md](GM_HOLDOUT_MISSION.md).
- [ ] The seed rumors: hearing "Breaker's Claim is hiring guns" sets "Breaker's Claim". Do they find the new port
      (south of the Shroud, 18U north of Hob's Landing)?
- [ ] Calloway's two pages, then "We'll stay.": is a minute enough to get in position?
- [ ] Three waves out of the Shroud from two gates, ~19U north: half go for the Claim, half for the Magpie. Too
      easy, too hard? (Wave hulls, the Claim's 500 hull and cutting lasers, the 45 s gap: top of `holdout.lua`)
- [ ] Does the Claim's fighter help? Does the Claim fall if the crew leaves? 3,000 cr and Independent +150 when held
- [ ] Shroud Raiders in the Shroud, Halcyon Rest and now the Deep Shroud: still hostile after the Corsair arc's
      alliance? Their taunt ("Blackwater's rules don't reach in here") reads right? Too many in the Bounty's hunt?

---

# Session 4: ships and the world

## 4a. Upgrades

- [ ] **Sniper beam** (350 cr, at beam shipwrights): the other choice for the forward mount, never both. A 5° arc
      that reaches 3U, 8 damage every 8 s. Can Helm hold a target in 5°? Worth giving up the 50° forward beam?
      The shipwright hides the other mount once one is fitted
- [ ] Beam upgrades (coils, heavy emitters) apply to every beam, whenever it was bought: buy coils first, then the
      sniper beam, and the sniper still gets them (heavy: 3.4U). Removing a beam upgrade (GM) takes it off
- [ ] Faster probes (120 and 180 U a minute): worth the price? Do they change how Science scouts?
- [ ] **Coolant I / II** (300 / 800 cr, at reactor shipwrights): coolant 100% -> 110% -> 125%. Does Engineering use the
      extra to run more systems hot at once? Cheap enough to matter, not so much it breaks the heat game?
- [ ] Science DB **Ships > ... > Light Freighter**: the crew's own ship has an entry beside the Flavia P.Falcon
- [ ] Turn I–III (200 / 800 / 2,000) and Accel I–III (300 / 1,000 / 2,500) at Hob's Landing: does
      each level feel like a step? Turn III now stops at 18°/s (above every stock frigate, below the fighters):
      still worth 2,000 cr for the last +2? Is double the stock acceleration too much?
- [ ] Hob's Landing's shipwright (the Hob Works) sells sensors, engines, thrusters, reactor, shields
      and probes; its Science DB Ports entry has the new lore
- [ ] Science DB **Ship Upgrades** (top level): one entry per component with every upgrade's effect, price, prerequisite
      and the ports that fit it. Does it read well on the Science screen? Do crews use it to plan purchases?
- [ ] Science DB **People**: each profile shows its portrait beside the description. Readable at the Science
      screen's size? Do the faces fit the people as the crew meets them?
- [ ] GM **Ship Upgrades**: Accel and Turn are listed; revoking a level (e.g. Shield II) also revokes the levels above
      it, and the status sheet shows acceleration and turn rate
- [ ] **Tier-2 work** (1,000 cr of upgrades): the board now offers tier-2 variants (about a third of jobs), paying
      more (base 80). Do they read and play right? They had never been offered before
- [ ] Concord standing notices (`[Rep]` in the log) match what happens: at +500 the patrol still stops you but knows
      your callsign; below 0 a fee; below −200 attack on sight. A crew short of 100 cr can't pay the fee

## 4c. The Combat Arena (scenario 65; for the balancing itself)

Details: [scenarios/arena/README.md](../scenarios/arena/README.md).
- [ ] Two or more crews join from "Create player ship"; the GM fits upgrades per ship (Ship Upgrades...)
- [ ] Enemies...: the list, +1/+5/-1/-5/None, a type's info; Distance 2-10U and Faction; Spawn shows them frozen in
      rows ahead of the crews (do they sit still and hold fire?)
- [ ] START COMBAT, Freeze, START again; the report at the end (time, hull lost, both sides' strength): useful for
      judging a fair fight? Restore and Reset positions between rounds
- [ ] A ship lost in a round and made again under its name keeps the GM's upgrades

## 4d. The Pit (tier 2; south of the Deep Shroud)

- [ ] Do the rumors get the crew there ("south of the Deep Shroud ... not as far as the Maw")? Is the ring easy to
      find once close, and the opening obvious?
- [ ] The pit boss: the three offers and purses read right; the rules are clear before signing; he books only a docked crew (2026-12-28), and there's time to undock and reach the opening
- [ ] The spectators: eight yachts round the ring (Science scans: there to watch and bet; Relay can hail them)
- [ ] 60 s to get in through the opening: enough from the station? Is the rock dense enough that going over it
      hurts (35 a rock)?
- [ ] The fights: do the easy / good / hard labels feel right? (The pit boss's hail asks Relay to rate each one: it goes in the fight log. Does every bout get rated?) Do
      the opponents stay in the ring? Purses worth the risk (lowered 2026-12-10: rate 1.0, premiums 1.0 / 1.3 / 1.7; about 450 / 1,000 / 1,000+ cr)? Do crews now pick the harder cards? Docking at the Pit between bouts: repair, energy, missiles
- [ ] Losing: leaving the ring, yielding (hail the station: "We yield."), the 2-minute wait before the next bout

## 4b. The world

- [ ] Control tint: each faction's patrol zones show a faint colour on Relay's map and Science's long-range radar (Concord
      blue, Corsair orange, Shroud Raider rust, Relic olive, Hollow red). Still readable at half strength? Does it help
      crews plan routes? GM: World Plugins → "Faction zones: ON/OFF" (top of the list) turns it off and on
- [ ] Science DB **Regions**: a map of the whole Drift on the section, and one of its region on each entry, with the
      sector letters and numbers on the edges. Readable on the Science screen? Do crews use them to find places?
- [ ] The Escrow Marches (new Concord region south of the Core; Sentinel Fleet Yard and Valcourt moved 25U south):
      shake-downs there like the Core? Do old routes to Valcourt still make sense?
- [ ] Shroud Raiders: their own always-hostile faction; the two rumors that name them
- [ ] Aftermath news after arc outcomes: each told once across sessions, plus the Concord's reaction lines
- [ ] Science DB changes show in the ship log with where they are ("Database entry added: People > …") and pop up on
      Science (and Operations / Single Pilot): does Science notice them now? The Boneyard archive's three entries
      should arrive as one pop-up
- [ ] Each job has its own countdown on Relay, in whole minutes; side-panel lines fit
- [ ] Salvage pods are identified with one Science scan
- [ ] Achievements show in the ship log (Relay) as "[Achievement] Name: ...". Science DB **Achievements** (top
      level) lists them all in one column, "Earned N of M" on top, a gold ◆ when earned and a grey ◇ when not;
      hidden story ones show as ??? until earned
- [ ] An empty job board says "check back in a while / a few / a bit"
- [ ] GM **Enable / Disable** on a finished arc resets it (its done flag too)

---

# Session 5: the finale

Both parts were built without a lab (2026-12-09): the GM screen is the playtest. Every number below is a first
guess. Get there with **Missions... → The Broadcast → → Hook** (or finish the Maw for real), and use a backup
before each part.

## 5a. The Broadcast (the Maw done and celebrated at Hob's; or GM jump)

Details: [GM_BROADCAST_MISSION.md](GM_BROADCAST_MISSION.md).
- [ ] Thresh's hail 10U out from Hob's Landing; Rezkov's station is back in its nebula (it went away after the
      Ledger); the meeting with Rezkov and Kael (or Haddad, if Kael died: her People entry and portrait appear
      only then)
- [ ] The evidence: what the crew kept (the Ledger's accounts, the Boneyard archive) is named, and the broadcast's
      strength (1–3) is clear before they go
- [ ] The three relays: the guards (two Phobos / one Atlantis / an Atlantis and a Phobos) — too much, too little?
      Do 20-damage lasers with the guards about leave Relay room to hack? No patrols spawn by a relay
- [ ] The flights between relays (the Core relay is ~250U from Rezkov's station): too long?
- [ ] The broadcast going out, then the ending; the Concord Republic shows teal on the GM screen
- [ ] Pay: none now. Should Rezkov cover expenses?

## 5b. Road to Ostia (the Broadcast aired; report at the forward base)

Details: [GM_OSTIA_MISSION.md](GM_OSTIA_MISSION.md).
- [ ] Rezkov's briefing at the forward base (four pages, none scrolling; Kael's note on turning crews last), and
      Kael's lines before each port ("I know some of these crews…"). Is the next objective after each win clear?
- [ ] The road: Arbiter → Galen → Ostia on a strong broadcast, with Lumen Republic from the start (free missiles
      there); Lumen fought for too on a weak one
- [ ] The jammers, reaching halfway back to the previous stop: how does running into one feel?
- [ ] The gun emplacements: hacking one quiets it for about 2 minutes. Does Relay get the idea, and is 2 minutes right?
- [ ] Turning ships: Science's dossiers and Relay's hails. Do crews use them? Lane pickets turn more easily
      (under 90% hull) than the port guards (under 50%): does it read?
- [ ] Each port taken: its hail, free missiles there only, the launch fetching free supplies, the saved checkpoint
- [ ] The heavy bow tube (now bought: 5,000 cr, heavy frame first; large missiles, double damage, slow). Worth it?
- [ ] Kael's ship never dies, and flies with guard ships of her own. Losing the Magpie: it comes back at Port Vesper and the port
      under attack resets. Pulling back mid-siege: the enemies stay, unrepaired
- [ ] Ostia: Vane and the Sovereign Will; the victory (5,000 cr, Concord standing to +1000, the victory screen,
      play goes on)
- [ ] The guard groups (MATCH's hard offer) and the guns' count and range: three or four hard fights, or a grind?

## 5c. The world after the latest changes

- [ ] Vane before the finale: the rumors about him in the background pool and after the Boneyard and Corsair arcs
- [ ] The Boneyard after its arc: once the Magpie leaves it, drones and guns go hostile again, with the Science
      line and the many-voiced hail. The drone rumors (thinking, circling the Annex, "their god")
- [ ] The Bootlegger's Guides (Science DB, top level: **Concord Patrol Guide**, **Shroud Raider Guide**; one column):
      does the crew find and use them? Easier to read now?
- [ ] Science DB People: every portrait shows; Lore unlocks (the Maw, the Hollow, Ashgrave, the Ledger) arrive
      when the story reveals them, and **Test: unlock all / relock all** (GM, Science Database) work

---

# Session 6: the newest work (built 2026-12-14)

## N1. The Shroud bounties (after The Bounty; each the last over, then 2 board jobs; or GM jump)

Details: [GM_LAMPLIGHTER_MISSION.md](GM_LAMPLIGHTER_MISSION.md), [GM_CLAIMJUMPER_MISSION.md](GM_CLAIMJUMPER_MISSION.md),
[GM_DUNMORE_MISSION.md](GM_DUNMORE_MISSION.md). GM **Satisfy done jobs** skips the two board jobs.
- [ ] **The Lamplighter** (Halcyon Rest): ten buoys in the Shroud, one of them Corran's ship. Do Science and Relay
      enjoy scanning them? Is the 50 cr per tampered buoy worth the detour? Found (a full scan, or within 2U): she
      runs and drops mines behind her. Too easy, too punishing? Alive 2,000 / dead 1,000 / let go at Dustmote 800
- [ ] **The Claim Jumper** (Breaker's Claim): the hauler dark among rocks east of the Gauntlet, inside a ring of mines
      with a gap. Do they find the gap? The tow home past her two partners: hard enough? 2,500 home, or 1,800 from
      Blackwater's cutter, the Black Ferry (east of the Gauntlet's end)
- [ ] The Claim Jumper and The Holdout never at once: with one running, the other does not appear
- [ ] **The Raider Captain** (Saint Brennan's): the Gallows Bird and three gunships in the Shroud's heart. The real
      fight: can a crew at this point win it? Does Dunmore strike at about a third of his hull, and his wing run?
      (Tuning: `HULL`, `SHIELDS`, `STRIKE_AT`, `WING` at the top of `dunmore.lua`.) The Mission 3,000, or Blackwater's
      cutter, the Black Tithe, 3,500
- [ ] Are the rewards right across the four (2,000 / 2,000 / 2,500 / 3,000)? Do the moral choices land?

## N2. The Twelve Fragments (from the first session; Lisk after the Road to Ostia)

Details: [GM_FRAGMENTS_MISSION.md](GM_FRAGMENTS_MISSION.md). **The glyph images need the client install** on the
bridge PCs (the release 7 client zip); without it Science shows the text and no picture.
- [ ] Does a crew notice the faint ring and pull of an anomaly in passing? Do they scan the "Unknown Salvage" in it
      (one scan now unmasks it: Session 7, S2)?
- [ ] The glyphs on the Science screen: readable at that size? Do crews start decoding the Cistercian numerals?
- [ ] The bearings: does anyone draw lines on Relay's map before Lisk (We Read It First)?
- [ ] Lisk at Ostia Highport, the breakthrough, the coupler: Relay presents, Engineering powers the socket for 20 s
      within 1.5U of the hub. Does the hand-off between stations work? The guide beam and its wedge: useful?
- [ ] The phrase at the gate, and the minute of heavy power to open it. Lisk's hints: too much, too little?

## N3. The Finch (Port Vesper's shipwright, 1,200 cr)

- [ ] Bought docked at Vesper, the Finch appears once the Magpie is in open space and backs into the clamp
- [ ] Someone picks the Finch on the ship list and flies it (Helm or Single Pilot): launch, the laser, three HVLI,
      warp 1. Dock back beside the Magpie: does it reload and repair?
- [ ] Useful? For scouting anomalies, salvage, a second gun? Is 1,200 cr right?

## N4. The heavy frame, passengers, and the session report (added 2026-12-15)

- [ ] **Heavy freighter frame** (20,000 cr, hull shipwrights; GM Ship Upgrades can grant it): the new model, the
      third beam, the rear mine tube (four mines: useful against pursuers? restocked at ports), the Finch and the Linnet. Does it feel like a bigger ship? Is the speed and turn penalty right? Buy
      an upgrade after it: still scaled (GM status sheet)?
- [ ] **Passengers** on the board: do the requests read (in a hurry, no Concord space, a calm flight, a sight on the
      way)? Do crews plan around them? Is the chatter fun, or noise? Pay right (1.3 times a delivery)?
- [ ] **Session report** at the end of the night (GM **Session report...** → Preview, then **Show the crew**): on every
      console? Readable? Anything missing that the crew wanted to see?

---

# Session 7: since release 7 (built 2026-12-16 to 2026-12-18)

Before this session: install main (or the next release) into the play build **and** the client folder; for S5, start
the director with your model (`cd director && python3 main.py`, `config.toml` pointed at Qwen) before the scenario.
Plan about 2.5 hours: S1–S4 in the first 90 minutes, a long fight or two for S5, close with the report, then S6 as it
comes up.

## S1. The launches, reworked (Port Vesper's shipwright; GM Ship Upgrades can grant the bay and the frame)

- [ ] **Docked, out of sight:** with the Finch in the clamp, nothing of it on the carrier's radars (no blip, no name, no
      laser arc) or the main screen. Launched, all of it back. With the heavy frame: the Linnet the same
- [ ] **The ship list** shows "Independent Launch Finch" (and "... Linnet") docked or out; picking it while docked works
- [ ] **The launch's own Helm while docked:** does its pilot still see where they are? Can they launch at once?
- [ ] **Its pickups count for the ship:** fly the Finch into a salvage pod ("Salvage aboard: N cr" on the Finch; the ship's line only when it docks), the ship's own
      salvage-job container (the job moves on to "Return ..."), a munitions crate or hull patch kit (the log says it is in
      the hold; dock, and the ship gets it: "Finch unloads: ..."). Lose the Finch with something in its hold: gone
- [ ] **Repair and resupply in the clamp:** shot up, HVLI spent, energy low, it comes back full after docking (about a
      minute for the hull)
- [ ] Does the launch earn its 1,200 cr now? Does anyone use it as a scout or salvage runner?

## S2. The Twelve Fragments' polish

- [ ] An unscanned fragment looks like any other salvage ("Unknown Salvage", "Small object"): does anyone notice it is
      different before scanning? One scan turns it into a gold "Ancient artifact": a satisfying reveal?
- [ ] The log gives grid squares only. Easy to fly to?
- [ ] The glyph's two numbers further apart: easier to read?
- [ ] The hub's full-scan description: is its last line still cut off on Science? (A carriage return was added; if it
      still is, say so: the text gets split or shortened next)
- [ ] Scanned from the Finch: unmasked the same

## S3. The Bootlegger's Guides and the ship's manual (Science DB, top level)

- [ ] "Concord Patrol Guide" and "Shroud Raider Guide" fit their buttons; one column, the full title heading the text.
      Easier to read? Does anyone read one before a Concord stop or a raider toll?
- [ ] **"Magpie Systems"** (named after the ship): Engineering Presets and Tow Beam always there; "The Launch" appears
      (announced) when the bay is bought. Do the pages answer what the crew asks? Anything missing?
- [ ] **Supplies from the launch:** docked at a port, the Finch's "Buy supplies for the Magpie": missiles for the
      ship's racks, a hull patch, an energy cell, into its hold (six loads at most), handed over when it docks back.
      Prices right (patch 120, cell 60, missiles at the port's price)? Useful on a long run?

## S4. The Pit's deliveries (the Pit's job board)

- [ ] About three in four of the Pit's deliveries are its own: a fighter's remains or ashes, a dead fighter's purse or
      belongings, a death notice, a flight recorder, a hurt fighter in a stasis pod (urgent), donor organs (tier 1,
      urgent). Do they land, or get morbid fast? Too many? Other ports never offer them
- [ ] Do the briefs and the hand-off replies read well?

## S4a. the killdeer (300 cr where probe upgrades are sold; or GM Ship Upgrades)

- [ ] Does Relay find the button (select a probe, Link to Science, "Killdeer")? Does the countdown read clearly?
- [ ] A Concord patrol, a port guard or a lane picket within 20U goes to look: does slipping past it work in practice?
- [ ] Caught within 8U of the probe: does the -50 feel fair, and do crews learn to drop it and run?
- [ ] Is it too strong (a probe a patrol, every time) or too weak (90 s, one call a probe)?

## S4b. Thin Air (the ship has a launch, Rezkov over, then 2 board jobs; or GM jump)

Details: [GM_THINAIR_MISSION.md](GM_THINAIR_MISSION.md).
- [ ] The charter on the board: does it read as an ordinary fare that pays well? Does the crew take it for the money?
- [ ] The breakdown: does it land as a shock? Do Engineering and the captain work out the plan from the log and the
      manual page ("Magpie Systems" → Power Bus Regulator)?
- [ ] The crew splits between the two ships: who goes in the launch? Is the countdown (10 minutes) tight but fair?
      Does cutting power to slow the air become a real choice?
- [ ] The yard: buying the regulator from the launch (500 cr, one haggle). The hand-over on docking, the 30 s fit.
- [ ] The towers: does the bluff feel like a game (suspicion, answers, creeping) or a coin flip? Does anyone ask for
      the part? The move in, the tow line, Relay's hack, the launch going after the tug and its regulator
- [ ] Endings: saved / late / towed / out of air. Did anyone die? Did it feel earned?

## S5. Rated fights and the session summary

- [ ] **Fights, rated by their numbers.** After each fight, Preview the report (GM **Session report...** → Preview): is
      it in FIGHTS, with the right enemies, region, how low the hull went, kills and outcome? Does the rating match how
      it felt to the crew (Easy / Solid / Hard / Brutal) and do the odds read right (favoured / even / outmatched)?
      Ask the crew after a fight: "how hard was that, 1 to 5?" and note it beside the rating
- [ ] A stray shot or a short brush (under 5 s) is not listed; a long standoff ends the fight after 45 s quiet
- [ ] Fights the old fight log never saw are listed too: a Concord patrol turned hostile, raiders on a tow, a destroy or
      boarding target, an arc fleet
- [ ] **The session summary** (director running): close with **Show the crew**, then open
      `director/sessions/sandbox-sNNN.md`. Is the title fun? Is the "Last time..." recap accurate (no invented ships,
      places or people) and worth reading aloud? Are the hardest fights described with their ratings?
- [ ] Read the recap to the crew at the start of the next session: does it land? (Next step, if so: the director's
      console shows it for the GM to send to the crews)
- [ ] A night closed without the report: its summary appears when the next session starts

## S6. Regression: the week's architecture clean-up (watch, don't hunt)

These moved code without meaning to change play. Anything odd here is a bug.
- [ ] **Job boards:** offers look normal at Concord, Independent and Corsair-friendly ports, at tiers 0–2 (every job
      type now picks its variant through one shared picker); faction-only jobs only at their faction's ports
- [ ] **Concord stops:** the hail, stalling, the fine, refusing, the 60 s timeout turning them hostile; combat warp
      jammers dropping and braking; the faction-zone tint on the long-range radars (all moved to `world/proximity/`)
- [ ] **Pickups:** salvage pods pay, munitions crates restock, hull kits patch, a patrol's wreck drops debris that pays,
      the salvage job's decoys pay a little (all one spawner now)
- [ ] **The GM's Missions screens:** each arc's state line reads as before ("Wave 2: 3 left", "Complete (...)")
- [ ] **Backup slots** show when they were made ("2: S12 1h05 4200cr")

---

# Regression (played in RC1/RC2; if time allows)

## R1. Two ships

- [ ] Each ship's Relay/Operations shows its own `Credits: N`; a job pays only the ship that took it
- [ ] Arc work only reaches the Magpie: the second ship never sees `[SPECIAL]` contracts or arc seed jobs
      (e.g. Rezkov's cover deliveries to Galen), and arc hails and log lines go to the Magpie only
- [ ] Patrols: the second ship alone in the Gauntlet draws its own Corsairs; both ships together draw
      no more than one ship would
- [ ] Concord inspection of the second ship: it is judged by its *own* standing (give it a different
      Concord standing from the GM **Reputation...** menu first); the Magpie hailing that patrol is
      told to keep clear; refusing the fine makes the patrol attack the refusing ship only
- [ ] A patrol whose ship leaves the zone switches to the other ship if it is still in the zone
- [ ] GM **Reputation...** lists both ships; **Jobs...** has a credits pair per ship
- [ ] GM **Jobs... → New delivery...**: select a port on the map → **Use map selection** sets From;
      post a `[SPECIAL]` for the second ship: it is on that port's board for that ship only, and
      delivering it pays the GM's amount; **Assign now** puts a job straight on a ship's Relay panel
- [ ] A wreck scanned by the second ship gives up salvage near the second ship
- [ ] Freighters never pop in or teleport next to either ship
- [ ] The "Create player ship" list: ten "Light Freighter: <name>" entries, the Magpie first; each
      description shows that ship's saved credits and upgrades; the ship list reads
      "Independent Light Freighter Raven"; picking a ship that is already flying makes nothing
- [ ] **Lose the Magpie** with the second ship still flying: the session goes on. Pick
      "Light Freighter: Magpie" on "Create player ship": it should log "Registry: Magpie is back on
      the books", with the Magpie's credits, upgrades and any active arc. *(Only tested from script.)*
- [ ] Note: does anything look wrong on a second client (screens, custom info lines, comms)?

## R2. Rezkov Arc (needs Independent ≥ 500 and 600 cr of upgrades, or GM jump)

- [ ] Hook: rumors lead to Dustmote; Thresh's job offer; declining works
- [ ] M1 navigate to the beacon and report back
- [ ] M2: a **real Relay hack** of Waypoint Galen (not the GM "Complete hack"); the cover jobs show up
      on the Magpie's board at Halcyon Rest / Port Vesper / Calder's Reach / Arbiter
- [ ] M3: intercept and **fight CWS Meridian for real** (not "Disable Meridian"); boarding and Kael's offer
- [ ] Try one run where the Meridian is left alone: does it reach the Arbiter Line, and is that ending
      clear to the crew? *(Never played in a test.)*
- [ ] Each ending's reputation change feels proportionate (±1000 is a lot: does the board shrink as expected?)

## R3. Ledger Arc (after Rezkov; 800 cr of upgrades)

- [ ] The hook comes after **2 board jobs** by the Magpie once Rezkov is over (jobs done before reaching
      800 cr of upgrades count now; that was the RC1 bug). It is quiet: rumors and Thresh at Dustmote.
      Noticeable enough? (GM: Missions → Ledger → Mission criteria shows the count.)
- [ ] Hook at Dustmote → Rezkov's station in the nebula → three data cores (Valcourt, Ostia, Galen)
- [ ] A **Power cell** beside each core refills the reactor to 100%: does Science spot them? Do they make the carry
      too easy, or just survivable?
- [ ] Rezkov's fragment directions end "Bring the assembled AI to me here." on screen, not cut off by
      the bottom of the comms window
- [ ] The AI's "Unidentified Signal" is **not** on the radar at Port Vesper
- [ ] Carrying the AI: the **3 energy/s drain** (eased from 5) — tense or just annoying? Does Engineering cope?
- [ ] The **60 s** before the Concord Audit Service fleet arrives: enough time?
- [ ] Energy at zero is an **instant loss**: fair, or should there be a warning or grace period?
- [ ] "Transmit the data" surrender ending reads clearly
- [ ] GM "+100 energy" helper (fragment hunt and carry) for a crew in trouble
- [ ] At Rezkov's: "You were right, this thing runs hot." reads naturally

## R4. Boneyard Arc (after Rezkov; 800 cr of upgrades)

- [ ] Find the Annex through the **lifeboat rescue job** (Port Vesper / Halcyon Rest / Saint Brennan's;
      20-minute clock): the survivors' hail and the Science DB "Boneyard Survivor Records".
      *(This path is not in any test.)*
- [ ] And once the other way: the 8U proximity to Ashgrave
- [ ] The survivors' hail asks for the Annex to be hacked; nothing more happens (no Annex, no hack
      objective, not even at Ashgrave) until they are handed in at the station the job came from
- [ ] Then just the "Hack the Annex" objective, no pop-up or instructions: does the crew work out
      how to hack it from the survivors' request alone?
- [ ] A **real Relay hack** of the Annex front shields to 100% (probes don't survive the drones, so
      the crew has to get close under fire)
      (two successes; it decays over 180 s). Do the drones stay docile, including new ones?
- [ ] Hailing the Annex undocked says "Station security has been reset. Dock for more options."; the
      **dock button** works on the Annex
- [ ] First docking: the "Incoming jump detected" pop-up on every console, the Concord fleet appears
- [ ] Download (5 min docked while the fleet is out, stops on undocking) vs drone reprogram (60 s) vs
      lasers (60 s): does the crew work out to reprogram the drones first? Does it get out into the fight?
      The Annex lasers (halved to 16) and the operations menu's Refresh button
- [ ] "All Concord forces in proximity have been eliminated." hail, then "Archive compressed": the
      download takes 1 min (a running one finishes within a minute); then "Report the success"
- [ ] Leaving the Boneyard (20U outside it) ends the arc with whatever the crew has (with the archive:
      report to the survivors)
- [ ] Back at the rescue job's station: "Talk with the lifeboat survivors" reads well and ends the arc
- [ ] Each ending (Full / Data) is reachable and reads clearly

## R5. Corsair Arc (1000 cr of upgrades)

- [ ] Hook: only the Greywater barkeep's message brings Long Memory (not the Gauntlet); "Not right now" re-offers after 10 min
- [ ] Escort: the guide **paces the crew** (holds past 5.5U behind, leads on within 4.5U). Stop for a
      while (a shake-down, a fight), then follow again: does it pick the crew back up? No warp now, top
      cruise at warp-1 speed (30 U/min): can the crew follow at warp 1? Does it take the crew through the north gap of the mine ring and dock at
      Blackwater? *(The test moves the ships; the real flight through the gap is not tested.)*
- [ ] The escorts leave through Blackwater's new **west gap** in the mine ring, and survive a stray
      mine (100/100 shields, 120 hull)
- [ ] The surrendered depot shows as **Concord Surrendered**; the escorts dock and nobody keeps firing
      at it; they dock, dwell 15 s, then one hail: the jackpot, all aboard, heading back to Blackwater
- [ ] Raid on Forward Depot Anvil: the **escorts vs the two guards, for real** (headless it was still
      going after 45 s). Too long? Do the order buttons unlock at the right time?
- [ ] An escort lost → Reva names it and sends a replacement
- [ ] Return: the thickened mine ring round Blackwater; are the three lanes (north, ESE, WSW) findable?
- [ ] The **battle, for real** (7 Concord vs 12 Corsairs, frozen until any player ship is within
      5U of either line): does it stay spread out? How long does it take? Does the crew matter?
- [ ] **Magazine**: runs low → it hails with its grid and a "Rearm" objective appears;
      8 s alongside refills the racks. Is it reachable mid-battle? Is **3 loads** right? Is **8 s**
      too long under fire? Does the Concord ever get to it?
- [ ] Losing your ship in the battle ends the arc as failed; losing Corsairs does not

## R6. Jobs (all nine types, at least once each)

- [ ] Delivery · Salvage · Hacking (75% threshold, beam windows) · Destroy · Boarding · Escort · Tailing · Tow · Passenger
- [ ] Rewards feel right for the risk (boarding pays ~1.8× a delivery)
- [ ] Standing below 0 / −200 / −400 shrinks then closes a faction's boards
- [ ] Work cooldown on: a taken slot refills after the cooldown

## Notes to bring back

- Numbers to retune (constant, arc, what felt wrong)
- Anything that broke, with the grid and phase; a `LUA-Error` line from the log if there was one
- Moments that worked well (so they are not "fixed" later)
- For each fight in S5: the report's rating beside the crew's own 1–5, so the thresholds can be tuned
- The `director/sessions/` files from the night, if the director ran (the summary's quality is the thing to judge)
