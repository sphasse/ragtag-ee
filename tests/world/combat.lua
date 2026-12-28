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

-- ── ENCOUNTER: every fight, noticed and rated by its numbers ─────────────────
local X, fights, reports = nil, {}, {}
local J, rows0   -- a Concord warp jammer in the fight; the fight log's size before it closes
RT.on(function(ev)
    if ev.type == "fight" then fights[#fights + 1] = ev end
    if ev.type == "session_report" then reports[#reports + 1] = ev end
end)
T.step("ENCOUNTER: the toughness by the numbers", function()
    T.eq("rate: ship lost", ENCOUNTER.rate({outcome = "lost", min_hull_pct = 80, hull_lost_pct = 0}), "brutal")
    T.eq("rate: under 25%", ENCOUNTER.rate({outcome = "won", min_hull_pct = 20, hull_lost_pct = 80}), "brutal")
    T.eq("rate: under 50%", ENCOUNTER.rate({outcome = "won", min_hull_pct = 45, hull_lost_pct = 55}), "hard")
    T.eq("rate: 10% lost", ENCOUNTER.rate({outcome = "won", min_hull_pct = 85, hull_lost_pct = 15}), "solid")
    T.eq("rate: scratched", ENCOUNTER.rate({outcome = "won", min_hull_pct = 97, hull_lost_pct = 3}), "easy")
    T.eq("odds: R under 1", ENCOUNTER.oddsText(0.8), "outmatched")
    T.eq("odds: R about 1.3", ENCOUNTER.oddsText(1.3), "even")
    T.eq("odds: R 2", ENCOUNTER.oddsText(2.0), "favoured")
    -- Out in empty space with one raider beside the ship, nobody firing yet: no fight.
    for _, s in ipairs({E, N, F, G}) do if RT.valid(s) then s:destroy() end end
    A:setPosition(400000, 400000)
    A:setHull(A:getHullMax())
    X = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(403000, 400000)
    X:orderIdle()
    ENCOUNTER.QUIET_SECS = 3   -- (the test does not wait 20 s for the fight to end ...
    ENCOUNTER.MIN_SECS = 1     -- ... and its fight is shorter than a real one: under 5 s is a stray shot)
end)
T.wait(2)
T.step("ENCOUNTER: no shots, no fight", function()
    T.check("no fight while nobody is hurt", ENCOUNTER._open[A] == nil)
    A:setHull(A:getHullMax() * 0.4)   -- the raider's work
end)
T.waitFor("ENCOUNTER: damage with a hostile close: a fight", function() return ENCOUNTER._open[A] ~= nil end, 4)
T.step("ENCOUNTER: the fight", function()
    local f = ENCOUNTER._open[A]
    T.check("fight: the raider is in it", f.enemies[X] ~= nil)
    ENCOUNTER.creditKill(X, A)   -- the crew's kill (a script cannot deal damage with an instigator)
    X:destroy()
    -- A Concord warp jammer on the ship while the fight winds down: seen, and the ship inside its reach.
    local ax, ay = A:getPosition()
    J = WarpJammer():setPosition(ax + 500, ay):setRange(2000):setFaction("Concord Hostile")
    rows0 = #BOUT.rows()
end)
T.waitFor("ENCOUNTER: quiet: the fight closes", function() return #fights > 0 end, 8)
T.step("ENCOUNTER: what it recorded", function()
    local rec = fights[#fights].data
    T.eq("fight: the ship", rec.ship, A:getCallSign())
    T.eq("fight: the enemy", rec.enemies, "Adder MK5")
    T.eq("fight: its faction", rec.factions, "Corsairs")
    T.eq("fight: one kill", rec.kills, 1)
    T.eq("fight: won (every enemy destroyed)", rec.outcome, "won")
    T.eq("fight: down to 40% hull", rec.min_hull_pct, 40)
    T.eq("fight: 60% of the hull lost", rec.hull_lost_pct, 60)
    T.eq("fight: rated hard", rec.toughness, "hard")
    T.check("fight: the odds priced", rec.odds and rec.odds > 0 and rec.odds_text ~= nil, tostring(rec.odds))
    T.check("fight: kept for the session", ENCOUNTER.session[#ENCOUNTER.session] == rec)
    -- Into the fight log too (2026-12-20): a "field" row, with the encounter's numbers and the jammer.
    T.eq("fight log: one new row", #BOUT.rows() - rows0, 1)
    local row = BOUT.rows()[#BOUT.rows()]
    T.eq("fight log: a field fight", row.source, "field")
    T.eq("fight log: the ship", row.ship, A:getCallSign())
    T.eq("fight log: its outcome", row.outcome, "won")
    T.eq("fight log: the toughness", row.toughness, "hard")
    T.eq("fight log: the faction", row.factions, "Corsairs")
    T.check("fight log: the region", type(row.region) == "string" and row.region ~= "", tostring(row.region))
    T.check("fight log: the enemy recorded", tostring(row.enemy_types):find("Adder MK5", 1, true) ~= nil, tostring(row.enemy_types))
    T.check("fight log: the jammer seen", (row.jammers_seen or 0) >= 1, tostring(row.jammers_seen))
    T.check("fight log: time inside its reach", (row.jammed_secs or 0) >= 1, tostring(row.jammed_secs))
    T.eq("fight: the jammer on the event too", rec.jammers_seen, row.jammers_seen)
    local report = STATS.sessionReportText() or ""
    T.check("report: a FIGHTS section", report:find("FIGHTS", 1, true) ~= nil, report)
    T.check("report: the fight's line", report:find("Hard: Adder MK5 (Corsairs)", 1, true) ~= nil, report)
    -- The GM shows the crews the report: the director hears the session's end, with the fights.
    GMCONSOLE.showSessionReport()
    local ev = reports[#reports]
    T.check("session_report: sent", ev ~= nil)
    T.check("session_report: the report's text", ev and ev.data.text:find("FIGHTS", 1, true) ~= nil)
    T.check("session_report: the fights", ev and #ev.data.fights >= 1)
    T.check("session_report: the session's number", ev and (ev.data.session_num or 0) >= 1)
end)

-- The ship destroyed mid-fight with no player ship left (playtest 2026-12-28, in the Pit: the world plugins don't tick
-- then, so WORLD.update calls each one's shipsLost, and combat's closes the fight as lost). The test's own ship must
-- live, so the open fight is moved onto a stand-in that is destroyed.
local Y, D
T.step("ENCOUNTER: another fight", function()
    if RT.valid(J) then J:destroy() end
    A:setHull(A:getHullMax())
    local ax, ay = A:getPosition()
    Y = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(ax + 3000, ay)
    Y:orderIdle()
end)
T.wait(1.5)
T.step("ENCOUNTER: hurt", function() A:setHull(A:getHullMax() * 0.5) end)
T.waitFor("ENCOUNTER: the second fight opens", function() return ENCOUNTER._open[A] ~= nil end, 4)
T.step("ENCOUNTER: the ship destroyed", function()
    local ax, ay = A:getPosition()
    D = CpuShip():setTemplate("Adder MK5"):setFaction("Independent"):setPosition(ax, ay + 20000)
    local f = ENCOUNTER._open[A]
    ENCOUNTER._open[A], ENCOUNTER._open[D], f.ship = nil, f, D
    rows0 = #BOUT.rows()
    D:destroy()
end)
T.waitFor("ENCOUNTER: shipsLost closes it", function()
    WORLD.shipsLost(getScenarioTime())
    return #BOUT.rows() > rows0
end, 4)
T.step("ENCOUNTER: recorded as lost", function()
    local row = BOUT.rows()[#BOUT.rows()]
    T.eq("lost: a field row", row.source, "field")
    T.eq("lost: outcome", row.outcome, "lost")
    T.eq("lost: the event too", fights[#fights].data.outcome, "lost")
    T.check("combat: has shipsLost", WORLD._registry.combat.shipsLost ~= nil)
end)

T.step("tidy up", function()
    for _, s in ipairs({E, N, F, G, X, J, Y}) do if RT.valid(s) then s:destroy() end end
    ENCOUNTER.QUIET_SECS, ENCOUNTER.MIN_SECS = 20, 5
    TUNE.setDefaultDial(1.0)
    A:setHull(A:getHullMax())
    A:setPosition(home.x, home.y)
end)
