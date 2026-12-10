# Reputation — The Drift

## How the Drift remembers you

The Drift is a small world. Word travels fast, and word travels far. Every job you take or walk away from, every Concord inspection you cooperate with or dodge, every ship you disable or destroy — it all gets around. The factions keep their own reckoning, and your standing with each one shapes what the Drift will and won't do for you.

There are three factions that matter:

**The Independent network** — everyone who isn't Concord or Corsairs. Port operators, independent traders, the mission boards at neutral stations. High Independent standing opens doors and fills the board with better-paying work. Run enough jobs, treat people square, and stations in the rougher parts of the Drift start routing the worthwhile contracts your way. Let jobs go sideways, fail on delivery, leave people hanging — word gets out, and the board goes quiet.

**The Concord** — the law, such as it is out here. They run inspections in the Core, on the Arbiter Line and in the Escrow Marches south of them. Every crew gets stopped and checked; a good record means the check is a formality and you're on your way. A bad one means fees to be let go, and eventually — well past the point a reasonable crew would have cleared their name — their patrols stop hailing and start shooting.

**The Corsairs** — pirates, toll-takers, opportunists. They don't offer work and they're not interested in your reputation the way the other factions are. What they're interested in is whether you look like easy money. Where they spawn and how much trouble they give you depends on where you fly; your standing with them mostly determines what jobs you can pick up at their-adjacent ports, and how few other options the job board shows you when things go south. (The **Shroud Raiders**, the Corsair crews of the Shroud who never answered to Blackwater, keep no reckoning at all: they're hostile whatever your standing, and destroying them costs nothing.)

Reputation is kept **per ship**: with several crews flying, each ship has its own standing. It carries across sessions. The Drift doesn't forget.

---

**Practical consequences at a glance:**

Concord standing high → inspections clear you, no fee. Standing low → a fee to be let go. Standing very low (below −200) → they come for you.

Independent standing high → more work available, better contracts offered. Standing low → the board thins out. Standing very low → almost nothing.

Corsair standing high → more work available at Border ports, fewer obstacles in rough space. Standing low → the board thins out. Standing very low → almost nothing, plus warrants from previous jobs go unresolved.

Donations are a way to rebuild standing when other options are thin — slow but reliable: **Saint Brennan's Mission** for Independent standing, **Concord Waypoint Galen** for Concord standing.

---

*If you want to understand how the system works under the hood, keep reading.*

---

## Mechanics reference

### Tracking and display

Reputation is stored per ship and per faction in the campaign save (the primary ship's record, and one record per other ship) as an unbounded integer — no cap in either direction. It starts at zero for all factions.

Every reputation change logs three lines to the Relay console:
1. The change: `Concord reputation +100 — completed: Delivery run`
2. Current standings: `Current reputation: Independent: +0 | Concord: +100 | Corsairs: +0`
3. If a threshold was crossed: `[Rep] Concord patrols now know your callsign: inspections are a formality.`

### How reputation changes

| Trigger | Faction affected | Change |
|---|---|---|
| Complete a job | Origin station's faction | +(job reward in cr) |
| Job expires or is failed | Origin station's faction | −(job reward in cr) |
| Destroy a ship that was not your enemy (not in a story-arc fight) | That ship's faction when it died: Independent, Concord or Corsairs (friendly Corsair → Corsairs; Relic and Hollow: none). A ship that was your enemy when it died costs nothing: Corsair patrols and raiders, hostile Concord ships, job targets that turned on you | −200 (`RT.KILL_PENALTY`) |
| Board and disable a ship | Corsairs | −100 |
| Concord fine paid (shake-down) | Concord | +100 |
| Evade Concord inspection (flee 10U) | Concord | −100 |
| Destroy Concord warp jammer | Concord | −50 |
| Evade Concord inspection (timeout — no comms reply) | Concord | −100 |
| Escalate inspection to hostile (cut channel / refuse) | Concord | −150 |
| Donate $100 at Saint Brennan's Mission | Independent | +100 |
| Donate $100 at Concord Waypoint Galen | Concord | +50 |
| A story arc's outcome | Independent, Concord, Corsairs | Each arc's own (its GM guide, `docs/GM_<ARC>_MISSION.md`, lists them). The largest: the Rezkov arc's ending (up to ±1000 Concord and Independent), the Corsair arc (Corsairs to at least +500, Concord −300), and the Road to Ostia's victory (Concord set to +1000) |

**Mission reward formula** (affects how much rep moves per job):

```
reward = base × type_mult
       × distance_bonus (0–30% scaled across mission range)
       × danger_bonus   (+15% per danger level, 0–4)
       rounded to nearest 5cr
```

| Tier | Base reward | The ship's upgrade investment |
|---|---|---|
| Tier 0 | 50cr | under 500 cr |
| Tier 1 | 65cr | 500–999 cr |
| Tier 2 | 80cr | 1000 cr and up |

| Mission type | Type multiplier |
|---|---|
| Delivery | 1.0× |
| Salvage | 1.2× |
| Tow | 1.2× (+15% per raider expected, plus 100 cr for missiles) |
| Hacking | 1.4× |
| Tailing | 1.4× |
| Escort | 1.5× (plus a 90 cr munitions allowance) |
| Destroy | 1.6× |
| Boarding | 1.8× |

A completed Tier 0 delivery at minimum range moves about +50 rep. A failed Tier 2 boarding mission at max range can move −200+ rep.

### Concord reputation thresholds

| Threshold | Crossing up | Crossing down |
|---|---|---|
| +500 | Patrols know your callsign: the inspection is a formality (they still stop you) | No longer known on sight |
| 0 | Inspections clear you without a fee; full job access at Concord ports | Inspections charge a 100 cr fee to let you go; fewer jobs at Concord ports |
| −200 | Patrols stop you for inspection again instead of attacking; more work at Concord ports | **Concord patrols now spawn as hostile and attack on sight**; very few jobs at Concord ports; Concord port guards attack a ship within 5U of them (they chase it to 10U from their port); the lane pickets within 10U (to 20U from their post) |
| −400 | Concord ports may offer limited work again | Concord ports will no longer offer work |

(Standing between 0 and +500 clears inspections the same way; +200 only changes what the patrol says.)

**How Concord inspections work:**
- Concord patrols spawn in the **Concord Core**, **Arbiter Line** and **Escrow Marches** zones only.
- On spawn they fly toward the player ("approaching"). When they close to 5U and the player is more than 20U from any station, they deploy a 1U WarpJammer behind the player, broadcast a warning naming the interceptor, and hail via comms once the player has stopped.
- Player options: comply (outcome based on rep — recognised, clean pass, or fee), stall (up to 2 stalls; each resets the 60-second clock), or run (requires getting 10U clear of all patrol ships, −100 rep).
- Comms timeout (60 seconds of silence after hail): patrol goes hostile, −100 rep, "You were warned" broadcast.
- Rep ≥ +500: the patrol recognises the callsign and clears the ship with a compliment (it is still stopped and jammed first).
- Rep 0 to +499: clean pass, no fee.
- Rep −1 to −200: a 100 cr fee (+100 rep when paid; a crew that can't cover it can only refuse or let the clock run out).
- Rep < −200: no shake-down — Concord ships spawn as **Concord Hostile** (targetable) and immediately attack.

### Independent and Corsair thresholds

Both factions use the same job-access thresholds:

| Threshold | Crossing up | Crossing down |
|---|---|---|
| 0 | Full job access restored at this faction's ports | Fewer jobs offered at this faction's ports |
| −200 | More work becoming available | Very limited jobs available |
| −400 | Some jobs may return | This faction will no longer offer work |

Corsairs have no patrol shake-down. Their spawn zones and ship strength are determined by geography (see **Danger levels** in the GM guide). Reputation also scales patrol frequency in Corsair zones:

| Rep range | Effect on spawn cooldown |
|---|---|
| Above −200 | Standard cooldown |
| −200 to −400 | 30% shorter — more friction |
| Below −400 | 50% shorter — actively hunting |

### Donation opportunities

Two stations offer a way to rebuild standing outside of jobs:

| Station | Faction | Location | Donation | Rep gained |
|---|---|---|---|---|
| Saint Brennan's Mission | Independent | North of the Shroud, x=72 y=−62 | $100 | +100 Independent |
| Concord Waypoint Galen | Concord | Arbiter Line, x=−75 y=−52 | $100 | +50 Concord |

Requires docking. No limit on number of donations per session.

### GM controls

**Spawn frequency** is controlled by a GM button that cycles four modes per zone:

| Mode | Frequency | Max active ships |
|---|---|---|
| None | Disabled | 0 |
| Low | 0.5× | 6 |
| Medium (default) | 1.0× | 12 |
| High | 2.0× | 24 |

Concord zones cap at **1 active ship** regardless of mode (zone-level override), with per-zone cooldowns of 600s (Core) and 720s (Arbiter Line, Escrow Marches).

Corsair zone cooldowns by region at Medium mode:
- Gauntlet, Blackwater Reach: 180s (shorter with bad Corsair standing)

Shroud Raider zone cooldowns (the Shroud, Halcyon Rest, the Deep Shroud): 240s. The Shroud Raiders are
Corsair crews who never answered to Blackwater: hostile whatever the crew's Corsair standing, and not a
faction with standing (destroying one costs nothing, and Corsair standing does not change their rate).

**In session:** Watch for the Relay console logging a threshold crossing — it's the right moment to lean in with some flavour of your own (a GM hail from a Concord patrol commenting on your record, a Corsair backing off after a job goes wrong; the director console's **Say** works too). The rep logging happens immediately when the trigger fires, so the crew will see it before you do if you're not watching.

The crew can read most of the Concord side of this in Science's database: *The Bootlegger's Guide to Concord
Patrols* (where the patrols are, what they fine, the donations at Galen). Its numbers are checked against the
game by `tests/world/sciencedb.lua`.
