-- The Raider Captain: the gate (The Claim Jumper over, then two board jobs), the seed rumors, Sister Aud's two pages
-- at Saint Brennan's (how the Mission knows his name follows The Lamplighter's outcome), the Gallows Bird and its
-- wing of three in the heart of the Shroud (Shroud Raiders; ambient Shroud patrols suspended), found within 8U (they
-- attack), cannot be destroyed, strikes at a third of its hull (the wing runs), boarding, Blackwater's offer, both
-- drops (Saint Brennan's: 3,000 cr, Independent +150; Blackwater: 3,500 cr, Corsairs +200, Independent -100), the
-- Magpie lost with him aboard, every GM state and "-> Inactive".
-- Not covered: a real fight (hull is set), a real dock (forced).

T.arc("dunmore")

local M_d = MISSIONS._registry.dunmore
local c0, ind0, cor0

local function flagship() return T.st().flag end
local function finishJob()
    local m = T.makeJob("delivery", "Port Vesper")
    JOBS.accept(m, true)
    JOBS.complete(T.activeEntry(m))
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("dunmore_jobs_base")
    RT.clearFlag("claimjumper_arc_done")
    T.check("gate: closed before The Claim Jumper is over", not M_d.triggers.requires())
    RT.flag("claimjumper_arc_done", "sold")
    T.check("gate: open", M_d.triggers.requires())
    finishJob()
    T.check("gate: one job is not enough", not M_d.triggers.custom())
    finishJob()
    T.check("gate: open after two", M_d.triggers.custom())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: three seeds", T.rumors("DUNMORE_SEED"), 3)
    RT.flag("lamplighter_arc_done", "bounty")
end)
T.dock("Saint Brennan's Mission")
T.talk("Saint Brennan's Mission", {"[SPECIAL] Warrant: Cass Dunmore"})
T.step("page 1", function()
    T.check("p1: the warrant", T.msg():find("WARRANT: CASS DUNMORE", 1, true) ~= nil, T.msg())
    T.check("p1: Corran named him (The Lamplighter: bounty)", T.msg():find("Petra Corran named him", 1, true) ~= nil, T.msg())
    T.check("p1: the pay", T.msg():find("3,000 credits", 1, true) ~= nil, T.msg())
end)
T.reply({"Where is he?"})
T.step("page 2", function()
    T.check("p2: he strikes", T.msg():find("strike his colours", 1, true) ~= nil, T.msg())
end)
T.reply({"We'll take it."})
T.step("the hunt", function()
    T.eq("hunt: phase", T.phase(), "hunt")
    T.eq("hunt: objective", RT.objectives.dunmore, "Find Gallows Bird")
    T.check("hunt: the warrant entry", SCIDB.has("dunmore_notice"))
    T.check("hunt: the Gallows Bird", RT.valid(flagship()))
    T.eq("hunt: Shroud Raiders", flagship():getFaction(), "Shroud Raiders")
    T.eq("hunt: a wing of three", #ARC.alive(T.st().wing), 3)
    T.check("hunt: the Shroud's patrols suspended", PROX._suspended_zones["the Shroud"])
    local x, y = flagship():getPosition()
    T.check("hunt: in the Shroud's heart", math.sqrt((x / 1000 - 68) ^ 2 + (y / 1000 + 8) ^ 2) < 15)
end)
T.closeComms()
T.step("close in", function()
    T.undock()
    local x, y = flagship():getPosition()
    T.moveTo(x + 6000, y)
end)
T.waitFor("found within 8U", function() return T.st().found end, 3)
T.step("they attack", function()
    T.eq("found: objective", RT.objectives.dunmore, "Beat Gallows Bird")
    T.eq("found: the flagship attacks", flagship():getOrder(), "Attack")
    T.eq("found: the wing attacks", T.st().wing[1]:getOrder(), "Attack")
    for _, w in ipairs(T.st().wing) do w:orderIdle(); w:setPosition(-300000, -300000) end
    flagship():orderIdle()
    -- Cannot be destroyed; broken past a third, he strikes.
    flagship():setHull(1)
    local x, y = flagship():getPosition()
    flagship():takeDamage(2000, "kinetic", x, y)
end)
T.waitFor("he strikes", function() return T.st().struck end, 3)
T.step("struck", function()
    T.check("struck: still there", RT.valid(flagship()))
    T.eq("struck: nobody's enemy", flagship():getFaction(), "Independent")
    T.eq("struck: objective", RT.objectives.dunmore, "Dock: Gallows Bird")
    T.eq("struck: the wing runs", T.st().wing[1]:getOrder(), "Fly towards")
end)
T.dock(function() return T.st().flag end)
T.waitFor("boarded", function() return T.phase() == "deliver" end, 3)
T.step("deliver", function()
    T.check("deliver: patrols back in the Shroud", not PROX._suspended_zones["the Shroud"])
    T.eq("deliver: objective", RT.objectives.dunmore, "Deliver Dunmore")
end)
T.waitFor("Blackwater's offer", function() return T.flag("dunmore_offered") end, 8)
T.step("the offer", function() T.check("offer: entry", SCIDB.has("dunmore_offer")) end)

-- ── Saint Brennan's ──────────────────────────────────────────────────────────
T.dock("Saint Brennan's Mission")
T.step("before", function() c0, ind0 = T.credits(), T.rep("Independent") end)
T.talk("Saint Brennan's Mission", {"Hand Dunmore to the Mission", "Yes, hand him over."})
T.step("justice", function()
    T.eq("justice: +3,000", T.credits() - c0, 3000)
    T.eq("justice: Independent +150", T.rep("Independent") - ind0, 150)
    T.eq("justice: outcome", T.flag("dunmore_arc_done"), "justice")
end)
T.closeComms()
T.waitFor("achievement: The Eleven", function() return ACH.has("the_eleven") end, 7)

-- ── Blackwater's cutter ──────────────────────────────────────────────────────
T.step("deliver again", function() T.jump("deliver") end)
T.waitFor("the offer, and the cutter", function() return RT.valid(T.st().cutter) end, 8)
T.step("the cutter", function()
    T.eq("cutter: the Black Tithe", T.st().cutter:getCallSign(), "Black Tithe")
    T.eq("cutter: friendly whatever the standing", T.st().cutter:getFaction(), "Corsair Friendly")
    T.action("Ship → Black Tithe")
end)
T.wait(3)
T.step("before", function() c0, ind0, cor0 = T.credits(), T.rep("Independent"), T.rep("Corsairs") end)
T.dock(function() return T.st().cutter end)
T.wait(1)
T.step("docked: nothing decided yet (playtest, 2026-12-20)", function()
    T.eq("docked: still delivering", T.phase(), "deliver")
end)
-- Docked, the cutter calls ("hail us"); the hand-over is a confirmed reply on its comms.
T.talk(function() return T.st().cutter end, {"Hand Dunmore across", "Yes, hand him across."}, {name = "the cutter"})
T.waitFor("handed over", function() return T.status() == "done" end, 3)
T.step("blackwater", function()
    T.eq("blackwater: +3,500", T.credits() - c0, 3500)
    T.eq("blackwater: Corsairs +200", T.rep("Corsairs") - cor0, 200)
    T.eq("blackwater: Independent -100", T.rep("Independent") - ind0, -100)
    T.eq("blackwater: outcome", T.flag("dunmore_arc_done"), "blackwater")
end)
T.undock()

-- ── Lost ─────────────────────────────────────────────────────────────────────
T.step("deliver, then the Magpie is lost", function()
    T.jump("deliver")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("lost", function() T.eq("lost: outcome", T.flag("dunmore_arc_done"), "lost") end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function() T.eq("GM hook: seeds", T.rumors("DUNMORE_SEED"), 3) end},
    {key = "hunt", phase = "hunt", check = function()
        T.check("GM hunt: the Gallows Bird", RT.valid(flagship()))
        T.action("Ship → Gallows")
        T.action("Strike his colours")
    end},
    {key = "deliver", phase = "deliver", check = function()
        T.check("GM deliver: captured", T.flag("dunmore_captured"))
        T.check("GM deliver: the Shroud's patrols back", not PROX._suspended_zones["the Shroud"])
    end},
    {key = "done_justice", done = true},
    {key = "done_blackwater", done = true},
    {key = "done_lost", done = true},
})

T.deactivate({
    keep_flags = {"dunmore_jobs_base"},
    check = function()
        T.check("inactive: no Gallows Bird", flagship() == nil)
        T.check("inactive: the Shroud's patrols back", not PROX._suspended_zones["the Shroud"])
        T.eq("inactive: no seeds", T.rumors("DUNMORE_SEED"), 0)
    end,
})
