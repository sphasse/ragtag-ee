-- Combat (ee/ragtag/world/combat.lua): the world plugin for the combat files (world/combat/). It is
-- registered, loads BOUT, MATCH, TRIM and TUNE for the sandbox, and its GM menu and status show the fight log
-- and each ship's crew number, Pit skill and fights this run. TUNE: the enemies within range listed (not
-- neutrals, not far ones), a ship's dial and AI set (and only from its own values), the dial for new enemies
-- given to a hostile ship that turns up (and not to one tuned by hand), the AI by hull at the same first sight
-- (an Adder a fighter, a Phobos as built, a hand-set AI kept, nothing when switched off), and the GM's Combat
-- tuning screen.
-- The fight log itself: tests/core/bout.lua; the dial's levers: tests/core/trim.lua; the Pit: tests/world/pit.lua.
--
-- Not covered: a tuned ship's missiles in flight (TRIM.onMissile itself is tested in tests/core/trim.lua).

T.suite("world")

local A, E, N, F, G
local home = {}
local function near(a, b) return math.abs(a - b) < 1e-3 end

T.step("registered and loaded", function()
    T.check("combat: a world plugin", WORLD._registry.combat ~= nil)
    T.check("combat: on", WORLD.isEnabled("combat"))
    T.check("combat: BOUT loaded", BOUT ~= nil and BOUT.start ~= nil)
    T.check("combat: MATCH loaded", MATCH ~= nil and MATCH.offer ~= nil)
    T.check("combat: TRIM and TUNE loaded", TRIM ~= nil and TRIM.dialSettings ~= nil and TUNE ~= nil and TUNE.tick ~= nil)
    local before = 0
    for _, id in ipairs(WORLD._order) do
        if id == "combat" then before = 1 elseif id == "pit" then T.eq("combat: loaded before the Pit", before, 1) end
    end
end)

T.step("the GM's status", function()
    local labels = {}
    WORLD._registry.combat.gmMenu(function(l) labels[#labels + 1] = l end, function() end)
    T.eq("menu: the buttons", table.concat(labels, " | "), "Combat status | Combat tuning...")
    local s = COMBAT.statusText()
    T.check("status: the fight log", s:find("the fight log holds", 1, true) ~= nil, s)
    T.check("status: the ship", s:find(T.P():getCallSign() .. ": crew", 1, true) ~= nil, s)
    T.check("status: the Pit skill", s:find("Pit skill", 1, true) ~= nil, s)
    T.check("status: the tuning", s:find("new enemies get dial 1.00", 1, true) ~= nil, s)
end)

-- ── TUNE ─────────────────────────────────────────────────────────────────────
T.step("TUNE: which ships are listed", function()
    A = T.P()
    home.x, home.y = A:getPosition()
    A:setPosition(320000, 320000)
    E = CpuShip():setTemplate("Phobos T3"):setFaction("Corsairs"):setPosition(325000, 320000)
    E:orderIdle()
    N = CpuShip():setTemplate("Adder MK5"):setFaction("Independent"):setPosition(323000, 320000)
    N:orderIdle()
    F = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(350000, 320000)
    F:orderIdle()
    local list = TUNE.nearby()
    local found = {}
    for _, e in ipairs(list) do found[e.ship] = e.dist end
    T.check("listed: the enemy 5U away", found[E] ~= nil and math.abs(found[E] - 5000) < 10, tostring(found[E]))
    T.check("not listed: a neutral ship", found[N] == nil)
    T.check("not listed: an enemy 30U away", found[F] == nil)
end)

T.step("TUNE: one ship's dial and AI", function()
    local turn0 = E:getRotationMaxSpeed()
    local i = 0
    while (E:getBeamWeaponRange(i) or 0) <= 0 do i = i + 1 end
    local range0, cycle0 = E:getBeamWeaponRange(i), E:getBeamWeaponCycleTime(i)
    T.eq("dial: set", TUNE.setDial(E, 1.5), 1.5)
    T.check("dial: turn x1.25", near(E:getRotationMaxSpeed(), turn0 * 1.25), E:getRotationMaxSpeed())
    T.check("dial: beams fire 1.5x as often", near(E:getBeamWeaponCycleTime(i), cycle0 / 1.5))
    T.eq("dial: beam range never changes", E:getBeamWeaponRange(i), range0)
    T.eq("dial: kept within its range", TUNE.nudgeDial(E, 0.5), TRIM.DIAL_MAX)
    TUNE.setDial(E, 1.2)
    T.check("dial: from the ship's own values, never compounded", near(E:getRotationMaxSpeed(), turn0 * 1.1), E:getRotationMaxSpeed())
    T.eq("AI: fighter", TUNE.setAI(E, "fighter"), "fighter")
    T.eq("AI: handed to the engine", E.components.ai_controller.new_name, "fighter")
    T.eq("AI: cycles on", TUNE.cycleAI(E), "missilevolley")
    T.eq("AI: recorded", TUNE.aiOf(E), "missilevolley")
end)

T.step("TUNE: new enemies get the default dial", function()
    T.eq("default: set", TUNE.setDefaultDial(1.3), 1.3)
    G = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(320000, 326000)
    G:orderIdle()
    home.g_turn = G:getRotationMaxSpeed()
    TUNE._next_scan = 0
    TUNE.tick(T.now())
    T.eq("default: given to the new enemy", TUNE.dialOf(G), 1.3)
    T.check("default: applied", near(G:getRotationMaxSpeed(), home.g_turn * 1.15), G:getRotationMaxSpeed())
    T.eq("default: a ship tuned by hand keeps its own", TUNE.dialOf(E), 1.2)
    T.eq("default: not the neutral", TUNE.dialOf(N), 1.0)
    TUNE.setDefaultDial(1.0)
    -- AI by hull, at the same first sight: an Adder flies as a fighter; a Phobos keeps the base AI.
    T.eq("hull AI: the new Adder a fighter", TUNE.aiOf(G), "fighter")
    T.eq("hull AI: handed to the engine", G.components.ai_controller.new_name, "fighter")
    T.eq("hull AI: by hull", TUNE.ships[G].ai_by, "hull")
    local P2 = CpuShip():setTemplate("Phobos T3"):setFaction("Corsairs"):setPosition(320000, 314000)
    P2:orderIdle()
    TUNE._next_scan = 0
    TUNE.tick(T.now())
    T.eq("hull AI: a Phobos keeps the base AI", TUNE.aiOf(P2), nil)
    P2:destroy()
    local H = CpuShip():setTemplate("Adder MK8"):setFaction("Corsairs"):setPosition(314000, 320000)
    H:orderIdle()
    TUNE.setAI(H, "evasion")
    T.eq("hull AI: a ship given an AI by hand keeps it", TUNE.applyHullAI(H), nil)
    T.eq("hull AI: still evasion", TUNE.aiOf(H), "evasion")
    H:destroy()
    TUNE.hull_ai_on = false
    local H2 = CpuShip():setTemplate("Adder MK8"):setFaction("Corsairs"):setPosition(314000, 322000)
    H2:orderIdle()
    TUNE._next_scan = 0
    TUNE.tick(T.now())
    T.eq("hull AI: off, as built", TUNE.aiOf(H2), nil)
    H2:destroy()
    TUNE.hull_ai_on = true
end)

T.step("TUNE: the GM screen", function()
    local buttons = {}
    local add, clear, msg = addGMFunction, clearGMFunctions, addGMMessage
    local said
    addGMFunction = function(label, fn) buttons[#buttons + 1] = {label = label, fn = fn} end
    clearGMFunctions = function() buttons = {} end
    addGMMessage = function(t) said = t end
    local function has(l) for _, b in ipairs(buttons) do if b.label == l then return true end end return false end
    local function press(l)
        for _, b in ipairs(buttons) do if b.label == l then b.fn(); return true end end
        local all = {}
        for _, b in ipairs(buttons) do all[#all + 1] = b.label end
        T.check("gm: button '" .. l .. "'", false, table.concat(all, " | "))
        return false
    end
    local function pressStarting(prefix)
        for _, b in ipairs(buttons) do if b.label:sub(1, #prefix) == prefix then b.fn(); return true end end
        T.check("gm: a button starting '" .. prefix .. "'", false)
        return false
    end
    local ok, err = pcall(function()
        local back = false
        TUNE.showGM(function() back = true end)
        press("New enemies: 1.00 +")
        T.eq("gm: the default dial up", TUNE.default_dial, 1.1)
        press("New enemies: 1.10 -")
        T.eq("gm: and down", TUNE.default_dial, 1.0)
        press("AI by hull: ON")
        T.check("gm: AI by hull switched off", TUNE.hull_ai_on == false and has("AI by hull: OFF"))
        press("AI by hull: OFF")
        T.check("gm: and on", TUNE.hull_ai_on)
        pressStarting("Refresh (")
        T.check("gm: the list as text", said and said:find(E:getCallSign(), 1, true) ~= nil, said)
        press("All: dial -")
        T.eq("gm: every listed ship a step easier", TUNE.dialOf(E) .. "," .. TUNE.dialOf(G), "1.1,1.2")
        press("All: fighter AI")
        T.eq("gm: every listed ship a fighter", TUNE.aiOf(E) .. "," .. TUNE.aiOf(G), "fighter,fighter")
        pressStarting(E:getCallSign() .. " (")
        T.check("gm: the ship's page", has("Dial + (harder)"))
        press("Dial + (harder)")
        T.eq("gm: the ship a step harder", TUNE.dialOf(E), 1.2)
        press("Dial 1 (as built)")
        T.eq("gm: back to as built", TUNE.dialOf(E), 1.0)
        press("AI: fighter")
        T.eq("gm: AI cycles", TUNE.aiOf(E), "missilevolley")
        press("← Enemies")
        press("Show: within 20U")
        T.check("gm: the map selection view", has("Show: map selection"))
        press("← Combat")
        T.check("gm: back", back)
    end)
    addGMFunction, clearGMFunctions, addGMMessage = add, clear, msg
    T.check("gm: no error", ok, tostring(err))
end)

T.step("TUNE: a fight records the enemies' dial", function()
    local b = BOUT.start{source = "test", enemies = {G}}
    T.eq("bout: the tuned enemy's dial", b.info.en_dial, TUNE.dialOf(G))
    local b2 = BOUT.start{source = "test", enemies = {E}}
    T.eq("bout: nothing when as built", b2.info.en_dial, nil)
    BOUT.current = nil
end)

T.step("tidy up", function()
    for _, s in ipairs({E, N, F, G}) do if RT.valid(s) then s:destroy() end end
    TUNE.setDefaultDial(1.0)
    A:setPosition(home.x, home.y)
end)
