-- ee/ragtag/verse/drift.lua
-- The base universe ("the Drift"). Pure data: no engine calls in this file.
--
-- It goes through the same VERSE.extend() as community extensions in
-- verse/extensions/. To add to the universe, prefer a new extension file;
-- edit this file only to change the base map itself. Every scenario depends
-- on it, so run `python tools/check.py` after any change.
--
-- Coordinates are in units (u); 1u = 1000 world units. Port Vesper is at 0, 0.

VERSE.extend({
    id = "drift",
    title = "The Drift (base universe)",

    -- Background the AI director is given (via tools/gen_world.py).
    lore = {
        "The Drift: a cluster of five suns at the edge of settled space. Money is tight, law is far away, and everyone owes someone. Twenty years ago the Settlement War ended with the Concord in charge; the Border and the Rim remember losing it.",
        "The white sun Lumen anchors the rich Concord Core. The Border worlds sit around Port Vesper and the red sun Cinder. The Rim runs east to the Shroud nebula, and beyond Lastchance Outpost the blue Pale Sun marks Hollow space.",
        "The nebula patches between Port Vesper and Dustmote aren't dense enough to hide in forever, but they'll buy you time.",
    },

    -- Suns are planets with the star texture.
    stars = {
        {name = "Lumen", x = -150, y = -94, r = 5.2, color = {1.0, 1.0, 1.0}},        -- the Core's white sun
        {name = "Cardinal", x = -52, y = -8, r = 3.9, color = {1.0, 0.92, 0.65}},     -- border, yellow
        {name = "Cinder", x = -72, y = 65, r = 3.9, color = {1.0, 0.45, 0.30}},       -- border, cold red
        {name = "Kestrel", x = 120, y = 36, r = 4.5, color = {1.0, 0.80, 0.45}},       -- the Rim, gold
        {name = "Pale Sun", x = 172, y = 125, r = 3.9, color = {0.55, 0.70, 1.0}},     -- the edge, blue
    },

    planets = {
        {name = "Ostia", x = -120, y = -112, r = 3.9, tex = "planets/planet-earth.png", clouds = "planets/clouds-1.png", atmo = {0.3, 0.5, 1.0},
         desc = "Ostia, jewel of the Core and seat of the Concord. Clean, rich, and very well policed."},
        {name = "Valcourt", x = -169, y = -35, r = 2.9, tex = "planets/planet-2.png", atmo = {0.4, 0.6, 1.0},
         desc = "Valcourt, a Core manufacturing world. Shipyards and smokestacks."},
        {name = "Tamsin", x = -47, y = 56, r = 2.9, tex = "planets/planet-1.png", clouds = "planets/clouds-2.png", atmo = {0.4, 0.8, 0.5},
         desc = "Tamsin, a farming world under the red light of Cinder. Grain, cattle, and long memories."},
        {name = "Shale", x = -40, y = 27, r = 2.0, tex = "planets/moon-2.png",
         desc = "Shale, a mined-out moon. Calder's Reach refines what's left of it."},
        {name = "Ashgrave", x = 39, y = -96, r = 3.4, tex = "planets/moon-3.png", atmo = {0.7, 0.3, 0.2},
         desc = "Ashgrave. Bombed to glass in the first week of the Settlement War. Nothing lives there and nothing ever will."},
        {name = "Hob", x = 98, y = 55, r = 3.1, tex = "planets/planet-3.png", atmo = {0.8, 0.7, 0.4},
         desc = "Hob, a dusty Rim world. Ranches, mines, and a sheriff who is usually somewhere else."},
        {name = "Corvid", x = 146, y = 5, r = 5.9, tex = "planets/gas-2.png", atmo = {0.6, 0.5, 0.8},
         desc = "Corvid, a gas giant at the edge of the Shroud. Skimmers say it sings on some frequencies."},
        {name = "Bleak", x = 161, y = 94, r = 2.6, tex = "planets/planet-5.png", atmo = {0.6, 0.1, 0.1},
         desc = "Bleak. The last charted world before the Pale Sun. Its colony went quiet eleven years ago."},
    },

    -- shop: list of upgrade ids sold there (see RT.UPGRADES). concord = refuses service if the crew is wanted.
    stations = {
        -- The Core (Concord)
        {cs = "Ostia Highport", tmpl = "Huge Station", fac = "Concord", x = -109, y = -103, concord = true,
         shop = {"shields", "sensors", "engines", "thrusters", "reactor"},   -- shipwright: base for these upgrade lines
         flavor = "Ostia Highport traffic control. Transponders on, weapons cold, and welcome to civilisation.",
         desc = "The largest port in the Core. Everything is for sale here, at Core prices, to people with clean records.",
         lore = "Ostia is the capital of the Concord, and Highport is its front door. The Concord Senate sits on Ostia, the treaty that ended the Settlement War was signed in Highport's grand concourse, and every major contract in the Drift is ratified somewhere beneath its spires. Diplomats, senators' aides and very well dressed lobbyists outnumber the dockhands.\n\nFor a freighter crew, Highport means the best shipyards money can buy and the strictest dock inspections in the Drift. The shipwrights here fit military-grade gear to civilian hulls, provided your papers are spotless and your account can stand the shock."},
        {cs = "Lumen Exchange", tmpl = "Large Station", fac = "Concord", x = -133, y = -75, concord = true,
         shop = {"shields", "repair", "missiles"},
         flavor = "Lumen Exchange. Commodities, contracts and customs. Please have your manifest ready.",
         desc = "The Core's trading floor, in the light of the white sun Lumen.",
         lore = "If Ostia is where the Concord makes its laws, Lumen Exchange is where it makes its money. Every cargo contract in the Drift is priced against the Exchange's boards, and the 'transitional' tariffs collected at the Arbiter Line flow here to be counted, invested and spent. The Magistrate of Trade holds court on the upper ring, settling tariff disputes in the Concord's favour with impeccable courtesy.\n\nTraders say you can tell the health of the whole Drift from the noise on the Exchange floor. Lately it has been very quiet in the accounting wing, and very busy in the auditors' offices."},
        {cs = "Sentinel Fleet Yard", tmpl = "Large Station", fac = "Concord", x = -159, y = -22, concord = true,
         flavor = "Sentinel Fleet Yard. This is a military facility. State your business or move along.",
         desc = "Concord fleet base. Warships come and go.",
         lore = "Where the Concord's tariffs become warships. Sentinel builds, refits and crews the patrol cruisers that keep the Arbiter Line watched and the Border paying. Battle groups muster here before deployment; the yard's slipways have not been empty since the Settlement War.\n\nCivilian traffic is tolerated, not welcomed. There is no shipwright for hire and no market to speak of, and the yard's traffic control has a famously short memory for courtesy and a long one for transponder codes."},
        {cs = "Concord Waypoint Galen", tmpl = "Small Station", fac = "Concord", x = -75, y = -52, concord = true,
         flavor = "Waypoint Galen, Arbiter Line checkpoint. Hold for transponder verification.",
         desc = "A customs checkpoint on the Arbiter Line between the Core and the Border.",
         lore = "The checkpoint takes its name from Doctor Imre Galen, a Concord field surgeon who ran a hospital out of this station during the Settlement War. Galen treated anyone who came through the airlock, Free Ship crews and Concord marines alike, and refused to keep a list of which was which. The Concord gave him a medal and, after he died, a station.\n\nToday Galen is a customs post on the Arbiter Line, logging every hull that passes between the Core and the Border. The Galen Medical Relief Fund still collects donations at the dock for Border clinics, and the Concord is quietly fond of the people who give to it."},
        {cs = "Concord Station Arbiter", tmpl = "Medium Station", fac = "Concord", x = -21, y = -27, concord = true,
         flavor = "Concord Station Arbiter, customs and patrol. Transmit your manifest.",
         desc = "Concord customs station, watching the Border trade lanes.",
         lore = "Arbiter is the Concord's tollgate on the Border. Its inspectors collect the 'transitional' tariffs set after the Settlement War, tariffs that were meant to last five years and are now in their twentieth, and its patrols stop freighters on the lanes to check that they have paid.\n\nThe station itself is all business: customs halls, holding bays, and a patrol wing that rotates out of Sentinel every few months. Crews with good standing get waved through with a stamp and a nod. Crews without it get to know the holding bays."},

        -- The Border (Independent)
        {cs = "Port Vesper", tmpl = "Large Station", fac = "Independent", x = 0, y = 0,
         shop = {"hull", "missiles", "repair", "engines", "beams", "hangar"},
         flavor = "Port Vesper traffic control. Mind the dock clamps, they bite.",
         desc = "A crowded independent trading post built around an old ore refinery.",
         lore = "Home port. When the ore ran out, the miners who built Vesper refused to leave, and their refinery grew into the busiest independent port in the Drift. It is neutral ground by long and stubborn tradition: Concord patrols, Rim traders and the occasional crew with a Corsair past all dock here, and the Dockmaster keeps the peace by knowing everyone's business better than they do.\n\nYour ship is berthed here, your name is on the dock roster, and the board in the concourse has kept freighter crews like yours flying since the war. Mind the dock clamps. They bite."},
        {cs = "Calder's Reach", tmpl = "Medium Station", fac = "Independent", x = -29, y = 18,
         shop = {"hull", "reactor", "beams"},
         flavor = "Calder's Reach. If you're not buying ore, you're in the way.",
         desc = "A refinery working the asteroids around the dead moon Shale.",
         lore = "Calder's Reach refines what is left of the dead moon Shale. The ore is low grade and the asteroids are crowded, but the refinery runs three shifts and the Foreman has never missed a quota. Outsiders who are not buying ore are tolerated, barely; the miners have long memories of Concord surveyors who came to 'assess' their claims.\n\nThe Reach makes the best hull plating in the Border, rolled from Shale steel and sold at miners' prices to anyone who asks politely."},
        {cs = "Tamsin Hollow", tmpl = "Small Station", fac = "Independent", x = -38, y = 47,
         shop = {"repair", "missiles"},
         flavor = "Tamsin Hollow. Fresh bread, honest prices, no Concord inspectors. Usually.",
         desc = "Agricultural depot orbiting Tamsin. Feeds half the Border.",
         lore = "Tamsin Hollow is the granary of the Border. The depot gathers grain and livestock from the farms of Tamsin below and ships it out to Vesper, Calder's Reach and every hungry station in between. Farmers and haulers fill the concourse at harvest, and the bakery on the lower deck is famous halfway to the Rim.\n\nTamsin remembers the war: the Concord blockade starved it for a winter. The farmers are polite to Concord inspectors, and somehow there is never one on duty when they need one."},
        {cs = "Greywater Depot", tmpl = "Small Station", fac = "Independent", x = 26, y = 36,
         shop = {"tubes", "missiles", "beams"},
         flavor = "Greywater Depot. Fuel, parts, and a bar with no windows.",
         desc = "A fuel depot on the lane south toward the Gauntlet.",
         lore = "The last fuel stop on the lane south toward the Gauntlet. Greywater sells fuel, munitions and parts to crews about to do something risky, and its bar has no windows because nobody who drinks there wants to look at the Gauntlet before they have to.\n\nEveryone passes through Greywater sooner or later, including people the Concord would very much like to find. The barkeep's rule is simple: no shooting inside, and no questions anyone would have to answer."},

        -- The Rim (Independent)
        {cs = "Halcyon Rest", tmpl = "Small Station", fac = "Independent", x = 42, y = -23,
         shop = {"shields", "sensors", "repair", "reactor", "probes"},
         flavor = "Halcyon Rest. Fuel, food, and no questions. Mostly.",
         desc = "A waystation clinging to the edge of the Shroud nebula.",
         lore = "A waystation on the edge of the Shroud, and the last bright light before the nebula swallows your sensors. Halcyon sells fuel, food and a bunk for the night to crews heading into the Shroud and to the ones who make it out again.\n\nThe station keeps a wall of names in its mess hall: ships that left Halcyon for the Shroud and never came back. Crews who return add a mark beside a name if they saw a wreck. Most names have no marks."},
        {cs = "Hob's Landing", tmpl = "Medium Station", fac = "Independent", x = 86, y = 44,
         -- The Drift's independent science and engineering port: everything Ostia Highport's
         -- yard fits, without asking for Concord papers.
         shop = {"sensors", "engines", "thrusters", "reactor", "shields", "probes", "hangar"},
         flavor = "Hob's Landing. Dock where you like, pay what you owe, settle disputes outside. The Works is on the lower ring.",
         desc = "The biggest town on the Rim, orbiting the dusty world Hob; home of the Hob Works.",
         lore = "The biggest town on the Rim, and the closest thing it has to a capital. Hob's Landing trades in cattle, ore and whatever else the dusty world of Hob below can sell, and its markets draw ranchers and prospectors from all over the Rim.\n\nIts pride is the Hob Works: a sprawl of labs, test bays and slipways on the station's lower ring, founded after the Settlement War by engineers and scientists who would not work for the Concord. The Works trains the Rim's engineers, and its yard fits the sensors, engines, thrusters and reactors that Concord yards will only sell to crews with the right papers. If a thing can be designed, built and made to work out here, it is built at the Works. Its chief engineer, Anton Marchetti, is barely thirty: a Free Ship engineer's son, orphaned by the war and raised in the Works' test bays.\n\nThe Sheriff keeps the peace, slowly, and never forgets a face. Disputes are settled outside, and debts are paid in full."},
        {cs = "Dustmote Salvage", tmpl = "Small Station", fac = "Independent", x = 104, y = -36,
         shop = {"beams", "tubes", "hull", "probes", "hangar"},
         flavor = "Dustmote Salvage. We buy anything. We sell everything. We ask nothing.",
         desc = "A scrapyard and black market. Half its stock fell off the back of a Concord freighter.",
         lore = "A scrapyard in a cloud of wreckage, and the Rim's open secret of a black market. Anything that can be unbolted, salvaged or quietly acquired ends up for sale at Dustmote eventually, and nobody asks where a Concord-issue part came from.\n\nThe yard is run by Thresh, who keeps the books, pays on time and knows which crews can keep their mouths shut. The best upgrades in the Drift can be found here, if you are not too particular about their previous owners."},
        {cs = "Saint Brennan's Mission", tmpl = "Small Station", fac = "Independent", x = 72, y = -62,
         flavor = "Saint Brennan's Mission. Whoever you are, whatever you've done, you're welcome here.",
         desc = "A clinic and shelter run by a quiet order. Neutral ground; even Corsairs leave it alone.",
         lore = "A clinic and shelter run by a quiet religious order, founded during the Settlement War to care for the wounded and the orphaned of both sides. The Sisters still take anyone who needs them, Border farmers, Concord deserters and wounded Corsairs alike, and even the Corsairs leave the Mission alone.\n\nThe Saint Brennan's Children's Fund cares for the orphans of the war's last bitter year, many of them grown now and working the Mission's clinic themselves. Donations are accepted when docked, and word of a generous crew travels fast among independents."},
        -- Added 2026-11-24 (the Holdout arc): a mining camp south of the Shroud, on the rocks at
        -- (78, 16); 6U clear of the Shroud's nebulae, in the Rim, not the Shroud region.
        {cs = "Breaker's Claim", tmpl = "Small Station", fac = "Independent", x = 80, y = 27,
         shop = {"repair"},
         flavor = "Breaker's Claim. Ore's for sale, the coffee isn't, and keep your guns pointed at the Shroud.",
         desc = "A mining camp breaking rock on the edge of the Shroud.",
         lore = "Breaker's Claim is a handful of rock crews working a cluster of asteroids just south of the Shroud. The ore is good and the claim is legal, filed at Hob's Landing and paid up every year, which counts for very little this close to the nebula. Foreman Ines Calloway runs the camp, keeps the books, and settles arguments with a cutting torch close at hand.\n\nThe Shroud Raiders come out of the fog every few months to take a cut. The miners have bolted cutting lasers to the hull and put a name on every crew that has helped them. The list is short."},
        {cs = "Lastchance Outpost", tmpl = "Small Station", fac = "Independent", x = 135, y = 65,
         shop = {"beams", "missiles"},
         flavor = "Lastchance Outpost. Last fuel before the Pale Sun. Turn back while you still can.",
         desc = "The last inhabited station before the Maw. The people here keep their guns loaded.",
         lore = "The last inhabited station before the Pale Sun and the Maw. Lastchance sells fuel, ammunition and advice, and the advice is always the same: turn back. Stationmaster Marit Sauvola runs it like a frontier fort, and the people here keep their guns loaded and their airlocks watched.\n\nNobody settles at Lastchance by accident. Some came to watch the Maw, some came to forget, and a few are waiting for someone who flew past the Pale Sun and has not come back yet."},

        -- Hostile
        {cs = "Blackwater", tmpl = "Medium Station", fac = "Corsairs", x = 55, y = 99,
         desc = "The Corsairs' haven. Fortified, mined, and full of stolen cargo."},
        {cs = "The Maw", tmpl = "Large Station", fac = "Hollow", x = 151, y = 114,
         desc = "Something was built here, out of other things. Hollow ships cluster around it like wasps."},
    },

    -- Named regions. The smallest region containing the ship wins.
    -- danger: 0 safe, 1 risky, 2 dangerous, 3 deadly
    regions = {
        {name = "the Concord Core", x = -136, y = -81, r = 66, danger = 0,   -- r 55 -> 66 (2026-11-22): takes in Sentinel Fleet Yard, moved 25U south
         desc = "The Core: Concord worlds around the white sun Lumen. Rich, safe, and watched."},
        {name = "the Arbiter Line", x = -62, y = -42, r = 53, danger = 0,   -- r 21 -> 53 (2026-11-18): more Concord space; edge 15U from Calder's Reach, 22U from Port Vesper
         desc = "The Arbiter Line, where Concord checkpoints watch traffic between the Core and the Border."},
        -- Added 2026-11-23: Concord space south of the Core and the Arbiter Line, closing the gap where they
        -- meet (around -110, -20) and reaching nearly to the Cinder Fields (~3U short). Bigger than the Core
        -- (72 vs 66), so where they overlap the Core wins (smallest region): Sentinel Fleet Yard stays Core.
        {name = "the Escrow Marches", x = -155, y = 32, r = 72, danger = 0,
         desc = "The Escrow Marches: a buffer the Concord holds 'in trust' between the Core and the Border. Checkpoints and patrols, like the Arbiter Line."},
        {name = "Vesper Drift", x = 8, y = -5, r = 20, danger = 0,
         desc = "Vesper Drift: busy lanes, loose rock, and Port Vesper at the centre of it all."},
        {name = "Calder's Reach", x = -31, y = 21, r = 14, danger = 0,
         desc = "Calder's Reach: asteroid mining around the dead moon Shale. Watch the rocks."},
        {name = "the Cinder Fields", x = -58, y = 57, r = 25, danger = 0,
         desc = "The Cinder Fields: farming worlds under a cold red sun."},
        {name = "Greywater", x = 26, y = 36, r = 12, danger = 0,
         desc = "Greywater: a fuel stop on the edge of the Gauntlet."},
        {name = "the Gauntlet", x = 23, y = 69, r = 29, danger = 1,
         desc = "The Gauntlet: an asteroid belt where Corsair crews wait for freighters. Rich pickings, if you can keep them."},
        {name = "Blackwater Reach", x = 55, y = 99, r = 21, danger = 2,
         desc = "Blackwater Reach: the Corsairs' home, wrapped in dark nebula and minefields."},
        {name = "the Shroud", x = 68, y = -8, r = 34, danger = 0,
         desc = "The Shroud: a vast nebula where sensors fail and ships go missing. Spacers tell stories."},
        {name = "Halcyon Rest", x = 42, y = -23, r = 9, danger = 0,
         desc = "Halcyon Rest, a waystation at the edge of the Shroud."},
        {name = "the Deep Shroud", x = 156, y = -29, r = 44, danger = 1,
         desc = "The Deep Shroud. Uncharted. Your sensors pick up tones that aren't quite noise."},
        {name = "the Rim", x = 99, y = 21, r = 57, danger = 0,
         desc = "The Rim: frontier worlds, long lanes, and law that arrives late or not at all."},
        {name = "Saint Brennan's", x = 72, y = -62, r = 9, danger = 0,
         desc = "Saint Brennan's Mission: neutral ground. Even Corsairs keep the peace here."},
        {name = "Dustmote", x = 104, y = -36, r = 12, danger = 0,
         desc = "Dustmote: a scrapyard in a cloud of wreckage. Everything here is for sale."},
        {name = "Hob's Landing", x = 88, y = 47, r = 14, danger = 0,
         desc = "Hob's Landing, the biggest town on the Rim."},
        {name = "the Boneyard", x = 36, y = -96, r = 29, danger = 2,
         desc = "The Boneyard: the Settlement War battlefield around dead Ashgrave. Wrecks everywhere, and the drones never stopped fighting."},
        {name = "the Maw", x = 156, y = 109, r = 39, danger = 3,
         desc = "The Maw. Hollow space. Nobody comes back from here in a ship like yours."},
        -- Boundary anchors: define the edge of charted space (~200U beyond the core verse).
        -- Too far for normal traffic; reserved for long-range missions and future content.
        {name = "the Outer Dark",  x = -391, y = -336, r = 1, danger = 0,
         desc = "Past the edge of the charts. Nothing here but silence and distance."},
        {name = "the Far Reach",   x =  400, y = -336, r = 1, danger = 0,
         desc = "Past the edge of the charts. Nothing here but silence and distance."},
        {name = "the Deep Black",  x = -391, y =  348, r = 1, danger = 0,
         desc = "Past the edge of the charts. Nothing here but silence and distance."},
        {name = "the Long Dark",   x =  400, y =  348, r = 1, danger = 0,
         desc = "Past the edge of the charts. Nothing here but silence and distance."},
    },

    nebula_fields = {
        {x = 68, y = -8, r = 31, count = 26},     -- the Shroud
        {x = 156, y = -29, r = 42, count = 30},   -- the Deep Shroud
        {x = 55, y = 99, r = 17, count = 9},      -- the Veil around Blackwater
        {x = 36, y = -96, r = 23, count = 6},     -- Boneyard smoke
        {x = -58, y = 26, r = 13, count = 3},     -- border pockets
        {x = 20, y = 16, r = 10, count = 2},
        {x = -98, y = -20, r = 13, count = 3},
        -- Cover southeast of the Port Vesper → Dustmote run (once the witness_nebula extension). Keep these last:
        -- the nebulae are placed in this order from the map's seed, so the map stays the same.
        {x = 65, y = -30, r = 8, count = 12},     -- southeast of the midpoint
        {x = 80, y = -45, r = 10, count = 15},    -- deeper southeast, near Dustmote
        {x = 50, y = -35, r = 6, count = 8},      -- south of the route
    },

    -- Asteroid fields: kind = "blob" (around a point) or "belt" (along a line)
    asteroid_fields = {
        {kind = "blob", x = -31, y = 23, r = 12, count = 60, visual = 40},              -- Calder's Reach
        {kind = "belt", x1 = -13, y1 = 60, x2 = 62, y2 = 75, width = 8, count = 150, visual = 80},  -- the Gauntlet
        {kind = "blob", x = 104, y = -36, r = 9, count = 35, visual = 30},              -- Dustmote debris
        {kind = "blob", x = 36, y = -96, r = 23, count = 45, visual = 30},             -- Boneyard debris
        {kind = "blob", x = 156, y = 109, r = 29, count = 70, visual = 40},             -- the Maw
        {kind = "belt", x1 = 8, y1 = -21, x2 = 29, y2 = 5, width = 4, count = 25, visual = 30},    -- Vesper Drift
        {kind = "blob", x = -91, y = 6, r = 10, count = 25, visual = 15},
        {kind = "blob", x = 125, y = 78, r = 10, count = 25, visual = 15},
        {kind = "blob", x = 78, y = 16, r = 8, count = 18, visual = 10},
        -- Added 2026-11-24: rocks circling the Deep Shroud's black hole (177, -52), outside its 5U
        -- pull. A turn takes `period` s at r1 (about 3.7U a minute), longer further out.
        {kind = "ring", x = 177, y = -52, r1 = 7, r2 = 13, count = 40, visual = 30, period = 720},
    },

    -- Garrisons hold a location (orderDefendLocation) and don't wander.
    garrisons = {
        -- The Gauntlet: Corsair ambush packs (beatable early, with care)
        {fac = "Corsairs", x = 5, y = 64, ships = {"MT52 Hornet", "Adder MK5"}, callsigns = {"Short Change", "Cold Feet"}},
        {fac = "Corsairs", x = 29, y = 73, ships = {"Adder MK5", "Adder MK5"}, callsigns = {"Easy Money", "Pay Day"}},
        {fac = "Corsairs", x = 49, y = 69, ships = {"MT52 Hornet", "MT52 Hornet", "Adder MK5"},
         callsigns = {"Small Mercy", "Fool's Gold", "Rain Check"}},
        -- Blackwater Reach: needs a few upgrades
        {fac = "Corsairs", x = 55, y = 91, ships = {"Phobos T3", "Adder MK5", "Adder MK5"}, role = "port",
         callsigns = {"Front Door", "Long Shadow", "Steady Hand"}},   -- on the northern approach
        -- South-east, inside the ring (5.8U out). At (62, 104) the post was 8.6U out, against the 9U
        -- mine ring: two of its ships started within 0.3U of the mines and one died at spawn.
        {fac = "Corsairs", x = 60, y = 102, ships = {"Phobos T3", "Piranha F12", "MT52 Hornet"}, role = "port",
         callsigns = {"Back Door", "Night Owl", "Slow Burn"}},
        -- The Boneyard: relic war drones
        {fac = "Relic", x = 23, y = -86, ships = {"WX-Lindworm", "WX-Lindworm", "WX-Lindworm"}},
        {fac = "Relic", x = 47, y = -104, ships = {"Stalker Q7", "WX-Lindworm"}},
        {fac = "Relic", x = 34, y = -117, ships = {"Stalker R7", "Stalker Q7"}},
        {fac = "Relic", x = 39, y = -88, ships = {"Defense platform"}},
        -- The Maw: Hollow. Deadly without a heavily upgraded ship.
        {fac = "Hollow", x = 151, y = 107, ships = {"Atlantis X23", "Stalker R7", "Stalker R7"}},
        {fac = "Hollow", x = 138, y = 94, ships = {"Phobos T3", "Phobos T3", "Nirvana R5"}},
        {fac = "Hollow", x = 166, y = 120, ships = {"Starhammer II", "Fiend G4", "Ranus U"}},
        {fac = "Hollow", x = 143, y = 117, ships = {"Defense platform"}},
        {fac = "Hollow", x = 159, y = 101, ships = {"Defense platform"}},
        -- The Kittiwake (PSC-0417): the Pale Sun colony tender Marit Sauvola's parents stayed aboard,
        -- deep on the Maw's far side from Lastchance (the List arc ends when the crew scans it).
        {fac = "Hollow", x = 170, y = 136, ships = {"Phobos T3"}, callsign = "PSC-0417"},
        -- Concord lane pickets (neutral to the crew unless a session says otherwise): not tied to
        -- a port. beat_u: they walk a slow beat of this radius round their post, pausing at each
        -- corner (world/defenders.lua); callsigns name every ship of the group in order.
        {fac = "Concord", x = -70, y = -39, ships = {"Phobos M3"}, callsign = "CPV Vigilant", beat_u = 4},
        {fac = "Concord", x = -55, y = -57, ships = {"Phobos M3"}, callsign = "CPV Temperance", beat_u = 4},
        {fac = "Concord", x = -130, y = -86, ships = {"Atlantis X23", "Phobos M3"},
         callsigns = {"CNS Lawgiver", "CPV Forbearance"}, beat_u = 4},
        -- Watchers in the Deep Shroud (neutral, silent)
        {fac = "Unknown", x = 166, y = -23, ships = {"Stalker Q7"}, idle = true},
        {fac = "Unknown", x = 140, y = -49, ships = {"Stalker Q7"}, idle = true},
    },

    -- Minefields: rings with gaps, the ways in. gaps = {{angle, width}, ...} in degrees (0 = up,
    -- clockwise), or a single gap_angle / gap_width.
    minefields = {
        -- Blackwater: in from the north, and out to the west (where the Corsairs' raids go: their
        -- ships start west of the station and cross the ring at about 282 degrees).
        {x = 55, y = 99, r = 9, count = 26, gaps = {{0, 50}, {270, 50}}},
        {x = 151, y = 114, r = 12, count = 34, gap_angle = 300, gap_width = 40},
    },

    -- Gun platforms (ragtag/world/shared/platforms.lua, contributed by Kuri148): Settlement War guns still
    -- standing in the Boneyard, Relic like its drones, so they fire on any crew in range. Kept well
    -- away from the Ashgrave Annex (43, -104; over 25U), its fight and the rescue pod (22, -72).
    -- kind "barrage" (3-shell fan) or "lance" (one stream); max_range in U (default 6).
    gun_platforms = {
        {kind = "lance",   fac = "Relic", x = 12, y = -95,  max_range = 7},   -- the Boneyard's west edge
        {kind = "barrage", fac = "Relic", x = 18, y = -110},                  -- north-west, among the wrecks
        {kind = "lance",   fac = "Relic", x = 48, y = -76,  max_range = 7},   -- south-east edge
    },

    -- Hazards
    hazards = {
        {kind = "blackhole", x = 177, y = -52},
        {kind = "wormhole", x = 172, y = -3, tx = 130, ty = 83,
         desc = "A spatial rift. Its far end reads like Hollow space."},
    },

    -- Wrecks: scanning one fully reveals salvage nearby (once per session).
    wreck_fields = {
        {x = 36, y = -96, r = 21, count = 12, tier = 2, templates = {"Atlantis X23", "Starhammer II", "Phobos T3", "Nirvana R5", "Stalker R7"},
         names = {"CWS Bulwark", "Free Ship Defiance", "CWS Morningside", "Free Ship Hollis", "CWS Anvil", "Free Ship Tallow",
                  "CWS Equity", "Free Ship Long Odds", "CWS Clarion", "Free Ship Harrow", "CWS Mercy", "Free Ship Whistler"},
         desc = "Settlement War wreck, {name}. Scorched hull, reactor cold for twenty years."},
        {x = 113, y = -46, r = 5, count = 4, tier = 0, templates = {"Goods Freighter 3", "Tug", "Flavia"},
         names = {"Hulk 7", "Hulk 12", "Hulk 19", "Hulk 23"},
         desc = "A stripped hull in the Dustmote yard, {name}. Somebody might have missed something."},
        {x = 146, y = -21, r = 26, count = 3, tier = 1, templates = {"Flavia", "Tug", "Personnel Freighter 2"},
         names = {"Penny Dreadful", "Calloway's Luck", "Seventh Son"},
         desc = "Missing freighter {name}. Logged lost in the Shroud. The airlock is open."},
    },

    -- Salvage clusters. tier: 0 safe, 1 risky, 2 dangerous, 3 deadly
    salvage = {
        {x = 12, y = -13, tier = 0}, {x = -23, y = 32, tier = 0}, {x = -55, y = 39, tier = 0}, {x = 34, y = 18, tier = 0},
        {x = 57, y = -39, tier = 0}, {x = 81, y = -18, tier = 0}, {x = 91, y = 3, tier = 0}, {x = 112, y = -47, tier = 0},
        {x = 75, y = 62, tier = 0}, {x = -81, y = -26, tier = 0}, {x = 18, y = -42, tier = 0}, {x = 125, y = 29, tier = 0},
        {x = 3, y = 68, tier = 1}, {x = 29, y = 65, tier = 1}, {x = 52, y = 74, tier = 1},
        {x = 146, y = -39, tier = 1}, {x = 164, y = -10, tier = 1},
        {x = 49, y = 91, tier = 2}, {x = 62, y = 107, tier = 2},
        {x = 26, y = -91, tier = 2}, {x = 44, y = -109, tier = 2}, {x = 34, y = -81, tier = 2},
        {x = 146, y = 104, tier = 3}, {x = 161, y = 120, tier = 3}, {x = 135, y = 96, tier = 3},
    },

    -- Freight routes. Transports dock, linger, then fly to another station on their route.
    routes = {
        {id = "core", fac = "Concord", count = 4,
         stations = {"Ostia Highport", "Lumen Exchange", "Sentinel Fleet Yard", "Concord Waypoint Galen", "Concord Station Arbiter", "Port Vesper"},
         names = {"CTS Provision", "CTS Steadfast", "CTS Tribute", "CTS Ordinance", "CTS Plenty", "CTS Accord",
                  "CTS Abundance", "CTS Dividend", "CTS Revenue", "CTS Surplus", "CTS Endowment", "CTS Largesse",
                  "CTS Harvest", "CTS Commonweal", "CTS Prosperity"}},
        {id = "border", fac = "Independent", count = 6,
         stations = {"Port Vesper", "Calder's Reach", "Tamsin Hollow", "Greywater Depot", "Halcyon Rest", "Concord Station Arbiter"},
         names = {"Tin Kettle", "Molly Brannock", "Slow Dancer", "Three Wishes", "Bad Penny", "Good Intentions", "Iron Mule", "Halfmoon Rose",
                  "Dusty Rose", "Fair Shake", "Ma's Pride", "Gravy Train", "Peach Fuzz", "Copper Kettle", "Busy Bee",
                  "Plain Jane", "Mule Train"}},
        {id = "rim", fac = "Independent", count = 5,
         stations = {"Halcyon Rest", "Hob's Landing", "Dustmote Salvage", "Saint Brennan's Mission", "Lastchance Outpost", "Greywater Depot"},
         names = {"Borrowed Time", "Hardscrabble", "Pilgrim's Due", "Dandelion", "Old Faithful", "Kettle Black", "Cassowary",
                  "Far Horizon", "Saddleback", "Coyote Moon", "Tumbledown", "Lonesome Pine", "Rattlesnake", "Thistle",
                  "Burnt Toast", "Hob Nob"}},
    },

    rumors = {
        "Corsairs are working the Gauntlet again. Three crews, maybe four. Go round, or go fast.",
"The Boneyard drones are still shooting at a war that ended twenty years ago. There's good salvage between the wrecks, if you're quick.",
        "Freighter came back from beyond Lastchance with half her crew. Wouldn't say what they saw. Wouldn't say anything.",
        "There's a rift somewhere deep in the Shroud. Ships go in. I've never heard of one coming out where it went in.",
        "Concord's tightening the Arbiter Line. They're checking manifests twice now.",
        "Blackwater's sitting on a fortune in stolen cargo. Of course, so are its minefields.",
        "The Hob Works at Hob's Landing will fit anything Ostia's yard sells, no Concord papers asked. Bring credits.",
        "If you see red running lights out past Lastchance, you didn't see them. Turn around. Don't hail.",
        "Folk on Tamsin say the Shroud hums at night. Folk on Tamsin say a lot of things.",
        "Calder's Reach pays bonuses for hull plating installs this month. Miners know armour.",
        "Somebody saw a ship with no transponder near Corvid. Just sat there. Watching.",
        "If Concord's chasing you toward Dustmote, there's nebula to the southeast. Might give you an edge.",
    },

})
