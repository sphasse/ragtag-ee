-- ee/ragtag/world/shared/pickup.lua
-- PICKUP: things a ship flies into to collect (salvage pods, job cargo, wreck debris). One spawner, so every
-- pickup follows the same rules (architecture plan item 4, 2026-12-17; until then four places each had their own):
--   * the ship a pickup counts for is RT.pickupShip(ship): a launch's carrier (core/shuttle.lua);
--   * credits go to that ship's record (a launch out flying keeps them in its hold till it docks: RT.toHoldCredits);
--   * goods for the ship itself (munitions, a hull patch) ride home in a launch's hold: RT.toHold;
--   * a log line reaches the ship that collected it and, for a launch, its carrier too.
-- Loaded by core.lua. Arcs may still use their own onPickUp for story items; jobs, world plugins and core use this
-- (tools/check.py rejects a bare :onPickUp( there).
--
-- PICKUP.spawn{
--   x, y,                          where
--   body = "drop" | "artifact",    a SupplyDrop (default) or an Artifact (allowPickup)
--   callsign, faction,             faction default "Independent" (drops only)
--   desc = {unscanned, scanned},   setDescriptions
--   scan = {complexity, depth},    setScanningParameters (optional)
--   register = true,               RT.register the object (job cargo)
--   credits = n | fn(ship) -> n,   paid to the collecting ship's record (a launch's: when it docks)
--   reason = "salvage",            the credits' reason
--   log = text | fn(ship) -> text, color = "#...",   a ship log line
--   goods = {label, apply = fn(ship)},   applied to the ship, or held in a launch's hold for its carrier
--   on_pickup = fn(obj, ship, owner),    anything else (owner = RT.pickupShip(ship)); return false to stop the
--                                        rest (credits, goods, log) from happening
-- } -> the object

PICKUP = PICKUP or {}

-- What a wrecked ship leaves floating (a patrol destroyed: world/proximity.lua). Plain scrap, worth a few credits.
-- (2026-12-29: was a pick from the salvage job's contract cargo, "a sealed audit report on Concord contracting" for
-- 10 cr, which the patrols had to reach up into the job board for.)
PICKUP.WRECK_CARGO = {
    "a drifting cargo pod", "salvaged hull plating", "a damaged sensor module", "spare power couplings",
    "a sealed supply crate", "scrap electronics", "a cracked fuel cell", "a crate of ration packs",
    "a box of spare parts", "a dented ammunition case", "a coil of conduit", "a wrecked navigation console",
}
function PICKUP.wreckCargo() return PICKUP.WRECK_CARGO[math.random(#PICKUP.WRECK_CARGO)] end

-- A log line on the collecting ship and, when it is a launch, on its carrier.
function PICKUP.log(ship, text, color)
    if not text or not RT.valid(ship) then return end
    pcall(function() ship:addToShipLog(text, color or "#80FF80") end)
    local c = RT.carrierOf and RT.carrierOf(ship)
    if RT.valid(c) then
        local name = RT.SHUTTLE and RT.SHUTTLE.nameOf and RT.SHUTTLE.nameOf(ship) or "The launch"
        pcall(function() c:addToShipLog("[" .. tostring(name) .. "] " .. text, color or "#80FF80") end)
    end
end

local function _val(v, ship)
    if type(v) == "function" then return v(ship) end
    return v
end

-- What happens when a ship collects a pickup made by PICKUP.spawn (also for tests).
function PICKUP.collect(spec, obj, ship)
    if not RT.valid(ship) then return end
    local owner = RT.pickupShip and RT.pickupShip(ship) or ship
    if spec.on_pickup then
        local ok, res = pcall(spec.on_pickup, obj, ship, owner)
        if not ok then print("[PICKUP] on_pickup error: " .. tostring(res)) end
        if ok and res == false then return end
    end
    local cr = _val(spec.credits, ship)
    if cr and cr > 0 then RT.toHoldCredits(ship, cr, spec.reason or "salvage") end   -- (a launch: home when it docks)
    if spec.goods then
        RT.toHold(ship, spec.goods.label, spec.goods.apply)
    end
    PICKUP.log(ship, _val(spec.log, ship), spec.color)
end

function PICKUP.spawn(spec)
    local obj
    -- Never inside a planet or sun (a playtest found salvage in one): pushed out to 1U past its surface.
    if VERSE and VERSE.outOfBodies then spec.x, spec.y = VERSE.outOfBodies(spec.x, spec.y, 1) end
    if spec.body == "artifact" then
        obj = Artifact():setPosition(spec.x, spec.y):allowPickup(true)
    else
        obj = SupplyDrop():setFaction(spec.faction or "Independent"):setPosition(spec.x, spec.y)
    end
    if spec.register then RT.register(obj) end
    if spec.callsign then obj:setCallSign(spec.callsign) end
    if spec.desc then obj:setDescriptions(spec.desc[1], spec.desc[2]) end
    if spec.scan then obj:setScanningParameters(spec.scan[1], spec.scan[2]) end
    obj:onPickUp(function(self, ship) PICKUP.collect(spec, self, ship) end)
    return obj
end
