-- ee/ragtag/core/upgrades.lua
-- The upgrade catalogue and applying upgrades to a ship (RT.UPGRADES, RT.applyUpgrade, ...).
-- Part of core (RT). Loaded by ee/ragtag/core.lua; do not require directly.

--------------------------------------------------------------------------------
-- Upgrades. Each apply() must be idempotent-safe when re-run on a fresh ship
-- (they are re-applied in purchase order at the start of every session).
-- Every upgrade belongs to a component `line`. A station's shipwright is a base for whole lines
-- (drift.lua `shop = {"hull", "reactor"}`): it sells every level of those lines, so a new level
-- is on sale wherever the levels below it are. RT.UPGRADE_LINES names them for the crew.
-- `requires` is the id it needs, or a list of ids any one of which will do; `excludes` is an id (or a
-- list) it can't be fitted alongside: a choice between two (the forward beam mount or the sniper
-- beam). RT.upgradeOpen(u, ship) checks both; RT.upgradeNeedsText / RT.upgradeExcludedBy say why not.
--------------------------------------------------------------------------------

RT.UPGRADE_LINES = {
    {id = "hull", name = "hull"}, {id = "shields", name = "shield"}, {id = "beams", name = "beam"},
    {id = "missiles", name = "missile rack"}, {id = "tubes", name = "torpedo tube"},
    {id = "engines", name = "engine"}, {id = "thrusters", name = "thruster"}, {id = "reactor", name = "reactor"},
    {id = "repair", name = "repair drone"}, {id = "sensors", name = "sensor"}, {id = "probes", name = "probe"},
    {id = "hangar", name = "shuttle bay"},
}

RT.PROBE_SPEED_STOCK = 1000   -- EE's stock scan probe speed, world units/s (60 U a minute)

-- The heavy freighter frame's numbers (the "heavy_frame" upgrade): multipliers on what the other upgrades set.
RT.HEAVY_FRAME = {
    model = "HeavyCorvetteGrey",
    hull = 1.5, shields = 1.3, energy = 1.25, racks = 1.5,
    speed = 0.9, turn = 0.85,           -- impulse and acceleration; turn rate
    beam_slot = 3,                      -- slots 0-1 the template's rear lasers, 2 the forward mount upgrade
    beam = {arc = 80, dir = 0, range = 1000, cycle = 7, damage = 5},   -- a dorsal turret, forward
    mine_dir = 180, mine_load = 15, mines = 4,   -- a rear mine tube (the user, 2026-12-15), mines only, four stowed
}

-- Beam upgrades work on every beam, whenever it was fitted. A mount (`beam_slot`) adds a beam; a
-- beam upgrade (`beam_mod(p, i)`, more damage or range) changes beam i, and its apply runs it on every
-- beam the ship has. RT.applyUpgrades puts the mounts on before the beam upgrades, and a mount fitted
-- later gets the beam upgrades the ship already has (RT.installUpgrade).
-- After any tube upgrade rebuilds the tubes (setWeaponTubeCount puts every tube back at medium), the
-- RT.onTubesRebuilt hooks run: an upgrade that changes a tube (the heavy bow tube, below) puts its change back.
RT._tube_hooks = RT._tube_hooks or {}
function RT.onTubesRebuilt(fn) RT._tube_hooks[#RT._tube_hooks + 1] = fn end
RT.onTubesRebuilt(function(p)
    if RT.hasUpgrade("heavy_bow", p) and (p:getWeaponTubeCount() or 0) >= 2 then
        pcall(function() p:setTubeSize(1, "large") end)
    end
end)
local function _tubesRebuilt(p)
    for _, fn in ipairs(RT._tube_hooks) do
        local ok, err = pcall(fn, p)
        if not ok then log("[RT] tube hook failed: " .. tostring(err)) end
    end
end

local function _beamAdd(p, i, damage, range)
    local r = p:getBeamWeaponRange(i)
    if r == nil or r <= 0 then return end
    p:setBeamWeapon(i, p:getBeamWeaponArc(i), p:getBeamWeaponDirection(i), r + range,
        p:getBeamWeaponCycleTime(i), p:getBeamWeaponDamage(i) + damage)
end

RT.UPGRADES = {
    {id = "hull_plating", line = "hull", name = "Salvaged hull plating", gm_name = "Hull armor", cost = 200,
     desc = "+50 hull.",
     apply = function(p) p:setHullMax(p:getHullMax() + 50); p:setHull(p:getHullMax()) end},
    {id = "shield_mk2", line = "shields", name = "Mk II shield emitters", gm_name = "Shield II", cost = 250,
     desc = "Shields to 100 / 100.",
     apply = function(p) p:setShieldsMax(100, 100); p:setShields(100, 100) end},
    {id = "forward_beams", line = "beams", name = "Forward beam mount", gm_name = "Fwd beams", cost = 300,
     excludes = "sniper_beam",
     desc = "Adds a forward-firing beam. Finally something pointing where you're going. (Instead of the sniper beam.)",
     beam_slot = 2, apply = function(p) p:setBeamWeapon(2, 50, 0, 1000, 6, 6) end},
    -- The other choice for the forward mount (same beam slot): a 5 degree arc that reaches 3U.
    {id = "sniper_beam", line = "beams", name = "Sniper beam", gm_name = "Sniper beam", gm_label = "Beams: sniper", cost = 350,
     excludes = "forward_beams",
     desc = "A forward beam with a 5 degree arc and a 3U reach, hitting harder and slower (8 damage every 8 s). "
         .. "Helm lines it up, Weapons does the rest. (Instead of the forward beam mount.)",
     beam_slot = 2, apply = function(p) p:setBeamWeapon(2, 5, 0, 3000, 8, 8) end},
    {id = "beam_coils", line = "beams", name = "Overclocked beam coils", gm_name = "Beam coils", cost = 250, requires = {"forward_beams", "sniper_beam"},
     desc = "+2 damage on every beam, including any fitted later.",
     beam_mod = function(p, i) _beamAdd(p, i, 2, 0) end},
    {id = "beam_coils_2", line = "beams", name = "Superconducting beam coils", gm_name = "Beam coils 2", cost = 800, requires = "beam_coils",
     desc = "+2 more damage on every beam, including any fitted later.",
     beam_mod = function(p, i) _beamAdd(p, i, 2, 0) end},
    {id = "engine_tune", line = "engines", name = "Black-market engine tune", gm_name = "Eng tune", cost = 200,
     desc = "Impulse 60 -> 75.",
     apply = function(p) p:setImpulseMaxSpeed(75, 37) end},
    {id = "engine_tune_2", line = "engines", name = "Redline injector bypass", gm_name = "Eng tune 2", cost = 1400, requires = "engine_tune",
     desc = "Impulse 75 -> 90, reverse 45. The warranty was void two owners ago.",
     apply = function(p) p:setImpulseMaxSpeed(90, 45) end},
    -- Impulse acceleration (forward and reverse), stock 10 on the Light Freighter: three levels to
    -- double it. Absolute values, like the engine tunes.
    {id = "impulse_accel", line = "engines", name = "Rewound impulse coils", gm_name = "Accel I", cost = 300,
     desc = "Impulse acceleration 10 -> 13, forward and reverse.",
     apply = function(p) p:setAcceleration(13, 13) end},
    {id = "impulse_accel_2", line = "engines", name = "High-flow plasma injectors", gm_name = "Accel II", cost = 1000, requires = "impulse_accel",
     desc = "Impulse acceleration 13 -> 16, forward and reverse.",
     apply = function(p) p:setAcceleration(16, 16) end},
    {id = "impulse_accel_3", line = "engines", name = "Courier-grade impulse drive", gm_name = "Accel III", cost = 2500, requires = "impulse_accel_2",
     desc = "Impulse acceleration 16 -> 20: twice the stock freighter's. Built for ships that are paid to arrive first.",
     apply = function(p) p:setAcceleration(20, 20) end},
    {id = "missile_racks", line = "missiles", name = "Extra missile racks", gm_name = "Missiles", cost = 150,
     desc = "+4 homing, +6 HVLI capacity.",
     apply = function(p)
        p:setWeaponStorageMax("Homing", p:getWeaponStorageMax("Homing") + 4)
        p:setWeaponStorageMax("HVLI", p:getWeaponStorageMax("HVLI") + 6)
        p:setWeaponStorage("Homing", p:getWeaponStorageMax("Homing"))
        p:setWeaponStorage("HVLI", p:getWeaponStorageMax("HVLI"))
     end},
    {id = "missile_racks_2", line = "missiles", name = "Even more missile racks", gm_name = "Missiles 2", cost = 450, requires = "missile_racks",
     desc = "+5 homing, +9 HVLI capacity: 12 homing and 20 HVLI in all.",
     apply = function(p)
        p:setWeaponStorageMax("Homing", p:getWeaponStorageMax("Homing") + 5)
        p:setWeaponStorageMax("HVLI", p:getWeaponStorageMax("HVLI") + 9)
        p:setWeaponStorage("Homing", p:getWeaponStorageMax("Homing"))
        p:setWeaponStorage("HVLI", p:getWeaponStorageMax("HVLI"))
     end},
    {id = "front_tube", line = "tubes", name = "Bow torpedo tube", gm_name = "Bow tube", cost = 350,
     desc = "Adds a forward missile tube.",
     apply = function(p)
        -- setWeaponTubeCount rebuilds all tubes, so re-set both directions.
        p:setWeaponTubeCount(2)
        p:setWeaponTubeDirection(0, 180)
        p:setWeaponTubeDirection(1, 0)
        _tubesRebuilt(p)
     end},
    {id = "side_tubes", line = "tubes", name = "Broadside torpedo tubes", gm_name = "Side tubes", cost = 1350, requires = "front_tube",
     desc = "Adds a tube on each side: four tubes, one facing every way.",
     apply = function(p)
        p:setWeaponTubeCount(4)   -- rebuilds all tubes: set every direction again
        p:setWeaponTubeDirection(0, 180)
        p:setWeaponTubeDirection(1, 0)
        p:setWeaponTubeDirection(2, -90)
        p:setWeaponTubeDirection(3, 90)
        _tubesRebuilt(p)
     end},
    -- The bow tube refitted large (the user, 2026-12-23: once the Road to Ostia's gift at Arbiter, now sold, and only
    -- to a ship on the heavy frame; id kept, so a ship that was given it keeps it). Double damage and blast, half the
    -- speed and turn (the engine's missilesystem.cpp). Fits a bow tube first if the ship has none; a tube upgrade bought
    -- later rebuilds the tubes at medium, and the hook below puts the large bow back. The frame's mine tube is appended
    -- without a rebuild, so the order never matters.
    {id = "heavy_bow", line = "tubes", name = "Heavy bow tube", gm_name = "Heavy bow", cost = 5000,
     requires = "heavy_frame",
     desc = "The bow tube refitted to fire large missiles: double the damage and blast, half the speed and turn. "
         .. "The other tubes stay medium. Needs the heavy freighter frame.",
     apply = function(p)
        if (p:getWeaponTubeCount() or 0) < 2 then
            p:setWeaponTubeCount(2)
            p:setWeaponTubeDirection(0, 180)
            p:setWeaponTubeDirection(1, 0)
        end
        p:setTubeSize(1, "large")
     end},
    -- Repair drones (2026-12-21: Engineering's crew are robots; ids unchanged, so saves carry over). `crew = true`:
    -- sold at the shipwright as drones, not "installed"; the GUI theme draws them (ee/ragtag/gui/ragtag.theme.txt).
    {id = "repair_crew", line = "repair", name = "A pair of repair drones", gm_name = "Repair drones", gm_label = "Repair 4 drones", cost = 150, crew = true,
     desc = "Two more repair drones for Engineering (max 8).",
     available = function(p) return p:getRepairCrewCount() < 8 end,
     apply = function(p) p:setRepairCrewCount(math.min(p:getRepairCrewCount() + 2, 8)) end},
    {id = "repair_crew_2", line = "repair", name = "Another pair of drones", gm_name = "Repair drones 2", gm_label = "Repair 6 drones", cost = 150, crew = true,
     requires = "repair_crew", desc = "Two more repair drones for Engineering (max 8).",
     available = function(p) return p:getRepairCrewCount() < 8 end,
     apply = function(p) p:setRepairCrewCount(math.min(p:getRepairCrewCount() + 2, 8)) end},
    {id = "repair_crew_3", line = "repair", name = "Full drone complement", gm_name = "Repair drones 3", gm_label = "Repair 8 drones", cost = 150, crew = true,
     requires = "repair_crew_2", desc = "Two more repair drones for Engineering (max 8).",
     available = function(p) return p:getRepairCrewCount() < 8 end,
     apply = function(p) p:setRepairCrewCount(math.min(p:getRepairCrewCount() + 2, 8)) end},
    {id = "sensor_suite", line = "sensors", name = "Long-range sensor suite", gm_name = "Sensors", cost = 500,
     desc = "Long-range radar 30u -> 35u.",
     apply = function(p) p:setLongRangeRadarRange(35000) end},
    {id = "sensor_suite_2", line = "sensors", name = "Deep-field sensor array", gm_name = "Sensors 2", cost = 1000, requires = "sensor_suite",
     desc = "Long-range radar 35u -> 40u.",
     apply = function(p) p:setLongRangeRadarRange(40000) end},
    {id = "sensor_suite_3", line = "sensors", name = "Survey-grade sensor mast", gm_name = "Sensors 3", cost = 2000, requires = "sensor_suite_2",
     desc = "Long-range radar 40u -> 45u. Built for mapping the Drift; you'll use it to see trouble first.",
     apply = function(p) p:setLongRangeRadarRange(45000) end},
    -- The launch (core/shuttle.lua): a clamp on the hull and a small craft to go in it, flown from its own screens.
    -- Locked until the ship has done RT.LAUNCH_JOBS board jobs (the user, 2026-12-23: the launch changes play a lot;
    -- a crew gets to know the Drift as one small ship first).
    {id = "shuttle_bay", line = "hangar", name = "Shuttle bay and launch", gm_name = "Shuttle", cost = 1200,
     locked = function(p) return RT.launchGate(p) end,
     desc = "A docking clamp on the hull and a small launch to ride it: one forward laser, one forward tube with "
         .. "three HVLI, warp 1 only (faster, it rides the clamp). Docked, it recharges, repairs and reloads "
         .. "from the ship (its HVLI out of the ship's racks).Flown from its own Helm or Single Pilot screen. The yards fit a ship's first one only "
         .. "for a crew with 20 board jobs done.",
     apply = function(p) RT.passLaunchGate(p); RT.SHUTTLE.fitBay(p); RT.SHUTTLE.want(p) end},
    -- The bigger hull (the user, 2026-12-15: 20,000 cr, room for two launches, every upgrade carried over). The
    -- Light Freighter kept, rebuilt on a heavier frame: applied LAST (`last`), scaling whatever the other upgrades
    -- set, and a later purchase refits the whole ship (RT.refit) so the order never matters.
    {id = "heavy_frame", line = "hull", name = "Heavy freighter frame", gm_name = "Heavy frame", cost = 20000, last = true,
     locked = function(p) return RT.launchGate(p) end,   -- (it brings launches too: the shuttle bay's gate)
     desc = "The whole ship rebuilt on a heavy corvette frame, every fitting moved across: hull x1.5, shields x1.3, "
         .. "energy x1.25, missile racks x1.5, one more repair drone, a third beam mount, a rear mine tube with four "
         .. "mines, and room for two launches. "
         .. "Heavier: speed and acceleration -10%, turn -15%.",
     apply = function(p)
        RT.passLaunchGate(p)
        pcall(function() p:setModel(RT.HEAVY_FRAME.model) end)
        local F = RT.HEAVY_FRAME
        p:setHullMax(p:getHullMax() * F.hull); p:setHull(p:getHullMax())
        p:setShieldsMax(p:getShieldMax(0) * F.shields, p:getShieldMax(1) * F.shields)
        p:setShields(p:getShieldMax(0), p:getShieldMax(1))
        p:setMaxEnergy(p:getMaxEnergy() * F.energy); p:setEnergy(p:getMaxEnergy())
        for _, w in ipairs({"Homing", "HVLI", "EMP", "Nuke", "Mine"}) do
            local m = p:getWeaponStorageMax(w)
            if m > 0 then p:setWeaponStorageMax(w, math.floor(m * F.racks + 0.5)) end
        end
        -- The rear mine tube: appended to the tube list (setWeaponTubeCount would rebuild every tube and lose the
        -- others' directions and sizes, the heavy bow's included), mines only.
        if not p.components.missile_tubes then p:setWeaponTubeCount(0) end
        local tubes = p.components.missile_tubes
        tubes[#tubes + 1] = {}
        local mt = #tubes - 1
        p:setWeaponTubeDirection(mt, F.mine_dir)
        p:setWeaponTubeExclusiveFor(mt, "Mine")
        pcall(function() p:setTubeLoadTime(mt, F.mine_load) end)
        p:setWeaponStorageMax("Mine", F.mines); p:setWeaponStorage("Mine", F.mines)
        local fwd, rev = p:getImpulseMaxSpeed()
        p:setImpulseMaxSpeed(fwd * F.speed, (rev or fwd / 2) * F.speed)
        local acc = p:getAcceleration()
        p:setAcceleration(acc * F.speed, acc * F.speed)
        p:setRotationMaxSpeed(p:getRotationMaxSpeed() * F.turn)
        p:setRepairCrewCount(math.min(8, p:getRepairCrewCount() + 1))
        -- The third beam mount, with the beam upgrades the ship has (they apply to every beam).
        local b = F.beam
        p:setBeamWeapon(F.beam_slot, b.arc, b.dir, b.range, b.cycle, b.damage)
        for _, id in ipairs(RT.upgrades(p)) do
            local o = RT.upgradeById(id)
            if o and o.beam_mod then pcall(o.beam_mod, p, F.beam_slot) end
        end
        RT.SHUTTLE.fitBay(p); RT.SHUTTLE.want(p)
     end},
    {id = "fast_probes", line = "probes", name = "Overcharged probe capacitors", gm_name = "Fast probes", cost = 200,
     -- EE's stock probe speed is 1000 world units/s (60 U a minute). The Light Freighter's warp is
     -- 500 a level (warp 4: 2000): level 1 keeps pace with the ship at full warp, level 2 out-paces it.
     desc = "Scan probe speed 60 -> 120 U a minute: keeps pace with the ship at full warp.", probe_speed = 2000,
     apply = function(p) p:onProbeLaunch(function(ship, probe) probe:setSpeed(2000) end) end},
    {id = "ludicrous_probes", line = "probes", name = "Ludicrous-speed probe mod", gm_name = "Ludicrous", cost = 250, requires = "fast_probes",
     desc = "Scan probe speed 120 -> 180 U a minute: outruns the ship at full warp. They've hit the plaid.", probe_speed = 3000,
     apply = function(p) p:onProbeLaunch(function(ship, probe) probe:setSpeed(3000) end) end},
    -- The killdeer (core/killdeer.lua): a comms fitting, nothing to apply; Relay's button checks for it.
    {id = "killdeer", line = "probes", name = "Killdeer distress spoofer", gm_name = "Killdeer", cost = 300,
     desc = "Named for the killdeer, a bird that leads predators away from its nest by crying out and dragging a wing "
         .. "as if it were broken. Any probe can fake a distress call once: link it to Science and Relay gets "
         .. "\"Killdeer\". Concord patrols, port guards and lane pickets within 20U go to look. Don't be near it when "
         .. "they get there.",
     apply = function(p) end},
    -- Second tier: what it takes to survive Blackwater, the Boneyard and, eventually, the Maw.
    {id = "reactor_overhaul", line = "reactor", name = "Reactor overhaul", gm_name = "Reactor", cost = 200,
     desc = "+50% energy capacity.",
     apply = function(p) p:setMaxEnergy(p:getMaxEnergy() * 1.5); p:setEnergy(p:getMaxEnergy()) end},
    -- Coolant: the pool Engineering shares out among the systems, stock 10 (shown as 100%). More of it lets
    -- Engineering cool more systems at once; one system still takes at most 10. Absolute values.
    {id = "coolant_pump", line = "reactor", name = "Uprated coolant pumps", gm_name = "Coolant I", cost = 300,
     desc = "+10% coolant for Engineering to share among the systems (100% -> 110%).", coolant = 11,
     apply = function(p) p:setMaxCoolant(11) end},
    {id = "coolant_pump_2", line = "reactor", name = "Cryogenic coolant loop", gm_name = "Coolant II", cost = 800, requires = "coolant_pump",
     desc = "+25% coolant in all (110% -> 125%): run more systems hot at once.", coolant = 12.5,
     apply = function(p) p:setMaxCoolant(12.5) end},
    {id = "combat_thrusters", line = "thrusters", name = "Combat thrusters", gm_name = "Thrusters", cost = 300,
     desc = "Much stronger combat boost and strafe. Gets you out of trouble.",
     apply = function(p) p:setCombatManeuver(450, 300) end},
    -- Maneuvering thrusters: the turn rate, stock 10 degrees/s on the Light Freighter; three levels to
    -- 18 (capped there 2026-11-26: above the nimblest stock frigates' 15, below the fighters' 20 and 32).
    -- Absolute values.
    {id = "maneuver_thrusters", line = "thrusters", name = "Re-bored maneuvering jets", gm_name = "Turn I", cost = 200,
     desc = "Turn rate 10 -> 13 degrees a second.",
     apply = function(p) p:setRotationMaxSpeed(13) end},
    {id = "maneuver_thrusters_2", line = "thrusters", name = "Twin-nozzle thruster clusters", gm_name = "Turn II", cost = 800, requires = "maneuver_thrusters",
     desc = "Turn rate 13 -> 16 degrees a second.",
     apply = function(p) p:setRotationMaxSpeed(16) end},
    {id = "maneuver_thrusters_3", line = "thrusters", name = "Vectored thruster array", gm_name = "Turn III", cost = 2000, requires = "maneuver_thrusters_2",
     desc = "Turn rate 16 -> 18 degrees a second: quicker than any frigate in the Drift. Only fighters turn faster.",
     apply = function(p) p:setRotationMaxSpeed(18) end},
    {id = "hull_plating_2", line = "hull", name = "Armoured hull", gm_name = "Armor II", cost = 450, requires = "hull_plating",
     desc = "+100 hull.",
     apply = function(p) p:setHullMax(p:getHullMax() + 100); p:setHull(p:getHullMax()) end},
    {id = "hull_plating_3", line = "hull", name = "Reinforced bulkheads", gm_name = "Armor III", cost = 1100, requires = "hull_plating_2",
     desc = "+150 hull (400 in all).",
     apply = function(p) p:setHullMax(p:getHullMax() + 150); p:setHull(p:getHullMax()) end},
    {id = "heavy_beams", line = "beams", name = "Heavy beam emitters", gm_name = "Heavy beams", cost = 400, requires = "beam_coils",
     desc = "+400 range on every beam, including any fitted later.",
     beam_mod = function(p, i) _beamAdd(p, i, 0, 400) end},
    {id = "shield_mk3", line = "shields", name = "Military shield generators", gm_name = "Shield III", cost = 600, requires = "shield_mk2",
     desc = "Shields to 160 / 160. Concord military surplus, officially.",
     apply = function(p) p:setShieldsMax(160, 160); p:setShields(160, 160) end},
    {id = "shield_mk4", line = "shields", name = "Capital-grade shield array", gm_name = "Shield IV", cost = 1800, requires = "shield_mk3",
     desc = "Shields to 220 / 220. Meant for a ship three times this size.",
     apply = function(p) p:setShieldsMax(220, 220); p:setShields(220, 220) end},
}

local function _withBeamApply(u)
    if u.beam_mod and not u.apply then
        local mod = u.beam_mod
        u.apply = function(p) for i = 0, 15 do mod(p, i) end end
    end
    return u
end
for _, u in ipairs(RT.UPGRADES) do _withBeamApply(u) end

-- Add an upgrade to the catalogue from another layer (the missions layer's gifts: missions/ostia/gifts.lua).
-- def: as the entries above ({id, line, name, gm_name, cost, desc, apply | beam_mod, ...}); gift = true for
-- one that is never sold (no shipwright stocks it, the Science DB's Ship Upgrades leaves it out) but can be
-- granted (RT.grantUpgrade) and is in the GM's Ship Upgrades menu. Registered at load, before any ship's
-- upgrades are applied. Registering an id twice replaces the first.
function RT.registerUpgrade(def)
    _withBeamApply(def)
    for i, u in ipairs(RT.UPGRADES) do
        if u.id == def.id then RT.UPGRADES[i] = def; return def end
    end
    RT.UPGRADES[#RT.UPGRADES + 1] = def
    return def
end

-- The crew-facing name of a component line ("hull" -> "hull"), or the id itself.
function RT.upgradeLineName(line)
    for _, l in ipairs(RT.UPGRADE_LINES) do if l.id == line then return l.name end end
    return line
end

function RT.upgradeById(id)
    for _, u in ipairs(RT.UPGRADES) do
        if u.id == id then return u end
    end
    return nil
end

local function _ids(v)
    if v == nil then return {} end
    if type(v) == "table" then return v end
    return {v}
end

-- Does the ship have what `u` needs (any one of its `requires`)?
function RT.upgradeNeedsMet(u, ship)
    local req = _ids(u.requires)
    if #req == 0 then return true end
    for _, id in ipairs(req) do if RT.hasUpgrade(id, ship) then return true end end
    return false
end

-- The upgrade the ship has that rules `u` out (`excludes`, either way round), or nil.
function RT.upgradeExcludedBy(u, ship)
    for _, id in ipairs(_ids(u.excludes)) do
        if RT.hasUpgrade(id, ship) then return RT.upgradeById(id) end
    end
    for _, other in ipairs(RT.UPGRADES) do
        for _, id in ipairs(_ids(other.excludes)) do
            if id == u.id and RT.hasUpgrade(other.id, ship) then return other end
        end
    end
    return nil
end

-- An upgrade's lock (`locked = fn(ship) -> reason or nil`): a gate the shipwright explains instead of selling. It
-- holds back sales only: the GM's Ship Upgrades menu and scripts (RT.installUpgrade, RT.grantUpgrade) fit it anyway,
-- and a ship that already has it keeps it.
function RT.upgradeLocked(u, ship)
    if not (u and u.locked) then return nil end
    local ok, why = pcall(u.locked, ship)
    if ok then return why end
    return nil
end

-- The launch's gate (the shuttle bay and the heavy frame): RT.LAUNCH_JOBS jobs done in the campaign, all sessions
-- (STATS.jobsCompleted: the count the job achievements use, Steady Work to Lifer; the user, 2026-12-23). nil when
-- open, else what the shipwright tells the crew.
-- Once a ship has had a launch (the bay or the heavy frame fitted, bought or by the GM) the gate stays open for it
-- (record.launch_gate_passed): playtest 2026-12-28, the GM took the bay off so the crew could buy it again, and no
-- yard would sell it, the campaign's count being 8 (its statistics began mid-campaign).
RT.LAUNCH_JOBS = 20
function RT.passLaunchGate(ship)
    local rec = RT.valid(ship) and not (RT.isCraft and RT.isCraft(ship)) and RT.shipRecord(ship)
    if rec and not rec.launch_gate_passed then rec.launch_gate_passed = true end
end
function RT.launchGate(ship)
    local rec = RT.valid(ship) and RT.shipRecord(ship)
    if rec and rec.launch_gate_passed then return nil end
    local done = (STATS and STATS.jobsCompleted and STATS.jobsCompleted()) or 0
    if done >= RT.LAUNCH_JOBS then return nil end
    return string.format("the yards fit launches for crews with a record: %d jobs done, %d to go", done, RT.LAUNCH_JOBS - done)
end

-- Can `u` be fitted to the ship now (needs met, nothing excluding it; not whether it is owned)?
function RT.upgradeOpen(u, ship)
    return RT.upgradeNeedsMet(u, ship) and RT.upgradeExcludedBy(u, ship) == nil
end

-- "Forward beam mount or Sniper beam": what `u` needs, for the crew; nil when it needs nothing.
function RT.upgradeNeedsText(u)
    local names = {}
    for _, id in ipairs(_ids(u.requires)) do
        local r = RT.upgradeById(id)
        names[#names + 1] = r and r.name or id
    end
    if #names == 0 then return nil end
    return table.concat(names, " or ")
end

-- Apply a list of upgrade ids to a fresh ship: in order, but every beam upgrade after every mount,
-- so it reaches the beams bought after it too.
-- In purchase order, then the beam upgrades (every beam the mounts made), then an upgrade marked `last` (the
-- heavy frame: it scales whatever the others set, so it must see them all, in any purchase order).
function RT.applyUpgrades(p, ids)
    local later, last = {}, {}
    for _, id in ipairs(ids) do
        local u = RT.upgradeById(id)
        if u and u.last then last[#last + 1] = id
        elseif u and u.beam_mod then later[#later + 1] = id
        else RT.applyUpgrade(p, id) end
    end
    for _, id in ipairs(later) do RT.applyUpgrade(p, id) end
    for _, id in ipairs(last) do RT.applyUpgrade(p, id) end
end

-- Take the hull back to its template and fit every upgrade in its record again (RT.applyUpgrades' order), keeping
-- how damaged it is, its energy and its missiles (as fractions of the new maximums). For an upgrade bought onto a
-- ship that has a `last` one (the heavy frame), which has to scale the new one too.
function RT.refit(p)
    if not RT.valid(p) then return end
    local function frac(cur, max) return (max and max > 0) and (cur / max) or 1 end
    local hull = frac(p:getHull(), p:getHullMax())
    local fs, rs = frac(p:getShieldLevel(0), p:getShieldMax(0)), frac(p:getShieldLevel(1), p:getShieldMax(1))
    local energy = frac(p:getEnergy(), p:getMaxEnergy())
    local stock = {}
    for _, w in ipairs({"Homing", "HVLI", "EMP", "Nuke", "Mine"}) do stock[w] = p:getWeaponStorage(w) end
    RT.rebuildHull(p)
    RT.applyUpgrades(p, RT.upgrades(p))
    p:setHull(math.max(1, p:getHullMax() * hull))
    pcall(function() p:setShields(p:getShieldMax(0) * fs, p:getShieldMax(1) * rs) end)
    p:setEnergy(p:getMaxEnergy() * energy)
    for w, n in pairs(stock) do p:setWeaponStorage(w, math.min(n, p:getWeaponStorageMax(w))) end
end

-- Does the ship have an upgrade marked `last`?
local function _hasLast(p)
    for _, id in ipairs(RT.upgrades(p)) do
        local u = RT.upgradeById(id)
        if u and u.last then return true end
    end
    return false
end

function RT.applyUpgrade(p, id)
    local u = RT.upgradeById(id)
    if u == nil then return false end
    local ok, err = pcall(u.apply, p)
    if not ok then log("[RT] upgrade " .. id .. " failed: " .. tostring(err)) end
    return ok
end

-- Upgrades belong to a ship: they are in its record (core.lua, "Per-ship records") and are
-- applied to that ship only. `ship` defaults to the primary ship (for arcs; see core.lua).

-- The ship's upgrade ids, in purchase order. The record's own list: do not modify it.
function RT.upgrades(ship)
    local rec = RT.shipRecord(ship)
    return rec and rec.upgrades or {}
end

function RT.hasUpgrade(id, ship)
    for _, u in ipairs(RT.upgrades(ship)) do
        if u == id then return true end
    end
    return false
end

-- Credits the ship has put into upgrades (list price). Job tiers and arc triggers read it.
function RT.upgradeSpend(ship)
    local total = 0
    for _, id in ipairs(RT.upgrades(ship)) do
        local u = RT.upgradeById(id)
        total = total + (u and u.cost or 0)
    end
    return total
end

-- A ship's tier: how far it has come, by what it has put into upgrades (default: the primary ship). The job board
-- offers work by it (JOBS.maxTier is this), the Pit books bouts from tier 2, pirates and the GM read it. It is the
-- ship's progression, not the board's, so it lives here (2026-12-29: was JOBS.maxTier / JOBS.TIER_SPEND, which world
-- plugins and the shared layer had to reach up for). RT.TIER_SPEND[n]: the credits of upgrades tier n needs.
RT.TIER_SPEND = {[1] = 500, [2] = 1000}
RT.MAX_TIER = 2
function RT.tier(ship)
    if not RT.campaign then return 0 end
    local total = RT.upgradeSpend(ship)
    for n = RT.MAX_TIER, 1, -1 do
        if total >= RT.TIER_SPEND[n] then return n end
    end
    return 0
end

-- Record an upgrade on a ship and apply it. No charge, no log line. Saves.
function RT.installUpgrade(id, ship)
    ship = RT.carrierOf and RT.carrierOf(ship) or ship   -- a launch's upgrades are its carrier's (core/shuttle.lua)
    local rec = RT.shipRecord(ship)
    local p = RT.playerShip(ship) or RT.player
    local u = RT.upgradeById(id)
    if rec == nil or u == nil or RT.hasUpgrade(id, p) then return false end
    if RT.upgradeExcludedBy(u, p) then return false end   -- the other half of a choice is fitted
    local refit = RT.valid(p) and not u.last and _hasLast(p)   -- (before it is in the list)
    table.insert(rec.upgrades, id)
    if refit then
        -- The heavy frame scales what the others set: fit everything again, in order, with the frame last.
        RT.refit(p)
    elseif RT.valid(p) then
        RT.applyUpgrade(p, id)
        if u.beam_slot then   -- a new beam gets the beam upgrades the ship already has
            for _, other in ipairs(rec.upgrades) do
                local o = RT.upgradeById(other)
                if o and o.beam_mod then pcall(o.beam_mod, p, u.beam_slot) end
            end
        end
    end
    RT.saveCampaign()
    return true
end

-- Grant an upgrade for free (story reward, GM). Saves.
function RT.grantUpgrade(id, reason, ship)
    ship = RT.carrierOf and RT.carrierOf(ship) or ship
    local p = RT.playerShip(ship) or RT.player
    if not RT.installUpgrade(id, p) then return false end
    if RT.valid(p) then
        local u = RT.upgradeById(id)
        p:addToShipLog((u.crew and "Drones aboard: " or "Upgrade installed: ") .. u.name .. (reason and (" (" .. reason .. ")") or ""), "#80FF80")
    end
    RT.emit("upgrade", {id = id, how = "granted", reason = reason, ship = RT.valid(p) and p:getCallSign() or nil})
    return true
end

-- Take an upgrade off a ship (GM). The hull is rebuilt from its template and the remaining
-- upgrades re-applied, since an upgrade's effect cannot be undone piecemeal. Saves.
-- Rebuild a ship from its template, keeping its name, faction, position and heading: the only
-- way to take upgrades off (an upgrade's effect cannot be undone piece by piece). Hull, shields,
-- energy and missiles go back to the template's; the caller re-applies the upgrades it keeps.
function RT.rebuildHull(p)
    if not RT.valid(p) then return end
    local x, y = p:getPosition()
    local rot, cs, fac, tmpl = p:getRotation(), p:getCallSign(), p:getFaction(), p:getTypeName()
    -- setTemplate sets the template's own beams but leaves any extra slot as it was (the forward
    -- mount, slot 2): clear them all first.
    for i = 0, 15 do pcall(function() p:setBeamWeapon(i, 0, 0, 0, 0, 0) end) end
    -- Likewise its tubes: setTemplate sets the template's own and leaves any extra (the heavy frame's mine tube).
    pcall(function() p:setWeaponTubeCount(0) end)
    p:setTemplate(tmpl or RT.PLAYER_TEMPLATE)
    p:setCallSign(cs):setFaction(fac):setPosition(x, y):setRotation(rot)
    RT.provision(p)   -- the stock freighter loadout again (setTemplate brought the nuke back)
    -- setTemplate keeps the probe launcher's on-launch callback, so a removed probe upgrade would
    -- keep launching fast probes: back to stock speed (the upgrades still kept set it again).
    p:onProbeLaunch(function(ship, probe) probe:setSpeed(RT.PROBE_SPEED_STOCK) end)
end

-- `ids` without `id` and without everything that needed it, however deep (Shield III goes with
-- Shield II, Shield IV with Shield III). Levels set absolute values in purchase order, so keeping a
-- higher level without the one below would let the lower one be bought again and undo it.
-- Returns the ids kept and the ids removed (`id` first).
function RT.upgradesWithout(ids, id)
    local kept, removed = {}, {id}
    for _, uid in ipairs(ids) do
        if uid ~= id then kept[#kept + 1] = uid end
    end
    local changed = true
    while changed do
        changed = false
        local have = {}
        for _, uid in ipairs(kept) do have[uid] = true end
        for i = #kept, 1, -1 do
            local u = RT.upgradeById(kept[i])
            local req = u and _ids(u.requires) or {}
            if #req > 0 then
                local met = false
                for _, r in ipairs(req) do if have[r] then met = true end end
                if not met then
                    removed[#removed + 1] = table.remove(kept, i)
                    changed = true
                end
            end
        end
    end
    return kept, removed
end

-- Returns the ids removed (`id` and whatever needed it), or false when the ship does not have it.
function RT.revokeUpgrade(id, ship)
    ship = RT.carrierOf and RT.carrierOf(ship) or ship
    local rec = RT.shipRecord(ship)
    local p = RT.playerShip(ship) or RT.player
    if rec == nil or not RT.hasUpgrade(id, p) then return false end
    local kept, removed = RT.upgradesWithout(rec.upgrades, id)
    rec.upgrades = kept
    if RT.valid(p) then
        RT.rebuildHull(p)
        RT.applyUpgrades(p, kept)
        for _, rid in ipairs(removed) do
            local u = RT.upgradeById(rid)
            if u then p:addToShipLog("Upgrade removed: " .. u.name, "#FF8080") end
        end
    end
    RT.saveCampaign()
    return removed
end
