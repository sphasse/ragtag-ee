-- ee/ragtag/missions/maw.lua
-- The Maw: the finale. The Hob Works have built Lullaby, the Phase II reversal transmitter. The crew
-- picks it up at Hob's Landing, tows it into the Maw past Hollow that hunt by electromagnetic energy,
-- releases it at the Maw's heart and starts the broadcast. Everything in range falls asleep; the crew
-- samples three sleepers with deep scans, docks again and wakes them: the Hollow wake up as the Pale Sun
-- colonists they were. Problem solving, not a fight: every Hollow killed on the way counts against the
-- ending. Designed in the Maw Lab (scenario 66). GM guide: docs/GM_MAW_MISSION.md
--
-- Structure: init -> hook -> haul -> broadcast -> sample -> wake -> done ("liberation" | "mercy")
--   hook       the Hob Works hail the crew back to Hob's Landing (and a hook rumor). Docked, Marchetti's
--              [SPECIAL] reply: the how-to, the decoy probes fitted, Lullaby on the pad. After a loss,
--              the same reply rebuilds it for REBUILD_COST cr.
--   haul       tow Lullaby (TOW) to within CURE.cfg.release_u of the heart (CURE.markHeart: a named
--              radar marker). The arc owns the Maw: its own field of Hollow (HUNT listeners, registries
--              HOLLOW.FIELD; the Kittiwake, PSC-0417, among them), the Maw's patrols suspended. The crew
--              can release it anywhere, retreat, restock and come back for it (its position is saved).
--              Lost (destroyed, or with the Magpie on the tow beam): back to the hook, a rebuild.
--   broadcast  docked and started: a countdown, then CURE spreads (BROADCAST_U over BROADCAST_SECS):
--              every Hollow it reaches goes to sleep (the Pale Sun faction). Lost: the sleepers wake up
--              Hollow again, back to the hook.
--   sample     full strength: deep scans of CURE.cfg.samples sleepers (scanned since they fell asleep).
--              Lullaby can no longer be hurt (nothing is awake to hurt it).
--   wake       docked: "Wake them". CURE clears from the inside out; each sleeper wakes, scanned, and
--              takes its own name (HOLLOW.wakeName).
--   done       "liberation" (KILL_LIMIT or fewer Hollow killed) or "mercy". From then on the Maw is
--              awake: its patrols stay off, its garrisons are the Pale Sun, the Maw station Independent.
--              If the crew found the Kittiwake for Sauvola (list_arc_done), the next docking at
--              Lastchance brings her thanks (or her grief, if the Kittiwake was destroyed).

require("ragtag/missions/maw/cure.lua")   -- CURE: the broadcast, the heart, the wake
require("ragtag/missions/maw/hunt.lua")   -- HUNT: Hollow that hunt by electromagnetic energy; the decoys

local M = {}
M.id             = "maw"
M.name           = "The Maw"
M.summary        = "The crew tows Lullaby into the Maw's release zone past Hollow that hunt by EM, docks and starts the "
    .. "broadcast, then deep scans three sleepers and wakes the Hollow as the Pale Sun colonists they were."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.JOBS_AFTER_FUNDED = 3       -- board jobs by the primary ship after the Hob Works was funded
M.HEART          = {x = 156 * U, y = 109 * U}   -- the Maw region's centre (not the Maw station)
-- What the crew sees: the release zone, anywhere inside its dotted ring (CURE.cfg.release_u round the
-- heart). The radar shows the name with no dot at the centre, so the centre does not look like the target.
M.ZONE_NAME      = "Release zone"
M.TOW_OBJECTIVE  = "Tow into the release zone"
M.MAW_R          = 39 * U     -- the Maw region's radius
M.BROADCAST_U    = 45         -- reaches the whole Maw from anywhere in the release circle (39 + 5, rounded)
M.BROADCAST_SECS = 240
-- The arc's Hollow, besides the Kittiwake (registries HOLLOW.FIELD, by slot): the first FIELD - FIELD_OUTER
-- spread from the heart out, denser near it; the last FIELD_OUTER in the Maw's outer third (from
-- OUTER_FROM_U to its edge), where the tow comes in. Before the outer ring (playtest, 2026-12-03) the
-- outer third held about 8 of 36, too thin; with it, about 21: two and a half times as many.
M.FIELD          = 49
M.FIELD_OUTER    = 13
M.FIELD_MIN_U    = 3          -- from the heart
M.OUTER_FROM_U   = 26         -- the outer third of the Maw's 39U
M.CLEAR_OF_LASTCHANCE = 22 * U   -- no field ship (or its patrol) within reach of Lastchance's guns
M.KITTIWAKE_AT   = {x = 170 * U, y = 136 * U}   -- the far side, as in drift.lua
M.PROBES         = 8          -- decoy probes Marchetti fits
M.UNFOLD_SECS    = 20         -- the countdown once the crew starts it
M.REBUILD_COST   = 5000
M.KILL_LIMIT     = 6          -- Hollow killed for "liberation"; more is "mercy"
M.PAY            = 1000
M.REP            = 500        -- Independent
M.SHOW_U         = 10         -- the EM readout and ring show within the Maw and this far outside it

local _HOB = "Hob's Landing"
local _LASTCHANCE = "Lastchance Outpost"
local _TYPES = {"Phobos T3", "Stalker R7", "Nirvana R5", "Atlantis X23", "Fiend G4"}

function M.init_state()
    return {
        lullaby    = nil,    -- the beacon (a station)
        field      = {},     -- the arc's Hollow ships
        posts      = {},     -- ship -> {x, y, route}: where each one listens from
        towing     = false,
        unfold_at  = nil,    -- the broadcast starts then (scenario time)
        drawn      = 0,      -- Hollow that came for Lullaby when she unfolded (HUNT.lure)
        hailed    = false,  -- the Works' hail got through (hook)
        next_hail  = 0,
        next_save  = 0,
        told_full  = false,
        told_samples = false,
        samples_seen = 0,    -- samples already logged (the objective's count)
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local function _active(phase)
    return MISSIONS.statusOf("maw") == "active" and (phase == nil or MISSIONS.phaseOf("maw") == phase)
end
local function _st() return MISSIONS.stateOf("maw") end
local function _phase() return MISSIONS.phaseOf("maw") end

local _WORDS = {"one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"}
local function _word(n) return _WORDS[n] or tostring(n) end
local _sampleObjective, _tickSamples   -- the samples' objective and log lines (defined with the phases)

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

local function _split(s)
    local out = {}
    for r in tostring(s or ""):gmatch("[^,]+") do out[#out + 1] = r end
    return out
end

-- Hollow the crew's run has killed (saved: they stay dead across sessions).
function M.dead() return _split(RT.flag("maw_dead")) end
function M.killed() return #M.dead() end
local function _isDead(reg) for _, r in ipairs(M.dead()) do if r == reg then return true end end return false end

local function _inMaw(e, extra)
    return ARC.near(e, M.HEART.x, M.HEART.y, M.MAW_R + (extra or 0))
end

-- ── The field: the arc's Hollow ─────────────────────────────────────────────

-- A patrol for one ship (as in the Maw Lab): every other ship a loop round its post, the rest a lane.
local function _route(i, x, y)
    local a0 = math.random() * 2 * math.pi
    if i % 2 == 1 then
        local r = (1.5 + math.random() * 1.5) * U
        local pts = {}
        for k = 0, 3 do
            local a = a0 + k * math.pi / 2
            pts[#pts + 1] = {x + math.cos(a) * r, y + math.sin(a) * r}
        end
        return pts
    end
    local half = (4 + math.random() * 2) * U
    return {{x + math.cos(a0) * half, y + math.sin(a0) * half}, {x - math.cos(a0) * half, y - math.sin(a0) * half}}
end

-- Every Hollow ship in the Maw that the arc did not spawn (the verse's garrisons and platforms, the
-- patrols) goes: the arc owns the Maw while it runs. Scripted removal: no penalty, no kill count.
local function _clearVerseHollow(st)
    local mine = {}
    for _, s in ipairs(st.field or {}) do mine[s] = true end
    for _, o in ipairs(getObjectsInRadius(M.HEART.x, M.HEART.y, M.MAW_R + 5 * U)) do
        if not mine[o] and isObjectType(o, "CpuShip") and o:getFaction() == "Hollow" then o:destroy() end
    end
end

-- A field ship the crew killed (any player ship's fire) counts against the ending and stays dead. One
-- that something else killed is not the crew's doing: it is back next session.
local function _onFieldKill(ship, instigator)
    local by = "nothing"
    if instigator then
        local ok, cs = pcall(function() return instigator:getCallSign() end)
        by = ok and tostring(cs) or tostring(instigator)
    end
    local x, y = ship:getPosition()
    -- In the log for the GM (a mine or a stray rock shows as "nothing").
    log(string.format("[MAW] field ship %s destroyed by %s at %.0f,%.0f", tostring(HOLLOW.registryOf(ship)), by, x, y))
    if not RT.isPlayer(instigator) then return end
    local reg = HOLLOW.registryOf(ship)
    if not reg or _isDead(reg) then return end
    local dead = M.dead()
    dead[#dead + 1] = reg
    RT.flag("maw_dead", table.concat(dead, ","))
    if reg == HOLLOW.KITTIWAKE then RT.flag("maw_kittiwake_lost", true) end
end

local function _spawnOne(st, reg, x, y, tmpl, route)
    local s = CpuShip():setTemplate(tmpl):setFaction("Hollow"):setPosition(x, y):setRotation(math.random(0, 359))
    HOLLOW.dress(s, reg)
    RT.onKill(s, _onFieldKill)
    st.field[#st.field + 1] = s
    st.posts = st.posts or {}
    st.posts[s] = {x = x, y = y, route = route}
    return s
end

-- The Maw's mines (the verse's ring round the Maw station): every point of a patrol (post to each route
-- point, and round the route) keeps MINE_CLEAR from all of them. Blind patrols that crossed the ring
-- kept blowing themselves up.
M.MINE_CLEAR = 1500
-- And of anything armed that would shoot them (Lastchance's defense platforms, just outside the Maw's edge
-- since 2026-12-02: they used to reach 9U from the heart, and a test run lost field ships to them).
M.GUN_CLEAR = 7000
local function _hazards()
    local out = {}
    for _, o in ipairs(getObjectsInRadius(M.HEART.x, M.HEART.y, M.MAW_R + 15 * U)) do
        local c = o.components
        if c.delayed_explode_on_touch then
            local x, y = o:getPosition()
            out[#out + 1] = {x, y, M.MINE_CLEAR}
        elseif c.beam_weapons and isObjectType(o, "CpuShip") and o:getFaction() ~= "Hollow" then
            local x, y = o:getPosition()
            out[#out + 1] = {x, y, M.GUN_CLEAR}
        end
    end
    return out
end

local function _pathClear(hazards, x1, y1, x2, y2)
    local d = ARC.dist(x1, y1, x2, y2)
    local steps = math.max(1, math.ceil(d / 400))
    for k = 0, steps do
        local px, py = x1 + (x2 - x1) * k / steps, y1 + (y2 - y1) * k / steps
        for _, h in ipairs(hazards) do
            if (px - h[1]) ^ 2 + (py - h[2]) ^ 2 < h[3] ^ 2 then return false end
        end
    end
    return true
end

local function _routeClear(mines, x, y, route)
    for k, pt in ipairs(route) do
        if not _pathClear(mines, x, y, pt[1], pt[2]) then return false end
        local nx = route[k % #route + 1]
        if not _pathClear(mines, pt[1], pt[2], nx[1], nx[2]) then return false end
    end
    return true
end

-- The field listens (HUNT): every awake field ship that is not listening already, from its own post.
local function _listenField(st)
    if not HUNT then return end
    for _, s in ipairs(ARC.alive(st.field)) do
        local post = (st.posts or {})[s]
        if post and s:getFaction() == "Hollow" and not HUNT.listeners[s] then
            HUNT.add(s, post.x, post.y, post.route)
        end
    end
end

-- The field stands down (Lullaby lost): nobody hunts; each ship flies back to its post, blind. They
-- stay in the Maw for the rest of the session and listen again when the crew comes back.
local function _standDownField(st)
    if HUNT then HUNT.reset() end
    for _, s in ipairs(ARC.alive(st.field)) do
        local post = (st.posts or {})[s]
        if post then pcall(function() s:orderFlyTowardsBlind(post.x, post.y) end) end
    end
end

-- The field: ships dense near the heart and thinner out to the Maw's edge, an outer ring where the tow
-- comes in, and the Kittiwake on the far side. Ships the crew has killed (maw_dead) stay dead.
local function _spawnField(st)
    if #ARC.alive(st.field) > 0 then _listenField(st); return end
    st.field, st.posts = {}, {}
    if HUNT then HUNT.reset() end
    local lc = RT.find(_LASTCHANCE)
    local lx, ly = 135 * U, 65 * U
    if RT.valid(lc) then lx, ly = lc:getPosition() end
    -- Clear of the Pale Sun, Bleak and any other planet, star or station (in units, as the verse's
    -- asteroid keep-out zones), and of Lastchance's guns.
    local function clear(x, y)
        if ARC.dist(x, y, lx, ly) <= M.CLEAR_OF_LASTCHANCE then return false end
        for _, set in ipairs({VERSE.PLANETS or {}, VERSE.STARS or {}}) do
            for _, d in ipairs(set) do
                -- + 7U: a patrol lane runs up to 6U either side of its post
                if ARC.dist(x, y, d.x * U, d.y * U) <= (d.r + 7) * U then return false end
            end
        end
        for _, d in ipairs(VERSE.STATIONS or {}) do
            if ARC.dist(x, y, d.x * U, d.y * U) <= 4 * U then return false end
        end
        -- The Maw's asteroid field: not on a rock (an asteroid, explosive or already defused below).
        for _, o in ipairs(getObjectsInRadius(x, y, 1000)) do
            local c = o.components
            if c.spin and c.avoid_object and c.physics then return false end
        end
        return true
    end
    local mines = _hazards()
    local edge_u = M.MAW_R / U - 2
    for i = 1, M.FIELD do
        local reg = HOLLOW.FIELD[i]
        if reg and not _isDead(reg) then
            -- Anywhere in the Maw, dense near the heart, clear of Lastchance's guns, and patrolling
            -- clear of the mines; the outer ring's evenly over its band. Should nothing fit (it never
            -- has), the last try stands.
            local outer = i > M.FIELD - M.FIELD_OUTER
            local x, y, route
            for _ = 1, 80 do
                local a = math.random() * 2 * math.pi
                local d
                if outer then   -- even over the band's area
                    local r0, r1 = M.OUTER_FROM_U, edge_u
                    d = math.sqrt(r0 * r0 + (r1 * r1 - r0 * r0) * math.random()) * U
                else
                    d = (M.FIELD_MIN_U + (edge_u - M.FIELD_MIN_U) * math.random() ^ 1.5) * U
                end
                x, y = M.HEART.x + math.cos(a) * d, M.HEART.y + math.sin(a) * d
                route = _route(i, x, y)
                if clear(x, y) and _routeClear(mines, x, y, route) then break end
            end
            _spawnOne(st, reg, x, y, _TYPES[(i - 1) % #_TYPES + 1], route)
        end
    end
    if not _isDead(HOLLOW.KITTIWAKE) then
        local kx, ky = M.KITTIWAKE_AT.x, M.KITTIWAKE_AT.y
        _spawnOne(st, HOLLOW.KITTIWAKE, kx, ky, "Phobos T3", _route(1, kx, ky))
    end
    _listenField(st)
end

local function _clearField(st)
    ARC.kill(st.field); st.field, st.posts = {}, {}
    if HUNT then HUNT.reset() end
end

-- The sleepers wake up Hollow again (a broadcast cut short): hunting as before.
local function _rewakeHollow(st)
    if CURE then CURE.stop() end
    for _, s in ipairs(ARC.alive(st.field)) do
        if s:getFaction() ~= "Hollow" then
            s:setFaction("Hollow")
            HOLLOW.dress(s, HOLLOW.registryOf(s))
            pcall(function() s:setCommsScript("") end)
        end
    end
end

-- ── Lullaby ─────────────────────────────────────────────────────────────────

local _lullabyComms   -- defined below

local function _savePos(st, now)
    if not RT.valid(st.lullaby) then return end
    if now and now < (st.next_save or 0) then return end
    st.next_save = (now or getScenarioTime()) + 15
    local x, y = st.lullaby:getPosition()
    local s = string.format("%d,%d", math.floor(x), math.floor(y))
    if RT.flag("maw_lullaby_at") ~= s then RT.flag("maw_lullaby_at", s) end
end

local function _lose(why)
    local st = _st()
    if not st or not RT.flag("maw_briefed") then return end
    local ph = _phase()
    if ph ~= "haul" and ph ~= "broadcast" then return end
    if ph == "broadcast" then _rewakeHollow(st) end
    -- The Maw stands down until the crew comes back with a new Lullaby: the field breaks off and goes
    -- back to its posts (the dead stay dead); it is still the Maw's population, so its patrols stay off.
    _standDownField(st)
    if CURE then CURE.unmarkHeart() end
    if HUNT then HUNT.setShown(false); HUNT.decoys = false end
    RT.flag("maw_lost", true)
    RT.clearFlag("maw_started")
    RT.clearFlag("maw_lullaby_at")
    local msg = why == "ship" and "Lullaby went down with the Magpie." or "Lullaby is destroyed."
    ARC.log("[Lullaby] " .. msg .. (ph == "broadcast" and " The broadcast is gone, and the sleepers are waking up Hollow." or "")
        .. " The Hob Works can build another: " .. _cr(M.REBUILD_COST) .. " cr, at Hob's Landing.", "#FF8080")
    MISSIONS.phase("maw", "hook")
end

local function _offerTow(st)
    if not RT.valid(st.lullaby) then return end
    TOW.offer(st.lullaby, {ship = ARC.player(), name = "Lullaby",
        on_attach = function(ship, obj)
            local s = _st()
            if s then s.towing = true end
            if _active("haul") then RT.setObjective(M.TOW_OBJECTIVE, true, "maw") end
        end,
        on_release = function(ship, obj, why)
            local s = _st()
            if s then s.towing = false; _savePos(s) end
            if _active("haul") then
                RT.setObjective(CURE.canRelease(obj) and "Dock with Lullaby" or M.TOW_OBJECTIVE, true, "maw")
            end
        end})
end

-- Lullaby where it was left (maw_lullaby_at) or on the pad at Hob's Landing.
local function _spawnLullaby(st, invulnerable)
    if RT.valid(st.lullaby) then return st.lullaby end
    local x, y
    local at = _split(RT.flag("maw_lullaby_at"))
    if #at == 2 then
        x, y = tonumber(at[1]), tonumber(at[2])
    else
        local h = RT.find(_HOB)
        local hx, hy = 86 * U, 44 * U
        if RT.valid(h) then hx, hy = h:getPosition() end
        x, y = hx + 2500, hy + 1500
    end
    local b = SpaceStation():setTemplate("Small Station"):setFaction("Independent"):setCallSign("Lullaby")
    b:setPosition(x, y)
    b:setCanBeDestroyed(not invulnerable)
    b:setDescriptions("A transmitter station, folded for transport.",
        "Lullaby: the Hob Works' Phase II reversal transmitter. Tow it anywhere inside the release zone in the Maw; dock to bring it up.")
    b:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _lullabyComms(src, tgt) end,
        "Lullaby, Phase II reversal transmitter. Automated. It answers its own crew only."))
    -- A transmitter, not a port: docking powers it up, nothing more. No probes (the decoys are the run's),
    -- no repairs, shields, energy or missiles: the crew retreats to Lastchance for those.
    pcall(function()
        local bay = b.components.docking_bay
        bay.restock_probes, bay.repair, bay.charge_shields, bay.share_energy, bay.restock_missiles = false, false, false, false, false
    end)
    pcall(function() b.components.never_radar_blocked = {} end)             -- Relay finds it from anywhere
    RT.onKill(b, function() _lose("destroyed") end)
    st.lullaby = b
    return b
end

-- ── Showing the hunt only where it matters ──────────────────────────────────

local function _showHunt(st)
    if not HUNT then return end
    local p = ARC.player()
    local ph = _phase()
    local on = p ~= nil and (ph == "haul" or ph == "broadcast") and _inMaw(p, M.SHOW_U * U)
    HUNT.setShown(on)
end

-- ── Lullaby's comms: status and the next step from anywhere; starting and waking docked ──

-- Where Lullaby is against the release zone: how far short of its ring, or inside it.
local function _farText(st)
    local d = (CURE.heartDistance(st.lullaby) or 0) / U - CURE.cfg.release_u
    if d <= 0 then return "Inside the release zone" end
    return string.format("%.1fU short of the release zone", d)
end

_lullabyComms = function(src, tgt)
    local st = _st()
    if not st then return end
    local docked = src:isDocked(tgt)
    local ph = _phase()
    local release_u = CURE.cfg.release_u
    if MISSIONS.statusOf("maw") == "done" then
        setCommsMessage("Lullaby: the broadcast is off. Every ship it reached is awake.")
        return
    end
    if ph == "wake" then
        setCommsMessage(string.format("Lullaby is waking them: %d%%, %d awake. The broadcast is easing off from the beacon outward. Give them room.",
            math.floor(CURE.wakeProgress() * 100), CURE.state.woke or 0))
        return
    end
    if ph == "sample" then
        local n, need = CURE.samples(), CURE.cfg.samples
        if n < need then
            setCommsMessage(string.format("Lullaby: at full strength. %d ships asleep.\n\nNext: it cannot wake them blind. "
                .. "It needs deep scans of %d sleeping ships (they read as the Pale Sun now) to tune the wake to them. %d so far.",
                CURE.state.slept or 0, need, n))
            return
        end
        if not docked then
            setCommsMessage(string.format("Lullaby: at full strength, and %d sleepers sampled.\n\nNext: dock with it to start the wake.", n))
            return
        end
        setCommsMessage(string.format("Lullaby: at full strength, and %d sleepers sampled. The wake can be tuned to them. Ready to bring them back.", n))
        addCommsReply("Wake them", function()
            MISSIONS.phase("maw", "wake")
            setCommsMessage("The broadcast is changing. It will ease off from here outward, and they will wake as it does. Watch the sky.")
        end)
        return
    end
    if ph == "broadcast" then
        if st.unfold_at then
            setCommsMessage(string.format("Lullaby: unfolding. Broadcast in %d seconds. Every Hollow in the Maw is converging "
                .. "on her, and they will hunt anything loud on the way in.\n\nNext: stay close. The broadcast spreads from her "
                .. "on its own, and everything it reaches falls asleep.",
                math.max(0, math.ceil(st.unfold_at - getScenarioTime()))))
        else
            local n, need = CURE.samples(), CURE.cfg.samples
            setCommsMessage(string.format("Lullaby: broadcasting, %d%% strength, %d ships asleep.\n\n", math.floor(CURE.progress() * 100),
                CURE.state.slept or 0) .. (n < need
                and string.format("Next: fully scan %s sleeping Hollow (they read as the Pale Sun now) to prepare for the next "
                    .. "step: tuning the wake to them. %d so far.", _word(need), n)
                or string.format("%d sleepers sampled: enough. Next: once it is at full strength, dock with it to wake them.", n)))
        end
        return
    end
    -- haul
    if TOW.towedBy(tgt) then
        setCommsMessage(string.format("Lullaby is on your tow beam, folded. %s.\n\nNext: release it anywhere inside the release "
            .. "zone (the dotted %dU ring on your radar), then dock with it to bring it up and start the broadcast.", _farText(st), release_u))
        return
    end
    if not CURE.canRelease(tgt) then
        setCommsMessage(string.format("Lullaby, Phase II reversal transmitter, folded. %s.\n\nFrom here the broadcast won't reach all of them. "
            .. "Next: take it in on your tow beam (Engineering, within %dU) and release it anywhere inside the release "
            .. "zone (the dotted %dU ring on your radar), then dock with it to start the broadcast.",
            _farText(st), math.floor(TOW.REACH / U), release_u))
        return
    end
    if not docked then
        setCommsMessage(string.format("Lullaby, Phase II reversal transmitter, folded. %s: close enough.\n\nNext: dock with it to start the broadcast.", _farText(st)))
        return
    end
    setCommsMessage("Lullaby, Phase II reversal transmitter. Power is connected. Ready to unfold and broadcast.")
    addCommsReply("Start the broadcast", function()
        M.startBroadcast()
        setCommsMessage("Lullaby unfolds. The broadcast will start in " .. M.UNFOLD_SECS .. " seconds, and every Hollow in the "
            .. "Maw can hear her now: they are all turning towards her. They won't fire on her, but they will hunt anything "
            .. "loud on the way in. The broadcast spreads from her on its own and everything it reaches falls asleep: stay "
            .. "close, inside it, and you should be able to see the effect as it spreads.")
    end)
end

function M.startBroadcast()
    if not _active("haul") then return end
    RT.flag("maw_started", true)
    MISSIONS.phase("maw", "broadcast")
end

-- ── The Works' hail and Marchetti's briefing ────────────────────────────────

local _HAIL = '"Magpie, this is the Hob Works. Lullaby is built. Anton says she\'s the best thing he\'s ever made '
    .. 'and he wants to show you how to fly her. Come to Hob\'s Landing when you can."'

local _HOOK_RUMOR = "The Hob Works have finished whatever they were building for the Maw. They're asking for the Magpie by name."

local function _hookRumor()
    RUMORS.removeCategory("MAW_HOOK")
    RUMORS.add({text = _HOOK_RUMOR, priority = 5, faction = "Independent", category = "MAW_HOOK"})
end

local function _fitProbes()
    ARC.withPlayer(function(p)
        pcall(function()
            p:setMaxScanProbeCount(M.PROBES)
            p:setScanProbeCount(M.PROBES)
        end)
        if HUNT then HUNT.armShip(p) end
    end)
end

local function _takeIt()
    RT.flag("maw_briefed", true)
    RT.clearFlag("maw_lost")
    _fitProbes()
    MISSIONS.phase("maw", "haul")
end

-- Marchetti on Lullaby (two pages), then he hands over to Quill on the Hollow (two pages).
local function _quill()
    setCommsMessage('Dr. Mara Quill comes down the ramp with a datapad under her arm.\n\n'
        .. '"The Hollow are extremely sensitive to electromagnetic radiation. That\'s how they hunt: everything your ship '
        .. 'runs, they hear."\n\n'
        .. '"And they were people. Pale Sun colonists, farmers most of them. We think they can be brought back, every one of '
        .. 'them, so we want to keep as many alive as we can. Every Hollow you kill is somebody who doesn\'t wake up."')
    addCommsReply("Go on.", function()
        setCommsMessage('"We\'ve retrofitted the Magpie with a radar that shows their detection range: the ring around your '
            .. 'ship. Engineering shows your EM output. Shut systems down to shrink your footprint. Once they can\'t see your '
            .. 'EM signature they should stop following, and search where they lost you."\n\n'
            .. '"We\'ve also retrofitted your current stock of probes, ' .. M.PROBES .. ' of them, to put out a ton of EM radiation, '
            .. 'so the Hollow will be drawn to them. Relay launches one and every Hollow that hears it goes after it. They don\'t '
            .. 'last long, and Lullaby can\'t restock them. Lastchance can."\n\n'
            .. '"Good luck and godspeed, Magpie. All those people are counting on you."')
        addCommsReply("We'll take her.", function()
            _takeIt()
            setCommsMessage('Marchetti: "She\'s on the pad. Engineering locks the tow beam on within ' .. math.floor(TOW.REACH / U)
                .. 'U. Hail her any time: she\'ll tell you what\'s next."')
        end)
        addCommsReply("Not right now.", function() setCommsMessage('"She\'ll be here."') end)
    end)
end

local function _briefing()
    setCommsMessage('Anton Marchetti meets you on the pad, grinning, with grease to the elbows. Behind him, folded up like a '
        .. 'giant fist, is Lullaby.\n\n"Here\'s the job. Lullaby is a broadcast beacon: one signal, tuned to what the Maw put '
        .. 'in the Hollow, strong enough to cover the whole Maw from its heart. She has no engines worth the name, so you tow '
        .. 'her in on your tow beam, into the middle of the Maw. It\'s on your radar as the release zone: a dotted ring, '
        .. CURE.cfg.release_u .. 'U out from the middle. Let her go anywhere inside the ring. Dead centre buys you nothing."')
    addCommsReply("Go on.", function()
        setCommsMessage('"Then dock with her and start the broadcast. Once she unfolds, every Hollow in the Maw will hear her '
            .. 'and come for her. She can take it. You can\'t: stay close, because the broadcast spreads out from her. If '
            .. 'we\'ve got this right, it puts the Hollow to sleep. The whole Maw."\n\n'
            .. '"Asleep isn\'t cured. She can\'t wake them blind: deep scan three of the sleepers so she has the data to tune the '
            .. 'reversal, then dock with her again and start it. That\'s what brings them back."\n\n'
            .. '"If it goes wrong, drop her, run, patch up and come back for her. She keeps, and folded up she should be '
            .. 'invisible to the Hollow. But when you activate her, they will definitely see it."')
        addCommsReply("Go on.", function()
            setCommsMessage('"One more thing. Quill has continued her research and has some very interesting findings about the '
                .. 'Hollow that you might find helpful. She can brief you on them."')
            addCommsReply("Let's hear it.", _quill)
        end)
    end)
end

local function _rebuild()
    local have = RT.credits()
    setCommsMessage('Marchetti doesn\'t ask what happened. "I can build her again. The parts are ' .. _cr(M.REBUILD_COST)
        .. ' credits, and it takes us no time at all: we kept the jigs."'
        .. (have < M.REBUILD_COST and ('\n\n"You\'re ' .. _cr(M.REBUILD_COST - have) .. ' short. Take some work and come back."') or ""))
    if have >= M.REBUILD_COST then
        addCommsReply("Build her again (" .. _cr(M.REBUILD_COST) .. " cr)", function()
            RT.addCredits(-M.REBUILD_COST, "The Maw: Lullaby rebuilt")
            RT.flag("maw_rebuilt", (RT.flag("maw_rebuilt") or 0) + 1)
            _takeIt()
            setCommsMessage('"She\'s on the pad, probes refitted. Try not to make a habit of it."')
        end)
    end
end

-- ── The celebration at Hob's (after the wake) ───────────────────────────────
-- When the last of them wakes, the Works hail: come and celebrate. Docked at Hob's Landing, Anton and
-- Quill have a surprise: Lullaby's parts came in under budget, and the change is the crew's (once).
M.CELEBRATION_PAY = 2000

local _PARTY_HAIL = '"Magpie, this is the Hob Works. We saw it on the long-range. All of them, awake. We did it! '
    .. 'Anton\'s opened something he says he\'s been saving since the war. Stop by Hob\'s Landing so we can celebrate."'

local function _celebrate()
    local mercy = RT.flag("maw_arc_done") == "mercy"
    setCommsMessage('The Works\' hangar is full: mechanics, dockhands, half of Hob\'s Landing. Somebody has strung lights from '
        .. 'the gantry. Anton Marchetti pushes through the crowd with a bottle in one hand and Mara Quill by the other.\n\n'
        .. 'Marchetti: "There they are! The crew that flew my fist into the Maw and brought '
            .. (mercy and 'them back' or 'everyone back') .. '."\n\n'   -- (Lullaby stays in the Maw)
        .. 'Quill: "' .. (mercy and 'Not everyone woke up. I know. But thousands did, people with names again, '
            .. 'asking for their families. That\'s yours.' or 'Every one of them, Magpie. People with names again, '
            .. 'asking for their families. That\'s yours.') .. '"')
    addCommsReply("Thank you. All of you.", function()
        ARC.once("maw_celebrated", function()
            RT.addCredits(M.CELEBRATION_PAY, "The Maw: Lullaby's parts came in under budget")
        end)
        RT.clearObjective("maw_party")
        setCommsMessage('Marchetti grins. "Don\'t thank us yet. Funny thing: the parts for Lullaby came in cheaper than we '
            .. 'thought. A lot cheaper. Once the Rim started to hear what we were building, people started sending us things." '
            .. 'He presses a credit chit into your hand. "' .. _cr(M.CELEBRATION_PAY) .. ' credits left over. It\'s yours. '
            .. 'Don\'t argue with an engineer holding a bottle."\n\n'
            .. 'Quill: "Now come and have a drink. That\'s not a request."')
    end)
end

local function _celebrationDue()
    return RT.flag("maw_arc_done") ~= nil and not RT.flag("maw_celebrated")
end

local function _hobHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    if MISSIONS.statusOf("maw") == "done" and _celebrationDue() then
        addCommsReply("[SPECIAL] Celebrate with the Works", _celebrate)
        return
    end
    if not _active("hook") then return end
    if RT.flag("maw_lost") then
        addCommsReply("[SPECIAL] Rebuild Lullaby", _rebuild)
    else
        addCommsReply("[SPECIAL] Lullaby is ready", _briefing)
    end
end

-- The Magpie lost: Lullaby goes down with it if it was on the tow beam.
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary then return end
    local st = _st()
    if st and st.towing and _active("haul") then
        ARC.kill(st.lullaby); st.lullaby = nil
        _lose("ship")
    end
end)

-- ── Sauvola's thanks (after the wake, if the crew found the Kittiwake for her) ──

local function _thanksDue()
    return RT.flag("list_arc_done") == "found" and RT.flag("maw_arc_done") and not RT.flag("maw_thanked")
end

local function _thanksText()
    if RT.flag("maw_kittiwake_lost") then
        return '"Magpie. It\'s Sauvola." A long pause. "I read the registries from the wake. All of them. PSC-0417 isn\'t there."\n\n'
            .. '"I know what you did out there. I know you didn\'t mean for it. Three hundred people woke up who were never going '
            .. 'to, and I\'m going to go out and meet every one of them." Her voice holds. "Thank you. For looking."'
    end
    return '"Magpie. It\'s Sauvola." You can hear people behind her, a lot of them, and somebody laughing.\n\n'
        .. '"The Kittiwake docked an hour ago. My mother walked off it on her own feet. My father needs a chair, he says '
        .. 'temporarily." A pause she doesn\'t bother to hide. "Twenty years. Thank you, all of you, for everything you did '
        .. 'to bring them home. Lastchance is yours, whenever you want it."'
end

local function _watchThanks()
    RT.cancelTimer("maw_thanks")
    -- Watches while the arc is done and the thanks not given (the List may finish later). "The next
    -- docking": the Magpie must be seen away from Lastchance first, so the thanks never lands in the
    -- same visit as the List's own ending.
    local armed = false
    local function tick()
        if not RT.flag("maw_arc_done") or RT.flag("maw_thanked") then return end
        local p = ARC.player()
        local lc = RT.find(_LASTCHANCE)
        local docked = p and RT.valid(lc) and p:isDocked(lc)
        if _thanksDue() and not docked then armed = true end
        if _thanksDue() and armed and docked then
            local text = _thanksText()
            if not ARC.hail(lc, text, "Marit Sauvola") then ARC.log("[Lastchance] " .. text, "#C0E0FF") end
            RT.flag("maw_thanked", true)
            return
        end
        RT.after(2, tick, "maw_thanks")
    end
    RT.after(2, tick, "maw_thanks")
end

-- ── The Maw afterwards (every session once done) ────────────────────────────

local function _awakeMaw()
    PROX.suspendZone("the Maw")
    for _, o in ipairs(getObjectsInRadius(M.HEART.x, M.HEART.y, M.MAW_R + 5 * U)) do
        if isObjectType(o, "CpuShip") and o:getFaction() == "Hollow" then
            local reg = HOLLOW.registryOf(o)
            if o:getTypeName() == "Defense platform" then
                o:destroy()   -- the Hollow's guns: the Pale Sun scrapped them
            elseif reg and _isDead(reg) then
                o:destroy()   -- killed in the run (the verse puts its garrisons back every session)
            else
                CURE.awaken(o)
                HOLLOW.wakeName(o)
            end
        end
    end
    local station = RT.find("The Maw")
    if RT.valid(station) then
        pcall(function()
            station:setFaction("Independent")
            station:setDescriptions("The Maw.", "The Pale Sun's hub, built out of other things while they were the Hollow. They are taking it apart and putting it back together as something else.")
        end)
    end
end

-- ── The endings ─────────────────────────────────────────────────────────────

local function _finish()
    RT.flag("maw_arc_done", M.killed() <= M.KILL_LIMIT and "liberation" or "mercy")
    MISSIONS.phase("maw", "done")
    -- The last of them awake: the Works call the crew in to celebrate.
    local hob = RT.find(_HOB)
    if not ARC.hail(hob, _PARTY_HAIL, "The Hob Works") then ARC.log("[The Hob Works] " .. _PARTY_HAIL, "#C0E0FF") end
end

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("maw_job", {
    want = function() return RT.flag("maw_briefed") end,
    title = "Lullaby: into the Maw",
    text = function()
        return table.concat({
            "THE JOB",
            "Take Lullaby, the Hob Works' Phase II reversal transmitter, into the Maw and bring the Hollow back.",
            "",
            "THE STEPS (Anton Marchetti)",
            "1. Tow it in. The Hollow hunt by electromagnetic output: Engineering shows the ship's EM output and how far it carries, and the radar a ring. Power down, drop shields, use the nebulae. " .. M.PROBES .. " decoy probes (Relay): every Hollow that hears one goes after it. Lullaby does not restock them; Lastchance does.",
            "2. Release it anywhere inside the release zone (the dotted ring on your radar, " .. CURE.cfg.release_u .. "U round the middle of the Maw), dock, and start the broadcast. It unfolds in " .. M.UNFOLD_SECS .. " seconds and spreads on its own; everything it reaches falls asleep.",
            "3. While it spreads, deep scan " .. CURE.cfg.samples .. " sleeping ships (open comms with Lullaby for updates).",
            "4. At full strength, dock again and wake them.",
            "",
            "IF IT GOES WRONG",
            "Release Lullaby anywhere, retreat, restock, and come back for it: it stays where you left it. If it is lost, the Works build another for " .. _cr(M.REBUILD_COST) .. " cr.",
            "",
            "EVERY HOLLOW KILLED",
            "is somebody who does not wake up.",
        }, "\n")
    end,
    kv = {["From"] = "The Hob Works", ["Where"] = "The Maw's release zone", ["Decoys"] = M.PROBES .. " probes"},
})

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    RT.cancelTimer("maw_thanks")
    if st.lullaby then TOW.withdraw(st.lullaby) end
    ARC.kill(st.lullaby); st.lullaby = nil
    st.towing = false
    _clearField(st)
    if CURE then CURE.stop(); CURE.unmarkHeart(); CURE.onWake = nil end
    if HUNT then HUNT.setShown(false); HUNT.decoys = false end
    PROX.resumeZone("the Maw")
    RUMORS.removeCategory("MAW_HOOK")
    RUMORS.removeCategory("MAW_DONE")
    RT.clearObjective("maw")
    RT.clearObjective("maw_party")
end

function M.resolve(st)
    RUMORS.removeCategory("MAW_HOOK")
    RT.clearObjective("maw")
    if HUNT then HUNT.setShown(false); HUNT.decoys = false end
    if CURE then CURE.unmarkHeart() end
    if RT.valid(st.lullaby) then TOW.withdraw(st.lullaby); st.lullaby:setCanBeDestroyed(false) end
    ARC.once("maw_rewarded", function()
        RT.addCredits(M.PAY, "The Maw: the Pale Sun awake")
        RT.addReputation("Independent", M.REP, "The Maw: the Pale Sun awake")
    end)
    _awakeMaw()
    _watchThanks()
    if _celebrationDue() then RT.setObjective("Hob's: celebrate", false, "maw_party") end
    AFTERMATH.sync()
end

function M.on_cancel(st) _clearWorld(st) end

-- ── Phase setup shared by the GM jumps and the routing ──────────────────────

local function _setupMaw(st)
    if CURE then
        CURE.cfg.max_u, CURE.cfg.secs = M.BROADCAST_U, M.BROADCAST_SECS
        CURE.markHeart(M.HEART.x, M.HEART.y, M.ZONE_NAME)
    end
    PROX.suspendZone("the Maw")
    HUNT.decoys = true
    -- The Maw's asteroids stop exploding on touch while the arc owns it: patrolling Hollow (blind flight)
    -- kept flying into them, and each blast took the ships beside it (a test run lost eight in a minute).
    -- They are still solid: ships bump off them. The verse rebuilds them as they were next session.
    -- (After the field spawns: its spawn check finds asteroids by this component.)
    _spawnField(st)
    for _, o in ipairs(getObjectsInRadius(M.HEART.x, M.HEART.y, M.MAW_R + 5 * U)) do
        if o.components.explode_on_touch and isObjectType(o, "Asteroid") then o.components.explode_on_touch = nil end
    end
    _clearVerseHollow(st)
    ARC.withPlayer(function(p)
        HUNT.armShip(p)
        -- The capacity Marchetti fitted (a new session starts from the ship's template); not a refill:
        -- Lastchance restocks them.
        pcall(function()
            if RT.flag("maw_briefed") and p:getMaxScanProbeCount() < M.PROBES then p:setMaxScanProbeCount(M.PROBES) end
        end)
    end)
end

-- Full strength at once (a new session after it got there, or a GM jump): every Hollow in range asleep.
local function _fullAtOnce(st)
    _setupMaw(st)
    _spawnLullaby(st, true)
    CURE.start(st.lullaby)
    CURE.state.elapsed = CURE.cfg.secs
    CURE.state.next_draw = 0
    CURE.tick(getScenarioTime())
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_HOB, _hobHook)
        ARC.route("maw", {
            {"maw_arc_done", "done"},
            {"maw_full", "sample"},
            {"maw_started", "broadcast"},
            {function() return RT.flag("maw_briefed") and not RT.flag("maw_lost") end, "haul"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st)
        st.hailed = RT.flag("maw_lost") and true or false   -- after a loss the log line has told them
        st.next_hail = 0
        if not RT.flag("maw_lost") then _hookRumor() end    -- "finished whatever they were building": news once
        RT.setObjective(RT.flag("maw_lost") and "Rebuild Lullaby" or "Hob's Landing", true, "maw")
    end,
    update = function(st, delta, now)
        if st.hailed or now < st.next_hail then return end
        st.next_hail = now + 20
        local h = RT.find(_HOB)
        if not ARC.hail(h, _HAIL, "The Hob Works") then ARC.log("[Hob Works] " .. _HAIL, "#C0C0FF") end
        st.hailed = true
    end,
    exit = function(st) RUMORS.removeCategory("MAW_HOOK") end,
}

M.phases.haul = {
    enter = function(st)
        _setupMaw(st)
        _spawnLullaby(st, false)
        _offerTow(st)
        st.towing = false
        RT.setObjective(CURE.canRelease(st.lullaby) and "Dock with Lullaby" or M.TOW_OBJECTIVE, true, "maw")
    end,
    update = function(st, delta, now)
        if not RT.valid(st.lullaby) then return end
        _savePos(st, now)
        _showHunt(st)
        HUNT.tick(now)
    end,
}

M.phases.broadcast = {
    enter = function(st)
        _setupMaw(st)
        _spawnLullaby(st, false)
        TOW.withdraw(st.lullaby)
        st.towing = false
        st.unfold_at = getScenarioTime() + M.UNFOLD_SECS
        -- Unfolded, she can't be destroyed: the crew could not stop a whole Maw of Hollow (playtest 2026-12-03).
        if RT.valid(st.lullaby) then st.lullaby:setCanBeDestroyed(false) end
        -- Folded, Lullaby is silent; unfolding, she is the loudest thing in the Maw. Every Hollow still awake
        -- drops what it is doing and converges on her (HUNT.lure: blind, not firing on her), until the
        -- broadcast, spreading from her, puts it to sleep. On the way in it still hunts a crew it hears: a
        -- crew caught out between them runs for the spreading broadcast, or throws decoys.
        st.drawn = HUNT.lure(st.lullaby)
        log("[MAW] Lullaby unfolding: " .. st.drawn .. " Hollow drawn to her")
        ARC.log("[Lullaby] Unfolding. The broadcast starts in " .. M.UNFOLD_SECS .. " seconds. Every Hollow in the Maw "
            .. "can hear her now, and they are all turning towards her. Stay close: the broadcast spreads from her.", "#80FFC0")
        RT.setObjective("Stay near Lullaby", true, "maw")
    end,
    update = function(st, delta, now)
        _showHunt(st)
        HUNT.tick(now)
        if st.unfold_at then
            if now >= st.unfold_at then
                st.unfold_at = nil
                CURE.start(st.lullaby)
                -- The spread takes minutes: the crew samples the sleepers meanwhile (scans count from when a ship
                -- fell asleep, so the ones it reaches first can be scanned at once).
                local text = "Lullaby: broadcasting. Open comms with me for updates.\n\nFully scan " .. _word(CURE.cfg.samples)
                    .. " sleeping Hollow to prepare for the next step."
                if not ARC.hail(st.lullaby, text) then ARC.log("[Lullaby] " .. text, "#80FFC0") end
                st.samples_seen = CURE.samples()
                RT.setObjective(_sampleObjective(st.samples_seen), true, "maw")
            end
            return
        end
        CURE.tick(now)
        _tickSamples(st)
        if not st.told_samples and CURE.samples() >= CURE.cfg.samples then
            st.told_samples = true
            ARC.log("[Lullaby] Enough samples. Once the broadcast is at full strength, dock with Lullaby to wake them.", "#80FFC0")
            RT.setObjective("Let it spread", true, "maw")
        end
        if CURE.progress() >= 1 then
            RT.flag("maw_full", true)
            MISSIONS.phase("maw", "sample")
        end
    end,
}

-- The samples so far on the objective ("Scan sleepers: 1/3"), and a ship log (Relay) line for each new one.
_sampleObjective = function(n)
    return string.format("Scan sleepers: %d/%d", math.min(n, CURE.cfg.samples), CURE.cfg.samples)
end

_tickSamples = function(st)
    local n, need = CURE.samples(), CURE.cfg.samples
    local was = st.samples_seen or 0
    for i = was + 1, math.min(n, need) do
        ARC.log(string.format("[Lullaby] Sleeper scan received: %d/%d samples for the wake.", i, need), "#80FFC0")
    end
    st.samples_seen = n
    if n < need and RT.objectives.maw ~= _sampleObjective(n) then RT.setObjective(_sampleObjective(n), true, "maw") end
end

M.phases.sample = {
    enter = function(st)
        if not (CURE.state.beacon and CURE.progress() >= 1) then
            _fullAtOnce(st)
        end
        if RT.valid(st.lullaby) then st.lullaby:setCanBeDestroyed(false) end
        HUNT.setShown(false)
        st.told_samples = false
        st.samples_seen = CURE.samples()
        if CURE.samples() >= CURE.cfg.samples then   -- sampled while it spread
            st.told_samples = true
            ARC.log("[Lullaby] Full strength, and enough samples. Dock with Lullaby to wake them.", "#80FFC0")
            RT.setObjective("Dock: wake them", true, "maw")
            return
        end
        ARC.log("[Lullaby] Full strength. To wake them it needs deep scans of " .. CURE.cfg.samples .. " sleeping ships.", "#80FFC0")
        RT.setObjective(_sampleObjective(st.samples_seen), true, "maw")
    end,
    update = function(st, delta, now)
        CURE.tick(now)
        _tickSamples(st)
        if not st.told_samples and CURE.samples() >= CURE.cfg.samples then
            st.told_samples = true
            ARC.log("[Lullaby] Enough samples. Dock with Lullaby to wake them.", "#80FFC0")
            RT.setObjective("Dock: wake them", true, "maw")
        end
    end,
}

M.phases.wake = {
    enter = function(st)
        if not (CURE.state.beacon and CURE.progress() >= 1) then _fullAtOnce(st) end
        CURE.onWake = function(ship)
            local reg = HOLLOW.registryOf(ship)
            HOLLOW.wakeName(ship)
            if reg == HOLLOW.KITTIWAKE and RT.flag("list_arc_done") == "found" then
                ARC.log("[Science] The Kittiwake is awake. PSC-0417. Sauvola's ship.", "#FFE080")
            end
        end
        CURE.wake()
        RT.setObjective("They are waking", true, "maw")
    end,
    update = function(st, delta, now)
        CURE.tick(now)
        if CURE.awake() then _finish() end
    end,
}

-- ── Trigger: the Hob Works funded, then a few board jobs ────────────────────

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

-- Lullaby is being built (the Hob Works funded). Keeps the job count's start (maw_jobs_base): noted the
-- first time this holds, forgotten if the GM rewinds it.
local function _available()
    local ok = RT.flag("hob_arc_done") == "funded"
    if not RT.campaign then return ok end
    local base = RT.flag("maw_jobs_base")
    if ok and base == nil then
        RT.flag("maw_jobs_base", _jobsDone())
    elseif not ok and base ~= nil then
        RT.clearFlag("maw_jobs_base")
    end
    return ok
end

-- The crew has reported at least one set of scans to Sauvola (the List): they have met the Hollow as people
-- with registries before the finale. Waived when the GM has disabled the List, so the finale can't be stuck.
function M.listReported()
    if not MISSIONS.isEnabled("list") then return true end
    return (RT.flag("list_paid") or "") ~= "" or RT.flag("list_arc_done") ~= nil
end

M.triggers = {
    not_flagged    = {"maw_arc_done"},
    requires       = _available,
    requires_label = "The Hob Works funded (Lullaby being built)",
    custom = function()
        if not _available() or not M.listReported() then return false end
        return _jobsDone() - (RT.flag("maw_jobs_base") or _jobsDone()) >= M.JOBS_AFTER_FUNDED
    end,
    custom_label = function()
        local base = RT.flag("maw_jobs_base")
        local n = base ~= nil and math.max(0, _jobsDone() - base) or 0
        local now = n >= M.JOBS_AFTER_FUNDED and (M.JOBS_AFTER_FUNDED .. "+") or tostring(n)
        return M.JOBS_AFTER_FUNDED .. " board jobs done by the primary ship since then  (now: " .. now .. "), and "
            .. "at least one set of scans reported to Sauvola (The List)  (now: "
            .. (M.listReported() and "yes" or "no") .. ")"
    end,
}

M.phase_order = {"init", "hook", "haul", "broadcast", "sample", "wake"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"maw_"}

M.flags = {
    maw_jobs_base      = "board jobs the primary ship had done when the Hob Works was funded (the hook waits for M.JOBS_AFTER_FUNDED more)",
    maw_briefed        = "Marchetti's briefing heard and Lullaby taken (the Lullaby job Science DB entry)",
    maw_lost           = "Lullaby was lost; the Works rebuild it at Hob's Landing (REBUILD_COST cr)",
    maw_rebuilt        = "how many times Lullaby was rebuilt",
    maw_lullaby_at     = 'where Lullaby was left: "x,y" in world units (unset: on the pad at Hob\'s Landing)',
    maw_started        = "the broadcast was started (a new session restarts it)",
    maw_full           = "the broadcast reached full strength: everything in range asleep",
    maw_dead           = "registries of the Hollow killed during the run, comma-separated (they stay dead)",
    maw_kittiwake_lost = "the Kittiwake (PSC-0417) was destroyed",
    maw_rewarded       = "paid (once)",
    maw_thanked        = "Sauvola thanked the crew at Lastchance (after the List)",
    maw_celebrated     = "the celebration at Hob's after the wake: the Works paid out what was left of Lullaby's budget",
    maw_arc_done       = 'outcome: "liberation" (KILL_LIMIT or fewer Hollow killed) | "mercy" (more)',
}
M.reads = {"hob_arc_done", "list_arc_done", "list_paid"}
M.keep_flags = {"maw_jobs_base"}

M.gm_state_fn = function()
    local st = MISSIONS.stateOf("maw") or {}
    local ph = MISSIONS.phaseOf("maw")
    if MISSIONS.statusOf("maw") == "done" then
        return "Complete (" .. tostring(RT.flag("maw_arc_done")) .. ", " .. M.killed() .. " killed)"
    end
    if ph == "haul" then
        local d = RT.valid(st.lullaby) and string.format("%.1fU", (CURE.heartDistance(st.lullaby) or 0) / U) or "?"
        return (st.towing and "Towing, " or "Adrift, ") .. d .. " from heart, " .. M.killed() .. " killed"
    end
    if ph == "broadcast" then
        if st.unfold_at then return "Unfolding" end
        return string.format("Broadcast %d%%, %d asleep", math.floor(CURE.progress() * 100), CURE.state.slept or 0)
    end
    if ph == "sample" then return string.format("Samples %d/%d", CURE.samples(), CURE.cfg.samples) end
    if ph == "wake" then return string.format("Waking %d%%, %d awake", math.floor(CURE.wakeProgress() * 100), CURE.state.woke or 0) end
    return ph or MISSIONS.statusOf("maw")
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("maw", function(name) return false end)
end

M.completed = {
    hook = function(st)
        RT.flag("maw_briefed", true)
        _fitProbes()
    end,
    haul = function(st)
        -- Lullaby at the heart.
        RT.flag("maw_lullaby_at", string.format("%d,%d", M.HEART.x + 2000, M.HEART.y))
        RT.flag("maw_started", true)
    end,
    broadcast = function(st) RT.flag("maw_full", true) end,
}

local _jump = ARC.jumper("maw")

M.gm_states = {
    {key = "hook",      label = "→ Hook",      fn = _jump("hook")},
    {key = "haul",      label = "→ Haul",      fn = _jump("haul")},
    {key = "broadcast", label = "→ Broadcast", fn = _jump("broadcast")},
    {key = "sample",    label = "→ Sample",    fn = _jump("sample")},
    {key = "wake",      label = "→ Wake",      fn = _jump("wake")},
    {key = "done_liberation", label = "→ Done: Liberation", fn = _jump("done", function() RT.flag("maw_arc_done", "liberation") end)},
    {key = "done_mercy",      label = "→ Done: Mercy",      fn = _jump("done", function() RT.flag("maw_arc_done", "mercy") end)},
}

M.gm_actions = {
    ARC.travel("Hob's", {"hook"}, _HOB),
    ARC.travel("Lullaby", {"haul", "broadcast", "sample", "wake"}, function(st) return st.lullaby end),
    {label = "Satisfy done jobs", phases = {"inactive"}, fn = function(st)
        if not _available() then
            addGMMessage("The Maw waits for the Hob Works to be funded: the job count starts then.")
            return
        end
        RT.flag("maw_jobs_base", _jobsDone() - M.JOBS_AFTER_FUNDED)
    end},
    {label = "Lullaby → heart", phases = {"haul"}, fn = function(st)
        if not RT.valid(st.lullaby) then return end
        TOW.withdraw(st.lullaby)
        st.lullaby:setPosition(M.HEART.x + 2000, M.HEART.y)
        _offerTow(st)
        _savePos(st)
        ARC.shipTo(st.lullaby, 1500)
    end},
    {label = "Start broadcast", phases = {"haul"}, fn = function(st) M.startBroadcast() end},
    {label = "Full strength", phases = {"broadcast"}, fn = function(st)
        st.unfold_at = nil
        if not CURE.state.beacon then CURE.start(st.lullaby) end
        CURE.state.elapsed = CURE.cfg.secs
        CURE.state.next_draw = 0
    end},
    {label = "Take samples", phases = {"broadcast", "sample"}, fn = function(st)
        local p = ARC.player()
        if not p then return end
        local n = 0
        for _, s in ipairs(CURE.state.sleepers or {}) do
            if n >= CURE.cfg.samples then break end
            if RT.valid(s) then
                pcall(function() s:setScanStateByFaction(p:getFaction(), "fullscan") end)
                n = n + 1
            end
        end
    end},
    {label = "Wake all now", phases = {"wake"}, fn = function(st) CURE.state.wake_elapsed = CURE.cfg.wake_secs end},
    {label = "Lose Lullaby", phases = {"haul", "broadcast"}, fn = function(st)
        if RT.valid(st.lullaby) then TOW.withdraw(st.lullaby) end
        ARC.kill(st.lullaby); st.lullaby = nil
        _lose("destroyed")
    end},
}

-- The Science DB follows the flags (SCIDB.sync at session start and after every GM jump): the
-- briefing above (ARC.briefing), and once the Pale Sun is awake, the Maw's region entry and the Hollow's
-- faction entry are rewritten (SCIDB.rewrite: as soon as it happens, announced; undone by a GM rewind).
local function _awake() return RT.flag("maw_arc_done") ~= nil end
local function _mercy() return RT.flag("maw_arc_done") == "mercy" end

if SCIDB and SCIDB.rule then
    SCIDB.rule("maw_awake_region", {live = true, want = _awake, rewrite = {"maw_full",
        function()
            return "The Pale Sun sector. For twenty years the Hollow held it and the Concord kept it sealed. "
                .. "Then the Lullaby, the Hob Works' Phase II reversal transmitter, broadcast from the Maw's heart: "
                .. "everything it reached fell asleep, and its wake brought them back as the Pale Sun colonists they "
                .. "were.\n\nThe ships out here now carry their own names again. Their crews are weak and bewildered, "
                .. "and learning to fly them home. The Maw station, the hub the Hollow built out of other things, is "
                .. "being taken apart and put back together as something else. Its minefield still rings it."
                .. (_mercy() and "\n\nThere are wrecks all through the Maw. Fewer woke than should have." or "")
        end,
        function()
            return {["Star"] = "Pale Sun (blue-white)", ["Population"] = "The Pale Sun colonists, awake",
                    ["Danger"] = "Low (mind the minefield)", ["Hollow"] = "None"}
        end}})
    SCIDB.rule("maw_awake_hollow", {live = true, want = _awake, rewrite = {"hollow_true_nature",
        function()
            return "There are no Hollow any more.\n\nThey were the Pale Sun colonists, changed twenty years ago by the "
                .. "Concord's Project Ashgrave Synthesis: a neural cohesion compound in the colonies' water, given "
                .. "without consent. The Concord sealed the sector and left them to it. The Phase II reversal it "
                .. "abandoned was finished by the Hob Works as the Lullaby, and carried into the Maw. Its broadcast put "
                .. "the Hollow to sleep; its wake brought each of them back as themselves.\n\nThey are the Pale Sun "
                .. "again: people, and survivors."
                .. (_mercy() and " Too many of them died before the wake reached them." or "")
        end,
        function()
            return {["Origin"] = "Human: Concord test subjects", ["Status"] = "Reversed: the Pale Sun awake",
                    ["Reversal"] = "Phase II, the Lullaby"}
        end}})
end

if ACH and ACH.define then
    ACH.define{id = "lullaby", name = "Lullaby", category = "story", hidden = true,
        desc = "Wake the Pale Sun.",
        check = function(s) return RT.flag("maw_arc_done") ~= nil end}
    ACH.define{id = "nobody_left_behind", name = "Nobody Left Behind", category = "story", hidden = true,
        desc = "Wake the Pale Sun without killing a single Hollow ship.",
        check = function(s) return RT.flag("maw_arc_done") ~= nil and RT.flag("maw_dead") == nil end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_maw_liberation",
     when = function() return RT.flag("maw_arc_done") == "liberation" end,
     text = "Ships are coming out of the Maw with their running lights on, asking the way to Lastchance. They say they're from the Pale Sun. They say they've been asleep."},
    {id = "aftermath_maw_mercy",
     when = function() return RT.flag("maw_arc_done") == "mercy" end,
     text = "The Hollow are gone. Woke up as people, the ones that were left. There are wrecks all through the Maw, and Lastchance is reading every registry."},
    -- The food shortage's end (the chatter below sets it up; the user, 2026-12-10).
    {id = "aftermath_maw_grain",
     when = function() return RT.flag("maw_arc_done") ~= nil end,
     text = "Grain prices at Port Vesper are falling for the first time in years. They're saying it's Pale Sun wheat, out of the old colony domes."},
    {id = "aftermath_maw_barges",
     when = function() local d = RT.flag("maw_arc_done") return d == "liberation" or d == "mercy" end,
     text = "First grain barges from the Pale Sun docked at Lastchance this week. Bread's cheaper at Hob's Landing already, and Tamsin's farmers say they can finally rest a field."},
}

-- ── Background chatter (missions/_aftermath.lua: told like any background line while it holds) ─────
-- The Drift is short of food until the Pale Sun wakes (the user, 2026-12-10): the old colonies fed half the
-- Drift before the Concord sealed the Maw. The talk stops the moment the Maw is done; its news (above) and the
-- finale's epilogue tell of the farms coming back.
local function _hungry() return RT.flag("maw_arc_done") == nil end
M.chatter = {
    {id = "chatter_maw_grain_price", when = _hungry,
     text = "Grain's up a third at Port Vesper this month. Tamsin can't grow it fast enough for the whole Border."},
    {id = "chatter_maw_rationing", when = _hungry,
     text = "Hob's Landing is rationing protein again. Third time this year."},
    {id = "chatter_maw_stockpiling", when = _hungry,
     text = "Border stations are stockpiling food. They know something we don't."},
    {id = "chatter_maw_tariff", when = _hungry,
     text = "Word is the Concord put a tariff on Rim grain. Border stations aren't happy."},
    {id = "chatter_maw_flour", when = _hungry,
     text = "Lastchance trades ammunition for flour now. Says flour's harder to come by."},
    {id = "chatter_maw_old_colonies", when = _hungry,
     text = "Old-timers say the Pale Sun colonies used to feed half the Drift. Twenty years since anyone ate their grain."},
    {id = "chatter_maw_fleet_harvest", when = _hungry,
     text = "The Concord's buying the Cinder Fields' harvest for the fleet. Border families get what's left."},
    {id = "chatter_maw_soy_fight", when = _hungry,
     text = "Saw a fight on the docks at Calder's Reach over a crate of soy meal. Over food. That's where we are."},
    {id = "chatter_maw_double_shifts", when = _hungry,
     text = "Breaker's Claim miners are pulling double shifts just to cover the grocery bill."},
}

MISSIONS.register(M)
