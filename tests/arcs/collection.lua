-- The Collection: the gate (Rezkov over + 1,000 cr of upgrades), the seed rumors (the lead sets the
-- objective), docking at Calder's Reach springs it (the jammer over the Reach, the Foreman's hail, the
-- collectors in ARRIVE_SECS), the collectors (one heavy and two lighter, Concord Hostile, faster than the
-- Magpie, hailing it and attacking it, not the Reach), the pay (2,500 cr, Independent +150), fleeing,
-- the Magpie lost, every GM state and "-> Inactive".
-- Not covered: a real fight (the collectors are removed), the engine's warp jamming itself (the
-- jammer's range is checked).

T.arc("collection")

local M_c = MISSIONS._registry.collection
local c0, ind0, saved_upgrades

local function reach() return T.find("Calder's Reach") end
local function collectors() return ARC.alive(T.st().collectors or {}) end
local function seedWith(text)
    for _, r in ipairs(RUMORS._injected or {}) do
        if r.category == "COLLECTION_SEED" and r.text:find(text, 1, true) then return r end
    end
end
local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate: Rezkov not over", function()
    T.check("port: Calder's Reach exists", reach() ~= nil)
    saved_upgrades = RT.campaign.upgrades
    RT.campaign.upgrades = {}
    RT.clearFlag("rezkov_arc_done")
    RT.clearFlag("rezkov_declined")
    T.check("gate: closed before Rezkov", not M_c.triggers.requires())
    RT.flag("rezkov_arc_done", "data_delivered")
    T.check("gate: Rezkov over", M_c.triggers.requires())
    -- 200 + 250 + 300 = 750: short of 1,000.
    RT.campaign.upgrades = {"hull_plating", "shield_mk2", "forward_beams"}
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
    T.eq("hook: three seed rumors", T.rumors("COLLECTION_SEED"), 3)
    T.check("hook: no objective until the lead is heard", RT.objectives.collection == nil)
    local r = seedWith("tax collector problems and could use some muscle")
    T.check("hook: the lead rumor", r ~= nil)
    T.eq("hook: Independent ports only", r and r.faction, "Independent")
    T.eq("hook: the seed tier", r and r.priority, 2)
    r.on_heard()
    T.eq("hook: hearing it sets the objective", RT.objectives.collection, "Calder's Reach")
    T.check("hook: no jammer yet", T.st().jammer == nil)
end)

-- ── Docking at the Reach springs it ──────────────────────────────────────────
T.dock("Calder's Reach")
T.waitFor("sprung: docked at the Reach", function() return T.phase() == "jammed" end, 3)
T.step("jammed", function()
    T.check("jammed: sprung", T.flag("collection_sprung"))
    T.eq("jammed: seeds gone", T.rumors("COLLECTION_SEED"), 0)
    local j = T.st().jammer
    T.check("jammed: a jammer", j ~= nil and j:isValid())
    T.check("jammed: over the Reach", j and dist(j, reach()) < 3000)
    local ok, range = pcall(function() return j:getRange() end)
    T.check("jammed: 20U round it", ok and math.abs(range - M_c.JAM_U * 1000) < 1, tostring(range))
    local c = j and j.components or {}
    T.check("jammed: nothing to see (no blip, no model)", c.radar_trace == nil and c.mesh_render == nil)
    T.check("jammed: nothing to hit or shoot (no collision, no hull)", c.physics == nil and c.hull == nil)
    T.check("jammed: no name on the radar", c.callsign == nil)
    T.check("jammed: still jamming", c.warp_jammer ~= nil)
    T.check("jammed: the Magpie is inside it", dist(T.P(), j) < M_c.JAM_U * 1000)
    T.eq("jammed: objective", RT.objectives.collection, "Collectors inbound")
    T.check("jammed: the Foreman's profile", SCIDB.known("ostrander_profile"))
    T.check("jammed: Arbiter Line patrols held off", PROX._suspended_zones["the Arbiter Line"] ~= nil)
    T.check("jammed: collectors in about 30 seconds", math.abs(T.st().arrive_at - getScenarioTime() - M_c.ARRIVE_SECS) < 3)
    T.eq("jammed: none yet", #collectors(), 0)
end)
T.waitFor("jammed: the briefing entry", function() return SCIDB._entries["collection_brief"] ~= nil end, 4)
T.waitFor("the Foreman hails", function() return T.st().hailed end, 5)
T.step("the Foreman's bad news", function()
    T.check("hail: the jammer", T.msg():find("The whole area is being warp jammed by the Concord", 1, true) ~= nil, T.msg())
    T.check("hail: collectors on the way", T.msg():find("they've got collectors on the way", 1, true) ~= nil, T.msg())
end)
T.closeComms()

-- ── The collectors ───────────────────────────────────────────────────────────
T.step("collectors now", function()
    T.undock()
    T.action("Collectors now")
end)
T.waitFor("they come in", function() return #collectors() == 3 end, 3)
T.step("the collectors", function()
    local cs = collectors()
    T.eq("collectors: the heavy first", cs[1]:getTypeName(), M_c.HEAVY)
    T.eq("collectors: and two lighter", cs[2]:getTypeName(), M_c.LIGHT[1])
    T.eq("collectors: named", cs[1]:getCallSign(), M_c.NAMES[1])
    local fwd = T.P():getImpulseMaxSpeed()
    for i, s in ipairs(cs) do
        T.eq("collector " .. i .. ": Concord Hostile", s:getFaction(), "Concord Hostile")
        T.check("collector " .. i .. ": an enemy at once", s:isEnemy(T.P()))
        T.eq("collector " .. i .. ": on the Magpie", s:getOrderTarget(), T.P())
        T.check("collector " .. i .. ": faster than the Magpie", s:getImpulseMaxSpeed() >= fwd * M_c.SPEED_MULT - 1,
            s:getImpulseMaxSpeed() .. " vs " .. fwd)
        T.check("collector " .. i .. ": no warp", not s:hasWarpDrive())
        T.check("collector " .. i .. ": came in close", math.abs(dist(s, T.P()) - M_c.COME_IN_U * 1000) < 3000,
            string.format("%.0f", dist(s, T.P())))
    end
    T.check("hail: stand down", T.msg():find("we've been looking for you. Stand down and prepare to be collected.", 1, true) ~= nil, T.msg())
    T.eq("collectors: objective", RT.objectives.collection, "Fight the collectors")
    -- Sent at the Reach, one turns back to the Magpie.
    cs[2]:orderAttack(reach())
end)
T.closeComms()
T.wait(1)
T.step("kept on the Magpie", function()
    T.eq("retarget: back on the Magpie", collectors()[2]:getOrderTarget(), T.P())
    c0, ind0 = T.credits(), T.rep("Independent")
    for _, s in ipairs(collectors()) do s:destroy() end
end)
T.waitFor("defended", function() return T.status() == "done" end, 3)
T.step("defended", function()
    T.eq("defended: outcome", T.flag("collection_arc_done"), "defended")
    T.eq("defended: +2,500", T.credits() - c0, M_c.PAY)
    T.eq("defended: Independent +150", T.rep("Independent") - ind0, M_c.REP)
    T.check("defended: the Foreman pays, and the scrap", T.msg():find("We'll make that back and more from the Concord ship scrap.", 1, true) ~= nil
        and T.msg():find("They wanted that money to rebuild their fleet, but", 1, true) ~= nil
        and T.msg():find("they'll think twice about coming around here again", 1, true) ~= nil, T.msg())
    T.check("defended: no objective", RT.objectives.collection == nil)
    T.check("defended: the jammer gone", T.st().jammer == nil)
    T.check("defended: Arbiter Line patrols back", PROX._suspended_zones["the Arbiter Line"] == nil)
end)
T.waitFor("achievement: Not Collected", function() return ACH.has("not_collected") end, 7)
T.step("news", function() T.eq("news: one line", T.rumors("COLLECTION_DONE"), 1) end)
T.closeComms()

-- ── Fleeing ──────────────────────────────────────────────────────────────────
T.step("jammed again, collectors in", function()
    T.jump("jammed")
    T.action("Collectors now")
end)
T.waitFor("they come in again", function() return #collectors() == 3 end, 3)
T.step("out past the jammer", function()
    local rx, ry = reach():getPosition()
    T.moveTo(rx + (M_c.FLED_U + 3) * 1000, ry)
end)
T.waitFor("fled", function() return T.status() == "done" end, 3)
T.step("fled", function()
    T.eq("fled: outcome", T.flag("collection_arc_done"), "fled")
    T.check("fled: no pay", not T.flag("collection_rewarded"))
    T.check("fled: the jammer gone", T.st().jammer == nil)
    T.eq("fled: the news", T.rumors("COLLECTION_DONE"), 1)
end)
T.waitFor("fled: the collectors go home", function() return #collectors() == 0 end, 95)

-- ── The Magpie lost ──────────────────────────────────────────────────────────
T.step("jammed, then the Magpie is lost", function()
    T.jump("jammed")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("lost", function()
    T.eq("lost: outcome", T.flag("collection_arc_done"), "lost")
    T.eq("lost: done", T.status(), "done")
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.eq("GM hook: the seeds again", T.rumors("COLLECTION_SEED"), 3)
        T.check("GM hook: no jammer", T.st().jammer == nil)
        T.moveNear("Calder's Reach", 5000)
    end},
    {key = "jammed", phase = "jammed", check = function()
        T.check("GM jammed: sprung", T.flag("collection_sprung"))
        T.check("GM jammed: the jammer", T.st().jammer ~= nil and T.st().jammer:isValid())
        T.action("Collectors now")
        T.check("GM jammed: Collectors now", T.st().arrive_at <= getScenarioTime())
        T.restart()
        T.eq("next session: back to the hook, sprung again at the Reach", T.phase(), "hook")
        T.check("next session: no jammer until then", T.st().jammer == nil)
    end},
    {key = "done_defended", done = true, check = function()
        T.eq("GM defended: outcome", T.flag("collection_arc_done"), "defended")
        T.check("GM defended: no jammer", T.st().jammer == nil)
    end},
    {key = "done_fled", done = true, check = function()
        T.eq("GM fled: outcome", T.flag("collection_arc_done"), "fled")
    end},
    {key = "done_lost", done = true, check = function()
        T.eq("GM lost: outcome", T.flag("collection_arc_done"), "lost")
        T.restart()
        T.eq("next session: done", T.status(), "done")
    end},
})

T.deactivate({
    check = function()
        T.check("inactive: no briefing", SCIDB._entries["collection_brief"] == nil)
        T.eq("inactive: no seeds", T.rumors("COLLECTION_SEED"), 0)
        T.check("inactive: no jammer", T.st().jammer == nil)
        T.check("inactive: Arbiter Line patrols back", PROX._suspended_zones["the Arbiter Line"] == nil)
    end,
})
