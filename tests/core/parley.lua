-- PARLEY (ee/ragtag/world/shared/parley.lua): pirate gangs that talk. Through real comms: a toll gang flying over
-- under the white flag, stopping, hailing and demanding; paid (credits, Corsair standing, a deal, home they go),
-- double-crossed after the grace, haggled (halved), threatened (they back off), bluffed (it fails: they fight),
-- ignored (they fight), friends of Blackwater let through, Shroud Raiders (no standing, no friendship), and no
-- demands from Corsairs once the crew is hunted. In a fight: a losing gang calling a halt (white flag, beams
-- quiet), a surrender, prisoners (the bounty, Concord up, Corsairs down); a winning gang offering to leave for a
-- price; a halt nobody answers; a surrender demanded mid-fight and the crew let go; destroying a surrendered ship.
-- A real patrol demanding a toll: tests/world/proximity.lua.
--
-- The gangs are made by the test (as PROX makes them) and ticked by it. Chance is fixed (PARLEY.roll). Not covered:
-- the crew's weapons (fire is reported with PARLEY.onCrewFire and kills with PARLEY._onKill: a script cannot deal
-- damage with an instigator), and how the ships fly.

T.suite("core")

local U = 1000
local A
local home = {}
local g, ship, c0, r0, rc0
local _roll = PARLEY.roll
local function always(v) PARLEY.roll = function() return v end end

-- A gang of n Adder MK5s 10U east of the crew (beyond PARLEY.STOP_U), as PROX makes one.
local function gang(n, faction, toll)
    local x, y = A:getPosition()
    local ships = {}
    for i = 1, n do
        local s = CpuShip():setTemplate("Adder MK5"):setFaction(faction):setPosition(x + 10 * U, y + (i - 1) * 600)
        s:orderIdle()
        ships[i] = s
    end
    local grp = {ships = ships, target = A, faction = faction, spawn_x = x + 30 * U, spawn_y = y, region_name = "test"}
    PARLEY.attach(grp, toll)
    return grp
end
local function tick(grp) grp.parley.next_tick = 0; PARLEY.tick(grp, T.now()) end
local function closeIn(grp, d)
    local x, y = A:getPosition()
    for i, s in ipairs(grp.ships) do if RT.valid(s) then s:setPosition(x + d, y + (i - 1) * 500) end end
end
local function wipe(grp)
    for _, s in ipairs(grp.ships) do if RT.valid(s) then s:destroy() end end
end
local function money(n) RT.addCredits(n - RT.credits(A), "test", A) end
local function setRep(f, v) RT.addReputation(f, v - T.rep(f, A), "test", A) end

T.step("setup", function()
    A = T.P()
    home.x, home.y = A:getPosition()
    A:setPosition(340000, 340000)
    money(2000)
    setRep("Corsairs", 0)
    T.check("the Parley faction", getFactionInfo("Parley") ~= nil)
end)

-- ── A toll, paid ─────────────────────────────────────────────────────────────
T.step("a toll gang flies over under the white flag", function()
    always(true)
    T.check("toll: wanted (chance fixed)", PARLEY.wantsToll("Corsairs", A))
    g = gang(2, "Corsairs", true)
    ship = g.ships[1]
    T.eq("approach", g.parley.state, "approach")
    T.eq("approach: the white flag", ship:getFaction(), "Parley")
    T.check("approach: not at war with the crew", not ship:isEnemy(A) and not A:isEnemy(ship))
    T.check("approach: PROX leaves its orders alone", PARLEY.holds(g))
    tick(g)
    T.eq("approach: still flying (10U out)", g.parley.state, "approach")
    closeIn(g, 6500)
    tick(g)
    T.eq("demand: stopped and demanding at 6.5U (beyond beam range)", g.parley.state, "demand")
    T.eq("demand: from 7U out", PARLEY.STOP_U, 7)
    T.eq("demand: the toll", g.parley.toll, PARLEY.tollFor(g, A))
    T.check("demand: a toll worth paying", g.parley.toll >= 30, g.parley.toll)
end)
T.waitFor("demand: the crew is hailed", function() tick(g); return A:isCommsBeingHailed() end, 8)
T.talk(nil, {"Pay the toll"}, {answer = true, name = "the gang"})
T.wait(0.5)
T.step("paid", function()
    T.eq("paid: the toll", RT.credits(A), 2000 - g.parley.toll)
    T.eq("paid: Corsairs remember", T.rep("Corsairs", A), PARLEY.REP.paid)
    T.eq("paid: a deal", g.parley.state, "deal")
    T.check("paid: on their way home (PROX despawns them)", g.despawn_at ~= nil)
    T.eq("paid: still under the white flag", ship:getFaction(), "Parley")
    PARLEY.onCrewFire(g, A)
    T.eq("grace: shots already in flight are forgiven", g.parley.state, "deal")
    g.parley.since = T.now() - 10
    PARLEY.onCrewFire(g, A)
    T.eq("double-cross: they fight", g.parley.state, "fight")
    T.eq("double-cross: their own colours", ship:getFaction(), "Corsairs")
    T.check("double-cross: hostile again", ship:isEnemy(A))
    T.eq("double-cross: standing lost", T.rep("Corsairs", A), PARLEY.REP.paid + PARLEY.REP.broke_deal)
    T.eq("double-cross: no longer leaving", g.despawn_at, nil)
    wipe(g)
end)

-- ── Haggle, then threaten ────────────────────────────────────────────────────
T.step("another toll", function()
    setRep("Corsairs", 0)
    g = gang(1, "Corsairs", true)
    closeIn(g, 2000)
    tick(g)
    home.toll, home.c = g.parley.toll, RT.credits(A)
    always(true)
end)
T.talk(function() return g.ships[1] end, {"Haggle"}, {name = "the gang"})
T.wait(0.3)
T.step("haggled", function()
    T.eq("haggle: halved", g.parley.toll, math.max(5, math.floor(home.toll / 2 / 5 + 0.5) * 5))
end)
T.reply({"Back"})
T.wait(0.3)
T.step("haggle: only once", function()
    T.check("haggle: gone from the menu", not T.hasReply("Haggle"))
    T.check("threaten: on offer", T.hasReply("Threaten them"))
    T.check("friends: not at standing 0", not T.hasReply("friends of Blackwater"))
end)
T.reply({"Threaten them"})
T.wait(0.3)
T.step("threatened", function()
    T.eq("threat: they back off", g.parley.state, "deal")
    T.eq("threat: nothing paid", RT.credits(A), home.c)
    T.check("threat: odds from MATCH", PARLEY.threatOdds(g, A) > 0 and PARLEY.threatOdds(g, A) <= 0.85)
    wipe(g)
end)

-- ── A bluff that fails; a demand ignored ─────────────────────────────────────
T.step("a bluff", function()
    g = gang(1, "Corsairs", true)
    closeIn(g, 2000)
    tick(g)
    always(false)
end)
T.talk(function() return g.ships[1] end, {"Bluff"}, {name = "the gang"})
T.wait(0.3)
T.step("bluff called", function()
    T.eq("bluff: they fight", g.parley.state, "fight")
    T.check("bluff: hostile", g.ships[1]:isEnemy(A))
    T.check("bluff: odds better near the Concord", PARLEY.bluffOdds(A) == 0.2 or PARLEY.bluffOdds(A) == 0.7)
    wipe(g)
    g = gang(1, "Corsairs", true)
    closeIn(g, 2000)
    tick(g)
    g.parley.answer_by = T.now() - 1
    tick(g)
    T.eq("ignored: they fight", g.parley.state, "fight")
    wipe(g)
end)

-- ── Friends of Blackwater; Shroud Raiders; a hunted crew ─────────────────────
T.step("friends of Blackwater", function()
    setRep("Corsairs", 250)
    g = gang(1, "Corsairs", true)
    closeIn(g, 2000)
    tick(g)
end)
T.talk(function() return g.ships[1] end, {"friends of Blackwater"}, {name = "the gang"})
T.wait(0.3)
T.step("let through", function()
    T.eq("friends: a free pass", g.parley.state, "deal")
    wipe(g)
    money(2000)
    setRep("Corsairs", 250)
    g = gang(1, "Shroud Raiders", true)
    closeIn(g, 2000)
    tick(g)
end)
T.talk(function() return g.ships[1] end, {}, {name = "the raiders"})
T.step("Shroud Raiders", function()
    T.check("raiders: Blackwater means nothing to them", not T.hasReply("friends of Blackwater"))
    T.check("raiders: a toll all the same", T.hasReply("Pay the toll"))
end)
T.reply({"Pay the toll"})
T.wait(0.3)
T.step("raiders paid", function()
    T.eq("raiders: no standing moves", T.rep("Corsairs", A), 250)
    T.eq("raiders: a deal", g.parley.state, "deal")
    wipe(g)
    setRep("Corsairs", -500)
    always(true)
    T.check("hunted: Corsairs demand nothing, they attack", not PARLEY.wantsToll("Corsairs", A))
    T.check("hunted: the Shroud Raiders still do", PARLEY.wantsToll("Shroud Raiders", A))
    PARLEY.enabled = false
    T.check("switched off by the GM: no tolls", not PARLEY.wantsToll("Shroud Raiders", A))
    PARLEY.enabled = true
    setRep("Corsairs", 0)
end)

-- ── A losing gang halts; surrender; prisoners ────────────────────────────────
T.step("a fight the gang is losing", function()
    money(2000)
    c0, rc0, r0 = RT.credits(A), T.rep("Concord", A), T.rep("Corsairs", A)
    g = gang(2, "Corsairs", false)
    T.eq("fight: from the start", g.parley.state, "fight")
    T.eq("fight: own colours", g.ships[1]:getFaction(), "Corsairs")
    T.check("fight: PROX runs it", not PARLEY.holds(g))
    closeIn(g, 2000)
    for _, s in ipairs(g.ships) do
        s:setHull(s:getHullMax() * 0.3)
        pcall(function() s:setShields(0, 0) end)
    end
    always(true)
    g.parley.next_halt_check = 0
    tick(g)
    T.eq("halt: they call it", g.parley.state, "halt")
    T.eq("halt: losing", g.parley.kind, "losing")
    T.eq("halt: the white flag", g.ships[1]:getFaction(), "Parley")
    T.eq("halt: their offer", g.parley.offer, PARLEY.payoffFor(g, A))
end)
T.waitFor("halt: the crew is hailed", function() tick(g); return A:isCommsBeingHailed() end, 8)
T.talk(nil, {"Demand their surrender"}, {answer = true, name = "the gang"})
T.wait(0.3)
T.step("surrendered", function()
    T.eq("surrender: yielded", g.parley.state, "surrender")
    T.check("surrender: held (PROX leaves them be)", PARLEY.holds(g))
    closeIn(g, 1500)
end)
T.talk(function() return g.ships[1] end, {"Take them prisoner"}, {name = "the gang"})
T.wait(0.3)
T.step("prisoners", function()
    T.eq("prisoners: the bounty", RT.credits(A), c0 + PARLEY.bountyFor(A) * 2)
    T.eq("prisoners: Concord approves", T.rep("Concord", A), rc0 + PARLEY.REP.prisoners_concord)
    T.eq("prisoners: Corsairs don't", T.rep("Corsairs", A), r0 + PARLEY.REP.prisoners_corsairs)
    T.check("prisoners: the hulls are gone", not RT.valid(g.ships[1]) and not RT.valid(g.ships[2]))
end)

-- ── A winning gang offers to leave; a halt nobody answers ────────────────────
T.step("a fight the gang is winning", function()
    money(2000)
    A:setHull(A:getHullMax() * 0.4)
    g = gang(1, "Corsairs", false)
    closeIn(g, 2000)
    always(true)
    g.parley.next_halt_check = 0
    tick(g)
    T.eq("winning: a halt", g.parley.state, "halt")
    T.eq("winning: they want paying", g.parley.kind, "winning")
end)
T.waitFor("winning: hailed", function() tick(g); return A:isCommsBeingHailed() end, 8)
T.talk(nil, {"Pay them"}, {answer = true, name = "the gang"})
T.wait(0.3)
T.step("paid off", function()
    T.eq("winning: paid", RT.credits(A), 2000 - g.parley.offer)
    T.eq("winning: they leave", g.parley.state, "deal")
    wipe(g)
    g = gang(1, "Corsairs", false)
    closeIn(g, 2000)
    g.parley.next_halt_check = 0
    tick(g)
    T.eq("unanswered: a halt", g.parley.state, "halt")
    if A:isCommsBeingHailed() then A:commandAnswerCommHail(false) end
    g.parley.answer_by = T.now() - 1
    tick(g)
    T.eq("unanswered: they fight on", g.parley.state, "fight")
    T.eq("unanswered: own colours", g.ships[1]:getFaction(), "Corsairs")
    T.check("unanswered: each kind once a fight", g.parley.tried_winning)
    A:setHull(A:getHullMax())
    wipe(g)
end)

-- ── Mid-fight: demand a surrender, let them go; firing on a surrendered ship ──
T.step("demanded mid-fight", function()
    setRep("Corsairs", 0)
    g = gang(1, "Corsairs", false)
    closeIn(g, 2000)
    always(true)
end)
T.talk(function() return g.ships[1] end, {"Demand their surrender"}, {name = "the gang"})
T.wait(0.3)
T.step("yielded", function() T.eq("mid-fight: they yield", g.parley.state, "surrender") end)
T.talk(function() return g.ships[1] end, {"Let them go"}, {name = "the gang"})
T.wait(0.3)
T.step("let go", function()
    T.eq("mercy: remembered", T.rep("Corsairs", A), PARLEY.REP.mercy)
    T.eq("mercy: they leave", g.parley.state, "deal")
    wipe(g)
    g = gang(1, "Corsairs", false)
    PARLEY.halt(g, "losing")
    g.parley.state = "surrender"
    local rc, rco = T.rep("Corsairs", A), T.rep("Concord", A)
    PARLEY._onKill(g, g.ships[1], A)
    T.eq("murder: Corsairs", T.rep("Corsairs", A), rc + PARLEY.REP.killed_surrendered)
    T.eq("murder: Concord", T.rep("Concord", A), rco + PARLEY.REP.killed_surrendered_concord)
    wipe(g)
    if A:isCommsBeingHailed() then A:commandAnswerCommHail(false) end
end)

-- ── The patrols ──────────────────────────────────────────────────────────────
T.step("a Corsair patrol set to demand a toll", function()
    PARLEY.roll = _roll
    T.check("patrols: Corsair and Shroud Raider gangs may demand", PARLEY.TOLL_CHANCE.Corsairs > 0
        and PARLEY.TOLL_CHANCE["Shroud Raiders"] > 0)
    T.check("patrols: not the Concord, drones or Hollow", not PARLEY.TOLL_CHANCE.Concord
        and not PARLEY.TOLL_CHANCE.Relic and not PARLEY.TOLL_CHANCE.Hollow)
end)

T.step("tidy up", function()
    PARLEY.roll = _roll
    PARLEY.enabled = true
    setRep("Corsairs", 0)
    A:setHull(A:getHullMax())
    A:setPosition(home.x, home.y)
end)
