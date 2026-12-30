# Thin Air — GM guide

Module: `ee/ragtag/missions/thinair.lua` · Test: `tests/arcs/thinair.lua` · Plan: `scenarios/sandbox/plan.md` ("Thin Air")

## Premise

A family of four, the Vargas, want passage across a long empty stretch and pay a charter's price for a quiet trip.
Halfway, the ship's reactor power bus fails: the regulator burns out, every system limps along on a 5% trickle, the warp
drive dies, and the air scrubbers on the same bus stop. The nearest yard that sells a regulator is too far for the dead
ship, but not for its launch. Some of the crew take the launch for the part while the rest breathe the countdown. Halfway
there, a towing outfit finds the dark ship and wants to know why it's sitting still. The user's idea (2026-12-19): a
Firefly "Out of Gas" kind of mission, with the Drift's own story and names.

Where it sits in the campaign:
- A one-off contract after Rezkov, for a crew that has bought the launch (the shuttle bay at Port Vesper, or the heavy
  frame). It is the launch's big moment: the ship's money, the hold and docking all matter.
- It adds a page to the ship's manual (Science DB, "Magpie Systems" → Power Bus Regulator) that stays: the part, where to
  get one, and, once fixed, "Always keep a spare aboard".
- The towers are the tow job's recovery outfits (`TOW.INTERCEPT_NAMES`): the same crooks who come for a crew's tows.

## Triggers

- Rezkov finished or declined; the primary ship has a launch alive this session; then 2 board jobs by the primary ship.
- It starts on its own (auto_start). The charter appears on one port's job board as an ordinary passenger fare (no
  [SPECIAL] tag), always offered there (`ensure`): "Passage: the Varga party → <port>", about twice a fare, on about twice a
  fare's clock.

## Phases

```
init → hook → transit → stranded → fit → deliver → done
```

### Hook
The charter is on its origin port's board. The route is two friendly ports at least 70U apart whose middle is 25U+ from
any port (picked from the universe each session). Taking it starts the transit.

### Transit
The ship flies the route. Past 30% of the way and at least 30U from every port: **the breakdown**. The Vargas keep to
themselves.

### Stranded
- **The breakdown**: every system's maximum health 5% (reactor, beams, missiles, maneuvering, impulse, jump drive,
  shields) and warp 0. The repair drones cannot lift a maximum. The ship creeps and turns very slowly; its guns and shields
  are nearly useless; energy is scarce. Science's scans and Relay's comms, probes and hacking work in full. The
  server's speakers play **`power_failure`** (a catastrophic crunch, arcing, the ship winding down to silence, 5.6 s;
  2026-12-23, was the Concord warning beep).
- **The air**: "LIFE SUPPORT m:ss" on every console, 10 minutes, slower when Engineering cuts the power (half speed with
  everything off). Log warnings at 5, 2 and 1 minute. At zero **everyone aboard dies**: the ship is destroyed (the usual
  loss, half the credits), a launch in the clamp with it; a launch that is out survives, and the ship's name comes back
  on a new hull next session.
- **The part**: a pop-up on Engineering names the yard (the nearest port with a shipwright). The launch docks there: **"A power bus
  regulator, fast"** → **Buy it (500 cr)**, or **Haggle** once (half the time 400, else 500). Paid from the ship's account.
  It rides home in the launch's hold; docking with the ship hands it over → Fit.
- **The towers**: when the launch is halfway to the yard (or 4 minutes after the breakdown, whichever first), a tug and
  two escorts named from the tow job's deck drop out of warp 8U away, flying Independent colors. The captain hails:
  "Saw you sitting dark out here. Everything all right over there?"
  - **The bluff** (Relay hails the tug): suspicion starts at 40; +10 every 30 s the ship sits still; +20 once when they
    scan it ("Your shields read flat"). Each answer once: **"Running a cold drive test"** (−25), **"Our escort is two
    minutes out"** (−25 if it lands: 7 in 10 with a Concord or Corsair ship within 20U, 1 in 5 without; else +15),
    **"Stand by. We're checking our logs."** (−15), **"Our guns are hot"** (−30 if a tower ship sits in one of the ship's
    beam arcs, else +20), **"You wouldn't carry a power bus regulator?"** (100: gives it away). Creeping counts as moving.
  - **At 100 they move in**: Shroud Raider colors; the escorts attack until the ship is at 40% hull, then hold off; the
    tug puts a tow line on and hauls the ship toward Blackwater at 200 u/s. The line goes slack while the tug's
    **impulse is hacked to half** (Relay) and for good when the **tug is destroyed** (in practice by the launch).
  - **The tug carries a regulator**: destroyed, it drops one ("Regulator", a salvage container) that only the launch can
    reach. Picked up before the fix: the fix. Picked up after: a pop-up on Engineering, "A spare power bus regulator is aboard."
  - **If the bluff holds** until the part is fitted and the ship moves off: "Huh. Guess you're fine. Fly safe."
  - **Towed to Blackwater**: they restore the air and hold the ship for a ransom (40% of the credits); the fare is gone.

### Fit
Engineering (and Engineering+) gets **"Fit the regulator"**: 30 seconds ("FITTING THE REGULATOR m:ss" on the consoles),
the air still running. Done: every system's maximum back to 1, warp included; the manual page gains the spare advice.

### Deliver
Deliver the Vargas. On time: the charter fare plus their thanks (400 cr) and Independent +50. Past the fare's clock it is
late, not lost: half the fare, and the clock runs on for as long again; past that, the fare is lost.

### Done
`thinair_arc_done`: **saved** · **late** · **towed** · **out_of_air** · **fare_lost** (late and out of time too) ·
**lost** (the ship lost some other way).

## GM console

States: **→ Hook**, **→ Transit**, **→ Stranded**, **→ Fit**, **→ Deliver**, **→ Done: Saved / Late / Towed / Air out**.

Helpers:
- **Ship → Origin** (hook, transit), **Ship → Destination** (transit, deliver), **Ship → Yard** (stranded, fit)
- **Satisfy done jobs** (waiting): the two board jobs counted as done
- **Break down now** (transit): the breakdown wherever the ship is
- **Towers now** (stranded, fit); **Suspicion 100** (they move in); **Destroy the tug** (drops its regulator)
- **Part aboard** (stranded): the part arrives, to Fit
- **Air: 1 minute** (stranded, fit); **Fit now** (fit)

A jump resets the world: the systems whole, the consoles cleared, the towers and the dropped part gone, the fare
cancelled (no penalty) and offered again.

## Exports

- `thinair_arc_done` (read by nothing yet); the news rumors (`M.news`: saved, out of air, towed).
- `thinair_broken`, `thinair_fixed`, `thinair_spare`: the Power Bus Regulator page in the ship's manual (kept after a GM
  reset, like the jobs base).
- Achievement **Every Breath You Take** (hidden): saved.

## Design notes

- **Engine pieces.** `ship:setSystemHealthMax(system, max)` (EE's `spaceship.lua`). The countdown and the fit timer are
  custom info lines on each console (`addCustomInfo`, keys `thinair_air_<position>`), the fit a custom button. The tow
  line is a drag each tick (the ship kept `TOW_GAP` behind the tug), not the player-side `TOW` beam.
- **Built for it** (2026-12-19): ARC's craft opt-in (`ARC.comms / docked / stationHook(..., {craft = true})`: the arc
  ship's own launch counts); `JOBS.build("passenger", ...)` (`passenger.M.build`) with `late_grace` (late, not lost:
  `M.expire` returns `"extend"`, honoured by the job engine); `JOBS.cancel(m)` (drop a job with no pay or penalty).
- **Out of air** destroys the ship by damage (`M.killCrew`), so the engine records the loss; the test stubs it.
- **One session's crisis**: a new session starts over at the board (the fare is the session's own).
- **Tuning** (top of `thinair.lua`): `LIFE_SECS` 600, `TRICKLE` 0.05, `PART_COST` 500 / `HAGGLE_COST` 400, `FIT_SECS` 30,
  `TOWER_FALLBACK` 240, `SUS_*`, `BREAK_HULL` 0.4, `TOW_SPEED` 200, `RANSOM` 0.4, `FARE_MULT` / `CLOCK_MULT` 2, `TIP` 400.
- **Open for playtest**: does 10 minutes feel tight but fair? Is 5% the right trickle (can they creep enough to matter)?
  Does the bluff read as a game, or as a coin flip? Does the crew split sensibly between the two ships?

### Testing
`tests/arcs/thinair.lua` (157 checks): the gate, the charter, the breakdown, the manual page, the towers (named, the
bluff, the move in, the tow line, the hack, the tug's part), the launch buying the part at the yard and docking it home,
the fit, the spare, every ending, every GM state and "-> Inactive". Not covered: a real fight, flying by hand, the real
10 minutes.
