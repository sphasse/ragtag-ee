-- Space whales (WHALES, world/whales.lua) and the flipbook that draws them (FLIPBOOK, world/shared/flipbook.lua):
-- a whale's pose entities and the one on show, the stroke moving on, swimming, startling, singing on the server, on
-- the clients or not at all, a lingering whale moving on and leaving, a whale passing a ship, a migration (its pod,
-- calves, route ends, the GM's routes across the Drift), going round a mine and a wall of asteroids and through a
-- belt as dense as the Gauntlet unhurt (and into a rock with avoiding off), depth (the GM's bands, a whale rising into
-- a new one and flattening on "level", the pose on show drawn at its depth, a pod together, the demo near the plane),
-- the temper (grudge by default; peaceful: nothing held; grudge: a stray shot warns, a clear attack sets a saved grudge, an
-- adult hunts the ship, a sonic pulse takes shields and not hull, with shields down it rams, a kill makes it a kill,
-- a calf never hunts, peaceful again calls the hunt off), the GM's buttons (temper, forgive), whales on their own,
-- the plugin switched off taking every whale with it, and a launch hunted only out flying, never in the clamp.
--
-- Not covered: what the whales look like and how the songs sound (a headless game draws and plays nothing; that a
-- mesh_offset shows on the main screen was taken from the engine's source); a whole migration flown (tens of
-- minutes: the test moves whales to their route's end).

T.suite("world")

local A, w, book
local migrations = {}
local function shown(b)
    local n, which = 0, nil
    for f, p in pairs(b.poses) do
        if p:isValid() and p.components.mesh_render.scale > 0 then n, which = n + 1, f end
    end
    return n, which
end
local function d(x1, y1, x2, y2) return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) end

T.step("setup", function()
    A = T.P()
    A:setPosition(400000, 400000)     -- open space, away from everything
    T.check("setup: the plugin is running", WORLD.isEnabled("whales"))
    T.eq("setup: no whales until someone sends them", #WHALES.list, 0)
    T.eq("setup: songs on the server by default", WORLD.get("whales", "sound"), "server")
    T.eq("setup: whales come on their own by default (since 2026-12-22)", WORLD.get("whales", "ambient"), true)
    T.eq("setup: a rogue every hour on average", WORLD.get("whales", "ambient_secs"), 3600)
    T.eq("setup: a migration every two hours on average", WORLD.get("whales", "migration_secs"), 7200)
    T.eq("flipbook: the whale has 24 poses", FLIPBOOK.models.whale.frames, 24)
    T.eq("flipbook: pose files", FLIPBOOK.poseFile("whale", 7), "ragtag/models/whale/whale_07.obj")
    for _, id in ipairs(WHALES.SONGS) do
        T.check("songs: registered as a cue " .. id, RT.SOUNDS[id] and RT.SOUNDS[id].file:find("%.ogg$") ~= nil)
    end
    RT.on(function(ev) if ev.type == "whale_migration" then migrations[#migrations + 1] = ev end end)
end)

-- ── The Science database ─────────────────────────────────────────────────────
T.step("Science's database: Fauna -> Space leviathans", function()
    T.check("db: a Fauna section", SCIDB.has("fauna"))
    T.check("db: the leviathans' entry", SCIDB.has("fauna_leviathan"))
    local text = WHALES.dbText()
    for _, part in ipairs({"MIGRATIONS", "SONG", "ROGUES", "Deep Shroud", "space whales"}) do
        T.check("db: the text tells of " .. part, text:find(part, 1, true) ~= nil)
    end
    T.check("db: how close they let a ship come, from the whales' own setting", text:find("within 1.5 units", 1, true) ~= nil)
    T.check("db: how far the song carries, from the GM's setting", text:find("10 units away", 1, true) ~= nil)
    for k, v in pairs(WHALES.DB_KV) do
        T.check("db: key fits (" .. k .. ")", #k <= SCIDB.KV_KEY_MAX)
        T.check("db: value fits (" .. v .. ")", #v <= SCIDB.KV_VALUE_MAX)
    end
    local before = SCIDB.get("fauna_leviathan")
    SCIDB.sync()
    T.check("db: a second sync keeps the one entry", SCIDB.get("fauna_leviathan") == before)
end)

-- ── A lone whale ─────────────────────────────────────────────────────────────
T.step("a lone whale near the ship", function()
    w = WHALES.lone{x = 406000, y = 400000, heading = 0, linger = 300}
    book = w.book
    T.check("whale: a body on the radar", RT.valid(w.body) and w.body.components.radar_trace ~= nil)
    T.eq("whale: its radar icon", w.body.components.radar_trace.icon, "ragtag/img/radar/whale.png")
    T.check("whale: no model of its own (the poses draw it)", w.body.components.mesh_render == nil)
    T.eq("whale: no name on the radar", w.body:getCallSign(), "")
    T.eq("whale: Wildlife", w.body:getFaction(), "Wildlife")
    T.eq("whale: Science's type", w.body.components.typename.type_name, "Space whale")
    T.check("whale: targetable (a hull)", w.body.components.hull ~= nil and w.body.components.hull.max == 400)
    T.check("neutral: not the crew's enemy", not A:isEnemy(w.body) and not w.body:isEnemy(A))
    local pirate = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(500000, 500000)
    local cop = CpuShip():setTemplate("Adder MK5"):setFaction("Concord"):setPosition(500000, 501000)
    T.check("neutral: not the Corsairs' enemy", not pirate:isEnemy(w.body))
    T.check("neutral: not the Concord's enemy", not cop:isEnemy(w.body))
    pirate:destroy()
    cop:destroy()
    local poses = 0
    for _, p in pairs(book.poses) do if p:isValid() then poses = poses + 1 end end
    T.eq("flipbook: one entity per pose", poses, 24)
    local n, f = shown(book)
    T.eq("flipbook: exactly one pose on show", n, 1)
    T.eq("flipbook: the one it says", f, book.frame)
    T.eq("flipbook: at the whale's size", book.poses[f].components.mesh_render.scale, 10)
    T.eq("flipbook: the pose's mesh", book.poses[f].components.mesh_render.mesh, FLIPBOOK.poseFile("whale", f))
    T.check("whale: leaves in time", w.leave_at and w.leave_at > T.now() + 290)
    w.x0, w.y0, w.f0 = w.x, w.y, book.frame
end)
T.wait(1.5)
T.step("it swims and its fins move", function()
    T.check("swims: it moved", d(w.x0, w.y0, w.x, w.y) > 50, string.format("%.0f", d(w.x0, w.y0, w.x, w.y)))
    T.check("strokes: another pose is on show", book.frame ~= w.f0, tostring(book.frame))
    local n, f = shown(book)
    T.eq("strokes: still exactly one pose on show", n, 1)
    local px, py = book.poses[f]:getPosition()
    local bx, by = w.body:getPosition()
    T.check("strokes: the pose is where the whale is", d(px, py, bx, by) < 1, string.format("%.1f", d(px, py, bx, by)))
end)

-- ── Depth (the user, 2026-12-29): above and below the plane ──────────────────
local D = WHALES.DEPTH
T.step("depth: the bands, and where this whale swims", function()
    T.eq("depth: random by default", WORLD.get("whales", "depth"), "random")
    local function band(s) local lo, hi = WHALES.depthBand(s); return lo .. "," .. hi end
    T.eq("band: random", band("random"), -D.range .. "," .. D.range)
    T.eq("band: above", band("above"), D.min_off .. "," .. D.range)
    T.eq("band: below", band("below"), -D.range .. "," .. -D.min_off)
    T.eq("band: level", band("level"), "0,0")
    T.check("depth: within the band", math.abs(w.z) <= D.range, string.format("%.0f", w.z))
    local h = FLIPBOOK.height(book)
    T.check("depth: the pose on show drawn at it", h and math.abs(h - w.z) <= FLIPBOOK.HEIGHT_STEP,
        string.format("%s vs %.0f", tostring(h), w.z))
    local off = 0
    for _, p in pairs(book.poses) do
        if p:isValid() and math.abs(p.components.mesh_render.mesh_offset[3]) > 0 then off = off + 1 end
    end
    T.check("depth: the poses made off the plane", off > 0 or math.abs(w.z) < 1)
    WORLD.set("whales", "depth", "above")
    w.z, w.z_target = 0, 0
    w.f1 = book.frame
end)
T.wait(1.5)
T.step("depth: the GM's band changed, it rises into it", function()
    T.check("above: a new depth in the band", w.z_target >= D.min_off and w.z_target <= D.range,
        string.format("%.0f", w.z_target))
    T.check("above: rising, at its rate", w.z > D.rate * 0.5 and w.z <= D.rate * 2.5, string.format("%.1f", w.z))
    T.check("above: the pose on show changed (the stroke)", book.frame ~= w.f1)
    local h = FLIPBOOK.height(book)
    T.check("above: the pose on show drawn at the new depth", h and math.abs(h - w.z) <= FLIPBOOK.HEIGHT_STEP,
        string.format("%s vs %.1f", tostring(h), w.z))
    WORLD.set("whales", "depth", "level")
    w.z = D.rate * 0.5   -- (half a second from the plane)
end)
T.wait(1)
T.step("depth: level, back on the plane", function()
    T.eq("level: aiming for the plane", w.z_target, 0)
    T.eq("level: on it", w.z, 0)
    local h = FLIPBOOK.height(book)
    T.check("level: drawn exactly on it (a settled height is written)", h and math.abs(h) < 0.01, tostring(h))
    WORLD.set("whales", "depth", nil)
end)

-- ── The GM moves it (the GM screen selects and drags the body or any pose) ────
local hidden
T.step("the GM drags the whale's body", function()
    w.body:setPosition(w.x, w.y + 2000)
    w.dragged_to = {w.x, w.y + 2000}
end)
T.wait(0.3)
T.step("it stays where the GM put it", function()
    T.check("moved: the whale went with it", d(w.x, w.y, w.dragged_to[1], w.dragged_to[2]) < 100,
        string.format("%.0f", d(w.x, w.y, w.dragged_to[1], w.dragged_to[2])))
    T.check("moved: its new home (it lingers there)", d(w.home_x, w.home_y, w.dragged_to[1], w.dragged_to[2]) < 1)
    local px, py = FLIPBOOK.shown(book):getPosition()
    T.check("moved: the pose on show went too", d(px, py, w.x, w.y) < 1)
    -- Now a hidden pose, as a box select and drag might take only that.
    hidden = (book.frame + book.frames // 2) % book.frames
    book.poses[hidden]:setPosition(w.x - 2000, w.y)
    w.dragged_to = {w.x - 2000, w.y}
end)
T.wait(0.3)
T.step("dragging a hidden pose moves the whale too", function()
    T.check("pose moved: the whale went with it", d(w.x, w.y, w.dragged_to[1], w.dragged_to[2]) < 100,
        string.format("%.0f", d(w.x, w.y, w.dragged_to[1], w.dragged_to[2])))
    local bx, by = w.body:getPosition()
    T.check("pose moved: the body went too", d(bx, by, w.x, w.y) < 1)
    -- The GM deletes a pose: it is made again when its turn comes.
    hidden = (book.frame + book.frames // 2) % book.frames
    book.poses[hidden]:destroy()
    w.deleted = book.poses[hidden]
end)
T.waitFor("a deleted pose is made again when its turn comes", function()
    local p = book.poses[hidden]
    return p ~= w.deleted and p:isValid() and book.frame == hidden
end, 6)
T.step("and it is the one on show", function()
    local n, f = shown(book)
    T.eq("remade: exactly one pose on show", n, 1)
    T.eq("remade: that one", f, hidden)
    T.eq("remade: its mesh", book.poses[hidden].components.mesh_render.mesh, FLIPBOOK.poseFile("whale", hidden))
end)

-- ── Songs ────────────────────────────────────────────────────────────────────
T.waitFor("a ship within 10U: it sings, on the server's speakers", function()
    local s = WHALES.sung[#WHALES.sung]
    return s and s.mode == "server" and s.whale == w.body
end, 10)
T.step("songs: clients, then none", function()
    local s = WHALES.sung[#WHALES.sung]
    T.check("server: a whale song", s.id:find("^whale_song_") ~= nil, s.id)
    local h = WHALES.heard[#WHALES.heard]
    T.check("heard: the song logged, with the ship that heard it", h and h.whale == w.body and h.ship == A)
    WORLD.set("whales", "sound", "client")
    local before = #WHALES.sung
    T.check("client: played", WHALES.sing(w, 2000))
    s = WHALES.sung[#WHALES.sung]
    T.eq("client: one more song", #WHALES.sung, before + 1)
    T.eq("client: on the clients", s.mode, "client")
    T.check("client: louder nearer (2U of 10U)", s.volume > 80 and s.volume <= 100, tostring(s.volume))
    WORLD.set("whales", "sound", "off")
    T.check("off: silent", not WHALES.sing(w, 2000))
    T.eq("off: nothing played", #WHALES.sung, before + 1)
    WORLD.set("whales", "sound", "server")
end)

-- ── Startled ─────────────────────────────────────────────────────────────────
T.step("a ship comes within 1.5U", function()
    A:setPosition(w.x - 1000, w.y)
    w.d0 = 1000
end)
T.wait(1.5)
T.step("it swims away, faster, with a quicker stroke", function()
    local ax, ay = A:getPosition()
    T.check("startled: further away", d(ax, ay, w.x, w.y) > w.d0 + 150, string.format("%.0f", d(ax, ay, w.x, w.y)))
    T.eq("startled: half the stroke", w.period, 2)
    T.check("startled: it notes the ship (The Crossing's bonus)", w.startled_by == A and (w.startled_at or 0) > 0)
    A:setPosition(400000, 400000)
end)

-- ── Moving on ────────────────────────────────────────────────────────────────
T.step("its time is up", function() w.leave_at = T.now() end)
T.wait(0.5)
T.step("it moves on, out the way it faces", function()
    T.eq("moving on: travelling", w.mode, "travel")
    local e = w.route[1]
    T.check("moving on: 40U away", math.abs(d(w.x, w.y, e[1], e[2]) - 40000) < 1000, string.format("%.0f", d(w.x, w.y, e[1], e[2])))
    w.body:setPosition(e[1] - 500, e[2])     -- (moved as the GM would: the test does not wait 11 minutes)
end)
T.wait(0.5)
T.step("at its route's end it is gone", function()
    T.check("gone: the body", not w.body:isValid())
    T.check("gone: every pose", next(book.poses) == nil)
    T.eq("gone: off the list", #WHALES.list, 0)
end)

-- ── Passing ──────────────────────────────────────────────────────────────────
T.step("a whale passing the ship", function()
    w = WHALES.passing(A)
    local ax, ay = A:getPosition()
    T.eq("passing: on a route", w.mode, "travel")
    T.check("passing: starts 20U off", math.abs(d(ax, ay, w.x, w.y) - d(0, 0, 20000, 3000)) < 500,
        string.format("%.0f", d(ax, ay, w.x, w.y)))
    local p = w.route[1]
    T.check("passing: about 3U from the ship", math.abs(d(ax, ay, p[1], p[2]) - 3000) < 50)
    T.eq("passing: two legs", #w.route, 2)
    WHALES.removeAll()
    T.check("remove: gone", not w.body:isValid() and #WHALES.list == 0)
end)

-- ── A migration ──────────────────────────────────────────────────────────────
local pod
T.step("a migration past the ship", function()
    WORLD.set("whales", "adults", 3)
    WORLD.set("whales", "calves", 1)
    pod = WHALES.migratePast(A)
    T.eq("pod: adults and calves", #pod.whales, 4)
    local calves = 0
    for _, m in ipairs(pod.whales) do
        if m.size == 4 then calves = calves + 1 end
        T.eq("pod: travelling", m.mode, "travel")
        T.check("pod: each knows its pod", m.pod == pod)
    end
    T.eq("pod: one calf", calves, 1)
    T.check("pod depth: one for the pod", pod.depth and math.abs(pod.depth) <= WHALES.DEPTH.range)
    for _, m in ipairs(pod.whales) do
        T.check("pod depth: together round it", math.abs(m.z - pod.depth) <= WHALES.DEPTH.pod_spread + 0.01
            and math.abs(m.z) <= WHALES.DEPTH.range, string.format("%.0f vs %.0f", m.z, pod.depth))
    end
    local carriers = 0
    for _, m in ipairs(pod.whales) do if m.ambergris then carriers = carriers + 1 end end
    T.eq("ambergris: one whale carries it", carriers, 1)
    T.check("ambergris: an adult", pod.ambergris_by and pod.ambergris_by.size == 10 and pod.ambergris_by.ambergris)
    T.check("pod: 80U end to end", math.abs(d(pod.from[1], pod.from[2], pod.to[1], pod.to[2]) - 80000) < 5000)
    T.eq("pod: listed", WHALES.pods[#WHALES.pods], pod)
    T.eq("pod: alive", #WHALES.podAlive(pod), 4)
    T.eq("event: the director hears of it", migrations[#migrations] and migrations[#migrations].data.whales, 4)
    -- WHALES.removePod takes one pod and leaves every other whale.
    local other = WHALES.lone{x = 450000, y = 450000, linger = 0}
    local spare = WHALES.migrate{from = {460000, 460000}, to = {560000, 460000}, adults = 1, calves = 0}
    WHALES.removePod(spare)
    T.eq("removePod: its whales gone", #WHALES.podAlive(spare), 0)
    T.check("removePod: off the list", WHALES.pods[#WHALES.pods] == pod)
    T.check("removePod: other whales stay", RT.valid(other.body) and #WHALES.podAlive(pod) == 4)
    other.body:destroy()
    for _, m in ipairs(pod.whales) do m.body:setPosition(m.route[1][1], m.route[1][2]) end   -- (the far end, at once)
end)
T.wait(0.5)
T.step("the pod reaches the far end and is gone", function()
    T.eq("pod: no whales left", #WHALES.list, 0)
    T.eq("pod: off the list", #WHALES.pods, 0)
end)
T.step("the GM's routes cross the Drift", function()
    for _, r in ipairs(WHALES.ROUTES) do
        local a, b = WHALES.routeEnds(r.from, r.to)
        T.check("route " .. r.label .. ": both regions exist", a ~= nil)
        if a then
            T.eq("route " .. r.label .. ": starts outside " .. r.from, VERSE.regionAt(a[1], a[2]).name ~= r.from, true)
            T.check("route " .. r.label .. ": a long way", d(a[1], a[2], b[1], b[2]) > 100000)
        end
        T.check("route " .. r.label .. ": a short GM label", #r.label <= 18 + 2)   -- (the arrow is 3 bytes)
    end
end)

-- ── Going round things (playtest 2026-12-28: a whale swam through a rock field and died) ─────────────────
-- A fast whale (10x speed, 5x turn: the same geometry, in seconds) on a 14U route with a mine in its path and a
-- wall of asteroids across it: it gets there unhurt and every rock is still there. Then, switched off, one swims
-- straight into a rock: the rock goes off (what the playtest saw).
local rocks, mine, runner, low_hull, went_round = {}, nil, nil, nil, false
T.step("hazards in a whale's way", function()
    local ax, ay = A:getPosition()
    local bx, by = ax + 50000, ay + 20000
    mine = Mine():setPosition(bx + 3500, by)
    for i = -8, 8 do
        rocks[#rocks + 1] = Asteroid():setPosition(bx + 8000, by + i * 450):setSize(150)
    end
    local hz = WHALES.hazards(bx + 6000, by, 6000, 400)
    T.eq("hazards: the mine and every rock", #hz, #rocks + 1)
    T.eq("clear: straight ahead it would touch the mine", WHALES.clearAlong(bx, by, 0, 8000, hz) < 3500, true)
    T.eq("clear: straight up it is open", WHALES.clearAlong(bx, by, -90, 8000, hz), 8000)
    T.eq("setup: avoiding on by default", WORLD.get("whales", "avoid"), true)
    runner = WHALES.spawn{x = bx, y = by, heading = 0, mode = "travel", route = {{bx + 14000, by}},
                          speed = 600, turn_rate = 30}
    low_hull = runner.body.components.hull.current
end)
T.waitFor("the whale gets past them", function()
    if RT.valid(runner.body) then
        runner._trace = runner._trace or {}
        if #runner._trace < 40 and (not runner._tt or T.now() >= runner._tt) then
            runner._tt = T.now() + 1
            local ax, ay = A:getPosition()
            runner._trace[#runner._trace + 1] = string.format("(%.0f,%.0f h%.0f o%s)", runner.x - ax - 50000,
                runner.y - ay - 20000, runner.heading, tostring(runner._avoid_off))
        end
        low_hull = math.min(low_hull, runner.body.components.hull.current)
        went_round = went_round or runner.avoiding == true
        return false
    end
    return true
end, 90)
T.step("unhurt, and nothing went off", function()
    T.eq("avoid: the whale was never hurt", low_hull, math.floor(WHALES.HULL))
    T.check("avoid: it went round something", went_round)
    T.check("avoid: the mine is still there", mine:isValid())
    local left = 0
    for _, r in ipairs(rocks) do if r:isValid() then left = left + 1 end end
    T.eq("avoid: every rock still there", left, #rocks)
    local ax, ay = A:getPosition()
    T.check("avoid: it reached its route's end (and is gone)", #WHALES.list == 0,
        string.format("at %.0f, %.0f from the start (the end is 14000, 0), heading %.0f, off %s, speed x%.2f",
            runner.x - ax - 50000, runner.y - ay - 20000, runner.heading, tostring(runner._avoid_off),
            runner._avoid_f or 1) .. " " .. table.concat(runner._trace or {}, " "))
end)
-- A belt as dense as the Gauntlet's (150 rocks in 77U by 8U: about one every 2U, sizes 80-260), laid out from a
-- fixed seed: with the margin it reads as a solid wall too long to go round, so the whale squeezes through.
local belt, crosser = {}, nil
T.step("a belt as dense as the Gauntlet", function()
    for _, r in ipairs(rocks) do if r:isValid() then r:destroy() end end
    if mine:isValid() then mine:destroy() end
    local ax, ay = A:getPosition()
    local bx, by = ax + 50000, ay + 60000
    local seed = 12345
    local function rnd() seed = (seed * 1103515245 + 12345) % 2147483648; return seed / 2147483648 end
    for _ = 1, 45 do
        belt[#belt + 1] = Asteroid():setPosition(bx + 4000 + rnd() * 6000, by - 15000 + rnd() * 30000)
            :setSize(80 + rnd() * 180)
    end
    crosser = WHALES.spawn{x = bx, y = by, heading = 0, mode = "travel", route = {{bx + 16000, by}},
                           speed = 600, turn_rate = 30}
    low_hull, went_round = crosser.body.components.hull.current, false
end)
local trace = {}
T.waitFor("the whale crosses the belt", function()
    if RT.valid(crosser.body) then
        if #trace < 60 and (not crosser._tt or T.now() >= crosser._tt) then
            crosser._tt = T.now() + 2
            local ax, ay = A:getPosition()
            trace[#trace + 1] = string.format("(%.0f,%.0f h%.0f o%s%s f%.2f)", crosser.x - ax - 50000, crosser.y - ay - 60000,
                crosser.heading, tostring(crosser._avoid_off), crosser.squeezing and "S" or "", crosser._avoid_f or 1)
        end
        if crosser.body.components.hull.current < low_hull then
            trace[#trace + 1] = "HIT"
        end
        low_hull = math.min(low_hull, crosser.body.components.hull.current)
        went_round = went_round or crosser.avoiding == true
        return false
    end
    return true
end, 120)
T.step("through the belt unhurt", function()
    local left = 0
    for _, r in ipairs(belt) do if r:isValid() then left = left + 1 end end
    T.eq("belt: every rock still there", left, #belt)
    T.check("belt: the whale was never hurt", low_hull == math.floor(WHALES.HULL), table.concat(trace, " "))
    T.check("belt: it steered", went_round)
    for _, r in ipairs(belt) do if r:isValid() then r:destroy() end end
    WHALES.removeAll()
end)
local lone_rock
T.step("switched off, a whale swims into a rock", function()
    WORLD.set("whales", "avoid", false)
    local ax, ay = A:getPosition()
    local bx, by = ax + 50000, ay - 20000
    lone_rock = Asteroid():setPosition(bx + 3000, by):setSize(150)
    runner = WHALES.spawn{x = bx, y = by, heading = 0, mode = "travel", route = {{bx + 8000, by}},
                          speed = 600, turn_rate = 30}
end)
T.waitFor("the rock goes off", function() return not lone_rock:isValid() end, 30)
T.step("switched back on", function()
    T.check("off: the whale was hurt", not RT.valid(runner.body)
        or runner.body.components.hull.current < runner.body.components.hull.max)
    WORLD.set("whales", "avoid", true)
    WHALES.removeAll()
    if mine:isValid() then mine:destroy() end
    for _, r in ipairs(rocks) do if r:isValid() then r:destroy() end end
end)

-- ── Hunted (what a future whale hunt needs) ──────────────────────────────────
local hunter, prey, spoil_c0
local kills = {}
T.step("a hunter ordered to attack a whale", function()
    RT.on(function(ev) if ev.type == "whale_killed" then kills[#kills + 1] = ev end end)
    local ax, ay = A:getPosition()
    -- The whale swims toward the hunter, which waits half a unit off, facing it: a slow CI runner once spent the old
    -- 30 s chasing a whale swimming away from it (2026-12-22).
    prey = WHALES.lone{x = ax + 30000, y = ay, heading = 180, linger = 0}
    hunter = CpuShip():setTemplate("Adder MK5"):setFaction("Corsairs"):setPosition(ax + 29500, ay):setRotation(0)
    hunter:orderAttack(prey.body)
end)
T.waitFor("an AI ship ordered to attack it hits it", function()
    return prey.body:isValid() and prey.body.components.hull.current < prey.body.components.hull.max
end, 60)
T.wait(1)
T.step("hurt, it flees the hunter", function()
    T.check("hurt: fleeing for a while", prey.hurt_until and prey.hurt_until > T.now() + 20)
    T.check("hurt: from the hunter", prey.hurt_by == hunter)
    T.eq("hurt: the quick stroke", prey.period, 2)
    applyDamageToEntity(prey.body, 5000, {type = "kinetic", instigator = hunter})
end)
T.wait(0.5)
T.step("killed: reported, and gone", function()
    local ev = kills[#kills]
    T.check("killed: a whale_killed event", ev ~= nil)
    T.eq("killed: not by the crew", ev and ev.data.by_player, false)
    T.eq("killed: an adult", ev and ev.data.calf, false)
    T.check("killed: off the list", #WHALES.list == 0)
    T.check("killed: every pose gone", next(prey.book.poses) == nil)
    hunter:destroy()
    -- Its spoils (the user, 2026-12-28): two casks of oil, two slabs of blubber, 100-200 cr in all, where it died.
    T.eq("spoils: four pieces", #(prey.spoils or {}), 4)
    T.check("spoils: 100-200 cr in all", prey.spoils_cr and prey.spoils_cr >= 100 and prey.spoils_cr <= 200,
        tostring(prey.spoils_cr))
    local names = {}
    for _, o in ipairs(prey.spoils or {}) do
        names[o:getCallSign()] = (names[o:getCallSign()] or 0) + 1
    end
    T.eq("spoils: two casks of oil", names["Whale oil"], 2)
    T.eq("spoils: two slabs of blubber", names["Blubber"], 2)
    local ox, oy = prey.spoils[1]:getPosition()
    -- (Some slack: the hunter, still flying beside it for this half second, can bump a pod; failed once, 2026-12-29.)
    local sd = math.sqrt((ox - prey.x) ^ 2 + (oy - prey.y) ^ 2)
    T.check("spoils: within the spread", sd <= WHALES.SPOILS.spread + 300, string.format("%.0f", sd))
    spoil_c0 = RT.credits(A)
    A:setPosition(ox, oy)
end)
T.wait(2)
T.step("spoils: flown into, paid", function()
    T.check("spoils: collected", not prey.spoils[1]:isValid())
    T.check("spoils: credits", RT.credits(A) > spoil_c0, string.format("%d -> %d", spoil_c0, RT.credits(A)))
    for _, o in ipairs(prey.spoils) do if o:isValid() then o:destroy() end end
    -- A calf: half.
    local _, cr = WHALES.dropSpoils({x = 0, y = 0, size = 4})
    T.check("spoils: a calf half (50-100)", cr >= 50 and cr <= 100, tostring(cr))
    local _, cr2 = WHALES.dropSpoils({x = 0, y = 0, size = 4})
    T.check("spoils: a second calf too", cr2 >= 50 and cr2 <= 100)
end)

-- ── Ambergris (the user, 2026-12-29): one lump a migration, 200 cr ─────────────────────────────────────────────
local apod, acarrier, amb_c0
local ambers = {}
T.step("ambergris: a pod near the ship, just set out", function()
    RT.on(function(ev) if ev.type == "whale_ambergris" then ambers[#ambers + 1] = ev end end)
    local ax, ay = A:getPosition()
    apod = WHALES.migrate{from = {ax + 4000, ay}, to = {ax + 90000, ay}, adults = 2, calves = 1}
    acarrier = apod.ambergris_by
    T.check("ambergris: carried", acarrier ~= nil and acarrier.ambergris)
end)
T.wait(1)
T.step("ambergris: not in the first minute", function()
    T.check("ambergris: still carried", acarrier.ambergris and apod.ambergris == nil)
    apod.started = T.now() - WHALES.AMBERGRIS.after - 1
    A:setPosition(acarrier.x + 200000, acarrier.y)   -- nobody near
end)
T.wait(1)
T.step("ambergris: not with nobody near", function()
    T.check("ambergris: still carried, nobody to find it", acarrier.ambergris and apod.ambergris == nil)
    A:setPosition(acarrier.x, acarrier.y + 5000)      -- within singing range
end)
T.waitFor("ambergris: let go with a crew in range", function() return apod.ambergris ~= nil end, 3)
local amb_x, amb_y
T.step("ambergris: in its wake, worth 200 cr", function()
    T.check("ambergris: no longer carried", not acarrier.ambergris)
    T.eq("ambergris: its name", apod.ambergris:getCallSign(), "Ambergris")
    amb_x, amb_y = apod.ambergris:getPosition()
    T.check("ambergris: near the whale", math.sqrt((amb_x - acarrier.x) ^ 2 + (amb_y - acarrier.y) ^ 2) < 1500)
    T.eq("ambergris: the director hears of it", #ambers, 1)
    amb_c0 = RT.credits(A)
    A:setPosition(amb_x, amb_y)
end)
T.wait(2)
T.step("ambergris: flown into, paid", function()
    T.check("ambergris: collected", not apod.ambergris:isValid())
    T.eq("ambergris: 200 cr", RT.credits(A) - amb_c0, WHALES.AMBERGRIS.credits)
    -- Once a pod: the carrier killed now leaves only its oil and blubber.
    applyDamageToEntity(acarrier.body, 5000, {type = "kinetic"})
end)
T.wait(0.5)
T.step("ambergris: once a pod", function()
    T.eq("ambergris: no second one", #ambers, 1)
    T.eq("ambergris: just the four spoils", #(acarrier.spoils or {}), 4)
    for _, o in ipairs(acarrier.spoils or {}) do if o:isValid() then o:destroy() end end
    WHALES.removePod(apod)
    -- Killed before letting it go: it is among the spoils.
    apod = WHALES.migrate{from = {450000, 450000}, to = {550000, 450000}, adults = 1, calves = 0}
    acarrier = apod.ambergris_by
    applyDamageToEntity(acarrier.body, 5000, {type = "kinetic"})
end)
T.wait(0.5)
T.step("ambergris: a carrier killed leaves it with its spoils", function()
    T.check("ambergris: dropped", apod.ambergris ~= nil and apod.ambergris:isValid())
    T.eq("ambergris: the director hears of it", #ambers, 2)
    if apod.ambergris and apod.ambergris:isValid() then apod.ambergris:destroy() end
    for _, o in ipairs(acarrier.spoils or {}) do if o:isValid() then o:destroy() end end
    WHALES.removePod(apod)
end)

-- ── Temper: peaceful, or a grudge (the user, 2026-12-30) ────────────────────────────────────────────────────────
local gw, grudges, g_hull0, sh0, calf = nil, {}, nil, nil, nil
-- What Science's sensors show comes as a pop-up on Science, Operations and Single Pilot, not a log line.
local function popped(fragment)
    for _, p in ipairs(WHALES.popups) do
        if p.ship == A and p.text:find(fragment, 1, true) then return true end
    end
    return false
end
T.step("peaceful: a hurt whale holds nothing against anyone", function()
    RT.on(function(ev) if ev.type == "whale_grudge" then grudges[#grudges + 1] = ev end end)
    A:setShieldsActive(true)
    T.eq("temper: grudge by default (since 2026-12-30)", WORLD.get("whales", "temper"), "grudge")
    T.check("no grudge to start", WHALES.grudge(A) == nil)
    WORLD.set("whales", "temper", "peaceful")
    local ax, ay = A:getPosition()
    gw = WHALES.lone{x = ax + 6000, y = ay, linger = 0}
    applyDamageToEntity(gw.body, 100, {type = "kinetic", instigator = A})
end)
T.wait(0.5)
T.step("peaceful: it only flees; then grudge, and a stray shot", function()
    T.check("peaceful: no grudge", WHALES.grudge(A) == nil)
    T.check("peaceful: hunting nobody", gw.quarry == nil)
    T.eq("peaceful: no grudge event", #grudges, 0)
    WORLD.set("whales", "temper", "grudge")
    WHALES.damage_by = {}
    applyDamageToEntity(gw.body, 10, {type = "kinetic", instigator = A})
end)
T.wait(0.5)
T.step("a stray shot: a warning, no grudge", function()
    T.check("stray: warned", gw.warned == true)
    T.check("stray: a pop-up for Science", popped("turned sharp and loud"))
    T.eq("pop-ups: on the sensor consoles", table.concat(WHALES.POPUP_CONSOLES, ","), "Science,Operations,SinglePilot")
    T.check("stray: no grudge", WHALES.grudge(A) == nil)
    applyDamageToEntity(gw.body, WHALES.GRUDGE.hurt, {type = "kinetic", instigator = A})
end)
T.wait(0.5)
T.step("a clear attack: a grudge, on the ship's record", function()
    local g = WHALES.grudge(A)
    T.check("grudge: set, for a hurt", g ~= nil and g.why == "hurt")
    T.check("grudge: on the ship's saved record", RT.shipRecord(A).whale_grudge == g)
    T.eq("grudge: the director hears of it", #grudges, 1)
    T.check("grudge: a pop-up for Science", popped("They will remember the " .. A:getCallSign()))
end)
T.waitFor("an adult whale near it hunts it", function() return gw.quarry == A end, 3)
-- Playtest 2026-12-30: a crew flying with shields off was rammed on sight (shields off count as low) and never heard a
-- pulse. Now it always sings first: shields off, it pulses and does not ram until RAM.pulses_first pulses.
T.step("shields off: it comes to sing at them first", function()
    T.check("setup: the ship has shields", A:getShieldCount() > 0 and A:getShieldMax(0) > 0)
    A:setShieldsActive(false)
    T.check("setup: shields off count as low", WHALES.shieldsLow(A))
    g_hull0 = A:getHull()
    local ax, ay = A:getPosition()
    gw.body:setPosition(ax + 2600, ay)   -- (as the GM would drag it: no waiting for it to swim in)
end)
T.waitFor("a sonic pulse", function() return (gw.pulses or 0) >= 1 end, 10)
T.step("shields off: the first pulse, and no ram yet", function()
    T.check("sing first: not ramming after one pulse", gw.attack and gw.attack.state ~= "ram"
        and (gw.rams or 0) == 0, gw.attack and gw.attack.state)
    T.eq("sing first: the hull untouched", A:getHull(), g_hull0)
    T.check("sing first: the pop-up", popped("the whale songs have changed and are now targeted at us"))
    A:setShieldsActive(true)
    T.check("shields up: not low", not WHALES.shieldsLow(A))
    sh0 = A:getShieldLevel(0)
end)
T.waitFor("another pulse, on the shields", function() return (gw.pulses or 0) >= 2 end, 10)
T.step("the pulse took shields, not hull", function()
    T.check("pulse: the front shield hit", A:getShieldLevel(0) < sh0 - WHALES.SONIC.emp * 0.5,
        string.format("%.0f -> %.0f", sh0, A:getShieldLevel(0)))
    if A:getShieldCount() > 1 then
        T.check("pulse: every segment hit", A:getShieldLevel(1) < A:getShieldMax(1) - WHALES.SONIC.emp * 0.5)
    end
    T.eq("pulse: the hull untouched (EMP)", A:getHull(), g_hull0)
    T.check("pulse: not ramming while the shields hold", gw.attack and gw.attack.state ~= "ram")
    A:setShieldsActive(false)   -- shields down: next it rams
end)
T.waitFor("shields down: it rams", function() return (gw.rams or 0) >= 1 end, 30)
T.step("rammed: the hull hit hard, and it swims on through", function()
    T.check("ram: only after it sang enough", (gw.pulses or 0) >= WHALES.RAM.pulses_first, tostring(gw.pulses))
    T.check("ram: the pop-up as it charged", popped("It is coming straight at us"))
    T.check("ram: hull damage", A:getHull() <= g_hull0 - WHALES.RAM.damage + 1,
        string.format("%.0f -> %.0f", g_hull0, A:getHull()))
    T.eq("ram: on through", gw.attack and gw.attack.state, "through")
    A:setHull(A:getHullMax())
    A:setShieldsActive(true)
    applyDamageToEntity(gw.body, 5000, {type = "kinetic", instigator = A})
end)
T.wait(0.5)
T.step("killed one: the grudge is for a kill now; calves never hunt", function()
    T.eq("kill: why", WHALES.grudge(A) and WHALES.grudge(A).why, "killed")
    for _, o in ipairs(gw.spoils or {}) do if o:isValid() then o:destroy() end end
    local ax, ay = A:getPosition()
    calf = WHALES.lone{x = ax + 5000, y = ay, linger = 0, size = 4}
    gw = WHALES.lone{x = ax - 5000, y = ay, linger = 0}
end)
T.wait(1.5)
T.step("a calf flees; an adult hunts", function()
    T.check("calf: hunting nobody", calf.quarry == nil)
    T.eq("adult: hunting the ship", gw.quarry, A)
    WORLD.set("whales", "temper", "peaceful")
end)
T.wait(0.5)
T.step("peaceful again: the hunt is off, the grudge kept", function()
    T.check("peaceful: hunting nobody", gw.quarry == nil)
    T.check("peaceful: the grudge kept", WHALES.grudge(A) ~= nil)
    WORLD.set("whales", "temper", nil)   -- (the default again, grudge: with no whales near, nobody is hunted)
    WHALES.removeAll()
    WHALES.damage_by = {}
    A:setHull(A:getHullMax())
end)

-- ── The GM's buttons ─────────────────────────────────────────────────────────
T.step("the GM's buttons", function()
    local buttons = {}
    WORLD._registry.whales.gmMenu(function(label, fn) buttons[#buttons + 1] = {label = label, fn = fn} end, function() end)
    local function press(prefix)
        for _, b in ipairs(buttons) do if b.label:find(prefix, 1, true) == 1 then b.fn(); return true end end
        T.check("GM: a button " .. prefix, false)
    end
    A:setRotation(90)
    press("Whale by ship")
    T.eq("GM: a whale by the ship", #WHALES.list, 1)
    local ax, ay = A:getPosition()
    local demo = WHALES.list[1]
    T.check("demo: 2.5U away", math.abs(d(ax, ay, demo.x, demo.y) - 2500) < 50)
    T.check("demo: dead ahead (the ship faces +y)", math.abs(demo.x - ax) < 50 and demo.y > ay)
    T.check("demo: crossing the bow", math.abs(math.abs((demo.heading - 90 + 180) % 360 - 180) - 90) < 1)
    T.check("demo: outside where it would shy away", d(ax, ay, demo.x, demo.y) > demo.startle_range)
    T.eq("demo: lingers", demo.mode, "wander")
    T.check("demo: near the plane, for the main screen", math.abs(demo.z) <= WHALES.DEPTH.demo_max,
        string.format("%.0f", demo.z))
    press("Whale near ship")
    T.eq("GM: a whale near the ship", #WHALES.list, 2)
    T.check("GM: 6U away", math.abs(d(ax, ay, WHALES.list[2].x, WHALES.list[2].y) - 6000) < 100)
    press("Whale passing ship")
    T.eq("GM: and one passing", #WHALES.list, 3)
    press("Songs: server")
    T.eq("GM: songs to the clients", WORLD.get("whales", "sound"), "client")
    WORLD.set("whales", "sound", "server")
    press("Avoid rocks: ON")
    T.eq("GM: avoiding switched off", WORLD.get("whales", "avoid"), false)
    WORLD.set("whales", "avoid", true)
    press("Depth: random")
    T.eq("GM: depth above", WORLD.get("whales", "depth"), "above")
    WORLD.set("whales", "depth", "below")
    press("Depth: random")   -- (the button cycles from the setting now, whatever its label said)
    T.eq("GM: below then level", WORLD.get("whales", "depth"), "level")
    WORLD.set("whales", "depth", nil)
    T.check("GM: the status tells the depth", WHALES.statusText():find("Depth: above and below the plane", 1, true) ~= nil)
    T.check("GM: the status tells the grudge", WHALES.statusText():find("Grudge against " .. A:getCallSign(), 1, true) ~= nil)
    press("Forgive ship")
    T.check("GM: forgiven", WHALES.grudge(A) == nil)
    press("Temper: grudge")
    T.eq("GM: temper peaceful", WORLD.get("whales", "temper"), "peaceful")
    press("Temper: grudge")     -- (cycles from the setting now)
    T.eq("GM: and back to grudge", WORLD.get("whales", "temper"), "grudge")
    WORLD.set("whales", "temper", nil)
    press("Remove all whales")
    T.eq("GM: all removed", #WHALES.list, 0)
    for _, b in ipairs(buttons) do
        T.check("GM: label fits (" .. b.label .. ")", #b.label <= 18)
    end
end)

-- ── On their own ─────────────────────────────────────────────────────────────
-- A migration of the whales' own choosing: past a ship in quiet space, with port talk while it swims.
T.step("a migration on its own: past the ship, and the ports talk of it", function()
    A:setPosition(400000, 400000)   -- open space: quiet
    local pod = WHALES.ambientMigration()
    T.check("on its own: a pod", pod ~= nil and #WHALES.podAlive(pod) > 0)
    local ax, ay = A:getPosition()
    T.check("on its own: past the ship (80U end to end, around it)",
        pod and math.abs(d(pod.from[1], pod.from[2], pod.to[1], pod.to[2]) - 80000) < 5000
        and d(ax, ay, (pod.from[1] + pod.to[1]) / 2, (pod.from[2] + pod.to[2]) / 2) < 5000)
    T.eq("on its own: one port rumor", T.rumors(WHALES.RUMOR), 1)
    local text
    for _, r in ipairs(RUMORS._injected) do if r.category == WHALES.RUMOR then text = r.text end end
    T.check("on its own: the rumor says where", text and text:find("crossing near", 1, true) ~= nil, tostring(text))
    -- Never two at once: the migration timer at every second, always: no second pod while this one swims.
    WORLD.set("whales", "migration_secs", 1)
    WORLD.set("whales", "migration_chance", 1)
    WORLD.set("whales", "ambient_secs", 100000)
end)
T.wait(3)
T.step("never two migrations at once; the rumor goes with the pod", function()
    T.eq("one at a time", #WHALES.pods, 1)
    WHALES.removePod(WHALES.pods[1])
    T.eq("rumor: gone with the pod", T.rumors(WHALES.RUMOR), 0)
end)
T.waitFor("with none out, the timer sends the next", function() return #WHALES.pods == 1 end, 5)
T.step("rogues next", function()
    WHALES.removeAll()
    T.eq("remove all: the rumor too", T.rumors(WHALES.RUMOR), 0)
    WORLD.set("whales", "migration_secs", nil)
    WORLD.set("whales", "migration_chance", nil)
end)

T.step("whales on their own, every second", function()
    WORLD.set("whales", "ambient", true)
    WORLD.set("whales", "ambient_secs", 1)
end)
T.waitFor("a whale comes by (half the chances)", function() return #WHALES.list > 0 end, 15)
T.step("the plugin switched off takes every whale with it", function()
    WORLD.set("whales", "ambient", false)
    local whale = WHALES.list[1]
    T.eq("ambient: passing", whale.mode, "travel")
    WORLD.disable("whales")
    T.eq("off: no whales", #WHALES.list, 0)
    T.check("off: the body gone", not whale.body:isValid())
    WORLD.enable("whales")
    WORLD.set("whales", "adults", nil)
    WORLD.set("whales", "calves", nil)
    WORLD.set("whales", "ambient_secs", nil)
end)

-- ── A launch in the clamp is never hunted (playtest 2026-12-30) ─────────────────────────────────────────────────
-- The Finch shares the Magpie's record, so its grudge, and sat where the Magpie was: the whale picked it (the
-- nearest-ship tie), rammed the hidden Finch to death, lost, and the rebuilt Magpie had none. The whale is put just
-- past the Finch, so a whale that could hunt it would pick it.
local SH, F, cw = RT.SHUTTLE, nil, nil
T.step("a launch: the Magpie with a bay, in open space", function()
    WHALES.removeAll()
    A:setPosition(400000, 400000)
    A:setHull(A:getHullMax())
    A:setShieldsActive(true)
    RT.grantUpgrade("shuttle_bay", "test", A)
end)
T.waitFor("the Finch in the clamp", function() return SH.of(A) ~= nil and SH.isAboard(SH.of(A)) end, 20)
T.step("a grudge, and an adult whale just past the Finch", function()
    F = SH.of(A)
    WHALES.setGrudge(A, "hurt")
    T.check("launch: it shares its carrier's grudge", WHALES.grudge(F) ~= nil)
    T.check("launch: aboard, not huntable", not WHALES.huntable(F))
    T.check("launch: its carrier is", WHALES.huntable(A))
    local ax, ay = A:getPosition()
    local fx, fy = F:getPosition()
    local dx, dy, n = fx - ax, fy - ay, d(ax, ay, fx, fy)
    if n < 1 then dx, dy, n = 1, 0, 1 end
    cw = WHALES.lone{x = fx + dx / n * 5000, y = fy + dy / n * 5000, linger = 0}
end)
T.wait(1.5)
T.step("aboard: the whale hunts the Magpie, not its Finch", function()
    T.check("clamp: the quarry is the carrier", cw.quarry == A,
        cw.quarry == F and "the Finch" or tostring(cw.quarry and cw.quarry:getCallSign()))
    -- The GM's status: one grudge line, the Magpie's (playtest: a second one with no name, the Finch's).
    local status, lines = WHALES.statusText(), 0
    for _ in status:gmatch("Grudge against ") do lines = lines + 1 end
    T.eq("status: one grudge line, not one for the Finch too", lines, 1)
    T.check("status: the Magpie's, being hunted", status:find("Grudge against " .. A:getCallSign() .. " (hurt a whale): 1 hunting it now", 1, true) ~= nil, status)
    F:commandUndock()
end)
T.waitFor("the Finch out flying", function() return not SH.isAboard(F) end, 5)
T.step("flying: fair game", function()
    T.check("flying: huntable", WHALES.huntable(F))
    A:setPosition(400000, 430000)                -- the Magpie out of song range; the Finch by the whale
    F:setPosition(cw.x + 3000, cw.y)
    cw.quarry, cw.attack, cw._quarry_look = nil, nil, 0
end)
T.wait(1.5)
T.step("flying: the whale hunts the Finch", function()
    T.check("flying: the quarry is the Finch", cw.quarry == F, tostring(cw.quarry and cw.quarry:getCallSign()))
    WHALES.removeAll()
    RT.shipRecord(A).whale_grudge = nil
end)
