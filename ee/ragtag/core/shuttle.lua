-- ee/ragtag/core/shuttle.lua
-- RT.SHUTTLE: a ship's launch. The "shuttle_bay" upgrade (core/upgrades.lua; the "hangar" line, sold at Port Vesper)
-- fits its carrier with a docking clamp and builds a small craft to go in it: a stock "Player Fighter" hull cut down
-- to one forward laser and one forward tube that takes HVLI only, three stowed. Part of core (RT), loaded by core.lua.
--
-- The launch is a real player ship (its own Helm / Single Pilot screen, picked from the ship list), but it is a craft,
-- not a second crew:
--   * its record is its carrier's (RT.shipRecord): credits, standing and upgrades are the carrier's;
--   * it is never fitted with the carrier's upgrades (RT.outfit) and the shipwright doesn't sell to it;
--   * losing it costs no credits (RT.chargeLoss); a lost launch is rebuilt at the next session;
--   * docked to its carrier it rides the clamp (the engine's external docking: it follows the carrier, warp
--     included) and is recharged, repaired and reloaded; patrols don't pick it as a target while it is aboard;
--   * warp 1 only (WARP_SPEED, the Magpie's warp 1): it keeps up at warp 1; faster, it rides the clamp.
-- External docking, not the engine's internal kind: an internally docked ship has no position, and much of the
-- framework asks every player ship where it is.
--
--   RT.isCraft(ship), RT.carrierOf(ship)   -- is it a launch / whose
--   RT.SHUTTLE.of(carrier)                 -- the carrier's launch, or nil
--   RT.SHUTTLE.isAboard(ship)              -- a launch docked to its carrier
--   RT.SHUTTLE.build(carrier)              -- the launch (built once a session; spawned beside it, backing into the clamp)
-- Test: tests/core/shuttle.lua.

RT.SHUTTLE = RT.SHUTTLE or {}
local S = RT.SHUTTLE

S.UPGRADE    = "shuttle_bay"
S.TEMPLATE   = "Player Fighter"
S.DOCK_CLASS = "Launch"
S.HVLI       = 3
S.BEAM       = {arc = 40, dir = 0, range = 1000, cycle = 6, damage = 8}   -- the template's own laser, centred
S.RELOAD     = 10       -- seconds a docked launch takes to reload one HVLI
S.WARP_SPEED = 500      -- warp 1 and no higher (the user, 2026-12-14): the Light Freighter's warp 1, 30U a minute

S.GAP_EXTRA  = 40       -- built this far clear of touching the carrier, then backs in (a few seconds)
S.DOCK_GIVE_UP = 30     -- seconds; still not aboard (the carrier flew off): it waits where it is for its pilot

S._craft = S._craft or {}   -- launch -> carrier
S._of    = S._of or {}      -- carrier -> launch
S._built = S._built or {}   -- carrier -> its launch was built this session (a lost one waits for the next)
S._want  = S._want or {}    -- carrier -> it has the bay: build its launch once it is in open space
S._docking = S._docking or {}   -- launch -> when it started backing in

function RT.carrierOf(ship) return ship ~= nil and S._craft[ship] or nil end
function RT.isCraft(ship) return ship ~= nil and S._craft[ship] ~= nil end

function S.of(carrier)
    local s = carrier and S._of[carrier]
    if s and RT.valid(s) then return s end
end

function S.isAboard(ship)
    local c = ship and S._craft[ship]
    if not c or not RT.valid(ship) then return false end
    local dp = ship.components.docking_port
    return dp ~= nil and dp.state == "docked" and dp.target == c
end

-- The launch is the Finch (the user, 2026-12-14: a bird, like the Magpie). Should a second ship buy a bay while
-- a Finch is flying, its launch is "<ship>'s Finch", so no two share a callsign.
S.NAME = "Finch"
S._carrier_name = S._carrier_name or {}   -- launch -> its carrier's callsign when built (to re-link an orphan)

function S.nameFor(carrier)
    local mine = S.of(carrier)
    for _, p in ipairs(getActivePlayerShips() or {}) do
        if p ~= mine and RT.valid(p) and p:getCallSign() == S.NAME then
            return carrier:getCallSign() .. "'s " .. S.NAME
        end
    end
    return S.NAME
end

-- The carrier's clamp: only a launch fits (other ships can't dock to it), and it shares energy, repairs and reloads.
function S.fitBay(carrier)
    if not RT.valid(carrier) then return end
    carrier.components.docking_bay = {external_dock_classes = {S.DOCK_CLASS}, share_energy = true, repair = true,
                                      restock_missiles = true}
end

-- The launch's loadout: the one forward laser, the one forward tube, HVLI only.
function S.fit(s)
    for i = 0, 15 do pcall(function() s:setBeamWeapon(i, 0, 0, 0, 0, 0) end) end
    local b = S.BEAM
    s:setBeamWeapon(0, b.arc, b.dir, b.range, b.cycle, b.damage)
    s:setWeaponTubeCount(1)
    s:setWeaponTubeDirection(0, 0)
    pcall(function() s:setWeaponTubeExclusiveFor(0, "HVLI") end)
    for _, w in ipairs({"Homing", "Nuke", "Mine", "EMP", "HVLI"}) do
        s:setWeaponStorageMax(w, 0)
        s:setWeaponStorage(w, 0)
    end
    s:setWeaponStorageMax("HVLI", S.HVLI)
    s:setWeaponStorage("HVLI", S.HVLI)
    -- Warp 1 only (the stock Player Fighter has none).
    s.components.warp_drive = {max_level = 1, speed_per_level = S.WARP_SPEED}
    -- The stock Player Fighter can't dock at all: give it a docking port.
    if not s.components.docking_port then s.components.docking_port = {} end
    local dp = s.components.docking_port
    if dp then
        dp.dock_class = S.DOCK_CLASS
        dp.auto_reload_missiles = true         -- the engine reloads only AI ships at a bay unless told
        dp.auto_reload_missile_time = S.RELOAD
    end
end

-- Back into the carrier's clamp (the engine docks it when they touch and keeps it there).
function S.dock(s, carrier)
    local dp = s.components.docking_port
    if not dp or not RT.valid(carrier) then return end
    dp.target = carrier
    dp.state = "docking"
end

local function _radius(e, default)
    local ok, r = pcall(function()
        local sz = e.components.physics.size
        return type(sz) == "table" and math.max(sz[1] or 0, sz[2] or 0) / 2 or sz
    end)
    return (ok and tonumber(r) and r > 0) and r or default
end

-- The bay asks for its launch (the upgrade's apply: bought, or a new session). Built by S.update once the carrier
-- is in open space (not docked, not at warp): a launch built at a station would back into the station.
function S.want(carrier)
    if RT.valid(carrier) and not RT.isCraft(carrier) then S._want[carrier] = true end
end

local function _free(c)
    local dp = c.components.docking_port
    if dp and dp.state ~= "not_docking" then return false end
    local w = c.components.warp_drive
    return not (w and (w.current or 0) > 0.01)
end

function S.build(carrier)
    if not RT.valid(carrier) or RT.isCraft(carrier) then return nil end
    local have = S.of(carrier)
    if have then return have end
    -- A launch whose carrier is gone (the ship was lost and rebuilt): it is this one's now.
    for s, c in pairs(S._craft) do
        if RT.valid(s) and not RT.valid(c) and S._carrier_name[s] == carrier:getCallSign() then
            S._craft[s], S._of[carrier], S._built[carrier] = carrier, s, true
            return s
        end
    end
    if S._built[carrier] then return nil end   -- lost this session: rebuilt at the next
    S._built[carrier] = true
    local s = PlayerSpaceship():setTemplate(S.TEMPLATE)
    S._craft[s], S._of[carrier] = carrier, s
    s:setFaction(carrier:getFaction()):setCallSign(S.nameFor(carrier))
    S._carrier_name[s] = carrier:getCallSign()
    S.fit(s)
    -- Just clear of the carrier's side, facing away: it backs the last few metres into the clamp.
    local x, y = carrier:getPosition()
    local r = carrier:getRotation()
    local a = math.rad(r + 90)
    local gap = _radius(carrier, 150) + _radius(s, 60) + S.GAP_EXTRA
    s:setPosition(x + math.cos(a) * gap, y + math.sin(a) * gap)
    s:setRotation(r + 90)
    S.dock(s, carrier)
    S._docking[s] = getScenarioTime()
    pcall(function() carrier:addToShipLog(s:getCallSign() .. " is in the clamp: one laser, three HVLI. Pick it on the "
        .. "ship list to fly it.", "#80FF80") end)
    log("[RT] " .. s:getCallSign() .. " built for " .. carrier:getCallSign())
    return s
end

-- Per frame: build the launches the bays want (in open space), stop one that can't catch its carrier, and scrap
-- a launch whose carrier no longer has the bay (the GM took it off).
function S.update()
    for c in pairs(S._want) do
        if not RT.valid(c) or not RT.hasUpgrade(S.UPGRADE, c) then
            S._want[c] = nil
        elseif S.of(c) or S._built[c] then
            S._want[c] = nil
            S.build(c)   -- (re-links an orphan launch; otherwise nothing)
        elseif _free(c) then
            S._want[c] = nil
            S.build(c)
        end
    end
    local now = getScenarioTime()
    for s, t0 in pairs(S._docking) do
        local dp = RT.valid(s) and s.components.docking_port
        if not dp or dp.state ~= "docking" then
            S._docking[s] = nil
        elseif now - t0 > S.DOCK_GIVE_UP then
            S._docking[s] = nil
            pcall(function() s:commandAbortDock() end)
            if dp.state == "docking" then dp.state = "not_docking" end
        end
    end
    for s, c in pairs(S._craft) do
        if not RT.valid(s) then
            S._craft[s] = nil
            if S._of[c] == s then
                S._of[c] = nil
                if RT.valid(c) then
                    pcall(function() c:addToShipLog("The launch is lost. The yard will have a new one ready for next time.", "#FFAA40") end)
                end
            end
        elseif RT.valid(c) and not RT.hasUpgrade(S.UPGRADE, c) then
            S._craft[s], S._of[c] = nil, nil
            s:destroy()
            c.components.docking_bay = nil
        end
    end
end
