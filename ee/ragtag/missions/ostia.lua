-- ee/ragtag/missions/ostia.lua
-- The Road to Ostia (6b, the finale; scenarios/sandbox/plan.md, "The finale", designed with the user
-- 2026-12-08/09). After The Broadcast, Kael's Republic moves on Ostia Highport through the Concord's own
-- ports. Each port is one really tough fight: guard ships sized to the crew (MATCH's hard offer), a ring
-- of gun emplacements (shoot them, or hack one quiet for two minutes and kill it) and a huge jammer that
-- reaches halfway back to the last stop. Science scans Imperial ships for a dossier, Relay hails with the
-- line that fits, and a hurt ship stands down and withdraws as Republic. A taken port turns Republic: free
-- missiles and repairs, a supply drop on call, Kael moves up. Arbiter gives a heavy bow tube, Galen military
-- fuel and coolant. Ostia ends it: Marshal Vane goes down with his ship. GM guide: docs/GM_OSTIA_MISSION.md
-- "Kael" means Kael, or Haddad when Kael is dead (kael_alive false): every line has her version.
--
-- Structure: init -> hook -> siege -> done ("victory")
--   hook    the forward base near Port Vesper (The Broadcast's, or its own): dock, and Kael briefs the road.
--   siege   the ports in order (ROADS: three on a strong broadcast, four on a weak one); one at a time is
--           defended (st.port). Every guard ship gone (destroyed or turned) and every emplacement destroyed:
--           the port is taken (ostia_taken_<key>), and the next one's defences go up. Ostia taken: done.

require("ragtag/missions/ostia/gifts.lua")   -- the heavy bow tube and the military fuel (gift upgrades)

local M = {}
M.id             = "ostia"
M.name           = "Road to Ostia"   -- (the Missions list's GM button: 18 characters with its mark)
M.summary        = "The finale: Kael's Republic moves on Ostia Highport through the Concord's own ports. Take each "
    .. "one in a hard fight (its guard ships, its guns, its jammer), resupply there, and end it at Ostia."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.BASE_AT       = {x = 6, y = -8}    -- the forward base (U), as The Broadcast's
M.HACK_SECS     = 120     -- a hacked emplacement is quiet this long
M.GUN_RING_U    = 5       -- emplacements stand this far round their port
M.GUN_RANGE_U   = 7       -- and fire this far
M.GUARD_RING_U  = 3       -- guard ships hold this far from their port
M.ENGAGE_U      = 14      -- the crew this close to the port: the fight is on (the fight log starts)
M.TURN_HULL     = 0.5     -- a ship listens only under this share of its hull
M.PICKET_TURN_HULL = 0.9  -- a lane picket (not a port's own defence) listens once it's barely scratched
M.PICKET_EVERY  = 5       -- seconds between looks for lane pickets to enlist
M.TURN_WAIT     = 60      -- after a wrong line it won't listen for this long
M.SUPPLY_CLOSE  = 1500    -- the supply ship this close to the Magpie: the drop
M.SUPPLY_HULL   = 0.3     -- the drop repairs this share of the hull
M.PAY           = 5000
M.GUARD_TYPES   = {"Phobos T3", "Phobos M3P", "Atlantis X23"}      -- MATCH picks the hard group from these
M.VANE_SHIP     = "Starhammer II"
M.VANE_CS       = "CNS Sovereign Will"

-- The ports. jam_u: halfway back to the previous stop (Ostia's depends on the road: from Galen or Lumen).
-- guards: the group when MATCH can't offer one; guns: emplacements (barrage / lance).
M.PORTS = {
    arbiter = {cs = "Concord Station Arbiter", name = "Arbiter", jam_u = 17, x = -21, y = -27,
        guns = {"lance", "barrage"}, guards = {"Atlantis X23", "Phobos T3", "Phobos T3"}},
    galen   = {cs = "Concord Waypoint Galen", name = "Galen", jam_u = 30, x = -75, y = -52,
        guns = {"lance", "barrage", "lance", "barrage", "lance"}, guards = {"Phobos T3", "Phobos T3", "Phobos M3P"}},
    lumen   = {cs = "Lumen Exchange", name = "Lumen", jam_u = 31, x = -133, y = -75,
        guns = {"barrage", "lance", "barrage"}, guards = {"Atlantis X23", "Phobos T3", "Phobos T3", "Phobos M3P"}},
    ostia   = {cs = "Ostia Highport", name = "Ostia", jam_u = 31, jam_u_weak = 18, x = -109, y = -103,
        guns = {"barrage", "lance", "barrage", "lance"}, guards = {"Atlantis X23", "Phobos T3"}},
}
M.ROADS = {strong = {"arbiter", "galen", "ostia"}, weak = {"arbiter", "galen", "lumen", "ostia"}}

-- The dossiers Science finds on a full scan, and the line Relay must pick. weight: how often it is dealt
-- (the broadcast's grows with its strength; Vane's flagship is always loyal).
M.DOSSIERS = {
    pay = {weight = 3, text = "DOSSIER: Crew pay withheld eleven weeks: 'transitional budget'. Morale reports flagged.",
        line = "When did the Concord last pay you?"},
    home = {weight = 3, text = "DOSSIER: The captain's family is from the Border. Transfer requested twice; denied.",
        line = "You could be home by the end of the week."},
    broadcast = {weight = 1, text = "DOSSIER: Two officers flagged by Internal Affairs for watching the broadcast.",
        line = "You saw the broadcast. You know what they did at the Pale Sun."},
    loyal = {weight = 2, text = "DOSSIER: Political officer aboard. Loyalty: high. Will not be turned.",
        line = nil},
}
M.LINES = {"When did the Concord last pay you?", "You could be home by the end of the week.",
    "You saw the broadcast. You know what they did at the Pale Sun.", "Stand down."}

function M.init_state()
    return {
        station   = nil,   -- Rezkov's station at the forward base (The Broadcast's, or ours)
        own_station = false,
        kael_ship = nil,
        own_kael  = false,
        kael_guards = {},
        port      = nil,   -- the port key being fought for
        jammer    = nil,
        guns      = {},    -- emplacement entities
        guards    = {},    -- Imperial guard ships
        dossier   = {},    -- ship -> dossier key
        deaf_until = {},   -- ship -> time it listens again
        turned    = {},    -- ships that stood down (withdrawing)
        picket    = {},    -- lane picket ship -> its dossier (world/defenders.lua drives them; see _enlistPickets)
        next_picket = 0,
        rec       = nil,   -- the fight log record (BOUT)
        hailed    = {},    -- port key -> Kael's arrival hail sent
        supply    = nil,   -- the supply ship
        supply_used = {},  -- port key -> a drop was called for this fight
        next_hail = 0,
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local function _active(phase)
    return MISSIONS.statusOf("ostia") == "active" and (phase == nil or MISSIONS.phaseOf("ostia") == phase)
end

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

function M.kaelAlive() return RT.flag("kael_alive") ~= false end
local function _she() return M.kaelAlive() and "Kael" or "Haddad" end
local function _kaelCs() return M.kaelAlive() and "CWS Meridian" or "CWS Quiet Hours" end

-- The road the crew is on: fixed when the job is taken (by the broadcast's strength: 3 strong, else weak).
function M.road()
    local r = RT.flag("ostia_road")
    if r ~= "strong" and r ~= "weak" then r = ((RT.flag("broadcast_strength") or 1) >= 3) and "strong" or "weak" end
    return M.ROADS[r], r
end

local function _taken(key) return RT.flag("ostia_taken_" .. key) == true end

-- The next port to take, or nil when Ostia is taken.
function M.nextPort()
    for _, key in ipairs(M.road()) do
        if not _taken(key) then return key end
    end
    return nil
end

-- The last port taken on the road (Kael waits there), or nil.
function M.lastTaken()
    local last = nil
    for _, key in ipairs(M.road()) do if _taken(key) then last = key end end
    return last
end

local function _portEnt(key)
    local s = RT.find(M.PORTS[key].cs)
    return RT.valid(s) and s or nil
end

local function _portXY(key)
    local s = _portEnt(key)
    if s then return s:getPosition() end
    return M.PORTS[key].x * U, M.PORTS[key].y * U
end

function M.jamU(key)
    local p = M.PORTS[key]
    local _, road = M.road()
    if key == "ostia" and road == "weak" then return p.jam_u_weak end
    return p.jam_u
end

-- ── The forward base, Kael's ship and her guards ────────────────────────────

local _stationComms   -- forward

local function _ensureBase(st)
    local bx, by = M.BASE_AT.x * U, M.BASE_AT.y * U
    if not RT.valid(st.station) then
        local s = RT.find("Rezkov's station")
        if RT.valid(s) and ARC.near(s, bx, by, 5000) then
            st.station, st.own_station = s, false             -- The Broadcast's, at the base
        else
            s = CpuShip():setTemplate("Defense platform"):setFaction("Unknown")
            s:setCallSign("Rezkov's station"):setPosition(bx, by)
            s:setCanBeDestroyed(false)
            s:orderIdle()
            s:setRotationMaxSpeed(0):setSpin(6)
            ARC.register(s)
            st.station, st.own_station = s, true
        end
    end
    st.station:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _stationComms(src, tgt) end,
        "[Rezkov's station] No response on this frequency."))
end

-- Kael's ship and her two guards, near the base or the last port taken. Indestructible (she cannot die).
local function _ensureKael(st)
    if not RT.valid(st.kael_ship) then
        local k = RT.find(_kaelCs())
        if RT.valid(k) then
            st.kael_ship, st.own_kael = k, false
        else
            k = CpuShip():setTemplate(M.kaelAlive() and "Phobos T3" or "Flavia P.Falcon"):setFaction("Concord Republic")
            k:setCallSign(_kaelCs())
            k:orderIdle()
            ARC.register(k)
            st.kael_ship, st.own_kael = k, true
            local bx, by = M.BASE_AT.x * U, M.BASE_AT.y * U
            k:setPosition(bx + 1800, by + 600)
        end
        st.kael_ship:setCanBeDestroyed(false)
        st.kael_ship:setFaction("Concord Republic")
    end
    for i, cs in ipairs({"CWS Vigil", "CWS Constant"}) do
        if not RT.valid(st.kael_guards[i]) then
            local kx, ky = st.kael_ship:getPosition()
            local g = CpuShip():setTemplate("Phobos T3"):setFaction("Concord Republic"):setCallSign(cs)
            g:setPosition(kx + (i == 1 and -1500 or 1500), ky + 1200)
            g:setCanBeDestroyed(false)
            g:setDescriptions("Concord Republic frigate.", "One of " .. _she() .. "'s guard ships.")
            g:orderDefendTarget(st.kael_ship)
            ARC.register(g)
            st.kael_guards[i] = g
        end
    end
end

-- Kael (and her guards) to a taken port, out of the fight's way.
local function _kaelTo(st, key)
    _ensureKael(st)
    local x, y = _portXY(key)
    st.kael_ship:setPosition(x + 2500, y + 2500)
    for i, g in ipairs(st.kael_guards) do
        if RT.valid(g) then g:setPosition(x + 2500 + (i == 1 and -1500 or 1500), y + 3700) end
    end
end

local function _kaelHail(st, text)
    if not ARC.hail(st.kael_ship, text, _she()) then ARC.log("[" .. _she() .. "] " .. text, "#9FE6D6") end
end

-- ── The Republic's gifts (gift upgrades: never sold, in the GM's Ship Upgrades menu) ──
-- Arbiter: the heavy bow tube (kept). Galen: military fuel and coolant (`military_fuel`), until the mission
-- ends: taken back at the end, and on a reset or Disable (a reset takes the tube back too).

local _HACK_SYSTEMS = {"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive",
    "frontshield", "rearshield"}

local function _grantFuel()
    if not RT.hasUpgrade("military_fuel") then RT.grantUpgrade("military_fuel", "Galen's Republic quartermasters") end
end

local function _removeFuel()
    if RT.hasUpgrade("military_fuel") then RT.revokeUpgrade("military_fuel") end
end

-- ── A port's defences ───────────────────────────────────────────────────────

local function _dealDossier(never_loyal)
    local strength = RT.flag("broadcast_strength") or 1
    local pool, total = {}, 0
    for key, d in pairs(M.DOSSIERS) do
        local w = d.weight * (key == "broadcast" and strength * 1.5 or 1)
        if never_loyal and key == "loyal" then w = 0 end
        pool[#pool + 1] = {key = key, w = w}
        total = total + w
    end
    table.sort(pool, function(a, b) return a.key < b.key end)
    local r = math.random() * total
    for _, e in ipairs(pool) do
        r = r - e.w
        if r <= 0 and e.w > 0 then return e.key end
    end
    return never_loyal and "pay" or "loyal"
end

-- The Concord's lane pickets (world/defenders.lua: they hunt wanted ships on their own, and so join the
-- fights near Galen and between Lumen and Ostia). During the siege each gets a dossier, never loyal, and
-- turns far more easily than a port's own defence (PICKET_TURN_HULL): the user, 2026-12-09. The defenders
-- plugin leaves a turned picket (Concord Republic) alone.
local _guardComms   -- forward (below)
local function _enlistPickets(st, now)
    if now < (st.next_picket or 0) then return end
    st.next_picket = now + M.PICKET_EVERY
    for _, s in ipairs((DEFENDERS and DEFENDERS.picketShips and DEFENDERS.picketShips()) or {}) do
        do
            if not st.picket[s] and s:getFaction() ~= "Concord Republic" then
                local key = _dealDossier(true)
                st.picket[s] = key
                s:setDescriptionForScanState("fullscan", "A Concord lane picket, far from Ostia and Vane.\n\n"
                    .. M.DOSSIERS[key].text)
                s:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _guardComms(src, tgt) end,
                    '"Concord picket. Move along."'))
            end
        end
    end
end

local function _addGuard(st, tmpl, cs, x, y, dossier)
    local s = CpuShip():setTemplate(tmpl):setFaction("Concord Hostile"):setCallSign(cs)
    s:setPosition(x, y)
    s:setWarpDrive(false)
    pcall(function() s:setJumpDrive(false) end)
    local d = dossier or _dealDossier()
    st.dossier[s] = d
    s:setDescriptionForScanState("notscanned", "Concord warship.")
    s:setDescriptionForScanState("friendorfoeidentified", "Concord warship. Imperial.")
    s:setDescriptionForScanState("simplescan", "Imperial Concord warship, holding a port for Marshal Vane.")
    s:setDescriptionForScanState("fullscan", "Imperial Concord warship, holding a port for Marshal Vane.\n\n"
        .. M.DOSSIERS[d].text)
    s:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _guardComms(src, tgt) end,
        '"Imperial channel. Clear it."'))
    ARC.register(s)
    st.guards[#st.guards + 1] = s
    return s
end

-- The hard group MATCH offers against the Magpie (its learned skill: the Pit's, when the Pit has one),
-- or the port's own list.
local function _guardGroup(key)
    local p = ARC.player()
    if p and MATCH and MATCH.offer then
        local skill = (PIT and PIT.skill and PIT.skill(p)) or 1
        local ok, list = pcall(MATCH.offer, M.GUARD_TYPES, {p}, skill)
        if ok and list then
            for _, o in ipairs(list) do if o.slot == "hard" then return o.group, o end end
        end
    end
    return M.PORTS[key].guards, nil
end

local _NAMES = {"CPV Steadfast", "CPV Rampart", "CPV Diligence", "CPV Bulwark", "CPV Sentinel", "CPV Constancy",
    "CPV Order", "CPV Vigilant"}

local function _gunHacked(t)
    ARC.log(string.format("[Relay] %s hacked: it's down for %d seconds. Kill it.", t.obj:getCallSign(), M.HACK_SECS),
        "#80FF80")
end

function M.spawnPort(st, key)
    local P = M.PORTS[key]
    local px, py = _portXY(key)
    st.port, st.guns, st.guards, st.dossier, st.deaf_until = key, {}, {}, {}, {}
    -- The jammer: nothing to see or shoot, its range circle showing where the warp ends.
    st.jammer = PROX.makeJammer(px, py, M.jamU(key))
    for _, c in ipairs({"radar_trace", "mesh_render", "physics", "hull", "callsign", "science_description"}) do
        pcall(function() st.jammer.components[c] = nil end)
    end
    -- The emplacements, in a ring.
    for i, kind in ipairs(P.guns) do
        local a = (i - 1) * 2 * math.pi / #P.guns + 0.4
        local g = PLATFORMS.spawn{kind = kind, body = "ship", faction = "Concord Hostile",
            x = px + math.cos(a) * M.GUN_RING_U * U, y = py + math.sin(a) * M.GUN_RING_U * U,
            max_range = M.GUN_RANGE_U * U, hack_secs = M.HACK_SECS, on_hacked = _gunHacked,
            callsign = string.format("%s gun %d", P.name, i)}
        g:setDescriptions("Imperial gun emplacement.", "An Imperial gun emplacement. Relay can hack it quiet for two "
            .. "minutes; then destroy it.")
        ARC.register(g)
        st.guns[#st.guns + 1] = g
    end
    -- The guard ships.
    local group, offer = _guardGroup(key)
    st.offer = offer
    for i, tmpl in ipairs(group) do
        local a = (i - 1) * 2 * math.pi / #group
        _addGuard(st, tmpl, _NAMES[(i - 1) % #_NAMES + 1] .. " (" .. P.name .. ")",
            px + math.cos(a) * M.GUARD_RING_U * U, py + math.sin(a) * M.GUARD_RING_U * U)
    end
    if key == "ostia" then
        local v = _addGuard(st, M.VANE_SHIP, M.VANE_CS, px - 2000, py - 2000, "loyal")
        v:setDescriptionForScanState("fullscan", "Marshal Irenaeus Vane's flagship. Fleet Command.\n\n"
            .. "DOSSIER: Marshal Vane commands aboard. Loyalty: absolute. Will not be turned.")
        st.vane = v
    end
    for _, s in ipairs(st.guards) do s:orderDefendLocation(px, py) end
    -- The port itself is Vane's while besieged: no docking, no comms, no repairs for the crew there (and
    -- its own defender, world/defenders.lua, follows it). Republic once taken; plain Concord on a reset.
    local ent = _portEnt(key)
    if ent then ent:setFaction("Concord Hostile") end
    st.rec = nil
    RT.setObjective("Take " .. P.name, true, "ostia")
end

local function _clearPort(st)
    if st.rec and BOUT and BOUT.finish then pcall(BOUT.finish, st.rec, "stopped") end
    st.rec = nil
    ARC.kill(st.jammer)
    st.jammer = nil
    ARC.kill(st.guns)
    ARC.kill(st.guards)
    st.guns, st.guards, st.dossier, st.deaf_until, st.vane = {}, {}, {}, {}, nil
    if st.port and not _taken(st.port) then   -- a siege called off: the port is plain Concord again
        local ent = _portEnt(st.port)
        if ent and ent:getFaction() == "Concord Hostile" then ent:setFaction("Concord") end
    end
    st.port = nil
end

-- ── Turning ships (Science's dossier, Relay's line) ─────────────────────────

local function _hullShare(s)
    local ok, h, m = pcall(function() return s:getHull(), s:getHullMax() end)
    if not ok or not m or m <= 0 then return 1 end
    return h / m
end

-- The ship stands down: Republic now, off to the last taken port (or the base), gone a while later.
function M.standDown(st, s)
    for i, g in ipairs(st.guards) do if g == s then table.remove(st.guards, i); break end end
    st.turned[#st.turned + 1] = s
    s:setFaction("Concord Republic")
    local key = M.lastTaken()
    local tx, ty = M.BASE_AT.x * U, M.BASE_AT.y * U
    if key then tx, ty = _portXY(key) end
    pcall(function() s:orderFlyTowardsBlind(tx, ty) end)
    ARC.log("[" .. s:getCallSign() .. "] stands down and withdraws for the Republic.", "#9FE6D6")
    RT.after(180, function() ARC.kill(s) end, "ostia_turned_" .. tostring(s))
end

_guardComms = function(src, tgt)
    local st = MISSIONS.stateOf("ostia")
    local picket = st and st.picket and st.picket[tgt]
    local d = st and (st.dossier[tgt] or picket)
    if not (st and d and _active("siege")) then
        setCommsMessage('"Concord picket. Move along."')   -- (a picket after the siege was called off)
        return
    end
    setCommsMessage(picket and '"Concord picket. We\'re a long way from Ostia out here. What do you want?"'
        or '"Imperial warship. This is a closed channel. Say your piece."')
    for _, line in ipairs(M.LINES) do
        addCommsReply(line, function()
            local now = getScenarioTime()
            if (st.deaf_until[tgt] or 0) > now then
                setCommsMessage('"We\'ve heard enough from you."')
            elseif d == "loyal" or tgt == st.vane then
                setCommsMessage(tgt == st.vane and '"This is Marshal Vane. I will see you dead, and your Republic with you."'
                    or '"Nice try. The commissar\'s listening, and so am I."')
                st.deaf_until[tgt] = now + M.TURN_WAIT
            elseif M.DOSSIERS[d] and M.DOSSIERS[d].line == line
                   and _hullShare(tgt) < (picket and M.PICKET_TURN_HULL or M.TURN_HULL) then
                setCommsMessage('"...All right. All right. We\'re done. We stand down."')
                M.standDown(st, tgt)
            elseif M.DOSSIERS[d] and M.DOSSIERS[d].line == line then
                setCommsMessage('"Maybe. But we\'re not beaten yet."')
                st.deaf_until[tgt] = now + M.TURN_WAIT / 2
            else
                setCommsMessage('"You don\'t know the first thing about us."')
                st.deaf_until[tgt] = now + M.TURN_WAIT
            end
        end)
    end
end

-- ── The supply drop ─────────────────────────────────────────────────────────

function M.sendSupply(st, key)
    if not st.port or st.supply_used[st.port] or RT.valid(st.supply) then return false end
    st.supply_used[st.port] = true
    local x, y = _portXY(key)
    local s = CpuShip():setTemplate("Equipment Freighter 1"):setFaction("Concord Republic")
    s:setCallSign("CWS Provision"):setPosition(x + 1500, y - 1500)
    s:setDescriptions("Republic supply ship.", "A Republic supply ship: missiles, power cells and hull patches.")
    pcall(function() s:setImpulseMaxSpeed(110) end)
    ARC.register(s)
    st.supply, st.supply_from = s, key
    ARC.log("[" .. M.PORTS[key].name .. "] Supply ship on its way to you. Keep it alive.", "#9FE6D6")
    return true
end

local function _dropSupplies(st, p)
    for _, w in ipairs({"Homing", "HVLI", "Nuke", "Mine", "EMP"}) do
        pcall(function() p:setWeaponStorage(w, p:getWeaponStorageMax(w)) end)
    end
    pcall(function() p:setEnergy(p:getMaxEnergy()) end)
    pcall(function() p:setHull(math.min(p:getHullMax(), p:getHull() + p:getHullMax() * M.SUPPLY_HULL)) end)
    ARC.log("[CWS Provision] Supplies across: missiles full, power cells charged, hull patched. Good hunting.", "#80FF80")
    local s = st.supply
    st.supply = nil
    if RT.valid(s) and st.supply_from then
        local x, y = _portXY(st.supply_from)
        pcall(function() s:orderFlyTowardsBlind(x, y) end)
        RT.after(90, function() ARC.kill(s) end, "ostia_supply_home")
    end
end

local function _tickSupply(st)
    local s, p = st.supply, ARC.player()
    if not s then return end
    if not RT.valid(s) then
        st.supply = nil
        ARC.log("[Republic] The supply ship was lost.", "#FF8080")
        return
    end
    if not p then return end
    local px, py = p:getPosition()
    if RT.dist(s, p) <= M.SUPPLY_CLOSE then return _dropSupplies(st, p) end
    pcall(function() s:orderFlyTowardsBlind(px, py) end)
end

-- ── Taking a port ───────────────────────────────────────────────────────────

local _FALL = {
    arbiter = "This is Concord Station Arbiter. The Imperial ships are gone, and so are their orders. We stand with the Republic.",
    galen   = "Waypoint Galen. Doctor Galen treated anyone who came through the airlock; we'd like to get back to that. We stand with the Republic.",
    lumen   = "Lumen Exchange. The Treasury's people have left in a hurry. The rest of us stand with the Republic.",
    ostia   = "Ostia Highport. The Marshal's flag is down. Ostia stands with the Republic.",
}

-- Kael's word on the next port.
function M.briefFor(key)
    local P = M.PORTS[key]
    local tips = {
        arbiter = "Arbiter first. Pickets and a heavy, and their first gun emplacements. Have Relay try the guns: "
            .. "a hack shuts one down long enough to kill it.",
        galen   = "Galen next. A ring of guns is the real threat there. Relay hacks them quiet, Weapons kills them.",
        lumen   = "Lumen held for Vane. It has the most ships of any port, and the most crews worth turning. Scan them.",
        ostia   = "Ostia. Marshal Vane's flagship, the heaviest guns, the biggest jammer. Vane won't turn. Nobody "
            .. "aboard that ship will.",
    }
    return string.format("%s Guards round the port, %d gun emplacements, and a jammer out to about %dU. Resupply before "
        .. "you go.", tips[key], #P.guns, M.jamU(key))
end

local function _finish(st)
    RT.flag("ostia_arc_done", "victory")
    MISSIONS.phase("ostia", "done")
end

function M.takePort(st, key)
    if _taken(key) then return end
    if st.rec and BOUT and BOUT.finish then pcall(BOUT.finish, st.rec, "won") end
    st.rec = nil
    RT.flag("ostia_taken_" .. key, true)
    ARC.kill(st.jammer)
    st.jammer = nil
    st.port = nil
    local s = _portEnt(key)
    if s then s:setFaction("Concord Republic") end
    RT.setMissilePrice(M.PORTS[key].cs, 0)
    local msg = '"' .. _FALL[key] .. ' Dock for repairs and missiles: they\'re on the house. And hail us if we can help '
        .. 'during the fighting."'
    if not ARC.hail(s, msg, M.PORTS[key].name) then ARC.log("[" .. M.PORTS[key].name .. "] " .. msg, "#9FE6D6") end
    _kaelTo(st, key)
    if key == "arbiter" then
        RT.grantUpgrade("heavy_bow", "the Republic's refit at Arbiter")
    elseif key == "galen" then
        ARC.log("[Galen] Military-grade reactor fuel and coolant loaded: systems draw less, run cooler and cool faster "
            .. "until this is over.", "#80FF80")
        _grantFuel()
    end
    if key == "ostia" then return _finish(st) end
    local nxt = M.nextPort()
    st.hail_next = nxt
    st.next_hail = getScenarioTime() + 4
end

-- ── Station comms: the briefing, the supply drop ────────────────────────────

local function _corsairLine()
    local s = "The Corsairs are tying up Sentinel Fleet Yard, so Vane won't be able to make reinforcements."
    if RT.flag("corsair_arc_done") == "defended" then
        return s .. " Once they heard the Magpie was involved, they were in."
    end
    return s .. " " .. _she() .. " negotiated that " .. (M.kaelAlive() and "herself" or "with them") .. ". They stand "
        .. "to be treated a lot better under a Concord Republic."
end

-- Rezkov's briefing at the forward base, a page at a time (each at most M.PAGE_MAX characters: the arc test checks
-- every variant), each {text, the crew's reply}; the last reply accepts. Rezkov speaks, Kael (or Haddad) closes on
-- turning crews. The user's words, 2026-12-09.
M.PAGE_MAX = 520

function M.briefingPages()
    local road, kind = M.road()
    local names = {}
    for _, k in ipairs(road) do names[#names + 1] = M.PORTS[k].name end
    local she = _she()
    local leader = M.kaelAlive()
        and "the Imperial forces against Kael's Republic. Kael is ready to take charge, but she needs"
        or "the Imperial forces against the Republic Commander Kael died for. Haddad is ready to take charge, but she needs"
    local lumen = kind == "strong"
        and "Our broadcast hit hard enough that Lumen already came over to our side."
        or "Our broadcast didn't hit hard enough to bring Lumen over: it's still Vane's, and we take it too."
    return {
        {'Rezkov: "The broadcast hit home, and the Concord is in civil war: ' .. leader .. ' to make it to Ostia, the '
            .. 'capital port, in one piece. We don\'t have a navy to speak of, so once again we\'re asking you to act on '
            .. 'our behalf. You will be well rewarded."', "Go on."},
        {'Rezkov: "We start by taking ' .. table.concat(names, ", then ") .. ". " .. lumen .. " Our intelligence "
            .. 'shows that Vane is digging in and intends to stay in power at Ostia. Every port is jammed solid and ringed '
            .. 'with guns."', "And then?"},
        {'Rezkov: "Clear a port\'s defences and they should come over to our side and help us on our way: free missiles '
            .. 'and repairs. Once a port is clear, let us know, and ' .. she .. '\'s meager forces can move up. '
            .. _corsairLine() .. '"', "Anything else?"},
        {she .. ': "One more thing. Not every crew on Vane\'s side wants to be there. Some may come over to us with '
            .. 'focused persuasion: have Science scan them for what they care about, and Relay hail them with it. A '
            .. 'ship that\'s hurting listens better."', "We're ready."},
    }
end

-- The whole briefing in one text (the test's and the GM guide's view of it).
function M.briefing()
    local t = {}
    for _, p in ipairs(M.briefingPages()) do t[#t + 1] = p[1] end
    return table.concat(t, "\n\n")
end

-- A strong broadcast brought Lumen over before the fighting started: Republic, free missiles (a reset puts it back,
-- _resetPorts). On the weak road it is fought for like the others.
local function _lumenCameOver()
    if select(2, M.road()) ~= "strong" then return end
    local l = _portEnt("lumen")
    if l then l:setFaction("Concord Republic") end
    RT.setMissilePrice(M.PORTS.lumen.cs, 0)
end

_stationComms = function(src, tgt)
    if _active("hook") then
        if not ARC.docked(src, tgt, '"Dock. We\'re planning a war."') then return end
        local function page(i)
            local pages = M.briefingPages()
            setCommsMessage(pages[i][1])
            addCommsReply(pages[i][2], function()
                if i < #pages then return page(i + 1) end
                if not _active("hook") then return end
                RT.flag("ostia_road", (select(2, M.road())))
                RT.flag("ostia_accepted", true)
                RT.clearObjective("broadcast")   -- The Broadcast's "Report to Rezkov": reported (this arc took the base's comms)
                MISSIONS.phase("ostia", "siege")
                setCommsMessage('"Then let\'s go and get our Concord back."')
            end)
        end
        page(1)
        return
    end
    if _active("siege") then
        setCommsMessage('"Keep going. We\'re right behind you."')
        return
    end
    setCommsMessage("[Rezkov's station] No response on this frequency.")
end

-- A taken port's menu: the supply drop, while the fight for the next port is on.
local function _portHook(key)
    return function(src, tgt)
        local st = MISSIONS.stateOf("ostia")
        if not st or not _active("siege") or not _taken(key) or not st.port then return end
        if st.supply_used[st.port] then return end
        addCommsReply("Send us a supply ship", function(s2, t2)
            if M.sendSupply(st, key) then
                setCommsMessage('"Provision\'s on her way: missiles, power, hull patches. Keep her alive."')
            else
                setCommsMessage('"We\'ve nothing left to send right now."')
            end
        end)
    end
end

-- One hook per port, made once (ARC.stationHook keys by function: a new one each time would add the
-- menu entry again).
M._hooks = {}
for key in pairs(M.PORTS) do M._hooks[key] = _portHook(key) end

-- ── The fight ───────────────────────────────────────────────────────────────

local function _tickSiege(st, now)
    local p = ARC.player()
    _tickSupply(st)
    _enlistPickets(st, now)
    -- Kael's word after a port falls (a moment after the port's own hail).
    if st.hail_next and now >= (st.next_hail or 0) then
        st.next_hail = now + 3
        local key = st.hail_next
        local text = '"Well done. My people are moving up to ' .. M.PORTS[M.lastTaken()].name .. ". " .. M.briefFor(key) .. '"'
        if ARC.hail(st.kael_ship, text, _she()) then st.hail_next = nil end
    end
    local key = M.nextPort()
    if not key then return end
    if st.port ~= key then
        _clearPort(st)
        M.spawnPort(st, key)
    end
    local px, py = _portXY(key)
    -- The fight is on: the fight log, and Kael's word at the first port.
    if p and not st.rec and ARC.near(p, px, py, M.ENGAGE_U * U) then
        if BOUT and BOUT.start then
            local ok, rec = pcall(BOUT.start, {source = "ostia", ships = {p}, enemies = ARC.alive(st.guards),
                info = {port = key, r_value = st.offer and st.offer.r_value or nil}})
            st.rec = ok and rec or false
        else
            st.rec = false
        end
        if key == "arbiter" and not st.hailed.persuade then
            st.hailed.persuade = true
            _kaelHail(st, '"' .. (M.kaelAlive() and "I know some of these crews." or "Kael knew some of these crews.")
                .. ' They may be able to be turned with the right persuasion. Scan them first."')
        end
    end
    if st.rec and BOUT and BOUT.tick then pcall(BOUT.tick, st.rec, now) end
    -- Keep the guards on the Magpie once it's close.
    for _, s in ipairs(st.guards) do
        if RT.valid(s) and p and ARC.near(p, px, py, M.ENGAGE_U * U) and s:getOrderTarget() ~= p then
            pcall(function() s:orderAttack(p) end)
        end
    end
    if st.vane and not RT.valid(st.vane) and not st.vane_dead then
        st.vane_dead = true
        ARC.log("[Ostia] The Sovereign Will breaks apart. Marshal Vane went down with his ship.", "#FFD060")
    end
    -- Every guard gone and every gun destroyed: the port is taken.
    if #ARC.alive(st.guards) == 0 and #ARC.alive(st.guns) == 0 then M.takePort(st, key) end
end

-- The Magpie lost mid-siege: the port it was attacking resets (taken ports stay taken). It comes back at
-- Port Vesper, as ever.
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _active("siege") then return end
    local st = MISSIONS.stateOf("ostia")
    if st and st.port then
        if st.rec and BOUT and BOUT.finish then pcall(BOUT.finish, st.rec, "lost") end
        st.rec = nil
        _clearPort(st)   -- the next tick builds it again
        ARC.log("[" .. _she() .. "] We lost you. The port's defences are back up. Regroup and try again.", "#FF8080")
    end
end)

-- ── Science database ────────────────────────────────────────────────────────

for _, key in ipairs({"arbiter", "galen", "lumen", "ostia"}) do
    local k = key
    ARC.briefing("ostia_brief_" .. k, {
        want = function()
            if not RT.flag("ostia_accepted") then return false end
            for _, r in ipairs(M.road()) do if r == k then return _taken(k) or M.nextPort() == k end end
            return false
        end,
        title = "The Road to Ostia: " .. M.PORTS[k].name,
        text = function() return _she() .. ": " .. M.briefFor(k) end,
        kv = function() return {["Port"] = M.PORTS[k].cs, ["Guns"] = tostring(#M.PORTS[k].guns),
            ["Jammer"] = M.jamU(k) .. "U"} end,
    })
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _resetPorts()
    for key, P in pairs(M.PORTS) do
        local s = _portEnt(key)
        if s then s:setFaction("Concord") end
        RT.setMissilePrice(P.cs, nil)
    end
end

local function _clearWorld(st)
    _clearPort(st)
    _removeFuel(st)
    ARC.kill(st.supply)
    st.supply = nil
    ARC.kill(st.turned or {})
    st.turned, st.picket = {}, {}
    ARC.kill(st.kael_guards or {})
    st.kael_guards = {}
    if st.own_kael then ARC.kill(st.kael_ship) end
    st.kael_ship, st.own_kael = nil, false
    if st.own_station then ARC.kill(st.station) end
    st.station, st.own_station = nil, false
    _resetPorts()
    for _, z in ipairs({"the Concord Core", "the Arbiter Line", "the Escrow Marches"}) do PROX.resumeZone(z) end
    RT.clearObjective("ostia")
end

-- ── The epilogue: the end of the story ──────────────────────────────────────
-- After the victory, Kael's ship docks at Ostia Highport, and once docked (or after EPILOGUE_DOCK_SECS anyway)
-- she hails the Magpie: the end of every arc, a page at a time (each at most M.PAGE_MAX): the Pale Sun
-- farms, the Corsairs, the Concord, and thanks to the Magpie (the user, 2026-12-10). Busy comms: tried every
-- 2 s for EPILOGUE_RETRY_SECS, then a log line asks the crew to hail her. Her ship tells it again when
-- hailed. This session only (a new session after the victory starts in "done", with no Kael ship).
M.EPILOGUE_DOCK_SECS  = 60
M.EPILOGUE_RETRY_SECS = 60

-- The pages, each {text, the crew's reply}; the last reply closes.
function M.epiloguePages()
    local she, alive = _she(), M.kaelAlive()
    local who = alive and "This is Kael" or "Haddad here"
    local mercy = RT.flag("maw_arc_done") == "mercy"
    local corsairs = RT.flag("corsair_arc_done") == "defended"
    return {
        {'"Magpie, ' .. who .. ', docked at Ostia Highport. The Senate is meeting in open session for the first time '
            .. 'in twenty years, and I have a seat by the door. Before the newsfeeds get it wrong, I wanted you to hear '
            .. 'how it all came out, from me."', "Go on."},
        {(mercy
            and '"Word from the Maw. Not as many of the Pale Sun colonists woke as we hoped, but the ones who did are '
                .. 'clearing the old colony domes and bringing the farms back online. '
            or '"Word from the Maw. The Pale Sun colonists, the people we called the Hollow, are clearing the old '
                .. 'colony domes and bringing the farms back online. ')
            .. 'Their first harvest is already coming in. By next season their grain will feed the Rim and half the '
            .. 'Border, and Lastchance is turning into a market town."', "And the Corsairs?"},
        {(corsairs
            and '"Reva Okonkwo has signed a truce with the Republic. Blackwater\'s crews trade at the Border ports under '
                .. 'their own colours now, and the tariff collectors have been called home. '
            or '"Blackwater\'s families are coming home from the Gauntlet, and the Republic has offered them terms. '
                .. 'They\'re listening, which is more than the old Concord ever got. ')
            .. 'It will take time, but the Corsairs are starting to look like neighbours."', "And the Concord?"},
        {'"The Ashgrave files are public. The collection crews are standing down, and the Audit Service answers to '
            .. 'the Senate now. It won\'t be perfect, and some of it will be slow. But the Concord answers to its '
            .. 'people again, and it will be a great deal less brutal than what came before."', "What now?"},
        {'"None of this happens without the Magpie. You took the jobs nobody else would and saw every one of them '
            .. 'through' .. (alive and "" or ", the way Commander Kael knew you would") .. '. Thank you, all of you, '
            .. 'from all of us.\n\nThe Drift is still big, and there\'s always work for a good crew. Carry on, '
            .. 'and keep flying."', "Keep flying."},
    }
end

-- Kael's ship's comms after the victory: the epilogue, page by page.
local function _epilogueComms(st)
    local pages = M.epiloguePages()
    local function page(i)
        setCommsMessage(pages[i][1])
        addCommsReply(pages[i][2], function()
            if i < #pages then return page(i + 1) end
            st.epilogue_heard = true
            ARC.log("[" .. _she() .. "] The Drift is yours to fly. Keep flying, Magpie.", "#9FE6D6")
            setCommsMessage('"' .. _she() .. ' out."')
        end)
    end
    page(1)
end

local function _epilogueHail(st)
    local p = ARC.player()
    if not (p and RT.valid(st.kael_ship)) then return false end
    local ok, opened = pcall(function() return st.kael_ship:openCommsTo(p) end)
    return ok and opened == true
end

-- Every 2 s after the victory: wait for her to dock (or the time to run out), then hail until it goes through.
local function _tickEpilogue(st)
    if st.epilogue_hailed or not RT.valid(st.kael_ship) then return end
    local now = getScenarioTime()
    local docked = st.kael_ship:getDockedWith()
    if (docked or now >= st.epilogue_at) and now <= st.epilogue_at + M.EPILOGUE_RETRY_SECS + M.EPILOGUE_DOCK_SECS then
        if _epilogueHail(st) then st.epilogue_hailed = true; return end
    elseif now > st.epilogue_at + M.EPILOGUE_RETRY_SECS + M.EPILOGUE_DOCK_SECS then
        st.epilogue_hailed = true
        ARC.log("[" .. _she() .. "] " .. _she() .. " is docked at Ostia Highport and wants a word: hail "
            .. _kaelCs() .. ".", "#9FE6D6")
        return
    end
    RT.after(2, function() _tickEpilogue(st) end, "ostia_epilogue")
end

function M.startEpilogue(st)
    if not RT.valid(st.kael_ship) then return end
    st.kael_ship:setCommsScript(""):setCommsFunction(ARC.comms(function() _epilogueComms(st) end,
        '"' .. _she() .. ' here. I\'ll talk to the Magpie\'s crew first."'))
    local ostia = _portEnt("ostia")
    if ostia then st.kael_ship:orderDock(ostia) end
    st.epilogue_at = getScenarioTime() + M.EPILOGUE_DOCK_SECS
    RT.cancelTimer("ostia_epilogue")
    RT.after(2, function() _tickEpilogue(st) end, "ostia_epilogue")
end

-- The victory screen: on every station of every player ship and on the GM's screen; play goes on.
local _VICTORY = "THE CONCORD REPUBLIC\n\nOstia has fallen to the Republic and Marshal Vane is dead. "
    .. "The Concord answers to its citizens again.\n\nThe Drift owes the crew of the Magpie more than it can say."

function M.resolve(st)
    _clearPort(st)
    _removeFuel(st)
    for _, z in ipairs({"the Concord Core", "the Arbiter Line", "the Escrow Marches"}) do PROX.resumeZone(z) end
    -- Lumen, if it sat it out, comes over too.
    local lumen = _portEnt("lumen")
    if lumen then lumen:setFaction("Concord Republic"); RT.setMissilePrice(M.PORTS.lumen.cs, 0) end
    ARC.once("ostia_rewarded", function()
        RT.addCredits(M.PAY, "The Road to Ostia: the Republic's thanks")
        local cur = RT.getReputation("Concord") or 0
        RT.addReputation("Concord", 1000 - cur, "The Concord Republic")
    end)
    RT.clearObjective("ostia")
    _kaelHail(st, '"It\'s over. Ostia is ours, and the Concord is the Republic now. ' .. _cr(M.PAY)
        .. ' credits, and the thanks of every one of us. You did this."')
    M.startEpilogue(st)           -- Kael docks at Ostia and tells how it all came out
    globalMessage(_VICTORY, 20)   -- every screen, the GM's too
    ARC.withPlayer(function(p)    -- and a message on each of the Magpie's stations, until dismissed
        for _, stn in ipairs({"Helms", "Weapons", "Engineering", "Engineering+", "Science", "Relay", "Tactical",
                              "Operations", "AltRelay", "SinglePilot"}) do
            pcall(function() p:addCustomMessage(stn, "ostia_victory_" .. stn, _VICTORY) end)
        end
    end)
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("ostia_supply_home")
    RT.cancelTimer("ostia_epilogue")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.route("ostia", {
            {"ostia_arc_done", "done"},
            {"ostia_accepted", "siege"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st)
        _ensureBase(st)
        _ensureKael(st)
        if not RT.objectives.broadcast then RT.setObjective("Report to Rezkov", true, "ostia") end
    end,
    update = function(st)
        if not RT.valid(st.station) then _ensureBase(st) end
        if not RT.valid(st.kael_ship) then _ensureKael(st) end   -- (The Broadcast reset by the GM took hers)
    end,
}

M.phases.siege = {
    enter = function(st)
        _ensureBase(st)
        _ensureKael(st)
        for _, z in ipairs({"the Concord Core", "the Arbiter Line", "the Escrow Marches"}) do PROX.suspendZone(z) end
        -- Ports taken in an earlier session are the Republic's again.
        for _, key in ipairs(M.road()) do
            if _taken(key) then
                local s = _portEnt(key)
                if s then s:setFaction("Concord Republic") end
                RT.setMissilePrice(M.PORTS[key].cs, 0)
            end
        end
        _lumenCameOver()
        local last = M.lastTaken()
        if last then _kaelTo(st, last) end
        if _taken("galen") then _grantFuel() end   -- (a cancel took it back: the siege goes on with it)
        for key, P in pairs(M.PORTS) do ARC.stationHook(P.cs, M._hooks[key]) end
        st.port = nil
    end,
    update = function(st, delta, now) _tickSiege(st, now) end,
}

-- ── Trigger: the broadcast is on the air ────────────────────────────────────

M.triggers = {
    not_flagged    = {"ostia_arc_done"},
    requires       = function() return RT.flag("broadcast_arc_done") ~= nil end,
    requires_label = "The Broadcast done (the broadcast on the air)",
}

M.phase_order = {"init", "hook", "siege"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"ostia_"}

M.flags = {
    ostia_accepted   = "the crew took the job at the forward base (Kael's briefing): the siege",
    ostia_road       = '"strong" (Arbiter, Galen, Ostia) | "weak" (and Lumen): fixed when the job is taken, by broadcast_strength',
    ["ostia_taken_*"] = "ostia_taken_<arbiter|galen|lumen|ostia>: the port is the Republic's",
    ostia_rewarded   = "paid (once)",
    ostia_arc_done   = 'outcome: "victory" (Ostia taken, Vane dead)',
}
M.reads = {"broadcast_arc_done", "broadcast_strength", "kael_alive", "corsair_arc_done", "maw_arc_done"}

M.gm_state_fn = function()
    local st = MISSIONS.stateOf("ostia") or {}
    local ph = MISSIONS.phaseOf("ostia")
    if MISSIONS.statusOf("ostia") == "done" then return "Victory" end
    if ph == "siege" then
        local key = M.nextPort()
        if not key then return "Ostia taken" end
        local _, road = M.road()
        return string.format("%s road; %s: %d guards, %d guns%s", road, M.PORTS[key].name, #ARC.alive(st.guards or {}),
            #ARC.alive(st.guns or {}), st.rec and ", fighting" or "")
    end
    if ph == "hook" then return "Report at the forward base" end
    return ph or MISSIONS.statusOf("ostia")
end

M.gm_reset = function(st, target)
    RT.cancelTimer("ostia_supply_home")
    RT.cancelTimer("ostia_epilogue")
    _clearWorld(st)   -- (takes Galen's fuel and coolant back)
    -- "Never happened": Arbiter's gift goes too (a jump past Arbiter grants it again).
    if RT.hasUpgrade("heavy_bow") then RT.revokeUpgrade("heavy_bow") end
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("ostia", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("ostia_accepted", true) end,
}

local _jump = ARC.jumper("ostia")

-- A GM jump to a port: every port before it on the road taken (and their gifts), Lumen put on the road.
local function _toPort(key)
    return _jump("siege", function(st)
        RT.flag("ostia_road", key == "lumen" and "weak" or (select(2, M.road())))
        for _, k in ipairs(M.road()) do
            if k == key then break end
            RT.flag("ostia_taken_" .. k, true)
            if k == "arbiter" then RT.grantUpgrade("heavy_bow", "GM: the road to Ostia") end
            if k == "galen" then _grantFuel() end
        end
    end)
end

local function _portCurrent(key)
    return function() return _active("siege") and M.nextPort() == key end
end

M.gm_states = {
    {key = "hook",    label = "→ Hook",    fn = _jump("hook")},
    {key = "arbiter", label = "→ Arbiter", fn = _toPort("arbiter"), current = _portCurrent("arbiter")},
    {key = "galen",   label = "→ Galen",   fn = _toPort("galen"),   current = _portCurrent("galen")},
    {key = "lumen",   label = "→ Lumen",   fn = _toPort("lumen"),   current = _portCurrent("lumen")},
    {key = "ostia",   label = "→ Ostia",   fn = _toPort("ostia"),   current = _portCurrent("ostia")},
    {key = "done_victory", label = "→ Done: Victory", fn = _jump("done", function()
        for _, k in ipairs(M.road()) do RT.flag("ostia_taken_" .. k, true) end
        RT.flag("ostia_arc_done", "victory")
    end)},
}

M.gm_actions = {
    ARC.travel("Base", {"hook"}, function(st) return st.station end),
    ARC.travel("Port", {"siege"}, function(st) local k = M.nextPort(); return k and M.PORTS[k].cs end),
    -- Win the current port's fight: every guard and gun gone.
    {label = "Clear port", phases = {"siege"}, fn = function(st)
        ARC.kill(st.guards); ARC.kill(st.guns)
    end},
    -- Relay's hack on the nearest live emplacement, for the GM: it goes quiet for HACK_SECS.
    {label = "Hack a gun", phases = {"siege"}, fn = function(st)
        for _, g in ipairs(st.guns or {}) do
            local t = RT.valid(g) and PLATFORMS.entry(g)
            if t and not PLATFORMS.isOff(t) then
                for _, sys in ipairs(_HACK_SYSTEMS) do pcall(function() g:setSystemHackedLevel(sys, 1.0) end) end
                return
            end
        end
    end},
    {label = "Supply drop", phases = {"siege"}, fn = function(st)
        local k = M.lastTaken()
        if k then M.sendSupply(st, k) else addGMMessage("No port taken yet: the supply drop comes from a taken port.") end
    end},
}

if ACH and ACH.define then
    ACH.define{id = "the_republic", name = "The Concord Republic", category = "story", hidden = true,
        desc = "Take Ostia for the Republic.",
        check = function(s) return RT.flag("ostia_arc_done") == "victory" end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_ostia_republic",
     when = function() return RT.flag("ostia_arc_done") == "victory" end,
     text = "Ostia's flying the Republic's colours. They say Kael's going to open the Senate's doors and let the Border in to watch."},
    {id = "aftermath_ostia_vane",
     when = function() return RT.flag("ostia_arc_done") == "victory" end,
     text = "Marshal Vane went down with the Sovereign Will. Half the Core's mourning him. The other half's dancing in the corridors."},
    {id = "aftermath_ostia_magpie",
     when = function() return RT.flag("ostia_arc_done") == "victory" end,
     text = "Every port from Arbiter to Ostia has a free round waiting for the crew of the Magpie. Most of them have a plaque, too."},
}

MISSIONS.register(M)
