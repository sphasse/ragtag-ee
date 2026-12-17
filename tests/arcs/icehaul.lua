-- Ice Haul: the gate (Rezkov over), the seed rumor (it sets the objective), the water office's two
-- pages at Hob's Landing, the berg drifting round Kestrel, Engineering's tow button (only within reach),
-- the line (the berg trails at TOW_LENGTH, impulse unchanged, flying it costs energy), two raiders coming 10U out on the first hook-up (and no more after), breaking off
-- on delivery and gone with the ice, removed when the Magpie is lost; warp 1 at half power holding (the tow speed on Helm's screen), warp 1 at full power snapping it, casting off, the
-- delivery at Hob's Landing (1,000 cr, Independent +75), the Magpie lost, every GM state and
-- "-> Inactive".
-- Not covered: flying the tow by hand (the ship is teleported; the berg trailing a ship on impulse
-- is in tests/core/orbit.lua), what the button looks like on the consoles.

T.arc("icehaul")

local M_i = MISSIONS._registry.icehaul
local c0, ind0, fwd0, bx0, by0, e_start, e_free
local raiders = {}

local function berg() return T.st().berg end
local function hob() return T.find("Hob's Landing") end
local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function nearBerg(d)
    local bx, by = berg():getPosition()
    T.moveTo(bx + d, by)
    T.P():setImpulseMaxSpeed(fwd0, fwd0 / 2)
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("rezkov_arc_done")
    RT.clearFlag("rezkov_declined")
    T.check("gate: closed before Rezkov", not M_i.triggers.requires())
    RT.flag("rezkov_declined", true)
    T.check("gate: Rezkov declined opens it", M_i.triggers.requires())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: phase", T.phase(), "hook")
    T.eq("hook: one seed rumor", T.rumors("ICEHAUL_SEED"), 1)
    T.check("hook: no objective yet", RT.objectives.icehaul == nil)
    T.check("hook: no ice yet", berg() == nil)
    local r
    for _, x in ipairs(RUMORS._injected) do if x.category == "ICEHAUL_SEED" then r = x end end
    T.eq("hook: Independent ports", r.faction, "Independent")
    r.on_heard()
    T.eq("hook: hearing it sets the objective", RT.objectives.icehaul, "Hob's Landing")
end)
T.dock("Hob's Landing")
T.talk("Hob's Landing", {"[SPECIAL] The water office"})
T.step("page 1: the job", function()
    T.check("p1: rationing", T.msg():find("We're rationing", 1, true) ~= nil, T.msg())
    T.check("p1: the pay", T.msg():find("1,000 credits", 1, true) ~= nil, T.msg())
    T.check("p1: a sector", T.msg():find("near %u+%d+") ~= nil, T.msg())
end)
T.reply({"How do we tow it?"})
T.step("page 2: the tow", function()
    T.check("p2: the warp rule", T.msg():find("the line takes half of warp 1", 1, true) ~= nil, T.msg())
    T.check("p2: the raiders warning", T.msg():find("somebody's going to want it", 1, true) ~= nil, T.msg())
end)
T.reply({"Not right now."})
T.step("not right now: still the hook", function() T.eq("decline: hook", T.phase(), "hook") end)
T.talk("Hob's Landing", {"[SPECIAL] The water office", "How do we tow it?", "We'll fetch it."})
T.step("haul", function()
    T.eq("haul: phase", T.phase(), "haul")
    T.check("haul: briefed", T.flag("icehaul_briefed"))
    T.eq("haul: seed gone", T.rumors("ICEHAUL_SEED"), 0)
    T.eq("haul: objective", RT.objectives.icehaul, "Pick up the ice")
    T.check("haul: the job entry", SCIDB._entries["icehaul_job"] ~= nil)
    T.check("haul: the ice", RT.valid(berg()))
    T.eq("haul: its callsign", berg():getCallSign(), "Kestrel Ice")
    T.check("haul: it doesn't explode on touch", berg().components.explode_on_touch == nil)
    local x, y = berg():getPosition()
    local d = math.sqrt((x - 120000) ^ 2 + (y - 36000) ^ 2)
    T.check("haul: 16U from Kestrel", math.abs(d - 16000) < 50, string.format("%.0f", d))
    local r = VERSE.regionAt(x, y)
    T.eq("haul: in the Rim (no patrols)", r and r.name, "the Rim")
    T.check("haul: no offer now", not T.hasReply("[SPECIAL] The water office"))
    bx0, by0 = x, y
    fwd0 = T.P():getImpulseMaxSpeed()
end)
T.closeComms()
T.wait(3)
T.step("the ice drifts round Kestrel", function()
    local x, y = berg():getPosition()
    T.check("drift: it moved", math.sqrt((x - bx0) ^ 2 + (y - by0) ^ 2) > 30)
    local d = math.sqrt((x - 120000) ^ 2 + (y - 36000) ^ 2)
    T.check("drift: still 16U from Kestrel", math.abs(d - 16000) < 50)
end)

-- ── The tow button ───────────────────────────────────────────────────────────
T.step("too far: no button", function()
    T.undock()
    nearBerg(5000)
end)
T.wait(1)
T.step("far", function()
    T.check("far: no button", not M_i.buttonLabel())
    M_i.towPressed()
    T.check("far: pressing does nothing", not T.st().towing)
    nearBerg(1200)
end)
T.wait(1)
T.step("in reach: attach", function()
    T.eq("reach: the button", M_i.buttonLabel(), "Attach tow beam")
    M_i.towPressed()
    T.check("attach: towing", T.st().towing)
    T.eq("attach: the line is on the ship", berg().components.orbit.target, T.P())
    T.eq("attach: objective", RT.objectives.icehaul, "Tow it to Hob's")
    T.check("attach: impulse unchanged", math.abs(T.P():getImpulseMaxSpeed() - fwd0) < 0.1)
    T.eq("attach: no drain while stopped", TOW.drain(T.P()), 0)
    -- The raiders: two, 10U out, attacking at once, faster than the line allows.
    local r = T.st().raiders or {}
    T.eq("raiders: two", #r, 2)
    local names = {}
    for _, n in ipairs(TOW.INTERCEPT_NAMES) do names[n] = true end
    for i, s in ipairs(r) do
        T.check("raider " .. i .. ": about 10U out", math.abs(dist(T.P(), s) - TOW.INTERCEPT_DIST) < 1000,
            string.format("%.0f", dist(T.P(), s)))
        T.eq("raider " .. i .. ": Shroud Raiders", s:getFaction(), "Shroud Raiders")
        T.eq("raider " .. i .. ": attacking", s:getOrder(), "Attack")
        T.eq("raider " .. i .. ": the Magpie", s:getOrderTarget(), T.P())
        T.eq("raider " .. i .. ": 20% over the line's limit", s:getImpulseMaxSpeed(), TOW.MAX_SPEED * 1.2)
        T.check("raider " .. i .. ": a recovery outfit's name", names[s:getCallSign()], s:getCallSign())
    end
    raiders = r
    -- Park them out of the way for the rest of the haul (the test measures energy and speed).
    for i, s in ipairs(r) do s:orderIdle(); s:setPosition(-300000, -300000 + i * 2000) end
end)
T.wait(1)
T.step("the line", function()
    T.eq("line: the button", M_i.buttonLabel(), "Release tow beam")
    T.check("line: the ice at the line's length", math.abs(dist(T.P(), berg()) - TOW.LENGTH) < 50,
        string.format("%.0f", dist(T.P(), berg())))
    -- Move the ship: the ice follows on the line.
    local x, y = T.P():getPosition()
    T.moveTo(x - 8000, y)
end)
T.wait(1)
T.step("the ice follows", function()
    T.check("follow: still at the line's length", math.abs(dist(T.P(), berg()) - TOW.LENGTH) < 50,
        string.format("%.0f", dist(T.P(), berg())))
    M_i.towPressed()
    T.check("cast off: not towing", not T.st().towing)
    T.check("cast off: the ice holds still", berg().components.orbit == nil)
    T.check("cast off: impulse back", math.abs(T.P():getImpulseMaxSpeed() - fwd0) < 0.1)
    T.eq("cast off: objective", RT.objectives.icehaul, "Pick up the ice")
    -- 8 s at full impulse without the line, for the energy it costs on its own.
    T.P():setEnergyLevel(T.P():getEnergyLevelMax())
    e_start = T.P():getEnergy()
    T.P():commandImpulse(1)
end)
T.wait(8)
T.step("energy flying free", function()
    e_free = e_start - T.P():getEnergy()
    T.P():commandImpulse(0)
end)
T.waitFor("stopped", function() return TOW.drain(T.P()) == 0 and math.abs(T.P().components.impulse_engine.actual) < 0.01 end, 15)
T.step("the same with the line on", function()
    M_i.towPressed()   -- within reach still: attach again
    T.check("attach again", T.st().towing)
    T.eq("attach again: no more raiders", #T.st().raiders, 2)
    T.P():setEnergyLevel(T.P():getEnergyLevelMax())
    e_start = T.P():getEnergy()
    T.P():commandImpulse(1)
end)
T.wait(8)
T.step("towing costs energy", function()
    local e_tow = e_start - T.P():getEnergy()
    T.check("drain: towing costs more energy than flying free", e_tow - e_free > 5,
        string.format("free %.1f, towing %.1f", e_free, e_tow))
    T.check("drain: at most TOW_DRAIN a second more", e_tow - e_free <= TOW.DRAIN * 8 + 1,
        string.format("free %.1f, towing %.1f", e_free, e_tow))
    T.check("drain: the rate follows the throttle", TOW.drain(T.P()) > 0)
    T.check("drain: still on the line", math.abs(dist(T.P(), berg()) - TOW.LENGTH) < 50)
    T.P():commandImpulse(0)
    T.P():commandSetSystemPowerRequest("warp", 0.5)   -- Engineering's slider: the warp drive at half
end)
T.waitFor("Engineering: warp power down to half", function()
    return T.P().components.warp_drive.power_level <= 0.51
end, 15)
T.step("warp 1", function() T.P():commandWarp(1) end)
T.waitFor("up to warp 1", function()
    local w = T.P().components.warp_drive
    return w and w.current >= 0.99
end, 15)
T.wait(3)
T.step("warp 1 at half power: the line holds", function()
    local v = TOW.speed(T.P())
    T.eq("the limit: half of stock warp 1", TOW.MAX_SPEED, 250)
    T.check("warp 1 at half power: about 15U a minute", math.abs(v - TOW.MAX_SPEED) < 10, string.format("%.0f", v))
    T.check("the tow speed shown", (TOW._speed_shown[T.P()] or ""):find("of 15 U/min", 1, true) ~= nil,
        tostring(TOW._speed_shown[T.P()]))
    local on = {}
    local f = T.P().components.custom_ship_functions
    for i = 1, #f do on[tostring(f[i].name)] = true end
    T.check("helm: the tow speed on Helm's screen (and still on Science's)", on["tow_speed_helms"] and on["tow_speed_science"])
    T.check("warp 1: still towing", T.st().towing)
    T.check("warp 1: the ice on the line", math.abs(dist(T.P(), berg()) - TOW.LENGTH) < 60,
        string.format("%.0f", dist(T.P(), berg())))
    T.eq("warp 1: the full drain", TOW.drain(T.P()), TOW.DRAIN)
    -- Engineering puts the warp drive back to full: still warp 1, but too fast.
    T.P():commandSetSystemPowerRequest("warp", 1.0)
end)
T.waitFor("warp 1 at full power snaps the line", function() return not T.st().towing end, 10)
T.step("snapped", function()
    T.P():commandWarp(0)
    T.P():setSystemPower("warp", 1.0)
    T.check("snap: the ice adrift", berg().components.orbit == nil)
    T.check("snap: impulse back", math.abs(T.P():getImpulseMaxSpeed() - fwd0) < 0.1)
    T.eq("snap: objective", RT.objectives.icehaul, "Pick up the ice")
end)
T.wait(2)

-- ── The delivery ─────────────────────────────────────────────────────────────
T.step("tow it home", function()
    T.P():commandWarp(0)
    nearBerg(1000)
    M_i.towPressed()
    T.check("home: towing", T.st().towing)
    -- 7U out from Hob's Landing: not yet.
    local hx, hy = hob():getPosition()
    T.moveTo(hx + 7000, hy)
end)
T.wait(1)
T.step("not there yet", function()
    T.eq("home: still hauling", T.phase(), "haul")
    local lbl = MISSIONS.stateLabel("icehaul") or ""
    T.check("home: GM state shows the tow", lbl:find("Towing", 1, true) ~= nil, lbl)
    c0, ind0 = T.credits(), T.rep("Independent")
    local hx, hy = hob():getPosition()
    T.moveTo(hx + 2500, hy)
end)
T.waitFor("delivered", function() return T.status() == "done" end, 3)
T.step("delivered", function()
    T.eq("delivered: outcome", T.flag("icehaul_arc_done"), "delivered")
    T.eq("delivered: +1,000", T.credits() - c0, 1000)
    T.eq("delivered: Independent +75", T.rep("Independent") - ind0, 75)
    T.check("delivered: no objective", RT.objectives.icehaul == nil)
    T.check("delivered: line off", not T.st().towing)
    T.check("delivered: impulse back", math.abs(T.P():getImpulseMaxSpeed() - fwd0) < 0.1)
    T.check("delivered: no button", not M_i.buttonLabel())
    for i, s in ipairs(raiders) do T.eq("delivered: raider " .. i .. " breaks off", s:getOrder(), "Fly towards") end
end)
T.waitFor("achievement: Water Bearer", function() return ACH.has("water_bearer") end, 7)
T.step("news", function() T.eq("news: one line", T.rumors("ICEHAUL_DONE"), 1) end)
T.waitFor("the tugs take the ice", function() return not RT.valid(berg()) end, 25)
T.step("the raiders gone", function()
    for i, s in ipairs(raiders) do T.check("raider " .. i .. ": gone", not RT.valid(s)) end
end)

-- ── The Magpie lost ──────────────────────────────────────────────────────────
T.step("haul, then the Magpie is lost", function()
    T.jump("haul")
    T.action("Ship → Ice")
    T.action("Attach the beam")
    raiders = T.st().raiders or {}
    T.eq("lost: raiders came", #raiders, 2)
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("lost", function()
    T.eq("lost: outcome", T.flag("icehaul_arc_done"), "lost")
    T.eq("lost: done", T.status(), "done")
    T.check("lost: no pay flag", not T.flag("icehaul_rewarded"))
    for i, s in ipairs(raiders) do T.check("lost: raider " .. i .. " removed", not RT.valid(s)) end
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.eq("GM hook: the seed again", T.rumors("ICEHAUL_SEED"), 1)
        T.check("GM hook: no ice", berg() == nil)
    end},
    {key = "haul", phase = "haul", check = function()
        T.check("GM haul: briefed replayed", T.flag("icehaul_briefed"))
        T.check("GM haul: the ice", RT.valid(berg()))
        T.action("Ship → Ice")
        T.action("Attach the beam")
        T.check("GM haul: Attach the beam", T.st().towing)
        T.restart()
        T.eq("next session: hauling again", T.phase(), "haul")
        T.check("next session: not towing", not T.st().towing)
        T.check("next session: impulse back", math.abs(T.P():getImpulseMaxSpeed() - fwd0) < 0.1)
    end},
    {key = "done_delivered", done = true, check = function()
        T.eq("GM delivered: outcome", T.flag("icehaul_arc_done"), "delivered")
    end},
    {key = "done_lost", done = true, check = function()
        T.eq("GM lost: outcome", T.flag("icehaul_arc_done"), "lost")
        T.restart()
        T.eq("next session: done", T.status(), "done")
    end},
})

T.deactivate({
    check = function()
        T.check("inactive: no job entry", SCIDB._entries["icehaul_job"] == nil)
        T.eq("inactive: no seed", T.rumors("ICEHAUL_SEED"), 0)
        T.check("inactive: no ice", berg() == nil)
        T.check("inactive: impulse back", math.abs(T.P():getImpulseMaxSpeed() - fwd0) < 0.1)
    end,
})
