-- SIM (ee/ragtag/experiments/arena/sim.lua): the arena's unattended series. The AI stand-in (a Light Freighter with a loadout's
-- upgrades and full racks), a roster series of two short fights run one after another far from the player
-- ships, each logged by BOUT with source "sim", a fight that runs out of time logged as "timeout", the summary,
-- the arena handed back (roster restored, the player ships its side again), the spread series' groups in R
-- order, a mirror series (a ship type against its twin) at two difficulty dials with the GM's trim handed back,
-- the lab driver tools/combat_lab.py runs (LAB: rows printed, DONE), and the GM screen.
--
-- Not covered: who wins (the AI flies as it flies); fights are cut short (SIM.MAX_SECS) to keep the test quick.

T.suite("core")
require("ragtag/ships_used.lua")
require("ragtag/world/combat/bout.lua")
require("ragtag/world/combat/match.lua")
require("ragtag/world/combat/trim.lua")
require("ragtag/experiments/arena/arena.lua")
require("ragtag/experiments/arena/sim.lua")
BOUT.LOG_KEY = "ragtag.fightlog.test"
BOUT._log = nil

local A
local saved = {}

T.step("the stand-in", function()
    A = T.P()
    BOUT.clearLog()
    ARENA.reset()
    SIM.reset()
    local stock = SIM.makeShip(-600000, -600000, 0, "stock")
    local decent = SIM.makeShip(-610000, -600000, 0, "decent")
    T.check("stand-in: an AI ship", isObjectType(decent, "CpuShip"))
    T.check("stand-in: upgrades fitted (more hull)", decent:getHullMax() > stock:getHullMax(),
        decent:getHullMax() .. " vs " .. stock:getHullMax())
    T.check("stand-in: full racks", (decent:getWeaponStorage("Homing") or 0) > 0 and
        decent:getWeaponStorage("Homing") == decent:getWeaponStorageMax("Homing"))
    T.check("stand-in: not a player ship", not isObjectType(decent, "PlayerSpaceship"))
    stock:destroy(); decent:destroy()
end)

T.step("a roster series", function()
    saved.max, saved.gap = SIM.MAX_SECS, SIM.GAP_SECS
    SIM.MAX_SECS, SIM.GAP_SECS = 8, 0.5
    ARENA.add("Adder MK5", 1)
    ARENA.setDistance(3)
    SIM.state.repeats = 2
    local n, why = SIM.start("roster")
    T.eq("queued", n, 2, why)
    T.check("running", SIM.running())
    T.check("a second series is refused", SIM.start("roster") == nil)
end)

T.waitFor("the first fight starts", function()
    ARENA.tick(T.now()); SIM.tick(T.now())
    return SIM.state.phase == "fighting"
end, 5)

T.step("fighting far from the crews", function()
    local s = SIM.state.ship
    T.check("the stand-in is out", RT.valid(s))
    local x, y = s:getPosition()
    T.check("at SIM.HOME", math.abs(x - SIM.HOME[1]) < 100 and math.abs(y - SIM.HOME[2]) < 100, x .. "," .. y)
    T.eq("the arena's side is the stand-in", ARENA.side()[1], s)
    T.eq("the enemies are out and released", ARENA.state.phase, "fighting")
    T.check("predicted R", ARENA.state.predicted_r and ARENA.state.predicted_r > 0, tostring(ARENA.state.predicted_r))
    T.check("the real ship takes no part", RT.dist(A, s) > 50000)
end)

T.waitFor("both fights done", function()
    ARENA.tick(T.now()); SIM.tick(T.now())
    return not SIM.running()
end, 40)

T.step("logged and handed back", function()
    local rows = {}
    for _, r in ipairs(BOUT.rows()) do if r.source == "sim" then rows[#rows + 1] = r end end
    T.eq("two sim rows", #rows, 2)
    local r = rows[1]
    T.check("row: the stand-in", r and tostring(r.ship):find("SIM", 1, true) ~= nil, r and tostring(r.ship))
    T.check("row: series fields", r and r.sim_series == 1 and r.sim_loadout == "decent" and r.sim_kind == "roster")
    T.check("row: an outcome", r and (r.outcome == "won" or r.outcome == "lost" or r.outcome == "timeout"), r and r.outcome)
    T.check("row: predicted R", r and type(r.predicted_r) == "number")
    local res = SIM.state.results[MATCH.groupText({"Adder MK5"})]
    T.eq("summary: two fights counted", res and res.n, 2)
    T.check("summary text", SIM.summary():find("Adder MK5", 1, true) ~= nil, SIM.summary())
    T.eq("arena: the crews' side again", ARENA.state.side, nil)
    T.eq("arena: the roster back", ARENA.rosterText(), "1 x Adder MK5")
    T.eq("arena: nothing left", #ARENA.state.enemies, 0)
    T.check("stand-in gone", not RT.valid(SIM.state.ship))
    SIM.MAX_SECS, SIM.GAP_SECS = saved.max, saved.gap
end)

-- Flown by PILOT instead of the engine's AI.
T.step("a series flown by the pilot", function()
    require("ragtag/world/combat/pilot.lua")
    SIM.MAX_SECS, SIM.GAP_SECS = 6, 0.5
    SIM.state.repeats = 1
    T.eq("flown by: cycles to a pilot", SIM.cyclePilot(), PILOT.SKILLS[1].id)
    SIM.state.pilot = "veteran"
    T.eq("queued", SIM.start("roster"), 1)
end)
T.waitFor("piloted fight under way", function()
    ARENA.tick(T.now()); SIM.tick(T.now()); PILOT.tick(T.now())
    return SIM.state.phase == "fighting" and PILOT.isPiloted(SIM.state.ship)
end, 5)
T.step("piloted", function()
    T.check("no engine AI", SIM.state.ship.components.ai_controller == nil)
    T.check("engaged", PILOT.ships[SIM.state.ship].active)
end)
T.waitFor("piloted series done", function()
    ARENA.tick(T.now()); SIM.tick(T.now()); PILOT.tick(T.now())
    return not SIM.running()
end, 20)
T.step("logged as piloted", function()
    local rows = BOUT.rows()
    local r = rows[#rows]
    T.eq("row: flown by", r and r.sim_pilot, "veteran")
    T.check("summary says who flew", SIM.summary():find("Veteran", 1, true) ~= nil, SIM.summary())
    SIM.state.pilot = nil
    SIM.state.repeats = 2
    SIM.MAX_SECS, SIM.GAP_SECS = saved.max, saved.gap
end)

-- A mirror match at two dials: the first ship type only (a shard of one), against its twin.
T.step("a mirror series at two dials", function()
    SIM.MAX_SECS, SIM.GAP_SECS = 5, 0.5
    SIM.state.repeats = 1
    SIM.state.dials = {1.0, 1.5}
    SIM.state.shard = {1, 1000}
    ARENA.state.trim = TRIM.settings()
    ARENA.state.trim.overall = 0.9   -- the GM's own trim: put back after the series
    local n, why = SIM.start("mirror")
    T.eq("mirror: two fights (one type, two dials)", n, 2, why)
end)
T.waitFor("mirror: the first fight under way", function()
    ARENA.tick(T.now()); SIM.tick(T.now())
    return SIM.state.phase == "fighting"
end, 5)
T.step("mirror: the twin and the dial", function()
    local first = SIM.groups("mirror")[1][1]
    local ok, tn = pcall(function() return SIM.state.ship:getTypeName() end)
    T.eq("mirror: the stand-in is the enemy's twin", ok and tn, first)
    T.eq("mirror: the enemies at the first dial", ARENA.state.trim.dial, 1.0)
end)
T.waitFor("mirror series done", function()
    ARENA.tick(T.now()); SIM.tick(T.now())
    return not SIM.running()
end, 30)
T.step("mirror: logged per dial, the trim handed back", function()
    local rows, dials = {}, {}
    for _, r in ipairs(BOUT.rows()) do
        if r.sim_kind == "mirror" then rows[#rows + 1] = r; dials[#dials + 1] = tostring(r.sim_dial) end
    end
    T.eq("mirror: two rows", #rows, 2)
    T.eq("mirror: one at each dial", table.concat(dials, ","), "1.0,1.5")
    T.check("mirror: the stand-in named in the row", rows[1] and rows[1].sim_stand_in == rows[1].enemy_types,
        rows[1] and tostring(rows[1].sim_stand_in))
    T.eq("mirror: the dial in the trim fields", rows[2] and rows[2].trim_dial, 1.5)
    T.check("mirror: even on paper at dial 1", rows[1] and math.abs((rows[1].predicted_r or 0) - 1) < 0.01,
        rows[1] and tostring(rows[1].predicted_r))
    T.check("mirror: harder at dial 1.5", rows[2] and (rows[2].predicted_r or 9) < 1, rows[2] and tostring(rows[2].predicted_r))
    T.check("summary: per dial", SIM.summary():find("@ dial 1.50", 1, true) ~= nil, SIM.summary())
    T.eq("the GM's trim back", ARENA.state.trim.overall, 0.9)
    SIM.state.dials, SIM.state.shard, SIM.state.repeats = {}, nil, 2
    ARENA.state.trim = TRIM.settings()
    SIM.MAX_SECS, SIM.GAP_SECS = saved.max, saved.gap
end)

-- The lab driver (tools/combat_lab.py): a series from a config, every row printed, DONE at the end.
T.step("the enemies' AI", function()
    require("ragtag/world/combat/tune.lua")
    ARENA.state.enemy_ai = "hull"
    local a = CpuShip():setTemplate("Adder MK5"):setPosition(-640000, -600000)
    local p = CpuShip():setTemplate("Phobos T3"):setPosition(-650000, -600000)
    T.eq("by hull: an Adder a fighter", ARENA.applyEnemyAI(a), "fighter")
    T.eq("by hull: a Phobos as built", ARENA.applyEnemyAI(p), nil)
    ARENA.state.enemy_ai = "missilevolley"
    T.eq("one AI for all", ARENA.applyEnemyAI(p), "missilevolley")
    T.eq("handed to the engine", p.components.ai_controller.new_name, "missilevolley")
    ARENA.state.enemy_ai = nil
    T.eq("cycles: as built -> by hull", ARENA.cycleEnemyAI(), "hull")
    T.eq("label", ARENA.enemyAILabel(), "by hull")
    ARENA.state.enemy_ai = nil
    a:destroy(); p:destroy()
end)

T.step("the lab driver", function()
    require("ragtag/experiments/arena/lab.lua")
    SIM.MAX_SECS = 4
    local ok = LAB.run({kind = "mirror", repeats = 1, dials = {1.0}, shard = {1, 1000}, max_secs = 4,
                        enemy_ai = "fighter"})
    T.check("lab: started", ok and SIM.running())
    T.eq("lab: its own log key", BOUT.LOG_KEY, "ragtag.fightlog.lab")
end)
T.waitFor("lab: done", function()
    ARENA.tick(T.now()); SIM.tick(T.now()); LAB.tick()
    return not LAB.active
end, 20)
T.step("lab: rows printed", function()
    T.eq("lab: every row printed", LAB.printed, #BOUT.rows())
    T.eq("lab: one fight", #BOUT.rows(), 1)
    T.eq("lab: the enemies' AI in the row", BOUT.rows()[1] and BOUT.rows()[1].enemy_ai, "fighter")
    ARENA.state.enemy_ai = nil
    BOUT.clearLog()
    BOUT.LOG_KEY = "ragtag.fightlog.test"
    BOUT._log = nil
    SIM.state.dials, SIM.state.shard, SIM.state.repeats = {}, nil, 2
    SIM.MAX_SECS, SIM.GAP_SECS = saved.max, saved.gap
end)

T.step("the singles leave out ships that cannot move", function()
    local groups = SIM.groups("singles")
    local names = {}
    for _, g in ipairs(groups) do names[g[1]] = true end
    T.check("singles: no Defense platform", not names["Defense platform"])
    T.check("singles: an Adder", names["Adder MK5"])
end)

T.step("the spread series' groups", function()
    local groups = SIM.groups("spread")
    T.check("spread: several groups", groups and #groups >= 4, groups and #groups)
end)

T.step("the GM screen", function()
    local buttons = {}
    local add, clear, msg = addGMFunction, clearGMFunctions, addGMMessage
    addGMFunction = function(label, fn) buttons[#buttons + 1] = {label = label, fn = fn} end
    clearGMFunctions = function() buttons = {} end
    addGMMessage = function() end
    local function has(l) for _, b in ipairs(buttons) do if b.label == l then return true end end return false end
    local function press(l)
        for _, b in ipairs(buttons) do if b.label == l then b.fn(); return true end end
        local all = {}
        for _, b in ipairs(buttons) do all[#all + 1] = b.label end
        T.check("gm: button '" .. l .. "'", false, table.concat(all, " | "))
        return false
    end
    local ok, err = pcall(function()
        ARENA.showGM()
        press("Sim series...")
        press("Loadout: " .. SIM.loadout().label)
        T.eq("gm: loadout cycles", SIM.state.loadout, "stock")
        press("Repeats + (2)")
        T.eq("gm: repeats", SIM.state.repeats, 3)
        T.check("gm: the dials", has("Dials: the arena's trim"))
        press("Run: The arena's roster")
        T.check("gm: running", SIM.running())
        T.check("gm: the arena shows only the series", has("Sim series: 0/3 (stop...)") and not has("START COMBAT"))
        press("Sim series: 0/3 (stop...)")
        press("STOP the series")
        T.check("gm: stopped", not SIM.running())
        T.check("gm: the arena's buttons back", has("START COMBAT"))
    end)
    addGMFunction, clearGMFunctions, addGMMessage = add, clear, msg
    T.check("gm: no error", ok, tostring(err))
end)

T.step("tidy up", function()
    ARENA.clear()
    ARENA.reset()
    SIM.reset()
    BOUT.clearLog()
end)
