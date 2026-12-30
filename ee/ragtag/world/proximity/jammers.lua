-- ee/ragtag/world/proximity/jammers.lua
-- Part of the proximity plugin (world/proximity.lua, which loads it): the Concord's combat warp jammers.
-- Public: PROX.JAMMER, PROX.makeJammer, PROX.tickCombatJammers, PROX.clearCombatJammers (also used by arc fleets).
-- Split out of proximity.lua 2026-12-17 (architecture plan item 5).

PROX = PROX or {}
local U = 1000  -- world units per universe unit

-- ── Combat warp jammers ───────────────────────────────────────────────────────
-- Hostile Concord ships (patrols spawned hostile by low reputation, shakedowns gone hostile,
-- arc fleets) drop a warp jammer behind the player when within PROX.JAMMER.trigger_u. Like the
-- shakedown jammer it reaches range_u and brakes the ship: it rides
-- 0.25U behind the player, forcing impulse to 0 every tick, until the ship is stopped; then it
-- stays where it is. Each ship has one jammer at a time: it lasts `lifetime` seconds, and the
-- ship can drop the next `cooldown` seconds after the last. Every Concord jammer has `hull`
-- hull: five hits from a 6-damage beam destroy it.
-- Playtest, 2026-12-20: the patrols were easy, their jammers one-shot: hull 10 -> 30, reach 1U -> 2U.
PROX.JAMMER = {trigger_u = 5, cooldown = 120, lifetime = 120, range_u = 2, hull = 30, stop_speed = 25}

local function _behind(player, j)
    local px, py = player:getPosition()
    local h = math.rad(player:getHeading())
    j:setPosition(px - math.sin(h) * 0.25 * U, py + math.cos(h) * 0.25 * U)
    if j.components.physics then j.components.physics.velocity = {0, 0} end
end

-- A Concord warp jammer at (x, y), at rest, with the shared hull.
function PROX.makeJammer(x, y, range_u, desc)
    local j = WarpJammer():setPosition(x, y)
    if j.components.physics then j.components.physics.velocity = {0, 0} end
    j:setRange((range_u or PROX.JAMMER.range_u) * U)
    j:setFaction("Concord Hostile")
    j:setDescriptions("Concord WarpJammer", desc or
        "Active Concord warp suppression emitter. Armoured: it takes a sustained burst of beam fire to knock it out.")
    pcall(function() j:setHullMax(PROX.JAMMER.hull):setHull(PROX.JAMMER.hull) end)
    -- Knocked out by a player ship: the "Clear Signal" / "Jammer Junkyard" achievements. (One that
    -- expires or is removed by script has no instigator and does not count.)
    RT.onKill(j, function(_, instigator)
        if STATS and RT.playerShip(instigator) then STATS.inc("jammers_destroyed", 1) end
    end)
    return j
end

-- Per-tick driver (call every frame: the brake must run each tick). `holder` is a table owned
-- by the caller (one per group/fleet, start it as {}); `ships` is a list of ship entities.
-- The holder is a list of {ship, jammer, at, holding}, one per ship that has dropped a jammer.
-- trigger_u (optional): how close a ship must be to drop one (default PROX.JAMMER.trigger_u).
function PROX.tickCombatJammers(holder, ships, player, now, trigger_u)
    local cfg = PROX.JAMMER
    local trigger = (trigger_u or cfg.trigger_u) * U
    -- Expire jammers (including those of ships that have since died).
    for _, rec in ipairs(holder) do
        if rec.jammer and (now - rec.at >= cfg.lifetime or not RT.valid(rec.jammer)) then
            if RT.valid(rec.jammer) then rec.jammer:destroy() end
            rec.jammer = nil
        end
    end
    if not RT.valid(player) then return end
    -- Brake: a freshly dropped jammer rides behind the ship and holds impulse at 0 until stopped.
    for _, rec in ipairs(holder) do
        if rec.holding and RT.valid(rec.jammer) then
            pcall(function() player:commandImpulse(0) end)
            _behind(player, rec.jammer)
            local vx, vy = 0, 0
            pcall(function() vx, vy = player:getVelocity() end)
            if math.sqrt(vx * vx + vy * vy) < cfg.stop_speed then rec.holding = false end
        elseif rec.holding then
            rec.holding = false
        end
    end
    local px, py = player:getPosition()
    for _, s in ipairs(ships) do
        if RT.valid(s) then
            local rec
            for _, r in ipairs(holder) do
                if r.ship == s then rec = r; break end
            end
            if not rec or (not rec.jammer and now - rec.at >= cfg.cooldown) then
                local sx, sy = s:getPosition()
                local dx, dy = sx - px, sy - py
                if dx * dx + dy * dy < trigger ^ 2 then
                    local j = PROX.makeJammer(px, py)
                    _behind(player, j)
                    if not rec then rec = {ship = s}; holder[#holder + 1] = rec end
                    rec.jammer, rec.at, rec.holding = j, now, true
                    RT.sound("jammer_engage", {now = true})
                    RT.popup(player, "science", "Science sensors show " .. s:getCallSign() .. " dropped a warp "
                        .. "jammer on us: it's what is braking the engines. Two beam hits will take it out.")
                end
            end
        end
    end
end

function PROX.clearCombatJammers(holder)
    holder = holder or {}
    for i = #holder, 1, -1 do
        local rec = holder[i]
        if rec.jammer and RT.valid(rec.jammer) then rec.jammer:destroy() end
        holder[i] = nil
    end
end
