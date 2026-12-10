-- ee/ragtag/missions/maw/cure.lua
-- CURE: the Lullaby broadcast spreading out from its beacon, and what the crews see of it. Built for
-- the Maw finale (scenarios/sandbox/plan.md, Arc 5) and tried out in the Maw Lab (scenario 66). Not
-- loaded by core: a scenario or arc requires it.
--
-- The broadcast grows from the beacon to cfg.max_u over cfg.secs. Each effect can be switched on or
-- off (CURE.effects), so the Maw Lab can compare them:
--   sky      the main screen: an engine Zone with a skybox; a ship inside it sees that sky, crossfading
--            over cfg.fade_u from the edge (only one zone's sky shows at a time)
--   fill     the long-range radars (Relay, Science, GM): the same Zone, filled in cfg.fill_color
--   ring     every radar, Helm's too: an invisible marker whose radar icon is sized to the front
--   pulses   main screen and radar: an electric flash at the beacon every cfg.pulse_every seconds
--   wisps    main screen: nebula clouds (render only: they block no radar) left along the front
--   dormant  Hollow ships the front reaches go Pale Sun (enemy of nobody) and idle, each with a small flash;
--            hailed, they answer asleep (CURE.SLEEP_HAILS)
-- Nothing here is saved.
--
--   CURE.start(beacon)       begin (or restart) the broadcast from this entity
--   CURE.pause(on) / CURE.running() / CURE.progress() (0..1) / CURE.radius() (world units)
--   CURE.stop()              remove everything it drew (dormant ships stay dormant)
--   CURE.tick(now)           every frame (or so) from the scenario's update
--   CURE.onDormant = fn(ship) called once per ship it puts to sleep
--
-- The wake (Phase II's second half): once the broadcast is at full strength, CURE.wake() clears it from
-- the inside out over cfg.wake_secs. The zone becomes a ring whose hole grows from the beacon (no fill,
-- the normal sky inside it), a warm swirl spreads over the cleared area, the clouds inside it go, and
-- every sleeper inside the wake's front wakes: scanned for every faction (friendlier on every screen),
-- a new description, hails answered by people again. At the full radius it all goes ("dawn").
--   CURE.samples()           sleepers fully scanned by a player ship since they fell asleep
--   CURE.wake() / CURE.waking() / CURE.awake() / CURE.wakeProgress()
--   CURE.onWake = fn(ship), CURE.onDawn = fn()
--
-- The heart: where the beacon must be released (within cfg.release_u) for the broadcast to reach all of it.
--   CURE.markHeart(x, y [, name]) / CURE.unmarkHeart()   a named radar marker and a dotted release circle
--   CURE.heartDistance(e) / CURE.canRelease(beacon)

CURE = CURE or {}

local U = 1000

-- Pale Sun: Hollow ships the Lullaby has put to sleep: the Pale Sun colonists they were. Enemy of nobody:
-- they drift, and nothing fires on them unless a script orders it. Made by VERSE.setupFactions (the Maw
-- arc and the Maw Lab both load this file first).
VERSE.addFaction{name = "Pale Sun", color = {170, 190, 230},
    desc = "Ships of the Pale Sun colonies, the Hollow that were. The Lullaby's broadcast put them to sleep, and its wake "
        .. "brought their crews back as themselves: weak, bewildered, and human. Up close, they look less like warships "
        .. "than they did."}

CURE.cfg = CURE.cfg or {
    secs        = 180,                  -- seconds from the beacon to the full radius
    max_u       = 25,                   -- the full radius, in U
    start_u     = 0.5,                  -- the radius it starts at
    sky         = "green",              -- skybox name (resources/skybox/<name>): green, purple, void, simulation, default
    fade_u      = 2,                    -- the sky crossfades over this distance inside the front
    fill_color  = {40, 110, 90},        -- the radar fill (the engine draws zones translucent)
    ring_icon   = "radar/wormHole.png", -- a stock icon; a clean ring would need a client install
    ring_reach  = 0.77,                 -- how far the icon's visible swirl reaches, as a share of its
                                        -- half-width (wormHole.png: 0.77, measured): the icon is drawn
                                        -- larger by 1/ring_reach so the swirl's edge sits on the front,
                                        -- with the sky (playtest 2026-12-01: the sky led the spiral)
    ring_color  = {120, 230, 200, 255},
    pulse_every = 8,                    -- seconds between flashes at the beacon
    pulse_size  = 800,
    pulse_sound = false,                -- the stock EMP sound on each pulse
    wisp_every  = 4,                    -- seconds between wisp rings
    wisps_per   = 10,                   -- clouds in each ring
    wisp_life   = 30,                   -- seconds a cloud lasts
    segments    = 48,                   -- the zone's outline
    redraw      = 0.5,                  -- seconds between outline redraws
    hollow      = "Hollow",             -- the faction that goes dormant
    dormant     = "Pale Sun",           -- and what it becomes (verse.lua: enemy of nobody)
    samples     = 3,                    -- sleepers fully scanned (after they fell asleep) before the wake
    wake_secs   = 120,                  -- seconds for the wake to clear the broadcast, inside out
    wake_color  = {255, 200, 120, 90},  -- the swirl over the cleared area while the wake spreads: drawn plain
                                        -- (tinted), so it is see-through (alpha) or it hides the ships under it
    release_u   = 5,                    -- the beacon must be released within this of the heart to start
    heart_color = {140, 200, 255, 255}, -- the heart's marker and its release circle
    heart_dots  = 24,
}
CURE.effects = CURE.effects or {sky = true, fill = true, ring = true, pulses = true, wisps = false, dormant = true}
CURE.EFFECT_ORDER = {"sky", "fill", "ring", "pulses", "wisps", "dormant"}

CURE.state = CURE.state or {}

local function _valid(e) return e ~= nil and e:isValid() end

function CURE.running() return CURE.state.beacon ~= nil and not CURE.state.paused end
function CURE.radius() return CURE.state.r or 0 end
function CURE.progress()
    local s = CURE.state
    if not s.beacon then return 0 end
    return math.min(1, (s.elapsed or 0) / math.max(1, CURE.cfg.secs))
end

-- The zone's outline: a disc, or with `inner` a ring. The engine fills a simple polygon (ear clipping)
-- and tests "inside" by crossings, so the ring is one polygon with a hair-thin slit: out round the outer
-- circle one way, back round the inner circle the other. Inside the hole is outside the zone: no fill,
-- and the normal sky.
local SLIT = 0.0005
local function _zoneOutline(cx, cy, r, inner)
    local pts = {}
    local n = CURE.cfg.segments
    if not inner or inner <= 0 then
        for i = 0, n - 1 do
            local a = i / n * 2 * math.pi
            pts[#pts + 1] = cx + math.cos(a) * r
            pts[#pts + 1] = cy + math.sin(a) * r
        end
        return pts
    end
    local span = 2 * math.pi - 2 * SLIT
    for i = 0, n do
        local a = SLIT + i / n * span
        pts[#pts + 1] = cx + math.cos(a) * r
        pts[#pts + 1] = cy + math.sin(a) * r
    end
    for i = n, 0, -1 do
        local a = SLIT + i / n * span
        pts[#pts + 1] = cx + math.cos(a) * inner
        pts[#pts + 1] = cy + math.sin(a) * inner
    end
    return pts
end

-- The zone's look follows the switches: a sky only with "sky", a visible fill only with "fill".
local function _styleZone()
    local z = CURE.state.zone
    if not _valid(z) then return end
    local c = CURE.effects.fill and CURE.cfg.fill_color or {0, 0, 0}
    pcall(function()
        z:setColor(c[1], c[2], c[3])
        z.components.zone.skybox = CURE.effects.sky and CURE.cfg.sky or ""
        z.components.zone.skybox_fade_distance = CURE.cfg.fade_u * U
    end)
end
CURE.styleZone = _styleZone

local function _drawZone()
    local s = CURE.state
    if not _valid(s.beacon) then return end
    local cx, cy = s.beacon:getPosition()
    if not _valid(s.zone) then
        s.zone = Zone()
        _styleZone()
    end
    local ok, err = pcall(function() s.zone:setPoints(table.unpack(_zoneOutline(cx, cy, s.r, s.wake_r))) end)
    s.zone_err = (not ok) and tostring(err) or nil
end

local function _drawRing()
    local s = CURE.state
    if not CURE.effects.ring then
        if _valid(s.ring) then s.ring:destroy() end
        s.ring = nil
        return
    end
    if not _valid(s.beacon) then return end
    local cx, cy = s.beacon:getPosition()
    -- Sleeping: the swirl on the broadcast's front. Waking: a warm swirl on the wake's front instead.
    local waking = s.wake_r ~= nil
    local icon_r = (waking and s.wake_r or s.r) / CURE.cfg.ring_reach
    if _valid(s.ring) and s.ring_waking ~= waking then s.ring:destroy(); s.ring = nil end
    if not _valid(s.ring) then
        local e = createEntity()
        e.components = {
            transform = {},
            never_radar_blocked = {},
            -- Additive blending draws the icon in its own colours (the engine ignores `color` with it), so
            -- the wake's warm swirl is drawn plain, tinted.
            radar_trace = {icon = CURE.cfg.ring_icon, min_size = 0, max_size = 8192, radius = icon_r,
                color = waking and CURE.cfg.wake_color or CURE.cfg.ring_color, blend_add = not waking},
        }
        s.ring, s.ring_waking = e, waking
    end
    s.ring:setPosition(cx, cy)
    pcall(function() s.ring.components.radar_trace.radius = icon_r end)
end

local function _flash(x, y, size)
    local e = ElectricExplosionEffect():setPosition(x, y):setSize(size):setOnRadar(true)
    if not CURE.cfg.pulse_sound then pcall(function() e.components.sfx = nil end) end
    return e
end

local function _pulse(now)
    local s = CURE.state
    if not CURE.effects.pulses or not _valid(s.beacon) then return end
    if now < (s.next_pulse or 0) then return end
    s.next_pulse = now + CURE.cfg.pulse_every
    local x, y = s.beacon:getPosition()
    _flash(x, y, CURE.cfg.pulse_size)
end

-- Clouds that only render: no radar_block, no radar trace, no physics.
local function _wisp(x, y)
    local e = createEntity()
    local tex = "Nebula" .. math.random(1, 3) .. ".png"
    e.components = {
        transform = {rotation = math.random(0, 359)},
        nebula_renderer = {{size = math.random(700, 1500), texture = tex, offset = {0, 0}}},
    }
    e:setPosition(x, y)
    return e
end

local function _wisps(now)
    local s = CURE.state
    s.wisps = s.wisps or {}
    -- Old clouds go.
    local keep = {}
    for _, w in ipairs(s.wisps) do
        if now - w.at > CURE.cfg.wisp_life or not CURE.effects.wisps then
            if _valid(w.e) then w.e:destroy() end
        else
            keep[#keep + 1] = w
        end
    end
    s.wisps = keep
    if not CURE.effects.wisps or not _valid(s.beacon) or now < (s.next_wisp or 0) then return end
    s.next_wisp = now + CURE.cfg.wisp_every
    local cx, cy = s.beacon:getPosition()
    local n = CURE.cfg.wisps_per
    local turn = math.random() * 2 * math.pi
    for i = 1, n do
        local a = turn + i / n * 2 * math.pi
        local rr = s.r * (0.9 + math.random() * 0.15)
        s.wisps[#s.wisps + 1] = {e = _wisp(cx + math.cos(a) * rr, cy + math.sin(a) * rr), at = now}
    end
end

-- What a sleeping ship answers with (one at random each hail): next to nothing.
CURE.SLEEP_HAILS = {
    "No response.",
    "No response. The channel is open; nobody is on it.",
    "No response. Their comms acknowledge the hail automatically, and nothing else.",
}

-- And a ship the wake has reached.
CURE.WAKE_HAILS = {
    "\"Who is this? What system is this? The last thing I remember is the evening shift on the colony.\"",
    "\"We're awake. Most of us. Can you tell us how long... no. Don't tell us yet.\"",
    "\"Our medic says everyone aboard is alive. Thin, weak, but alive. Thank you, whoever you are.\"",
    "\"Why is this ship armed? We grew grain. Why are the guns warm?\"",
    "\"Please don't go far. We don't know where we are, and we don't remember how to fly her.\"",
}
CURE.WAKE_DESCRIPTION = "A Pale Sun colony ship, its crew awake again after years as the Hollow. Weak, disoriented, unarmed in spirit if not in fact."

local function _sleepComms(comms_source, comms_target)
    setCommsMessage(CURE.SLEEP_HAILS[math.random(#CURE.SLEEP_HAILS)])
end

local function _wakeComms(comms_source, comms_target)
    setCommsMessage(CURE.WAKE_HAILS[math.random(#CURE.WAKE_HAILS)])
end

-- Hollow ships inside the front go to sleep. Their scan is cleared: a sample of the sleepers is the
-- crew's to take (CURE.samples), scanned asleep.
function CURE.sleep(ship)
    if not _valid(ship) then return false end
    pcall(function()
        ship:setFaction(CURE.cfg.dormant)
        ship:orderIdle()
        ship.components.weapons_target = nil
    end)
    pcall(function() ship:setScanned(false) end)
    pcall(function() ship:setCommsScript(""):setCommsFunction(_sleepComms) end)
    CURE.state.sleepers = CURE.state.sleepers or {}
    CURE.state.sleepers[#CURE.state.sleepers + 1] = ship
    if CURE.effects.pulses then
        local x, y = ship:getPosition()
        _flash(x, y, 250)
    end
    CURE.state.slept = (CURE.state.slept or 0) + 1
    if CURE.onDormant then pcall(CURE.onDormant, ship) end
    return true
end

local function _dormant()
    local s = CURE.state
    if not CURE.effects.dormant or not _valid(s.beacon) or s.r <= 0 then return end
    local cx, cy = s.beacon:getPosition()
    for _, obj in ipairs(getObjectsInRadius(cx, cy, s.r)) do
        if isObjectType(obj, "CpuShip") and obj:getFaction() == CURE.cfg.hollow then CURE.sleep(obj) end
    end
end

-- ── The heart: where the beacon must be released ─────────────────────────────
-- The release zone: a dotted circle of cfg.release_u on every radar, anywhere inside it will do, and its
-- name at the centre. The name is a marker's callsign (it shows on the crews' radars) whose own blip is
-- drawn see-through and 1px: EE draws a callsign above its trace whatever the trace's colour, so the name
-- shows with no dot under it (a dot read as "bring it to this exact point"). Never radar-blocked, so
-- Relay's map shows it from anywhere. Bare traces: no hull, no scan state, so nobody can select them. Kept
-- apart from CURE.state: a restart of the broadcast keeps it.
CURE.heart = CURE.heart or {}

local function _mark(x, y, icon, px, name, color)
    local e = createEntity()
    e.components = {
        transform = {},
        never_radar_blocked = {},
        radar_trace = {icon = icon, radius = 10, min_size = px, max_size = px, color = color or CURE.cfg.heart_color},
    }
    if name then e.components.callsign = {callsign = name} end
    e:setPosition(x, y)
    return e
end

function CURE.unmarkHeart()
    local h = CURE.heart
    if _valid(h.marker) then h.marker:destroy() end
    for _, d in ipairs(h.dots or {}) do if _valid(d) then d:destroy() end end
    CURE.heart = {}
end

function CURE.markHeart(x, y, name)
    CURE.unmarkHeart()
    local h = {x = x, y = y, dots = {}}
    local c = CURE.cfg.heart_color
    h.marker = _mark(x, y, "radar/blip.png", 1, name or "Release zone", {c[1], c[2], c[3], 0})   -- the name only
    local n, r = CURE.cfg.heart_dots, CURE.cfg.release_u * U
    for i = 1, n do
        local a = (i - 1) / n * 2 * math.pi
        h.dots[i] = _mark(x + math.cos(a) * r, y + math.sin(a) * r, "radar/blip.png", 4)
    end
    CURE.heart = h
    return h
end

-- How far an entity is from the heart (world units), or nil with no heart marked.
function CURE.heartDistance(e)
    local h = CURE.heart
    if not h.x or not _valid(e) then return nil end
    local x, y = e:getPosition()
    return math.sqrt((x - h.x) ^ 2 + (y - h.y) ^ 2)
end

-- Whether the beacon may start here: within cfg.release_u of the heart (anywhere, with no heart marked).
function CURE.canRelease(beacon)
    local d = CURE.heartDistance(beacon)
    return d == nil or d <= CURE.cfg.release_u * U
end

-- ── The wake ─────────────────────────────────────────────────────────────────
-- Sleepers fully scanned by a player ship since they fell asleep.
function CURE.samples()
    local n = 0
    for _, ship in ipairs(CURE.state.sleepers or {}) do
        if _valid(ship) then
            for _, p in ipairs(RT.players or {}) do
                local ok, yes = pcall(function() return _valid(p) and ship:isFullyScannedBy(p) end)
                if ok and yes then n = n + 1; break end
            end
        end
    end
    return n
end

function CURE.waking() return CURE.state.wake_r ~= nil and not CURE.state.dawn end
function CURE.awake() return CURE.state.dawn == true end
function CURE.wakeProgress()
    local s = CURE.state
    if s.dawn then return 1 end
    if not s.wake_r then return 0 end
    return math.min(1, (s.wake_elapsed or 0) / math.max(1, CURE.cfg.wake_secs))
end

-- The broadcast, at full strength, starts the wake: the effects clear from the beacon outward and the
-- sleepers wake as the front reaches them. False if the broadcast is not at full strength.
function CURE.wake()
    local s = CURE.state
    if not _valid(s.beacon) or CURE.progress() < 1 or s.wake_r then return false end
    s.wake_r, s.wake_elapsed, s.woke = CURE.cfg.start_u * U, 0, 0
    s.awake_ships = {}
    return true
end

-- A ship awake again: the Pale Sun faction, scanned for everyone (the crew can read what it is:
-- friendlier), a new description, hails answered by people. No effect, no count: also for ships that
-- were never part of a broadcast (the Maw after the arc, in later sessions).
function CURE.awaken(ship)
    if not _valid(ship) then return false end
    pcall(function() ship:setFaction(CURE.cfg.dormant); ship:orderIdle() end)
    pcall(function() ship:setScanned(true) end)
    pcall(function() ship:setDescription(CURE.WAKE_DESCRIPTION) end)
    pcall(function() ship:setCommsScript(""):setCommsFunction(_wakeComms) end)
    return true
end

-- A sleeper the wake reaches: awake (CURE.awaken), with a flash, counted.
function CURE.wakeShip(ship)
    local s = CURE.state
    if not _valid(ship) or (s.awake_ships and s.awake_ships[ship]) then return false end
    s.awake_ships = s.awake_ships or {}
    s.awake_ships[ship] = true
    CURE.awaken(ship)
    local x, y = ship:getPosition()
    _flash(x, y, 250)
    s.woke = (s.woke or 0) + 1
    if CURE.onWake then pcall(CURE.onWake, ship) end
    return true
end

local function _wakeShips()
    local s = CURE.state
    local cx, cy = s.beacon:getPosition()
    for _, ship in ipairs(s.sleepers or {}) do
        if _valid(ship) and not s.awake_ships[ship] then
            local x, y = ship:getPosition()
            if (x - cx) ^ 2 + (y - cy) ^ 2 <= s.wake_r ^ 2 then CURE.wakeShip(ship) end
        end
    end
    -- The clouds inside the wake go.
    local keep = {}
    for _, w in ipairs(s.wisps or {}) do
        local gone = true
        if _valid(w.e) then
            local x, y = w.e:getPosition()
            if (x - cx) ^ 2 + (y - cy) ^ 2 > s.wake_r ^ 2 then gone = false; keep[#keep + 1] = w
            else w.e:destroy() end
        end
    end
    s.wisps = keep
end

-- The wake has cleared everything: the zone, the swirl and the clouds go; the sleepers are all awake.
local function _dawn()
    local s = CURE.state
    s.wake_r = s.r
    _wakeShips()
    if _valid(s.zone) then s.zone:destroy() end
    if _valid(s.ring) then s.ring:destroy() end
    for _, w in ipairs(s.wisps or {}) do if _valid(w.e) then w.e:destroy() end end
    s.zone, s.ring, s.wisps, s.dawn = nil, nil, {}, true
    if CURE.onDawn then pcall(CURE.onDawn) end
end

function CURE.start(beacon)
    CURE.stop()
    CURE.state = {beacon = beacon, elapsed = 0, r = CURE.cfg.start_u * U, next_pulse = 0, next_wisp = 0,
                  next_draw = 0, slept = 0, last = getScenarioTime(), wisps = {}}
    _drawZone()
    _drawRing()
end

function CURE.pause(on)
    CURE.state.paused = on and true or false
end

function CURE.stop()
    local s = CURE.state
    if _valid(s.zone) then s.zone:destroy() end
    if _valid(s.ring) then s.ring:destroy() end
    for _, w in ipairs(s.wisps or {}) do if _valid(w.e) then w.e:destroy() end end
    CURE.state = {}
end

function CURE.tick(now)
    local s = CURE.state
    if not s.beacon then return end
    if not _valid(s.beacon) then CURE.stop(); return end
    local dt = math.max(0, now - (s.last or now))
    s.last = now
    if s.dawn then return end
    if not s.paused then s.elapsed = (s.elapsed or 0) + dt end
    local start, full = CURE.cfg.start_u * U, CURE.cfg.max_u * U
    s.r = start + (full - start) * CURE.progress()
    if s.wake_r then
        if not s.paused then s.wake_elapsed = (s.wake_elapsed or 0) + dt end
        if CURE.wakeProgress() >= 1 then _dawn(); return end
        s.wake_r = start + (s.r - start) * CURE.wakeProgress()
    end
    if now >= (s.next_draw or 0) then
        s.next_draw = now + CURE.cfg.redraw
        _dormant()
        if s.wake_r then _wakeShips() end
        _drawZone()
        _drawRing()
    end
    if not s.paused and not s.wake_r then
        _pulse(now)
        _wisps(now)
    end
end
