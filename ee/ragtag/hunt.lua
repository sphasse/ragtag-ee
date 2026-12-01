-- ee/ragtag/hunt.lua
-- HUNT: Hollow that hunt by electromagnetic energy. Built for the Maw finale (scenarios/sandbox/plan.md,
-- Arc 5, 2026-12-01) and tried out in the Maw Lab (scenario 66). Not loaded by core.
--
-- Listeners (Hollow ships given to HUNT.add) sit idle at their posts, or fly a patrol route, and listen. About once a second, each
-- one checks every loud thing: player ships and decoy probes. A thing of loudness L can be heard within
-- cfg.hear_u * L (in U), less if either end is inside a nebula (cfg.nebula_mult). The loudest one heard
-- (loudness over distance) gets an attack order, and the engine's AI does the chase (a probe has a 1-point
-- hull: one hit). A listener that has not heard its quarry for cfg.give_up seconds, or whose quarry is
-- gone, flies back to its post (blind: it attacks nothing on the way) and idles there, or rejoins its
-- patrol at the nearest point. A decoy that leads a patroller off pulls it out of its loop for a while.
--
-- A player ship's loudness is worked out from what it is running (HUNT.loudness): a floor, plus impulse
-- (power x throttle), warp (power x level), beams (power), shields (up, power) and the tow beam. It is
-- written into the ship's dynamic_radar_signature (electrical), so other ships' Science raw scanners show
-- it, and Engineering, Helm and Science get an "EM output" line. Decoys: while HUNT.decoys is on, a probe
-- a player ship launches is heard within cfg.decoy_u (nebulae muffle it too) and burns out after cfg.decoy_secs.
--
--   HUNT.add(ship [, post_x, post_y [, route]])   a listener (post: where it is now unless given; route:
--                                       a list of {x, y} it patrols)
--   HUNT.armShip(p)                     decoy probes for this ship (the onProbeLaunch hook)
--   HUNT.tick(now)                      every frame or so
--   HUNT.reset()                        forget every listener and decoy (removes nothing)
--   HUNT.onHeard = fn(listener, quarry) a listener turns on something (once per hunt)

HUNT = HUNT or {}

local U = 1000

HUNT.cfg = HUNT.cfg or {
    hear_u      = 6,       -- U heard at loudness 1.0
    nebula_mult = 0.4,     -- hearing radius when either end is inside a nebula
    give_up     = 20,      -- seconds unheard before a hunter goes back to its post
    chase_mult  = 1.5,     -- a hunter keeps hearing its quarry out to this times the hearing radius
    decoy_u     = 10,      -- a decoy probe is heard within this (U), from launch: one that flies past a
                           -- listener in range turns it, and it follows the probe to where it stops
    decoy_secs  = 150,     -- a decoy's life (a stock probe lasts 600 s)
    every       = 1,       -- seconds between listens
    floor       = 0.15,    -- a ship's loudness with everything off
    w_impulse   = 0.6,     -- x impulse power x |throttle|
    w_warp      = 0.8,     -- x warp power x warp level
    w_beams     = 0.25,    -- x beam power
    w_shields   = 0.35,    -- x shield power, while the shields are up
    w_tow       = 0.4,     -- while towing
}
HUNT.WEIGHTS = {"w_impulse", "w_warp", "w_beams", "w_shields", "w_tow"}

HUNT.listeners = HUNT.listeners or {}   -- ship -> {post = {x, y}, state = "idle"|"hunting"|"returning", quarry, heard_at}
HUNT.decoys    = HUNT.decoys or false
HUNT.probes    = HUNT.probes or {}      -- probe -> true (decoys out)
HUNT._next     = 0
HUNT._shown    = HUNT._shown or {}

local _INFO_POS = {"engineering", "helms", "science", "singlepilot"}

local function _valid(e) return e ~= nil and e:isValid() end
local function _dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

function HUNT.reset()
    HUNT.listeners, HUNT.probes, HUNT._shown = {}, {}, {}
end

-- A listener. Without a route it idles at its post (px, py: where it is now unless given). With a route (a
-- list of {x, y}), it patrols it, round and round, blind (attacking nothing it has not heard), and goes
-- back to the nearest point of it when it gives up a hunt.
function HUNT.add(ship, px, py, route)
    if not _valid(ship) then return end
    if not px then px, py = ship:getPosition() end
    local rec = {post = {px, py}, state = "idle", route = route, leg = 1}
    HUNT.listeners[ship] = rec
    if route and #route > 0 then
        rec.state = "patrolling"
        pcall(function() ship:orderFlyTowardsBlind(route[1][1], route[1][2]) end)
    else
        pcall(function() ship:orderIdle() end)
    end
end

local function _nearestLeg(ship, route)
    local x, y = ship:getPosition()
    local best, best_d = 1, nil
    for i, pt in ipairs(route) do
        local d = (pt[1] - x) ^ 2 + (pt[2] - y) ^ 2
        if not best_d or d < best_d then best, best_d = i, d end
    end
    return best
end

-- ── Loudness ─────────────────────────────────────────────────────────────────
local function _power(p, sys)
    local ok, v = pcall(function() return p:getSystemPower(sys) end)
    return ok and v or 1
end

-- What a player ship is putting out, 0.15 (everything off) to about 3 (warp, shields, beams, towing).
function HUNT.loudness(p)
    if HUNT.override and HUNT.override[p] then return HUNT.override[p] end
    local c, L = HUNT.cfg, HUNT.cfg.floor
    local ok = pcall(function()
        local ie = p.components.impulse_engine
        if ie then L = L + c.w_impulse * _power(p, "impulse") * math.abs(ie.actual or 0) end
        local wd = p.components.warp_drive
        if wd then L = L + c.w_warp * _power(p, "warp") * (wd.current or 0) end
        if p.components.beam_weapons then L = L + c.w_beams * _power(p, "beamweapons") end
        if p.components.shields and p:getShieldsActive() then L = L + c.w_shields * _power(p, "frontshield") end
        if TOW and TOW._lines and TOW._lines[p] then L = L + c.w_tow end
    end)
    return L
end

-- A decoy's loudness: whatever makes it heard within decoy_u at the current hearing radius.
function HUNT.decoyLoudness() return HUNT.cfg.decoy_u / math.max(HUNT.cfg.hear_u, 0.1) end

local function _loudnessOf(e)
    if HUNT.probes[e] then return HUNT.decoyLoudness() end
    return HUNT.loudness(e)
end

-- Inside a nebula: any radar-blocking thing whose block reaches this point.
local function _inNebula(e)
    local x, y = e:getPosition()
    for _, o in ipairs(getObjectsInRadius(x, y, 6 * U)) do
        local rb = o.components.radar_block
        if rb then
            local ox, oy = o:getPosition()
            if (ox - x) ^ 2 + (oy - y) ^ 2 < (rb.range or 5000) ^ 2 then return true end
        end
    end
    return false
end

-- How far a listener can hear `e` (world units).
function HUNT.heardWithin(listener, e)
    local r = HUNT.cfg.hear_u * U * _loudnessOf(e)
    if _inNebula(e) or _inNebula(listener) then r = r * HUNT.cfg.nebula_mult end
    return r
end

-- ── Decoys ───────────────────────────────────────────────────────────────────
function HUNT.armShip(p)
    if not _valid(p) or HUNT._armed_ship == p then return end
    HUNT._armed_ship = p
    pcall(function()
        p:onProbeLaunch(function(ship, probe)
            if not HUNT.decoys or not _valid(probe) then return end
            HUNT.probes[probe] = true
            -- The component directly, not probe:setLifetime(): the stock helper's field name differs
            -- between EE builds (lifetime vs maximum).
            pcall(function() probe.components.lifetime.lifetime = HUNT.cfg.decoy_secs end)
            pcall(function()
                probe.components.radar_signature = {gravity = 0, electrical = HUNT.decoyLoudness(), biological = 0}
            end)
        end)
    end)
end

-- ── Listening ────────────────────────────────────────────────────────────────
local function _sources()
    local out = {}
    for _, p in ipairs(RT.players or {}) do if _valid(p) then out[#out + 1] = p end end
    for probe in pairs(HUNT.probes) do
        if _valid(probe) then out[#out + 1] = probe else HUNT.probes[probe] = nil end
    end
    return out
end

-- The loudest thing this listener hears, by loudness over distance.
local function _hear(ship, sources)
    local best, best_score
    for _, e in ipairs(sources) do
        local d = _dist(ship, e)
        local r = HUNT.heardWithin(ship, e)
        if d <= r then
            local score = r / math.max(d, 1)
            if not best_score or score > best_score then best, best_score = e, score end
        end
    end
    return best
end

local function _goHome(ship, rec)
    rec.quarry = nil
    if rec.route and #rec.route > 0 then
        rec.state, rec.leg = "patrolling", _nearestLeg(ship, rec.route)
        local pt = rec.route[rec.leg]
        pcall(function() ship:orderFlyTowardsBlind(pt[1], pt[2]) end)
    else
        rec.state = "returning"
        pcall(function() ship:orderFlyTowardsBlind(rec.post[1], rec.post[2]) end)
    end
end

-- On patrol: the next point once this one is reached.
local function _patrol(ship, rec)
    local pt = rec.route[rec.leg]
    local x, y = ship:getPosition()
    if (x - pt[1]) ^ 2 + (y - pt[2]) ^ 2 < (0.8 * U) ^ 2 then
        rec.leg = rec.leg % #rec.route + 1
        pt = rec.route[rec.leg]
        pcall(function() ship:orderFlyTowardsBlind(pt[1], pt[2]) end)
    end
end

local function _listen(now)
    local sources = _sources()
    for ship, rec in pairs(HUNT.listeners) do
        if not _valid(ship) or ship:getFaction() ~= "Hollow" then
            HUNT.listeners[ship] = nil     -- destroyed, or asleep (the cure)
        elseif rec.state == "hunting" then
            local q = rec.quarry
            if not _valid(q) then
                _goHome(ship, rec)
            else
                if _dist(ship, q) <= HUNT.heardWithin(ship, q) * HUNT.cfg.chase_mult then rec.heard_at = now end
                if now - (rec.heard_at or now) > HUNT.cfg.give_up then _goHome(ship, rec) end
            end
        else
            local q = _hear(ship, sources)
            if q then
                rec.state, rec.quarry, rec.heard_at = "hunting", q, now
                pcall(function() ship:orderAttack(q) end)
                if HUNT.onHeard then pcall(HUNT.onHeard, ship, q) end
            elseif rec.state == "patrolling" then
                _patrol(ship, rec)
            elseif rec.state == "returning" then
                local x, y = ship:getPosition()
                if (x - rec.post[1]) ^ 2 + (y - rec.post[2]) ^ 2 < (1 * U) ^ 2 then
                    rec.state = "idle"
                    pcall(function() ship:orderIdle() end)
                end
            end
        end
    end
end

-- Each player ship's loudness: into its EM signature, and on its screens.
local function _show()
    for _, p in ipairs(RT.players or {}) do
        if _valid(p) then
            local L = HUNT.loudness(p)
            pcall(function() p.components.dynamic_radar_signature = {gravity = 0, electrical = L, biological = 0} end)
            -- Two lines (one is too long for Science's column): the output, and how far it carries here
            -- (a nebula round the ship shrinks it).
            local em = string.format("EM output: %d%%", math.floor(L * 100 + 0.5))
            local within = HUNT.cfg.hear_u * L * (_inNebula(p) and HUNT.cfg.nebula_mult or 1)
            local heard = string.format("Detected within: %.1fU", within)
            if HUNT._shown[p] ~= em .. heard then
                HUNT._shown[p] = em .. heard
                for _, pos in ipairs(_INFO_POS) do
                    pcall(function()
                        p:addCustomInfo(pos, "hunt_em_" .. pos, em, 3)
                        p:addCustomInfo(pos, "hunt_r_" .. pos, heard, 4)
                    end)
                end
            end
        end
    end
end

function HUNT.hunting()
    local n = 0
    for _, rec in pairs(HUNT.listeners) do if rec.state == "hunting" then n = n + 1 end end
    return n
end

function HUNT.tick(now)
    if now < HUNT._next then return end
    HUNT._next = now + HUNT.cfg.every
    _listen(now)
    _show()
end
