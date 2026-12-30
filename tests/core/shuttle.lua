-- The launch (RT.SHUTTLE, ee/ragtag/core/shuttle.lua; the "shuttle_bay" upgrade): sold at Port Vesper's shipwright
-- (and only there), bought through its menu; built once the ship is in open space, seated on the bow (facing the
-- carrier's heading, straight ahead of it, turning with it; its model shown slid aft onto the stern flank, the GM's
-- placement nudges move it; docked at an angle by its pilot, it is seated again); its
-- (a launch destroyed in a fight leaves "Crew remains" that bring its hold home); loadout (one forward laser, one
-- forward tube, three HVLI and nothing else, one repair drone; warp 1, no higher, at the Magpie's warp 1); the clamp (only a launch fits;
-- it rides along); the books (the carrier's credits, standing and upgrades; none of the carrier's upgrades fitted;
-- the shipwright won't sell to it); flown out and back (reloads its HVLI docked, out of the carrier's racks, waiting when they're empty); patrols don't pick it while it is
-- aboard; repaired, recharged and reloaded in the clamp; lost (no credits charged, not rebuilt, this session or the next; bought
-- again at a shipwright that fits shuttle bays, then built in open space); the bay taken off (the launch
-- and clamp go).
--
-- Not covered: flying it from a real Helm or Single Pilot screen, the launch and dock buttons' look.

T.suite("core")

local S = RT.SHUTTLE
local launch, c0, icon0, speed0

local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function angDiff(a, b) return math.abs((a - b + 180) % 360 - 180) end
-- Seated: facing the carrier's heading, and straight ahead of its centre, just clear of its hull.
local function seated(l, c)
    local lx, ly = l:getPosition()
    local cx, cy = c:getPosition()
    local bearing = math.deg(math.atan(ly - cy, lx - cx))
    return S.isAboard(l) and angDiff(l:getRotation(), c:getRotation()) < 2 and angDiff(bearing, c:getRotation()) < 2
end
local function offset(l)
    local m = l.components.mesh_render
    local o = m and m.mesh_offset
    return o and {o[1], o[2], o[3]} or nil
end

-- ── On sale ──────────────────────────────────────────────────────────────────
T.step("on sale at Port Vesper only", function()
    local u = RT.upgradeById("shuttle_bay")
    T.check("catalogue: there", u ~= nil)
    T.eq("catalogue: the hangar line", u.line, "hangar")
    for cs, info in pairs(RT.stations) do
        local yard = cs == "Port Vesper" or cs == "Hob's Landing" or cs == "Dustmote Salvage"
        T.eq("sold at " .. cs .. ": Port Vesper, Hob's Landing and Dustmote Salvage only", RT.stocks(info, "shuttle_bay"), yard)
    end
    T.check("no launch yet", S.of(T.P()) == nil)
    icon0 = T.P().components.radar_trace.icon
    T.check("icon: the ship's own (stock) before", icon0 ~= S.ICONS[1] and icon0 ~= S.ICONS[2], tostring(icon0))
    RT.setCredits(2000)
    -- The launch's gate (the user, 2026-12-23): 20 jobs done in the campaign, every session counted (the job
    -- achievements' count, STATS.jobsCompleted), not this session's.
    local done = STATS.ensure().jobs.completed
    for k in pairs(done) do done[k] = nil end
    done.delivery, done.salvage = 12, RT.LAUNCH_JOBS - 13   -- 19, from earlier sessions
end)
T.dock("Port Vesper")
T.talk("Port Vesper", {"Shipwright: browse upgrades"})
T.step("locked until 20 jobs: listed with the reason, not sold", function()
    T.check("locked: no Buy button", not T.hasReply("Buy Shuttle bay and launch"), table.concat(T.replies(), " | "))
    T.check("locked: the shipwright says why", T.msg():find("19 jobs done, 1 to go", 1, true) ~= nil, T.msg())
    T.check("locked: the frame too", RT.upgradeLocked(RT.upgradeById("heavy_frame"), T.P()) ~= nil)
    T.eq("the count: the job achievements' (all sessions)", STATS.jobsCompleted(), RT.LAUNCH_JOBS - 1)
    STATS.ensure().jobs.completed.tow = 1
    T.check("open at 20 jobs", RT.upgradeLocked(RT.upgradeById("shuttle_bay"), T.P()) == nil)
end)
T.closeComms()
T.talk("Port Vesper", {"Shipwright: browse upgrades", "Buy Shuttle bay and launch"})
T.step("bought", function()
    T.check("bought: installed", RT.hasUpgrade("shuttle_bay"))
    T.eq("bought: paid", RT.credits(), 800)
    T.check("bought: the clamp", T.P().components.docking_bay ~= nil)
end)
T.wait(1)
T.step("docked at the station: not built yet", function()
    T.check("waits for open space", S.of(T.P()) == nil)
end)
T.closeComms()
T.step("out into open space", function()
    T.undock()
    T.moveTo(-60000, -60000)
end)
T.waitFor("the launch is built", function() return S.of(T.P()) ~= nil end, 3)
T.step("the launch", function()
    launch = S.of(T.P())
    -- Built straight into its seat, so out of sight from the start: its name is kept aside (S.nameOf), its laser
    -- and impulse engine come back when it launches (checked under "out").
    T.eq("name: the Finch", S.nameOf(launch), "Finch")
    -- A second ship's launch while the Finch flies: "<ship>'s Finch".
    T.eq("name: a second ship's", RT.SHUTTLE.nameFor(T.secondShip()), T.secondShip():getCallSign() .. "'s Finch")
    T.eq("name: its own carrier keeps it", RT.SHUTTLE.nameFor(T.P()), "Finch")
    T.check("a craft of the Magpie", RT.isCraft(launch) and RT.carrierOf(launch) == T.P())
    T.eq("its type on the ship list: Launch Finch", launch:getTypeName(), "Launch Finch")
    T.eq("one tube", launch:getWeaponTubeCount(), 1)
    T.check("can dock", launch.components.docking_port ~= nil)
    T.eq("three HVLI", launch:getWeaponStorageMax("HVLI"), 3)
    T.eq("loaded", launch:getWeaponStorage("HVLI"), 3)
    T.eq("one repair drone (the stock fighter has 3)", launch:getRepairCrewCount(), 1)
    for _, w in ipairs({"Homing", "Nuke", "Mine", "EMP"}) do T.eq("no " .. w, launch:getWeaponStorageMax(w), 0) end
    local w = launch.components.warp_drive
    T.check("warp: fitted", w ~= nil)
    T.eq("warp: 1 and no higher", w and w.max_level, 1)
    T.eq("warp 1: the Magpie's", w and w.speed_per_level, T.P().components.warp_drive.speed_per_level)
    -- The template's impulse speed, for the launched ship to match.
    local probe = PlayerSpaceship():setTemplate(S.TEMPLATE):setPosition(-900000, -900000)
    speed0 = probe:getImpulseMaxSpeed()
    probe:destroy()
    T.check("impulse: the template has one", speed0 > 0, tostring(speed0))
    launch:setCanBeDestroyed(false)
end)
T.waitFor("seated on the bow", function() return seated(launch, T.P()) end, 5)
T.waitFor("aboard: out of sight", function() return launch.components.radar_trace == nil end, 3)
T.step("aboard", function()
    T.check("aboard: no blip, no name on the radars", launch.components.radar_trace == nil)
    -- Its model, on the stern flank: slid aft by the seat's distance plus S.PLACE.aft, out to starboard.
    local o = offset(launch)
    local d = dist(launch, T.P())
    T.check("seat: just clear of the hull (circles 80 + 40, plus the engine's 2)", math.abs(d - 121.5) < 2, string.format("%.1f", d))
    T.check("model: shown, slid aft onto the stern", o ~= nil and math.abs(o[1] - (d + S.PLACE.aft)) < 1, o and o[1])
    T.check("model: out to starboard", o ~= nil and math.abs(o[2] + S.PLACE.out) < 0.01, o and o[2])
    -- A small tug: EmptyEpsilon's space_tug model at S.MINI of its size.
    local lm, tug = launch.components.mesh_render, __model_data[S.MODEL].mesh_render
    T.eq("model: the tug", tostring(lm.mesh), tostring(tug.mesh))
    T.eq("model: the tug's colours", tostring(lm.texture), tostring(tug.texture))
    T.check("model: at S.MINI of its size", math.abs(lm.scale - tug.scale * S.MINI * S.PLACE.scale) < 0.01, lm.scale)
    T.eq("icon: the ship with one launch on its hull", T.P().components.radar_trace.icon, S.ICONS[1])
    T.check("aboard: no exhaust", launch.components.engine_emitter == nil)
    T.check("aboard: no impulse engine (no ghost dots on the radars)", launch.components.impulse_engine == nil)
    T.eq("aboard: no name label (callsign blank)", launch:getCallSign(), "")
    T.eq("aboard: its name kept", S.nameOf(launch), "Finch")
    T.eq("aboard: the ship list still reads Launch Finch (type name)", launch:getTypeName(), "Launch Finch")
    T.check("aboard: no beam arc", launch.components.beam_weapons == nil or launch:getBeamWeaponRange(0) == 0)
    T.check("aboard: close by", dist(launch, T.P()) < 600, string.format("%.0f", dist(launch, T.P())))
    T.check("aboard: in the ship list (its own screens)", RT.playerShip(launch) ~= nil)
    -- The books are the Magpie's.
    T.eq("books: the same credits", RT.credits(launch), RT.credits())
    local before = RT.credits()
    RT.addCredits(50, "test", launch)
    T.eq("books: paid to the launch, the Magpie has it", RT.credits(), before + 50)
    T.check("books: the Magpie's upgrades", RT.hasUpgrade("shuttle_bay", launch))
    T.eq("books: no record of its own", RT.shipRecord(launch), RT.campaign)
    -- Patrols don't pick it while it rides the clamp.
    local picks = PROX.livePlayers()
    local found = false
    for _, p in ipairs(picks) do if p == launch then found = true end end
    T.check("patrols: not a target aboard", not found)
    -- It rides along, and turns with the ship.
    local x, y = T.P():getPosition()
    T.P():setPosition(x + 30000, y)
    T.P():setRotation(T.P():getRotation() + 75)
end)
T.wait(1)
T.step("rides along", function()
    T.check("rides along: still aboard", S.isAboard(launch))
    T.check("rides along: still seated after the ship turned", seated(launch, T.P()),
        string.format("%.1f vs %.1f", launch:getRotation(), T.P():getRotation()))
    -- The GM's placement nudges move the model.
    S.nudge("aft", 5)
    S.nudge("scale", 0.1)
end)
T.wait(0.5)
T.step("the GM nudges the model", function()
    local o = offset(launch)
    T.check("nudge: 5 further aft", o ~= nil and math.abs(o[1] - (dist(launch, T.P()) + S.PLACE.aft)) < 1 and S.PLACE.aft == 45, o and o[1])
    local t = __model_data[S.MODEL].mesh_render.scale * S.MINI
    T.check("nudge: 10% bigger", math.abs(launch.components.mesh_render.scale - t * 1.1) < 0.01, launch.components.mesh_render.scale)
    T.check("nudge: the numbers for the GM", S.placementText():find("aft 45", 1, true) ~= nil, S.placementText())
    S.nudge("aft", -5)
    S.nudge("scale", -0.1)
    T.check("rides along: still beside her", dist(launch, T.P()) < 600, string.format("%.0f", dist(launch, T.P())))
    -- Its carrier's upgrades are never fitted to it.
    c0 = launch:getHullMax()
    RT.grantUpgrade("hull_plating")
end)
T.wait(1)
T.step("never fitted with the Magpie's upgrades", function()
    T.eq("hull: the launch's own", launch:getHullMax(), c0)
    -- A grant aimed at the launch goes to the Magpie.
    RT.grantUpgrade("combat_thrusters", nil, launch)
    T.check("grant to the launch: the Magpie's", RT.hasUpgrade("combat_thrusters"))
    -- Launch: out and away.
    launch:commandUndock()
end)
T.wait(2)
T.step("out", function()
    T.check("out: not aboard", not S.isAboard(launch))
    T.check("out: on the radars again (the template's blip)", launch.components.radar_trace ~= nil
        and tostring(launch.components.radar_trace.icon):find("fighter", 1, true) ~= nil)
    local rt, tt = launch.components.radar_trace, __ship_templates[S.TEMPLATE].radar_trace
    T.check("out: its blip at half size (smaller than the Magpie's)",
        math.abs(rt.max_size - (tt.max_size or 256) * S.ICON_SCALE) < 0.01
        and math.abs(rt.min_size - (tt.min_size or 16) * S.ICON_SCALE) < 0.01
        and math.abs(rt.radius - (tt.radius or 0) * S.ICON_SCALE) < 0.01,
        string.format("radius %.1f min %.1f max %.1f", rt.radius, rt.min_size, rt.max_size))
    T.check("out: the model back", launch.components.mesh_render ~= nil)
    local o = offset(launch)
    T.check("out: the model where the ship is (no stern offset)", o ~= nil and o[1] == 0 and o[2] == 0, o and (o[1] .. "," .. o[2]))
    local lm, tug = launch.components.mesh_render, __model_data[S.MODEL].mesh_render
    T.eq("out: still the small tug", tostring(lm.mesh), tostring(tug.mesh))
    T.check("out: at S.MINI of its size", math.abs(lm.scale - tug.scale * S.MINI) < 0.01, lm.scale)
    local le = launch.components.engine_emitter
    T.eq("out: the tug's two engines", le and #le, 2)
    T.check("out: blue exhaust, the tug's", le and le[1].color[3] == 1 and le[1].color[1] < 0.5, le and le[1].color[1])
    T.eq("icon: the ship's own again, the launch out", T.P().components.radar_trace.icon, icon0)
    T.eq("out: its name back", launch:getCallSign(), "Finch")
    T.eq("out: its type name back", launch:getTypeName(), "Launch")
    T.eq("out: its laser back", launch:getBeamWeaponRange(0), S.BEAM.range)
    T.eq("out: one beam, forward", launch:getBeamWeaponDirection(0), 0)
    T.eq("out: no second beam", launch:getBeamWeaponRange(1), 0)
    T.check("out: its impulse engine back", launch.components.impulse_engine ~= nil)
    T.eq("out: the template's impulse speed", launch:getImpulseMaxSpeed(), speed0)
    local found = false
    for _, p in ipairs(PROX.livePlayers()) do if p == launch then found = true end end
    T.check("patrols: out, it can be a target", found)
    launch:setWeaponStorage("HVLI", 1)   -- fired two
    T.P():setWeaponStorage("HVLI", 1)    -- and the Magpie has one to spare
    launch:setHull(20)                    -- shot up (of 60)
    launch:setEnergyLevel(100)            -- run down
    -- Back alongside, and dock.
    local x, y = T.P():getPosition()
    launch:setPosition(x, y + 500)
    launch:commandDock(T.P())
end)
T.waitFor("docked again", function() return S.isAboard(launch) end, 25)
T.waitFor("docked again from the side: seated on the bow again", function() return seated(launch, T.P()) end, 5)
T.waitFor("docked again: out of sight", function() return launch.components.radar_trace == nil end, 3)
T.step("docked again: the model on the stern", function()
    local o = offset(launch)
    T.check("docked again: model slid aft", o ~= nil and o[1] > 100, o and o[1])
end)
T.wait(2)
T.step("repairing in the clamp", function()
    T.check("repair: under way", launch:getHull() > 20 and launch:getHull() < launch:getHullMax(), launch:getHull())
end)
-- Reloaded from the Magpie's own racks (the user, 2026-12-29): one HVLI every S.RELOAD seconds, none when she's out.
T.waitFor("reload: one HVLI from the Magpie", function() return launch:getWeaponStorage("HVLI") == 2 end, S.RELOAD + 10)
T.step("reload: taken from her racks", function()
    T.eq("reload: the Magpie's one spare gone", T.P():getWeaponStorage("HVLI"), 0)
end)
T.wait(S.RELOAD + 2)
T.step("reload: none to spare, the launch waits", function()
    T.eq("reload: still two", launch:getWeaponStorage("HVLI"), 2)
    T.check("reload: said once", S._dry[launch] == true)
    T.P():setWeaponStorage("HVLI", 5)    -- restocked
end)
T.waitFor("reloaded docked", function() return launch:getWeaponStorage("HVLI") == 3 end, S.RELOAD + 10)
T.step("reload: the third from her racks", function()
    T.eq("reload: the Magpie down one", T.P():getWeaponStorage("HVLI"), 4)
    T.check("reload: no more said", S._dry[launch] == nil)
end)
T.waitFor("repaired docked (1 hull a second)", function() return launch:getHull() >= launch:getHullMax() end, 60)
T.waitFor("recharged docked", function() return launch:getEnergyLevel() >= launch:getEnergyLevelMax() - 1 end, 30)
T.step("resupplied", function()
    T.eq("resupplied: hull full", launch:getHull(), launch:getHullMax())
    T.eq("resupplied: HVLI full", launch:getWeaponStorage("HVLI"), 3)
    T.check("resupplied: energy full", launch:getEnergyLevel() >= launch:getEnergyLevelMax() - 1, launch:getEnergyLevel())
end)

-- Warp: asked for warp 4, it gives warp 1.
T.step("warp", function()
    launch:commandUndock()
end)
T.wait(1)
T.step("ask for warp 4", function()
    launch:setEnergyLevel(launch:getEnergyLevelMax())
    launch:commandWarp(4)
end)
T.waitFor("at warp", function() return (launch.components.warp_drive.current or 0) >= 0.99 end, 15)
T.wait(2)
T.step("warp 1 and no more", function()
    local w = launch.components.warp_drive
    T.check("warp: no higher than 1", w.current <= 1.001, tostring(w.current))
    local vx, vy = launch:getVelocity()
    local v = math.sqrt(vx * vx + vy * vy)
    T.check("warp 1: about 500 a second (30U a minute)", math.abs(v - 500) < 60, string.format("%.0f", v))
    launch:commandWarp(0)
end)
T.waitFor("out of warp", function() return (launch.components.warp_drive.current or 0) < 0.01 end, 15)

-- ── The shipwright won't sell to it ──────────────────────────────────────────
T.step("the launch at a shipwright", function()
    launch:commandUndock()
end)
T.wait(1)
T.actAs(function() return launch end)
T.dock("Port Vesper")
T.talk("Port Vesper", {"Shipwright: browse upgrades"})
T.step("refused", function()
    T.check("the yard fits the ship, not the launch", T.msg():find("We fit the ship, not its launch", 1, true) ~= nil, T.msg())
    -- Supplies for the ship: the Magpie short of hull, the launch buys a patch for her.
    T.P():setHull(T.P():getHullMax() - 80)
    c0 = RT.credits()
end)
T.closeComms()
T.talk("Port Vesper", {function() return "Buy supplies for the " .. T.P():getCallSign() end})
T.step("supplies: missile packs offered with the ship's racks full", function()
    local price = RT.missilePrice("Port Vesper")
    T.check("packs: 6 HVLI", T.hasReply(string.format("6 HVLI (%d cr)", 6 * price)), table.concat(T.replies(), " | "))
    T.check("packs: 4 Homing", T.hasReply(string.format("4 Homing (%d cr)", 4 * price)), table.concat(T.replies(), " | "))
    T.check("packs: no mines without mine racks", not T.hasReply("2 Mine"), table.concat(T.replies(), " | "))
    T.P():setWeaponStorage("HVLI", 0)   -- she has fired hers
    c0 = RT.credits()
end)
T.reply({function() return string.format("6 HVLI (%d cr)", 6 * RT.missilePrice("Port Vesper")) end})
T.step("supplies: an HVLI pack bought", function()
    T.eq("pack: in the hold, one slot", S.holdOf(launch)[1], "6 HVLI")
    T.eq("pack: paid from the ship's account", RT.credits(), c0 - 6 * RT.missilePrice("Port Vesper"))
    c0 = RT.credits()
end)
T.reply({"More supplies", "Hull patch (+50 hull, 120 cr)"})
T.step("supplies: bought for the ship", function()
    T.check("supplies: the patch in the launch's hold", S.holdOf(launch)[2] == "a hull patch (+50 hull)",
        tostring(S.holdOf(launch)[2]))
    T.eq("supplies: paid from the ship's account", RT.credits(), c0 - 120)
    T.check("supplies: the ship not patched yet", T.P():getHull() <= T.P():getHullMax() - 79)
    -- A port that gives missiles away (one the Road to Ostia took) gives the rest free too: the launch replaced
    -- the Ostia supply drop (2026-12-23).
    RT.setMissilePrice("Port Vesper", 0)
    c0 = RT.credits()
end)
T.reply({"More supplies"})
T.step("supplies: free at a port that gives missiles away", function()
    T.check("free: the HVLI pack", T.hasReply("6 HVLI (0 cr)"), table.concat(T.replies(), " | "))
    T.check("free: the energy cell", T.hasReply("Energy cell (+300 energy, 0 cr)"), table.concat(T.replies(), " | "))
    T.check("free: the hull patch", T.hasReply("Hull patch (+50 hull, 0 cr)"), table.concat(T.replies(), " | "))
end)
T.reply({"Energy cell (+300 energy, 0 cr)"})
T.step("supplies: the free cell", function()
    T.eq("free: nothing charged", RT.credits(), c0)
    T.eq("free: in the hold", S.holdOf(launch)[3], "an energy cell (+300 energy)")
    RT.setMissilePrice("Port Vesper", nil)
end)
T.closeComms()
T.undock()
T.actAs(nil)
T.step("supplies: home to the ship", function()
    local x, y = T.P():getPosition()
    launch:setPosition(x, y + 500)
    launch:commandDock(T.P())
end)
T.waitFor("supplies: docked, the patch goes to the ship", function() return T.P():getHull() >= T.P():getHullMax() - 31 end, 25)
T.step("supplies: unloaded", function()
    T.eq("supplies: the hold empty", #S.holdOf(launch), 0)
    T.eq("supplies: the HVLI pack in her racks (as much as fits)", T.P():getWeaponStorage("HVLI"),
        math.min(6, T.P():getWeaponStorageMax("HVLI")))
    T.P():setHull(T.P():getHullMax())
    launch:commandUndock()
end)
T.wait(1)

-- ── Pickups count for the ship ───────────────────────────────────────────────
-- The ship's salvage job: its launch collects the cargo for it. A munitions crate the launch picks up rides home in
-- its hold and restocks the ship when it docks.
local job
T.step("pickups: a salvage job for the ship", function()
    T.check("pickups: a launch's pickups count for its carrier", RT.pickupShip(launch) == T.P())
    T.check("pickups: any other ship's count for itself", RT.pickupShip(T.P()) == T.P())
    job = T.postJob(T.makeJob("salvage", "Port Vesper"))
end)
T.takeJob(function() return job end)
T.undock()
T.step("scan the cargo pod", function()
    T.check("the job is the ship's", job.ship == T.P())
    for _, ce in ipairs(job._cluster) do
        if ce.is_target then ce.marker:setScanStateByFaction("Independent", "simple") end
    end
end)
T.waitFor("the cargo container", function() return RT.valid(job.cargo_obj) end, 3)
T.step("the launch flies into it", function()
    if S.isAboard(launch) then launch:commandUndock() end
    local x, y = job.cargo_obj:getPosition()
    launch:setPosition(x, y)
end)
T.waitFor("pickups: the launch collected the ship's cargo", function() return job._found end, 8)
local hvli0, cash_c0
-- A custom line a ship shows on a station screen (its caption), or nil.
local function infoLine(ship, key)
    local fns = ship.components.custom_ship_functions
    if not fns then return nil end
    for i = 1, #fns do
        if fns[i].name == key then return fns[i].caption end
    end
end
T.step("a munitions crate", function()
    T.eq("cargo: the ship's job goes on", job.obj, "Return " .. job.cargo .. " to " .. job.origin)
    T.P():setWeaponStorage("HVLI", 0)
    hvli0 = launch:getWeaponStorage("HVLI")
    cash_c0 = RT.credits()
    local x, y = launch:getPosition()
    WORLD._registry["salvage"].spawnPod(x + 50, y, "missiles")
    -- Credits too ride home (the user, 2026-12-28: they used to reach the account at once).
    WORLD._registry["salvage"].spawnPod(x - 50, y, "credits", 40)
end)
T.waitFor("pickups: the crate and the credits are in the launch's hold", function() return #S.holdOf(launch) == 2 end, 8)
T.step("in the hold, not used", function()
    T.eq("hold: the crate", S.holdOf(launch)[1], "a munitions crate")
    T.eq("hold: the credits", S.cashOf(launch), 40)
    T.eq("hold: the account untouched", RT.credits(), cash_c0)
    -- Two lines on its Relay (the user, 2026-12-29): the Magpie's account, and what the Finch carries.
    T.eq("hold: the Finch's line", infoLine(launch, "rt_launch_cash_relay"), "Finch salvage: 40 cr")
    T.eq("hold: the Magpie's account beside it", infoLine(launch, "rt_credits_relay"),
        T.P():getCallSign() .. " credits: " .. cash_c0)
    T.eq("hold: on Operations too", infoLine(launch, "rt_launch_cash_operations"), "Finch salvage: 40 cr")
    T.eq("hold: the Magpie's own line unchanged", infoLine(T.P(), "rt_credits_relay"), "Credits: " .. cash_c0)
    T.eq("hold: the launch's racks untouched", launch:getWeaponStorage("HVLI"), hvli0)
    T.eq("hold: the ship not restocked yet", T.P():getWeaponStorage("HVLI"), 0)
    local x, y = T.P():getPosition()
    launch:setPosition(x, y + 500)
    launch:commandDock(T.P())
end)
T.waitFor("pickups: docked, the hold goes to the ship", function() return T.P():getWeaponStorage("HVLI") > 0 end, 25)
T.step("unloaded", function()
    T.eq("hold: empty", #S.holdOf(launch), 0)
    T.eq("hold: the credits to the account", RT.credits(), cash_c0 + 40)
    T.eq("hold: no credits left aboard", S.cashOf(launch), 0)
    T.eq("hold: the Finch's line at 0, still shown", infoLine(launch, "rt_launch_cash_relay"), "Finch salvage: 0 cr")
    T.eq("hold: the Magpie's account up 40 on the Finch", infoLine(launch, "rt_credits_relay"),
        T.P():getCallSign() .. " credits: " .. (cash_c0 + 40))
    T.eq("hold: the ship restocked (3 HVLI)", T.P():getWeaponStorage("HVLI"), math.min(3, T.P():getWeaponStorageMax("HVLI")))
    launch:commandUndock()
end)
T.wait(1)

-- ── Enemies fight the launch too (playtest 2026-12-28: the Pit's opponents never shot at the Finch) ──────────────
-- RT.orderAttack(attacker, ship) (core/aim.lua): the ship or a launch of its out flying within AIM.REACH, weighted by
-- nearness, kept AIM.HOLD s. The attacker here is frozen and unarmed (only its orders are checked).
local foe, foe2
local AIM = RT.AIM
-- Out, and staying out: a launch undocked while still flying in to dock docks anyway (seen on CI, 2026-12-28: out at
-- one look, aboard at the next), so abort any docking and wait for a second out in a row.
local out_since
T.waitFor("aim: the launch out", function()
    pcall(function() launch:commandAbortDock() end)
    if S.isAboard(launch) then launch:commandUndock(); out_since = nil; return false end
    out_since = out_since or getScenarioTime()
    return getScenarioTime() - out_since >= 1
end, 15)
T.step("aim: an enemy beside both", function()
    local x, y = T.P():getPosition()
    launch:setPosition(x + 2000, y)
    foe = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(x + 1000, y + 2000)
    foe:setImpulseMaxSpeed(0); foe:setRotationMaxSpeed(0)
    foe.components.beam_weapons = nil; foe.components.missile_tubes = nil
    foe2 = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(x - 3000, y)
    foe2:setImpulseMaxSpeed(0); foe2.components.beam_weapons = nil; foe2.components.missile_tubes = nil
    local side = AIM.side(T.P(), foe)
    T.eq("aim: the side is the ship and its launch out", #side, 2)
    T.check("aim: the launch in it", side[2] == launch)
    T.check("aim: a launch's side is its carrier's too", #AIM.side(launch, foe) == 2 and AIM.side(launch, foe)[1] == T.P())
    T.check("aim: a low roll, the ship", AIM.pickTarget(foe, T.P(), nil, 0.01) == T.P())
    T.check("aim: a high roll, the launch", AIM.pickTarget(foe, T.P(), nil, 0.999) == launch)
    RT.orderAttack(foe, T.P())
    local t = foe:getOrderTarget()
    T.check("aim: ordered on one of them", t == T.P() or t == launch)
    T.check("aim: remembered", AIM.held[foe] ~= nil and AIM.held[foe].t == t)
    -- On the launch: an order every frame on the ship (the Pit's) keeps it there till its time is up.
    AIM.held[foe] = {side = T.P(), t = launch, till = getScenarioTime() + 20}
    foe:orderAttack(launch)
    RT.orderAttack(foe, T.P())
    T.check("aim: kept on the launch while held", foe:getOrderTarget() == launch)
    -- Where `only` says no (the Pit: outside the ring), the launch is dropped at once.
    RT.orderAttack(foe, T.P(), function() return false end)
    T.check("aim: the launch ruled out: the ship", foe:getOrderTarget() == T.P())
    -- Out of reach: never picked.
    launch:setPosition(x + 1000 + (AIM.REACH + 3) * 1000, y + 2000)
    T.eq("aim: a launch out of reach: the ship alone", #AIM.side(T.P(), foe), 1)
    -- The ticker: time up, the launch out of reach, back on the ship.
    AIM.held[foe] = {side = T.P(), t = launch, till = 0}
    foe:orderAttack(launch)
    -- Not a ship with launches: a plain order, nothing remembered.
    RT.orderAttack(foe2, foe)
    T.check("aim: any other target as it was", foe2:getOrderTarget() == foe and AIM.held[foe2] == nil)
end)
T.wait(1)
T.step("aim: the ticker picks again", function()
    T.check("aim: time up, back on the ship", foe:getOrderTarget() == T.P())
    foe:orderIdle()
end)
T.wait(1)
T.step("aim: on other orders, forgotten", function()
    T.check("aim: forgotten", AIM.held[foe] == nil)
    foe:destroy(); foe2:destroy()
end)

-- ── Lost ─────────────────────────────────────────────────────────────────────
-- Destroyed in a fight (damage, not a script): crew remains where it died, carrying its hold (the user, 2026-12-23).
local lost_at, crate_home, remains
T.step("lost", function()
    c0 = RT.credits()
    crate_home = false
    RT.toHold(launch, "a test crate", function() crate_home = true end)
    RT.toHoldCredits(launch, 25, "test salvage")   -- (out flying: into its hold)
    -- 5U off the Magpie (killed beside her, she'd sweep the remains up at once).
    local x, y = T.P():getPosition()
    launch:setPosition(x + 5000, y)
    S._pos[launch] = {x + 5000, y}
    lost_at = {x + 5000, y}
    -- The crew's names (getPlayersInfo): a headless game has no clients, so none, and no error.
    local none = S.crewNames(launch)
    T.check("crew names: a table, empty with no clients", type(none) == "table" and #none == 0)
    T.eq("remains name: no names", S.remainsName({}), "Crew remains")
    T.eq("remains name: two", S.remainsName({"Ana", "Ben"}), "Crew remains: Ana, Ben")
    T.eq("remains name: five (three shown)", S.remainsName({"Ana", "Ben", "Cy", "Dee", "Ed"}), "Crew remains: Ana, Ben, Cy +2")
    S._crew[launch] = {"Ana", "Ben"}   -- as the once-a-second read would keep them with two PCs at its stations
    launch:setCanBeDestroyed(true)
    applyDamageToEntity(launch, 100000, {type = "kinetic", instigator = T.P()})
end)
T.wait(2)
T.step("crew remains where it died", function()
    for _, o in ipairs(getObjectsInRadius(lost_at[1], lost_at[2], 3000)) do
        local ok, cs = pcall(function() return o:getCallSign() end)
        if ok and cs and cs:sub(1, #S.REMAINS) == S.REMAINS then remains = o end
    end
    T.check("remains: there", remains ~= nil and remains:isValid())
    T.eq("remains: named for the crew", remains and remains:getCallSign(), "Crew remains: Ana, Ben")
    T.check("remains: the scan names them", remains and remains:getDescription("fullscan"):find("(Ana and Ben)", 1, true) ~= nil,
        remains and remains:getDescription("fullscan"))
    T.check("remains: the scan says what they are", remains and remains:getDescription("fullscan"):find("the cargo in its hold", 1, true) ~= nil,
        remains and remains:getDescription("fullscan"))
    T.check("remains: the crate not home yet", not crate_home)
    T.moveTo(remains:getPosition())
end)
T.waitFor("remains: collected", function() return not remains:isValid() end, 8)
T.step("remains: what they bring", function()
    T.check("remains: the hold's crate comes home with them", crate_home)
    T.eq("remains: the salvage in its hold comes home with them, nothing else", RT.credits(), c0 + 25)
    T.eq("lost in a fight: counted", STATS.get("launches_lost"), 1)
end)
T.waitFor("achievement: Man Overboard", function() return ACH.has("man_overboard") end, 8)
T.step("lost: nothing charged, not rebuilt", function()
    T.eq("lost: no credits charged", RT.credits(), c0 + 25)
    T.check("lost: no launch", S.of(T.P()) == nil)
    T.check("lost: kept in the save (bought again, not rebuilt free)", S.isLost(T.P(), 1))
    RT.applyUpgrade(T.P(), "shuttle_bay")   -- as a revoke's refit would
end)
T.wait(1)
T.step("not this session", function()
    T.check("still no launch this session", S.of(T.P()) == nil)
    S._built[T.P()] = nil                  -- the next session
    RT.applyUpgrade(T.P(), "shuttle_bay")
end)
T.wait(1)
T.step("nor the next", function()
    T.check("no free launch next session", S.of(T.P()) == nil)
    RT.setCredits(2000)
    c0 = RT.credits()
end)
-- Bought again, at one of the other yards that fit shuttle bays.
T.dock("Hob's Landing")
T.talk("Hob's Landing", {"Shipwright: browse upgrades"})
T.step("a replacement on offer", function()
    T.check("replace: offered", T.hasReply(string.format("Replace the Finch (%d)", S.REPLACE_COST)), table.concat(T.replies(), " | "))
    T.check("replace: the shipwright says why", T.msg():find("the Finch was lost", 1, true) ~= nil, T.msg())
    c0 = RT.credits()   -- (here, after the dock: arriving in a new region pays survey credits)
end)
T.reply({string.format("Replace the Finch (%d)", S.REPLACE_COST)})
T.step("replaced", function()
    T.eq("replace: paid", RT.credits(), c0 - S.REPLACE_COST)
    T.check("replace: no longer lost", not S.isLost(T.P(), 1))
end)
T.closeComms()
T.step("into open space", function()
    T.undock()
    T.moveTo(-60000, -60000)
end)
T.waitFor("the new launch, in open space", function() return S.of(T.P()) ~= nil end, 5)
T.step("the bay taken off", function()
    launch = S.of(T.P())
    RT.revokeUpgrade("shuttle_bay")
end)
T.wait(1)
T.step("gone with the bay", function()
    T.check("launch gone", not RT.valid(launch))
    T.check("clamp gone", T.P().components.docking_bay == nil)
    -- Playtest 2026-12-28: the GM took the bay off so the crew could buy a launch again, but the campaign's count
    -- was 8 jobs (its statistics began mid-campaign) and no yard would sell it. A ship that has had one keeps the
    -- gate open.
    local done = STATS.ensure().jobs.completed
    for k in pairs(done) do done[k] = nil end
    done.delivery = 8
    T.check("gate: passed for this ship (it had a bay)", RT.shipRecord(T.P()).launch_gate_passed == true)
    T.check("gate: open for it with 8 jobs", RT.upgradeLocked(RT.upgradeById("shuttle_bay"), T.P()) == nil)
    RT.setCredits(5000)
end)
T.dock("Dustmote Salvage")
T.talk("Dustmote Salvage", {"Shipwright: browse upgrades", "Buy Shuttle bay and launch"})
T.step("bought again with 8 jobs", function()
    T.check("rebought: installed", RT.hasUpgrade("shuttle_bay"))
end)
T.closeComms()
T.step("out into open space again", function()
    T.undock()
    T.moveTo(-60000, -60000)
end)
T.waitFor("a launch in the clamp", function() return S.of(T.P()) ~= nil and S.isAboard(S.of(T.P())) end, 20)
-- The GM marks it lost (a loss the save never recorded): Ship Upgrades -> Magpie -> "Finch lost".
T.step("the GM marks it lost", function()
    launch = S.of(T.P())
    T.check("rebought: a launch built (the old one's mark cleared when the bay came off)", RT.valid(launch))
    T.check("GM: the button label fits", #("Finch lost") <= 18)
    local ok, why = S.markLost(T.P(), 1)
    T.check("markLost: done", ok, why)
    T.check("markLost: the launch is gone", not RT.valid(launch))
    T.check("markLost: lost in the record", S.isLost(T.P(), 1))
    local again, why2 = S.markLost(T.P(), 1)
    T.check("markLost: not twice", not again and why2 == "already lost", why2)
    RT.setCredits(2000)
end)
T.wait(1)
T.step("not rebuilt", function() T.check("markLost: no new launch", S.of(T.P()) == nil) end)
T.dock("Port Vesper")
T.talk("Port Vesper", {"Shipwright: browse upgrades"})
T.step("the replacement on offer after the GM's mark", function()
    T.check("marked: replacement offered", T.hasReply(string.format("Replace the Finch (%d)", S.REPLACE_COST)),
        table.concat(T.replies(), " | "))
    S.replace(T.P(), 1)
end)
T.closeComms()
T.step("out to fly it", function()
    T.undock()
    T.moveTo(-60000, -60000)
end)
T.waitFor("the replacement built", function() return S.of(T.P()) ~= nil end, 5)
T.step("one out flying is not marked lost", function()
    launch = S.of(T.P())
    launch:commandUndock()
end)
T.waitFor("it is out", function() return not S.isAboard(launch) end, 5)
T.step("refused while it flies", function()
    local ok, why = S.markLost(T.P(), 1)
    T.check("flying: refused", not ok and tostring(why):find("flying", 1, true) ~= nil, why)
    T.check("flying: still there", RT.valid(launch) and not S.isLost(T.P(), 1))
    RT.revokeUpgrade("shuttle_bay")
    RT.revokeUpgrade("hull_plating")
    RT.revokeUpgrade("combat_thrusters")
end)
