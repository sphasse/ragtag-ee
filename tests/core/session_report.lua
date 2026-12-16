-- The end-of-session report (STATS.sessionReportText, GMCONSOLE.showSessionReport): after a session's work (a job
-- done, credits, an achievement, a kill, standing, a new place, an arc finished, one under way, one kept quiet), the
-- report names each and nothing from before the session; the GM's button puts it on every crew console and in the
-- ship log.
-- Not covered: how the message looks on the consoles.

T.suite("core")

local text

local function finishJob()
    local m = T.makeJob("delivery", "Port Vesper")
    JOBS.accept(m, true)
    JOBS.complete(T.activeEntry(m))
end

T.waitFor("the session's snapshot", function() return STATS._s0 ~= nil and STATS._s1 ~= nil end, 10)
T.step("before anything", function()
    text = STATS.sessionReportText()
    T.check("report: there", text ~= nil)
    T.check("report: the session", text:find("END OF SESSION", 1, true) ~= nil, text)
    T.check("report: no jobs yet", text:find("0 done", 1, true) ~= nil, text)
    T.check("report: no story yet", not text:find("STORY", 1, true), text)
    T.check("report: no achievements yet", not text:find("NEW ACHIEVEMENTS", 1, true), text)
end)
T.step("a session's work", function()
    finishJob(); finishJob()
    RT.addCredits(500, "test")
    ACH.award("water_bearer")
    STATS.inc("kills_shroud_raiders", 2)
    RT.addReputation("Independent", 40, "test")
    STATS.regionEntered("Test Reach", true)
    MISSIONS.gmJump("bounty", "done", function() RT.flag("bounty_arc_done", "bounty") end)
    MISSIONS.gmJump("icehaul", "haul")
    MISSIONS.gmJump("fragments", "lisk")   -- kept quiet: the crew hasn't met Lisk
end)
T.wait(1)
T.step("the report", function()
    text = STATS.sessionReportText()
    T.check("jobs: two deliveries", text:find("2 done: delivery 2", 1, true) ~= nil, text)
    T.check("money: the ship's balance and its change", text:find(T.P():getCallSign() .. ": ", 1, true) ~= nil
        and text:find("this session", 1, true) ~= nil, text)
    T.check("achievement: Water Bearer", text:find("* Water Bearer", 1, true) ~= nil, text)
    T.check("kills: Shroud Raiders 2", text:find("shroud raiders 2", 1, true) ~= nil, text)
    -- (The deliveries paid standing too: the change is everything since the session's snapshot.)
    local d = RT.getReputation("Independent") - (STATS._s1.rep.Independent or 0)
    T.check("standing: Independent's change this session", d >= 40 and text:find("Independent +" .. d, 1, true) ~= nil, text)
    T.check("places: the new one", text:find("Test Reach", 1, true) ~= nil, text)
    T.check("story: The Bounty finished, with its outcome", text:find("Finished: The Bounty (bounty)", 1, true) ~= nil, text)
    T.check("story: Ice Haul under way", text:find("Under way: Ice Haul", 1, true) ~= nil, text)
    T.check("story: the Twelve Fragments kept quiet", not text:find("Fragments", 1, true), text)
    -- The GM's button: every console, and the log.
    T.eq("shown: one ship", GMCONSOLE.showSessionReport(), #ARC.alive(RT.players))
    local names = {}
    local f = T.P().components.custom_ship_functions
    for i = 1, #f do names[tostring(f[i].name)] = true end
    for _, pos in ipairs({"helms", "weapons", "engineering", "science", "relay"}) do
        T.check("shown on " .. pos, names["session_report_" .. GMCONSOLE._report_n .. "_" .. pos])
    end
    T.eq("shown: the text", GMCONSOLE.last_report, text)
end)
