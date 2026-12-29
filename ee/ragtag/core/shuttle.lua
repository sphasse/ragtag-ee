-- ee/ragtag/core/shuttle.lua
-- RT.SHUTTLE: a ship's launches. The "shuttle_bay" upgrade (core/upgrades.lua; the "hangar" line, sold at Port Vesper)
-- fits its carrier with a docking clamp and builds a small craft to go in it: a stock "Player Fighter" hull cut down
-- to one forward laser and one forward tube that takes HVLI only, three stowed. The heavy frame ("heavy_frame", the
-- bigger hull) has room for two: the Finch and the Linnet. Part of core (RT), loaded by core.lua.
--
-- A launch is a real player ship (its own Helm / Single Pilot screen, picked from the ship list), but it is a craft,
-- not a second crew:
--   * its record is its carrier's (RT.shipRecord): credits, standing and upgrades are the carrier's;
--   * it is never fitted with the carrier's upgrades (RT.outfit) and the shipwright doesn't sell to it;
--   * losing it costs no credits (RT.chargeLoss); a lost launch is rebuilt at the next session;
--   * docked to its carrier it rides the clamp (the engine's external docking: it follows the carrier, warp
--     included) and is recharged, repaired and reloaded (from the carrier's own HVLI: S.reload); patrols don't pick
--     it as a target while it is aboard;
--   * warp 1 only (WARP_SPEED, the Magpie's warp 1): it keeps up at warp 1; faster, it rides the clamp.
-- External docking, not the engine's internal kind: an internally docked ship has no position, and much of the
-- framework asks every player ship where it is.
--
--   RT.isCraft(ship), RT.carrierOf(ship)   -- is it a launch / whose
--   RT.SHUTTLE.slots(carrier)              -- how many launches it has room for (0, 1, or 2 with the heavy frame)
--   RT.SHUTTLE.of(carrier, slot)           -- the carrier's launch in that slot (default 1), or nil
--   RT.SHUTTLE.launches(carrier)           -- its launches alive, in slot order
--   RT.SHUTTLE.isAboard(ship)              -- a launch docked to its carrier
--   RT.SHUTTLE.build(carrier, slot)        -- a launch (built once a session; spawned beside it, backing into the clamp)
-- Test: tests/core/shuttle.lua (and tests/core/frame.lua for two).

RT.SHUTTLE = RT.SHUTTLE or {}
local S = RT.SHUTTLE

S.UPGRADE    = "shuttle_bay"
S.FRAME      = "heavy_frame"   -- the bigger hull: room for two
S.TEMPLATE   = "Player Fighter"
S.DOCK_CLASS = "Launch"
S.HVLI       = 3
S.BEAM       = {arc = 40, dir = 0, range = 1000, cycle = 6, damage = 8}   -- the template's own laser, centred
S.RELOAD     = 10       -- seconds a docked launch takes to reload one HVLI
S.REPAIR_CREW = 1       -- repair drones aboard (the user, 2026-12-23; the stock Player Fighter has 3)
S.WARP_SPEED = 500      -- warp 1 and no higher (the user, 2026-12-14): the Light Freighter's warp 1, 30U a minute

S.GAP_EXTRA  = 40       -- built this far clear of touching the carrier, then backs in (a few seconds)
S.DOCK_GIVE_UP = 30     -- seconds; still not aboard (the carrier flew off): it waits where it is for its pilot

-- The launches are birds, like the Magpie (the user, 2026-12-14): the Finch, and with the heavy frame the Linnet.
-- Should a name already be flying (a second ship's launch), it is "<ship>'s Finch", so no two share a callsign.
S.NAMES = {"Finch", "Linnet"}
S.NAME  = S.NAMES[1]

S._craft = S._craft or {}   -- launch -> carrier
S._slot  = S._slot or {}    -- launch -> its slot (1, 2)
S._of    = S._of or {}      -- carrier -> {slot -> launch}
S._built = S._built or {}   -- carrier -> {slot -> built this session} (a lost one waits for the next)
S._want  = S._want or {}    -- carrier -> it has a bay: build its launches once it is in open space
S._docking = S._docking or {}   -- launch -> when it started backing in
S._carrier_name = S._carrier_name or {}   -- launch -> its carrier's callsign when built (to re-link an orphan)

function RT.carrierOf(ship) return ship ~= nil and S._craft[ship] or nil end
function RT.isCraft(ship) return ship ~= nil and S._craft[ship] ~= nil end

-- ── Pickups ──────────────────────────────────────────────────────────────────
-- What a launch picks up counts for its carrier (playtest, 2026-12-16). Money and story items at once: the ship a
-- pickup counts for is RT.pickupShip(ship) (credits already go to the carrier's record). Goods for the ship itself
-- (munitions, a hull patch, a power cell) ride home in the launch's hold: RT.toHold(ship, label, fn) calls fn(ship)
-- at once for any other ship, and for a launch calls fn(carrier) when it docks back. A launch lost loses its hold.
function RT.pickupShip(ship) return RT.carrierOf(ship) or ship end

S._hold = S._hold or {}   -- launch -> {{label = ..., fn = ...}, ...}

function RT.toHold(ship, label, fn)
    if not RT.carrierOf(ship) then return fn(ship) end
    local h = S._hold[ship] or {}
    S._hold[ship] = h
    h[#h + 1] = {label = label, fn = fn}
    pcall(function() ship:addToShipLog("[Launch] " .. label .. " stowed in the hold: it goes to the ship when we dock.", "#E0C060") end)
end

-- Credits a launch picks up ride home too (the user, 2026-12-28: salvage paid the ship's account at once). Out flying,
-- RT.toHoldCredits(ship, amount, reason) keeps them in the launch's hold (S._cash, shown on its screens as
-- "Finch salvage: N cr", S.cashLine); docked back they go to the account (S.unload). Lost with the launch, its crew remains carry
-- them. Any other ship, or a launch in its clamp: paid at once. Spending is from the account as ever.
S._cash = S._cash or {}         -- launch -> credits in its hold
S._cash_shown = S._cash_shown or {}
S.CASH_SCREENS = {"singlepilot", "helms", "relay", "operations"}

function RT.toHoldCredits(ship, amount, reason)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return end
    if not RT.carrierOf(ship) or S.isAboard(ship) then return RT.addCredits(amount, reason or "salvage", ship) end
    S._cash[ship] = (S._cash[ship] or 0) + amount
    pcall(function() ship:addToShipLog(string.format("[Launch] %d cr in the hold (%d cr in all): it goes to the "
        .. "ship's account when we dock.", amount, S._cash[ship]), "#E0C060") end)
end

function S.cashOf(s) return S._cash[s] or 0 end

-- Always shown, 0 included (the user, 2026-12-29: two lines on the launch's Relay, the carrier's account above it,
-- "Magpie credits: N" from core.lua, and what the launch carries, "Finch salvage: N cr").
function S.cashLine(s) return string.format("%s salvage: %d cr", S.nameOf(s) or "Launch", S._cash[s] or 0) end

local function _showCash(s)
    local txt = S.cashLine(s)
    if S._cash_shown[s] == txt then return end
    S._cash_shown[s] = txt
    for _, pos in ipairs(S.CASH_SCREENS) do
        pcall(function() s:addCustomInfo(pos, "rt_launch_cash_" .. pos, txt, 1) end)
    end
end

-- ── Lost in a fight: crew remains (the user, 2026-12-23) ────────────────────
-- A launch destroyed by damage (RT.onKill: never a scripted removal, so not Jarek's theft or the bay taken off) leaves
-- "Crew remains" where it died. Flown into: the recovery is logged and whatever was in its hold comes too (to the ship
-- that collects them, or into a launch's hold for its carrier). No credits: the launch is still lost until a hangar
-- yard builds a new one.
S.REMAINS = "Crew remains"
S._pos = S._pos or {}   -- launch -> {x, y} as of the last frame (a ship being destroyed can't be asked where it is)

-- The crew's names (the user, 2026-12-27): the players at the launch's stations, as each PC's main menu names them
-- (EmptyEpsilon's getPlayersInfo; a PC never given a name goes by its computer login). Kept once a second while the
-- launch lives (S._crew, S.CREW_EVERY), like its position: a destroyed ship has no stations to ask about.
S._crew = S._crew or {}   -- launch -> {names}
S._crew_t = S._crew_t or {}   -- launch -> when its names were last read
S.CREW_EVERY = 1
S.REMAINS_NAMES = 3       -- names in the remains' callsign; more are "+N" (the scan lists them all)
function S.crewNames(s)
    local names, seen = {}, {}
    local ok, list = pcall(getPlayersInfo, s)
    if not ok or type(list) ~= "table" then return names end
    for _, p in ipairs(list) do
        local n = type(p) == "table" and type(p.name) == "string" and p.name:match("^%s*(.-)%s*$") or ""
        if n ~= "" and not seen[n] then
            seen[n] = true
            names[#names + 1] = n
        end
    end
    return names
end

-- "Ana", "Ana and Ben", "Ana, Ben and Cy".
local function _andList(names)
    if #names <= 1 then return names[1] or "" end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- The remains' callsign: "Crew remains", or "Crew remains: Ana, Ben" (S.REMAINS_NAMES at most, then "+N").
function S.remainsName(names)
    if not names or #names == 0 then return S.REMAINS end
    local shown = {}
    for i = 1, math.min(#names, S.REMAINS_NAMES) do shown[i] = names[i] end
    local more = #names - #shown
    return S.REMAINS .. ": " .. table.concat(shown, ", ") .. (more > 0 and (" +" .. more) or "")
end

function S.crewRemains(s)
    local ok, x, y = pcall(function() return s:getPosition() end)
    if not ok or not x then
        local last = S._pos[s]
        if not last then return nil end
        x, y = last[1], last[2]
    end
    local name = S.nameOf(s) or "launch"
    local c = S._craft[s]
    local cname = RT.valid(c) and c:getCallSign() or "her ship"
    local held = {}
    for _, item in ipairs(S._hold[s] or {}) do held[#held + 1] = item end
    local cash = S._cash[s] or 0
    if cash > 0 then held[#held + 1] = {label = cash .. " cr of salvage"} end
    local crew = S._crew[s] or {}
    local who = #crew > 0 and _andList(crew) or nil
    return PICKUP.spawn{x = x, y = y, callsign = S.remainsName(crew),
        desc = {"Debris and a flight recorder.", "What is left of the " .. name .. " and the crew aboard"
            .. (who and (" (" .. who .. ")") or "") .. ": personal effects, the flight recorder"
            .. (#held > 0 and ", and the cargo in its hold" or "") .. "."},
        on_pickup = function(obj, ship, owner)
            for _, item in ipairs(held) do if item.fn then RT.toHold(ship, item.label, item.fn) end end
            if cash > 0 then RT.toHoldCredits(ship, cash, "launch salvage") end
        end,
        log = "The crew remains from the " .. name .. (who and (": " .. who .. ",") or "") .. " are recovered"
            .. (#held > 0 and ", with the cargo from its hold" or "") .. ". They are going home aboard the " .. cname .. ".",
        color = "#C0C0C0"}
end

-- Docked back: hand the hold over to the carrier.
function S.unload(s)
    local h, c = S._hold[s], RT.carrierOf(s)
    if not RT.valid(c) then return end
    local cash = S._cash[s] or 0
    if cash > 0 then
        S._cash[s] = nil
        RT.addCredits(cash, "launch salvage", c)
        pcall(function() c:addToShipLog(string.format("[Launch] %s unloads: %d cr of salvage, to the account.",
            S.nameOf(s) or "The launch", cash), "#E0C060") end)
    end
    if not h then return end
    S._hold[s] = nil
    for _, item in ipairs(h) do
        pcall(function() c:addToShipLog("[Launch] " .. (S.nameOf(s) or "The launch") .. " unloads: " .. item.label .. ".", "#E0C060") end)
        local ok, err = pcall(item.fn, c)
        if not ok then print("[SHUTTLE] unload error: " .. tostring(err)) end
    end
end

-- What a launch holds (labels), for the GM and the tests.
function S.holdOf(s)
    local out = {}
    for _, item in ipairs(S._hold[s] or {}) do out[#out + 1] = item.label end
    if (S._cash[s] or 0) > 0 then out[#out + 1] = S._cash[s] .. " cr" end
    return out
end

function S.slots(carrier)
    if not RT.valid(carrier) or RT.isCraft(carrier) then return 0 end
    if RT.hasUpgrade(S.FRAME, carrier) then return 2 end
    if RT.hasUpgrade(S.UPGRADE, carrier) then return 1 end
    return 0
end

function S.of(carrier, slot)
    local t = carrier and S._of[carrier]
    local s = t and t[slot or 1]
    if s and RT.valid(s) then return s end
end

function S.launches(carrier)
    local out = {}
    for slot = 1, #S.NAMES do
        local s = S.of(carrier, slot)
        if s then out[#out + 1] = s end
    end
    return out
end

function S.isAboard(ship)
    local c = ship and S._craft[ship]
    if not c or not RT.valid(ship) then return false end
    local dp = ship.components.docking_port
    return dp ~= nil and dp.state == "docked" and dp.target == c
end

function S.nameFor(carrier, slot)
    local base = S.NAMES[slot or 1]
    local mine = S.of(carrier, slot or 1)
    for _, p in ipairs(getActivePlayerShips() or {}) do
        -- (a launch stowed in its clamp has no callsign for now: S.nameOf has it)
        local name = S._hidden[p] or (RT.valid(p) and p:getCallSign())
        if p ~= mine and name == base then
            return carrier:getCallSign() .. "'s " .. base
        end
    end
    return base
end

-- The carrier's clamp: only a launch fits (other ships can't dock to it), and it shares energy and repairs. Not the
-- engine's restock: that reloads for nothing. A launch reloads from its carrier's own HVLI (S.reload).
function S.fitBay(carrier)
    if not RT.valid(carrier) then return end
    carrier.components.docking_bay = {external_dock_classes = {S.DOCK_CLASS}, share_energy = true, repair = true,
                                      restock_missiles = false}
end

-- Reloading in the clamp (the user, 2026-12-29): one HVLI every S.RELOAD seconds, taken from the carrier's racks.
-- A carrier with none to spare says so once (until it has some, or the launch leaves) and the launch waits.
S._reload_t = S._reload_t or {}   -- launch -> when its next HVLI comes (counted from docking or the last one)
S._dry      = S._dry or {}        -- launch -> the carrier's "none to spare" said
function S.reload(s, c, now)
    if not RT.valid(c) or s:getWeaponStorage("HVLI") >= s:getWeaponStorageMax("HVLI") then
        S._reload_t[s], S._dry[s] = nil, nil
        return
    end
    S._reload_t[s] = S._reload_t[s] or now
    if now - S._reload_t[s] < S.RELOAD then return end
    local have = c:getWeaponStorage("HVLI")
    if have > 0 then
        c:setWeaponStorage("HVLI", have - 1)
        s:setWeaponStorage("HVLI", s:getWeaponStorage("HVLI") + 1)
        S._reload_t[s], S._dry[s] = now, nil
    elseif not S._dry[s] then
        S._dry[s] = true
        local name = S.nameOf(s) or "launch"
        pcall(function() c:addToShipLog(string.format("No HVLI left in our racks to reload the %s.", name), "#FFAA40") end)
    end
end

-- The launch's loadout: the one forward laser, the one forward tube, HVLI only, one repair drone.
function S.fit(s)
    s:setRepairCrewCount(S.REPAIR_CREW)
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
    -- Its type on the ship list: "Launch" (the stock name, "Player Fighter", told the crew nothing).
    S.setType(s, S.TYPE)
    -- Warp 1 only (the stock Player Fighter has none).
    s.components.warp_drive = {max_level = 1, speed_per_level = S.WARP_SPEED}
    -- The stock Player Fighter can't dock at all: give it a docking port.
    if not s.components.docking_port then s.components.docking_port = {} end
    local dp = s.components.docking_port
    if dp then
        dp.dock_class = S.DOCK_CLASS
        dp.auto_reload_missiles = true         -- (at a port; the engine reloads only AI ships there unless told)
        dp.auto_reload_missile_time = S.RELOAD -- (its carrier's clamp doesn't restock: S.reload does, from its racks)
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

-- A bay asks for its launches (an upgrade's apply: bought, or a new session). Built by S.update once the carrier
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

local function _setOf(carrier, slot, s)
    S._of[carrier] = S._of[carrier] or {}
    S._of[carrier][slot] = s
end

local function _built(carrier, slot) return S._built[carrier] and S._built[carrier][slot] end

-- ── A lost launch is bought again (the user, 2026-12-20; it used to be rebuilt free next session) ─────────────
-- Lost, a launch's slot is marked in its carrier's record (record.launches_lost, kept in the save: string keys for
-- JSON) and nothing is built there until a shipwright that fits shuttle bays sells a replacement (S.REPLACE_COST: the
-- launch only, the clamp survives): RT.launchShopReply, in the shipwright's menu. The GM can replace one free (Ship
-- Upgrades -> <ship>).
S.REPLACE_COST = 800

function S.isLost(carrier, slot)
    local rec = RT.valid(carrier) and RT.shipRecord(carrier)
    return rec ~= nil and rec ~= false and rec.launches_lost ~= nil and rec.launches_lost[tostring(slot or 1)] == true
end

function S.setLost(carrier, slot, lost)
    local rec = RT.valid(carrier) and RT.shipRecord(carrier)
    if not rec then return end
    rec.launches_lost = rec.launches_lost or {}
    rec.launches_lost[tostring(slot or 1)] = lost and true or nil
    RT.saveCampaign()
end

-- The lost slots a carrier has room for, in order.
function S.lostSlots(carrier)
    local out = {}
    for slot = 1, S.slots(carrier) do if S.isLost(carrier, slot) then out[#out + 1] = slot end end
    return out
end

-- A replacement: the slot is free again and the launch is built once the ship is in open space.
function S.replace(carrier, slot)
    if not S.isLost(carrier, slot) then return false end
    S.setLost(carrier, slot, false)
    if S._built[carrier] then S._built[carrier][slot] = nil end
    S.want(carrier)
    return true
end

-- ── A launch taken from its clamp, and recovered (The Lone Survivor: a thief flies it off) ─────────────────────────
-- S.take(carrier, slot): the launch leaves the clamp without the "lost" notice (the story says what happened): the
-- ship is removed and its slot marked lost, so if it never comes back, a hangar yard sells a replacement as usual.
-- Returns its name, or nil when there was none aboard. S.recover(carrier, slot, hull_frac): it is back: the slot is
-- free again and a launch is built in the clamp once the ship is in open space, carrying the damage it came back
-- with (hull_frac, 0..1).
S._next_hull = S._next_hull or {}

function S.take(carrier, slot)
    slot = slot or 1
    local s = S.of(carrier, slot)
    if not s or not S.isAboard(s) then return nil end
    local name = S.nameOf(s)
    S._hidden[s], S._hold[s], S._seating[s], S._placed[s], S._pos[s] = nil, nil, nil, nil, nil
    S._crew[s], S._crew_t[s], S._cash[s], S._cash_shown[s] = nil, nil, nil, nil
    S._craft[s], S._slot[s] = nil, nil
    if S._of[carrier] then S._of[carrier][slot] = nil end
    s:destroy()
    S.setLost(carrier, slot, true)
    return name
end

-- The GM marks a launch lost (Ship Upgrades -> <ship> -> "Finch lost"): for a loss the save never recorded (playtest
-- 2026-12-28: lost under the old rules, it was back the next session) or any story reason. One riding the clamp is
-- taken off it; one out flying is left alone (returns false and why); none at all just marks the slot. Then a hangar
-- yard sells a replacement as usual (or the GM's "Replace Finch").
function S.markLost(carrier, slot)
    slot = slot or 1
    if not RT.valid(carrier) or slot > S.slots(carrier) then return false, "no launch slot" end
    if S.isLost(carrier, slot) then return false, "already lost" end
    local s = S.of(carrier, slot)
    if s and not S.isAboard(s) then return false, "out flying: dock it first" end
    if s then S.take(carrier, slot) else S.setLost(carrier, slot, true) end
    return true
end

function S.recover(carrier, slot, hull_frac)
    slot = slot or 1
    if hull_frac then
        S._next_hull[carrier] = S._next_hull[carrier] or {}
        S._next_hull[carrier][slot] = math.max(0.05, math.min(1, hull_frac))
    end
    return S.replace(carrier, slot)
end

-- The shipwright's offer (core/stations.lua calls this inside its menu): a replacement for each lost launch, at
-- yards that fit shuttle bays. Returns the line for the menu's text, or nil.
function RT.launchShopReply(source, target)
    local info = RT.stations[target:getCallSign()]
    if not info or not RT.stocks(info, S.UPGRADE) then return nil end
    local lost = S.lostSlots(source)
    if #lost == 0 then return nil end
    local names = {}
    for _, slot in ipairs(lost) do
        local name = S.NAMES[slot]
        names[#names + 1] = name
        addCommsReply(string.format("Replace the %s (%d)", name, S.REPLACE_COST), function(s, t)
            if not S.isLost(s, slot) then
                setCommsMessage("\"Looks like that's already been seen to. No charge.\"")
            elseif RT.credits(s) < S.REPLACE_COST then
                setCommsMessage("\"Come back when you can pay for it.\"")
            else
                RT.addCredits(-S.REPLACE_COST, "a new launch, the " .. name, s)
                S.replace(s, slot)
                setCommsMessage(string.format("\"A new %s, fresh off the slip. She'll be in your clamp once you're clear of "
                    .. "the station.\"", name))
                RT.emit("upgrade", {id = "launch_replaced", how = "bought", station = t:getCallSign(), ship = s:getCallSign()})
            end
            addCommsReply("Back to shipwright", function(s2, t2) RT.shipwrightMenu(s2, t2) end)
        end)
    end
    return string.format("A new launch for your clamp (%d cr each): the %s was lost.", S.REPLACE_COST, table.concat(names, " and the "))
end

function S.build(carrier, slot)
    slot = slot or 1
    if not RT.valid(carrier) or RT.isCraft(carrier) then return nil end
    local have = S.of(carrier, slot)
    if have then return have end
    -- A launch whose carrier is gone (the ship was lost and rebuilt): it is this one's now.
    for s, c in pairs(S._craft) do
        if RT.valid(s) and not RT.valid(c) and S._carrier_name[s] == carrier:getCallSign() and S._slot[s] == slot then
            S._craft[s] = carrier
            _setOf(carrier, slot, s)
            S._built[carrier] = S._built[carrier] or {}
            S._built[carrier][slot] = true
            return s
        end
    end
    if S.isLost(carrier, slot) then return nil end   -- lost: waits for a replacement (S.replace)
    if _built(carrier, slot) then return nil end
    S._built[carrier] = S._built[carrier] or {}
    S._built[carrier][slot] = true
    local s = PlayerSpaceship():setTemplate(S.TEMPLATE)
    S._craft[s], S._slot[s] = carrier, slot
    _setOf(carrier, slot, s)
    s:setFaction(carrier:getFaction()):setCallSign(S.nameFor(carrier, slot))
    S._carrier_name[s] = carrier:getCallSign()
    S.fit(s)
    RT.onKill(s, function(self)   -- destroyed in a fight: crew remains where it died, and it counts (an achievement)
        S.crewRemains(self)
        if STATS and STATS.inc then STATS.inc("launches_lost", 1) end
    end)
    local hurt = S._next_hull[carrier] and S._next_hull[carrier][slot]   -- (recovered: as damaged as it came back)
    if hurt then
        S._next_hull[carrier][slot] = nil
        pcall(function() s:setHull(s:getHullMax() * hurt) end)
    end
    -- Straight into its seat on the bow (S.seat), out of sight until it is there.
    S.hide(s)
    S.seat(s)
    pcall(function() carrier:addToShipLog(s:getCallSign() .. " is in the clamp: one laser, three HVLI. Pick it on the "
        .. "ship list to fly it.", "#80FF80") end)
    log("[RT] " .. s:getCallSign() .. " built for " .. carrier:getCallSign())
    return s
end

-- Riding the clamp, a launch is out of sight (playtest, 2026-12-16: its name showed on Helm and the other radars
-- beside the carrier): no radar blip (so no label), no 3D model, no exhaust. Launched, they come back as its
-- template made them. The ship itself is still there, docked, recharging and reloading.
-- Its callsign goes too (the radars draw a name label from the callsign alone, blip or no blip) and its beam mount
-- (they draw its arc): both put back on launch. The ship list (faction, type name, callsign) still reads
-- "Independent Launch Finch" (playtest, 2026-12-16): docked, the name moves into its type name ("Launch Finch").
-- Its impulse engine goes too (playtest, 2026-12-19: a second line of dots beside the carrier's on the radars, on
-- whichever side it was clamped): every radar drops a fading "ghost dot" every 5 s at each ship that has an impulse
-- engine (EmptyEpsilon's radarView.cpp, updateGhostDots), blip or no blip. A docked ship needs no engine: the clamp
-- carries it. All of them come back from the template on launch (the build changes none of them but the beam).
S.TYPE = "Launch"
S.HIDDEN_PARTS = {"radar_trace", "mesh_render", "engine_emitter", "impulse_engine", "beam_weapons"}
S.RESTORED_PARTS = {"radar_trace", "mesh_render", "engine_emitter", "impulse_engine"}   -- (the beam is set by hand)
S._hidden = S._hidden or {}   -- launch -> its callsign while hidden

function S.setType(s, name)
    pcall(function() s.components.typename = {type_name = name, localized = name} end)
end

function S.hide(s)
    if S._hidden[s] or not RT.valid(s) then return end
    local name = s:getCallSign()
    S._hidden[s] = name
    for _, part in ipairs(S.HIDDEN_PARTS) do pcall(function() s.components[part] = nil end) end
    s:setCallSign("")
    S.setType(s, S.TYPE .. " " .. name)
end

-- ── The launch's looks: a small tug (the user, 2026-12-20: "less like a fighter, more like a shuttle"; then "the tug
-- looks like a good model") ───────────────────────────────────────────────────────────────────────────────────
-- Its 3D model is EmptyEpsilon's stock "space_tug" (scripts/model_data.lua: as big as the Magpie at its own scale, so
-- shrunk to S.MINI), docked on the stern and flying alike; flying, its exhaust is the tug's two engines at the same
-- scale. Taken from the model data (__model_data, as EmptyEpsilon's own ScanProbe() does). Its body, blip, beam and
-- handling are still the Player Fighter's.
S.MODEL = "space_tug"
S.MINI = 0.35
S.ICON_SCALE = 0.5   -- its radar blip, flying, against the template's (the fighter icon)

local function _modelData(part)
    local md = __model_data and __model_data[S.MODEL]
    return md and md[part] and table.deepcopy(md[part]) or nil
end

-- The launch's model at S.MINI x size, moved by offset (in the launch's frame). The template's fighter if the model
-- data is missing.
function S.model(s, offset, size)
    local m = _modelData("mesh_render")
    if m then
        m.scale = (m.scale or 1) * S.MINI * (size or 1)
    else
        local t = __ship_templates and __ship_templates[S.TEMPLATE]
        m = table.deepcopy(t and t.mesh_render or {})
        m.scale = (m.scale or 1) * (size or 1)
    end
    m.mesh_offset = offset or {0, 0, 0}
    return m
end

-- Flying: the model's engine emitters at the launch's scale (the template's single red one if there are none).
function S.exhaust(s)
    local e = _modelData("engine_emitter")
    if not e then return end
    local list = e.emitters or e
    for _, em in ipairs(list) do
        if type(em.position) == "table" then
            for i = 1, 3 do em.position[i] = (em.position[i] or 0) * S.MINI end
        end
        if em.scale then em.scale = em.scale * S.MINI end
    end
    pcall(function() s.components.engine_emitter = nil end)
    pcall(function() s.components.engine_emitter = e end)
end

function S.show(s)
    local name = S._hidden[s]
    if not name then return end
    S._hidden[s] = nil
    S._placed[s] = nil
    if not RT.valid(s) then return end
    s:setCallSign(name)
    S.setType(s, S.TYPE)
    local t = __ship_templates and __ship_templates[S.TEMPLATE]
    -- (removed first: assigning a table to a component a ship still has only sets the fields it lists, so the
    -- stern offset would stay on the launched ship)
    pcall(function() s.components.mesh_render = nil end)
    for _, part in ipairs(S.RESTORED_PARTS) do
        if t and t[part] then pcall(function() s.components[part] = table.deepcopy(t[part]) end) end
    end
    pcall(function() s.components.mesh_render = S.model(s) end)   -- the small tug, where it is
    S.exhaust(s)
    -- Its blip at half the template's size (playtest, 2026-12-20: it was bigger than the Magpie's): the icon's size in
    -- world units (radius) and its clamps on screen (min_size, max_size), so it is half at every zoom.
    pcall(function()
        local rt, tt = s.components.radar_trace, t.radar_trace
        rt.radius = (tt.radius or 0) * S.ICON_SCALE
        rt.min_size = (tt.min_size or 16) * S.ICON_SCALE
        rt.max_size = (tt.max_size or 256) * S.ICON_SCALE
    end)
    local b = S.BEAM
    pcall(function() s:setBeamWeapon(0, b.arc, b.dir, b.range, b.cycle, b.damage) end)
end

-- A launch's name, hidden or not.
function S.nameOf(s) return S._hidden[s] or (RT.valid(s) and s:getCallSign()) or nil end

-- ── Seated on the bow, shown on the stern (the user, 2026-12-20; docs/BACKLOG.md had the plan) ────────────────
-- The engine holds a docked ship at the spot where it touched the carrier, and turns it every frame to face straight
-- away from the carrier's centre (EmptyEpsilon's docking.cpp); a script can set neither. So a launch is seated on the
-- bow, on the centreline: there "facing away" is the carrier's own heading, and it turns with the carrier. Only its
-- 3D model is shown, slid aft onto the stern flank with mesh_render.mesh_offset (applied after the rotation, synced to
-- every client): the Finch to starboard, the Linnet to port. Blip, callsign, exhaust, impulse engine and beam stay
-- hidden. A launch docked any other way (its pilot, at an angle) is seated again, out of sight meanwhile.
-- Seating: set just ahead of the nose, touching by SEAT_GAP, facing forward, moving with the carrier, docking; the
-- engine docks it on contact and adds 2 units, so the two hulls end up just clear (no push between them).
S.SEAT_GAP = 0.5         -- units of overlap when set to dock (the circles: carrier 80, launch 40)
S.SEAT_TOLERANCE = 3     -- degrees: a docked launch this close to the carrier's heading is seated
S.SEAT_TIMEOUT = 3       -- seconds: a seating that has not docked by then gives up (the launch is shown, undocked)
-- Where the model sits, from the carrier's centre: units aft, out to the side (the second launch mirrored), up; and
-- its size against S.MINI. The GM nudges these live (Ship Upgrades -> <ship> -> Launch placement...).
-- (Seen 2026-12-20: the location and size are right; up 0 sat a little below the Magpie's centreline, so it is raised
-- by about 1.2 times its own height.)
S.PLACE = S.PLACE or {aft = 40, out = 30, up = 15, scale = 1.0}
S._seating = S._seating or {}   -- launch -> when its seating began
S._placed  = S._placed or {}    -- launch -> the placement its model was last given

local function _angleDiff(a, b) return (a - b + 180) % 360 - 180 end

function S.isSeated(s)
    local c = S._craft[s]
    return S.isAboard(s) and RT.valid(c) and math.abs(_angleDiff(s:getRotation(), c:getRotation())) < S.SEAT_TOLERANCE
end

-- Put the launch on the carrier's nose to dock there (see above). Out of sight meanwhile (it is hidden first).
function S.seat(s)
    local c = S._craft[s]
    local dp = RT.valid(s) and s.components.docking_port
    if not dp or not RT.valid(c) then return end
    S._seating[s] = getScenarioTime()
    S._placed[s] = nil
    pcall(function() s.components.mesh_render = nil end)
    dp.state = "not_docking"
    local x, y = c:getPosition()
    local r = c:getRotation()
    local d = _radius(c, 80) + _radius(s, 40) - S.SEAT_GAP
    s:setPosition(x + math.cos(math.rad(r)) * d, y + math.sin(math.rad(r)) * d)
    s:setRotation(r)
    pcall(function() s.components.maneuvering_thrusters.target = r end)
    pcall(function()
        local vx, vy = c:getVelocity()
        s.components.physics.velocity = {vx, vy}
    end)
    S.dock(s, c)
end

-- The seated launch's model on the stern flank (only when the placement changed: a component write is sent to
-- every client). The offset is in the launch's own frame, which the engine turns half a turn before applying it.
function S.place(s)
    local c = S._craft[s]
    if not RT.valid(c) then return end
    local P = S.PLACE
    local side = (S._slot[s] == 2) and -1 or 1
    local sx, sy = s:getPosition()
    local cx, cy = c:getPosition()
    local d = math.sqrt((sx - cx) ^ 2 + (sy - cy) ^ 2)
    local sig = string.format("%.1f %.1f %.1f %.2f %.1f %s %.2f", P.aft, P.out, P.up, P.scale, d, S.MODEL, S.MINI)
    if S._placed[s] == sig and s.components.mesh_render then return end
    local m = S.model(s, {d + P.aft, -side * P.out, P.up}, P.scale)
    pcall(function() s.components.mesh_render = m end)
    S._placed[s] = sig
end

-- GM: change the placement (one of aft / out / up / scale) for every seated launch; returns the new table.
function S.nudge(key, delta)
    local P = S.PLACE
    if P[key] == nil then return P end
    P[key] = (key == "scale") and math.max(0.2, math.floor((P[key] + delta) * 100 + 0.5) / 100) or (P[key] + delta)
    return P
end

function S.placementText()
    local P = S.PLACE
    return string.format("Launch placement (from the carrier's centre): aft %g, out %g, up %g, size x%.2f. "
        .. "Tell the developer these numbers to keep them (S.PLACE in core/shuttle.lua).", P.aft, P.out, P.up, P.scale)
end

-- Per frame: build the launches the bays want (in open space), stop one that can't catch its carrier, hide the
-- ones riding the clamp, and scrap a launch its carrier no longer has room for (the GM took the bay or the frame off).
function S.update()
    for c in pairs(S._want) do
        local n = S.slots(c)
        if n == 0 then
            S._want[c] = nil
        else
            local free, waiting = _free(c), false
            for slot = 1, n do
                if not S.of(c, slot) and not S.isLost(c, slot) then
                    if _built(c, slot) then
                        S.build(c, slot)   -- (re-links an orphan launch; otherwise nothing)
                    elseif free then
                        S.build(c, slot)
                    else
                        waiting = true
                    end
                end
            end
            if not waiting then S._want[c] = nil end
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
    for s in pairs(S._craft) do
        if RT.valid(s) then
            S._pos[s] = {s:getPosition()}   -- (for its crew remains, should it be destroyed)
            _showCash(s)
            if not S._crew_t[s] or now - S._crew_t[s] >= S.CREW_EVERY then
                S._crew_t[s] = now
                S._crew[s] = S.crewNames(s)  -- (their names, likewise)
            end
            if S.isAboard(s) then
                S.hide(s)
                if not S.isSeated(s) and not S._seating[s] then
                    S.seat(s)                -- docked at an angle (its pilot): seated on the bow, still out of sight
                else
                    S._seating[s] = nil      -- (a seating that docked askew anyway is left as it is: no loop)
                    S.unload(s)
                    S.place(s)
                end
                S.reload(s, S._craft[s], now)
            elseif S._seating[s] then
                S._reload_t[s], S._dry[s] = nil, nil
                if now - S._seating[s] > S.SEAT_TIMEOUT then
                    S._seating[s] = nil      -- it never touched (blocked): undocked, in sight, for its pilot
                    local dp = s.components.docking_port
                    if dp and dp.state == "docking" then dp.state = "not_docking" end
                    S.show(s)
                end
            else
                S._reload_t[s], S._dry[s] = nil, nil
                S.show(s)
            end
        end
    end
    for s, c in pairs(S._craft) do
        local slot = S._slot[s] or 1
        if not RT.valid(s) then
            S._hidden[s], S._hold[s], S._pos[s] = nil, nil, nil
            S._crew[s], S._crew_t[s], S._cash[s], S._cash_shown[s] = nil, nil, nil, nil
            S._seating[s], S._placed[s] = nil, nil
            S._reload_t[s], S._dry[s] = nil, nil
            S._craft[s], S._slot[s] = nil, nil
            if S._of[c] and S._of[c][slot] == s then
                S._of[c][slot] = nil
                if RT.valid(c) then
                    S.setLost(c, slot, true)
                    pcall(function() c:addToShipLog(string.format("The %s is lost. A shipwright that fits shuttle bays can "
                        .. "build a new one: %d cr.", S.NAMES[slot] or "launch", S.REPLACE_COST), "#FFAA40") end)
                end
            end
        elseif RT.valid(c) and slot > S.slots(c) then
            S._craft[s], S._slot[s] = nil, nil
            if S._of[c] then S._of[c][slot] = nil end
            -- (and not "built this session" any more: a bay fitted again gets a launch; playtest 2026-12-28)
            if S._built[c] then S._built[c][slot] = nil end
            s:destroy()
            if S.slots(c) == 0 then c.components.docking_bay = nil end
        end
    end
    for c in pairs(S._of) do
        if RT.valid(c) then S.updateIcon(c) end
    end
    S.tickAim(now)
end

-- ── Enemies fight the launches too (playtest 2026-12-28) ─────────────────────
-- An enemy ordered onto a ship (the Pit's opponents, patrols, pirates, job and arc fights) used to fight only that
-- ship: a launch out beside it was never shot at. Every attack order on a player ship goes through
-- RT.orderAttack(attacker, ship): the target is picked among the ship, its carrier and their launches out flying
-- within S.AIM_REACH of the attacker, at random weighted by nearness (1 / distance, at least 1U), and kept for
-- S.AIM_HOLD seconds; then picked again. A launch that docks, or goes where `only` says not (the Pit: outside the
-- ring), is dropped at once. Calling it every frame is fine (it only orders on a change). Any other target is a
-- plain orderAttack. An attacker given other orders since (it fled, a toll) is forgotten.
S.AIM_REACH = 6     -- U: a launch this close to the attacker is in the fight
S.AIM_HOLD  = 20    -- seconds on one target before picking again
S.AIM_EVERY = 0.5   -- seconds between the ticker's looks
S._aim = S._aim or {}   -- attacker -> {side = carrier, t = target, till = time, only = fn or nil}

local U_M = 1000   -- metres in a U

-- The carrier and its launches out flying that `only` allows (the carrier always, if it lives).
function S.side(ship, attacker, only)
    local c = RT.carrierOf(ship) or ship
    local out = {}
    if RT.valid(c) then out[#out + 1] = c end
    for _, l in ipairs(S.launches(c)) do
        if not S.isAboard(l) and (not only or only(l))
            and (l == ship or not RT.valid(attacker) or RT.dist(attacker, l) <= S.AIM_REACH * U_M) then
            out[#out + 1] = l
        end
    end
    if #out == 0 and RT.valid(ship) then out[1] = ship end
    return out, c
end

-- Which of them (roll 0..1, default math.random()): weighted by 1 / distance to the attacker.
function S.pickTarget(attacker, ship, only, roll)
    local cands = S.side(ship, attacker, only)
    if #cands <= 1 or not RT.valid(attacker) then return cands[1] end
    local w, total = {}, 0
    for i, t in ipairs(cands) do
        w[i] = 1 / math.max(RT.dist(attacker, t), U_M)
        total = total + w[i]
    end
    local r = (roll or math.random()) * total
    for i, t in ipairs(cands) do
        r = r - w[i]
        if r <= 0 then return t end
    end
    return cands[#cands]
end

local function _usable(rec, t)
    if not RT.valid(t) then return false end
    if RT.isCraft(t) then
        if S.isAboard(t) or RT.carrierOf(t) ~= rec.side then return false end
        if rec.only and not rec.only(t) then return false end
    end
    return true
end

-- What it is ordered to attack, or nil (on other orders: the engine keeps the last target after orderFlyTowards).
local function _attacking(s)
    local ok, o, t = pcall(function() return s:getOrder(), s:getOrderTarget() end)
    if ok and o == "Attack" then return t end
    return nil
end

local function _order(s, t)
    if _attacking(s) == t then return end
    pcall(function() s:orderAttack(t) end)
end

function RT.orderAttack(s, ship, only)
    if not (RT.valid(s) and RT.valid(ship)) then return end
    local c = RT.carrierOf(ship) or ship
    if not (S._of[c] or RT.isCraft(ship)) then   -- not a ship with launches: as it was
        S._aim[s] = nil
        return _order(s, ship)
    end
    local now = getScenarioTime()
    local rec = S._aim[s]
    if rec then rec.only = only end   -- (this call's rule judges the held target)
    if not rec or rec.side ~= c or now >= rec.till or not _usable(rec, rec.t) then
        rec = {side = c, only = only}
        rec.t = S.pickTarget(s, ship, only)
        rec.till = now + S.AIM_HOLD
        S._aim[s] = rec
    end
    _order(s, rec.t)
end

-- An attacker ordered on one of a carrier's side is the other's too: picked again when its time is up or its target
-- docked, and forgotten once it is on other orders (or gone).
function S.tickAim(now)
    if now - (S._aim_t or -1e9) < S.AIM_EVERY then return end
    S._aim_t = now
    for s, rec in pairs(S._aim) do
        if not RT.valid(s) or (RT.valid(rec.t) and _attacking(s) ~= rec.t) then
            S._aim[s] = nil
        elseif now >= rec.till or not _usable(rec, rec.t) then   -- (a launch destroyed under it: back to the rest)
            local side = RT.valid(rec.side) and rec.side or rec.t
            if RT.valid(side) then RT.orderAttack(s, side, rec.only) else S._aim[s] = nil end
        end
    end
end

-- ── The carrier's radar icon (the user, 2026-12-19) ──────────────────────────
-- With launches in its clamp, the carrier's radar blip shows them on the outside of its hull at the stern: one on the
-- upper flank, or one on each (tools/make_radar_icons.py draws them). With none aboard, its own icon again. Each client
-- draws the images from its own files (the client zip: scripts/ragtag/img/); one without them shows the engine's
-- stand-in, a small magenta square.
S.ICONS = {"ragtag/img/radar/launch_docked_1.png", "ragtag/img/radar/launch_docked_2.png"}
S._icon0 = S._icon0 or {}   -- carrier -> its own icon (from its template), put back when the clamp is empty

function S.aboardCount(c)
    local n = 0
    for _, l in ipairs(S.launches(c)) do if S.isAboard(l) then n = n + 1 end end
    return n
end

local function _ours(icon) return icon == S.ICONS[1] or icon == S.ICONS[2] end

function S.updateIcon(c)
    local tr = c.components.radar_trace
    if not tr then return end
    local cur = tr.icon
    local n = S.aboardCount(c)
    if n > 0 and not _ours(cur) then S._icon0[c] = cur end   -- (also after a refit rebuilt the component)
    local want = n > 0 and S.ICONS[math.min(n, #S.ICONS)] or S._icon0[c]
    if want and cur ~= want then pcall(function() c.components.radar_trace.icon = want end) end
end
