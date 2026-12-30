# Maw Lab (scenario 66)

A lab for the Maw finale (`scenarios/sandbox/plan.md`, Arc 5): **sneaking** the Lullaby beacon through Hollow
that hunt by electromagnetic energy, and what **the cure** looks like once it broadcasts. Open space: your Light
Freighter and the beacon at the west edge of a field of 30 Hollow ships (up to 25U round the centre) with six
nebulae in it. Nothing is saved.

A lab: not in releases, and installed only when asked for: `python3 tools/install.py --ee <EmptyEpsilon dir> --labs`
(or `--only mawlab`). A plain install lists only The Drift and The Short Haul.

## Playing it as the crew

1. **Tow the beacon.** Within 2U, Engineering's "Attach tow beam" picks it up. Towing is loud.
2. **Keep quiet.** Engineering, Helm, Science and Single Pilot show two lines, "EM output: 120.0/min" and
   "Detected within: 6.0U" (which already allows for a nebula round the ship). A Hollow ship hears you within that
   radius (also less when it is the one in a nebula). Turn power down, drop shields, crawl, use the nebulae.
   The same radius is a dotted amber ring round the ship on the radars: Science and Relay see it at any size;
   Helm and Weapons only while it fits inside their short range (5U), so no ring there means you are loud.

   EM output is the ship's energy draw, a minute, as Engineering counts it: each system's power level (the
   engine charges 0.08 x the system's power factor x its power level a second), plus the shields while they are
   up, plus warp (by level; more with shields up). The tow beam's drain still costs energy but is not counted
   (`HUNT.cfg.count_tow`). Beam shots are left out. Throttle on its own costs nothing: the impulse power slider
   does. Detected within = 6U x draw / 120 (x 0.4 in a nebula, which hides the ship but leaves the draw as it
   is). The Light Freighter: every system at 100%, 120/min, 6U; shields up, 210/min, 10.5U; everything at 30%,
   36/min, 1.8U.
3. **Decoys.** Relay's probes are decoys (8, and the beacon does not restock them): heard within 10U (less in a
   nebula) from the moment they launch, and they burn out after 150 s. A Hollow ship a decoy flies past within
   10U turns and follows it to where it stops, and kills it there. They still scan as usual.
4. **Heard?** A pop-up on Science says "Science sensors show Hollow 12 has turned toward us. It heard us." A hunter chases while
   you are inside your ring. Once you are out of it (a second's listen), it loses you, breaks off where it is and
   patrols a 2U loop on its far side from you, never coming closer than where it lost you, from then on (a decoy
   that burns out: round where it last heard it): so you can herd the Hollow, with the ship or a decoy, away from
   your path. Release the beacon, lead them off or go quiet, and come back for it.
5. **Deploy.** The release zone is marked on every radar: a dotted 5U circle round the field's centre, named "Release
   zone" (no dot at the centre), and the info line gives the beacon's distance to the centre ("Lullaby: 14.2U from the heart (need 5)").
   Release the beacon within 5U, dock and hail it: "Start the broadcast" (further out, it explains and won't). 20 seconds later it spreads on its
   own and the Hollow it reaches go dormant: the Pale Sun faction (the colonists they were), enemy of nobody;
   hailed, next to nothing ("No response."). At 100% the EM readout and the ring go (nothing is listening);
   "Reset everything" brings them back.
   Hail Lullaby at any time, docked or not, for its status and the next step (starting and waking need you
   docked). The same steps are in the campaign's Science DB entry, Records → "Lullaby (Phase II reversal beacon)".
6. **Sample the sleepers.** At full strength the Lullaby needs deep scans of 3 sleeping ships to wake them
   safely (their scans are cleared as they fall asleep). The info line counts them ("samples 2/5"); the ship log
   says when there are enough.
7. **Wake them.** Dock with Lullaby: "Wake them". The broadcast clears from the inside out (2 minutes): the radar
   fill and the green sky draw back from the beacon outward, a warm swirl spreads over the cleared area, and each
   sleeper the front reaches wakes with a flash: scanned for everyone (so it reads friendly on every screen), a
   new description, and hails answered by people again.

## The GM screen

| Button | What it does |
|---|---|
| Start broadcast now / Restart broadcast, Pause / Resume | The cure, skipping the tow and countdown |
| Reset everything | Ship and beacon back to the edge, a fresh field, probes refilled |
| Hollow: patrolling / listening / holding / attacking | Patrolling (the default): each flies its own route (every other one a loop round its spawn point, the rest a lane 8-12U long), hunts only what it hears, and rejoins its route when it gives up, so a decoy can pull one out of its loop for a while. Listening: the same, sitting at its post. Holding: sitting still, deaf. Attacking: roaming, attacking whatever it finds |
| ■ / □ decoy probes | Whether launched probes are decoys |
| Refill probes (8) | Back to eight |
| Hunt tuning... | The hearing radius (3-10U) at a reference draw (60-240/min), the nebula muffle (x0.2-1.0), decoy life and how far a decoy is heard (4-15U); "Ship's draw..." breaks the ship's draw down (systems, shields, warp, tow); ■ / □ "Range ring on radar"; "Hunting now" counts the hunters |
| Wake now (skip samples) | Full strength at once, then the wake |
| Cure look... | The broadcast's time, radius, sky, wake time, samples needed, and each effect (sky, fill, ring, pulses, wisps, dormant) |
| Beacon → heart | The beacon (off the tow) 2U from the heart, the ship beside it |
| Ship → beacon / 12U out / 24U out | Move the ship to watch the front arrive |

## How it works

`ee/ragtag/missions/maw/hunt.lua` (HUNT): listeners sit idle or fly their patrol blind (the engine AI attacks nothing while
idle or flying blind). Each second, each
one hears the loudest thing within `hear_u x loudness` (x the nebula muffle) and gets an attack order on it: the
engine's AI does the chase, and a probe (a 1-point hull, the launching ship's faction) dies to one hit. The
ship's loudness is also written into its EM signature (`dynamic_radar_signature`, electrical), so another ship's
Science raw scanner shows it. A Hollow ship the cure puts to sleep stops listening.

`ee/ragtag/missions/maw/cure.lua` (CURE): the broadcast. The sky crossfades on the main screen as the front passes, Relay and
Science get a filled area, every radar a swirl on the front, pulses at the beacon, and Hollow going to sleep as the Pale Sun (a faction of its own, `verse.lua`).

## Things to judge

- Is sneaking in fun, or fiddly? Is the EM readout enough to play by?
- Are the decoys strong enough at 150 s? Too strong?
- Does a quiet ship feel quiet (it should crawl, shields down), and a loud one get caught?
- How many Hollow, and how close together, make it a puzzle rather than a wall?

Tested headless (`tests/core/hunt.lua`, `tests/core/cure.lua`): hearing and not hearing, the attack order, giving
up and going home, the nebula, a launched decoy drawing the attack, loudness and the EM signature, and the cure.
Not tested: how it plays, and the lab's own buttons.
