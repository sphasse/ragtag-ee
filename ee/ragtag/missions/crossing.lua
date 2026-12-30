-- ee/ragtag/missions/crossing.lua
-- The Crossing: a short one-off job that shows off the space whales (WHALES, world/whales.lua). Dr. Ilse Marrow, a
-- naturalist at Halcyon Rest, has waited years for a leviathan crossing; the tallies say a pod is due. She charters the
-- crew to fly her instruments out to it: scan an adult and a calf, record two songs, and don't spook them. Only then,
-- with the readings in hand, a whaler comes for a calf (the user, 2026-12-21: the whaler after the survey goals).
-- GM guide: docs/GM_CROSSING_MISSION.md
--
-- Structure: init -> hook -> intercept -> survey -> whaler -> home -> done ("recorded" | "missed")
--   hook       a seed rumor at Independent ports; docked at Halcyon Rest, "[SPECIAL] The naturalist" (Marrow)
--   intercept  the pod (4 adults, 2 calves) comes out of a nebula patch east of Halcyon and swims west past the
--              meeting point toward Vesper Drift; the crew flies out to meet it
--   survey     within 10U of the pod: Science scans an adult and a calf; two songs recorded; a ship of the crew's
--              within 1.5U startles a whale (no bonus, and Marrow says so)
--   whaler     the survey done: a Shroud Raiders whaler (Bone Harvest) comes 10U out for a calf; destroyed, or driven
--              off (it runs at 30% hull)
--   home       dock at Halcyon Rest and hand over the readings: PAY, +BONUS with no startle and no whale lost,
--              Concord +REP for the whaler (reported); Records -> The Halcyon Crossing
--   missed     the pod gone past the far end before the survey was done, or the Magpie lost on the way

local M = {}
M.id             = "crossing"
M.name           = "The Crossing"
M.summary        = "A naturalist at Halcyon Rest charters the crew to survey a leviathan pod crossing the Drift: scan "
    .. "an adult and a calf and record their songs without spooking them. Then a whaler comes for a calf."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.PAY        = 400     -- for the readings
M.BONUS      = 200     -- no whale startled by the crew, none lost
M.REP        = 15      -- Concord, for reporting the whaler (destroyed or driven off)
M.BOARD_JOBS = 2       -- board jobs the crew has done before Marrow's charter comes up
M.SONGS      = 2       -- songs to record
M.SURVEY_U   = 10      -- within this of a whale of the pod, the survey starts (the songs' range)
M.ADULTS, M.CALVES, M.SPEED = 4, 2, 100   -- the pod; world units a second (0.1U/s)
-- In U: the pod comes out of the nebula patch east of Halcyon Rest (FROM), passes the meeting point west of it, clear
-- of the Shroud's nebulae (MEET), and swims on through Vesper Drift, about 6U from Port Vesper, to TO (gone there).
M.FROM = {60, -30}
M.MEET = {35, -20}
M.TO   = {-40, 10}
M.WHALER_U  = 10       -- the whaler comes this far from the pod
M.FLEE_AT   = 0.3      -- and runs at this much hull
-- The whaler (playtest 2026-12-22: it couldn't catch the whales, and ignored the crew until badly hurt). A stock
-- Adder MK5 flies 80, slower than the pod's 100 and far slower than a fleeing calf (2.5x the pod: 250), with 50 hull
-- and 30 shields. Now faster than a fleeing calf and three times as tough; the stock guns.
M.WHALER = {speed = 300, turn = 30, accel = 60, hull = 150, shields = 60}
-- It turns on the crew when the Magpie comes within AGGRO_U or hurts it (so the crew can draw it off the whales), and
-- goes back to the whales once the Magpie is DISENGAGE_U away.
M.AGGRO_U, M.DISENGAGE_U = 5, 12
M.WHALER_CS = "Bone Harvest"
M.ZONES = {"Halcyon Rest", "the Shroud"}   -- no Shroud Raider patrols while the pod is out (PROX.suspendZone)

local _HALCYON = "Halcyon Rest"
local _MARROW = "Dr. Ilse Marrow"

function M.init_state()
    return {
        pod = nil,            -- the migration (WHALES.migrate's pod)
        whaler = nil,         -- the whaler (the entity)
        whaler_fate = nil,    -- "destroyed" | "fled"
        whaler_on_crew = false, -- it has turned on the crew (the Magpie close, or it was hurt)
        whaler_hull = nil,    -- its hull last frame (a drop: it was hurt)
        scanned_adult = false,
        scanned_calf = false,
        songs = 0,
        song_from = 0,        -- WHALES.heard's length when the survey began
        startled = false,     -- a whale of the pod startled by the crew's ship
        lost = 0,             -- whales of the pod killed
        survey_t = nil,
    }
end

local _active, _st = ARC.accessors("crossing")

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

local function _sector(x, y)
    local ok, s = pcall(getSectorName, x, y)
    return ok and s or "?"
end

local function _say(text)
    local h = RT.find(_HALCYON)
    if not (h and ARC.hail(h, text, _MARROW)) then ARC.log("[" .. _MARROW .. "] " .. text, "#B0E8FF") end
end

-- ── The pod ─────────────────────────────────────────────────────────────────

local function _pod(st) return WHALES.podAlive(st.pod) end

-- The pod, made if there is none: from FROM, or (a GM jump into the survey) already at the meeting point.
local function _ensurePod(st, at_meet)
    if st.pod and #_pod(st) > 0 then return st.pod end
    local from = at_meet and {(M.MEET[1] + 3) * U, (M.MEET[2] - 1) * U} or {M.FROM[1] * U, M.FROM[2] * U}
    st.pod = WHALES.migrate{from = from, to = {M.TO[1] * U, M.TO[2] * U}, adults = M.ADULTS, calves = M.CALVES,
        speed = M.SPEED, label = "The Halcyon crossing"}
    for _, w in ipairs(st.pod.whales) do
        RT.onKill(w.body, function()
            local s = _st()
            if s and s.pod == st.pod and MISSIONS.statusOf("crossing") == "active" then s.lost = s.lost + 1 end
        end)
    end
    return st.pod
end

local function _nearestWhale(st, p)
    local best, bd
    local px, py = p:getPosition()
    for _, w in ipairs(_pod(st)) do
        local x, y = w.body:getPosition()
        local d = ARC.dist(px, py, x, y)
        if not bd or d < bd then best, bd = w, d end
    end
    return best, bd
end

local function _suspend() for _, z in ipairs(M.ZONES) do PROX.suspendZone(z) end end
local function _resume() for _, z in ipairs(M.ZONES) do PROX.resumeZone(z) end end

-- ── The survey ──────────────────────────────────────────────────────────────

local function _surveyText(st)
    -- (the side panel fits 20 characters: "Scans 1/2 songs 0/2")
    return string.format("Scans %d/2 songs %d/%d", (st.scanned_adult and 1 or 0) + (st.scanned_calf and 1 or 0),
        math.min(st.songs, M.SONGS), M.SONGS)
end

local function _surveyDone(st) return st.scanned_adult and st.scanned_calf and st.songs >= M.SONGS end

local function _tickSurvey(st)
    local p = ARC.player()
    if not p then return end
    local mine = {}
    for _, w in ipairs(_pod(st)) do
        mine[w.body] = true
        local ok, full = pcall(function() return w.body:isFullyScannedBy(p) end)
        if ok and full then
            if w.size < 10 and not st.scanned_calf then
                st.scanned_calf = true
                ARC.popup("science", "Calf scanned: the readings went to Dr. Marrow's instruments.")
            end
            if w.size >= 10 and not st.scanned_adult then
                st.scanned_adult = true
                ARC.popup("science", "Adult scanned: the readings went to Dr. Marrow's instruments.")
            end
        end
        if not st.startled and w.startled_by == p and (w.startled_at or 0) >= (st.survey_t or 0) then
            st.startled = true
            _say('"Too close! You\'ve spooked one, look at it go. Give them room, please: a unit and a half, no nearer. '
                .. 'That one\'s readings are worthless now."')
        end
    end
    local n = 0
    for i = st.song_from + 1, #WHALES.heard do
        if mine[WHALES.heard[i].whale] then n = n + 1 end
    end
    if n > st.songs then
        st.songs = n
        ARC.popup("science", string.format("Science sensors recorded a whale song (%d of %d).", math.min(n, M.SONGS),
            M.SONGS))
    end
    RT.setObjective(_surveyText(st), true, "crossing")
end

-- ── The whaler ──────────────────────────────────────────────────────────────

local function _whalerTarget(st)
    local adult
    for _, w in ipairs(_pod(st)) do
        if w.size < 10 then return w.body end
        adult = adult or w.body
    end
    return adult
end

local function _health(s)   -- hull and shields: a hit on the shields counts as being hurt
    local h = s:getHull()
    for i = 0, (s:getShieldCount() or 0) - 1 do h = h + (s:getShieldLevel(i) or 0) end
    return h
end

local function _spawnWhaler(st)
    if RT.valid(st.whaler) then return st.whaler end
    local p = ARC.player()
    local target = _whalerTarget(st)
    if not target then return nil end
    local tx, ty = target:getPosition()
    -- 10U from its quarry, on the side away from the crew.
    local a = math.random() * 2 * math.pi
    if p then
        local px, py = p:getPosition()
        a = math.atan(ty - py, tx - px) + (math.random() - 0.5)
    end
    local s = CpuShip():setTemplate("Adder MK5"):setFaction("Shroud Raiders")
    s:setPosition(tx + math.cos(a) * M.WHALER_U * U, ty + math.sin(a) * M.WHALER_U * U)
    ARC.register(s, M.WHALER_CS)
    s:setDescriptions("A gunship running dark.", "A Shroud Raiders gunship rigged for butchery: a harpoon gun, "
        .. "cutting gear, and refrigerated holds where its cargo bay should be. A whaler.")
    local W = M.WHALER
    s:setImpulseMaxSpeed(W.speed):setRotationMaxSpeed(W.turn):setAcceleration(W.accel)
    s:setHullMax(W.hull):setHull(W.hull)
    s:setShieldsMax(W.shields, W.shields):setShields(W.shields, W.shields)
    RT.orderAttack(s, target)
    st.whaler = s
    st.whaler_on_crew = false
    st.whaler_hull = _health(s)
    return s
end

-- The whaler turns on the crew (the Magpie close, or it was hurt), or goes back to the whales.
local function _whalerAim(st, s, p)
    local health = _health(s)
    local hurt = health < (st.whaler_hull or health) - 0.5   -- (shields recharging only ever raise it)
    st.whaler_hull = health
    local d = math.huge
    if p then
        local px, py = p:getPosition()
        local wx, wy = s:getPosition()
        d = ARC.dist(px, py, wx, wy)
    end
    if not st.whaler_on_crew and p and (d <= M.AGGRO_U * U or hurt) then
        st.whaler_on_crew = true
        RT.orderAttack(s, p)
        ARC.hail(s, '"You want to play, freighter? Fine. The fish can wait."', M.WHALER_CS)
    elseif st.whaler_on_crew and (not p or d > M.DISENGAGE_U * U) then
        st.whaler_on_crew = false
        local nt = _whalerTarget(st)
        if nt then RT.orderAttack(s, nt) end
    end
end

local function _whalerFlee(st, why)
    local s = st.whaler
    if not RT.valid(s) then return end
    st.whaler_fate = "fled"
    local x, y = s:getPosition()
    s:orderFlyTowards(x + 60 * U, y - 60 * U)
    ARC.hail(s, why or '"Not worth it. Not for six fish. You\'ll keep, freighter."', M.WHALER_CS)
    RT.after(60, function()
        local cur = _st()
        if cur and cur.whaler == s then ARC.kill(s); cur.whaler = nil end
    end, "crossing_whaler_gone")
end

local function _finish(outcome)
    RT.flag("crossing_arc_done", outcome)
    MISSIONS.phase("crossing", "done")
end

-- ── The naturalist ──────────────────────────────────────────────────────────

local function _about()
    setCommsMessage('"Leviathans. Space whales, the haulers call them. Now and then a pod comes up out of the Shroud and '
        .. 'crosses the Drift, whenever it pleases, and nobody has ever recorded one properly. I have the instruments. I don\'t have a '
        .. 'ship."\n\n"I need two scans, an adult and a calf, and two of their songs. Science handles the scans; the '
        .. 'songs carry about ' .. M.SURVEY_U .. 'U, so stay that close and listen. And please: no closer than a unit '
        .. 'and a half. Spook one and its readings are useless."')
end

local function _accept()
    RT.flag("crossing_accepted", true)
    MISSIONS.phase("crossing", "intercept")
    setCommsMessage('"Thank you. Thank you! My instruments are on your Science station already. They\'ll come out of the '
        .. 'fog east of here and swim west past ' .. _sector(M.MEET[1] * U, M.MEET[2] * U) .. ', toward Vesper. '
        .. 'Meet them there."')
end

local function _offer()
    ARC.meet("crossing", "marrow_profile", _MARROW)
    setCommsMessage('A woman in a cardigan over a flight suit is standing at the mess hall window with a pad of tally '
        .. 'marks. "You\'re the Magpie? I\'m Ilse Marrow. Twenty-two years of crossings in these tallies, and not a '
        .. 'pattern in any of them. But the Shroud\'s tones changed last night. A pod of leviathans is coming out, I\'d '
        .. 'stake my life on it."\n\n"Fly my instruments out to '
        .. 'them and bring the readings back. ' .. _cr(M.PAY) .. ' credits, and ' .. _cr(M.BONUS) .. ' more if you '
        .. 'don\'t frighten them and none come to harm."')
    addCommsReply("What do you need from us?", function()
        _about()
        addCommsReply("We'll fly you out.", _accept)
        addCommsReply("Not right now.", function() setCommsMessage('"They won\'t wait long. They never do."') end)
    end)
    addCommsReply("We'll fly you out.", _accept)
    addCommsReply("Not right now.", function() setCommsMessage('"They won\'t wait long. They never do."') end)
end

local function _readings()
    local st = _st()
    if not st then return end
    local clean = (not st.startled) and st.lost == 0
    if clean then RT.flag("crossing_clean", true) else RT.clearFlag("crossing_clean") end
    ARC.once("crossing_rewarded", function()
        RT.addCredits(M.PAY + (clean and M.BONUS or 0), "The Crossing: the leviathan readings")
        if st.whaler_fate then RT.addReputation("Concord", M.REP, "The Crossing: a whaler reported") end
    end)
    local msg
    if clean then
        msg = '"All of it. Adult, calf, two songs, and not one of them spooked." She is holding the readings up to the '
            .. 'light like they might fly away. "' .. _cr(M.PAY + M.BONUS) .. ' credits, and I\'ve reported that whaler '
            .. 'to anyone who\'ll listen. Twenty-two years. Thank you."'
    elseif st.lost > 0 then
        msg = '"We lost one." She looks at the readings for a long time. "It\'s still the first recording anyone has '
            .. 'made of a crossing. ' .. _cr(M.PAY) .. ' credits, as agreed. And I\'ll be reporting that whaler."'
    else
        msg = '"Most of it. The one you spooked will have to wait for the next crossing." She smiles anyway. "'
            .. _cr(M.PAY) .. ' credits. And I\'ve reported that whaler."'
    end
    setCommsMessage(msg)
    _finish("recorded")
    M._addReadings()   -- (after the outcome flag: its text reads crossing_clean)
end

local function _halcyonHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    if _active("hook") then addCommsReply("[SPECIAL] The naturalist", _offer) end
    if _active("home") then addCommsReply("[SPECIAL] Dr. Marrow: the readings", _readings) end
end

-- The Magpie lost on the way: the readings are lost with it.
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary then return end
    if _active("intercept") or _active("survey") or _active("whaler") or _active("home") then _finish("missed") end
end)

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _SEED = "There's a naturalist at Halcyon Rest who's been counting leviathan crossings for twenty years. "
    .. "She says the Shroud's tones have changed and a pod's coming out, and she's looking for a ship to take her out to it."

local function _seedRumors()
    RUMORS.removeCategory("CROSSING_SEED")
    if RT.flag("crossing_accepted") then return end
    RUMORS.add({text = _SEED, priority = 2, faction = "Independent", category = "CROSSING_SEED",
        on_heard = function()
            if _active("hook") then RT.setObjective(_HALCYON, false, "crossing") end
        end})
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    RT.cancelTimer("crossing_whaler_gone")
    WHALES.removePod(st.pod); st.pod = nil
    ARC.kill(st.whaler); st.whaler = nil
    RUMORS.removeCategory("CROSSING_SEED")
    RUMORS.removeCategory("CROSSING_DONE")
    RT.clearObjective("crossing")
    _resume()
end

function M.resolve(st)
    RUMORS.removeCategory("CROSSING_SEED")
    RT.clearObjective("crossing")
    _resume()
    -- The pod swims on to its far end (WHALES removes it there); a whaler still about leaves.
    if RT.valid(st.whaler) and st.whaler_fate ~= "fled" then _whalerFlee(st, '"Pickings are thin. We\'re gone."') end
    AFTERMATH.sync()
end

function M.on_cancel(st) _clearWorld(st) end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_HALCYON, _halcyonHook)
        ARC.route("crossing", {
            {"crossing_arc_done", "done"},
            {"crossing_accepted", "intercept"},   -- next session: the pod sets out again
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _seedRumors() end,
    exit = function(st) RUMORS.removeCategory("CROSSING_SEED") end,
}

M.phases.intercept = {
    enter = function(st)
        _suspend()
        _ensurePod(st)
        RT.setObjective("Meet the crossing", true, "crossing")
        ARC.log("[The Crossing] The pod is coming out of the nebula east of Halcyon Rest, swimming west. Meet it near "
            .. _sector(M.MEET[1] * U, M.MEET[2] * U) .. ".", "#B0E8FF")
    end,
    update = function(st, delta, now)
        if #_pod(st) == 0 then _finish("missed"); return end
        local p = ARC.player()
        if not p then return end
        local _, d = _nearestWhale(st, p)
        if d and d <= M.SURVEY_U * U then MISSIONS.phase("crossing", "survey") end
    end,
}

M.phases.survey = {
    enter = function(st)
        _suspend()
        _ensurePod(st, true)
        st.song_from = #WHALES.heard
        st.survey_t = getScenarioTime()
        _say('"There they are. Oh, look at them." A long pause on the channel. "Science: an adult and a calf, please. '
            .. 'Stay within ' .. M.SURVEY_U .. 'U for the songs, and keep a unit and a half off them."')
        RT.setObjective(_surveyText(st), true, "crossing")
    end,
    update = function(st, delta, now)
        if #_pod(st) == 0 then _finish("missed"); return end
        _tickSurvey(st)
        if _surveyDone(st) then MISSIONS.phase("crossing", "whaler") end
    end,
}

M.phases.whaler = {
    enter = function(st)
        _suspend()
        _ensurePod(st, true)
        _say('"That\'s everything. Everything! Bring it home and-- wait. What is that?"')
        local s = _spawnWhaler(st)
        if s then
            ARC.hail(s, '"Freighter. Those animals are spoken for. Oil, bone, the lot. Stand off and you can '
                .. 'watch, or don\'t, and we\'ll render you down with them."', M.WHALER_CS)
            ARC.popup("science", "Science sensors show a contact " .. M.WHALER_U .. "U out: " .. M.WHALER_CS
                .. ", a Shroud Raiders gunship. It's going for a calf.")
        end
        RT.setObjective("Stop the whaler", true, "crossing")
    end,
    update = function(st, delta, now)
        local s = st.whaler
        if st.whaler_fate == "fled" then MISSIONS.phase("crossing", "home"); return end
        if not RT.valid(s) then
            st.whaler_fate = "destroyed"
            MISSIONS.phase("crossing", "home")
            return
        end
        if s:getHull() <= s:getHullMax() * M.FLEE_AT then _whalerFlee(st); return end
        _whalerAim(st, s, ARC.player())
        -- Its quarry gone (dead, or off the end of the route): the next one, or it leaves.
        local t = s:getOrderTarget()   -- (false, not nil, when it has none)
        if not st.whaler_on_crew and not (t and RT.valid(t)) then
            local nt = _whalerTarget(st)
            if nt then RT.orderAttack(s, nt) else _whalerFlee(st, '"Nothing left worth taking."') end
        end
    end,
}

M.phases.home = {
    enter = function(st)
        _resume()
        local how = (st.whaler_fate == "destroyed") and "gone for good" or "running"
        _say('"The whaler\'s ' .. how .. '. Bring the readings home to Halcyon Rest. And thank you."')
        RT.setObjective("Readings to Halcyon", true, "crossing")
    end,
}

-- ── Trigger ─────────────────────────────────────────────────────────────────

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

M.triggers = {
    not_flagged  = {"crossing_arc_done"},
    custom       = function() return _jobsDone() >= M.BOARD_JOBS end,
    custom_label = function()
        return M.BOARD_JOBS .. " board jobs done  (now: " .. math.min(_jobsDone(), M.BOARD_JOBS) .. ")"
    end,
}

M.phase_order = {"init", "hook", "intercept", "survey", "whaler", "home"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"crossing_"}

M.flags = {
    crossing_accepted = "took Dr. Marrow's charter (the briefing entry; next session the pod sets out again)",
    crossing_clean    = "the readings came home with no whale startled and none lost (the bonus)",
    crossing_rewarded = "paid (once)",
    crossing_arc_done = 'outcome: "recorded" (the readings home) | "missed" (the pod gone first, or the Magpie lost)',
    ["crossing_met_*"] = "Science DB profile met, set by ARC.meet (Dr. Marrow)",
}

M.gm_detail = function(st, ph)
    local p = ARC.player()
    if ph == "intercept" and p then
        local _, d = _nearestWhale(st, p)
        return d and string.format("Pod %.0fU off", d / U) or "No pod"
    elseif ph == "survey" then
        return string.format("Scans %d/2, songs %d/%d%s", (st.scanned_adult and 1 or 0) + (st.scanned_calf and 1 or 0),
            math.min(st.songs, M.SONGS), M.SONGS, st.startled and ", spooked" or "")
    elseif ph == "whaler" and RT.valid(st.whaler) then
        return string.format("Whaler %d%% hull, %s", math.floor(st.whaler:getHull() / st.whaler:getHullMax() * 100),
            st.whaler_on_crew and "on the crew" or "on the whales")
    end
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("crossing", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("crossing_accepted", true) end,
    survey = function(st) st.scanned_adult, st.scanned_calf, st.songs = true, true, M.SONGS end,
    whaler = function(st) st.whaler_fate = "destroyed" end,
}

local _jump = ARC.jumper("crossing")

M.gm_states = {
    {key = "hook",      label = "→ Hook",      fn = _jump("hook")},
    {key = "intercept", label = "→ Intercept", fn = _jump("intercept")},
    {key = "survey",    label = "→ Survey",    fn = _jump("survey")},
    {key = "whaler",    label = "→ Whaler",    fn = _jump("whaler")},
    {key = "home",      label = "→ Home",      fn = _jump("home")},
    {key = "done_recorded", label = "→ Done: Recorded", fn = _jump("done", function() RT.flag("crossing_arc_done", "recorded") end)},
    {key = "done_missed",   label = "→ Done: Missed",   fn = _jump("done", function() RT.flag("crossing_arc_done", "missed") end)},
}

local function _firstWhale(st) local w = _pod(st)[1]; return w and w.body end

M.gm_actions = {
    ARC.travel("Halcyon", {"hook", "home"}, _HALCYON),
    ARC.travel("Pod", {"intercept", "survey", "whaler"}, function(st) return _firstWhale(st) end),
    {label = "Survey done", phases = {"survey"}, fn = function(st)
        st.scanned_adult, st.scanned_calf, st.songs = true, true, M.SONGS
    end},
    {label = "Whaler flees", phases = {"whaler"}, fn = function(st) _whalerFlee(st) end},
}

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("crossing_job", {want = function() return RT.flag("crossing_accepted") end,
    title = "The leviathan crossing",
    text = table.concat({
        "THE JOB",
        "Fly Dr. Ilse Marrow's instruments out to a pod of leviathans crossing the Drift, and bring the readings home to Halcyon Rest.",
        "",
        "THE SURVEY",
        "Science scans one adult and one calf. Stay within " .. M.SURVEY_U .. "U of the pod to record " .. M.SONGS .. " of their songs. "
            .. "Keep at least 1.5U off them: a whale that is startled spoils its readings.",
        "",
        "WHERE",
        "The pod comes out of the nebula east of Halcyon Rest and swims west, past " .. _sector(M.MEET[1] * U, M.MEET[2] * U) .. ", toward Vesper Drift.",
    }, "\n"),
    kv = {["Pay"] = _cr(M.PAY) .. " cr", ["Bonus"] = _cr(M.BONUS) .. " cr (no harm)", ["Client"] = _MARROW}})

local function _readingsText()
    local clean = RT.flag("crossing_clean")
    return table.concat({
        "THE FIRST RECORDED CROSSING",
        "Dr. Ilse Marrow's survey of a leviathan pod crossing from the Shroud toward Vesper Drift: " .. M.ADULTS
            .. " adults and " .. M.CALVES .. " calves, flown out by the Magpie.",
        "",
        "WHAT THE READINGS SHOW",
        "The calves swim close beside the adults and match their stroke. The songs carry further than anyone guessed, "
            .. "and two adults answered each other across the pod. Marrow believes the Deep Shroud's tones are pods "
            .. "calling to one another beyond the charts.",
        "",
        clean and "Not one whale was startled and none came to harm."
            or "Some readings were spoiled: a whale startled, or lost to a whaler, a Shroud Raiders gunship called the Bone Harvest.",
    }, "\n")
end

function M._addReadings()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("crossing_readings") then return end
    SCIDB.addEntryOnce("crossing_readings", "records", "The Halcyon Crossing", _readingsText(),
        {["Surveyed by"] = _MARROW, ["Pod"] = M.ADULTS .. " adults, " .. M.CALVES .. " calves"})
end

-- The Science DB follows the flags (SCIDB.sync at session start and after every GM jump).
if SCIDB and SCIDB.rule then
    SCIDB.rule("crossing_readings", {want = function() return RT.flag("crossing_arc_done") == "recorded" end,
        add = function() M._addReadings() end})
end

if ACH and ACH.define then
    ACH.define{id = "whale_song", name = "Whale Song", category = "story", hidden = true,
        desc = "Record a leviathan crossing without spooking a single whale or losing one.",
        check = function(s) return RT.flag("crossing_arc_done") == "recorded" and RT.flag("crossing_clean") == true end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_crossing_recorded",
     when = function() return RT.flag("crossing_arc_done") == "recorded" end,
     text = "That naturalist at Halcyon Rest got her recordings. They're playing leviathan songs in the mess hall now, "
         .. "and the old spacers have stopped arguing about whether they're real."},
}

MISSIONS.register(M)
