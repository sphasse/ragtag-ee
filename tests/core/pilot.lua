-- The controls a Lua pilot relies on (a ship flown from Lua instead of the engine's AI): with its
-- ai_controller removed, an AI ship stays without AI, turns to maneuvering_thrusters.target (a rotation:
-- heading - 90), flies forward and backward on impulse_engine.request, boosts and strafes on the combat
-- thrusters' requests, fires its beams by itself at weapons_target.entity, and loads and fires a tube on command.
--
-- Not covered: any pilot behaviour (there is none yet); numbers are logged with [PILOT-PROBE].

T.suite("core")
require("ragtag/ships_used.lua")
require("ragtag/bout.lua")
require("ragtag/match.lua")
require("ragtag/trim.lua")
require("ragtag/arena.lua")
require("ragtag/sim.lua")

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

T.step("tidy up", function()
    if RT.valid(P) then P:destroy() end
    if RT.valid(E) then E:destroy() end
end)
