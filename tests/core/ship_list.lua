-- The sandbox's "Create player ship" list (its getSpawnablePlayerShips): one "Light Freighter:
-- <name>" entry per named ship, the campaign ship first, then the other (stock) ships; the
-- generic auto-named Light Freighter is not listed. An entry makes a Light Freighter under that
-- name, which brings the record saved under it (credits, standing, upgrades), and its description
-- says what that record holds. A ship already flying is not made twice, and a lost campaign ship
-- is rebuilt by picking its entry. Losing every ship does not end the session (the user,
-- 2026-12-30: it used to end in EmptyEpsilon's victory screen): the GM is told how to rebuild, the
-- loss is noted, and the rebuilt ship comes back at its Port Vesper start spot. A = the primary
-- ship, W = Wren, N = the rebuilt primary, M = the primary rebuilt after every ship was lost.
--
-- Not covered: the screen itself (the test calls the entries' create functions, which is what
-- the screen's Create button does), and a client being sent back to it when its ship dies.

T.suite("core")

local A, W, N, M
local NAME

-- Watch for the session ending and for what the GM is told (the scenario calls these globals).
local won, gm_said = nil, {}
local _victory, _addGMMessage = victory, addGMMessage
victory = function(f) won = f or true; return _victory(f) end
addGMMessage = function(msg) gm_said[#gm_said + 1] = tostring(msg); return _addGMMessage(msg) end
local function told(text)
    for _, m in ipairs(gm_said) do if m:find(text, 1, true) then return true end end
    return false
end

local function entry(name)
    for _, e in ipairs(getSpawnablePlayerShips()) do
        if e[2] == "Light Freighter: " .. name then return e end
    end
    return nil
end

T.step("the list", function()
    A = T.P()
    NAME = RT.campaign.ship_name
    local list = getSpawnablePlayerShips()
    T.eq("list: the campaign ship first", list[1] and list[1][2], "Light Freighter: " .. NAME)
    local birds, generic, other = 0, false, false
    for _, e in ipairs(list) do
        if e[2]:find("Light Freighter: ", 1, true) == 1 then birds = birds + 1 end
        if e[2] == "Light Freighter" then generic = true end
        if e[2] == "Concord Enforcer" then other = true end
    end
    T.eq("list: ten named freighters", birds, 10)
    T.check("list: no generic auto-named freighter", not generic)
    T.check("list: the other player ships are still listed", other)
    T.check("list: the campaign ship is described as such", list[1][3]:find("the campaign ship", 1, true) ~= nil, list[1][3])
    T.check("list: and as flying now", list[1][3]:find("Flying now", 1, true) ~= nil, list[1][3])
end)

T.step("descriptions show the saved records", function()
    RT.campaign.extra_ships = RT.campaign.extra_ships or {}
    table.insert(RT.campaign.extra_ships, {name = "Wren", credits = 345, reputation = {}, upgrades = {"hull_plating"}})
    local e = entry("Wren")
    T.check("record: Wren is listed", e ~= nil)
    T.check("record: its credits", e[3]:find("345 credits", 1, true) ~= nil, e[3])
    local u = RT.upgradeById("hull_plating")
    T.check("record: its upgrades", e[3]:find(u.gm_name or u.name, 1, true) ~= nil, e[3])
    T.check("record: a ship never flown has none", entry("Osprey")[3]:find("No saved record", 1, true) ~= nil)
end)

T.step("pick Wren", function() W = entry("Wren")[1]() end)
T.wait(1)
T.step("Wren joins with its record", function()
    T.check("pick: a ship was made", RT.valid(W))
    T.eq("pick: under the picked name", W:getCallSign(), "Wren")
    T.eq("pick: the Light Freighter type", W:getTypeName(), "Light Freighter")
    T.check("pick: registered", RT.playerShip(W) == W)
    T.check("pick: not the primary", RT.players[1] == A)
    T.eq("pick: its saved credits", T.credits(W), 345)
    T.check("pick: its saved upgrade", RT.hasUpgrade("hull_plating", W))
    T.check("pick: listed as flying now", entry("Wren")[3]:find("Flying now", 1, true) ~= nil)
    -- Provisioned like the campaign ship (RT.provision), not as the template comes: no nuke, no
    -- mines, 2 homing, 2 repair crew (playtest: list ships had a nuke and a full crew).
    T.eq("loadout: no nuke rack", W:getWeaponStorageMax("Nuke"), 0)
    T.eq("loadout: no mine rack", W:getWeaponStorageMax("Mine"), 0)
    T.eq("loadout: 2 homing", W:getWeaponStorage("Homing"), 2)
    T.eq("loadout: 2 repair crew", W:getRepairCrewCount(), 2)
    T.eq("loadout: same nuke rack as the primary", W:getWeaponStorageMax("Nuke"), A:getWeaponStorageMax("Nuke"))
end)
T.wait(2.5)   -- the location line is refreshed every 2 s
-- Side-panel lines fit about 20 characters (RT.SIDE_LINE_MAX, playtest).
local function captions(p, prefix)
    local out = {}
    local f = p.components.custom_ship_functions
    for i = 1, #f do
        if tostring(f[i].name):sub(1, #prefix) == prefix then out[#out + 1] = tostring(f[i].caption) end
    end
    return out
end
T.step("every ship shows where it is, in 20 characters", function()
    local loc = captions(W, "rt_region_r")
    T.eq("location: Wren's Relay shows its location", #loc, 1)
    T.check("location: region and grid, no 'Location:'", loc[1] and not loc[1]:find("Location", 1, true), tostring(loc[1]))
    T.check("location: fits 20", loc[1] and #loc[1] <= RT.SIDE_LINE_MAX, tostring(loc[1]))
end)
T.step("one objective, one line, within 20", function()
    RT.setObjective("Deal with the audit", true, "test_obj")
    local shown = captions(W, "rt_objective_test_obj")
    T.eq("objective: one line", #shown, 1)
    T.eq("objective: the text as written, no prefix", shown[1], "Deal with the audit")
    RT.setObjective("Deal with the audit, deliver the AI to Rezkov", true, "test_obj")
    shown = captions(W, "rt_objective_test_obj")
    T.eq("objective: a too-long one is still one line", #shown, 1)
    T.check("objective: cut to 20 on the panel", #shown[1] <= RT.SIDE_LINE_MAX, shown[1])
    T.eq("objective: the full text is kept", RT.objectives.test_obj, "Deal with the audit, deliver the AI to Rezkov")
    RT.clearObjective("test_obj")
    T.eq("objective: cleared", #captions(W, "rt_objective_test_obj"), 0)
end)

T.step("a ship already flying is not made twice", function()
    local n = #RT.players
    T.check("twice: nothing made for Wren", entry("Wren")[1]() == nil)
    T.check("twice: nothing made for the campaign ship", entry(NAME)[1]() == nil)
    T.eq("twice: no new ship", #RT.players, n)
end)

T.step("the campaign ship is lost", function() A:destroy() end)
T.wait(1)
T.step("rebuild it from the list", function() N = entry(NAME)[1]() end)
T.wait(1)
T.step("it is the primary ship again", function()
    T.check("rebuilt: a ship was made", RT.valid(N))
    T.eq("rebuilt: the campaign's name", N:getCallSign(), NAME)
    T.check("rebuilt: first in the list", RT.players[1] == N)
    T.check("rebuilt: the arcs have their ship", ARC.player() == N)
    T.check("rebuilt: its record is the campaign", RT.shipRecord(N) == RT.campaign)
    T.eq("rebuilt: Wren keeps its own credits", T.credits(W), 345)
    local vx, vy = VERSE.at("Port Vesper", 1.5, 1.5)
    local x, y = N:getPosition()
    T.check("rebuilt: at its Port Vesper start spot", ARC.dist(x, y, vx, vy) < 100, string.format("%.0f, %.0f", x - vx, y - vy))
    T.check("rebuilt: the GM was told how", told("pick \"Light Freighter: " .. NAME .. "\""), table.concat(gm_said, " | "))
end)

-- ── Every ship lost: the session goes on ─────────────────────────────────────
local credits0, notes0
T.step("every ship is lost", function()
    RT.setCredits(800, N)
    credits0 = RT.campaign.credits
    notes0 = #RT.campaign.notes
    gm_said = {}
    N:destroy()
    W:destroy()
end)
T.wait(14)   -- the session used to end 12 s after the last ship died
T.step("no ship, and the session goes on", function()
    T.check("all lost: no ship alive", not RT.anyPlayerAlive())
    T.check("all lost: no victory screen", won == nil, tostring(won))
    T.eq("all lost: half the campaign's credits", RT.campaign.credits, credits0 / 2)
    T.eq("all lost: the GM told once, for the campaign ship", #gm_said, 1)
    T.check("all lost: how to rebuild it", told("pick \"Light Freighter: " .. NAME .. "\""), table.concat(gm_said, " | "))
    local note = RT.campaign.notes[#RT.campaign.notes] or ""
    T.check("all lost: noted in the campaign", #RT.campaign.notes > notes0 and note:find(NAME .. " was lost", 1, true) ~= nil, note)
    T.check("all lost: the campaign ship is offered", entry(NAME) ~= nil and entry(NAME)[3]:find("Flying now", 1, true) == nil)
end)
T.step("rebuild it from the list", function() M = entry(NAME)[1]() end)
T.wait(1)
T.step("playing again", function()
    T.check("again: a ship", RT.valid(M) and RT.anyPlayerAlive())
    T.check("again: the primary", RT.players[1] == M and ARC.player() == M)
    T.eq("again: the campaign's credits, after the loss", T.credits(M), credits0 / 2)
    local vx, vy = VERSE.at("Port Vesper", 1.5, 1.5)
    local x, y = M:getPosition()
    T.check("again: at Port Vesper", ARC.dist(x, y, vx, vy) < 100, string.format("%.0f, %.0f", x - vx, y - vy))
    T.check("again: still no victory screen", won == nil)
end)
