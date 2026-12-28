-- The Pit (ee/ragtag/world/pit.lua; the station and region: verse/extensions/the_pit.lua): the asteroid
-- ring with its one opening, the rumors, the pit boss's tier gate, three offers with purses, signing up
-- (opponents across the ring, hostile, a countdown), and every way a bout ends: not getting in (lost),
-- every opponent down (won, the purse, no standing lost), an opponent leaving the ring (won), the crew
-- leaving it (lost), and yielding (lost). Each bout leaves a row in the fight log. The ring refills.
-- After a fought bout the pit boss's hail asks the crew to rate it (five replies); unanswered, the question opens
-- their next call; a yield mid-fight is asked on the same channel; a bout never fought is not asked.
--
-- Not covered: a real fight (opponents are destroyed or moved by script; the crew is moved by teleport).

T.suite("world")

local A, st
local cx, cy
local opp

local function dist(e)
    local x, y = e:getPosition()
    return math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / 1000
end
local function lastRow() local r = BOUT.rows(); return r[#r] end
local function pitLine(p)
    local f = p.components.custom_ship_functions
    for i = 1, #f do if tostring(f[i].name) == "pit_relay" then return tostring(f[i].caption) end end
    return nil
end
local function nearStation() local sx, sy = T.find(PIT.STATION):getPosition(); T.moveTo(sx - 1500, sy) end
local function book(slot)
    st.cooldown[A] = nil
    st.offers[A] = nil
    for _, o in ipairs(PIT.offers(st, A)) do
        if o.slot == (slot or "easy") then return PIT.signUp(st, A, o) end
    end
    return false
end

T.step("setup", function()
    A = T.P()
    st = T.world("pit")
    T.check("setup: the plugin is running", WORLD.isEnabled("pit") and st and st._initialized)
    cx, cy = PIT.centre()
    T.eq("setup: the ring's centre is the region's", cx .. "," .. cy, "158000,32000")
    BOUT.LOG_KEY = "ragtag.fightlog.test"
    BOUT._log = nil
end)

T.step("the ring", function()
    local st_e = T.find(PIT.STATION)
    T.check("ring: the pit boss's station", RT.valid(st_e))
    T.check("ring: the station sits outside the ring, by the opening (west)", st_e and dist(st_e) > PIT.OUTSIDE_U
        and select(1, st_e:getPosition()) < cx)
    T.eq("ring: dense", #st.rocks, PIT.ASTEROIDS)
    local off_band, in_gap = 0, 0
    for _, a in ipairs(st.rocks) do
        local d = dist(a)
        if math.abs(d - PIT.RING_R) > PIT.BAND_U + 0.01 then off_band = off_band + 1 end
        local x, y = a:getPosition()
        local ang = math.deg(math.atan(x - cx, -(y - cy))) % 360
        if math.abs(((ang - PIT.OPEN_ANGLE) + 180) % 360 - 180) < PIT.OPEN_WIDTH / 2 - 1 then in_gap = in_gap + 1 end
    end
    T.eq("ring: every rock in the band (15U across)", off_band, 0)
    T.eq("ring: the opening is clear", in_gap, 0)
    -- The route planner's fence: invisible markers all round the band, the opening included.
    T.eq("fence: markers all round", #st.markers, PIT.MARKERS)
    local fenced_gap, bare = 0, 0
    for _, m in ipairs(st.markers) do
        T.check("fence: an avoid range", m.components.avoid_object ~= nil and m.components.avoid_object.range == PIT.MARKER_RANGE)
        if m.components.radar_trace or m.components.mesh_render or m.components.physics then bare = bare + 1 end
        local x, y = m:getPosition()
        local ang = math.deg(math.atan(x - cx, -(y - cy))) % 360
        if math.abs(((ang - PIT.OPEN_ANGLE) + 180) % 360 - 180) < PIT.OPEN_WIDTH / 2 then fenced_gap = fenced_gap + 1 end
    end
    T.eq("fence: invisible (no blip, model or body)", bare, 0)
    T.check("fence: across the opening too", fenced_gap > 0, fenced_gap)
    T.eq("rumors: four seeds point the way", T.rumors("PIT"), 4)
    local named = false
    for _, r in ipairs(RUMORS._injected) do
        if r.category == "PIT" and r.text:find("south of the Deep Shroud", 1, true) then named = true end
    end
    T.check("rumors: a rough location, no coordinates", named)
end)

T.step("the spectators", function()
    local stn = T.find(PIT.STATION)
    T.check("the Pit: not shown on Relay (shares no radar)", stn and stn.components.share_short_range_radar == nil)
    T.eq("yachts: eight", #st.spectators, #PIT.SPECTATORS)
    local ind, con = 0, 0
    local by_party, dists = {}, {}
    for i, s in ipairs(st.spectators) do
        local d = PIT.SPECTATORS[i]
        by_party[d.party] = by_party[d.party] or {}
        table.insert(by_party[d.party], s)
        dists[#dists + 1] = dist(s)
        T.check(d.cs .. ": not shown on Relay (shares no radar)", s.components.share_short_range_radar == nil)
        T.check(d.cs .. ": round the outside of the ring", dist(s) >= PIT.SPECTATOR_U - 0.01 and dist(s) <= PIT.SPECTATOR_FAR + 0.01, dist(s))
        local x, y = s:getPosition()
        local to_centre = math.deg(math.atan(cx - x, -(cy - y))) % 360
        local off = math.abs(((s:getHeading() - to_centre) + 180) % 360 - 180)
        T.check(d.cs .. ": roughly facing the ring", off <= PIT.FACING_JITTER + 1, string.format("%.0f degrees off", off))
        T.eq(d.cs .. ": a luxury yacht", s:getTypeName(), PIT.YACHT)
        T.check(d.cs .. ": here to watch and bet (scan)", s:getDescription("fullscan"):find("bet", 1, true) ~= nil,
            s:getDescription("fullscan"))
        T.check(d.cs .. ": can't be destroyed", not s:getCanBeDestroyed())
        T.check(d.cs .. ": not hostile", not s:isEnemy(A))
        if s:getFaction() == "Independent" then ind = ind + 1 elseif s:getFaction() == "Concord" then con = con + 1 end
        local x, y = s:getPosition()
        local ang = math.deg(math.atan(x - cx, -(y - cy))) % 360
        T.check(d.cs .. ": clear of the opening", math.abs(((ang - PIT.OPEN_ANGLE) + 180) % 360 - 180) > 30, ang)
    end
    T.check("yachts: Independent and Concord", ind > 0 and con > 0, ind .. " / " .. con)
    local sizes = {}
    for _, p in ipairs(PIT.PARTIES) do sizes[#sizes + 1] = #(by_party[p.id] or {}) end
    T.eq("parties: three, two, two and one on her own", table.concat(sizes, ","), "3,2,2,1")
    local function gap(a, b)
        local ax, ay = a:getPosition(); local bx, by = b:getPosition()
        return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2) / 1000
    end
    local all = st.spectators
    local closest = math.huge
    for i = 1, #all do for j = i + 1, #all do closest = math.min(closest, gap(all[i], all[j])) end end
    T.check("parties: no two yachts on top of each other", closest >= PIT.YACHT_GAP - 0.01, closest)
    for id, members in pairs(by_party) do
        for i = 2, #members do
            T.check("party " .. id .. ": parked together", gap(members[1], members[i]) <= 2 * PIT.PARTY_SPREAD + 0.01,
                gap(members[1], members[i]))
        end
    end
    T.check("parties: apart from each other", gap(by_party.high_rollers[1], by_party.officials[1]) > 4
        and gap(by_party.traders[1], by_party.veteran[1]) > 4)
    table.sort(dists)
    T.check("parties: not all at one distance", dists[#dists] - dists[1] > 0.2, dists[#dists] - dists[1])
    local gone = st.spectators[1]
    gone:destroy()
    T.eq("yachts: a missing one comes back", PIT.placeSpectators(st), #PIT.SPECTATORS)
    T.check("yachts: a new one", RT.valid(st.spectators[1]) and st.spectators[1] ~= gone)
end)

T.step("too small a ship", function()
    T.eq("gate: a stock freighter is tier 0", JOBS.maxTier(A), 0)
    local s = PIT.statusText()
    T.check("status: open", s:find("THE PIT: OPEN", 1, true) ~= nil, s)
    T.check("status: the threshold", s:find(JOBS.TIER_SPEND[PIT.MIN_TIER] .. " cr of upgrades", 1, true) ~= nil, s)
    T.check("status: the ship, its upgrades and what it still needs", s:find(A:getCallSign() .. ": " .. RT.upgradeSpend(A)
        .. " cr of upgrades", 1, true) ~= nil and s:find("Not yet", 1, true) ~= nil, s)
    nearStation()
end)
T.talk(PIT.STATION, {"Talk to the pit boss"})
T.step("the pit boss won't book it", function()
    T.check("gate: turned away", T.msg():find("thousand credits", 1, true) ~= nil, T.msg())
    local prof = SCIDB.get("pitboss_profile")
    T.check("met: the pit boss's profile in the Science database", prof ~= nil)
    T.eq("met: with his portrait", prof and prof:getImage(), "ragtag/img/people/pitboss.png")
    T.check("met: remembered (saved flag)", T.flag("pit_met_pitboss") == true)
    for _, id in ipairs({"hull_plating", "shield_mk2", "shield_mk3"}) do RT.grantUpgrade(id, "test", A) end
    T.eq("gate: now tier 2", JOBS.maxTier(A), 2)
    A:setHull(A:getHullMax())
end)

-- Booked in person (the user, 2026-12-28): docked at the station.
T.talk(PIT.STATION, {"Talk to the pit boss"})
T.step("not docked: dock first", function()
    T.eq("dock first: what he says", T.msg(), PIT.DOCK_FIRST)
    T.check("dock first: no offers", not T.hasReply("Easy:"), table.concat(T.replies(), " | "))
end)
T.closeComms()
-- Barred (a story's call: the Rigged arc's thrown fight): he won't book, docked or not, until it runs out.
T.step("barred", function()
    PIT.bar(A, 60, '"Not you. Not today."')
    T.eq("barred: why not", PIT.whyNot(st, A), '"Not you. Not today."')
    PIT.bar(A, -1, "gone")
    T.check("barred: it runs out", PIT.barredFor(A) == nil and PIT.whyNot(st, A) ~= "gone")
    PIT.bar(A, 60, "x")
    PIT.unbar(A)
    T.check("barred: lifted", PIT.barredFor(A) == nil)
end)
T.dock(PIT.STATION)
T.talk(PIT.STATION, {"Talk to the pit boss"})
T.step("three offers, with purses", function()
    T.check("offers: the rules are read out", T.msg():find("leave the ring and you lose", 1, true) ~= nil, T.msg())
    T.check("offers: easy, good match, hard", T.hasReply("Easy:") and T.hasReply("Good match:") and T.hasReply("Hard:"),
        table.concat(T.replies(), " | "))
    local o = PIT.offers(st, A)
    T.eq("offers: the same three when asked again", PIT.offers(st, A), o)
    T.check("offers: a purse for each", o[1].purse >= PIT.PURSE_MIN and o[3].purse <= PIT.PURSE_MAX)
    T.check("offers: worth the risk (the easy one pays 300+)", o[1].purse >= 300, o[1].purse)
    T.check("offers: the hard one pays more than the easy one", o[3].purse > o[1].purse,
        string.format("%d / %d / %d", o[1].purse, o[2].purse, o[3].purse))
    -- The same group at each slot: the premium (PIT.PREMIUM, 1.0 / 1.3 / 1.7 since 2026-12-10) on the base rate.
    local g = {"Atlantis X23", "Atlantis X23", "Atlantis X23"}
    local e, m, h = PIT.purse({group = g, slot = "easy"}), PIT.purse({group = g, slot = "match"}), PIT.purse({group = g, slot = "hard"})
    local function near(a, b) return math.abs(a - b) <= 25 end
    T.check("purse: the good match pays 1.3x the easy", near(m, e * PIT.PREMIUM.match), string.format("%d / %d / %d", e, m, h))
    T.check("purse: the hard card pays 1.7x the easy", near(h, e * PIT.PREMIUM.hard), string.format("%d / %d / %d", e, m, h))
    T.eq("purse: the rate", PIT.PURSE_RATE, 1.0)
end)
T.talk(PIT.STATION, {"Talk to the pit boss", "Good match:", "Sign us up."})
T.step("signed up: the opponents are in the ring", function()
    local b = st.bout
    T.check("book: a bout", b and b.ship == A and b.phase == "countdown")
    if not b then return end
    T.eq("book: the good match", b.slot, "match")
    for _, s in ipairs(b.enemies) do
        T.check("book: " .. s:getCallSign() .. " inside the ring", dist(s) < PIT.INSIDE_U, dist(s))
        T.check("book: " .. s:getCallSign() .. " across from the opening (east)", select(1, s:getPosition()) > cx)
        T.eq("book: " .. s:getCallSign() .. " flies for the Pit", s:getFaction(), PIT.FACTION)
        T.check("book: " .. s:getCallSign() .. " is hostile", s:isEnemy(A))
    end
    T.check("book: the countdown on Relay", (pitLine(A) or ""):find("get in", 1, true) ~= nil, tostring(pitLine(A)))
    T.check("book: one bout at a time", PIT.whyNot(st, A) ~= nil)
    opp = b.enemies
end)

-- ── Never got in: lost ───────────────────────────────────────────────────────
local c0
T.step("the clock runs out", function()
    c0 = T.credits(A)
    st.bout.deadline = T.now() - 1
end)
T.waitFor("forfeit: the bout ends", function() return st.bout == nil end, 3)
T.step("forfeit", function()
    T.eq("forfeit: no purse", T.credits(A), c0)
    T.eq("forfeit: the countdown goes", pitLine(A), nil)
    for _, s in ipairs(opp) do
        if RT.valid(s) then
            T.check("forfeit: the opponents stand down", not s:isEnemy(A))
            T.check("forfeit: stood down, not shown on Relay", s.components.share_short_range_radar == nil)
        end
    end
    T.check("forfeit: a cooldown", PIT.whyNot(st, A) and PIT.whyNot(st, A):find("Patch up", 1, true) ~= nil)
    local r = lastRow()
    T.check("forfeit: not in the fight log (they never fought)", not (r and r.source == "pit"))
end)
-- The sign-up channel is still open, so the hail waits for it: close it and the hail comes through.
T.step("the hail waits while the channel is open", function()
    T.check("hail: queued, not dropped", #PIT._hails == 1 and PIT._hails[1].ship == A, #PIT._hails)
end)
T.closeComms()
T.talk(PIT.STATION, {}, {answer = true, name = "the pit boss"})
T.step("the pit boss hails: a no-show is a forfeit", function()
    T.check("hail: a no-show is a forfeit", T.msg():find('never came through the gate', 1, true) ~= nil, T.msg())
end)
T.closeComms()

-- ── Every opponent down: won ─────────────────────────────────────────────────
local rep0 = {}
T.step("book again, and go in", function()
    T.check("win: booked", book("easy"))
    for _, f in ipairs({"Independent", "Concord", "Corsairs"}) do rep0[f] = T.rep(f, A) end
    c0 = T.credits(A)
    T.moveTo(cx, cy)
end)
T.waitFor("win: the fight starts once inside", function() return st.bout and st.bout.phase == "fighting" end, 3)
T.step("destroy them", function()
    T.eq("fight: the line on Relay", pitLine(A), "The Pit: FIGHT")
    T.check("fight: recorded", st.bout.rec ~= nil)
    for _, s in ipairs(st.bout.enemies) do
        local x, y = s:getPosition()
        applyDamageToEntity(s, 100000, {instigator = A, type = "kinetic", x = x + 100, y = y})
    end
end)
T.waitFor("win: the bout ends", function() return st.bout == nil end, 3)
T.step("won: the purse, and no standing lost", function()
    local purse = (lastRow() or {}).purse or 0
    T.check("won: paid the purse", purse > 0 and T.credits(A) - c0 == purse, string.format("%d (purse %d)", T.credits(A) - c0, purse))
    for f, v in pairs(rep0) do T.eq("won: " .. f .. " standing untouched", T.rep(f, A), v) end
    T.check("won: an achievement", ACH.has("pit_winner"))
    T.check("won: counted toward Champion of the Pit", STATS.get("pit_wins") >= 1, STATS.get("pit_wins"))
    STATS.inc("pit_wins", PIT.WINS_FOR_CHAMPION - STATS.get("pit_wins") - 1)   -- nine in all
    T.check("nine wins: not the champion yet", not ACH.has("pit_champion"))
    local r = lastRow()
    T.check("won: in the fight log", r and r.source == "pit" and r.outcome == "won" and r.slot == "easy", r and BOUT.rowText(r))
    STATS.inc("pit_wins", 1)   -- the tenth
end)
T.waitFor("achievement: Champion of the Pit (10 wins)", function() return ACH.has("pit_champion") end, 7)
T.step("wins from before the counter: taken from the fight log once", function()
    local c = STATS.ensure().counters
    local keep = c.pit_wins
    c.pit_wins, c.pit_wins_seeded = 0, nil
    PIT.seedWins()
    T.check("seed: this campaign's Pit wins from the log", STATS.get("pit_wins") >= 1, STATS.get("pit_wins"))
    local once = STATS.get("pit_wins")
    PIT.seedWins()
    T.eq("seed: only once", STATS.get("pit_wins"), once)
    c.pit_wins = keep
end)
T.talk(PIT.STATION, {}, {answer = true, name = "the pit boss"})
local won_row
T.step("the pit boss hails: a fight well won, and the purse", function()
    T.check("hail: a fight well won, and the purse", T.msg():find('credits on your account', 1, true) ~= nil, T.msg())
    -- The same hail asks how the fight was, with the five ratings as replies.
    T.check("rate: the hail asks how the fight was", T.msg():find(PIT.ASK, 1, true) ~= nil, T.msg())
    for _, r in ipairs(BOUT.RATINGS) do T.check("rate: offered '" .. r[2] .. "'", T.hasReply(r[2]), table.concat(T.replies(), " | ")) end
    won_row = lastRow()
    T.check("rate: not rated yet", won_row and won_row.rating == nil and PIT.pendingAsk(A) ~= nil)
end)
T.reply({"3 Good fight"})
T.step("rated in the hail", function()
    T.eq("rate: the rating is in the fight log", won_row.rating, 3)
    T.eq("rate: rated by the crew", won_row.rated_by, "crew")
    T.check("rate: the pit boss thanks them", T.msg():find(PIT.THANKS[3], 1, true) ~= nil, T.msg())
    T.check("rate: the question is answered", PIT.pendingAsk(A) == nil)
    T.check("rate: the skill learned from it", won_row.skill_after ~= nil, won_row.skill_after)
end)
T.closeComms()

-- ── An opponent can't leave the ring (the wall, PIT.holdInside) ──────────────
local function distFromCentre(e) local x, y = e:getPosition(); return math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / 1000 end
T.step("book, and go in", function()
    T.check("run: booked", book("hard"))
    c0 = T.credits(A)
    T.moveTo(cx, cy)
end)
T.waitFor("run: fighting", function() return st.bout and st.bout.phase == "fighting" end, 3)
T.step("one of them tries to run", function()
    opp = st.bout.enemies
    opp[1]:setPosition(cx + 11000, cy)   -- far out past the rocks
end)
T.wait(0.5)
T.step("the wall holds it in", function()
    T.check("wall: back inside the ring", distFromCentre(opp[1]) <= PIT.WALL_U + 0.05, string.format("%.2f U", distFromCentre(opp[1])))
    T.check("wall: the bout goes on", st.bout ~= nil and st.bout.phase == "fighting")
    for _, s in ipairs(opp) do if RT.valid(s) then s:destroy() end end
end)
T.waitFor("run: the bout ends", function() return st.bout == nil end, 3)
T.step("won", function()
    T.check("run: paid", T.credits(A) > c0)
    T.eq("run: won", lastRow().outcome, "won")
end)
T.talk(PIT.STATION, {}, {answer = true, name = "the pit boss"})
T.reply({"4 Hard"})
T.step("the bout rated", function() T.eq("rate: rated 4", lastRow().rating, 4) end)
T.closeComms()

-- ── The crew leaves the ring: lost ───────────────────────────────────────────
T.step("book, go in, then out", function()
    T.check("leave: booked", book("easy"))
    c0 = T.credits(A)
    T.moveTo(cx, cy)
end)
T.waitFor("leave: fighting", function() return st.bout and st.bout.phase == "fighting" end, 3)
T.step("out through the rocks", function() T.moveTo(cx - 10000, cy - 3000) end)
T.waitFor("leave: the bout ends", function() return st.bout == nil end, 3)
T.step("lost by leaving", function()
    T.eq("leave: no purse", T.credits(A), c0)
    T.eq("leave: lost", lastRow().outcome, "lost")
end)
T.talk(PIT.STATION, {}, {answer = true, name = "the pit boss"})
T.step("the pit boss hails: leaving the ring is a forfeit", function()
    T.check("hail: leaving the ring is a forfeit", T.msg():find('You left the ring', 1, true) ~= nil, T.msg())
end)
-- Closed without an answer: the question waits, and opens the crew's next call to the pit boss.
T.closeComms()
T.step("unanswered: the question waits", function()
    T.check("rate: still waiting", PIT.pendingAsk(A) ~= nil and lastRow().rating == nil)
end)
T.talk(PIT.STATION, {})
T.step("the next call opens with the question", function()
    T.check("rate: asked again", T.msg():find(PIT.ASK, 1, true) ~= nil, T.msg())
    T.check("rate: the result is not told twice", T.msg():find('You left the ring', 1, true) == nil, T.msg())
    T.check("rate: the ratings on offer", T.hasReply("2 Easy"), table.concat(T.replies(), " | "))
end)
T.reply({"2 Easy"})
T.step("rated on the next call", function()
    T.eq("rate: rated 2", lastRow().rating, 2)
    T.check("rate: nothing waiting", PIT.pendingAsk(A) == nil)
end)
T.talk(PIT.STATION, {})
T.step("rated: the pit boss's usual talk is back", function()
    T.check("rate: the usual menu", T.hasReply("Talk to the pit boss"), table.concat(T.replies(), " | "))
end)
T.closeComms()

-- ── Yield ────────────────────────────────────────────────────────────────────
T.step("book, and think better of it", function()
    T.check("yield: booked", book("easy"))
    nearStation()
end)
T.talk(PIT.STATION, {"We yield."})
T.step("yielded", function()
    T.check("yield: the bout is over", st.bout == nil)
    T.check("yield: the pit boss says so", T.msg():find("No purse", 1, true) ~= nil, T.msg())
    T.check("yield: before the fight, nothing to rate", T.msg():find(PIT.ASK, 1, true) == nil and PIT.pendingAsk(A) == nil, T.msg())
end)
T.closeComms()

-- Yielding mid-fight: the pit boss asks on the same channel.
T.step("book, go in, and yield mid-fight", function()
    T.check("yield (fighting): booked", book("easy"))
    T.moveTo(cx, cy)
end)
T.waitFor("yield (fighting): fighting", function() return st.bout and st.bout.phase == "fighting" end, 3)
T.talk(PIT.STATION, {"We yield."})
T.step("yielded mid-fight: asked how it was", function()
    T.check("yield (fighting): the bout is over", st.bout == nil)
    T.check("yield (fighting): no purse, and the question", T.msg():find("No purse", 1, true) ~= nil
        and T.msg():find(PIT.ASK, 1, true) ~= nil, T.msg())
end)
T.reply({"5 Far too hard"})
T.step("yielded mid-fight: rated", function()
    T.eq("yield (fighting): rated 5", lastRow().rating, 5)
    T.eq("yield (fighting): lost", lastRow().outcome, "lost")
end)
T.closeComms()

-- ── The ship destroyed mid-bout ──────────────────────────────────────────────
-- Playtest 2026-12-28: the Magpie died in the ring and the bout was never logged: with no player ship alive the world
-- plugins don't tick, and the Pit's "the ship was lost" check was in its tick. WORLD.update now calls each plugin's
-- shipsLost then; the test calls that directly (its own ship must live, so it can't really die).
local rows_before
T.step("book, go in (to die)", function()
    T.check("death: booked", book("easy"))
    T.moveTo(cx, cy)
end)
T.waitFor("death: fighting", function() return st.bout and st.bout.phase == "fighting" end, 3)
T.step("every player ship gone: the bout is logged, lost", function()
    rows_before = #BOUT.rows()
    WORLD.shipsLost(getScenarioTime())
    T.check("death: the bout is over", st.bout == nil)
    T.eq("death: one row logged", #BOUT.rows(), rows_before + 1)
    T.eq("death: lost", lastRow().outcome, "lost")
    T.eq("death: a Pit row", lastRow().source, "pit")
    WORLD.shipsLost(getScenarioTime())
    T.eq("death: called again (every frame), nothing more", #BOUT.rows(), rows_before + 1)
    PIT._asks[A] = nil   -- (the ship lived, so the pit boss would ask how it was: not part of this)
    PIT._hails = {}
end)
T.closeComms()

-- ── Between bouts: the pit boss's station is a port ─────────────────────────
local hull0, energy0
T.step("battered, low on missiles", function()
    A:setHull(A:getHullMax() - 60)
    A:setEnergy(A:getMaxEnergy() * 0.3)
    A:setWeaponStorage("Homing", 0)
    hull0, energy0 = A:getHull(), A:getEnergy()
end)
T.dock(PIT.STATION)
T.talk(PIT.STATION, {})
T.step("docked at the Pit: missiles for sale", function()
    T.check("port: restock on offer", T.hasReply("Restock missiles"), table.concat(T.replies(), " | "))
end)
T.talk(PIT.STATION, {"Restock missiles", "Fill Homing"})
T.wait(3)
T.step("docked at the Pit: repaired, recharged, restocked", function()
    T.eq("port: homing racks full", A:getWeaponStorage("Homing"), A:getWeaponStorageMax("Homing"))
    T.check("port: hull being repaired", A:getHull() > hull0, string.format("%.1f -> %.1f", hull0, A:getHull()))
    T.check("port: energy recharging", A:getEnergy() > energy0, string.format("%.0f -> %.0f", energy0, A:getEnergy()))
end)
T.closeComms()

-- ── Skill: each ship's rating for the Pit ────────────────────────────────────
T.step("skill: how hard a fight was", function()
    T.eq("strain: a walkover", PIT.strain({outcome = "won", hull_lost_pct = 0, min_shield_pct = 100, energy_min_pct = 100}), 0)
    T.eq("strain: lost", PIT.strain({outcome = "lost"}), 1)
    T.eq("strain: a fifth of the hull counts in full", PIT.strain({outcome = "won", hull_lost_pct = 20, min_shield_pct = 100,
        energy_min_pct = 100}), 0.7)
    T.eq("strain: the crew's 1-5 rating comes first", PIT.strain({v = 2, rating = 1, outcome = "won", hull_lost_pct = 50}), 0)
    T.eq("strain: an old 1-3 rating", PIT.strain({v = 1, rating = 2}), 0.5)
    -- Aimed at hard fights (2026-12-20): a good match should feel hard (rated 4).
    local r = PIT.nextSkill(1, {slot = "easy", v = 2, rating = 1})
    T.check("skill: an easy fight rated 1 goes up as far as a bout allows", math.abs(r - PIT.STEP_MAX) < 1e-9, r)
    local r2 = PIT.nextSkill(r, {slot = "hard", v = 2, rating = 2})
    T.check("skill: a hard fight rated 2 goes up as far as a bout allows", math.abs(r2 - r * PIT.STEP_MAX) < 1e-9, r2)
    T.check("skill: a good match rated hard holds",
        math.abs(PIT.nextSkill(1.5, {slot = "match", v = 2, rating = 4}) / 1.5 - 1) < 0.01)
    T.check("skill: a good match rated a good fight goes up (harder next)",
        PIT.nextSkill(1.5, {slot = "match", v = 2, rating = 3}) > 1.5 * 1.1)
    T.check("skill: a good match rated far too hard comes down",
        PIT.nextSkill(1.5, {slot = "match", v = 2, rating = 5}) < 1.5)
    T.check("skill: a loss brings it down", PIT.nextSkill(1, {slot = "hard", outcome = "lost"}) < 1)
    T.eq("skill: never below the floor", PIT.nextSkill(PIT.SKILL_MIN, {slot = "easy", outcome = "lost"}), PIT.SKILL_MIN)
end)
T.step("skill: learned from the bouts above", function()
    local rec = RT.shipRecord(A)
    T.check("skill: kept in the ship's record", rec.pit_skill ~= nil, tostring(rec.pit_skill))
    local last = lastRow()
    T.check("skill: the row has it before and after", last.skill_before ~= nil and last.skill_after ~= nil)
    local before = last.skill_before
    BOUT.rate(last, 5, "gm")
    T.check("skill: rated far too hard afterwards, the step is re-done downwards", rec.pit_skill < before,
        string.format("%.2f -> %.2f", before, rec.pit_skill))
    local kept = rec.pit_skill
    rec.pit_skill = nil
    T.check("skill: replayed from the fight log when the record has none", PIT.skill(A) > 0)
    rec.pit_skill = kept
end)
T.step("skill: a better crew is offered tougher cards", function()
    local rec = RT.shipRecord(A)
    st.offers[A] = nil; rec.pit_skill = 1
    local low = PIT.offers(st, A)
    st.offers[A] = nil; rec.pit_skill = 3
    local high = PIT.offers(st, A)
    T.check("skill: the hard card pays more (tougher opponents)", high[3].purse > low[3].purse,
        low[3].purse .. " -> " .. high[3].purse)
    st.offers[A] = nil; rec.pit_skill = 1
end)

T.step("the ring wears down and fills up again", function()
    for i = 1, 10 do if RT.valid(st.rocks[i]) then st.rocks[i]:destroy() end end
    T.eq("refill: back to full", PIT.fillRing(st), PIT.ASTEROIDS)
end)

T.step("the GM's menu", function()
    local labels = {}
    WORLD._registry.pit.gmMenu(function(label) labels[#labels + 1] = label end, function() end)
    local all = table.concat(labels, " | ")
    T.check("gm: bout status", all:find("No bout running", 1, true) ~= nil, all)
    T.check("gm: refill", all:find("Refill the ring", 1, true) ~= nil, all)
    T.check("gm: crew numbers", all:find(A:getCallSign() .. ": crew", 1, true) ~= nil, all)
    T.check("gm: the ship's skill, and a 1-5 rating for its last fight", all:find(A:getCallSign() .. ": skill", 1, true) ~= nil, all)
    T.check("gm: open / closed switch", all:find("The Pit: OPEN", 1, true) ~= nil, all)
    T.check("gm: status", all:find("Pit status", 1, true) ~= nil, all)
    local s = PIT.statusText()
    T.check("status: a tier-2 ship can sign up", s:find("Can sign up", 1, true) ~= nil, s)
end)

-- ── The GM closes the Pit: gone altogether; opened again: all back ──────────
local pos, closed_opp
T.step("close the Pit mid-bout", function()
    local stn = T.find(PIT.STATION)
    pos = {stn:getPosition()}
    T.check("close: booked", book("easy"))
    closed_opp = st.bout.enemies
    local rocks, yachts = st.rocks, st.spectators
    PIT.setOpen(false)
    T.check("closed: off", not PIT.isOpen())
    T.check("closed: the station is gone", not RT.valid(RT.find(PIT.STATION)))
    local left = 0
    for _, a in ipairs(rocks) do if RT.valid(a) then left = left + 1 end end
    T.eq("closed: the ring is gone", left, 0)
    left = 0
    for _, y in pairs(yachts) do if RT.valid(y) then left = left + 1 end end
    T.eq("closed: the yachts are gone", left, 0)
    left = 0
    for _, s in ipairs(closed_opp) do if RT.valid(s) then left = left + 1 end end
    T.eq("closed: the opponents are gone", left, 0)
    T.eq("closed: no rumors point at it", T.rumors("PIT"), 0)
    T.check("closed: status says so", PIT.statusText():find("CLOSED", 1, true) ~= nil, PIT.statusText())
    local labels = {}
    WORLD._registry.pit.gmMenu(function(label) labels[#labels + 1] = label end, function() end)
    T.eq("closed: the menu is the switch and the status", table.concat(labels, " | "), "The Pit: CLOSED | Pit status")
end)
T.wait(1)
T.step("closed: nothing comes back by itself", function()
    T.check("closed: still no station", not RT.valid(RT.find(PIT.STATION)))
    PIT.setOpen(true)
end)
T.wait(1)
T.step("open again: all back", function()
    st = T.world("pit")
    local stn = T.find(PIT.STATION)
    T.check("open: the station is back", RT.valid(stn))
    if RT.valid(stn) then
        local x, y = stn:getPosition()
        T.check("open: where it was", math.abs(x - pos[1]) < 1 and math.abs(y - pos[2]) < 1)
        T.check("open: not shown on Relay", stn.components.share_short_range_radar == nil)
        T.check("open: can't be destroyed", not stn:getCanBeDestroyed())
    end
    T.eq("open: the ring", #st.rocks, PIT.ASTEROIDS)
    T.eq("open: the yachts", #st.spectators, #PIT.SPECTATORS)
    T.eq("open: the rumors", T.rumors("PIT"), 4)
    local hooks = 0
    for _, h in ipairs(RT.stations[PIT.STATION].hooks) do if h == PIT.hook then hooks = hooks + 1 end end
    T.eq("open: the pit boss answers once (one hook)", hooks, 1)
    nearStation()
end)
T.dock(PIT.STATION)
T.talk(PIT.STATION, {"Talk to the pit boss"})
T.step("open again: the pit boss books fights", function()
    T.check("open: three offers", T.hasReply("Easy:") and T.hasReply("Hard:"), table.concat(T.replies(), " | "))
    BOUT.clearLog()
end)
T.closeComms()
