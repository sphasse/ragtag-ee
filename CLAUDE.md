# ragtag-ee — notes for Claude Code

EmptyEpsilon (bridge simulator) scenarios built on a shared universe, with an
optional local-LLM "director" that watches the session over EE's HTTP API and keeps notes for the GM
(observation only: it does not change the game).
Contributors add **universe extensions** and **scenarios** independently.

## Layout
- `ee/ragtag/` — Lua framework, installed to EmptyEpsilon `scripts/ragtag/`
  - `core.lua` (RT: campaign saves, flags, per-ship records, credits, player ships, objectives, timers) + `core/*.lua`, loaded by it:
    `events` (the event bus `RT.emit` / `RT.on`, scripted beats, state providers), `sound`, `reputation`, `upgrades`,
    `stations` (comms menu, shipwright, restock), `transponder` (the fake transponder code: a consumable sold at
    the Hob Works once unlocked, one held at a time, `RT.TRANSPONDER.max_held`; anything judging a ship by its Concord standing uses `RT.concordSees(ship)`),
    `killdeer` (RT.KILLDEER: the "killdeer" upgrade, 300 cr in the probe line; a probe Relay links to Science gets a
    "Killdeer" button on Relay and Operations (the engine tells scripts the link, `radar_link.linked_entity`, never
    Relay's selection); pressed, a fake distress call for 90 s, once per probe. `RT.KILLDEER.respond(resp, ships, now,
    can_start)` is what answers it: only PROX's Concord patrols (`PROX.tickDecoy`, `group.decoyed`) and the Concord
    port guards and lane pickets (`world/defenders.lua`) call it, so mission-spawned ships never answer; within 20U
    they go and search a minute; the ship within 8U when they arrive: -50 Concord),
    `gm_tools` (backup/restore), `presets` (RT.PRESETS: Engineering's Save / Restore A, B, C buttons: every
    system's power and coolant requests, kept in script storage key `ragtag.engpresets` by ship name, so they
    outlast restarts on the same server), `names` (`RT.pickName(pool, names)`: random ship names dealt from a shuffled deck,
    every name before any repeats, none a live ship has; every recurring pool uses it: patrols, defenders, job
    targets and the Pit via `JOBS.uniqueName`, escorts, tows, tow raiders, traffic. Not the Hollow registries),
    `shuttle` (RT.SHUTTLE: the "shuttle_bay" upgrade, line "hangar", sold at Port Vesper, Hob's Landing and Dustmote Salvage
    once the campaign has `RT.LAUNCH_JOBS` (20) jobs done, every session counted (`STATS.jobsCompleted`, the job
    achievements' count; `RT.launchGate`, an upgrade's `locked` rule: the shipwright
    lists it "not yet" with the count; the heavy frame shares it; the GM and scripts fit it regardless; a ship's first
    bay only: once it has had the bay or the frame, `record.launch_gate_passed`, `RT.passLaunchGate`, it can buy it again): a clamp on the carrier and
    a launch, the Finch (and with the heavy frame a second, the Linnet: `RT.SHUTTLE.slots/launches`; "<ship>'s Finch"
    if the name is already flying), a stock "Player Fighter" cut to one forward laser and one forward tube with three HVLI, warp 1 only, one repair drone (`S.REPAIR_CREW`),
    reloaded in the clamp from the carrier's own HVLI, one every `S.RELOAD` s (`S.reload`; the bay's engine restock is
    off: it was free, the user, 2026-12-29),
    drawn as a small tug (EmptyEpsilon's "space_tug" model and its two engines at `RT.SHUTTLE.MINI`, `S.MODEL`, from `__model_data`); a real
    player ship but a craft (`RT.isCraft` / `RT.carrierOf`): its record is the carrier's, it is never outfitted with
    the carrier's upgrades, upgrade calls on it go to the carrier, what it picks up counts for the carrier
    (`RT.pickupShip`; goods for the ship itself ride home in its hold, `RT.toHold`, handed over when it docks, and so do
    credits out flying, 2026-12-28: `RT.toHoldCredits`, `S._cash`, "Finch salvage: N cr" on its screens (always, 0 included: `S.cashLine`) under its
    carrier's account, "Magpie credits: N" (a launch's credits line names whose account it is), paid to the account at the dock), docked at a
    port it can "Buy supplies for the <carrier>" (missile packs, `RT.MISSILE_PACKS`: 6 HVLI, 4 Homing, 2 Mines for a ship
    with mine racks, always offered, the racks take what fits; a hull patch, an energy cell; one load each, into its
    hold: `RT.suppliesMenu`, `RT.SUPPLIES`, at most `RT.LAUNCH_HOLD_MAX` loads; all free at a port that gives missiles
    away, a port the Road to Ostia took: the launch replaced Ostia's supply drop) besides restocking its own HVLI, the
    shipwright won't sell to it, a launch destroyed in a fight leaves "Crew remains" where it died, named for the players at its stations
    ("Crew remains: Ana, Ben": `getPlayersInfo`, each PC's main-menu name, read once a second while it lives, `S._crew`,
    `S.crewNames`, `S.remainsName`) and counts toward the "Man Overboard"
    achievement (`STATS` "launches_lost") (`S.crewRemains`, its
    last position kept each frame in `S._pos`: a dying ship's own can't be read; they bring its hold home), a lost launch
    stays lost (its slot in the record, `launches_lost`, `RT.SHUTTLE.isLost`) until a hangar shipwright sells a replacement
    (`RT.launchShopReply`, `S.REPLACE_COST` 800; the GM's Ship Upgrades -> <ship> -> "Replace Finch" is free, and
    "Finch lost" marks one lost, `S.markLost`, for a loss the save never recorded), patrols don't pick it while aboard (`PROX.livePlayers`), out flying it is fought too: every attack order on a player
    ship goes through `RT.orderAttack(attacker, ship, only)` (`check.py` refuses a bare `:orderAttack(` outside it and the attic), which picks the ship or a launch of its out within `S.AIM_REACH` (6U), weighted by
    nearness, held `S.AIM_HOLD` (20 s), dropped when it docks or `only` says no (the Pit: in the ring), re-picked by `S.tickAim`; playtest
    2026-12-28, the Pit's opponents never shot at the Finch), and aboard it is
    seated on the bow and shown on the stern (`RT.SHUTTLE.seat/place`: the engine holds a docked ship where it touched
    and turns it to face away from the carrier's centre, so it is docked dead ahead on the centreline, where that is
    the carrier's heading, and only its model is slid aft onto the stern flank with `mesh_render.mesh_offset`;
    `RT.SHUTTLE.PLACE` aft/out/up/scale, nudged live from the GM's Ship Upgrades -> <ship> -> Launch placement...; a
    launch docked at an angle is seated again) and otherwise out of sight (`RT.SHUTTLE.hide/show`: no radar_trace,
    engine_emitter, impulse_engine (every radar drops a "ghost dot" every 5 s at each ship with an impulse engine) or
    beam_weapons, and a blank
    callsign, since the radars draw a name label from the callsign alone; `RT.SHUTTLE.nameOf` keeps it; put back on
    launch; its type name is "Launch", and "Launch Finch" while docked, so the ship list always reads "Independent Launch Finch"),
    and the carrier's radar icon shows its docked launches on the outside of its hull at the stern (`RT.SHUTTLE.ICONS`,
    `ee/ragtag/img/radar/launch_docked_{1,2}.png` from `tools/make_radar_icons.py`: the stock tug.png (EmptyEpsilon's,
    GPL-2.0, embedded in the tool) with a small dart per launch against the hull at the stern; its own icon with
    none aboard; a client without the client zip sees the engine's magenta stand-in square), the Short Haul
    leaves it off the board. External docking, not internal: an internally docked ship has no position).
    The heavy frame ("heavy_frame", hull line, 20,000 cr; `RT.HEAVY_FRAME`) is an upgrade marked `last`: applied after
    every other upgrade as multipliers (and a new model, a third beam, a rear mine tube appended to the tube list so
    the other tubes keep their directions and sizes), and any upgrade bought after it refits the ship
    (`RT.refit`: rebuild, re-apply all, damage kept), so every upgrade carries over in any order
  - `gm_console.lua` (GMCONSOLE: the campaign GM menus; top layer, loaded by the scenario, not by core)
  - `race.lua` (RACE: a timed money-making competition: clock, net-worth score, leaderboard status lines, final
    result; loaded by The Short Haul, not by core)
  - `verse.lua` (VERSE engine: builds the universe from data) + `verse/schema.lua` (VERSE.extend, validation)
  - `verse/drift.lua` — base universe **data** (no engine calls)
  - `verse/extensions/*.lua` — community universe additions; `index.lua` is generated
  - `director.lua` (DIR: the mailbox to the AI director and nothing else: it listens to the event bus and ships
    events and state out; it reads only the director's heartbeat back, no commands)
  - `jobs/` — the job board: `_engine.lua` (`JOBS.board` decides the offers, a renderer shows them), one file per job type
  - `world/shared/` — shared world pieces used by several layers (the verse, jobs, arcs, world plugins), loaded by
    `core.lua`: `tow` (TOW), `hollow` (HOLLOW), `platforms` (PLATFORMS), `battle` (BATTLE), `voice` (RT.voice),
    `parley` (PARLEY: pirate tolls, ceasefires, surrender), `pickup` (PICKUP: every pickup jobs, world plugins and core
    make, `PICKUP.spawn{...}`: credits to the record, a launch's finds to its carrier, goods in its hold; `check.py`
    rejects a bare `:onPickUp(` outside it and the arcs), `flipbook` (FLIPBOOK: animated models, one entity per pose,
    only the one on show at a non-zero scale, since the engine ignores a changed mesh name; `FLIPBOOK.define/create/
    advance/place/destroy`; the whale is the first). Not
    world plugins (none registers with WORLD), so `check.py` does not ask for a test per file
  - `gui/ragtag.theme.txt` — Ragtag's interface theme (installed to `scripts/gui/` by `install.py`, and in both
    release zips; each PC picks "ragtag" in Options -> Interface theme): the default theme with Engineering's repair
    crew drawn as repair drones (`img/crew/robot0..5.png`, `tools/make_crew_robots.py`). The crew's sprite is a
    client-side theme setting, not scriptable. The repair line's text calls them repair drones (ids unchanged)
  - `models/<model>/` — animated models' poses and textures, made by a generator in `tools/`, never hand-edited (the
    whale: `tools/make_space_whale.py`, 24 OBJ poses of 2,016 triangles, a JPEG skin, a PNG glow; `check.py` fails when
    stale and `--fix` rewrites the poses). Like `img/` and `sfx/` it goes in the client zip (`CLIENT_FOLDERS` in
    `tools/package.py`): every client draws and plays from its own copy. How to add one: `models/README.md`
  - `world/combat/` — what balances the combat experience, kept long-term: `bout` (BOUT: the fight log), `match`
    (MATCH: opponents by a learned skill), `trim` (TRIM: enemy levers, the difficulty dial, mercy), `tune` (TUNE:
    the GM's live tuning of enemies within 20U of the crews or selected on the map: each one's dial and engine
    combat AI, a dial every new enemy gets when it first turns up hostile near the crews, and the AI by hull,
    `TUNE.HULL_AI`: fighters for the Hornet, Adders and WX-Lindworm, base AI for the rest; also the arena's
    "Enemy AI: by hull" and `combat_lab.py --enemy-ai`), `pilot` (PILOT: our
    own combat AI). The `combat` world plugin (`world/combat.lua`) loads BOUT, MATCH, TRIM and TUNE for the
    sandbox, ticks TUNE and shows the GM their state (Combat status, Combat tuning...)
  - `experiments/<experiment>/` — files only an experiment (a lab scenario) uses: `experiments/arena/` (`arena`, `sim`:
    the Combat Arena's range and its unattended series). A lab's scenario file stays in `scenarios/<lab>/`
  - `world/whales.lua` — space whales (WHALES, the `whales` world plugin; Kuri148, PR #2): on their own and when the GM sends them
    (World Plugins -> Whales: a whale by a ship for demos, 2.5U ahead across its bow (`WHALES.demo`), one near a ship, one passing it, a migration past it or along `WHALES.ROUTES` between
    two regions, with adults, calves and speed; "On their own", on by default since 2026-12-22: a rogue passing a ship
    in quiet space about hourly, a migration about every two hours (each wait 0.5-1.5x the average), never two pods at once, past
    a ship in quiet space or along a route, with a port rumor while it swims, `WHALES.ambientMigration`); they shy from ships within 1.5U
    and sing within 10U; they steer round asteroids and mines (which go off at a touch), planets, black holes and
    stations (`WHALES.AVOID`, `WHALES.hazards/clearAlong/turnHits`: headings fanned out from the wanted one, the turn
    onto each checked as well as the line after it, keeping to one side, squeezing through dense belts slower;
    playtest 2026-12-28, a whale died in a rock field; GM "Avoid rocks: ON/OFF"); no callsign (no radar label; `w.label` names it on the GM's status), the "Wildlife" faction
    (`VERSE.addFaction`, at war with nobody) and a hull (`WHALES.HULL`: the engine lets a crew target only what has
    one), so any ship can target one and an AI ship ordered to attack it does; hurt, it flees whoever hurt it
    (`WHALES.HURT_SECS`); killed, a "whale_killed" event, no standing cost, and its spoils where it died (2026-12-28: two casks of "Whale oil" and two
    slabs of "Blubber", `PICKUP.spawn`, 100-200 cr in all, a calf half: `WHALES.SPOILS`, `WHALES.dropSpoils`); one lump of "Ambergris" per migration, 200 cr (2026-12-29:
    `WHALES.AMBERGRIS`, `WHALES.dropAmbergris`: one adult carries it, `pod.ambergris_by`; let go in its wake once the pod has swum
    a minute and a player ship is within singing range, or dropped with its spoils if killed first; a "whale_ambergris" event); the songs (`sfx/whale_song_{1,2,3}.ogg`, `RT.SOUNDS`, `tools/make_whale_sounds.py`) on the
    server's speakers (`sound = "server"`, the default, through `RT.sound`), on every client (an sfx entity with no
    position) or off; nothing saved. Lab: `scenarios/whale_range/scenario_67_whale_range.lua` (Whale Range, `--labs`)
  - `world/doors.lua` — the doors (DOORS, the `doors` world plugin, 2026-12-25): the fragments' makers' wormholes, four
    pairs 150U+ apart (`DOORS.PAIRS`, each door 25U+ from ports; the test holds them to it; the "lane" pair's Vesper Road
    door on the Port Vesper - Hob's Landing line, 2026-12-28, its partner the Galen door in the Arbiter Line). Asleep until
    `DOORS.wake()` (the fragments arc calls it at the first artifact aboard: contract 12, the plugin reads no story
    flag); kept in `RT.campaign.doors` (awake, found, notes, linked). A door is a bare entity: a hull (indestructible),
    a gravity+electrical `radar_signature` (Science's blue and red bands spike together), no blip or model; "An unusual
    fold in space." until a full scan, a triple scan (`DOORS.SCAN_DEPTH` 3, `allow_simple_scan` false) that gives its
    note (a beam frequency, 400+20n THz) from any range; within `near_u` (4U) of a ship the door answers (`DOORS.attunedBy(fn)`,
    the story's rule: the fragments arc's `M.attuned`, the ship with an artifact aboard and not seated: the arc ship,
    or its launch while one it picked up rides in it until it docks home (`M._carried`), or the arc ship with the
    coupler fitted; no rule, any player ship; the rule's string, `DOORS.answerer`, names what answers, and Science's
    description gains a line by that ship's distance, `DOORS.STIR`: 20/10/4/2U) a blip (fading in to
    full at `full_u`, 2U: its alpha; violet, heating through red and orange to near white with each right-note hit,
    `DOORS.HEAT`, cooling as hits leave `hit_window`) and the
    "Fold" faction (enemy of Independent: player beams fire only at enemies). `hits` right-note beam hits (`onTakingDamage`,
    the instigator's `beam_weapons.frequency`) in `hit_window` open a gateway 1U across at both doors of the pair, on one clock, and remove both door
    entities at once (nothing to target while open; back after the cooldown)
    (a stock `WormHole()` each, stripped of its gravity and avoid_object: no pull; grown, held and shrunk by scaling its
    billboard and radar trace); a ship that flies inside either disc is moved out of the other, 1-1.3U ahead along its
    heading (`DOORS.ARRIVE_SPREAD`, outside that disc), by DOORS itself (`_transit`; patrols follow; a quick crew can go back); a probe
    too (`_sendProbe`: out past the far disc on its heading, its `move_to.target` as far past the far gateway as it
    was past this one, or `DOORS.PROBE_OUT` if it was aimed at the gateway), a player
    ship is shaken (`shake`); then both doors are gone for `cooldown`. Science DB section "The doors" (`DOORS.dbSync`,
    an `SCIDB.onSync` hook). Callsign blank until found (the radars draw a label from the callsign alone), then its name (`DOORS.label`, kept in step each frame).
    GM: World Plugins -> Doors (status, awake, reveal, forget (`DOORS.forget`: back to undiscovered), open/close, end
    cooldowns, ship to, tuning)
  - `world/` — ambient plugins: `_engine.lua` (WORLD), `proximity` (zones, spawns, the patrol watchdog, the GM menu;
    its pieces in `world/proximity/`, loaded by it: `jammers` (the combat warp jammers), `shakedown` (what a Concord
    stop says), `control` (the faction-zone tint)), `defenders`, `salvage`, `traffic`, `rumors`, `sciencedb`, `combat`, `pit` (the Pit: a fighting ring south of the Deep Shroud, bouts booked docked at its station (`PIT.DOCK_TO_BOOK`,
    2026-12-28), a crew barred for a while by a story (`PIT.bar`: Rigged's dive), the station and region in
    `verse/extensions/the_pit.lua`; tier-2 bouts for purses, three offers from `MATCH`, logged by `BOUT`; skill aimed
    at hard fights, `PIT.EXPECT`; its opponents held in the ring by avoid markers and a wall, `PIT.holdInside`;
    field fights elsewhere are logged by `ENCOUNTER` as BOUT rows with source "field", jammer counts included)
    (the Science database: the Drift's sections (Regions with maps; People, Records and Mission Briefings, where arcs add entries: there is no Lore section;
    The Bootlegger's Guide to Concord Patrols (entry "Concord Patrol Guide": one column, no key/values, the full title heading
    the text), a top-level field guide whose numbers `tests/world/sciencedb.lua` checks against `PROX`,
    and its companion The Bootlegger's Guide to Shroud Raiders ("Shroud Raider Guide"), the raiders' tolls, choices, halts and surrender, formatted from
    and checked against `PARLEY`), "<Ship> Systems" (`SCIDB.SHIP_SYSTEMS`, named after the campaign's ship: the ship's
    manual; Engineering Presets and Tow Beam always, numbers from `RT.PRESETS` / `TOW`; The Launch from the moment the ship
    has a bay, a live rule; other layers add their own pages under it, e.g. a story's part or a future cloak), the stock Ships section cut to the ships the game uses (`SCIDB.SHIPS_USED`, generated into `ee/ragtag/ships_used.lua` by `check.py --fix` from every template name in the Lua; `tools/ship_templates.py`), Ports and Ship Upgrades built from `RT.UPGRADES` and the stations' `shop`,
    and Achievements: every `ACH` achievement, earned or not; new ones are also announced in the ship log;
    Fauna -> Space leviathans is the whales plugin's own, `WHALES.dbText`, added on every sync, its numbers from
    the whales' settings, its picture `img/fauna/leviathan.png` from `tools/make_space_whale.py --portrait`)
  - `missions/` — story arcs: `_engine.lua` (MISSIONS phase machine), `_helpers.lua` (`ARC`: helpers shared by arcs),
    `_aftermath.lua` (`AFTERMATH`: the news rumors that follow arc outcomes, each told once across sessions; each arc
    declares its own as `M.news`), `_factions.lua` (the story's shared factions, `VERSE.addFaction`), `_people.lua`
    and `_lore.lua` (the story's Science DB people and secrets: `SCIDB.defineProfile`, `defineLore`, `defineReveal`),
    one file per arc. An arc's own extra files go in a folder named after it and are required by the arc itself:
    `missions/maw/` (`cure`, `hunt`), `missions/ledger/audit.lua` (`AUDIT`: the carry and audit stop, shared with the Audit Lab),
    `missions/boneyard/annex.lua` (`BATTLE.annex`, the Annex fight, and the Relic Active faction; also the Battle Lab's),
    `missions/fragments/` (`data.lua`: `FRAGDATA`, the phrase, glyph images and BIP-39 word list, generated by
    `tools/make_glyphs.py` from `tools/fragments/`, never hand-edited, `check.py` fails when stale; `coupler.lua`: Lisk's
    resonance coupler, a gift upgrade).
    The Twelve Fragments (`fragments.lua`): a standalone long-running side mission from the first session: alien
    fragments in faint gravitational anomalies (the engine's `gravity` component), a hub at (31, 8) past the Vesper
    belt, Lisk at Ostia Highport after the Road to Ostia, Engineering's coupler button, a glyph puzzle (Cistercian
    numerals, a BIP-39 phrase; puzzle only, never funded), a gate that ends the session; its own top-level Science DB
    section (`SCIDB.addSection`); its glyph images need the client install.
    The Shroud bounties, a chain (each opens when the last is over, then 2 board jobs): `bounty.lua` (Dustmote),
    `lamplighter.lua` (Halcyon Rest: a ship disguised among buoys), `claimjumper.lua` (Breaker's Claim: a dark hauler in
    mined rocks, towed home; never alongside `holdout.lua`, both gates check), `dunmore.lua` (Saint Brennan's: the
    Shroud Raiders' captain; strikes at 35% hull). Blackwater handovers are a "Corsair Friendly" cutter at (72, 68)
    (`ARC.meetingShip`), not a dock at Blackwater (hostile unless the Corsair arc befriended it).
    Thin Air (`thinair.lua`, needs the launch): a charter passenger fare (`JOBS.build("passenger")`, late not lost);
    halfway the power bus fails (every system's maximum 5%, warp 0: `setSystemHealthMax`), a life-support countdown on
    every console; the launch buys a regulator at the nearest yard (`ARC.comms/docked/stationHook(..., {craft = true})`)
    and brings it home in its hold; a towing outfit (the tow job's names) bluffed over comms or fought (it tows the
    ship to Blackwater; its tug drops a regulator); out of air everyone aboard dies (`M.killCrew`). One-time.
    The Crossing (`crossing.lua`, after 2 board jobs): the whales' showcase. Dr. Ilse Marrow at Halcyon Rest (People) charters a survey of a leviathan pod (`WHALES.migrate`, its own route past Halcyon toward Vesper;
    Shroud patrols suspended while it's out): Science scans an adult and a calf, two songs heard (`WHALES.heard`, counted
    with songs off too), a whale startled by the ship (`w.startled_by`) costs the bonus; only then a whaler (Shroud
    Raiders Adder, "Bone Harvest", tuned faster than a fleeing calf and tougher: `M.WHALER`) attacks a calf, turning on
    the crew within 5U or when hit (back to the whales past 12U), destroyed or run off at 30% hull; the readings home pay 400 (+200
    clean), Concord +15. One-time.
    The Lone Survivor (`survivor.lua`, needs a shuttle bay): a derelict at a fixed spot between Hob's and Lastchance
    appears for a ship within 30U with a Finch (aboard or out) and over 500 cr; boarded (10 s docked), Jarek Sloane (People)
    takes a story passenger fare to Tamsin Hollow; 40U out (the Finch in its clamp: out flying, he asks for it and waits) he knocks out
    every system (warp and maneuvering to -50% health, the rest 0%; the repair drones mend it), takes every credit and the Finch (`RT.SHUTTLE.take`: an AI copy
    flies it for Halcyon Rest at warp 1; Fugitive within 6U of the Magpie, else the neutral "Runaway", so other
    Independent ships leave it alone: `M.finchFaction`); disabled (impulse hacked 90% / under 10%) and docked: all back
    (`RT.SHUTTLE.recover`), a 1,500 cr bounty at Hob's; destroyed: a third in tokens, the launch lost; escaped: the credits
    and the launch gone. A session ending mid-chase (or a GM jump) undoes the theft. One-time.
    Core never depends on this folder; shared arc code goes in `_helpers.lua`, not `core.lua`. Story content (factions,
    upgrades, people, lore, news) is registered from here into the lower layers, which hold none of their own.
    The finale: `broadcast.lua` (The Broadcast, three relays; the Concord Republic faction, `missions/_factions.lua`;
    patrols kept off the relays with `PROX.noSpawnZone`) and `ostia.lua` (Road to Ostia: the ports taken one at a time;
    hackable gun emplacements, `PLATFORMS.spawn{body = "ship", hack_secs}`; free missiles at taken ports,
    `RT.setMissilePrice`; no gift upgrades since 2026-12-23: the heavy bow tube, once Arbiter's gift, is sold
    (`heavy_bow`, 5,000 cr, tube line, needs the heavy frame, `core/upgrades.lua`) and Galen's military fuel is gone
    (save format 4 drops it); a Concord port's defender follows its port's faction, and a lane picket turned Republic is left alone,
    `world/defenders.lua`).
    Rigged (`rigged.lua`, after the Lone Survivor's caught or escaped ending, its news heard (`AFTERMATH.heard`), then
    2 board jobs): Sloane on a yacht, the Sure Thing, by the Pit's station offers 3x the purse to throw the next bout
    (a shield to zero and 25% hull lost, then run from the ring); he bets against the crew and the Lady Fortune
    syndicate's stake, never pays, and leaves by jump drive every way (no pursuit; at large for another story); a
    dive that fools nobody: barred 30 min. Won anyway: he blames the crew, and the syndicate's enforcers (the Pit's
    hard card) jump them 20U from the Pit under an indestructible warp jammer (`M.JAMMER_U`, gone out of its reach
    or with the enforcers). One-time.
    Arcs belong to the primary ship only (`ARC.player()`; other player ships just work the job board; if it is lost, a ship
    that joins under or is renamed to the campaign's ship name becomes the primary again: `RT.promotePrimary`), and declare
    their saved flags in `M.flags` / `M.reads` (`check.py` rejects undeclared flag names).
- `docs/BACKLOG.md` — refinements decided but not built (polish and mechanics; story plans stay in `plan.md`): check it
  when asked what's next, add to it when the user says "backlog", remove an item once built
- `scenarios/<campaign>/scenario_NN_name.lua` (+ `bible.md`, `plan.md`); `scenarios/_template/` is not installed
- `scenarios/shorthaul/scenario_81_shorthaul.lua` — The Short Haul: a one-shot, timed job-running competition between
  crews (no arcs, nothing saved, a taken job is replaced at once, short runs; see its `bible.md`). Number 81 is shared with
  stock EE's PvP scenario on purpose (`STOCK_NUMBER_OK` in `check.py`)
- `scenarios/arena/scenario_65_arena.lua` — Combat Arena (a lab: installed only with `install.py --labs`, never
  released, like the Maw Lab): a balancing range for multiplayer sessions (open space, nothing saved). The GM fits the crews' upgrades (`GMCONSOLE.addUpgradesButton`), picks enemies (type and number,
  from `SCIDB.SHIPS_USED`), a spawn distance (2-10U) and faction, spawns them frozen, starts the fight and reads a
  strength/time/damage report; Restore refills the crews. Rules and GM screen: `ee/ragtag/experiments/arena/arena.lua` (`ARENA`,
  loaded by the scenario, not by core); see its README. Fights are logged by `ee/ragtag/world/combat/bout.lua` (`BOUT`: one row
  per ship as JSON in script storage, key `ragtag.fightlog`, with a crew number 1-10 and the crews' own rating;
  read with `tools/fight_stats.py`); opponents are matched by `ee/ragtag/world/combat/match.lua` (`MATCH`: time-to-kill ratio R
  from defense (hull + 1.25 x shields), offense (damage a second) and agility (turn, speed, acceleration, relative to
  the other side's), with relative beam reach from stock ranges cutting the out-ranged side's beam damage on a
  tapering curve; an easy / good / hard offer; `MATCH.dialFor`, the dial that puts a group on a target R); enemies
  are tuned by `ee/ragtag/world/combat/trim.lua` (`TRIM`: the difficulty dial, 0.8-1.5, `TRIM.dialSettings`: speed,
  fire rate and reload by D, acceleration by its root, turn and missile agility by half its change; and levers on
  turn, acceleration, speed, boost, fire rate, beam damage, reload, missile agility and damage, a "lively" style
  (more, smaller hits); beam range is never changed (visible); mercy, off by default, eases them as the crews' hull
  goes); unattended series of fights with an AI-flown Light Freighter stand-in, or each ship type against its twin
  (mirror matches), at a list of dials, run from `ee/ragtag/experiments/arena/sim.lua` (`SIM`, source `sim` in
  the fight log, `fight_stats.py --sim`), and many at once in headless games with `tools/combat_lab.py` (driver
  `experiments/arena/lab.lua`, `LAB`; runs saved in `lab_runs/`, not committed); `ee/ragtag/world/combat/pilot.lua` (`PILOT`) flies a ship from Lua instead of the
  engine's AI (it removes the ship's `ai_controller`: range-keeping/kiting, aim, arc strafing, missile dodging and
  firing, asteroid avoidance; Rookie / Veteran / Ace): the arena's "Duel the pilot..." opponent and an option for
  the sim's stand-in
- `scenarios/mawlab/scenario_66_mawlab.lua` — Maw Lab: a lab for the Maw finale. Sneak the Lullaby beacon on the
  tow beam through a dense field of Hollow that hunt by electromagnetic energy (`ee/ragtag/missions/maw/hunt.lua`, `HUNT`: idle
  listeners hear a ship within a radius that grows with what it runs, nebulae muffle, Relay's probes are short-lived
  loud decoys; the ship's loudness is its EM signature and an "EM output" line; a launch out flying is heard and ringed
  the same way, and in its clamp counts as part of its ship, `HUNT.loudShip`; test `tests/core/hunt.lua`), dock,
  start the broadcast (a countdown, then it spreads on its own) and watch the Hollow go dormant; the GM tunes the
  hearing, the decoys and each system's loudness, and switches each cure effect, the sky, speed and size. The cure itself is `ee/ragtag/missions/maw/cure.lua` (`CURE`:
  a growing engine Zone with a skybox for the main screen and a radar fill, a radar ring marker, electric pulses,
  render-only nebula wisps, Hollow going to sleep as the Pale Sun, the heart's release marker, the inside-out wake;
  loaded by the Maw Lab and the Maw arc (`missions/maw.lua`), not by core; test `tests/core/cure.lua`)
- `scenarios/_battlelab/` — **parked** (the leading `_` keeps it out of installs and releases; `check.py` still checks it).
  Rename the folder back to `battlelab` and re-run `tools/install.py` to bring both labs back. `scenario_63_battlelab.lua` — Battle Lab: the Boneyard's Annex fight (Concord vs Relic drones at
  Ashgrave) and an open-space Concord vs Corsairs battle (+ the crew), triggered and tuned from the GM screen; for
  balancing set-piece battles (see its README); `scenario_64_auditlab.lua` — Audit Lab: the Ledger arc's carry and
  Concord Audit Service attack from the last fragment, replayable from the GM screen; `scenario_89_platform_range.lua` — Platform Range: one barrage and one lance gun platform to fly into
- `director/` — Python 3.11+ stdlib-only AI director; `generated/world.md` is generated. Its browser GM console
  (`console.html`) has two tabs, both read-only: Notes (the model's notes, Ask (a question answered in its next note),
  Pause notes, Summarise now, the session summaries); Game status (every GM status text full height:
  `GMCONSOLE.consoleState()` in `gm_console.lua`, sent as `state.gm` only while the console polls: the heartbeat's
  `gm` flag). Since 2026-12-27 it only observes: no actions, no approvals, no Post a job (the in-game New delivery
  stays). The model's notes are kept in the session's record (`director_note` events) and feed its summary.
  Per-session records (`brain.py`, `director/sessions/`, gitignored): every event of a session in
  `<campaign>-s<NNN>.events.jsonl` (the sandbox sends its session number, `DIR.init{num}`); when the GM shows the
  end-of-session report (the game emits `session_report` with the report's text and the session's fights, rated by
  `ENCOUNTER`) it writes the session's summary and "Last time..." recap from those facts (`<key>.summary.json`,
  `<key>.md`, and the campaign log); a session closed without the report (or with only Summarise now's partial one,
  `complete: false`) is summarised when the next one starts.
  Observation only: nothing goes back to the game. Unit tests: `director/test_sessions.py` (CI runs them)
- `tests/` — in-game regression tests run by `tools/game_tests.py` (never installed into a played game): `_harness.lua`,
  `arcs/<arc>.lua` (one per story arc), `jobs/<type>.lua` (one per job type) plus `jobs/board.lua`, `jobs/multiship.lua`
  and `jobs/credits.lua`, `world/<plugin>.lua` (one per world plugin) plus `world/engine.lua`, and `core/records.lua`
  (per-ship ownership), `core/events.lua` (event bus, beats, the director's mailbox; a command planted in it is ignored),
  `core/gm_console.lua` (the GM menus act on the ship picked; the GM's New delivery job), `core/travel.lua` (every arc's
  "Ship → ..." GM travel shortcuts; the Missions list's state marks: ■ finished, ▶ running, □ available (including an arc still in its hook), × not available), `core/primary.lua` (losing and restoring the primary ship),
  `core/ship_list.lua` (the sandbox's "Create player ship" list: one Light Freighter entry per named ship),
  `core/save_version.lua` (save format versions and migrations)
  and `core/stations.lua` (ports are indestructible; a lost station is reported), `core/names.lua` (ship names: the deck, no quick repeats, none in use, numbered when full), `core/parley.lua` (pirate tolls, mid-fight halts, surrender and prisoners, through real comms), `core/presets.lua` (Engineering presets: the buttons, save, restore, kept in script storage), `core/backup.lua` (backup slots stamped with the session and the time into it: no wall clock in EE's Lua; the label, the details, old unstamped slots), `core/frame.lua` (the heavy frame: its multipliers over earlier and later upgrades, damage kept on a refit, the same ship next session, two launches, taken off), `core/session_report.lua` (the end-of-session report: this session's money, jobs, story (arcs quiet by `M.report_quiet`), achievements, places, kills, standing; shown on every console), `core/shuttle.lua` (the launch: sold at three yards, built in open space, its loadout, riding the clamp, the carrier's books, docking back and reloading, patrols, the shipwright refusing it, lost and bought again, the bay removed), `core/upgrades.lua` (the upgrade catalogue and line bases), `core/achievements.lua` (counter achievements: warp jammers and Shroud Raiders destroyed, upgrade value, 100 jobs, 100,000 credits earned; the Pit's 10 wins, `STATS` "pit_wins" seeded once from the fight log, are in `world/pit.lua`), `core/transponder.lua` (the fake transponder code; a covering code calls hostile Concord patrols off, `RT.codeCovers`, `PROX.tickCover`), `core/killdeer.lua` (the killdeer: on sale with the probe upgrades, the button for a linked probe, a call answered by a Concord patrol, a port guard and a lane picket and by nobody else (out of reach, in a fight, a ship stopped, pirates, a mission's ship), each call once, caught near the probe, the page, taken off), `core/race.lua` (The Short Haul's clock, score and leaderboard), `core/arena.lua` (the Combat Arena: roster, frozen spawn, start/freeze, report, restore, its GM screen), `core/bout.lua` (the fight log and MATCH's model and offers), `core/trim.lua` (TRIM: enemy levers, the dial and `MATCH.dialFor`, mercy as hull drops, the arena's Trim menu), `core/sim.lua` (SIM: the stand-in, a series run and logged, mirror matches at two dials, the lab driver, the arena handed back), `core/pilot.lua` (the controls a Lua pilot needs once an AI ship's `ai_controller` is removed: `maneuvering_thrusters.target`, `impulse_engine.request`, combat boost/strafe requests, beams firing by themselves at `weapons_target.entity`, tubes loaded and fired by command; then PILOT: ranges by skill, kiting, a missile dodged, an asteroid avoided, the arena's duel and its GM screen), `core/platforms.lua` (gun platforms: placed, aim, fire, range), `core/pickup.lua` (PICKUP: a pod flown into pays and logs, goods, on_pickup's stop), `core/hollow.lua` (Hollow registries: the verse's, the patrol pool running dry, names), `core/orbit.lua` (the engine's orbit component: the
  Deep Shroud's asteroid ring, a tow line), `jobs/tow.lua` (the tow job, its achievements)
- `tools/` — `check.py`, `install.py`, `smoke_test.py`, `game_tests.py`, `ci_headless.sh`, `make_map.py`, `make_convoy_map.py` (the Hob Works convoy-route map, `ee/ragtag/img/convoy_route.png`, for its Science DB entry; needs macOS to render; `check.py` fails if a `"ragtag/img/..."` the Lua names is missing), `make_region_maps.py` (the Science DB's maps: the whole Drift on Regions, one per region entry, `ee/ragtag/img/maps/`; `SCIDB.REGION_MAPS` names them; both map tools are drawn from the universe data, and `check.py` fails when one is stale: `check.py --fix` on a Mac redraws them), `gen_world.py`, `gen_sfx.py` (synthesizes `ee/ragtag/sfx/*.wav`), `make_portraits.py` (the People entries' faces from `tools/portraits/portraits.json`: one shared style, one look per person; `--print` for pasting into ChatGPT, or generates with DALL-E 3 given `OPENAI_API_KEY`; saves 512x512 PNGs in `ee/ragtag/img/people/`), `make_glyphs.py` (the Twelve Fragments' phrase, glyph PNGs in
  `ee/ragtag/img/fragments/` and `missions/fragments/data.lua`, stdlib only; `--check` for staleness), `dump_verse.lua`
- `ee/ragtag/world/shared/voice.lua` (`RT.voice`: invisible NPC voices that hail and converse), `ee/ragtag/stats.lua` (`STATS`/`ACH`: persistent statistics and achievements) `ee/ragtag/world/shared/battle.lua` (`BATTLE`: set-piece battles over combat points, shared by the Battle Lab, the Corsair arc and, through `BATTLE.annex` in `missions/boneyard/annex.lua`, the Boneyard arc), `ee/ragtag/world/shared/tow.lua` (`TOW`: the tow beam for Ice Haul, the tow job and the Maw's Lullaby, and `TOW.intercept`, the raiders who come for a tow; `RT.update` ticks it), `ee/ragtag/world/shared/hollow.lua` (`HOLLOW`: every Hollow ship's Pale Sun colony registry as its callsign, "PSC-0213": fixed for the verse's Maw garrisons and the Kittiwake (PSC-0417), a 24-registry pool the Maw's patrols draw from (none left: no patrol), the Maw arc's field; the friendly names ships take when the Lullaby wakes them; the List arc pays per new registry, so the Maw is finite) and `ee/ragtag/world/shared/platforms.lua` (`PLATFORMS`: stationary gun platforms, contributed by Kuri148 in PR #1; the universe places them from its `gun_platforms` data, three Relic ones in the Boneyard; `docs/PLATFORMS.md`), all loaded by `core.lua`
- `.claude/skills/empty-epsilon-scenarios/` — EE scripting knowledge and gotchas. **Read it before writing EE Lua.**

## Commands
- `python3 tools/check.py` (add `--fix` to regenerate generated files) — run after every change
- `python3 tools/install.py --ee <EmptyEpsilon dir> [--link] [--labs]` — install into a game. Only The Drift and The Short
  Haul by default; `--labs` adds the labs (`LAB_SCENARIOS` in `install.py`: the Combat Arena, the Maw Lab, Whale Range), which are never
  released. The game tests don't need them
- `python3 tools/package.py --version N` — player release zip in `dist/` (unzip into the EmptyEpsilon folder),
  and `ragtag-client-N.zip` for every bridge PC, what clients draw and play (`ee/ragtag/img/`, `models/`, `sfx/`, `CLIENT_FOLDERS`,
  and the interface theme `scripts/gui/ragtag.theme.txt`, also in the main zip): EmptyEpsilon can't send files to clients
- `python3 tools/release.py [--dry-run] [--notes FILE] [--draft]` — numbered GitHub release (next number after the
  highest numeric tag): builds the zip, tags, publishes with `gh`. Needs a clean, pushed main and `gh auth login`.
  The stations' radar icons are Ragtag's own (`VERSE.STATION_ICONS`, `ee/ragtag/img/radar/<size>station.png`, the
  user's art), set on each station by the universe: nothing stock is replaced (`--radar-icons`, which overwrote
  EmptyEpsilon's `resources/radar/`, was retired 2026-12-22)
- `EE_DIR=<EmptyEpsilon checkout with _build/EmptyEpsilon> tools/ci_headless.sh` — headless run + smoke test (Linux).
  Without `EE_DIR` it builds EmptyEpsilon at the pinned commits into `.ee-build/` (~20 min first time).
- `python3 tools/combat_lab.py --ee <EmptyEpsilon dir> [--kind mirror|singles|spread] [--dials 0.8,1.0,1.25,1.5]
  [--repeats N] [--pilot veteran] [--jobs N]` — the combat lab: unattended arena fights in several headless games,
  rows saved in `lab_runs/`, a summary per matchup and dial (see `scenarios/arena/README.md`)
- `python3 tools/smoke_test.py --launch <EmptyEpsilon dir>` — smoke test in one command on any platform: installs, starts the
  sandbox headless with its own empty save, checks the universe and the director bridge, fails on any `LUA-Error`, stops the game.
- `python3 tools/game_tests.py --ee <EmptyEpsilon dir> [name | folder/name | arcs | jobs | world | core ...] [-v]` —
  in-game regression tests: each story arc, job type and world plugin, and the core systems, played headless through
  their real comms (a couple of minutes, in parallel). `salvage` is in two folders: say `jobs/salvage` or `world/salvage`.
  Run after any change to an arc, a job, a world plugin, the missions or jobs engine, `core.lua` / `core/*.lua` or `director.lua`.
  A game that crashes in its first seconds (EmptyEpsilon's occasional startup segfault, seen on CI) is retried once and its log
  kept as `<test>.crash.log`; `EE_WRAPPER="gdb -batch ... --args"` runs every game under gdb and prints a crash's backtrace.
  CI does that, builds EE with debug symbols (`RelWithDebInfo`), runs the smoke game under gdb too (its log kept as
  `smoke_test.log`), turns any core dump into a backtrace on the runner (`<core>.bt.txt`), and uploads it all (artifact
  `game-logs`). The startup crashes (2026-12-17, 2026-12-23) were a port that couldn't be bound: a headless EE then
  segfaults in `GameGlobalInfo::reset (this=0x0)` instead of saying so. So every tool's game ports sit below 32768
  (Linux's ephemeral range): `game_tests.py`'s `Ports` from 20000, each checked free (TCP and UDP), a retry on a new
  port; the combat lab from 21000; the smoke test 22990/22991; `ci_headless.sh` 22666.
- `cd director && python3 main.py --mock --mock-llm` — director + GM console without game or model
- Requires `lua5.4`/`luac5.4` for the tools (`check.py` also accepts a plain `luac`, and falls back to a pure-Python
  parser for the universe data).

## Contracts (don't break these)
1. **Scenarios never rebuild or hard-code the universe.** They call `VERSE.build`, place their own objects with
   `VERSE.at("Place", dx, dy)`, and list every universe place they rely on in `VERSE.requirePlaces{...}`.
2. **Extensions only add.** Renaming/removing a place in `drift.lua` is a breaking change; `check.py` lists every scenario it breaks.
3. **Nothing goes back to the game from the director.** Its side of the mailbox is a heartbeat (`{proto, run, hb,
   event_ack, gm}`); the game reads nothing else from it. No commands, no action whitelist (removed 2026-12-27; `check.py`
   refuses `cmds` / `DIR.ACTIONS` / `DIR.execute` in `ee/ragtag/director.lua` and `director/*.py`).
4. **The director only observes** (notes only since 2026-10-29, no actions at all since 2026-12-27). The model writes
   notes for the GM; the director keeps them with the session's events and writes each session's summary. Beats are
   scripted (`RT.defineBeat` / `RT.fireBeat`); there is no `ai = true`.
5. **Each campaign has its own save** via `RT.useCampaign("<folder name>")` and its own `scenarios/<campaign>/bible.md`.
6. Scenario numbers must not collide with stock EmptyEpsilon or each other (`check.py` enforces; ranges in CONTRIBUTING.md).
7. Generated files (`extensions/index.lua`, `director/generated/world.md`, `docs/verse_map.svg`,
   `docs/verse_control_map.svg`, `ee/ragtag/ships_used.lua`, the map SVGs and PNGs in `assets/maps/` and `ee/ragtag/img/`)
   come from `check.py --fix`; never hand-edit. Likewise the Twelve Fragments' `missions/fragments/data.lua` and
   `ee/ragtag/img/fragments/*.png` come from `tools/make_glyphs.py` (`check.py` fails when they are stale), the
   whale's poses `ee/ragtag/models/whale/*.obj` from `tools/make_space_whale.py` (`check.py` checks them, `--fix`
   rewrites them; its textures, radar icon and Fauna portrait from the same tool), and the repair drones'
   `ee/ragtag/img/crew/robot*.png` from `tools/make_crew_robots.py`.
8. **Game code never names `DIR`.** Core, jobs, world plugins and arcs report with `RT.emit(type, data, priority)`
   (`core/events.lua`); the director's mailbox is one listener (`RT.on`). Only `director.lua`, `director/`, `gm_console.lua`
   and scenarios may reference `DIR` (`check.py` enforces). The game must play the same with no director.
9. **One record per ship.** Credits, standing and upgrades live in `RT.shipRecord(ship)` (the primary ship's record is the
   campaign table; others are in `campaign.extra_ships`). Outside `ee/ragtag/missions/`, `RT.addCredits`, `RT.addReputation`
   and `RT.grantUpgrade` must be given the ship (`check.py` enforces); "no ship" means the primary ship and is for arcs only.
10. **A callsign is a name, not an identity.** Keep the entity of whatever you spawn (`m.target`, `group.ships`, `slot.ship`)
    and never find it again by callsign; `RT.find` is for universe places and names a person typed. An entity reaches Lua as
    a light userdata of its id, so every handle to one ship is `==` and the same table key: keying a table by ship is fine
    (a destroyed ship's id is never reused for another).
11. **Saves move forward with migrations.** `campaign.version` is the save format (`RT.SAVE_VERSION`, `core.lua`). A change that
    would make an older save load wrongly (a save field, upgrade id or flag renamed or removed, a value whose meaning
    changes) bumps `RT.SAVE_VERSION` and adds `RT.MIGRATIONS[n] = function(c, say)` turning a version n-1 save into n; loading
    runs the missing steps in order and saves. Adding a field needs nothing (`defaultCampaign()` fills it). A save from a newer
    framework is loaded read-only. Pattern and test: `tests/core/save_version.lua`.
12. **Story content lives with the story.** Core, the universe, world plugins and `world/shared/` hold none of the
    story's factions, upgrades, people, lore, news or set pieces; they offer a registration call (`VERSE.addFaction`,
    `RT.registerUpgrade`, `SCIDB.defineProfile` / `defineLore` / `defineReveal`, `M.news`) and the missions layer
    registers its own at load (`missions/_factions.lua`, `_people.lua`, `_lore.lua`, `missions/<arc>/`). Every file
    uses other modules only through public calls (`MISSIONS.stateOf`, `JOBS.module`, `WORLD.state`, `SCIDB.has`, ...),
    never their `_private` fields: `NAME._x` belongs to the files that define `NAME` (`check.py`: `PRIVATE_OWNERS`; a
    module missing from it isn't checked, so add new ones). Table and details: `docs/architecture.md`, the
    sandbox-missions skill.

## Engine gotchas that have bitten this project
(Details in the skill's `references/api_notes.md`.)
- `/exec.lua` runs in a separate Lua environment (no scenario globals, no utils.lua) and must return a string.
- `ship:getDockedWith()` returns `false`, not nil, when undocked — test truthiness.
- Losing a player ship costs its record half its credits (`RT.DEATH_PENALTY`, `RT.chargeLoss`), once; upgrades and standing are kept.
- Universe ports (every station but Corsair/Hollow ones) are indestructible (`verse.lua`): job and arc fights come to them.
  A station that dies emits `station_destroyed`. An arc that needs a hostile station to survive sets that itself.
- `getTypeName()` errors on non-ships; filter with `obj.components.typename ~= nil`. Unknown component names raise errors.
  It returns the ship's TEMPLATE name ("MT52 Hornet"), never "CpuShip": use `isObjectType()` to test what something is.
- Freighter impulse is ~0.05u/s; AI traffic on this map needs warp, a spawn on the destination side of stations, 4u clearance, and the stall watchdog.
- `setWeaponTubeCount` resets all tubes; `sendCommsMessage` fails when comms are busy (use `RT.hail`).
- A CpuShip built from a player template ("Player Fighter") keeps a `comms_transmitter`: answering its hail opens a
  player-to-player chat (a blank window) instead of showing the text. Set `components.comms_transmitter = nil`.
- Headless EE: start detached (`setsid nohup ...`) and poll; one server per port.
- **`debug` library not available**: EmptyEpsilon Lua doesn't have `debug.traceback()`. Use `pcall` and `tostring(err)` for error handling.
- **`sendCommsMessage` logs twice**: Once when sent, again when accepted in Relay. Use direct `RT.shipLog()` if you need single-log behavior.
- **`playSoundFile` is server-only** (plays on the server machine, never on clients). Use `RT.sound(id)` for cues; client/positional sound needs an `sfx` entity and the file on every client. Music can't be driven from Lua.

## Definition of done
`python3 tools/check.py` passes, and for Lua changes a headless run shows no `LUA-Error`, the smoke test passes
and `tools/game_tests.py` passes. A change to an arc's, job's or world plugin's behaviour comes with a change to its test
(`tests/arcs/<arc>.lua`, `tests/jobs/<type>.lua`, `tests/world/<plugin>.lua`), and an arc's also with a change to its GM guide
(`docs/GM_<ARC>_MISSION.md`), and a new arc or a changed gate (`M.triggers`) with a change to the mission
flowchart (`docs/MISSION_FLOW.md`, Mermaid); a change to core ownership or the event
bus with a change to `tests/core/`.
Say plainly in PR descriptions what was and wasn't tested.

---

## Mission System Architecture (Sandbox Campaign)

### Job Types with Progressive Compensation

(Nine job modules in `ee/ragtag/jobs/`, each setting its own `M.type_mult`.)

**Base multipliers** (delivery = 1.0x baseline):
1. **Delivery** (1.0x): Ferry cargo between stations. Safest, baseline income. The Pit has deliveries of its own
   (the dead and the hurt). Every job type picks its archetype with `JOBS.pickArchetype`: `tier_min`, a faction's
   ports (`fac`), one port (`port = <callsign>`, offered there `JOBS.PORT_BIAS` (75%) of the time, nowhere else).
2. **Salvage** (1.2x): Recover cargo pods from coordinates. Moderate risk.
3. **Hacking** (1.4x): Breach comms relay systems (75% hack threshold). Technical challenge.
4. **Destroy** (1.6x): Eliminate hostile targets completely. Combat-focused.
5. **Boarding** (1.8x): Disable and board target ships. Highest difficulty.
6. **Escort** (1.5x, +90 cr munitions allowance): Shepherd a convoy to its destination; the convoy takes orders from its escort.
7. **Tailing** (1.4x): Shadow a ship to a covert meeting and scan both vessels.
8. **Tow** (1.2x): Bring a broken-down ship home on a tow line (`TOW`, `ee/ragtag/world/shared/tow.lua`: a tow beam; the broken-down ship is kept off Relay's map, `RT.hideFromRelay`). Basic work: common at tier 0, rarer as the tier rises; after the first upgrade tier some tows draw Shroud Raiders (up to one at tier 1, two at tier 2).
9. **Passenger** (1.3x): Carry people between ports; each fare has a request that changes the pay en route (`m.reward`,
   also the standing it gives): in a hurry (urgent), no Concord space (-40% if the ship enters a Concord region; never
   offered at Concord ports), a calm flight (-30% on a hull hit), a sight to see on the way (+30% within 6U), or none.
   The passengers chatter in the log. `M.weight` 5 at every tier.

**Dynamic scaling**:
- Distance bonus: 0–30%, scaled across the board's distance range (`JOBS.calcReward`)
- Danger bonus: +15% per danger level (0-4: safe/risky/dangerous/deadly)
- Final reward rounded to nearest 5 credits

**Example**: A boarding mission (1.8x) 30U away in danger level 2 space pays:
`base * 1.8 * (1 + 20% distance) * (1 + 30% danger) ≈ 2.8x base reward`

### Several ships

The board works for more than one player ship. A job belongs to the ship that took it: only that ship advances,
completes and is paid for it, and gains or loses standing; each ship has its own 2-job cap, credits, standing, upgrades
and job tier (`JOBS.maxTier(ship)`). Story arcs, and every job an arc injects (story contracts and seeds), are for the primary ship only. Job modules use
`JOBS.owner/ships/log/hail/rep`, never `RT.players` / `RT.shipLog`, and keep the entities they spawn on the job record
(`m.target`, `m.convoy`, ...). Everything a ship owns is in its record (`RT.shipRecord(ship)`: credits, reputation,
upgrades); credits show as a `Credits: N` line on Relay and Operations: use
`RT.credits(ship)` / `RT.addCredits(amount, reason, ship)`. An upgrade is bought by, applied to and saved for one ship
(`RT.installUpgrade` / `RT.grantUpgrade` / `RT.revokeUpgrade(id, ship)`). EE's own reputation points are per faction (shared by all
player ships), so they are unused and held at 0; nothing outside `core.lua` may call the `ReputationPoints` methods. Details: `jobs_api.md`, "Ownership".
Patrols and shakedowns (`PROX`) hunt one ship each (`group.target`, the ship that drew them) and judge it by its own
standing; only that ship is stopped, fined, jammed and attacked. Zone cooldowns and caps are shared by all ships.

### Mission Generation Flow

1. **Station offers 1–3 jobs** (by station size, less with poor standing) when a ship docks and hails "Any work available?".
   `JOBS.board(cs, ship)` decides the offers (no comms calls; testable); `_showBoard` renders them.
2. **Type selection** via weighted random, by the asking ship's tier:
   - tier 0: delivery 15, salvage 7, tow 6 · tier 1 adds hacking (tow 4) · tier 2 adds destroy and boarding (tow 2) (`_TIER_WEIGHTS`);
     a type the table does not list (escort, tailing: 3; passenger: 5) uses its module's `M.weight` at every tier from its `tier_min`
3. **Archetype selection** from each job module's `_ARCHETYPES` table (tier-gated)
4. **Legacy intercept fields** in archetypes (`intercept_types`, `intercept_chance`) are no longer used as of 2026-10-29 (proximity spawn system replaced mission-specific intercepts)
5. **Nearby stations** calculated for boarding/destroy (50U radius) → stored as `target_dest`
6. **Mission record created** with all fields, added to offers list

### Story arcs and the job board

Arcs seed station boards with `JOBS.inject{category, priority, origin, when, record}` (priority 3 = filler,
5 = `story` contract tagged `[SPECIAL]`, bypassing the 2-job cap with no failure penalty). Injected jobs are
offered to the primary ship only (`any_ship = true` opens one to every ship; not for arcs). Build records
with `JOBS.build("delivery"|"salvage"|"passenger", opts)` (a passenger fare's `late_grace`: late, not lost, half the
fare); remove by category in `M.on_unload`/phase `exit`; `JOBS.cancel(m)` drops an arc's own job with no pay or penalty. Details:
`.claude/skills/empty-epsilon-scenarios/references/jobs_api.md`.

### Proximity Spawn System (Replaced Intercepts)

**Ambient faction patrols** spawn based on player location, not mission progress. System in `ee/ragtag/world/proximity.lua`.

**Zone-based spawns**:
- **Concord Core / Arbiter Line / Escrow Marches**: Concord shake-downs (comms-first, not immediate attack)
- **Gauntlet / Blackwater**: Corsairs (70% stop for a toll first, none once Corsair standing is -400 or less; else attack)
- **Shroud / Halcyon Rest / Deep Shroud**: Shroud Raiders (Corsairs who never answered to Blackwater: hostile whatever
  the Corsair standing, no standing of their own; 50% stop for a toll first, else attack)
- Pirate gangs talk (`PARLEY`, `ee/ragtag/world/shared/parley.lua`, loaded by core; test `tests/core/parley.lua`; idea
  from Frontier Reach, MIT): a toll gang flies over and stops 7U out under the "Parley" faction (a white flag at war
  with nobody, `VERSE.setupFactions`), hails, and the crew pays, haggles, threatens (odds from MATCH's R), bluffs,
  calls in Blackwater's friendship (Corsairs 200+) or refuses; mid-fight a losing gang may offer to pay its way out,
  a winning one to leave for a price, and a hailed gang may surrender (prisoners for credits and Concord standing, or
  let go for Corsair standing). PROX calls `PARLEY.attach` at spawn and `PARLEY.tick` every frame, and leaves a
  group's orders alone while `PARLEY.holds(group)`. GM switch: Proximity Spawns → "Pirate parley: ON/OFF"
- **Boneyard**: Relic war drones (no comms, attack)
- **Maw**: Hollow (no comms, attack; named by colony registry from a pool of 24, `HOLLOW`: none left, no patrol; off for good once the Maw arc is done)

**Spawn conditions** (checked every 8 s, for each player ship, in the zone that ship is deepest in; per-zone GM mode None/Low/Medium/High;
a zone sends at most one patrol per check, after one ship picked at random, so ships flying together draw no more patrols than one):
- Zone cooldown expired (Concord 600/720 s, Corsairs 180 s, Shroud Raiders 240 s, Boneyard 180 s, Maw 120 s; divided by the mode's frequency,
  shorter with bad Corsair standing)
- Zone ship cap not reached (mode: 6 / 12 / 24; Concord zones: 1)
- Fewer hostiles within 10U than the mode's density limit (3 / 6 / 12)
- No other patrol in the same 18U map cell
- Zone not suspended by an arc, job board not locked
- An arc can put a zone on a chase (`PROX.chaseZone(zone, cooldown, max_ships)` / `PROX.endChase`): a patrol every
  `cooldown` s whatever the GM mode's frequency, up to `max_ships`, even in a busy grid cell (the Hob Works heist's way home)
- Spawn point outside every station's 15U exclusion zone

A patrol group keeps its ship ENTITIES (`group.ships`), never callsigns: two patrols can draw the same name.

**Combat warp jammers**: hostile Concord ships (patrols spawned hostile by reputation, shakedowns gone
hostile, and arc fleets that call `PROX.tickCombatJammers`) drop a warp jammer on the player when within 5U.
Like the shakedown jammer it has 2U range and brakes the ship (rides 0.25U behind, impulse forced to 0
each tick until stopped, then stays put). One per ship at a time; it expires after 2 min and the ship
can drop the next 2 min after the last.
All Concord jammers (including the shakedown one) have 30 hull: five 6-damage beam hits (playtest 2026-12-20: was
10 hull and 1U, one-shot). Tuning: `PROX.JAMMER`; the Concord guide's numbers come from it.

**Several ships**: a patrol hunts its `group.target` and judges it by that ship's own standing (strength, shake-down or
hostile, fine, standing changes, jammers, attack orders, log lines). Another ship that hails a shake-down is told to keep
clear. If the target dies or leaves the zone while another player ship is in it, the patrol takes the nearest one (a new
shake-down target is stopped from scratch; a hostile patrol stays hostile).

**Leash system**: Ships recall to spawn point when no player ship is left in the region, despawn after 120s if none returns.

**Reputation effects**:
- Corsairs ≤ −200 rep: 30% shorter cooldowns; ≤ −400: 50% shorter (hunt you)
- Concord shakedown outcomes (rep thresholds): ≥500 callsign recognised (clean pass with compliment); ≥200 clean pass; ≥0 nothing flagged; ≥−200 fine offer; <−200 detention threat → Concord Ops hostile

**Control tint**: each faction's patrol zones are tinted faintly on the long-range radars (Relay, Science, Operations, GM):
`PROX.showControl` draws one engine `Zone` per faction outline (`PROX.controlOutlines`: overlapping same-faction
zones merged), colours `PROX.CONTROL_COLORS` (muted: the engine fills at a fixed alpha), on by default (`control_tint`).

**GM control**: World Plugins... → Proximity Spawns: on/off, "Faction zones: ON/OFF" (the tint; also at the top of World Plugins...), "Trigger Spawn Now", and a mode per zone
(`PROX.setZoneMode(zone, 1..4)`: None / Low / Medium / High).

**Key insight**: Danger is now location-based (enter the Gauntlet → Corsairs spawn) rather than mission-based (intercept at 40% route progress). Creates predictable risk zones players learn to navigate.

### More detail lives with each system

- Job types (boarding/destroy targets, the hacking relay, debugging a job type, picking archetypes with
  `JOBS.pickArchetype`): the skill's `references/jobs_api.md`.
- Identifying entity types (`isObjectType`, never `getTypeName()` on non-ships): `references/api_notes.md`.
- The plugin interfaces (job type, world plugin, arc) and the public views other layers use: `docs/architecture.md`.
- Port Vesper's first-hail welcome is the sandbox scenario's own (`S.vesper_first_hail`, `scenario_80_ragtag.lua`).
