-- Repo (the Customs Cutter): the gate (Rezkov over + 1,000 cr of upgrades), the seed rumors (the lead sets the
-- objective), docking at Halcyon Rest springs it (the mayday), the cutter towing the Grey Heron towards
-- Arbiter (slow, a beam, the orbit, a hidden jammer riding with it), its escort on the Magpie, the cutter
-- turning to fight within ENGAGE_U and towing on past DISENGAGE_U, disabling it (impulse hacked, or shot
-- out) frees her (2,500 cr, Independent +150), destroying it kills her crew, reaching Arbiter seizes her,
-- the Magpie lost, every GM state and "-> Inactive".
-- Not covered: a real fight, the tow at speed (the Grey Heron follows by the engine's orbit, as TOW).

T.arc("repo")

local M_c = MISSIONS._registry.repo
local c0, ind0, saved_upgrades

local function halcyon() return T.find("Halcyon Rest") end
local function arbiter() return T.find("Concord Station Arbiter") end
local function cutter() return T.st().cutter end
local function escort() return T.st().escort end
local function heron() return T.st().freighter end
local function seedWith(text)
    for _, r in ipairs(RUMORS._injected or {}) do
        if r.category == "REPO_SEED" and r.text:find(text, 1, true) then return r end
    end
end
local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function nearCutter(u)
    local cx, cy = cutter():getPosition()
    T.moveTo(cx + u * 1000, cy)
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate: Rezkov not over", function()
    T.check("ports: Halcyon Rest and Arbiter exist", halcyon() ~= nil and arbiter() ~= nil)
    saved_upgrades = RT.campaign.upgrades
    RT.campaign.upgrades = {}
    RT.clearFlag("rezkov_arc_done")
    RT.clearFlag("rezkov_declined")
    T.check("gate: closed before Rezkov", not M_c.triggers.requires())
    RT.flag("rezkov_arc_done", "data_delivered")
    T.check("gate: Rezkov over", M_c.triggers.requires())
    RT.campaign.upgrades = {"hull_plating", "shield_mk2", "forward_beams"}   -- 750: short of 1,000
end)
T.wait(1)
T.step("upgrades short", function()
    T.eq("gate: waiting for 1,000 cr of upgrades", T.status(), "inactive")
    RT.campaign.upgrades = {"hull_plating", "shield_mk2", "forward_beams", "beam_coils"}
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)
T.step("upgrades back", function() RT.campaign.upgrades = saved_upgrades or {} end)

-- ── Hook: the seed rumors ────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: phase", T.phase(), "hook")
    T.eq("hook: three seed rumors", T.rumors("REPO_SEED"), 3)
    T.check("hook: no objective until the lead is heard", RT.objectives.repo == nil)
    local r = seedWith("Halcyon Rest has been picking up maydays")
    T.check("hook: the lead rumor", r ~= nil)
    T.eq("hook: Independent ports only", r and r.faction, "Independent")
    T.eq("hook: the seed tier", r and r.priority, 2)
    r.on_heard()
    T.eq("hook: hearing it sets the objective", RT.objectives.repo, "Halcyon Rest")
    T.check("hook: no cutter yet", cutter() == nil)
end)

-- ── Docking at Halcyon springs it ────────────────────────────────────────────
T.dock("Halcyon Rest")
T.waitFor("sprung: docked at Halcyon", function() return T.phase() == "chase" end, 3)
T.step("the chase", function()
    T.check("chase: sprung", T.flag("repo_sprung"))
    T.eq("chase: seeds gone", T.rumors("REPO_SEED"), 0)
    T.eq("chase: objective", RT.objectives.repo, "Stop the cutter")
    T.check("chase: Arbiter Line patrols held off", PROX._suspended_zones["the Arbiter Line"] ~= nil)
    local c, e, f = cutter(), escort(), heron()
    T.check("cutter: out", c ~= nil and c:isValid())
    T.eq("cutter: the heavy", c:getTypeName(), M_c.CUTTER)
    T.eq("cutter: named", c:getCallSign(), M_c.CUTTER_CS)
    T.eq("cutter: Concord Hostile", c:getFaction(), "Concord Hostile")
    T.eq("cutter: towing slowly", c:getImpulseMaxSpeed(), M_c.TOW_SPEED)
    T.check("cutter: slower than the Magpie", c:getImpulseMaxSpeed() < T.P():getImpulseMaxSpeed())
    T.eq("cutter: heading for Arbiter, blind", c:getOrder(), "Fly towards (ignore all)")
    T.check("cutter: about 10U out of Halcyon", math.abs(dist(c, halcyon()) - M_c.START_U * 1000) < 1500,
        string.format("%.0f", dist(c, halcyon())))
    T.check("cutter: closer to Arbiter than Halcyon is", dist(c, arbiter()) < dist(halcyon(), arbiter()))
    T.eq("escort: the Phobos", e:getTypeName(), M_c.ESCORT)
    T.eq("escort: on the Magpie", e:getOrderTarget(), T.P())
    T.check("Heron: under tow (orbit on the cutter)", f.components.orbit ~= nil and f.components.orbit.target == c)
    T.check("Heron: the tow beam", T.st().beam ~= nil and T.st().beam:isValid())
    T.check("Heron: can't be destroyed", not f:getCanBeDestroyed())
    T.check("no jammer: boarding is what keeps the crew from running", T.st().jammer == nil)
end)
T.waitFor("the mayday", function() return T.st().hailed end, 5)
T.step("the dockmaster's mayday", function()
    T.check("mayday: the Grey Heron", T.msg():find("just seized the Grey Heron", 1, true) ~= nil, T.msg())
    T.check("mayday: engines, not hull", T.msg():find("Its engines, not its hull", 1, true) ~= nil, T.msg())
end)
T.waitFor("chase: the briefing entry", function() return SCIDB._entries["repo_brief"] ~= nil end, 4)
T.closeComms()

-- ── Closing in: the cutter turns to fight; backing off, it tows on ───────────
T.step("close in", function() nearCutter(M_c.ENGAGE_U - 2) end)
T.wait(1)
T.step("engaged", function()
    T.check("engaged: fighting", T.st().engaged)
    T.eq("engaged: on the Magpie", cutter():getOrderTarget(), T.P())
    nearCutter(M_c.DISENGAGE_U + 3)
end)
T.wait(1)
T.step("backed off", function()
    T.check("backed off: towing on", not T.st().engaged)
    T.eq("backed off: for Arbiter again", cutter():getOrder(), "Fly towards (ignore all)")
    c0, ind0 = T.credits(), T.rep("Independent")
    cutter():setSystemHackedLevel("impulse", 1.0)   -- Relay hacks its engines
end)
T.closeComms()
T.waitFor("surrendered", function() return T.st().disabled end, 3)
T.step("surrendered: board it", function()
    T.eq("surrendered: still the chase", T.phase(), "chase")
    T.check("surrendered: Concord, stopped", cutter():getFaction() == "Concord" and cutter():getImpulseMaxSpeed() == 0)
    T.check("surrendered: dockable", cutter().components.docking_bay ~= nil)
    T.check("surrendered: the Heron still on the tow", heron().components.orbit ~= nil)
    T.eq("surrendered: objective", RT.objectives.repo, "Board the cutter")
    T.check("surrendered: the escort stands down", escort():getFaction() == "Concord")
    T.eq("surrendered: no pay yet", T.credits(), c0)
end)
T.closeComms()
T.dock(cutter)
T.waitFor("boarded: the crew aboard the Magpie", function() return T.st().rescued end, 3)
T.step("boarded", function()
    T.check("boarded: off the tow", heron().components.orbit == nil)
    T.check("boarded: the Heron dockable", heron().components.docking_bay ~= nil)
    T.eq("boarded: objective", RT.objectives.repo, "Dock: the Grey Heron")
    T.eq("boarded: still no pay", T.credits(), c0)
    T.eq("boarded: still the chase", T.phase(), "chase")
end)
T.closeComms()   -- the cutter's "Take them": the captain's hail gets through once comms are free
T.waitFor("boarded: her captain asks to be taken to the Heron", function() return T.st().asked end, 6)
T.step("the captain's request", function()
    T.check("ask: dock with the Heron", T.msg():find("Dock with the Heron and we'll take her back ourselves", 1, true) ~= nil, T.msg())
end)
T.closeComms()
T.dock(heron)
T.waitFor("freed", function() return T.status() == "done" end, 3)
T.step("freed", function()
    T.eq("freed: outcome", T.flag("repo_arc_done"), "freed")
    T.eq("freed: 500 from her crew", T.credits() - c0, M_c.PAY)
    T.eq("freed: 500", M_c.PAY, 500)
    T.eq("freed: Independent +150", T.rep("Independent") - ind0, M_c.REP)
    T.check("freed: her captain pays", T.msg():find("500 credits, out of our own pockets", 1, true) ~= nil, T.msg())
    T.check("freed: the Heron heads home", heron():getOrderTarget() == halcyon(), heron():getOrder())
    T.check("freed: Arbiter Line patrols back", PROX._suspended_zones["the Arbiter Line"] == nil)
    T.check("freed: no objective", RT.objectives.repo == nil)
    local gone_in
    for _, t in ipairs(RT.timers) do if t.name == "heron_home" then gone_in = t.at - getScenarioTime() end end
    T.check("freed: the Heron flies on for 5 minutes, then goes", gone_in and math.abs(gone_in - 300) < 3, tostring(gone_in))
    T.check("freed: still flying now", RT.valid(heron()))
end)
T.closeComms()
T.waitFor("achievement: Repossessed", function() return ACH.has("repossessed") end, 7)
T.step("news", function() T.eq("news: one line", T.rumors("REPO_DONE"), 1) end)

-- ── Shot out instead of hacked ───────────────────────────────────────────────
T.step("chase again, shoot its engines out", function()
    T.jump("chase")
    cutter():setSystemHealth("impulse", 0.05)
end)
T.waitFor("shot out: surrendered", function() return T.st().disabled end, 3)
T.dock(cutter)
T.waitFor("shot out: boarded", function() return T.st().rescued end, 3)
T.step("boarded: the cutter no longer matters", function() cutter():destroy() end)
T.wait(1)
T.step("still going after the cutter is gone", function()
    T.eq("boarded: not killed (they're aboard the Magpie)", T.phase(), "chase")
end)
T.closeComms()
T.dock(heron)
T.waitFor("freed again", function() return T.status() == "done" end, 3)
T.step("freed by shooting", function()
    T.eq("shot out: freed", T.flag("repo_arc_done"), "freed")
    T.check("shot out: paid once", T.flag("repo_rewarded"))
end)
T.closeComms()

-- ── The cutter destroyed before it is boarded: the crew with it ──────────────
T.step("chase, disable it, then destroy it before boarding", function()
    T.jump("chase")
    T.action("Disable cutter")
end)
T.waitFor("disabled", function() return T.st().disabled end, 3)
T.step("destroy it", function() cutter():destroy() end)
T.waitFor("killed", function() return T.status() == "done" end, 3)
T.step("killed", function()
    T.eq("killed: outcome", T.flag("repo_arc_done"), "killed")
    T.eq("killed: the news", T.rumors("REPO_DONE"), 1)
end)

-- ── Reaching Arbiter ─────────────────────────────────────────────────────────
T.step("chase, the cutter at Arbiter", function()
    T.jump("chase")
    local ax, ay = arbiter():getPosition()
    cutter():setPosition(ax + 3000, ay)
end)
T.waitFor("seized", function() return T.status() == "done" end, 3)
T.step("seized", function()
    T.eq("seized: outcome", T.flag("repo_arc_done"), "seized")
end)

-- ── The Magpie lost ──────────────────────────────────────────────────────────
T.step("chase, then the Magpie is lost", function()
    T.jump("chase")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("lost", function()
    T.eq("lost: outcome", T.flag("repo_arc_done"), "lost")
    T.eq("lost: done", T.status(), "done")
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.eq("GM hook: the seeds again", T.rumors("REPO_SEED"), 3)
        T.check("GM hook: no cutter", cutter() == nil)
        T.moveNear("Halcyon Rest", 6000)
    end},
    {key = "chase", phase = "chase", check = function()
        T.check("GM chase: sprung", T.flag("repo_sprung"))
        T.check("GM chase: the cutter", cutter() ~= nil and cutter():isValid())
        T.action("Ship → Cutter")
        T.check("GM chase: Ship → Cutter", dist(T.P(), cutter()) < 6000)
        T.restart()
        T.eq("next session: back to the hook, sprung again at Halcyon", T.phase(), "hook")
        T.check("next session: no cutter until then", cutter() == nil)
    end},
    {key = "done_freed", done = true, check = function()
        T.eq("GM freed: outcome", T.flag("repo_arc_done"), "freed")
    end},
    {key = "done_killed", done = true, check = function()
        T.eq("GM killed: outcome", T.flag("repo_arc_done"), "killed")
    end},
    {key = "done_seized", done = true, check = function()
        T.eq("GM seized: outcome", T.flag("repo_arc_done"), "seized")
    end},
    {key = "done_lost", done = true, check = function()
        T.eq("GM lost: outcome", T.flag("repo_arc_done"), "lost")
        T.restart()
        T.eq("next session: done", T.status(), "done")
    end},
})

T.deactivate({
    check = function()
        T.check("inactive: no briefing", SCIDB._entries["repo_brief"] == nil)
        T.eq("inactive: no seeds", T.rumors("REPO_SEED"), 0)
        T.check("inactive: no cutter or jammer", cutter() == nil and T.st().jammer == nil)
        T.check("inactive: Arbiter Line patrols back", PROX._suspended_zones["the Arbiter Line"] == nil)
    end,
})
