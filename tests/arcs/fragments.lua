-- The Twelve Fragments: the campaign's draw (8 early spots, 3 late, Lisk's; the rules every draw keeps), every spot
-- clear of the ports, the world it makes (eleven anomalies with a weak pull, eight fragments as unknown salvage,
-- the hub past the end of the Vesper Drift belt with no rock in reach of its pull: the lab look), the seed rumors,
-- a fragment that can't be taken aboard until it is fully scanned and then is, its database entry (glyph, where,
-- bearing) and the analysis, the hub read first (We Read It First), the Road to Ostia won (the lisk phase, the hook
-- rumor, Lisk's hail), Lisk at Ostia Highport (the breakthrough: the hub awake with its sockets, the late three out,
-- her fragment and coupler aboard, the Lexicon), Relay presenting a fragment and Engineering's coupler (only within
-- reach; it drains energy; leaving reach cuts it; the socket seats; one guide beam per seated piece, at the nearest
-- piece out there, a wedge on the maps, gone after 20 s), the next session (the same draw), the phrase (a wrong word
-- resets with nothing lost, the right twelve), opening the gate (the heavy drain), flying through (the ending),
-- Lisk's hints, every GM state and "-> Inactive".
-- Not covered: how the pull, beams, wedge and glyphs look on the consoles; the scan minigame (scans are set).

T.arc("fragments")

local M_f = MISSIONS._registry.fragments
local U = 1000
local place1, frag1, e_before, ended

local function hub() return T.st().hub end
local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function list(flag)
    local out = {}
    for n in tostring(T.flag(flag) or ""):gmatch("%d+") do out[#out + 1] = tonumber(n) end
    return out
end
local function count(t) local n = 0; for _, v in pairs(t) do if RT.valid(v) then n = n + 1 end end; return n end
local function nearHub(d)
    T.moveTo(M_f.HUB.x * U + d, M_f.HUB.y * U)
end
local function bearing(x1, y1, x2, y2) return math.deg(math.atan(x2 - x1, -(y2 - y1))) % 360 end

-- ── The draw ─────────────────────────────────────────────────────────────────
T.waitFor("the arc runs from the first session", function() return T.status() == "active" end, 3)
T.step("the draw", function()
    T.eq("start: scattered", T.phase(), "scatter")
    local L = M_f.layout()
    T.check("draw: saved", L ~= nil)
    T.eq("draw: eleven spots", #L.spots, 11)
    local early, late, places, per, quads = 0, 0, {}, {}, {}
    for i, id in ipairs(L.spots) do
        local s = M_f.SPOT[id]
        if i <= 8 then
            T.eq("draw: " .. id .. " is early", s.pool, "early")
            early = early + 1
            per[s.region] = (per[s.region] or 0) + 1
            quads[(s.x < M_f.HUB.x and 1 or 0) + (s.y < M_f.HUB.y and 2 or 0)] = true
        else
            T.eq("draw: " .. id .. " is late", s.pool, "late")
            late = late + 1
        end
        places[L.place_of[id]] = true
    end
    places[L.lisk] = true
    local n = 0
    for p = 1, 12 do if places[p] then n = n + 1 end end
    T.eq("draw: twelve places dealt", n, 12)
    for r, k in pairs(per) do T.check("draw: not too many in " .. r, k <= (r == "open space" and 3 or 2), tostring(k)) end
    local q = 0
    for _ in pairs(quads) do q = q + 1 end
    T.eq("draw: every quarter round the hub", q, 4)
    -- Many draws keep the rules.
    local saved = T.flag("fragments_layout")
    for _ = 1, 30 do
        local L2 = M_f.chooseLayout()
        local per2, q2 = {}, {}
        for i = 1, 8 do
            local s = M_f.SPOT[L2.spots[i]]
            per2[s.region] = (per2[s.region] or 0) + 1
            q2[(s.x < M_f.HUB.x and 1 or 0) + (s.y < M_f.HUB.y and 2 or 0)] = true
        end
        local qq = 0
        for _ in pairs(q2) do qq = qq + 1 end
        for r, k in pairs(per2) do
            if k > (r == "open space" and 3 or 2) then T.check("redraw: too many in " .. r, false) end
        end
        if qq ~= 4 then T.check("redraw: every quarter", false) end
    end
    RT.flag("fragments_layout", saved)
    -- Every spot keeps clear of every port (25U), and the hub of Port Vesper's dock (20U).
    for _, s in ipairs(M_f.SPOTS) do
        for _, d in ipairs(VERSE.STATIONS) do
            local dd = math.sqrt((s.x - d.x) ^ 2 + (s.y - d.y) ^ 2)
            if dd < 25 then T.check(s.id .. " is 25U from " .. d.cs, false, string.format("%.1fU", dd)) end
        end
    end
end)
T.wait(1)

-- ── The world ────────────────────────────────────────────────────────────────
T.step("the world", function()
    local st, L = T.st(), M_f.layout()
    T.eq("world: eleven anomalies", count(st.anoms), 11)
    T.eq("world: eight fragments out", count(st.frags), 8)
    for i, id in ipairs(L.spots) do
        local a = st.anoms[id]
        local g = a.components.gravity
        T.check("anomaly " .. id .. ": a weak pull", math.abs(g.force - M_f.ANOM_FORCE) < 1e-6, tostring(g.force))
        T.eq("anomaly " .. id .. ": its ring", g.range, M_f.ANOM_RANGE)
        T.check("anomaly " .. id .. ": no damage, no gate", not g.damage)
        local f = st.frags[L.place_of[id]]
        if i <= 8 then
            T.check("fragment at " .. id, RT.valid(f))
            T.eq("fragment at " .. id .. ": looks like any salvage", f:getCallSign(), "Unknown Salvage")
            T.eq("fragment at " .. id .. ": a small object, nothing more", f:getDescription("notscanned"), "Small object")
            T.check("fragment at " .. id .. ": not taken aboard yet", f.components.pickup == nil)
            T.check("fragment at " .. id .. ": in its anomaly", dist(f, a) < 1)
        else
            T.check("no fragment yet at late " .. id, f == nil)
        end
    end
    -- The hub: past the end of the Vesper Drift belt, a rock to look at, no rock within its pull (the lab look).
    T.check("hub: there", RT.valid(hub()))
    local hx, hy = hub():getPosition()
    T.check("hub: where it should be", math.abs(hx - 31000) < 1 and math.abs(hy - 8000) < 1)
    T.eq("hub: its pull", hub().components.gravity.range, M_f.HUB_RANGE)
    local rocks = 0
    for _, o in ipairs(getObjectsInRadius(hx, hy, M_f.GATE_RANGE + 100)) do
        if o ~= hub() and isObjectType(o, "Asteroid") then rocks = rocks + 1 end
    end
    T.eq("hub: no rock within the open gate's pull", rocks, 0)
    T.eq("seeds: one per early spot", T.rumors("FRAG_SEED"), 8)
    T.check("no database section yet", not SCIDB.has("frag_section"))
end)

-- The pull: a ship 0.6U from a fragment drifts in.
local d0
T.step("the pull", function()
    local st = T.st()
    place1 = M_f.layout().place_of[M_f.layout().spots[1]]
    frag1 = st.frags[place1]
    local fx, fy = frag1:getPosition()
    T.moveTo(fx + 600, fy)
    d0 = dist(T.P(), frag1)
end)
T.wait(2)
T.step("drifting in", function()
    local d = dist(T.P(), frag1)
    T.check("pull: the ship drifts toward it", d < d0 - 2, string.format("%.0f -> %.0f", d0, d))
    -- Flying into it unscanned does nothing.
    local fx, fy = frag1:getPosition()
    T.moveTo(fx, fy)
end)
T.wait(1)
T.step("unscanned: not taken", function()
    T.check("unscanned: still there", RT.valid(frag1))
    T.eq("unscanned: nothing found", #list("fragments_found"), 0)
    T.check("the doors: asleep before any artifact", not DOORS.awake())
    local fx, fy = frag1:getPosition()
    T.moveTo(fx + 3000, fy)
    frag1:setScanState("simple")
end)
T.wait(1)
T.step("a simple scan is not enough", function()
    T.check("simple: not pickable", not T.st().pickable[place1])
    T.check("simple: the material", frag1:getDescription("simple"):find("no known alloy", 1, true) ~= nil)
    frag1:setScanned(true)
end)
T.wait(1)
T.step("fully scanned: pickable", function()
    T.check("full: pickable", T.st().pickable[place1])
    T.check("full: an ancient artifact", frag1:getDescription("full"):find("ancient artifact", 1, true) ~= nil)
    T.eq("full: renamed on radar", frag1:getCallSign(), "Ancient artifact")
    local c = frag1.components.radar_trace.color
    T.check("full: a gold blip", c and c[1] == 255 and c[2] == 210, c and table.concat(c, ","))
    T.eq("one scan does it (depth 1)", frag1:scanningChannelDepth(), 1)
    local fx, fy = frag1:getPosition()
    T.moveTo(fx, fy)
end)
T.waitFor("taken aboard", function() return #list("fragments_found") == 1 end, 5)
T.step("found", function()
    T.check("found: gone from space", not RT.valid(frag1))
    T.eq("found: the place", list("fragments_found")[1], place1)
    T.check("the doors: the first artifact aboard wakes them (world/doors.lua)", DOORS.awake())
    T.check("db: the section", SCIDB.has("frag_section"))
    T.check("db: the fragment's entry", SCIDB.has("frag_" .. place1))
    T.check("db: the analysis", SCIDB.has("frag_analysis"))
    local s = M_f.SPOT[M_f.layout().spots[1]]
    local b = bearing(s.x * U, s.y * U, M_f.HUB.x * U, M_f.HUB.y * U)
    local text = SCIDB.get("frag_" .. place1):getLongDescription()
    T.check("db: where and how it lay", text:find(string.format("lying at %03.0f°", b), 1, true) ~= nil, text)
    T.check("db: the grid reference, no coordinates", text:find("Recovered in " .. getSectorName(s.x * 1000, s.y * 1000) .. ",", 1, true) ~= nil
        and not text:find("%(%-?%d+, %-?%d+%)"), text)
    T.eq("db: named in the order found", M_f.nameOf(place1), "Fragment I")
    T.eq("seeds: one fewer", T.rumors("FRAG_SEED"), 7)
end)
T.waitFor("achievement: Unknown Salvage", function() return ACH.has("unknown_salvage") end, 7)

-- ── We Read It First ─────────────────────────────────────────────────────────
T.step("read the hub first", function()
    T.check("hub: no entry before", not SCIDB.has("frag_hub"))
    T.check("hub: a rock to the eye", hub():getDescription("notscanned") == "Asteroid.")
    hub():setScanned(true)
end)
T.waitFor("the hub read", function() return T.flag("fragments_read_first") end, 3)
T.step("read first", function()
    T.check("read first: the hub's entry", SCIDB.has("frag_hub"))
    T.check("read first: still dormant (no sockets)", count(T.st().sockets) == 0)
end)
T.waitFor("achievement: We Read It First", function() return ACH.has("we_read_it_first") end, 7)

-- ── The Road to Ostia won: Lisk ──────────────────────────────────────────────
T.step("Ostia won", function()
    T.eq("before Ostia: no hook", T.rumors("FRAG_HOOK"), 0)
    RT.flag("ostia_arc_done", "victory")
end)
T.waitFor("lisk phase", function() return T.phase() == "lisk" end, 3)
T.step("the hook", function()
    T.eq("hook: one", T.rumors("FRAG_HOOK"), 1)
    T.eq("hook: seeds still out", T.rumors("FRAG_SEED"), 7)
    local r
    for _, x in ipairs(RUMORS._injected) do if x.category == "FRAG_HOOK" then r = x end end
    T.check("hook: a hook (priority 5)", r.priority >= 5)
    r.on_heard()
    T.eq("hook: objective", RT.objectives.fragments, "Lisk, Ostia Highport")
    T.st().hail_t = T.now() - 1   -- the crew holds a fragment: she hails (30 s on)
end)
T.waitFor("Lisk hails", function() return T.st().hailed end, 5)
T.closeComms()
T.dock("Ostia Highport")
T.talk("Ostia Highport", {"[SPECIAL] Professor Lisk"})
T.step("Lisk", function()
    T.check("Lisk: her name", T.msg():find("Professor Teodora Lisk", 1, true) ~= nil, T.msg())
    T.check("Lisk: profile", SCIDB.has("lisk_profile"))
    T.check("Lisk: met", T.flag("fragments_met_lisk"))
    T.eq("Lisk: still the hook", T.phase(), "lisk")
end)
T.reply({"Show her the fragments"})
T.step("the breakthrough", function()
    T.check("breakthrough: the hub", T.msg():find("It is not a rock", 1, true) ~= nil, T.msg())
    T.eq("breakthrough: hunt", T.phase(), "hunt")
    T.check("breakthrough: flag", T.flag("fragments_breakthrough"))
    T.check("breakthrough: the coupler", RT.hasUpgrade("resonance_coupler"))
    local L = M_f.layout()
    T.eq("breakthrough: Lisk's fragment aboard", #list("fragments_found"), 2)
    T.eq("breakthrough: hers second", list("fragments_found")[2], L.lisk)
    T.check("breakthrough: the Lexicon", SCIDB.has("frag_lexicon"))
    for part = 1, 8 do T.check("Lexicon part " .. part, SCIDB.has("frag_lex_" .. part)) end
    T.check("Lexicon: word 1887", SCIDB.get("frag_lex_8"):getLongDescription():find("1887  typical", 1, true) ~= nil)
    T.eq("seeds: gone", T.rumors("FRAG_SEED"), 0)
    T.eq("hook: gone", T.rumors("FRAG_HOOK"), 0)
end)
T.reply({"What do we do with them?"})
T.step("her instructions", function()
    T.check("instructions: the coupler", T.msg():find("coupler", 1, true) ~= nil, T.msg())
end)
T.closeComms()
T.wait(3)
T.step("the hunt", function()
    local st, L = T.st(), M_f.layout()
    T.eq("hunt: the late three are out", count(st.frags), 7 + 3)
    for i = 9, 11 do T.check("late fragment at " .. L.spots[i], RT.valid(st.frags[L.place_of[L.spots[i]]])) end
    for _, a in pairs(st.anoms) do T.eq("anomalies read: wider ring", a.components.gravity.range, M_f.ANOM_RANGE_READ) end
    T.eq("hub: named", hub():getCallSign(), "The hub")
    T.eq("hub: twelve sockets", count(st.sockets), 12)
    T.eq("objective", RT.objectives.fragments, "Seat fragments 0/12")
    T.check("far: no button", not M_f.buttonLabel())
end)

-- ── Seating and the guide beam ───────────────────────────────────────────────
T.step("close to the hub", function()
    T.undock()
    nearHub(1000)
end)
T.wait(1)
T.step("near: nothing presented yet", function()
    T.check("near: no button with nothing to do", not M_f.buttonLabel())
end)
T.talk(hub, {"Fragment I"}, {name = "the hub"})
T.step("presented", function()
    T.check("presented: it catches", T.msg():find("turns in its socket, and catches", 1, true) ~= nil, T.msg())
    T.eq("presented", T.st().presented, place1)
    T.eq("button: power the socket", M_f.buttonLabel(), "Power the socket")
    T.P():setEnergyLevel(T.P():getEnergyLevelMax())
    e_before = T.P():getEnergy()
    M_f.press()
    T.check("socket: running", T.st().run ~= nil and T.st().run.kind == "socket")
    T.check("socket: the beam", T.st().beam ~= nil)
end)
T.closeComms()
T.wait(2)
T.step("the drain, then out of reach", function()
    T.check("drain: energy goes down", T.P():getEnergy() < e_before - 15, string.format("%.0f -> %.0f", e_before, T.P():getEnergy()))
    T.eq("button: cut the power", M_f.buttonLabel(), "Cut the power")
    nearHub(3000)
end)
T.wait(1)
T.step("out of reach: cut", function()
    T.check("out of reach: no run", T.st().run == nil)
    T.eq("out of reach: nothing seated", #list("fragments_seated"), 0)
    nearHub(1000)
end)
T.wait(1)
T.step("again, to the end", function()
    T.eq("still presented", M_f.buttonLabel(), "Power the socket")
    M_f.press()
    T.st().run.t = M_f.SOCKET_SECS - 0.5
end)
T.waitFor("seated", function() return #list("fragments_seated") == 1 end, 3)
T.step("seated", function()
    T.eq("seated: the first", list("fragments_seated")[1], place1)
    T.check("seated: nothing presented", T.st().presented == nil)
    T.eq("seated: objective", RT.objectives.fragments, "Seat fragments 1/12")
    T.check("seated: db", SCIDB.get("frag_" .. place1):getLongDescription():find("Seated in the hub", 1, true) ~= nil)
    T.eq("one look earned", M_f.charges(), 1)
    T.eq("button: power the hub", M_f.buttonLabel(), "Power the hub")
    M_f.press()
    T.st().run.t = M_f.HUB_SECS - 0.5
end)
T.waitFor("the guide beam", function() return T.st().guide ~= nil end, 3)
T.step("the guide beam", function()
    local st = T.st()
    local best, bd
    for _, f in pairs(st.frags) do
        if RT.valid(f) then
            local d = dist(hub(), f)
            if not bd or d < bd then best, bd = f, d end
        end
    end
    local hx, hy = hub():getPosition()
    local fx, fy = best:getPosition()
    T.check("guide: at the nearest piece", math.abs(st.guide.bearing - bearing(hx, hy, fx, fy)) < 0.01)
    T.eq("guide: the wedge", st.guide.half, M_f.GUIDE_HALF)
    T.check("guide: on the maps", RT.valid(st.guide.zone))
    T.check("guide: the beam", st.guide.beam:isValid())
    T.eq("guide: used", T.flag("fragments_guides"), 1)
    T.eq("guide: no more looks", M_f.charges(), 0)
    T.check("guide: no button now", not M_f.buttonLabel())
    st.guide.t_end = T.now()
end)
T.wait(1)
T.step("the guide beam goes off", function()
    T.check("guide: off", T.st().guide == nil)
end)

-- ── The next session ─────────────────────────────────────────────────────────
T.step("next session", function()
    local layout = T.flag("fragments_layout")
    T.restart()
    T.eq("next session: hunting", T.phase(), "hunt")
    T.eq("next session: the same draw", T.flag("fragments_layout"), layout)
end)
T.wait(3)
T.step("next session: the world", function()
    T.eq("next session: the ones out there", count(T.st().frags), 10)
    T.eq("next session: hub awake", hub():getCallSign(), "The hub")
end)

-- ── All twelve, the phrase, the gate ─────────────────────────────────────────
T.step("give and seat the rest", function()
    T.check("Six of Twelve: not before six", #list("fragments_found") >= 6 or not ACH.has("six_of_twelve"))
    for _ = 1, 12 do if count(T.st().frags) > 0 then T.action("Give a fragment") end end
    T.eq("all found", #list("fragments_found"), 12)
    for _ = 1, 12 do if T.phase() == "hunt" then T.action("Seat a fragment") end end
end)
T.waitFor("achievement: Six of Twelve (six aboard)", function() return ACH.has("six_of_twelve") end, 7)
T.step("the gate phase", function()
    T.eq("gate: phase", T.phase(), "gate")
    T.eq("gate: objective", RT.objectives.fragments, "Speak the phrase")
    T.check("gate: no button before the phrase", not M_f.buttonLabel())
    -- The makers' message (the user, 2026-12-30: a message, not twelve random words; tools/fragments/phrase.txt).
    T.eq("phrase: the makers' message", table.concat(M_f.phraseWords(), " "),
        "twelve voice one song open gate enter truth wait beyond welcome family")
    -- Every step's right word is the only reply its label matches.
    for step = 1, 12 do
        local right, n = M_f.phraseWords()[step], 0
        for _, w in ipairs(M_f.phraseChoices(step)) do if w:find(right, 1, true) then n = n + 1 end end
        T.eq("phrase step " .. step .. ": the right word is unambiguous", n, 1)
    end
end)
local function wrongWord()
    local right = M_f.phraseWords()[1]
    for _, w in ipairs(M_f.phraseChoices(1)) do
        if w ~= right and not w:find(right, 1, true) and not right:find(w, 1, true) then return w end
    end
end
local words = {wrongWord}
for step = 2, 12 do words[#words + 1] = function() return M_f.phraseWords()[step] end end
T.talk(hub, {"Speak the phrase"}, {name = "the hub"})
T.step("word 1 of 12", function()
    T.check("phrase: step 1", T.msg():find("Word 1 of twelve", 1, true) ~= nil, T.msg())
    T.eq("phrase: six words and start again", #T.replies(), 7)
end)
T.reply(words)
T.step("wrong: the ring dims", function()
    T.check("wrong: dims", T.msg():find("The ring dims", 1, true) ~= nil, T.msg())
    T.check("wrong: not spoken", not T.flag("fragments_phrase"))
    T.eq("wrong: still the gate", T.phase(), "gate")
end)
local right = {"Speak the phrase again"}
for step = 1, 12 do right[#right + 1] = function() return M_f.phraseWords()[step] end end
T.reply(right)
T.step("right: the ring answers", function()
    T.check("right: answers", T.msg():find("the ring answers", 1, true) ~= nil, T.msg())
    T.check("right: spoken", T.flag("fragments_phrase"))
    T.eq("right: objective", RT.objectives.fragments, "Open the gate")
    T.eq("button: open the gate", M_f.buttonLabel(), "Open the gate")
    T.P():setEnergyLevel(T.P():getEnergyLevelMax())
    e_before = T.P():getEnergy()
    M_f.press()
end)
T.closeComms()
T.wait(2)
T.step("the heavy drain", function()
    T.check("gate: drains hard", T.P():getEnergy() < e_before - 25, string.format("%.0f -> %.0f", e_before, T.P():getEnergy()))
    T.st().run.t = M_f.GATE_SECS - 0.5
end)
T.waitFor("the gate opens", function() return T.flag("fragments_gate_open") end, 3)
T.step("open", function()
    local g = hub().components.gravity
    T.eq("open: a wormhole's reach", g.range, M_f.GATE_RANGE)
    T.check("open: it goes somewhere", g.wormhole_target ~= nil)
    T.eq("open: named", hub():getCallSign(), "The gate")
    T.eq("open: objective", RT.objectives.fragments, "Fly through the gate")
    ended = false
    M_f.endGame = function() ended = true end   -- not the real ending screen in a test
    nearHub(60)
end)
T.waitFor("through", function() return T.status() == "done" end, 5)
T.step("through", function()
    T.eq("through: outcome", T.flag("fragments_arc_done"), "through")
    local x, y = T.P():getPosition()
    T.check("through: far beyond", math.abs(y - M_f.BEYOND.y * U) < 2000, string.format("%.0f, %.0f", x, y))
    T.check("through: the world gone", not RT.valid(hub()))
    T.check("through: no objective", RT.objectives.fragments == nil)
end)
T.waitFor("achievement: Through the Gate", function() return ACH.has("through_the_gate") end, 7)
T.waitFor("the ending screen", function() return ended end, M_f.END_DELAY + 3)

-- ── Lisk's hints ─────────────────────────────────────────────────────────────
T.step("hunt again", function() T.jump("hunt"); RT.clearFlag("fragments_hints") end)
T.dock("Ostia Highport")
T.talk("Ostia Highport", {"[SPECIAL] Professor Lisk"})
T.step("hint 1", function() T.check("hint 1: counts", T.msg():find("These are counts", 1, true) ~= nil, T.msg()) end)
T.talk("Ostia Highport", {"[SPECIAL] Professor Lisk"})
T.step("hint 2", function() T.check("hint 2: places", T.msg():find("The corners are places", 1, true) ~= nil, T.msg()) end)
T.talk("Ostia Highport", {"[SPECIAL] Professor Lisk"})
T.step("hint 3", function() T.check("hint 3: the list", T.msg():find("a place in a", 1, true) ~= nil, T.msg()) end)
T.talk("Ostia Highport", {"[SPECIAL] Professor Lisk"})
T.step("hint 3 again", function()
    T.check("hint: stays at the last", T.msg():find("a place in a", 1, true) ~= nil, T.msg())
    T.eq("hints: three", T.flag("fragments_hints"), 3)
end)
T.closeComms()

-- ── GM states ────────────────────────────────────────────────────────────────
-- Which ship a door answers (2026-12-28): the arc ship with an artifact aboard (not seated), or with the coupler; never
-- another ship (a launch, another crew).
local found_saved, seated_saved, coupler_saved
T.step("the doors answer the artifacts", function()
    local found, seated = RT.flag("fragments_found"), RT.flag("fragments_seated")
    found_saved, seated_saved = found, seated
    local had_coupler = RT.hasUpgrade("resonance_coupler")
    if had_coupler then RT.revokeUpgrade("resonance_coupler") end
    T.check("doors: the arc's rule is registered", DOORS.attunedBy(nil) == M_f.attuned)
    DOORS.attunedBy(M_f.attuned)
    RT.flag("fragments_found", ""); RT.flag("fragments_seated", "")
    T.check("doors: nothing aboard: no", not DOORS.attuned(T.P()))
    RT.flag("fragments_found", "4")
    T.check("doors: one aboard: yes", DOORS.attuned(T.P()))
    T.eq("doors: what answers (Science's hint)", DOORS.answerer(T.P()),
        "the artifact in the " .. T.P():getCallSign() .. "'s hold")
    local px, py = T.P():getPosition()
    local other = CpuShip():setTemplate("Adder MK5"):setFaction("Independent"):setPosition(px + 30000, py)
    T.check("doors: another ship: no", not DOORS.attuned(other))
    other:destroy()
    RT.flag("fragments_seated", "4")
    T.check("doors: it seated (nothing aboard): no", not DOORS.attuned(T.P()))
    RT.grantUpgrade("resonance_coupler")
    T.check("doors: the coupler fitted: yes", DOORS.attuned(T.P()))
    T.check("doors: the coupler answers", tostring(DOORS.answerer(T.P())):find("Lisk's coupler", 1, true) ~= nil)
    RT.revokeUpgrade("resonance_coupler")   -- (off for the launch's checks; put back at the end if it was fitted)
    coupler_saved = had_coupler
    -- The launch picks one up (the user, 2026-12-28): it rides in the launch, and the doors answer the launch, not the
    -- carrier, until the launch docks home.
    RT.grantUpgrade("shuttle_bay")
    local px2, py2 = T.P():getPosition()
    T.moveTo(px2 + 60000, py2 + 60000)   -- (open space, undocked: the launch is built)
end)
local launch
T.waitFor("doors: a launch built", function()
    launch = RT.SHUTTLE.of(T.P())
    return launch ~= nil and RT.SHUTTLE.isAboard(launch)
end, 25)
T.step("doors: the launch goes out", function() launch:commandUndock() end)
T.waitFor("doors: the launch out", function() return not RT.SHUTTLE.isAboard(launch) end, 5)
T.step("doors: the launch picks one up", function()
    M_f.pickedUp(7, launch)
    T.check("launch: found", (RT.flag("fragments_found") or ""):find("7", 1, true) ~= nil)
    T.check("launch: the doors answer it", DOORS.attuned(launch))
    T.check("launch: its hold answers", tostring(DOORS.answerer(launch)):find("'s hold", 1, true) ~= nil,
        tostring(DOORS.answerer(launch)))
    T.check("launch: the Magpie's one seated, this one out: the Magpie no", not DOORS.attuned(T.P()))
    local x, y = T.P():getPosition()
    launch:setPosition(x, y + 500)
    launch:commandDock(T.P())
end)
T.waitFor("doors: the launch docks home", function() return RT.SHUTTLE.isAboard(launch) end, 25)
T.step("doors: docked home, the artifact is the carrier's", function()
    T.check("home: the launch no longer", not DOORS.attuned(launch))
    T.check("home: the Magpie yes", DOORS.attuned(T.P()))
    RT.revokeUpgrade("shuttle_bay")
    if coupler_saved then RT.grantUpgrade("resonance_coupler") end
    RT.flag("fragments_found", found_saved or ""); RT.flag("fragments_seated", seated_saved or "")
end)

T.gmWalk({
    {key = "scatter", phase = "scatter", check = function()
        T.eq("GM scatter: eight out", count(T.st().frags), 8)
        T.eq("GM scatter: nothing found", #list("fragments_found"), 0)
        T.check("GM scatter: no coupler", not RT.hasUpgrade("resonance_coupler"))
        T.check("GM scatter: no database", not SCIDB.has("frag_section"))
        T.action("List fragments")
        T.action("Ship → Fragment")
        T.action("Scan fragment")
    end},
    {key = "lisk", phase = "lisk", check = function()
        T.eq("GM lisk: the hook", T.rumors("FRAG_HOOK"), 1)
        T.action("Give a fragment")
        T.eq("GM lisk: given", #list("fragments_found"), 1)
    end},
    {key = "hunt", phase = "hunt", check = function()
        T.check("GM hunt: the coupler", RT.hasUpgrade("resonance_coupler"))
        T.eq("GM hunt: two aboard (shown one, hers)", #list("fragments_found"), 2)
        T.eq("GM hunt: ten out", count(T.st().frags), 10)
        T.action("Seat a fragment")
        T.eq("GM hunt: seated", #list("fragments_seated"), 1)
    end},
    {key = "gate", phase = "gate", check = function()
        T.eq("GM gate: twelve seated", #list("fragments_seated"), 12)
        T.action("Speak the phrase")
        T.check("GM gate: spoken", T.flag("fragments_phrase"))
        T.action("Open the gate")
        T.eq("GM gate: open", hub():getCallSign(), "The gate")
        T.restart()
        T.eq("next session: the gate", T.phase(), "gate")
    end},
    {key = "done_through", done = true, check = function()
        T.eq("GM through: outcome", T.flag("fragments_arc_done"), "through")
        T.check("GM through: no ending screen from a jump", not T.st().ending)
    end},
})

T.deactivate({
    check = function()
        T.check("inactive: no section", not SCIDB.has("frag_section"))
        T.check("inactive: no Lexicon", not SCIDB.has("frag_lex_1"))
        T.check("inactive: no coupler", not RT.hasUpgrade("resonance_coupler"))
        T.check("inactive: no hub", hub() == nil)
        T.eq("inactive: no seeds", T.rumors("FRAG_SEED"), 0)
        T.check("inactive: no Lisk", not SCIDB.has("lisk_profile"))
    end,
})
