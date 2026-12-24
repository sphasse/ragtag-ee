-- Achievements fed by counters (stats.lua): warp jammers destroyed by the crew (PROX.makeJammer counts
-- them), Shroud Raider kills (every "combat_kill" counts by faction, STATS.killKey), the value of the
-- upgrades fitted to every ship (STATS.upgradeValue) and 100 jobs. Each counter is raised the way the
-- game raises it (a jammer and a raider destroyed by damage from the player ship, upgrades granted),
-- except jobs, whose count is set directly. A jammer that expires does not count, nor does a kill by
-- nobody.
--
-- Not covered: a real fight (damage is applied from Lua, as the player ship's).

T.suite("core")

local A

local function kill(e)
    local x, y = e:getPosition()
    applyDamageToEntity(e, 10000, {type = "kinetic", x = x, y = y, instigator = A})
end

T.step("setup", function()
    A = T.P()
    T.check("none earned yet", not ACH.has("clear_signal") and not ACH.has("lights_in_the_shroud"))
    T.eq("kill key", STATS.killKey("Shroud Raiders"), "kills_shroud_raiders")
    T.eq("kill key: a disguise counts for the real faction", STATS.killKey("Concord Hostile"), "kills_concord")
end)

T.step("a jammer expires, another is shot down", function()
    local x, y = A:getPosition()
    local gone = PROX.makeJammer(x + 30000, y)
    gone:destroy()
    local j = PROX.makeJammer(x + 3000, y)
    kill(j)
end)
T.wait(0.5)
T.step("one jammer counted", function()
    T.eq("jammers: only the one shot down", STATS.get("jammers_destroyed"), 1)
end)
T.waitFor("achievement: Clear Signal", function() return ACH.has("clear_signal") end, 7)

T.step("five Shroud Raiders", function()
    local x, y = A:getPosition()
    for i = 1, 5 do
        local s = CpuShip():setTemplate("Adder MK5"):setFaction("Shroud Raiders"):setPosition(x + 4000, y + i * 800)
        s:orderIdle()
        RT.reportKills(s)
        kill(s)
    end
    -- One nobody killed: it does not count.
    local s = CpuShip():setTemplate("Adder MK5"):setFaction("Shroud Raiders"):setPosition(x - 4000, y)
    RT.reportKills(s)
    applyDamageToEntity(s, 10000, {type = "kinetic", x = x, y = y})
end)
T.wait(0.5)
T.step("five counted", function()
    T.eq("raiders: five", STATS.get("kills_shroud_raiders"), 5)
end)
T.waitFor("achievement: Lights in the Shroud", function() return ACH.has("lights_in_the_shroud") end, 7)
T.step("not twenty yet", function() T.check("Shroud Hunter: not yet", not ACH.has("shroud_hunter")) end)

T.step("upgrades worth 1,000", function()
    local v0 = STATS.upgradeValue()
    T.check("fresh campaign: under 1,000", v0 < 1000, v0)
    for _, id in ipairs({"hull_plating", "shield_mk2", "forward_beams", "beam_coils", "engine_tune", "reactor_overhaul"}) do
        RT.grantUpgrade(id, "test", A)
    end
    T.check("value: 1,000 or more", STATS.upgradeValue() >= 1000, STATS.upgradeValue())
end)
T.waitFor("achievement: Fresh Paint", function() return ACH.has("fresh_paint") end, 7)

T.step("100 jobs", function()
    STATS.ensure().jobs.completed.delivery = 100
end)
T.waitFor("achievement: Lifer", function() return ACH.has("lifer") end, 7)

T.step("99,999 credits earned: not yet", function()
    STATS.ensure().credits_earned = 99999
end)
T.wait(4)
T.step("100,000 credits earned", function()
    T.check("Shiny: not at 99,999", not ACH.has("shiny"))
    STATS.ensure().credits_earned = 100000
end)
T.waitFor("achievement: Shiny", function() return ACH.has("shiny") end, 7)

T.step("the Science DB lists the new ones", function()
    local text = SCIDB.achievementsText()
    for _, name in ipairs({"Clear Signal", "Jammer Junkyard", "Fresh Paint", "Custom Job", "Ship of Theseus",
                           "Lights in the Shroud", "Shroud Hunter", "Lifer", "Shiny"}) do
        T.check("listed: " .. name, text:find(name, 1, true) ~= nil)
    end
    T.check("a Ship heading", text:find("SHIP", 1, true) ~= nil)
end)
