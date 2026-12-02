-- The controls a Lua pilot relies on (a ship flown from Lua instead of the engine's AI): with its
-- ai_controller removed, an AI ship stays without AI, turns to maneuvering_thrusters.target (a rotation:
-- heading - 90), flies forward and backward on impulse_engine.request, boosts and strafes on the combat
-- thrusters' requests, fires its beams by itself at weapons_target.entity, and loads and fires a tube on command.
--
-- Then PILOT (ee/ragtag/world/combat/pilot.lua) on top of them: the range each skill holds; a veteran with the longer beams
-- backs off a closer enemy to just outside its reach and hits it; a missile dodged; an asteroid behind it not
-- backed into; the arena's duel (spawned frozen, released by START, held by Freeze, logged with its skill and
-- loadout) and its GM screen.
--
-- Not covered: how well it fights (that is for the arena: Duel the pilot..., and the sim series). Numbers are
-- logged with [PILOT-PROBE].

T.suite("core")
require("ragtag/ships_used.lua")
require("ragtag/world/combat/bout.lua")
require("ragtag/world/combat/match.lua")
require("ragtag/world/combat/trim.lua")
require("ragtag/experiments/arena/arena.lua")
require("ragtag/experiments/arena/sim.lua")

local X, Y = 300000, 300000
local P, E
local m = {}
local function say(fmt, ...) log("[PILOT-PROBE] " .. string.format(fmt, ...)) end
local function angDiff(a, b) return math.abs((a - b + 180) % 360 - 180) end
local function pos(s) local x, y = s:getPosition(); return x, y end
local function hp(s)
    local t = s:getHull()
    for i = 0, (s:getShieldCount() or 0) - 1 do t = t + s:getShieldLevel(i) end
    return t
end

T.step("a ship without its AI", function()
    P = SIM.makeShip(X, Y, 0, "strong")   -- the strong loadout has a bow tube
    T.check("has an AI to begin with", P.components.ai_controller ~= nil)
    P.components.ai_controller = nil
    T.check("AI removed", P.components.ai_controller == nil)
    T.check("thrusters, impulse, combat thrusters", P.components.maneuvering_thrusters ~= nil and
        P.components.impulse_engine ~= nil and P.components.combat_maneuvering_thrusters ~= nil)
    T.check("beams and a tube", P:getBeamWeaponRange(0) > 0 and (P:getWeaponTubeCount() or 0) > 0,
        tostring(P:getWeaponTubeCount()))
    say("impulse %.0f, turn %.0f, accel %.0f, boost %.0f, strafe %.0f, beam0 range %.0f, tubes %d",
        P:getImpulseMaxSpeed(), P:getRotationMaxSpeed(), (P:getAcceleration()),
        P.components.combat_maneuvering_thrusters.boost_speed or -1, P.components.combat_maneuvering_thrusters.strafe_speed or -1,
        P:getBeamWeaponRange(0), P:getWeaponTubeCount())
    m.rot0 = P:getRotation()
    P.components.maneuvering_thrusters.target = (m.rot0 + 90) % 360
end)
T.wait(7)   -- 90 degrees at 16 a second
T.step("turns to a set rotation", function()
    local r = P:getRotation()
    say("rotation %.1f -> %.1f (asked %.1f)", m.rot0, r, (m.rot0 + 90) % 360)
    T.check("turned to the target rotation", angDiff(r, (m.rot0 + 90) % 360) < 3, r)
    T.check("still no AI", P.components.ai_controller == nil)
    m.x, m.y = pos(P)
    P.components.impulse_engine.request = 1
end)
T.wait(5)
T.step("forward on impulse", function()
    local x, y = pos(P)
    local a = math.rad(P:getRotation())
    local along = (x - m.x) * math.cos(a) + (y - m.y) * math.sin(a)
    say("forward: %.0f along the nose in 5 s (speed now %.1f)", along, P.components.impulse_engine.actual or -1)
    T.check("moved forward", along > 100, along)
    P.components.impulse_engine.request = -1
    m.x, m.y = x, y
end)
T.wait(8)
T.step("backward on reverse impulse", function()
    local x, y = pos(P)
    local a = math.rad(P:getRotation())
    local along = (x - m.x) * math.cos(a) + (y - m.y) * math.sin(a)
    say("reverse: %.0f along the nose in 8 s (actual %.2f)", along, P.components.impulse_engine.actual or -1)
    T.check("slowed and backed off (moving tailward at the end)", (P.components.impulse_engine.actual or 0) < 0,
        P.components.impulse_engine.actual)
    P.components.impulse_engine.request = 0
end)
T.wait(6)
T.step("strafe", function()
    m.x, m.y = pos(P)
    m.charge0 = P.components.combat_maneuvering_thrusters.charge
    P.components.combat_maneuvering_thrusters.strafe_request = 1
end)
T.wait(1.5)
T.step("strafed sideways", function()
    local x, y = pos(P)
    local a = math.rad(P:getRotation() + 90)
    local side = (x - m.x) * math.cos(a) + (y - m.y) * math.sin(a)
    local c = P.components.combat_maneuvering_thrusters
    say("strafe: %.0f sideways in 1.5 s, charge %.2f -> %.2f", side, m.charge0 or -1, c.charge or -1)
    T.check("moved sideways", math.abs(side) > 100, side)
    c.strafe_request = 0
    m.x, m.y = x, y
    c.boost_request = 1
end)
T.wait(1.5)
T.step("boosted forward", function()
    local x, y = pos(P)
    local a = math.rad(P:getRotation())
    local along = (x - m.x) * math.cos(a) + (y - m.y) * math.sin(a)
    say("boost: %.0f forward in 1.5 s", along)
    T.check("boosted forward", along > 100, along)
    P.components.combat_maneuvering_thrusters.boost_request = 0
    P.components.impulse_engine.request = 0
end)
T.wait(3)

-- Beams: an idle enemy just off the nose, inside the beams' range.
T.step("an enemy ahead, targeted", function()
    local x, y = pos(P)
    local a = math.rad(P:getRotation())
    E = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(x + math.cos(a) * 700, y + math.sin(a) * 700)
    E:orderIdle()
    E:setCanBeDestroyed(false)
    m.e_hp = hp(E)
    if P.components.weapons_target then P.components.weapons_target.entity = E else P.components.weapons_target = {entity = E} end
    T.check("target set", P.components.weapons_target ~= nil and P.components.weapons_target.entity == E)
end)
T.wait(6)
T.step("beams fire at the target", function()
    local now = hp(E)
    say("beams: the enemy lost %.0f in 6 s", m.e_hp - now)
    T.check("the enemy took beam fire", now < m.e_hp - 1, string.format("%.0f -> %.0f", m.e_hp, now))
    T.check("still no AI", P.components.ai_controller == nil)
    P.components.weapons_target.entity = nil   -- stop shooting for the missile test
    m.homing0 = P:getWeaponStorage("Homing")
    local mt = P.components.missile_tubes
    say("tubes: %d, tube 1 direction %s, load time %s, state %s", #mt, tostring(mt[2].direction), tostring(mt[2].load_time),
        tostring(mt[2].state))
    P:commandLoadTube(1, "Homing")   -- the bow tube (tube 0 faces aft)
    m.load_at = T.now()
end)
T.waitFor("the bow tube loads", function()
    local st = P.components.missile_tubes[2].state
    m.state = st
    return st == "loaded" or st == 2
end, 25)
T.step("fire the bow tube", function()
    say("loaded in %.1f s (state %s), homing %d -> %d", T.now() - m.load_at, tostring(m.state), m.homing0 or -1,
        P:getWeaponStorage("Homing") or -1)
    P:commandFireTubeAtTarget(1, E)
end)
T.waitFor("a missile from it in flight", function()
    local x, y = pos(P)
    for _, o in ipairs(getObjectsInRadius(x, y, 5000)) do
        local ok, owner = pcall(function() return o.components.explode_on_touch.owner end)
        if ok and owner == P and o.components.missile_flight then m.missile = o; return true end
    end
    return false
end, 3)
T.step("missile fired", function()
    T.check("our missile", m.missile ~= nil)
    say("missile fired: homing left %d", P:getWeaponStorage("Homing") or -1)
end)

T.step("tidy up the controls", function()
    if RT.valid(P) then P:destroy() end
    if RT.valid(E) then E:destroy() end
end)

-- ── PILOT ────────────────────────────────────────────────────────────────────
require("ragtag/world/combat/pilot.lua")
local K = {}
local X2, Y2 = 400000, 300000

T.step("the range each skill holds", function()
    local rec = {beams = {reach = 1600}, skill = PILOT.skill("veteran")}
    T.eq("veteran: just outside a shorter reach", PILOT.desiredRange(rec, {reach = 1000}), 1000 + PILOT.SAFE)
    T.eq("veteran: no further than 0.92 of its own", PILOT.desiredRange(rec, {reach = 1500}), 1600 * 0.92)
    rec.skill = PILOT.skill("rookie")
    T.eq("rookie: brawls", PILOT.desiredRange(rec, {reach = 1000}), 1600 * PILOT.BRAWL)
    rec.skill = PILOT.skill("veteran")
    T.eq("veteran: a longer-reached target is brawled", PILOT.desiredRange(rec, {reach = 2000}), 1600 * PILOT.BRAWL)
end)

T.step("missile discipline by skill", function()
    local t = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(-800000, -800000)
    t:orderIdle()
    local function rec(id) return {skill = PILOT.skill(id), last_fire = -1e9, t_turn = 0} end
    local r = rec("rookie")
    T.check("rookie: not beyond its range", not PILOT.wantsToFire(r, t, 3000, 100))
    local fired = 0
    for _ = 1, 200 do if PILOT.wantsToFire(r, t, 1500, 100) then fired = fired + 1 end end
    T.check("rookie: hesitates", fired > 20 and fired < 120, fired)
    r.last_fire = 95
    T.check("rookie: a long gap between shots", not PILOT.wantsToFire(r, t, 1500, 100))
    local v = rec("veteran")
    T.check("veteran: fires in range", PILOT.wantsToFire(v, t, 3500, 100))
    v.last_fire = 95
    T.check("veteran: a gap between shots", not PILOT.wantsToFire(v, t, 3500, 100))
    local a = rec("ace")
    T.check("ace: holds a long shot at a steady target", not PILOT.wantsToFire(a, t, 3500, 100))
    T.check("ace: fires close in", PILOT.wantsToFire(a, t, 1500, 100))
    a.t_turn = 20
    T.check("ace: fires at a target turning hard", PILOT.wantsToFire(a, t, 3500, 100))
    a.t_turn, a.loaded_since = 0, 100 - PILOT.HOLD_MAX
    T.check("ace: fires a missile held too long", PILOT.wantsToFire(a, t, 3500, 100))
    t:destroy()
end)

T.step("a veteran with the longer beams, an enemy close in", function()
    K.p = SIM.makeShip(X2, Y2, 90, "decent")   -- heading 90: facing +x
    K.e = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(X2 + 600, Y2)
    K.e:orderIdle()
    K.e:setCanBeDestroyed(false)
    K.e_hp = hp(K.e)
    K.en = PILOT.beams(K.e).reach
    K.rec = PILOT.take(K.p, {skill = "veteran", foes = function() return {K.e} end})
    T.check("taken: no AI", K.p.components.ai_controller == nil and PILOT.isPiloted(K.p))
    T.check("held until engaged", not K.rec.active)
    PILOT.engage(K.p)
    say("veteran: own reach %.0f, the Adder's %.0f", K.rec.beams.reach, K.en)
end)
T.waitFor("it backs off and holds just outside the Adder's reach", function()
    PILOT.tick(T.now())
    return RT.dist(K.p, K.e) > K.en + 40 and hp(K.e) < K.e_hp - 5
end, 30)
T.step("kiting", function()
    local d = RT.dist(K.p, K.e)
    say("kiting: at %.0f (goal %.0f), the Adder lost %.0f", d, K.rec.range_goal or -1, K.e_hp - hp(K.e))
    T.check("outside the Adder's reach, inside its own", d > K.en and d < K.rec.beams.reach, d)
    T.check("its beams hit", hp(K.e) < K.e_hp)
    T.eq("its target", K.rec.target, K.e)
    PILOT.hold(K.p)
    T.check("held: no thrust", (K.p.components.impulse_engine.request or 0) == 0)
end)

-- A missile at it from a second ship: a skill that always dodges.
T.step("a missile at a pilot that always dodges", function()
    K.shooter = SIM.makeShip(X2 - 1200, Y2 + 1600, 0, "strong", "Corsairs")
    K.shooter.components.ai_controller = nil
    local sk = {id = "test", label = "Test", think = 0.1, aim = 0, kite = true, arcs = false, dodge = 1, boost = false}
    K.rec = PILOT.take(K.p, {skill = sk, foes = function() return {K.shooter} end})
    PILOT.engage(K.p)
    K.shooter:commandLoadTube(1, "Homing")
end)
T.waitFor("the shooter loads", function()
    PILOT.tick(T.now())
    return K.shooter.components.missile_tubes[2].state == "loaded"
end, 20)
T.step("fire", function()
    K.shooter:setRotation(math.deg(math.atan(-1600, 1200)))
    K.shooter:commandFireTubeAtTarget(1, K.p)
end)
T.waitFor("it sees the missile and dodges", function()
    PILOT.tick(T.now())
    return K.rec.dodges >= 1
end, 20)
T.step("dodged", function()
    say("dodge: %d seen, %d dodges", K.rec.missiles_seen, K.rec.dodges)
    T.check("missile seen", K.rec.missiles_seen >= 1)
    T.check("strafing", (K.p.components.combat_maneuvering_thrusters.strafe_request or 0) ~= 0)
    PILOT.hold(K.p)
    K.shooter:destroy()
end)

-- An asteroid behind it while it wants to back away from a close enemy.
T.step("an asteroid behind it", function()
    K.p:destroy()
    K.e:setPosition(X2, Y2 - 100000)
    K.p = SIM.makeShip(X2, Y2 + 20000, 90, "decent")
    K.e2 = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(X2 + 500, Y2 + 20000)
    K.e2:orderIdle()
    K.e2:setCanBeDestroyed(false)
    K.rock = Asteroid():setPosition(X2 - 450, Y2 + 20000)
    K.hull = K.p:getHull()
    K.rec = PILOT.take(K.p, {skill = "veteran", foes = function() return {K.e2} end})
    PILOT.engage(K.p)
end)
T.waitFor("it steers round the rock", function()
    PILOT.tick(T.now())
    return K.rec.rock_turns > 3
end, 6)
T.wait(6)
T.step("no collision", function()
    PILOT.tick(T.now())
    say("rocks: %d avoiding turns, rock %s, hull %.0f -> %.0f", K.rec.rock_turns, RT.valid(K.rock) and "still there" or "GONE",
        K.hull, K.p:getHull())
    T.check("the asteroid is still there", RT.valid(K.rock))
    T.check("no hull lost", K.p:getHull() >= K.hull - 0.1, K.p:getHull())
    K.p:destroy(); K.e:destroy(); K.e2:destroy()
    if RT.valid(K.rock) then K.rock:destroy() end
end)

-- ── The arena's duel ─────────────────────────────────────────────────────────
local A, home = nil, {}
T.step("duel: spawned frozen", function()
    A = T.P()
    home.x, home.y = A:getPosition()
    A:setPosition(500000, 300000)
    A:setHeading(0)
    BOUT.LOG_KEY = "ragtag.fightlog.test"
    BOUT._log = nil
    BOUT.clearLog()
    ARENA.reset()
    ARENA.setDistance(4)
    ARENA.state.duel.skill = "ace"
    T.eq("spawned", ARENA.spawnDuel(), 1)
    K.d = ARENA.state.enemies[1].ship
    T.check("piloted, held", PILOT.isPiloted(K.d) and not PILOT.ships[K.d].active)
    T.eq("hostile", K.d:getFaction(), ARENA.state.faction)
    T.check("roster text", ARENA.report():find("Duelist", 1, true) ~= nil, ARENA.report())
    -- MATCH: a piloted ship counts above its numbers.
    local r_ace = ARENA.state.predicted_r
    ARENA.state.duel.skill = "rookie"
    ARENA.spawnDuel()
    local r_rookie = ARENA.state.predicted_r
    T.check("R: an Ace is a harder match than a Rookie", r_ace and r_rookie and r_ace < r_rookie,
        tostring(r_ace) .. " vs " .. tostring(r_rookie))
    T.check("R: by the pilot factors", math.abs(r_rookie / r_ace - MATCH.PILOT_FACTOR.ace / MATCH.PILOT_FACTOR.rookie) < 0.01)
    ARENA.state.duel.skill = "ace"
    ARENA.spawnDuel()
    K.d = ARENA.state.enemies[1].ship
    T.check("START", ARENA.start())
    T.check("engaged", PILOT.ships[K.d].active)
end)
T.waitFor("duel: it goes for the crew", function()
    PILOT.tick(T.now()); ARENA.tick(T.now())
    return PILOT.ships[K.d].target == A
end, 5)
T.step("duel: freeze and clear", function()
    T.check("freeze", ARENA.freeze())
    T.check("held", not PILOT.ships[K.d].active)
    ARENA.clear()
    local rows = BOUT.rows()
    local r = rows[#rows]
    T.eq("logged: the pilot factor", r and r.pilot_factor, MATCH.PILOT_FACTOR.ace)
    T.check("logged: the duel", r and r.slot == "duel" and r.duel_skill == "ace" and r.duel_loadout == "decent",
        r and (tostring(r.slot) .. " " .. tostring(r.duel_skill)))
    T.check("gone", not RT.valid(K.d))
end)

T.step("duel: the GM screen", function()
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
        ARENA.reset()
        ARENA.showGM()
        press("Duel the pilot...")
        press("Pilot: Veteran")
        T.eq("gm: skill cycles", ARENA.state.duel.skill, "ace")
        press("Loadout: " .. SIM.loadout("decent").label)
        T.eq("gm: loadout cycles", ARENA.state.duel.loadout, "stock")
        press("Spawn duelist (frozen)")
        T.check("gm: spawned", #ARENA.state.enemies == 1 and ARENA.state.phase == "frozen")
        T.check("gm: back on the arena", has("START COMBAT"))
    end)
    addGMFunction, clearGMFunctions, addGMMessage = add, clear, msg
    T.check("gm: no error", ok, tostring(err))
end)

T.step("tidy up", function()
    ARENA.clear()
    ARENA.reset()
    BOUT.clearLog()
    A:setPosition(home.x, home.y)
end)
