-- ee/ragtag/missions/thinair.lua
-- Thin Air (the user's idea, 2026-12-19: a Firefly "Out of Gas" kind of mission, with its own story and names). A
-- charter fare across a long empty stretch pays well over the odds. Halfway, the reactor's power bus fails: every
-- system limps on a 5% trickle, the warp drive is dead, and the air scrubbers on the same bus fail. The nearest yard
-- with a bus regulator is too far for the dead ship, not for its launch. Halfway there, a towing outfit finds the dark
-- ship and wants to know why it is sitting still. GM guide: docs/GM_THINAIR_MISSION.md. Plan: scenarios/sandbox/plan.md.
--
-- Structure: init -> hook -> transit -> stranded -> fit -> deliver -> done
--   hook      Rezkov over, BOARD_JOBS more board jobs, the ship has a launch: the charter on one port's board (an
--             ordinary-looking passenger fare, JOBS.build("passenger"), paying FARE_MULT times a fare, on a long clock
--             that keeps running: late is half the fare).
--   transit   the fare taken; past BREAK_AT of the route and BREAK_CLEAR_U from every port: the breakdown.
--   stranded  every system's maximum TRICKLE, warp 0 (setSystemHealthMax: the repair crews cannot lift it); the
--             life-support countdown (LIFE_SECS, slower when Engineering cuts the power) on every console; the
--             nearest port with a shipwright sells the launch a regulator (ARC's craft opt-in), carried home in its
--             hold (RT.toHold). The towers: at the launch's halfway point (or TOWER_FALLBACK s), a recovery outfit (the
--             tow job's deck of names); the bluff over comms (suspicion), then a move in to break the ship down and
--             tow it to Blackwater; the line breaks with the tug destroyed or its impulse hacked to half. The tug,
--             destroyed, drops a regulator only the launch can reach.
--   fit       the part aboard: Engineering's "Fit the regulator" (FIT_SECS).
--   deliver   the systems back: deliver the fare. The towers leave once the ship moves.
--   done      "saved" (on time: fare + TIP, Independent +REP) | "late" (half the fare) | "towed" (a ransom: RANSOM of
--             the ship's credits) | "out_of_air" (everyone aboard dies: the ship destroyed, the usual loss; the
--             launch's crew live) | "fare_lost" | "lost" (the ship lost some other way). One-time.

local M = {}
M.id             = "thinair"
M.name           = "Thin Air"
M.summary        = "A charter fare across empty space; the reactor's power bus fails halfway and the air starts to go. "
    .. "The launch must fetch a regulator from the nearest yard while a towing outfit circles the dark ship."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.BOARD_JOBS     = 2
M.ROUTE_MIN_U    = 70       -- the charter's route: at least this long ...
M.MID_CLEAR_U    = 25       -- ... with its middle at least this far from any port
M.BREAK_AT       = 0.3      -- the breakdown: past this share of the route ...
M.BREAK_CLEAR_U  = 30       -- ... and at least this far from every port
M.FARE_MULT      = 2.0      -- the charter pays this many fares
M.CLOCK_MULT     = 2.0      -- on a clock this many times a fare's
M.TIP            = 400
M.REP            = 50
M.LIFE_SECS      = 600
M.TRICKLE        = 0.05     -- every system's maximum after the breakdown (warp: 0)
M.SYSTEMS        = {"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "jumpdrive", "frontshield", "rearshield"}
M.PART_COST      = 500
M.HAGGLE_COST    = 400
M.FIT_SECS       = 30
M.TOWER_FALLBACK = 240      -- the towers come this long after the breakdown if the launch has not gone halfway
M.TOWER_DIST     = 8 * U
M.ESCORTS        = 2
M.SUS_START      = 40
M.SUS_STILL      = 10       -- every SUS_EVERY s the ship sits still
M.SUS_EVERY      = 30
M.SUS_SCAN       = 20       -- once, when they scan it and see the shields flat
M.BREAK_HULL     = 0.4      -- the escorts break off at this share of the ship's hull
M.TOW_GAP        = 1500
M.TOW_SPEED      = 200
M.YARD_R         = 5 * U    -- the tug at its yard: towed
M.RANSOM         = 0.4

local _TOWERS_YARD = "Blackwater"
local _CONSOLES = {"helms", "weapons", "engineering", "science", "relay", "tactical", "engineering+", "operations", "singlepilot"}

function M.init_state()
    return {
        route = nil, fare = nil, inject = nil, fare_taken = false,
        broken = false, broke_at = nil, air = nil, logged = {}, yard = nil,
        bought = false, haggled = false, cost = nil, part_aboard = false,
        fit_end = nil, fixed = false, air_out = false,
        towers = nil, tower_name = nil, sus = nil, next_still = nil, scan_at = nil, scanned = false,
        moved_in = false, broke_down = false, towing = false, told = {}, leaving = false,
        force_break = false,
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local _active, _st = ARC.accessors("thinair")

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

local function _mmss(s)
    s = math.max(0, math.floor(s))
    return string.format("%d:%02d", s // 60, s % 60)
end

local function _ports(friendly_only)
    local out = {}
    for _, s in ipairs(VERSE.STATIONS or {}) do
        if not friendly_only or (s.fac ~= "Corsairs" and s.fac ~= "Hollow") then
            local e = RT.find(s.cs)
            if RT.valid(e) then out[#out + 1] = {cs = s.cs, e = e, x = s.x * U, y = s.y * U, fac = s.fac} end
        end
    end
    return out
end

local function _nearestPort(x, y)
    local best, bd
    for _, p in ipairs(_ports(false)) do
        local d = ARC.dist(x, y, p.x, p.y)
        if not bd or d < bd then best, bd = p, d end
    end
    return best, bd or math.huge
end

local function _speed(p)
    local vx, vy = 0, 0
    pcall(function() vx, vy = p:getVelocity() end)
    return math.sqrt(vx * vx + vy * vy)
end

-- ── The charter ─────────────────────────────────────────────────────────────

-- A route across open space: two friendly ports ROUTE_MIN_U+ apart, its middle MID_CLEAR_U+ from any port (else the
-- clearest there is).
function M.pickRoute()
    local ports = _ports(true)
    local good, best, best_clear = {}, nil, -1
    for i = 1, #ports do
        for j = 1, #ports do
            local a, b = ports[i], ports[j]
            if i ~= j then
                local len = ARC.dist(a.x, a.y, b.x, b.y)
                if len >= M.ROUTE_MIN_U * U then
                    local _, clear = _nearestPort((a.x + b.x) / 2, (a.y + b.y) / 2)
                    if clear >= M.MID_CLEAR_U * U then good[#good + 1] = {a = a.cs, b = b.cs} end
                    if clear > best_clear then best, best_clear = {a = a.cs, b = b.cs}, clear end
                end
            end
        end
    end
    if #good > 0 then return good[math.random(#good)] end
    return best
end

local _CHAT = {
    "The Vargas keep to their cabin. One of them has asked twice how long the trip is.",
    "\"Quiet ship. Good. We like quiet.\"",
}
local _CHAT_SCARED = {
    "\"Why is it getting colder? Why is it getting quieter?\"",
    "Somebody in the passenger cabin is praying. It might be the eldest Varga.",
    "\"You said this was a good ship. You said that.\"",
}

local function _passengerLine(lines)
    ARC.log("[Passenger] " .. lines[math.random(#lines)], "#C0C0FF")
end

local _fareDone, _fareFailed, _fareLate

local function _makeFare(st)
    local route = st.route
    local P = JOBS.module("passenger")
    local p = ARC.player()
    local tier = (p and JOBS.maxTier) and JOBS.maxTier(p) or 0
    local oe, de = RT.find(route.a), RT.find(route.b)
    local ox, oy = oe:getPosition()
    local dx, dy = de:getPosition()
    local dist = math.sqrt((dx - ox) ^ 2 + (dy - oy) ^ 2)
    local ctx = JOBS.offerContext and JOBS.offerContext(route.a)
    local range = ctx and ctx.distanceRange or {min = 20 * U, max = 120 * U}
    local reg = VERSE.regionAt(dx, dy)
    local fare = JOBS.calcReward(JOBS.ECONOMY.base_reward[tier] or JOBS.ECONOMY.base_reward[0],
        JOBS.ECONOMY.type_mult["passenger"], dist, reg and reg.danger or 0, range.min, range.max, 1.0)
    local reward = math.floor(fare * M.FARE_MULT / 5 + 0.5) * 5
    local clock = math.floor((P and P.duration and P.duration({distance_u = dist}) or 1200) * M.CLOCK_MULT)
    return JOBS.build("passenger", {
        id = "thinair_fare", origin = route.a, dest = route.b, tier = tier,
        cargo = "the Varga party", who = "a party of four who want to travel quietly", reward = reward,
        brief = "A family of four, the Vargas, want passage to " .. route.b .. " and will not say why. They pay for a "
            .. "quiet trip, and they pay well: about twice a fare.\n\n\"Cash up front. No stops, no questions.\"",
        complete_msg = '"We\'re alive. You kept us alive. Here: for the air we breathed."',
        chat = _CHAT, ask = "Pays well: a charter.", time_limit = clock, late_grace = clock,
        on_accept = function() local s = _st(); if s then s.fare_taken = true end end,
        on_complete = function(m) _fareDone(m) end,
        on_fail = function(m) _fareFailed(m) end,
        on_late = function(m) _fareLate(m) end,
    })
end

local function _ensureFare(st, accept)
    if not st.route then st.route = M.pickRoute() end
    if not st.route then return nil end
    if not st.fare then st.fare = _makeFare(st) end
    if accept and not st.fare_taken then
        if JOBS.accept(st.fare, true, ARC.player()) then st.fare_taken = true end
    end
    return st.fare
end

local function _offerFare(st)
    if st.inject or not _ensureFare(st, false) then return end
    st.inject = JOBS.inject({category = "THINAIR_FARE", priority = 3, ensure = true, origin = st.route.a,
        record = st.fare})
end

-- ── The breakdown ───────────────────────────────────────────────────────────

local function _setSystems(p, max)
    if not RT.valid(p) then return end
    for _, sys in ipairs(M.SYSTEMS) do
        pcall(function() p:setSystemHealthMax(sys, max) end)
        if max < 1 then pcall(function() p:setSystemHealth(sys, math.min(p:getSystemHealth(sys), max)) end) end
    end
    pcall(function() p:setSystemHealthMax("warp", max < 1 and 0 or 1) end)
    if max < 1 then pcall(function() p:setSystemHealth("warp", 0) end) end
end

local function _clearConsoles(p)
    if not RT.valid(p) then return end
    for _, pos in ipairs(_CONSOLES) do pcall(function() p:removeCustom("thinair_air_" .. pos) end) end
    pcall(function() p:removeCustom("thinair_fit") end)
    pcall(function() p:removeCustom("thinair_fit2") end)
end

local function _showAir(st, p)
    if not RT.valid(p) or not st.air then return end
    local text
    if st.fit_end then
        text = "FITTING THE REGULATOR " .. _mmss(st.fit_end - getScenarioTime())
    else
        text = "LIFE SUPPORT " .. _mmss(st.air)
    end
    if text == st._shown then return end
    st._shown = text
    for i, pos in ipairs(_CONSOLES) do
        pcall(function() p:addCustomInfo(pos, "thinair_air_" .. pos, text, -10) end)
    end
end

local function _regText(fixed, spare)
    local st = _st() or {}
    local L = {
        "POWER BUS REGULATOR",
        "",
        "The regulator keeps the reactor's power bus steady. When it burns out the bus can only pass a trickle: every "
            .. "system drops to about 5%, the warp drive dies outright, and the air scrubbers on the same bus stop. "
            .. "The repair drones cannot fix it: the part has to be replaced.",
        "",
        "WHERE TO GET ONE",
        "Any yard with a shipwright keeps them. " .. (st.yard and ("The nearest when the bus failed: " .. st.yard .. ".") or ""),
    }
    if fixed then
        L[#L + 1] = ""
        L[#L + 1] = "ALWAYS KEEP A SPARE ABOARD. A dead bus far from a yard is a dead crew."
    end
    if spare then
        L[#L + 1] = ""
        L[#L + 1] = "A spare is stowed in the hold."
    end
    return table.concat(L, "\n")
end

local function _addRegPage()
    if not (SCIDB and SCIDB.addEntryOnce and SCIDB.SHIP_SYSTEMS) then return end
    SCIDB.addEntryOnce("thinair_regulator", SCIDB.SHIP_SYSTEMS, "Power Bus Regulator",
        _regText(RT.flag("thinair_fixed"), RT.flag("thinair_spare")))
end

local function _refreshRegPage()
    local e = SCIDB and SCIDB.get and SCIDB.get("thinair_regulator")
    if e then pcall(function() e:setLongDescription(_regText(RT.flag("thinair_fixed"), RT.flag("thinair_spare"))) end) end
end

local _yardHook   -- (defined with the yard, below)

local function _pickYard(st)
    if st.yard then return end
    local p = ARC.player()
    if not p then return end
    local px, py = p:getPosition()
    local best, bd
    for _, port in ipairs(_ports(true)) do
        local info = RT.stations and RT.stations[port.cs]
        if info and info.shop then
            local d = ARC.dist(px, py, port.x, port.y)
            if not bd or d < bd then best, bd = port.cs, d end
        end
    end
    st.yard = best
end

local function _breakdown(st, quiet)
    if st.broken then return end
    local p = ARC.player()
    if not p then return end
    st.broken, st.broke_at = true, getScenarioTime()
    st.air = st.air or M.LIFE_SECS
    _pickYard(st)
    _setSystems(p, M.TRICKLE)
    pcall(function() p:commandWarp(0) end)
    pcall(function() p:commandImpulse(0) end)
    RT.flag("thinair_broken", true)
    if st.yard then ARC.stationHook(st.yard, _yardHook, {craft = true}) end
    _showAir(st, p)
    if not quiet then
        RT.sound("power_failure", {now = true})   -- the crunch and the whole ship winding down (2026-12-23)
        ARC.log("[Engineering] A bang somewhere aft, and the lights flicker. The reactor's power bus has failed: the "
            .. "regulator is burned out. Every system is down to a trickle, the warp drive is dead, and the air "
            .. "scrubbers are on the same bus.", "#FF4444")
        ARC.log(string.format("[Engineering] Life support: %s. We need a new regulator, and %s has one. The launch "
            .. "can get there; we can't.", _mmss(st.air), st.yard or "the nearest yard"), "#FFAA40")
        _passengerLine(_CHAT_SCARED)
    end
    _addRegPage()
    RT.setObjective("Get a regulator", true, "thinair")
end

-- ── The towers ──────────────────────────────────────────────────────────────

local function _towerShips(st)
    local out = {}
    if st.towers then
        if RT.valid(st.towers.tug) then out[#out + 1] = st.towers.tug end
        for _, e in ipairs(st.towers.escorts or {}) do if RT.valid(e) then out[#out + 1] = e end end
    end
    return out
end

local _dropPart   -- (with the part's arrival, below)

local function _spawnTowers(st)
    if st.towers then return end
    local p = ARC.player()
    if not p then return end
    local px, py = p:getPosition()
    local a = math.random() * 2 * math.pi
    local x, y = px + math.cos(a) * M.TOWER_DIST, py + math.sin(a) * M.TOWER_DIST
    local name = RT.pickName("tow_raiders", TOW.INTERCEPT_NAMES)
    st.tower_name = name
    local tug = CpuShip():setTemplate("Equipment Freighter 3"):setFaction("Independent"):setCallSign(name)
    tug:setPosition(x, y):setWarpDrive(false):setJumpDrive(false)
    tug:setImpulseMaxSpeed(M.TOW_SPEED, M.TOW_SPEED)
    tug:setDescriptions("A recovery tug.", "A salvage outfit's tug, \"" .. name .. "\": a tow rig and a winch, and a "
        .. "crew that knows what a dark ship is worth.")
    tug:orderFlyTowards(px + math.cos(a) * 5 * U, py + math.sin(a) * 5 * U)
    tug:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) M.towerComms(src, tgt) end,
        '"This isn\'t about you. Keep moving."'))
    RT.onKill(tug, function(s) local cur = _st(); if cur then _dropPart(cur, s) end end)
    local escorts = {}
    for i = 1, M.ESCORTS do
        local e = CpuShip():setTemplate("Adder MK5"):setFaction("Independent")
        e:setCallSign(RT.pickName("tow_raiders", TOW.INTERCEPT_NAMES))
        e:setPosition(x + 600 * i, y - 600 * i)
        e:orderFlyFormation(tug, 600 * i, -600 * i)
        escorts[#escorts + 1] = e
    end
    st.towers = {tug = tug, escorts = escorts}
    st.sus = M.SUS_START
    st.next_still = getScenarioTime() + M.SUS_EVERY
    st.scan_at = getScenarioTime() + 15
    ARC.hail(tug, '"Evening. Saw you sitting dark out here. Everything all right over there?"', name)
    ARC.log("[Science] A tug and two escorts just dropped out of warp nearby: \"" .. name .. "\", a recovery "
        .. "outfit. They're hailing.", "#FFAA40")
end

local function _captain(st)
    local s = st.sus or 0
    if s < 40 then return '"Uh huh. Well, holler if you need us."' end
    if s < 70 then return '"Funny. Your drive\'s reading cold from here."' end
    return '"You\'re not fooling anybody, friend. Last chance to ask nicely."'
end

local _moveIn

local function _bump(st, d)
    st.sus = math.max(0, math.min(100, (st.sus or 0) + d))
    if st.sus >= 100 and not st.moved_in then _moveIn(st) end
end

-- Do any of the towers' ships sit inside one of the ship's beam arcs (direction only: the ship cannot turn quickly)?
local function _inArcs(p, ships)
    local h = 0
    pcall(function() h = p:getRotation() end)
    local px, py = p:getPosition()
    for i = 0, 15 do
        local range, arc, dir = 0, 0, 0
        pcall(function() range, arc, dir = p:getBeamWeaponRange(i), p:getBeamWeaponArc(i), p:getBeamWeaponDirection(i) end)
        if (range or 0) > 0 then
            for _, s in ipairs(ships) do
                local sx, sy = s:getPosition()
                local a = math.deg(math.atan(sy - py, sx - px))
                local diff = ((a - (h + dir)) + 540) % 360 - 180
                if math.abs(diff) <= arc / 2 then return true end
            end
        end
    end
    return false
end

local function _concordOrCorsairNear(p)
    local px, py = p:getPosition()
    for _, o in ipairs(getObjectsInRadius(px, py, 20 * U) or {}) do
        if o ~= p and RT.valid(o) and isObjectType(o, "CpuShip") then
            local f = o:getFaction()
            if f == "Concord" or f == "Corsairs" or f == "Corsair Friendly" then return true end
        end
    end
    return false
end

local _BLUFFS = {
    {key = "test", label = "\"Running a cold drive test. Leave us to it.\""},
    {key = "escort", label = "\"Our escort is two minutes out.\""},
    {key = "stall", label = "\"Stand by. We're checking our logs.\""},
    {key = "guns", label = "\"Our guns are hot. Back off.\""},
    {key = "part", label = "\"You wouldn't carry a power bus regulator?\""},
}

-- The outcome of one answer (also for tests): the suspicion's change and the captain's reply.
function M.bluff(st, key)
    local p = ARC.player()
    st.told[key] = true
    if key == "test" then _bump(st, -25); return '"A cold test. Out here. Sure."' end
    if key == "stall" then _bump(st, -15); return '"Take your time. We\'ve got all night. Do you?"' end
    if key == "escort" then
        local odds = (p and _concordOrCorsairNear(p)) and 0.7 or 0.2
        if math.random() < odds then _bump(st, -25); return '"Your escort. Right. We\'ll... give you some room."' end
        _bump(st, 15); return '"Funny, I don\'t see anybody on our scope. Anybody at all."'
    end
    if key == "guns" then
        if p and _inArcs(p, _towerShips(st)) then _bump(st, -30); return '"Easy. Easy. Nobody needs to get hurt."' end
        _bump(st, 20); return '"Hot guns, pointed the other way? Sure."'
    end
    if key == "part" then
        _bump(st, 100); return '"A regulator. Now there\'s a word. Sit tight, friend."'
    end
    return _captain(st)
end

function M.towerComms(src, tgt)
    local st = _st()
    if not st or not st.towers then setCommsMessage('"Nothing to say."'); return end
    if st.moved_in then
        setCommsMessage('"Should\'ve asked nicely when you had the chance. Sit tight; this will be over soon."')
        return
    end
    if st.leaving then setCommsMessage('"Huh. Guess you\'re fine. Fly safe."'); return end
    setCommsMessage(_captain(st))
    for _, b in ipairs(_BLUFFS) do
        if not st.told[b.key] then
            addCommsReply(b.label, function(s, t)
                local cur = _st()
                if not cur then return end
                local reply = M.bluff(cur, b.key)
                setCommsMessage(reply)
                if not cur.moved_in then addCommsReply("Back", function(s2, t2) M.towerComms(s2, t2) end) end
            end)
        end
    end
end

_moveIn = function(st)
    if st.moved_in or not st.towers then return end
    st.moved_in = true
    local p = ARC.player()
    for _, s in ipairs(_towerShips(st)) do s:setFaction("Shroud Raiders") end
    for _, e in ipairs(st.towers.escorts) do if RT.valid(e) and p then RT.orderAttack(e, p) end end
    if RT.valid(st.towers.tug) and p then st.towers.tug:orderFlyTowards(p:getPosition()) end
    if RT.valid(st.towers.tug) then
        ARC.hail(st.towers.tug, '"That\'s what we thought. Sit tight. We\'ll have you in tow in no time."', st.tower_name)
    end
    ARC.log("[Science] The recovery outfit is moving in, guns warm. They mean to break us down and tow us off. "
        .. "Destroy the tug, or have Relay hack its engines to cut the line.", "#FF4444")
    RT.setObjective("Stop the tug", true, "thinair_towers")
end

local _towed

local function _tickTowers(st, now)
    local p = ARC.player()
    if not p or not st.towers then return end
    local tug = st.towers.tug
    -- The bluff: suspicion rises while the ship sits still, and once when they scan it.
    if not st.moved_in and not st.leaving then
        if now >= (st.next_still or now) then
            st.next_still = now + M.SUS_EVERY
            if _speed(p) < 20 then _bump(st, M.SUS_STILL) end
        end
        if not st.scanned and now >= (st.scan_at or now) then
            st.scanned = true
            _bump(st, M.SUS_SCAN)
            if RT.valid(tug) then ARC.hail(tug, '"Funny. Your shields read flat from here."', st.tower_name) end
        end
        -- The bluff held, the part fitted, the ship moving: they give up.
        if st.fixed and _speed(p) > 60 then
            st.leaving = true
            if RT.valid(tug) then ARC.hail(tug, '"Huh. Guess you\'re fine. Fly safe."', st.tower_name) end
            local bw = RT.find(_TOWERS_YARD)
            for _, s in ipairs(_towerShips(st)) do
                if RT.valid(bw) then s:orderFlyTowards(bw:getPosition()) else s:orderIdle() end
            end
            RT.after(60, function() local cur = _st(); if cur and cur.towers then ARC.kill(_towerShips(cur)) end end,
                "thinair_towers_gone")
        end
        return
    end
    if not st.moved_in then return end
    -- Breaking the ship down: the escorts stop at BREAK_HULL.
    if not st.broke_down and p:getHull() <= p:getHullMax() * M.BREAK_HULL then
        st.broke_down = true
        for _, e in ipairs(st.towers.escorts) do
            if RT.valid(e) then e:setFaction("Independent"); if RT.valid(tug) then e:orderFlyFormation(tug, 800, 0) end end
        end
        if RT.valid(tug) then ARC.hail(tug, '"That\'ll do. Hold still while we hook you up."', st.tower_name) end
    end
    -- The tow line.
    local hacked = false
    if RT.valid(tug) then pcall(function() hacked = tug:getSystemHackedLevel("impulse") >= 0.5 end) end
    if st.towing and (not RT.valid(tug) or hacked) then
        st.towing = false
        if RT.valid(tug) then
            ARC.log("[Relay] The tug's drive is ours: the tow line goes slack. It won't hold for long.", "#80FF80")
        end
        return
    end
    if not RT.valid(tug) or hacked then return end
    local d = RT.dist(tug, p)
    if not st.towing then
        if d > M.TOW_GAP + 600 then tug:orderFlyTowards(p:getPosition()) return end
        st.towing = true
        local bw = RT.find(_TOWERS_YARD)
        if RT.valid(bw) then tug:orderFlyTowards(bw:getPosition()) end
        ARC.log("[Engineering] A tow line just locked on. They're hauling us toward " .. _TOWERS_YARD .. ".", "#FF4444")
        RT.setObjective("Break the tow line", true, "thinair_towers")
        return
    end
    if d > M.TOW_GAP then
        local tx, ty = tug:getPosition()
        local px, py = p:getPosition()
        p:setPosition(tx + (px - tx) / d * M.TOW_GAP, ty + (py - ty) / d * M.TOW_GAP)
    end
    local bw = RT.find(_TOWERS_YARD)
    if RT.valid(bw) and RT.dist(tug, bw) <= M.YARD_R then _towed(st) end
end

-- ── The yard, and the part ──────────────────────────────────────────────────

local _partHome

local function _buy(src, cost)
    local st = _st()
    if not st then return end
    if RT.credits(src) < cost then
        setCommsMessage('"No credit, no regulator. I\'m sorry. I am."')
        return
    end
    RT.addCredits(-cost, "Thin Air: a power bus regulator", src)
    st.bought, st.cost = true, cost
    RT.toHold(src, "a power bus regulator", function() local cur = _st(); if cur then _partHome(cur, false) end end)
    setCommsMessage('"There. Wrapped and strapped. Go. Fly fast."')
end

_yardHook = function(src, tgt, info)
    local st = _st()
    if not st or not st.broken or st.fixed or tgt:getCallSign() ~= st.yard then return end
    if not (_active("stranded") or _active("fit")) or not ARC.docked(src, tgt, nil, {craft = true}) then return end
    if st.bought then
        addCommsReply("The regulator", function() setCommsMessage('"You\'ve got it. Why are you still here? Go!"') end)
        return
    end
    addCommsReply("A power bus regulator, fast", function(s, t)
        local cost = st.haggled_ok and M.HAGGLE_COST or M.PART_COST
        setCommsMessage(string.format('"A regulator. Your bus blew? Then your air\'s going. %s credits, and I\'ll '
            .. 'pack it myself."\n\nBalance: %s credits.', _cr(cost), _cr(RT.credits(s))))
        addCommsReply(string.format("Buy it (%s cr)", _cr(cost)), function(s2, t2) _buy(s2, cost) end)
        if not st.haggled then
            addCommsReply("Haggle", function(s2, t2)
                st.haggled = true
                if math.random() < 0.5 then
                    st.haggled_ok = true
                    setCommsMessage('"Fine. ' .. _cr(M.HAGGLE_COST) .. '. Nobody should die over a hundred credits."')
                    addCommsReply(string.format("Buy it (%s cr)", _cr(M.HAGGLE_COST)), function(s3, t3) _buy(s3, M.HAGGLE_COST) end)
                else
                    setCommsMessage('"' .. _cr(M.PART_COST) .. '. It\'s a fair price and you know it."')
                    addCommsReply(string.format("Buy it (%s cr)", _cr(M.PART_COST)), function(s3, t3) _buy(s3, M.PART_COST) end)
                end
            end)
        end
    end)
end

-- The part reaches the ship: the yard's (the launch's hold handed over) or the tug's (dropped, picked up).
_partHome = function(st, salvaged)
    if st.fixed then
        RT.flag("thinair_spare", true)
        ARC.log("[Relay] Good to have a spare one of these...", "#80FF80")
        _refreshRegPage()
        return
    end
    if st.part_aboard then return end
    st.part_aboard = true
    ARC.log("[Engineering] The regulator's aboard" .. (salvaged and ", out of the tug's spares" or "")
        .. ". Fit it: the button's on Engineering.", "#80FF80")
    if _active("stranded") then MISSIONS.phase("thinair", "fit") end
end

_dropPart = function(st, tug)
    if st.dropped or not RT.valid(tug) then return end
    st.dropped = true
    local x, y = tug:getPosition()
    st.part_pod = PICKUP.spawn{x = x, y = y, callsign = "Regulator", desc = {"Salvage Container",
        "A power bus regulator from the tug's spares, still in its packing."},
        goods = {label = "a power bus regulator (from the tug)", apply = function()
            local cur = _st(); if cur then _partHome(cur, true) end
        end}}
    ARC.log("[Science] The tug's gone, and its spares are floating free: one of them reads like a power bus "
        .. "regulator. We can't reach it. The launch can.", "#FFCC80")
end

-- ── The fit ─────────────────────────────────────────────────────────────────

local function _fixed(st)
    if st.fixed then return end
    st.fixed = true
    st.fit_end = nil
    local p = ARC.player()
    _setSystems(p, 1)
    _clearConsoles(p)
    st._shown = nil
    RT.flag("thinair_fixed", true)
    _refreshRegPage()
    ARC.log("[Engineering] The bus is steady. Everything's coming back up, warp included, and the scrubbers are "
        .. "running. Breathe.", "#80FF80")
    _passengerLine({'"Is it over? Is it really over?"'})
    RT.clearObjective("thinair")
    if _active("fit") then MISSIONS.phase("thinair", "deliver") end
end

function M.fitPressed()
    local st = _st()
    if not st or not _active("fit") or st.fit_end or st.fixed then return end
    st.fit_end = getScenarioTime() + M.FIT_SECS
    st._shown = nil
    ARC.log("[Engineering] Fitting the regulator. Hold the reactor steady.", "#FFCC80")
end

local function _fitButtons(p)
    if not RT.valid(p) then return end
    pcall(function() p:addCustomButton("engineering", "thinair_fit", "Fit the regulator", function() M.fitPressed() end, -9) end)
    pcall(function() p:addCustomButton("engineering+", "thinair_fit2", "Fit the regulator", function() M.fitPressed() end, -9) end)
end

-- ── The endings ─────────────────────────────────────────────────────────────

local function _finish(outcome, fn)
    if fn then ARC.once("thinair_rewarded", fn) end
    RT.flag("thinair_arc_done", outcome)
    MISSIONS.phase("thinair", "done")
end

-- Everyone aboard dies: the ship destroyed by damage (so the engine records the loss: RT.chargeLoss, "ship_lost"). A
-- launch in the clamp goes with it; one that is out survives. (Tests replace this: their own ship must live.)
function M.killCrew(p)
    for _, l in ipairs(RT.SHUTTLE.launches(p)) do
        if RT.SHUTTLE.isAboard(l) then pcall(function() l:setCanBeDestroyed(true); l:destroy() end) end
    end
    pcall(function() p:setCanBeDestroyed(true) end)
    local x, y = p:getPosition()
    pcall(function() p:takeDamage(p:getHullMax() * 20 + 5000, "kinetic", x + 100, y) end)
end

local function _outOfAir(st)
    if st.air_out then return end
    st.air_out = true
    local p = ARC.player()
    ARC.log("[Engineering] The air's gone.", "#FF4444")
    if p then M.killCrew(p) end
    -- (the "ship_lost" event, below, records the ending; this is a fallback when no event comes)
    RT.after(2, function() if not RT.flag("thinair_arc_done") then _finish("out_of_air") end end, "thinair_air_out")
end

_towed = function(st)
    local p = ARC.player()
    st.towing = false
    local ransom = math.floor(RT.credits() * M.RANSOM / 5) * 5
    if st.fare and st.fare_taken then JOBS.cancel(st.fare) end
    _setSystems(p, 1)
    _clearConsoles(p)
    ARC.log(string.format("[%s] \"Welcome to the yard. We patched your air, you're welcome. You can have your ship back "
        .. "for %s credits.\" The Vargas walk off without a word. The fare is gone.", st.tower_name or "Recovery",
        _cr(ransom)), "#FF8080")
    _finish("towed", function() RT.addCredits(-ransom, "Thin Air: the ransom for the ship") end)
end

_fareDone = function(m)
    if not _active("deliver") and not _active("fit") and not _active("stranded") and not _active("transit") then return end
    local late = m.late
    if late then
        _finish("late")
    else
        ARC.log(string.format("[Passenger] The eldest Varga presses something into the captain's hand: %s credits. "
            .. "\"For the air.\"", _cr(M.TIP)), "#80FF80")
        _finish("saved", function()
            RT.addCredits(M.TIP, "Thin Air: the Vargas' thanks")
            RT.addReputation("Independent", M.REP, "Thin Air: the Vargas delivered alive")
        end)
    end
end

_fareLate = function(m)
    _passengerLine({'"Late. We are late. We paid for on time."'})
end

_fareFailed = function(m)
    local st = _st()
    if not st or RT.flag("thinair_arc_done") or st.air_out then return end
    if _active("deliver") or _active("fit") or _active("stranded") or _active("transit") then _finish("fare_lost") end
end

RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary then return end
    if not (_active("transit") or _active("stranded") or _active("fit") or _active("deliver")) then return end
    local st = _st()
    _finish((st and st.air_out) and "out_of_air" or "lost")
end)

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    local p = ARC.player()
    if st.broken and not st.fixed then _setSystems(p, 1) end
    _clearConsoles(p)
    st._shown = nil
    if st.towers then ARC.kill(_towerShips(st)); st.towers = nil end
    ARC.kill(st.part_pod); st.part_pod = nil
    if st.fare and st.fare_taken then JOBS.cancel(st.fare) end
    JOBS.removeCategory("THINAIR_FARE")
    st.inject = nil
    RT.clearObjective("thinair")
    RT.clearObjective("thinair_towers")
    RT.cancelTimer("thinair_towers_gone")
    RT.cancelTimer("thinair_air_out")
end

function M.resolve(st)
    local p = ARC.player()
    if st.broken and not st.fixed and not st.air_out then _setSystems(p, 1) end
    _clearConsoles(p)
    JOBS.removeCategory("THINAIR_FARE")
    RT.clearObjective("thinair")
    RT.clearObjective("thinair_towers")
    if st.towers then
        local bw = RT.find(_TOWERS_YARD)
        for _, s in ipairs(_towerShips(st)) do if RT.valid(bw) then s:orderFlyTowards(bw:getPosition()) end end
        RT.after(60, function() local cur = _st(); if cur and cur.towers then ARC.kill(_towerShips(cur)); cur.towers = nil end end,
            "thinair_towers_gone")
    end
    AFTERMATH.sync()
end

function M.on_cancel(st) _clearWorld(st) end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        -- One session's crisis: a new session starts over at the board (the fare is the session's own).
        ARC.route("thinair", {{"thinair_arc_done", "done"}}, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _offerFare(st) end,
    update = function(st) if st.fare_taken then MISSIONS.phase("thinair", "transit") end end,
}

M.phases.transit = {
    enter = function(st)
        _ensureFare(st, true)
        JOBS.removeCategory("THINAIR_FARE")
    end,
    update = function(st)
        local p = ARC.player()
        if not p or not st.route then return end
        if st.force_break then st.force_break = false; MISSIONS.phase("thinair", "stranded"); return end
        local docked = false
        pcall(function() docked = p:getDockedWith() and true or false end)
        if docked then return end
        local oe, de = RT.find(st.route.a), RT.find(st.route.b)
        if not (RT.valid(oe) and RT.valid(de)) then return end
        local ox, oy = oe:getPosition()
        local dx, dy = de:getPosition()
        local px, py = p:getPosition()
        local len2 = (dx - ox) ^ 2 + (dy - oy) ^ 2
        local t = len2 > 0 and (((px - ox) * (dx - ox) + (py - oy) * (dy - oy)) / len2) or 0
        local _, clear = _nearestPort(px, py)
        if t >= M.BREAK_AT and clear >= M.BREAK_CLEAR_U * U then MISSIONS.phase("thinair", "stranded") end
    end,
}

local function _tickAir(st, p, delta)
    if st.fixed or not st.air then return end
    local total, n = 0, 0
    for _, sys in ipairs(M.SYSTEMS) do
        local ok, pw = pcall(function() return p:getSystemPower(sys) end)
        if ok and pw then total, n = total + pw, n + 1 end
    end
    local avg = n > 0 and total / n or 1
    st.air = st.air - delta * (0.5 + 0.5 * math.min(1, avg))
    for _, mark in ipairs({300, 120, 60}) do
        if st.air <= mark and not st.logged[mark] then
            st.logged[mark] = true
            ARC.log("[Engineering] Life support: " .. _mmss(st.air) .. " left.", "#FF8040")
            if mark == 120 then _passengerLine(_CHAT_SCARED) end
        end
    end
    if st.air <= 0 then _outOfAir(st) end
end

local function _strandedTick(st, delta, now)
    local p = ARC.player()
    if not p then return end
    _tickAir(st, p, delta or 0)
    if st.air_out then return end
    _showAir(st, p)
    -- The towers: at the launch's halfway point to the yard, or TOWER_FALLBACK after the breakdown.
    if not st.towers and not st.fixed then
        local yard = st.yard and RT.find(st.yard)
        local go = now - (st.broke_at or now) >= M.TOWER_FALLBACK
        if RT.valid(yard) then
            for _, l in ipairs(RT.SHUTTLE.launches(p)) do
                if not RT.SHUTTLE.isAboard(l) and RT.dist(l, p) >= RT.dist(yard, p) * 0.5 then go = true end
            end
        end
        if go then _spawnTowers(st) end
    end
    _tickTowers(st, now)
end

M.phases.stranded = {
    enter = function(st)
        _ensureFare(st, true)
        _breakdown(st)
    end,
    update = function(st, delta, now) _strandedTick(st, delta, now or getScenarioTime()) end,
}

M.phases.fit = {
    enter = function(st)
        _ensureFare(st, true)
        if not st.broken then _breakdown(st, true) end
        st.part_aboard = true
        _fitButtons(ARC.player())
        RT.setObjective("Fit the regulator", true, "thinair")
    end,
    update = function(st, delta, now)
        now = now or getScenarioTime()
        _strandedTick(st, delta, now)
        if st.fit_end and now >= st.fit_end and not st.air_out then _fixed(st) end
    end,
    exit = function(st)
        local p = ARC.player()
        if RT.valid(p) then pcall(function() p:removeCustom("thinair_fit") end); pcall(function() p:removeCustom("thinair_fit2") end) end
    end,
}

M.phases.deliver = {
    enter = function(st)
        _ensureFare(st, true)
        if not st.fixed then
            if not st.broken then _breakdown(st, true) end
            _fixed(st)
        end
        RT.setObjective("Deliver the Vargas", true, "thinair")
    end,
    update = function(st, delta, now) _tickTowers(st, now or getScenarioTime()) end,
}

-- ── Trigger: Rezkov over, a couple of board jobs, and the ship has a launch ─

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

local function _available()
    local ok = (RT.flag("rezkov_arc_done") or RT.flag("rezkov_declined")) and true or false
    if not RT.campaign then return ok end
    local base = RT.flag("thinair_jobs_base")
    if ok and base == nil then
        RT.flag("thinair_jobs_base", _jobsDone())
    elseif not ok and base ~= nil then
        RT.clearFlag("thinair_jobs_base")
    end
    return ok
end

function M.hasLaunch()
    local p = ARC.player()
    return p ~= nil and RT.SHUTTLE.of(p) ~= nil
end

M.triggers = {
    not_flagged    = {"thinair_arc_done"},
    requires       = function() return _available() end,
    requires_label = "Rezkov arc finished or declined",
    custom = function()
        if not _available() or not M.hasLaunch() then return false end
        return _jobsDone() - (RT.flag("thinair_jobs_base") or _jobsDone()) >= M.BOARD_JOBS
    end,
    custom_label = function()
        local base = RT.flag("thinair_jobs_base")
        local n = base ~= nil and math.max(0, _jobsDone() - base) or 0
        return "The ship has a launch, and " .. M.BOARD_JOBS .. " board jobs done since Rezkov  (now: "
            .. (M.hasLaunch() and "a launch" or "no launch") .. ", " .. (n >= M.BOARD_JOBS and (M.BOARD_JOBS .. "+") or tostring(n)) .. ")"
    end,
}

M.phase_order = {"init", "hook", "transit", "stranded", "fit", "deliver"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"thinair_"}

M.flags = {
    thinair_jobs_base = "board jobs the primary ship had done when Rezkov was over (the hook waits for M.BOARD_JOBS more)",
    thinair_broken    = "the power bus failed (the Power Bus Regulator page in the ship's manual)",
    thinair_fixed     = "the regulator was fitted (the page's spare advice)",
    thinair_spare     = "the tug's regulator picked up after the fix: a spare aboard",
    thinair_rewarded  = "the tip or the ransom settled (once)",
    thinair_arc_done  = 'outcome: "saved" (on time) | "late" (half the fare) | "towed" (ransomed at the towers\' yard) | '
        .. '"out_of_air" (everyone aboard died) | "fare_lost" (the late fare ran out too) | "lost" (the ship lost otherwise)',
}
M.reads = {"rezkov_arc_done", "rezkov_declined"}
M.keep_flags = {"thinair_jobs_base", "thinair_broken", "thinair_fixed", "thinair_spare"}

-- The GM's state line inside a phase (the engine adds "Complete (...)" and the phase name: MISSIONS.stateLabel).
M.gm_detail = function(st, ph)
    local towers = st.towers and (st.moved_in and (st.towing and ", towed" or ", attacked")
        or string.format(", bluff %d%%", math.floor(st.sus or 0))) or ""
    if ph == "transit" and st.route then return "To " .. st.route.b .. " (breaks past " .. math.floor(M.BREAK_AT * 100) .. "%)" end
    if ph == "stranded" then
        return string.format("Air %s, %s%s", _mmss(st.air or 0), st.bought and "part bought" or ("part at " .. tostring(st.yard)), towers)
    end
    if ph == "fit" then
        return st.fit_end and ("Fitting " .. _mmss(st.fit_end - getScenarioTime())) or ("Part aboard, air " .. _mmss(st.air or 0)) .. towers
    end
    if ph == "deliver" and st.route then return "Deliver to " .. st.route.b .. towers end
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("thinair", function(name) return false end)
end

M.completed = {
    hook = function(st) _ensureFare(st, true) end,
    stranded = function(st) st.part_aboard = true end,
    fit = function(st) st.fixed = true end,
}

local _jump = ARC.jumper("thinair")

M.gm_states = {
    {key = "hook",     label = "→ Hook",     fn = _jump("hook")},
    {key = "transit",  label = "→ Transit",  fn = _jump("transit")},
    {key = "stranded", label = "→ Stranded", fn = _jump("stranded")},
    {key = "fit",      label = "→ Fit",      fn = _jump("fit")},
    {key = "deliver",  label = "→ Deliver",  fn = _jump("deliver")},
    {key = "done_saved",      label = "→ Done: Saved",   fn = _jump("done", function() RT.flag("thinair_arc_done", "saved") end)},
    {key = "done_late",       label = "→ Done: Late",    fn = _jump("done", function() RT.flag("thinair_arc_done", "late") end)},
    {key = "done_towed",      label = "→ Done: Towed",   fn = _jump("done", function() RT.flag("thinair_arc_done", "towed") end)},
    {key = "done_out_of_air", label = "→ Done: Air out", outcome = "out_of_air",
     fn = _jump("done", function() RT.flag("thinair_arc_done", "out_of_air") end)},
}

M.gm_actions = {
    ARC.travel("Origin", {"hook", "transit"}, function(st) return st.route and st.route.a end),
    ARC.travel("Destination", {"transit", "deliver"}, function(st) return st.route and st.route.b end),
    ARC.travel("Yard", {"stranded", "fit"}, function(st) return st.yard end),
    {label = "Satisfy done jobs", phases = {"inactive"}, fn = function(st)
        if not _available() then addGMMessage("Thin Air waits for Rezkov to be over: the job count starts then."); return end
        RT.flag("thinair_jobs_base", _jobsDone() - M.BOARD_JOBS)
    end},
    {label = "Break down now", phases = {"transit"}, fn = function(st) st.force_break = true end},
    {label = "Towers now", phases = {"stranded", "fit"}, fn = function(st) _spawnTowers(st) end},
    {label = "Suspicion 100", phases = {"stranded", "fit", "deliver"}, fn = function(st) if st.towers then _bump(st, 100) end end},
    {label = "Destroy the tug", phases = {"stranded", "fit", "deliver"}, fn = function(st)
        local tug = st.towers and st.towers.tug
        if RT.valid(tug) then _dropPart(st, tug); tug:destroy() end
    end},
    {label = "Part aboard", phases = {"stranded"}, fn = function(st) _partHome(st, false) end},
    {label = "Air: 1 minute", phases = {"stranded", "fit"}, fn = function(st) st.air = 60; st.logged[300], st.logged[120] = true, true end},
    {label = "Fit now", phases = {"fit"}, fn = function(st) _fixed(st) end},
}

if SCIDB and SCIDB.rule then
    SCIDB.rule("thinair_regulator", {want = function() return RT.flag("thinair_broken") end, add = function() _addRegPage() end})
end

if ACH and ACH.define then
    ACH.define{id = "thin_air", name = "Every Breath You Take", category = "story", hidden = true,
        desc = "Fetch a power bus regulator with the launch and get the Vargas to their port on time.",
        check = function(s) return RT.flag("thinair_arc_done") == "saved" end}
end

M.news = {
    {id = "aftermath_thinair_saved",
     when = function() return RT.flag("thinair_arc_done") == "saved" end,
     text = "A family called Varga has been telling anyone who'll listen about the freighter crew who kept them breathing on a dead ship."},
    {id = "aftermath_thinair_air",
     when = function() return RT.flag("thinair_arc_done") == "out_of_air" end,
     text = "A freighter was found dark in open space, everyone aboard dead, a family of passengers among them. The scrubbers had failed."},
    {id = "aftermath_thinair_towed",
     when = function() return RT.flag("thinair_arc_done") == "towed" end,
     text = "A recovery outfit at Blackwater has been bragging about a freighter it towed in off the empty lanes, and the ransom it got for her."},
}

MISSIONS.register(M)
