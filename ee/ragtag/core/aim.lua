-- ee/ragtag/core/aim.lua
-- RT.AIM: every attack order on a player ship (RT.orderAttack). Part of core, loaded by core.lua after
-- core/shuttle.lua, whose launches it spreads a fight over; it uses RT.SHUTTLE's public calls only.
-- (2026-12-29: split out of core/shuttle.lua, where it began; tools/check.py ATTACK_OWNER names this file.)
--
-- Enemies fight the launches too (playtest 2026-12-28). An enemy ordered onto a ship (the Pit's opponents, patrols,
-- pirates, job and arc fights) used to fight only that ship: a launch out beside it was never shot at. Every attack
-- order on a player ship goes through RT.orderAttack(attacker, ship, only): the target is picked among the ship, its
-- carrier and their launches out flying within AIM.REACH of the attacker, at random weighted by nearness
-- (1 / distance, at least 1U), and kept for AIM.HOLD seconds; then picked again. A launch that docks, or goes where
-- `only` says not (the Pit: outside the ring), is dropped at once. Calling it every frame is fine (it only orders on
-- a change). Any other target is a plain orderAttack. An attacker given other orders since (it fled, a toll) is
-- forgotten. tools/check.py refuses a bare :orderAttack( anywhere else. Test: tests/core/shuttle.lua ("aim").

RT.AIM = RT.AIM or {}
local AIM = RT.AIM
local S = RT.SHUTTLE

AIM.REACH = 6     -- U: a launch this close to the attacker is in the fight
AIM.HOLD  = 20    -- seconds on one target before picking again
AIM.EVERY = 0.5   -- seconds between the ticker's looks
AIM.held = AIM.held or {}   -- attacker -> {side = carrier, t = target, till = time, only = fn or nil}

local U_M = 1000   -- metres in a U

-- The carrier and its launches out flying that `only` allows (the carrier always, if it lives).
function AIM.side(ship, attacker, only)
    local c = RT.carrierOf(ship) or ship
    local out = {}
    if RT.valid(c) then out[#out + 1] = c end
    for _, l in ipairs(S.launches(c)) do
        if not S.isAboard(l) and (not only or only(l))
            and (l == ship or not RT.valid(attacker) or RT.dist(attacker, l) <= AIM.REACH * U_M) then
            out[#out + 1] = l
        end
    end
    if #out == 0 and RT.valid(ship) then out[1] = ship end
    return out, c
end

-- Which of them (roll 0..1, default math.random()): weighted by 1 / distance to the attacker.
function AIM.pickTarget(attacker, ship, only, roll)
    local cands = AIM.side(ship, attacker, only)
    if #cands <= 1 or not RT.valid(attacker) then return cands[1] end
    local w, total = {}, 0
    for i, t in ipairs(cands) do
        w[i] = 1 / math.max(RT.dist(attacker, t), U_M)
        total = total + w[i]
    end
    local r = (roll or math.random()) * total
    for i, t in ipairs(cands) do
        r = r - w[i]
        if r <= 0 then return t end
    end
    return cands[#cands]
end

local function _usable(rec, t)
    if not RT.valid(t) then return false end
    if RT.isCraft(t) then
        if S.isAboard(t) or RT.carrierOf(t) ~= rec.side then return false end
        if rec.only and not rec.only(t) then return false end
    end
    return true
end

-- What it is ordered to attack, or nil (on other orders: the engine keeps the last target after orderFlyTowards).
local function _attacking(s)
    local ok, o, t = pcall(function() return s:getOrder(), s:getOrderTarget() end)
    if ok and o == "Attack" then return t end
    return nil
end

local function _order(s, t)
    if _attacking(s) == t then return end
    pcall(function() s:orderAttack(t) end)
end

function RT.orderAttack(s, ship, only)
    if not (RT.valid(s) and RT.valid(ship)) then return end
    local c = RT.carrierOf(ship) or ship
    if not (S.hasLaunches(c) or RT.isCraft(ship)) then   -- not a ship with launches: as it was
        AIM.held[s] = nil
        return _order(s, ship)
    end
    local now = getScenarioTime()
    local rec = AIM.held[s]
    if rec then rec.only = only end   -- (this call's rule judges the held target)
    if not rec or rec.side ~= c or now >= rec.till or not _usable(rec, rec.t) then
        rec = {side = c, only = only}
        rec.t = AIM.pickTarget(s, ship, only)
        rec.till = now + AIM.HOLD
        AIM.held[s] = rec
    end
    _order(s, rec.t)
end

-- An attacker ordered on one of a carrier's side is the other's too: picked again when its time is up or its target
-- docked, and forgotten once it is on other orders (or gone). Ticked by RT.update.
function AIM.tick(now)
    if now - (AIM.last_tick or -1e9) < AIM.EVERY then return end
    AIM.last_tick = now
    for s, rec in pairs(AIM.held) do
        if not RT.valid(s) or (RT.valid(rec.t) and _attacking(s) ~= rec.t) then
            AIM.held[s] = nil
        elseif now >= rec.till or not _usable(rec, rec.t) then   -- (a launch destroyed under it: back to the rest)
            local side = RT.valid(rec.side) and rec.side or rec.t
            if RT.valid(side) then RT.orderAttack(s, side, rec.only) else AIM.held[s] = nil end
        end
    end
end
