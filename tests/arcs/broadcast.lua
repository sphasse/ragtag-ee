-- The Broadcast: the gate (the Maw celebrated), Thresh's hail once the Magpie is 10U from Hob's Landing,
-- Rezkov's station back in its nebula with Kael's ship (Concord Republic), the meeting (Rezkov's speech in
-- every variant: Kael or Haddad, the Rezkov arc's ending, each piece of evidence, the Maw's mercy ending,
-- the strength line), the briefing entry, the three relays (where, guarded, lasers at 20, no patrol spawns
-- round them), hacking and hailing each (lasers off, upload and wait; the third initiates), the broadcast
-- strength, the forward base near Port Vesper with Kael's ship and an escort, reporting there, the news
-- and achievement, a new session mid-run, every GM state and Disable.
-- Not covered: Relay's real hacking screen (the test sets a system's hacked level; the GM helper does the
-- same), a real fight with the guards (the test ship is indestructible), patrols actually not spawning
-- near a relay (PROX.spawnAllowedAt is checked at the relays).

T.arc("broadcast")

local M_b = MISSIONS._registry.broadcast

local function station() return T.st().station end
local function relay(key) return T.st().relays[key] end
local function dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end
local function setEvidence(ledger, archive, maw, rezkov, kael)
    local names = {"ledger_evidence", "boneyard_hack_done", "maw_arc_done", "rezkov_arc_done", "kael_alive"}
    local vals = {ledger, archive, maw, rezkov, kael}
    for i, name in ipairs(names) do
        if vals[i] == nil then RT.clearFlag(name) else RT.flag(name, vals[i]) end
    end
end
local function has(text, want) return text:find(want, 1, true) ~= nil end

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate: the Maw not celebrated", function()
    RT.clearFlag("maw_celebrated")
    T.check("gate: closed before the celebration", not M_b.triggers.requires())
    setEvidence(true, true, "liberation", "data_delivered", true)
    T.moveNear("Hob's Landing", 3000)
    RT.flag("maw_celebrated", true)
    T.check("gate: open once celebrated", M_b.triggers.requires())
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)
T.wait(1)
T.step("hook: waits near Hob's", function()
    T.eq("hook: phase", T.phase(), "hook")
    T.check("hook: no station yet", T.find("Rezkov's station") == nil)
    T.check("hook: no objective yet", RT.objectives.broadcast == nil)
    local hx, hy = T.find("Hob's Landing"):getPosition()
    T.moveTo(hx + (M_b.CALL_U + 2) * 1000, hy)
end)
T.waitFor("Thresh hails 10U out", function() return T.phase() == "meet" end, 6)
T.step("Thresh's hail", function()
    T.check("hail: the boss wants a word", has(T.msg(), "the boss wants a word. You know where."), T.msg())
    T.check("hail: save the logs", has(T.msg(), "Save all of your ship logs from the Pale Sun waking."), T.msg())
    T.check("hail: the transponder tip", has(T.msg(), "a Concord transponder changer will come in handy"), T.msg())
    T.check("meet: called", T.flag("broadcast_called"))
    T.eq("meet: objective", RT.objectives.broadcast, "Meet Rezkov")
    local s = station()
    T.check("meet: Rezkov's station is back", s ~= nil and s:isValid())
    local sx, sy = s:getPosition()
    T.check("meet: in its old spot", math.abs(sx - 115000) < 1 and math.abs(sy + 72000) < 1)
    T.eq("meet: its nebula", #T.st().nebulas, 7)
    local k = T.st().kael_ship
    T.eq("meet: Kael's ship", k and k:getCallSign(), "CWS Meridian")
    T.eq("meet: Concord Republic", k and k:getFaction(), "Concord Republic")
    T.check("meet: beside the station", k and dist(k, s) < 3000)
    T.check("Republic: friendly to the crew", k and not k:isEnemy(T.P()))
    T.check("meet: no relays yet", T.st().relays.arbiter == nil)
end)
T.closeComms()

-- ── Rezkov's speech, every variant ───────────────────────────────────────────
-- Every page of the meeting fits the comms window without scrolling (M_b.PAGE_MAX characters).
local function pagesFit(label)
    for i, p in ipairs(M_b.meetingPages()) do
        T.check(label .. ": page " .. i .. " fits (" .. #p .. " <= " .. M_b.PAGE_MAX .. ")", #p <= M_b.PAGE_MAX, p)
    end
end
T.step("the speech: everything", function()
    local g, e = M_b.greeting(), M_b.evidenceText()
    T.check("speech: welcome", has(g, "Welcome, my talented friends. You are probably surprised to see a Concord officer"), g)
    T.check("speech: Kael", has(g, "This is Commander Kael."), g)
    T.check("speech: the Ledger", has(e, "I've been holding the irregular accounting information you brought me"), e)
    T.check("speech: the archive", has(e, "the Ashgrave archive shows what the money was for"), e)
    T.check("speech: the Pale Sun", has(e, "atrocities the Concord leadership perpetrated and hid at the Pale Sun"), e)
    T.check("speech: no mercy line", not has(e, "Not all of them woke"), e)
    T.check("speech: enough", has(e, "It will be enough."), e)
    T.check("speech: no remark (data delivered)", M_b.pastLine() == nil)
    T.check("plan: Vane holds what remains of the fleet",
        has(M_b.planText(), "he holds Ostia and what remains of the fleet. The broadcast will cause him problems."), M_b.planText())
    T.eq("strength: 3", M_b.strength(), 3)
    T.eq("pages: six (Kael alive)", #M_b.meetingPages(), 6)
    pagesFit("everything")
end)
T.step("the speech: less evidence, other endings", function()
    setEvidence(nil, true, "mercy", "concord_won", true)
    local e, plan = M_b.evidenceText(), M_b.planText()
    T.check("no Ledger", has(e, "We lost the Ledger's accounts, but Kael has enough of her own"), e)
    T.check("mercy", has(e, "Not all of them woke. The leadership will say that was you."), e)
    T.check("may be enough", has(e, "It may be enough."), e)
    T.check("sided with the Concord: before the plan", has(M_b.planPages()[1][1], "I know whose side you took at Dustmote"), plan)
    T.eq("strength: 2", M_b.strength(), 2)
    pagesFit("mercy, sided with the Concord")
    setEvidence(nil, nil, "liberation", "meridian_destroyed", false)
    local g = M_b.greeting()
    e, plan = M_b.evidenceText(), M_b.planText()
    T.check("no archive", has(e, "without the Ashgrave archive they'll call it bookkeeping"), e)
    T.check("what we have", has(e, "It's what we have."), e)
    T.check("Haddad", has(g, "This is Lieutenant Commander Haddad. She served with Commander Kael"), g)
    T.check("the Meridian", has(plan, "I'm sorry about the Meridian."), plan)
    T.check("plan: Haddad", has(plan, "Haddad: \"Three broadcast relays"), plan)
    T.eq("strength: 1", M_b.strength(), 1)
    T.eq("pages: seven (Haddad's first line)", #M_b.meetingPages(), 7)
    pagesFit("Haddad, the Meridian")
    setEvidence(true, true, "liberation", nil, nil)
    RT.flag("rezkov_declined", "player_declined")
    T.check("declined", has(M_b.planText(), "You turned Thresh down once."), M_b.planText())
    T.check("never met Kael: she's alive", M_b.kaelAlive())
    pagesFit("declined")
    RT.clearFlag("rezkov_declined")
    setEvidence(true, true, "liberation", "data_delivered", true)
end)

-- ── The meeting ──────────────────────────────────────────────────────────────
T.dock(function() return station() end)
T.talk(function() return station() end, {"Go on."}, {name = "Rezkov's station"})
T.step("page 2: the evidence", function()
    T.check("meeting: the evidence", has(T.msg(), "atrocities the Concord leadership perpetrated"), T.msg())
    T.check("meeting: the welcome is not repeated", not has(T.msg(), "Welcome, my talented friends"), T.msg())
end)
T.reply({"What do you need from us?", "How?"})
T.step("page 4: the relays", function()
    T.check("plan: three relays", has(T.msg(), "Three broadcast relays carry every public channel in the Concord"), T.msg())
    T.check("plan: one speaker a page", not has(T.msg(), "Rezkov:"), T.msg())
end)
T.reply({"And then?"})
T.step("page 5: the broadcast and Vane", function()
    T.check("plan: what remains of the fleet", has(T.msg(), "he holds Ostia and what remains of the fleet. The broadcast will cause him problems."), T.msg())
end)
T.reply({"Go on."})
T.step("page 6: the job", function()
    T.check("plan: where you come in", has(T.msg(), "We need you to sneak through Concord lines, hack each of those relays, and initiate the broadcast."), T.msg())
    T.check("met Kael", SCIDB.known("kael_profile"))
    T.check("not Haddad", not SCIDB.known("haddad_profile"))
end)
T.reply({"We're in."})
T.waitFor("relays", function() return T.phase() == "relays" end, 3)
T.waitFor("the briefing entry", function() return SCIDB._entries["broadcast_brief"] ~= nil end, 4)
T.step("the relays", function()
    T.check("accepted", T.flag("broadcast_accepted"))
    T.eq("objective", RT.objectives.broadcast, "Broadcast relays 0/3")
    for _, r in ipairs(M_b.RELAYS) do
        local s = relay(r.key)
        T.check(r.key .. ": a relay", s ~= nil and s:isValid())
        local x, y = s:getPosition()
        T.check(r.key .. ": where planned", math.abs(x - r.x * 1000) < 1 and math.abs(y - r.y * 1000) < 1)
        T.eq(r.key .. ": named", s:getCallSign(), r.cs)
        T.eq(r.key .. ": hostile", s:getFaction(), "Concord Hostile")
        T.check(r.key .. ": an enemy of the crew", s:isEnemy(T.P()))
        T.eq(r.key .. ": lasers at 20", s:getBeamWeaponDamage(0), M_b.BEAM_DAMAGE)
        T.eq(r.key .. ": six arcs", s:getBeamWeaponArc(5), 30)
        T.eq(r.key .. ": its guards", T.alive(T.st().guards[r.key]), #r.guards)
        T.check(r.key .. ": the Republic and the guards are enemies", T.st().kael_ship:isEnemy(T.st().guards[r.key][1]))
        T.eq(r.key .. ": the first guard", T.st().guards[r.key][1]:getTypeName(), r.guards[1][1])
        local inside = false
        for _, reg in ipairs(VERSE.REGIONS) do
            if reg.name == r.region then inside = ARC.dist(x, y, reg.x * 1000, reg.y * 1000) < reg.r * 1000 end
        end
        T.check(r.key .. ": inside " .. r.region, inside)
        T.check(r.key .. ": no patrol spawns by it", not PROX.spawnAllowedAt(x + 5000, y))
        T.check(r.key .. ": spawns allowed further out", PROX.spawnAllowedAt(x + (M_b.NO_SPAWN_U + 5) * 1000, y))
        for _, stn in ipairs(VERSE.STATIONS) do
            T.check(r.key .. ": clear of " .. stn.cs, ARC.dist(x, y, stn.x * 1000, stn.y * 1000) > 25000)
        end
    end
end)

-- ── Arbiter: hacked by hand, lasers off, uploaded ────────────────────────────
T.step("to the Arbiter relay", function() T.moveNear(relay("arbiter"), 3000) end)
T.talk(function() return relay("arbiter") end, {}, {name = "Broadcast Relay Arbiter"})
T.step("not hacked: access denied", function()
    T.check("denied", has(T.msg(), "Access denied."), T.msg())
    T.eq("denied: no replies", #T.replies(), 0)
    relay("arbiter"):setSystemHackedLevel("impulse", 0.8)   -- Relay's hack, by hand
end)
T.waitFor("hacked", function() return T.st().hacked.arbiter end, 3)
T.talk(function() return relay("arbiter") end, {"Disable defense lasers"}, {name = "Broadcast Relay Arbiter"})
T.step("lasers off", function()
    T.eq("lasers: off", relay("arbiter"):getBeamWeaponRange(0), 0)
    T.check("upload offered: wait", T.hasReply("Upload the broadcast and wait for broadcast initiation"))
    T.check("lasers: not offered again", not T.hasReply("Disable defense lasers"))
end)
T.reply({"Upload the broadcast and wait for broadcast initiation"})
T.step("arbiter uploaded", function()
    T.check("uploaded", T.flag("broadcast_up_arbiter"))
    T.check("uploaded: waits", has(T.msg(), "Waiting for broadcast initiation."), T.msg())
    T.eq("objective: 1/3", RT.objectives.broadcast, "Broadcast relays 1/3")
    local x, y = relay("arbiter"):getPosition()
    T.check("uploaded: patrols may spawn by it again", PROX.spawnAllowedAt(x + 5000, y))
    T.eq("still relays", T.phase(), "relays")
end)
T.closeComms()

-- ── A new session mid-run ────────────────────────────────────────────────────
T.step("next session", function()
    T.restart()
    T.eq("next session: the relays again", T.phase(), "relays")
    T.check("next session: arbiter still uploaded", T.flag("broadcast_up_arbiter"))
    T.check("next session: no guards at an uploaded relay", T.st().guards.arbiter == nil)
    T.eq("next session: its lasers off", relay("arbiter"):getBeamWeaponRange(0), 0)
    T.eq("next session: guards back at the others", T.alive(T.st().guards.marches), 1)
    T.check("next session: the station in its nebula", station() ~= nil)
end)

-- ── Marches (the GM's hack helper), then the Core initiates ──────────────────
T.step("hack the Marches", function()
    T.moveNear(relay("marches"), 3000)
    T.action("Hack Marches")
end)
T.waitFor("marches hacked", function() return T.st().hacked.marches end, 3)
T.talk(function() return relay("marches") end, {"Upload the broadcast and wait for broadcast initiation"}, {name = "Broadcast Relay Marches"})
T.step("marches uploaded", function()
    T.eq("objective: 2/3", RT.objectives.broadcast, "Broadcast relays 2/3")
    T.moveNear(relay("core"), 3000)
    T.action("Hack Core")
end)
T.waitFor("core hacked", function() return T.st().hacked.core end, 3)
T.talk(function() return relay("core") end, {}, {name = "Broadcast Relay Core"})
T.step("the third initiates", function()
    T.check("third: initiate", T.hasReply("Upload the broadcast and initiate the broadcast"))
    T.check("third: not wait", not T.hasReply("wait for broadcast initiation"))
end)
T.reply({"Upload the broadcast and initiate the broadcast"})
T.waitFor("aired", function() return T.status() == "done" end, 3)
T.step("on the air", function()
    T.eq("outcome", T.flag("broadcast_arc_done"), "aired")
    T.eq("strength: all three", T.flag("broadcast_strength"), 3)
    T.eq("objective: report", RT.objectives.broadcast, "Report to Rezkov")
    local s = station()
    T.check("base: the station moved", s ~= nil and s:isValid())
    local sx, sy = s:getPosition()
    T.check("base: about 10U from Port Vesper", math.abs(ARC.dist(sx, sy, 0, 0) - 10000) < 500, string.format("%.0f", ARC.dist(sx, sy, 0, 0)))
    T.eq("base: no nebula there", #T.st().nebulas, 0)
    T.check("base: Kael's ship came too", T.st().kael_ship and dist(T.st().kael_ship, s) < 3000)
    local e = T.st().escort
    T.eq("base: a Republic escort", e and e:getFaction(), "Concord Republic")
    for _, r in ipairs(M_b.RELAYS) do
        T.check(r.key .. ": no-spawn zone gone", PROX._no_spawn["broadcast_" .. r.key] == nil)
    end
end)
T.waitFor("news", function() return T.rumors("BROADCAST_DONE") == 1 end, 3)
T.waitFor("achievement: On Every Channel", function() return ACH.has("on_every_channel") end, 7)
T.closeComms()
T.dock(function() return station() end)
T.talk(function() return station() end, {}, {name = "Rezkov's station"})
T.step("reported", function()
    T.check("report: Rezkov", has(T.msg(), "It's on every channel in the Concord."), T.msg())
    T.check("reported", T.flag("broadcast_reported"))
    T.check("reported: no objective", RT.objectives.broadcast == nil)
end)
T.closeComms()
T.waitFor("the relays leave the board", function() return T.find("Broadcast Relay Core") == nil end, 125)

-- ── With Kael dead: Haddad ───────────────────────────────────────────────────
T.step("Kael dead", function()
    setEvidence(true, nil, "liberation", "meridian_destroyed", false)
    T.jump("meet")
    T.eq("Haddad: her courier", T.st().kael_ship:getCallSign(), "CWS Quiet Hours")
end)
T.dock(function() return station() end)
T.talk(function() return station() end, {"Lieutenant Commander?"}, {name = "Rezkov's station"})
T.step("Haddad's first line", function()
    T.check("Haddad: kept the files", has(T.msg(), "I kept Commander Kael's files."), T.msg())
    T.check("Haddad: her People entry", SCIDB.known("haddad_profile"))
end)
T.reply({"Go on.", "What do you need from us?"})
T.step("Haddad: the Meridian remark comes before the plan", function()
    T.check("Haddad: the Meridian", has(T.msg(), "I'm sorry about the Meridian."), T.msg())
end)
T.reply({"How?", "And then?", "Go on.", "We're in."})
T.waitFor("Haddad: relays", function() return T.phase() == "relays" end, 3)
T.closeComms()

-- ── GM states ────────────────────────────────────────────────────────────────
-- Repaired and undocked by force: the relays and guards shot the (indestructible) test ship's systems up
-- earlier, and the engine won't undock with impulse under 10%.
T.step("repair and undock", function()
    for _, sys in ipairs({"impulse", "maneuver", "warp", "jumpdrive", "frontshield", "rearshield",
                          "beamweapons", "missilesystem", "reactor"}) do
        pcall(function() T.P():setSystemHealth(sys, 1.0) end)
    end
    local dp = T.P().components.docking_port
    if dp then dp.state = "not_docking" end
end)
T.waitFor("undocked", function()
    local dp = T.P().components.docking_port
    return dp == nil or dp.state == "not_docking"
end, 5)
T.step("evidence back, near Hob's", function()
    setEvidence(true, true, "liberation", "data_delivered", true)
    T.moveNear("Hob's Landing", 3000)   -- so the hook waits (out past 10U, Thresh would hail at once)
end)
T.waitFor("near Hob's", function()
    return RT.dist(T.P(), T.find("Hob's Landing")) < M_b.CALL_U * 1000
end, 5)
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.check("GM hook: no station", T.find("Rezkov's station") == nil)
        T.eq("GM hook: still waiting near Hob's", T.phase(), "hook")
    end},
    {key = "meet", phase = "meet", check = function()
        T.check("GM meet: the station", station() ~= nil)
        T.check("GM meet: no relays", T.st().relays.arbiter == nil)
        T.restart()
        T.eq("next session: the meeting again", T.phase(), "meet")
    end},
    {key = "relays", phase = "relays", check = function()
        T.eq("GM relays: three", T.alive({relay("arbiter"), relay("marches"), relay("core")}), 3)
        T.check("GM relays: none uploaded", not T.flag("broadcast_up_arbiter"))
        T.check("GM relays: the briefing", T.flag("broadcast_accepted"))
    end},
    {key = "done_aired", done = true, check = function()
        T.eq("GM aired: strength", T.flag("broadcast_strength"), 3)
        T.check("GM aired: the forward base", station() ~= nil)
        T.restart()
        T.eq("next session: done", T.status(), "done")
    end},
})

T.deactivate({
    gone = {"Rezkov's station", "Broadcast Relay Arbiter"},
    check = function()
        T.check("disabled: no briefing", SCIDB._entries["broadcast_brief"] == nil)
        for _, r in ipairs(M_b.RELAYS) do
            T.check(r.key .. ": no no-spawn zone", PROX._no_spawn["broadcast_" .. r.key] == nil)
        end
    end,
})
