-- Ship names dealt from a shuffled deck (RT.pickName, ee/ragtag/core/names.lua): every name in a pool comes up
-- before any repeats; a reshuffle keeps the latest quarter back, so a name never comes straight back; a name a
-- live ship has is passed over (kept for later); every name in use gives a numbered one. The game's pools use
-- it: job targets and the Pit (JOBS.uniqueName), patrols, defenders, escorts, tows, tow raiders, traffic.
--
-- Not covered: how the names read in play.

T.suite("core")

local POOL = {"Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"}
local spawned = {}

local function ship(name)
    local s = CpuShip():setTemplate("MT52 Hornet"):setFaction("Independent"):setCallSign(name)
    s:setPosition(90000, 90000 + #spawned * 1000)
    spawned[#spawned + 1] = s
    return s
end

T.step("the deck: every name before a repeat", function()
    local seen, dup = {}, nil
    for _ = 1, #POOL do
        local n = RT.pickName("test:deck", POOL)
        if seen[n] then dup = n end
        seen[n] = true
    end
    local count = 0
    for _ in pairs(seen) do count = count + 1 end
    T.eq("deck: all eight dealt once", count, #POOL)
    T.check("deck: no repeat within a pass", dup == nil, tostring(dup))
end)

T.step("the reshuffle: no name comes straight back", function()
    -- Many passes: the first names after a reshuffle are never among the last quarter (two) before it.
    local bad, last = 0, {}
    for pass = 1, 40 do
        local drawn = {}
        for i = 1, #POOL do drawn[i] = RT.pickName("test:reshuffle", POOL) end
        if pass > 1 then
            for i = 1, 2 do
                if drawn[i] == last[#POOL] or drawn[i] == last[#POOL - 1] then bad = bad + 1 end
            end
        end
        last = drawn
    end
    T.eq("reshuffle: the last two before never open the next pass", bad, 0)
end)

T.step("in use: passed over, kept for later", function()
    ship("Alpha"); ship("Bravo")
    local got = {}
    for _ = 1, #POOL - 2 do got[RT.pickName("test:inuse", POOL)] = true end
    T.check("in use: Alpha and Bravo not dealt while on the map", not got.Alpha and not got.Bravo)
    local count = 0
    for _ in pairs(got) do count = count + 1 end
    T.eq("in use: the other six dealt", count, #POOL - 2)
    for _, s in ipairs(spawned) do s:destroy() end
    spawned = {}
end)
T.wait(0.2)
T.step("in use: free again, dealt again", function()
    local got = {}
    for _ = 1, 2 do got[RT.pickName("test:inuse", POOL)] = true end
    T.check("in use: Alpha and Bravo come up once free", got.Alpha and got.Bravo)
end)

T.step("all in use: numbered, never a duplicate", function()
    local small = {"Kilo", "Lima"}
    ship("Kilo"); ship("Lima")
    local n = RT.pickName("test:full", small)
    T.check("full: a numbered name", n and (n:match("^Kilo %d+$") or n:match("^Lima %d+$")) ~= nil, tostring(n))
    for _, s in ipairs(spawned) do s:destroy() end
    spawned = {}
end)

T.step("the game's pools use the deck", function()
    -- Job targets (and the Pit): two in a row are never the same, and a run as long as the pool repeats nothing.
    local seen, dup, n = {}, nil, 0
    for _ = 1, 60 do
        local name = JOBS.corsairName()
        if seen[name] then dup = name end
        seen[name] = true
        n = n + 1
    end
    T.check("jobs: 60 Corsair names in a row, no repeat", dup == nil, tostring(dup))
    -- The tow raiders' outfits: two raiders on one tow never share a name, nor two tows in a row.
    local a1, a2 = RT.pickName("tow_raiders", TOW.INTERCEPT_NAMES), RT.pickName("tow_raiders", TOW.INTERCEPT_NAMES)
    T.check("tow raiders: two different outfits", a1 ~= a2, a1 .. " / " .. a2)
end)

T.step("pool sizes", function()
    T.check("tow raider outfits: at least 30", #TOW.INTERCEPT_NAMES >= 30, #TOW.INTERCEPT_NAMES)
end)
