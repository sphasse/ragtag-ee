-- PICKUP (ee/ragtag/world/shared/pickup.lua): the one pickup spawner for jobs, world plugins and core. A pod flown
-- into pays its credits to the ship's record and logs; goods are applied to the ship; on_pickup sees the owner and
-- can stop the rest. A launch's pickups (the carrier's credit, goods in the hold) are in tests/core/shuttle.lua.

T.suite("core")

local c0, pod
local seen = {}

T.step("into open space", function() T.moveTo(-60000, -60000) end)
T.wait(1.5)   -- arriving in a new region pays survey credits; let that land first (a CI run counted it, 2026-12-17)
T.step("a credits pod where the ship is", function()
    c0 = T.credits()
    local x, y = T.P():getPosition()
    pod = PICKUP.spawn{x = x + 50, y = y, callsign = "Test pod", desc = {"Small object", "A test pod"},
        credits = 40, reason = "test",
        on_pickup = function(obj, ship, owner) seen.ship, seen.owner = ship, owner end}
    T.check("spawned: a supply drop", RT.valid(pod) and pod:getCallSign() == "Test pod")
end)
T.waitFor("flown into: paid", function() return T.credits() > c0 end, 8)
T.step("paid once, to the ship", function()
    T.eq("credits: +40", T.credits() - c0, 40)
    T.check("on_pickup: the collecting ship", seen.ship == T.P())
    T.check("on_pickup: the owner is the ship itself (not a launch)", seen.owner == T.P())
    T.check("the pod is gone", not RT.valid(pod))
end)

T.step("goods and a stop", function()
    local p = T.P()
    -- Goods: applied to the ship at once (a launch would hold them: tests/core/shuttle.lua).
    p:setHull(p:getHullMax() - 30)
    PICKUP.collect({goods = {label = "a hull patch kit", apply = function(s) s:setHull(s:getHull() + 25) end}}, nil, p)
    T.eq("goods: applied to the ship", p:getHull(), p:getHullMax() - 5)
    -- on_pickup returning false stops the credits (the salvage job's cargo touched by a stranger).
    local before = T.credits()
    PICKUP.collect({credits = 50, on_pickup = function() return false end}, nil, p)
    T.eq("stopped: no credits", T.credits(), before)
    -- Credits from a function, rolled at the pickup.
    PICKUP.collect({credits = function() return 15 end}, nil, p)
    T.eq("credits from a function", T.credits(), before + 15)
    p:setHull(p:getHullMax())
end)
