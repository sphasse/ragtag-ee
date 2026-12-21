-- The Claim Jumper: the gate (The Lamplighter over, then two board jobs) and the lock with The Holdout (neither
-- starts while the other runs, both ways), the seed rumors, Calloway's two pages at Breaker's Claim, the Honest Day
-- dark in the rocks east of the Gauntlet (shields down, a faint signature, cannot be destroyed) inside a ring of
-- mines with a gap, found within 4U, the disable rule, boarding, the tow (Engineering's beam; her two partners come
-- for it the first time), Marsh's offer, delivered within 5U of Breaker's Claim (2,500 cr, Independent +100), let go
-- at Blackwater (1,800 cr, Corsairs +100, Independent -150), the Magpie lost with her aboard, every GM state and
-- "-> Inactive".
-- Not covered: a real fight (systems are set), flying the gap in the mines, the tow flown by hand (teleported).

T.arc("claimjumper")

local M_c = MISSIONS._registry.claimjumper
local M_h = MISSIONS._registry.holdout
local c0, ind0, cor0

local function hauler() return T.st().hauler end
local function finishJob()
    local m = T.makeJob("delivery", "Port Vesper")
    JOBS.accept(m, true)
    JOBS.complete(T.activeEntry(m))
end

-- ── The gate, and The Holdout ────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("claimjumper_jobs_base")
    RT.clearFlag("lamplighter_arc_done")
    T.check("gate: closed before The Lamplighter is over", not M_c.triggers.requires())
    RT.flag("lamplighter_arc_done", "bounty")
    T.check("gate: The Lamplighter over", M_c.triggers.requires())
    finishJob()
    T.check("gate: one job is not enough", not M_c.triggers.custom())
    finishJob()
    T.check("gate: open after two", M_c.triggers.custom())
    -- The Holdout running: closed.
    MISSIONS._status["holdout"] = "active"
    T.check("lock: closed while The Holdout runs", not M_c.triggers.requires())
    MISSIONS._status["holdout"] = "inactive"
    T.check("lock: open again", M_c.triggers.requires())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)
T.step("The Holdout waits for it", function()
    RT.flag("rezkov_declined", true)
    T.check("lock: The Holdout closed while The Claim Jumper runs", not M_h.triggers.requires())
end)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: three seeds", T.rumors("CLAIMJUMPER_SEED"), 3)
end)
T.dock("Breaker's Claim")
T.talk("Breaker's Claim", {"[SPECIAL] Bounty: Juno Marsh"})
T.step("page 1", function()
    T.check("p1: the notice", T.msg():find("BOUNTY: JUNO MARSH", 1, true) ~= nil, T.msg())
    T.check("p1: the pay", T.msg():find("2,500 credits", 1, true) ~= nil, T.msg())
end)
T.reply({"Where's the hauler?"})
T.step("page 2", function()
    T.check("p2: the mines", T.msg():find("Look for the gap", 1, true) ~= nil, T.msg())
    T.check("p2: the sector", T.msg():find(getSectorName(T.st().hide_x, T.st().hide_y), 1, true) ~= nil, T.msg())
end)
T.reply({"We'll take it."})
T.step("the hunt", function()
    T.eq("hunt: phase", T.phase(), "hunt")
    T.eq("hunt: objective", RT.objectives.claimjumper, "Find Honest Day")
    T.check("hunt: the notice entry", SCIDB.has("claimjumper_notice"))
    T.check("hunt: the hauler", RT.valid(hauler()))
    T.eq("hunt: shields down (dark)", hauler():getShieldLevel(0), 0)
    T.eq("hunt: ten mines (twelve places, a gap of two)", #ARC.alive(T.st().mines), 10)
    local x, y = hauler():getPosition()
    T.check("hunt: in the rocks east of the Gauntlet", math.sqrt((x / 1000 - 125) ^ 2 + (y / 1000 - 78) ^ 2) < 10)
    T.check("hunt: 10U or more from the fragments' rock_east spot", math.sqrt((x / 1000 - 118) ^ 2 + (y / 1000 - 86) ^ 2) >= 10)
    -- It cannot be destroyed.
    hauler():takeDamage(2000, "kinetic", x, y)
end)
T.closeComms()
T.wait(1)
T.step("not found from afar", function()
    T.check("cannot be destroyed", RT.valid(hauler()))
    T.check("not found yet", not T.st().found)
    T.action("Clear the mines")
    local x, y = hauler():getPosition()
    T.moveTo(x + 3000, y)
end)
T.waitFor("found within 4U", function() return T.st().found end, 3)
T.step("found", function()
    T.eq("found: objective", RT.objectives.claimjumper, "Disable Honest Day")
    for _, sys in ipairs({"impulse", "rearshield"}) do hauler():setSystemHealth(sys, 1.0) end
    hauler():setSystemHackedLevel("impulse", 1.0)
    hauler():setSystemHealth("rearshield", 0.05)
end)
T.waitFor("disabled", function() return T.st().disabled end, 3)
T.dock(function() return T.st().hauler end)
T.waitFor("boarded: the tow", function() return T.phase() == "tow" end, 3)
T.waitFor("Marsh's offer", function() return T.flag("claimjumper_offered") end, 6)
T.step("the tow", function()
    T.check("tow: captured", T.flag("claimjumper_captured"))
    T.check("tow: her offer entry", SCIDB.has("claimjumper_marsh"))
    T.undock()
    local x, y = hauler():getPosition()
    T.moveTo(x + 1200, y)
end)
T.wait(1)
T.step("attach", function()
    M_c.towPressed()
    T.check("tow: on the line", T.st().towing)
    T.eq("tow: objective", RT.objectives.claimjumper, "Tow it to Breaker's")
    T.eq("tow: her partners come", #(T.st().raiders or {}), 2)
    for i, s in ipairs(T.st().raiders) do s:orderIdle(); s:setPosition(-300000, -300000 + i * 2000) end
    -- Bring it home: 7U out, then within 5U.
    local b = T.find("Breaker's Claim")
    local bx, by = b:getPosition()
    T.moveTo(bx + 8500, by)
end)
T.wait(1)
T.step("not there yet", function()
    T.eq("tow: still towing", T.phase(), "tow")
    c0, ind0 = T.credits(), T.rep("Independent")
    local bx, by = T.find("Breaker's Claim"):getPosition()
    T.moveTo(bx + 2500, by)   -- the hauler trails 1.5U behind: within 5U
end)
T.waitFor("delivered", function() return T.status() == "done" end, 3)
T.step("delivered", function()
    T.eq("delivered: outcome", T.flag("claimjumper_arc_done"), "delivered")
    T.eq("delivered: +2,500", T.credits() - c0, 2500)
    T.eq("delivered: Independent +100", T.rep("Independent") - ind0, 100)
end)
T.waitFor("achievement: An Honest Day's Work", function() return ACH.has("honest_day") end, 7)

-- ── Blackwater's cutter ──────────────────────────────────────────────────────
T.step("tow again", function() T.jump("tow") end)
T.waitFor("the offer, and the cutter", function() return RT.valid(T.st().cutter) end, 6)
T.step("the cutter", function()
    local c = T.st().cutter
    T.eq("cutter: the Black Ferry", c:getCallSign(), "Black Ferry")
    T.eq("cutter: friendly whatever the standing", c:getFaction(), "Corsair Friendly")
    local x, y = c:getPosition()
    T.check("cutter: east of the Gauntlet's end", math.abs(x - 72000) < 1 and math.abs(y - 68000) < 1)
    T.action("Ship → Black Ferry")
end)
T.wait(3)
T.step("before", function() c0, ind0, cor0 = T.credits(), T.rep("Independent"), T.rep("Corsairs") end)
T.dock(function() return T.st().cutter end)
T.wait(1)
T.step("docked: nothing decided yet (playtest, 2026-12-20)", function()
    T.eq("docked: still towing", T.phase(), "tow")
end)
-- Docked, the cutter calls ("hail us"); the hand-over is a confirmed reply on its comms.
T.talk(function() return T.st().cutter end, {"Hand Marsh across", "Yes, hand her across."}, {name = "the cutter"})
T.waitFor("handed over", function() return T.status() == "done" end, 3)
T.step("sold", function()
    T.eq("sold: +1,800", T.credits() - c0, 1800)
    T.eq("sold: Corsairs +100", T.rep("Corsairs") - cor0, 100)
    T.eq("sold: Independent -150", T.rep("Independent") - ind0, -150)
    T.eq("sold: outcome", T.flag("claimjumper_arc_done"), "sold")
    T.check("sold: the hauler off the line", not T.st().towing)
end)
T.undock()

-- ── Lost ─────────────────────────────────────────────────────────────────────
T.step("tow, then the Magpie is lost", function()
    T.jump("tow")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("lost", function() T.eq("lost: outcome", T.flag("claimjumper_arc_done"), "lost") end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function() T.eq("GM hook: seeds", T.rumors("CLAIMJUMPER_SEED"), 3) end},
    {key = "hunt", phase = "hunt", check = function()
        T.check("GM hunt: the hauler", RT.valid(hauler()))
        T.action("Ship → Honest Day")
        T.action("Disable Honest Day")
    end},
    {key = "tow", phase = "tow", check = function()
        T.check("GM tow: the hauler, disabled", RT.valid(hauler()) and T.st().disabled)
        T.action("Attach the beam")
        T.check("GM tow: attached", T.st().towing)
        T.restart()
        T.eq("next session: towing again", T.phase(), "tow")
    end},
    {key = "done_delivered", done = true},
    {key = "done_sold", done = true},
    {key = "done_lost", done = true},
})

T.deactivate({
    keep_flags = {"claimjumper_jobs_base"},
    check = function()
        T.check("inactive: no hauler", hauler() == nil)
        T.eq("inactive: no seeds", T.rumors("CLAIMJUMPER_SEED"), 0)
    end,
})
