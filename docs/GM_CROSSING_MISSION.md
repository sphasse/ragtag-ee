# The Crossing — GM guide

Module: `ee/ragtag/missions/crossing.lua` (id `crossing`). Test: `tests/arcs/crossing.lua`.

## Premise

Dr. Ilse Marrow has kept tallies of the leviathan crossings from Halcyon Rest for twenty-two years, and nobody has
ever recorded one properly. The crossings keep no pattern she can find, but the Shroud's tones changed last night and
she is sure a pod is coming out. She has the instruments
and no ship. She charters the crew to fly them out to the pod: two scans, two songs, and nobody frightens the animals.
With the readings in hand, a whaler arrives for a calf.

Where it sits in the campaign:

- **A short side job that shows off the space whales** (Kuri148's, `world/whales.lua`). Calm for most of its length:
  a pod of six crossing the Drift, songs on the speakers, Science scanning. Then one short fight.
- **It introduces Dr. Ilse Marrow** (People) and the **whalers**, the "quiet trade in leviathan oil and bone" of
  Science's Fauna entry. A full whale-hunt arc would follow it (`scenarios/sandbox/plan.md`, "Idea: a whale hunt").
- **Concord +15** for reporting the whaler.
- **Needs the Release 9 client zip** on the bridge PCs. Without it the whales are radar blips with nothing on the main
  screen, and with songs set to clients nothing plays.

## Triggers

- **2 board jobs done** by the campaign ship (its record's `jobs_done`). No other gate, so it can come early.
- It starts on its own (`auto_start`), in the hook phase. The GM can start it any time from **Missions…**.

## Phases

```
hook ─► intercept ─► survey ─► whaler ─► home ─► done (recorded | missed)
```

### Hook

**Seed rumor** at Independent ports (priority 2): "There's a naturalist at Halcyon Rest who's been counting leviathan
crossings for twenty years. She says the Shroud's tones have changed and a pod's coming out, and she's looking for a
ship to take her out to it." Hearing it sets the objective **"Halcyon Rest"**.

Docked at **Halcyon Rest**, **"[SPECIAL] The naturalist"** meets Dr. Marrow (her People entry is added): twenty-two
years of tallies with no pattern in them, but the Shroud's tones changed last night and a pod is coming out, **400 credits, and 200 more if you don't frighten them and none come to harm**.

- **What do you need from us?**: two scans (an adult and a calf, by Science), two songs (they carry about 10U), and
  no closer than a unit and a half: "Spook one and its readings are useless."
- **We'll fly you out.** goes to Intercept. **Not right now.** leaves the offer open ("They won't wait long. They
  never do.").

### Intercept

Objective **"Meet the crossing"**; Science DB gets **Mission Briefings > The leviathan crossing**.

- **The pod**: 4 adults and 2 calves (calves beside the adults), a migration (`WHALES.migrate`) that comes out of the
  nebula patch east of Halcyon Rest (60, -30) and swims west at **0.1U/s**. It passes the meeting point (35, -20),
  clear of the Shroud's nebulae and about 8U west of Halcyon, about 4½ minutes after the crew accepts. It goes on
  through Vesper Drift, passing about 6U from Port Vesper, and is gone at (-40, 10), near Calder's Reach, about 13
  minutes after the meeting point.
- **No Shroud Raider patrols** in the Halcyon Rest and Shroud zones while the pod is out (`PROX.suspendZone`), from
  here to the end of the whaler phase.
- The log names the meeting point's sector. Within **10U** of any whale of the pod: Survey.

### Survey

Marrow: "There they are. Oh, look at them... Science: an adult and a calf, please. Stay within 10U for the songs, and
keep a unit and a half off them." Objective **"Scans 0/2 songs 0/2"**, counting up.

- **Scans**: Science fully scans an adult and a calf (each whale scans quickly). A pop-up on Science:
  "Adult scanned: the readings went to Dr. Marrow's instruments." Each song counted pops up there too ("Science
  sensors recorded a whale song (1 of 2).").
- **Songs**: whales sing while a ship is within 10U, one about every 10 seconds at most across the pod. Two songs of
  this pod count. They count even with **Songs: off** in the whale menu (the readings don't need the speakers).
- **Too close**: a whale that the Magpie startles (within 1.5U) spoils the bonus. Marrow: "Too close! You've spooked
  one, look at it go. Give them room, please..." Shown as ", spooked" on the GM state line.
- All of it done: Whaler.

### Whaler

Marrow: "That's everything. Everything! Bring it home and-- wait. What is that?"

- **The Bone Harvest**, a Shroud Raiders Adder MK5, appears **10U** from a calf on the far side from the crew and attacks it
  (the next calf, then the adults, if its quarry dies or leaves). It hails: "Freighter. Those animals are spoken for.
  Oil, bone, the lot. Stand off and you can watch, or don't, and we'll render you down with them." Objective **"Stop
  the whaler"**.
- **It's faster and tougher than a stock Adder**: speed 300, faster than a fleeing calf (250), 150 hull and 60/60
  shields (a stock Adder: 80, 50 hull, 30 shields), with the stock guns.
- **The crew can draw it off**: if the Magpie comes within **5U**, or hits it (hull or shields), it turns on the crew
  ("You want to play, freighter? Fine. The fish can wait."). Once the Magpie is **12U** away it goes back to the
  whales. The GM state line says which it's on.
- **Destroyed**, or **driven off**: at **30% hull** it runs ("Not worth it. Not for six fish. You'll keep,
  freighter.") and is gone a minute later. Either way: Home. A whale killed by it costs the bonus.

### Home

Marrow: "The whaler's gone for good / running. Bring the readings home to Halcyon Rest." Patrols are back. Objective
**"Readings to Halcyon"**.

Docked at Halcyon Rest, **"[SPECIAL] Dr. Marrow: the readings"**:
- **Clean** (no whale startled, none lost): "All of it. Adult, calf, two songs, and not one of them spooked." **600
  cr** (400 + 200).
- **A whale lost**: "We lost one... It's still the first recording anyone has made of a crossing." **400 cr**.
- **One startled**: "Most of it. The one you spooked will have to wait for the next crossing." **400 cr**.
- **Concord +15** for the whaler (reported), every time. Outcome `recorded`; **Records > The Halcyon Crossing**. The
  pod swims on to its far end.

### Missed

The pod reaches its far end before the survey is done, or the Magpie is lost during the job: outcome `missed`,
nothing paid.

## GM console

**Missions… → The Crossing**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Hook` | The seed rumor again; not accepted |
| `→ Intercept` | Accepted; a fresh pod sets out from the nebula |
| `→ Survey` | A pod already at the meeting point |
| `→ Whaler` | The survey done; the whaler arrives |
| `→ Home` | The whaler destroyed; the pod gone |
| `→ Done: Recorded` / `→ Done: Missed` | End states (no payment) |

Helpers, shown only in their phases:
- **Ship → Halcyon** (hook, home): the Magpie 5U from Halcyon Rest.
- **Ship → Pod** (intercept, survey, whaler): the Magpie 5U from a whale of the pod. That can be within the 1.5U that
  startles one: fine for testing, but it spoils the bonus.
- **Survey done** (survey): counts both scans and both songs (if Science can't scan, or time is short).
- **Whaler flees** (whaler): the whaler runs, as if beaten to 30%.

The state line reads "Pod 12U off" (intercept), "Scans 1/2, songs 0/2" (survey, with ", spooked"), "Whaler 80% hull".

A jump resets the arc: the pod, the whaler, the rumor, the objective, the patrol suspension, the `crossing_*` flags.
A session that ends after the crew accepted starts the next one at Intercept, with a fresh pod.

You can also drag the pod's whales on the map (they stay where you put them) or remove them from World Plugins →
Whales (Remove all whales: the survey then ends as missed).

## Exports

| Flag | Values |
|---|---|
| `crossing_arc_done` | `"recorded"` / `"missed"` |
| `crossing_clean` | set when the readings came home with no whale startled and none lost |

Standing: Concord +15 when recorded. Science DB: People → **Dr. Ilse Marrow**; Mission Briefings → **The leviathan
crossing**; Records → **The Halcyon Crossing**.

News (`missions/_aftermath.lua`, category `CROSSING_DONE`, told once): "That naturalist at Halcyon Rest got her
recordings. They're playing leviathan songs in the mess hall now, and the old spacers have stopped arguing about
whether they're real."

Achievement (hidden): **Whale Song** (recorded, clean).

## Design notes

### State (`st.*`)

`pod` (the migration), `whaler`, `whaler_fate` ("destroyed" | "fled"), `scanned_adult`, `scanned_calf`, `songs`,
`song_from` (where the song log stood when the survey began), `startled`, `lost`, `survey_t`.

### Saved flags

`crossing_accepted`, `crossing_clean`, `crossing_rewarded`, `crossing_arc_done`, `crossing_met_marrow` (ARC.meet).

### What it uses from the whales

`WHALES.migrate` (the pod, with its own speed and route), `WHALES.podAlive` / `WHALES.removePod`, `WHALES.heard` (every
song sung near a ship, played or not), each whale's `startled_by` / `startled_at`, and `RT.onKill` on each whale (a
whale killed). These were added to `world/whales.lua` for this arc and are covered by `tests/world/whales.lua`.

### Tuning (top of `crossing.lua`)

`PAY` 400, `BONUS` 200, `REP` 15, `BOARD_JOBS` 2, `SONGS` 2, `SURVEY_U` 10, `ADULTS` 4, `CALVES` 2, `SPEED` 100,
`FROM` (60, -30), `MEET` (35, -20), `TO` (-40, 10), `WHALER_U` 10, `FLEE_AT` 0.3, `WHALER_CS` "Bone Harvest", `ZONES`,
`WHALER` (speed 300, turn 30, accel 60, hull 150, shields 60), `AGGRO_U` 5, `DISENGAGE_U` 12.

### Open for playtest

- Is the calm stretch long enough to enjoy and short enough not to drag? (Pod 0.1U/s; the meeting about 4½ minutes
  after accepting.)
- Does Science find the scans easily, and do two songs come quickly enough?
- The tougher, faster whaler (after the first playtest): does it now threaten the calves, and does drawing it off
  (5U, or a hit) read clearly to the crew? Is 150 hull with 60/60 shields right?

### History

- 2026-12-22: built for the Sunday playtest to show off the whales (the user picked "The Crossing"; the whaler comes
  only after the survey goals are done).
- 2026-12-22 playtest: the whaler couldn't catch the whales (a stock Adder flies 80) and ignored the crew until badly
  hurt. Now speed 300 (faster than a fleeing calf), 150 hull and 60/60 shields, and it turns on the crew within 5U or
  when hit, back to the whales past 12U, so the crew can draw it off.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/crossing` (`tests/arcs/crossing.lua`) covers the gate, the seed rumor, the
offer's pages and her profile, the pod (six, two calves, from the nebula, its pace), the patrol suspension, meeting it,
the scans and two songs (heard, while the ship keeps pace), the whaler (its name, faction, a calf as its quarry, 10U
out) run off at 30%, the readings (600 cr, Concord +15, the Records entry, the achievement, the news), a whale
startled (no bonus), a calf killed and the whaler destroyed (no bonus), the pod gone first and the Magpie lost
(missed), every GM state (with next-session routing) and "Disable". Not covered: flying and scanning by hand, how it
looks and sounds.
