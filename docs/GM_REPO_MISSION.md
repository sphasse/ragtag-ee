# Repo — GM guide

Module: `ee/ragtag/missions/repo.lua` (id `repo`). Test: `tests/arcs/repo.lua`. (Planned as "Customs
Cutter"; the user named it "Repo".)

## Premise

Concord customs have seized the **Grey Heron**, an Independent freighter out of Halcyon Rest, for an
"irregular manifest", and are towing her to Concord Station Arbiter with her crew locked aboard the cutter.
Halcyon calls for help the moment the crew docks. Catch the cutter before Arbiter and **disable it, not
destroy it**: the Heron's crew is aboard it.

Where it sits in the campaign:

- **The second one-off fight with the Concord** (scenarios/sandbox/plan.md, "The finale", one-off 2: "Customs
  Cutter", chosen and built 2026-12-03). The Collection is all-out; this is a fight with restraint: Relay
  hacking or careful targeting of the engines, not the hull. Running is not an answer: the crew has to
  board the cutter (no jammer needed, the user, 2026-12-03).
- It can come at any time after Rezkov, alongside the Collection.

## Triggers

- **Rezkov over** (`rezkov_arc_done`, or `rezkov_declined`) and **1,000 cr of upgrades** (job tier 2).
- It starts on its own (`auto_start`), in the hook phase.

## Phases

```
hook ─► chase ─► done (freed | killed | seized | lost)
```

### Hook

**Seed rumors** at Independent ports (priority 2, the seed tier):
- "Halcyon Rest has been picking up maydays off the lanes. Concord customs, they say, seizing freighters."
  Hearing this one sets the objective **"Halcyon Rest"**.
- "Concord customs have been seizing Border freighters for 'irregular manifests'. Crews and all."
- "A Concord customs cutter's been working the lane between Halcyon and Arbiter. Tows them in and nobody
  hears from them."

**Docking at Halcyon Rest springs it** (no offer to accept: it is a call for immediate help).

### Chase

- Halcyon's dockmaster hails: "You're armed, you're here, and I need you now. Concord customs just seized
  the Grey Heron ten minutes out of here: 'irregular manifest'. They're towing her to Arbiter, and they've
  got her crew locked aboard their cutter. Catch them before Arbiter and stop that cutter. Its engines, not
  its hull. Those are our people aboard. Blow it up and you kill them."
- Objective **"Stop the cutter"**; the Science DB gets **Mission Briefings > Halcyon Rest: the Grey Heron**.
- **CCS Due Diligence** (Atlantis X23, Concord Hostile) is 10U out of Halcyon on the way to Arbiter (about
  53U on), **towing the Grey Heron** 1.5U behind on a tow beam, at **45** (slower than the Magpie). It flies
  blind for Arbiter.
- Its escort, **CCS Fine Print** (Phobos T3), comes for the Magpie.
- **Within 6U the cutter turns to fight** ("This is a Concord customs action. Stand off, or you will be
  seized with her."); **past 12U it tows on** for Arbiter.
- The Grey Heron can't be destroyed (her crew is on the cutter).
- The Arbiter Line's patrols are held off (the chase runs into its edge).

The end:
- **1. The cutter's impulse engines down** (Relay hacks them to 90%, or they are shot under 15%): it
  surrenders ("Engines down. All right, all right. We're not armed now. Come aboard and take them."),
  stops, turns Concord (nobody's enemy) and can be docked with. The escort stands down and leaves.
  Objective **"Board the cutter"**. The Heron is still on its tow.
- **2. Dock with the cutter**: the Heron's crew comes aboard the Magpie ("Take them. The tow's released.
  You'll answer for this."); the tow is let go and the Heron drifts, empty, and can be docked with.
  Objective **"Dock: the Grey Heron"**. Her captain hails (from the Magpie's deck, on the Heron's channel,
  retried until comms are free): "That's our ship out there, drifting. Bring us alongside her, would you?
  Dock with the Heron and we'll take her back ourselves." From here the cutter no longer matters.
- **3. Dock with the Grey Heron**: her crew goes back aboard. Her captain: "We're home. Well, nearly...
  It's not much: 500 credits, out of our own pockets. You didn't blow us up with that cutter, and that's
  the part Halcyon will remember. Our name stays off their wall." **500 cr from her crew, Independent
  +150**. Outcome `freed`. **The Heron flies for Halcyon for 5 minutes, then is gone.**
- **The cutter destroyed before it is boarded:** "The cutter is gone, and the Grey Heron's crew with it."
  Outcome `killed`.
- **The cutter within 6U of Arbiter:** "The cutter reached Arbiter. The Grey Heron and her crew are in
  Concord custody." Outcome `seized`.
- **The Magpie lost:** outcome `lost`.

### Done

The Arbiter Line's patrols resume. The cutter and escort are removed 2 minutes later; a freed Heron after
her 5 minutes' flight home (any other with them). The news follows (Exports).

## GM console

**Missions… → Repo**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Hook` | The seed rumors again; not sprung |
| `→ Chase` | Sprung: the mayday, the cutter towing the Heron, its escort |
| `→ Done: Freed` / `→ Done: Killed` / `→ Done: Seized` / `→ Done: Lost` | End states (no payment) |

Helpers: **Ship → Halcyon** (hook), **Ship → Cutter** and **Ship → Heron** (chase), **Disable cutter**
(chase: as if its engines were down; it still has to be boarded).

The state line reads e.g. "Cutter towing, 41U from Arbiter", "Cutter fighting, 38U from Arbiter", "Cutter
surrendered: board it" or "Crew aboard: dock with the Heron".

A jump resets the arc and replays the earlier phases; reputation and credits are not applied by a jump.
After a session ends mid-chase, the next session goes back to the hook: sprung again on docking at Halcyon.

## Exports

| Flag | Values |
|---|---|
| `repo_arc_done` | `"freed"` / `"killed"` / `"seized"` / `"lost"` |

Standing: Independent +150 when freed. No Concord penalty (the cutter and escort attack the crew first).

Science DB: Mission Briefings → **"Halcyon Rest: the Grey Heron"**.

News (`missions/_aftermath.lua`, category `REPO_DONE`, each told once):
- Freed: "The Grey Heron came home to Halcyon with every one of her crew. Somebody stopped a Concord customs
  cutter dead and didn't scratch the people aboard."
- Killed: "Halcyon Rest put a new name on its wall: the Grey Heron's crew. They died aboard a Concord cutter.
  The Concord says pirates did it."
- Seized or lost: "The Grey Heron's in a Concord impound yard at Arbiter, and her crew in a Concord cell.
  Halcyon's still asking for them."

Achievement (hidden): **Repossessed** (freed).

## Design notes

### State (`st.*`)

`cutter`, `escort`, `freighter` (the Grey Heron), `beam` (the tow beam), `towing`, `engaged`, `disabled`
(surrendered), `rescued` (her crew aboard the Magpie), `returned` (back aboard the Heron), `hailed`,
`next_hail`, `force_disable` (the GM button).

### Saved flags

`repo_sprung`, `repo_rewarded`, `repo_arc_done`.

### Engine notes

- The tow: the Heron's `orbit` component on the cutter (as `TOW` does) and a held `beam_effect` drawn with
  TOW's texture and colour; released by clearing both.
- Disabled: `ARC.systemDown(cutter, "impulse", 0.90, 0.15)`, the Bounty's check on one system. Dockable
  (cutter, then the Heron): a `docking_bay` component taking frigates, as the Bounty's Long Odds.
- The Heron's flight home: `orderDock(Halcyon)`, removed by the timer `heron_home` after `HERON_SECS`.

### Tuning (top of `repo.lua`)

`UPGRADES_MIN` 1,000, `START_U` 10, `TOW_SPEED` 45, `TOW_LENGTH` 1.5, `ENGAGE_U` 6, `DISENGAGE_U` 12,
`ARRIVE_U` 6, `HACKED_AT` 0.90, `HEALTH_AT` 0.15, `PAY` 500, `HERON_SECS` 300, `REP` 150, `CUTTER`
Atlantis X23, `ESCORT` Phobos T3.

### Open for playtest

- Disabling an Atlantis's engines without destroying it: too fiddly? Relay's hack is the gentle way.
- About 53U to Arbiter at 45: time enough?
- The Grey Heron's captain could be a People entry later.

### History

- 2026-12-03: designed and built as "Customs Cutter" (the user's pick), then named **Repo** by the user
  (id `repo`, flags `repo_*`, the Missions list's label fits). Sprung by docking at Halcyon Rest,
  a call for immediate help, as the Collection is at Calder's Reach). Then, the user: no jammer (boarding
  keeps the crew from running); dock with the cutter to take the Heron's crew aboard, then with the Heron to
  return them; 500 cr from her crew directly; the Heron flies for port 5 minutes, then is gone.

### Testing

`tools/game_tests.py --ee <EE dir> arcs/repo` (`tests/arcs/repo.lua`) covers the gate, the seeds, docking
springing it, the cutter (hull, name, faction, slow, blind for Arbiter, where it starts), the escort on the
Magpie, the Heron on the tow (orbit, beam, can't be destroyed), no jammer, the mayday, the briefing, the
cutter turning to fight and towing on, disabling by hacking and by shooting, the surrender (dockable, escort
stands down, no pay yet), boarding the cutter (the crew aboard, the tow let go, the Heron dockable), docking
with the Heron (500 cr from her crew, standing, the Heron home, gone in 5 minutes), the cutter destroyed after
boarding (doesn't matter) and before (killed), the cutter at Arbiter, the Magpie lost, the achievement and news, every GM state (with next-session routing) and
"-> Inactive". Not covered: a real fight, the tow at speed.
