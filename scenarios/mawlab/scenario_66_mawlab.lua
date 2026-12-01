-- Name: Maw Lab
-- Description: A test range for the Maw finale's cure: the Lullaby beacon broadcasting and the Hollow going dormant as it spreads. Tow the beacon with the Magpie, release it, dock and start the broadcast; after a short countdown it spreads on its own. From the GM screen, switch each effect on or off (sky, radar fill, radar ring, pulses, wisps, dormancy), change the sky, the speed and the size, and move the ship out to watch the front arrive. Nothing is saved.
---
--- The Drift, a look-and-feel lab: what does the cure look like on the main screen and on each radar?
--- Open space, a field of Hollow ships holding still, and the beacon. CURE: ee/ragtag/cure.lua.
-- Type: The Drift Universe

require("utils.lua")
require("ragtag/core.lua")
require("ragtag/verse.lua")           -- the factions (Hollow, Derelict)
require("ragtag/ship_templates.lua")  -- custom playership templates; must load before init
require("ragtag/cure.lua")

local U = 1000
local LAB = {
    unfold_secs = 20,                       -- the countdown after the crew starts the broadcast
    hollow_types = {"Phobos T3", "Stalker R7", "Nirvana R5", "Atlantis X23", "Fiend G4"},
    hollow_count = 14,
    beacon_home = {0, 0},
    hollow_attack = false,
}
local S = {}   -- beacon, hollow = {}, unfold_until, started

local INFO_POS = {"helms", "relay", "science", "engineering", "singlepilot"}
local SKIES = {"green", "purple", "void", "simulation", "default"}
local TIMES = {60, 120, 180, 300}
local RADII = {10, 15, 25, 35}

local function _cycle(list, cur)
    for i, v in ipairs(list) do if v == cur then return list[i % #list + 1] end end
    return list[1]
end

-- ── The beacon ───────────────────────────────────────────────────────────────
local function _info(text)
    for _, p in ipairs(RT.players) do
        if RT.valid(p) then
            for _, pos in ipairs(INFO_POS) do
                pcall(function()
                    if text then p:addCustomInfo(pos, "lullaby_" .. pos, text, 4)
                    else p:removeCustom("lullaby_" .. pos) end
                end)
            end
        end
    end
end

local function _startCountdown()
    S.unfold_until = getScenarioTime() + LAB.unfold_secs
    RT.shipLog("[Lullaby] The broadcast will start in " .. LAB.unfold_secs .. " seconds.", "#80FFC0")
end

local function _beaconComms(source, target)
    if TOW.towedBy(target) then
        setCommsMessage("Lullaby is on your tow beam. Release it where you want it, then dock to bring it up.")
        return
    end
    if not source:isDocked(target) then
        setCommsMessage("Lullaby, Phase II reversal transmitter. Dock to bring it up.")
        return
    end
    if S.unfold_until or CURE.state.beacon then
        setCommsMessage("Lullaby is already running. Get clear of it.")
        return
    end
    setCommsMessage("Lullaby, Phase II reversal transmitter. Power is connected. Ready to unfold and broadcast.")
    addCommsReply("Start the broadcast", function()
        _startCountdown()
        setCommsMessage("The broadcast will start in " .. LAB.unfold_secs .. " seconds. It runs on its own from here: "
            .. "you can head out, and you should be able to see the effect as it spreads.")
    end)
end

local function _spawnBeacon()
    if RT.valid(S.beacon) then
        TOW.withdraw(S.beacon)
        S.beacon:destroy()
    end
    local b = SpaceStation():setTemplate("Small Station"):setFaction("Independent"):setCallSign("Lullaby")
    b:setPosition(LAB.beacon_home[1], LAB.beacon_home[2])
    b:setCanBeDestroyed(false)
    b:setDescriptions("A transmitter station, folded for transport.",
        "Lullaby: the Hob Works' Phase II reversal transmitter. Tow it into place, dock to bring it up.")
    b:setCommsScript(""):setCommsFunction(_beaconComms)
    S.beacon = b
    TOW.offer(b, {name = "Lullaby"})
end

-- ── The Hollow ───────────────────────────────────────────────────────────────
local function _orderHollow()
    for _, s in ipairs(S.hollow or {}) do
        if RT.valid(s) and s:getFaction() == "Hollow" then
            if LAB.hollow_attack then s:orderRoaming() else s:orderIdle() end
        end
    end
end

local function _spawnHollow()
    for _, s in ipairs(S.hollow or {}) do if RT.valid(s) then s:destroy() end end
    S.hollow = {}
    local bx, by = LAB.beacon_home[1], LAB.beacon_home[2]
    for i = 1, LAB.hollow_count do
        local a = math.random() * 2 * math.pi
        local d = (3 + (i - 1) / (LAB.hollow_count - 1) * 27) * U    -- 3U to 30U out, evenly
        local tmpl = LAB.hollow_types[(i - 1) % #LAB.hollow_types + 1]
        local s = CpuShip():setTemplate(tmpl):setFaction("Hollow")
        s:setPosition(bx + math.cos(a) * d, by + math.sin(a) * d):setRotation(math.random(0, 359))
        s:setCallSign("Hollow " .. i)
        S.hollow[#S.hollow + 1] = s
    end
    _orderHollow()
end

local function _reset()
    CURE.stop()
    S.unfold_until = nil
    _info(nil)
    _spawnBeacon()
    _spawnHollow()
end

-- ── The GM screen ────────────────────────────────────────────────────────────
local showGM

local function _ship()
    for _, p in ipairs(RT.players) do if RT.valid(p) then return p end end
    return nil
end

local function _moveShip(du)
    local p, b = _ship(), S.beacon
    if not (p and RT.valid(b)) then return end
    pcall(function() if p:getDockedWith() then p:commandUndock() end end)
    local bx, by = b:getPosition()
    p:setPosition(bx + du * U, by)
    p:setHeading(270)    -- facing the beacon
    pcall(function() p:commandImpulse(0) end)
end

showGM = function()
    clearGMFunctions()
    local running = CURE.state.beacon ~= nil
    addGMFunction(running and "Restart broadcast" or "Start broadcast now", function()
        S.unfold_until = nil
        CURE.start(S.beacon)
        showGM()
    end)
    if running then
        addGMFunction(CURE.state.paused and "Resume" or "Pause", function() CURE.pause(not CURE.state.paused); showGM() end)
    end
    addGMFunction("Reset everything", function() _reset(); showGM() end)
    addGMFunction("Time: " .. CURE.cfg.secs .. "s", function() CURE.cfg.secs = _cycle(TIMES, CURE.cfg.secs); showGM() end)
    addGMFunction("Radius: " .. CURE.cfg.max_u .. "U", function() CURE.cfg.max_u = _cycle(RADII, CURE.cfg.max_u); showGM() end)
    addGMFunction("Sky: " .. CURE.cfg.sky, function()
        CURE.cfg.sky = _cycle(SKIES, CURE.cfg.sky); CURE.styleZone(); showGM()
    end)
    for _, id in ipairs(CURE.EFFECT_ORDER) do
        local key = id
        addGMFunction((CURE.effects[key] and "■ " or "□ ") .. key, function()
            CURE.effects[key] = not CURE.effects[key]
            CURE.styleZone()
            showGM()
        end)
    end
    addGMFunction(LAB.hollow_attack and "Hollow: attacking" or "Hollow: holding", function()
        LAB.hollow_attack = not LAB.hollow_attack; _orderHollow(); showGM()
    end)
    addGMFunction("Ship → beacon", function() _moveShip(2) end)
    addGMFunction("Ship → 12U out", function() _moveShip(12) end)
    addGMFunction("Ship → 24U out", function() _moveShip(24) end)
end

-- ── Scenario ─────────────────────────────────────────────────────────────────
function init()
    VERSE.setupFactions()
    RT.useCampaign("mawlab")
    RT.loadCampaign(true)
    RT._saves_frozen = true
    RT.PLAYER_TEMPLATE = "Light Freighter"
    RT.spawnPlayer(-3000, 0, 90)
    onNewPlayerShip(function(ship)
        ship:setFaction(RT.PLAYER_FACTION)
        RT.adoptPlayer(ship)
    end)
    _reset()
    showGM()
end

local _next_info = 0
function update(delta)
    RT.update(delta)
    local now = getScenarioTime()
    if S.unfold_until and now >= S.unfold_until then
        S.unfold_until = nil
        CURE.start(S.beacon)
        RT.shipLog("[Lullaby] Broadcasting. Watch the sky.", "#80FFC0")
        showGM()
    end
    CURE.tick(now)
    if now >= _next_info then
        _next_info = now + 1
        if S.unfold_until then
            _info(string.format("Lullaby: broadcast in %d s", math.ceil(S.unfold_until - now)))
        elseif CURE.state.beacon then
            _info(string.format("Lullaby: %d%%, %.1fU, %d asleep", math.floor(CURE.progress() * 100),
                CURE.radius() / U, CURE.state.slept or 0))
        end
    end
end
