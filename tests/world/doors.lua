-- The doors (DOORS, ee/ragtag/world/doors.lua): asleep until woken (the fragments arc wakes them at the first ancient
-- artifact aboard); the placement rules (pairs far apart, every door clear of ports, planets and suns); a door's
-- signature (gravity and electrical: Science's twin spike) with no blip and no model far off; a far scan finds it (the
-- Science DB section and entry), a near one reads its note and it shimmers on radar and is an enemy of the ship; a wrong
-- note does nothing, the right one three times opens it and its partner; both wormholes grow to full size, one sends
-- the ship (shaken, out ahead of the far gateway) and a patrol to the partner door, and the far one brings it back;
-- they shrink together; probes launched through stop as far past the far gateway as they were sent past the near one; both doors of the pair gone for the cooldown, then back; the save; the GM menu;
-- the plugin off. Timings shortened with the plugin's settings.
-- Not covered: Science's signal bands as drawn (a client screen), a real Weapons screen's targeting click.

T.suite("world")

local U = 1000
local A, cal, rim
local function dist(e, x, y)
    local ex, ey = e:getPosition()
    return math.sqrt((ex - x) ^ 2 + (ey - y) ^ 2)
end
local function setFreq(p, n) p.components.beam_weapons.frequency = n end
local function beam(e, p) applyDamageToEntity(e, 5, {type = "energy", instigator = p}) end
local story_rule   -- the fragments arc's rule (which ship a door answers), set aside: this test's ship carries nothing

T.step("setup: asleep", function()
    A = T.P()
    story_rule = DOORS.attunedBy(nil)   -- (no rule: every player ship)
    T.check("setup: the story registered its rule", story_rule ~= nil)
    T.check("setup: the plugin runs", WORLD.isEnabled("doors"))
    T.eq("default: open 30 s", WORLD.get("doors", "open_secs"), 30)
    T.eq("default: glow from 4U", WORLD.get("doors", "near_u"), 4)
    T.eq("default: full glow at 2U", WORLD.get("doors", "full_u"), 2)
    WORLD.set("doors", "grow_secs", 1)
    WORLD.set("doors", "open_secs", 2)
    WORLD.set("doors", "shrink_secs", 1)
    WORLD.set("doors", "cooldown", 2)
    cal, rim = DOORS.byKey.calder, DOORS.byKey.rim
    T.check("asleep: no door in the world", DOORS.entity("calder") == nil)
    T.check("asleep: nothing found", not DOORS.found("calder"))
end)

-- ── Placement ────────────────────────────────────────────────────────────────
T.step("placement: far apart, clear of ports, planets and suns", function()
    for _, pair in ipairs(DOORS.PAIRS) do
        local d = math.sqrt((pair.a.x - pair.b.x) ^ 2 + (pair.a.y - pair.b.y) ^ 2)
        T.check("pair " .. pair.id .. ": " .. DOORS.MIN_PAIR_U .. "U or more apart", d >= DOORS.MIN_PAIR_U, string.format("%.0fU", d))
    end
    for _, door in ipairs(DOORS.doors) do
        for _, s in ipairs(VERSE.STATIONS) do
            local d = math.sqrt((door.x - s.x) ^ 2 + (door.y - s.y) ^ 2)
            if d < DOORS.MIN_PORT_U then T.check(door.name .. " clear of " .. s.cs, false, string.format("%.0fU", d)) end
        end
        for _, list in ipairs({VERSE.PLANETS, VERSE.STARS}) do
            for _, b in ipairs(list) do
                local d = math.sqrt((door.x - b.x) ^ 2 + (door.y - b.y) ^ 2) - b.r
                if d < 10 then T.check(door.name .. " clear of " .. b.name, false, string.format("%.0fU", d)) end
            end
        end
        T.check(door.name .. ": a note 0-20", door.note >= 0 and door.note <= 20)
    end
    -- One on the crew's most-flown lane (2026-12-28): within 2U of the straight line from Port Vesper to Hob's Landing.
    local r = DOORS.byKey.road
    local vx, vy = VERSE.at("Port Vesper", 0, 0)
    local hx, hy = VERSE.at("Hob's Landing", 0, 0)
    vx, vy, hx, hy = vx / U, vy / U, hx / U, hy / U
    local off = math.abs((hx - vx) * (vy - r.y) - (vx - r.x) * (hy - vy)) / math.sqrt((hx - vx) ^ 2 + (hy - vy) ^ 2)
    T.check("the Vesper Road door: on the Vesper - Hob's lane", off <= 2, string.format("%.1fU off", off))
    local t = ((r.x - vx) * (hx - vx) + (r.y - vy) * (hy - vy)) / ((hx - vx) ^ 2 + (hy - vy) ^ 2)
    T.check("the Vesper Road door: between the two ports", t > 0.2 and t < 0.8, string.format("%.2f", t))
end)

-- ── Woken ────────────────────────────────────────────────────────────────────
T.step("woken: eight doors, invisible", function()
    T.check("wake: true the first time", DOORS.wake())
    T.check("wake: false again (once)", not DOORS.wake())
    for _, door in ipairs(DOORS.doors) do
        local e = DOORS.entity(door.key)
        T.check(door.name .. ": in the world", e ~= nil and e:isValid())
    end
    local e = DOORS.entity("calder")
    local sig = e.components.radar_signature
    T.check("signature: gravity and electrical (the twin spike)", sig and sig.gravity > 0 and sig.electrical > 0)
    T.check("far: no radar blip", e.components.radar_trace == nil)
    T.check("far: no 3D model", e.components.mesh_render == nil and e.components.billboard_render == nil)
    T.check("far: scannable (Science selects it)", e.components.scan_state ~= nil and e.components.science_description ~= nil)
    T.check("far: no faction (nothing fires on it)", e.components.faction == nil)
    T.eq("label: none before a scan (no name floating on the radar)", e:getCallSign(), "")
    T.eq("awake: kept in the save", RT.campaign.doors.awake, true)
    -- Science scans it from 20U.
    A:setPosition(cal.x * U + 20 * U, cal.y * U)
end)
T.wait(0.5)
T.step("before a scan: an unusual fold", function()
    local e = DOORS.entity("calder")
    T.eq("unscanned: an unusual fold in space", e:getDescription("notscanned"), DOORS.UNSCANNED)
    T.eq("no simple stage: the same", e:getDescription("simplescan"), DOORS.UNSCANNED)
    T.eq("a triple scan (depth 3)", e:scanningChannelDepth(), 3)
    T.check("one scan goes straight to full (no simple stage)", e.components.scan_state.allow_simple_scan == false)
    T.check("unscanned: not found", not DOORS.found("calder"))
    -- Science's full scan, from 20U.
    e:setScanStateByFaction(A:getFaction(), "fullscan")
end)
T.wait(0.5)
T.step("found: the Science DB", function()
    T.check("found", DOORS.found("calder"))
    T.check("the frequency read by the full scan, from 20U", DOORS.noteKnown("calder"))
    T.check("full scan: the frequency", DOORS.entity("calder"):getDescription("fullscan"):find(DOORS.thz(cal.note) .. " THz", 1, true) ~= nil)
    T.check("DB: the section", SCIDB.has("doors_section"))
    T.check("DB: its entry", SCIDB.has("doors_calder"))
    T.check("DB: not its partner yet", not SCIDB.has("doors_rim"))
    T.eq("label: its name once scanned", DOORS.entity("calder"):getCallSign(), "Calder door")
    T.eq("label: its partner still none", DOORS.entity("rim"):getCallSign(), "")
    A:setPosition(cal.x * U + 4.5 * U, cal.y * U)
end)
T.wait(0.5)
T.step("4.5U: still no glow", function()
    local e = DOORS.entity("calder")
    T.check("4.5U: no glow on radar", e.components.radar_trace == nil)
    T.check("4.5U: nothing to fire at", e.components.faction == nil)
    A:setPosition(cal.x * U + 3 * U, cal.y * U)
end)
T.wait(0.5)
T.step("near: it shimmers, it's an enemy, its note", function()
    local e = DOORS.entity("calder")
    T.check("near: on short-range radar", e.components.radar_trace ~= nil)
    local a3 = e.components.radar_trace.color[4]
    T.check("3U: the glow half bright (faint at 4U, full at 2U)", a3 > DOORS.GLOW_MIN and a3 < 255, a3)
    local c0 = e.components.radar_trace.color
    T.check("cold: violet", c0[1] == 170 and c0[2] == 120 and c0[3] == 255, table.concat(c0, ","))
    T.check("near: an enemy of the ship (her beams fire)", A:isEnemy(e))
    T.check("near: the note", e:getDescription("fullscan"):find(DOORS.thz(cal.note) .. " THz", 1, true) ~= nil, e:getDescription("fullscan"))
    T.check("note: read", DOORS.noteKnown("calder"))
    T.check("DB: the note", SCIDB.get("doors_calder"):getLongDescription():find(DOORS.thz(cal.note) .. " THz", 1, true) ~= nil)
    -- A clue, not an instruction: nothing the crew reads says beams or lasers.
    local said = (e:getDescription("fullscan") .. " " .. SCIDB.get("doors_calder"):getLongDescription() .. " "
        .. SCIDB.get("doors_section"):getLongDescription()):lower()
    T.check("no hint: the scan and DB never say beam or laser", not said:find("beam", 1, true) and not said:find("laser", 1, true), said)
    T.check("the clue: it resonates at one frequency", said:find("resonates", 1, true) ~= nil)
    T.check("not crossed: the section doesn't say it opens", not said:find("passage", 1, true))
    -- A wrong note.
    setFreq(A, (cal.note + 5) % 21)
    beam(e, A); beam(e, A); beam(e, A)
end)
T.wait(0.3)
T.step("a wrong note scatters", function()
    T.eq("wrong: still idle", DOORS.stateOf("calder"), "idle")
    local e = DOORS.entity("calder")
    T.check("wrong: nothing hurt it", e:getHull() >= 999, e:getHull())
    setFreq(A, cal.note)
    beam(e, A); beam(e, A)
    A:setPosition(cal.x * U + 1.5 * U, cal.y * U)
end)
T.wait(0.3)
T.step("two right hits: not yet", function()
    T.eq("two: still idle", DOORS.stateOf("calder"), "idle")
    local c2 = DOORS.entity("calder").components.radar_trace.color
    T.eq("1.5U: the glow at full", c2[4], 255)
    T.check("two of three hits: heated to orange", c2[1] == 255 and c2[2] > 100 and c2[3] < 100, table.concat(c2, ","))
    -- Let it cool: the hits leave the window (shortened for the test), and it goes back to violet.
    WORLD.set("doors", "hit_window", 0.5)
end)
T.wait(1)
T.step("cooled: violet again, and the hits forgotten", function()
    local c = DOORS.entity("calder").components.radar_trace.color
    T.check("cooled: violet", c[1] == 170 and c[3] == 255, table.concat(c, ","))
    WORLD.set("doors", "hit_window", 30)
    local e = DOORS.entity("calder")
    beam(e, A); beam(e, A)
end)
T.wait(0.3)
T.step("two right hits again: still not open (the old ones gone)", function()
    T.eq("two again: still idle", DOORS.stateOf("calder"), "idle")
    WORLD.set("doors", "open_secs", 5)   -- (room to cross, come back and let a patrol follow)
    beam(DOORS.entity("calder"), A)
end)
T.wait(0.3)
T.step("three right hits: it opens, and so does the far end", function()
    T.check("opening: growing", DOORS.stateOf("calder") == "growing" or DOORS.stateOf("calder") == "open", DOORS.stateOf("calder"))
    local wh = DOORS.wormhole("calder")
    T.check("opening: a wormhole", wh ~= nil and wh:isValid())
    T.check("no gravity: nothing pulled", wh.components.gravity == nil)
    T.check("nothing steers round it (patrols may follow)", wh.components.avoid_object == nil)
    local far = DOORS.wormhole("rim")
    T.check("far end: a wormhole too", far ~= nil and far:isValid())
    T.eq("far end: on the same clock", DOORS.stateOf("rim"), DOORS.stateOf("calder"))
    T.check("far end: no gravity either", far and far.components.gravity == nil)
    T.check("opening: the doors themselves gone at both ends (nothing to target)",
        DOORS.entity("calder") == nil and DOORS.entity("rim") == nil)
    T.check("opening: the gateway has no hull (not targetable)", wh.components.hull == nil)
end)
T.waitFor("open: full size", function() return DOORS.stateOf("calder") == "open" end, 3)
local imp0
T.step("open: 1U across", function()
    local wh = DOORS.wormhole("calder")
    T.eq("open: radius 0.5U (1U across)", DOORS.radius("calder"), 500)
    T.eq("far end: open, 1U across too", DOORS.radius("rim"), 500)
    T.eq("open: its image 1U", wh.components.billboard_render.size, 1000)
    -- Just outside the disc: nothing moves the ship.
    A:setPosition(cal.x * U + 800, cal.y * U)
end)
T.wait(1)
T.step("outside the disc: not pulled, not sent", function()
    T.check("outside: still 0.8U off", math.abs(dist(A, cal.x * U, cal.y * U) - 800) < 20, dist(A, cal.x * U, cal.y * U))
    imp0 = A:getSystemHealth("impulse")
    A:setRotation(0)                              -- heading east
    A:setPosition(cal.x * U + 200, cal.y * U)   -- into the disc
end)
T.waitFor("crossed: at the Rim door", function() return dist(A, rim.x * U, rim.y * U) < 1500 end, 3)
local patrol
T.step("crossed: out ahead of the far gateway, outside its disc", function()
    local d = dist(A, rim.x * U, rim.y * U)
    T.check("arrived: outside the far disc (1-1.3U out)", d >= 1000 and d <= 1350, d)
    local ax = A:getPosition()
    T.check("arrived: ahead along the heading (east of it)", ax > rim.x * U + 900, ax - rim.x * U)
end)
T.wait(0.5)
T.step("not sent straight back", function()
    T.check("still at the Rim side", dist(A, rim.x * U, rim.y * U) < 1500, dist(A, rim.x * U, rim.y * U))
end)
T.step("crossed", function()
    T.check("crossed: shaken", A:getSystemHealth("impulse") < imp0, A:getSystemHealth("impulse"))
    T.check("crossed: linked", DOORS.linked("mid"))
    T.check("crossed: the hidden achievement (The Long Way Round)", ACH.has("through_a_door"))
    T.check("achievement: hidden", ACH.defs.through_a_door and ACH.defs.through_a_door.hidden == true)
    T.check("crossed: the partner found", DOORS.found("rim"))
    T.check("DB: the partner's entry", SCIDB.has("doors_rim"))
    T.check("DB: where it leads", SCIDB.get("doors_calder"):getLongDescription():find("The Rim door", 1, true) ~= nil)
    T.check("DB: the partner's resonance not yet read (found by crossing, not scanned)",
        SCIDB.get("doors_rim"):getLongDescription():find("not yet read", 1, true) ~= nil)
    T.check("crossed: the section now says it opens", SCIDB.get("doors_section"):getLongDescription():find("passage", 1, true) ~= nil)
    -- A patrol on the crew's tail follows.
    patrol = CpuShip():setTemplate("MT52 Hornet"):setFaction("Concord"):setPosition(cal.x * U, cal.y * U)
    patrol:orderIdle()
end)
T.waitFor("patrols follow", function() return RT.valid(patrol) and dist(patrol, rim.x * U, rim.y * U) < 1500 end, 3)
T.step("back through the far gateway, quickly", function()
    A:setRotation(180)                            -- turned round, heading west
    A:setPosition(rim.x * U - 200, rim.y * U)    -- into the Rim disc
end)
T.waitFor("back: at the Calder door", function() return dist(A, cal.x * U, cal.y * U) < 1500 end, 3)
T.step("back: out west of the Calder gateway", function()
    local ax = A:getPosition()
    T.check("back: ahead along the heading (west of it)", ax < cal.x * U - 900, ax - cal.x * U)
    T.eq("back: both ends still open", DOORS.stateOf("rim"), DOORS.stateOf("calder"))
end)
T.waitFor("it shrinks away: both doors gone (cooling)", function()
    return DOORS.stateOf("calder") == "cooling" and DOORS.stateOf("rim") == "cooling"
end, 10)
T.step("cooling: nothing to see or open", function()
    T.check("cooling: the wormhole gone", DOORS.wormhole("calder") == nil)
    T.check("cooling: no door entities", DOORS.entity("calder") == nil and DOORS.entity("rim") == nil)
    T.check("cooling: can't open", not DOORS.open("rim"))
    T.check("cooling: the other pairs untouched", DOORS.stateOf("cinder") == "idle")
end)
T.waitFor("after the cooldown: both back", function()
    return DOORS.stateOf("calder") == "idle" and DOORS.stateOf("rim") == "idle"
end, 4)

-- ── Probes ───────────────────────────────────────────────────────────────────
-- A probe flown into a gateway goes on out of the far one: as far past it as its target was past this one; one aimed
-- at the gateway itself stops just outside the far disc (the user, 2026-12-27).
local cin, lch, probe_far, probe_at
T.step("probes: the Cinder gateways open", function()
    cin, lch = DOORS.byKey.cinder, DOORS.byKey.lastchance
    WORLD.set("doors", "open_secs", 30)
    T.check("probes: open", DOORS.open("cinder"))
end)
T.waitFor("probes: open at full size", function() return DOORS.stateOf("cinder") == "open" end, 3)
-- Launched as Relay does (commandLaunchProbe: the engine's own probe, 1U/s): the one just launched from A.
local function launch(x, y)
    A:setScanProbeCount(math.max(2, A:getScanProbeCount()))
    local ax, ay = A:getPosition()
    local before = {}
    for _, o in ipairs(getObjectsInRadius(ax, ay, 300)) do before[o] = true end
    A:commandLaunchProbe(x, y)
    for _, o in ipairs(getObjectsInRadius(ax, ay, 300)) do
        if not before[o] and o.components.allow_radar_link then return o end
    end
end
T.step("probes: one launched 2U west, clicked 5U east of the gateway", function()
    A:setPosition(cin.x * U - 2000, cin.y * U)
    probe_far = launch(cin.x * U + 5000, cin.y * U)
    T.check("probe past it: launched", probe_far ~= nil)
end)
T.wait(0.2)
T.step("probes: one launched 2U north, clicked right on the gateway", function()
    A:setPosition(cin.x * U, cin.y * U - 2000)
    probe_at = launch(cin.x * U, cin.y * U)
    T.check("probe at it: launched", probe_at ~= nil)
end)
T.waitFor("probes: through to the Lastchance side", function()
    return probe_far:isValid() and probe_at:isValid() and dist(probe_far, lch.x * U, lch.y * U) < 6000
        and dist(probe_at, lch.x * U, lch.y * U) < 2000
end, 5)
T.waitFor("probes: come to rest", function() return probe_far.components.move_to == nil and probe_at.components.move_to == nil end, 8)
T.step("probes: where they stopped", function()
    local fx, fy = probe_far:getPosition()
    T.check("probe past it: 5U east of the far gateway", math.abs(fx - (lch.x * U + 5000)) < 150 and math.abs(fy - lch.y * U) < 150,
        (fx - lch.x * U) .. "," .. (fy - lch.y * U))
    local ax, ay = probe_at:getPosition()
    T.check("probe at it: just outside the far disc, on its heading (south)", math.abs(ax - lch.x * U) < 150
        and ay - lch.y * U > DOORS.WORMHOLE_R and ay - lch.y * U < 800, (ax - lch.x * U) .. "," .. (ay - lch.y * U))
    T.check("probes: not sent back", dist(probe_at, cin.x * U, cin.y * U) > 100 * U)
    DOORS.close("cinder")
    probe_far:destroy(); probe_at:destroy()
end)
T.waitFor("probes: the Cinder pair cooling", function() return DOORS.stateOf("cinder") == "cooling" end, 4)

-- ── The GM ───────────────────────────────────────────────────────────────────
T.step("GM: open, close, status, the menu", function()
    WORLD.set("doors", "open_secs", 2)
    T.check("GM open", DOORS.open("halcyon"))
    T.check("GM open: the far end too", DOORS.wormhole("marches") ~= nil)
    T.check("GM close", DOORS.close("halcyon"))
    T.eq("GM close: the far end shrinks too", DOORS.stateOf("marches"), "shrinking")
    T.check("status: lists the doors", DOORS.statusText():find("The Halcyon door", 1, true) ~= nil)
    local labels = {}
    local P = WORLD._registry and WORLD._registry.doors
    T.check("GM menu: defined", P and P.gmMenu ~= nil)
    if P then P.gmMenu(function(l) labels[#labels + 1] = l end, function() end) end
    local text = table.concat(labels, " | ")
    for _, want in ipairs({"Door status", "Awake: ON", "Reveal all doors", "Open a door...", "Cooldown: 2s"}) do
        T.check("GM menu: " .. want, text:find(want, 1, true) ~= nil, text)
    end
end)
-- A new session, as near as a test gets: the plugin started again from the save, the DB rebuilt from it.
T.step("next session: the save", function()
    WORLD.disable("doors")
    T.check("off: the doors leave the world", DOORS.entity("cinder") == nil)
    for _, door in ipairs(DOORS.doors) do SCIDB.removeEntry("doors_" .. door.key) end
    SCIDB.removeEntry("doors_section")
    WORLD.enable("doors")
    T.check("next session: still awake", DOORS.awake())
    T.check("next session: found and linked kept", DOORS.found("calder") and DOORS.linked("mid") and DOORS.noteKnown("calder"))
end)
T.wait(1)
T.step("next session: the doors back, the DB rebuilt", function()
    T.check("next session: doors in the world", DOORS.entity("cinder") ~= nil)
    T.check("next session: the DB entries", SCIDB.has("doors_calder") and SCIDB.has("doors_rim"))
    T.eq("next session: a found door keeps its name", DOORS.entity("rim"):getCallSign(), "Rim door")
    -- The GM's "Forget all doors" (in the menu, then pressed).
    local P = WORLD._registry.doors
    local fns = {}
    P.gmMenu(function(l, fn) fns[l] = fn end, function() end)
    T.check("GM menu: Forget all doors", fns["Forget all doors"] ~= nil)
    DOORS.entity("calder"):setScanStateByFaction(A:getFaction(), "fullscan")
    fns["Forget all doors"]()
    T.check("forget: nothing found", not DOORS.found("calder") and not DOORS.found("rim"))
    T.check("forget: no note known", not DOORS.noteKnown("calder"))
    T.check("forget: nothing crossed", not DOORS.linked("mid"))
    T.check("forget: the DB section gone", not SCIDB.has("doors_section") and not SCIDB.has("doors_calder"))
    T.check("forget: still awake", DOORS.awake())
    local e = DOORS.entity("calder")
    T.check("forget: the door back", e ~= nil and e:isValid())
    T.eq("forget: no label again", e:getCallSign(), "")
    T.check("forget: unscanned again", not e:isScannedBy(A))
    T.eq("forget: idle", DOORS.stateOf("calder"), "idle")
    -- Move off so the frame tick doesn't find it again by a scan.
    A:setPosition(cal.x * U + 40 * U, cal.y * U)
end)
T.wait(0.5)
T.step("forgotten: stays forgotten until scanned", function()
    T.check("forgotten: not found again", not DOORS.found("calder"))
    T.eq("forgotten: still no label", DOORS.entity("calder"):getCallSign(), "")
end)

-- ── Who a door answers (2026-12-28) ──────────────────────────────────────────
-- Only a ship the story's rule names (the one with an artifact aboard): another ship 3U off sees nothing, and nothing
-- marks the door an enemy. The fragments arc's own rule is checked in tests/arcs/fragments.lua.
T.step("a ship the door doesn't answer: nothing", function()
    DOORS.attunedBy(function(s) return false end)
    T.check("attuned: no", not DOORS.attuned(A))
    A:setPosition(cal.x * U + 3 * U, cal.y * U)
end)
T.wait(0.5)
T.step("not answered: no shimmer, nothing to fire at", function()
    local e = DOORS.entity("calder")
    T.check("unanswered: no glow on radar", e.components.radar_trace == nil)
    T.check("unanswered: no faction", e.components.faction == nil)
    DOORS.attunedBy(function(s) return s == A end)
end)
T.wait(0.5)
T.step("the ship it answers: it shimmers", function()
    local e = DOORS.entity("calder")
    T.check("answered: on radar", e.components.radar_trace ~= nil)
    T.check("answered: an enemy", e.components.faction ~= nil)
    -- Science's reading stirs (2026-12-28): what answers it, more as the ship closes. 3U: a strong thrum.
    DOORS.attunedBy(function(s) return s == A and "the test's hold" or false end)
end)
T.wait(0.5)
T.step("Science's reading: what answers it, by distance", function()
    local e = DOORS.entity("calder")
    local txt = e.components.science_description.not_scanned
    T.check("stir 3U: a strong thrum from the hold", txt:find("From the test's hold, a strong thrum", 1, true) ~= nil, txt)
    T.check("stir: the scanned text too", e.components.science_description.full_scan:find("the test's hold", 1, true) ~= nil)
    T.eq("stir: 15U, a faint warmth", DOORS.stirText("x", 15), "From x, a faint warmth answers it.")
    T.eq("stir: 1U, a clear tone", DOORS.stirText("x", 1), "From x, a clear tone answers it.")
    T.check("stir: 25U, nothing", DOORS.stirText("x", 25) == nil)
    A:setPosition(cal.x * U + 30 * U, cal.y * U)
end)
T.wait(0.5)
T.step("Science's reading: far off, no stir", function()
    local e = DOORS.entity("calder")
    T.eq("stir 30U: none", e.components.science_description.not_scanned, DOORS.UNSCANNED)
    DOORS.attunedBy(story_rule)
    A:setPosition(cal.x * U + 40 * U, cal.y * U)
    DOORS.sleep()
    T.check("asleep again: none in the world", DOORS.entity("cinder") == nil)
end)
