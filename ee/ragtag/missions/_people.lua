-- ee/ragtag/missions/_people.lua
-- The story's people: their Science DB profiles (People), registered with SCIDB.defineProfile. Loaded by
-- missions.lua before the arcs. The Science DB plugin (world/sciencedb.lua) knows no story: it shows a
-- profile once an arc has met the person (SCIDB.meet). Profiles stay here, not in one arc, because most
-- people appear in several arcs (Thresh, Rezkov, Kael, Quill...).
--
-- Deliberately character sketches: what a person is like, not what they will do later. Each has a
-- portrait (`image`), made from tools/portraits/portraits.json, whose `look` is how the person appears.

SCIDB.defineProfile("thresh_profile", {
    who  = "thresh",
    image = "ragtag/img/people/thresh.png",   -- tools/make_portraits.py
    name = "Thresh",
    desc = "Proprietor of Dustmote Salvage, and the usual way to reach people who don't answer " ..
           "hails.\n\n" ..
           "Runs the yard's books, its lines out to the Rim, and a steady trade in work that " ..
           "never reaches the posted boards. Dry, sparing with words, and careful about " ..
           "what he is asked and by whom. He pays on time and expects the same discretion " ..
           "in return.\n\n" ..
           "Known to act for an associate he has never named in public. Nobody in the Drift " ..
           "can say how long he has worked for them, or whether he is the one who chose it.",
    kv = {["Role"] = "Fixer, Dustmote Salvage", ["Works for"] = "An unnamed associate",
          ["Manner"] = "Dry, discreet, punctual", ["Standing"] = "Pays on time"},
})

SCIDB.defineProfile("rezkov_profile", {
    who  = "rezkov",
    image = "ragtag/img/people/rezkov.png",   -- tools/make_portraits.py
    name = "Orlan Rezkov",
    desc = "Independent operator, and the head of a small network of couriers, salvagers and " ..
           "informants working the lanes around Dustmote.\n\n" ..
           "Keeps a station in a nebula cloud that is hard to find and harder to find twice: " ..
           "it is not always where it was. Does business in person, and has no patience for " ..
           "go-betweens other than the one he trusts. Said to remember everything anyone " ..
           "has ever said to him, and to hold a grudge exactly as long as the memory lasts.\n\n" ..
           "Concord patrols have never been seen to trouble his people, and he is careful " ..
           "to keep it that way.",
    kv = {["Role"] = "Independent operator", ["Base"] = "Nebula station near Dustmote",
          ["Method"] = "In person, no go-betweens", ["Memory"] = "Total"},
})

SCIDB.defineProfile("reva_profile", {
    who  = "reva",
    image = "ragtag/img/people/reva.png",   -- tools/make_portraits.py
    name = "Reva Okonkwo",
    desc = "Quartermaster of Blackwater, which in practice means she runs it.\n\n" ..
           "Served as a gunnery chief on Free Ship cruisers in the Settlement War and was still " ..
           "at her station when the surrender order came through. She did not surrender; she " ..
           "took her crew and two damaged hulls into the Gauntlet instead, and most of " ..
           "Blackwater's first families came with her.\n\n" ..
           "Keeps the books, the guns and the peace among people who do not like being told " ..
           "what to do. Blunt, fair, and slow to trust anyone flying a clean transponder. " ..
           "Her crews follow her because she has never once asked them to do something she " ..
           "would not do first.",
    kv = {["Role"] = "Quartermaster, Blackwater", ["War record"] = "Free Ship gunnery chief",
          ["Manner"] = "Blunt, fair, wary", ["Known for"] = "Never asks what she won't do"},
})

SCIDB.defineProfile("kael_profile", {
    who  = "kael",
    image = "ragtag/img/people/kael.png",   -- tools/make_portraits.py
    name = "Commander Kael",
    desc = "Concord Intelligence, Special Operations Investigations.\n\n" ..
           "Flew for the Concord in the Settlement War, and was one of a handful of officers " ..
           "who put their doubts about their orders in writing. She was not punished; she was " ..
           "moved. After the war she transferred to special-operations investigation, where she " ..
           "has spent twenty years following the gaps in the official record.\n\n" ..
           "Colleagues describe her as patient, precise and unwilling to let a file close. " ..
           "She commands CWS Meridian with a small, steady crew who are said to follow her " ..
           "without needing to be told twice, and she is considered one of Concord " ..
           "Intelligence's most capable field officers. She does not bluff.",
    kv = {["Service"] = "Concord Intelligence", ["War record"] = "Settlement War fighter pilot",
          ["Current post"] = "Special Ops Investigations", ["Vessel"] = "CWS Meridian",
          ["Reputation"] = "Asks what nobody else will"},
})

-- Kael's deputy: met in The Broadcast only when Kael is dead (kael_alive false).
SCIDB.defineProfile("haddad_profile", {
    who  = "haddad",
    image = "ragtag/img/people/haddad.png",   -- tools/make_portraits.py
    name = "Lt. Commander Noor Haddad",
    desc = "Concord Intelligence, Special Operations Investigations.\n\n" ..
           "Commander Kael's analyst and deputy for eight years, and the keeper of her files. A desk " ..
           "officer, not a pilot, with a reputation for reading everything twice.\n\n" ..
           "Since the loss of CWS Meridian she has been moved to a records post and is, by her own " ..
           "account, being watched. Kael never sailed without leaving a copy of her files with someone " ..
           "she trusted. She left them with Haddad.",
    kv = {["Service"] = "Concord Intelligence", ["Post"] = "Records (reassigned)",
          ["Formerly"] = "Deputy to Cmdr. Kael", ["Reputation"] = "Reads everything twice"},
})

SCIDB.defineProfile("quill_profile", {
    who  = "quill",
    image = "ragtag/img/people/quill.png",   -- tools/make_portraits.py
    name = "Dr. Mara Quill",
    desc = "Former senior researcher at the Ashgrave Annex, now working out of the Hob Works at " ..
           "Hob's Landing.\n\n" ..
           "Worked on the Concord's Phase II reversal program until it was shut down, and was one " ..
           "of four Annex staff who escaped the Boneyard in a lifeboat. Precise, tired, and " ..
           "stubborn in the way of someone who has decided a thing will get done whatever it " ..
           "costs her.\n\n" ..
           "Speaks for the survivors, and for the people she believes the Concord abandoned in " ..
           "the Maw.",
    kv = {["Role"] = "Researcher, the Hob Works", ["Formerly"] = "Ashgrave Annex",
          ["Field"] = "Phase II reversal", ["Manner"] = "Precise, relentless"},
})

SCIDB.defineProfile("varga_profile", {
    who  = "varga",
    image = "ragtag/img/people/varga.png",   -- tools/make_portraits.py
    name = "Dr. Nell Varga",
    desc = "The doctor at Tamsin Hollow, the farm depot that feeds half the Border.\n\n" ..
           "Keeps the depot's crews alive on a clinic budget and a lot of stubbornness. Applies through " ..
           "the proper channels first, every time, and keeps the paperwork to prove she did. When the " ..
           "channels fail, she stops waiting for them.",
    kv = {["Role"] = "Doctor, Tamsin Hollow", ["Manner"] = "Tired, direct, kind",
          ["Known for"] = "Never giving up a patient"},
})

SCIDB.defineProfile("calloway_profile", {
    who  = "calloway",
    image = "ragtag/img/people/calloway.png",   -- tools/make_portraits.py
    name = "Ines Calloway",
    desc = "Foreman of Breaker's Claim, the mining camp on the southern edge of the Shroud.\n\n" ..
           "Worked other people's claims for twenty years before she filed her own. Pays her crews " ..
           "first and herself last, keeps the claim's papers in order, and has run off two raider " ..
           "crews with nothing but cutting lasers and bad language. Doesn't ask for help often. " ..
           "Remembers who gave it.",
    kv = {["Role"] = "Foreman, Breaker's Claim", ["Manner"] = "Gruff, fair, unafraid",
          ["Known for"] = "Never giving up the claim"},
})

SCIDB.defineProfile("ostrander_profile", {
    who  = "ostrander",
    image = "ragtag/img/people/ostrander.png",   -- tools/make_portraits.py
    name = "Bram Ostrander",
    desc = "Foreman of Calder's Reach, the refinery working the asteroids round the dead moon Shale.\n\n" ..
           "Has run three shifts a day for thirty years and never missed a quota. Keeps the Reach's " ..
           "accounts himself, to the last credit, because he remembers the Concord surveyors who came " ..
           "to 'assess' the miners' claims. Tolerates outsiders who aren't buying ore, barely. Pays his " ..
           "debts, and expects the same.",
    kv = {["Role"] = "Foreman, Calder's Reach", ["Manner"] = "Blunt, exact, stubborn",
          ["Known for"] = "Never missing a quota"},
})

SCIDB.defineProfile("marchetti_profile", {
    who  = "marchetti",
    image = "ragtag/img/people/marchetti.png",   -- tools/make_portraits.py
    name = "Anton Marchetti",
    desc = "Chief engineer of the Hob Works at Hob's Landing, and young for it.\n\n" ..
           "His father, an engineer on the Free Ships, was killed in the last year of the Settlement " ..
           "War. The Works took the boy in, and he grew up in its test bays. He runs the yard now: " ..
           "builds things other yards say cannot be built, usually on time and rarely on budget. " ..
           "Talks fast, swears in three languages, and treats his crew like family. He has never " ..
           "worked for the Concord, and never will.",
    kv = {["Role"] = "Chief engineer, Hob Works", ["Age"] = "About thirty",
          ["Father"] = "Killed in the war",
          ["Manner"] = "Fast, blunt, warm", ["Known for"] = "Building the impossible"},
})

-- Met in the List arc (missions/list.lua: she offers the first job at Lastchance).
SCIDB.defineProfile("sauvola_profile", {
    who  = "sauvola",
    image = "ragtag/img/people/sauvola.png",   -- tools/make_portraits.py
    name = "Marit Sauvola",
    desc = "Stationmaster of Lastchance Outpost, the last inhabited station before the Maw.\n\n" ..
           "Twenty years ago she was sixteen, on the last shuttle out of the Pale Sun before it went " ..
           "quiet. Her parents, Ilse and Tomas, stayed aboard the colony tender Kittiwake (registry " ..
           "PSC-0417) to get the last families out. The Kittiwake is in no wreck report.\n\n" ..
           "She runs the outpost like a frontier fort, tells every crew to turn back, and keeps a list: " ..
           "the registry of every Hollow ship anyone has ever brought her, matched one by one against " ..
           "the Pale Sun's colony rolls.",
    kv = {["Role"] = "Stationmaster, Lastchance", ["From"] = "The Pale Sun colonies",
          ["Looking for"] = "The Kittiwake, PSC-0417", ["Manner"] = "Dry, guarded, relentless"},
})

-- The finale's villain, seeded from session one (rumors, news, the Hob Works convoy). A public figure: known from
-- the start (known = true: the crew knows the face from the newsfeeds), and his entry changes once the Road to
-- Ostia is won (later). The portrait's look: tools/portraits/portraits.json ("vane").
SCIDB.defineProfile("vane_profile", {
    who   = "vane",
    known = true,
    image = "ragtag/img/people/vane.png",   -- tools/make_portraits.py (scaled from the user's image, 2026-12-10)
    name  = "Marshal Irenaeus Vane",
    desc  = "Marshal of the Fleet and head of Fleet Command, at Ostia.\n\n"
        .. "Commanded the Concord line at Ashgrave in the Settlement War, and has never said what happened there. "
        .. "Picks every escort captain himself, and wins the arguments in the Senate he doesn't simply ignore. He "
        .. "wanted the tariff collectors armed. They are.\n\n"
        .. "In his own words, the Border \"isn't a frontier. It's unfinished business.\" The Core cheers him. Border "
        .. "spacers spit when they hear his name.",
    kv = {["Rank"] = "Marshal of the Fleet", ["Post"] = "Fleet Command, Ostia",
          ["War record"] = "Commanded at Ashgrave", ["Known for"] = "\"Unfinished business\""},
    later = {
        when = function() return RT.flag("ostia_arc_done") == "victory" end,
        desc = "Marshal of the Fleet and head of Fleet Command, to the end.\n\n"
            .. "When the broadcast split the Concord, Vane held Ostia for the old order and called the Republic "
            .. "mutineers. He did not turn and he did not surrender. He died aboard his flagship, CNS Sovereign "
            .. "Will, when the Republic took Ostia.\n\n"
            .. "The Core is divided on how to remember him. The Border is not.",
        kv = {["Rank"] = "Marshal of the Fleet", ["Status"] = "Deceased", ["Last command"] = "CNS Sovereign Will",
              ["Died"] = "The fall of Ostia", ["Known for"] = "\"Unfinished business\""},
    },
})

-- The Twelve Fragments (missions/fragments.lua): met at Ostia Highport after the Road to Ostia. The portrait's
-- look: tools/portraits/portraits.json ("lisk").
SCIDB.defineProfile("lisk_profile", {
    who   = "lisk",
    image = "ragtag/img/people/lisk.png",   -- from the user's image, 2026-12-14
    name  = "Professor Teodora Lisk",
    desc  = "Professor of astrophysics at the Academy of Ostia, on Ostia Highport's upper rings.\n\n"
        .. "Twenty years ago she led a survey of gravimetric anomalies at the edges of the Drift. The Concord classified "
        .. "it, took her charts and gave her a chair and a cold room in the archives instead. She kept one thing the "
        .. "Concord never knew she had: a fragment of something nobody made.\n\n"
        .. "Brisk, kind, and impatient with anyone who has not read the paper. The Republic opened her archive.",
    kv = {["Post"] = "Academy of Ostia", ["Field"] = "Gravimetry", ["Known for"] = "The classified survey"},
})

-- The Crossing (missions/crossing.lua): met at Halcyon Rest. The portrait's look: tools/portraits/portraits.json
-- ("marrow").
SCIDB.defineProfile("marrow_profile", {
    who   = "marrow",
    image = "ragtag/img/people/marrow.png",   -- from the user's image, 2026-12-22 (make_portraits.py --import)
    name  = "Dr. Ilse Marrow",
    desc  = "Naturalist, living on and off at Halcyon Rest for twenty-two years.\n\n"
        .. "She came out to the Shroud's edge on a two-year grant to study the leviathans and never left. Her tallies of "
        .. "the crossings, kept by hand in a stack of pads, are the only long record anyone has of them; the mess hall "
        .. "keeps her a table by the window.\n\n"
        .. "Patient, warm, and fierce about her animals. She has no ship and no money, and she has outlasted everyone "
        .. "who told her the leviathans were a spacer's story.",
    kv = {["Field"] = "Leviathans", ["Based at"] = "Halcyon Rest", ["Known for"] = "22 years of tallies"},
})

-- The Lone Survivor (missions/survivor.lua): taken off a derelict in the Rim.
SCIDB.defineProfile("sloane_profile", {
    who   = "sloane",
    image = "ragtag/img/people/sloane.png",   -- tools/make_portraits.py
    name  = "Jarek Sloane",
    desc  = "The only survivor of the freighter Meridian Lark, found adrift in the Rim between Hob's Landing and "
        .. "Lastchance.\n\n"
        .. "Thin, quick, easy to like. He tells his story well: raiders, a hull breach, a sealed compartment and a long "
        .. "wait in the dark. He laughs at his own bad luck and remembers everyone's name.\n\n"
        .. "He says he is from Tamsin Hollow, and that his sister is waiting for him there.",
    kv = {["Found"] = "The Meridian Lark, adrift", ["From"] = "Tamsin Hollow (he says)", ["Manner"] = "Charming"},
    -- After Rigged (missions/rigged.lua): the Pit.
    later = {
        when = function() return RT.flag("rigged_arc_done") ~= nil end,
        desc = "Found adrift on the Meridian Lark, which he had scuttled himself; took the Finch and every credit "
            .. "aboard before the crew of the Magpie caught up with him.\n\n"
            .. "Out of Hob's Landing's lockup within weeks, paying the marshals in forged tokens. Turned up at the Pit "
            .. "aboard a yacht, the Sure Thing, offering a crew three times the purse to throw a bout, with his own "
            .. "money on the same book against them, and the Lady Fortune syndicate's stake too. Left by jump drive, "
            .. "no flight plan filed, owing the syndicate a fortune.\n\n"
            .. "Thin, quick, easy to like. Remembers everyone's name. Never pays.",
        kv = {["Found"] = "The Meridian Lark, adrift", ["Last seen"] = "The Pit, jumping out", ["Manner"] = "Charming",
              ["Warrants"] = "Hob's Landing: fraud, theft, escape", ["Owes"] = "The Lady Fortune syndicate"},
    },
})

-- Old saves recorded profiles as "<key>_known"; those meetings all happened in the Rezkov arc. Run before
-- every sync (SCIDB.onSync), so an old save's people come back.
SCIDB.onSync(function()
    for key, p in pairs(SCIDB.PROFILES) do
        if RT.flag(key .. "_known") then
            RT.flag("rezkov_met_" .. p.who, true)
            RT.clearFlag(key .. "_known")
        end
    end
end)
