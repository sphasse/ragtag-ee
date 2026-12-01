# Maw Lab (scenario 66)

A look-and-feel range for the Maw finale's cure (`scenarios/sandbox/plan.md`, Arc 5): what does the Lullaby
broadcast look like on the main screen and on each radar? Open space, one Light Freighter, the Lullaby beacon
and a field of fourteen Hollow ships holding still, 3U to 30U from the beacon. Nothing is saved.

## Playing it as the crew

1. **Tow the beacon.** Within 2U, Engineering's "Attach tow beam" picks it up (the same tow beam as the tow job).
2. **Put it somewhere** and press "Release tow beam".
3. **Dock with it** and hail it: "Start the broadcast". "The broadcast will start in 20 seconds...", and a
   countdown shows on Helm, Relay, Science, Engineering and Single Pilot ("Lullaby: broadcast in 12 s").
4. **Head out.** The broadcast runs on its own and spreads; the same screens show "Lullaby: 45%, 11.3U, 4 asleep".

## The GM screen

| Button | What it does |
|---|---|
| Start broadcast now / Restart broadcast | Skip the tow and the countdown: broadcast from where the beacon is |
| Pause / Resume | Hold the front where it is |
| Reset everything | Beacon back to the centre, a fresh field of Hollow, the broadcast gone |
| Time: 180s | How long the front takes to reach full size (60 / 120 / 180 / 300) |
| Radius: 25U | The full size (10 / 15 / 25 / 35) |
| Sky: green | The main screen's sky inside the broadcast: green, purple, void, simulation, default |
| ■ sky / □ sky ... | Each effect on (■) or off (□), live |
| Hollow: holding / attacking | Whether the Hollow sit still or come for the ship |
| Ship → beacon / 12U out / 24U out | Move the ship to watch the front arrive |

## The effects (`ee/ragtag/cure.lua`)

| Effect | Where it shows | How |
|---|---|---|
| sky | Main screen | An engine Zone with a skybox: inside it the sky crossfades to the chosen one over 2U from the edge |
| fill | Relay, Science, GM | The same Zone, filled (the engine draws zones translucent) |
| ring | Every radar, Helm's too | An invisible marker whose radar icon (the stock wormhole swirl) is sized to the front |
| pulses | Main screen and radar | An electric flash at the beacon every 8 s, and a small one on each Hollow ship as it falls asleep |
| wisps | Main screen | Nebula clouds left along the front (render only: they block no radar), gone after 30 s. Off by default |
| dormant | Everywhere | Hollow ships inside the front go Derelict (grey) and idle |

Things to judge: does the sky change read as "the cure reaching us"? Is the ring clear on Helm, or noise? Do
the wisps help or clutter? Is 180 s for 25U the right pace to watch?

Only one zone's sky shows at a time, so the Maw itself can't also have a sickly sky under the cured one. A custom
sky, a clean ring icon or tinted clouds would each need a file installed on every client (as the radar icons are).

Tested headless (`tests/core/cure.lua`): the zone, ring, wisps, dormancy, pause, the switches and stop. Not
tested: how any of it looks, and the lab's own buttons and countdown.
