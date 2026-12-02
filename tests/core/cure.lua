-- CURE (ee/ragtag/cure.lua): the Lullaby broadcast spreading from its beacon. A short broadcast far from
-- everything: the zone (sky and radar fill) grows with it, the radar ring follows the front, wisps are
-- clouds that block no radar, Hollow ships inside the front go Sleeping Hollow (enemy of nobody) and idle (one outside does
-- not), the switches restyle the zone, pause holds the front, and stop removes what it drew.
--
-- Not covered: how any of it looks (the Maw Lab, scenario 66, is for eyes on the main screen and radars).

T.suite("core")
require("ragtag/cure.lua")

local U = 1000
local BX, BY = -400000, 400000
local beacon, near, mid, far
local saved = {}

-- The scenario's update ticks CURE; here the waits do, for `secs` seconds from when they start.
local function tickFor(name, secs)
    T.step(name .. ": start", function() saved.until_t = T.now() + secs end)
    T.waitFor(name, function()
        CURE.tick(T.now())
        return T.now() >= saved.until_t
    end, secs + 3)
end

T.step("setup", function()
    saved.cfg = {}
    for k, v in pairs(CURE.cfg) do saved.cfg[k] = v end
    CURE.cfg.secs, CURE.cfg.max_u, CURE.cfg.start_u, CURE.cfg.wisp_every = 4, 6, 0.5, 1
    CURE.effects = {sky = true, fill = true, ring = true, pulses = true, wisps = true, dormant = true}
    beacon = SpaceStation():setTemplate("Small Station"):setFaction("Independent"):setPosition(BX, BY)
    local function hollow(du)
        local s = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(BX + du * U, BY)
        s:orderIdle()
        return s
    end
    near, mid, far = hollow(1.5), hollow(4), hollow(9)
    CURE.start(beacon)
end)

T.step("the broadcast begins", function()
    local s = CURE.state
    T.check("running", CURE.running())
    T.check("a zone", s.zone and s.zone:isValid())
    T.eq("zone: the sky", s.zone.components.zone.skybox, "green")
    T.check("a radar ring", s.ring and s.ring:isValid())
    T.check("ring: on the beacon", RT.dist(s.ring, beacon) < 10)
end)

tickFor("two seconds", 2)
T.step("half way", function()
    local r = CURE.radius()
    T.check("radius grows", r > 2 * U and r < 5 * U, r)
    -- Redrawn every CURE.cfg.redraw seconds, so up to that much behind the front.
    -- The icon is drawn larger by 1/ring_reach, so its visible swirl ends at the front.
    local swirl = CURE.state.ring.components.radar_trace.radius * CURE.cfg.ring_reach
    T.check("ring: the swirl's edge on the front", math.abs(swirl - r) < 1 * U, swirl .. " vs " .. r)
    T.eq("near: asleep", near:getFaction(), "Sleeping Hollow")
    T.check("asleep: enemy of nobody", not near:isEnemy(T.P()))
    T.eq("far: still Hollow", far:getFaction(), "Hollow")
    local w = CURE.state.wisps[1]
    T.check("wisps: clouds out", w ~= nil and w.e:isValid())
    if w then
        T.check("wisp: renders as nebula", w.e.components.nebula_renderer ~= nil)
        T.check("wisp: blocks no radar", w.e.components.radar_block == nil)
    end
    CURE.pause(true)
    saved.r = CURE.radius()
end)

tickFor("a second paused", 1)
T.step("paused", function()
    T.check("paused: the front holds", math.abs(CURE.radius() - saved.r) < 1, CURE.radius() .. " vs " .. saved.r)
    CURE.pause(false)
    CURE.effects.sky, CURE.effects.ring = false, false
    CURE.styleZone()
end)

tickFor("the rest", 3)
T.step("full", function()
    T.check("full radius", math.abs(CURE.radius() - 6 * U) < 1, CURE.radius())
    T.eq("mid: asleep", mid:getFaction(), "Sleeping Hollow")
    T.eq("far: outside, still Hollow", far:getFaction(), "Hollow")
    T.eq("asleep: two", CURE.state.slept, 2)
    T.eq("sky off: no skybox", CURE.state.zone.components.zone.skybox, "")
    T.check("ring off: gone", CURE.state.ring == nil)
    saved.zone = CURE.state.zone
    saved.wisps = CURE.state.wisps
end)

T.step("stop", function()
    CURE.stop()
    T.check("stopped", not CURE.running())
    T.check("stop: the zone gone", not saved.zone:isValid())
    local left = 0
    for _, w in ipairs(saved.wisps) do if w.e:isValid() then left = left + 1 end end
    T.eq("stop: the wisps gone", left, 0)
    T.eq("stop: the dormant stay dormant", near:getFaction(), "Sleeping Hollow")
    for k, v in pairs(saved.cfg) do CURE.cfg[k] = v end
    CURE.effects = {sky = true, fill = true, ring = true, pulses = true, wisps = false, dormant = true}
    for _, e in ipairs({beacon, near, mid, far}) do if e:isValid() then e:destroy() end end
end)
