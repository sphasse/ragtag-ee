-- Universe stations: every port (any station that is not Corsair or Hollow) is indestructible,
-- so a job or arc fight that comes to a port cannot take it off the map (playtest 2026-11-17:
-- Dustmote Salvage and Saint Brennan's Mission vanished mid-session). Corsair and Hollow
-- stations can still be destroyed, and a station that dies is reported ("station_destroyed").
--
-- Not covered: a real weapons fight at a port (the test applies damage directly).

T.suite("core")

local heard = {}
local bw
RT.on(function(ev) if ev.type == "station_destroyed" then heard[#heard + 1] = ev.data end end)

local function damage(s, amount)
    if not RT.valid(s) then return end   -- a destructible station can die on the first hit
    local x, y = s:getPosition()
    s:takeDamage(amount, "kinetic", x + 1000, y)
end

-- Every universe station carries Ragtag's radar icon for its size (VERSE.STATION_ICONS, the client zip's img/radar/),
-- Corsair and Hollow stations too; the rest of the radar trace (its colour by faction, its size) is the template's.
T.step("radar icons", function()
    local wrong = {}
    for _, d in ipairs(VERSE.STATIONS) do
        local s = RT.find(d.cs)
        local rt = RT.valid(s) and s.components.radar_trace
        if not (rt and rt.icon == VERSE.STATION_ICONS[d.tmpl]) then
            wrong[#wrong + 1] = d.cs .. " (" .. tostring(rt and rt.icon) .. ")"
        end
    end
    T.eq("icons: every station has Ragtag's for its size", table.concat(wrong, ", "), "")
    local vesper = RT.find("Port Vesper").components.radar_trace
    T.check("icons: the template's sizing kept", (vesper.max_size or 0) > 0, tostring(vesper.max_size))
end)

T.step("ports", function()
    local ports, protected = 0, 0
    for _, d in ipairs(VERSE.STATIONS) do
        if d.fac ~= "Corsairs" and d.fac ~= "Hollow" then
            ports = ports + 1
            local s = RT.find(d.cs)
            if RT.valid(s) and not s:getCanBeDestroyed() then protected = protected + 1
            else T.check("ports: " .. d.cs .. " is indestructible", false) end
        end
    end
    T.check("ports: the universe has ports", ports > 10, ports)
    T.eq("ports: every one is indestructible", protected, ports)
    for _, cs in ipairs({"Dustmote Salvage", "Saint Brennan's Mission"}) do
        local s = RT.find(cs)
        for _ = 1, 5 do damage(s, 100000) end
    end
end)
T.wait(1)
T.step("they survive a beating", function()
    for _, cs in ipairs({"Dustmote Salvage", "Saint Brennan's Mission"}) do
        T.check("ports: " .. cs .. " still there", RT.valid(RT.find(cs)))
    end
    T.eq("ports: no station reported lost", #heard, 0)
    bw = RT.find("Blackwater")
    T.check("hostile: a Corsair station can still be destroyed", bw:getCanBeDestroyed())
    for _ = 1, 10 do damage(bw, 100000) end
end)
T.waitFor("hostile: Blackwater is destroyed", function() return not RT.valid(bw) end, 3)
T.step("and reported", function()
    T.eq("report: one station lost", #heard, 1)
    T.eq("report: which one", heard[1] and heard[1].station, "Blackwater")
end)

-- Missile prices: RT.MISSILE_PRICE everywhere, unless a station has its own (The Road to Ostia: 0 at the
-- ports the crew takes); nil gives the usual price back.
local c0
T.step("missile prices", function()
    T.eq("price: the usual", RT.missilePrice("Port Vesper"), RT.MISSILE_PRICE)
    RT.setMissilePrice("Port Vesper", 0)
    T.eq("price: free here", RT.missilePrice(RT.find("Port Vesper")), 0)
    T.eq("price: not elsewhere", RT.missilePrice("Dustmote Salvage"), RT.MISSILE_PRICE)
    T.P():setWeaponStorage("HVLI", 0)
    c0 = T.credits()
end)
T.dock("Port Vesper")
T.talk("Port Vesper", {"Restock missiles (free)", "Fill HVLI"})
T.step("restocked for nothing", function()
    T.eq("free: full", T.P():getWeaponStorage("HVLI"), T.P():getWeaponStorageMax("HVLI"))
    T.eq("free: no charge", T.credits() - c0, 0)
    RT.setMissilePrice("Port Vesper", nil)
    T.eq("price: back to the usual", RT.missilePrice("Port Vesper"), RT.MISSILE_PRICE)
end)
T.closeComms()
