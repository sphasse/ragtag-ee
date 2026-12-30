-- ee/ragtag/missions/fragments.lua
-- The Twelve Fragments: a long-running side mission, standalone (nothing to do with the Hollow or the Pale Sun).
-- Twelve fragments of an alien machine lie scattered round the Drift; seated in a dormant hub off the Vesper Drift
-- belt and answered with the phrase their glyphs spell, they open a gate. Flying through ends the session.
-- GM guide: docs/GM_FRAGMENTS_MISSION.md. Plan: scenarios/sandbox/plan.md, "The Twelve Fragments".
--
-- Structure: init -> scatter -> lisk -> hunt -> gate -> done ("through")
--   scatter  from the first session: the campaign draws 8 spots from M.SPOTS' early pool and 3 from the late one,
--            and deals the twelve places of the phrase among them and Professor Lisk (fragments_layout). Every
--            spot and the hub is an anomaly: a weak pull and a faint ring on radar (the engine's gravity
--            component). The early eight lie in theirs as "Unknown Salvage": a scan shows an ancient artifact,
--            and only then does flying into it take it aboard. Chance only: seed rumors name regions.
--   lisk     once the Road to Ostia is won: Professor Teodora Lisk at Ostia Highport (a hook rumor; her hail
--            if the crew holds a fragment). Docked, with a fragment to show her: the breakthrough.
--   hunt     the hub is marked and wakes; the late three appear; Lisk's own fragment is aboard; her coupler
--            (missions/fragments/coupler.lua) gives Engineering the hub's buttons within REACH; her Lexicon is in
--            the database. Relay presents a fragment, Engineering powers the socket (SOCKET_SECS), it is seated;
--            each seated piece earns one look: Power the hub fires a guide beam at the nearest piece still out
--            there for GUIDE_SECS, with a wedge on every map that narrows as more are seated.
--   gate     twelve seated: Relay speaks the phrase (twelve words in order, a few on offer each step, no hint
--            which was wrong), Engineering opens the gate (GATE_SECS of heavy drain), the crew flies in.
--   done     "through": the ending; M.endGame (victory) after END_DELAY.
-- The glyphs, the phrase and the word list: missions/fragments/data.lua (tools/make_glyphs.py).

require("ragtag/missions/fragments/data.lua")      -- FRAGDATA: the phrase, the glyph images, the word list
require("ragtag/missions/fragments/coupler.lua")   -- Lisk's resonance coupler (a gift upgrade)

local M = {}
M.id             = "fragments"
M.name           = "Twelve Fragments"   -- the GM's Missions list fits 18 characters with its mark
M.summary        = "Twelve fragments of an alien machine lie in faint gravitational anomalies round the Drift. Found "
    .. "by chance before the Road to Ostia, then with Professor Lisk's help; seated in the hub off Vesper and "
    .. "answered with the phrase their glyphs spell, they open a gate."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true
M.report_quiet   = {"scatter", "lisk"}   -- the end-of-session report says nothing until the crew meets Lisk

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.EARLY = 8                 -- spots drawn from the early pool
M.LATE  = 3                 -- and from the late pool (their fragments appear at the breakthrough)
M.HUB   = {x = 31, y = 8}   -- just past the end of the Vesper Drift belt (the lab look: clear of its rocks)
M.ANOM_RANGE  = 2000        -- an anomaly's pull and ring (engine gravity: speed = range^2 * force / distance^2)
M.ANOM_FORCE  = 0.3
M.ANOM_RANGE_READ = 3000    -- after the breakthrough Science reads them: the ring is wider, the pull the same
M.HUB_RANGE   = 1500
M.HUB_FORCE   = 0.3
M.REACH       = 1500        -- the coupler works within this of the hub
M.SOCKET_SECS = 20          -- Power the socket: steady power this long seats the fragment
M.HUB_SECS    = 5           -- Power the hub: this long before the guide beam fires
M.DRAIN       = 15          -- energy a second while the coupler feeds a socket or the hub
M.GATE_SECS   = 60          -- Open the gate: this long ...
M.GATE_DRAIN  = 1000 / 60   -- ... at this much a second (about 1,000 in all)
M.GUIDE_SECS  = 20          -- the guide beam lasts this long
M.GUIDE_HALF  = 24          -- the wedge's half-width (degrees) with one piece seated ...
M.GUIDE_NARROW = 2          -- ... narrowing this much for each piece seated ...
M.GUIDE_MIN_HALF = 3        -- ... to no less than this
M.GUIDE_LEN   = 150         -- the wedge's length (U)
M.GUIDE_BEAM  = 10          -- the visible beam's length (U)
M.GATE_RANGE  = 2500        -- the open gate (a stock wormhole's size)
M.BEYOND      = {x = 0, y = 420}   -- where the gate sends a ship (empty space far south)
M.END_DELAY   = 20          -- seconds from flying through to the ending screen
M.SOCKET_R    = 450         -- the hub's sockets, round it (world units)

-- The vetted hiding places (2026-12-14): each 25U or more from every port and 8U from every freighter lane.
M.SPOTS = {
    {id = "pocket_west",   pool = "early", x = -62,  y = 28,   region = "open space",       where = "the nebula pocket west of Calder's Reach"},
    {id = "shale_rocks",   pool = "early", x = -95,  y = 8,    region = "the Escrow Marches", where = "the rock cluster on the Escrow edge"},
    {id = "arbiter_north", pool = "early", x = -55,  y = -90,  region = "the Arbiter Line", where = "the dark north of the Arbiter Line"},
    {id = "cinder_corona", pool = "early", x = -80,  y = 72,   region = "open space",       where = "the corona of Cinder"},
    {id = "south_empty",   pool = "early", x = -5,   y = 112,  region = "open space",       where = "the empty dark south of the Gauntlet"},
    {id = "veil",          pool = "early", x = 40,   y = 125,  region = "open space",       where = "the dark beyond the Veil"},
    {id = "rock_east",     pool = "early", x = 118,  y = 86,   region = "open space",       where = "the lone rocks east of the Gauntlet"},
    {id = "event_horizon", pool = "early", x = 183,  y = -45,  region = "the Deep Shroud",  where = "the rocks round the Deep Shroud's black hole"},
    {id = "smoke",         pool = "early", x = 18,   y = -112, region = "the Boneyard",     where = "the Boneyard's smoke"},
    {id = "ashgrave",      pool = "early", x = 50,   y = -88,  region = "the Boneyard",     where = "the shadow of Ashgrave"},
    {id = "shroud_heart",  pool = "early", x = 68,   y = -14,  region = "the Shroud",       where = "the heart of the Shroud"},
    {id = "deep_shroud",   pool = "early", x = 150,  y = -2,   region = "the Deep Shroud",  where = "the Deep Shroud, near Corvid"},
    {id = "north_dark",    pool = "early", x = 60,   y = -125, region = "open space",       where = "the dark north of Saint Brennan's"},
    {id = "calder_south",  pool = "early", x = -20,  y = 75,   region = "open space",       where = "the west end of the Gauntlet"},
    {id = "halcyon_north", pool = "early", x = 20,   y = -55,  region = "open space",       where = "the gap between Halcyon Rest and the Boneyard"},
    {id = "escrow_south",  pool = "early", x = -140, y = 90,   region = "the Escrow Marches", where = "the far south of the Escrow Marches"},
    {id = "bleak",         pool = "early", x = 165,  y = 88,   region = "the Maw",          where = "the dead world Bleak"},
    {id = "lumen_corona",  pool = "late",  x = -160, y = -102, region = "the Concord Core", where = "the corona of Lumen"},
    {id = "valcourt",      pool = "late",  x = -190, y = -48,  region = "the Concord Core", where = "the dark behind Valcourt"},
    {id = "core_west",     pool = "late",  x = -215, y = -95,  region = "open space",       where = "past the Core's western edge"},
    {id = "pale_sun",      pool = "late",  x = 185,  y = 135,  region = "the Maw",          where = "the Pale Sun"},
    {id = "far_east",      pool = "late",  x = 215,  y = 20,   region = "open space",       where = "past the Rim's eastern edge"},
    {id = "ostia_high",    pool = "late",  x = -100, y = -135, region = "the Concord Core", where = "the sky above Ostia"},
}
M.SPOT = {}
for _, s in ipairs(M.SPOTS) do M.SPOT[s.id] = s end

local _OSTIA = "Ostia Highport"
local _STATIONS = {"engineering", "engineering+", "singlepilot"}
local _ROMAN = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"}
local _GAPS = {[2] = "two", [3] = "three", [4] = "four"}

function M.init_state()
    return {
        hub      = nil,   -- the hub (an asteroid to look at)
        anoms    = {},    -- spot id -> its anomaly (an entity with only a position and a pull)
        frags    = {},    -- place -> the fragment lying in space
        pickable = {},    -- place -> its full scan is done: flying into it takes it aboard
        sockets  = {},    -- place -> the socket's marker round the hub
        presented = nil,  -- the place Relay has presented to its socket
        run      = nil,   -- the coupler at work: {kind = "socket"|"hub"|"gate", place, t, need, drain}
        beam     = nil,   -- the coupler's beam (ship to hub)
        guide    = nil,   -- the guide beam: {beam, marker, zone, t_end}
        shown    = nil,   -- the label Engineering's button shows (false: none)
        phrase   = {},    -- the words Relay has chosen so far
        spawn_t  = 0,     -- the world is checked every couple of seconds
        hail_t   = nil,   -- Lisk's hail (lisk phase): when to try
        hailed   = false,
        ending   = false, -- the ship flew through this session (the ending screen follows)
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local _active, _st = ARC.accessors("fragments")

local function _sector(x, y)
    local ok, s = pcall(getSectorName, x, y)
    return ok and s or "?"
end

local function _shuffle(t)
    for i = #t, 2, -1 do
        local j = math.random(i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

-- Compass bearing (0 = up, clockwise) from one point to another.
local function _bearing(x1, y1, x2, y2)
    return math.deg(math.atan(x2 - x1, -(y2 - y1))) % 360
end

-- A saved list of places ("3,7,12") as numbers.
local function _list(value)
    local out = {}
    for n in tostring(value or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
    return out
end
local function _has(list, n)
    for _, v in ipairs(list) do if v == n then return true end end
    return false
end
local function _found() return _list(RT.flag("fragments_found")) end
local function _seated() return _list(RT.flag("fragments_seated")) end
local function _awake() return RT.flag("fragments_breakthrough") and true or false end

-- The makers' doors (world/doors.lua) wake with the first ancient artifact aboard (the user, 2026-12-25).
local function _wakeDoors() if DOORS and DOORS.wake then DOORS.wake() end end

-- ... and answer the artifacts (the user, 2026-12-28): a door shows itself only to the ship with an artifact aboard
-- (found, not yet seated in the hub): the arc ship, or its launch while one it picked up rides in the launch (until the
-- launch docks in its clamp: then it is the carrier's). Or the arc ship with Lisk's resonance coupler fitted (so the
-- doors don't vanish while every piece is seated). Never another crew's ship. With the arc disabled, every player ship.
-- The rule returns what answers the door, for Science's reading of it ("the artifacts in the Magpie's hold").
M._carried = M._carried or {}   -- launch -> {place, ...}: picked up by a launch that hasn't docked home since
local function _settleCarried(seated)
    for launch, places in pairs(M._carried) do
        local home = (not RT.valid(launch)) or (RT.SHUTTLE and RT.SHUTTLE.isAboard and RT.SHUTTLE.isAboard(launch))
        local keep = {}
        for _, p in ipairs(places) do if not _has(seated, p) then keep[#keep + 1] = p end end
        if home or #keep == 0 then M._carried[launch] = nil else M._carried[launch] = keep end
    end
end
local function _hold(ship, n)
    local name = (RT.SHUTTLE and RT.SHUTTLE.nameOf and RT.SHUTTLE.nameOf(ship)) or ship:getCallSign()
    return (n == 1 and "the artifact in the " or "the artifacts in the ") .. name .. "'s hold"
end
function M.attuned(ship)
    if MISSIONS.isEnabled and not MISSIONS.isEnabled("fragments") then return true end
    if not RT.valid(ship) then return false end
    local seated = _seated()
    _settleCarried(seated)
    if M._carried[ship] then return _hold(ship, #M._carried[ship]) end
    if ship ~= ARC.player() then return false end
    local out = {}
    for _, places in pairs(M._carried) do for _, p in ipairs(places) do out[p] = true end end
    local n = 0
    for _, p in ipairs(_found()) do if not _has(seated, p) and not out[p] then n = n + 1 end end
    if n > 0 then return _hold(ship, n) end
    if RT.hasUpgrade("resonance_coupler", ship) then return "Lisk's coupler aboard the " .. ship:getCallSign() end
    return false
end
if DOORS and DOORS.attunedBy then DOORS.attunedBy(M.attuned) end

local function _addFound(place)
    local l = _found()
    if _has(l, place) then return false end
    l[#l + 1] = place
    RT.flag("fragments_found", table.concat(l, ","))
    _wakeDoors()
    return true
end
local function _addSeated(place)
    local l = _seated()
    if _has(l, place) then return false end
    l[#l + 1] = place
    RT.flag("fragments_seated", table.concat(l, ","))
    return true
end

-- The fragment's name in the crew's records: the order it was found in ("Fragment III").
function M.nameOf(place)
    for i, p in ipairs(_found()) do
        if p == place then return "Fragment " .. _ROMAN[i] end
    end
    return "An unknown fragment"
end

local function _ringText(place)
    local r = FRAGDATA.ring[place]
    return "broken in " .. _GAPS[r[1]] .. " places" .. (r[2] > 0 and (", turned " .. r[2] .. "°") or "")
end

-- ── The layout (saved: fragments_layout) ────────────────────────────────────

-- "spot=place,...,lisk=place": the early spots first, then the late ones, then Lisk's place.
local _layout_cache = {}
function M.layout()
    local s = RT.flag("fragments_layout")
    if type(s) ~= "string" then return nil end
    if _layout_cache.src == s then return _layout_cache.L end
    local L = {spots = {}, place_of = {}, spot_of = {}, lisk = nil}
    for id, n in s:gmatch("([%w_]+)=(%d+)") do
        n = tonumber(n)
        if id == "lisk" then L.lisk = n
        elseif M.SPOT[id] then L.spots[#L.spots + 1] = id end
        L.place_of[id] = n
        L.spot_of[n] = id
    end
    _layout_cache = {src = s, L = L}
    return L
end

-- Is a spot one of the late three (its fragment only lies there from the breakthrough)?
local function _isLate(id) return M.SPOT[id] and M.SPOT[id].pool == "late" end

-- Draw a campaign's layout: EARLY spots from the early pool (at most two in a named region, three in open
-- space; one at least in every quarter round the hub), LATE from the late pool, the places dealt at random.
function M.chooseLayout()
    local early, late = {}, {}
    for _, s in ipairs(M.SPOTS) do
        if s.pool == "early" then early[#early + 1] = s else late[#late + 1] = s end
    end
    local pick
    for _ = 1, 80 do
        _shuffle(early)
        local per, out, quads = {}, {}, {}
        for _, s in ipairs(early) do
            local cap = s.region == "open space" and 3 or 2
            if #out < M.EARLY and (per[s.region] or 0) < cap then
                per[s.region] = (per[s.region] or 0) + 1
                out[#out + 1] = s
                quads[(s.x < M.HUB.x and 1 or 0) + (s.y < M.HUB.y and 2 or 0)] = true
            end
        end
        local q = 0
        for _ in pairs(quads) do q = q + 1 end
        pick = out
        if #out == M.EARLY and q == 4 then break end
    end
    _shuffle(late)
    local places = {}
    for i = 1, 12 do places[i] = i end
    _shuffle(places)
    local parts = {}
    for i, s in ipairs(pick) do parts[#parts + 1] = s.id .. "=" .. places[i] end
    for i = 1, M.LATE do parts[#parts + 1] = late[i].id .. "=" .. places[M.EARLY + i] end
    parts[#parts + 1] = "lisk=" .. places[M.EARLY + M.LATE + 1]
    RT.flag("fragments_layout", table.concat(parts, ","))
    return M.layout()
end

local function _ensureLayout() return M.layout() or M.chooseLayout() end

-- ── The world ───────────────────────────────────────────────────────────────

-- Rocks and mines would fall into an anomaly over the session and pile up on it: move the ones within reach
-- of its pull out past it (orbiting rocks are left: their orbit sets their place every frame).
local function _clearRocks(x, y, r, keep)
    for _, o in ipairs(getObjectsInRadius(x, y, r) or {}) do
        if o ~= keep and RT.valid(o) and o.components.orbit == nil
                and (isObjectType(o, "Asteroid") or isObjectType(o, "Mine")) then
            local ox, oy = o:getPosition()
            local dx, dy = ox - x, oy - y
            local d = math.sqrt(dx * dx + dy * dy)
            if d < 1 then dx, dy, d = 1, 0, 1 end
            o:setPosition(x + dx / d * (r + 400), y + dy / d * (r + 400))
        end
    end
end

local function _spawnAnomaly(s)
    local e = createEntity()
    local x, y = s.x * U, s.y * U
    e.components = {transform = {}, gravity = {range = M.ANOM_RANGE, force = M.ANOM_FORCE, damage = false},
                    radar_signature = {gravity = 0.5}}
    e:setPosition(x, y)
    _clearRocks(x, y, M.ANOM_RANGE_READ + 200)
    return e
end

-- After the breakthrough Science reads them: a wider ring, the same pull (force scaled by the range squared).
local function _tuneAnomalies(st)
    local r = _awake() and M.ANOM_RANGE_READ or M.ANOM_RANGE
    for _, e in pairs(st.anoms) do
        if RT.valid(e) and e.components.gravity and e.components.gravity.range ~= r then
            e.components.gravity = {range = r, force = M.ANOM_FORCE * (M.ANOM_RANGE / r) ^ 2, damage = false}
        end
    end
end

-- A fragment lying in its anomaly: "Unknown Salvage" until scanned; the scan unmasks it (one scan: a two-step scan
-- left it "unknown" after the first, with no second offered: playtest, 2026-12-16), and only then can it be picked up.
M.SALVAGE_CS = "Unknown Salvage"   -- as the salvage job's pods (jobs/salvage.lua)
M.FOUND_CS = "Ancient artifact"
M.FOUND_COLOR = {255, 210, 110, 255}   -- gold on radar once scanned
local function _spawnFragment(s, place)
    local x, y = s.x * U, s.y * U
    local f = Artifact():setPosition(x, y)
    -- Unscanned, it looks like any other salvage: the salvage job's name, the en-route pods' description and blip
    -- (playtest, 2026-12-16: nothing to tell it apart until Science scans it).
    f:setCallSign(M.SALVAGE_CS)
    f:setModel("artifact" .. (1 + (place - 1) % 8))
    pcall(function() f.components.mesh_render.scale = 1.6 end)
    f:setScanningParameters(3, 1)
    f:setDescriptionForScanState("notscanned", "Small object")
    f:setDescriptionForScanState("friendorfoeidentified", "Small object")
    local found = "Not salvage. An ancient artifact: a curved piece of something much larger, about two metres across, "
        .. "of no known alloy, older than any human settlement in the Drift. It hums on every band at once. Marks are "
        .. "cut into one face, and it lies with one mark foremost: a short stroke with a hollow tip. Fly into it to take "
        .. "it aboard."
    f:setDescriptionForScanState("simplescan", found)
    f:setDescriptionForScanState("fullscan", found)
    pcall(function() f:setHeading(_bearing(x, y, M.HUB.x * U, M.HUB.y * U)) end)
    f:setRadarSignatureInfo(0.5, 0.2, 0)
    return f
end

local function _hubDescriptions(h)
    h:setScanningParameters(2, 2)
    h:setDescriptionForScanState("notscanned", "Asteroid.")
    h:setDescriptionForScanState("friendorfoeidentified", "Asteroid.")
    h:setDescriptionForScanState("simplescan", "A rock about a kilometre across, at the end of the Vesper Drift belt. "
        .. "Gravimetric shear at its heart, source unresolved.")
    h:setDescriptionForScanState("fullscan", "Not a rock. Under a skin of dust and ice is a ring of some dark alloy, "
        .. "with twelve sockets round its rim, each a different shape. The sockets are cold. Whatever it is, it is "
        .. "very old, and it is waiting for something.\n")   -- (the trailing newline: Science cut off its last line)
end

local function _spawnHub()
    local x, y = M.HUB.x * U, M.HUB.y * U
    local h = Asteroid():setPosition(x, y):setSize(500)
    h.components.explode_on_touch = nil
    h.components.avoid_object = nil
    h.components.spin = nil
    h.components.gravity = {range = M.HUB_RANGE, force = M.HUB_FORCE, damage = false}
    h.components.radar_signature = {gravity = 0.6}
    _hubDescriptions(h)
    _clearRocks(x, y, M.GATE_RANGE + 200, h)
    return h
end

local function _socketColor(lit) return lit and {120, 235, 255, 255} or {90, 105, 125, 255} end

-- The hub awake (the breakthrough): its name, its twelve sockets, its comms.
local function _wakeHub(st)
    local h = st.hub
    if not RT.valid(h) then return end
    if h:getCallSign() ~= "The hub" then
        h:setCallSign("The hub")
        h:setScanned(true)
        pcall(function() h.components.radar_trace.color = {150, 230, 255, 255} end)
        h:setCommsFunction(ARC.comms(function(src, tgt) M._hubComms(src, tgt) end, "No response on this channel."))
    end
    local hx, hy = h:getPosition()
    local seated = _seated()
    for place = 1, 12 do
        local s = st.sockets[place]
        if not RT.valid(s) then
            local a = math.rad((place - 1) * 30)
            s = createEntity()
            s.components = {
                transform = {rotation = (place - 1) * 30},
                mesh_render = {mesh = "mesh/Artifact" .. (1 + (place - 1) % 8) .. ".obj",
                               texture = "texture/electric_sphere_texture.png", scale = 1.0},
                radar_trace = {icon = "radar/blip.png", radius = 60, min_size = 6, max_size = 6,
                               color = _socketColor(false), rotate = false},
            }
            s:setPosition(hx + math.sin(a) * M.SOCKET_R, hy - math.cos(a) * M.SOCKET_R)
            st.sockets[place] = s
        end
        pcall(function() s.components.radar_trace.color = _socketColor(_has(seated, place)) end)
    end
end

-- Make the world match the saved state: the hub, the eleven anomalies, the fragments still out there.
local function _world(st)
    local L = _ensureLayout()
    if not RT.valid(st.hub) then st.hub = _spawnHub() end
    local found = _found()
    for _, id in ipairs(L.spots) do
        if not RT.valid(st.anoms[id]) then st.anoms[id] = _spawnAnomaly(M.SPOT[id]) end
        local place = L.place_of[id]
        if not _has(found, place) and (not _isLate(id) or _awake()) and not RT.valid(st.frags[place]) then
            st.frags[place] = _spawnFragment(M.SPOT[id], place)
            st.pickable[place] = nil
        end
    end
    _tuneAnomalies(st)
    if _awake() then _wakeHub(st) end
end

-- ── The Ancient Alien Artifacts database ────────────────────────────────────
-- Built from the flags (M.dbSync): at every SCIDB.sync (session start, GM jumps: quiet) and as things happen
-- (announced).

local function _fragEntryText(place)
    local L = M.layout()
    local id = L and L.spot_of[place]
    local s = id and M.SPOT[id]
    local lines = {"An ancient artifact: a curved piece of something much larger, about two metres across, of no "
        .. "known alloy. It hums faintly on every band.", ""}
    if s then
        local x, y = s.x * U, s.y * U
        -- The grid reference only: the crew's maps are in grid squares, not coordinates (playtest, 2026-12-16).
        lines[#lines + 1] = string.format("Recovered in %s, lying at %03.0f°, the hollow-tipped stroke foremost.",
            _sector(x, y), _bearing(x, y, M.HUB.x * U, M.HUB.y * U))
    else
        lines[#lines + 1] = "Professor Lisk's, from the Academy of Ostia's vaults: her survey recovered it twenty years "
            .. "ago. Her notes do not say how it lay."
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "The marks: a ring " .. _ringText(place) .. ", with a short stroke standing out of it, its tip "
        .. "hollow. Inside the ring, two uprights: a short one on the left and a tall one on the right, each with small "
        .. "strokes at its ends."
    if _has(_seated(), place) then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Seated in the hub."
    end
    return table.concat(lines, "\n")
end

local function _fragEntryKV(place)
    local L = M.layout()
    local id = L and L.spot_of[place]
    local s = id and M.SPOT[id]
    local kv = {["Ring"] = "Broken in " .. FRAGDATA.ring[place][1] .. " places",
                ["Status"] = _has(_seated(), place) and "Seated in the hub" or "Aboard"}
    if s then
        kv["Found"] = _sector(s.x * U, s.y * U)
        kv["Lying at"] = string.format("%03.0f°", _bearing(s.x * U, s.y * U, M.HUB.x * U, M.HUB.y * U))
    else
        kv["Found"] = "Lisk's, Ostia's vaults"
    end
    return kv
end

local function _analysisText()
    local n, seated = #_found(), #_seated()
    local lines = {"What the crew has learned of the fragments.", ""}
    if n >= 1 then
        lines[#lines + 1] = "Unknown maker, unknown age. The material matches nothing in any registry, and it hums on "
            .. "every band at once."
    end
    if n >= 2 then
        lines[#lines + 1] = "Every fragment carries the same kinds of mark: a broken ring round two uprights, a short "
            .. "one and a tall one. The ring breaks differently on each, and the uprights never repeat."
    end
    if n >= 3 then
        lines[#lines + 1] = "The small strokes sit only at the ends of the uprights, at four corners, and the same few "
            .. "shapes keep turning up there, mirrored or flipped. A way of counting?"
    end
    if n >= 4 then
        lines[#lines + 1] = "Each one lay with the same mark foremost: the short stroke with the hollow tip. Draw a line "
            .. "from where each lay along its bearing, and the lines do not wander: they meet."
    end
    if _awake() then
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Professor Lisk: the anomalies, the fragments and the rock at the end of the Vesper Drift "
            .. "belt are one machine. The rock is a hub with twelve sockets. The anomalies' emissions cycle through "
            .. "exactly 2,048 tones; she paired each with a word (Lisk's Lexicon)."
    end
    if seated > 0 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = seated .. " of 12 seated in the hub."
    end
    if RT.flag("fragments_phrase") then
        lines[#lines + 1] = "The ring has been answered."
    end
    return table.concat(lines, "\n")
end

local function _hubText()
    local x, y = M.HUB.x * U, M.HUB.y * U
    return "The rock at the end of the Vesper Drift belt, near " .. _sector(x, y) .. ", is not a rock. Under a skin of "
        .. "dust and ice is a ring of dark alloy, about a kilometre across, with twelve sockets round its rim, each shaped "
        .. "for one fragment.\n\n"
        .. (_awake() and ("Lisk's coupler lets Engineering feed it power from within " .. (M.REACH / U) .. "U. Relay "
            .. "presents a fragment to its socket, Engineering powers the socket for about " .. M.SOCKET_SECS .. " seconds, "
            .. "and it locks. Each seated piece earns one look: Power the hub, and it points a beam at the nearest piece "
            .. "still out there, for " .. M.GUIDE_SECS .. " seconds.")
            or "The sockets are cold.")
end

local function _lexiconText(part)
    local lines = {}
    for i = (part - 1) * 256, part * 256 - 1 do
        lines[#lines + 1] = string.format("%4d  %s", i, FRAGDATA.words[i + 1])
    end
    return table.concat(lines, "\n")
end

local function _setEntry(key, desc, kv)
    local e = SCIDB.get(key)
    if not e then return end
    e:setLongDescription(desc)
    for k, v in pairs(kv or {}) do
        pcall(function() e:removeKey(k) end)
        SCIDB.setKV(e, k, v)
    end
end

local function _dbRemoveAll()
    for part = 1, 8 do SCIDB.removeEntry("frag_lex_" .. part) end
    SCIDB.removeEntry("frag_lexicon")
    for place = 1, 12 do SCIDB.removeEntry("frag_" .. place) end
    SCIDB.removeEntry("frag_analysis")
    SCIDB.removeEntry("frag_hub")
    SCIDB.removeEntry("frag_section")
end

function M.dbSync()
    if not (SCIDB and SCIDB.addSection and SCIDB.has("people")) then return end
    local found = _found()
    local hub_known = _awake() or RT.flag("fragments_read_first")
    if #found == 0 and not hub_known then _dbRemoveAll(); return end
    SCIDB.addSection("frag_section", "Ancient Alien Artifacts",
        "Fragments of an unknown machine, found round the Drift: where each was recovered and how it lay, its marks, "
        .. "and what the crew has made of them.")
    if SCIDB.has("frag_analysis") then _setEntry("frag_analysis", _analysisText(), {["Fragments"] = #found .. " of 12"})
    else SCIDB.addEntryOnce("frag_analysis", "frag_section", "Analysis", _analysisText(), {["Fragments"] = #found .. " of 12"}) end
    if hub_known and not SCIDB.has("frag_hub") then
        SCIDB.addEntryOnce("frag_hub", "frag_section", "The hub", _hubText(),
            {["Where"] = "End of the Vesper belt", ["Sockets"] = "12"})
    elseif hub_known then
        _setEntry("frag_hub", _hubText())
    elseif SCIDB.has("frag_hub") then
        SCIDB.removeEntry("frag_hub")
    end
    for place = 1, 12 do
        local key = "frag_" .. place
        if _has(found, place) then
            if SCIDB.has(key) then
                _setEntry(key, _fragEntryText(place), _fragEntryKV(place))
            end
        elseif SCIDB.has(key) then
            SCIDB.removeEntry(key)
        end
    end
    for _, place in ipairs(found) do   -- in the order found: Fragment I first
        local key = "frag_" .. place
        if not SCIDB.has(key) then
            local e = SCIDB.addEntryOnce(key, "frag_section", M.nameOf(place), _fragEntryText(place), _fragEntryKV(place))
            if e then pcall(function() e:setImage(FRAGDATA.glyph[place]) end) end
        end
    end
    if _awake() then
        if not SCIDB.has("frag_lexicon") then
            SCIDB.addEntryOnce("frag_lexicon", "frag_section", "Lisk's Lexicon",
                "Professor Lisk's survey found that the anomalies' emissions cycle through exactly 2,048 tones. She "
                .. "paired each tone with a word, in order, from 0 to 2,047: her Lexicon, in eight parts.")
        end
        for part = 1, 8 do
            local key = "frag_lex_" .. part
            if not SCIDB.has(key) then
                SCIDB.addEntryOnce(key, "frag_lexicon", string.format("Words %d-%d", (part - 1) * 256, part * 256 - 1),
                    _lexiconText(part))
            end
        end
    else
        for part = 1, 8 do SCIDB.removeEntry("frag_lex_" .. part) end
        SCIDB.removeEntry("frag_lexicon")
    end
end

if SCIDB and SCIDB.onSync then SCIDB.onSync(function() M.dbSync() end) end

-- ── Finding a fragment ──────────────────────────────────────────────────────

local function _pickedUp(place, ship)
    if not _addFound(place) then return end
    local st = _st()
    if st then st.frags[place], st.pickable[place] = nil, nil end
    local name = M.nameOf(place)
    -- Picked up by the launch out flying: it rides in the launch until the launch docks home (the doors answer it).
    local craft = RT.valid(ship) and RT.isCraft and RT.isCraft(ship)
        and not (RT.SHUTTLE and RT.SHUTTLE.isAboard and RT.SHUTTLE.isAboard(ship))
    if craft then
        M._carried[ship] = M._carried[ship] or {}
        table.insert(M._carried[ship], place)
    end
    local where = craft and ("aboard the " .. ((RT.SHUTTLE.nameOf and RT.SHUTTLE.nameOf(ship)) or "launch")) or "aboard"
    ARC.popup("science", name .. " is " .. where .. ": an ancient artifact, marks cut into one face. Its glyph and "
        .. "where it lay are in the database.")
    M.dbSync()
    RUMORS.removeCategory("FRAG_SEED")
    if _active("scatter") or _active("lisk") then M._seedRumors() end
end

M.pickedUp = _pickedUp   -- (the test's way to have the launch pick one up)

-- A full scan by the arc ship (or its launch) makes a fragment pickable.
local function _tickScans(st)
    local p = ARC.player()
    if not p then return end
    for place, f in pairs(st.frags) do
        if RT.valid(f) and not st.pickable[place] then
            local ok, full = pcall(function() return f:isFullyScannedBy(p) end)
            if not (ok and full) then   -- (or by its launch)
                for _, l in ipairs(RT.SHUTTLE.launches(p)) do
                    local okl, fl = pcall(function() return f:isFullyScannedBy(l) end)
                    if okl and fl then ok, full = true, true end
                end
            end
            if ok and full then
                st.pickable[place] = true
                f:onPickUp(function(obj, ship) _pickedUp(place, ship) end)
                -- Unmasked: its name and its blip change, so the whole bridge sees the scan found something.
                f:setCallSign(M.FOUND_CS)
                pcall(function()
                    f.components.radar_trace.color = M.FOUND_COLOR
                    f.components.radar_trace.min_size = 14
                end)
                ARC.popup("science", "The scan shows that's no salvage: an ancient artifact, of no known alloy, "
                    .. "older than anything in the Drift. Its blip is marked gold. Flying into it takes it aboard.")
            end
        end
    end
    -- The hub found before anyone says where it is: a full scan of the rock (We Read It First).
    if not _awake() and RT.valid(st.hub) and not RT.flag("fragments_read_first") then
        local ok, full = pcall(function() return st.hub:isFullyScannedBy(p) end)
        if ok and full then
            RT.flag("fragments_read_first", true)
            ARC.popup("science", "The scan shows that rock is no rock. A ring under the dust, twelve sockets, cold. "
                .. "The fragments' bearings point here.")
            M.dbSync()
        end
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _SEED_LINES = {
    "A salvager swears something out at %s pulled her ship off course, gentle as a hand.",
    "Somebody hauled a lump of something out of %s that hums. Sold it for scrap, then wanted it back.",
    "Navigation's been funny round %s. Not much. A nudge, like the space there leans.",
}

function M._seedRumors()
    RUMORS.removeCategory("FRAG_SEED")
    local L = M.layout()
    if not L then return end
    local found, i = _found(), 0
    for _, id in ipairs(L.spots) do
        if not _isLate(id) and not _has(found, L.place_of[id]) then
            i = i + 1
            RUMORS.add({text = string.format(_SEED_LINES[(i - 1) % #_SEED_LINES + 1], M.SPOT[id].where),
                        priority = 2, category = "FRAG_SEED"})
        end
    end
end

local _HOOK = "The Academy of Ostia has a professor asking after crews who've found odd salvage: rocks that hum, no "
    .. "known alloy. Professor Lisk, at Ostia Highport. She says she's been waiting twenty years."

local function _seedHook()
    RUMORS.removeCategory("FRAG_HOOK")
    RUMORS.add({text = _HOOK, priority = 5, category = "FRAG_HOOK",
        on_heard = function()
            if _active("lisk") then RT.setObjective("Lisk, Ostia Highport", false, "fragments") end
        end})
end

-- ── Professor Lisk (docked at Ostia Highport) ───────────────────────────────

local function _breakthrough()
    if _awake() then return end
    local L = _ensureLayout()
    RT.flag("fragments_breakthrough", true)
    if L.lisk then _addFound(L.lisk) end
    RT.grantUpgrade("resonance_coupler", "Professor Lisk's resonance coupler")
    MISSIONS.phase("fragments", "hunt")
end

local _HINTS = {
    '"These are counts. Look at the small strokes: only a handful of shapes, and each one turns up again, mirrored, '
        .. 'at a different corner. Monks on old Earth counted like that once: one staff, and a digit at each corner."',
    '"The corners are places: units at the top right, then tens, hundreds, thousands. The short staff never passes '
        .. 'twelve. The tall one never passes two thousand and forty-seven."',
    '"Two thousand and forty-eight. The same as my tones, and the same as my Lexicon. The tall staff is a place in a '
        .. 'list; the short one tells you where its word goes. Read them in order, and say them to the ring."',
}

local function _liskHelp()
    local n = math.floor(tonumber(RT.flag("fragments_hints")) or 0)
    setCommsMessage('Lisk turns a fragment over in her hands.\n\n' .. _HINTS[math.min(n + 1, #_HINTS)])
    if n < #_HINTS then RT.flag("fragments_hints", n + 1) end
    addCommsReply("Ask about the hub", function()
        setCommsMessage('"Within ' .. (M.REACH / U) .. 'U of it, and hold there. Your Relay officer presents a fragment; it '
            .. 'finds its own socket. Your engineer powers the socket, steady, about ' .. M.SOCKET_SECS .. ' seconds, and '
            .. 'it locks. Each piece you seat buys one look: power the hub itself and it points at the nearest piece '
            .. 'still out there."')
    end)
end

local function _liskMeet(n)
    ARC.meet("fragments", "lisk_profile", "Teodora Lisk")
    local intro = 'The Academy of Ostia keeps its upper rings for the archives. In a cold room full of survey charts, a '
        .. 'small woman with ink on her cuffs looks up from a tray of rock samples.\n\n'
        .. '"Professor Teodora Lisk. You\'re the crew who\'ve been picking up rocks that hum."'
    if n == 0 then
        setCommsMessage(intro .. ' She frowns. "Or not yet. I have one of my own, from a survey the Concord classified '
            .. 'twenty years ago. Bring me another, any one, and I can read the two against each other. They lie where '
            .. 'space leans: a faint pull, a ring on your radar if you pass close."')
        addCommsReply("We'll look.", function() setCommsMessage('"I have waited twenty years. Do hurry."') end)
        return
    end
    setCommsMessage(intro .. ' "' .. (n == 1 and "One" or tostring(n)) .. '. Bring '
        .. (n == 1 and "it" or "them") .. ' in, and I\'ll show you mine."')
    addCommsReply("Show her the fragments", function()
        _breakthrough()
        local x, y = M.HUB.x * U, M.HUB.y * U
        setCommsMessage('She sets your fragments beside hers under the scanner and plays their hum against her survey. '
            .. 'Twenty years of charts light up at once.\n\n'
            .. '"There. The rock at the end of the Vesper Drift belt, near ' .. _sector(x, y) .. '. It is not a rock: it '
            .. 'is the hub, and the anomalies are its pieces, scattered. Three of them looked empty. They were never '
            .. 'empty, only out of phase: look again."\n\nShe puts her own fragment in your hands. "It was always meant to '
            .. 'go back."')
        addCommsReply("What do we do with them?", function()
            setCommsMessage('"Take my coupler: it lets your engineer feed the hub power. Within ' .. (M.REACH / U)
                .. 'U of it, your Relay officer presents a fragment and your engineer powers its socket. Each piece seated '
                .. 'buys one look: power the hub, and it points at the nearest piece still out there."\n\n'
                .. '"And the marks. My Lexicon is in your database: two thousand and forty-eight words. Come back if the '
                .. 'marks defeat you. I may have ideas."')
        end)
    end)
end

local function _liskHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    if _active("lisk") then
        addCommsReply("[SPECIAL] Professor Lisk", function() _liskMeet(#_found()) end)
    elseif _active("hunt") or _active("gate") then
        addCommsReply("[SPECIAL] Professor Lisk", _liskHelp)
    end
end

-- Lisk hails once a session in the lisk phase, if the crew holds a fragment.
local function _tickLiskHail(st, now)
    if st.hailed or #_found() == 0 then return end
    if not st.hail_t then st.hail_t = now + 30; return end
    if now < st.hail_t then return end
    st.hail_t = now + 10
    local o = RT.find(_OSTIA)
    local text = '"This is Professor Teodora Lisk, Academy of Ostia. I\'m told your crew has been picking up rocks that '
        .. 'hum. I have one too, and I have waited twenty years for another. Bring yours to Ostia Highport."'
    if ARC.hail(o, text, "Professor Lisk") then
        st.hailed = true
        RT.setObjective("Lisk, Ostia Highport", false, "fragments")
    end
end

-- ── The hub: Relay's comms ──────────────────────────────────────────────────

local function _hubPos() return M.HUB.x * U, M.HUB.y * U end

local function _decoys(step)
    local right = FRAGDATA.phrase[step]
    local seen, out = {[right] = true}, {right}
    local k = 1
    while #out < 6 do
        local w = (right + k * 331 + step * 97) % 2048
        if not seen[w] then seen[w] = true; out[#out + 1] = w end
        k = k + 1
    end
    table.sort(out, function(a, b) return FRAGDATA.words[a + 1] < FRAGDATA.words[b + 1] end)
    return out
end

-- The words a step offers (by name), for tests and the GM guide.
function M.phraseChoices(step)
    local out = {}
    for _, w in ipairs(_decoys(step)) do out[#out + 1] = FRAGDATA.words[w + 1] end
    return out
end
function M.phraseWords()
    local out = {}
    for i, w in ipairs(FRAGDATA.phrase) do out[i] = FRAGDATA.words[w + 1] end
    return out
end

local function _phraseStep(st, step)
    if step > 12 then
        local right = true
        for i = 1, 12 do if st.phrase[i] ~= FRAGDATA.phrase[i] then right = false end end
        st.phrase = {}
        if right then
            RT.flag("fragments_phrase", true)
            RT.setObjective("Open the gate", false, "fragments")
            M.dbSync()
            setCommsMessage("The last word goes out, and the ring answers: twelve sockets flare in turn, round and round, "
                .. "faster. Then it waits, humming, for power.\n\nEngineering: open the gate.")
        else
            setCommsMessage("The words go out into the dark. The ring dims, and is still. Nothing is lost: it waits for "
                .. "the phrase again.")
            addCommsReply("Speak the phrase again", function() _phraseStep(st, 1) end)
        end
        return
    end
    setCommsMessage("The ring waits, listening. Word " .. step .. " of twelve.")
    for _, w in ipairs(_decoys(step)) do
        local word = FRAGDATA.words[w + 1]
        addCommsReply(word, function()
            st.phrase[step] = w
            _phraseStep(st, step + 1)
        end)
    end
    addCommsReply("Start again", function() st.phrase = {}; _phraseStep(st, 1) end)
end

function M._hubComms(src, tgt)
    local st = _st()
    if not st or not _awake() then setCommsMessage("No response."); return end
    local hx, hy = _hubPos()
    if not ARC.near(src, hx, hy, M.REACH) then
        setCommsMessage("The hub's ring is dark from here. Bring the ship within " .. (M.REACH / U) .. "U: the coupler "
            .. "can't reach it at this range.")
        return
    end
    if _active("gate") then
        if RT.flag("fragments_gate_open") then
            setCommsMessage("The gate is open. Beyond it, stars nobody has charted.")
        elseif RT.flag("fragments_phrase") then
            setCommsMessage("Twelve sockets glow round the ring. It hums, waiting for power: Engineering, open the gate.")
        else
            setCommsMessage("Twelve sockets glow round the ring, and it is listening. It wants words: twelve, in order.")
            addCommsReply("Speak the phrase", function() st.phrase = {}; _phraseStep(st, 1) end)
        end
        return
    end
    local seated, aboard = _seated(), {}
    for _, p in ipairs(_found()) do if not _has(seated, p) then aboard[#aboard + 1] = p end end
    if #aboard == 0 then
        setCommsMessage(#seated .. " of 12 sockets glow round the ring. There is nothing aboard to seat.")
        return
    end
    setCommsMessage(#seated .. " of 12 sockets glow round the ring. The rest are cold.\n\nPresent a fragment:")
    for _, place in ipairs(aboard) do
        addCommsReply(M.nameOf(place) .. " (ring " .. _ringText(place) .. ")", function()
            st.presented = place
            setCommsMessage(M.nameOf(place) .. " turns in its socket, and catches. The socket is drawing power.\n\n"
                .. "Engineering: power the socket.")
        end)
    end
end

-- ── The coupler: Engineering's button within REACH of the hub ───────────────

local function _setButton(st, p, label)
    if st.shown == label then return end
    st.shown = label
    for _, pos in ipairs(_STATIONS) do
        pcall(function()
            if label then p:addCustomButton(pos, "frag_coupler_" .. pos, label, function() M.press() end, 7)
            else p:removeCustom("frag_coupler_" .. pos) end
        end)
    end
end

local function _beamOn(st, p)
    if st.beam and st.beam:isValid() then return end
    local ok, e = pcall(function()
        local b = createEntity()
        local x, y = p:getPosition()
        b.components = {transform = {}, beam_effect = {source = p, target = st.hub, lifetime = 1.0, fade_speed = 0,
            fire_ring = false, beam_texture = "texture/beam_purple.png", beam_color = {200, 160, 255, 200}}}
        b:setPosition(x, y)
        return b
    end)
    if ok then st.beam = e end
end

local function _beamOff(st)
    if st.beam and st.beam:isValid() then
        pcall(function() st.beam.components.beam_effect.fade_speed = 2.5 end)
    end
    st.beam = nil
end

local function _guideOff(st)
    local g = st.guide
    st.guide = nil
    if not g then return end
    if g.beam and g.beam:isValid() then pcall(function() g.beam.components.beam_effect.fade_speed = 1 end) end
    if g.marker then RT.after(2, function() ARC.kill(g.marker) end, "fragments_guide_marker") end
    ARC.kill(g.zone)
end

-- Guide beams earned (one per seated piece) and not yet used.
function M.charges()
    return #_seated() - math.floor(tonumber(RT.flag("fragments_guides")) or 0)
end

-- The label Engineering's button should show now, or false.
function M.buttonLabel()
    local st = _st()
    local p = ARC.player()
    if not (st and p and RT.valid(st.hub) and RT.hasUpgrade("resonance_coupler")) then return false end
    if not (_active("hunt") or _active("gate")) then return false end
    local hx, hy = _hubPos()
    if not ARC.near(p, hx, hy, M.REACH) then return false end
    if st.run then return "Cut the power" end
    if _active("gate") then
        if RT.flag("fragments_phrase") and not RT.flag("fragments_gate_open") then return "Open the gate" end
        return false
    end
    if st.presented then return "Power the socket" end
    if M.charges() > 0 and not st.guide then return "Power the hub" end
    return false
end

-- What the button does.
function M.press()
    local st, p = _st(), ARC.player()
    local label = M.buttonLabel()
    if not (st and p and label) then return end
    -- (Engineering pressed the button: the beam shows. What it costs and how long goes to Engineering, RT.popup;
    -- how near the hub to stay, to Helm too.)
    if label == "Cut the power" then
        st.run = nil
        _beamOff(st)
    elseif label == "Power the socket" then
        st.run = {kind = "socket", place = st.presented, t = 0, need = M.SOCKET_SECS, drain = M.DRAIN}
        _beamOn(st, p)
        ARC.popup("engineering", "Coupler on: feeding the socket. It takes about " .. M.SOCKET_SECS .. " seconds.")
    elseif label == "Power the hub" then
        st.run = {kind = "hub", t = 0, need = M.HUB_SECS, drain = M.DRAIN}
        _beamOn(st, p)
    elseif label == "Open the gate" then
        st.run = {kind = "gate", t = 0, need = M.GATE_SECS, drain = M.GATE_DRAIN}
        _beamOn(st, p)
        ARC.popup({"engineering", "helm"}, string.format("Coupler on, full draw: about %d energy a second for %d "
            .. "seconds. It holds only within %gU of the hub, and while the batteries last.",
            math.floor(M.GATE_DRAIN + 0.5), M.GATE_SECS, M.REACH / U))
    end
end

local function _fireGuide(st)
    local hx, hy = _hubPos()
    local best, bd
    for _, f in pairs(st.frags) do
        if RT.valid(f) then
            local d = RT.dist(st.hub, f)
            if not bd or d < bd then best, bd = f, d end
        end
    end
    RT.flag("fragments_guides", math.floor(tonumber(RT.flag("fragments_guides")) or 0) + 1)
    if not best then
        ARC.popup("science", "The hub's beam sweeps the whole sky and settles on nothing: every piece is aboard.")
        return
    end
    local fx, fy = best:getPosition()
    local brg = _bearing(hx, hy, fx, fy)
    local half = math.max(M.GUIDE_MIN_HALF, M.GUIDE_HALF - M.GUIDE_NARROW * (#_seated() - 1))
    local function along(deg, len)
        local r = math.rad(deg)
        return hx + math.sin(r) * len, hy - math.cos(r) * len
    end
    local marker = createEntity()
    marker.components = {transform = {}}
    marker:setPosition(along(brg, M.GUIDE_BEAM * U))
    local beam = createEntity()
    beam.components = {transform = {}, beam_effect = {source = st.hub, target = marker, lifetime = 1.0, fade_speed = 0,
        fire_ring = false, beam_texture = "texture/beam_yellow.png", beam_color = {255, 235, 150, 220}}}
    beam:setPosition(hx, hy)
    local ax, ay = along(brg - half, M.GUIDE_LEN * U)
    local bx, by = along(brg + half, M.GUIDE_LEN * U)
    local zone = Zone():setPoints(hx, hy, ax, ay, bx, by):setColor(70, 65, 25):setLabel("The hub's beam")
    st.guide = {beam = beam, marker = marker, zone = zone, t_end = getScenarioTime() + M.GUIDE_SECS, bearing = brg, half = half}
    ARC.popup({"science", "helm"}, string.format("The hub fires a beam out at %03.0f°, give or take %d°. It is "
        .. "marked on every map for %d seconds.", brg, half, M.GUIDE_SECS))
end

local function _seat(st, place)
    if not _addSeated(place) then return end
    st.presented = nil
    pcall(function() st.sockets[place].components.radar_trace.color = _socketColor(true) end)
    local n = #_seated()
    ARC.popup("engineering", M.nameOf(place) .. " locks into the hub. Its socket glows. " .. n .. " of 12 seated."
        .. (n < 12 and " Powered, the hub can now point the way once." or ""))
    M.dbSync()
    if n >= 12 then
        MISSIONS.phase("fragments", "gate")
    else
        RT.setObjective("Seat fragments " .. n .. "/12", true, "fragments")
    end
end

-- The open gate: the hub's own pull, made a stock wormhole's, sending what reaches its heart to BEYOND.
local function _openGate(st)
    local h = st.hub
    if not RT.valid(h) then return end
    local hx, hy = h:getPosition()
    _clearRocks(hx, hy, M.GATE_RANGE + 200, h)
    h.components.gravity = {range = M.GATE_RANGE, force = 50, damage = false,
                            wormhole_target = {M.BEYOND.x * U, M.BEYOND.y * U}}
    h.components.gravity.on_teleportation = function(source, target) M._entered(target) end
    h.components.billboard_render = {texture = "wormHole3d.png", size = 5000}
    h.components.never_radar_blocked = {}
    pcall(function()
        h.components.radar_trace = {icon = "radar/wormHole.png", min_size = 0, max_size = 2048, radius = M.GATE_RANGE}
    end)
    h:setCallSign("The gate")
    for _, s in pairs(st.sockets) do
        pcall(function() s.components.radar_trace.color = {255, 255, 255, 255} end)
    end
end

local function _tickCoupler(st, delta)
    local p = ARC.player()
    if not p then st.run = nil; _beamOff(st); return end
    _setButton(st, p, M.buttonLabel())
    if st.guide and getScenarioTime() >= st.guide.t_end then _guideOff(st) end
    local run = st.run
    if not run then return end
    local hx, hy = _hubPos()
    local why
    if not ARC.near(p, hx, hy, M.REACH) then why = "out of the coupler's reach: back within " .. (M.REACH / U) .. "U"
    elseif p:getEnergy() < run.drain * delta + 1 then why = "the batteries ran dry" end
    if why then
        st.run = nil
        _beamOff(st)
        ARC.popup({"engineering", "helm"}, "The coupler lost the hub: " .. why .. ".")
        return
    end
    p:setEnergyLevel(math.max(0, p:getEnergy() - run.drain * delta))
    run.t = run.t + delta
    if run.t < run.need then return end
    st.run = nil
    _beamOff(st)
    if run.kind == "socket" then
        _seat(st, run.place)
    elseif run.kind == "hub" then
        _fireGuide(st)
    elseif run.kind == "gate" then
        RT.flag("fragments_gate_open", true)
        _openGate(st)
        RT.setObjective("Fly through the gate", false, "fragments")
        ARC.popup({"science", "helm"}, "The ring turns, and the space inside it opens. The gate is open.")
    end
end

-- ── Through the gate ────────────────────────────────────────────────────────

-- The ending screen (stubbed by the tests).
function M.endGame() victory(RT.PLAYER_FACTION) end

-- Called from inside the engine's gravity update: the world (the gate itself) is cleared a moment later, not here.
function M._entered(target)
    local st = _st()
    if not (st and _active("gate") and ARC.isArcShip(target)) or st.ending then return end
    st.ending = true
    RT.flag("fragments_arc_done", "through")
    RT.after(0.1, function()
        if _active("gate") then MISSIONS.phase("fragments", "done") end
    end, "fragments_through")
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    st.run = nil
    _beamOff(st)
    _guideOff(st)
    RT.cancelTimer("fragments_guide_marker")
    ARC.kill(st.hub); st.hub = nil
    ARC.kill(st.anoms); st.anoms = {}
    ARC.kill(st.frags); st.frags = {}; st.pickable = {}
    ARC.kill(st.sockets); st.sockets = {}
    st.presented = nil
    local p = ARC.player()
    if p then _setButton(st, p, false) end
    st.shown = nil
    RUMORS.removeCategory("FRAG_SEED")
    RUMORS.removeCategory("FRAG_HOOK")
    RT.clearObjective("fragments")
end

function M.resolve(st)
    _clearWorld(st)
    if st.ending then
        st.ending = false
        ARC.popup("science", "Science sensors show every star out here is one nobody has charted, and behind us the "
            .. "ring is already folding shut.")
        pcall(function() globalMessage("Through the gate.\n\nWhat lies beyond is another story.") end)
        RT.after(M.END_DELAY, function() M.endGame() end, "fragments_end")
    end
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("fragments_end")
    RT.cancelTimer("fragments_through")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

local function _tickWorld(st, now)
    if now >= (st.spawn_t or 0) then
        st.spawn_t = now + 2
        _world(st)
    end
    _tickScans(st)
end

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_OSTIA, _liskHook)
        _ensureLayout()
        if #_found() > 0 then _wakeDoors() end   -- (a save that already has an artifact aboard)
        ARC.route("fragments", {
            {"fragments_arc_done", "done"},
            {function() return #_seated() >= 12 end, "gate"},
            {"fragments_breakthrough", "hunt"},
            {function() return RT.flag("ostia_arc_done") == "victory" end, "lisk"},
        }, "scatter")
    end,
}

M.phases.scatter = {
    enter = function(st)
        _world(st)
        M._seedRumors()
    end,
    update = function(st, delta, now)
        _tickWorld(st, now)
        if RT.flag("ostia_arc_done") == "victory" then MISSIONS.phase("fragments", "lisk") end
    end,
    exit = function(st) RUMORS.removeCategory("FRAG_SEED") end,
}

M.phases.lisk = {
    enter = function(st)
        _world(st)
        M._seedRumors()
        _seedHook()
        st.hail_t, st.hailed = nil, false
    end,
    update = function(st, delta, now)
        _tickWorld(st, now)
        _tickLiskHail(st, now)
    end,
    exit = function(st)
        RUMORS.removeCategory("FRAG_SEED")
        RUMORS.removeCategory("FRAG_HOOK")
    end,
}

M.phases.hunt = {
    enter = function(st)
        _world(st)
        M.dbSync()
        RT.setObjective("Seat fragments " .. #_seated() .. "/12", true, "fragments")
    end,
    update = function(st, delta, now)
        _tickWorld(st, now)
        _tickCoupler(st, delta)
    end,
    exit = function(st)
        st.run = nil
        _beamOff(st)
        _guideOff(st)
    end,
}

M.phases.gate = {
    enter = function(st)
        _world(st)
        M.dbSync()
        st.phrase = {}
        if RT.flag("fragments_gate_open") then
            _openGate(st)
            RT.setObjective("Fly through the gate", false, "fragments")
        elseif RT.flag("fragments_phrase") then
            RT.setObjective("Open the gate", false, "fragments")
        else
            RT.setObjective("Speak the phrase", false, "fragments")
        end
        ARC.popup("science", "Science sensors show all twelve sockets glowing. The ring is listening.")
    end,
    update = function(st, delta, now)
        _tickWorld(st, now)
        _tickCoupler(st, delta)
    end,
}

M.phase_order = {"init", "scatter", "lisk", "hunt", "gate"}

M.triggers = {
    not_flagged = {"fragments_arc_done"},
}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"fragments_"}

M.flags = {
    fragments_layout       = 'the campaign\'s draw: "spot=place,..." (8 early spots, 3 late, then "lisk=place")',
    fragments_found        = 'places aboard or seated, in the order found ("3,7,12")',
    fragments_seated       = "places seated in the hub, in order",
    fragments_guides       = "guide beams used (one is earned per seated piece)",
    fragments_read_first   = "the crew full-scanned the hub before Lisk told them (We Read It First)",
    fragments_breakthrough = "Lisk's breakthrough: the hub awake, the late three out, her fragment and coupler aboard",
    fragments_hints        = "Lisk's hints given (0-3)",
    fragments_phrase       = "the phrase spoken at the hub",
    fragments_gate_open    = "Engineering opened the gate",
    fragments_arc_done     = 'outcome: "through" (the crew flew through the gate)',
    ["fragments_met_*"]    = "Science DB profile met in this arc (lisk), set by ARC.meet",
}
M.reads = {"ostia_arc_done"}

-- The GM's state line inside a phase (the engine adds "Complete (...)" and the phase name: MISSIONS.stateLabel).
M.gm_detail = function(st, ph)
    if ph == "gate" then
        return RT.flag("fragments_gate_open") and "Gate open" or (RT.flag("fragments_phrase") and "Phrase spoken" or "Gate: phrase")
    end
    return string.format("%s: %d found, %d in", tostring(ph), #_found(), #_seated())
end

-- A jump keeps the campaign's draw (the GM sees the same spots); only "Disable" clears it.
M.gm_reset = function(st, target)
    RT.cancelTimer("fragments_end")
    RT.cancelTimer("fragments_through")
    _clearWorld(st)
    ARC.resetState(M, st)
    if RT.hasUpgrade("resonance_coupler") then RT.revokeUpgrade("resonance_coupler") end
    MISSIONS.gmClearFlags("fragments", function(name) return target ~= nil and name == "fragments_layout" end)
end

M.completed = {
    lisk = function(st)
        local L = _ensureLayout()
        _addFound(L.place_of[L.spots[1]])   -- the crew showed her one
        RT.flag("fragments_breakthrough", true)
        if L.lisk then _addFound(L.lisk) end
        ARC.meet("fragments", "lisk_profile", "Teodora Lisk")
        RT.grantUpgrade("resonance_coupler", "Professor Lisk's resonance coupler")
    end,
    hunt = function(st)
        for place = 1, 12 do _addFound(place) end
        for place = 1, 12 do _addSeated(place) end
        RT.flag("fragments_guides", 11)
    end,
}

local _jump = ARC.jumper("fragments")

M.gm_states = {
    {key = "scatter", label = "→ Scatter", fn = _jump("scatter")},
    {key = "lisk",    label = "→ Lisk",    fn = _jump("lisk")},
    {key = "hunt",    label = "→ Hunt",    fn = _jump("hunt")},
    {key = "gate",    label = "→ Gate",    fn = _jump("gate")},
    {key = "done_through", label = "→ Done: Through", fn = _jump("done", function()
        RT.flag("fragments_phrase", true)
        RT.flag("fragments_gate_open", true)
        RT.flag("fragments_arc_done", "through")
    end)},
}

-- The nearest fragment still lying in space (to the arc ship), or nil.
local function _nearestFrag(st)
    local p = ARC.player()
    local best, bd, bp
    for place, f in pairs(st.frags or {}) do
        if RT.valid(f) then
            local d = p and RT.dist(p, f) or 0
            if not bd or d < bd then best, bd, bp = f, d, place end
        end
    end
    return best, bp
end
M.nearestFragment = _nearestFrag

local function _listText(st)
    local L = M.layout()
    if not L then return "No draw yet." end
    local found, seated = _found(), _seated()
    local lines = {"The Twelve Fragments: the campaign's draw."}
    for _, id in ipairs(L.spots) do
        local s, place = M.SPOT[id], L.place_of[id]
        local state = _has(seated, place) and "seated" or (_has(found, place) and "aboard"
            or ((_isLate(id) and not _awake()) and "out of phase (late)" or "lying there"))
        lines[#lines + 1] = string.format("%s (%s, %d,%d): place %d, %s", id, _sector(s.x * U, s.y * U), s.x, s.y, place, state)
    end
    lines[#lines + 1] = string.format("Lisk: place %d, %s", L.lisk or 0, _has(found, L.lisk or 0) and "aboard" or "in her vault")
    lines[#lines + 1] = "The phrase: " .. table.concat(M.phraseWords(), " ")
    return table.concat(lines, "\n")
end

M.gm_actions = {
    ARC.travel("Hub", {"scatter", "lisk", "hunt", "gate"}, function() return {x = M.HUB.x * U, y = M.HUB.y * U} end),
    ARC.travel("Ostia", {"lisk", "hunt", "gate"}, _OSTIA),
    ARC.travel("Fragment", {"scatter", "lisk", "hunt"}, function(st) return (_nearestFrag(st)) end),
    {label = "List fragments", phases = {"scatter", "lisk", "hunt", "gate"}, fn = function(st)
        addGMMessage(_listText(st))
    end},
    {label = "Scan fragment", phases = {"scatter", "lisk", "hunt"}, fn = function(st)
        local f = _nearestFrag(st)
        if f then f:setScanned(true) end
    end},
    {label = "Give a fragment", phases = {"scatter", "lisk", "hunt"}, fn = function(st)
        local f, place = _nearestFrag(st)
        if not f then addGMMessage("No fragment left lying in space."); return end
        ARC.kill(f)
        _pickedUp(place)
    end},
    {label = "Seat a fragment", phases = {"hunt"}, fn = function(st)
        for _, place in ipairs(_found()) do
            if not _has(_seated(), place) then _seat(st, place); return end
        end
        addGMMessage("Nothing aboard to seat.")
    end},
    {label = "Speak the phrase", phases = {"gate"}, fn = function(st)
        RT.flag("fragments_phrase", true)
        RT.setObjective("Open the gate", false, "fragments")
        M.dbSync()
    end},
    {label = "Open the gate", phases = {"gate"}, fn = function(st)
        RT.flag("fragments_phrase", true)
        RT.flag("fragments_gate_open", true)
        _openGate(st)
        RT.setObjective("Fly through the gate", false, "fragments")
    end},
}

-- ── Achievements ────────────────────────────────────────────────────────────

if ACH and ACH.define then
    ACH.define{id = "unknown_salvage", name = "Unknown Salvage", category = "story", hidden = true,
        desc = "Take an ancient artifact aboard.",
        check = function(s) return #_found() >= 1 end}
    ACH.define{id = "six_of_twelve", name = "Six of Twelve", category = "story", hidden = true,   -- (the user, 2026-12-23)
        desc = "Take six ancient artifacts aboard.",
        check = function(s) return #_found() >= 6 end}
    ACH.define{id = "we_read_it_first", name = "We Read It First", category = "story", hidden = true,
        desc = "Find the hub before anyone tells you where it is.",
        check = function(s) return RT.flag("fragments_read_first") and true or false end}
    ACH.define{id = "through_the_gate", name = "Through the Gate", category = "story", hidden = true,
        desc = "Seat all twelve fragments, speak the phrase, and fly through.",
        check = function(s) return RT.flag("fragments_arc_done") == "through" end}
end

MISSIONS.register(M)
