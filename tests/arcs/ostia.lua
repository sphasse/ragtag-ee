-- The Road to Ostia: the gate (The Broadcast done), the forward base and Kael's ship (Republic, her two
-- guards), Kael's briefing (the road by the broadcast's strength, the Corsair line both ways), the siege:
-- each port's jammer (halfway back), its hackable emplacements and its guard ships with their dossiers;
-- Kael's word at the first port; a gun hacked quiet; turning a hurt ship with the right line (and not with
-- the wrong one, nor a loyal one, nor Vane); taking a port (its hail, Republic, free missiles, Kael moves
-- up; no gift upgrades since 2026-12-23: the heavy bow tube is sold, the fuel and coolant gone); no supply drop
-- (the launch fetches supplies now); the strong road
-- skipping Lumen and the weak road taking it; the Magpie lost (the port resets); a new session mid-siege;
-- the victory (5,000 cr, Concord standing 1000, Lumen over, the news, the achievement); every GM state and
-- Disable.
-- Not covered: real fights (the GM's "Clear port" and the test kill the defenders), Relay's real hacking
-- screen (the test sets the hacked level), a real full scan, the warp jam itself (its range is checked).

T.arc("ostia")

local M_o = MISSIONS._registry.ostia
local c0, rep0

local function has(text, want) return (text or ""):find(want, 1, true) ~= nil end
local function port(key) return T.find(M_o.PORTS[key].cs) end
local function liveGuards() return ARC.alive(T.st().guards or {}) end
local function liveGuns() return ARC.alive(T.st().guns or {}) end
local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function nearPort(key, d)
    local x, y = port(key):getPosition()
    T.moveTo(x + (d or 9) * 1000, y)
end
local function repair()
    for _, sys in ipairs({"impulse", "maneuver", "warp", "jumpdrive", "frontshield", "rearshield", "beamweapons",
                          "missilesystem", "reactor"}) do
        pcall(function() T.P():setSystemHealth(sys, 1.0) end)
    end
    local dp = T.P().components.docking_port
    if dp then dp.state = "not_docking" end
end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate: the broadcast not aired", function()
    RT.clearFlag("broadcast_arc_done")
    T.check("gate: closed before the broadcast", not M_o.triggers.requires())
    RT.flag("broadcast_strength", 3)
    RT.flag("kael_alive", true)
    RT.flag("corsair_arc_done", "defended")
    RT.flag("broadcast_arc_done", "aired")
    T.check("gate: open once aired", M_o.triggers.requires())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)
T.step("hook: the forward base", function()
    T.eq("hook: phase", T.phase(), "hook")
    local s = T.st().station
    T.check("hook: Rezkov's station", s ~= nil and s:isValid())
    local sx, sy = s:getPosition()
    T.check("hook: at the forward base", ARC.dist(sx, sy, M_o.BASE_AT.x * 1000, M_o.BASE_AT.y * 1000) < 5000)
    local k = T.st().kael_ship
    T.eq("hook: Kael's ship", k and k:getCallSign(), "CWS Meridian")
    T.eq("hook: Republic", k and k:getFaction(), "Concord Republic")
    T.eq("hook: her two guards", T.alive(T.st().kael_guards), 2)
    T.eq("hook: objective", RT.objectives.ostia, "Report to Rezkov")
end)

-- ── Kael's briefing ──────────────────────────────────────────────────────────
-- Every page fits the comms window without scrolling (M_o.PAGE_MAX characters).
local function pagesFit(label)
    for i, p in ipairs(M_o.briefingPages()) do
        T.check(label .. ": page " .. i .. " fits (" .. #p[1] .. " <= " .. M_o.PAGE_MAX .. ")", #p[1] <= M_o.PAGE_MAX, p[1])
    end
end
T.step("the briefing's variants", function()
    local b = M_o.briefing()
    T.check("brief: civil war", has(b, "The broadcast hit home, and the Concord is in civil war: the Imperial forces against Kael's Republic."), b)
    T.check("brief: Kael to Ostia in one piece", has(b, "Kael is ready to take charge, but she needs to make it to Ostia, the capital port, in one piece."), b)
    T.check("brief: strong road", has(b, "We start by taking Arbiter, then Galen, then Ostia.")
        and has(b, "Lumen already came over to our side."), b)
    T.check("brief: Vane digging in", has(b, "Vane is digging in and intends to stay in power at Ostia."), b)
    T.check("brief: let us know", has(b, "Once a port is clear, let us know, and Kael's meager forces can move up."), b)
    T.check("brief: the Corsairs at Sentinel", has(b, "The Corsairs are tying up Sentinel Fleet Yard, so Vane won't be able to make reinforcements."), b)
    T.check("brief: the Corsairs, defended", has(b, "Once they heard the Magpie was involved, they were in."), b)
    local last = M_o.briefingPages()[#M_o.briefingPages()]
    T.check("brief: persuasion on a page of its own", has(last[1], "focused persuasion") and last[2] == "We're ready.", last[1])
    T.eq("brief: five pages", #M_o.briefingPages(), 5)
    -- Resupply (2026-12-29): send the launch back for energy, hull repair kits and missiles; without one, fall back.
    local rs = M_o.briefingPages()[4]
    local has_launch = RT.SHUTTLE.slots(T.P()) > 0
    T.check("brief: resupply page", has(rs[1], "energy cells, hull repair kits and missiles") and rs[2] == "Anything else?", rs[1])
    T.check("brief: resupply by launch, or fall back", has(rs[1], has_launch and "Send your launch back" or "fall back"), rs[1])
    T.eq("brief: page 3 leads to it", M_o.briefingPages()[3][2], "And if we run low?")
    pagesFit("strong, defended")
    -- With a launch aboard, the other wording; both fit.
    if has_launch then RT.revokeUpgrade("shuttle_bay", T.P()) else RT.grantUpgrade("shuttle_bay", "test", T.P()) end
    local rs2 = M_o.briefingPages()[4][1]
    T.check("brief: resupply, the other way", has(rs2, has_launch and "fall back" or "Send your launch back"), rs2)
    T.check("brief: resupply, the other way fits", #rs2 <= M_o.PAGE_MAX, #rs2)
    if has_launch then RT.grantUpgrade("shuttle_bay", "test", T.P()) else RT.revokeUpgrade("shuttle_bay", T.P()) end
    RT.flag("corsair_arc_done", "failed")
    RT.flag("broadcast_strength", 2)
    b = M_o.briefing()
    T.check("brief: weak road", has(b, "We start by taking Arbiter, then Galen, then Lumen, then Ostia.")
        and has(b, "it's still Vane's, and we take it too."), b)
    T.check("brief: the Corsairs, negotiated", has(b, "Kael negotiated that herself. They stand to be treated a lot better under a Concord Republic."), b)
    pagesFit("weak, negotiated")
    RT.flag("kael_alive", false)
    b = M_o.briefing()
    T.check("brief: Haddad", has(b, "the Republic Commander Kael died for. Haddad is ready to take charge"), b)
    T.check("brief: Haddad's forces", has(b, "Haddad's meager forces"), b)
    pagesFit("Haddad")
    RT.flag("kael_alive", true)
    RT.flag("broadcast_strength", 3)
    RT.flag("corsair_arc_done", "defended")
    RT.setObjective("Report to Rezkov", true, "broadcast")   -- as The Broadcast leaves it
end)
T.dock(function() return T.st().station end)
T.talk(function() return T.st().station end, {"Go on.", "And then?", "And if we run low?", "Anything else?"}, {name = "Rezkov's station"})
T.step("the briefing's last page: persuasion", function()
    T.check("brief: Kael on turning crews", has(T.msg(), "Some may come over to us with focused persuasion"), T.msg())
    T.check("brief: not accepted yet", T.phase() == "hook")
end)
T.reply({"We're ready."})
T.waitFor("siege", function() return T.phase() == "siege" and T.st().port == "arbiter" end, 3)
T.step("strong road: Lumen came over at once", function()
    local l = port("lumen")
    T.eq("Lumen: Republic", l and l:getFaction(), "Concord Republic")
    T.eq("Lumen: free missiles", RT.missilePrice(l), 0)
end)
T.closeComms()

-- ── Arbiter's defences ───────────────────────────────────────────────────────
T.step("Arbiter's defences", function()
    T.eq("road: strong", T.flag("ostia_road"), "strong")
    T.check("accepted", T.flag("ostia_accepted"))
    T.check("The Broadcast's 'Report to Rezkov' cleared", RT.objectives.broadcast == nil)
    T.check("Concord patrols held off", PROX._suspended_zones["the Arbiter Line"] ~= nil)
    T.eq("objective", RT.objectives.ostia, "Take Arbiter")
    local j = T.st().jammer
    local ok, range = pcall(function() return j:getRange() end)
    T.check("jammer: halfway back (17U)", ok and math.abs(range - 17000) < 1, tostring(range))
    T.check("jammer: on the port", j and dist(j, port("arbiter")) < 100)
    T.eq("guns: two", #liveGuns(), 2)
    local g = liveGuns()[1]
    T.check("guns: a ship body (hackable)", isObjectType(g, "CpuShip"))
    T.eq("guns: Imperial", g:getFaction(), "Concord Hostile")
    T.check("guns: on the gun list", PLATFORMS.entry(g) ~= nil and PLATFORMS.entry(g).hack_secs == M_o.HACK_SECS)
    T.check("guards: some", #liveGuards() >= 1, #liveGuards())
    for _, s in ipairs(liveGuards()) do
        local d = T.st().dossier[s]
        T.check("guard " .. s:getCallSign() .. ": a dossier", M_o.DOSSIERS[d] ~= nil, tostring(d))
        T.check("guard " .. s:getCallSign() .. ": on the full scan", has(s:getDescription("fullscan"), M_o.DOSSIERS[d].text))
        T.check("guard " .. s:getCallSign() .. ": not before it", not has(s:getDescription("simplescan"), "DOSSIER"))
        T.check("guard " .. s:getCallSign() .. ": an enemy", s:isEnemy(T.P()))
    end
    T.check("free missiles: not yet", RT.missilePrice(M_o.PORTS.arbiter.cs) == RT.MISSILE_PRICE)
    T.eq("besieged: the port is Vane's", port("arbiter"):getFaction(), "Concord Hostile")
    T.check("besieged: no docking or comms there", port("arbiter"):isEnemy(T.P()))
end)
T.waitFor("besieged: the port's own defender follows it", function()
    local slot = T.world("defenders") and T.world("defenders").slots[M_o.PORTS.arbiter.cs]
    return slot == nil or not RT.valid(slot.ship) or slot.ship:getFaction() == "Concord Hostile"
end, 5)
T.waitFor("the briefing entry", function() return SCIDB._entries["ostia_brief_arbiter"] ~= nil end, 4)

-- ── Close in: Kael's word, the fight log ─────────────────────────────────────
T.step("close in", function() repair(); nearPort("arbiter", 9) end)
T.waitFor("Kael: some crews can be turned", function() return T.st().hailed.persuade end, 5)
T.step("Kael's word", function()
    T.check("Kael: I know some of these crews", has(T.msg(), "I know some of these crews.") and has(T.msg(), "Scan them first."), T.msg())
    T.check("the fight is logged", T.st().rec ~= nil)
end)
T.closeComms()

-- ── A gun hacked quiet ───────────────────────────────────────────────────────
T.step("hack a gun", function()
    local g = liveGuns()[1]
    g:setSystemHackedLevel("reactor", 0.8)
    g:setSystemHackedLevel("frontshield", 0.8)
end)
T.waitFor("the gun goes quiet", function()
    local t = PLATFORMS.entry(liveGuns()[1])
    return t and PLATFORMS.isOff(t)
end, 3)
T.step("quiet for two minutes", function()
    local t = PLATFORMS.entry(liveGuns()[1])
    T.check("quiet: about two minutes", math.abs(t.off_until - getScenarioTime() - M_o.HACK_SECS) < 3)
    T.check("quiet: the hack used up", (liveGuns()[1]:getSystemHackedLevel("frontshield") or 0) < 0.1)
end)

-- ── Turning ships ────────────────────────────────────────────────────────────
local turn_me, wrong_me
T.step("pick two guards", function()
    local gs = liveGuards()
    turn_me, wrong_me = gs[1], gs[2] or gs[1]
    T.st().dossier[turn_me] = "pay"
    if wrong_me ~= turn_me then T.st().dossier[wrong_me] = "home" end
    turn_me:setHull(turn_me:getHullMax() * 0.9)
end)
T.talk(function() return turn_me end, {"When did the Concord last pay you?"}, {name = "a guard"})
T.step("healthy: not yet", function()
    T.check("not beaten yet", has(T.msg(), "we're not beaten yet"), T.msg())
    T.eq("still Imperial", turn_me:getFaction(), "Concord Hostile")
    T.st().deaf_until[turn_me] = 0
    turn_me:setHull(turn_me:getHullMax() * 0.3)
end)
T.talk(function() return turn_me end, {"When did the Concord last pay you?"}, {name = "a guard"})
T.step("hurt, the right line: it stands down", function()
    T.check("stands down", has(T.msg(), "We stand down."), T.msg())
    T.eq("Republic now", turn_me:getFaction(), "Concord Republic")
    local still = false
    for _, s in ipairs(T.st().guards) do if s == turn_me then still = true end end
    T.check("no longer a guard", not still)
end)
T.closeComms()
T.step("the wrong line", function()
    if wrong_me == turn_me then return end
    wrong_me:setHull(wrong_me:getHullMax() * 0.3)
end)
T.talk(function() return (wrong_me ~= turn_me and wrong_me) or liveGuards()[1] end, {"Stand down."}, {name = "a guard"})
T.step("the wrong line: no", function()
    T.check("wrong line", has(T.msg(), "You don't know the first thing about us."), T.msg())
end)
T.closeComms()

-- ── Arbiter falls ────────────────────────────────────────────────────────────
T.step("Arbiter's defenders gone", function()
    c0 = T.credits()
    T.action("Clear port")
end)
T.waitFor("Arbiter taken", function() return T.flag("ostia_taken_arbiter") end, 3)
T.step("Arbiter is the Republic's", function()
    T.eq("Arbiter: Republic", port("arbiter"):getFaction(), "Concord Republic")
    T.eq("Arbiter: free missiles", RT.missilePrice(M_o.PORTS.arbiter.cs), 0)
    T.check("Arbiter: the jammer gone", T.st().jammer == nil or T.st().port == "galen")
    T.check("Arbiter: its hail", has(T.msg(), "We stand with the Republic.") and has(T.msg(), "send your launch over"), T.msg())
    T.check("no gift: no heavy bow tube (it is sold now)", not RT.hasUpgrade("heavy_bow"))
    T.check("Kael moved up to Arbiter", dist(T.st().kael_ship, port("arbiter")) < 6000)
    T.check("Arbiter: friendly to the crew again", not port("arbiter"):isEnemy(T.P()))
end)
T.waitFor("Arbiter's defender is the Republic's (it won't hunt the wanted crew docking there)", function()
    local slot = T.world("defenders") and T.world("defenders").slots[M_o.PORTS.arbiter.cs]
    return slot == nil or not RT.valid(slot.ship) or slot.ship:getFaction() == "Concord Republic"
end, 5)
T.closeComms()
T.waitFor("Galen next", function() return T.st().port == "galen" end, 3)
T.waitFor("Kael briefs Galen", function() return T.st().hail_next == nil end, 6)
T.step("Galen", function()
    T.check("Kael: well done, Galen next", has(T.msg(), "Well done.") and has(T.msg(), "Galen next."), T.msg())
    T.eq("objective", RT.objectives.ostia, "Take Galen")
    local ok, range = pcall(function() return T.st().jammer:getRange() end)
    T.check("Galen's jammer 30U", ok and math.abs(range - 30000) < 1, tostring(range))
    T.eq("Galen: five guns", #liveGuns(), 5)
end)
T.closeComms()

-- ── Free missiles (and no supply drop) ───────────────────────────────────────
T.step("missiles down", function()
    repair()
    T.P():setWeaponStorage("HVLI", 0)
    c0 = T.credits()
end)
T.dock(function() return port("arbiter") end)
T.talk(function() return port("arbiter") end, {"Restock missiles (free)", "Fill HVLI"}, {name = "Arbiter"})
T.step("free", function()
    T.eq("restocked", T.P():getWeaponStorage("HVLI"), T.P():getWeaponStorageMax("HVLI"))
    T.eq("no charge", T.credits() - c0, 0)
end)
T.closeComms()
-- No supply drop since 2026-12-23: the launch fetches supplies from a taken port (free there; tests/core/shuttle.lua).
T.step("out to the fight", function()
    repair()
    nearPort("galen", 9)
end)
T.talk(function() return port("arbiter") end, {}, {name = "Arbiter"})
T.step("no supply ship to send for", function()
    T.check("no supply drop offered", not T.hasReply("supply ship"), table.concat(T.replies(), " | "))
end)
T.closeComms()

-- ── A lane picket: enlisted, and turned far more easily ──────────────────────
local picket
T.waitFor("the lane pickets are enlisted", function()
    local d = T.world("defenders")
    for _, p in ipairs((d and d.pickets) or {}) do
        for _, s in ipairs(p.ships) do
            if RT.valid(s) and T.st().picket[s] then picket = s; return true end
        end
    end
    return false
end, 8)
T.step("the picket's dossier", function()
    local d = T.st().picket[picket]
    T.check("picket: a dossier", M_o.DOSSIERS[d] ~= nil, tostring(d))
    T.check("picket: never loyal", d ~= "loyal")
    T.check("picket: on the full scan", has(picket:getDescription("fullscan"), M_o.DOSSIERS[d].text))
    picket:setHull(picket:getHullMax() * 0.85)   -- barely scratched: a port's own ship wouldn't listen yet
    repair()
    T.moveNear(picket, 4000)
end)
T.talk(function() return picket end, {function() return M_o.DOSSIERS[T.st().picket[picket]].line end}, {name = "a picket"})
T.step("the picket stands down", function()
    T.check("picket: stands down", has(T.msg(), "We stand down."), T.msg())
    T.eq("picket: Republic", picket:getFaction(), "Concord Republic")
end)
T.closeComms()
T.wait(2)
T.step("the defenders leave it be", function()
    T.eq("picket: still Republic (not taken back on its beat)", picket:getFaction(), "Concord Republic")
end)

-- ── Galen falls: the fuel and coolant ────────────────────────────────────────
local base_power
T.step("Galen's defenders gone", function()
    repair()
    nearPort("galen", 9)
    base_power = T.P():getSystemPowerFactor("impulse")
    T.action("Clear port")
end)
T.waitFor("Galen taken", function() return T.flag("ostia_taken_galen") end, 3)
T.step("no fuel and coolant", function()
    T.check("no gift: the ship's power untouched", math.abs(T.P():getSystemPowerFactor("impulse") - base_power) < 0.01,
        T.P():getSystemPowerFactor("impulse") .. " vs " .. base_power)
end)
T.closeComms()

-- ── The strong road skips Lumen: Ostia ───────────────────────────────────────
T.waitFor("Ostia next", function() return T.st().port == "ostia" end, 3)
T.step("Ostia", function()
    T.check("Lumen not fought for (it came over at the start)", not T.flag("ostia_taken_lumen") and T.st().port == "ostia")
    T.eq("Lumen: still the Republic's", port("lumen"):getFaction(), "Concord Republic")
    local ok, range = pcall(function() return T.st().jammer:getRange() end)
    T.check("Ostia's jammer 31U (from Galen)", ok and math.abs(range - 31000) < 1, tostring(range))
    T.check("Vane's flagship", T.st().vane ~= nil and T.st().vane:isValid())
    T.eq("Vane: a Starhammer", T.st().vane:getTypeName(), M_o.VANE_SHIP)
    T.eq("Vane: loyal", T.st().dossier[T.st().vane], "loyal")
    T.st().vane:setHull(T.st().vane:getHullMax() * 0.2)
    repair()
    nearPort("ostia", 9)
end)
T.closeComms()
T.talk(function() return T.st().vane end, {"You saw the broadcast."}, {name = "Vane"})
T.step("Vane won't turn", function()
    T.check("Vane: I will see you dead", has(T.msg(), "This is Marshal Vane."), T.msg())
    T.eq("Vane: still Imperial", T.st().vane:getFaction(), "Concord Hostile")
    c0, rep0 = T.credits(), T.rep("Concord")
end)
T.closeComms()
T.step("Ostia's defenders gone", function() T.action("Clear port") end)
T.waitFor("victory", function() return T.status() == "done" end, 4)
T.step("the Republic", function()
    T.eq("outcome", T.flag("ostia_arc_done"), "victory")
    T.eq("pay: 5,000", T.credits() - c0, M_o.PAY)
    T.eq("Concord standing: 1000", T.rep("Concord"), 1000)
    T.eq("Ostia: Republic", port("ostia"):getFaction(), "Concord Republic")
    T.eq("Lumen: over too", port("lumen"):getFaction(), "Concord Republic")
    T.check("power: still the ship's own", math.abs(T.P():getSystemPowerFactor("impulse") - base_power) < 0.01)
    T.check("Concord patrols back", PROX._suspended_zones["the Arbiter Line"] == nil)
    T.check("no objective", RT.objectives.ostia == nil)
end)
T.waitFor("news", function() return T.rumors("OSTIA_DONE") == 3 end, 3)
T.waitFor("achievement: The Concord Republic", function() return ACH.has("the_republic") end, 7)

-- ── The epilogue: Kael docks at Ostia and tells how it all came out ─────────
local function epiloguePagesFit(label)
    for i, p in ipairs(M_o.epiloguePages()) do
        T.check(label .. ": epilogue page " .. i .. " fits (" .. #p[1] .. " <= " .. M_o.PAGE_MAX .. ")", #p[1] <= M_o.PAGE_MAX, p[1])
    end
end
T.step("the epilogue: Kael heads in to dock", function()
    local k = T.st().kael_ship
    T.check("epilogue: Kael's ship is there", RT.valid(k))
    T.eq("epilogue: ordered to dock", tostring(k:getOrder()):lower(), "dock")
    T.check("epilogue: at Ostia Highport", k:getOrderTarget() == port("ostia"))
    -- Every variant's pages fit the comms window (the Maw: liberation / mercy; the Corsairs: defended / not;
    -- Kael alive / Haddad).
    for _, maw in ipairs({"liberation", "mercy"}) do
        for _, cor in ipairs({"defended", "failed"}) do
            for _, alive in ipairs({true, false}) do
                RT.flag("maw_arc_done", maw); RT.flag("corsair_arc_done", cor); RT.flag("kael_alive", alive)
                epiloguePagesFit(maw .. "/" .. cor .. "/" .. (alive and "Kael" or "Haddad"))
            end
        end
    end
    RT.flag("maw_arc_done", "liberation"); RT.flag("corsair_arc_done", "defended"); RT.flag("kael_alive", true)
    local all = {}
    for _, p in ipairs(M_o.epiloguePages()) do all[#all + 1] = p[1] end
    all = table.concat(all, "\n")
    T.check("epilogue: the Pale Sun farms", has(all, "bringing the farms back online") and has(all, "feed the Rim and half the"), all)
    T.check("epilogue: the Corsairs", has(all, "Reva Okonkwo has signed a truce with the Republic"), all)
    T.check("epilogue: the Concord", has(all, "a great deal less brutal than what came before"), all)
    T.check("epilogue: thanks, keep flying", has(all, "None of this happens without the Magpie") and has(all, "keep flying"), all)
    T.st().epilogue_at = getScenarioTime() - 1   -- don't wait for the dock
end)
T.closeComms()
-- The victory's other hails (Ostia's own, Kael's "It's over") come first: let them go, then answer hers.
T.waitFor("Kael's epilogue hail", function()
    local p = T.P()
    local ct = p.components.comms_transmitter
    if p:isCommsBeingHailed() and ct and ct.target ~= T.st().kael_ship then p:commandAnswerCommHail(false) end
    return p:isCommsBeingHailed() and ct and ct.target == T.st().kael_ship
end, 20)
T.talk(function() return T.st().kael_ship end, {}, {answer = true, name = "Kael"})
T.step("the epilogue: Kael's hail", function()
    T.check("epilogue: from Ostia", has(T.msg(), "docked at Ostia Highport"), T.msg())
end)
T.reply({"Go on.", "And the Corsairs?", "And the Concord?", "What now?"})
T.step("the epilogue: the last page", function()
    T.check("epilogue: carry on, keep flying", has(T.msg(), "Carry on, and keep flying."), T.msg())
end)
T.reply({"Keep flying."})
T.step("the epilogue: heard", function()
    T.check("epilogue: heard", T.st().epilogue_heard == true)
end)
T.closeComms()
T.talk(function() return T.st().kael_ship end, {}, {name = "Kael"})
T.step("the epilogue: told again when hailed", function()
    T.check("epilogue: again", has(T.msg(), "docked at Ostia Highport"), T.msg())
end)
T.closeComms()

-- ── The weak road takes Lumen; the Magpie lost; a new session ────────────────
T.step("the weak road", function()
    repair()
    T.jump("lumen")
    T.eq("road: weak", T.flag("ostia_road"), "weak")
    T.check("Arbiter and Galen taken", T.flag("ostia_taken_arbiter") and T.flag("ostia_taken_galen"))
end)
T.waitFor("Lumen next", function() return T.st().port == "lumen" end, 3)
T.step("Lumen", function()
    T.eq("objective", RT.objectives.ostia, "Take Lumen")
    T.eq("Lumen: three guns", #liveGuns(), 3)
    T.eq("Arbiter: Republic again", port("arbiter"):getFaction(), "Concord Republic")
    T.eq("Ostia's jammer from Lumen: 18U", M_o.jamU("ostia"), 18)
    liveGuns()[1]:destroy()
end)
T.step("the Magpie lost", function()
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.waitFor("Lumen's defences back up", function() return T.st().port == "lumen" and #liveGuns() == 3 end, 4)
T.step("a new session mid-siege", function()
    T.restart()
    T.eq("next session: the siege", T.phase(), "siege")
    T.eq("next session: Arbiter Republic", port("arbiter"):getFaction(), "Concord Republic")
    T.eq("next session: free missiles there", RT.missilePrice(M_o.PORTS.arbiter.cs), 0)
end)
T.waitFor("next session: Lumen again", function() return T.st().port == "lumen" end, 3)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.check("GM hook: the base", T.st().station ~= nil)
        T.eq("GM hook: Arbiter back to the Concord", port("arbiter"):getFaction(), "Concord")
        T.eq("GM hook: missiles priced again", RT.missilePrice(M_o.PORTS.arbiter.cs), RT.MISSILE_PRICE)
    end},
    {key = "arbiter", phase = "siege", check = function()
        T.check("GM arbiter: nothing taken", not T.flag("ostia_taken_arbiter"))
    end},
    {key = "galen", phase = "siege", check = function()
        T.check("GM galen: Arbiter taken", T.flag("ostia_taken_arbiter"))
        T.check("GM galen: no gift for it", not RT.hasUpgrade("heavy_bow"))
    end},
    {key = "lumen", phase = "siege", check = function()
        T.eq("GM lumen: the weak road", T.flag("ostia_road"), "weak")
    end},
    {key = "ostia", phase = "siege", check = function()
        T.check("GM ostia: Galen taken", T.flag("ostia_taken_galen"))
    end},
    {key = "done_victory", done = true, check = function()
        T.eq("GM victory", T.flag("ostia_arc_done"), "victory")
        T.restart()
        T.eq("next session: done", T.status(), "done")
    end},
})

T.deactivate({
    gone = {"CNS Sovereign Will", "CWS Vigil", "CWS Constant"},
    check = function()
        T.eq("disabled: Arbiter the Concord's", port("arbiter"):getFaction(), "Concord")
        T.check("disabled: Concord patrols back", PROX._suspended_zones["the Arbiter Line"] == nil)
    end,
})
