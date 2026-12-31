-- Name: The Drift
-- Description: Do jobs, get paid, keep flying. Take contracts from stations across the Drift -- deliveries, salvage, hacking runs, and things that shoot back. Stay on the right side of Concord or learn what their warp jammers feel like. Corsairs don't negotiate. Credits and upgrades carry between sessions.
---
--- The Drift campaign. Persistent credits and upgrades. Jobs, missions, and faction
--- consequences accumulate across sessions. No fixed end -- just the next job.
--- Optional: run the AI director (director/main.py). It only watches and summarises for the GM.
-- Type: The Drift Universe
-- Setting[Campaign]: Use saved campaign progress or start over.
-- Campaign[Continue|Default]: Keep credits and upgrades from earlier sessions.
-- Campaign[Fresh start]: Wipe campaign progress and start with a stock ship.
-- Setting[Starting Credits]: How much money to start with (Fresh start only).
-- Starting Credits[Modest (200)|Default]: Enough for a few repairs or one small upgrade.
-- Starting Credits[Comfortable (500)]: Enough to buy a decent upgrade right away.
-- Starting Credits[Well-off (1000)]: Can afford multiple upgrades immediately.
-- Setting[Director]: Whether the scenario talks to the external AI director.
-- Director[On|Default]: Report events to the AI director if it is running. It observes and summarises for the GM; it does not change the game.
-- Director[Off]: Do not report to the AI director. The game plays the same.

require("utils.lua")
require("ragtag/core.lua")
require("ragtag/verse.lua")
require("ragtag/director.lua")
require("ragtag/jobs.lua")
require("ragtag/world.lua")
require("ragtag/missions.lua")
require("ragtag/gm_console.lua")
require("ragtag/ship_templates.lua")  -- custom playership templates; must load before init

local SESSION_ID = "sandbox"

-- Named ships available to the campaign — slot 1 is always the primary.
-- All are Flavia P.Falcon class; names are birds (sister ships to the Magpie).
local _SHIP_ROSTER = {
    "Magpie", "Raven", "Jackdaw", "Starling", "Wren",
    "Kestrel", "Harrier", "Merlin", "Osprey", "Swift",
}

--------------------------------------------------------------------------------
-- The "Create player ship" list: one Light Freighter entry per named ship
--------------------------------------------------------------------------------
-- EmptyEpsilon builds that list by calling getSpawnablePlayerShips() when the screen opens, so
-- the scenario replaces it. Every bird is the same "Light Freighter" ship type; the entry picks
-- the name, and with it the ship's saved record (credits, standing, upgrades). The GM chooses
-- which crews fly this session; a lost Magpie is rebuilt by picking its entry. Stock ships stay
-- in the list after the birds (the generic, auto-named Light Freighter does not).

local _pick_name = nil   -- the name chosen on the list while its ship is being made

local function _liveShipNamed(name)
    for _, p in ipairs(RT.players) do
        if RT.valid(p) and p:getCallSign() == name then return p end
    end
    return nil
end

-- The campaign ship's name first (normally Magpie), then the rest of the roster.
local function _rosterNames()
    local names, seen = {}, {}
    local primary = (RT.campaign and RT.campaign.ship_name) or _SHIP_ROSTER[1]
    for _, n in ipairs({primary, table.unpack(_SHIP_ROSTER)}) do
        if not seen[n] then seen[n] = true; names[#names + 1] = n end
    end
    return names
end

local function _savedRecord(name)
    for _, e in ipairs((RT.campaign and RT.campaign.extra_ships) or {}) do
        if type(e) == "table" and e.name == name then return e end
    end
    return nil
end

-- What the entry's description says about the ship: its role, then what its record holds.
local function _shipBlurb(name, is_primary)
    local primary = (RT.campaign and RT.campaign.ship_name) or _SHIP_ROSTER[1]
    local rec = is_primary and RT.campaign or _savedRecord(name)
    local out = {}
    if is_primary then
        out[#out + 1] = name .. ": the campaign ship. The story arcs follow it. It starts every session at Port Vesper; "
            .. "pick it here only to rebuild it after it has been lost."
    else
        out[#out + 1] = name .. ": a sister ship of the " .. primary .. ". Works the job boards; takes no part in the story arcs."
    end
    if _liveShipNamed(name) then out[#out + 1] = "Flying now: picking it again does nothing." end
    if rec then
        local ups = {}
        for _, id in ipairs(rec.upgrades or {}) do
            local u = RT.upgradeById(id)
            ups[#ups + 1] = u and (u.gm_name or u.name) or id
        end
        out[#out + 1] = string.format("Saved: %d credits; upgrades: %s.", rec.credits or 0,
            #ups > 0 and table.concat(ups, ", ") or "none")
    else
        out[#out + 1] = "No saved record: a stock ship with 0 credits. What it earns is saved under this name."
    end
    out[#out + 1] = "Flavia-class light freighter running independent colours."
    return table.concat(out, "\n\n")
end

local function _createNamed(name)
    return function()
        if _liveShipNamed(name) then
            pcall(addGMMessage, name .. " is already flying: no ship was made.")
            return nil
        end
        _pick_name = name
        local ok, s = pcall(function()
            return PlayerSpaceship():setTemplate("Light Freighter"):setRotation(random(0, 360))
        end)
        _pick_name = nil
        if not ok then error(s) end
        return s
    end
end

function getSpawnablePlayerShips()
    local result = {}
    if not __allow_new_player_ships then return result end   -- allowNewPlayerShips(false)
    local icon
    for _, v in ipairs(__player_ship_templates) do
        if v.typename.type_name == "Light Freighter" then icon = v.radar_trace.icon end
    end
    local primary = (RT.campaign and RT.campaign.ship_name) or _SHIP_ROSTER[1]
    for _, name in ipairs(_rosterNames()) do
        result[#result + 1] = {_createNamed(name), "Light Freighter: " .. name, _shipBlurb(name, name == primary), icon}
    end
    for _, v in ipairs(__player_ship_templates) do
        if not v.__hidden and v.typename.type_name ~= "Light Freighter" then
            result[#result + 1] = {__spawnPlayerShipFunc(v.typename.type_name), v.typename.localized, v.__description, v.radar_trace.icon}
        end
    end
    return result
end

-- Session state
local S = {
    phase = "start",           -- start, exploring, docked
    session_num = 1,           -- which sandbox session this is
    time_exploring = 0,        -- time spent not docked
    visited_regions = {},      -- track where crew has been
    docked_at = nil,
    vesper_first_hail = false, -- track first hail to Port Vesper for welcome message
}

--------------------------------------------------------------------------------
-- Rumors and wreck logs
--------------------------------------------------------------------------------

local WreckLog = {}

-- Wreck story fragments, keyed by callsign.
local _WRECK_LOGS = {
    -- Boneyard -- Settlement War hulks
    ["CWS Bulwark"]        = '"Day 47 of the siege. Captain Orin to any Concord command: we are holding Ashgrave approach. We are still holding. Please respond."',
    ["Free Ship Defiance"] = '"They told us the vote would be bloodless. Somebody forgot to tell the gunships."  -- last entry, Free Ship Defiance.',
    ["CWS Morningside"]    = 'Distress beacon, CWS Morningside, crew of eleven. Hull breach compartments three through seven. "If anyone receives this -- we were here."',
    ["Free Ship Hollis"]   = 'Hollis crew manifest recovered from emergency memory. Forty-one names. The war ended six weeks after they launched.',
    ["CWS Anvil"]          = '"We\'re not retreating. We\'re advancing in a new direction." -- Commander Vayne, CWS Anvil. Last words before the bridge lost pressure.',
    ["Free Ship Tallow"]   = '"If you\'re reading this, the settlement worked. Tell my kids I held the line."  -- Tallow final transmission.',
    ["CWS Equity"]         = '"We surrendered at 0400. The Concord officer was kind about it. I don\'t know what to make of that."  -- Captain\'s log, CWS Equity.',
    ["Free Ship Long Odds"] = 'Encrypted fragment, twenty-year-old code. "Rally at Ashgrave. One last push."  Free Ship Long Odds never arrived.',
    ["CWS Clarion"]        = 'Automated beacon, CWS Clarion, looping since the war ended. Hull integrity: 12%. Crew status: unknown. Unknown. Unknown.',
    ["Free Ship Harrow"]   = '"You\'re fighting for a rock." "We\'re fighting so the rock is ours."  End of argument. End of recording.',
    ["CWS Mercy"]          = '"We have more injured than bay capacity. I am going to run out of things to write."  -- Medical log, CWS Mercy.',
    ["Free Ship Whistler"] = 'Navigation log, Free Ship Whistler. Last entry automated. Destination: Tamsin. Arrival: never.',
    -- Dustmote -- recent hulks
    ["Hulk 7"]  = 'Salvage tag attached: "Strip to frame, sell the rest." Someone didn\'t finish the job.',
    ["Hulk 12"] = 'Registry plate still readable: Persistent Hope. Someone scraped off the name but left the plate.',
    ["Hulk 19"] = 'A coffee mug magnetically clamped to the helm. Still has coffee in it. Relatively recent.',
    ["Hulk 23"] = 'Personal log found wedged in a console. First entry: "New ship, new start." Last entry: "Engine won\'t start." Three months between.',
    -- Shroud -- missing freighters
    ["Penny Dreadful"]   = '"The Shroud doesn\'t mess with sensors. The Shroud messes with you. We\'re turning back."  -- Penny Dreadful voice log. They didn\'t turn back.',
    ["Calloway's Luck"]  = '"We found something. I don\'t know what it is. I don\'t think it\'s-- [static] --beautiful."  -- Final comms, Calloway\'s Luck.',
    ["Seventh Son"]      = 'Automated log, Seventh Son. Navigation: position unknown. Course: unknown. Drift duration: 47 days. Hull: intact. Crew: [null].',
}

local _wrecks_logged = {}       -- callsign -> true
local _next_wreck_log_check = 0 -- rate-limit: check every 2 seconds

function WreckLog.checkWrecks()
    local now = getScenarioTime()
    if now < _next_wreck_log_check then return end
    _next_wreck_log_check = now + 2

    if not RT.valid(RT.player) then return end
    for _, entry in ipairs(VERSE.wrecks) do
        local s = entry.ship
        if RT.valid(s) then
            local cs = s:getCallSign()
            if not _wrecks_logged[cs] then
                local ok, scanned = pcall(function() return s:isFullyScannedBy(RT.player) end)
                if ok and scanned then
                    _wrecks_logged[cs] = true
                    local log = _WRECK_LOGS[cs] or
                        ('Automated beacon, ' .. cs .. '. Crew status: no response.')
                    RT.shipLog("[Scan] " .. cs .. ": " .. log, "#C0A0A0")
                end
            end
        end
    end
end


--------------------------------------------------------------------------------
-- Setup
--------------------------------------------------------------------------------

function init()
    VERSE.setupFactions()

    RT.useCampaign("sandbox")
    local fresh = getScenarioSetting("Campaign") == "Fresh start"
    RT.loadCampaign(fresh)

    if fresh then
        -- Set starting credits based on setting
        local start_credits = getScenarioSetting("Starting Credits")
        if start_credits == "Comfortable (500)" then
            RT.campaign.credits = 500
        elseif start_credits == "Well-off (1000)" then
            RT.campaign.credits = 1000
        else
            RT.campaign.credits = 200
        end
        RT.saveCampaign()
    end

    -- Track which sandbox session this is
    S.session_num = (RT.campaign.sandbox_sessions or 0) + 1
    RT.campaign.sandbox_sessions = S.session_num

    DIR.enabled = getScenarioSetting("Director") ~= "Off"

    VERSE.build({session = S.session_num})
    -- Sandbox uses the whole universe; only explicitly require the starting location
    VERSE.requirePlaces({"Port Vesper", "Dustmote Salvage", "Halcyon Rest",
                         "Saint Brennan's Mission", "Concord Waypoint Galen"})
    -- Spawn the primary ship at Port Vesper. Additional ships join via the
    -- in-game "Create player ship" selection screen; onNewPlayerShip handles them.
    RT.PLAYER_TEMPLATE = "Light Freighter"
    local px, py = VERSE.at("Port Vesper", 1.5, 1.5)
    RT.spawnPlayer(px, py, 0)
    RT.on(S.onPrimaryLost)   -- losing it doesn't end the session ("The campaign ship lost", below)

    -- Ships created via the "Create player ship" selection screen spawn at 0,0 with no
    -- faction or name.  Move them to Port Vesper, set faction, and assign the next
    -- available roster name so every Drift freighter gets its bird name.
    onNewPlayerShip(function(ship)
        local vx, vy = VERSE.at("Port Vesper", 1.5, 1.5)
        local offset = #RT.players * 4000
        ship:setPosition(vx + offset, vy)
        local tmpl = ship:getTypeName()
        local faction =
            tmpl == "Concord Enforcer" and "Concord"  or
            tmpl == "Corsair Raider"   and "Corsairs" or
            RT.PLAYER_FACTION
        ship:setFaction(faction)
        -- Auto-assign the next available roster name for freighters.
        -- RT.spawnPlayer overrides this with its explicit callsign, so no conflict.
        -- The campaign's own ship name comes first: it is free only when the primary ship has
        -- been lost, and a freighter that takes it becomes the primary again (RT.promotePrimary).
        -- Only live ships hold a name; a destroyed one is skipped (and never asked for its name).
        -- A ship picked by name on the "Create player ship" list gets that name.
        if tmpl == "Light Freighter" and _pick_name then
            ship:setCallSign(_pick_name)
        elseif tmpl == "Light Freighter" then
            local used = {}
            for _, p in ipairs(RT.players) do
                if RT.valid(p) and p ~= ship then used[p:getCallSign()] = true end
            end
            local names = {}
            if RT.campaign and RT.campaign.ship_name then names[1] = RT.campaign.ship_name end
            for _, name in ipairs(_SHIP_ROSTER) do names[#names + 1] = name end
            for _, name in ipairs(names) do
                if not used[name] then ship:setCallSign(name); break end
            end
        end
        -- A rebuilt campaign ship comes back where it starts every session, not offset by the dead
        -- ships still in the list.
        if RT.campaign and ship:getCallSign() == RT.campaign.ship_name then ship:setPosition(vx, vy) end
        -- Credits, standing and upgrades are per ship (core.lua, "Per-ship records"): a ship that
        -- joins gets the record saved under its name, or a new, empty one.
        -- Register now so RT.update's sync loop doesn't override the faction next frame.
        RT.adoptPlayer(ship)
    end)

    -- Custom Port Vesper comms: welcome message on first hail, standard message after.
    -- Sets info.flavor dynamically so RT.stationComms handles all reply logic (rumors,
    -- restock, mission board, etc.) — avoids the stale-menu bug of a fully custom function.
    local vesper = RT.find("Port Vesper")
    if RT.valid(vesper) then
        vesper:setCommsFunction(function(source, target)
            if source:isEnemy(target) then
                setCommsMessage("Static. Then a click. They've cut the channel.")
                return
            end
            local info = RT.stations["Port Vesper"] or {}
            if not S.vesper_first_hail then
                S.vesper_first_hail = true
                local session_text = S.session_num == 1 and "Welcome to the Drift, independents." or "Back again, I see."
                info.flavor = session_text .. " Port Vesper is neutral ground--you're safe here. Dock up and hail us when you need work--we keep a board running. But out there? That's on you. The Gauntlet has good salvage if you can keep it, Core stations pay top credits but ask questions, and nobody goes to the Maw and comes back. Fly safe."
            else
                info.flavor = "Port Vesper traffic control. Mind the dock clamps, they bite."
            end
            RT.stationComms(source, target)
        end)
    end

    -- Wire mission board into every friendly station
    JOBS.init()
    for _, d in ipairs(VERSE.STATIONS) do
        if d.fac ~= "Corsairs" and d.fac ~= "Hollow" then
            RT.addStationHook(d.cs, JOBS.stationHook)
        end
    end

    -- Saint Brennan's Mission: donation to children's fund → +100 Independent rep
    RT.addStationHook("Saint Brennan's Mission", function(source, target)
        if not source:isDocked(target) then return end
        addCommsReply("Donate $100 to St. Brennan's Children's Fund", function(s, t)
            if RT.credits(s) < 100 then
                setCommsMessage('"Thank you for the thought. Come back when you can spare a bit."')
            else
                RT.addCredits(-100, "donated to St. Brennan's Children's Fund", s)
                RT.addReputation("Independent", 100, "donated to St. Brennan's Children's Fund", s)
                setCommsMessage('"Your generosity won\'t be forgotten. These children -- they need people like you."')
            end
            addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
        end)
    end)

    -- Concord Waypoint Galen (named after the physician): donation to medical relief → +50 Concord rep
    -- (told in the Science DB's Bootlegger's Guide to Concord Patrols: keep the numbers in step)
    RT.addStationHook("Concord Waypoint Galen", function(source, target)
        if not source:isDocked(target) then return end
        addCommsReply("Donate $100 to the Galen Medical Relief Fund", function(s, t)
            if RT.credits(s) < 100 then
                setCommsMessage('"Appreciated, but we need funds, not promises. Return when you have the credits."')
            else
                RT.addCredits(-100, "donated to the Galen Medical Relief Fund", s)
                RT.addReputation("Concord", 50, "donated to the Galen Medical Relief Fund", s)
                setCommsMessage('"Every contribution helps. The fund will put your credits to good use."')
            end
            addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
        end)
    end)

    addSessionGMFunctions()   -- also adds the campaign buttons (Save campaign, Sounds...)
    defineBeats()

    RT.addStateProvider(function()
        local job_descs = {}
        for _, entry in ipairs(JOBS._active) do
            job_descs[#job_descs+1] = entry.mission.short .. " (" .. entry.mission.type .. ")"
        end
        return {
            phase = S.phase,
            session_num = S.session_num,
            time_exploring = math.floor(S.time_exploring),
            region = getCurrentRegion(),
            visited = table.concat(getVisitedRegionsList(), ", "),
            active_jobs = table.concat(job_descs, "; "),
        }
    end)

    DIR.init({
        id = SESSION_ID,
        campaign = "sandbox",
        num = S.session_num,
        title = "Open Play (Session " .. S.session_num .. ")",
        premise = "The crew of an independent freighter explores the Drift, a frontier cluster of five suns. No fixed mission--just opportunities, dangers, and whatever the crew decides to pursue. This is session " .. S.session_num .. " of their ongoing story.",
        tone = "Space-western sandbox. Wry humour, real stakes, never grimdark. The crew are independents making their way. Every choice matters, but nothing is scripted. React to what the crew does and where they go.",
        cast = {
            {name = "Port Vesper Dockmaster", where = "Port Vesper", role = "neutral port authority", voice = "professional, knows everyone's business"},
            {name = "Freighter Captains", where = "various stations", role = "sources of rumours", voice = "varied; some friendly, some suspicious"},
            {name = "Corsair Raiders", where = "ambush sites", role = "opportunistic pirates", voice = "greedy, avoid fair fights"},
            {name = "Concord Patrols", where = "patrol routes", role = "the law", voice = "by-the-book, can be reasoned with"},
        },
        locations = {
            {name = "The Drift", note = "The whole universe is accessible. Danger increases toward the edges: Gauntlet (risky), Blackwater (dangerous), Boneyard (dangerous), Maw (deadly)."},
        },
        director_guidance = [[
You are observing a sandbox campaign set in the Drift. The crew flies an independent freighter through a frontier cluster of five suns.

Your role:
- Watch events and track what's happening
- Periodically summarize the situation (every 5-10 minutes of play)
- Note significant moments: first combat, reputation changes, close calls, discoveries
- Track crew's choices and their consequences

DO NOT:
- Try to fire story beats, spawn encounters or speak to the crew: you cannot (the game refuses it)
- Push narrative or complications
- Suggest opportunities or actions to the crew

Your only output is a private note to the human GM; your notes feed the session's summary.

Your summaries should be factual and concise:
- Current location and activity
- Recent events (last 5-10 minutes)
- Notable changes (credits, reputation, damage)
- Active missions (shown in state as "active_jobs")

Example summary:
"Crew completed salvage mission in the Gauntlet (+120cr, Corsairs -10 rep). Currently docked at Halcyon Rest with 45% hull. One boarding mission active (target heading to Dustmote)."
]],
    })
end

function getCurrentRegion()
    if not RT.valid(RT.player) then return "unknown" end
    local px, py = RT.player:getPosition()
    local region = VERSE.regionAt(px, py)
    return region and region.name or "deep space"
end

function getVisitedRegionsList()
    local list = {}
    for region, _ in pairs(S.visited_regions) do
        table.insert(list, region)
    end
    return list
end

--------------------------------------------------------------------------------
-- Story beats
--------------------------------------------------------------------------------

function defineBeats()
    -- No automatic welcome beat - player gets welcome message on first hail to Port Vesper

    RT.defineBeat("first_undock", {desc = "Crew undocks for the first time this session", fn = function()
        RT.shipLog("Session " .. S.session_num .. " begins. Current funds: " .. RT.credits() .. " credits.", "#A0E0A0")
        if S.session_num == 1 then
            -- Each console's first tip on that console (RT.popup), not one log line for Relay to read out.
            local tips = {
                helm = "Stations are marked on the sector map.",
                science = "Scan objects to reveal details.",
                relay = "Hail stations for rumours.",
                engineering = "Watch your power and repair damage.",
                weapons = "Keep missiles loaded.",
            }
            RT.forEachPlayer(function(p)
                for console, tip in pairs(tips) do RT.popup(p, console, tip) end
            end)
        end
    end})

    -- Beats are scripted (RT.fireBeat). The AI director observes and summarises; it fires nothing.
end

function addSessionGMFunctions()
    -- Campaign Status, Reputation..., Jobs..., Ship Upgrades... (ee/ragtag/gm_console.lua)
    GMCONSOLE.add({session = S.session_num})

    MISSIONS.addGMButton(function()
        clearGMFunctions()
        addSessionGMFunctions()
    end)

    -- Campaign tools (Save campaign, Sounds...). Added here so every route back to the main
    -- menu (clearGMFunctions + addSessionGMFunctions) shows the same buttons as the first start.
    RT.addCampaignGMFunctions()
end

--------------------------------------------------------------------------------
-- The campaign ship lost
--------------------------------------------------------------------------------
-- Losing the campaign ship does not end the session (the user, 2026-12-30: "They should be able to keep playing";
-- it used to end with EmptyEpsilon's victory screen, 12 s after the last ship died). The loss costs half the credits
-- (RT.chargeLoss; upgrades and standing kept); the crew, back on the ship screen, picks the campaign ship's entry
-- ("Light Freighter: Magpie") to rebuild it, and it comes back at Port Vesper where every session starts (the
-- user, 2026-12-09) with the campaign record and the arcs (RT.promotePrimary). Until then nothing ticks for it:
-- the job board, the arcs and the world plugins all wait for a live ship. The GM is told how, once per loss.

function S.onPrimaryLost(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary then return end
    local name = ev.data.ship or "The campaign ship"
    RT.note(string.format("Session %d: %s was lost (-%d credits).", S.session_num, name, ev.data.credits_lost or 0))
    pcall(addGMMessage, string.format("%s was lost (-%d credits; upgrades and standing kept). The session goes on: "
        .. "on the ship screen, pick \"Light Freighter: %s\" to rebuild it at Port Vesper.",
        name, ev.data.credits_lost or 0, name))
end

--------------------------------------------------------------------------------
-- Main loop
--------------------------------------------------------------------------------

function update(delta)
    RT.update(delta)
    VERSE.update(delta)
    DIR.update(delta)

    -- No ship alive (every one lost): the session goes on and waits for a rebuilt one (S.onPrimaryLost). What
    -- follows copes with no ship: the region and phase lines read none, and the job board, the arcs and the world
    -- plugins wait (the world closes what was open for a ship: WORLD.shipsLost).
    local now = getScenarioTime()
    local docked = RT.valid(RT.player) and RT.player:getDockedWith() or nil

    -- Track region visits (primary ship drives phase/region logic)
    local region = getCurrentRegion()
    if region and region ~= "unknown" and not S.visited_regions[region] then
        S.visited_regions[region] = true
        RT.shipLog("Entered " .. region .. ".", "#C0C0C0")
        RT.emit("region_visited", {region = region}, "low")
    end

    -- Phase management
    if S.phase == "start" then
        if now > 5 then
            -- Set initial objective
            RT.setObjective("Explore the Drift")
            S.phase = "docked"
            S.docked_at = "Port Vesper"
        end
    elseif S.phase == "docked" then
        if not docked or not RT.valid(docked) then
            -- Just undocked
            RT.fireBeat("first_undock", "script")
            S.phase = "exploring"
            S.docked_at = nil
        end
    elseif S.phase == "exploring" then
        S.time_exploring = S.time_exploring + delta

        if docked and RT.valid(docked) then
            -- Just docked
            S.phase = "docked"
            S.docked_at = docked:getCallSign()
            RT.emit("docked", {station = S.docked_at}, "medium")
        end
    end

    JOBS.update()
    MISSIONS.update(delta)
    WORLD.update(delta)
    WreckLog.checkWrecks()

end
