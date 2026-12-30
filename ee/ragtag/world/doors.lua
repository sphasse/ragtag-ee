-- ee/ragtag/world/doors.lua
-- DOORS: the doors (the user, 2026-12-25; the design: scenarios/sandbox/plan.md, "The doors"). Folds in space, in pairs
-- far apart across the Drift: invisible but for a signature (gravity and electrical together: Science's blue and red
-- signal bands spike together in its direction), selectable and scannable on Science's radar with no blip and no label. Close (near_u, 4U)
-- it shimmers onto short-range radar, its scan gives its note (a beam frequency), and it is an enemy of the crew's ship
-- so her beams fire on it (the engine fires player beams only at enemies; nobody else is near enough to matter). Hit with
-- the right note HITS times within HIT_WINDOW seconds, it opens, and so does its partner: a wormhole at each end grows
-- (GROW_SECS), holds (OPEN_SECS) sending whatever flies into it out of the other (patrols too; either way, so a quick
-- crew can go back), and shrinks away (SHRINK_SECS). Then both doors of the pair are gone for COOLDOWN seconds. Each crossing shakes a player ship a little.
--
-- A world plugin: on/off and tuned from World Plugins -> Doors. Story-free (contract 12): asleep until DOORS.wake()
-- (the fragments arc calls it at the first ancient artifact aboard; the GM can too); what the crew has found is kept in
-- the campaign record (RT.campaign.doors: awake, found, notes, linked). The Science DB gets a section, "The doors".
--   DOORS.wake() / DOORS.sleep()      the doors in the world, or not (remembered in the save)
--   DOORS.open(key) / DOORS.close(key) open or shut one now (GM, tests)
--   DOORS.doors / DOORS.byKey          the eight (see DOORS.PAIRS)
-- Test: tests/world/doors.lua.

DOORS = DOORS or {}
local ID = "doors"
local U = 1000

-- Four pairs, far apart (150U and more), every door 25U or more from a port and clear of planets, suns,
-- minefields and the hub (the test checks). note: the beam frequency that wakes it (0-20; shown as 400 + 20n THz).
DOORS.PAIRS = {
    {id = "mid",    a = {key = "calder",     name = "The Calder door",     x = -80,  y = 10,  note = 7},
                    b = {key = "rim",        name = "The Rim door",        x = 118,  y = 0,   note = 13}},
    {id = "south",  a = {key = "cinder",     name = "The Cinder door",     x = -75,  y = 95,  note = 3},
                    b = {key = "lastchance", name = "The Lastchance door", x = 110,  y = 85,  note = 17}},
    {id = "shroud", a = {key = "halcyon",    name = "The Halcyon door",    x = 25,   y = -55, note = 11},
                    b = {key = "marches",    name = "The Marches door",    x = -140, y = 55,  note = 5}},
    -- One the crew can't miss (the user, 2026-12-28: the others went unfound): on the straight line from Port Vesper to
    -- Hob's Landing, in the Rim, their most-flown lane; its partner a back door into the Arbiter Line, past Galen
    -- toward Ostia Highport.
    {id = "lane",   a = {key = "road",       name = "The Vesper Road door", x = 52,  y = 27,  note = 9},
                    b = {key = "galen",      name = "The Galen door",      x = -60,  y = -85, note = 15}},
}
DOORS.SIGNATURE = {gravity = 0.5, electrical = 0.6, biological = 0}   -- the twin spike (blue and red)
DOORS.WORMHOLE_R = 500         -- the open gateway's radius: 1U across (the user, 2026-12-26). Fly into it to cross
DOORS.WORMHOLE_SIZE = 1000     -- its image (billboard), the same 1U
-- Both ends open together (the user, 2026-12-27: "it is strange to jump to a dot"): the partner door is a gateway too,
-- on the same clock, so a quick crew can go back. A ship comes out ahead of the far gateway along its own heading,
-- this far from its centre (outside the disc, so it isn't sent straight back), a little to either side.
DOORS.ARRIVE_SPREAD = {1000, 1300}
DOORS.ARRIVE_SIDE = 250
-- Probes cross too (the user, 2026-12-27): a probe flown into a gateway keeps going out of the far one, on the same
-- heading, to a point as far past the far gateway as its target was past this one ("clicked 5U past it: 5U past the
-- other"). One whose target was at the gateway (or inside the disc) stops just outside the far disc, here.
DOORS.PROBE_OUT = 600
-- No gravity (the user: it neither pulls nor moves anything): the stock WormHole's gravity, which does the engine's
-- teleport, is taken off and the crossing is done here (DOORS' own check of what is inside the disc).
DOORS.SHIMMER = {170, 120, 255, 255}
DOORS.GLOW_MIN = 30   -- its alpha at the edge of near_u (full: 255 at full_u)
-- The shimmer heats as the right frequency builds in it (the user, 2026-12-26): violet at rest, then red, orange and
-- near white as it nears opening, so the crew can tell it is doing something. Stops from cold (0) to open (1).
DOORS.HEAT = {
    {0.00, {170, 120, 255}},   -- violet (DOORS.SHIMMER)
    {0.33, {255,  60,  40}},   -- red
    {0.67, {255, 150,  30}},   -- orange
    {1.00, {255, 245, 200}},   -- near white
}
local function _heatRGB(h)
    h = math.max(0, math.min(1, h or 0))
    for i = 2, #DOORS.HEAT do
        local a, b = DOORS.HEAT[i - 1], DOORS.HEAT[i]
        if h <= b[1] then
            local t = (h - a[1]) / math.max(1e-6, b[1] - a[1])
            return {math.floor(a[2][1] + (b[2][1] - a[2][1]) * t + 0.5), math.floor(a[2][2] + (b[2][2] - a[2][2]) * t + 0.5),
                    math.floor(a[2][3] + (b[2][3] - a[2][3]) * t + 0.5)}
        end
    end
    return {table.unpack(DOORS.HEAT[#DOORS.HEAT][2])}
end
-- The shimmer's colour at brightness f (0 at near_u, 1 at full_u) and heat h (0 at rest, 1 open).
function DOORS.glowColor(f, h)
    local c = _heatRGB(h)
    c[4] = math.floor(DOORS.GLOW_MIN + (255 - DOORS.GLOW_MIN) * f + 0.5)
    return c
end
DOORS.HOSTILE = "Fold"         -- a door near the crew: an enemy, so player beams fire on it
DOORS.MIN_PORT_U, DOORS.MIN_PAIR_U = 25, 100   -- the placement rules (the test holds the doors to them)

VERSE.addFaction{name = DOORS.HOSTILE, color = {170, 120, 255},
    desc = "A fold in space. Not a ship, not a station: something older.", enemies = {"Independent"}}

local _P = {id = ID, name = "Doors", default_enabled = true}
_P.defaults = {
    cooldown    = 60,    -- seconds both doors of a pair are gone after one closes (the user: "a minute or so")
    open_secs   = 30,    -- the wormhole held open (the user, 2026-12-26: 30 s)
    grow_secs   = 12,    -- ... growing from nothing
    shrink_secs = 10,    -- ... shrinking away
    hits        = 3,     -- right-note beam hits that wake a door (a beam fires about every 6 s)
    hit_window  = 30,    -- ... within this many seconds
    shake       = 0.15,  -- health each crossing takes from a player ship's impulse, maneuvering, warp and reactor
    near_u      = 4,     -- close enough to see it shimmer, read its note, and fire on it (the user, 2026-12-26: 4U)
    full_u      = 2,     -- ... the shimmer brightening to full here
}
local function cfg(k) return WORLD.get(ID, k) end

DOORS.doors, DOORS.byKey = {}, {}
for _, pair in ipairs(DOORS.PAIRS) do
    for _, side in ipairs({"a", "b"}) do
        local d = pair[side]
        d.pair = pair
        d.partner = pair[side == "a" and "b" or "a"]
        DOORS.doors[#DOORS.doors + 1] = d
        DOORS.byKey[d.key] = d
    end
end

-- ── The save ─────────────────────────────────────────────────────────────────
local function _rec()
    local c = RT.campaign
    if not c then return {found = {}, notes = {}, linked = {}} end
    c.doors = c.doors or {}
    local r = c.doors
    r.found, r.notes, r.linked = r.found or {}, r.notes or {}, r.linked or {}
    return r
end
local function _save() if RT.saveCampaign then RT.saveCampaign() end end

function DOORS.awake() return _rec().awake == true end
function DOORS.found(key) return _rec().found[key] == true end
function DOORS.noteKnown(key) return _rec().notes[key] == true end
function DOORS.linked(pair_id) return _rec().linked[pair_id] == true end
function DOORS.thz(note) return 400 + 20 * note end

-- ── Text ─────────────────────────────────────────────────────────────────────
local function _sector(d) return tostring(getSectorName(d.x * U, d.y * U)) end
local function _where(d)
    local reg = VERSE.regionAt and VERSE.regionAt(d.x * U, d.y * U)
    return "sector " .. _sector(d) .. (reg and (", " .. reg.name) or ", open space")
end

-- What Science reads (the user, 2026-12-26): only this until a full scan, which takes three passes (SCAN_DEPTH) and
-- has no simple stage, so one scan gives the frequency.
DOORS.UNSCANNED = "An unusual fold in space."
DOORS.SCAN_COMPLEXITY, DOORS.SCAN_DEPTH = 2, 3
local function _scannedText(d)
    -- A clue, not an instruction (the user, 2026-12-26): it resonates at one frequency; working out that the beam
    -- lasers carry a frequency of their own is the crew's.
    return string.format("An unusual fold in space. It resonates sharply at a single frequency, %d THz, and nothing "
        .. "else. The fold strains at that frequency, as if energy tuned to it could excite it.", DOORS.thz(d.note))
end

-- ── The doors in the world ───────────────────────────────────────────────────
-- st.live[key] = {ent, state = "idle"|"growing"|"open"|"shrinking"|"cooling", t, hits, wh, near}
local _st   -- the plugin's state (set at init)

local function _kill(e) if e and e:isValid() then e:destroy() end end

-- Its radar label: none until the crew has scanned it, then its name ("Calder door"). Blank, not "Unknown": the radars
-- draw a callsign's label even where there is no blip, so any name would float on the map over a hidden door.
function DOORS.label(d)
    if DOORS.found(d.key) then return (d.name:gsub("^The ", "")) end
    return ""
end

-- Its Science description, with the stir line (or none).
function DOORS.describe(e, d, stir)
    local add = stir and (" " .. stir) or ""
    e.components.science_description = {not_scanned = DOORS.UNSCANNED .. add,
                                         friend_or_foe_identified = DOORS.UNSCANNED .. add,
                                         simple_scan = DOORS.UNSCANNED .. add, full_scan = _scannedText(d) .. add}
end

local function _makeDoor(d)
    local e = createEntity()
    e.components = {
        transform = {},
        hull = {current = 1000, max = 1000, allow_destruction = false},
        radar_signature = {gravity = DOORS.SIGNATURE.gravity, electrical = DOORS.SIGNATURE.electrical,
                           biological = DOORS.SIGNATURE.biological},
    }
    e:setPosition(d.x * U, d.y * U)
    e:setScanningParameters(DOORS.SCAN_COMPLEXITY, DOORS.SCAN_DEPTH)
    e.components.scan_state.allow_simple_scan = false   -- (one three-pass scan goes straight to full)
    DOORS.describe(e, d, nil)
    e:setCallSign(DOORS.label(d))
    e:onTakingDamage(function(self, instigator) DOORS.hit(d, instigator) end)
    return e
end

local function _live(d) return _st and _st.live[d.key] end

local function _spawn(d)
    local L = _live(d)
    if not L then return end
    _kill(L.ent)
    L.ent, L.state, L.hits, L.near = _makeDoor(d), "idle", {}, nil
end

local function _clear()
    if not _st then return end
    for _, L in pairs(_st.live) do _kill(L.ent); _kill(L.wh) end
    _st.live = {}
end

local function _build()
    _clear()
    if not (_st and DOORS.awake()) then return end
    for _, d in ipairs(DOORS.doors) do
        _st.live[d.key] = {}
        _spawn(d)
    end
end

-- ── Science DB ───────────────────────────────────────────────────────────────
local function _entryText(d)
    local lines = {string.format("Where: %s.", _where(d))}
    if DOORS.noteKnown(d.key) then
        lines[#lines + 1] = string.format("Its resonance: %d THz, sharp and single.", DOORS.thz(d.note))
    else
        lines[#lines + 1] = "Its resonance: not yet read. A full scan reads it."
    end
    if DOORS.linked(d.pair.id) then
        lines[#lines + 1] = string.format("It leads to %s (%s).", d.partner.name, _where(d.partner))
    else
        lines[#lines + 1] = "Where it leads: unknown."
    end
    return table.concat(lines, "\n\n")
end

local function _entryKV(d)
    return {["Sector"] = _sector(d), ["Resonance"] = DOORS.noteKnown(d.key) and (DOORS.thz(d.note) .. " THz") or "unknown",
            ["Leads to"] = DOORS.linked(d.pair.id) and d.partner.name or "unknown"}
end

function DOORS.dbSync()
    if not (SCIDB and SCIDB.addSection and SCIDB.has("people")) then return end
    local any = false
    for _, d in ipairs(DOORS.doors) do if DOORS.found(d.key) then any = true end end
    if not any then
        for _, d in ipairs(DOORS.doors) do SCIDB.removeEntry("doors_" .. d.key) end
        SCIDB.removeEntry("doors_section")
        return
    end
    local crossed = false
    for _, pair in ipairs(DOORS.PAIRS) do if DOORS.linked(pair.id) then crossed = true end end
    local intro = "Folds in space, found round the Drift: invisible but for a hum on Science's signal bands, where gravity "
        .. "and an electrical signature spike together. Each resonates at a single frequency of its own."
        .. (crossed and " Excited at that frequency, a fold opens for a little while into a passage to another, far away."
            or "")
    local sec = SCIDB.addSection("doors_section", "The doors", intro)
    if sec then pcall(function() sec:setLongDescription(intro) end) end   -- (an existing section: its text follows the save)
    for _, d in ipairs(DOORS.doors) do
        local key = "doors_" .. d.key
        if DOORS.found(d.key) then
            if SCIDB.has(key) then
                local e = SCIDB.get(key)
                e:setLongDescription(_entryText(d))
                for k, v in pairs(_entryKV(d)) do pcall(function() SCIDB.setKV(e, k, v) end) end
            else
                SCIDB.addEntryOnce(key, "doors_section", d.name, _entryText(d), _entryKV(d))
            end
        elseif SCIDB.has(key) then
            SCIDB.removeEntry(key)
        end
    end
end
if SCIDB and SCIDB.onSync then SCIDB.onSync(function() DOORS.dbSync() end) end

local function _mark(field, key)
    local r = _rec()
    if r[field][key] then return false end
    r[field][key] = true
    _save()
    DOORS.dbSync()
    return true
end

-- ── Waking a door: the beam note ─────────────────────────────────────────────
-- What Science's sensors show of a door: a pop-up on Science (RT.popup), not a log line.
local function _science(ship, text) RT.popup(ship, "science", text) end

function DOORS.hit(d, instigator)
    local L = _live(d)
    if L and L.ent and L.ent:isValid() then L.ent:setHull(1000) end   -- (nothing hurts it)
    local p = RT.playerShip(instigator)
    if not (L and p and L.state == "idle") then return end
    -- No log line on a hit, right or wrong (the user, 2026-12-27): the glow's heat is the only sign of progress.
    if p:getBeamFrequency() ~= d.note then return end
    local now = getScenarioTime()
    local keep = {}
    for _, t in ipairs(L.hits) do if now - t <= cfg("hit_window") then keep[#keep + 1] = t end end
    keep[#keep + 1] = now
    L.hits = keep
    if #keep >= cfg("hits") then DOORS.open(d.key) end
end

-- ── The wormhole ─────────────────────────────────────────────────────────────
local function _shake(p)
    local s = cfg("shake")
    if s <= 0 then return end
    for _, sys in ipairs({"impulse", "maneuver", "warp", "reactor"}) do
        pcall(function()
            if p:hasSystem(sys) then p:setSystemHealth(sys, math.max(-1, p:getSystemHealth(sys) - s)) end
        end)
    end
end

local function _crossed(d, target)
    local p = RT.playerShip(target)
    if not p then return end   -- (anything else just goes through: patrols follow)
    _shake(p)
    _science(p, string.format("Science sensors place us at %s, %s: we came out of the other door.", d.partner.name,
        _where(d.partner)))
    -- (Nothing for Engineering: the damage from the crossing shows on its own board.)
    _mark("found", d.partner.key)
    _mark("linked", d.pair.id)
    if ACH and ACH.award then ACH.award("through_a_door") end
    RT.emit("door_crossed", {from = d.key, to = d.partner.key, ship = p:getCallSign()}, "normal")
end

local function _setSize(L, f)
    local wh = L.wh
    if not (wh and wh:isValid()) then return end
    f = math.max(0, math.min(1, f))
    L.f = f
    pcall(function() wh.components.billboard_render.size = DOORS.WORMHOLE_SIZE * f end)
    pcall(function() wh.components.radar_trace.radius = DOORS.WORMHOLE_R * f end)
end

-- The gateway's current radius (0 when shut).
function DOORS.radius(key)
    local L = _st and _st.live[key]
    return (L and L.wh and L.wh:isValid()) and DOORS.WORMHOLE_R * (L.f or 0) or 0
end

-- A probe through the gateway at d: out just past the far disc on its heading (towards its target, or its last
-- heading if it had already stopped), its target moved to the same distance and direction past the far gateway as it
-- was past this one, or to where it comes out if that is nearer (it stops there; the engine's arrival still fires).
local function _sendProbe(d, o)
    local px, py = o:getPosition()
    local cx, cy = d.x * U, d.y * U
    local mt = o.components.move_to
    local tgt = mt and mt.target
    local dx, dy, rest = nil, nil, 0
    if tgt and tgt[1] then
        dx, dy = tgt[1] - px, tgt[2] - py
        rest = math.sqrt((tgt[1] - cx) ^ 2 + (tgt[2] - cy) ^ 2)
    end
    if not dx or dx * dx + dy * dy < 1 then
        local ok, rot = pcall(function() return o:getRotation() end)
        local a = math.rad(ok and rot or 0)
        dx, dy, rest = math.cos(a), math.sin(a), 0
    end
    local n = math.sqrt(dx * dx + dy * dy)
    dx, dy = dx / n, dy / n
    local fx, fy = d.partner.x * U, d.partner.y * U
    local out = DOORS.PROBE_OUT
    o:setPosition(fx + dx * out, fy + dy * out)
    if mt then
        local go = math.max(rest, out)
        mt.target = {fx + dx * go, fy + dy * go}
    end
    RT.emit("door_probe", {from = d.key, to = d.partner.key}, "low")
end

-- Anything that has flown inside an open disc goes through, either way: out ahead of the far gateway along its heading
-- (DOORS.ARRIVE_SPREAD, outside that disc), keeping its speed. Ships (an impulse engine), never one docked (a launch
-- in its clamp goes with its carrier), and probes (_sendProbe); each once in 3 s from each end.
local function _transit(d, L, now)
    local r = DOORS.WORMHOLE_R * (L.f or 0)
    if r < 50 then return end
    L.sent = L.sent or {}
    for _, o in ipairs(getObjectsInRadius(d.x * U, d.y * U, r) or {}) do
        if o ~= L.wh and o ~= L.ent and o:isValid() and now - (L.sent[o] or -99) > 3
                and not o.components.impulse_engine and isObjectType(o, "ScanProbe") then
            L.sent[o] = now
            _sendProbe(d, o)
        elseif o ~= L.wh and o ~= L.ent and o:isValid() and o.components.impulse_engine
                and not (o.getDockedWith and o:getDockedWith()) and now - (L.sent[o] or -99) > 3 then
            local ok, rot = pcall(function() return o:getRotation() end)
            local a = math.rad(ok and rot or 0)
            local s = DOORS.ARRIVE_SPREAD[1] + math.random() * (DOORS.ARRIVE_SPREAD[2] - DOORS.ARRIVE_SPREAD[1])
            local side = (math.random() * 2 - 1) * DOORS.ARRIVE_SIDE
            o:setPosition(d.partner.x * U + math.cos(a) * s - math.sin(a) * side,
                          d.partner.y * U + math.sin(a) * s + math.cos(a) * side)
            L.sent[o] = now
            _crossed(d, o)
        end
    end
end

-- One end's gateway, starting to grow at t.
local function _openEnd(d, L, t)
    local wh = WormHole():setPosition(d.x * U, d.y * U)
    wh.components.gravity = nil        -- no pull, no engine teleport: _transit does the crossing
    wh.components.avoid_object = nil   -- (patrols on the crew's tail may follow it in)
    L.wh, L.state, L.t, L.hits, L.sent = wh, "growing", t, {}, {}
    _setSize(L, 0)
end

-- Open a door: both ends of its pair, on one clock (they grow, hold and shrink together).
function DOORS.open(key)
    local d = DOORS.byKey[key]
    local L, P = d and _live(d), d and _live(d.partner)
    if not (L and L.state == "idle" and L.ent and L.ent:isValid()) then return false end
    if not (P and P.state == "idle" and P.ent and P.ent:isValid()) then return false end
    local t = getScenarioTime()
    _openEnd(d, L, t)
    _openEnd(d.partner, P, t)
    -- The doors themselves go now, at both ends (the user, 2026-12-27): nothing left to target or scan while the
    -- gateways are open, only the gateways (no hull: not targetable). They stay gone through the cooldown.
    _kill(L.ent); _kill(P.ent)
    L.ent, P.ent = nil, nil
    RT.emit("door_opened", {door = d.key, partner = d.partner.key}, "normal")
    return true
end

-- Shut a door now (the GM): both ends shrink away at once, and the pair cools down.
function DOORS.close(key)
    local d = DOORS.byKey[key]
    if not d then return false end
    local done = false
    for _, e in ipairs({d, d.partner}) do
        local L = _live(e)
        if L and (L.state == "growing" or L.state == "open") then
            L.state, L.t = "shrinking", getScenarioTime()
            done = true
        end
    end
    return done
end

local function _cool(pair)
    for _, d in ipairs({pair.a, pair.b}) do
        local L = _live(d)
        if L then
            _kill(L.ent); _kill(L.wh)
            L.ent, L.wh, L.state, L.t = nil, nil, "cooling", getScenarioTime()
        end
    end
end

-- ── Who a door answers ───────────────────────────────────────────────────────
-- A door shows itself (the shimmer, the enemy flag the beams need) only to a ship it answers. The user, 2026-12-28: it
-- answers the artifacts, so the ship carrying one, and not its launch. The story says which ship that is (contract 12:
-- this plugin reads no story flag): the fragments arc registers the rule with DOORS.attunedBy(fn(ship) -> bool).
-- With no rule, every player ship (the labs, the doors' own test). Returns the rule it replaced.
function DOORS.attunedBy(fn)
    local prev = DOORS._attuned
    DOORS._attuned = fn
    return prev
end
function DOORS.attuned(ship)
    if not RT.valid(ship) then return false end
    if not DOORS._attuned then return true end
    local ok, yes = pcall(DOORS._attuned, ship)
    return (ok and yes) and true or false
end
-- What answers the door aboard that ship, when the rule says (a string: "the artifacts in the Magpie's hold"), else nil.
function DOORS.answerer(ship)
    if not (DOORS._attuned and RT.valid(ship)) then return nil end
    local ok, v = pcall(DOORS._attuned, ship)
    return (ok and type(v) == "string") and v or nil
end

-- Science's reading of a door hints at what answers it (the user, 2026-12-28: the artifacts more energized the closer
-- the ship gets): a line added to every stage of its description, by the nearest answering ship's distance (U).
DOORS.STIR = {
    {2,  "From %s, a clear tone answers it."},
    {4,  "From %s, a strong thrum answers it, rising as the ship closes."},
    {10, "From %s, a low hum answers it, in step."},
    {20, "From %s, a faint warmth answers it."},
}
function DOORS.stirText(who, dist_u)
    if not who then return nil end
    for _, b in ipairs(DOORS.STIR) do
        if dist_u <= b[1] then return string.format(b[2], who) end
    end
    return nil
end

-- ── Each frame ───────────────────────────────────────────────────────────────
-- The nearest player ship the door answers, and its distance.
local function _nearest(d)
    local best, bd = nil, math.huge
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) and DOORS.attuned(p) then
            local x, y = p:getPosition()
            local dist = math.sqrt((x - d.x * U) ^ 2 + (y - d.y * U) ^ 2)
            if dist < bd then best, bd = p, dist end
        end
    end
    return best, bd
end

local _tickEntity   -- (below)

local function _tickDoor(d, now)
    local L = _live(d)
    if not L then return end
    if L.state == "cooling" then
        if now - L.t >= cfg("cooldown") then _spawn(d) end
        return
    end
    local e = L.ent
    if e and e:isValid() then _tickEntity(d, L, e, now) end
    -- The wormhole's life (the door itself is gone once it opens).
    if L.state == "growing" then
        local f = (now - L.t) / math.max(0.1, cfg("grow_secs"))
        _setSize(L, f)
        if f >= 1 then L.state, L.t = "open", now end
    elseif L.state == "open" then
        if now - L.t >= cfg("open_secs") then L.state, L.t = "shrinking", now end
    elseif L.state == "shrinking" then
        local f = 1 - (now - L.t) / math.max(0.1, cfg("shrink_secs"))
        _setSize(L, f)
        if f <= 0 then _cool(d.pair); return end
    end
    if L.wh then _transit(d, L, now) end
end

-- A door's own entity, each frame while it is there: its label, glow, heat, and a full scan read.
_tickEntity = function(d, L, e, now)
    local label = DOORS.label(d)   -- (follows the save: a scan, a crossing, the GM's reveal or forget)
    if e:getCallSign() ~= label then e:setCallSign(label) end
    -- Near the crew: it shimmers on short-range radar, and her beams may fire on it.
    local p, dist = _nearest(d)
    -- What answers it stirs in Science's reading, more as the ship closes.
    local stir = p and DOORS.stirText(DOORS.answerer(p), dist / U) or nil
    if stir ~= L.stir then
        L.stir = stir
        DOORS.describe(e, d, stir)
    end
    local near = p ~= nil and dist <= cfg("near_u") * U
    if near ~= L.near then
        L.near, L.glow = near, nil
        if near then
            e.components.radar_trace = {icon = "radar/blip.png", radius = 200, min_size = 10, max_size = 24,
                                        color = DOORS.glowColor(0)}
            e:setFaction(DOORS.HOSTILE)
        else
            e.components.radar_trace = nil
            e.components.faction = nil
        end
    end
    -- Its heat: the right-frequency hits still inside hit_window, of the hits it takes (old ones cool off); full while
    -- the gateway is open.
    if L.state == "idle" then
        local keep = {}
        for _, t in ipairs(L.hits or {}) do if now - t <= cfg("hit_window") then keep[#keep + 1] = t end end
        L.hits = keep
        L.heat = #keep / math.max(1, cfg("hits"))
    else
        L.heat = 1
    end
    -- The shimmer brightens as the ship closes: faint at near_u, full at full_u (in ten steps), coloured by its heat.
    if near then
        local nu, fu = cfg("near_u") * U, cfg("full_u") * U
        local f = math.max(0, math.min(1, (nu - dist) / math.max(1, nu - fu)))
        local lvl = math.floor(f * 10 + 0.5)
        if (lvl ~= L.glow or L.heat ~= L.shown_heat) and e.components.radar_trace then
            L.glow, L.shown_heat = lvl, L.heat
            e.components.radar_trace.color = DOORS.glowColor(lvl / 10, L.heat)
        end
    end
    -- A full scan by a player ship (three passes, from wherever Science can scan it): found, and its frequency read.
    for _, ps in ipairs(RT.players or {}) do
        if RT.valid(ps) and e:isScannedBy(ps) then
            if _mark("found", d.key) then _science(ps, "Science sensors have logged " .. d.name .. ", " .. _where(d) .. ".") end
            if _mark("notes", d.key) then
                _science(ps, string.format("Science sensors show %s resonates at a single frequency: %d THz.", d.name,
                    DOORS.thz(d.note)))
            end
        end
    end
end

function _P.init(state)
    _st = state
    state.live = {}
    _build()
    DOORS.dbSync()
end

function _P.update(state, delta, now)
    _st = state
    if not DOORS.awake() then return end
    if next(state.live) == nil then _build() end
    for _, d in ipairs(DOORS.doors) do _tickDoor(d, now) end
end

function _P.cleanup(state)
    _st = state
    _clear()
end

-- ── Waking and sleeping ──────────────────────────────────────────────────────
function DOORS.wake()
    local r = _rec()
    if r.awake then return false end
    r.awake = true
    _save()
    if _st and WORLD.isEnabled(ID) then _build() end
    log("[DOORS] the doors are awake")
    return true
end

function DOORS.sleep()
    local r = _rec()
    r.awake = false
    _save()
    _clear()
end

-- Back to undiscovered (the GM, for testing): nothing found, read or crossed, the Science DB section gone, and every
-- door made again unscanned, idle and unlabelled (an open wormhole or a cooldown ends). Awake stays as it is.
function DOORS.forget()
    local r = _rec()
    r.found, r.notes, r.linked = {}, {}, {}
    _save()
    DOORS.dbSync()
    if _st and DOORS.awake() and WORLD.isEnabled(ID) then _build() end
end

-- A door's live state, for the GM and the tests: "idle" | "growing" | "open" | "shrinking" | "cooling" | nil.
function DOORS.stateOf(key) local L = _st and _st.live[key]; return L and L.state end
function DOORS.entity(key) local L = _st and _st.live[key]; return L and L.ent end
function DOORS.wormhole(key) local L = _st and _st.live[key]; return L and L.wh end

-- ── GM ───────────────────────────────────────────────────────────────────────
function DOORS.statusText()
    local lines = {string.format("DOORS: %s. Cooldown %ds, open %ds, %d hits in %ds, shake %.2f.",
        DOORS.awake() and "awake" or "asleep (the first ancient artifact aboard wakes them)", cfg("cooldown"),
        cfg("open_secs"), cfg("hits"), cfg("hit_window"), cfg("shake"))}
    for _, d in ipairs(DOORS.doors) do
        local L = _st and _st.live[d.key]
        local stt = L and L.state or "-"
        if L and L.state == "cooling" then
            stt = string.format("cooling %ds", math.max(0, math.ceil(cfg("cooldown") - (getScenarioTime() - L.t))))
        end
        lines[#lines + 1] = string.format("  %s (%s), %d THz: %s%s%s%s", d.name, _sector(d), DOORS.thz(d.note), stt,
            DOORS.found(d.key) and ", found" or "", DOORS.noteKnown(d.key) and ", note known" or "",
            DOORS.linked(d.pair.id) and ", linked" or "")
    end
    return table.concat(lines, "\n")
end

local function _gmShip()
    for _, obj in ipairs(getGMSelection() or {}) do
        local p = RT.playerShip(obj)
        if p then return p end
    end
    local p = RT.players[1]
    if RT.valid(p) then return p end
end

local function _cycle(list, cur)
    for i, v in ipairs(list) do if v == cur then return list[i % #list + 1] end end
    return list[1]
end

local function _doorList(add, back, verb, fn)
    clearGMFunctions()
    add("← Back to Doors", back)
    for _, d in ipairs(DOORS.doors) do
        add(verb .. " " .. d.name:gsub("^The ", ""):gsub(" door$", ""), function() fn(d); back() end)
    end
end

function _P.gmMenu(add, showSelf)
    add("Door status", function() addGMMessage(DOORS.statusText()) end)
    add("Awake: " .. (DOORS.awake() and "ON" or "OFF"), function()
        if DOORS.awake() then DOORS.sleep() else DOORS.wake() end
        showSelf()
    end)
    add("Reveal all doors", function()
        local r = _rec()
        for _, d in ipairs(DOORS.doors) do r.found[d.key], r.notes[d.key] = true, true end
        for _, pair in ipairs(DOORS.PAIRS) do r.linked[pair.id] = true end
        _save(); DOORS.dbSync()
        addGMMessage("Every door found, its note known and its partner named in the Science DB.")
    end)
    add("Forget all doors", function()
        DOORS.forget()
        addGMMessage("Every door hidden again: nothing found, no note known, nothing crossed, the Science DB section "
            .. "gone, every door back unscanned with no label. (The Long Way Round, if earned, stays earned.)")
    end)
    add("Open a door...", function() _doorList(add, showSelf, "Open", function(d)
        if not DOORS.open(d.key) then addGMMessage(d.name .. " can't open now (asleep, cooling or already open).") end
    end) end)
    add("Close a door...", function() _doorList(add, showSelf, "Close", function(d) DOORS.close(d.key) end) end)
    add("End cooldowns", function()
        for _, d in ipairs(DOORS.doors) do
            local L = _live(d)
            if L and L.state == "cooling" then _spawn(d) end
        end
    end)
    add("Ship to a door...", function() _doorList(add, showSelf, "Ship →", function(d)
        local p = _gmShip()
        if p then p:setPosition(d.x * U + 8 * U, d.y * U) end   -- (outside near_u: the approach can be tested)
    end) end)
    add("Cooldown: " .. cfg("cooldown") .. "s", function()
        WORLD.set(ID, "cooldown", _cycle({30, 60, 120, 300}, cfg("cooldown"))); showSelf()
    end)
    add("Open time: " .. cfg("open_secs") .. "s", function()
        WORLD.set(ID, "open_secs", _cycle({15, 30, 60, 120}, cfg("open_secs"))); showSelf()
    end)
    add("Hits to wake: " .. cfg("hits"), function()
        WORLD.set(ID, "hits", _cycle({1, 2, 3, 5}, cfg("hits"))); showSelf()
    end)
    add(string.format("Shake: %.2f", cfg("shake")), function()
        WORLD.set(ID, "shake", _cycle({0, 0.1, 0.15, 0.3}, cfg("shake"))); showSelf()
    end)
end

WORLD.register(_P)

-- Hidden: going through a door (the user, 2026-12-25). The check reads the save, so an older crossing counts too.
if ACH and ACH.define then
    ACH.define{id = "through_a_door", name = "The Long Way Round", category = "exploration", hidden = true,
        desc = "Go through one of the makers' doors.",
        check = function()
            for _, pair in ipairs(DOORS.PAIRS) do if DOORS.linked(pair.id) then return true end end
            return false
        end}
end
