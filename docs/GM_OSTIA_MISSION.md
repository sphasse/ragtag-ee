# Road to Ostia — GM guide

The finale's second and last part, after [The Broadcast](GM_BROADCAST_MISSION.md), in The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from
players. Module: `ee/ragtag/missions/ostia.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

The broadcast is on the air and the Concord is splitting. Kael's Republic moves on Ostia Highport, the capital,
through the Concord's own ports, each one jammed solid and ringed with guns, held for Marshal Vane. The crew
takes them one at a time in hard fights; every port they take turns Republic and becomes their supply base.
At Ostia, Vane goes down with his ship.

"Kael" means Kael, or **Haddad** when Kael is dead (`kael_alive` false): every line has her version.

Where it sits in the campaign:

- **It is the end.** The crew coming into its own in the best five-station play, combat: three or four
  really tough fights they win themselves. No cavalry: the Corsairs only keep Sentinel Fleet Yard busy, and
  the Boneyard drones are out of it (they worship the Annex now).
- **The broadcast decides the road** (`broadcast_strength`): all three pieces of evidence, and Lumen comes over
  to the Republic at the start; fewer, and Lumen must be taken too.
- **It wraps the world up**: the Concord becomes the Republic, Concord standing is set to +1000, a victory
  screen shows and play goes on. Then ask the players if and how they want to go on.

## Triggers

- **The Broadcast done** (`broadcast_arc_done`). It starts on its own, in the hook.

## Phases

```
hook ─► siege (Arbiter ─► Galen ─► [Lumen] ─► Ostia) ─► done (victory)
```

### Hook

Objective **"Report to Rezkov"**. The forward base ~10U from Port Vesper (6, -8): The Broadcast's Rezkov's
station if it is there, or one of this arc's own; Kael's ship (CWS Meridian, or Haddad's CWS Quiet Hours) and
two Republic guards (**CWS Vigil**, **CWS Constant**), all indestructible. Docked, hail the station: the
briefing comes a page at a time (each at most `M.PAGE_MAX`, 520 characters; the arc test checks every variant):

| Page | Who | What | Reply |
|---|---|---|---|
| 1 | Rezkov | "The broadcast hit home, and the Concord is in civil war: the Imperial forces against Kael's Republic. Kael is ready to take charge, but she needs to make it to Ostia, the capital port, in one piece. We don't have a navy to speak of, so once again we're asking you to act on our behalf. You will be well rewarded." (Haddad: "...against the Republic Commander Kael died for. Haddad is ready to take charge...") | **"Go on."** |
| 2 | Rezkov | The road: "We start by taking Arbiter, then Galen, then Ostia. Our broadcast hit hard enough that Lumen already came over to our side." (weak: "...then Lumen, then Ostia. Our broadcast didn't hit hard enough to bring Lumen over: it's still Vane's, and we take it too.") "Our intelligence shows that Vane is digging in and intends to stay in power at Ostia. Every port is jammed solid and ringed with guns." | **"And then?"** |
| 3 | Rezkov | "Clear a port's defences and they should come over to our side and help us on our way: free missiles and repairs. Once a port is clear, let us know, and Kael's meager forces can move up. The Corsairs are tying up Sentinel Fleet Yard, so Vane won't be able to make reinforcements." Then: Corsair arc defended, "Once they heard the Magpie was involved, they were in."; otherwise "Kael negotiated that herself. They stand to be treated a lot better under a Concord Republic." | **"And if we run low?"** |
| 4 | Rezkov | Resupply (`M.resupplyLine`). With a shuttle bay: "If you run low, don't break off. Send your launch back to a port we hold: they'll load it with energy cells, hull repair kits and missiles for the Magpie, on the house, and it brings them out to you. Keep the ship in the fight." Without: "If you run low, fall back to a port we hold: repairs and missiles are on the house. A ship with a launch could send it back instead for energy cells, hull repair kits and missiles, and stay in the fight." | **"Anything else?"** |
| 5 | Kael | "One more thing. Not every crew on Vane's side wants to be there. Some may come over to us with focused persuasion: have Science scan them for what they care about, and Relay hail them with it. A ship that's hurting listens better." | **"We're ready."** |

**"We're ready."** starts the siege (the road is fixed now: `ostia_road`). On the strong road **Lumen comes over
at once**: Republic, free missiles (a GM reset puts it back). A port that falls hails the crew, and Kael's forces
move up by themselves; the crew need not report.

### Siege

The Concord's own patrols are held off in the Core, the Arbiter Line and the Marches (the ports' defences are
the fight). The next untaken port on the road is defended:

| Port | Jammer (halfway back) | Guns | Guards (if MATCH can't pick) |
|---|---|---|---|
| Arbiter | 17U | 2 | Atlantis X23, 2 Phobos T3 |
| Galen | 30U | 5 | 2 Phobos T3, Phobos M3P |
| Lumen (weak road) | 31U | 3 | Atlantis X23, 2 Phobos T3, Phobos M3P |
| Ostia | 31U (18U from Lumen) | 4 | Atlantis X23, Phobos T3, and Vane's **CNS Sovereign Will** (Starhammer II) |

- **The port itself is Vane's while besieged** ("Concord Hostile"): no docking, comms or repairs there until it
  falls. Its own defender fighter (world/defenders.lua) follows it: Imperial while besieged, Republic once taken
  (so it never hunts the wanted crew at a port they hold), plain Concord again if the siege is reset.
- **The jammer** has nothing to see or shoot; the engine's range circle shows where the warp ends.
- **The guard ships** are the hard group MATCH offers against the Magpie (from Phobos T3, Phobos M3P, Atlantis
  X23; the crew's learned skill, as the Pit's). Concord Hostile. They hold the port and attack the Magpie once
  it is within 14U.
- **The guns** (emplacements, 5U round the port, firing 7U): shoot them, or **Relay hacks one** (any system to
  75%) and it goes quiet for **2 minutes**: a pop-up on Relay and Weapons, "Arbiter gun 1 hacked: it's down for 120 seconds."
  The hack is used up; another needs a new hack. Hacking ships does nothing special.
- **Turning ships.** At Arbiter, Kael: "I know some of these crews. They may be able to be turned with the
  right persuasion. Scan them first." A **full scan** (Science) shows a guard's dossier: pay withheld, family
  in the Border, officers watching the broadcast, or a political officer aboard (won't turn). **Relay hails**
  it and picks a line: "When did the Concord last pay you?" / "You could be home by the end of the week." /
  "You saw the broadcast. You know what they did at the Pale Sun." / "Stand down." The right line, on a ship
  **under half hull**: "We stand down." It turns Republic and withdraws to the last taken port (gone 3 minutes
  later). The right line too early: "Maybe. But we're not beaten yet." The wrong line: it won't listen for a
  minute. Loyal crews and **Vane** never turn ("This is Marshal Vane. I will see you dead...").
- **The fight is logged** (BOUT, source "ostia") from when the Magpie comes within 14U.
- **Every guard gone (destroyed or turned) and every gun destroyed: the port is taken.** It hails ("...We stand
  with the Republic. Dock for repairs and missiles: they're on the house. Mid-fight, send your launch over: we'll
  load it with whatever your ship needs."), turns **Concord Republic**, its jammer goes, and **missiles are free** there. Kael and her
  guards move up to it; a moment later she briefs the next port ("Well done. My people are moving up to..."),
  also a Mission Briefings entry. Objective **"Take <port>"**.
- **No gifts** (since 2026-12-23). Arbiter used to fit the heavy bow tube and Galen to lend military fuel and
  coolant. The tube is now sold (5,000 cr, tube line, needs the heavy frame) and the fuel is gone.
- **Lane pickets join in.** The Concord's lane pickets hunt wanted ships on their own (world/defenders.lua):
  CPV Vigilant and CPV Temperance near Galen, CNS Lawgiver and CPV Forbearance between Lumen and Ostia. During
  the siege each gets a dossier (never loyal) and turns **far more easily** than a port's own ships: the right
  line once it is under **90%** hull ("Concord picket. We're a long way from Ostia out here."). A turned picket
  withdraws as Republic; its group fights on without it.
- **Resupplying mid-fight: the launch** (since 2026-12-23; it replaced the supply drop). A crew member flies the
  Finch back to a taken port, docks, and picks **"Buy supplies for the Magpie"**: missile packs, a hull patch
  (+50) and an energy cell (+300), **all free** at a port that gives missiles away; up to six loads in its hold,
  handed over when it docks back with the Magpie. A crew without a launch docks at a taken port for free missiles
  and repairs.
- **Pulling back**: the crew can fly out on impulse to a taken port and come back; the enemies stay,
  unrepaired.
- **The Magpie lost**: the usual loss; it comes back at Port Vesper. The port it was attacking resets its
  defences; taken ports stay taken.

### Done

Ostia taken: Vane's ship is gone ("Marshal Vane went down with his ship."). **5,000 cr**, **Concord standing set
to +1000**, Lumen turns Republic if it sat out, Kael's thanks, and the **victory screen** on every screen (and a
message on each of the Magpie's stations). Play goes on; the Concord's patrols come back.

**The epilogue.** Kael's ship heads in to dock at Ostia Highport. Once she's docked (or after a minute anyway)
she hails the Magpie (tried every 2 s while Relay is busy; after another minute or two a log line asks the crew
to hail her ship). Answered, the end of the story, a page at a time (each fits the comms window, `M.PAGE_MAX`):

| Page | What | Reply |
|---|---|---|
| 1 | She's docked at Ostia; the Senate meets in open session; she wanted them to hear it from her | **"Go on."** |
| 2 | The Pale Sun colonists bring the farms back online; their grain will feed the Rim and half the Border, and Lastchance becomes a market town (the Maw's Mercy ending: "Not as many woke as we hoped, but the ones who did...") | **"And the Corsairs?"** |
| 3 | The Corsairs: Reva's truce with the Republic, Blackwater trading under its own colours (Corsair arc not defended: Blackwater's families coming home from the Gauntlet, listening to the Republic's terms); "starting to look like neighbours" | **"And the Concord?"** |
| 4 | The Ashgrave files public, the collection crews standing down; "a great deal less brutal than what came before" | **"What now?"** |
| 5 | "None of this happens without the Magpie..." thanks from all of them; "Carry on, and keep flying." | **"Keep flying."** |

Haddad tells it when Kael is dead ("...the way Commander Kael knew you would"). Hailing her ship again tells it
again. It is this session's: a new session after the victory starts in Done, without Kael's ship.

## GM console

**Missions… → Road to Ostia**:

| Button | Effect |
|---|---|
| `→ Hook` | The forward base and Kael; nothing taken |
| `→ Arbiter` / `→ Galen` / `→ Lumen` / `→ Ostia` | The siege at that port: every port before it taken; `→ Lumen` puts Lumen on the road |
| `→ Done: Victory` | The end (every port taken) |
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |

Helpers: **Ship → Base** (hook); **Ship → Port** (siege: the port being fought for); **Clear port** (siege: every
guard and gun gone, so the port is taken); **Hack a gun** (siege: as if Relay had hacked the nearest gun).

The state line reads e.g. "strong road; Galen: 3 guards, 5 guns, fighting".

A jump resets the arc (the ports back to the Concord, missiles priced again) and replays the earlier ports;
credits and standing are paid once. It never touches the ship's upgrades (a bought heavy bow tube stays).

The Concord's lane pickets join the fights near Galen and between Lumen and Ostia, and can be turned easily
(see Siege).

## Exports

| Flag | Values |
|---|---|
| `ostia_arc_done` | `"victory"` |
| `ostia_road` | `"strong"` / `"weak"` |
| `ostia_taken_<port>` | each port taken |

Rewards, once: 5,000 cr; Concord standing set to +1000.

Science DB: Mission Briefings: **The Road to Ostia: <port>**, one per port as the road reaches it.

News (`OSTIA_DONE`, told once): Ostia flying the Republic's colours; Vane gone down with the Sovereign Will; a
free round for the crew of the Magpie at every port from Arbiter to Ostia.

Achievement (hidden): **The Concord Republic**.

## Design notes

### State (`st.*`)

`station` / `own_station` (the base: adopted from The Broadcast or our own), `kael_ship` / `own_kael`,
`kael_guards`, `port` (the port being fought for), `jammer`, `guns`, `guards`, `dossier` (ship -> dossier),
`deaf_until`, `turned`, `rec` (the fight log), `offer` (MATCH's), `hailed`, `hail_next`,
`picket` (lane picket -> its dossier), `vane`.

### Engine notes

- Hackable guns: `PLATFORMS.spawn{body = "ship", hack_secs = ...}` (`world/shared/platforms.lua`): a "Defense
  platform" body without beams, aimed and fired by the PLATFORMS gun logic; `PLATFORMS.checkHack`.
- Free missiles: `RT.setMissilePrice(callsign, 0)` (`core/stations.lua`); a jump or Disable sets it back.
- The ports are the universe's (indestructible): only their faction changes, and back on a reset. In a new
  session the taken ports are made Republic again.

### Tuning (top of `ostia.lua`)

`HACK_SECS` 120, `GUN_RING_U` 5, `GUN_RANGE_U` 7, `GUARD_RING_U` 3, `ENGAGE_U` 14, `TURN_HULL` 0.5,
`PICKET_TURN_HULL` 0.9, `TURN_WAIT`
60, `PAY` 5,000, `GUARD_TYPES`, `PORTS` (jammers,
guns, fallback guards), `DOSSIERS` (weights: pay 3, home 3, the broadcast 1 x 1.5 x strength, loyal 2).

### Open for playtest

Built without a lab (the user, 2026-12-09: the GM screen is the playtest). Everything above is a first guess:
the guard groups (MATCH's hard offer), the guns' count and range, the hack's two minutes, the turning threshold,
whether the launch's free supplies keep a long siege going.

### History

- 2026-12-08/09: designed with the user (scenarios/sandbox/plan.md, "The Road to Ostia") and built.
- 2026-12-09, the review: a taken port's Concord defender kept hunting the wanted crew docking there (it now
  follows its port's faction); the besieged port could be docked at for repairs (it is Imperial while besieged);
  a reset left the heavy bow tube fitted (taken back now); the gift showed in the Science DB's Ship Upgrades at
  0 cr from the first session (gifts aren't listed).
- 2026-12-09, the user: Galen's fuel and coolant became a gift upgrade (`military_fuel`) in the GM's menu, like the
  tube; the lane pickets fight as Concord but turn far more easily (90% hull) than a port's own defence.
- 2026-12-09, the user: the forward-base briefing rewritten in the user's words, Rezkov speaking (the civil war,
  Kael to Ostia in one piece, the road, Vane digging in, cleared ports come over, the Corsairs keep Sentinel from
  sending reinforcements), four pages with Kael's note on turning crews on the last. On the strong road Lumen
  comes over at the start (it had sat out until Ostia fell), as the briefing now says.
- 2026-12-29, the user: a fifth briefing page, Rezkov on resupply: send the launch back to a taken port for energy
  cells, hull repair kits and missiles (a ship without a bay is told to fall back, and what a launch would do).
- 2026-12-10, the user: the epilogue. After the victory Kael docks at Ostia and tells how every thread ended:
  the Pale Sun farms feeding the Drift, the Corsairs normalising, a less brutal Concord, and thanks to the Magpie,
  "Carry on, and keep flying." Five pages, varying with the Maw's and the Corsair arc's endings and with Haddad.
- 2026-12-23, the user: no more gifts. The heavy bow tube became a bought upgrade (5,000 cr, needs the heavy frame,
  `core/upgrades.lua`; a ship that was given it keeps it) and Galen's military fuel and coolant was removed (save
  format 4 drops it from saves).
- 2026-12-23, the user: no supply drop. With the launch, a crew member flies back to a taken port and fetches
  missiles, a hull patch and an energy cell (free at a Republic port, `RT.suppliesMenu`); the supply ship, its
  "Send us a supply ship" reply and the GM's Supply drop helper are gone.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/ostia` (`tests/arcs/ostia.lua`): the gate, the base and Kael, the
briefing's variants, each port's jammer, guns and guards with dossiers, Kael's word, a gun hacked quiet, turning
(too early, the right line, the wrong line, Vane), taking a port (its hail, Republic, free missiles, Kael moving
up, no gift upgrades), restocking for free, no supply drop offered, the strong road skipping Lumen and the
weak road taking it, the Magpie lost, a new session mid-siege, the victory (pay, standing, Lumen, news,
achievement), the epilogue (Kael ordered to dock at Ostia, every variant's pages fitting, her hail walked page
by page, told again when hailed), every GM state and Disable. Also `core/platforms` (a hackable gun), `core/stations` (missile
prices). Not covered: real fights, Relay's real hacking screen, a real
full scan.
