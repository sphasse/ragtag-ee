# Rigged — GM guide

A side story of The Drift (sandbox campaign, scenario 80), a sequel to [The Lone Survivor](GM_SURVIVOR_MISSION.md).
**Spoilers**: keep this away from players. Module: `ee/ragtag/missions/rigged.lua`. Back to the [GM guide](GM_GUIDE.md).

## Premise

Jarek Sloane, the con man who stole the Finch, is out of Hob's Landing's lockup and turns up at the Pit aboard a yacht,
the Sure Thing, moored by the pit boss's station. He has a proposition: the purse is pocket change, the real money is
the yachts' betting, and he'll pay the crew three times the purse to throw their next bout. It has to be convincing:
at least one shield down to zero and a quarter of the hull gone, then out of the ring. He means to bet against them,
with the Lady Fortune syndicate's money as well as his own, and never pay anybody. The crew can say no (the offer
stands), throw the fight (he laughs, pays nothing and jumps out), or win anyway (he jumps out, tells the syndicate the
crew was to blame, and the syndicate's enforcers come for them).

Where it sits in the campaign:

- **It is the Sloane thread.** It follows the Lone Survivor's caught or escaped ending (`survivor_arc_done`), and only
  after the crew has heard the news of his escape (the Lone Survivor's own aftermath rumor).
- **It shows the crew the Pit's other side**: the yachts, the betting, the pit boss's pride in his ring, and the
  Lady Fortune syndicate, the Pit's richest betting house.
- **Sloane stays at large.** His yacht always leaves by jump drive, with nothing to chase: he's free for another heist,
  and he owes the Lady Fortune a fortune. His Science DB profile gets a later chapter.
- **No faction standing changes.** A dive that fools nobody costs the crew the Pit for half an hour.

## Triggers

- The Lone Survivor is over with Sloane **caught** (handed over at Hob's) or **escaped** (he sold the Finch). Not if he
  died with the Finch ("destroyed") or the Magpie was lost.
- The crew has **heard the news** of it at a port: "Jarek Sloane walked out of Hob's Landing's lockup last night..."
  (caught) or "A charming fellow was buying rounds in Blackwater..." (escaped). It is news, so it comes up on "Any news
  worth hearing?" now and then and is told once.
- Then **2 board jobs**. The count starts when the news is first heard (the saved flag `rigged_heard_at`).
- It starts by itself: the Sure Thing moors by the Pit, and a hook rumor goes round: "Jarek Sloane's at the Pit, I
  hear. Turned up on a yacht with a fresh coat of paint..."

## Phases

```
offer ─► rigged ─► payback ─► done (crossed)
            └────────────────► done (conned | dived)
(any phase: the Magpie lost ─► done (lost))
```

### Offer

The **Sure Thing**, a luxury yacht, moored about a unit from the Pit's station (the pit boss's station, west of the
ring). It can't be destroyed. The pit boss books bouts only for a docked crew, so the crew sees it. Docked at the Pit,
hailing the station opens on:

> You recognize your old nemesis, Jarek Sloane, on the observation deck of the yacht moored across from you, the Sure
> Thing: a far better suit than Hob's lockup gave him, and a drink in his hand. He's seen you too. He raises his glass.

with **Talk with Jarek Sloane** among the usual replies (not while a bout is on, or while the pit boss is asking about
the last one). Hailing the yacht gets the same conversation, docked or not. He opens on the Finch ("And how's the
Finch? Still flying, I hope. Lovely little boat. I was very sorry to give her back."; with no Finch, "No Finch today?
Pity."), then the pitch: the real money is the yachts' betting; lose the next bout, "make it convincing, at least one
shield down to zero and a quarter of your hull gone before you run", then out of the ring, and he pays three times the
purse.

- **Deal. We'll throw the next bout.** → confirmed (**Deal.**): Rigged. He spells it out again: "I want at least one
  shield down to zero and a quarter of your hull gone before you run. Then out of the ring, fast, like you mean it."
- **How did you get out of Hob's?** → "Tokens. The marshals like tokens."
- **Not interested.** → "The offer stands." Nothing changes; he's there every time they dock.

Objective: "Sloane at the Pit".

### Rigged

Objective: "Throw the next bout". The crew's **next bout at the Pit** (booked as usual with the pit boss) is the fix.
Sloane on the yacht's channel repeats the rule and the price (three times this bout's purse).

How it ends:

- **They run out of the ring** (or yield, or never come in). No purse (the pit boss's forfeit), no pay. Sloane hails:
  he bet the same way, nobody pays out twice on one bout, and the promise was "tuition". The Lady Fortune logs that
  he took their stake too ("tell him the Lady Fortune never forgets a debt"). The Sure Thing spools a jump drive
  ("No flight plan filed. A jump: there's no following that.") and is gone 15 s later.
  - **Convincing** (some shield down to zero at some point, and 25% of the hull lost, during the bout): **Done:
    Conned**.
  - **A dive that fools nobody** (anything less, or never coming in): **Done: Dived**. Sloane mocks them ("The whole
    ring saw you run"), and the pit boss books no bouts for them for **30 minutes** ("The yachts saw a dive, and so did
    I...").
- **They win anyway**: the purse as usual. Sloane: "You... you WON? Do you know whose money that was? ... Somebody has
  to explain this to the Lady Fortune, and it isn't going to be me." The yacht jumps out. → Payback.

### Payback

Once the Magpie is undocked and **20U from the ring's centre**, the **Lady Fortune syndicate's enforcers** jump it:
the crew's "hard" card at the Pit (a Phobos and two Adders if there is none), 6U off, faction Fugitive. An
**indestructible warp jammer** (15U reach) drops on the Magpie with them. The enforcer hails:

> "Magpie. Jarek Sloane told us you were to blame for the pit fight: you took his money to lose and won anyway, and
> our stake went with it. We're here to teach you not to cross the Lady Fortune syndicate."

Objective: "The Lady Fortune's enforcers". The jammer shuts down once the Magpie is out of its reach (15U, at impulse)
or the enforcers are all dead. Destroy them, or get 30U from every one of them: **Done: Crossed**.

### Done

- The yacht has jumped out (every ending but Lost).
- Crossed: the **Not for Sale** achievement (hidden).
- The news, told once: conned, "Somebody cleaned out the Pit's books on one bout, then jumped out on a yacht called the
  Sure Thing..."; dived, "The pit boss is telling everyone about a crew that ran from his ring like their ship was on
  fire..."; crossed, "The Lady Fortune syndicate lost a fortune on a fixed bout at the Pit, and sent enforcers after the
  crew who won it...".

## GM console

**Missions… → Rigged**:

| Button | Effect |
|---|---|
| `Disable` / `Enable` | Reset the arc and keep it off / let it start on its own again (engine button) |
| `→ Offer` | The yacht at the Pit, the offer open |
| `→ Rigged` | The deal made: the crew's next bout is the fix |
| `→ Payback` | Won anyway: the enforcers come once the crew is 20U out |
| `→ Done: Conned` / `Dived` / `Crossed` / `Lost` | End the arc |

Helpers, shown only in their phase:
- **Ship → The Pit** (offer, rigged, payback): the Magpie 5U from the pit boss's station.
- **Enforcers now** (payback): the enforcers and their jammer at once, wherever the Magpie is.
- **Lift the jammer** (payback): shut the jammer down.
- **Pit: lift the bar** (done): the pit boss books the crew again (after a dive).

A jump resets the arc's world (yacht, enforcers, jammer, rumor) and replays what earlier phases leave (the deal, the
win). The arc pays nothing; the Pit's purse is the Pit's.

## Exports

| Flag | Values |
|---|---|
| `rigged_arc_done` | `"conned"` / `"dived"` / `"crossed"` / `"lost"` (Sloane's Science DB profile reads it) |

Rewards: none from the arc (a won bout pays its purse as usual).

Science DB: People → **Jarek Sloane** (met again; a later chapter once the arc is over: the Pit, the jump, owes the
Lady Fortune); Mission Briefings → **Sloane's fix** (when the deal is made).

## Design notes

- **State** (`st`): `yacht`, `bout` (the Pit's bout record while the crew's bout runs, read through `WORLD.state("pit")`),
  `purse`, `fight_t`, `hull0` / `hull_min` / `shield_min` (the lowest any one shield went, as a share of its maximum;
  watched every frame while fighting), `result` (from the Pit's `pit_bout` event), `guns`, `jammer`, `leaving`.
- **Flags**: `rigged_heard_at` (board jobs done when the news was first heard; `M.keep_flags`, never cleared by a reset,
  set from the trigger's `requires`, which runs every frame), `rigged_accepted`, `rigged_won`, `rigged_arc_done`,
  `rigged_met_sloane`. A later session routes: done → done, won → payback (the enforcers still to come), accepted →
  rigged, else offer.
- **The Pit's side** (world/pit.lua, no story in it): `PIT.DOCK_TO_BOOK` (the pit boss books a docked crew only, the
  user, 2026-12-28, so they see the yacht), `PIT.bar(ship, secs, text)` / `PIT.unbar` / `PIT.barredFor` (the dive's
  bar), `PIT.pendingAsk` (the arc's page waits for his rating question). `AFTERMATH.heard(id)` reads the news mark.
- **The jammer**: a stock `WarpJammer()` with an indestructible hull (`allow_destruction = false`), faction Fugitive,
  no callsign; removed by the arc, never by damage.
- **Tuning**: `PAY_MULT` 3, `LOOK_HULL` 0.25, `LOOK_SHIELD` 0.01 (`M.CONVINCING` is the wording Sloane uses),
  `BAR_SECS` 1800, `YACHT_AT` {-0.9, 0.6} U from the station, `LEAVE_SECS` 15, `PAYBACK_FROM_U` 20, `PAYBACK_U` 6,
  `JAMMER_U` 15 (the user, 2026-12-28: 8 was too small), `SHOOK_U` 30, `GUNS` (the fallback group).
- **Rumors**: `RIGGED_HOOK` (the hook, priority 5, in the offer phase); the news is `M.news` (AFTERMATH).
- **History**: built 2026-12-28 from the user's design (the playtest group loved the Finch heist). Same day, the
  user's review: Sloane names the convincing rule in numbers (a shield to zero, 25% hull; was 45 s and 10% hull or
  half shields); the yacht always jump-drives out (no pursuit, Sloane kept for another heist); the Lady Fortune is
  conned too (it had tipped the crew on a win); the guns are the syndicate's enforcers, sent on Sloane's word, the
  hard card, under an indestructible jammer 20U from the Pit (were Sloane's own, the easy card, 45 s after the win).
  The dive's 30-minute bar was our choice; tune it after a playtest.
- **Testing**: `tools/game_tests.py --ee <EE dir> arcs/rigged` (the bout is flown by teleporting the ship in and out
  of the ring and setting its hull and shields). `world/pit` covers the docking rule and the bar.
