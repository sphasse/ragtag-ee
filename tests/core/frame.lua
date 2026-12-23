-- The heavy freighter frame (the "heavy_frame" upgrade, core/upgrades.lua; RT.HEAVY_FRAME, RT.refit): bought at a
-- hull shipwright for 20,000; it scales whatever the other upgrades set (hull, shields, energy, racks, speed,
-- turn), adds a repair crew and a third beam mount that takes the beam upgrades, and changes the model; an upgrade
-- bought after it is scaled too (the ship refitted, its damage kept); a new session (the upgrades applied in
-- purchase order, the frame bought first) gives the same ship; room for two launches, the Finch and the Linnet,
-- both built in open space and docked; taken off, the ship is a Light Freighter again and the second launch goes.
-- Not covered: how the model looks; flying two launches at once.

T.suite("core")

local S = RT.SHUTTLE
local F = RT.HEAVY_FRAME
local base = {}

local function near(a, b) return math.abs(a - b) < 0.5 end

T.step("before", function()
    local p = T.P()
    RT.installUpgrade("hull_plating")    -- +50 hull
    RT.installUpgrade("shield_mk2")      -- shields 100
    RT.installUpgrade("forward_beams")   -- the forward mount, slot 2
    RT.installUpgrade("beam_coils")      -- every beam's range up
    base.hull, base.shield = p:getHullMax(), p:getShieldMax(0)
    base.energy, base.hvli = p:getMaxEnergy(), p:getWeaponStorageMax("HVLI")
    base.speed, base.turn, base.crew = p:getImpulseMaxSpeed(), p:getRotationMaxSpeed(), p:getRepairCrewCount()
    base.range2 = p:getBeamWeaponRange(2)
    base.tubes = p:getWeaponTubeCount()
    base.tube1_dir = p.components.missile_tubes[1] and p.components.missile_tubes[1].direction
    T.check("a hull shipwright sells it", RT.stocks(RT.stations["Port Vesper"], "heavy_frame"))
    T.eq("the price", RT.upgradeById("heavy_frame").cost, 20000)
    RT.setCredits(25000)
    STATS.ensure().jobs.completed.delivery = RT.LAUNCH_JOBS   -- (the launch's gate: the frame brings launches; tests/core/shuttle.lua)
end)
T.dock("Port Vesper")
T.talk("Port Vesper", {"Shipwright: browse upgrades", "Buy Heavy freighter frame"})
T.step("bought", function()
    local p = T.P()
    T.check("bought: fitted", RT.hasUpgrade("heavy_frame"))
    T.eq("bought: paid", RT.credits(), 5000)
    T.check("model: the heavy corvette", tostring(p.components.mesh_render.mesh):find("HeavyCorvette", 1, true) ~= nil,
        tostring(p.components.mesh_render.mesh))
    T.check("hull x1.5 (over the plating)", near(p:getHullMax(), base.hull * F.hull), p:getHullMax())
    T.check("shields x1.3 (over Shield II)", near(p:getShieldMax(0), base.shield * F.shields), p:getShieldMax(0))
    T.check("energy x1.25", near(p:getMaxEnergy(), base.energy * F.energy), p:getMaxEnergy())
    T.eq("racks x1.5", p:getWeaponStorageMax("HVLI"), math.floor(base.hvli * F.racks + 0.5))
    T.check("slower", near(p:getImpulseMaxSpeed(), base.speed * F.speed), p:getImpulseMaxSpeed())
    T.check("turns slower", near(p:getRotationMaxSpeed(), base.turn * F.turn), p:getRotationMaxSpeed())
    T.eq("one more repair crew", p:getRepairCrewCount(), base.crew + 1)
    T.check("the third mount, with the coils", near(p:getBeamWeaponRange(F.beam_slot), F.beam.range + (base.range2 - 1000)),
        p:getBeamWeaponRange(F.beam_slot))
    T.check("the forward mount kept", near(p:getBeamWeaponRange(2), base.range2))
    T.eq("room for two launches", S.slots(p), 2)
    -- The rear mine tube, added after the others (which keep their directions).
    local tubes = p.components.missile_tubes
    T.eq("mine tube: one more tube", p:getWeaponTubeCount(), base.tubes + 1)
    T.eq("mine tube: facing aft", tubes[#tubes].direction, F.mine_dir)
    T.check("mine tube: mines only", tubes[#tubes].allow_mine and not tubes[#tubes].allow_homing and not tubes[#tubes].allow_hvli)
    T.eq("mine tube: four mines", p:getWeaponStorageMax("Mine"), F.mines)
    T.eq("mine tube: loaded", p:getWeaponStorage("Mine"), F.mines)
    T.eq("the first tube kept its direction", tubes[1].direction, base.tube1_dir)
    p:setWeaponStorage("Mine", 1)   -- two laid: the restock menu offers mines
end)
T.talk("Port Vesper", {"Restock missiles"})
T.step("mines at the restock menu", function()
    T.check("restock: Fill Mine offered", T.hasReply("Fill Mine"), table.concat(T.replies(), " | "))
    -- Damaged, then an upgrade bought after the frame: scaled too, the damage kept.
    T.P():setHull(T.P():getHullMax() / 2)
end)
T.closeComms()
T.step("an upgrade after the frame", function()
    local p = T.P()
    RT.installUpgrade("hull_plating_2")   -- +100 hull
    RT.installUpgrade("shield_mk3")       -- shields 160
    T.check("hull: the new plating scaled", near(p:getHullMax(), (base.hull + 100) * F.hull), p:getHullMax())
    T.check("shields: Shield III scaled", near(p:getShieldMax(0), 160 * F.shields), p:getShieldMax(0))
    T.check("the damage kept (half)", math.abs(p:getHull() / p:getHullMax() - 0.5) < 0.02, p:getHull() / p:getHullMax())
    T.check("still the heavy model", tostring(p.components.mesh_render.mesh):find("HeavyCorvette", 1, true) ~= nil)
    T.eq("still one more crew, not two", p:getRepairCrewCount(), base.crew + 1)
    T.eq("still one mine tube, not two", p:getWeaponTubeCount(), base.tubes + 1)
    T.eq("the mines laid stay laid (a refit is not a restock)", p:getWeaponStorage("Mine"), 1)
    -- A new session: the frame first in purchase order, applied to a fresh hull.
    local want_hull, want_shield = p:getHullMax(), p:getShieldMax(0)
    local rec = RT.shipRecord()
    local ids = {"heavy_frame"}
    for _, id in ipairs(rec.upgrades) do if id ~= "heavy_frame" then ids[#ids + 1] = id end end
    RT.rebuildHull(p)
    RT.applyUpgrades(p, ids)
    T.check("next session: the same hull", near(p:getHullMax(), want_hull), p:getHullMax() .. " vs " .. want_hull)
    T.check("next session: the same shields", near(p:getShieldMax(0), want_shield))
end)

-- The heavy bow tube (5,000 cr, needs the frame): bought after the frame it refits the ship; the bow large, the
-- frame's rear mine tube kept, and both again on a fresh hull (a new session), whatever the order.
T.step("the heavy bow on the frame", function()
    local p = T.P()
    T.check("heavy bow: open with the frame", RT.upgradeOpen(RT.upgradeById("heavy_bow"), p))
    RT.installUpgrade("heavy_bow")
    local n = p:getWeaponTubeCount()
    T.eq("heavy bow: the bow tube large", p:getTubeSize(1), "large")
    T.eq("heavy bow: the stern tube medium", p:getTubeSize(0), "medium")
    local tubes = p.components.missile_tubes
    T.eq("heavy bow: the mine tube still last, facing aft", tubes[#tubes].direction, RT.HEAVY_FRAME.mine_dir)
    T.check("heavy bow: and mines only", tubes[#tubes].allow_mine and not tubes[#tubes].allow_hvli)
    RT.rebuildHull(p)
    RT.applyUpgrades(p, RT.shipRecord().upgrades)
    tubes = p.components.missile_tubes
    T.eq("next session: the bow large", p:getTubeSize(1), "large")
    T.eq("next session: the same tubes", p:getWeaponTubeCount(), n)
    T.eq("next session: the mine tube kept", tubes[#tubes].direction, RT.HEAVY_FRAME.mine_dir)
    RT.revokeUpgrade("heavy_bow")
end)

-- ── Two launches ─────────────────────────────────────────────────────────────
T.step("into open space", function()
    T.undock()
    T.moveTo(-60000, -60000)
end)
T.waitFor("two launches built", function() return #S.launches(T.P()) == 2 end, 3)
T.step("the Finch and the Linnet", function()
    T.eq("first: the Finch", S.nameOf(S.of(T.P(), 1)), "Finch")
    T.eq("second: the Linnet", S.nameOf(S.of(T.P(), 2)), "Linnet")
    for _, s in ipairs(S.launches(T.P())) do
        s:setCanBeDestroyed(false)
        T.eq(S.nameOf(s) .. ": one repair drone", s:getRepairCrewCount(), 1)
    end
end)
T.waitFor("both in the clamp", function()
    local l = S.launches(T.P())
    return #l == 2 and S.isAboard(l[1]) and S.isAboard(l[2])
end, 20)
T.waitFor("both out of sight in the clamp (their models on the hull)", function()
    local l = S.launches(T.P())
    return #l == 2 and l[1].components.radar_trace == nil and l[2].components.radar_trace == nil
        and l[1].components.impulse_engine == nil and l[2].components.impulse_engine == nil
        and l[1].components.mesh_render ~= nil and l[2].components.mesh_render ~= nil
end, 3)
T.step("both still named on the ship list", function()
    T.eq("Launch Finch", S.of(T.P(), 1):getTypeName(), "Launch Finch")
    T.eq("Launch Linnet", S.of(T.P(), 2):getTypeName(), "Launch Linnet")
    T.eq("icon: the ship with a launch on each flank", T.P().components.radar_trace.icon, S.ICONS[2])
    -- Both seated on the bow, facing the ship's heading; their models on opposite flanks.
    local c = T.P()
    for slot = 1, 2 do
        local l = S.of(c, slot)
        T.check("seated: launch " .. slot .. " faces the ship's heading",
            math.abs((l:getRotation() - c:getRotation() + 180) % 360 - 180) < 2, l:getRotation() .. " vs " .. c:getRotation())
    end
    local o1 = S.of(c, 1).components.mesh_render.mesh_offset
    local o2 = S.of(c, 2).components.mesh_render.mesh_offset
    T.check("models: on opposite flanks", o1[2] * o2[2] < 0, o1[2] .. " / " .. o2[2])
end)

-- ── Taken off ────────────────────────────────────────────────────────────────
T.step("the frame taken off (the bay kept)", function()
    RT.installUpgrade("shuttle_bay")
    RT.revokeUpgrade("heavy_frame")
end)
T.wait(1)
T.step("a Light Freighter again", function()
    local p = T.P()
    T.check("model: back", not tostring(p.components.mesh_render.mesh):find("HeavyCorvette", 1, true))
    T.check("hull: unscaled", near(p:getHullMax(), base.hull + 100), p:getHullMax())
    T.eq("room for one launch (the bay)", S.slots(p), 1)
    T.eq("the Linnet gone, the Finch kept", #S.launches(p), 1)
    T.eq("the Finch", S.nameOf(S.launches(p)[1]), "Finch")
    T.eq("no third mount", p:getBeamWeaponRange(F.beam_slot), 0)
    T.eq("no mine tube", p:getWeaponTubeCount(), base.tubes)
    T.eq("no mines", p:getWeaponStorageMax("Mine"), 0)
    for _, id in ipairs({"shuttle_bay", "shield_mk3", "shield_mk2", "hull_plating_2", "hull_plating", "beam_coils",
                         "forward_beams"}) do
        RT.revokeUpgrade(id)
    end
end)
