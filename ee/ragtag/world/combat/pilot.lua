-- ee/ragtag/world/combat/pilot.lua
-- PILOT: a ship flown from Lua instead of the engine's AI, to fight more like a crew. PILOT.take removes the
-- ship's ai_controller; from then on PILOT.tick decides, every `think` seconds (the skill's reaction time):
--   range    hold a distance: with the longer beams (and a skill that kites), just outside the target's reach and
--            inside its own, backing off on reverse impulse when the target closes; otherwise 0.7 of its own reach
--   aim      turn so the target sits in its beams' arc (aim error by skill); the beams fire by themselves at
--            weapons_target (the engine's beam system), so there is nothing to "pull the trigger" on
--   arcs     (ace) strafe out of the target's beam arcs when they are on it
--   dodge    an incoming missile is dodged (sideways, combat thrusters) with the skill's chance
--   missiles load every tube (Homing first) and fire a loaded one that faces the target, by the skill's discipline:
--            a Rookie only close in, hesitating, with long gaps; a Veteran when in range; an Ace saves them for shots
--            that are hard to dodge (close, or the target turning hard or on its combat thrusters), and fires a
--            missile it has held too long anyway (PILOT.wantsToFire)
--   rocks    strafe away from an asteroid close by, and stop backing or driving into one
-- The engine flies the ship (physics, turning rate, speeds); the pilot only sets controls: the ones
-- tests/core/pilot.lua shows work once the AI is gone. A piloted ship stays piloted until it is destroyed.
-- Loaded by the arena scenario (the duel, the sim's stand-in); ticked from its update(). Test: tests/core/pilot.lua.

PILOT = PILOT or {}

-- Missiles: fire_range (it fires no further), fire_chance (each think it could fire), fire_gap (seconds between
-- shots), picky (an Ace: only good shots, or one held for PILOT.HOLD_MAX).
-- First fights (2026-11-30, one crew of one): Rookie rated 2, Veteran 3, Ace 4; the Rookie fired 60 missiles in
-- 8 minutes before fire_gap and fire_chance.
PILOT.SKILLS = {
    {id = "rookie",  label = "Rookie",  think = 0.6,  aim = 10, kite = false, arcs = false, dodge = 0.25, boost = false,
     fire_range = 2500, fire_chance = 0.3, fire_gap = 20, picky = false},
    {id = "veteran", label = "Veteran", think = 0.3,  aim = 5,  kite = true,  arcs = false, dodge = 0.55, boost = true,
     fire_range = 4000, fire_chance = 1, fire_gap = 10, picky = false},
    {id = "ace",     label = "Ace",     think = 0.12, aim = 2,  kite = true,  arcs = true,  dodge = 0.85, boost = true,
     fire_range = 4500, fire_chance = 1, fire_gap = 6, picky = true},
}
PILOT.GOOD_SHOT_U = 2000  -- an Ace fires at once inside this ...
PILOT.TURNING = 12        -- ... or at a target turning faster than this (degrees a second) ...
PILOT.HOLD_MAX = 25       -- ... and a missile held this long goes anyway
PILOT.SAFE = 150          -- kiting: how far outside the target's reach to sit
PILOT.BRAWL = 0.7         -- not kiting: this share of its own reach
PILOT.NO_BEAMS = 3000     -- a ship with no beams stands off at this (missiles)
PILOT.DEADBAND = 80       -- range error that needs no throttle
PILOT.THROTTLE_U = 600    -- range error for full throttle
PILOT.FIRE_RANGE = 4500   -- missiles
PILOT.FIRE_CONE = 40      -- degrees off a tube's direction it will fire at
PILOT.MISSILE_LOOK = 2500
PILOT.DODGE_AT = 1300     -- a missile this close is dodged (when the roll says so)
PILOT.DODGE_SECS = 1.2
PILOT.ROCK_LOOK = 1200
PILOT.ROCK_NEAR = 650     -- an asteroid this close is steered around
PILOT.AIM_SECS = 3        -- the aim error is re-rolled this often
PILOT.LOAD_ORDER = {"Homing", "HVLI", "EMP", "Nuke"}

PILOT.ships = PILOT.ships or {}   -- ship -> its record

function PILOT.skill(id)
    if type(id) == "table" then return id end
    for _, s in ipairs(PILOT.SKILLS) do if s.id == id then return s end end
    return PILOT.SKILLS[2]
end

local function _angDiff(a, b) return (a - b + 180) % 360 - 180 end   -- signed, -180..180
local function _clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end
local function _valid(e) return e ~= nil and RT.valid(e) end

-- A ship's beams: {list = {{dir, arc, range}}, reach, dir} (dir: the damage-weighted direction they point).
function PILOT.beams(s)
    local out, reach, vx, vy = {}, 0, 0, 0
    for i = 0, 15 do
        local ok, r = pcall(function() return s:getBeamWeaponRange(i) end)
        if ok and r and r > 0 then
            local dir, arc = s:getBeamWeaponDirection(i), s:getBeamWeaponArc(i)
            local cyc = s:getBeamWeaponCycleTime(i)
            local w = (s:getBeamWeaponDamage(i) or 1) / ((cyc and cyc > 0) and cyc or 1)
            out[#out + 1] = {dir = dir, arc = arc, range = r}
            reach = math.max(reach, r)
            vx, vy = vx + math.cos(math.rad(dir)) * w, vy + math.sin(math.rad(dir)) * w
        end
    end
    local dir = (vx ~= 0 or vy ~= 0) and math.deg(math.atan(vy, vx)) or 0
    return {list = out, reach = reach, dir = dir}
end

-- Whether `from` (beams b) can fire on `to` now: inside a beam's range and arc.
local function _canHit(from, b, to)
    local fx, fy = from:getPosition()
    local tx, ty = to:getPosition()
    local d = math.sqrt((tx - fx) ^ 2 + (ty - fy) ^ 2)
    local bearing = math.deg(math.atan(ty - fy, tx - fx))
    local rot = from:getRotation()
    for _, bm in ipairs(b.list) do
        if d <= bm.range and math.abs(_angDiff(bearing, rot + bm.dir)) <= bm.arc / 2 then return true end
    end
    return false
end

local function _set(s, comp, field, v)
    pcall(function() s.components[comp][field] = v end)
end

local function _setTarget(s, t)
    pcall(function()
        if s.components.weapons_target then s.components.weapons_target.entity = t
        elseif t then s.components.weapons_target = {entity = t} end
    end)
end

local function _controls(s, rotation, impulse, strafe, boost)
    if rotation then _set(s, "maneuvering_thrusters", "target", rotation % 360) end
    _set(s, "impulse_engine", "request", impulse or 0)
    _set(s, "combat_maneuvering_thrusters", "strafe_request", strafe or 0)
    _set(s, "combat_maneuvering_thrusters", "boost_request", boost or 0)
end

-- Take a ship over. opts: skill (id or table), foes (function returning the entities it fights: it attacks
-- the nearest), avoid_rocks (default true). The ship holds still until PILOT.engage. Returns its record.
function PILOT.take(ship, opts)
    if not _valid(ship) then return nil end
    opts = opts or {}
    pcall(function() ship.components.ai_controller = nil end)
    local rec = {ship = ship, skill = PILOT.skill(opts.skill), foes = opts.foes or function() return {} end,
                 avoid_rocks = opts.avoid_rocks ~= false, active = false, next_think = 0,
                 aim_off = 0, aim_until = 0, dodge_until = 0, dodge_dir = 0, missiles = {},
                 beams = PILOT.beams(ship), beams_at = 0, foe_beams = {},
                 dodges = 0, missiles_seen = 0, fired = 0, rock_turns = 0,
                 last_fire = -1e9, loaded_since = nil, t_rot = nil, t_rot_at = nil, t_turn = 0}
    PILOT.ships[ship] = rec
    _controls(ship, nil, 0, 0, 0)
    return rec
end

function PILOT.engage(ship)
    local rec = PILOT.ships[ship]
    if rec then rec.active = true; rec.next_think = 0 end
    return rec ~= nil
end

-- Stop where it is: no thrust, no target (the arena's freeze).
function PILOT.hold(ship)
    local rec = PILOT.ships[ship]
    if not rec then return false end
    rec.active = false
    if _valid(ship) then
        _controls(ship, ship:getRotation(), 0, 0, 0)
        _setTarget(ship, nil)
    end
    return true
end

function PILOT.isPiloted(ship) return PILOT.ships[ship] ~= nil end

-- ── Thinking ─────────────────────────────────────────────────────────────────
local function _nearest(rec, x, y)
    local best, bd
    for _, f in ipairs(rec.foes() or {}) do
        if _valid(f) and f ~= rec.ship then
            local fx, fy = f:getPosition()
            local d = (fx - x) ^ 2 + (fy - y) ^ 2
            if not bd or d < bd then best, bd = f, d end
        end
    end
    return best
end

local function _foeBeams(rec, t, now)
    local c = rec.foe_beams[t]
    if not c or now - c.at > 5 then
        c = PILOT.beams(t)
        c.at = now
        rec.foe_beams[t] = c
    end
    return c
end

-- The range to hold against target beams `en`.
function PILOT.desiredRange(rec, en)
    local my = rec.beams.reach
    if my <= 0 then return PILOT.NO_BEAMS end
    if rec.skill.kite and en.reach > 0 and my > en.reach + PILOT.SAFE * 0.5 then
        return math.min(my * 0.92, en.reach + PILOT.SAFE)
    end
    if rec.skill.kite and en.reach <= 0 then return my * 0.9 end   -- an unarmed or missile-only target
    return my * PILOT.BRAWL
end

-- Missiles coming at it: the first time each is seen, roll whether this pilot will dodge it; dodge the
-- nearest one it means to. Returns a strafe direction (-1/1) or nil.
local function _dodge(rec, s, x, y, now, foeset)
    if now < rec.dodge_until then return rec.dodge_dir end
    local best, bd
    for _, o in ipairs(getObjectsInRadius(x, y, PILOT.MISSILE_LOOK)) do
        local ok, owner = pcall(function() return o.components.missile_flight and o.components.explode_on_touch.owner end)
        if ok and owner and owner ~= s and foeset[owner] then
            local m = rec.missiles[o]
            if m == nil then
                m = math.random() < rec.skill.dodge
                rec.missiles[o] = m
                rec.missiles_seen = rec.missiles_seen + 1
            end
            local ox, oy = o:getPosition()
            local d = math.sqrt((ox - x) ^ 2 + (oy - y) ^ 2)
            if m and d < PILOT.DODGE_AT and (not bd or d < bd) then best, bd = o, d end
        end
    end
    if not best then return nil end
    -- Sideways to the missile's approach: whichever side of the ship is further from its line.
    local ox, oy = best:getPosition()
    local ax, ay = x - ox, y - oy
    local rr = math.rad(s:getRotation() + 90)
    local rx, ry = math.cos(rr), math.sin(rr)
    local cross = ax * ry - ay * rx
    rec.dodge_dir = (cross >= 0) and 1 or -1
    rec.dodge_until = now + PILOT.DODGE_SECS
    rec.dodges = rec.dodges + 1
    rec.missiles[best] = false   -- once
    return rec.dodge_dir
end

-- An asteroid close by: {strafe, block_forward, block_back}, or nil.
local function _rocks(rec, s, x, y)
    if not rec.avoid_rocks then return nil end
    local rot = math.rad(s:getRotation())
    local fx, fy = math.cos(rot), math.sin(rot)
    local rx, ry = math.cos(rot + math.pi / 2), math.sin(rot + math.pi / 2)
    local out
    for _, o in ipairs(getObjectsInRadius(x, y, PILOT.ROCK_LOOK)) do
        if isObjectType(o, "Asteroid") then
            local ox, oy = o:getPosition()
            local dx, dy = ox - x, oy - y
            local d = math.sqrt(dx * dx + dy * dy)
            if d < PILOT.ROCK_NEAR then
                out = out or {strafe = 0}
                local along, side = dx * fx + dy * fy, dx * rx + dy * ry
                if along > 0 and math.abs(side) < 400 then out.block_forward = true end
                if along < 0 and math.abs(side) < 400 then out.block_back = true end
                out.strafe = (side > 0) and -1 or 1   -- away from it
            end
        end
    end
    return out
end

-- Whether to fire a loaded tube now (skill discipline), given the distance to the target.
function PILOT.wantsToFire(rec, t, dist, now)
    local sk = rec.skill
    if dist > (sk.fire_range or PILOT.FIRE_RANGE) then return false end
    if now - rec.last_fire < (sk.fire_gap or 0) then return false end
    if math.random() > (sk.fire_chance or 1) then return false end
    if not sk.picky then return true end
    if dist < PILOT.GOOD_SHOT_U then return true end
    if math.abs(rec.t_turn or 0) > PILOT.TURNING then return true end
    local busy = false
    pcall(function()
        local c = t.components.combat_maneuvering_thrusters
        busy = c ~= nil and ((c.boost_request or 0) ~= 0 or (c.strafe_request or 0) ~= 0)
    end)
    if busy then return true end
    return rec.loaded_since ~= nil and now - rec.loaded_since >= PILOT.HOLD_MAX
end

local function _missiles(rec, s, t, dist, bearing, now)
    local mt = s.components.missile_tubes
    if not mt then return end
    local n = 0
    pcall(function() n = #mt end)
    if n == 0 then return end
    local rot = s:getRotation()
    local any_loaded = false
    for i = 1, n do
        local tube = mt[i]
        local state = tube.state
        if state == "loaded" then any_loaded = true end
        if state == "empty" then
            for _, w in ipairs(PILOT.LOAD_ORDER) do
                if (s:getWeaponStorage(w) or 0) > 0 then
                    local ok = pcall(function() s:commandLoadTube(i - 1, w) end)
                    if ok then break end
                end
            end
        elseif state == "loaded" and math.abs(_angDiff(bearing, rot + (tube.direction or 0))) <= PILOT.FIRE_CONE
               and PILOT.wantsToFire(rec, t, dist, now) then
            pcall(function() s:commandFireTubeAtTarget(i - 1, t) end)
            rec.fired = rec.fired + 1
            rec.last_fire = now
            rec.loaded_since = nil
            return
        end
    end
    if any_loaded then rec.loaded_since = rec.loaded_since or now else rec.loaded_since = nil end
end

function PILOT.think(rec, now)
    local s, sk = rec.ship, rec.skill
    local x, y = s:getPosition()
    if now - rec.beams_at > 5 then rec.beams, rec.beams_at = PILOT.beams(s), now end   -- the trim may change them
    local t = _nearest(rec, x, y)
    rec.target = t
    if not t then
        _controls(s, nil, 0, 0, 0)
        _setTarget(s, nil)
        return
    end
    local foeset = {}
    for _, f in ipairs(rec.foes() or {}) do foeset[f] = true end
    local tx, ty = t:getPosition()
    local dx, dy = tx - x, ty - y
    local dist = math.sqrt(dx * dx + dy * dy)
    local bearing = math.deg(math.atan(dy, dx))
    local en = _foeBeams(rec, t, now)
    local D = PILOT.desiredRange(rec, en)
    -- How fast the target is turning (an Ace fires at a ship busy turning).
    local tr = t:getRotation()
    if rec.t_rot and rec.t_rot_at and now > rec.t_rot_at and rec.t_target == t then
        rec.t_turn = _angDiff(tr, rec.t_rot) / (now - rec.t_rot_at)
    else
        rec.t_turn = 0
    end
    rec.t_rot, rec.t_rot_at, rec.t_target = tr, now, t
    rec.range_goal = D

    -- Aim: the beams' direction on the target, give or take the skill's error.
    if now >= rec.aim_until then
        rec.aim_off = (math.random() * 2 - 1) * sk.aim
        rec.aim_until = now + PILOT.AIM_SECS
    end
    local want = bearing - rec.beams.dir + rec.aim_off
    _setTarget(s, t)

    -- Range: forward or back along the nose (it faces the target, give or take its beam direction).
    local err = dist - D
    local imp = 0
    if math.abs(err) > PILOT.DEADBAND then imp = _clamp(err / PILOT.THROTTLE_U, -1, 1) end
    if math.abs(rec.beams.dir) > 90 then imp = -imp end   -- beams aft: the target is behind it
    if imp > 0 and math.abs(_angDiff(want, s:getRotation())) > 60 then imp = 0 end   -- turn first

    -- Sideways: rocks first, then missiles, then out of their arcs.
    local strafe, boost = 0, 0
    local rk = _rocks(rec, s, x, y)
    if rk then
        rec.rock_turns = rec.rock_turns + 1
        strafe = rk.strafe
        if rk.block_forward and imp > 0 then imp = 0 end
        if rk.block_back and imp < 0 then imp = 0 end
    end
    if strafe == 0 then
        local dd = _dodge(rec, s, x, y, now, foeset)
        if dd then strafe = dd end
    end
    if strafe == 0 and sk.arcs and en.reach > 0 and _canHit(t, en, s) then
        -- Move across the line to the target, away from the target's nose.
        local er = math.rad(t:getRotation() + en.dir)
        local nx, ny = math.cos(er), math.sin(er)
        local ux, uy = x - tx, y - ty
        local cross = nx * uy - ny * ux
        local px, py = -uy, ux
        if cross < 0 then px, py = uy, -ux end
        local rr = math.rad(s:getRotation() + 90)
        strafe = ((px * math.cos(rr) + py * math.sin(rr)) >= 0) and 1 or -1
    end
    -- Boost to close a long gap.
    if sk.boost and err > 2500 and imp > 0.9 then boost = 1 end

    _controls(s, want, imp, strafe, boost)
    _missiles(rec, s, t, dist, bearing, now)
end

-- Per frame: each piloted ship thinks at its skill's pace.
function PILOT.tick(now)
    now = now or getScenarioTime()
    for ship, rec in pairs(PILOT.ships) do
        if not _valid(ship) then
            PILOT.ships[ship] = nil
        elseif rec.active and now >= rec.next_think then
            rec.next_think = now + rec.skill.think
            local ok, err = pcall(PILOT.think, rec, now)
            if not ok then log("[PILOT] " .. tostring(err)) end
        end
    end
end
