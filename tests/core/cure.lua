-- CURE (ee/ragtag/missions/maw/cure.lua): the Lullaby broadcast spreading from its beacon. A short broadcast far from
-- everything: the zone (sky and radar fill) grows with it, the radar ring follows the front, wisps are
-- clouds that block no radar, Hollow ships inside the front go Pale Sun (enemy of nobody) and idle (one outside does
-- not), the switches restyle the zone, pause holds the front, and stop removes what it drew.
--
-- Not covered: how any of it looks (the Maw Lab, scenario 66, is for eyes on the main screen and radars).

T.suite("core")
require("ragtag/missions/maw/cure.lua")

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
    T.eq("near: asleep", near:getFaction(), "Pale Sun")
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
    T.eq("mid: asleep", mid:getFaction(), "Pale Sun")
    T.eq("far: outside, still Hollow", far:getFaction(), "Hollow")
    T.eq("asleep: two", CURE.state.slept, 2)
    T.eq("sky off: no skybox", CURE.state.zone.components.zone.skybox, "")
    T.check("ring off: gone", CURE.state.ring == nil)
    saved.zone = CURE.state.zone
    saved.wisps = CURE.state.wisps
end)

-- The wake: sleepers sampled by scanning, then the broadcast clears from the inside out and they wake.
T.step("samples, then the wake starts", function()
    T.eq("samples: none yet (scans cleared at sleep)", CURE.samples(), 0)
    near:setScanStateByFaction(T.P():getFaction(), "fullscan")
    T.eq("samples: one scanned sleeper", CURE.samples(), 1)
    T.check("a sleeper: no answer to speak of", CURE.SLEEP_HAILS[1]:find("No response") ~= nil)
    CURE.effects.ring = true
    CURE.cfg.wake_secs = 4
    T.check("wake: starts", CURE.wake())
    T.check("wake: waking", CURE.waking() and not CURE.awake())
    T.check("wake: only once", not CURE.wake())
end)

tickFor("half the wake", 2)
T.step("the wake spreads from the beacon", function()
    local s = CURE.state
    T.check("wake: the front out from the beacon", s.wake_r > 2 * U and s.wake_r < 5 * U, s.wake_r)
    T.check("wake: the zone still there (a ring)", s.zone and s.zone:isValid())
    T.check("wake: the ring outline accepted", s.zone_err == nil, tostring(s.zone_err))
    T.check("wake: the warm swirl", s.ring and s.ring:isValid() and s.ring_waking == true)
    T.check("near: awake", s.awake_ships[near] == true)
    T.check("near: scanned by everyone", near:isFullyScannedByFaction("Concord") and near:isFullyScannedByFaction("Independent"))
    T.check("mid: still asleep", s.awake_ships[mid] == nil)
    T.check("mid: not scanned yet", not mid:isFullyScannedByFaction("Concord"))
    T.eq("far: never asleep, never woken", s.awake_ships[far], nil)
end)

tickFor("the rest of the wake", 3)
T.step("dawn", function()
    local s = CURE.state
    T.check("dawn: done", CURE.awake() and not CURE.waking())
    T.check("dawn: the zone gone", not saved.zone:isValid())
    T.check("dawn: the swirl gone", s.ring == nil)
    T.eq("dawn: both sleepers awake", s.woke, 2)
    T.check("mid: awake and scanned", s.awake_ships[mid] == true and mid:isFullyScannedByFaction("Concord"))
    T.eq("woken: still the Pale Sun", mid:getFaction(), "Pale Sun")
end)

-- The heart: the release zone's name and a dotted release circle; the beacon may start anywhere within release_u.
T.step("the heart", function()
    T.check("no heart: release anywhere", CURE.canRelease(beacon))
    local h = CURE.markHeart(BX + 10 * U, BY, "Release zone: anywhere inside")
    T.check("heart: a marker", h.marker and h.marker:isValid())
    T.eq("heart: named on the radars", h.marker.components.callsign.callsign, "Release zone: anywhere inside")
    -- The name only: no dot at the centre (it read as "this exact point"); the ring's dots stay.
    local tr, dot_tr = h.marker.components.radar_trace, h.dots[1].components.radar_trace
    local function alpha(c) return type(c) == "table" and (c[4] or c.a) or nil end
    T.eq("heart: no dot at the centre (see-through)", alpha(tr.color), 0)
    T.check("heart: and 1px, so the name sits on the centre", tr.max_size <= 1, tr.max_size)
    T.check("heart: the ring's dots are seen", (alpha(dot_tr.color) or 0) > 0, alpha(dot_tr.color))
    T.check("heart: shown from anywhere", h.marker.components.never_radar_blocked ~= nil)
    T.check("heart: not selectable", h.marker.components.hull == nil and h.marker.components.scan_state == nil)
    T.eq("heart: the release circle", #h.dots, CURE.cfg.heart_dots)
    T.check("heart: circle at release_u", math.abs(RT.dist(h.dots[1], h.marker) - CURE.cfg.release_u * U) < 10)
    T.check("heart: distance", math.abs(CURE.heartDistance(beacon) - 10 * U) < 10, CURE.heartDistance(beacon))
    T.check("10U out: too far to start", not CURE.canRelease(beacon))
    beacon:setPosition(BX + 6 * U, BY)
    T.check("4U out: close enough", CURE.canRelease(beacon))
    beacon:setPosition(BX, BY)
    local dot = h.dots[1]
    CURE.unmarkHeart()
    T.check("unmarked: gone", not h.marker:isValid() and not dot:isValid())
    T.check("unmarked: no distance", CURE.heartDistance(beacon) == nil)
end)

T.step("stop", function()
    CURE.stop()
    T.check("stopped", not CURE.running())
    T.check("stop: the zone gone", not saved.zone:isValid())
    local left = 0
    for _, w in ipairs(saved.wisps) do if w.e:isValid() then left = left + 1 end end
    T.eq("stop: the wisps gone", left, 0)
    T.eq("stop: the dormant stay dormant", near:getFaction(), "Pale Sun")
    for k, v in pairs(saved.cfg) do CURE.cfg[k] = v end
    CURE.effects = {sky = true, fill = true, ring = true, pulses = true, wisps = false, dormant = true}
    for _, e in ipairs({beacon, near, mid, far}) do if e:isValid() then e:destroy() end end
end)
