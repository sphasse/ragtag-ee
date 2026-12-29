# The Drift

You're crew on an independent freighter at the edge of settled space. Money is tight. Law is far away. Everyone owes someone.

![The Drift](verse_map.svg)

Ragtag is a custom scenario for [Empty Epsilon](https://github.com/daid/EmptyEpsilon), the open-source
spaceship bridge simulator. It needs Empty Epsilon EE-2026.09.22PR or newer.

---

## Two Ways to Play

**The Drift** — the campaign. Your ship's credits, upgrades and reputation carry over from session to
session, and the Drift has stories waiting for a crew who goes looking.

**The Short Haul** — a race. Every crew gets the same stock freighter and the same 200 credits, the
clock runs for 15, 30 or 60 minutes, and the richest ship when it runs out wins (credits plus what your
upgrades cost, so buying upgrades never costs you your place). A live leaderboard and the clock show on
Relay, Operations and the combined stations. Nothing is saved.

---

## The Universe

Five suns span the Drift. The same map every session — learn it, because navigation is survival.

**Lumen (Core)** — Rich Concord worlds. Safe, expensive, and very well policed. Clean record required.

**Cardinal & Cinder (Border)** — The messy middle ground. **Port Vesper** sits here — neutral ground, everyone docks here, no questions asked.

**Kestrel (Rim)** — Frontier worlds. Law arrives late or not at all. Armed crews, rough stations, disputes settled outside.

**Pale Sun (The Maw)** — Past Lastchance Outpost, past the warnings. Nobody comes back.

---

## Factions

**The Concord** — The government. Won the Settlement War twenty years ago. Gray hulls, transponders always on. Good standing means they wave you through. Bad standing means inspections, fines, and warp jammers. Very bad standing means they shoot on sight.

**Independents** — Traders, salvagers, drifters. People like you.

**Corsairs** — Pirates out of Blackwater Reach. Fast ships, light armor. They want your cargo. Avoid the Gauntlet if you can. Often they come in under a white flag and hail first with a toll: answer on Relay. Pay, haggle, threaten them if you clearly outgun them, bluff, or refuse and fight. Mid-fight they may call a halt to make a deal, and a beaten crew may surrender if you demand it. Blackwater keeps score, though: a crew that does right by them may find the Corsairs easier to live with.

**Shroud Raiders** — Corsair crews who never answered to Blackwater, hiding in the Shroud's nebulae. No standing, no friends: they'll take a toll if you pay it, and come for you if you don't.

**Relic Drones** — Automated warships from the Settlement War, still running combat protocols twenty years later, along with the old gun platforms that never stood down. They don't negotiate. Stay out of the Boneyard until you're ready.

**The Hollow** — Heavy warships under the Pale Sun. Nobody knows what they want. Nobody who'd know has come back.

---

## Work

Dock at any station and hail them — ask **"Any work available?"** and they'll offer what they have. Each ship can carry two active contracts; Relay shows them, and what to do next ("Deliver to Halcyon", "Return to Vesper"). Every contract has a clock, longer for longer runs; Relay counts it down under the job ("Time left 12:34").

Jobs range from simple deliveries, carrying passengers, salvage recoveries and towing broken-down ships home to escorting convoys, shadowing ships, hacking relays, and harder contracts that pay accordingly. Passengers often have a request (in a hurry, keep out of Concord space, a calm flight, a sight to see on the way), and how the trip goes changes the fare. Pay scales with distance and how dangerous the space you're heading into. Bigger contracts open up as you invest in your ship.

Reputation matters, and every ship keeps its own. Finish jobs and stations offer more work; let them fail and the boards go quiet. The Concord remembers if you've been helpful or if you've run from an inspection. Shooting a ship that wasn't shooting at you costs standing with its people; fighting off pirates and hostile patrols doesn't. It carries across sessions.

---

## Upgrades

Your starting ship is a Light Freighter — decent shields, basic weapons, warp drive, two homing missiles and two repair drones (Engineering's repair crew are small tracked robots; to see them drawn that way on Engineering's ship plan, pick **ragtag** in **Options → Interface theme** on that PC). Every shipwright specialises: each one fits a few kinds of upgrade (hull, shields, beams, missiles, engines, thrusters, sensors, probes, the reactor, more repair drones, a shuttle bay), and Science's database lists which in its **Ports** entries. Its **Ship Upgrades** section rolls it all up: every upgrade by component, what it does, what it costs, what it needs first, and which ports fit it. Upgrade shields before venturing into risky space; faster turning and acceleration help you get out of trouble.

**The launch.** Once your crew has 20 board jobs done, the shipwrights at Port Vesper, Hob's Landing and Dustmote Salvage sell a shuttle bay (1,200 cr): a clamp on the hull and a small launch to ride
it, the **Finch**, with one forward laser and one forward tube holding three HVLI. It turns up in the clamp once you
are in open space, a small tug riding on the stern where the main screen shows it. Anyone can fly it: pick it on the ship list ("Independent Launch Finch") and take its Helm, or its
Single Pilot screen. It has warp 1 only, so it keeps up at warp 1 and rides the clamp when the ship goes faster; dock it back (Helm's Dock button, close to
the ship) and it recharges, repairs and reloads (its HVLI come out of the ship's own racks, one every 10 seconds). It shares the ship's credits and standing, and what it picks up counts for the ship: salvage credits, crates and kits
ride home in its hold and go to the ship when it docks. Docked at a port, it can also **buy supplies
for the ship** (missile packs for the ship's racks, 6 HVLI or 4 Homing; a hull patch; an energy cell), carried home the same way. Lose it, and
it stays lost until you buy a new one (800 cr) from one of those three shipwrights. While it rides the clamp, the ship's radar icon shows it on the hull
at the stern (every bridge PC needs the client pictures for that).

**The killdeer.** The shipwrights who fit probe upgrades also sell a distress spoofer (300 cr), named for the killdeer,
a bird that leads predators away from its nest by dragging a wing as if it were broken. Relay links a probe to Science
and presses **Killdeer**: the probe fakes a mayday for 90 seconds, and Concord patrols, port guards and lane pickets
within 20U go to look. Slip past while they're busy, and don't be near the probe when they get there.

**The ship's manual.** Science's database has a section named after your ship ("Magpie Systems"): how its own gear
works. Engineering presets and the tow beam are always there; the launch's page arrives when you buy the bay, and the
killdeer's when you buy that.

**The heavy frame.** The end-game hull upgrade (20,000 cr, at the hull shipwrights): the whole ship rebuilt on a heavy
corvette frame with every upgrade moved across, and anything bought later fitted to it too. Half as much hull again,
stronger shields, more energy and missile racks, one more repair drone, a third beam mount, a rear mine tube with four
mines (restock them at any port), and room for two launches, the Finch and the **Linnet**. It is heavier: a little slower, and it turns slower.

**Engineering presets.** Engineering has six buttons: **Restore A**, **Restore B**, **Restore C**, then **Save A**, **Save B**, **Save C**. Set the power and coolant sliders the way you like them (say, a combat setup and a cruising setup), press Save, and Restore puts the sliders back later. Power and coolant move at their usual rate. The presets belong to your ship and are remembered between sessions.

Some things are for sale only once you have earned them in the story (availability earned in-game): a
fake transponder code, for one, which lets a ship the Concord wants slip past it for ten minutes.

Short of cash and long on nerve? **The Pit**, a fight promoter's station south of the Deep Shroud, books
bouts against other crews for a purse. Dock at his station and ask the pit boss what's on the card.

**Space whales.** Out in quiet space you may meet a leviathan: a vast, gentle animal about a unit long, glowing
with freckles of light. Now and then a lone one swims past; once in a while a whole pod crosses the Drift, and the
ports talk about it. They are harmless and belong to no one. Come within a unit and a half and they turn away; hurt
one and it flees. Within 10U you may hear them sing. Science's database has an entry on them under **Fauna**.

---

## Survival Tips

- **Start near the Core and Border.** Learn the ship before the Rim eats you.
- **Scan everything.** Science can tell you what's worth chasing and what to run from.
- **Read the database.** Science's database has a map of every region, every port and what its shipwright fits, and
  *The Bootlegger's Guide to Concord Patrols* (**Concord Patrol Guide**): where the Concord stops ships, what it fines,
  and how to stay on its good side. Its companion, *The Bootlegger's Guide to Shroud Raiders* (**Shroud Raider
  Guide**), covers the raiders' tolls and your choices:
  pay, haggle, threaten, bluff, or fight, and what to do when a gang surrenders.
- **The Gauntlet has Corsairs, and the Shroud has worse ones.** The Boneyard has war drones. The Maw has things worse than both.
- **If a region says dangerous, believe it.**
- **Don't go to the Maw.**

---

If a tow crew you didn't call turns up while you're hauling something home, they're not there to help.

Fly safe.
