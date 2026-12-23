-- HUNT (ee/ragtag/missions/maw/hunt.lua): Hollow that hunt by electromagnetic energy. One listener far from everything:
-- a quiet ship out of earshot is not heard; louder, it is (an attack order on it, onHeard); gone quiet
-- (out of earshot), the hunter patrols a loop round where it last heard it; a nebula muffles; a decoy probe is louder than the ship and
-- draws the attack; a ship's loudness rises with its shields up and lands in its EM signature; a listener
-- the cure puts to sleep is dropped; a launch out flying is heard and ringed like the ship, and not while in its clamp.
--
-- Not covered: how it plays (the Maw Lab, scenario 66); the ship's loudness from real throttle and warp
-- (the formula is checked with shields only; loudness is set directly elsewhere).

T.suite("core")
require("ragtag/missions/maw/hunt.lua")

local U = 1000
local X, Y = -600000, 600000
local A, hollow
local heard = {}
local saved = {}

local function listen() HUNT._next = 0; HUNT.tick(T.now()) end
local function rec() return HUNT.listeners[hollow] end

T.step("setup", function()
    A = T.P()
    saved.cfg = {}
    for k, v in pairs(HUNT.cfg) do saved.cfg[k] = v end
    HUNT.reset()
    HUNT.override = {}
    HUNT.onHeard = function(l, q) heard[#heard + 1] = q end
    hollow = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(X, Y)
    HUNT.add(hollow)
    pcall(function() if A:getDockedWith() then A:commandUndock() end end)
    A:setPosition(X + 5 * U, Y)
    HUNT.cfg.hear_u = 6
    HUNT.override[A] = 0.5          -- heard within 3U: not at 5U
    listen()
    T.eq("quiet: not heard at 5U", rec().state, "idle")
    T.eq("quiet: still idle", hollow:getOrder(), "Idle")
    HUNT.override[A] = 1.0          -- 6U
    listen()
end)

T.step("heard", function()
    T.eq("loud: hunting", rec().state, "hunting")
    T.eq("loud: attack order", hollow:getOrder(), "Attack")
    T.check("loud: on the ship", rec().quarry == A)
    T.check("onHeard: told", heard[1] == A)
    HUNT.cfg.give_up = 1
    HUNT.override[A] = 0.05         -- 0.3U, x1.5 chase: not heard at 5U
    listen()
end)
T.wait(1.5)
-- Out of earshot: it searches round where it last heard the ship (herding).
T.step("gone quiet: it searches where it lost us", function()
    listen()
    T.eq("lost: patrolling", rec().state, "patrolling")
    T.check("lost: not attacking", hollow:getOrder() ~= "Attack", hollow:getOrder())
    T.eq("lost: a loop", #rec().route, 4)
    -- It searches where IT lost us, on the far side: never closer to the ship than it was.
    local hx, hy = hollow:getPosition()
    local ax, ay = A:getPosition()
    local lost_d = math.sqrt((hx - ax) ^ 2 + (hy - ay) ^ 2)
    local p = rec().post
    T.check("lost: its beat is beyond it, away from the ship", p[1] < hx, p[1] .. " vs " .. hx)
    for i, pt in ipairs(rec().route) do
        local d = math.sqrt((pt[1] - ax) ^ 2 + (pt[2] - ay) ^ 2)
        T.check("lost: loop point " .. i .. " no closer than it was", d >= lost_d - 50, d .. " vs " .. lost_d)
    end
    hollow:setPosition(X, Y)
end)

T.step("a nebula muffles", function()
    saved.neb = Nebula():setPosition(X + 5 * U, Y)
    HUNT.override[A] = 1.0          -- 6U, x0.4 in the nebula: 2.4U
    listen()
    T.check("nebula: not heard at 5U", rec().state ~= "hunting", rec().state)
    saved.neb:destroy()
end)

-- A real launch (the engine makes the probe; the stock Lua ScanProbe() errors on this EE version), so the
-- onProbeLaunch hook is exercised too.
T.step("a decoy is launched", function()
    A:setPosition(X + 10 * U, Y)    -- the ship: 0.15 x 6U = 0.9U, out of earshot at 10U
    HUNT.override[A] = 0.15
    HUNT.decoys = true
    HUNT.armShip(A)
    A:setMaxScanProbeCount(8)
    A:setScanProbeCount(8)
    A:commandLaunchProbe(X + 9 * U, Y)
end)
T.waitFor("the decoy is out", function() return next(HUNT.probes) ~= nil end, 3)
T.step("a decoy draws it", function()
    saved.probe = next(HUNT.probes)
    local life = saved.probe.components.lifetime.lifetime
    T.check("decoy: shorter life", life <= HUNT.cfg.decoy_secs, life)
    T.check("decoy: a loud EM signature", saved.probe.components.radar_signature.electrical >= HUNT.decoyLoudness() - 0.01)
    T.check("decoy: heard within decoy_u", math.abs(HUNT.heardWithin(hollow, saved.probe) - HUNT.cfg.decoy_u * U) < 1)
    listen()                        -- the decoy: heard within 10U, launched about 10U out (it flies closer)
    T.eq("decoy: hunting", rec().state, "hunting")
    T.check("decoy: the probe, not the ship", rec().quarry == saved.probe)
    HUNT.decoys = false
end)

-- A patroller: flies its route blind, moves on at each point, and after a hunt rejoins the route.
T.step("a patrol", function()
    HUNT.decoys = false
    HUNT.override = {[A] = 0.15}
    A:setPosition(X + 40 * U, Y)
    saved.pat = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(X, Y + 20 * U)
    HUNT.add(saved.pat, X, Y + 20 * U, {{X + 3 * U, Y + 20 * U}, {X - 3 * U, Y + 20 * U}})
    local r = HUNT.listeners[saved.pat]
    T.eq("patrol: patrolling", r.state, "patrolling")
    T.check("patrol: flying, not idle", saved.pat:getOrder() ~= "Idle", saved.pat:getOrder())
    saved.pat:setPosition(X + 3 * U, Y + 20 * U)   -- at the first point
    listen()
    T.eq("patrol: on to the second point", r.leg, 2)
    -- Heard: hunts; then quiet for give_up: back on the route, not to an idle post.
    A:setPosition(X + 6 * U, Y + 20 * U)
    HUNT.override[A] = 1.0
    listen()
    T.eq("patrol: heard, hunting", r.state, "hunting")
    HUNT.override[A] = 0.05
    A:setPosition(X + 40 * U, Y)
end)
T.wait(1.5)
T.step("the patrol resumes", function()
    listen()
    local r = HUNT.listeners[saved.pat]
    T.eq("patrol: patrolling again", r.state, "patrolling")
    T.check("patrol: not attacking", saved.pat:getOrder() ~= "Attack", saved.pat:getOrder())
    local hx, hy = saved.pat:getPosition()
    local ax, ay = A:getPosition()
    local dh = math.sqrt((hx - ax) ^ 2 + (hy - ay) ^ 2)
    local dp = math.sqrt((r.post[1] - ax) ^ 2 + (r.post[2] - ay) ^ 2)
    T.check("patrol: a new loop where it lost us, on the far side", dp > dh + HUNT.cfg.search_u * U - 300, dp .. " vs " .. dh)
    saved.pat:destroy()
end)

-- The Light Freighter's real draw in a few states (printed for calibration: HUNT.cfg.ref_per_min).
T.step("the ship's draw", function()
    HUNT.override = nil
    local function show(label)
        local total, parts = HUNT.energyRate(A)
        print(string.format("[HUNTTEST] %s: %.1f/min (systems %.1f, shields %.1f, warp %.1f, tow %.1f)",
            label, total, parts.systems, parts.shields, parts.warp, parts.tow))
        return total
    end
    pcall(function() A:setShieldsActive(false) end)
    local all100 = show("all systems 100%, shields down")
    pcall(function() A:setShieldsActive(true) end)
    local shields = show("all 100%, shields up")
    pcall(function() A:setShieldsActive(false) end)
    for _, sys in ipairs(HUNT.SYSTEMS) do pcall(function() A:setSystemPower(sys, 0.3) end) end
    local quiet = show("all 30%, shields down")
    for _, sys in ipairs(HUNT.SYSTEMS) do pcall(function() A:setSystemPower(sys, 1.0) end) end
    T.check("draw: shields up costs more", shields > all100, shields .. " vs " .. all100)
    T.check("draw: power down costs less", quiet < all100, quiet .. " vs " .. all100)
end)

T.step("loudness and the EM signature", function()
    HUNT.override = nil
    pcall(function() A:setShieldsActive(false) end)
    local quiet = HUNT.loudness(A)
    T.check("loudness: the draw over the reference", math.abs(quiet - HUNT.energyRate(A) / HUNT.cfg.ref_per_min) < 0.001, quiet)
    pcall(function() A:setShieldsActive(true) end)
    local up = HUNT.loudness(A)
    T.check("loudness: shields up is louder", up > quiet, up .. " vs " .. quiet)
    listen()
    local sig = A.components.dynamic_radar_signature
    T.check("EM signature: written", sig ~= nil and math.abs(sig.electrical - HUNT.loudness(A)) < 0.01)
    local shown = tostring(HUNT._shown[A])
    T.check("readout: the output line, energy a minute", shown:find("EM output: [%d.]+/min") ~= nil, shown)
    T.check("readout: the radius line", shown:find("Detected within: [%d.]+U") ~= nil, shown)
    -- The ring: dots at the detection radius round the ship.
    HUNT.cfg.ring = true
    HUNT.drawRings()
    local dots = HUNT.ringOf(A)
    T.check("ring: drawn", dots ~= nil and #dots == HUNT.cfg.ring_dots)
    local ax, ay = A:getPosition()
    local dx, dy = dots[1]:getPosition()
    local d = math.sqrt((dx - ax) ^ 2 + (dy - ay) ^ 2)
    T.check("ring: at the detection radius", math.abs(d - HUNT._within[A]) < 50, d .. " vs " .. tostring(HUNT._within[A]))
    T.check("ring: not selectable", dots[1].components.hull == nil and dots[1].components.scan_state == nil)
    HUNT.cfg.ring = false
    HUNT.drawRings()
    T.check("ring: off removes it", HUNT.ringOf(A) == nil and not dots[1]:isValid())
    HUNT.cfg.ring = true
    -- Hidden (the Lullaby done): no ring, no readout; shown again on demand.
    HUNT.drawRings()
    HUNT.setShown(false)
    HUNT.drawRings()
    T.check("hidden: no ring", HUNT.ringOf(A) == nil)
    T.check("hidden: no readout", HUNT._shown[A] == nil and HUNT._within[A] == nil)
    listen()
    T.check("hidden: stays hidden", HUNT._shown[A] == nil)
    HUNT.setShown(true)
    listen()
    HUNT.drawRings()
    T.check("shown again: the ring back", HUNT.ringOf(A) ~= nil)
end)

-- The launch (the user, 2026-12-23): out flying it is heard, and ringed, like the ship; in its clamp it is part of
-- the ship, not a second, hidden thing to hear on the ship's bow.
local S, finch, h2 = RT.SHUTTLE, nil, nil
T.step("a launch", function()
    A:setPosition(X - 30 * U, Y)
    pcall(function() A:commandImpulse(0) end)
    RT.installUpgrade("shuttle_bay")
end)
T.waitFor("the Finch in its clamp", function() local f = S.of(A, 1); return f ~= nil and S.isAboard(f) end, 8)
T.step("in its clamp: not heard, no ring", function()
    finch = S.of(A, 1)
    finch:setCanBeDestroyed(false)
    local ax, ay = A:getPosition()
    h2 = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(ax + 2 * U, ay)
    HUNT.add(h2)
    HUNT.override = HUNT.override or {}
    HUNT.override[A] = 0.01         -- the ship quiet (0.06U)
    HUNT.override[finch] = 5        -- the launch loud (30U)
    listen(); HUNT.drawRings()
    T.check("clamp: not a thing to hear", not HUNT.loudShip(finch))
    T.eq("clamp: a loud launch aboard is not heard", HUNT.listeners[h2].state, "idle")
    T.check("clamp: no ring of its own", HUNT.ringOf(finch) == nil)
    T.check("clamp: no EM lines of its own", HUNT._within[finch] == nil and HUNT._shown[finch] == nil)
    finch:commandUndock()
end)
T.wait(1)
T.step("out flying: heard and ringed like the ship", function()
    T.check("out: a thing to hear", HUNT.loudShip(finch))
    listen(); HUNT.drawRings()
    T.eq("out: the Hollow hunts it", HUNT.listeners[h2].state, "hunting")
    T.check("out: the launch is its quarry", HUNT.listeners[h2].quarry == finch)
    T.check("out: its ring", HUNT.ringOf(finch) ~= nil and #HUNT.ringOf(finch) == HUNT.cfg.ring_dots)
    T.check("out: heard within 30U", math.abs((HUNT._within[finch] or 0) - 30 * U) < 1, HUNT._within[finch])
    local x, y = A:getPosition()
    finch:setPosition(x, y + 500)
    finch:commandDock(A)
end)
T.waitFor("back in its clamp", function() return S.isAboard(finch) end, 25)
T.step("docked again: its ring gone", function()
    listen(); HUNT.drawRings()
    T.check("docked: no ring", HUNT.ringOf(finch) == nil)
    T.check("docked: no EM lines", HUNT._within[finch] == nil)
    HUNT.listeners[h2] = nil
    h2:destroy()
    if HUNT.override then HUNT.override[finch] = nil end
    RT.revokeUpgrade("shuttle_bay")
end)

-- A lure (the Lullaby unfolding): heard at any range, whatever the listener is doing. It converges on the
-- target blind (never firing on it: playtest 2026-12-03, the Hollow could destroy Lullaby), still hunts a
-- crew it hears on the way in, and goes back to the target when it loses it.
local lure_target
T.step("a lure draws it from anywhere", function()
    lure_target = SpaceStation():setTemplate("Small Station"):setFaction("Independent"):setPosition(X + 60 * U, Y)
    HUNT.override = HUNT.override or {}
    HUNT.override[A] = 0.05
    if not rec() then HUNT.add(hollow) end
    A:setPosition(X + 40 * U, Y + 40 * U)   -- quiet and far off
    listen()
    T.eq("lure: one listener drawn", HUNT.lure(lure_target), 1)
    T.eq("lure: lured", rec().state, "lured")
    T.check("lure: on the target, 60U away", rec().quarry == lure_target)
    T.eq("lure: flies to it blind, never firing on it", hollow:getOrder(), "Fly towards (ignore all)")
    T.check("lure: onHeard told", heard[#heard] == lure_target)
    T.check("lure: HUNT knows the target", HUNT.lure_target == lure_target)
    -- A loud ship on the way in: hunted, as ever.
    local hx, hy = hollow:getPosition()
    A:setPosition(hx + 2 * U, hy)
    HUNT.override[A] = 1.0
    listen()
    T.eq("lure: a loud ship on the way is hunted", rec().state, "hunting")
    T.check("lure: that ship is the quarry", rec().quarry == A)
    T.eq("lure: attack order on the ship", hollow:getOrder(), "Attack")
    -- Gone quiet: once it gives up (cfg.give_up), back to the target, blind.
    HUNT.override[A] = 0.05
    A:setPosition(X + 40 * U, Y + 40 * U)
    listen()
end)
T.wait(1.5)
T.step("the lure: lost the ship, back to the target", function()
    listen()
    T.eq("lure: lost the ship, back to the target", rec().state, "lured")
    T.check("lure: on the target again", rec().quarry == lure_target)
    T.eq("lure: blind again", hollow:getOrder(), "Fly towards (ignore all)")
    lure_target:destroy()
    listen()
    T.eq("lure: target gone, it searches where it was", rec().state, "patrolling")
    T.check("lure: its beat is where the target was", math.abs(rec().post[1] - (X + 60 * U)) < 100, rec().post[1])
    T.check("lure: over", HUNT.lure_target == nil)
end)

T.step("the cure puts it to sleep", function()
    hollow:setFaction("Derelict")
    listen()
    T.check("asleep: no longer listening", HUNT.listeners[hollow] == nil)
    for k, v in pairs(saved.cfg) do HUNT.cfg[k] = v end
    HUNT.reset(); HUNT.onHeard = nil; HUNT.override = nil
    for _, e in ipairs({hollow, saved.probe}) do if e and e:isValid() then e:destroy() end end
end)
