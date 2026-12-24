-- Thin Air: the gate (Rezkov over, a launch, two board jobs); the charter on its port's board (an ordinary-looking
-- passenger fare at twice a fare, on twice a fare's clock); the breakdown past 30% of the route and 30U from every
-- port (every system's maximum 5%, warp 0, the countdown, the regulator's manual page); the towers at the launch's
-- halfway point (named from the tow job's deck), the bluff (suspicion down with answers, 100 when the part is asked
-- for), the move in, the tow line (slack when the tug's impulse is hacked), the tug destroyed dropping a regulator; the
-- launch buying the part at the yard (ARC's craft opt-in) and carrying it home in its hold; the fit; the spare picked up
-- after it; delivered on time (the fare and the tip), late (half the fare), towed (a ransom), out of air (everyone
-- aboard: the ship lost); every GM state and "-> Inactive".
-- Not covered: a real fight with the towers, flying the route by hand (teleported), the countdown's real 10 minutes.

T.arc("thinair")

local M_t = MISSIONS._registry.thinair
local S = RT.SHUTTLE
local c0, launch
local sounds, sound0

local function st() return T.st() end

-- Every credit movement, with its reason: the payouts are counted from this, not from the balance (a salvage pod or a
-- region's survey pay can land in the same moment: the full suite once saw 10 cr extra on the delivery).
local paid = {}
local _addCredits = RT.addCredits
RT.addCredits = function(amount, reason, who)
    paid[#paid + 1] = {amount = amount, reason = tostring(reason)}
    return _addCredits(amount, reason, who)
end
local mark = 0
local function arcPay()   -- the fare (the job's pay) and Thin Air's own payments since the mark
    local total, seen = 0, {}
    for i = mark + 1, #paid do
        local p = paid[i]
        if p.reason:find("Varga party", 1, true) or p.reason:find("Thin Air:", 1, true) then total = total + p.amount end
        seen[#seen + 1] = p.amount .. " " .. p.reason
    end
    return total, table.concat(seen, " | ")
end
local function finishJob()
    local m = T.makeJob("delivery", "Port Vesper")
    JOBS.accept(m, true)
    JOBS.complete(T.activeEntry(m))
end
local function pos(cs) return T.find(cs):getPosition() end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("thinair_jobs_base")
    RT.flag("rezkov_declined", true)
    T.check("gate: Rezkov over", M_t.triggers.requires())
    T.check("gate: no launch, no arc", not M_t.triggers.custom())
    RT.installUpgrade("shuttle_bay")
    T.moveTo(-60000, -60000)   -- open space: the launch is built
end)
T.waitFor("gate: the launch built", function() return S.of(T.P()) ~= nil end, 4)
T.step("gate: the jobs", function()
    launch = S.of(T.P())
    launch:setCanBeDestroyed(false)
    T.check("gate: a launch, but no jobs yet", not M_t.triggers.custom())
    finishJob(); finishJob()
    T.check("gate: open", M_t.triggers.custom())
    -- ARC's craft opt-in: the arc ship's own launch counts only when a dialog asks for it.
    T.check("craft: not the arc ship by default", not ARC.isArcShip(launch))
    T.check("craft: the arc ship's launch when asked", ARC.isArcShip(launch, {craft = true}))
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- ── The charter ──────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    local s = st()
    T.check("hook: a route", s.route ~= nil and s.route.a ~= s.route.b)
    local ax, ay = pos(s.route.a)
    local bx, by = pos(s.route.b)
    T.check("hook: a long route", math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) >= M_t.ROUTE_MIN_U * 1000)
    local fare = s.fare
    T.eq("fare: a passenger job", fare.type, "passenger")
    T.eq("fare: the Vargas", fare.cargo, "the Varga party")
    local P = JOBS.module("passenger")
    T.eq("fare: twice a fare's clock", fare.time_limit, math.floor(P.duration({distance_u = fare.distance_u}) * 2))
    T.eq("fare: late, not lost", fare.late_grace, fare.time_limit)
    T.check("fare: pays well", fare.reward >= 2 * 100, fare.reward)
end)
T.dock(function() return T.find(st().route.a) end)
T.talk(function() return T.find(st().route.a) end, {"Any work available?", function() return "Take: " .. st().fare.short end})
T.waitFor("taken: the transit", function() return T.phase() == "transit" end, 3)
T.step("transit", function()
    T.check("transit: the fare is active", T.activeEntry(st().fare) ~= nil)
    T.undock()
end)
T.closeComms()
T.step("at 10% of the route: nothing", function()
    local ax, ay = pos(st().route.a)
    local bx, by = pos(st().route.b)
    T.moveTo(ax + (bx - ax) * 0.1, ay + (by - ay) * 0.1)
end)
T.wait(1)
T.step("still flying", function()
    T.eq("no breakdown near the origin", T.phase(), "transit")
    -- The sounds from here on: the breakdown's power failure (2026-12-23).
    sounds, sound0 = {}, RT.sound
    RT.sound = function(id, opts) sounds[#sounds + 1] = id; return sound0(id, opts) end
    T.action("Break down now")   -- (the route's own midpoint may be near a port on some draws)
end)
T.waitFor("the breakdown", function() return T.phase() == "stranded" end, 3)
T.step("stranded", function()
    local p, s = T.P(), st()
    RT.sound = sound0
    T.check("the power failure sound", table.concat(sounds, ","):find("power_failure", 1, true) ~= nil, table.concat(sounds, ","))
    for _, sys in ipairs(M_t.SYSTEMS) do
        if p:hasSystem(sys) then   -- (a Light Freighter has no jump drive)
            T.check("5%: " .. sys, math.abs(p:getSystemHealthMax(sys) - M_t.TRICKLE) < 1e-3, p:getSystemHealthMax(sys))
        end
    end
    T.eq("warp: dead", p:getSystemHealthMax("warp"), 0)
    T.check("countdown: on", s.air ~= nil and s.air <= M_t.LIFE_SECS)
    T.check("the yard: a port with a shipwright", s.yard ~= nil and RT.stations[s.yard] and RT.stations[s.yard].shop)
    T.check("manual: the regulator's page", SCIDB.has("thinair_regulator"))
    T.check("manual: where to get one", (SCIDB.get("thinair_regulator"):getLongDescription()):find(s.yard, 1, true) ~= nil)
    T.check("manual: no spare advice yet", not (SCIDB.get("thinair_regulator"):getLongDescription()):find("SPARE", 1, true))
    T.check("flag: broken", T.flag("thinair_broken"))
    -- The launch heads for the yard: halfway there, the towers come.
    launch:commandUndock()
end)
T.wait(1)
T.step("the launch halfway", function()
    local px, py = T.P():getPosition()
    local yx, yy = pos(st().yard)
    launch:setPosition(px + (yx - px) * 0.55, py + (yy - py) * 0.55)
end)
T.waitFor("the towers", function() return st().towers ~= nil end, 3)
T.step("the bluff", function()
    local s = st()
    local names = {}
    for _, n in ipairs(TOW.INTERCEPT_NAMES) do names[n] = true end
    T.check("towers: a recovery outfit's name", names[s.tower_name] == true, s.tower_name)
    T.eq("towers: not hostile yet", s.towers.tug:getFaction(), "Independent")
    T.eq("towers: two escorts", #s.towers.escorts, 2)
    T.eq("bluff: suspicion starts at 40", s.sus, 40)
    M_t.bluff(s, "test")
    T.eq("bluff: a cold drive test", s.sus, 15)
    M_t.bluff(s, "stall")
    T.eq("bluff: a stall", s.sus, 0)
    T.check("bluff: each answer once", s.told.test and s.told.stall)
    M_t.bluff(s, "part")
    T.eq("bluff: asking for the part gives it away", s.sus, 100)
    T.check("moved in", s.moved_in)
    T.eq("moved in: hostile now", s.towers.tug:getFaction(), "Shroud Raiders")
    for _, e in ipairs(s.towers.escorts) do e:orderIdle(); e:setPosition(-400000, -400000) end   -- (no real fight)
    local px, py = T.P():getPosition()
    s.towers.tug:setPosition(px + 1200, py)
end)
T.waitFor("the tow line", function() return st().towing end, 3)
T.step("hacked", function() st().towers.tug:setSystemHackedLevel("impulse", 1.0) end)
T.waitFor("the line slack", function() return not st().towing end, 3)
T.step("the tug destroyed", function()
    T.action("Destroy the tug")
    T.check("the tug's regulator adrift", RT.valid(st().part_pod))
    for _, e in ipairs(st().towers.escorts) do if RT.valid(e) then e:destroy() end end
    RT.setCredits(2000)
    c0 = T.credits()
end)

-- ── The yard: the launch buys the part ───────────────────────────────────────
T.actAs(function() return launch end)
T.dock(function() return T.find(st().yard) end)
T.talk(function() return T.find(st().yard) end, {"A power bus regulator, fast", "Buy it (500 cr)"})
T.step("bought", function()
    T.eq("bought: from the ship's account", T.credits(), c0 - 500)
    T.eq("bought: in the launch's hold", S.holdOf(launch)[1], "a power bus regulator")
end)
T.closeComms()
T.undock()
T.actAs(nil)
T.step("home", function()
    local x, y = T.P():getPosition()
    launch:setPosition(x, y + 500)
    launch:commandDock(T.P())
end)
T.waitFor("docked: the part aboard, the fit", function() return T.phase() == "fit" end, 25)
T.step("fit", function()
    M_t.fitPressed()
    T.check("fitting", st().fit_end ~= nil)
    st().fit_end = T.now()
end)
T.waitFor("fitted: deliver", function() return T.phase() == "deliver" end, 3)
T.step("fixed", function()
    local p = T.P()
    T.eq("systems back: impulse", p:getSystemHealthMax("impulse"), 1)
    T.eq("systems back: warp", p:getSystemHealthMax("warp"), 1)
    T.check("manual: the spare advice", (SCIDB.get("thinair_regulator"):getLongDescription()):find("ALWAYS KEEP A SPARE", 1, true) ~= nil)
    -- The tug's regulator, picked up after the fix: a spare.
    local x, y = p:getPosition()
    st().part_pod:setPosition(x, y)
end)
T.waitFor("the spare", function() return T.flag("thinair_spare") end, 5)
T.step("deliver", function()
    T.check("manual: a spare stowed", (SCIDB.get("thinair_regulator"):getLongDescription()):find("A spare is stowed", 1, true) ~= nil)
    c0 = T.credits()
end)
T.dock(function() return T.find(st().route.b) end)
T.wait(1.5)   -- (a new region's survey credits land first)
T.step("note", function() c0 = T.credits(); mark = #paid end)
T.talk(function() return T.find(st().route.b) end, {function() return string.format("Drop off the Varga party (+%d cr)", st().fare.reward) end})
T.waitFor("saved", function() return T.status() == "done" end, 3)
T.step("saved", function()
    T.eq("saved: outcome", T.flag("thinair_arc_done"), "saved")
    local got, seen = arcPay()
    T.check("saved: the fare and the tip", got == st().fare.reward + M_t.TIP,
        string.format("got %d, want %d (%s)", got, st().fare.reward + M_t.TIP, seen))
end)
T.closeComms()
T.undock()

-- ── Late ─────────────────────────────────────────────────────────────────────
T.step("late: the clock runs out", function()
    T.jump("deliver")
    local f = st().fare
    T.check("late: the fare is active", T.activeEntry(f) ~= nil)
    f._expires_at = T.now() - 1
end)
T.wait(1.5)
T.step("late", function()
    local f = st().fare
    T.check("late: still active", T.activeEntry(f) ~= nil)
    T.check("late: marked", f.late)
    T.eq("late: half the fare", f.reward, math.max(5, math.floor(f.base_reward / 2 / 5 + 0.5) * 5))
end)
T.dock(function() return T.find(st().route.b) end)
T.talk(function() return T.find(st().route.b) end, {function() return string.format("Drop off the Varga party (+%d cr)", st().fare.reward) end})
T.waitFor("late: delivered", function() return T.status() == "done" end, 3)
T.step("late: outcome", function() T.eq("late: outcome", T.flag("thinair_arc_done"), "late") end)
T.closeComms()
T.undock()

-- ── Towed ────────────────────────────────────────────────────────────────────
T.step("towed: stranded in open space", function()
    T.jump("stranded")
    T.moveTo(-60000, -60000)
end)
T.wait(1)   -- (the move settles before the towers are placed by it)
T.step("towed: the towers move in", function()
    T.action("Towers now")
    T.action("Suspicion 100")
    local s = st()
    for _, e in ipairs(s.towers.escorts) do e:orderIdle(); e:setPosition(-400000, -400000) end
    local px, py = T.P():getPosition()
    s.towers.tug:setPosition(px + 1200, py)
    c0 = T.credits()
end)
T.waitFor("towed: on the line", function() return st().towing end, 3)
T.step("towed: to Blackwater", function()
    local bx, by = pos("Blackwater")
    st().towers.tug:setPosition(bx + 2000, by)
end)
T.waitFor("towed", function() return T.status() == "done" end, 3)
T.step("towed: outcome", function()
    T.eq("towed: outcome", T.flag("thinair_arc_done"), "towed")
    T.eq("towed: the ransom", c0 - T.credits(), math.floor(c0 * M_t.RANSOM / 5) * 5)
    T.eq("towed: the systems back", T.P():getSystemHealthMax("impulse"), 1)
end)

-- ── Out of air ───────────────────────────────────────────────────────────────
local real_kill = M_t.killCrew
T.step("out of air", function()
    T.jump("stranded")
    -- (the test's ship must live: the loss is reported as the engine would)
    M_t.killCrew = function(p)
        RT.emit("ship_lost", {ship = p:getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
    end
    st().air = 0.5
end)
T.waitFor("out of air: done", function() return T.status() == "done" end, 4)
T.step("out of air: outcome", function()
    M_t.killCrew = real_kill
    T.eq("out of air: outcome", T.flag("thinair_arc_done"), "out_of_air")
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function() T.check("GM hook: the fare on offer", st().inject ~= nil) end},
    {key = "transit", phase = "transit", check = function()
        T.check("GM transit: the fare taken", T.activeEntry(st().fare) ~= nil)
        T.action("Ship → Destination")
    end},
    {key = "stranded", phase = "stranded", check = function()
        T.check("GM stranded: 5%", math.abs(T.P():getSystemHealthMax("impulse") - M_t.TRICKLE) < 1e-3)
        T.action("Air: 1 minute")
        T.check("GM stranded: a minute of air", st().air <= 60)
        T.action("Towers now")
        T.check("GM stranded: the towers", st().towers ~= nil)
    end},
    {key = "fit", phase = "fit", check = function()
        T.action("Fit now")
        T.eq("GM fit: fitted, delivering", T.phase(), "deliver")
    end},
    {key = "deliver", phase = "deliver", check = function()
        T.eq("GM deliver: the systems whole", T.P():getSystemHealthMax("warp"), 1)
    end},
    {key = "done_saved", done = true},
    {key = "done_late", done = true},
    {key = "done_towed", done = true},
    {key = "done_out_of_air", done = true},
})

T.deactivate({
    keep_flags = {"thinair_jobs_base", "thinair_broken", "thinair_fixed", "thinair_spare"},
    check = function()
        T.eq("inactive: the systems whole", T.P():getSystemHealthMax("impulse"), 1)
        T.check("inactive: no towers", st().towers == nil)
    end,
})
