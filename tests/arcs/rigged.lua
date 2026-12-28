-- Rigged: the gate (the Lone Survivor over with Sloane caught, the news of his escape heard, then 2 board jobs), the
-- offer (the Sure Thing moored by the Pit's station; docked there, the Pit's channel opens on "You recognize your old
-- nemesis..." and "Talk with Jarek Sloane"; not docked, nothing; his pitch opens on the Finch; declined, it stands),
-- the deal, then the fixed bout three ways: thrown convincingly ("conned": nothing paid, the yacht warps out), a dive
-- that fools nobody ("dived": the pit boss bars the crew too), won anyway (the purse, the Lady Fortune's tip, then
-- his hired guns once out of the ring: destroyed or shaken off, "crossed"); a later session's routing; every GM state;
-- "Disable". Also the Pit booking only a docked crew (tests/world/pit.lua has the rest).
-- Not covered: flying the bout by hand (the ship is teleported in and out of the ring, the hull set), how it looks.

T.arc("rigged")

local M_r = MISSIONS._registry.rigged
local A, pst, cx, cy
local NEWS = "aftermath_survivor_caught"

local function book(slot)
    pst.cooldown = pst.cooldown or {}
    pst.cooldown[A] = nil
    pst.offers[A] = nil
    for _, o in ipairs(PIT.offers(pst, A)) do
        if o.slot == (slot or "easy") then return PIT.signUp(pst, A, o) end
    end
    return false
end
local function enemies() return (pst.bout and pst.bout.enemies) or {} end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("gate: the Lone Survivor not over", function()
    A = T.P()
    pst = T.world("pit")
    cx, cy = PIT.centre()
    VERSE.SURVEY_CREDITS = false
    T.check("gate: no survivor outcome, no arc", not M_r.triggers.requires())
    RT.flag("survivor_arc_done", "destroyed")
    T.check("gate: Sloane dead with the Finch, no arc", not M_r.triggers.requires())
    RT.flag("survivor_arc_done", "caught")
    T.check("gate: caught, the prerequisite met", M_r.triggers.requires())
    T.check("gate: the news not heard yet", T.flag("rigged_heard_at") == nil and not M_r.triggers.custom())
    RT.campaign.rumors_heard = RT.campaign.rumors_heard or {}
    RT.campaign.rumors_heard[NEWS] = true      -- (as AFTERMATH marks it when told)
end)
T.wait(0.5)
local jobs0
T.step("gate: heard, then two board jobs", function()
    T.check("AFTERMATH: heard", AFTERMATH.heard(NEWS))
    jobs0 = RT.shipRecord().jobs_done or 0
    T.eq("gate: when it was heard (board jobs then)", tonumber(T.flag("rigged_heard_at")), jobs0)
    T.check("gate: not yet", not M_r.triggers.custom())
    T.eq("gate: still waiting", T.status(), "inactive")
    RT.shipRecord().jobs_done = jobs0 + 1
    T.check("gate: one job is not enough", not M_r.triggers.custom())
    RT.shipRecord().jobs_done = jobs0 + 2
end)
T.waitFor("gate: the arc starts on its own", function() return T.phase() == "offer" end, 3)

-- ── The offer ────────────────────────────────────────────────────────────────
T.step("offer: the yacht by the station, the rumor", function()
    local y = T.st().yacht
    T.check("offer: the Sure Thing", RT.valid(y) and y:getCallSign() == M_r.YACHT_CS)
    T.check("offer: moored within 2U of the pit boss's station", y and RT.dist(y, T.find(PIT.STATION)) < 2000)
    T.check("offer: it can't be destroyed", y and not y:getCanBeDestroyed())
    T.eq("offer: the hook rumor", T.rumors("RIGGED_HOOK"), 1)
    T.moveNear(PIT.STATION, 3000)
    for _, id in ipairs({"hull_plating", "shield_mk2", "shield_mk3"}) do RT.grantUpgrade(id, "test", A) end
end)
T.talk(PIT.STATION, {})
T.step("offer: not docked, no Sloane", function()
    T.check("undocked: no recognition", not T.msg():find("You recognize", 1, true), T.msg())
    T.check("undocked: no talk with him", not T.hasReply("Talk with Jarek Sloane"))
end)
T.talk(PIT.STATION, {"Talk to the pit boss"})
T.step("the pit boss books only a docked crew", function()
    T.eq("booking: dock first", T.msg(), PIT.DOCK_FIRST)
end)
T.closeComms()
T.dock(PIT.STATION)
T.talk(PIT.STATION, {})
T.step("offer: docked, you recognize him", function()
    T.check("docked: the opening page", T.msg():find("You recognize your old nemesis, Jarek Sloane", 1, true) ~= nil, T.msg())
    T.check("docked: the yacht named", T.msg():find(M_r.YACHT_CS, 1, true) ~= nil)
    T.check("docked: the station's own words after", T.msg():find("You fight, you get paid", 1, true) ~= nil, T.msg())
    T.check("docked: talk with him", T.hasReply("Talk with Jarek Sloane"), table.concat(T.replies(), " | "))
    T.check("docked: the pit boss still there", T.hasReply("Talk to the pit boss"))
end)
T.reply({"Talk with Jarek Sloane"})
T.step("the pitch: the Finch first", function()
    T.check("pitch: opens on the Finch", T.msg():find("Finch", 1, true) ~= nil and T.msg():find("Finch", 1, true) < 80, T.msg())
    T.check("pitch: the yachts' betting", T.msg():find("betting", 1, true) ~= nil)
    T.check("pitch: three times the purse", T.msg():find("three times the purse", 1, true) ~= nil)
    T.check("pitch: what convincing means", T.msg():find(M_r.CONVINCING, 1, true) ~= nil, T.msg())
    T.check("met: his profile", T.flag("rigged_met_sloane") == true and SCIDB.has("sloane_profile"))
end)
T.reply({"How did you get out"})
T.step("how he got out", function() T.check("out: the tokens", T.msg():find("Tokens", 1, true) ~= nil, T.msg()) end)
T.reply({"Back", "Not interested."})
T.step("declined: the offer stands", function()
    T.check("declined: he says so", T.msg():find("offer stands", 1, true) ~= nil, T.msg())
    T.eq("declined: still the offer", T.phase(), "offer")
    T.check("declined: no deal", not T.flag("rigged_accepted"))
end)
T.closeComms()
T.talk(PIT.STATION, {"Talk with Jarek Sloane", "Deal. We'll throw", "No, go back"})
T.step("the deal: second thoughts", function() T.eq("deal: not yet", T.phase(), "offer") end)
T.reply({"Deal. We'll throw", "Deal."})
T.step("the deal", function()
    T.eq("deal: the fix is on", T.phase(), "rigged")
    T.check("deal: saved", T.flag("rigged_accepted") == true)
    T.check("deal: make it convincing, in so many words", T.msg():find("one shield down to zero", 1, true) ~= nil
        and T.msg():find("quarter of your hull", 1, true) ~= nil, T.msg())
    T.eq("deal: the rumor gone", T.rumors("RIGGED_HOOK"), 0)
end)
T.waitFor("deal: the briefing", function() return SCIDB.has("rigged_job") end, 3)
T.closeComms()
T.talk(M_r.YACHT_CS, {})
T.step("the yacht: the same man", function()
    T.check("yacht: the reminder", T.msg():find("Next bout. Remember", 1, true) ~= nil
        and T.msg():find(M_r.CONVINCING, 1, true) ~= nil, T.msg())
end)
T.closeComms()

-- ── Thrown, and it looked good: conned ──────────────────────────────────────
local c0
T.step("conned: booked, into the ring", function()
    c0 = RT.credits(A)
    T.check("conned: booked", book("easy"))
    T.moveTo(cx, cy)
end)
T.waitFor("conned: fighting", function() return T.st().fight_t ~= nil end, 5)
T.step("conned: a shield to zero, a quarter of the hull, then run", function()
    T.eq("conned: the purse noted", T.st().purse, pst.bout and pst.bout.purse)
    T.check("conned: the ship has shields", A:getShieldCount() > 0)
    A:setHull(A:getHullMax() * 0.7)
    A:setShields(0, A:getShieldMax(1) or 0)
end)
T.wait(0.5)
T.step("conned: out of the ring", function() T.moveTo(cx - 20000, cy) end)
T.waitFor("conned: over", function() return T.status() == "done" end, 5)
T.step("conned: he never pays", function()
    T.eq("conned: outcome", T.flag("rigged_arc_done"), "conned")
    T.eq("conned: no credits", RT.credits(A), c0)
    T.check("conned: the pit boss books them again (no bar)", PIT.barredFor(A) == nil)
    T.check("conned: the yacht jumping out", T.st().leaving == true)
    T.check("conned: on a jump drive", T.st().yacht and T.st().yacht:hasJumpDrive())
    T.check("conned: Sloane's profile has a later chapter", SCIDB.get("sloane_profile") ~= nil)
end)
T.waitFor("conned: the yacht gone", function() return not RT.valid(T.st().yacht) end, M_r.LEAVE_SECS + 5)
T.closeComms()

-- ── Thrown badly: dived ──────────────────────────────────────────────────────
T.step("dived: the deal again, booked, in", function()
    A:setHull(A:getHullMax())
    T.jump("rigged")
    T.eq("dived: rigged", T.phase(), "rigged")
    for _, s in ipairs(enemies()) do if RT.valid(s) then s:destroy() end end
    pst.bout = nil
    T.check("dived: booked", book("easy"))
    T.moveTo(cx, cy)
end)
T.waitFor("dived: fighting", function() return T.st().fight_t ~= nil end, 5)
T.step("dived: straight out again", function() T.moveTo(cx - 20000, cy) end)
T.waitFor("dived: over", function() return T.status() == "done" end, 5)
T.step("dived: the pit boss bars them", function()
    T.eq("dived: outcome", T.flag("rigged_arc_done"), "dived")
    local bar = PIT.barredFor(A)
    T.check("dived: barred", bar ~= nil and bar.till > getScenarioTime() + M_r.BAR_SECS - 10)
    T.check("dived: he says why", PIT.whyNot(pst, A) and PIT.whyNot(pst, A):find("dive", 1, true) ~= nil, PIT.whyNot(pst, A))
    T.action("Pit: lift the bar")
    T.check("dived: the GM lifts it", PIT.barredFor(A) == nil)
    T.check("looks good: a shield to zero and a quarter of the hull", M_r.looksGood(0.25, 0))
    T.check("looks good: not with the shields at half", not M_r.looksGood(0.3, 0.5))
    T.check("looks good: not with a tenth of the hull", not M_r.looksGood(0.1, 0))
    T.check("looks good: not untouched", not M_r.looksGood(0, 1))
end)
T.closeComms()

-- ── Won anyway: crossed ──────────────────────────────────────────────────────
local purse
T.step("crossed: the deal again, booked, in", function()
    T.jump("rigged")
    pst.bout = nil
    T.check("crossed: booked", book("easy"))
    purse = pst.bout and pst.bout.purse
    c0 = RT.credits(A)
    T.moveTo(cx, cy)
end)
T.waitFor("crossed: fighting", function() return T.st().fight_t ~= nil end, 5)
T.step("crossed: every opponent down", function()
    for _, s in ipairs(enemies()) do if RT.valid(s) then s:destroy() end end
end)
T.waitFor("crossed: payback", function() return T.phase() == "payback" end, 5)
T.step("crossed: the purse, no tip; the yacht jumps", function()
    T.eq("crossed: the purse only (the syndicate was conned too)", RT.credits(A), c0 + purse)
    T.check("crossed: saved", T.flag("rigged_won") == true)
    T.check("crossed: the yacht jumping out", T.st().leaving == true)
    T.eq("crossed: no enforcers yet", #T.st().guns, 0)
end)
T.wait(1)
T.step("crossed: none near the Pit", function()
    T.eq("crossed: in the ring, none", #T.st().guns, 0)
    T.moveTo(cx - (M_r.PAYBACK_FROM_U - 5) * 1000, cy)
end)
T.wait(1)
T.step("crossed: none inside 20U", function()
    T.eq("crossed: 15U out, none", #T.st().guns, 0)
    T.moveTo(cx - (M_r.PAYBACK_FROM_U + 5) * 1000, cy)
end)
T.waitFor("crossed: the Lady Fortune's enforcers", function() return #T.st().guns > 0 end, 5)
T.step("crossed: they come for the Magpie, under a jammer", function()
    for _, g in ipairs(T.st().guns) do
        T.check("enforcers: near", RT.dist(g, A) < (M_r.PAYBACK_U + 1) * 1000)
        T.check("enforcers: hostile", g:isEnemy(A))
    end
    T.check("enforcers: the objective", RT.objectives.rigged ~= nil)
    local j = T.st().jammer
    T.check("jammer: dropped on them", RT.valid(j) and RT.dist(j, A) < 1000)
    T.check("jammer: can't be destroyed", j and j.components.hull and j.components.hull.allow_destruction == false)
    for _, g in ipairs(T.st().guns) do applyDamageToEntity(g, 100000, {type = "kinetic", instigator = A}) end
end)
T.waitFor("crossed: over", function() return T.status() == "done" end, 5)
T.waitFor("crossed: the achievement", function() return ACH.has("not_for_sale") end, 8)
T.step("crossed: done", function()
    T.eq("crossed: outcome", T.flag("rigged_arc_done"), "crossed")
    T.check("crossed: the jammer gone with them", not RT.valid(T.st().jammer))
    T.check("crossed: no objective", RT.objectives.rigged == nil)
end)
T.closeComms()

-- Shaken off instead.
T.step("shaken off: the enforcers come", function()
    T.jump("payback")
    T.moveTo(cx - 25000, cy)
end)
T.waitFor("shaken off: enforcers", function() return #T.st().guns > 0 end, 5)
T.step("shaken off: out of the jammer's reach", function() T.moveTo(cx - 25000 - (M_r.JAMMER_U + 2) * 1000, cy) end)
T.waitFor("shaken off: the jammer shuts down", function() return not RT.valid(T.st().jammer) end, 3)
T.step("shaken off: still hunted", function()
    T.eq("shaken off: still payback", T.phase(), "payback")
    T.moveTo(cx - 25000 - (M_r.SHOOK_U + 10) * 1000, cy)
end)
T.waitFor("shaken off: over", function() return T.status() == "done" end, 5)
T.step("shaken off: crossed", function() T.eq("shaken off: outcome", T.flag("rigged_arc_done"), "crossed") end)

-- ── A later session ──────────────────────────────────────────────────────────
T.step("later session: the deal stands", function()
    T.jump("rigged")
    T.restart()
    T.eq("later: back in the fix", T.phase(), "rigged")
    T.jump("payback")
    T.restart()
    T.eq("later: won, the guns still to come", T.phase(), "payback")
end)

-- ── GM ───────────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "offer", phase = "offer", check = function()
        T.check("GM offer: the yacht", RT.valid(T.st().yacht))
        T.check("GM offer: no deal", not T.flag("rigged_accepted"))
    end},
    {key = "rigged", phase = "rigged", check = function()
        T.check("GM rigged: the deal replayed", T.flag("rigged_accepted") == true)
    end},
    {key = "payback", phase = "payback", check = function()
        T.check("GM payback: won replayed", T.flag("rigged_won") == true)
        T.action("Enforcers now")
        T.check("GM payback: Guns now", #ARC.alive(T.st().guns) > 0)
    end},
    {key = "done_conned", done = true, check = function()
        T.eq("GM conned", T.flag("rigged_arc_done"), "conned")
    end},
    {key = "done_dived", done = true, check = function()
        T.eq("GM dived", T.flag("rigged_arc_done"), "dived")
    end},
    {key = "done_crossed", done = true, check = function()
        T.eq("GM crossed", T.flag("rigged_arc_done"), "crossed")
        T.check("GM crossed: no guns left", #ARC.alive(T.st().guns) == 0)
    end},
    {key = "done_lost", done = true, check = function()
        T.eq("GM lost", T.flag("rigged_arc_done"), "lost")
    end},
})

T.deactivate({
    gone = {M_r.YACHT_CS},
    keep_flags = {"rigged_heard_at"},
    check = function()
        T.check("inactive: no yacht", T.st().yacht == nil)
        T.eq("inactive: no rumor", T.rumors("RIGGED_HOOK"), 0)
        T.check("inactive: no briefing", not SCIDB.has("rigged_job"))
    end,
})
