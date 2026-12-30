# The Lone Survivor — GM guide

Module: `ee/ragtag/missions/survivor.lua` (id `survivor`). Test: `tests/arcs/survivor.lua`.

## Premise

A freighter, the *Meridian Lark*, tumbles dead in the Rim between Hob's Landing and Lastchance Outpost, calling for help:
one life sign aboard. The Magpie docks and brings out the survivor, **Jarek Sloane**, thin, shaking and charming, who
says raiders took everything. He offers good money for passage home to Tamsin Hollow. He is a con man. Forty units out
from Tamsin he knocks every system on the Magpie down to 5%, takes every credit token aboard and flies off in the Finch,
for a buyer at Halcyon Rest. The crew repairs, hacks and chases.

Where it sits in the campaign:

- **A one-time side mission** built from mechanics the crew already knows: docking and boarding, a passenger fare,
  Engineering's repair drones, Relay's hacking (the Hob Works' "disable, then dock" rule), the launch.
- **It introduces Jarek Sloane** (People), escape-friendly: caught and handed in, he walks out of Hob's lockup later
  (news); escaped, he's seen spending in Blackwater. A later story can bring him back.
- **Stakes:** every credit aboard and the launch. Caught: all of it back, plus a bounty. Escaped: both gone for good.

## Triggers

- **The ship has a shuttle bay** (the arc then waits in its hook phase).
- The derelict appears when the Magpie has **a Finch** (in its clamp or out flying; not lost), **more than 500
  credits**, and comes **within 30U** of the spot, (110, 55), halfway between Hob's Landing and Lastchance Outpost in the Rim. Both ports are 27U from
  it, so the call can reach a ship leaving either.
- It starts on its own (`auto_start`). The GM can start it, and jump to any state, from **Missions…**.

## Phases

```
hook ─► derelict ─► passage ─► chase ─► bounty ─► done (caught)
                                  └─────────────► done (escaped | destroyed)        (lost: the Magpie lost)
```

### Hook

Waiting, silently, for the conditions above. The GM state line (Missions… → Lone Survivor → Mission state) names what
it still waits for, e.g. "Waiting: 41U from the spot (within 30), 450 cr (over 500)", or "no Finch (lost: buy a new
one)".

### Derelict

- The *Meridian Lark* (a freighter, the Derelict faction, indestructible) appears at the spot, **tumbling slowly** so
  it stands out on screen and radar. Its **automated life support** hails, once: "AUTOMATED LIFE SUPPORT, FREIGHTER
  MERIDIAN LARK. LAST RECORDED POSITION: SECTOR <its sector>. HULL BREACH. MAIN POWER OFFLINE. ONE OCCUPANT, COMPARTMENT AFT-3. OXYGEN AT ELEVEN PERCENT. EXTERNAL
  DOCKING COLLAR OPERABLE. REQUESTING ASSISTANCE." The log names its sector. Objective **"Board the derelict"**.
- **Science's scan:** "ONE LIFE SIGN, faint, in a sealed compartment aft." **Fully scanned, the clue:** the breaches
  blew outward, from charges set inside; the cargo bay is stripped; no bodies, no lifeboat missing. "Somebody scuttled
  her, and somebody stayed behind."
- **Dock** with it: "Docking collar sealed. Cutting through to compartment aft-3..." and **10 seconds** later Jarek is
  aboard (his People entry is added). He tells the raider story and offers **1,000 credits** to get him home to Tamsin
  Hollow.

### Passage

- His fare is on the job list: a passenger job to Tamsin Hollow, 1,000 cr (a story job: it never counts against the
  crew's two jobs, and is never paid). Science DB: **Mission Briefings > The survivor's passage**. Objective **"Jarek to
  Tamsin"**.
- **If the crew scanned the clue**, a pop-up on Science now: "Science's scans of that derelict show the breaches blew
  outward: charges, set inside. And no bodies aboard."
- **The strike** comes when the Magpie is **within 40U of Tamsin Hollow** with the **Finch in its clamp**: he needs it
  docked to take it. If the Finch is out flying, he waits, and asks once in the log: "Nearly home. Better bring your
  little boat in before we make port, Captain. Tamsin traffic control fines loose craft..." The strike comes the moment
  it docks (still within 40U). The state line says "62U from Tamsin (strikes within 40)", then "Within range: waiting
  for the Finch to dock". No Finch at all (lost on the way): "no Finch to steal"; use **Strike now**.

### Chase

- **Every system knocked out:** warp (and a jump drive) and maneuvering to **−50% health**, the rest (impulse, beams,
  missiles, reactor, shields) to **0%**. The Magpie is dead in space until the repair drones bring them back at the
  usual pace; Engineering chooses what to fix first. More drones, faster recovery. The server's speakers play
  **`power_failure`**: a catastrophic crunch, arcing, and the whole ship winding down to silence (5.6 s).
- **Every credit gone** (the Credits line on Relay and Operations drops to 0) and the fare cancelled.
- **The Finch launches** (the real one is gone from the clamp) and Jarek hails, every hail beginning with his name so
  it's plain who is in the Finch: "Jarek Sloane: "Thanks for the lift, Magpie. And the
  boat. And the credit tokens: 2,400, I counted. Don't take it hard. I left you your lives." "Go on, shoot. It's your
  boat." A pop-up on Engineering: "Engineering's board shows something in the core, a virus, in every system. And the
  Finch is launching. Nobody's aboard it." (If the crew's comms are busy, his hails retry every second for 10 s, then go
  to the ship's log.)
- **Telling the crew not to destroy it:** a pop-up on Science, Relay and Weapons ("Science sensors show our Finch out
  there. With its impulse hacked or under 10%, it's dead in space and can be docked with; destroyed, it's gone."), the
  objective **"Disable the Finch"**, and its scan ("knock out its impulse drive... then dock with it").
- **The stolen Finch** is an AI-flown copy (the same tug model and name), flying for **Halcyon Rest** at **warp 1**
  like the real Finch (30U a minute, under three minutes from the strike at full warp; impulse 120 when it can't
  warp). The Magpie catches it at warp 2 or more once Engineering has the warp drive back, then drops out of warp to
  fire (beams don't fire at warp); missiles work too. Its one laser works. No Shroud Raider patrols in the Halcyon Rest
  and Shroud zones during the chase.
- **Who can shoot it:** within **6U of the Magpie** it is **Fugitive** (an enemy: her beams fire on it, and no standing
  is lost); farther out it is a neutral **Runaway**, so the Drift's other Independent ships (port guards, traffic)
  leave it alone. Relay can hack it either way. A faction hostile to the crew would be hostile to every Independent
  ship, and the engine's beams fire only at enemies: hence the switch.
- **Disabled** (impulse 90% hacked by Relay, or under 10% health): it goes dead in space ("All right, all right. You
  win."). Objective **"Dock with the Finch"**. **Docked:** the credits back, the launch rebuilt in the clamp (with the
  copy's damage), Jarek in the brig. His face matches a warrant at Hob's Landing: **1,500 cr, alive**. Go to Bounty.
- **Destroyed:** Jarek dies with it. **Credit tokens** in the wreck, worth **a third of what he took**; fly into them.
  The launch is lost (a hangar yard sells a new one, 800 cr). Outcome `destroyed`.
- **Escaped** (within 5U of Halcyon Rest): he sells the Finch and is gone with every credit. The launch is **lost for
  good** (buy a new one); the credits are gone. Outcome `escaped`.

### Bounty

Objective **"Jarek to Hob's"**. Docked at **Hob's Landing**, **"[SPECIAL] Hand over Jarek Sloane"**: the marshals take
him ("He winks at you on his way out"), **1,500 cr**. Outcome `caught`. A session can end here: the next one still has
him in the brig.

## GM console

**Missions… → Lone Survivor**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Hook` | Waiting for the ship near the spot |
| `→ Derelict` | The derelict at the spot, calling |
| `→ Passage` | Jarek aboard, his fare on the job list |
| `→ Chase` | The strike: systems at 5%, credits taken, the Finch taken (if aboard) and the copy flying |
| `→ Bounty` | Jarek in the brig |
| `→ Done: Caught` / `Escaped` / `Destroyed` / `Lost` | End states (no payment) |

Helpers, shown only in their phases:
- **Ship → Derelict** (hook, derelict), **Ship → Tamsin** (passage), **Ship → Finch** (chase), **Ship → Hob's**
  (bounty).
- **Board now** (derelict): Jarek aboard without waiting the 10 s.
- **Strike now** (passage): he strikes wherever the ship is.
- **Disable Finch** (chase): as if its impulse were knocked out.
- **Jarek faster / slower** (chase): ±20 to his impulse (default 120) and ±100 to his warp (default 500, 30U a
  minute); the GM screen says the new numbers.

State lines: "Waiting: 41U from the spot (within 30), 450 cr (over 500)" (hook: only what is still missing),
"Boarding 30s" (derelict), "62U from Tamsin (strikes within 40)" or "Within range: waiting for the Finch to dock"
(passage), "Finch 48U from Halcyon, at warp, hostile" (chase; ", disabled" once it is).

A jump resets the arc and **undoes a theft** (the credits back, the launch slot freed). A session that ends mid-chase
does the same: the next session waits for the derelict again.

## Exports

| Flag | Values |
|---|---|
| `survivor_arc_done` | `"caught"` / `"escaped"` / `"destroyed"` / `"lost"` (Rigged follows caught or escaped, once its news is heard: [GM_RIGGED_MISSION.md](GM_RIGGED_MISSION.md)) |

Science DB: People → **Jarek Sloane**; Mission Briefings → **The survivor's passage**.

News (`missions/_aftermath.lua`, category `SURVIVOR_DONE`, told once): caught, "Jarek Sloane walked out of Hob's
Landing's lockup last night. The marshals say the door was locked..."; escaped, "A charming fellow was buying rounds in
Blackwater all last week, paying in good credit tokens. Flies a little tug, new paint, new name."

Achievement (hidden): **Con the Con Man** (caught).

## Design notes

### State (`st.*`)

`derelict`, `dock_t`, `clue`, `fare`, `finch` (the copy), `stolen`, `took_finch`,
`disabled`, `tokens`.

### Saved flags

`survivor_aboard`, `survivor_stolen` (the credits he took, until they come back or are gone for good), `survivor_caught`,
`survivor_rewarded`, `survivor_arc_done`, `survivor_met_sloane`.

### The launch

The real Finch is a player ship, which EmptyEpsilon's AI can't fly, so the strike removes it from the clamp
(`RT.SHUTTLE.take`: no "lost" notice, its slot marked lost) and an AI copy flies off. Recovered,
`RT.SHUTTLE.recover` frees the slot and a Finch is built back in the clamp carrying the copy's damage. Escaped or
destroyed, the slot stays lost until a hangar yard's replacement (800 cr).

### Tuning (top of `survivor.lua`)

`SPOT` (110, 55), `HOOK_U` 30, `MIN_CREDITS` 500, `BOARD_SECS` 10, `SPIN` 4°/s, `FARE` 1,000,
`STRIKE_U` 40, `HEALTH_LEFT` 0, `HEALTH_AFTER` (warp, jumpdrive, maneuver −0.5), `HAIL_TRIES` 10, `JAREK_SPEED` 120, `JAREK_WARP` 500, `SPEED_STEP` 20, `WARP_STEP` 100, `HOSTILE_U` 6, `ESCAPE_U` 5, `HACKED_AT` 0.90, `HEALTH_AT` 0.10,
`TOKENS_SHARE` 1/3, `BOUNTY` 1,500, `ZONES`.

### Open for playtest

- The chase's pace: do the repair drones bring the warp drive back in time to catch a Finch at warp 1 before Halcyon
  Rest? (GM: Jarek faster / slower.) Does Relay find the hack, and is "disable, don't destroy" clear?
- A Magpie still badly damaged may not undock by command (seen in the test); in play the repairs should come first.

### History

- 2026-12-22: built (the user's design: a derelict with one life sign; the survivor a male con man who cripples the
  ship, takes the credit tokens and steals the Finch; repairs by the normal drones; the hail from the Finch; a fixed
  spot; a fare to Tamsin Hollow and the strike 40U out; escape-friendly; the Finch sold if he gets away; a third in
  tokens if it's destroyed).
- 2026-12-22 (playtest): the derelict hailed twice, a MAYDAY and then its life support 20 s later. Now one hail, the
  automated life support's, as soon as it appears (the user: "The more automated of the two is better"). It gives its
  last recorded position as a sector. Boarding takes 10 s docked, not 45 (too long a wait for Jarek's story).
- 2026-12-22 (playtest, "generally played well"): Jarek's hails from the Finch opened a blank window. The copy is
  built from the stock player fighter template and carried a player's comms transmitter, so answering opened a
  player-to-player chat; the copy now has none, and the test answers both hails and reads them. The ship healed too
  quickly from 5%: now warp and maneuvering to −50%, the rest to 0%.
- 2026-12-23 (playtest): the derelict never appeared (the GM jumped the arc to the derelict by hand), and later the
  strike never came near Tamsin; the GM screen's criteria said everything was met. Both waited, silently, for the Finch
  to be in its clamp; most likely it was out flying with its own crew both times. Now the derelict needs only a Finch
  (aboard or out), the GM state line names what each phase still waits for, and near Tamsin with the Finch out Jarek
  asks for it to come in; the strike comes when it docks.
- 2026-12-23 (the same playtest, follow-up): the GM believes the Finch was docked both times, and the tests could not
  reproduce a stall in any condition tried (moving, warp, a pilot's re-dock, the arc jumped back from finished, the heavy
  frame, jobs running; the installed scripts matched). So the arc now writes what it waits for to the server's log:
  see "Server log" below.
- 2026-12-23, the user: Jarek's hails from the Finch begin "Jarek Sloane:" (it comes from "Finch", so name the thief),
  and the strike plays a new `power_failure` sound (shared with Thin Air's breakdown).
- 2026-12-23 (playtest): the Finch was easily caught at impulse, and other Independent ships fired on it. Now it flees
  at warp 1, and is hostile (Fugitive) only within 6U of the Magpie, a neutral Runaway elsewhere.

### Server log

While the hook or the passage waits, the server's log (`~/.emptyepsilon/EmptyEpsilon.log` on the server machine) gets a
line once a minute, and at once when a strike attempt fails:

```
[SURVIVOR] waiting (hook: 400 cr (over 500)): ship=Magpie credits=400 spot=20.0U tamsin=168.2U Finch aboard=true dock_state=docked docked_to_ship=true
[SURVIVOR] hook met, the derelict appears: ...
[SURVIVOR] the strike: ship=Magpie credits=2400 spot=110.3U tamsin=38.0U Finch aboard=true dock_state=docked docked_to_ship=true
```

EmptyEpsilon overwrites that log every time it starts: copy it before restarting the server after a session where the
arc stalls.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/survivor` (`tests/arcs/survivor.lua`) covers the gate, the hook's conditions
(money, distance), the derelict (the spot, spinning, the distress call, the life-support hail, the clue), boarding,
the fare on the job list, the strike (systems, credits, the launch taken, the copy, the hail, the objective, the
patrols), disabling by hack and docking (the credits back, the launch rebuilt), the bounty and its news, the
achievement, the Finch destroyed (a third in tokens, the launch lost), the escape, a session ending mid-chase (the
theft undone), the Magpie lost, every GM state and "Disable". Not covered: flying the chase by hand, the repair pace.
