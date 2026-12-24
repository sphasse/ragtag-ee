-- The Lone Survivor: the gate (a shuttle bay), the hook's conditions (the launch aboard, over 500 cr, within 30U of the
-- spot), the derelict (at the spot, spinning, one hail: its automated life support's, the clue when scanned), boarding
-- it (45 s docked: Jarek aboard, his profile, his fare to Tamsin Hollow on the job list), the strike 40U out from Tamsin
-- (every system at 5%, every credit gone, the Finch gone and an AI look-alike flying it for Halcyon Rest, the hail),
-- disabling it (impulse hacked 90%) and docking (the Finch built back in the clamp, the credits back), the bounty at Hob's
-- Landing (1,500 cr; the news); then by GM jumps: the Finch destroyed (a third of the credits in tokens, the launch lost),
-- the Finch escaping to Halcyon Rest (the credits and the launch gone), the Magpie lost, a session ending mid-chase
-- (the theft undone), every GM state and "Disable".
-- Not covered: flying the chase by hand (the ship is teleported, the hack set), the repair drones' pace, how it looks.

T.arc("survivor")

local M_s = MISSIONS._registry.survivor
local S = RT.SHUTTLE
local c0, con0, finch, got

local function d(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function spot() return M_s.SPOT[1] * 1000, M_s.SPOT[2] * 1000 end
local function launchAboard()
    local f = S.of(T.P(), 1)
    return f ~= nil and S.isAboard(f)
end

-- ── The gate: a shuttle bay, then the launch aboard and money, near the spot ─
T.step("the gate: a shuttle bay", function()
    VERSE.SURVEY_CREDITS = false   -- (charting regions on the way pays 10 cr: the sums here are exact)
    T.check("gate: no bay, no arc", not M_s.triggers.custom())
    RT.installUpgrade("shuttle_bay")
    T.moveTo(-60000, -60000)   -- open space: the launch is built
    T.check("gate: a bay opens it", M_s.triggers.custom())
end)
T.waitFor("gate: the launch built and aboard", launchAboard, 6)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)
T.step("hook: waiting for the ship", function()
    T.jump("hook")
    T.eq("hook: phase", T.phase(), "hook")
    RT.addCredits(400 - RT.credits(T.P()), "test: 400 cr")
    local sx, sy = spot()
    T.moveTo(sx + 20000, sy)
end)
T.wait(1)
T.step("hook: 400 cr is not enough", function()
    T.eq("hook: still waiting (not over 500 cr)", T.phase(), "hook")
    local lbl = MISSIONS.stateLabel("survivor")
    T.check("GM state: says the money is short", lbl:find("400 cr (over 500)", 1, true) ~= nil, lbl)
    T.check("GM state: not the distance (20U is close enough)", lbl:find("from the spot", 1, true) == nil, lbl)
    RT.addCredits(2000, "test: money to steal")
    c0 = RT.credits(T.P())
    local sx, sy = spot()
    T.moveTo(sx + 40000, sy)
end)
T.wait(1)
local hails, hail0 = {}, nil
local finch0
T.step("hook: too far", function()
    T.eq("hook: still waiting (40U off)", T.phase(), "hook")
    local lbl = MISSIONS.stateLabel("survivor")
    T.check("GM state: says how far", lbl:find("40U from the spot (within 30)", 1, true) ~= nil, lbl)
    -- The server log's diagnostic (M.diag): every fact the hook and the strike depend on.
    local dg = M_s.diag(T.P())
    T.check("diag: the Finch docked to the ship", dg:find("Finch aboard=true dock_state=docked docked_to_ship=true", 1, true) ~= nil, dg)
    T.check("diag: credits and distances", dg:find("credits=2400", 1, true) ~= nil and dg:find("spot=40.0U", 1, true) ~= nil, dg)
    -- The Finch out flying with its own crew (a playtest: the derelict never came while it was out).
    finch0 = S.of(T.P(), 1)
    finch0:commandUndock()
    -- Count the derelict's hails from here on (a playtest: one hail, the automated one).
    hail0 = ARC.hail
    ARC.hail = function(from, text, speaker)
        hails[#hails + 1] = {from = from, text = text, speaker = speaker}
        return hail0(from, text, speaker)
    end
    local sx, sy = spot()
    T.moveTo(sx + 25000, sy)
end)
T.waitFor("within 30U with a Finch (out flying) and the money: the derelict", function() return T.phase() == "derelict" end, 4)
T.step("the Finch was out", function() T.check("hook: fired with the Finch out of its clamp", not S.isAboard(finch0)) end)

-- ── The derelict ─────────────────────────────────────────────────────────────
local r0
T.step("the derelict calls for help", function()
    local der = T.st().derelict
    T.check("derelict: there", RT.valid(der))
    local x, y = der:getPosition()
    local sx, sy = spot()
    T.check("derelict: at the spot (between Hob's and Lastchance)", math.abs(x - sx) < 10 and math.abs(y - sy) < 10)
    T.eq("derelict: Derelict faction", der:getFaction(), "Derelict")
    T.check("derelict: one life sign in its scan", der:getDescription("notscanned"):find("ONE LIFE SIGN", 1, true) ~= nil)
    T.eq("derelict: objective", RT.objectives.survivor, "Board the derelict")
    r0 = der:getRotation()
end)
T.wait(2)
T.step("it spins; one hail, the automated one; the clue", function()
    local der = T.st().derelict
    T.check("derelict: spinning", math.abs(((der:getRotation() - r0 + 180) % 360) - 180) > 1)
    local mine = {}
    for _, h in ipairs(hails) do if h.from == der then mine[#mine + 1] = h end end
    T.eq("derelict: exactly one hail", #mine, 1)
    T.check("derelict: the automated life support's",
        mine[1] ~= nil and mine[1].speaker == "Life support" and mine[1].text:find("AUTOMATED LIFE SUPPORT", 1, true) ~= nil)
    local sx, sy = spot()
    local where = "LAST RECORDED POSITION: SECTOR " .. tostring(getSectorName(sx, sy)):upper()
    T.check("derelict: the hail gives its sector", mine[1] ~= nil and mine[1].text:find(where, 1, true) ~= nil,
        mine[1] and mine[1].text)
    ARC.hail = hail0
    T.check("clue: not before a scan", not T.st().clue)
    der:setScanStateByFaction(T.P():getFaction(), "fullscan")
end)
T.wait(0.5)
T.step("the clue; dock", function()
    T.check("clue: scanned, the charges set inside", T.st().clue)
    T.check("clue: in the full scan", T.st().derelict:getDescription("fullscan"):find("charges set inside", 1, true) ~= nil)
end)
T.dock(function() return T.st().derelict end)
T.waitFor("docked: boarding under way", function() return T.st().dock_t ~= nil end, 3)
T.step("boarding takes time", function()
    T.eq("boarding: still the derelict", T.phase(), "derelict")
    T.st().dock_t = T.now() - M_s.BOARD_SECS
end)
T.waitFor("Jarek aboard: the passage", function() return T.phase() == "passage" end, 3)
T.step("the passage", function()
    T.check("passage: aboard flag", T.flag("survivor_aboard"))
    T.check("passage: his profile", SCIDB.has("sloane_profile"))
    T.eq("passage: objective", RT.objectives.survivor, "Jarek to Tamsin")
    local onList = false
    for _, e in ipairs(JOBS.activeFor(T.P())) do if e.mission.id == "survivor_fare" then onList = true end end
    T.check("passage: his fare on the job list", onList)
    T.eq("passage: the fare's pay", T.st().fare.reward, M_s.FARE)
end)
T.undock()
T.waitFor("passage: the briefing entry", function() return SCIDB.has("survivor_job") end, 5)

-- ── The strike, 40U out from Tamsin ──────────────────────────────────────────
T.closeComms()   -- (the derelict's hail long since dealt with, as in play)
T.step("on the way: 50U out, nothing yet", function()
    local t = T.find("Tamsin Hollow")
    local tx, ty = t:getPosition()
    T.moveTo(tx + 50000, ty)
end)
T.wait(1)
local logged, sounds, sound0
T.step("50U: no strike", function()
    T.eq("strike: not at 50U", T.phase(), "passage")
    local lbl = MISSIONS.stateLabel("survivor")
    T.check("GM state: how far, and where he strikes", lbl:find("50U from Tamsin (strikes within 40)", 1, true) ~= nil, lbl)
    -- Watch the ship's log for Jarek asking for the Finch.
    logged = {}
    local log0 = ARC.log
    ARC.log = function(msg, color) logged[#logged + 1] = msg; return log0(msg, color) end
    T.st()._log0 = log0
    local t = T.find("Tamsin Hollow")
    local tx, ty = t:getPosition()
    T.moveTo(tx + 38000, ty)
end)
T.wait(1)
T.step("38U with the Finch still out: he waits, and asks for it", function()
    T.check("still out: the Finch is not in its clamp", not S.isAboard(finch0))
    T.eq("still out: no strike yet", T.phase(), "passage")
    local asked = 0
    for _, m in ipairs(logged) do if m:find("bring your little boat in", 1, true) then asked = asked + 1 end end
    T.eq("still out: Jarek asks for the Finch, once", asked, 1)
    local lbl = MISSIONS.stateLabel("survivor")
    T.check("GM state: waiting for the Finch", lbl:find("waiting for the Finch to dock", 1, true) ~= nil, lbl)
    ARC.log = T.st()._log0
    -- The sounds from here on (the strike's power failure).
    sounds = {}
    sound0 = RT.sound
    RT.sound = function(id, opts) sounds[#sounds + 1] = id; return sound0(id, opts) end
    -- The Finch comes home.
    local x, y = T.P():getPosition()
    finch0:setPosition(x, y + 500)
    finch0:commandDock(T.P())
end)
T.waitFor("the Finch docks: the strike", function() return T.phase() == "chase" end, 30)
T.step("the strike", function()
    local p = T.P()
    RT.sound = sound0
    T.check("strike: the power failure sound", table.concat(sounds, ","):find("power_failure", 1, true) ~= nil,
        table.concat(sounds, ","))
    T.check("strike: a known cue (the file registered)", RT.SOUNDS.power_failure ~= nil)
    T.eq("strike: every credit gone", RT.credits(p), 0)
    T.eq("strike: what he took", T.st().stolen, c0)
    T.check("strike: impulse at 0%", math.abs(p:getSystemHealth("impulse")) < 0.02, p:getSystemHealth("impulse"))
    T.check("strike: beams at 0%", math.abs(p:getSystemHealth("beamweapons")) < 0.02, p:getSystemHealth("beamweapons"))
    T.check("strike: warp at -50%", math.abs(p:getSystemHealth("warp") + 0.5) < 0.02, p:getSystemHealth("warp"))
    T.check("strike: maneuvering at -50%", math.abs(p:getSystemHealth("maneuver") + 0.5) < 0.02, p:getSystemHealth("maneuver"))
    T.check("strike: the launch taken from its clamp", S.of(p, 1) == nil and S.isLost(p, 1))
    finch = T.st().finch
    T.check("strike: the look-alike Finch", RT.valid(finch))
    T.eq("strike: its name", finch:getCallSign(), "Finch")
    T.eq("strike: beside the Magpie, hostile (Fugitive: no standing)", finch:getFaction(), M_s.HOSTILE_FACTION)
    local w = finch.components.warp_drive
    T.check("strike: warp 1, the real Finch's speed", w ~= nil and w.max_level == 1 and w.speed_per_level == M_s.JAREK_WARP,
        w and (tostring(w.max_level) .. " / " .. tostring(w.speed_per_level)))
    T.eq("strike: his impulse", finch:getImpulseMaxSpeed(), M_s.JAREK_SPEED)
    local fare = false
    for _, e in ipairs(JOBS.activeFor(p)) do if e.mission.id == "survivor_fare" then fare = true end end
    T.check("strike: the fare cancelled", not fare)
    T.eq("chase: objective", RT.objectives.survivor, "Disable the Finch")
    for _, z in ipairs(M_s.ZONES) do T.check("chase: no patrols in " .. z, PROX._suspended_zones[z] == true) end
    T.check("chase: the scan says how", finch:getDescription("notscanned"):find("dock with it", 1, true) ~= nil)
end)
-- His hail: answered, the crew reads it (a playtest: it opened a blank window).
T.talk(function() return T.st().finch end, {}, {answer = true, name = "the Finch", timeout = 5})
T.step("his hail reads", function()
    T.check("strike: the hail's text on screen", T.msg():find("Thanks for the lift", 1, true) ~= nil, T.msg())
    T.check("strike: the hail names him first", T.msg():find('Jarek Sloane: "Thanks for the lift', 1, true) == 1, T.msg())
end)
T.closeComms()
T.wait(1)
T.step("he heads for Halcyon Rest", function()
    T.check("chase: flying for Halcyon Rest", finch:getOrder() == "Fly towards (ignore all)" or finch:getOrder():find("Fly", 1, true) ~= nil, finch:getOrder())
end)
T.waitFor("chase: he goes to warp on his own", function()
    local w = finch.components.warp_drive
    return w and (w.current or 0) > 0.1
end, 20)
T.step("far from the Magpie: a neutral runaway, left alone by Independent ships", function()
    local x, y = T.P():getPosition()
    finch:setPosition(x + (M_s.HOSTILE_U + 4) * 1000, y)
end)
T.wait(0.5)
T.step("far: neutral", function()
    T.eq("far: the Runaway faction", finch:getFaction(), M_s.NEUTRAL_FACTION)
    local port = T.find("Greywater Depot")
    T.check("far: an Independent port is no enemy of it", not port:isEnemy(finch))
    T.check("far: nor of the Magpie (so nothing fires either way)", not T.P():isEnemy(finch))
    T.check("far: GM state says at warp", MISSIONS.stateLabel("survivor"):find("at warp", 1, true) ~= nil,
        MISSIONS.stateLabel("survivor"))
    local x, y = T.P():getPosition()
    finch:setPosition(x + 3000, y)
end)
T.wait(0.5)
T.step("near the Magpie again: hostile, so her beams fire", function()
    T.eq("near: hostile", finch:getFaction(), M_s.HOSTILE_FACTION)
    T.check("near: an enemy of the Magpie", T.P():isEnemy(finch))
    -- Relay hacks its impulse to 90%: disabled.
    finch:setSystemHackedLevel("impulse", 0.95)
end)
T.waitFor("hacked: the Finch dead in space", function() return T.st().disabled end, 3)
T.talk(function() return T.st().finch end, {}, {answer = true, name = "the Finch", timeout = 5})
T.step("his surrender reads", function()
    T.check("disabled: the hail's text on screen", T.msg():find("You win", 1, true) ~= nil, T.msg())
    T.check("disabled: the hail names him first", T.msg():find("Jarek Sloane: ", 1, true) == 1, T.msg())
end)
T.closeComms()
T.step("disabled", function()
    T.eq("disabled: objective", RT.objectives.survivor, "Dock with the Finch")
    T.eq("disabled: the crew's own boat now", finch:getFaction(), "Independent")
    T.check("disabled: no warp either", finch.components.warp_drive == nil)
    c0 = RT.credits(T.P())
    -- Dock with it (as T.dock does; not T.dock itself: the look-alike is removed the moment the Magpie docks).
    local fx, fy = finch:getPosition()
    T.P():setPosition(fx + 1500, fy)
    local dp = T.P().components.docking_port
    dp.target, dp.state = finch, "docked"
end)
T.waitFor("docked: recovered, the bounty", function() return T.phase() == "bounty" end, 3)
T.step("recovered", function()
    T.eq("recovered: the credits back", RT.credits(T.P()) - c0, T.st().stolen)
    T.check("recovered: the launch slot free again", not S.isLost(T.P(), 1))
    T.check("recovered: the look-alike gone", not RT.valid(finch))
    T.check("recovered: Jarek in the brig", T.flag("survivor_caught"))
    T.eq("bounty: objective", RT.objectives.survivor, "Jarek to Hob's")
end)
-- (no teleport here: the Finch is built and seats itself while the Magpie stays put, as in play)
T.waitFor("recovered: the Finch built back in the clamp", launchAboard, 8)
T.dock("Hob's Landing")
T.step("at Hob's", function() c0 = RT.credits(T.P()) end)
T.talk("Hob's Landing", {"[SPECIAL] Hand over Jarek Sloane"})
T.step("the bounty", function()
    T.eq("bounty: +1,500", RT.credits(T.P()) - c0, M_s.BOUNTY)
    T.eq("bounty: outcome", T.flag("survivor_arc_done"), "caught")
    T.eq("bounty: done", T.status(), "done")
    T.check("bounty: no objective", RT.objectives.survivor == nil)
end)
T.closeComms()
T.waitFor("achievement: Con the Con Man", function() return ACH.has("conned_back") end, 7)
T.step("news: he walked out", function() T.eq("news: one line", T.rumors("SURVIVOR_DONE"), 1) end)

-- ── The Finch destroyed: a third in tokens, the launch lost ──────────────────
-- Off Hob's into open space. (In play the repair drones have long since mended the strike's damage; the test mends
-- it at once. And it lets go of the dock directly, as T.dock docks: a ship still at 5% doesn't undock by command.)
T.step("repaired, undocked, into open space", function()
    local p = T.P()
    for _, sys in ipairs({"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "frontshield", "rearshield"}) do
        if p:hasSystem(sys) then p:setSystemHealth(sys, 1) end
    end
    local dp = p.components.docking_port
    dp.state, dp.target = "not_docking", nil
end)
T.wait(0.5)
T.step("into open space", function() T.moveTo(-60000, -60000) end)
T.waitFor("the launch aboard", launchAboard, 8)
T.step("chase again; the Finch destroyed", function()
    T.jump("chase")
    T.check("GM chase with the launch aboard: it is taken", S.isLost(T.P(), 1))
    finch = T.st().finch
    T.check("GM chase: a stolen Finch", RT.valid(finch))
    T.st().stolen = 3000
    applyDamageToEntity(finch, 100000, {type = "kinetic", instigator = T.P()})
end)
T.wait(0.5)
T.step("destroyed", function()
    T.eq("destroyed: outcome", T.flag("survivor_arc_done"), "destroyed")
    local tok = T.st().tokens
    T.check("destroyed: credit tokens in the wreck", RT.valid(tok))
    c0 = RT.credits(T.P())
    T.moveTo(tok:getPosition())
end)
T.waitFor("tokens: collected", function() return RT.credits(T.P()) > c0 end, 4)
T.step("tokens: a third", function()
    T.eq("tokens: a third of what he took", RT.credits(T.P()) - c0, 1000)
    T.check("destroyed: the launch stays lost", S.isLost(T.P(), 1))
    S.replace(T.P(), 1)   -- (a hangar yard's replacement)
    T.moveTo(-60000, -60000)
end)
T.waitFor("a new launch aboard", launchAboard, 8)

-- ── He escapes: the credits and the launch gone ──────────────────────────────
T.step("chase again; he reaches Halcyon Rest", function()
    T.jump("chase")
    finch = T.st().finch
    local hal = T.find("Halcyon Rest")
    local hx, hy = hal:getPosition()
    finch:setPosition(hx + 3000, hy)
end)
T.waitFor("escaped", function() return T.status() == "done" end, 3)
T.step("escaped", function()
    T.eq("escaped: outcome", T.flag("survivor_arc_done"), "escaped")
    T.check("escaped: the look-alike gone", not RT.valid(finch))
    T.check("escaped: no stolen credits left to refund", not T.flag("survivor_stolen"))
end)

-- ── A session that ends mid-chase: the theft undone ──────────────────────────
T.step("a played strike, then the session ends", function()
    T.jump("passage")
    T.check("escaped earlier: the launch is lost for good", S.isLost(T.P(), 1))
    S.replace(T.P(), 1)   -- (a hangar yard's replacement)
    T.moveTo(-60000, -60000)
end)
T.waitFor("the launch aboard again", launchAboard, 6)
T.step("strike", function()
    RT.addCredits(1200 - RT.credits(T.P()), "test: 1,200")
    T.action("Strike now")
    T.eq("mid-chase: credits gone", RT.credits(T.P()), 0)
    T.check("mid-chase: launch taken", S.isLost(T.P(), 1))
    T.restart()
    T.eq("next session: the credits back", RT.credits(T.P()), 1200)
    T.check("next session: the launch slot free", not S.isLost(T.P(), 1))
    T.eq("next session: waiting for the derelict again", T.phase(), "hook")
end)

-- ── The Magpie lost ──────────────────────────────────────────────────────────
T.step("chase, then the Magpie is lost", function()
    T.jump("chase")
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(0.5)
T.step("lost", function()
    T.eq("lost: outcome", T.flag("survivor_arc_done"), "lost")
    T.eq("lost: done", T.status(), "done")
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.check("GM hook: no derelict", T.st().derelict == nil)
    end},
    {key = "derelict", phase = "derelict", check = function()
        T.check("GM derelict: there", RT.valid(T.st().derelict))
        T.action("Board now")
        T.eq("GM derelict: Board now", T.phase(), "passage")
    end},
    {key = "passage", phase = "passage", check = function()
        T.check("GM passage: aboard replayed", T.flag("survivor_aboard"))
        T.check("GM passage: the fare", T.st().fare ~= nil)
    end},
    {key = "chase", phase = "chase", check = function()
        T.check("GM chase: a stolen Finch", RT.valid(T.st().finch))
        T.action("Disable Finch")
        T.check("GM chase: Disable Finch", T.st().disabled)
    end},
    {key = "bounty", phase = "bounty", check = function()
        T.check("GM bounty: caught", T.flag("survivor_caught"))
        T.restart()
        T.eq("next session: still the bounty", T.phase(), "bounty")
    end},
    {key = "done_caught", done = true, check = function() T.eq("GM caught", T.flag("survivor_arc_done"), "caught") end},
    {key = "done_escaped", done = true, check = function() T.eq("GM escaped", T.flag("survivor_arc_done"), "escaped") end},
    {key = "done_destroyed", done = true, check = function() T.eq("GM destroyed", T.flag("survivor_arc_done"), "destroyed") end},
    {key = "done_lost", done = true, check = function() T.eq("GM lost", T.flag("survivor_arc_done"), "lost") end},
})

T.deactivate({
    gone = {"Meridian Lark"},
    check = function()
        T.check("inactive: no derelict", T.st().derelict == nil)
        T.check("inactive: no stolen Finch", T.st().finch == nil)
        T.check("inactive: no briefing", not SCIDB.has("survivor_job"))
        for _, z in ipairs(M_s.ZONES) do T.check("inactive: patrols in " .. z, PROX._suspended_zones[z] == nil) end
    end,
})
