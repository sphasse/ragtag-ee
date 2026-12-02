-- ee/ragtag/cure.lua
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

CURE = CURE or {}

local U = 1000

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

local function _zoneOutline(cx, cy, r)
    local pts = {}
    local n = CURE.cfg.segments
    for i = 0, n - 1 do
        local a = i / n * 2 * math.pi
        pts[#pts + 1] = cx + math.cos(a) * r
        pts[#pts + 1] = cy + math.sin(a) * r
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
    pcall(function() s.zone:setPoints(table.unpack(_zoneOutline(cx, cy, s.r))) end)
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
    local icon_r = s.r / CURE.cfg.ring_reach
    if not _valid(s.ring) then
        local e = createEntity()
        e.components = {
            transform = {},
            never_radar_blocked = {},
            radar_trace = {icon = CURE.cfg.ring_icon, min_size = 0, max_size = 8192, radius = icon_r,
                color = CURE.cfg.ring_color, blend_add = true},
        }
        s.ring = e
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

-- What a sleeping ship answers with (one at random each hail).
CURE.SLEEP_HAILS = {
    "The channel opens on its own. No voice: slow breathing, many people, close to the pickup. Then the carrier drops.",
    "A low hum on the Lullaby's frequency, and under it, faintly, someone talking in their sleep. You can't make out the words.",
    "Static, and a tone that rises and falls like a lullaby. Nobody aboard is awake to answer.",
    "Their comms system acknowledges the hail automatically. Life support: nominal. Crew: unresponsive. Nothing else.",
    "A child's voice, half asleep: \"...is it morning?\" Then only breathing.",
}

local function _sleepComms(comms_source, comms_target)
    setCommsMessage(CURE.SLEEP_HAILS[math.random(#CURE.SLEEP_HAILS)])
end

-- Hollow ships inside the front go to sleep.
function CURE.sleep(ship)
    if not _valid(ship) then return false end
    pcall(function()
        ship:setFaction(CURE.cfg.dormant)
        ship:orderIdle()
        ship.components.weapons_target = nil
    end)
    pcall(function() ship:setCommsFunction(_sleepComms) end)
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
    if not s.paused then s.elapsed = (s.elapsed or 0) + dt end
    local start, full = CURE.cfg.start_u * U, CURE.cfg.max_u * U
    s.r = start + (full - start) * CURE.progress()
    if now >= (s.next_draw or 0) then
        s.next_draw = now + CURE.cfg.redraw
        _drawZone()
        _drawRing()
        _dormant()
    end
    if not s.paused then
        _pulse(now)
        _wisps(now)
    end
end
