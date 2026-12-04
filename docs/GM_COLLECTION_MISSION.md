# The Collection — GM guide

Module: `ee/ragtag/missions/collection.lua` (id `collection`). Test: `tests/arcs/collection.lua`.

## Premise

Calder's Reach, the refinery on the dead moon Shale, has paid its taxes, every credit. A Concord
collection crew is coming to collect again, by force, and it has heard the Magpie is about: it wants the
crew too. The Concord warp-jams the whole area round the Reach, so nobody leaves. The crew fights one heavy
Concord ship and two lighter ones, alone.

Where it sits in the campaign:

- **A one-off fight with the Concord** (scenarios/sandbox/plan.md, "The finale", one-off 1: the user's
  design, 2026-12-03). Until now the crew mostly runs from the Concord, or fights beside allies. This is
  practice for the long, hard fight at the capital (6b): **running is not an answer**.
- It can come at any time after Rezkov, before or after the heist.
- It introduces **Foreman Bram Ostrander** (Science DB profile), a Border contact.

## Triggers

- **Rezkov over** (`rezkov_arc_done`, or `rezkov_declined`) and **1,000 cr of upgrades** (job tier 2).
- It starts on its own (`auto_start`), in the hook phase.

## Phases

```
hook ─► jammed ─► done (defended | fled | lost)
```

### Hook

**Seed rumors** at Independent ports (priority 2, the seed tier):
- "Calder's Reach is having some tax collector problems and could use some muscle." Hearing this one sets
  the objective **"Calder's Reach"**.
- "The miners at Calder's Reach paid their taxes. The Concord says they didn't."
- "The Foreman at Calder's Reach is asking which crews can handle themselves against a Concord cutter."

**Docking at Calder's Reach springs it** (there is no offer to accept: the Concord is already coming).

### Jammed

- A **Concord warp jammer** goes up over the Reach: **20U all round**. There is nothing to see or shoot:
  only the engine's faint red range circle on the radars shows where the jammed area ends. No ship warps
  or jumps inside it.
- Foreman Ostrander hails (his Science DB profile is added): "Bad news. The whole area is being warp jammed
  by the Concord, and they've got collectors on the way. We paid our taxes, every credit. They're coming
  to collect again, and from what I hear on their channel, they're coming for you as well. Nobody's
  warping out of here. Get your ship ready."
- Objective **"Collectors inbound"**; the ship log: "Warp jammed: 20U round Calder's Reach. Concord
  collectors in about 30 seconds." The Science DB gets **Mission Briefings > Calder's Reach: the collection**.
- **30 seconds later the collectors come in, 8U from the Magpie** (from the Arbiter Line's side):
  **CNS Assessment** (Atlantis X23) and two escorts, **CNS Levy** and **CNS Arrears** (Phobos T3).
  They are **Concord Hostile at once**, with no warp, and **faster than the Magpie** (1.4 times its top
  impulse, whatever its upgrades): there is no outrunning them. The lead ship hails: "Magpie, we've been
  looking for you. Stand down and prepare to be collected." Objective **"Fight the collectors"**.
- **They go for the Magpie, not the Reach**: any that turns elsewhere is put back on the Magpie.
- A fake transponder code does nothing for them: they are here on orders, not to stop and search.
- The Arbiter Line's patrols are held off for the fight (its edge is 15U from the Reach).
- Destroying them costs no standing (they were attacking the crew).

The end:
- **All three destroyed:** Ostrander hails: "That's all three. The Reach's taxes are paid, and the Concord
  can come and argue about it... 2,500 credits from the miners' fund. We'll make that back and more from the
  Concord ship scrap. They wanted that money to rebuild their fleet, but they're getting spread so thin
  they'll think twice about coming around here again." **2,500 cr, Independent +150**.
  Outcome `defended`.
- **The Magpie more than 25U from the Reach** while they hunt it (a fallback: the jammer and their speed
  should not allow it): "Out past the jammer, the collectors turn back for Calder's Reach. The Concord
  collects." No pay. Outcome `fled`.
- **The Magpie lost:** "With the Magpie gone, the Concord collected at Calder's Reach." Outcome `lost`.

### Done

The jammer comes down and the Arbiter Line's patrols resume. Collectors still flying head home and are
removed 90 seconds later. The news follows (Exports).

## GM console

**Missions… → The Collection**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Hook` | The seed rumors again; not sprung |
| `→ Jammed` | Sprung: the jammer up, the Foreman's hail, the collectors in 30 s |
| `→ Done: Defended` / `→ Done: Fled` / `→ Done: Lost` | End states (no payment) |

Helpers, shown only in their phase:
- **Ship → Reach** (hook, jammed): put the Magpie 5U away, undocked and stopped.
- **Collectors now** (jammed): skip the 30 s.
- **Kill collectors** (jammed): remove them (counts as defended).

The state line reads e.g. "Collectors in 12s" or "Fighting: 2 of 3 left".

A jump resets the arc (the collectors, the jammer, the rumors, the objective, the `collection_*` flags)
and replays the earlier phases. Reputation and credits are not applied by a jump. After a session ends
mid-fight, the next session goes back to the hook: it is sprung again when the crew next docks at the Reach.

## Exports

| Flag | Values |
|---|---|
| `collection_arc_done` | `"defended"` / `"fled"` / `"lost"` |

Standing: Independent +150 when defended.

Science DB: the profile of **Bram Ostrander** (no portrait yet: `portrait_pending`; his look is in
`tools/portraits/portraits.json`); Mission Briefings → **"Calder's Reach: the collection"**.

News (`missions/_aftermath.lua`, category `COLLECTION_DONE`, each told once):
- Defended: "A Concord collection crew came to Calder's Reach and didn't leave. Ostrander says the Reach's
  taxes are paid, and the Concord can come and argue about it."
- Fled or lost: "The Concord collected at Calder's Reach. Twice, the miners say. Ostrander's keeping the receipts."

Achievement (hidden): **Not Collected** (defended).

## Design notes

### State (`st.*`)

`jammer` (the warp jammer), `collectors` (the heavy first), `arrive_at` (when they come in; nil once in),
`hailed`, `next_hail` (the Foreman's hail is retried while the crew's comms are busy).

### Saved flags

`collection_sprung`, `collection_rewarded`, `collection_arc_done`, `collection_met_ostrander` (profile).

### Engine notes

- The jammer is `PROX.makeJammer` (a `WarpJammer`, Concord Hostile) with a 20U range, on the Reach, with
  its `radar_trace`, `mesh_render`, `physics`, `hull`, `callsign` and `science_description` removed (the
  user, 2026-12-03: not visible, not killable). Only `warp_jammer` stays, and the engine draws its range
  circle for any jammer (`WarpSystem::renderOnRadar`): hiding that too would mean jamming by script.
- The collectors' top impulse is set to `max(their own, 1.4 x the Magpie's)` when they come in, so they
  always catch it whatever its engines. `orderAttack(magpie)`, re-issued each tick if it changes.

### Tuning (top of `collection.lua`)

`UPGRADES_MIN` 1,000, `JAM_U` 20, `ARRIVE_SECS` 30, `COME_IN_U` 8, `SPEED_MULT` 1.4, `FLED_U` 25, `PAY`
2,500, `REP` 150, `HEAVY` Atlantis X23, `LIGHT` two Phobos T3, `NAMES`.

### Open for playtest

- The balance: an Atlantis and two Phobos against a tier-2 freighter. Too hard? (The Combat Arena's tools
  can tune it.) Calder's Reach's own defenders may join in.
- 30 seconds to get ready; coming in 8U out.
- Should the crew get a Concord standing hit for it (none now: the collectors attack first)?
- A discount on the Reach's hull plating as part of the reward?

### History

- 2026-12-03: designed and built (the user's design: the Calder's Reach version of "The Collection"; the
  jammer, the Foreman's "bad news", the hail "Stand down and prepare to be collected", one heavy and two
  lighter ships, the crew their target).

### Testing

`tools/game_tests.py --ee <EE dir> arcs/collection` (`tests/arcs/collection.lua`) covers the gate, the seed
rumors (the lead sets the objective), docking springing it, the jammer (over the Reach, 20U, can't be
destroyed), the Foreman's hail, the briefing and profile, the collectors (hulls, names, Concord Hostile,
enemies, on the Magpie, faster than it, no warp, close in, the hail), one sent at the Reach put back on the
Magpie, the pay and standing, the achievement and news, fleeing, the Magpie lost, every GM state (with
next-session routing) and "-> Inactive". Not covered: a real fight and who wins, the engine's warp jamming.
