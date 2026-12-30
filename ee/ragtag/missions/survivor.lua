-- ee/ragtag/missions/survivor.lua
-- The Lone Survivor: a freighter adrift in the Rim between Hob's Landing and Lastchance, spinning slowly, its life
-- support calling for help: one life sign aboard. The Magpie docks and brings out the survivor, Jarek Sloane, who
-- offers good money for passage to Tamsin Hollow. He is a con man: 40U out from Tamsin he knocks the Magpie's systems
-- down to 5%, takes every credit token aboard and flies off in the Finch for Halcyon Rest. The crew repairs (the
-- ordinary repair drones), hacks and chases; disabled and boarded, the Finch, the credits and Jarek are theirs, and
-- Jarek is worth a bounty at Hob's Landing. (The user, 2026-12-22.) GM guide: docs/GM_SURVIVOR_MISSION.md
--
-- Structure: init -> hook -> derelict -> passage -> chase -> bounty -> done
--   hook      waiting: the ship has its launch aboard, over MIN_CREDITS credits, and comes within HOOK_U of the spot
--             (SPOT, between Hob's Landing and Lastchance Outpost): the derelict appears there and calls for help
--   derelict  dock with it for BOARD_SECS: Jarek comes aboard; scanned closely, the derelict shows the clue (scuttling
--             charges set inside)
--   passage   his fare to Tamsin Hollow (a passenger job, FARE cr, never paid). Within STRIKE_U of Tamsin Hollow with
--             the Finch in its clamp: the strike
--   chase     every system at 5% health (the repair drones bring them back), the ship's credits gone, the Finch gone
--             (RT.SHUTTLE.take) and an AI-flown look-alike flying it for Halcyon Rest at JAREK_SPEED, no warp. Disabled
--             (impulse hacked HACKED_AT or under HEALTH_AT health) and docked with: recovered. Destroyed: credit
--             tokens in the wreck, a third of what he took ("destroyed"). Within ESCAPE_U of Halcyon Rest: he sells
--             the Finch and is gone with the credits ("escaped")
--   bounty    the Finch and the credits back; Jarek in the brig: hand him over at Hob's Landing for BOUNTY cr ("caught")

local M = {}
M.id             = "survivor"
M.name           = "Lone Survivor"
M.summary        = "A derelict adrift in the Rim with one life sign. The survivor, Jarek Sloane, pays for passage to Tamsin "
    .. "Hollow, then cripples the Magpie, takes its credits and steals the Finch. Catch him before he sells it."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.SPOT         = {110, 55}   -- U: the derelict, halfway between Hob's Landing and Lastchance Outpost (the Rim)
M.HOOK_U       = 30          -- the distress call reaches a ship this close (with the conditions met)
M.MIN_CREDITS  = 500         -- the ship must have more than this (there's something to steal)
M.BOARD_SECS   = 10          -- docked with the derelict this long: the survivor is aboard (playtest: 45 was too long)
M.SPIN         = 4           -- degrees a second: the derelict turns, to stand out
M.FARE         = 1000        -- what Jarek offers (never paid)
M.STRIKE_U     = 40          -- within this of Tamsin Hollow (and the Finch aboard): the strike
M.HEALTH_LEFT  = 0           -- every system's health after the strike (playtest: 5% healed too fast)...
M.HEALTH_AFTER = {warp = -0.5, jumpdrive = -0.5, maneuver = -0.5}   -- ...but these, further down
M.HAIL_TRIES   = 10          -- his hails retry every second while the crew's comms are busy, then go to the log
M.JAREK_SPEED  = 120         -- impulse, world units a second
M.JAREK_WARP   = RT.SHUTTLE and RT.SHUTTLE.WARP_SPEED or 500   -- warp 1 at the real Finch's speed (30U a minute):
                             -- under three minutes to Halcyon Rest from the strike at full warp
M.SPEED_STEP   = 20          -- GM "Jarek faster / slower": impulse...
M.WARP_STEP    = 100         -- ...and warp
-- Who shoots at the stolen Finch (the user, 2026-12-23: other Independent ships fired on it). A faction hostile to the
-- crew is hostile to every Independent ship, and player beams fire only at enemies (beamweapon.cpp), so it is an enemy
-- only near the Magpie, within HOSTILE_U (beyond any of her weapons' reach), and a neutral runaway elsewhere.
M.HOSTILE_U       = 6
M.HOSTILE_FACTION = "Fugitive"
M.NEUTRAL_FACTION = "Runaway"
VERSE.addFaction{name = M.NEUTRAL_FACTION, color = {200, 200, 200},
    desc = "A small craft running dark, transponder off. Not looking for a fight."}
M.ESCAPE_U     = 5           -- within this of Halcyon Rest: sold, gone
M.HACKED_AT, M.HEALTH_AT = 0.90, 0.10   -- the Finch's impulse down (as for the Hob Works transport)
M.TOKENS_SHARE = 1 / 3       -- a destroyed Finch's credit tokens: this share of what he took
M.BOUNTY       = 1500        -- Hob's Landing, alive
M.ZONES = {"Halcyon Rest", "the Shroud"}   -- no Shroud Raider patrols on his route during the chase

local _HOB, _LASTCHANCE, _TAMSIN, _HALCYON = "Hob's Landing", "Lastchance Outpost", "Tamsin Hollow", "Halcyon Rest"
local _JAREK = "Jarek Sloane"
local _DERELICT_CS = "Meridian Lark"

function M.init_state()
    return {
        derelict = nil,     -- the derelict (the entity)
        dock_t = nil,       -- when the Magpie docked with the derelict
        clue = false,       -- the crew scanned the derelict fully before the strike
        nudged = false,     -- Jarek asked for the Finch to come in (within range of Tamsin, the Finch out)
        traced_at = nil,    -- when the server log last had a "[SURVIVOR] waiting" line (M.diag, every TRACE_SECS)
        fare = nil,         -- his passenger job
        finch = nil,        -- the stolen Finch: an AI-flown look-alike
        stolen = 0,         -- credits he took
        disabled = false,
        tokens = nil,       -- the credit tokens of a destroyed Finch
    }
end

local _active, _st = ARC.accessors("survivor")

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

local function _spot() return M.SPOT[1] * U, M.SPOT[2] * U end

local function _station(cs)
    local s = RT.find(cs)
    return RT.valid(s) and s or nil
end

local function _distTo(p, cs)
    local s = _station(cs)
    if not (p and s) then return math.huge end
    return RT.dist(p, s)
end

local function _finchAboard(p) local f = RT.SHUTTLE.of(p, 1); return f ~= nil and RT.SHUTTLE.isAboard(f) end
local function _hasFinch(p) return RT.SHUTTLE.of(p, 1) ~= nil end   -- built: in its clamp or flying
local function _suspend() for _, z in ipairs(M.ZONES) do PROX.suspendZone(z) end end
local function _resume() for _, z in ipairs(M.ZONES) do PROX.resumeZone(z) end end

local function _finish(outcome)
    RT.flag("survivor_arc_done", outcome)
    MISSIONS.phase("survivor", "done")
end

-- ── The derelict ────────────────────────────────────────────────────────────

local _DERELICT_DESC = "A freighter, dead in space and tumbling slowly. Hull breached in three places; no power but a "
    .. "trickle to life support. ONE LIFE SIGN, faint, in a sealed compartment aft."
local _DERELICT_FULL = _DERELICT_DESC .. "\n\nA closer look: the hull breaches blew OUTWARD, from charges set inside along "
    .. "the keel. The cargo bay is stripped. The crew's quarters are empty: no bodies, no lifeboat missing. Somebody "
    .. "scuttled her, and somebody stayed behind."

local function _spawnDerelict(st)
    if RT.valid(st.derelict) then return st.derelict end
    local x, y = _spot()
    local d = CpuShip():setTemplate("Goods Freighter 3"):setFaction("Derelict"):setPosition(x, y)
    ARC.register(d, _DERELICT_CS)
    d:setCanBeDestroyed(false)
    d:orderIdle()
    d:setImpulseMaxSpeed(0, 0)
    pcall(function() d:setWarpDrive(false) end)
    d:setDescriptions(_DERELICT_DESC, _DERELICT_FULL)
    d:setScanningParameters(1, 2)
    pcall(function() d.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    st.derelict = d
    return d
end

-- The one hail: the derelict's automated life support (a playtest: one hail, the automated one).
local function _distress(st)
    local d = st.derelict
    if not RT.valid(d) then return end
    local sector = tostring(getSectorName(_spot()))
    local text = "AUTOMATED LIFE SUPPORT, FREIGHTER " .. _DERELICT_CS:upper() .. ". LAST RECORDED POSITION: SECTOR "
        .. sector:upper() .. ". HULL BREACH. MAIN POWER OFFLINE. "
        .. "ONE OCCUPANT, COMPARTMENT AFT-3. OXYGEN AT ELEVEN PERCENT. EXTERNAL DOCKING COLLAR OPERABLE. "
        .. "REQUESTING ASSISTANCE. REQUESTING ASSISTANCE."
    if not ARC.hail(d, text, "Life support") then ARC.log("[" .. _DERELICT_CS .. "] " .. text, "#C0C0C0") end
    ARC.popup("relay", "A distress call: the freighter " .. _DERELICT_CS .. ", adrift near " .. sector
        .. ", between Hob's Landing and Lastchance.")
end

-- ── The fare ────────────────────────────────────────────────────────────────

local function _makeFare()
    return JOBS.build("passenger", {
        id = "survivor_fare", origin = _HOB, dest = _TAMSIN, tier = 0, story = true,
        cargo = _JAREK, who = "the lone survivor of the " .. _DERELICT_CS, reward = M.FARE,
        brief = "Jarek Sloane, the only survivor of the " .. _DERELICT_CS .. ". He wants to get home to Tamsin Hollow, "
            .. "and he says he can pay: " .. _cr(M.FARE) .. " cr when you land.",
        complete_msg = '"Home. You have no idea what this means to me."',
        ask = "A survivor's passage.",
    })
end

local function _aboard(st)
    ARC.meet("survivor", "sloane_profile", _JAREK)
    ARC.log("[" .. _JAREK .. "] \"I thought that was it. I thought I'd die in there.\" He's thin, shaking, grinning "
        .. "like a man who can't believe his luck. \"Raiders. They took everything and left us to the vacuum. I'm all "
        .. "that's left.\"", "#E0D0A0")
    ARC.log("[" .. _JAREK .. "] \"Tamsin Hollow. My sister's there. Get me home and I'll pay " .. _cr(M.FARE) .. " "
        .. "credits, I swear it. Every one I have.\"", "#E0D0A0")
    RT.flag("survivor_aboard", true)
    MISSIONS.phase("survivor", "passage")
end

-- ── The strike ──────────────────────────────────────────────────────────────

local _FINCH_DESC = "Your launch, the Finch, transponder off. Jarek Sloane is flying it. Don't destroy it: knock out its "
    .. "impulse drive (Relay hacks it to 90%, or Weapons bring it under 10% health), then dock with it to take it back."

local function _spawnFinch(st, p)
    if RT.valid(st.finch) then return st.finch end
    local x, y = p:getPosition()
    local h = math.rad(p:getRotation() + 180)
    local f = CpuShip():setTemplate(RT.SHUTTLE.TEMPLATE):setFaction(M.HOSTILE_FACTION)
    f:setPosition(x + math.cos(h) * 800, y + math.sin(h) * 800)
    ARC.register(f, RT.SHUTTLE.NAME)
    RT.SHUTTLE.setType(f, RT.SHUTTLE.TYPE)
    pcall(function() f.components.mesh_render = nil end)
    pcall(function() f.components.mesh_render = RT.SHUTTLE.model(f) end)   -- the small tug, as the Finch is drawn
    RT.SHUTTLE.exhaust(f)
    -- Built from a player template, it carries a player's comms transmitter: answering its hail would open a
    -- player-to-player chat (an empty window, "Opened comms to Finch") instead of showing the hail. (Playtest.)
    pcall(function() f.components.comms_transmitter = nil end)
    pcall(function()
        local rt = f.components.radar_trace
        rt.radius = (rt.radius or 0) * RT.SHUTTLE.ICON_SCALE
        rt.min_size = (rt.min_size or 16) * RT.SHUTTLE.ICON_SCALE
        rt.max_size = (rt.max_size or 256) * RT.SHUTTLE.ICON_SCALE
    end)
    for i = 0, 15 do pcall(function() f:setBeamWeapon(i, 0, 0, 0, 0, 0) end) end
    local b = RT.SHUTTLE.BEAM
    f:setBeamWeapon(0, b.arc, b.dir, b.range, b.cycle, b.damage)
    -- Warp 1, as the real Finch has (the user, 2026-12-23: at impulse alone it was easily caught). The AI warps by
    -- itself when its destination is more than 2U ahead (ai.cpp). The Magpie catches it at warp 2 or more, once
    -- Engineering has the warp drive back, and drops out to fire (beams don't fire at warp).
    pcall(function() f.components.warp_drive = {max_level = 1, speed_per_level = M.JAREK_WARP} end)
    f:setImpulseMaxSpeed(M.JAREK_SPEED)
    f:setDescriptions(_FINCH_DESC, _FINCH_DESC)
    f:setScanningParameters(1, 1)
    local hal = _station(_HALCYON)
    if hal then local hx, hy = hal:getPosition(); f:orderFlyTowardsBlind(hx, hy) end
    RT.onKill(f, function()
        local s = _st()
        if s and s.finch == f and _active("chase") then M.finchDestroyed(s, f) end
    end)
    st.finch = f
    return f
end

-- The strike. Played, the Finch must be in its clamp (he takes it); forced (a GM jump or "Strike now"), the look-alike
-- flies off whether the real one is aboard or not (taken if it is).
function M.strike(st, force)
    local p = ARC.player()
    if not p then return false end
    local took = RT.SHUTTLE.take(p, 1)
    if not took and not force then return false end
    -- Every system knocked out: the repair drones bring them back at the usual pace.
    for _, sys in ipairs({"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive",
                          "frontshield", "rearshield"}) do
        if p:hasSystem(sys) then p:setSystemHealth(sys, M.HEALTH_AFTER[sys] or M.HEALTH_LEFT) end
    end
    RT.sound("power_failure", {now = true})   -- the crunch and the whole ship winding down (2026-12-23)
    st.stolen = RT.credits(p)
    RT.flag("survivor_stolen", st.stolen)
    if st.stolen > 0 then RT.addCredits(-st.stolen, "Jarek Sloane: the credit tokens") end
    st.took_finch = took and true or false
    if st.fare then JOBS.cancel(st.fare) end
    local f = _spawnFinch(st, p)
    -- (The crash itself every console sees and hears. What only Engineering's board shows goes there.)
    ARC.popup("engineering", "Engineering's board shows something in the core, a virus, in every system. And the "
        .. "Finch is launching. Nobody's aboard it. Nobody's supposed to be.")
    RT.after(2, function()
        local s = _st()
        if not (s and RT.valid(s.finch)) then return end
        M.finchHail(s, '"Thanks for the lift, Magpie. And the boat. And the credit tokens: ' .. _cr(s.stolen)
            .. ', I counted. Don\'t take it hard. I left you your lives."\n\n"Go on, shoot. It\'s your boat."')
    end, "survivor_hail")
    return true
end

-- Jarek hails from the Finch. Comms busy (another hail waiting, a channel open): he tries again every second, and
-- after HAIL_TRIES the line goes to the ship's log, so the crew always gets it.
function M.finchHail(st, text, tries)
    tries = tries or 0
    if not RT.valid(st.finch) then return end
    -- Named in the hail itself (the user, 2026-12-23: it comes from "Finch", so make it plain who is talking).
    if ARC.hail(st.finch, _JAREK .. ": " .. text, _JAREK) then return end
    if tries + 1 >= M.HAIL_TRIES then ARC.log("[" .. _JAREK .. "] " .. text, "#E0D0A0"); return end
    RT.after(1, function()
        local s = _st()
        if s then M.finchHail(s, text, tries + 1) end
    end, "survivor_hail")
end

function M.finchDestroyed(st, f)
    local x, y = f:getPosition()
    local share = math.floor(st.stolen * M.TOKENS_SHARE)
    if share > 0 then
        st.tokens = PICKUP.spawn{x = x, y = y, callsign = "Credit tokens",
            desc = {"Small objects, scattered.", "Credit tokens from the Finch's wreck: some of what Jarek Sloane took."},
            credits = share, reason = "credit tokens from the Finch's wreck",
            log = "Credit tokens recovered from the Finch's wreck: " .. _cr(share) .. " cr. The rest burned with it.",
            color = "#80FF80"}
    end
    ARC.popup("science", "Science sensors show some of the credit tokens tumbling in the Finch's wreck.")
    st.finch = nil
    _finish("destroyed")
end

-- The Finch's faction by its distance from the Magpie: an enemy within HOSTILE_U (so her beams fire on it), a neutral
-- runaway beyond (so the Drift's other Independent ships leave it alone). Set only when it changes.
function M.finchFaction(st)
    local f, p = st.finch, ARC.player()
    if st.disabled or not RT.valid(f) then return end
    local want = (p and RT.dist(f, p) <= M.HOSTILE_U * U) and M.HOSTILE_FACTION or M.NEUTRAL_FACTION
    if f:getFaction() ~= want then f:setFaction(want) end
end

local function _disable(st)
    local f = st.finch
    if st.disabled or not RT.valid(f) then return end
    st.disabled = true
    f:setImpulseMaxSpeed(0, 0)
    pcall(function() f.components.warp_drive = nil end)   -- (dead in space: no warp either)
    f:orderIdle()
    f:setFaction("Independent")   -- the crew's own boat: dockable, and nobody shoots at it now
    f:setCanBeDestroyed(false)
    pcall(function() f.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    RT.setObjective("Dock with the Finch", true, "survivor")
    ARC.popup({"science", "helm"}, "Science sensors show the Finch dead in space, impulse down. It can be docked with.")
    RT.cancelTimer("survivor_hail")   -- (the strike's line, if still waiting, is moot now)
    M.finchHail(st, '"All right, all right. You win. No need to make it ugly."')
end

local function _recover(st)
    local p = ARC.player()
    local f = st.finch
    local frac = (RT.valid(f) and f:getHullMax() > 0) and (f:getHull() / f:getHullMax()) or 1
    if st.stolen > 0 then RT.addCredits(st.stolen, "the credit tokens, back from Jarek Sloane") end
    RT.clearFlag("survivor_stolen")
    RT.SHUTTLE.recover(p, 1, frac)
    ARC.kill(f); st.finch = nil
    RT.flag("survivor_caught", true)
    ARC.log("The Finch is ours again, and so are the credit tokens: " .. _cr(st.stolen) .. " cr. Jarek Sloane is "
        .. "in the brig.", "#80FF80")
    ARC.popup("relay", "Jarek Sloane's face matches a warrant out of Hob's Landing: fraud, theft, a scuttled "
        .. "freighter. " .. _cr(M.BOUNTY) .. " cr, alive.")
    MISSIONS.phase("survivor", "bounty")
end

-- ── Hob's Landing: the bounty ───────────────────────────────────────────────

local function _handOver(src, tgt)
    ARC.once("survivor_rewarded", function() RT.addCredits(M.BOUNTY, "the bounty on Jarek Sloane") end)
    setCommsMessage('Two of the Landing\'s marshals take Jarek Sloane off your hands. He winks at you on his way out.\n\n'
        .. '"' .. _cr(M.BOUNTY) .. ' credits, as posted. That one\'s cost a lot of people a lot of money. He won\'t get '
        .. 'out of our lockup."')
    _finish("caught")
end

local function _hobHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    if _active("bounty") then addCommsReply("[SPECIAL] Hand over Jarek Sloane", _handOver) end
end

-- The Magpie lost: the story is over (Jarek with it, or long gone).
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary then return end
    if _active("derelict") or _active("passage") or _active("chase") or _active("bounty") then _finish("lost") end
end)

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    RT.cancelTimer("survivor_hail")
    ARC.kill(st.derelict); st.derelict = nil
    ARC.kill(st.finch); st.finch = nil
    ARC.kill(st.tokens); st.tokens = nil
    if st.fare then JOBS.cancel(st.fare); st.fare = nil end
    RUMORS.removeCategory("SURVIVOR_DONE")
    RT.clearObjective("survivor")
    _resume()
end

-- A session (or a GM jump) that ends mid-chase gives back what he took: the story starts over.
local function _undoTheft()
    local raw = RT.flag("survivor_stolen")
    local stolen = tonumber(raw)   -- (a number; anything else written there is no theft to undo)
    local p = ARC.player()
    if raw == nil or not p then return end
    if stolen and stolen > 0 then RT.addCredits(stolen, "The Lone Survivor: the theft undone") end
    RT.clearFlag("survivor_stolen")
    RT.SHUTTLE.recover(p, 1)
end

function M.resolve(st)
    RT.clearObjective("survivor")
    _resume()
    if st.fare then JOBS.cancel(st.fare); st.fare = nil end
    RT.clearFlag("survivor_stolen")   -- over: whatever he took is back, burned or gone for good (never refunded later)
    ARC.kill(st.derelict); st.derelict = nil
    AFTERMATH.sync()
end

function M.on_cancel(st) _clearWorld(st) end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_HOB, _hobHook)
        if not RT.flag("survivor_arc_done") then _undoTheft() end
        ARC.route("survivor", {
            {"survivor_arc_done", "done"},
            {"survivor_caught", "bounty"},   -- Jarek still in the brig: hand him over
        }, "hook")
    end,
}

-- What the hook still waits for (an empty list: ready), for M.ready and the GM's state line. The Finch must exist
-- (aboard or flying: a playtest, 2026-12-23, had it out with its own crew and the derelict never came, with nothing
-- on the GM screen to say why); only the theft needs it in its clamp.
function M.hookWaits(p)
    if not p then return {"no ship"} end
    local w = {}
    local x, y = p:getPosition()
    local sx, sy = _spot()
    local d = ARC.dist(x, y, sx, sy) / U
    if d > M.HOOK_U then w[#w + 1] = string.format("%.0fU from the spot (within %d)", d, M.HOOK_U) end
    local cr = RT.credits(p)
    if cr <= M.MIN_CREDITS then w[#w + 1] = string.format("%s cr (over %s)", _cr(cr), _cr(M.MIN_CREDITS)) end
    if not _hasFinch(p) then w[#w + 1] = "no Finch (lost: buy a new one)" end
    return w
end

function M.ready(p) return p ~= nil and #M.hookWaits(p) == 0 end

-- Every fact the hook and the strike depend on, for the server log (~/.emptyepsilon/EmptyEpsilon.log). A playtest
-- (2026-12-23) had both wait with the Finch docked, and nothing in the log said why; the tests never reproduced it.
M.TRACE_SECS = 60
function M.diag(p)
    if not p then return "no arc ship (ARC.player() is nil)" end
    local x, y = p:getPosition()
    local sx, sy = _spot()
    local f = RT.SHUTTLE.of(p, 1)
    local dp = f and f.components.docking_port
    local fstate = "no Finch in slot 1 (lost=" .. tostring(RT.SHUTTLE.isLost(p, 1)) .. ", slots="
        .. tostring(RT.SHUTTLE.slots(p)) .. ")"
    if f then
        fstate = string.format("Finch aboard=%s dock_state=%s docked_to_ship=%s", tostring(RT.SHUTTLE.isAboard(f)),
            tostring(dp and dp.state), tostring(dp ~= nil and dp.target == p))
    end
    return string.format("ship=%s credits=%s spot=%.1fU tamsin=%.1fU %s", tostring(p:getCallSign()),
        tostring(RT.credits(p)), ARC.dist(x, y, sx, sy) / U, _distTo(p, _TAMSIN) / U, fstate)
end

local function _trace(st, now, why)
    if now - (st.traced_at or -math.huge) < M.TRACE_SECS then return end
    st.traced_at = now
    log("[SURVIVOR] waiting (" .. why .. "): " .. M.diag(ARC.player()))
end

M.phases.hook = {
    update = function(st, delta, now)
        local p = ARC.player()
        if M.ready(p) then
            log("[SURVIVOR] hook met, the derelict appears: " .. M.diag(p))
            MISSIONS.phase("survivor", "derelict")
        else
            _trace(st, now or 0, "hook: " .. table.concat(M.hookWaits(p), ", "))
        end
    end,
}

M.phases.derelict = {
    enter = function(st)
        _spawnDerelict(st)
        _distress(st)
        RT.setObjective("Board the derelict", true, "survivor")
    end,
    update = function(st, delta, now)
        local d = st.derelict
        if not RT.valid(d) then return end
        d:setRotation((d:getRotation() + M.SPIN * delta) % 360)   -- tumbling: it stands out
        local p = ARC.player()
        if p then
            local ok, full = pcall(function() return d:isFullyScannedBy(p) end)
            if ok and full then st.clue = true end
        end
        if p and p:isDocked(d) then
            if not st.dock_t then
                st.dock_t = now
                ARC.log("[" .. _DERELICT_CS .. "] Docking collar sealed. Cutting through to compartment aft-3...", "#C0C0C0")
            elseif now - st.dock_t >= M.BOARD_SECS then
                _aboard(st)
            end
        else
            st.dock_t = nil
        end
    end,
}

M.phases.passage = {
    enter = function(st)
        if not st.fare then st.fare = _makeFare() end
        JOBS.accept(st.fare, false, ARC.player())
        RT.setObjective("Jarek to Tamsin", true, "survivor")
        if st.clue then
            ARC.popup("science", "Science's scans of that derelict show the breaches blew outward: charges, set "
                .. "inside. And no bodies aboard.")
        end
    end,
    update = function(st, delta, now)
        local p = ARC.player()
        if not (p and _distTo(p, _TAMSIN) <= M.STRIKE_U * U) then
            _trace(st, now or 0, "passage: not within " .. M.STRIKE_U .. "U of Tamsin")
            return
        end
        if _finchAboard(p) then
            local before = M.diag(p)
            if M.strike(st) then
                log("[SURVIVOR] the strike: " .. before)
                MISSIONS.phase("survivor", "chase")
            else
                st.traced_at = nil   -- (a failed strike is logged at once)
                _trace(st, now or 0, "passage: the strike failed, the Finch could not be taken")
            end
            return
        end
        _trace(st, now or 0, "passage: within range, the Finch not docked")
        if _hasFinch(p) and not st.nudged then
            -- The Finch out flying (a playtest: the strike never came, and nobody knew why): he asks for it, once.
            st.nudged = true
            ARC.log('[' .. _JAREK .. '] "Nearly home. Better bring your little boat in before we make port, Captain. '
                .. 'Tamsin traffic control fines loose craft, and I\'d hate for you to pay on my account."', "#E0D0A0")
        end
    end,
}

M.phases.chase = {
    enter = function(st)
        if not RT.valid(st.finch) then M.strike(st, true) end   -- (a GM jump straight here)
        _suspend()
        RT.setObjective("Disable the Finch", true, "survivor")
        -- What it takes to get the boat back: the crew's to work out from here (the objective says "Disable").
        ARC.popup({"science", "relay", "weapons"}, "Science sensors show our Finch out there. With its impulse "
            .. "hacked or under 10%, it's dead in space and can be docked with; destroyed, it's gone.")
    end,
    update = function(st)
        local f = st.finch
        if not RT.valid(f) then return end   -- (destroyed: M.finchDestroyed has ended it)
        if not st.disabled and ARC.systemDown(f, "impulse", M.HACKED_AT, M.HEALTH_AT) then _disable(st) end
        M.finchFaction(st)
        local p = ARC.player()
        if st.disabled and p and p:isDocked(f) then _recover(st); return end
        if not st.disabled then
            local hal = _station(_HALCYON)
            if hal and RT.dist(f, hal) <= M.ESCAPE_U * U then
                ARC.popup("relay", "Halcyon Rest's traffic: the Finch docked there and came out under another name. "
                    .. "Jarek Sloane sold her, and he's gone with every credit he took.")
                ARC.kill(f); st.finch = nil
                RT.clearFlag("survivor_stolen")
                _finish("escaped")
            end
        end
    end,
}

M.phases.bounty = {
    enter = function(st)
        _resume()
        RT.setObjective("Jarek to Hob's", true, "survivor")
    end,
}

-- ── Trigger ─────────────────────────────────────────────────────────────────

M.triggers = {
    not_flagged    = {"survivor_arc_done"},
    custom         = function() return RT.SHUTTLE.slots(ARC.player()) > 0 end,
    custom_label   = "The ship has a shuttle bay (then, in the hook: a Finch, over 500 cr and within 30U of the "
        .. "derelict's spot; the state line says what it still waits for)",
}

M.phase_order = {"init", "hook", "derelict", "passage", "chase", "bounty"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"survivor_"}

M.flags = {
    survivor_aboard   = "Jarek Sloane came aboard from the derelict (his fare to Tamsin Hollow)",
    survivor_stolen   = "credits Jarek took (number), until they come back or are gone for good; a session ending mid-chase gives them back",
    survivor_caught   = "the Finch and the credits recovered, Jarek in the brig (hand him over at Hob's Landing)",
    survivor_rewarded = "the bounty paid (once)",
    survivor_arc_done = 'outcome: "caught" (handed over for the bounty) | "escaped" (he sold the Finch and kept the credits) | '
        .. '"destroyed" (the Finch and Jarek destroyed; a third of the credits recovered) | "lost" (the Magpie lost)',
    ["survivor_met_*"] = "Science DB profile met, set by ARC.meet (Jarek Sloane)",
}

M.gm_detail = function(st, ph)
    local p = ARC.player()
    if ph == "hook" and p then
        local w = M.hookWaits(p)
        return #w > 0 and ("Waiting: " .. table.concat(w, ", ")) or "Ready"
    elseif ph == "derelict" then
        return st.dock_t and string.format("Boarding %ds", math.floor(getScenarioTime() - st.dock_t)) or "Adrift"
    elseif ph == "passage" and p then
        local d = _distTo(p, _TAMSIN) / U
        if d > M.STRIKE_U then return string.format("%.0fU from Tamsin (strikes within %d)", d, M.STRIKE_U) end
        if not _hasFinch(p) then return "Within range, but no Finch to steal (GM: Strike now)" end
        return _finchAboard(p) and "Striking" or "Within range: waiting for the Finch to dock"
    elseif ph == "chase" and RT.valid(st.finch) then
        local f = st.finch
        local w = f.components.warp_drive
        local how = st.disabled and ", disabled"
            or (((w and (w.current or 0) > 0.05) and ", at warp" or "") .. (f:getFaction() == M.HOSTILE_FACTION and ", hostile" or ""))
        return string.format("Finch %.0fU from Halcyon%s", RT.dist(f, _station(_HALCYON) or f) / U, how)
    end
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    _undoTheft()
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("survivor", function(name) return false end)
end

M.completed = {
    derelict = function(st) RT.flag("survivor_aboard", true) end,
}

local _jump = ARC.jumper("survivor")

M.gm_states = {
    {key = "hook",     label = "→ Hook",     fn = _jump("hook")},
    {key = "derelict", label = "→ Derelict", fn = _jump("derelict")},
    {key = "passage",  label = "→ Passage",  fn = _jump("passage")},
    {key = "chase",    label = "→ Chase",    fn = _jump("chase")},
    {key = "bounty",   label = "→ Bounty",   fn = _jump("bounty", function() RT.flag("survivor_caught", true) end)},
    {key = "done_caught",    label = "→ Done: Caught",    fn = _jump("done", function() RT.flag("survivor_arc_done", "caught") end)},
    {key = "done_escaped",   label = "→ Done: Escaped",   fn = _jump("done", function() RT.flag("survivor_arc_done", "escaped") end)},
    {key = "done_destroyed", label = "→ Done: Destroyed", fn = _jump("done", function() RT.flag("survivor_arc_done", "destroyed") end)},
    {key = "done_lost",      label = "→ Done: Lost",      fn = _jump("done", function() RT.flag("survivor_arc_done", "lost") end)},
}

-- The GM's speed buttons: the Finch's impulse and warp now.
function M.applySpeed(st)
    local f = st.finch
    if not RT.valid(f) or st.disabled then return end
    f:setImpulseMaxSpeed(M.JAREK_SPEED)
    pcall(function() f.components.warp_drive.speed_per_level = M.JAREK_WARP end)
    addGMMessage(string.format("Jarek: impulse %d, warp %d (%.0fU a minute).", M.JAREK_SPEED, M.JAREK_WARP,
        M.JAREK_WARP * 60 / U))
end

local function _strikeNow(st)
    if M.strike(st, true) then MISSIONS.phase("survivor", "chase") end
end

M.gm_actions = {
    ARC.travel("Derelict", {"hook", "derelict"}, function() local x, y = _spot(); return {x = x, y = y} end),
    ARC.travel("Tamsin", {"passage"}, _TAMSIN),
    ARC.travel("Finch", {"chase"}, function(st) return st.finch end),
    ARC.travel("Hob's", {"bounty"}, _HOB),
    {label = "Board now", phases = {"derelict"}, fn = function(st) _aboard(st) end},
    {label = "Strike now", phases = {"passage"}, fn = _strikeNow},
    {label = "Disable Finch", phases = {"chase"}, fn = function(st) _disable(st) end},
    {label = "Jarek faster", phases = {"chase"}, fn = function(st)
        M.JAREK_SPEED = M.JAREK_SPEED + M.SPEED_STEP
        M.JAREK_WARP = M.JAREK_WARP + M.WARP_STEP
        M.applySpeed(st)
    end},
    {label = "Jarek slower", phases = {"chase"}, fn = function(st)
        M.JAREK_SPEED = math.max(40, M.JAREK_SPEED - M.SPEED_STEP)
        M.JAREK_WARP = math.max(200, M.JAREK_WARP - M.WARP_STEP)
        M.applySpeed(st)
    end},
}

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("survivor_job", {want = function() return RT.flag("survivor_aboard") end,
    title = "The survivor's passage",
    text = "THE JOB\nCarry Jarek Sloane, the only survivor of the freighter " .. _DERELICT_CS .. ", home to Tamsin Hollow. "
        .. "He says raiders took everything and left the crew to the vacuum. He promises " .. _cr(M.FARE) .. " cr on arrival.",
    kv = {["Passenger"] = _JAREK, ["To"] = _TAMSIN, ["Fare"] = _cr(M.FARE) .. " cr"}})

if ACH and ACH.define then
    ACH.define{id = "conned_back", name = "Con the Con Man", category = "story", hidden = true,
        desc = "Get the Finch and every credit back from Jarek Sloane, and hand him in.",
        check = function(s) return RT.flag("survivor_arc_done") == "caught" end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_survivor_caught",
     when = function() return RT.flag("survivor_arc_done") == "caught" end,
     text = "Jarek Sloane walked out of Hob's Landing's lockup last night. The marshals say the door was locked. The "
         .. "marshals also say they were paid in tokens that turned out to be fakes."},
    {id = "aftermath_survivor_escaped",
     when = function() return RT.flag("survivor_arc_done") == "escaped" end,
     text = "A charming fellow was buying rounds in Blackwater all last week, paying in good credit tokens. Flies a "
         .. "little tug, new paint, new name."},
}

MISSIONS.register(M)
