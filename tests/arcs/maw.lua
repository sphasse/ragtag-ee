-- The Maw: the gate (the Hob Works funded, then board jobs), the Works' hail and hook rumor, Marchetti's
-- three pages at Hob's Landing (the decoy probes fitted), the haul (Lullaby on the pad, the heart marked,
-- the arc's own field with its registries and the Kittiwake, the verse's Hollow and the Maw's patrols gone,
-- Lullaby's status from a distance), the tow and the release at the heart, the broadcast (docked start, the
-- countdown, every Hollow asleep at full strength), the samples, the wake (names, scanned for everyone), the
-- ending and its pay; a Hollow killed counting (and staying dead), "mercy" past the limit; Lullaby lost
-- (destroyed, or with the Magpie on the tow beam) and rebuilt for 5,000 cr; Sauvola's thanks after the List;
-- a new session in each phase; every GM state and "-> Inactive".
-- Not covered: sneaking by hand (the Hollow are made deaf: hunting is tests/core/hunt.lua), what the broadcast
-- and wake look like (the Maw Lab, scenario 66; tests/core/cure.lua), towing at speed (tests/arcs/icehaul.lua).

T.arc("maw")

local M_m = MISSIONS._registry.maw
local HX, HY = M_m.HEART.x, M_m.HEART.y
local c0, ind0, hear0

local function lull() return T.st().lullaby end
local function fieldCount() return T.alive(T.st().field) end
local function hollowInMaw()
    local mine, n = {}, 0
    for _, s in ipairs(T.st().field or {}) do mine[s] = true end
    for _, o in ipairs(getObjectsInRadius(HX, HY, M_m.MAW_R)) do
        if isObjectType(o, "CpuShip") and o:getFaction() == "Hollow" and not mine[o] then n = n + 1 end
    end
    return n
end
local function regOf(list, reg)
    for _, s in ipairs(list or {}) do if RT.valid(s) and HOLLOW.registryOf(s) == reg then return s end end
end

T.step("deaf Hollow for this test", function()
    hear0 = HUNT.cfg.hear_u
    HUNT.cfg.hear_u = 0.001
end)

-- ── The gate ─────────────────────────────────────────────────────────────────
T.step("the gate", function()
    RT.clearFlag("hob_arc_done")
    T.check("gate: closed before the Hob Works", not M_m.triggers.requires())
    RT.flag("hob_arc_done", "funded")
    T.check("gate: funded opens the prerequisite", M_m.triggers.requires())
    T.check("gate: the job count starts", T.flag("maw_jobs_base") ~= nil)
    T.check("gate: not before the jobs", not M_m.triggers.custom())
    local rec = RT.shipRecord()
    RT.flag("maw_jobs_base", (rec and rec.jobs_done or 0) - M_m.JOBS_AFTER_FUNDED)
    -- And not before a set of scans reported to Sauvola (unless the GM has disabled the List).
    local list_on = MISSIONS._enabled["list"]
    MISSIONS._enabled["list"] = true
    RT.clearFlag("list_paid")
    T.check("gate: not before a List report", not M_m.triggers.custom())
    T.check("gate: the criteria say so", M_m.triggers.custom_label():find("reported to Sauvola (The List)  (now: no)", 1, true) ~= nil,
        M_m.triggers.custom_label())
    RT.flag("list_paid", HOLLOW.POOL[1])
    T.check("gate: one report opens it", M_m.triggers.custom())
    RT.clearFlag("list_paid")
    MISSIONS._enabled["list"] = false
    T.check("gate: the List disabled waives it", M_m.triggers.custom())
    MISSIONS._enabled["list"] = list_on
    RT.flag("list_paid", HOLLOW.POOL[1])
end)
T.waitFor("gate: the arc starts on its own", function() return T.status() == "active" end, 3)

-- The food shortage (M.chatter): background talk from the start until the Pale Sun wakes.
T.step("the shortage: talked about while the Maw sleeps", function()
    T.eq("shortage: every line on the pool", T.rumors("MAW_CHATTER"), #M_m.chatter)
    local tier
    for _, r in ipairs(RUMORS._injected) do if r.category == "MAW_CHATTER" then tier = r.priority end end
    T.eq("shortage: background priority", tier, RUMORS.BACKGROUND_PRIORITY)
    T.check("shortage: not in the world's own pool", not (function()
        for _, t in ipairs(RUMORS.pool) do if t:find("stockpiling food", 1, true) then return true end end
        return false
    end)())
end)

-- ── Hook ─────────────────────────────────────────────────────────────────────
T.step("hook", function()
    T.jump("hook")
    T.eq("hook: phase", T.phase(), "hook")
    T.eq("hook: the rumor", T.rumors("MAW_HOOK"), 1)
    T.eq("hook: objective", RT.objectives.maw, "Hob's Landing")
end)
T.waitFor("hook: the Works' hail", function() return T.st().hailed end, 5)
T.dock("Hob's Landing")
T.talk("Hob's Landing", {"[SPECIAL] Lullaby is ready"})
T.step("Marchetti 1: Lullaby, towed to the heart", function()
    T.check("m1: a giant fist", T.msg():find("folded up like a giant fist", 1, true) ~= nil, T.msg())
    T.check("m1: the release zone, anywhere inside", T.msg():find("release zone: a dotted ring, 5U out", 1, true) ~= nil
        and T.msg():find("anywhere inside the ring", 1, true) ~= nil, T.msg())
end)
T.reply({"Go on."})
T.step("Marchetti 2: dock, sleep, samples, reversal", function()
    T.check("m2: the broadcast", T.msg():find("dock with her and start the broadcast", 1, true) ~= nil, T.msg())
    T.check("m2: three sleepers", T.msg():find("deep scan three of the sleepers", 1, true) ~= nil, T.msg())
end)
T.reply({"Go on."})
T.step("Marchetti hands over to Quill", function()
    T.check("m3: Quill's findings", T.msg():find("Quill has continued her research", 1, true) ~= nil, T.msg())
end)
T.reply({"Let's hear it."})
T.step("Quill 1: how they hunt, who they were", function()
    T.check("q1: EM", T.msg():find("electromagnetic", 1, true) ~= nil, T.msg())
    T.check("q1: colonists, farmers", T.msg():find("farmers", 1, true) ~= nil, T.msg())
end)
T.reply({"Go on."})
T.step("Quill 2: the ring, running quiet, the decoys", function()
    T.check("q2: the detection range on radar", T.msg():find("detection range", 1, true) ~= nil, T.msg())
    T.check("q2: eight decoy probes", T.msg():find("8 of them", 1, true) ~= nil, T.msg())
    T.check("q2: godspeed", T.msg():find("counting on you", 1, true) ~= nil, T.msg())
end)
T.reply({"We'll take her."})
T.step("haul", function()
    T.eq("haul: phase", T.phase(), "haul")
    T.check("haul: briefed", T.flag("maw_briefed"))
    T.eq("haul: eight probes", T.P():getMaxScanProbeCount(), 8)
    T.check("haul: decoys armed", HUNT.decoys)
    T.check("haul: Lullaby", RT.valid(lull()))
    T.check("haul: on the pad", RT.dist(lull(), T.find("Hob's Landing")) < 5000)
    T.check("haul: Relay finds it anywhere", lull().components.never_radar_blocked ~= nil)
    local bay = lull().components.docking_bay
    T.check("haul: no restock or repair at Lullaby", not bay.restock_probes and not bay.repair
        and not bay.charge_shields and not bay.share_energy and not bay.restock_missiles)
    T.eq("haul: objective", RT.objectives.maw, "Tow into the release zone")
    T.check("haul: the heart marked", CURE.heart.marker and CURE.heart.marker:isValid())
    T.eq("haul: named as the zone", CURE.heart.marker.components.callsign.callsign, "Release zone")
    T.check("haul: at the Maw's centre", math.abs(CURE.heart.x - HX) < 1 and math.abs(CURE.heart.y - HY) < 1)
    T.eq("haul: the field", fieldCount(), M_m.FIELD + 1)
    local k = regOf(T.st().field, "PSC-0417")
    T.check("haul: the Kittiwake among them", k ~= nil)
    T.eq("haul: every field ship has a registry", HOLLOW.registryOf(T.st().field[1]), HOLLOW.FIELD[1])
    -- The outer ring: the last FIELD_OUTER posted in the Maw's outer third; with the rest, about two and
    -- a half times as many out there as the 36-ship field alone put (about 8).
    local outer_reg, in_band, out_third = {}, 0, 0
    for i = M_m.FIELD - M_m.FIELD_OUTER + 1, M_m.FIELD do outer_reg[HOLLOW.FIELD[i]] = true end
    for s, post in pairs(T.st().posts) do
        local d = math.sqrt((post.x - HX) ^ 2 + (post.y - HY) ^ 2) / 1000
        if d >= M_m.OUTER_FROM_U then out_third = out_third + 1 end
        if outer_reg[HOLLOW.registryOf(s)] and d >= M_m.OUTER_FROM_U - 0.01 and d <= M_m.MAW_R / 1000 then
            in_band = in_band + 1
        end
    end
    T.eq("haul: the outer ring, all in the outer third", in_band, M_m.FIELD_OUTER)
    -- (The 36 put about 8 there at random: 15 leaves room for an unlucky draw.)
    T.check("haul: the outer third far fuller (was about 8)", out_third >= 15, out_third)
    T.eq("haul: no other Hollow in the Maw", hollowInMaw(), 0)
    T.check("haul: the Maw's patrols off", PROX._suspended_zones["the Maw"])
    T.check("haul: listening", next(HUNT.listeners) ~= nil)
    T.eq("haul: the broadcast reaches the Maw", CURE.cfg.max_u, M_m.BROADCAST_U)
end)
T.closeComms()
T.step("the Maw's rocks defused, the field clear of them", function()
    local rocks, live = 0, 0
    for _, o in ipairs(getObjectsInRadius(HX, HY, M_m.MAW_R)) do
        local c = o.components
        if c.spin and c.avoid_object and c.physics then rocks = rocks + 1 end
        if c.explode_on_touch then live = live + 1 end
    end
    T.check("rocks: the Maw has asteroids", rocks > 0, rocks)
    T.eq("rocks: none explode on touch", live, 0)
    local near = 0
    -- Where each was placed (st.posts), not where it is now: a field ship on patrol may pass within 1U of a rock
    -- before this step looks (a CI flake, 2026-12-16).
    for _, s in ipairs(T.st().field) do
        local post = T.st().posts[s]
        local x, y = post.x, post.y
        for _, o in ipairs(getObjectsInRadius(x, y, 1000)) do
            local c = o.components
            if c.spin and c.avoid_object and c.physics then near = near + 1 end
        end
    end
    T.eq("rocks: no field ship spawned on one", near, 0)
end)
T.wait(20)
T.step("twenty seconds of patrolling: nobody lost", function()
    T.eq("patrols: the whole field still there", fieldCount(), M_m.FIELD + 1)
end)
T.waitFor("haul: the briefing entry", function() return SCIDB._entries["maw_job"] ~= nil end, 4)
T.talk(lull, {})
T.step("Lullaby from a distance", function()
    T.check("far: how far short of the zone", T.msg():find("U short of the release zone", 1, true) ~= nil, T.msg())
    T.check("far: anywhere in the ring", T.msg():find("anywhere inside the release zone (the dotted 5U ring", 1, true) ~= nil, T.msg())
    T.check("far: no start", not T.hasReply("Start the broadcast"))
end)
T.closeComms()

-- ── The tow ──────────────────────────────────────────────────────────────────
T.step("take it in tow", function()
    T.action("Ship → Lullaby")
    T.moveNear(lull, 1200)
    TOW.press(T.P())
    T.check("tow: on the beam", T.st().towing)
    T.moveTo(HX + 2500, HY)
end)
T.wait(1)
T.step("release at the heart", function()
    T.check("tow: followed", RT.dist(lull(), T.P()) < 2000)
    TOW.press(T.P())
    T.check("release: off the beam", not T.st().towing)
    T.check("release: close enough", CURE.canRelease(lull()), CURE.heartDistance(lull()))
    T.eq("release: objective", RT.objectives.maw, "Dock with Lullaby")
    T.check("release: where it was left", T.flag("maw_lullaby_at") ~= nil)
end)
T.step("a Hollow killed", function()
    local s = T.st().field[2]
    local x, y = s:getPosition()
    applyDamageToEntity(s, 100000, {type = "kinetic", x = x, y = y, instigator = T.P()})
end)
T.wait(1)
T.step("it counts, and stays dead", function()
    T.eq("killed: one", M_m.killed(), 1)
    T.check("killed: its registry", T.flag("maw_dead") == HOLLOW.FIELD[2], tostring(T.flag("maw_dead")))
    T.restart()
    T.eq("next session: hauling", T.phase(), "haul")
    T.eq("next session: the field, less the dead", fieldCount(), M_m.FIELD)
    T.check("next session: Lullaby where it was left", CURE.canRelease(lull()))
    T.P():setMaxScanProbeCount(4)   -- as a new session's template would
    T.restart()
    T.eq("next session: the decoy capacity back", T.P():getMaxScanProbeCount(), 8)
end)
T.dock(lull)
T.talk(lull, {"Start the broadcast"})
T.step("broadcast", function()
    T.eq("broadcast: phase", T.phase(), "broadcast")
    T.check("broadcast: started", T.flag("maw_started"))
    T.check("broadcast: counting down", T.st().unfold_at ~= nil)
    T.check("broadcast: unfolding, she is heard", T.msg():find("they are all turning towards her", 1, true) ~= nil, T.msg())
    local listening, lured = 0, 0
    for ship, rec in pairs(HUNT.listeners) do
        if RT.valid(ship) and ship:getFaction() == "Hollow" then
            listening = listening + 1
            if rec.state == "lured" and rec.quarry == lull() and ship:getOrder() == "Fly towards (ignore all)" then
                lured = lured + 1
            end
        end
    end
    T.check("broadcast: there are Hollow awake", listening > 10, listening)
    T.eq("broadcast: every one of them converges on Lullaby, blind (not firing on her)", lured, listening)
    T.check("broadcast: unfolded, Lullaby can't be destroyed", not lull():getCanBeDestroyed())
    T.eq("broadcast: objective", RT.objectives.maw, "Stay near Lullaby")
    T.eq("broadcast: counted", T.st().drawn, listening)
    T.st().unfold_at = T.now()
end)
T.closeComms()
T.waitFor("broadcast: spreading", function() return CURE.state.beacon ~= nil end, 3)
T.step("full strength", function() T.action("Full strength") end)
T.waitFor("sample", function() return T.phase() == "sample" end, 5)
T.step("everything asleep", function()
    T.check("sample: full", T.flag("maw_full"))
    local awake = 0
    for _, s in ipairs(ARC.alive(T.st().field)) do if s:getFaction() == "Hollow" then awake = awake + 1 end end
    T.eq("sample: none awake", awake, 0)
    T.check("sample: Lullaby can't be hurt now", not lull():getCanBeDestroyed())
    T.check("sample: the EM readout gone", not HUNT.shown)
    T.eq("sample: objective", RT.objectives.maw, "Scan sleepers: 0/3")
end)
T.dock(lull)
T.talk(lull, {})
T.step("not yet", function()
    T.check("samples: asks for three", T.msg():find("deep scans of 3 sleeping ships", 1, true) ~= nil, T.msg())
    T.check("samples: no wake yet", not T.hasReply("Wake them"))
    T.action("Take samples")
end)
T.closeComms()
T.waitFor("samples taken", function() return RT.objectives.maw == "Dock: wake them" end, 3)
T.step("a new session at full strength", function()
    T.restart()
    T.eq("next session: sampling", T.phase(), "sample")
    T.check("next session: asleep again", CURE.progress() >= 1)
    T.action("Take samples")
    T.eq("next session: three samples", CURE.samples(), 3)
end)
T.wait(1)
T.step("samples hold", function()
    T.eq("samples: still three a second later", CURE.samples(), 3)
    T.check("samples: Lullaby", RT.valid(lull()))
end)
T.dock(lull)
T.talk(lull, {"Wake them"})
T.step("wake", function()
    T.eq("wake: phase", T.phase(), "wake")
    c0, ind0 = T.credits(), T.rep("Independent")
    T.action("Wake all now")
end)
T.closeComms()
T.waitFor("done", function() return T.status() == "done" end, 5)
T.step("the Pale Sun awake", function()
    T.eq("done: liberation", T.flag("maw_arc_done"), "liberation")
    T.eq("done: +1,000", T.credits() - c0, 1000)
    T.eq("done: Independent +500", T.rep("Independent") - ind0, 500)
    local k = regOf(T.st().field, "PSC-0417")
    T.check("done: the Kittiwake", k ~= nil)
    if k then
        T.eq("done: its name", k:getCallSign(), "Kittiwake")
        T.eq("done: Pale Sun", k:getFaction(), "Pale Sun")
        T.check("done: scanned for everyone", k:isFullyScannedByFaction("Concord"))
    end
    local named = 0
    for _, s in ipairs(ARC.alive(T.st().field)) do if not s:getCallSign():match("^PSC") then named = named + 1 end end
    T.eq("done: every one named", named, fieldCount())
    T.check("done: the Maw's patrols stay off", PROX._suspended_zones["the Maw"])
    T.check("done: no heart marker", CURE.heart.marker == nil)
    T.check("done: Lullaby stays", RT.valid(lull()))
end)
-- The news: the wake, the grain prices falling, the first barges (AFTERMATH syncs every second).
T.waitFor("done: the news", function() return T.rumors("MAW_DONE") == 3 end, 3)
T.waitFor("done: the shortage talk stops", function() return T.rumors("MAW_CHATTER") == 0 end, 3)
T.waitFor("done: the Maw's entry rewritten", function() return SCIDB._locked["maw_full"].rewritten ~= nil end, 4)
T.step("the Science DB after the wake", function()
    T.check("Hollow entry: rewritten", SCIDB._locked["hollow_true_nature"].rewritten ~= nil)
    T.eq("rewrite: the Hollow status key", SCIDB._locked["hollow_true_nature"].rewritten.kv["Status"], "Reversed: the Pale Sun awake")
    local announced = table.concat(SCIDB.announced or {}, " | ")
    T.check("rewrite: announced", announced:find("The Maw", 1, true) ~= nil, announced)
end)
T.waitFor("achievement: Lullaby", function() return ACH.has("lullaby") end, 7)

-- ── The celebration at Hob's ─────────────────────────────────────────────────
T.step("the Works call the crew in", function()
    T.eq("party: objective", RT.objectives.maw_party, "Hob's: celebrate")
    T.check("party: not paid yet", not T.flag("maw_celebrated"))
end)
T.dock("Hob's Landing")
T.talk("Hob's Landing", {"[SPECIAL] Celebrate with the Works"})
T.step("the party", function()
    T.check("party: Anton and Quill", T.msg():find("Marchetti", 1, true) ~= nil and T.msg():find("Quill", 1, true) ~= nil, T.msg())
    T.check("party: Lullaby stayed in the Maw; the people came back", T.msg():find("brought everyone back", 1, true) ~= nil
        and T.msg():find("unfolded", 1, true) == nil, T.msg())
    c0 = T.credits()
end)
T.reply({"Thank you. All of you."})
T.step("the change from Lullaby's budget", function()
    T.check("party: cheaper parts", T.msg():find("cheaper than we", 1, true) ~= nil, T.msg())
    T.check("party: the Rim sent parts (the Pale Sun was still the Maw then)",
        T.msg():find("Once the Rim started to hear what we were building", 1, true) ~= nil, T.msg())
    T.eq("party: +2,000", T.credits() - c0, 2000)
    T.check("party: once", T.flag("maw_celebrated"))
    T.check("party: objective gone", RT.objectives.maw_party == nil)
end)
T.closeComms()
T.talk("Hob's Landing", {})
T.step("only once", function()
    T.check("party: not offered again", not T.hasReply("[SPECIAL] Celebrate with the Works"), table.concat(T.replies(), " | "))
end)
T.closeComms()

-- ── Sauvola's thanks ─────────────────────────────────────────────────────────
T.dock("Lastchance Outpost")
T.step("the List found the Kittiwake, the Magpie at Lastchance", function() RT.flag("list_arc_done", "found") end)
T.wait(3)
T.step("not in the same visit", function()
    T.check("same visit: no thanks yet", not T.flag("maw_thanked"))
    T.moveTo(-300000, 300000)
end)
T.wait(3)
T.dock("Lastchance Outpost")
T.waitFor("Sauvola's thanks on the next docking", function() return T.flag("maw_thanked") end, 6)
T.step("tidy the List", function() RT.clearFlag("list_arc_done") end)

-- ── Mercy ────────────────────────────────────────────────────────────────────
T.step("mercy: too many killed", function()
    T.jump("wake")
    local dead = {}
    for i = 1, M_m.KILL_LIMIT + 1 do dead[i] = HOLLOW.FIELD[i] end
    RT.flag("maw_dead", table.concat(dead, ","))
    T.action("Wake all now")
end)
T.waitFor("mercy", function() return T.status() == "done" end, 5)
T.step("mercy outcome", function() T.eq("mercy: outcome", T.flag("maw_arc_done"), "mercy") end)

-- ── Sampling while it spreads ────────────────────────────────────────────────
T.step("sampling early: the broadcast starts", function()
    T.jump("broadcast")
    T.st().unfold_at = T.now()
end)
T.waitFor("early: spreading", function() return CURE.state.beacon ~= nil end, 3)
T.step("early: Lullaby asks for the scans at once", function()
    T.eq("early: objective", RT.objectives.maw, "Scan sleepers: 0/3")
    CURE.state.elapsed = CURE.cfg.secs * 0.5   -- half way out: plenty asleep
end)
T.waitFor("early: three asleep", function() return #(CURE.state.sleepers or {}) >= 3 end, 5)
local logged, real_log = {}, nil
T.step("early: one scan", function()
    T.eq("early: still spreading", T.phase(), "broadcast")
    real_log = ARC.log
    ARC.log = function(m, c) logged[#logged + 1] = m; return real_log(m, c) end
    local p = T.P()
    for _, s in ipairs(CURE.state.sleepers) do
        if RT.valid(s) then s:setScanStateByFaction(p:getFaction(), "fullscan"); break end
    end
end)
T.waitFor("early: counted", function() return RT.objectives.maw == "Scan sleepers: 1/3" end, 3)
T.step("early: the Relay line", function()
    T.check("early: logged 1/3", table.concat(logged, " | "):find("Sleeper scan received: 1/3", 1, true) ~= nil,
        table.concat(logged, " | "))
    T.action("Take samples")
end)
T.waitFor("early: enough", function() return T.st().told_samples end, 3)
T.step("early: wait for full strength", function()
    local all = table.concat(logged, " | ")
    T.check("early: logged 2/3 and 3/3", all:find("2/3", 1, true) ~= nil and all:find("3/3", 1, true) ~= nil, all)
    T.check("early: each once", select(2, all:gsub("1/3 samples", "")) == 1, all)
    ARC.log = real_log
    T.eq("early: objective", RT.objectives.maw, "Let it spread")
    T.action("Full strength")
end)
T.waitFor("early: sample phase", function() return T.phase() == "sample" end, 5)
T.step("early: straight to the wake", function()
    T.eq("early: objective", RT.objectives.maw, "Dock: wake them")
end)
T.dock(lull)
T.talk(lull, {})
T.step("early: the wake on offer", function() T.check("early: Wake them", T.hasReply("Wake them")) end)
T.closeComms()

-- ── Lullaby lost ─────────────────────────────────────────────────────────────
T.step("lost: destroyed", function()
    T.jump("haul")
    T.action("Lose Lullaby")
    T.eq("lost: back to the hook", T.phase(), "hook")
    T.check("lost: flagged", T.flag("maw_lost"))
    T.eq("lost: objective", RT.objectives.maw, "Rebuild Lullaby")
    T.eq("lost: the field stays", fieldCount(), M_m.FIELD + 1)
    T.check("lost: nobody listening", next(HUNT.listeners) == nil)
    local s = T.st().field[1]
    T.eq("lost: back to its post, blind", s:getOrder(), "Fly towards (ignore all)")
    T.check("lost: the Maw's patrols stay off", PROX._suspended_zones["the Maw"])
    T.eq("lost: no rumor again", T.rumors("MAW_HOOK"), 0)
    T.check("lost: no saved position", T.flag("maw_lullaby_at") == nil)
    RT.addCredits(-RT.credits(), "test: broke")
end)
T.dock("Hob's Landing")
T.talk("Hob's Landing", {"[SPECIAL] Rebuild Lullaby"})
T.step("rebuild: too poor", function()
    T.check("rebuild: the price", T.msg():find("5,000 credits", 1, true) ~= nil, T.msg())
    T.check("rebuild: no build when short", not T.hasReply("Build her again"))
    RT.addCredits(6000, "test: funds")
    c0 = T.credits()
end)
T.talk("Hob's Landing", {"[SPECIAL] Rebuild Lullaby", "Build her again"})
T.step("rebuilt", function()
    T.eq("rebuilt: -5,000", T.credits() - c0, -5000)
    T.eq("rebuilt: hauling", T.phase(), "haul")
    T.check("rebuilt: on the pad", RT.dist(lull(), T.find("Hob's Landing")) < 5000)
    T.check("rebuilt: counted", (T.flag("maw_rebuilt") or 0) >= 1)
    T.check("rebuilt: not lost", not T.flag("maw_lost"))
    T.eq("rebuilt: the same field", fieldCount(), M_m.FIELD + 1)
    T.check("rebuilt: listening again", next(HUNT.listeners) ~= nil)
end)
T.closeComms()
T.step("lost with the Magpie", function()
    T.undock()
    T.action("Ship → Lullaby")
    T.moveNear(lull, 1200)
    TOW.press(T.P())
    T.check("towing", T.st().towing)
    RT.emit("ship_lost", {ship = T.P():getCallSign(), primary = true, credits_lost = 0, credits = 0}, "high")
end)
T.wait(1)
T.step("gone with the ship", function()
    T.eq("ship lost: back to the hook", T.phase(), "hook")
    T.check("ship lost: flagged", T.flag("maw_lost"))
    T.check("ship lost: Lullaby gone", not RT.valid(lull()))
end)
T.step("lost mid-broadcast", function()
    T.jump("broadcast")
    T.st().unfold_at = T.now()
end)
T.waitFor("spreading", function() return CURE.state.beacon ~= nil end, 3)
T.step("lose it", function()
    T.action("Lose Lullaby")
    T.eq("mid-broadcast: back to the hook", T.phase(), "hook")
    T.check("mid-broadcast: the broadcast gone", CURE.state.beacon == nil)
    T.check("mid-broadcast: not started any more", not T.flag("maw_started"))
end)

-- ── GM states ────────────────────────────────────────────────────────────────
T.gmWalk({
    {key = "hook", phase = "hook", check = function()
        T.eq("GM hook: the rumor", T.rumors("MAW_HOOK"), 1)
        T.check("GM hook: no Lullaby", lull() == nil)
        T.eq("GM hook: no field", fieldCount(), 0)
    end},
    {key = "haul", phase = "haul", check = function()
        T.check("GM haul: Lullaby", RT.valid(lull()))
        T.eq("GM haul: the field", fieldCount(), M_m.FIELD + 1)
        T.action("Lullaby → heart")
        T.check("GM haul: Lullaby → heart", CURE.canRelease(lull()))
    end},
    {key = "broadcast", phase = "broadcast", check = function()
        T.check("GM broadcast: at the heart", CURE.canRelease(lull()))
        T.check("GM broadcast: counting down", T.st().unfold_at ~= nil)
    end},
    {key = "sample", phase = "sample", check = function()
        T.check("GM sample: full", CURE.progress() >= 1)
        T.check("GM sample: asleep", (CURE.state.slept or 0) >= M_m.FIELD)
    end},
    {key = "wake", phase = "wake", check = function()
        T.check("GM wake: waking", CURE.waking())
    end},
    {key = "done_liberation", done = true, check = function()
        T.eq("GM liberation: outcome", T.flag("maw_arc_done"), "liberation")
    end},
    {key = "done_mercy", done = true, check = function()
        T.eq("GM mercy: outcome", T.flag("maw_arc_done"), "mercy")
        -- A later session: the verse's Hollow are back; the arc wakes them, but not one killed in the run.
        local function hollow(reg, dx)
            local s = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(HX + dx, HY + 20000)
            s:orderIdle()
            return HOLLOW.dress(s, reg)
        end
        local alive, dead = hollow(HOLLOW.GARRISON[1], 0), hollow(HOLLOW.KITTIWAKE, 3000)
        RT.flag("maw_dead", HOLLOW.KITTIWAKE)
        T.restart()
        T.eq("next session: done", T.status(), "done")
        T.check("next session: the Maw stays quiet", PROX._suspended_zones["the Maw"])
        T.eq("next session: a garrison ship awake", alive:getFaction(), "Pale Sun")
        T.eq("next session: and named", alive:getCallSign(), HOLLOW.name(HOLLOW.GARRISON[1]))
        T.check("next session: one killed in the run stays gone", not dead:isValid())
        if alive:isValid() then alive:destroy() end
    end},
})

T.deactivate({
    check = function()
        T.check("inactive: no Lullaby", lull() == nil)
        T.eq("inactive: no field", fieldCount(), 0)
        T.check("inactive: no heart marker", CURE.heart.marker == nil)
        T.check("inactive: the Maw's patrols back", not PROX._suspended_zones["the Maw"])
        T.check("inactive: no briefing", SCIDB._entries["maw_job"] == nil)
        T.check("inactive: the Maw's entry back", SCIDB._locked["maw_full"].rewritten == nil)
        T.check("inactive: the Hollow's entry back", SCIDB._locked["hollow_true_nature"].rewritten == nil)
        HUNT.cfg.hear_u = hear0
    end,
})
