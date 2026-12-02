-- Combat (ee/ragtag/world/combat.lua): the world plugin for the combat files (world/combat/). It is
-- registered, loads BOUT and MATCH for the sandbox, and its GM menu and status show the fight log and each
-- ship's crew number, Pit skill and fights this run. The fight log itself: tests/core/bout.lua; the Pit's
-- use of it: tests/world/pit.lua.

T.suite("world")

T.step("registered and loaded", function()
    T.check("combat: a world plugin", WORLD._registry.combat ~= nil)
    T.check("combat: on", WORLD.isEnabled("combat"))
    T.check("combat: BOUT loaded", BOUT ~= nil and BOUT.start ~= nil)
    T.check("combat: MATCH loaded", MATCH ~= nil and MATCH.offer ~= nil)
    local before = 0
    for _, id in ipairs(WORLD._order) do
        if id == "combat" then before = 1 elseif id == "pit" then T.eq("combat: loaded before the Pit", before, 1) end
    end
end)

T.step("the GM's status", function()
    local labels = {}
    WORLD._registry.combat.gmMenu(function(l) labels[#labels + 1] = l end, function() end)
    T.eq("menu: the status button", table.concat(labels, " | "), "Combat status")
    local s = COMBAT.statusText()
    T.check("status: the fight log", s:find("the fight log holds", 1, true) ~= nil, s)
    T.check("status: the ship", s:find(T.P():getCallSign() .. ": crew", 1, true) ~= nil, s)
    T.check("status: the Pit skill", s:find("Pit skill", 1, true) ~= nil, s)
end)
