-- Name: Maw Lab
-- Description: A test range for the Maw finale: sneaking the Lullaby beacon through Hollow that hunt by electromagnetic energy, and the cure spreading once it broadcasts. Tow the beacon into a dense Hollow field, keep your EM output down (Engineering shows it), use the nebulae and up to 8 decoy probes, release it, dock and start the broadcast. From the GM screen, tune the hearing, the decoys and how loud each system is, and switch each cure effect. Nothing is saved.
---
--- The Drift, a lab for the Maw finale: the sneak in (HUNT, ee/ragtag/missions/maw/hunt.lua) and what the cure looks like
--- (CURE, ee/ragtag/missions/maw/cure.lua). Open space, a field of Hollow with nebulae, the beacon at its edge.
-- Type: The Drift Universe

require("utils.lua")
require("ragtag/core.lua")
require("ragtag/verse.lua")           -- the factions (Hollow; Pale Sun is registered by cure.lua below)
require("ragtag/ship_templates.lua")  -- custom playership templates; must load before init
require("ragtag/missions/maw/cure.lua")   -- the Maw arc's own files: the lab tunes them
require("ragtag/missions/maw/hunt.lua")

local U = 1000
local LAB = {
    unfold_secs  = 20,                    -- the countdown after the crew starts the broadcast
    hollow_types = {"Phobos T3", "Stalker R7", "Nirvana R5", "Atlantis X23", "Fiend G4"},
    hollow_count = 30,
    field_r      = 25,                    -- U: the field's radius round the centre (0, 0)
    nebulae      = 6,
    start        = {-32 * U, 0},          -- the ship; the beacon is just ahead of it
    probes       = 8,
    hollow_mode  = "patrolling",          -- "patrolling" | "listening" | "holding" | "attacking"
    heart        = {0, 0},                -- the Maw's heart: the beacon is released within 5U of it
}
local S = {}   -- beacon, hollow = {}, nebulae = {}, unfold_until

local INFO_POS = {"helms", "relay", "science", "engineering", "singlepilot"}
local SKIES = {"green", "purple", "void", "simulation", "default"}
local TIMES = {60, 120, 180, 300}
local RADII = {10, 15, 25, 30, 35, 45}
local HEARS = {3, 4, 6, 8, 10}
local MUFFLES = {0.2, 0.4, 0.6, 1.0}
local DECOY_LIFE = {60, 90, 150, 300}
local DECOY_U = {4, 6, 8, 10, 12, 15}
local REFS = {60, 90, 120, 150, 180, 240}

local function _cycle(list, cur)
    for i, v in ipairs(list) do if v == cur then return list[i % #list + 1] end end
    return list[1]
end

local function _ship()
    for _, p in ipairs(RT.players) do if RT.valid(p) then return p end end
    return nil
end

-- ── The beacon ───────────────────────────────────────────────────────────────
local function _info(text)
    for _, p in ipairs(RT.players) do
        if RT.valid(p) then
            for _, pos in ipairs(INFO_POS) do
                pcall(function()
                    if text then p:addCustomInfo(pos, "lullaby_" .. pos, text, 5)
                    else p:removeCustom("lullaby_" .. pos) end
                end)
            end
        end
    end
end

local function _startCountdown()
    S.unfold_until = getScenarioTime() + LAB.unfold_secs
    -- As in the Maw arc: unfolded, she can't be destroyed, and every Hollow awake converges on her (blind,
    -- not firing on her), hunting a crew it hears on the way in.
    pcall(function() S.beacon:setCanBeDestroyed(false) end)
    local n = HUNT.lure(S.beacon)
    RT.shipLog("[Lullaby] The broadcast will start in " .. LAB.unfold_secs .. " seconds. " .. n
        .. " Hollow are turning towards her. Stay close: the broadcast spreads from her.", "#80FFC0")
end

-- Hailed from anywhere, the Lullaby gives its status and the next step; the two actions (start the
-- broadcast, wake them) need the ship docked.
local function _beaconComms(source, target)
    local docked = source:isDocked(target)
    local release_u = CURE.cfg.release_u
    -- How far short of the release zone's ring (as the Maw arc says it), or inside it.
    local short_u = (CURE.heartDistance(target) or 0) / U - release_u
    local where = short_u <= 0 and "Inside the release zone" or string.format("%.1fU short of the release zone", short_u)
    if TOW.towedBy(target) then
        setCommsMessage(string.format("Lullaby is on your tow beam, folded. %s.\n\n"
            .. "Next: release it anywhere inside the release zone (the dotted %dU ring on your radar), "
            .. "then dock with it to bring it up and start the broadcast.", where, release_u))
        return
    end
    if CURE.awake() then
        setCommsMessage(string.format("Lullaby: the broadcast is off. Every ship it reached is awake (%d).",
            CURE.state.woke or 0))
        return
    end
    if CURE.waking() then
        setCommsMessage(string.format("Lullaby is waking them: %d%%, %d awake. The broadcast is easing off from "
            .. "the beacon outward. Give them room.", math.floor(CURE.wakeProgress() * 100), CURE.state.woke or 0))
        return
    end
    if CURE.state.beacon and CURE.progress() >= 1 then
        local n, need = CURE.samples(), CURE.cfg.samples
        if n < need then
            setCommsMessage(string.format("Lullaby: at full strength. %d ships asleep.\n\n"
                .. "Next: it cannot wake them blind. It needs deep scans of %d sleeping ships "
                .. "(they read as the Pale Sun now) to tune the wake to them. %d so far.", CURE.state.slept or 0, need, n))
            return
        end
        if not docked then
            setCommsMessage(string.format("Lullaby: at full strength, and %d sleepers sampled.\n\n"
                .. "Next: dock with it to start the wake.", n))
            return
        end
        setCommsMessage(string.format("Lullaby: at full strength, and %d sleepers sampled. "
            .. "The wake can be tuned to them. Ready to bring them back.", n))
        addCommsReply("Wake them", function()
            CURE.wake()
            setCommsMessage("The broadcast is changing. It will ease off from here outward, "
                .. "and they will wake as it does. Watch the sky.")
        end)
        return
    end
    if S.unfold_until then
        setCommsMessage(string.format("Lullaby: unfolding. Broadcast in %d seconds.\n\nNext: stay close. "
            .. "It spreads from her on its own.", math.ceil(S.unfold_until - getScenarioTime())))
        return
    end
    if CURE.state.beacon then
        setCommsMessage(string.format("Lullaby: broadcasting, %d%% strength, %d ships asleep.\n\n"
            .. "Next: once it is at full strength, deep scan %d sleeping ships so it can tune the wake to them.",
            math.floor(CURE.progress() * 100), CURE.state.slept or 0, CURE.cfg.samples))
        return
    end
    if not CURE.canRelease(target) then
        setCommsMessage(string.format("Lullaby, Phase II reversal transmitter, folded. %s.\n\n"
            .. "From here the broadcast won't reach all of them. Next: take it in on your tow beam (Engineering, "
            .. "within 2U) and release it anywhere inside the release zone (the dotted %dU ring on your radar), "
            .. "then dock with it to start the broadcast.", where, release_u))
        return
    end
    if not docked then
        setCommsMessage(string.format("Lullaby, Phase II reversal transmitter, folded. %s: "
            .. "close enough.\n\nNext: dock with it to start the broadcast.", where))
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
    b:setPosition(LAB.start[1] + 2500, LAB.start[2])
    b:setCanBeDestroyed(false)
    b:setDescriptions("A transmitter station, folded for transport.",
        "Lullaby: the Hob Works' Phase II reversal transmitter. Tow it into place, dock to bring it up.")
    b:setCommsScript(""):setCommsFunction(_beaconComms)
    -- A transmitter, not a port (as in the Maw arc): no probes (the 8 decoys are the run's), repairs,
    -- shields, energy or missiles.
    pcall(function()
        local bay = b.components.docking_bay
        bay.restock_probes, bay.repair, bay.charge_shields, bay.share_energy, bay.restock_missiles = false, false, false, false, false
    end)
    S.beacon = b
    TOW.offer(b, {name = "Lullaby"})
end

-- ── The field: Hollow and nebulae ────────────────────────────────────────────
-- A patrol for one ship, made once when it spawns: every other ship flies a loop round its spawn point
-- (4 points, 3-6U across), the rest run a lane back and forth (8-12U long) through it.
local function _route(i, x, y)
    local a0 = math.random() * 2 * math.pi
    if i % 2 == 1 then
        local r = (1.5 + math.random() * 1.5) * U
        local pts = {}
        for k = 0, 3 do
            local a = a0 + k * math.pi / 2
            pts[#pts + 1] = {x + math.cos(a) * r, y + math.sin(a) * r}
        end
        return pts
    end
    local half = (4 + math.random() * 2) * U
    return {{x + math.cos(a0) * half, y + math.sin(a0) * half}, {x - math.cos(a0) * half, y - math.sin(a0) * half}}
end

local function _orderHollow()
    HUNT.reset()
    for i, s in ipairs(S.hollow or {}) do
        if RT.valid(s) and s:getFaction() == "Hollow" then
            local post = S.posts and S.posts[i]
            if LAB.hollow_mode == "attacking" then s:orderRoaming()
            elseif LAB.hollow_mode == "patrolling" then HUNT.add(s, post and post[1], post and post[2], S.routes[i])
            elseif LAB.hollow_mode == "listening" then HUNT.add(s, post and post[1], post and post[2])
            else s:orderIdle() end
        end
    end
end

local function _inDisc(min_u, max_u)
    local a = math.random() * 2 * math.pi
    local d = math.sqrt(min_u ^ 2 + math.random() * (max_u ^ 2 - min_u ^ 2)) * U   -- even over the area
    return math.cos(a) * d, math.sin(a) * d
end

local function _spawnField()
    for _, s in ipairs(S.hollow or {}) do if RT.valid(s) then s:destroy() end end
    for _, n in ipairs(S.nebulae or {}) do if RT.valid(n) then n:destroy() end end
    S.hollow, S.nebulae, S.posts, S.routes = {}, {}, {}, {}
    for i = 1, LAB.nebulae do
        local x, y = _inDisc(4, LAB.field_r - 3)
        S.nebulae[#S.nebulae + 1] = Nebula():setPosition(x, y)
    end
    for i = 1, LAB.hollow_count do
        local x, y = _inDisc(2, LAB.field_r)
        local tmpl = LAB.hollow_types[(i - 1) % #LAB.hollow_types + 1]
        local s = CpuShip():setTemplate(tmpl):setFaction("Hollow")
        s:setPosition(x, y):setRotation(math.random(0, 359))
        s:setCallSign("Hollow " .. i)
        S.hollow[#S.hollow + 1] = s
        S.posts[i] = {x, y}
        S.routes[i] = _route(i, x, y)
    end
    _orderHollow()
end

local function _refillProbes()
    local p = _ship()
    if not p then return end
    pcall(function()
        p:setMaxScanProbeCount(LAB.probes)
        p:setScanProbeCount(LAB.probes)
    end)
    HUNT.armShip(p)
end

local function _reset()
    CURE.stop()
    S.unfold_until, S.told_full, S.told_samples = nil, nil, nil
    _info(nil)
    CURE.markHeart(LAB.heart[1], LAB.heart[2], "Release zone")
    _spawnBeacon()
    _spawnField()
    local p = _ship()
    if p then
        pcall(function() if p:getDockedWith() then p:commandUndock() end end)
        p:setPosition(LAB.start[1], LAB.start[2])
        p:setHeading(90)
        pcall(function() p:commandImpulse(0) end)
    end
    _refillProbes()
end

-- When a listener turns on the crew's ship (not a decoy), Science and Relay hear about it.
HUNT.onHeard = function(listener, quarry)
    if RT.isPlayer(quarry) then
        RT.popup(quarry, "science", "Science sensors show " .. listener:getCallSign() .. " has turned toward us. "
            .. "It heard us.")
    end
end

-- ── The GM screen ────────────────────────────────────────────────────────────
local showGM, showHunt, showCure

local function _moveShip(du)
    local p, b = _ship(), S.beacon
    if not (p and RT.valid(b)) then return end
    pcall(function() if p:getDockedWith() then p:commandUndock() end end)
    local bx, by = b:getPosition()
    p:setPosition(bx + du * U, by)
    p:setHeading(270)    -- facing the beacon
    pcall(function() p:commandImpulse(0) end)
end

showHunt = function()
    clearGMFunctions()
    addGMFunction("← Back", function() showGM() end)
    addGMFunction("Hearing: " .. HUNT.cfg.hear_u .. "U", function() HUNT.cfg.hear_u = _cycle(HEARS, HUNT.cfg.hear_u); showHunt() end)
    addGMFunction("...at " .. HUNT.cfg.ref_per_min .. "/min", function() HUNT.cfg.ref_per_min = _cycle(REFS, HUNT.cfg.ref_per_min); showHunt() end)
    addGMFunction("Nebula: x" .. HUNT.cfg.nebula_mult, function() HUNT.cfg.nebula_mult = _cycle(MUFFLES, HUNT.cfg.nebula_mult); showHunt() end)
    addGMFunction("Decoy life: " .. HUNT.cfg.decoy_secs .. "s", function() HUNT.cfg.decoy_secs = _cycle(DECOY_LIFE, HUNT.cfg.decoy_secs); showHunt() end)
    addGMFunction("Decoy heard: " .. HUNT.cfg.decoy_u .. "U", function() HUNT.cfg.decoy_u = _cycle(DECOY_U, HUNT.cfg.decoy_u); showHunt() end)
    addGMFunction("Ship's draw...", function()
        local p = _ship()
        if not p then return end
        local total, parts = HUNT.energyRate(p)
        addGMMessage(string.format("%s draws %.1f energy a minute:\nsystems' power levels %.1f\nshields %.1f\nwarp %.1f\ntow beam %.1f\n\nHeard within %.1fU (in open space).",
            p:getCallSign(), total, parts.systems, parts.shields, parts.warp, parts.tow,
            HUNT.cfg.hear_u * HUNT.loudness(p)))
    end)
    addGMFunction((HUNT.cfg.ring and "■" or "□") .. " Range ring on radar", function() HUNT.cfg.ring = not HUNT.cfg.ring; showHunt() end)
    addGMFunction("Hunting now: " .. HUNT.hunting(), function() showHunt() end)
end

showCure = function()
    clearGMFunctions()
    addGMFunction("← Back", function() showGM() end)
    addGMFunction("Time: " .. CURE.cfg.secs .. "s", function() CURE.cfg.secs = _cycle(TIMES, CURE.cfg.secs); showCure() end)
    addGMFunction("Radius: " .. CURE.cfg.max_u .. "U", function() CURE.cfg.max_u = _cycle(RADII, CURE.cfg.max_u); showCure() end)
    addGMFunction("Wake time: " .. CURE.cfg.wake_secs .. "s", function() CURE.cfg.wake_secs = _cycle(TIMES, CURE.cfg.wake_secs); showCure() end)
    addGMFunction("Samples: " .. CURE.cfg.samples, function() CURE.cfg.samples = _cycle({1, 3, 5, 8}, CURE.cfg.samples); showCure() end)
    addGMFunction("Sky: " .. CURE.cfg.sky, function()
        CURE.cfg.sky = _cycle(SKIES, CURE.cfg.sky); CURE.styleZone(); showCure()
    end)
    for _, id in ipairs(CURE.EFFECT_ORDER) do
        local key = id
        addGMFunction((CURE.effects[key] and "■ " or "□ ") .. key, function()
            CURE.effects[key] = not CURE.effects[key]
            CURE.styleZone()
            showCure()
        end)
    end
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
        if not CURE.waking() and not CURE.awake() then
            addGMFunction("Wake now (skip samples)", function()
                if CURE.progress() < 1 then CURE.state.elapsed = CURE.cfg.secs end   -- full strength first
                CURE.state.next_draw = 0
                CURE.tick(getScenarioTime())
                CURE.wake()
                showGM()
            end)
        end
    end
    addGMFunction("Reset everything", function() _reset(); showGM() end)
    addGMFunction("Hollow: " .. LAB.hollow_mode, function()
        LAB.hollow_mode = _cycle({"patrolling", "listening", "holding", "attacking"}, LAB.hollow_mode); _orderHollow(); showGM()
    end)
    addGMFunction((HUNT.decoys and "■ " or "□ ") .. "decoy probes", function() HUNT.decoys = not HUNT.decoys; showGM() end)
    addGMFunction("Refill probes (" .. LAB.probes .. ")", function() _refillProbes() end)
    addGMFunction("Hunt tuning...", function() showHunt() end)
    addGMFunction("Cure look...", function() showCure() end)
    addGMFunction("Beacon → heart", function()
        if not RT.valid(S.beacon) then return end
        TOW.withdraw(S.beacon)
        S.beacon:setPosition(LAB.heart[1] + 2 * U, LAB.heart[2])
        TOW.offer(S.beacon, {name = "Lullaby"})   -- withdraw lets go and drops the offer
        _moveShip(2)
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
    RT.spawnPlayer(LAB.start[1], LAB.start[2], 90)
    onNewPlayerShip(function(ship)
        ship:setFaction(RT.PLAYER_FACTION)
        RT.adoptPlayer(ship)
        _refillProbes()
    end)
    HUNT.decoys = true
    -- The broadcast reaches the whole field from anywhere inside the release circle.
    CURE.cfg.max_u = LAB.field_r + CURE.cfg.release_u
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
    -- Once the Lullaby is at 100%, nothing is listening: the EM readout and its ring go.
    HUNT.setShown(not (CURE.state.beacon and CURE.progress() >= 1))
    HUNT.tick(now)
    if now >= _next_info then
        _next_info = now + 1
        if S.unfold_until then
            _info(string.format("Lullaby: broadcast in %d s", math.ceil(S.unfold_until - now)))
        elseif CURE.awake() then
            _info(string.format("Lullaby: done, %d awake", CURE.state.woke or 0))
        elseif CURE.waking() then
            _info(string.format("Lullaby: waking %d%%, %d awake", math.floor(CURE.wakeProgress() * 100),
                CURE.state.woke or 0))
        elseif CURE.state.beacon and CURE.progress() >= 1 then
            local n = CURE.samples()
            _info(string.format("Lullaby: %d asleep, samples %d/%d", CURE.state.slept or 0, n, CURE.cfg.samples))
            if not S.told_full then
                S.told_full = true
                RT.shipLog("[Lullaby] Full strength. To wake them it needs deep scans of "
                    .. CURE.cfg.samples .. " sleeping ships.", "#80FFC0")
            end
            if n >= CURE.cfg.samples and not S.told_samples then
                S.told_samples = true
                RT.shipLog("[Lullaby] Enough samples. Dock with Lullaby to wake them.", "#80FFC0")
            end
        elseif CURE.state.beacon then
            _info(string.format("Lullaby: %d%%, %.1fU, %d asleep", math.floor(CURE.progress() * 100),
                CURE.radius() / U, CURE.state.slept or 0))
        elseif RT.valid(S.beacon) and CURE.heartDistance(S.beacon) then
            -- Before the broadcast: how far the beacon is from the heart.
            local d = CURE.heartDistance(S.beacon) / U
            if CURE.canRelease(S.beacon) then
                _info(string.format("Lullaby: %.1fU from the heart, close enough", d))
            else
                _info(string.format("Lullaby: %.1fU from the heart (need %d)", d, CURE.cfg.release_u))
            end
        end
    end
end
