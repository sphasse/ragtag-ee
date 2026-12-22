-- The Crossing: the gate (two board jobs), the seed rumor (it sets the objective), Dr. Marrow's offer at Halcyon Rest
-- (her profile, "Not right now", accepting), the pod coming out of the nebula (4 adults, 2 calves; no Shroud Raider
-- patrols while it is out), meeting it (within 10U: the survey), the scans and two songs, then the whaler (a Shroud
-- Raiders gunship 10U out, attacking a calf) driven off at 30% hull, the readings at Halcyon Rest (600 cr with the
-- bonus, Concord +15, the Records entry, the achievement, the news); then by GM jumps: a whale startled (no bonus), a
-- whale lost and the whaler destroyed, the pod gone first (missed), the Magpie lost (missed), every GM state, and
-- "Disable".
-- Not covered: flying out and scanning by hand (the ship is teleported and Science's scan is set), what the whales and
-- the whaler look like, how the songs sound.

T.arc("crossing")

local M_c = MISSIONS._registry.crossing
local c0, con0
local kills = {}

local function pod() return WHALES.podAlive(T.st().pod) end
local function d(x1, y1, x2, y2) return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) end
local function first(pred)
    for _, w in ipairs(pod()) do if pred(w) then return w end end
end
-- The ship beside the pod: `side` U off its centre, square to its course (clear of every whale), stopped.
local function besidePod(side)
    local ws = pod()
    local cx, cy = 0, 0
    for _, w in ipairs(ws) do cx, cy = cx + w.x / #ws, cy + w.y / #ws end
    local h = math.rad(ws[1].heading + 90)
    T.moveTo(cx + math.cos(h) * side * 1000, cy + math.sin(h) * side * 1000)
end
local function nearestWhaleDist()
    local px, py = T.P():getPosition()
    local best = math.huge
    for _, w in ipairs(pod()) do best = math.min(best, d(px, py, w.x, w.y)) end
    return best
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    local rec = RT.shipRecord()
    rec.jobs_done = 1
    T.check("gate: closed at one board job", not M_c.triggers.custom())
    rec.jobs_done = 2
    T.check("gate: two board jobs open it", M_c.triggers.custom())
    RT.on(function(ev) if ev.type == "whale_killed" then kills[#kills + 1] = ev end end)
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: phase", T.phase(), "hook")
    T.eq("hook: one seed rumor", T.rumors("CROSSING_SEED"), 1)
    T.check("hook: no pod yet", T.st().pod == nil)
    local r
    for _, x in ipairs(RUMORS._injected) do if x.category == "CROSSING_SEED" then r = x end end
    T.eq("hook: Independent ports", r.faction, "Independent")
    r.on_heard()
    T.eq("hook: hearing it sets the objective", RT.objectives.crossing, "Halcyon Rest")
end)
T.dock("Halcyon Rest")
T.talk("Halcyon Rest", {"[SPECIAL] The naturalist"})
T.step("Dr. Marrow's offer", function()
    T.check("offer: who she is", T.msg():find("Ilse Marrow", 1, true) ~= nil, T.msg())
    T.check("offer: the pay", T.msg():find("400 credits", 1, true) ~= nil, T.msg())
    T.check("offer: the bonus", T.msg():find("200 more", 1, true) ~= nil, T.msg())
    T.check("offer: her profile under People", SCIDB.has("marrow_profile"))
end)
T.reply({"What do you need from us?"})
T.step("what she needs", function()
    T.check("needs: the scans", T.msg():find("an adult and a calf", 1, true) ~= nil, T.msg())
    T.check("needs: the songs' range", T.msg():find("about 10U", 1, true) ~= nil, T.msg())
    T.check("needs: not too close", T.msg():find("unit and a half", 1, true) ~= nil, T.msg())
end)
T.reply({"Not right now."})
T.step("not right now: still the hook", function() T.eq("decline: hook", T.phase(), "hook") end)
T.talk("Halcyon Rest", {"[SPECIAL] The naturalist", "We'll fly you out."})
T.step("intercept: the pod sets out", function()
    T.eq("intercept: phase", T.phase(), "intercept")
    T.check("intercept: accepted", T.flag("crossing_accepted"))
    T.eq("intercept: seed gone", T.rumors("CROSSING_SEED"), 0)
    T.eq("intercept: objective", RT.objectives.crossing, "Meet the crossing")
    local ws = pod()
    T.eq("pod: six whales", #ws, 6)
    local calves = 0
    for _, w in ipairs(ws) do if w.size < 10 then calves = calves + 1 end end
    T.eq("pod: two calves", calves, 2)
    local cx = 0
    for _, w in ipairs(ws) do cx = cx + w.x / #ws end
    T.check("pod: out of the nebula east of Halcyon (x about 60U)", math.abs(cx - 60000) < 6000, string.format("%.0f", cx))
    T.eq("pod: its pace", ws[1].speed > 90 and ws[1].speed < 110, true)
    for _, z in ipairs(M_c.ZONES) do T.check("patrols: none in " .. z, PROX._suspended_zones[z] == true) end
    local lbl = MISSIONS.stateLabel("crossing") or ""
    T.check("GM state: the pod's distance", lbl:find("Pod %d+U off") ~= nil, lbl)
end)
T.closeComms()
T.waitFor("intercept: the briefing entry (ARC.briefing's live rule)", function() return SCIDB.has("crossing_job") end, 5)
T.step("fly out beside the pod", function()
    T.undock()
    besidePod(8)
end)
T.waitFor("within 10U: the survey begins", function() return T.phase() == "survey" end, 4)

-- ── Survey ───────────────────────────────────────────────────────────────────
T.step("survey: scan an adult and a calf", function()
    T.check("survey: the ship well clear of every whale", nearestWhaleDist() > 2000, string.format("%.0f", nearestWhaleDist()))
    T.check("survey: objective counts", RT.objectives.crossing == "Scans 0/2 songs 0/2", tostring(RT.objectives.crossing))
    first(function(w) return w.size >= 10 end).body:setScanStateByFaction(T.P():getFaction(), "fullscan")
    first(function(w) return w.size < 10 end).body:setScanStateByFaction(T.P():getFaction(), "fullscan")
end)
T.waitFor("survey: both scans counted", function() return T.st().scanned_adult and T.st().scanned_calf end, 3)
T.waitFor("survey: two songs recorded (then the whaler)", function()
    besidePod(8)   -- keep pace with the pod
    return T.st().songs >= 2
end, 40)
T.waitFor("the survey done: the whaler", function() return T.phase() == "whaler" end, 3)

-- ── The whaler ───────────────────────────────────────────────────────────────
local whaler
T.step("the whaler comes for a calf", function()
    whaler = T.st().whaler
    T.check("whaler: there", RT.valid(whaler))
    T.eq("whaler: its name", whaler:getCallSign(), "Bone Harvest")
    T.eq("whaler: Shroud Raiders", whaler:getFaction(), "Shroud Raiders")
    T.eq("whaler: attacking", whaler:getOrder(), "Attack")
    local t = whaler:getOrderTarget()
    local calf
    for _, w in ipairs(pod()) do if w.body == t then calf = w end end
    T.check("whaler: a calf", calf and calf.size < 10)
    local wx, wy = whaler:getPosition()
    T.check("whaler: about 10U from it", calf and math.abs(d(wx, wy, calf.x, calf.y) - 10000) < 1500)
    T.eq("whaler: objective", RT.objectives.crossing, "Stop the whaler")
    T.check("survey: nobody startled", not T.st().startled)
    -- Faster than a fleeing calf, and tougher than a stock Adder (playtest 2026-12-22).
    T.check("whaler: outruns a fleeing calf", whaler:getImpulseMaxSpeed() > calf.startle_speed,
        whaler:getImpulseMaxSpeed() .. " vs " .. calf.startle_speed)
    T.eq("whaler: its hull", whaler:getHullMax(), M_c.WHALER.hull)
    T.eq("whaler: its shields", whaler:getShieldMax(0), M_c.WHALER.shields)
    T.check("whaler: hunting the whales", not T.st().whaler_on_crew)
    -- The Magpie comes close: it turns on the crew.
    local wx2, wy2 = whaler:getPosition()
    T.moveTo(wx2 + 3000, wy2)
end)
T.wait(0.5)
T.step("close: it turns on the crew", function()
    T.check("aggro: on the crew", T.st().whaler_on_crew)
    T.eq("aggro: attacking the Magpie", whaler:getOrderTarget(), T.P())
    local lbl = MISSIONS.stateLabel("crossing") or ""
    T.check("GM state: on the crew", lbl:find("on the crew", 1, true) ~= nil, lbl)
    local wx2, wy2 = whaler:getPosition()
    T.moveTo(wx2 + 20000, wy2)   -- well away
end)
T.wait(0.5)
T.step("far: back to the whales", function()
    T.check("disengage: off the crew", not T.st().whaler_on_crew)
    local t = whaler:getOrderTarget()
    local back = false
    for _, w in ipairs(pod()) do if w.body == t then back = true end end
    T.check("disengage: hunting a whale again", back)
    -- Out of reach (8U) but shot at: it turns on the crew too.
    local wx2, wy2 = whaler:getPosition()
    T.moveTo(wx2 + 8000, wy2)
    applyDamageToEntity(whaler, 10, {type = "kinetic", instigator = T.P()})
end)
T.wait(0.5)
T.step("hurt: it turns on the crew", function()
    T.check("hurt: on the crew", T.st().whaler_on_crew)
    T.eq("hurt: attacking the Magpie", whaler:getOrderTarget(), T.P())
    -- Beaten down to a quarter: it runs.
    whaler:setHull(whaler:getHullMax() * 0.25)
end)
T.waitFor("at 30% it runs: home", function() return T.phase() == "home" end, 3)
T.step("home", function()
    T.eq("home: it fled", T.st().whaler_fate, "fled")
    T.eq("home: flying away", whaler:getOrder(), "Fly towards")
    T.eq("home: objective", RT.objectives.crossing, "Readings to Halcyon")
    for _, z in ipairs(M_c.ZONES) do T.check("patrols: back in " .. z, PROX._suspended_zones[z] == nil) end
    c0, con0 = T.credits(), T.rep("Concord")
end)
T.dock("Halcyon Rest")
T.talk("Halcyon Rest", {"[SPECIAL] Dr. Marrow: the readings"})
T.step("the readings: all of it", function()
    T.check("readings: she says all of it", T.msg():find("not one of them spooked", 1, true) ~= nil, T.msg())
    T.eq("readings: outcome", T.flag("crossing_arc_done"), "recorded")
    T.eq("readings: done", T.status(), "done")
    T.eq("readings: 400 + 200 bonus", T.credits() - c0, 600)
    T.eq("readings: Concord +15 for the whaler", T.rep("Concord") - con0, 15)
    T.check("readings: clean", T.flag("crossing_clean") == true)
    T.check("readings: no objective", RT.objectives.crossing == nil)
    T.check("readings: Records > The Halcyon Crossing", SCIDB.has("crossing_readings"))
    T.check("readings: the pod swims on", #pod() > 0)
end)
T.closeComms()
T.waitFor("achievement: Whale Song", function() return ACH.has("whale_song") end, 7)
T.step("news", function() T.eq("news: one line", T.rumors("CROSSING_DONE"), 1) end)

-- ── A whale startled: no bonus ───────────────────────────────────────────────
T.step("survey again: the ship too close", function()
    T.jump("survey")
    T.undock()
    local w = pod()[1]
    T.moveTo(w.x + 800, w.y)
end)
T.waitFor("startled: Marrow notices", function() return T.st().startled end, 3)
T.step("startled: then the rest by the GM's helpers", function()
    local lbl = MISSIONS.stateLabel("crossing") or ""
    T.check("GM state: spooked", lbl:find("spooked", 1, true) ~= nil, lbl)
    T.action("Survey done")
end)
T.waitFor("startled: the whaler", function() return T.phase() == "whaler" end, 3)
T.step("startled: the whaler flees (GM)", function() T.action("Whaler flees") end)
T.waitFor("startled: home", function() return T.phase() == "home" end, 3)
T.step("startled: dock", function() c0 = T.credits() end)
T.dock("Halcyon Rest")
T.talk("Halcyon Rest", {"[SPECIAL] Dr. Marrow: the readings"})
T.step("startled: no bonus", function()
    T.check("startled: she says so", T.msg():find("The one you spooked", 1, true) ~= nil, T.msg())
    T.eq("startled: 400 only", T.credits() - c0, 400)
    T.check("startled: not clean", not T.flag("crossing_clean"))
end)
T.closeComms()

-- ── A whale lost; the whaler destroyed ───────────────────────────────────────
T.step("the whaler kills a calf, then is destroyed", function()
    T.jump("whaler")
    T.undock()
    whaler = T.st().whaler
    local calf = first(function(w) return w.size < 10 end)
    applyDamageToEntity(calf.body, 5000, {type = "kinetic", instigator = whaler})
end)
T.wait(0.5)
T.step("lost: counted", function()
    T.eq("lost: one whale", T.st().lost, 1)
    local ev = kills[#kills]
    T.check("lost: reported (not by the crew)", ev and ev.data.calf == true and ev.data.by_player == false)
    T.check("lost: the whaler goes for the next", RT.valid(whaler))
    applyDamageToEntity(whaler, 5000, {type = "kinetic", instigator = T.P()})
end)
T.waitFor("destroyed: home", function() return T.phase() == "home" end, 3)
T.step("destroyed: dock", function()
    T.eq("destroyed: its fate", T.st().whaler_fate, "destroyed")
    c0 = T.credits()
end)
T.dock("Halcyon Rest")
T.talk("Halcyon Rest", {"[SPECIAL] Dr. Marrow: the readings"})
T.step("lost: no bonus", function()
    T.check("lost: she says so", T.msg():find("We lost one", 1, true) ~= nil, T.msg())
    T.eq("lost: 400 only", T.credits() - c0, 400)
end)
T.closeComms()

-- ── Missed ───────────────────────────────────────────────────────────────────
T.step("the pod gone before the survey", function()
    T.jump("intercept")
    WHALES.removePod(T.st().pod)
end)
T.waitFor("missed", function() return T.status() == "done" end, 3)
T.step("missed: outcome", function()
    T.eq("missed: outcome", T.flag("crossing_arc_done"), "missed")
    T.check("missed: not paid", not T.flag("crossing_rewarded"))
    for _, z in ipairs(M_c.ZONES) do T.check("missed: patrols back in " .. z, PROX._suspended_zones[z] == nil) end
end)
T.step("the Magpie lost during the survey", function()
    T.jump("survey")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(0.5)
T.step("lost ship: missed", function()
    T.eq("lost ship: outcome", T.flag("crossing_arc_done"), "missed")
    T.eq("lost ship: done", T.status(), "done")
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.eq("GM hook: the seed", T.rumors("CROSSING_SEED"), 1)
        T.check("GM hook: no pod", T.st().pod == nil)
    end},
    {key = "intercept", phase = "intercept", check = function()
        T.check("GM intercept: accepted replayed", T.flag("crossing_accepted"))
        T.eq("GM intercept: a pod", #pod(), 6)
        T.restart()
        T.eq("next session: intercept again", T.phase(), "intercept")
        T.eq("next session: a fresh pod", #pod(), 6)
    end},
    {key = "survey", phase = "survey", check = function()
        T.check("GM survey: the pod at the meeting point", #pod() == 6)
        T.action("Ship → Pod")
        T.check("GM survey: Ship → Pod", nearestWhaleDist() < 8000)
    end},
    {key = "whaler", phase = "whaler", check = function()
        T.check("GM whaler: the survey replayed", T.st().scanned_adult and T.st().songs >= 2)
        T.check("GM whaler: the whaler", RT.valid(T.st().whaler))
    end},
    {key = "home", phase = "home", check = function()
        T.eq("GM home: objective", RT.objectives.crossing, "Readings to Halcyon")
        T.check("GM home: no pod left", #pod() == 0)
    end},
    {key = "done_recorded", done = true, check = function()
        T.eq("GM recorded: outcome", T.flag("crossing_arc_done"), "recorded")
        T.check("GM recorded: the Records entry", SCIDB.has("crossing_readings"))
    end},
    {key = "done_missed", done = true, check = function()
        T.eq("GM missed: outcome", T.flag("crossing_arc_done"), "missed")
        T.check("GM missed: no Records entry", not SCIDB.has("crossing_readings"))
    end},
})

T.deactivate({
    gone = {"Bone Harvest"},
    check = function()
        T.check("inactive: no briefing", not SCIDB.has("crossing_job"))
        T.check("inactive: no pod", T.st().pod == nil)
        T.eq("inactive: no seed", T.rumors("CROSSING_SEED"), 0)
        for _, z in ipairs(M_c.ZONES) do T.check("inactive: patrols in " .. z, PROX._suspended_zones[z] == nil) end
    end,
})
