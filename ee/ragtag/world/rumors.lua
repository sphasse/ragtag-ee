-- ee/ragtag/world/rumors.lua
-- Unified rumors system: background lore pool + injectable high-priority rumors.
--
-- Background pool (priority 0): 100+ strings, cycle through all before repeating.
--   Subject to per-source cooldown (RUMORS.COOLDOWN_SECONDS).
--
-- Injected rumors: added by missions/plugins via RUMORS.add().
--   Persist until explicitly removed with RUMORS.remove() or RUMORS.removeCategory().
--
-- How one "any news?" is answered:
--   priority >= 5 HOOK   actionable quest leads (use 5): a story arc's way in. Told on RUMORS.HOOK_CHANCE of
--                        asks (30%: the user, 2026-12-14, "more open world play"), cooldown or not; the
--                        highest priority wins, equal-priority hooks from different arcs are mixed so the
--                        crew hears all of them. The other asks go on as if there were no hook.
--   otherwise, once the asker's cooldown is up, a TIER is drawn by its weight (RUMORS.TIER_WEIGHTS)
--   among the tiers that have something to tell at that port, then a rumor in it (unheard ones
--   first: each is heard once before any repeats). The weight is the tier's, not its rumors': how
--   many rumors a tier holds (or how big the background pool is) does not change the odds.
--     4  LEAD        21  a side mission's way in that should be heard soon (The List)
--     3  NEWS        13  what follows an arc's outcome (AFTERMATH; each line told once, then gone)
--     2  SEED         8  an arc's foreshadowing while it waits for its trigger
--     1  FLAVOR       2  always-on color, about 1 ask in 5 against the background (the Pit)
--     0  BACKGROUND   8  the pool (and any rumor added at priority 0)
--   e.g. seeds and the background only: a seed 8/16 = 50% of asks; a lead and the background: 21/29.
--
-- API:
--   RUMORS.add({id, text, priority, faction, category, once, on_heard})  -- returns the id
--     id: optional fixed id (else assigned); on_heard: called each time it is told
--   RUMORS.remove(id)                                -- remove one rumor
--   RUMORS.removeCategory(category)                  -- remove all in a category
--   RUMORS.get(callsign, source_faction)             -- call from comms handlers

RUMORS = RUMORS or {}

-- ─── Background pool ──────────────────────────────────────────────────────────

RUMORS.pool = {
    -- General trade & economy (18; the food-shortage talk is the Maw arc's M.chatter, gone once the Pale Sun wakes)
    "Fuel hauler rates are up 15% this quarter. Someone's squeezing the margins.",
    "Port Vesper's been turning away ore shipments. Storage is full and prices are tanking.",
    "Heard Lumen Exchange is buying hull plating at double rate. Military contract, maybe.",
    "Freighters are running empty from Kestrel to the Core. Nothing worth hauling back.",
    "Salvage prices dropped hard after that Boneyard find last month. Market's flooded.",
    "Equipment haulers can't keep missile stocks. Somebody's buying them all up.",
    "Calder's Reach hit a new vein. Nickel's cheap if you can haul it.",
    "Independent crews are blacklisting Greywater Depot. Something about short pay.",
    "Hob's Landing is offering bounties on old nav data. Charting the Deep Shroud, I think.",
    "Lastchance Outpost is rationing water. Their recyclers are shot and nobody's fixing them.",
    "Concord fleet's buying up all the titanium they can find. Building something big.",
    "Freight rates to Saint Brennan's are through the roof. Somebody needs supplies bad.",
    "Heard a prospector found something valuable in the Gauntlet. Keeping it quiet though.",
    "Luxury goods are moving slow. Rich folk on Lumen are tightening their belts.",
    "Fuel prices spiked after that hauler went missing near Blackwater. Insurance costs.",
    "Old-timer said platinum's been cheap for months. Somebody's dumping reserves.",
    "Medical shipments to the Rim are delayed. Concord says it's a paperwork issue.",
    "Freighter captains are refusing Boneyard runs. Too many ships not coming back.",

    -- Corsairs & piracy (15)
    "Corsairs hit three freighters in the Gauntlet this week. They're getting bolder.",
    "Grinning Teeth crew is laying low. Someone hurt them bad.",
    "Blackwater Reach defenses got upgraded. New minefields, tighter patrols.",
    "Heard Corsairs are recruiting. Offering good pay for anyone who can fly and shoot.",
    "Patrol captain said Corsair activity is down in the Gauntlet. Suspicious if you ask me.",
    "Freighter captain swears he paid off a Corsair raider and they let him go. Smart or lucky?",
    "Corsairs are hitting ore haulers, not passenger ships. They know where the money is.",
    "Someone's arming the Corsairs with military-grade weapons. Where's that coming from?",
    "Blackwater station changed callsigns last month. Concord lost track of them for a week.",
    "Heard a Corsair crew got wiped by Relic drones. They're not invincible.",
    "Independent crew took out a Shroud Raider scout near Halcyon. Didn't even get a bounty.",
    "The Shroud Raiders are moving shipments through the Deep Shroud. Nobody can track them in there.",
    "Border patrol says Corsair raids are coordinated. Somebody's planning them.",
    "Concord put a 500-credit bounty on a Corsair lieutenant. Must've done something big.",
    "Rumor is the Corsairs lost a capital ship. Nobody knows how or where.",

    -- Settlement War & Boneyard (10)
    "Boneyard drones are active again. Something woke them up.",
    "Salvager found a Concord War frigate intact in the Boneyard. Hull's worth a fortune.",
    "Old vet said the Settlement War peace treaty was a sham. Concord just won by attrition.",
    "Ashgrave is still radioactive. Somebody dropped a nuke during the war and nobody talks about it.",
    "Free Ship captains still hold grudges against Concord. War's been over twenty years but they remember.",
    "Salvager watched Relic drones jump a Hollow ship. The Hollow ship never fired back. Makes you wonder what the Hollow are.",
    "Boneyard wreck yielded a war-era data chip. Concord confiscated it fast.",
    "Someone's mining the Boneyard for military tech. Concord turned a blind eye.",
    "Settlement War veteran drinks at Hob's Landing every night. Says the real story never got told.",
    "Freighter captain found a memorial beacon in the Boneyard. Still broadcasting names of the dead.",

    -- The Shroud & mysteries (12)
    "Ship went into the Deep Shroud three weeks ago. No distress call, no wreckage. Just gone.",
    "Sensors go haywire near the rift. One captain swears his long-range picked up something big on the other side.",
    "Halcyon Rest gets strange visitors. Ships with no transponder, crews that don't talk.",
    "Heard there's a derelict station in the Shroud. Nobody knows who built it.",
    "Independent crew reported seeing lights in the Deep Shroud. Concord said it was instrument error.",
    "Wren's Folly is still out there. Some say the crew abandoned ship, others say they never left.",
    "Signal buoy near the Shroud rift went silent. Maintenance crew won't go near it.",
    "Old charts show a station in the Deep Shroud that isn't there anymore. Nobody knows what happened.",
    "Spacer legend says the Shroud hides a settlement. No proof, just stories.",
    "Navigation hazard warnings for the Shroud doubled this year. Space doesn't change that fast.",
    "Someone's dropping relay buoys in the Deep Shroud. Concord or something else?",
    "Freighter picked up a distress call from the Shroud. By the time they got there, nothing.",

    -- Concord & law (13)
    "Concord patrol checkpoints doubled this month. Looking for someone specific.",
    "Station dockmaster got audited by Concord. They went through twenty years of logs.",
    "Concord's hiring border patrol crews. Good pay but they make you sign a gag order.",
    "Heard Concord Fleet Yard is running three shifts. They're building something and it's not commercial.",
    "Inspector from Lumen showed up unannounced at Port Vesper. Asked a lot of questions, left fast.",
    "Concord crew turned on each other near Waypoint Galen. One's in custody, the other's missing.",
    "Magistrate on Lumen stepped down. Resignation letter was three sentences. Nobody's talking.",
    "Concord put out a wanted notice then pulled it back an hour later. Clerical error, they said.",
    "Someone leaked Concord patrol routes to the independent net. Routes changed overnight.",
    "Heard a logistics officer went AWOL from Sentinel Fleet Yard. Concord's keeping it quiet.",
    "Concord's restricting access to some shipping records. Said it's a security matter.",
    "Station comms picked up encrypted Concord traffic. More than usual, and they're nervous.",
    "Patrol stopped a freighter for a random inspection and tore the hold apart. Found nothing, left without apologizing.",

    -- Marshal Vane (the Imperials' leader in the finale: seeded early as a long-arc villain, 2026-12-09) (5)
    "Marshal Irenaeus Vane runs Fleet Command out of Ostia. Says the Settlement War isn't over until the last Free Ship flag comes down.",
    "Old Free Ship vets spit when you say Vane's name. He commanded the Concord line at Ashgrave, and he's never said what happened there.",
    "Vane wanted the tariff collectors armed. The Senate said no. The collectors are armed.",
    "They say Marshal Vane picks every escort captain himself, and none of them has ever lost a convoy.",
    "Heard Vane gave a speech at Ostia: 'The Border isn't a frontier. It's unfinished business.' Standing ovation.",

    -- Hollow & the Maw (8)
    "Captain got a full scan of a Hollow ship once. Swears there was a colony registry under all that plating. Nobody bought him a drink.",
    "Hollow don't hail, don't trade, don't explain. But they haven't attacked anyone in months. Why?",
    "Maw expeditions have a 90% loss rate. The ones who come back don't talk about it.",
    "Old deep-space probe sent back data from the Maw before it died. Concord classified it immediately.",
    "Hollow ships don't show up on some sensors. Like they're not made of normal matter.",
    "Defense platform near the Maw fired on a Hollow ship and the shots just... stopped. Didn't explode, didn't hit. Stopped.",
    "Legend says the Pale Sun isn't a sun at all. Nobody's gotten close enough to prove it.",
    "Freighter captain saw a Hollow ship dissolve into light near the Maw. He quit flying the next day.",

    -- Stations & local gossip (12)
    "Dockmaster at Port Vesper knows everyone's cargo manifest. Don't try to lie to him.",
    "Halcyon Rest shipwright can work miracles if you pay cash. Heard he used to work Concord military.",
    "Hob's Landing bar has the best food in the Rim. Cook won't say where he gets the spices.",
    "Saint Brennan's Mission takes anyone in, no questions. Even Corsairs, if they're hurt bad.",
    "Greywater Depot's automated defenses glitched and shot at a friendly last month. Nobody's fixed them yet.",
    "Calder's Reach miners are tough as nails but fair. Cross them and you're blacklisted for life.",
    "Dustmote Salvage Yard has parts for ships I didn't know existed. Junk or stolen? You decide.",
    "Lastchance Outpost lives up to its name. If you can't buy it there, you're not finding it.",
    "Port Vesper gets ships from outside the Drift sometimes. Different engine signatures. Nobody asks where from.",
    "Lumen Exchange dockmaster is an AI. Freaks people out but the turnaround's fast.",
    "Sentinel Fleet Yard used to build warships. Now they retrofit freighters. Times change.",
    "Waypoint Galen has the longest bar in the Drift. Crew from six stations drink there.",

}

-- ─── Tiers ────────────────────────────────────────────────────────────────────

RUMORS.HOOK_PRIORITY     = 5   -- priority >= this is a hook (told on RUMORS.HOOK_CHANCE of asks)
RUMORS.DEFAULT_HOOK_CHANCE = 0.3
RUMORS.HOOK_CHANCE = RUMORS.HOOK_CHANCE or RUMORS.DEFAULT_HOOK_CHANCE   -- the game tests set 1 (tests/_harness.lua)
RUMORS.roll = RUMORS.roll or function() return math.random() end
RUMORS.SEED_MAX_PRIORITY = 4   -- priority <= this is drawn by tier weight
RUMORS.LEAD_PRIORITY     = 4
RUMORS.NEWS_PRIORITY     = 3
RUMORS.SEED_PRIORITY     = 2
RUMORS.FLAVOR_PRIORITY   = 1
RUMORS.BACKGROUND_PRIORITY = 0
-- A tier's pick weight (not per rumor): 0 is the background pool.
RUMORS.TIER_WEIGHTS = {[0] = 8, [1] = 2, [2] = 8, [3] = 13, [4] = 21}

-- A priority as stored: a whole number, below 0 is 0, a hook (5+) is kept as given.
function RUMORS.tierOf(priority)
    local p = math.floor(tonumber(priority) or 0)
    if p < 0 then return 0 end
    return p
end

-- ─── Injected rumors ──────────────────────────────────────────────────────────

RUMORS._injected = RUMORS._injected or {}
RUMORS._next_id  = RUMORS._next_id  or 1

function RUMORS.add(r)
    local id = r.id or ("rumor_" .. RUMORS._next_id)
    RUMORS._next_id = RUMORS._next_id + 1
    RUMORS._injected[#RUMORS._injected + 1] = {
        id       = id,
        text     = r.text,
        priority = RUMORS.tierOf(r.priority),
        faction  = r.faction,   -- nil = any source faction
        category = r.category,  -- nil = uncategorized; use e.g. "START_WITNESS_MISSION"
        once     = r.once,      -- true = removed after it has been told once
        on_heard = r.on_heard,  -- function() called each time it is told (e.g. AFTERMATH's saved marks)
    }
    return id
end

-- Is a rumor with this id on offer (injected and not yet removed)?
function RUMORS.has(id)
    for _, r in ipairs(RUMORS._injected) do if r.id == id then return true end end
    return false
end

-- How many injected rumors of a category are on offer.
function RUMORS.countCategory(category)
    local n = 0
    for _, r in ipairs(RUMORS._injected) do if r.category == category then n = n + 1 end end
    return n
end

function RUMORS.remove(id)
    for i = #RUMORS._injected, 1, -1 do
        if RUMORS._injected[i].id == id then
            table.remove(RUMORS._injected, i)
            return true
        end
    end
    return false
end

-- Remove all injected rumors with the given category.
-- Missions call this once the player has acted on the hook.
function RUMORS.removeCategory(category)
    for i = #RUMORS._injected, 1, -1 do
        if RUMORS._injected[i].category == category then
            table.remove(RUMORS._injected, i)
        end
    end
end

-- ─── Background pool cycling ──────────────────────────────────────────────────

local function _shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(i)
        t[i], t[j] = t[j], t[i]
    end
end

if not RUMORS._shuffled then
    _shuffle(RUMORS.pool)
    RUMORS._shuffled = true
    RUMORS._index    = 1
end

local function _nextBackground()
    local text = RUMORS.pool[RUMORS._index]
    RUMORS._index = RUMORS._index + 1
    if RUMORS._index > #RUMORS.pool then
        RUMORS._index = 1
        _shuffle(RUMORS.pool)
    end
    return text
end

-- ─── Cooldown (background only) ───────────────────────────────────────────────

RUMORS._cooldowns      = RUMORS._cooldowns or {}
RUMORS.COOLDOWN_SECONDS = 300  -- 5 minutes between background rumors per source

RUMORS.no_news = {
    "Nothing new since you asked last time.",
    "Same stories making the rounds. Check back later.",
    "Haven't heard anything fresh. Give it a few minutes.",
    "You already got the latest. News doesn't travel that fast out here.",
    "Asked around. Nobody's talking right now.",
    "Rumor mill's gone quiet for the moment.",
    "Give the gossip a chance to catch up, friend.",
    "You've heard everything I've heard. For now.",
    "Word travels slow in the Drift. Try again in a bit.",
    "Nothing worth repeating at the moment.",
    "Same old stories. Come back after you've flown a leg or two.",
    "Fresh out of news. Check the net if you're bored.",
    "Crew's been quiet on the comms. Give it time.",
    "Haven't picked up anything new on the long-range.",
    "I don't get paid enough to make stuff up.",
    "All the good rumours are in other people's inboxes right now.",
    "Ask me again after the next freighter docks.",
    "Nothing I haven't already told you.",
    "News is slow today. Must be a quiet sector.",
    "The rumour you just heard is still the rumour.",
    "Folks are keeping their mouths shut at the moment.",
    "Give the scuttlebutt time to percolate.",
    "That's all the gossip budget for now.",
    "Same chatter as five minutes ago.",
    "Nobody's hailing with anything interesting yet.",
    "I'm not a news service. Check back later.",
    "If I hear something, you'll be the first to know. Eventually.",
    "Silence on the feeds. Unusual, but there it is.",
    "My sources are taking a coffee break.",
    "You're pushy. No new news.",
    "Asked the dock crew. They shrugged.",
    "Everyone's talking about what you already heard.",
    "Nothing's changed since last you asked.",
    "This isn't a subscription service, friend.",
    "Try the bar. Maybe someone there knows something I don't.",
    "When something interesting happens, I'll let you know.",
    "The galaxy didn't get more interesting in the last few minutes.",
    "Rumour velocity is low right now. Physics.",
    "Check back after the shift change.",
    "I can't manufacture gossip on demand.",
    "Whatever you heard last time is still current.",
    "Give the transponder chatter time to catch up.",
    "Not much moves faster than light. News included.",
    "Heard nothing new. Space is big and news is slow.",
    "Still chewing on the last batch of rumours.",
    "Same story, different minute.",
    "I'd tell you if I knew something. I don't.",
    "The well's dry for now. Check back later.",
    "Nobody's said anything worth repeating since you last asked.",
    "Patience. Good intel takes time.",
}

-- ─── Main entry point ─────────────────────────────────────────────────────────

-- Returns a rumor string for a comms source.
--   callsign     : player ship callsign (used for cooldown tracking)
--   source_faction: faction of the NPC being hailed (nil = any)
--
-- Hooks (priority >= 5) bypass the cooldown; every weighted tier (0-4) shares it.
RUMORS._heard = RUMORS._heard or {}  -- id -> true: a weighted rumor already told (tiers 1-4)

local function _hears(r, faction) return r.faction == nil or r.faction == faction end

-- The hooks told at a port of `faction`: the highest priority's, or nil when there are none.
local function _hooks(faction)
    local best, tier = nil, {}
    for _, r in ipairs(RUMORS._injected) do
        if r.priority >= RUMORS.HOOK_PRIORITY and _hears(r, faction) then
            if not best or r.priority > best then best, tier = r.priority, {r}
            elseif r.priority == best then tier[#tier + 1] = r end
        end
    end
    return best and tier or nil
end

-- What each weighted tier can tell at a port of `faction`: {tier -> rumors to draw from}, the unheard
-- ones, or all of them once all are heard (`reset[tier]`: they come round again). Tier 0 lists only
-- rumors injected at priority 0; the background pool is drawn with them (it cycles on its own).
local function _tiers(faction)
    local all, fresh, reset = {}, {}, {}
    for _, r in ipairs(RUMORS._injected) do
        local t = r.priority
        if t <= RUMORS.SEED_MAX_PRIORITY and _hears(r, faction) then
            all[t] = all[t] or {}
            table.insert(all[t], r)
            if t == 0 or not RUMORS._heard[r.id] then
                fresh[t] = fresh[t] or {}
                table.insert(fresh[t], r)
            end
        end
    end
    for t, list in pairs(all) do
        if not fresh[t] then fresh[t], reset[t] = list, true end
    end
    return fresh, reset
end

-- The weight of every tier in play (one with something to tell): {tier -> weight}, and their total.
local function _weights(fresh)
    local w, total = {}, 0
    for t = 0, RUMORS.SEED_MAX_PRIORITY do
        local n = #(fresh[t] or {}) + (t == 0 and #RUMORS.pool or 0)
        if n > 0 then
            w[t] = RUMORS.TIER_WEIGHTS[t] or 0
            total = total + w[t]
        end
    end
    return w, total
end

local function _told(r)
    if r.on_heard then
        local ok, err = pcall(r.on_heard)
        if not ok then log("[RUMORS] on_heard error: " .. tostring(err)) end
    end
end

local function _tell(r)
    if r.once then RUMORS.remove(r.id) end
    _told(r)
    return r.text
end

function RUMORS.get(callsign, source_faction)
    if WORLD and not WORLD.isEnabled("rumors") then return nil end
    local hooks = _hooks(source_faction)
    if hooks and RUMORS.roll() < RUMORS.HOOK_CHANCE then return _tell(hooks[math.random(#hooks)]) end

    -- Every weighted tier shares the cooldown
    local now  = getScenarioTime and getScenarioTime() or 0
    local last = RUMORS._cooldowns[callsign]
    if last and (now - last) < RUMORS.COOLDOWN_SECONDS then
        return RUMORS.no_news[math.random(#RUMORS.no_news)]
    end
    RUMORS._cooldowns[callsign] = now

    -- A tier by its weight, then a rumor in it.
    local fresh, reset = _tiers(source_faction)
    local w, total = _weights(fresh)
    if total <= 0 then return RUMORS.no_news[math.random(#RUMORS.no_news)] end
    local roll, tier = math.random() * total, nil
    for t = RUMORS.SEED_MAX_PRIORITY, 0, -1 do
        if w[t] and w[t] > 0 then
            tier = t
            roll = roll - w[t]
            if roll < 0 then break end
        end
    end
    if tier == 0 then
        local injected = fresh[0] or {}
        local i = math.random(#injected + #RUMORS.pool)
        if i > #injected then return _nextBackground() end
        return _tell(injected[i])
    end
    local list = fresh[tier]
    if reset[tier] then for _, r in ipairs(list) do RUMORS._heard[r.id] = nil end end
    local chosen = list[math.random(#list)]
    RUMORS._heard[chosen.id] = true
    return _tell(chosen)
end
-- The stations' "Any news worth hearing?" (core/stations.lua asks the service; core never names RUMORS. 2026-12-29:
-- it called RUMORS.get, a reach from core up into a world plugin).
RT.provide("station_news", function(callsign, faction) return RUMORS.get(callsign, faction) end)

-- ─── What the GM sees: who could hear what, and how likely ────────────────────

-- The chance of each rumor on one "any news?" at a station (or freighter) of `faction`, once the asker's
-- cooldown is up. Returns {id -> chance}, the background pool's chance, whether hooks are in play there
-- (told on RUMORS.HOOK_CHANCE of asks, cooldown or not; the tiers below share the rest), and
-- {tier -> chance} for the weighted tiers in play.
function RUMORS.chances(faction)
    local out, by_tier = {}, {}
    local hooks = _hooks(faction)
    local rest = 1
    if hooks then
        local hc = math.max(0, math.min(1, RUMORS.HOOK_CHANCE))
        for _, r in ipairs(hooks) do out[r.id] = hc / #hooks end
        rest = 1 - hc
        if rest <= 0 then return out, 0, true, by_tier end
    end
    local fresh = _tiers(faction)
    local w, total = _weights(fresh)
    if total <= 0 then return out, 0, hooks ~= nil, by_tier end
    local pool = 0
    for t, wt in pairs(w) do
        local p = wt / total * rest
        by_tier[t] = p
        local list = fresh[t] or {}
        local n = #list + (t == 0 and #RUMORS.pool or 0)
        for _, r in ipairs(list) do out[r.id] = p / n end
        if t == 0 then pool = p * #RUMORS.pool / n end
    end
    return out, pool, hooks ~= nil, by_tier
end

local function _pct(p)
    if p <= 0 then return "0%" end
    if p >= 0.995 then return "100%" end
    if p < 0.01 then return "<1%" end
    return string.format("%d%%", math.floor(p * 100 + 0.5))
end

-- How many stations of a faction there are (where a faction-only rumor can be heard).
local function _stationsOf(faction)
    local names = {}
    for cs, info in pairs(RT and RT.stations or {}) do
        if RT.valid(info.entity) and info.entity:getFaction() == faction then names[#names + 1] = cs end
    end
    table.sort(names)
    return names
end

-- The GM's "Rumor status": every rumor that can be told now, by priority, with where it is told and its
-- chance per ask. The background pool shows as one <random> line.
function RUMORS.statusText()
    if WORLD and not WORLD.isEnabled("rumors") then return "Rumors are OFF: stations and freighters have no news." end
    -- Where the chances differ: every faction a rumor is limited to, and "other" (any other faction).
    local contexts = {}
    local seen = {}
    for _, r in ipairs(RUMORS._injected) do
        if r.faction and not seen[r.faction] then seen[r.faction] = true; contexts[#contexts + 1] = r.faction end
    end
    table.sort(contexts)
    contexts[#contexts + 1] = false   -- any other faction
    local chance, pool_chance, tier_chance = {}, {}, {}
    for _, f in ipairs(contexts) do
        local key = f or "other"
        local c, p, _, t = RUMORS.chances(f or "\0other")
        chance[key], pool_chance[key], tier_chance[key] = c, p, t
    end
    local function ctxName(f) return f and (f .. " stations") or (#contexts > 1 and "other stations" or "every station") end
    -- "Independent stations 25% · other stations 33%", or one figure when it is the same everywhere it is told.
    local function chanceLine(get)
        local parts, values = {}, {}
        for _, f in ipairs(contexts) do
            local p = get(f or "other")
            if p then
                parts[#parts + 1] = ctxName(f) .. " " .. _pct(p)
                values[_pct(p)] = true
            end
        end
        local n = 0
        for _ in pairs(values) do n = n + 1 end
        if n == 1 then return next(values) .. " per ask" end
        return table.concat(parts, " · ")
    end

    local by_pri, pris = {}, {}
    for _, r in ipairs(RUMORS._injected) do
        if not by_pri[r.priority] then by_pri[r.priority] = {}; pris[#pris + 1] = r.priority end
        table.insert(by_pri[r.priority], r)
    end
    if not by_pri[0] then by_pri[0] = {}; pris[#pris + 1] = 0 end
    table.sort(pris, function(a, b) return a > b end)

    local W = RUMORS.TIER_WEIGHTS
    local lines = {"RUMORS: what an \"any news?\" can turn up now (stations and freighters).",
        string.format("Hooks (priority 5+, a story arc's way in) are told on %d%% of asks, top priority first, "
            .. "cooldown or not. Otherwise, once the ship's ", math.floor(RUMORS.HOOK_CHANCE * 100 + 0.5))
        .. RUMORS.COOLDOWN_SECONDS .. " s cooldown is up, a tier is drawn by its weight among those with something "
        .. "to tell there (4: " .. W[4] .. ", 3: " .. W[3] .. ", 2: " .. W[2] .. ", 1: " .. W[1] .. ", background 0: "
        .. W[0] .. "), then a rumor in it, unheard ones first. Chances are per ask."}
    local KIND = {[4] = "leads", [3] = "news", [2] = "seeds", [1] = "flavor", [0] = "background"}
    for _, pri in ipairs(pris) do
        lines[#lines + 1] = ""
        if pri >= RUMORS.HOOK_PRIORITY then
            lines[#lines + 1] = string.format("Priority %d (hooks)", pri)
        else
            lines[#lines + 1] = string.format("Priority %d (%s, weight %d): %s", pri, KIND[pri], W[pri] or 0,
                chanceLine(function(k) return tier_chance[k][pri] or 0 end))
        end
        for _, r in ipairs(by_pri[pri]) do
            local where
            if r.faction then
                local st = _stationsOf(r.faction)
                where = r.faction .. " stations only"
                if #st > 0 and #st <= 4 then where = where .. " (" .. table.concat(st, ", ") .. ")"
                elseif #st > 4 then where = where .. " (" .. #st .. ")" end
            else
                where = "any station"
            end
            local text = r.text or ""
            if #text > 90 then text = text:sub(1, 87) .. "..." end
            local tags = {}
            if r.once then tags[#tags + 1] = "told once" end
            if pri >= 1 and pri <= RUMORS.SEED_MAX_PRIORITY and RUMORS._heard[r.id] then tags[#tags + 1] = "heard" end
            local odds = chanceLine(function(k)
                if r.faction and k ~= r.faction then return nil end
                return chance[k][r.id] or 0
            end)
            if odds:find("^0%% per ask") then
                odds = pri > RUMORS.SEED_MAX_PRIORITY and "0%: a higher-priority hook is told instead"
                    or (RUMORS.HOOK_CHANCE >= 1 and "0%: hooks are told instead, or heard and waiting for the rest")
                    or "0%: heard and waiting for the rest"
            end
            lines[#lines + 1] = string.format("  [%s] %s. %s%s", r.category or "-", where, odds,
                #tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or "")
            lines[#lines + 1] = "     \"" .. text .. "\""
        end
        if pri == 0 then
            lines[#lines + 1] = string.format("  <random> %d background rumors, any station. %s", #RUMORS.pool,
                chanceLine(function(k) return pool_chance[k] end))
        end
    end
    return table.concat(lines, "\n")
end

-- ─── WORLD plugin ─────────────────────────────────────────────────────────────

local _P = {}
_P.id      = "rumors"
_P.name    = "Rumors"
_P.defaults = {}

function _P.gmMenu(addButton, showSelf)
    local on = WORLD.isEnabled("rumors")
    addButton("Rumors: " .. (on and "ON" or "OFF"), function()
        if on then WORLD.disable("rumors") else WORLD.enable("rumors") end
        showSelf()
    end)
    addButton("Rumor status", function()
        addGMMessage(RUMORS.statusText())
    end)
    addButton("Clear injected", function()
        RUMORS._injected = {}
        showSelf()
    end)
end

function _P.init(state)
    -- Merge rumors declared in verse data (via VERSE.extend) into the pool,
    -- then reshuffle so the new entries mix in instead of queueing at the end.
    if VERSE and VERSE.RUMORS then
        for _, text in ipairs(VERSE.RUMORS) do
            if type(text) == "string" and text ~= "" then
                table.insert(RUMORS.pool, text)
            end
        end
        _shuffle(RUMORS.pool)
        RUMORS._index = 1
    end
end
function _P.update(state, delta, now) end
function _P.cleanup(state)
    RUMORS._injected = {}
end

WORLD.register(_P)
