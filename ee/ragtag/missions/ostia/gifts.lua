-- ee/ragtag/missions/ostia/gifts.lua
-- The Road to Ostia's gifts: two upgrades the Republic fits when the crew takes a port, registered in
-- the upgrade catalogue (RT.registerUpgrade) as gifts: never sold, left out of the Science DB's Ship
-- Upgrades, in the GM's Ship Upgrades menu. Required by missions/ostia.lua.
--   heavy_bow      Arbiter: the bow tube large (kept after the mission)
--   military_fuel  Galen: fuel and coolant, until the mission ends (ostia.lua takes it back)

-- Arbiter's armoury: the bow tube refitted large (double damage and blast, half speed and turn: the
-- engine's missilesystem.cpp), fitting a bow tube first if the ship has none. The stern and broadside tubes
-- stay medium.
local function _largeBow(p)
    if (p:getWeaponTubeCount() or 0) >= 2 then pcall(function() p:setTubeSize(1, "large") end) end
end

RT.registerUpgrade{id = "heavy_bow", line = "tubes", name = "Heavy bow tube (Republic refit)", gm_name = "Heavy bow",
    cost = 0, gift = true,
    desc = "The bow tube refitted to fire large missiles: double the damage and blast, half the speed and turn. "
        .. "The other tubes stay medium. A gift of the Concord Republic, not for sale.",
    apply = function(p)
        if (p:getWeaponTubeCount() or 0) < 2 then
            p:setWeaponTubeCount(2)
            p:setWeaponTubeDirection(0, 180)
            p:setWeaponTubeDirection(1, 0)
        end
        p:setTubeSize(1, "large")
    end}

-- A tube upgrade bought later rebuilds the tubes at medium: put the large bow back.
RT.onTubesRebuilt(function(p)
    if RT.hasUpgrade("heavy_bow", p) then _largeBow(p) end
end)

-- Galen's quartermasters: every system but the reactor draws 2/3 of its power, every system heats 2/3 as
-- fast and takes coolant 1.5 times as fast (the ship's own values, multiplied: applied once to a fresh
-- ship, as every upgrade is).
RT.registerUpgrade{id = "military_fuel", line = "reactor", name = "Military-grade fuel and coolant", gm_name = "Mil fuel",
    cost = 0, gift = true,
    desc = "Republic military reactor fuel and coolant: systems draw a third less power, heat a third slower and "
        .. "take coolant half as fast again. A gift of the Concord Republic for the road to Ostia, not for sale.",
    apply = function(p)
        for _, sys in ipairs({"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive",
                              "frontshield", "rearshield"}) do
            pcall(function()
                if not p:hasSystem(sys) then return end
                if sys ~= "reactor" then p:setSystemPowerFactor(sys, p:getSystemPowerFactor(sys) * 2 / 3) end
                p:setSystemHeatRate(sys, p:getSystemHeatRate(sys) * 2 / 3)
                p:setSystemCoolantRate(sys, p:getSystemCoolantRate(sys) * 1.5)
            end)
        end
    end}
