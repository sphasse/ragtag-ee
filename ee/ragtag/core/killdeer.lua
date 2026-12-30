-- ee/ragtag/core/killdeer.lua
-- the killdeer (the user, 2026-12-19; named for the bird that fakes a broken wing to lead predators away): the "killdeer" upgrade, a modest comms fitting sold with the
-- probe upgrades. From then on every probe the ship launches can broadcast a fake distress call once. Relay selects
-- a probe and presses "Link to Science" (the engine tells no script what Relay has selected, but a link it does):
-- while a probe is linked, Relay and Operations get a "Killdeer" button, and pressing it starts that probe's call:
-- RT.KILLDEER.SECS seconds, or until the probe is gone.
--
-- Who answers: the Concord's own ordinary ships within REACH_U of the call: the patrols PROX sends
-- (world/proximity.lua), the port guards and the lane pickets (world/defenders.lua). Ships a mission spawns never do
-- (those layers simply never ask). A responder that answers flies to the call, searches SEARCH_SECS, and goes back to
-- what it was doing; each answers a given call once. One already in a fight (its target within ENGAGED_U), a
-- shake-down with a ship stopped, or a patrol on its way home does not answer.
-- Caught: when the searchers find the probe with the ship that sent the call within EXPOSE_U of it, they know where
-- it came from: Concord standing EXPOSE_REP for that ship. Corsairs and Shroud Raiders ignore it.
--
-- The responders call RT.KILLDEER.respond(resp, ships, now, can_start) every tick or so, with a table of their own
-- (`resp`); while it returns true they give no orders of their own, and on the tick it returns false, true (the
-- search over) they put their own orders back. Core never names PROX or DEFENDERS.

RT.KILLDEER = RT.KILLDEER or {}
local CB = RT.KILLDEER
CB.UPGRADE     = "killdeer"
CB.SECS        = 90      -- how long a probe calls
CB.REACH_U     = 20      -- U: Concord ships this close to the call answer it
CB.ARRIVE_U    = 1.5     -- U: this close to the call, they are searching
CB.SEARCH_SECS = 60      -- how long they search there
CB.TRAVEL_MAX  = 240     -- s: gave up getting there (blocked, or the call far off): back to work
CB.EXPOSE_U    = 8       -- U: the ship that sent the call this close when they find the probe: caught
CB.EXPOSE_REP  = -50     -- Concord standing for being caught
CB.ENGAGED_U   = 5       -- U: a responder whose target is this close is in a fight and does not answer
CB.POSITIONS   = {"relay", "operations"}

CB._beacons = CB._beacons or {}   -- live calls: {probe, ship, x, y, ends, id}
CB._called   = CB._called or {}     -- probe -> true: each probe calls once
CB._seq     = CB._seq or 0
CB._next    = 0

local U = 1000

function CB.fitted(ship) return RT.hasUpgrade(CB.UPGRADE, ship) end

-- The probe Relay has linked to Science on this ship, or nil.
function CB.linkedProbe(p)
    local rl = RT.valid(p) and p.components.radar_link
    local e = rl and rl.linked_entity
    if RT.valid(e) and e.components.allow_radar_link then return e end
    return nil
end

local function _beaconOf(probe)
    for _, b in ipairs(CB._beacons) do if b.probe == probe then return b end end
end

function CB.isKilldeer(probe) return _beaconOf(probe) ~= nil end

-- Relay's button: the linked probe starts calling. False when it can't (no upgrade, no probe, called already).
function CB.trigger(p, probe)
    probe = probe or CB.linkedProbe(p)
    if not RT.valid(p) or not CB.fitted(p) or not RT.valid(probe) or CB._called[probe] then return false end
    CB._called[probe] = true
    CB._seq = CB._seq + 1
    local x, y = probe:getPosition()
    CB._beacons[#CB._beacons + 1] = {probe = probe, ship = p, x = x, y = y, ends = getScenarioTime() + CB.SECS, id = CB._seq}
    RT.popup(p, "relay", string.format("The killdeer is calling: a distress call from the probe on every Concord "
        .. "channel, for %d seconds. Any Concord ship within %dU will come to look, and a ship found near the call "
        .. "when they get there is caught faking it.", CB.SECS, CB.REACH_U))
    RT.emit("killdeer", {ship = p:getCallSign()}, "low")
    CB.tick(true)
    return true
end

-- The live calls (a copy).
function CB.active()
    local out = {}
    for _, b in ipairs(CB._beacons) do out[#out + 1] = b end
    return out
end

local function _near(ships, x, y, r)
    for _, s in ipairs(ships) do
        if RT.valid(s) then
            local sx, sy = s:getPosition()
            if (sx - x) ^ 2 + (sy - y) ^ 2 <= r * r then return s end
        end
    end
end

local function _order(ships, x, y)
    for _, s in ipairs(ships) do
        if RT.valid(s) then pcall(function() s:orderFlyTowards(x, y) end) end
    end
end

-- What Relay hears of the call: a pop-up on Relay (RT.popup), not a log line.
local function _say(b, msg)
    RT.popup(b.ship, "relay", msg)
end

-- See the header. `resp` is the responder's own table; `ships` its live ships; `can_start` false when it is busy
-- with something it won't leave (a fight, a stop, going home).
function CB.respond(resp, ships, now, can_start)
    local call = resp.call
    if not call then
        if not can_start then return false end
        for _, b in ipairs(CB._beacons) do
            resp.answered = resp.answered or {}
            if not resp.answered[b.id] then
                local s = _near(ships, b.x, b.y, CB.REACH_U * U)
                if s then
                    resp.answered[b.id] = true
                    resp.call = {b = b, x = b.x, y = b.y, started = now, lead = s:getCallSign()}
                    _order(ships, b.x, b.y)
                    _say(b, string.format("Concord channels: %s is answering the distress call.", s:getCallSign()))
                    return true
                end
            end
        end
        return false
    end
    local b = call.b
    local alive = false
    for _, s in ipairs(ships) do if RT.valid(s) then alive = true end end
    if not alive then resp.call = nil; return false, true end
    if RT.valid(b.probe) then
        local x, y = b.probe:getPosition()
        if math.abs(x - call.x) + math.abs(y - call.y) > 200 then
            call.x, call.y = x, y
            _order(ships, x, y)
        end
    end
    if not call.arrived and _near(ships, call.x, call.y, CB.ARRIVE_U * U) then call.arrived = now end
    local done = (call.arrived and now - call.arrived >= CB.SEARCH_SECS) or (not call.arrived and now - call.started > CB.TRAVEL_MAX)
    if not done then return true end
    resp.call = nil
    local owner = b.ship
    if call.arrived and RT.valid(owner) then
        local ox, oy = owner:getPosition()
        if (ox - call.x) ^ 2 + (oy - call.y) ^ 2 <= (CB.EXPOSE_U * U) ^ 2 then
            RT.addReputation("Concord", CB.EXPOSE_REP, "caught faking a distress call", owner)
            owner:addToShipLog(string.format("[Concord] %s: That distress call came from your ship. Faking an emergency is "
                .. "a crime, Captain. It goes on your record.", call.lead), "#FF4444")
            RT.emit("killdeer_caught", {ship = owner:getCallSign()}, "low")
            return false, true
        end
    end
    _say(b, string.format("Concord channels: %s found nothing at the distress call and is going back to its patrol.",
        call.lead))
    return false, true
end

-- Every half second from RT.update: calls that end, and each ship's button and countdown.
function CB.tick(force)
    local now = getScenarioTime()
    if not force and now < CB._next then return end
    CB._next = now + 0.5
    for i = #CB._beacons, 1, -1 do
        local b = CB._beacons[i]
        if RT.valid(b.probe) then b.x, b.y = b.probe:getPosition() end
        if now >= b.ends or not RT.valid(b.probe) then
            table.remove(CB._beacons, i)
            _say(b, "The killdeer's distress call has gone quiet.")
        end
    end
    for _, p in ipairs(RT.players) do
        if RT.valid(p) then
            local st = RT.shipState(p)
            local probe = CB.fitted(p) and CB.linkedProbe(p) or nil
            local button, info
            if probe then
                local b = _beaconOf(probe)
                if b then
                    local left = math.max(0, b.ends - now)
                    info = string.format("Killdeer %d:%02d", math.floor(left / 60), math.floor(left % 60))
                elseif not CB._called[probe] then
                    -- Just "Killdeer": one probe is linked at a time, and its own name is the engine's ("1320P",
                    -- playtest 2026-12-19: it read as noise).
                    button = "Killdeer"
                end
            end
            if st.cb_ship ~= p then st.cb_button, st.cb_info, st.cb_probe, st.cb_ship = false, false, nil, p end
            if button ~= st.cb_button or probe ~= st.cb_probe then
                for _, pos in ipairs(CB.POSITIONS) do
                    if button then
                        local pr = probe
                        pcall(function() p:addCustomButton(pos, "rt_killdeer_" .. pos, button, function() CB.trigger(p, pr) end, 8) end)
                    else
                        pcall(function() p:removeCustom("rt_killdeer_" .. pos) end)
                    end
                end
                st.cb_button, st.cb_probe = button, probe
            end
            if info ~= st.cb_info then
                for _, pos in ipairs(CB.POSITIONS) do
                    if info then
                        pcall(function() p:addCustomInfo(pos, "rt_killdeer_info_" .. pos, info, 9) end)
                    else
                        pcall(function() p:removeCustom("rt_killdeer_info_" .. pos) end)
                    end
                end
                st.cb_info = info
            end
        end
    end
end
