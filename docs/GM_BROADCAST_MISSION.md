# The Broadcast — GM guide

The finale's first part, before [Road to Ostia](GM_OSTIA_MISSION.md), in The Drift (sandbox campaign, scenario 80). **Spoilers**: keep this away from
players. Module: `ee/ragtag/missions/broadcast.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

The Hollow are awake and the crew has the proof: its own logs of the Pale Sun waking, and maybe the Ledger's
accounts and the Ashgrave archive too. Rezkov calls them in. Waiting at his station is a Concord officer:
Commander Kael, or, if the Meridian was destroyed, her deputy, Lieutenant Commander Haddad, with Kael's
files. Kael knows how to put it all on every Concord channel at once: through three broadcast relays, one
in each Concord region, guarded and armed. The crew sneaks in, hacks each relay, uploads the broadcast, and
the third one starts it.

Where it sits in the campaign:

- **It is where the evidence threads meet.** The Ledger's accounts (`ledger_evidence`), the Boneyard's
  archive (`boneyard_hack_done`) and the Maw's waking all go out together. How many of the three it carries
  (`broadcast_strength`, 1-3) decides how much of the Concord goes over to Kael in the final mission.
- **It names Kael's side: the Concord Republic.** A new faction, friendly to the crew and Independents, an
  enemy of the Concord. From here on Kael's side is "the Republic"; the rest of the Concord becomes "the
  Imperials" in the final mission.
- **It introduces Haddad** (only when Kael is dead): Kael's deputy and the keeper of her files, a People entry
  when the crew meets her.
- **It sets up the final mission** (Road to Ostia: [GM_OSTIA_MISSION.md](GM_OSTIA_MISSION.md)): Rezkov's
  station moves to a forward base near Port Vesper, with Kael's ship and a Republic escort. Reporting there is
  the final mission's hook.

## Triggers

- **The Maw done and celebrated** (`maw_celebrated`: the party at Hob's Landing after the wake).
- It starts on its own (`auto_start`), in the hook. Nothing is seeded while it waits.

## Phases

```
hook ─► meet ─► relays ─► done (aired)
```

### Hook

Once the Magpie is undocked and **10U from Hob's Landing**, Thresh hails on Dustmote's channel (retried until
comms are free):

> "Well, friends, interesting things do seem to happen when you are around. Big things are happening fast
> now, and the boss wants a word. You know where. Save all of your ship logs from the Pale Sun waking. You
> might find that a Concord transponder changer will come in handy."

### Meet

**Rezkov's station** is back in its nebula (~115, -72; where the Rezkov and Ledger arcs had it; the Ledger
removed it when it ended). Beside it: **CWS Meridian** (Kael) or **CWS Quiet Hours** (Haddad's courier),
both **Concord Republic** now. Objective **"Meet Rezkov"**.

Docked, hail the station. The meeting comes a page at a time, one speaker a page, each short enough for the
comms window without scrolling (`M.PAGE_MAX`, 520 characters; the arc test checks every variant):

| Page | Who | What | Reply |
|---|---|---|---|
| 1 | Rezkov | The welcome, and who his guest is | **"Go on."** (Kael) or **"Lieutenant Commander?"** (Haddad) |
| (Haddad only) | Haddad | "I kept Commander Kael's files..." | **"Go on."** |
| 2 | Rezkov | The evidence, and how far it will go | **"What do you need from us?"** |
| 3 | Rezkov | His remark on the Rezkov arc's ending (if any), then: she is here as an ally | **"How?"** |
| 4 | Kael / Haddad | The three relays: where they are, how they are guarded | **"And then?"** |
| 5 | Kael / Haddad | Load each relay; the third sends it out; "Marshal Vane will call it treason, and he holds Ostia and what remains of the fleet. The broadcast will cause him problems." | **"Go on."** |
| 6 | Rezkov | "And that is where you come in..." | **"We're in."** → the relays |

Page 1:

> "Welcome, my talented friends. You are probably surprised to see a Concord officer as my guest here. Let me
> explain. This is Commander Kael. She has a close view of the corrupt Concord leadership. With all the lost
> Concord ships creating economic and political pressure, things are at a critical inflection point."

Page 2, the evidence, a piece at a time, each with a line for having it or not:

| Piece | Have it | Don't |
|---|---|---|
| The Ledger (`ledger_evidence`) | "I've been holding the irregular accounting information you brought me for a time like this," | "We lost the Ledger's accounts, but Kael has enough of her own to show the money moved," |
| The Ashgrave archive (`boneyard_hack_done`) | "and the Ashgrave archive shows what the money was for," | "though without the Ashgrave archive they'll call it bookkeeping," |
| The Pale Sun (always) | "and when we combine that with irrefutable evidence of the atrocities the Concord leadership perpetrated and hid at the Pale Sun, your own logs of the waking, it might be enough of a push to tip things in a much better direction." | |

With the Maw's **Mercy** ending: "Not all of them woke. The leadership will say that was you. We'll say who
put them there." Then by strength: **3** "It will be enough." / **2** "It may be enough." / **1** "It's what
we have."

Page 3 opens with a line on how the Rezkov arc ended: **sided with the Concord** (`concord_won`): "Yes, I know whose side
you took at Dustmote. So does she. It turns out the three of us wanted the same thing." **The Meridian
destroyed**: "I'm sorry about the Meridian. We all are. Her deputy came to me." **Declined** Thresh: "You
turned Thresh down once. I'm glad you didn't twice." Otherwise nothing.

With Kael dead, "This is Lieutenant Commander Haddad. She served with Commander Kael, and she has Kael's
files.", and a reply **"Lieutenant Commander?"**: "Lieutenant Commander Haddad. I kept Commander Kael's files.
She told me that if anything happened to her I would know who to give them to. I didn't expect it to be you."

Then Kael's plan over pages 4 and 5 (three relays, guarded, lasers harder than a hacking job's; Vane), and
Rezkov on page 6: "And that is where you come in. We need you to sneak through Concord lines, hack each of those
relays, and initiate the broadcast. Your database has been updated with where they are." **"We're in."** → the
relays.

The People entry for Kael (or Haddad) appears here.

### Relays

Science DB: **Mission Briefings > Rezkov: the Broadcast** (the relays' grids, the defences, the transponder
tip, the forward base). Objective **"Broadcast relays 0/3"**.

| Relay | Where | Guard |
|---|---|---|
| Broadcast Relay Arbiter | (-40, -70), the Arbiter Line, between Waypoint Galen and the Boneyard | CPV Watchful, CPV Steadfast (Phobos T3) |
| Broadcast Relay Marches | (-180, 55), the far west of the Escrow Marches | CNS Bulwark (Atlantis X23) |
| Broadcast Relay Core | (-175, -120), the Concord Core, behind Lumen | CNS Sovereign (Atlantis X23), CPV Diligent (Phobos T3) |

- Each relay is a spinning **Defense platform** (can't be destroyed) with six 30° laser arcs at 5U and gaps
  between, **20 damage a hit** (a hacking job's relay does 10). Relays and guards are **Concord Hostile**:
  they fight the crew whatever its Concord standing. The guards hold their post round the relay.
- **Hack** any of the relay's systems to **75%** (Relay). "[The Broadcast] Broadcast Relay ... breached." Then
  **hail it** (no docking): **"Disable defense lasers"** and **"Upload the broadcast and wait for broadcast
  initiation"**. The **third** relay uploaded offers **"Upload the broadcast and initiate the broadcast"**
  instead. Any order.
- **Patrols** spawn at their normal rate the whole time, but **none within 20U of a relay not yet uploaded**.
- **The fake transponder code**: one, bought at the Hob Works, as ever; firing on the Concord ends it.
- Nothing fails here: the Magpie lost, the arc waits where it was.

### Done

The broadcast is on every Concord channel. **Rezkov's station moves to the forward base** (6, -8: about 10U
from Port Vesper), with Kael's ship and a Republic escort, **CWS Resolve** (Phobos T3). Objective **"Report
to Rezkov"**. The final mission, **Road to Ostia** ([GM_OSTIA_MISSION.md](GM_OSTIA_MISSION.md)), starts at once
and takes over the station's comms: docked there, Kael briefs the road to Ostia (and accepting clears this
objective). Without it (disabled), the station answers: "It's on every channel in the Concord. Now we see who
listens. Kael needs a little time to count her friends. When she has, you'll be the first to know." The relays
and guards leave the board after 2 minutes.

## GM console

**Missions… → The Broadcast**:

| Button | Effect |
|---|---|
| `→ Hook` | Waiting for the Magpie 10U from Hob's (Thresh hails at once if it is already further) |
| `→ Meet` | Rezkov's station and Kael's ship in the nebula |
| `→ Relays` | The job taken: the relays, their guards, the briefing |
| `→ Done: Aired` | The broadcast started (strength from the flags), the forward base near Vesper |
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |

Helpers, shown only in their phase:
- **Ship → Rezkov's** (meet).
- **Ship → Arbiter**, **Ship → Marches**, **Ship → Core** (relays): 5U from that relay.
- **Hack Arbiter**, **Hack Marches**, **Hack Core** (relays): as if Relay had hacked it; hail it to upload.

The state line reads e.g. "Waiting: the Magpie 10U from Hob's", "Meet Rezkov (Kael aboard)", "Relays 1/3
uploaded; hacked: marches (strength 3)", "Aired (strength 3): report at the base".

A jump resets the arc and replays the earlier phases. Kael or Haddad follows `kael_alive` at the moment of
the jump.

## Exports

| Flag | Values |
|---|---|
| `broadcast_arc_done` | `"aired"` (read by the final mission, when built) |
| `broadcast_strength` | 1-3: the Pale Sun testimony, + the Ledger's accounts, + the Ashgrave archive |
| `broadcast_reported` | reported at the forward base (the final mission's hook) |

No pay (the crew is doing this for the Drift; see open questions).

Science DB: People: **Kael** (or **Lt. Commander Noor Haddad**, with her portrait); Mission
Briefings: **Rezkov: the Broadcast**.

News (`missions/_aftermath.lua`, `BROADCAST_DONE`, told once), by strength: **3** whole crews walking off
their ships in the Core; **2** half the Concord believes it; **1** the Concord calls it a hoax.

Achievement (hidden): **On Every Channel**.

## Design notes

### State (`st.*`)

`station`, `nebulas`, `kael_ship`, `escort` (the forward base's), `relays` / `guards` (by key: arbiter,
marches, core), `hacked` (latched this session: EE's hack decays), `lasers_off`, `next_call`, `force_hack`
(the GM's hack helpers).

### Saved flags

`broadcast_called`, `broadcast_accepted`, `broadcast_up_<key>`, `broadcast_strength`, `broadcast_reported`,
`broadcast_met_kael` / `broadcast_met_haddad`, `broadcast_arc_done`. Reads: `maw_celebrated`, `maw_arc_done`,
`kael_alive` (unset counts as alive: a crew that declined Rezkov never met her), `rezkov_arc_done`,
`rezkov_declined`, `ledger_evidence`, `boneyard_hack_done`.

A new session resumes by the flags: in the relays, uploaded relays come back with lasers off and no guards;
the others with their guards on post again (a hack in progress is lost).

### The station's lifecycle

The Rezkov arc and the Ledger each spawn and remove their own "Rezkov's station" at ~(115, -72); this arc
spawns its own at the meeting and moves it (the same entities) to the forward base at the broadcast. In a
later session the arc is settled and nothing respawns the base: the final mission will own it.

### Engine notes

- No-spawn zones round the relays: `PROX.noSpawnZone(id, x, y, r)` / `PROX.clearNoSpawn(id)` (added for this
  arc; kept apart from the station exclusions, which the plugin rebuilds at init).
- The Concord Republic faction is registered in `missions/_factions.lua` (`VERSE.addFaction`; made by
  `VERSE.setupFactions`).
- Lasers off: `setBeamWeapon(i, 0, 0, 0, 0, 0)` on all six.

### Tuning (top of `broadcast.lua`)

`CALL_U` 10, `HACK_AT` 0.75, `BEAM_DAMAGE` 20, `NO_SPAWN_U` 20, `BASE_AT` (6, -8), `RELAYS` (positions and
guards).

### Open for playtest

- The guards: two Phobos / one Atlantis / an Atlantis and a Phobos. Too much, too little?
- 20 damage lasers with the guards about: does Relay get the hack in?
- The flights between relays are long (the Core relay is ~250U from Rezkov's station). Too long?
- Pay: none now. Rezkov could pay expenses; the user to decide.

### History

- 2026-12-03: designed with the user (Thresh's hail, Rezkov's speech, three relays one per Concord region,
  guards that differ, lasers at 2x, no patrols near the relays, one transponder code in all, the forward
  base near Vesper, the Concord Republic) and built.
- 2026-12-09 (the user): the meeting's pages scrolled (one held Rezkov's welcome and all the evidence, another
  Rezkov, Kael's whole plan and Rezkov again). Split into six pages of one speaker each, at most 520 characters
  (`M.PAGE_MAX`, checked by the test); Rezkov's remark on the crew's past moved to the head of page 3. Vane "holds
  Ostia and what remains of the fleet. The broadcast will cause him problems." (was "...and the fleet. Let him.").

### Testing

`tools/game_tests.py --ee <EE dir> arcs/broadcast` (`tests/arcs/broadcast.lua`) covers the gate, Thresh's hail
10U out, the station and Kael's ship (Republic: friendly to the crew, enemy of the guards), every variant of
Rezkov's speech, Haddad's meeting and People entry, the briefing, the relays (where, in their regions, clear
of stations, named, hostile, lasers at 20, guards), the no-spawn zones, hacking by hand and by the helper,
lasers off, upload and wait, a new session mid-run, the third initiating, the strength, the forward base,
reporting, the news and the achievement, every GM state and Disable. Not covered: Relay's real hacking
screen, a real fight, patrols actually spawning or not near a relay in play (the proximity test covers a
no-spawn zone).
