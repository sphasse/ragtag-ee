-- The Lamplighter: the gate (The Bounty over, then two board jobs), the seed rumors (the notice's sets the objective),
-- Halcyon's two pages, the buoy field in the Shroud (nine buoys and the Lamplight wearing a buoy's name and blip,
-- not hostile), tampered buoys reset by a full scan (50 cr each, once), the Lamplight unmasked by a full scan (its
-- name, Fugitive, it runs, it drops mines), the disable rule (impulse and rear shield both down), boarding, Corran's
-- offer (she names Dunmore), the three drops (Halcyon alive: 2,000 cr and Independent +100; Dustmote: 800 cr and
-- Independent +150; destroyed: the log to Halcyon, 1,000 cr and +50), the Magpie lost with her aboard, every GM state
-- and "-> Inactive".
-- Not covered: a real fight (hull and systems are set), the scan minigame (scans are set), a real dock (forced).

T.arc("lamplighter")

local M_l = MISSIONS._registry.lamplighter
local c0, ind0

local function ship() return T.st().ship end
local function finishJob()
    local m = T.makeJob("delivery", "Port Vesper")
    JOBS.accept(m, true)
    JOBS.complete(T.activeEntry(m))
end
local function seedWith(text)
    for _, r in ipairs(RUMORS._injected or {}) do
        if r.category == "LAMPLIGHTER_SEED" and r.text:find(text, 1, true) then return r end
    end
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("lamplighter_jobs_base")
    RT.clearFlag("bounty_arc_done")
    T.check("gate: closed before The Bounty is over", not M_l.triggers.requires())
    RT.flag("bounty_arc_done", "released")
    T.check("gate: The Bounty over (any outcome)", M_l.triggers.requires())
    T.check("gate: the job count is noted", RT.flag("lamplighter_jobs_base") ~= nil)
    finishJob()
    T.check("gate: one board job is not enough", not M_l.triggers.custom())
    finishJob()
    T.check("gate: open after the second", M_l.triggers.custom())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: three seeds", T.rumors("LAMPLIGHTER_SEED"), 3)
    local r = seedWith("Halcyon Rest has posted a bounty")
    T.check("hook: the notice rumor", r ~= nil)
    r.on_heard()
    T.eq("hook: objective", RT.objectives.lamplighter, "Bounty at Halcyon")
end)
T.dock("Halcyon Rest")
T.talk("Halcyon Rest", {"[SPECIAL] Bounty: Petra Corran"})
T.step("page 1", function()
    T.check("p1: the notice", T.msg():find("BOUNTY: ILSE CORRAN", 1, true) ~= nil, T.msg())
    T.check("p1: alive and dead", T.msg():find("2,000 credits alive. 1,000 dead.", 1, true) ~= nil, T.msg())
end)
T.reply({"Where is she?"})
T.step("page 2", function()
    T.check("p2: she hides as a buoy", T.msg():find("hides as one of them", 1, true) ~= nil, T.msg())
    T.check("p2: tampered buoys pay", T.msg():find("we pay 50 apiece", 1, true) ~= nil, T.msg())
end)
T.reply({"We'll take it."})
T.step("the hunt", function()
    T.eq("hunt: phase", T.phase(), "hunt")
    T.eq("hunt: seeds gone", T.rumors("LAMPLIGHTER_SEED"), 0)
    T.eq("hunt: objective", RT.objectives.lamplighter, "Find the Lamplight")
    T.check("hunt: the notice entry", SCIDB.has("lamplighter_notice"))
    local st = T.st()
    T.eq("hunt: nine real buoys", #ARC.alive(st.buoys), 9)
    local n = 0
    for _ in pairs(st.spoofed) do n = n + 1 end
    T.eq("hunt: four tampered", n, 4)
    T.check("hunt: the Lamplight", RT.valid(ship()))
    T.eq("hunt: wearing a buoy's name", ship():getCallSign(), "Nav Buoy " .. st.disguise)
    T.eq("hunt: not hostile while hiding", ship():getFaction(), "Independent")
    T.eq("hunt: a buoy's blip", ship().components.radar_trace.icon, "radar/blip.png")
    local x, y = ship():getPosition()
    T.check("hunt: in the Shroud", math.sqrt((x / 1000 - 68) ^ 2 + (y / 1000 + 8) ^ 2) < 31)
end)
T.closeComms()

-- ── Buoys ────────────────────────────────────────────────────────────────────
local tampered, honest
T.step("scan buoys", function()
    T.undock()
    for b in pairs(T.st().spoofed) do tampered = b; break end
    for _, b in ipairs(T.st().buoys) do if not T.st().spoofed[b] then honest = b; break end end
    -- In the Shroud, 10U from the field's centre: 3U or more from every buoy, the Lamplight included (within 2U
    -- unmasks it; parking beside a tampered buoy once did, on CI's random layout).
    T.moveTo(M_l.FIELD.x * 1000, M_l.FIELD.y * 1000 + 10000)
end)
T.wait(5)   -- a first visit's survey pay (the region check runs every few seconds) lands first
T.step("a tampered buoy, scanned", function()
    c0 = T.credits()
    tampered:setScanned(true)
    honest:setScanned(true)
end)
T.wait(1)
T.step("reset", function()
    T.eq("reset: 50 cr for the tampered one only", T.credits() - c0, 50)
    T.eq("reset: counted", T.flag("lamplighter_fixed"), 1)
    T.check("reset: the scan says so", tampered:getDescription("full"):find("false position", 1, true) ~= nil)
end)
T.wait(1)
T.step("not paid twice", function() T.eq("reset: once", T.credits() - c0, 50) end)

-- ── Unmasked ─────────────────────────────────────────────────────────────────
T.step("scan the Lamplight", function()
    T.check("not found by a buoy scan", not T.st().found)
    local x, y = ship():getPosition()
    T.moveTo(x + 6000, y)
    ship():setScanned(true)
end)
T.waitFor("unmasked", function() return T.st().found end, 3)
T.wait(2)
T.step("it runs", function()
    T.eq("unmasked: its name", ship():getCallSign(), "Lamplight")
    T.eq("unmasked: a fugitive", ship():getFaction(), "Fugitive")
    T.check("unmasked: a ship on radar", ship().components.radar_trace.icon ~= "radar/blip.png")
    T.eq("unmasked: objective", RT.objectives.lamplighter, "Disable Lamplight")
    T.eq("run: flying", ship():getOrder(), "Fly towards")
    T.check("run: a mine behind her", #ARC.alive(T.st().mines) >= 1)
    for _, sys in ipairs({"impulse", "rearshield", "frontshield"}) do ship():setSystemHealth(sys, 1.0) end
    ship():setSystemHackedLevel("impulse", 1.0)
end)
T.wait(1)
T.step("one system is not enough", function()
    T.check("disable: impulse alone is not enough", not T.st().disabled)
    ship():setSystemHackedLevel("impulse", 1.0)
    ship():setSystemHealth("rearshield", 0.05)
end)
T.waitFor("disabled", function() return T.st().disabled end, 3)
T.step("disabled", function()
    T.eq("disabled: objective", RT.objectives.lamplighter, "Dock with Lamplight")
    T.eq("disabled: nobody's enemy", ship():getFaction(), "Independent")
end)
T.dock(function() return T.st().ship end)
T.waitFor("boarded", function() return T.phase() == "deliver" end, 3)
T.waitFor("her offer", function() return T.flag("lamplighter_offered") end, 6)
T.step("the offer", function()
    T.eq("deliver: alive", T.flag("lamplighter_captured"), "alive")
    T.eq("deliver: objective", RT.objectives.lamplighter, "Deliver Corran")
    local e = SCIDB.get("lamplighter_corran")
    T.check("offer: she names Dunmore", e and e:getLongDescription():find("Cass Dunmore", 1, true) ~= nil)
end)

-- ── Halcyon ──────────────────────────────────────────────────────────────────
T.dock("Halcyon Rest")
T.step("before", function() c0, ind0 = T.credits(), T.rep("Independent") end)
T.talk("Halcyon Rest", {"Hand Corran to Halcyon", "Yes, hand her over."})
T.step("the bounty", function()
    T.eq("bounty: +2,000", T.credits() - c0, 2000)
    T.eq("bounty: Independent +100", T.rep("Independent") - ind0, 100)
    T.eq("bounty: outcome", T.flag("lamplighter_arc_done"), "bounty")
    T.eq("bounty: done", T.status(), "done")
end)
T.closeComms()
T.waitFor("achievement: Lights Out", function() return ACH.has("lights_out") end, 7)

-- ── Dustmote ─────────────────────────────────────────────────────────────────
T.step("deliver again", function() T.jump("deliver") end)
T.dock("Dustmote Salvage")
T.wait(3)
T.step("before", function() c0, ind0 = T.credits(), T.rep("Independent") end)
T.talk("Dustmote Salvage", {"Let Corran off here", "Yes, let her go."})
T.step("released", function()
    T.eq("released: +800", T.credits() - c0, 800)
    T.eq("released: Independent +150", T.rep("Independent") - ind0, 150)
    T.eq("released: outcome", T.flag("lamplighter_arc_done"), "released")
end)
T.closeComms()

-- ── Destroyed ────────────────────────────────────────────────────────────────
T.step("hunt again, and destroy her", function()
    T.jump("hunt")
    T.action("Unmask Lamplight")
    T.st().dead = true   -- (what RT.onKill sets on a damage kill)
    ARC.kill(T.st().ship)
end)
T.waitFor("dead: deliver", function() return T.phase() == "deliver" end, 3)
T.step("dead", function()
    T.eq("dead: captured flag", T.flag("lamplighter_captured"), "dead")
    T.eq("dead: objective", RT.objectives.lamplighter, "Proof to Halcyon")
end)
T.dock("Dustmote Salvage")
T.talk("Dustmote Salvage", {})
T.step("no release for a corpse", function() T.check("dead: no release", not T.hasReply("Let Corran off here")) end)
T.dock("Halcyon Rest")
T.wait(1)
T.step("before", function() c0, ind0 = T.credits(), T.rep("Independent") end)
T.talk("Halcyon Rest", {"Hand over the Lamplight's log", "Yes, hand over the log."})
T.step("the log", function()
    T.eq("dead: +1,000", T.credits() - c0, 1000)
    T.eq("dead: Independent +50", T.rep("Independent") - ind0, 50)
    T.eq("dead: outcome", T.flag("lamplighter_arc_done"), "dead")
end)
T.closeComms()

-- ── Lost ─────────────────────────────────────────────────────────────────────
T.step("deliver, then the Magpie is lost", function()
    T.jump("deliver")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("lost", function() T.eq("lost: outcome", T.flag("lamplighter_arc_done"), "lost") end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function() T.eq("GM hook: seeds", T.rumors("LAMPLIGHTER_SEED"), 3) end},
    {key = "hunt", phase = "hunt", check = function()
        T.check("GM hunt: the Lamplight", RT.valid(ship()))
        T.action("Ship → Lamplight")
        T.action("Disable Lamplight")
    end},
    {key = "deliver", phase = "deliver", check = function()
        T.eq("GM deliver: alive", T.flag("lamplighter_captured"), "alive")
    end},
    {key = "done_bounty", done = true},
    {key = "done_released", done = true},
    {key = "done_dead", done = true},
    {key = "done_lost", done = true},
})

T.deactivate({
    keep_flags = {"lamplighter_jobs_base"},
    check = function()
        T.check("inactive: no notice", not SCIDB.has("lamplighter_notice"))
        T.check("inactive: no Lamplight", ship() == nil)
        T.eq("inactive: no seeds", T.rumors("LAMPLIGHTER_SEED"), 0)
    end,
})
