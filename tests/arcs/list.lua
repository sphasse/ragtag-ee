-- The List: the gate (the Boneyard over), the hook rumor (it sets the objective), Sauvola's two pages at
-- Lastchance, the first job; scans recorded from the Magpie's real scan state (new registries only, up to
-- the budget, the Kittiwake always, nothing that is not a Maw registry); the report (paid, saved to her list,
-- the job closed, the offer reopening later); a second job where a ship already on the list pays nothing;
-- the Kittiwake reported: "Can you bring them back?" (done "found"); the verse's Kittiwake on the far side;
-- a job in hand surviving a new session; every GM state and "-> Inactive".
-- Not covered: flying to the Maw and scanning by hand (scan states are set directly), the reopen timer's
-- random length (moved back).

T.arc("list")

local M_l = MISSIONS._registry.list
local c0
local made = {}

local function hollowAt(reg, dx)
    local x, y = T.P():getPosition()
    local s = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(x + (dx or 3000), y + 3000)
    s:orderIdle()
    HOLLOW.dress(s, reg)
    made[#made + 1] = s
    return s
end
local function scan(s) s:setScanStateByFaction(T.P():getFaction(), "fullscan") end
local function has(list, x) for _, v in ipairs(list or {}) do if v == x then return true end end return false end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("boneyard_arc_done")
    T.check("gate: closed before the Boneyard", not M_l.triggers.requires())
    RT.flag("boneyard_arc_done", true)
    T.check("gate: the Boneyard over opens it", M_l.triggers.requires())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- ── The verse: the Maw's registries ─────────────────────────────────────────
T.step("the Kittiwake is out there", function()
    local k = T.find("PSC-0417")
    T.check("Kittiwake: in the verse", k ~= nil)
    if k then
        local x, y = k:getPosition()
        T.check("Kittiwake: the far side of the Maw", math.abs(x - 170000) < 2000 and math.abs(y - 136000) < 2000, x .. "," .. y)
        T.eq("Kittiwake: Hollow", k:getFaction(), "Hollow")
        T.eq("Kittiwake: its registry", HOLLOW.registryOf(k), "PSC-0417")
    end
    T.check("garrisons: registries", T.find(HOLLOW.GARRISON[1]) ~= nil)
end)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: phase", T.phase(), "hook")
    T.eq("hook: three rumors", T.rumors("LIST_HOOK"), 3)
    local r
    for _, x in ipairs(RUMORS._injected) do if x.category == "LIST_HOOK" then r = x end end
    T.eq("hook: the lead tier (mixed in, not every ask)", r.priority, RUMORS.LEAD_PRIORITY)
    local c = RUMORS.chances("Independent")
    local p = 0
    for _, x in ipairs(RUMORS._injected) do if x.category == "LIST_HOOK" then p = p + (c[x.id] or 0) end end
    T.check("hook: most asks at an Independent port (the lead tier weighs 21), not every one", p > 0.35 and p < 0.8, p)
    r.on_heard()
    T.eq("hook: hearing it sets the objective", RT.objectives.list, "Lastchance: Sauvola")
end)
T.dock("Lastchance Outpost")
T.talk("Lastchance Outpost", {"[SPECIAL] The stationmaster's list"})
T.step("page 1: the Kittiwake", function()
    T.check("p1: she introduces herself", T.msg():find("Marit Sauvola. I run Lastchance", 1, true) ~= nil, T.msg())
    T.check("p1: her parents' ship", T.msg():find("Kittiwake", 1, true) ~= nil, T.msg())
    T.check("p1: the registry", T.msg():find("PSC-0417", 1, true) ~= nil, T.msg())
end)
T.reply({"Go on."})
T.step("page 2: the terms", function()
    T.eq("p2: a hundred a ship (raised, playtest 2026-12-20)", M_l.PAY_EACH, 100)
    T.check("p2: a hundred a ship", T.msg():find("100 credits for every Maw ship", 1, true) ~= nil, T.msg())
    T.check("p2: everything she has, 400", T.msg():find("everything I've put by: 400 credits", 1, true) ~= nil, T.msg())
    T.check("p2: she asks", T.msg():find("Please.", 1, true) ~= nil, T.msg())
end)
T.reply({"Not right now."})
T.step("not right now: still the hook", function() T.eq("decline: hook", T.phase(), "hook") end)
T.talk("Lastchance Outpost", {"[SPECIAL] The stationmaster's list", "Go on.", "We'll do it."})
T.step("listing: the first job", function()
    T.eq("job: phase", T.phase(), "listing")
    T.check("job: met", T.flag("list_met"))
    T.check("job: the profile", T.flag("list_met_sauvola"))
    T.eq("job: in hand, empty", T.flag("list_job"), "")
    T.eq("job: the rumor gone", T.rumors("LIST_HOOK"), 0)
    T.eq("job: objective", RT.objectives.list, "Scan Hollow ships")
    T.check("job: nothing to report yet", not T.hasReply("[SPECIAL] Report to Sauvola"))
end)
T.waitFor("job: the briefing entry", function() return SCIDB._entries["list_job"] ~= nil end, 4)
T.closeComms()

-- ── Scans ────────────────────────────────────────────────────────────────────
T.step("five new ships and a stranger, scanned", function()
    T.moveTo(-300000, 300000)   -- empty space, away from Lastchance's guns
    for i = 1, 5 do scan(hollowAt(HOLLOW.POOL[i], i * 1500)) end
    scan(hollowAt("PSC-9999", 9000))          -- not one of the Maw's registries
    hollowAt(HOLLOW.POOL[6], 10500)             -- not scanned
end)
T.wait(2)
T.step("recorded: four, the budget", function()
    local job = M_l.job()
    T.eq("scans: four recorded", #job, 4)
    T.check("scans: the first", has(job, HOLLOW.POOL[1]))
    T.check("scans: not the fifth (over budget)", not has(job, HOLLOW.POOL[5]))
    T.check("scans: not a stranger", not has(job, "PSC-9999"))
    T.check("scans: not an unscanned ship", not has(job, HOLLOW.POOL[6]))
    T.eq("scans: objective", RT.objectives.list, "Report to Sauvola")
    c0 = T.credits()
end)
T.dock("Lastchance Outpost")
T.talk("Lastchance Outpost", {"[SPECIAL] Report to Sauvola"})
T.step("reported", function()
    T.eq("report: +400 (four at 100)", T.credits() - c0, 400)
    T.check("report: her line", T.msg():find("400 credits. It's all I have.", 1, true) ~= nil, T.msg())
    T.eq("report: four on her list", #M_l.paid(), 4)
    T.check("report: the job closed", T.flag("list_job") == nil)
    T.check("report: no offer yet", not T.st().open)
    T.check("report: reopens later", T.st().reopen_at and T.st().reopen_at > T.now() + M_l.REOPEN_MIN - 5)
    T.check("report: still listing", T.phase() == "listing")
    T.check("report: no objective", RT.objectives.list == nil)
    T.st().reopen_at = T.now()
end)
T.closeComms()
T.waitFor("she has the money again", function() return T.st().open end, 3)
T.talk("Lastchance Outpost", {"[SPECIAL] Sauvola's list", "We'll do it."})
T.step("the second job", function()
    T.eq("second: in hand", T.flag("list_job"), "")
    T.moveTo(-300000, 300000)
    scan(made[1])                               -- already on her list
    scan(hollowAt(HOLLOW.POOL[5], 4000))        -- the fifth is new now
end)
T.wait(2)
T.step("only new ships", function()
    local job = M_l.job()
    T.check("second: not the paid one", not has(job, HOLLOW.POOL[1]))
    T.check("second: the new one", has(job, HOLLOW.POOL[5]))
    -- A ship the Lullaby woke (the Maw arc) is scanned for everyone: not the list's work.
    local woke = hollowAt(HOLLOW.POOL[7], 6000)
    HOLLOW.wakeName(woke)
    scan(woke)
end)
T.wait(2)
T.step("not a woken ship", function()
    T.check("woken: not recorded", not has(M_l.job(), HOLLOW.POOL[7]))
    T.restart()
    T.eq("next session: listing", T.phase(), "listing")
    T.check("next session: the job kept", has(M_l.job(), HOLLOW.POOL[5]))
end)

-- ── The Kittiwake ────────────────────────────────────────────────────────────
T.step("the Kittiwake, scanned", function()
    T.action("Ship → Kittiwake")
    local k = T.find("PSC-0417")
    scan(k)
end)
T.wait(2)
T.step("the Kittiwake recorded", function()
    T.check("Kittiwake: recorded", has(M_l.job(), "PSC-0417"))
    T.eq("Kittiwake: objective", RT.objectives.list, "Tell Sauvola")
    c0 = T.credits()
end)
T.dock("Lastchance Outpost")
T.talk("Lastchance Outpost", {"[SPECIAL] Report to Sauvola"})
T.step("reported with the Kittiwake", function()
    T.eq("Kittiwake: paid for both", T.credits() - c0, 2 * M_l.PAY_EACH)
    T.check("Kittiwake: one more", T.hasReply("There's one more."))
end)
T.reply({"There's one more."})
T.step("found", function()
    T.check("found: the ask", T.msg():find("Can you bring them back?", 1, true) ~= nil, T.msg())
    T.eq("found: outcome", T.flag("list_arc_done"), "found")
    T.eq("found: done", T.status(), "done")
    T.check("found: on her list", has(M_l.paid(), "PSC-0417"))
end)
T.closeComms()
T.waitFor("achievement: Next of Kin", function() return ACH.has("next_of_kin") end, 7)
T.step("tidy up", function() for _, s in ipairs(made) do if s:isValid() then s:destroy() end end end)

-- The Pale Sun woke while the List was still open: at the next docking at Lastchance Sauvola hails the crew,
-- thanks them (her parents home, or the Kittiwake gone) and pays for the job in hand. The List ends.
T.step("the Pale Sun awake, a job in hand", function()
    T.jump("listing")
    T.action("Record Kittiwake")                 -- woken, and scanned with the rest
    M_l.record(HOLLOW.POOL[8])
    T.eq("awake: two on the job", #M_l.job(), 2)
    T.moveTo(-300000, 300000)
    RT.flag("maw_arc_done", "liberation")
end)
T.waitFor("awake: the objective sends the crew to her", function() return RT.objectives.list == "Lastchance: Sauvola" end, 3)
T.step("awake: no report button, she hails", function() c0 = T.credits() end)
T.dock("Lastchance Outpost")
T.talk("Lastchance Outpost", {})
T.step("awake: nothing to press", function()
    T.check("awake: no report reply", not T.hasReply("[SPECIAL] Report to Sauvola"), table.concat(T.replies(), " | "))
end)
T.closeComms()
T.waitFor("awake: thanked", function() return T.status() == "done" end, 40)
T.step("awake: thanked and paid", function()
    T.eq("awake: outcome", T.flag("list_arc_done"), "thanked")
    T.eq("awake: paid for the job", T.credits() - c0, 2 * M_l.PAY_EACH)
    T.check("awake: on her list", has(M_l.paid(), "PSC-0417") and has(M_l.paid(), HOLLOW.POOL[8]))
    T.check("awake: the job closed", T.flag("list_job") == nil)
    T.check("awake: no objective", RT.objectives.list == nil)
    local t = M_l.thanksText(100)
    T.check("awake: her parents home", t:find("The Kittiwake docked", 1, true) ~= nil, t)
    T.check("awake: thank you", t:find("Thank you, all of you", 1, true) ~= nil, t)
    T.check("awake: the pay", t:find("100 credits", 1, true) ~= nil, t)
end)

-- No job in hand, and the Kittiwake destroyed in the run: her grief, nothing owed.
T.step("the Pale Sun awake, the Kittiwake lost", function()
    T.jump("listing")
    RT.clearFlag("list_job")
    RT.flag("maw_kittiwake_lost", true)
    T.moveTo(-300000, 300000)
    c0 = T.credits()
end)
T.dock("Lastchance Outpost")
T.waitFor("lost: thanked", function() return T.status() == "done" end, 40)
T.step("lost: thanked, nothing owed", function()
    T.eq("lost: outcome", T.flag("list_arc_done"), "thanked")
    T.eq("lost: no pay", T.credits(), c0)
    local t = M_l.thanksText(0)
    T.check("lost: PSC-0417 isn't there", t:find("PSC-0417 isn't there", 1, true) ~= nil, t)
    T.check("lost: thank you for looking", t:find("Thank you. For looking.", 1, true) ~= nil, t)
    T.check("lost: no money line", t:find("credits", 1, true) == nil, t)
    RT.clearFlag("maw_kittiwake_lost")
    RT.clearFlag("maw_arc_done")
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.eq("GM hook: the rumors", T.rumors("LIST_HOOK"), 3)
        T.check("GM hook: no list", T.flag("list_paid") == nil)
    end},
    {key = "listing", phase = "listing", check = function()
        T.check("GM listing: met", T.flag("list_met"))
        T.eq("GM listing: a job in hand", T.flag("list_job"), "")
        T.action("Record Kittiwake")
        T.check("GM listing: Record Kittiwake", has(M_l.job(), "PSC-0417"))
    end},
    {key = "done_found", done = true, check = function()
        T.eq("GM found: outcome", T.flag("list_arc_done"), "found")
        T.restart()
        T.eq("next session: done", T.status(), "done")
    end},
    {key = "done_thanked", done = true, check = function()
        T.eq("GM thanked: outcome", T.flag("list_arc_done"), "thanked")
    end},
})

T.deactivate({
    check = function()
        T.check("inactive: no briefing", SCIDB._entries["list_job"] == nil)
        T.eq("inactive: no rumor", T.rumors("LIST_HOOK"), 0)
    end,
})
