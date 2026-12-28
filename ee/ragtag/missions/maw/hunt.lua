-- ee/ragtag/missions/maw/hunt.lua
-- HUNT: Hollow that hunt by electromagnetic energy. Built for the Maw finale (scenarios/sandbox/plan.md,
-- Arc 5, 2026-12-01) and tried out in the Maw Lab (scenario 66). Not loaded by core.
--
-- Listeners (Hollow ships given to HUNT.add) sit idle at their posts, or fly a patrol route, and listen. About once a second, each
-- one checks every loud thing: player ships and decoy probes. A thing of loudness L can be heard within
-- cfg.hear_u * L (in U), less if either end is inside a nebula (cfg.nebula_mult). The loudest one heard
-- (loudness over distance) gets an attack order, and the engine's AI does the chase (a probe has a 1-point
-- hull: one hit). A listener whose quarry leaves its earshot (the ring round the ship) breaks off where it
-- is and searches a loop (cfg.search_u) on the far side of itself from the quarry, never coming closer than
-- where it lost it; one whose quarry is gone (a decoy burned out) searches round where it last heard it.
-- Blind either way (it attacks nothing it has not heard): the crew can herd the Hollow, with the ship or a decoy.
--
-- A player ship's loudness is its energy draw (HUNT.energyRate, energy a minute, as Engineering's screen
-- counts it), over cfg.ref_per_min: what the engine charges every second for each system's power level
-- (0.08 x the system's power factor x its power level: the reactor's own negative factor, its output, is
-- left out), plus the shields while they are up, warp (by level, more with shields up) and the tow beam's
-- drain. Beam shots are left out (bursts). Throttle costs nothing on its own: the impulse power level does.
-- So the crew goes quiet by turning power down, at the cost of being slower and weaker. It is written into
-- the ship's dynamic_radar_signature (electrical), so other ships' Science raw scanners show it, and
-- Engineering, Helm, Science and Single Pilot get "EM output" and "Detected within" lines. Decoys: while HUNT.decoys is on, a probe
-- a player ship launches is heard within cfg.decoy_u (nebulae muffle it too) and burns out after cfg.decoy_secs.
--
--   HUNT.add(ship [, post_x, post_y [, route]])   a listener (post: where it is now unless given; route:
--                                       a list of {x, y} it patrols)
--   HUNT.armShip(p)                     decoy probes for this ship (the onProbeLaunch hook)
--   HUNT.tick(now)                      every frame or so
--   HUNT.reset()                        forget every listener and decoy (removes nothing)
--   HUNT.onHeard = fn(listener, quarry) a listener turns on something (once per hunt)
--   HUNT.lure(target)                   every listener hears `target` at once, wherever it is and whatever it
--                                       is doing, and converges on it: flies to it blind, never firing on it
--                                       (playtest 2026-12-03: with an attack order they could destroy the
--                                       Maw's Lullaby and the crew had no way to stop them). On the way it
--                                       still listens: a player ship or decoy it hears, it hunts as ever; when
--                                       it loses that, it heads for the target again. Until the target is gone
--                                       or HUNT.reset (the Maw's Lullaby unfolding: the crew caught between the
--                                       converging Hollow and the broadcast runs for her)

HUNT = HUNT or {}

local U = 1000

HUNT.cfg = HUNT.cfg or {
    hear_u      = 6,       -- U heard at loudness 1.0
    nebula_mult = 0.4,     -- hearing radius when either end is inside a nebula
    give_up     = 0,       -- seconds unheard before a hunter loses its quarry (0: the first listen it is
                           -- out of earshot) and searches where it lost it (_lostAt)
    chase_mult  = 1.0,     -- a hunter keeps hearing its quarry out to this times the hearing radius
    search_u    = 2,       -- a hunter that lost its quarry patrols a loop this far across, beyond where it lost it
    count_tow   = false,   -- whether the tow beam's energy drain counts in the ship's EM output
    decoy_u     = 10,      -- a decoy probe is heard within this (U), from launch: one that flies past a
                           -- listener in range turns it, and it follows the probe to where it stops
    decoy_secs  = 150,     -- a decoy's life (a stock probe lasts 600 s)
    every       = 1,       -- seconds between listens
    ref_per_min = 120,     -- energy a minute that counts as loudness 1.0 (heard within hear_u). The Light
                           -- Freighter draws 120 with every system at 100%, 210 with shields up, 36 with
                           -- everything at 30%; towing adds up to 180 (3/s at full throttle)
}
HUNT.cfg.ring       = HUNT.cfg.ring == nil and true or HUNT.cfg.ring   -- the dotted ring on the radars
HUNT.cfg.ring_dots  = HUNT.cfg.ring_dots or 32
HUNT.cfg.ring_px    = HUNT.cfg.ring_px or 5                -- each dot's size on screen
HUNT.cfg.ring_color = HUNT.cfg.ring_color or {255, 150, 40, 255}

HUNT.SYSTEMS = {"beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive", "frontshield", "rearshield"}
HUNT.POWER_RATE = 0.08     -- the engine's ShipSystem::power_factor_rate

HUNT.listeners = HUNT.listeners or {}   -- ship -> {post = {x, y}, state = "idle"|"hunting"|"returning", quarry, heard_at}
HUNT.decoys    = HUNT.decoys or false
HUNT.probes    = HUNT.probes or {}      -- probe -> true (decoys out)
HUNT._next     = 0
HUNT._shown    = HUNT._shown or {}
HUNT._within   = HUNT._within or {}     -- player ship -> detected-within radius (world units), as shown
HUNT._rings    = HUNT._rings or {}      -- player ship -> its ring's dots

local _INFO_POS = {"engineering", "helms", "science", "singlepilot"}

local function _valid(e) return e ~= nil and e:isValid() end
local function _dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

local function _dropRing(p)
    for _, d in ipairs(HUNT._rings[p] or {}) do if d:isValid() then d:destroy() end end
    HUNT._rings[p] = nil
end

function HUNT.reset()
    for p in pairs(HUNT._rings) do _dropRing(p) end
    HUNT.listeners, HUNT.probes, HUNT._shown, HUNT._within, HUNT._rings = {}, {}, {}, {}, {}
    HUNT.lure_target = nil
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

local function _factor(p, sys)
    local ok, v = pcall(function() return p:getSystemPowerFactor(sys) end)
    return ok and v or 0
end

-- The ship's energy draw, in energy a minute (Engineering's unit), and the parts it is made of.
function HUNT.energyRate(p)
    local parts = {systems = 0, shields = 0, warp = 0, tow = 0}
    pcall(function()
        for _, sys in ipairs(HUNT.SYSTEMS) do
            local f = _factor(p, sys)
            if f > 0 then parts.systems = parts.systems + HUNT.POWER_RATE * f * _power(p, sys) end
        end
        local sh = p.components.shields
        local up = sh and p:getShieldsActive()
        if up then parts.shields = sh.energy_use_per_second or 0 end
        local wd = p.components.warp_drive
        if wd and (wd.current or 0) > 0 then
            parts.warp = (wd.energy_warp_per_second or 0) * _power(p, "warp") * (wd.current ^ 1.3) * (up and 1.7 or 1)
        end
        if HUNT.cfg.count_tow and TOW and TOW.isTowing and TOW.isTowing(p) then parts.tow = TOW.drain(p) end
    end)
    local total = 0
    for k, v in pairs(parts) do parts[k] = v * 60; total = total + parts[k] end
    return total, parts
end

-- Loudness: the draw over cfg.ref_per_min (1.0 is heard within hear_u).
function HUNT.loudness(p)
    if HUNT.override and HUNT.override[p] then return HUNT.override[p] end
    return HUNT.energyRate(p) / math.max(HUNT.cfg.ref_per_min, 0.1)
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
-- A player ship the Hollow can hear. A launch (the Finch, the Linnet) is one like any other while it flies, with its
-- own draw, ring and EM lines (the user, 2026-12-23: the launch under the same rules as the ship); in its clamp it is
-- part of its carrier, not a second, hidden thing to hear on the carrier's bow.
local function _loudShip(p)
    if not _valid(p) then return false end
    local S = RT.SHUTTLE
    return not (S and S.isAboard and RT.isCraft and RT.isCraft(p) and S.isAboard(p))
end
HUNT.loudShip = _loudShip   -- (for tests)

local function _sources()
    local out = {}
    for _, p in ipairs(RT.players or {}) do if _loudShip(p) then out[#out + 1] = p end end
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

-- A loop of four points round (x, y), search_u out.
local function _loopAround(x, y)
    local r = HUNT.cfg.search_u * U
    return {{x + r, y}, {x, y + r}, {x - r, y}, {x, y - r}}
end

-- Out of earshot: where its search loop goes. Centred search_u beyond the hunter, straight away from the
-- quarry, so the whole loop (the disc it draws) is at least as far from the quarry as the hunter was when it
-- lost it: a crew that slips out of the ring, by flying off or by powering down where it sits, is not
-- found again by the search (playtest 2026-12-02: the loop used to be round the ship's last heard position,
-- so a crew gone quiet in place had the hunter fly straight back into earshot).
local function _lostAt(ship, q)
    local x, y = ship:getPosition()
    local qx, qy = q:getPosition()
    local dx, dy = x - qx, y - qy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return {x, y} end
    local r = HUNT.cfg.search_u * U
    return {x + dx / d * r, y + dy / d * r}
end

-- Converging on the lure's target: blind, so it never fires on it.
local function _converge(ship, rec, target)
    local x, y = target:getPosition()
    rec.state, rec.quarry, rec.last = "lured", target, {x, y}   -- (if the target goes, it searches where it was)
    pcall(function() ship:orderFlyTowardsBlind(x, y) end)
end

-- Lost its quarry: it makes rec.last its new beat and patrols a loop round it, so the crew can herd the
-- Hollow (with the ship or a decoy) away from where they want to go. While a lure is on, it heads back to
-- the lure's target instead.
local function _goHome(ship, rec)
    if _valid(HUNT.lure_target) then return _converge(ship, rec, HUNT.lure_target) end
    rec.quarry = nil
    if rec.last then
        rec.post = {rec.last[1], rec.last[2]}
        rec.route = _loopAround(rec.last[1], rec.last[2])
        rec.last = nil
    end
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
        elseif rec.state == "lured" then
            if not _valid(rec.quarry) then
                HUNT.lure_target = nil
                _goHome(ship, rec)
            else
                -- On the way in it still hears the crew and the decoys, and hunts them as ever.
                local q = _hear(ship, sources)
                if q then
                    rec.state, rec.quarry, rec.heard_at = "hunting", q, now
                    rec.last = {q:getPosition()}
                    pcall(function() RT.orderAttack(ship, q) end)
                    if HUNT.onHeard then pcall(HUNT.onHeard, ship, q) end
                end
            end
        elseif rec.state == "hunting" then
            local q = rec.quarry
            if not _valid(q) then
                _goHome(ship, rec)
            else
                if _dist(ship, q) <= HUNT.heardWithin(ship, q) * HUNT.cfg.chase_mult then
                    rec.heard_at = now
                    rec.last = {q:getPosition()}   -- (where a decoy that burns out was last heard)
                end
                if now - (rec.heard_at or now) > HUNT.cfg.give_up then
                    rec.last = _lostAt(ship, q)
                    _goHome(ship, rec)
                end
            end
        else
            local q = _hear(ship, sources)
            if q then
                rec.state, rec.quarry, rec.heard_at = "hunting", q, now
                rec.last = {q:getPosition()}
                pcall(function() RT.orderAttack(ship, q) end)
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

function HUNT.lure(target)
    if not _valid(target) then return 0 end
    HUNT.lure_target = target
    local n = 0
    for ship, rec in pairs(HUNT.listeners) do
        if _valid(ship) and ship:getFaction() == "Hollow" then
            _converge(ship, rec, target)
            if HUNT.onHeard then pcall(HUNT.onHeard, ship, target) end
            n = n + 1
        end
    end
    return n
end

-- The EM readout and the ring on or off (off once the Lullaby has done its work: nothing is listening).
HUNT.shown = HUNT.shown ~= false
function HUNT.setShown(on)
    on = on and true or false
    if on == HUNT.shown then return end
    HUNT.shown = on
    if on then return end
    for p in pairs(HUNT._rings) do _dropRing(p) end
    for p in pairs(HUNT._shown) do
        if _valid(p) then
            for _, pos in ipairs(_INFO_POS) do
                pcall(function() p:removeCustom("hunt_em_" .. pos); p:removeCustom("hunt_r_" .. pos) end)
            end
        end
    end
    HUNT._shown, HUNT._within = {}, {}
end

-- Each player ship's loudness: into its EM signature, and on its screens.
local function _show()
    if not HUNT.shown then return end
    for _, p in ipairs(RT.players or {}) do
        if _valid(p) and not _loudShip(p) then
            -- A launch back in its clamp: no ring and no EM lines of its own until it launches again.
            if HUNT._shown[p] then
                for _, pos in ipairs(_INFO_POS) do
                    pcall(function() p:removeCustom("hunt_em_" .. pos); p:removeCustom("hunt_r_" .. pos) end)
                end
            end
            HUNT._shown[p], HUNT._within[p] = nil, nil
        elseif _valid(p) then
            local L = HUNT.loudness(p)
            pcall(function() p.components.dynamic_radar_signature = {gravity = 0, electrical = L, biological = 0} end)
            -- Two lines (one is too long for Science's column): the output, and how far it carries here
            -- (a nebula round the ship shrinks it).
            -- Energy a minute, as Engineering counts it (an override, in tests, is shown as a share).
            local em
            if HUNT.override and HUNT.override[p] then
                em = string.format("EM output: %d%%", math.floor(L * 100 + 0.5))
            else
                em = string.format("EM output: %.1f/min", HUNT.energyRate(p))
            end
            local within = HUNT.cfg.hear_u * L * (_inNebula(p) and HUNT.cfg.nebula_mult or 1)
            HUNT._within[p] = within * U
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

-- The detection radius as a dotted ring round each player ship, on every radar that reaches it (Helm and
-- Weapons see it only while it is inside their short range; Science and Relay further out). The dots are
-- bare radar traces: no hull, no scan state, so nobody can select them. Moved every frame.
local function _dot()
    local e = createEntity()
    local c = HUNT.cfg.ring_color
    e.components = {
        transform = {},
        never_radar_blocked = {},
        radar_trace = {icon = "radar/blip.png", radius = 10, min_size = HUNT.cfg.ring_px,
            max_size = HUNT.cfg.ring_px, color = c},   -- not blend_add: the engine ignores color with it
    }
    return e
end

function HUNT.drawRings()
    for p in pairs(HUNT._rings) do
        if not _valid(p) or not HUNT.cfg.ring or not HUNT.shown or not _loudShip(p) then _dropRing(p) end
    end
    if not HUNT.cfg.ring or not HUNT.shown then return end
    for _, p in ipairs(RT.players or {}) do
        local r = HUNT._within[p]
        if _loudShip(p) and r then
            local dots = HUNT._rings[p]
            local n = HUNT.cfg.ring_dots
            if not dots or #dots ~= n then
                _dropRing(p)
                dots = {}
                for i = 1, n do dots[i] = _dot() end
                HUNT._rings[p] = dots
            end
            local x, y = p:getPosition()
            for i, d in ipairs(dots) do
                if not d:isValid() then d = _dot(); dots[i] = d end
                local a = (i - 1) / n * 2 * math.pi
                d:setPosition(x + math.cos(a) * r, y + math.sin(a) * r)
            end
        end
    end
end

-- The ring's dots, for tests.
function HUNT.ringOf(p) return HUNT._rings[p] end

function HUNT.tick(now)
    HUNT.drawRings()
    if now < HUNT._next then return end
    HUNT._next = now + HUNT.cfg.every
    _listen(now)
    _show()
end
