-- ee/ragtag/world/whales.lua
-- Space whales (world plugin "whales", WHALES): peaceful giants with glowing freckles. They swim with a slow fin
-- stroke (FLIPBOOK, world/shared/flipbook.lua: the model in ee/ragtag/models/whale/), turn away and swim faster when
-- a ship comes within 1.5U, and sing while one is within 10U. Ships pass through them.
-- No name on the radar (a blank callsign: the radars draw a label from the callsign alone; Science reads "Space
-- whale"). The "Wildlife" faction, at war with nobody: every ship can select and target a whale (it has a hull,
-- WHALES.HULL; the engine lets a crew target only what has one), the Weapons "next enemy" button skips it, and AI
-- ships leave it alone unless ordered to attack (a future whale hunt). Hurt, a whale flees whoever hurt it for
-- WHALES.HURT_SECS; killed, it goes out as a "whale_killed" event and leaves whale oil and blubber worth
-- 100-200 cr in all (WHALES.SPOILS). Killing one costs no standing. With the GM's temper at "grudge" (the
-- default), a ship that clearly attacks whales is hunted by them for good: sonic EMP pulses on its shields, then rams (WHALES.GRUDGE);
-- its launch shares the grudge, but is hunted only out flying, never riding the clamp (WHALES.huntable). A migration leaves one lump of ambergris,
-- 200 cr (WHALES.AMBERGRIS): let go near a crew a minute or more into the crossing, or dropped by its carrier killed.
-- By Kuri148 (PR #2, 2026-12-20): the whale, its model, songs, movement and the Whale Range lab; made a world plugin
-- with spawning options when it was brought in (2026-12-21).
--
-- Whales come only when the GM sends them (World Plugins -> Whales) or, if the GM switches it on, now and then on
-- their own:
--   a whale by a ship (demo)     WHALES.demo(ship): 2.5U dead ahead, crossing its bow, on the main screen at once
--   a lone whale near a ship     WHALES.lone{x, y}: drifts round where it was put for `linger` seconds, then leaves
--   a lone whale passing a ship  WHALES.passing(ship): crosses the ship's path about 3U off and swims on out of sight
--   a migration                  WHALES.migrate{from = {x, y}, to = {x, y}, adults, calves, speed}: a pod swims the
--                                whole way and is gone at the far end; the GM's routes cross the Drift between two
--                                regions (WHALES.ROUTES) or pass the ship
--   on their own (on by default) a rogue whale passing a ship in quiet space now and then, and now and then a
--                                migration, with a port rumor while it swims (WHALES.ambientMigration)
-- Songs (config `sound`): "server" (default: the server machine's speakers, RT.sound, like every other cue), "client"
-- (played on every connected screen, louder the nearer the ship: for remote crews; each client needs the files, in
-- the client zip) or "off". Nothing is saved: whales are gone at the end of a session.
-- Depth (the user, 2026-12-29): a whale swims above or below the plane, drawn off it (FLIPBOOK.setHeight), and now and
-- then rises or dives to a new depth; a pod keeps together round one depth. The GM's "Depth" setting picks the band:
-- random (default: anywhere within WHALES.DEPTH.range above or below), above, below, or level (on the plane). Only the
-- 3D views show it: on the radars, to Science, songs, startling and everything else a whale is where it always was.
-- Test: tests/world/whales.lua.

WHALES = WHALES or {}

local U = 1000
local ID = "whales"

FLIPBOOK.define("whale", {
    frames = 24,                                            -- keep in step with tools/make_space_whale.py FRAMES
    mesh = "ragtag/models/whale/whale_%02d.obj",
    texture = "ragtag/models/whale/whale.jpg",
    illumination = "ragtag/models/whale/whale_illumination.png",
})
WHALES.RADAR_ICON = "ragtag/img/radar/whale.png"

-- Wildlife: neutral to every faction (VERSE.setupFactions makes it; no enemies, no friends).
WHALES.FACTION = "Wildlife"
VERSE.addFaction{name = WHALES.FACTION, color = {120, 220, 255},
    desc = "Living things that make their home in open space. They belong to no one and fight no one."}
WHALES.HULL = 400          -- an adult's hull (a calf's is scaled by its size: 160)
WHALES.HURT_SECS = 30      -- how long a hurt whale flees whoever hurt it

-- ── Temper: peaceful, or a grudge (the user, 2026-12-30) ─────────────────────
-- The GM's "Temper" setting. "peaceful": a hurt whale only flees, as ever. "grudge" (the default): a clear attack
-- on whales (a player ship, or its launch, doing GRUDGE.hurt damage to them in a session, or killing one) marks that
-- ship for good, on its own record (rec.whale_grudge, saved): from then on every adult whale that comes within song
-- range of it hunts it, every session. Less than that (a stray shot, missile splash) is a warning: that whale's song
-- turns sharp, once. Peaceful again, nobody is hunted, but the grudges are kept; "Forgive ship" clears one.
-- The hunt: an adult closes in, circles at SONIC.standoff and sings at the ship: an EMP pulse on every shield
-- segment every SONIC.every seconds (EMP touches only shields). After RAM.pulses_first pulses (RAM.pulses_between
-- between charges), once the shields are low (every segment at RAM.shields_below of its max or less, or shields
-- off) it rams: a charge at RAM.speed turning hard, RAM.damage on
-- contact, then it swims on through, comes round and starts again. A ram goes straight, rocks or no rocks (a crew
-- could lead one into a field). Calves never attack. The Wildlife faction stays neutral: the engine's hostility is
-- faction to faction and every player ship shares one, so the radars keep showing the whales as neutral.
WHALES.TEMPERS = {"grudge", "peaceful"}
WHALES.GRUDGE = {hurt = 40}  -- damage to whales from one ship in a session that makes a grudge (an adult has 400)
WHALES.SONIC = {
    range = 3000,            -- sings at a ship this close
    standoff = 2200,         -- circles it this far out
    every = 6,               -- seconds between pulses
    emp = 20,                -- EMP damage to each shield segment a pulse
    effect_size = 400,       -- the crackle round the ship (an ElectricExplosionEffect)
    pitch = 0.6,             -- the song on clients, lower than its usual voice
}
WHALES.RAM = {
    shields_below = 0.25,    -- every segment at or under this share of its max: ram
    speed = 700,             -- world units a second (the ship's impulse is about a tenth of that)
    turn = 90,               -- degrees a second while charging: hard to dodge
    damage = 60,
    contact = 550,           -- metres between centres that count as a hit
    max_secs = 8,            -- a charge that hasn't hit by then gives up
    recover = 6,             -- seconds swimming on through before it comes round
    cooldown = 4,            -- seconds singing again before the next charge can start
    -- It always sings first (playtest 2026-12-30: a crew with shields off was rammed on sight, never hearing a
    -- pulse; shields off count as low): this many pulses before its first charge, and this many between charges.
    pulses_first = 3,
    pulses_between = 1,
    chase = 1.5,             -- a hunt is given up beyond this many times the song range
}

-- A ship's record and the player ship that holds it (a launch keeps its carrier's books), or nil for anything else.
local function _grudgeRec(ship)
    if not RT.valid(ship) then return nil end
    local p = RT.playerShip((RT.carrierOf and RT.carrierOf(ship)) or ship)
    if not p then return nil end
    return RT.shipRecord(p), p
end

-- The grudge whales hold against `ship` ({why = "hurt" | "killed"}), or nil.
function WHALES.grudge(ship)
    local rec = _grudgeRec(ship)
    return rec and rec.whale_grudge or nil
end

-- What Science's sensors pick up goes to the consoles that read them, as a pop-up, not into the ship's log as
-- something "Science" said (the user, 2026-12-30): Science, Operations and Single Pilot, through RT.popup.
WHALES.POPUP_CONSOLES = RT.CONSOLE_SCREENS.science
WHALES.popups = {}         -- {ship, text}, newest last (the whales' own, for their test; RT.popups has every one)
function WHALES.popup(ship, text)
    if not RT.valid(ship) then return end
    WHALES.popups[#WHALES.popups + 1] = {ship = ship, text = text}
    while #WHALES.popups > 20 do table.remove(WHALES.popups, 1) end
    RT.popup(ship, "science", text)
end

-- Marks `ship` (why: "hurt" or "killed"; a kill outranks a hurt). Saved at once. Returns the grudge.
function WHALES.setGrudge(ship, why)
    local rec, p = _grudgeRec(ship)
    if not rec then return nil end
    local had = rec.whale_grudge
    if had and (had.why == "killed" or why == "hurt") then return had end
    rec.whale_grudge = {why = why}
    RT.saveCampaign()
    if not had then
        WHALES.popup(p, "Science sensors show the whale's song has turned to a scream, and every whale in range "
            .. "answered it. They will remember the " .. p:getCallSign() .. ".")
    end
    RT.emit("whale_grudge", {ship = p:getCallSign(), why = why}, "normal")
    return rec.whale_grudge
end

function WHALES.forgive(ship)
    local rec, p = _grudgeRec(ship)
    if not (rec and rec.whale_grudge) then return false end
    rec.whale_grudge = nil
    RT.saveCampaign()
    for _, w in ipairs(WHALES.list) do
        if w.quarry == p then w.quarry, w.attack = nil, nil end
    end
    return true
end

-- Damage this session to whales, by the player ship (a launch's to its carrier) that did it.
WHALES.damage_by = {}

-- Whale w took `dmg` from `by` (anything): a grudge, a warning, or (peaceful, or not a player) nothing.
function WHALES.noteDamage(w, by, dmg)
    if WORLD.get(ID, "temper") ~= "grudge" or not (dmg and dmg > 0) then return end
    local _, p = _grudgeRec(by)
    if not p then return end
    WHALES.damage_by[p] = (WHALES.damage_by[p] or 0) + dmg
    if WHALES.damage_by[p] >= WHALES.GRUDGE.hurt then
        WHALES.setGrudge(p, "hurt")
    elseif not w.warned then
        w.warned = true
        WHALES.popup(p, "Science sensors show the whale's song has turned sharp and loud. It knows who fired.")
        local px, py = p:getPosition()
        WHALES.sing(w, math.sqrt((px - w.x) ^ 2 + (py - w.y) ^ 2), WHALES.SONIC.pitch)
        RT.emit("whale_warned", {ship = p:getCallSign()}, "low")
    end
end

-- What a dead whale leaves (the user, 2026-12-28): casks of whale oil and slabs of blubber where it died, worth
-- `min`-`max` credits in all (a calf `calf` of that), split at random among the pieces; each pays the ship that flies
-- into it (PICKUP: a launch's take goes to its carrier). Whoever killed it, they're there for anyone.
WHALES.SPOILS = {
    min = 100, max = 200, calf = 0.5,
    spread = 400,            -- metres from where it died
    pieces = {
        {callsign = "Whale oil", n = 2, desc = {"A sealed cask, warm to the scan.",
            "A cask of whale oil, rendered from a leviathan. Prized for lamps, lubricants and perfume."}},
        {callsign = "Blubber", n = 2, desc = {"A large mass of organic matter.",
            "A slab of leviathan blubber. Rich in oil; every port's renderer will pay for it."}},
    },
}

-- Drop a dead whale's spoils where it died (w.x, w.y: a dying entity's own position can't be read). Returns them and
-- the total credits (kept on the record too: w.spoils, w.spoils_cr).
function WHALES.dropSpoils(w)
    local S = WHALES.SPOILS
    local total = math.random(S.min, S.max)
    if (w.size or 10) < 10 then total = total * S.calf end
    local list = {}
    for _, kind in ipairs(S.pieces) do
        for _ = 1, kind.n do list[#list + 1] = {kind = kind, weight = 0.5 + math.random()} end
    end
    local wsum = 0
    for _, p in ipairs(list) do wsum = wsum + p.weight end
    local out, paid = {}, 0
    for i, p in ipairs(list) do
        local value = (i == #list) and (math.floor(total + 0.5) - paid)
            or math.floor(total * p.weight / wsum / 5 + 0.5) * 5
        paid = paid + value
        local a = math.random() * 2 * math.pi
        local r = S.spread * (0.3 + 0.7 * math.random())
        local kind = p.kind
        out[#out + 1] = PICKUP.spawn{
            x = w.x + math.cos(a) * r, y = w.y + math.sin(a) * r,
            callsign = kind.callsign, desc = kind.desc,
            credits = value, reason = "whale spoils",
            log = string.format("%s aboard: worth %d cr at any port.", kind.callsign, value),
            color = "#E0C060",
        }
    end
    w.spoils, w.spoils_cr = out, paid
    return out, paid
end

-- Ambergris (the user, 2026-12-29): one lump per migration, rare and valuable. When a pod sets out, one adult carries
-- it (w.ambergris; the pod's pod.ambergris_by). Once the pod has swum `after` seconds, that whale lets it go the
-- first time a player ship is within singing range (so a crew that follows the pod finds it), left floating in its
-- wake. Killed before then, it is among the whale's spoils. Either way once a pod: pod.ambergris is the pickup.
WHALES.AMBERGRIS = {
    credits = 200,
    after = 60,              -- seconds into the migration before it can come
    wake = 300,              -- metres behind the whale
    callsign = "Ambergris",
    desc = {"A small waxy mass, faintly sweet on the scan.",
        "Ambergris: a waxy lump from a leviathan's gut, rare as anything in the Drift. Perfumers pay a fortune for it."},
}

function WHALES.dropAmbergris(w)
    if not w.ambergris then return nil end
    w.ambergris = nil
    local A = WHALES.AMBERGRIS
    local back = math.rad((w.heading or 0) + 180)
    local x, y = w.x + math.cos(back) * A.wake, w.y + math.sin(back) * A.wake
    local drop = PICKUP.spawn{
        x = x, y = y, callsign = A.callsign, desc = A.desc,
        credits = A.credits, reason = "ambergris",
        log = string.format("Ambergris aboard! Rare stuff: worth %d cr at any port.", A.credits),
        color = "#E0C060",
    }
    if w.pod then w.pod.ambergris = drop end
    RT.emit("whale_ambergris", {pod = w.pod and w.pod.label or nil}, "low")
    return drop
end

-- The songs (tools/make_whale_sounds.py), registered as cues so the server plays them as it does every other cue
-- (the GM's Sounds... menu lists them too).
WHALES.SONGS = {"whale_song_1", "whale_song_2", "whale_song_3"}
RT.SOUNDS.whale_song_1 = {file = "ragtag/sfx/whale_song_1.ogg", seconds = 8.5}
RT.SOUNDS.whale_song_2 = {file = "ragtag/sfx/whale_song_2.ogg", seconds = 9.5}
RT.SOUNDS.whale_song_3 = {file = "ragtag/sfx/whale_song_3.ogg", seconds = 7.0}

-- One whale's nature; WHALES.spawn's options override any of them.
WHALES.TRAITS = {
    size = 10,               -- mesh scale: 10 is about 1U nose to tail; a calf is 4
    speed = 60,              -- cruising speed, world units a second (0.06U/s)
    startle_speed = 180,     -- while swimming away from a ship that came close
    startle_range = 1.5 * U,
    turn_rate = 6,           -- degrees a second
    home_radius = 8 * U,     -- a lingering whale turns back beyond this from where it was put
    flap_period = 4,         -- seconds a stroke when cruising (half that when startled)
    pitch = 1.0,             -- voice, on clients only (the server's speakers play every song as recorded)
}

-- The GM's settings (World Plugins -> Whales); WORLD.set overrides them.
local _P = {id = ID, name = "Whales", default_enabled = true}
_P.defaults = {
    sound = "server",        -- "server" | "client" | "off"
    song_range = 10 * U,     -- whales sing while a player ship is this close
    linger = 600,            -- seconds a lone whale stays before it moves on
    adults = 4,              -- a migration's pod
    calves = 2,
    migration_speed = 150,   -- world units a second (0.15U/s: 100U in about 11 minutes)
    ambient = true,          -- whales on their own (rogues and migrations); was off until 2026-12-22
    -- On average a rogue every hour and a migration every two (the user, 2026-12-22; were 15 and 45 min with a coin
    -- toss). Each wait is drawn between half and one and a half times the average, so nobody can time them.
    ambient_secs = 3600,     -- a rogue, on average this often...
    ambient_chance = 1.0,    -- ...and (when a ship is in quiet space) it comes
    migration_secs = 7200,   -- a migration, on average this often (never while another pod is out)...
    migration_chance = 1.0,  -- ...and it comes
    avoid = true,            -- whales swim round asteroids, mines, planets, black holes and stations (WHALES.AVOID)
    depth = "random",        -- "random" | "above" | "below" | "level" (WHALES.DEPTH)
    temper = "grudge",       -- "grudge" | "peaceful" (WHALES.GRUDGE; grudge the default since 2026-12-30, the user)
}
local function cfg(key) return WORLD.get(ID, key) end

-- How far off the plane whales swim (metres; the whale is about 1000 long). A whale picks a depth in the GM's band,
-- swims there at `rate`, stays `every` seconds or so, and picks again. A pod has one depth (pod.depth, picked when it
-- sets out, again if the GM's band no longer holds it) and its whales keep within `pod_spread` of it.
-- The user, 2026-12-29: the first try (1800 m, 12 m/s) was too much up and down; every number cut to a tenth, to see.
WHALES.DEPTH = {
    range = 180,             -- the furthest above or below
    min_off = 60,            -- "above" / "below": at least this far off the plane
    pod_spread = 30,
    rate = 1.2,              -- metres a second, rising or diving
    every = {30, 90},        -- seconds between new depths
    demo_max = 50,           -- "Whale by ship" starts no further off than this, so the main screen sees it at once
}
WHALES.DEPTHS = {"random", "above", "below", "level"}   -- the GM's button, in turn

-- The band (lo, hi) the GM's setting allows.
function WHALES.depthBand(setting)
    local D = WHALES.DEPTH
    setting = setting or cfg("depth")
    if setting == "above" then return D.min_off, D.range end
    if setting == "below" then return -D.range, -D.min_off end
    if setting == "level" then return 0, 0 end
    return -D.range, D.range
end

-- A new depth for whale w, within the band (and round its pod's depth).
function WHALES.pickDepth(w)
    local lo, hi = WHALES.depthBand()
    local pod = w.pod
    if pod then
        if not pod.depth or pod.depth < lo or pod.depth > hi then pod.depth = random(lo, hi) end
        local s = WHALES.DEPTH.pod_spread
        return math.max(lo, math.min(hi, pod.depth + random(-s, s)))
    end
    return random(lo, hi)
end

-- Rise or dive toward the depth it wants; a new one when it gets there and its time is up.
local function _depth(w, delta)
    local D = WHALES.DEPTH
    w.depth_timer = w.depth_timer - delta
    local lo, hi = WHALES.depthBand()
    if w.depth_timer <= 0 or w.z_target < lo or w.z_target > hi then   -- (the GM changed the band: go now)
        w.z_target = WHALES.pickDepth(w)
        w.depth_timer = random(D.every[1], D.every[2])
    end
    local step = D.rate * delta
    w.z = w.z + math.max(-step, math.min(step, w.z_target - w.z))
end

-- Migration routes across the Drift for the GM's menu: in from beyond the first region, out beyond the second.
WHALES.ROUTES = {
    {label = "Deep Shroud→Cinder", from = "the Deep Shroud", to = "the Cinder Fields"},
    {label = "Rim→Arbiter Line", from = "the Rim", to = "the Arbiter Line"},
    {label = "Brennan's→Gauntlet", from = "Saint Brennan's", to = "the Gauntlet"},   -- (labels: 18 characters at most)
}

WHALES.list = {}           -- live whales: {body, book, x, y, heading, mode, route, leg, pod, ...}
WHALES.pods = {}           -- live migrations: {label, whales, started}
WHALES.sung = {}           -- songs this session, newest last: {mode, id, file, at, volume, whale}
WHALES.heard = {}          -- every song sung near a ship, played or not (sound off): {whale, at, ship, d}
-- A whale record also notes the ship that last came too close: w.startled_by, w.startled_at (The Crossing's bonus).
local _count = 0
local _quiet_until = 0     -- so two whales don't sing over each other
local _next_ambient = nil

-- ── Geometry ────────────────────────────────────────────────────────────────

local function _angle(x1, y1, x2, y2) return math.deg(math.atan(y2 - y1, x2 - x1)) end
local function _dist(x1, y1, x2, y2) return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) end
local function _turnToward(from, to) return (to - from + 180) % 360 - 180 end
local function _ahead(x, y, deg, d) return x + math.cos(math.rad(deg)) * d, y + math.sin(math.rad(deg)) * d end

local function _region(name)
    for _, r in ipairs((VERSE and VERSE.REGIONS) or {}) do
        if r.name == name then return r end
    end
end

-- A route's two ends in world units: from just outside `from` on the far side from `to`, to just past `to`.
function WHALES.routeEnds(from_name, to_name)
    local a, b = _region(from_name), _region(to_name)
    if not (a and b) then return nil end
    local dx, dy = b.x - a.x, b.y - a.y
    local len = math.sqrt(dx * dx + dy * dy)
    if len == 0 then return nil end
    dx, dy = dx / len, dy / len
    return {(a.x - dx * (a.r + 5)) * U, (a.y - dy * (a.r + 5)) * U}, {(b.x + dx * (b.r + 5)) * U, (b.y + dy * (b.r + 5)) * U}
end

-- ── Spawning ───────────────────────────────────────────────────────────────

local function _body(w)
    local e = Artifact()
    e.components.mesh_render = nil                       -- the FLIPBOOK poses draw it
    e.components.physics = {type = "sensor", size = w.size * 40}
    e.components.radar_trace = {icon = WHALES.RADAR_ICON, radius = w.size * 50, min_size = 24, max_size = 256,
        color = {120, 220, 255, 255}, rotate = true}
    e.components.radar_signature = {gravity = 0.1, electrical = 0.2, biological = 1.0}
    e:setPosition(w.x, w.y)
    e:setRotation(w.heading)
    e:setCallSign(w.callsign or "")                     -- no label on the radars unless a caller names it
    e:setFaction(WHALES.FACTION)
    e.components.typename = {type_name = w.size < 10 and "Space whale calf" or "Space whale"}
    local hull = math.floor(WHALES.HULL * w.size / 10)
    e.components.hull = {current = hull, max = hull, allow_destruction = true}   -- targetable: the engine's rule
    e:setDescriptions("A very large contact. Its outline keeps changing.",
        "A living creature, gliding on broad fins. It shows no weapons and no hostile intent.")
    e:setScanningParameters(1, 2)
    e:onTakingDamage(function(_, instigator)
        w.hurt_until = getScenarioTime() + WHALES.HURT_SECS
        if RT.valid(instigator) then w.hurt_by = instigator end
        w.hit_by = instigator   -- (the damage itself is counted in WHALES.tick, from the hull: the call has no amount)
    end)
    RT.onKill(e, function(_, instigator)
        if WORLD.get(ID, "temper") == "grudge" and RT.valid(instigator) then WHALES.setGrudge(instigator, "killed") end
        WHALES.dropSpoils(w)
        WHALES.dropAmbergris(w)   -- (only the one carrying the pod's, if it hasn't let it go)
        local reg = VERSE and VERSE.regionAt and VERSE.regionAt(w.x, w.y)
        RT.emit("whale_killed", {calf = w.size < 10, region = reg and reg.name or "open space",
            by_player = RT.isPlayer(instigator), by = RT.valid(instigator) and instigator:getCallSign() or nil}, "normal")
    end)
    return e
end

-- A whale at (opts.x, opts.y). opts: heading, mode ("wander" round where it was put, the default, or "travel"
-- along opts.route, a list of {x, y}, and gone at its end), linger (wander: seconds before it moves on; 0 = stays),
-- callsign (none by default: no radar label), pod, z (metres off the plane to start at; default a depth from the GM's
-- band, WHALES.pickDepth), and any of WHALES.TRAITS. Returns the whale record (its entity is w.body; w.label names it
-- on the GM's status; w.z its depth now, w.z_target the depth it is swimming to).
function WHALES.spawn(opts)
    assert(opts and opts.x and opts.y, "WHALES.spawn needs x and y")
    local w = {}
    for k, v in pairs(WHALES.TRAITS) do w[k] = v end
    for k, v in pairs(opts) do w[k] = v end
    _count = _count + 1
    w.n = _count
    w.label = w.callsign or string.format("%s %d", w.size < 10 and "Calf" or "Whale", _count)
    w.heading = w.heading or random(0, 360)
    w.mode = w.mode or "wander"
    w.home_x, w.home_y = w.x, w.y
    w.wander, w.wander_timer = w.heading, 0
    w.leg = 1
    w.song_timer = random(3, 6)
    if w.mode == "wander" and (w.linger or 0) > 0 then w.leave_at = getScenarioTime() + w.linger end
    w.z = w.z or WHALES.pickDepth(w)
    w.z_target = w.z
    w.depth_timer = random(WHALES.DEPTH.every[1], WHALES.DEPTH.every[2])
    w.body = _body(w)
    w.book = FLIPBOOK.create("whale", w.x, w.y, w.heading, w.size, random(0, 1), w.z)
    WHALES.list[#WHALES.list + 1] = w
    return w
end

-- A lone whale lingering near (x, y). opts as WHALES.spawn; linger defaults to the GM's setting.
function WHALES.lone(opts)
    local o = {mode = "wander", linger = cfg("linger")}
    for k, v in pairs(opts) do o[k] = v end
    return WHALES.spawn(o)
end

-- A whale to show off (the GM's "Whale by ship", for testing and demos): 2.5U dead ahead of `ship`, just outside
-- where it would shy away, swimming across the ship's bow so the main screen sees it at once (no further off the
-- plane than WHALES.DEPTH.demo_max to start). It lingers as a lone whale does.
WHALES.DEMO_U = 2.5
function WHALES.demo(ship, opts)
    if not RT.valid(ship) then return nil end
    local sx, sy = ship:getPosition()
    local facing = ship:getRotation()
    local x, y = _ahead(sx, sy, facing, WHALES.DEMO_U * U)
    local lo, hi = WHALES.depthBand()
    local m = WHALES.DEPTH.demo_max
    local o = {x = x, y = y, heading = facing + ((random(0, 1) < 0.5) and 90 or -90),
               z = math.max(-m, math.min(m, random(lo, hi)))}
    for k, v in pairs(opts or {}) do o[k] = v end
    return WHALES.lone(o)
end

-- A lone whale crossing `ship`'s position about 3U off, from 20U before it to 30U beyond: gone at the far end.
function WHALES.passing(ship, opts)
    if not RT.valid(ship) then return nil end
    local sx, sy = ship:getPosition()
    local across = random(0, 360)
    local side = (random(0, 1) < 0.5) and -1 or 1
    local px, py = _ahead(sx, sy, across + 90 * side, 3 * U)       -- the point it passes the ship
    local x, y = _ahead(px, py, across + 180, 20 * U)
    local ex, ey = _ahead(px, py, across, 30 * U)
    local o = {x = x, y = y, heading = across, mode = "travel", route = {{px, py}, {ex, ey}}}
    for k, v in pairs(opts or {}) do o[k] = v end
    return WHALES.spawn(o)
end

-- A migration from opts.from to opts.to (each {x, y}): opts.adults and opts.calves (defaults: the GM's settings),
-- opts.speed, opts.label. The pod swims in a loose band, calves beside the adults, and is gone at the far end.
function WHALES.migrate(opts)
    local fx, fy, tx, ty = opts.from[1], opts.from[2], opts.to[1], opts.to[2]
    local heading = _angle(fx, fy, tx, ty)
    local adults = opts.adults or cfg("adults")
    local calves = opts.calves or cfg("calves")
    local speed = opts.speed or cfg("migration_speed")
    local pod = {label = opts.label or "Migration", whales = {}, started = getScenarioTime(), from = opts.from, to = opts.to}
    local function member(i, side_u, back_u, trait)
        local ox, oy = _ahead(0, 0, heading + 90, side_u * U)
        local bx, by = _ahead(0, 0, heading + 180, back_u * U)
        local o = {x = fx + ox + bx, y = fy + oy + by, heading = heading, mode = "travel", pod = pod,
            route = {{tx + ox, ty + oy}}, speed = speed * random(0.92, 1.08), startle_speed = speed * 2.5}
        for k, v in pairs(trait) do if k ~= "calf" then o[k] = v end end
        pod.whales[#pod.whales + 1] = WHALES.spawn(o)
    end
    for i = 1, adults do
        member(i, (i - (adults + 1) / 2) * 2.5 + random(-0.6, 0.6), random(0, 4), {})
    end
    for i = 1, calves do
        local beside = ((i - 1) % math.max(1, adults)) + 1
        local side = (beside - (adults + 1) / 2) * 2.5 + 0.8
        member(adults + i, side, random(0, 4) + 0.6, {calf = true, size = 4, pitch = 1.6})
    end
    -- One adult carries the pod's ambergris (WHALES.AMBERGRIS).
    if adults > 0 then
        local w = pod.whales[math.random(1, adults)]
        if w then w.ambergris, pod.ambergris_by = true, w end
    end
    WHALES.pods[#WHALES.pods + 1] = pod
    RT.emit("whale_migration", {label = pod.label, whales = #pod.whales}, "low")
    return pod
end

-- A migration along one of WHALES.ROUTES (by label). nil if a region it names is gone.
function WHALES.migrateRoute(label, opts)
    for _, r in ipairs(WHALES.ROUTES) do
        if r.label == label then
            local a, b = WHALES.routeEnds(r.from, r.to)
            if not a then return nil end
            local o = {from = a, to = b, label = r.label}
            for k, v in pairs(opts or {}) do o[k] = v end
            return WHALES.migrate(o)
        end
    end
end

-- A migration crossing `ship`'s position: from 40U before it to 40U beyond.
function WHALES.migratePast(ship, opts)
    if not RT.valid(ship) then return nil end
    local sx, sy = ship:getPosition()
    local across = random(0, 360)
    local px, py = _ahead(sx, sy, across + 90, random(-2, 2) * U)
    local fx, fy = _ahead(px, py, across + 180, 40 * U)
    local ex, ey = _ahead(px, py, across, 40 * U)
    local o = {from = {fx, fy}, to = {ex, ey}, label = "Past " .. ship:getCallSign()}
    for k, v in pairs(opts or {}) do o[k] = v end
    return WHALES.migrate(o)
end

local function _remove(i)
    local w = WHALES.list[i]
    FLIPBOOK.destroy(w.book)
    if RT.valid(w.body) then w.body:destroy() end
    table.remove(WHALES.list, i)
end

function WHALES.removeAll()
    for i = #WHALES.list, 1, -1 do _remove(i) end
    WHALES.pods = {}
    if RUMORS and RUMORS.removeCategory then RUMORS.removeCategory("WHALES_CROSSING") end
end

-- Remove one migration's whales (a story arc's pod, on a reset), leaving every other whale.
function WHALES.removePod(pod)
    if not pod then return end
    for i = #WHALES.list, 1, -1 do
        if WHALES.list[i].pod == pod then _remove(i) end
    end
    for i = #WHALES.pods, 1, -1 do
        if WHALES.pods[i] == pod then table.remove(WHALES.pods, i) end
    end
    if pod.rumor and RUMORS and RUMORS.removeCategory then RUMORS.removeCategory("WHALES_CROSSING") end
end

-- The whales of a pod still swimming.
function WHALES.podAlive(pod)
    local out = {}
    for _, w in ipairs((pod and pod.whales) or {}) do
        if RT.valid(w.body) then out[#out + 1] = w end
    end
    return out
end

-- ── Songs ──────────────────────────────────────────────────────────────────

-- One song from whale `w`, heard by a ship `d` away, played the way the GM's `sound` setting says (`pitch`, on
-- clients only: default the whale's own voice).
function WHALES.sing(w, d, pitch)
    local mode = cfg("sound")
    if mode == "off" or not RT.sound_enabled then return false end
    local id = WHALES.SONGS[irandom(1, #WHALES.SONGS)]
    local entry = RT.SOUNDS[id]
    local volume = math.floor(30 + 70 * (1 - math.min(1, d / cfg("song_range"))))
    local played
    if mode == "client" then
        -- An sfx entity with no position plays once on every connected screen, at this volume and the whale's pitch.
        local s = createEntity()
        s.components.sfx = {sound = entry.file, volume = volume, pitch = pitch or w.pitch}
        RT.after(entry.seconds + 5, function() if s:isValid() then s:destroy() end end, "whale_song_cleanup")
        played = true
    else
        played = RT.sound(id, {skip_if_busy = true})   -- the server's speakers; skipped if another cue is playing
    end
    if played then
        WHALES.sung[#WHALES.sung + 1] = {mode = mode, id = id, file = entry.file, at = getScenarioTime(),
            volume = volume, whale = w.body}
    end
    return played
end

-- ── Going round things ────────────────────────────────────────────────────
-- A whale's body is a sensor, and the engine's asteroids and mines go off when anything touches them (an asteroid:
-- 35 damage and gone; a mine: 160), so a pod swimming straight through a rock field died (playtest 2026-12-28). So a
-- whale looks ahead: every `every` seconds it lists the hazards near it (asteroids, mines, planets, gravity wells that
-- hurt, stations) and, of the headings fanned out from the one it wants, takes the nearest that is clear for
-- `look` ahead (at least look_min, or look_turns turning circles at its speed), turning faster while it goes round;
-- if none is clear it takes the one clear the furthest and slows. GM switch: World Plugins -> Whales -> "Avoid rocks".
WHALES.AVOID = {
    every = 0.5,          -- seconds between looks
    margin = 400,         -- clearance past the hazard's own radius and the whale's
    look_min = 1500,      -- look this far ahead at least...
    look_turns = 2.5,     -- ...or this many turning radii (speed / turn rate)
    fan = 15,             -- headings tried: the wanted one, then this many degrees either side, and so on...
    max_off = 165,        -- ...out to this far round
    turn_boost = 2,       -- turn rate while going round something
    slow_below = 0.5,     -- clear for less than this share of the look-ahead: slow down, to a third at worst
    station_margin = 600, -- stations: a whale keeps this far off their hull
    squeeze_look = 0.5,   -- squeezing (nothing open with the margin): look this share as far...
    squeeze_speed = 0.5,  -- ...and swim at this share of its speed (a third at worst)
    sharp_turn = 45,      -- a turn sharper than this (degrees)...
    sharp_speed = 0.5,    -- ...is swum at this share of its speed (a tighter circle)
}

-- The hazards within r of (x, y): {x, y, r} with r the distance the whale's centre must keep from theirs to stay
-- clear of touching (their radius and the whale's own; the margin is added when a heading is checked).
function WHALES.hazards(x, y, r, own)
    local out = {}
    for _, o in ipairs(getObjectsInRadius(x, y, r)) do
        local c = o.components
        local hr
        local phys = c.physics
        local size = phys and tonumber(phys.size) or nil   -- (a rectangle's size is a table: not a hazard we know)
        if c.explode_on_touch or c.delayed_explode_on_touch then
            hr = size or (c.explode_on_touch and c.explode_on_touch.blast_range) or 300
        elseif c.planet_render then
            hr = math.max(size or 0, tonumber(c.planet_render.size) or 0)
        elseif c.gravity and (tonumber(c.gravity.damage) or 0) > 0 then
            hr = (tonumber(c.gravity.range) or 5000) * 0.5
        elseif size and isObjectType(o, "SpaceStation") then
            hr = size + WHALES.AVOID.station_margin
        end
        if hr then
            local ox, oy = o:getPosition()
            out[#out + 1] = {x = ox, y = oy, r = hr + own}
        end
    end
    return out
end

-- How far a whale at (x, y) can swim on heading h (degrees) before it comes within `pad` of touching one of the
-- hazards, up to `look`. One it is already that close to only counts while the heading takes it closer (so it can
-- slide out along the edge instead of turning away and back at a corner).
function WHALES.clearAlong(x, y, h, look, hazards, pad)
    local c, s = math.cos(math.rad(h)), math.sin(math.rad(h))
    local best = look
    pad = pad or WHALES.AVOID.margin
    for _, z in ipairs(hazards) do
        local dx, dy = z.x - x, z.y - y
        local along = dx * c + dy * s
        if along > 0 then
            local r = z.r + pad
            local perp = math.abs(-dx * s + dy * c)
            local d2 = dx * dx + dy * dy
            if d2 < r * r then
                if perp < math.sqrt(d2) * 0.97 then return 0 end
            elseif perp < r then
                local hit = along - math.sqrt(r * r - perp * perp)
                if hit < best then best = math.max(0, hit) end
            end
        end
    end
    return best
end

-- The turn from heading h onto `target` at speed v and turn rate `turn`, in quarter seconds: true if it comes within
-- `pad` of touching a hazard on the way (a sharp turn sweeps an arc the straight look never checked: playtest test
-- 2026-12-28, a whale turning 120 degrees in a belt clipped a rock); else where the turn ends.
function WHALES.turnHits(x, y, h, target, v, turn, hazards, pad)
    local dt = 0.25
    local left = _turnToward(h, target)
    for _ = 1, 48 do
        if math.abs(left) <= 1 then break end
        local step = math.max(-turn * dt, math.min(turn * dt, left))
        h, left = h + step, left - step
        x, y = _ahead(x, y, h, v * dt)
        for _, z in ipairs(hazards) do
            local r = z.r + pad
            if (z.x - x) ^ 2 + (z.y - y) ^ 2 < r * r then return true end
        end
    end
    return false, x, y
end

-- The heading to swim and a speed factor, given the heading it wants. Looks again every AVOID.every seconds.
-- First with the full margin; where nothing is open with it (a dense belt like the Gauntlet's reads as a solid wall
-- 2U thick per rock) it squeezes: no margin, a shorter look, slower, looking twice as often.
local function _avoid(w, want, speed, turn, now)
    local A = WHALES.AVOID
    if not cfg("avoid") then w.avoiding, w.squeezing = nil, nil; return want, 1, turn end
    local look = math.max(A.look_min, A.look_turns * speed / math.rad(turn))
    if not w._look_at or now >= w._look_at then
        local own = w.size * 40
        w._hazards = WHALES.hazards(w.x, w.y, look + 3000, own)
        w.avoiding, w.squeezing = nil, nil
        local off_best, f = 0, 1
        if #w._hazards > 0 then
            -- Once it starts round one way it keeps to that side until the way it wants is clear again (a whale that
            -- tried both sides each look circled in front of a wall of rocks); the other side only when its own has
            -- nothing open.
            local side = w._avoid_side or ((_turnToward(want, w.heading) >= 0) and 1 or -1)
            local function pass(pad, reach)
                local best_off, best_clear = 0, -1
                local function try(sgn, off)
                    -- The turn onto it first (slowed for a sharp one, as it will swim it), then the line from there.
                    local h = want + sgn * off
                    local v = speed * ((math.abs(_turnToward(w.heading, h)) > A.sharp_turn) and A.sharp_speed or 1)
                    local hit, tx, ty = WHALES.turnHits(w.x, w.y, w.heading, h, v, turn * A.turn_boost, w._hazards,
                        pad * 0.5)
                    local clear = hit and 0 or WHALES.clearAlong(tx, ty, h, reach, w._hazards, pad)
                    if clear > best_clear then best_off, best_clear = sgn * off, clear end
                    return clear >= reach
                end
                if try(1, 0) then return 0, reach, true end
                for _, sgn in ipairs({side, -side}) do
                    local off = A.fan
                    while off <= A.max_off do
                        if try(sgn, off) then return sgn * off, reach, true end
                        off = off + A.fan
                    end
                end
                return best_off, best_clear, false
            end
            local clear, found
            off_best, clear, found = pass(A.margin, look)
            if found then
                if clear < look * A.slow_below then f = math.max(1 / 3, clear / (look * A.slow_below)) end
            else
                local reach = math.max(own * 3, look * A.squeeze_look)
                off_best, clear, found = pass(0, reach)
                w.squeezing = true
                f = found and A.squeeze_speed or math.max(1 / 3, A.squeeze_speed * clear / reach)
            end
            if off_best ~= 0 then w.avoiding = true; w._avoid_side = off_best > 0 and 1 or -1 else w._avoid_side = nil end
            if math.abs(_turnToward(w.heading, want + off_best)) > A.sharp_turn then f = math.min(f, A.sharp_speed) end
        else
            w._avoid_side = nil
        end
        w._look_at = now + (w.squeezing and A.every / 2 or A.every)
        w._avoid_off, w._avoid_f = off_best, f
    end
    local off = w._avoid_off or 0
    return want + off, w._avoid_f or 1, (w._hazards and #w._hazards > 0) and turn * A.turn_boost or turn
end

-- ── The hunt (grudge temper: WHALES.SONIC, WHALES.RAM) ──────────────────────

-- A ship a whale may hunt: held a grudge against, and not a launch riding its carrier's clamp. A launch shares its
-- carrier's record, so its grudge too, and sits where the carrier is: aboard, it won the nearest-ship tie, and the
-- whale sang at and rammed the hidden Finch until it died, lost, before the Magpie (playtest 2026-12-30: the rebuilt
-- Magpie then had no Finch). Aboard, the carrier is the quarry; flying, a launch is fair game.
function WHALES.huntable(p)
    if not RT.valid(p) or not WHALES.grudge(p) then return false end
    return not (RT.isCraft(p) and RT.SHUTTLE.isAboard(p))
end

-- The ship adult whale w is hunting: kept while it's within RAM.chase song ranges and still huntable, else the
-- nearest huntable ship within song range (looked for once a second). nil when peaceful, for a calf, or none.
local function _quarry(w, now)
    if cfg("temper") ~= "grudge" or (w.size or 10) < 10 then w.quarry, w.attack = nil, nil; return nil end
    local range = cfg("song_range")
    local q = w.quarry
    if q and WHALES.huntable(q) then
        local qx, qy = q:getPosition()
        if _dist(w.x, w.y, qx, qy) <= range * WHALES.RAM.chase then return q end
    end
    w.quarry, w.attack = nil, nil
    if (w._quarry_look or 0) > now then return nil end
    w._quarry_look = now + 1
    local best, bd = nil, range
    for _, p in ipairs(RT.players) do
        if WHALES.huntable(p) then
            local px, py = p:getPosition()
            local pd = _dist(w.x, w.y, px, py)
            if pd <= bd then best, bd = p, pd end
        end
    end
    w.quarry = best
    return best
end

-- Shields down, or every segment at RAM.shields_below of its max or less.
function WHALES.shieldsLow(ship)
    local ok, low = pcall(function()
        if not ship:getShieldsActive() then return true end
        for i = 0, ship:getShieldCount() - 1 do
            local m = ship:getShieldMax(i)
            if m > 0 and ship:getShieldLevel(i) > m * WHALES.RAM.shields_below then return false end
        end
        return true
    end)
    return ok and low
end

-- One sonic pulse from w at `ship`: SONIC.emp EMP damage on every shield segment, each hit from that segment's
-- side (the engine picks the segment by where a hit comes from), a crackle round the ship, and the song, lower.
function WHALES.pulse(w, ship, d)
    local S = WHALES.SONIC
    local sx, sy = ship:getPosition()
    local rot = ship:getRotation()
    local n = 1
    pcall(function() n = math.max(1, ship:getShieldCount()) end)
    for i = 0, n - 1 do
        local a = math.rad(rot + i * 360 / n)
        applyDamageToEntity(ship, S.emp, {type = "emp", instigator = w.body,
            x = sx + math.cos(a) * 100, y = sy + math.sin(a) * 100})
    end
    pcall(function() ElectricExplosionEffect():setPosition(sx, sy):setSize(S.effect_size):setOnRadar(true) end)
    -- (No advice about shields: the user, 2026-12-30.)
    if not w.pulses then
        WHALES.popup(ship, "Science sensors show the whale songs have changed and are now targeted at us.")
    end
    w.pulses = (w.pulses or 0) + 1
    WHALES.sing(w, d, S.pitch)
end

-- One frame of w hunting q: close in and circle singing, then (shields low) ram, swim on through, come round.
local function _hunt(w, q, delta, now)
    local R, S = WHALES.RAM, WHALES.SONIC
    local qx, qy = q:getPosition()
    local d = _dist(w.x, w.y, qx, qy)
    local to = _angle(w.x, w.y, qx, qy)
    local a = w.attack
    if not a then a = {state = "close", next_pulse = now + 1, ram_ready = now}; w.attack = a end
    local want, speed, turn, period, avoid = to, w.startle_speed, w.turn_rate * 3, w.flap_period * 0.5, true
    if a.state == "ram" then
        speed, turn, period, avoid = R.speed, R.turn, w.flap_period * 0.25, false
        if d <= R.contact then
            applyDamageToEntity(q, R.damage, {type = "kinetic", instigator = w.body, x = w.x, y = w.y})
            w.rams = (w.rams or 0) + 1   -- (nothing logged: a ram is obvious when it happens, the user, 2026-12-30)
            RT.emit("whale_ram", {ship = q:getCallSign()}, "low")
            a.state, a.until_t = "through", now + R.recover
        elseif now >= a.until_t then
            a.state, a.until_t = "through", now + R.recover
        end
    elseif a.state == "through" then
        want = w.heading                         -- on past it, then round again
        if now >= a.until_t then a.state, a.ram_ready = "close", now + R.cooldown end
    else
        if d < S.standoff then want = to + 90 end   -- (circles it)
        if d <= S.range and now >= a.next_pulse then
            WHALES.pulse(w, q, d)
            a.next_pulse = now + S.every
            a.sung = (a.sung or 0) + 1
        end
        local need = (a.rams or 0) == 0 and R.pulses_first or R.pulses_between
        if now >= a.ram_ready and (a.sung or 0) >= need and d <= S.range * 1.5 and WHALES.shieldsLow(q) then
            a.state, a.until_t, a.sung = "ram", now + R.max_secs, 0
            a.rams = (a.rams or 0) + 1   -- (charges begun: the next one needs only pulses_between)
            WHALES.popup(q, "Science sensors show the whale has stopped singing. It is coming straight at us.")
        end
    end
    if avoid then
        local f
        want, f, turn = _avoid(w, want, speed, turn, now)
        speed = speed * f
    end
    local step = turn * delta
    w.heading = (w.heading + math.max(-step, math.min(step, _turnToward(w.heading, want)))) % 360
    w.x, w.y = _ahead(w.x, w.y, w.heading, speed * delta)
    w.period = period
end

-- ── Each frame ────────────────────────────────────────────────────────────

local function _steer(w, delta, now)
    local x, y = w.x, w.y
    local ship, d = RT.nearestPlayer(x, y)
    local q = _quarry(w, now)
    if q then
        _hunt(w, q, delta, now)
        return nil, ship, d
    end
    local speed, period, turn = w.speed, w.flap_period, w.turn_rate
    local want
    local hurt = w.hurt_until and now < w.hurt_until
    if hurt or (ship and d < w.startle_range) then
        -- Away from whoever hurt it (while it can still see them), else from the nearest ship.
        local from = (hurt and RT.valid(w.hurt_by)) and w.hurt_by or ship
        if not hurt and ship then w.startled_by, w.startled_at = ship, now end   -- (a ship came too close: The Crossing)
        if from then
            local sx, sy = from:getPosition()
            want = _angle(sx, sy, x, y)
        else
            want = w.heading
        end
        speed, period, turn = w.startle_speed, w.flap_period * 0.5, w.turn_rate * 3
    elseif w.mode == "travel" then
        local target = w.route[w.leg]
        if _dist(x, y, target[1], target[2]) < 1.5 * U then
            w.leg = w.leg + 1
            if not w.route[w.leg] then return "done", ship, d end
            target = w.route[w.leg]
        end
        want = _angle(x, y, target[1], target[2])
    elseif w.leave_at and now >= w.leave_at then
        -- Time to move on: out the way it is facing, and gone 40U away.
        w.mode, w.leg = "travel", 1
        w.route = {{_ahead(x, y, w.heading, 40 * U)}}
        want = w.heading
    elseif _dist(x, y, w.home_x, w.home_y) > w.home_radius then
        want = _angle(x, y, w.home_x, w.home_y)
    else
        w.wander_timer = w.wander_timer - delta
        if w.wander_timer <= 0 then
            w.wander_timer = random(15, 40)
            w.wander = w.heading + random(-60, 60)
        end
        want = w.wander
    end
    local f
    want, f, turn = _avoid(w, want, speed, turn, now)
    speed = speed * f
    local step = turn * delta
    w.heading = (w.heading + math.max(-step, math.min(step, _turnToward(w.heading, want)))) % 360
    w.x, w.y = _ahead(x, y, w.heading, speed * delta)
    w.period = period
    return nil, ship, d
end

-- Moved by the GM? The GM screen can select and drag the body or any of its pose entities (anything with a position
-- is selectable there; the user, 2026-12-21: a drag was undone at once). Where they put it becomes the whale's place,
-- and a lingering whale's new home; a travelling one swims on to its route from there. Returns true if it moved.
WHALES.MOVED_U = 5
function WHALES.followGM(w)
    local x, y = w.body:getPosition()
    if _dist(x, y, w.x, w.y) <= WHALES.MOVED_U then x, y = FLIPBOOK.movedTo(w.book) end
    if not x then return false end
    w.x, w.y = x, y
    if w.mode == "wander" then w.home_x, w.home_y = x, y end
    return true
end

function WHALES.tick(delta, now)
    for i = #WHALES.list, 1, -1 do
        local w = WHALES.list[i]
        if not RT.valid(w.body) then
            _remove(i)
        else
            -- What it took since the last frame, and from whom (WHALES.noteDamage: a grudge, or a warning).
            local hull = w.body.components.hull and w.body.components.hull.current
            if hull then
                if w.hull_seen and hull < w.hull_seen then WHALES.noteDamage(w, w.hit_by, w.hull_seen - hull) end
                w.hull_seen = hull
            end
            WHALES.followGM(w)
            local done, ship, d = _steer(w, delta, now)
            if done then
                _remove(i)
            else
                w.body:setPosition(w.x, w.y)
                w.body:setRotation(w.heading)
                FLIPBOOK.place(w.book, w.x, w.y, w.heading)
                _depth(w, delta)
                FLIPBOOK.setHeight(w.book, w.z)
                FLIPBOOK.advance(w.book, delta, w.period)
                -- The pod's ambergris, let go once a crew is near enough to hear it (WHALES.AMBERGRIS).
                if w.ambergris and w.pod and ship and d <= cfg("song_range")
                    and now - (w.pod.started or now) >= WHALES.AMBERGRIS.after then
                    WHALES.dropAmbergris(w)
                end
                -- Sing soon after a ship comes near, then every so often while it stays.
                if ship and d <= cfg("song_range") then
                    w.song_timer = w.song_timer - delta
                    if w.song_timer <= 0 and now >= _quiet_until then
                        -- Every song is logged, played or not (the GM may have songs off): what a ship's sensors heard.
                        WHALES.heard[#WHALES.heard + 1] = {whale = w.body, at = now, ship = ship, d = d}
                        WHALES.sing(w, d)
                        w.song_timer = random(20, 35)
                        _quiet_until = now + 10
                    end
                else
                    w.song_timer = math.min(w.song_timer, 2)
                end
            end
        end
    end
    -- A pod is over when its last whale is.
    for i = #WHALES.pods, 1, -1 do
        local left = 0
        for _, w in ipairs(WHALES.pods[i].whales) do if RT.valid(w.body) then left = left + 1 end end
        if left == 0 then
            if WHALES.pods[i].rumor and RUMORS and RUMORS.removeCategory then RUMORS.removeCategory(WHALES.RUMOR) end
            table.remove(WHALES.pods, i)
        end
    end
end

-- Whales on their own (on by default since 2026-12-22, the user: "some rogue whales crossing space and a migration
-- every now and then"; the GM's "On their own" switches both off):
--   a rogue: every `ambient_secs`, with `ambient_chance`, a lone whale passes a ship in quiet space (danger 0)
--   a migration: every `migration_secs`, with `migration_chance`, and only while no other pod is out, a pod crosses
--     past a ship in quiet space (so a crew sees it), or along one of WHALES.ROUTES if none is; the ports talk of it
--     while it swims (rumor category WHALES.RUMOR, gone with the pod)
WHALES.RUMOR = "WHALES_CROSSING"
local _next_pod = nil

local function _quietShips()
    local ships = {}
    for _, p in ipairs(RT.players) do
        if RT.valid(p) and not (RT.isCraft and RT.isCraft(p)) then
            local x, y = p:getPosition()
            local reg = VERSE and VERSE.regionAt and VERSE.regionAt(x, y)
            if not reg or (reg.danger or 0) == 0 then ships[#ships + 1] = p end
        end
    end
    return ships
end

-- A migration of the whales' own choosing (also the GM's way to test one: World Plugins -> Whales -> Migration...).
function WHALES.ambientMigration()
    local ships = _quietShips()
    local pod, where
    if #ships > 0 then
        local p = ships[irandom(1, #ships)]
        local x, y = p:getPosition()
        local reg = VERSE and VERSE.regionAt and VERSE.regionAt(x, y)
        pod = WHALES.migratePast(p, {label = "A crossing"})
        where = "near " .. ((reg and reg.name ~= "open space") and reg.name or ("sector " .. tostring(getSectorName(x, y))))
    else
        local r = WHALES.ROUTES[irandom(1, #WHALES.ROUTES)]
        pod = WHALES.migrateRoute(r.label, {label = "A crossing"})
        where = "from beyond " .. r.from .. " toward " .. r.to
    end
    if pod and RUMORS and RUMORS.add then
        pod.rumor = true   -- (the rumor goes when the pod does: WHALES.tick, removePod, removeAll)
        RUMORS.removeCategory(WHALES.RUMOR)
        RUMORS.add{text = "Haulers say there's a pod of leviathans crossing " .. where .. ". Nobody saw this one "
            .. "coming either. Nobody ever does.", priority = 3, category = WHALES.RUMOR}
    end
    return pod
end

-- A wait for the next one: the average setting times a random 0.5..1.5.
local function _wait(key) return cfg(key) * random(0.5, 1.5) end

local function _ambient(now)
    if not cfg("ambient") then _next_ambient, _next_pod = nil, nil; return end
    -- (a shorter average set later applies at once: the next one is never further off than the longest wait it allows)
    _next_ambient = math.min(_next_ambient or now + _wait("ambient_secs"), now + 1.5 * cfg("ambient_secs"))
    _next_pod = math.min(_next_pod or now + _wait("migration_secs"), now + 1.5 * cfg("migration_secs"))
    if now >= _next_ambient then
        _next_ambient = now + _wait("ambient_secs")
        if random(0, 1) < cfg("ambient_chance") then
            local ships = _quietShips()
            if #ships > 0 then WHALES.passing(ships[irandom(1, #ships)]) end
        end
    end
    if now >= _next_pod then
        _next_pod = now + _wait("migration_secs")
        if #WHALES.pods == 0 and random(0, 1) < cfg("migration_chance") then WHALES.ambientMigration() end
    end
end

-- ── The plugin ──────────────────────────────────────────────────────────────

function _P.update(st, delta, now)
    WHALES.tick(delta, now)
    _ambient(now)
end

function _P.cleanup(st)
    WHALES.removeAll()
    _next_ambient, _next_pod = nil, nil
    if RUMORS and RUMORS.removeCategory then RUMORS.removeCategory(WHALES.RUMOR) end
end

-- The ship the GM's buttons act on: a player ship selected on the map, else the campaign's ship.
local function _gmShip()
    for _, obj in ipairs(getGMSelection() or {}) do
        local p = RT.playerShip(obj)
        if p then return p end
    end
    local p = RT.players[1]
    if RT.valid(p) then return p end
end

local SOUND_LABEL = {server = "server speakers", client = "every client", off = "off"}
local SOUND_NEXT = {server = "client", client = "off", off = "server"}
local DEPTH_LABEL = {random = "above and below the plane", above = "above the plane", below = "below the plane",
    level = "on the plane"}
local ADULTS = {2, 4, 6, 8}
local CALVES = {0, 1, 2, 3}
local SPEEDS = {100, 150, 250, 400}
local LINGER = {300, 600, 1200, 0}
local function _cycle(list, cur)
    for i, v in ipairs(list) do if v == cur then return list[i % #list + 1] end end
    return list[1]
end

function WHALES.statusText()
    local lines = {string.format("WHALES: %d swimming, %d migration(s). Songs: %s. Rogues and migrations on their own: %s. "
        .. "Depth: %s.", #WHALES.list, #WHALES.pods, SOUND_LABEL[cfg("sound")] or cfg("sound"),
        cfg("ambient") and "on" or "off", DEPTH_LABEL[cfg("depth")] or cfg("depth"))}
    for _, pod in ipairs(WHALES.pods) do
        local left = 0
        for _, w in ipairs(pod.whales) do if RT.valid(w.body) then left = left + 1 end end
        lines[#lines + 1] = string.format("  %s: %d whale(s), %d min under way.", pod.label, left,
            math.floor((getScenarioTime() - pod.started) / 60))
    end
    for _, w in ipairs(WHALES.list) do
        if not w.pod then
            local reg = VERSE and VERSE.regionAt and VERSE.regionAt(w.x, w.y)
            lines[#lines + 1] = string.format("  %s: %s, in %s, %s%s.", w.label,
                w.mode == "travel" and "passing through" or "lingering", reg and reg.name or "open space",
                math.abs(w.z) < 1 and "on the plane" or string.format("%.0f m %s", math.abs(w.z), w.z > 0 and "up" or "down"),
                w.avoiding and ", going round something" or "")
        end
    end
    lines[#lines + 1] = "Temper: " .. cfg("temper") .. (cfg("temper") == "grudge"
        and " (a ship that clearly attacks whales is hunted by them from then on)." or " (whales only ever flee).")
    -- One line per grudge, under the ship whose record holds it: not again for its launch, which shares it (playtest
    -- 2026-12-30: a second line with no name, the Finch in the clamp, its callsign blanked). A whale hunting the
    -- launch out flying counts as hunting the ship.
    for _, p in ipairs(RT.players) do
        local g = RT.valid(p) and not RT.isCraft(p) and WHALES.grudge(p)
        if g then
            local hunters = 0
            for _, w in ipairs(WHALES.list) do
                local q = w.quarry
                if q == p or (RT.valid(q) and RT.carrierOf(q) == p) then hunters = hunters + 1 end
            end
            lines[#lines + 1] = string.format("  Grudge against %s (%s a whale)%s.", p:getCallSign(),
                g.why == "killed" and "killed" or "hurt", hunters > 0 and string.format(": %d hunting it now", hunters) or "")
        end
    end
    lines[#lines + 1] = "Client songs need the client zip (scripts/ragtag/sfx/) on every bridge PC; whales need its models/ folder."
    return table.concat(lines, "\n")
end

local function _need(ship)
    if ship then return true end
    addGMMessage("No player ship to send a whale to.")
end

local function _migrationMenu(add, back)
    clearGMFunctions()
    add("← Back to Whales", back)
    local again = function() _migrationMenu(add, back) end
    add("Adults: " .. cfg("adults"), function() WORLD.set(ID, "adults", _cycle(ADULTS, cfg("adults"))); again() end)
    add("Calves: " .. cfg("calves"), function() WORLD.set(ID, "calves", _cycle(CALVES, cfg("calves"))); again() end)
    add(string.format("Speed: %.2fU/s", cfg("migration_speed") / U), function()
        WORLD.set(ID, "migration_speed", _cycle(SPEEDS, cfg("migration_speed"))); again()
    end)
    add("As if on its own", function()   -- what an ambient migration does: past a ship in quiet space, a rumor
        local pod = WHALES.ambientMigration()
        addGMMessage(pod and string.format("A crossing of %d whales, as the whales choose them; the ports talk of it.", #pod.whales)
            or "No migration: no route found.")
    end)
    add("Past the ship", function()
        local p = _gmShip()
        if _need(p) then
            local pod = WHALES.migratePast(p)
            addGMMessage(string.format("A migration of %d whales will cross %s's position, 40U each way.",
                #pod.whales, p:getCallSign()))
        end
    end)
    for _, r in ipairs(WHALES.ROUTES) do
        local route = r
        add(route.label, function()
            local pod = WHALES.migrateRoute(route.label)
            if pod then
                local a, b = WHALES.routeEnds(route.from, route.to)
                addGMMessage(string.format("A migration of %d whales sets out from beyond %s for %s, about %dU, %d minutes.",
                    #pod.whales, route.from, route.to, math.floor(_dist(a[1], a[2], b[1], b[2]) / U),
                    math.floor(_dist(a[1], a[2], b[1], b[2]) / cfg("migration_speed") / 60)))
            else
                addGMMessage("That route names a region the universe no longer has.")
            end
        end)
    end
end

function _P.gmMenu(add, showSelf)
    add("Whale status", function() addGMMessage(WHALES.statusText()) end)
    add("Whale by ship", function()
        local p = _gmShip()
        if _need(p) then
            WHALES.demo(p)
            addGMMessage(string.format("A whale %.1fU ahead of %s, crossing its bow (on the main screen now).",
                WHALES.DEMO_U, p:getCallSign()))
        end
    end)
    add("Whale near ship", function()
        local p = _gmShip()
        if _need(p) then
            local x, y = p:getPosition()
            local wx, wy = _ahead(x, y, random(0, 360), 6 * U)
            WHALES.lone{x = wx, y = wy}
            local l = cfg("linger")
            addGMMessage(string.format("A whale 6U from %s%s.", p:getCallSign(),
                l > 0 and string.format(", staying about %d minutes", math.floor(l / 60)) or ", staying until removed"))
        end
    end)
    add("Whale passing ship", function()
        local p = _gmShip()
        if _need(p) then
            WHALES.passing(p)
            addGMMessage("A whale will cross " .. p:getCallSign() .. "'s position about 3U off, coming from 20U away.")
        end
    end)
    add("Migration...", function() _migrationMenu(add, showSelf) end)
    add("Songs: " .. (cfg("sound") == "server" and "server" or cfg("sound")), function()
        WORLD.set(ID, "sound", SOUND_NEXT[cfg("sound")] or "server"); showSelf()
    end)
    local l = cfg("linger")
    add("Linger: " .. (l > 0 and (math.floor(l / 60) .. " min") or "always"), function()
        WORLD.set(ID, "linger", _cycle(LINGER, cfg("linger"))); showSelf()
    end)
    add("On their own: " .. (cfg("ambient") and "ON" or "OFF"), function()
        WORLD.set(ID, "ambient", not cfg("ambient")); showSelf()
    end)
    add("Avoid rocks: " .. (cfg("avoid") and "ON" or "OFF"), function()
        WORLD.set(ID, "avoid", not cfg("avoid")); showSelf()
    end)
    add("Depth: " .. cfg("depth"), function()   -- whales already out swim into the new band
        WORLD.set(ID, "depth", _cycle(WHALES.DEPTHS, cfg("depth")))
        addGMMessage("Whales swim " .. DEPTH_LABEL[cfg("depth")] .. " (only the 3D views show it; whales out now "
            .. "rise or dive into it).")
        showSelf()
    end)
    add("Temper: " .. cfg("temper"), function()
        WORLD.set(ID, "temper", _cycle(WHALES.TEMPERS, cfg("temper")))
        addGMMessage(cfg("temper") == "grudge"
            and "Grudge: a ship that clearly attacks whales is hunted by every adult whale that comes near it from then "
                .. "on (sonic pulses on its shields, then rams), every session, until you forgive it."
            or "Peaceful: whales only ever flee. Grudges are kept for if you switch back.")
        showSelf()
    end)
    add("Forgive ship", function()
        local p = _gmShip()
        if _need(p) then
            addGMMessage(WHALES.forgive(p) and ("The whales have forgiven " .. p:getCallSign() .. ".")
                or ("The whales hold no grudge against " .. p:getCallSign() .. "."))
        end
    end)
    add("Remove all whales", function()
        local n = #WHALES.list
        WHALES.removeAll()
        addGMMessage(string.format("Removed %d whale(s).", n))
    end)
end

-- ── The Science database: Fauna -> Space leviathans ────────────────────────
-- What every spacer knows about the whales (the user, 2026-12-21: pods that cross the Drift now and then, and lone
-- rogues seen without their pod, nobody knows why). A top-level Fauna section, there from the start; its numbers come
-- from the whales' own settings. Picture: tools/make_space_whale.py --portrait.
WHALES.DB_SECTION, WHALES.DB_ENTRY = "fauna", "fauna_leviathan"
WHALES.PORTRAIT = "ragtag/img/fauna/leviathan.png"

function WHALES.dbText()
    local near = WHALES.TRAITS.startle_range / U
    local song = cfg("song_range") / U
    return table.concat({
        "Vast, slow animals about a unit long from nose to flukes: the only large creatures known to live in open "
            .. "space. Spacers call them space whales. Nobody knows what they eat, how they cross the dark between "
            .. "stars, or how long they live. They carry no weapons and show no fear of ships, only a wariness: come "
            .. string.format("within %s units and they turn away and swim off faster. Hurt one and it flees whoever ",
                (near % 1 == 0) and string.format("%d", near) or string.format("%.1f", near))
            .. "hurt it. They keep to no plane: one may pass far above a ship or deep below it, rising and diving as it "
            .. "swims. Old spacers say a leviathan never forgets a ship that hurt one, and that the rest of its kind "
            .. "hear of it.",
        "",
        "MIGRATIONS",
        "Now and then, with no pattern anyone has pinned down, a pod of leviathans crosses the Drift: a handful of "
            .. "adults, their calves swimming close beside "
            .. "them. They come up out of the Deep Shroud and swim on through the settled regions as if the lanes and "
            .. "the ports were not there, and they are gone beyond the far side within days. Old spacers keep tallies "
            .. "of the crossings and swear the pods keep to the same old roads: down through Vesper Drift to the "
            .. "Cinder Fields, in along the Rim toward the Arbiter Line, past Saint Brennan's to the Gauntlet. Nobody "
            .. "has followed one home. Those who follow a pod for a while are sometimes lucky: a pod leaves a single "
            .. string.format("lump of ambergris in its wake, waxy and sweet-smelling, worth %d credits to any "
            .. "perfumer.", WHALES.AMBERGRIS.credits),
        "",
        "SONG",
        string.format("They sing: long gliding calls a ship's sensors pick up %d units away, and some crews swear "
            .. "they feel them in the hull. Survey crews think the tones that haunt the Deep Shroud, the ones that "
            .. "aren't quite noise, are leviathans singing beyond the reach of any chart.", song),
        "",
        "ROGUES",
        "Now and then a lone leviathan is seen in the Drift with no pod anywhere near: lingering by a port for a day, "
            .. "drifting across a freight lane, or passing a ship and swimming on. Nobody knows why. Some say they are "
            .. "old ones left behind, some that they scout the road ahead of a crossing, some that they are simply "
            .. "lost. A rogue is no more dangerous than a pod, and it leaves as quietly as it came.",
        "",
        "BELONGING",
        "Leviathans belong to no one and fight no one. The Concord has talked for years of protecting them, and "
            .. "nothing has come of it. In places the Concord does not reach there is a quiet trade in leviathan oil "
            .. "and bone.",
    }, "\n")
end

WHALES.DB_KV = {
    ["Also called"] = "Space whales",
    ["Length"] = "About 1 unit",
    ["Seen"] = "In pods, or alone",
    ["Armament"] = "None",
    ["Allegiance"] = "None (Wildlife)",
}

-- Added at every build of the database, once (SCIDB.addSection / addEntryOnce do nothing the second time).
local function _dbSync()
    if not (SCIDB and SCIDB.addSection and SCIDB.addEntryOnce) then return end
    SCIDB.addSection(WHALES.DB_SECTION, "Fauna",
        "Living things of the Drift: what spacers have seen, and what they tell each other about it.")
    local e = SCIDB.addEntryOnce(WHALES.DB_ENTRY, WHALES.DB_SECTION, "Space leviathans", WHALES.dbText(), WHALES.DB_KV)
    if e then pcall(function() e:setImage(WHALES.PORTRAIT) end) end
end
if SCIDB and SCIDB.onSync then SCIDB.onSync(_dbSync) end

WORLD.register(_P)
