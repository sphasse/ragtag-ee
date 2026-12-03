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
  hacking or careful targeting of the engines, not the hull. Running is not an answer either way: the
  cutter carries a jammer.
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
- A **Concord jammer rides with the cutter**, 5U round it, with nothing to see or shoot (as the
  Collection's): a crew that closes in can't warp away.
- **Within 6U the cutter turns to fight** ("This is a Concord customs action. Stand off, or you will be
  seized with her."); **past 12U it tows on** for Arbiter.
- The Grey Heron can't be destroyed (her crew is on the cutter).
- The Arbiter Line's patrols are held off (the chase runs into its edge).

The end:
- **The cutter's impulse engines down** (Relay hacks them to 90%, or they are shot under 15%): it
  surrenders ("Engines down. All right: the tow's released, and her crew goes back aboard. You'll answer for
  this."), stops, and turns Concord (nobody's enemy). The tow is let go and **the Grey Heron heads home to
  Halcyon**; the escort stands down and leaves. Halcyon: "...You didn't blow them up with the cutter, and
  that's the part everyone here will remember. 2,500 credits... Her name stays off our wall." **2,500 cr,
  Independent +150**. Outcome `freed`.
- **The cutter destroyed:** "The cutter is gone, and the Grey Heron's crew with it." Outcome `killed`.
- **The cutter within 6U of Arbiter:** "The cutter reached Arbiter. The Grey Heron and her crew are in
  Concord custody." Outcome `seized`.
- **The Magpie lost:** outcome `lost`.

### Done

The jammer goes, the Arbiter Line's patrols resume, and the cutter, escort and Heron are removed 2 minutes
later. The news follows (Exports).

## GM console

**Missions… → Repo**:

| Button | Effect |
|---|---|
| `→ Inactive` | Back to waiting (engine button) |
| `→ Hook` | The seed rumors again; not sprung |
| `→ Chase` | Sprung: the mayday, the cutter towing the Heron, its escort |
| `→ Done: Freed` / `→ Done: Killed` / `→ Done: Seized` / `→ Done: Lost` | End states (no payment) |

Helpers: **Ship → Halcyon** (hook), **Ship → Cutter** (chase), **Disable cutter** (chase: as if its engines
were down).

The state line reads e.g. "Cutter towing, 41U from Arbiter" or "Cutter fighting, 38U from Arbiter".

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

`cutter`, `escort`, `freighter` (the Grey Heron), `beam` (the tow beam), `jammer`, `towing`, `engaged`,
`disabled`, `hailed`, `next_hail`, `force_disable` (the GM button).

### Saved flags

`repo_sprung`, `repo_rewarded`, `repo_arc_done`.

### Engine notes

- The tow: the Heron's `orbit` component on the cutter (as `TOW` does) and a held `beam_effect` drawn with
  TOW's texture and colour; released by clearing both.
- The jammer: `PROX.makeJammer`, stripped to `warp_jammer` (as the Collection's), moved onto the cutter
  every tick.
- Disabled: `ARC.systemDown(cutter, "impulse", 0.90, 0.15)`, the Bounty's check on one system.

### Tuning (top of `repo.lua`)

`UPGRADES_MIN` 1,000, `START_U` 10, `TOW_SPEED` 45, `TOW_LENGTH` 1.5, `JAM_U` 5, `ENGAGE_U` 6,
`DISENGAGE_U` 12, `ARRIVE_U` 6, `HACKED_AT` 0.90, `HEALTH_AT` 0.15, `PAY` 2,500, `REP` 150, `CUTTER`
Atlantis X23, `ESCORT` Phobos T3.

### Open for playtest

- Disabling an Atlantis's engines without destroying it: too fiddly? Relay's hack is the gentle way.
- Surrender ends it; boarding the cutter (dock with it, as the Bounty) was the other option.
- About 53U to Arbiter at 45: time enough?
- The Grey Heron's captain could be a People entry later.

### History

- 2026-12-03: designed and built as "Customs Cutter" (the user's pick), then named **Repo** by the user
  (id `repo`, flags `repo_*`, the Missions list's label fits). Sprung by docking at Halcyon Rest,
  a call for immediate help, as the Collection is at Calder's Reach).

### Testing

`tools/game_tests.py --ee <EE dir> arcs/repo` (`tests/arcs/repo.lua`) covers the gate, the seeds, docking
springing it, the cutter (hull, name, faction, slow, blind for Arbiter, where it starts), the escort on the
Magpie, the Heron on the tow (orbit, beam, can't be destroyed), the hidden jammer riding with the cutter, the
mayday, the briefing, the cutter turning to fight and towing on, disabling by hacking and by shooting, the
surrender (pay, standing, tow released, the Heron home, escort stands down), the cutter destroyed, the cutter
at Arbiter, the Magpie lost, the achievement and news, every GM state (with next-session routing) and
"-> Inactive". Not covered: a real fight, the tow at speed.
