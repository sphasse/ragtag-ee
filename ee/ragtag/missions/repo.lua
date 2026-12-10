-- ee/ragtag/missions/repo.lua
-- Repo (the user's name; planned as "Customs Cutter"): the second one-off fight with the Concord
-- (scenarios/sandbox/plan.md, "The finale", one-off 2, chosen 2026-12-03). Concord customs have seized the Grey Heron, an Independent freighter, and
-- are towing her to Concord Station Arbiter with her crew held aboard the cutter. The crew must catch the
-- cutter, DISABLE it (not destroy it: those are Halcyon's people aboard) and BOARD it. A fight with restraint
-- (targeting systems, Relay's hacking) where the Collection was all-out. No jammer (the user, 2026-12-03):
-- having to board the cutter is what keeps the crew from running. GM guide: docs/GM_REPO_MISSION.md
--
-- Structure: init -> hook -> chase -> done ("freed" | "killed" | "seized" | "lost")
--   hook    seed rumors at Independent ports (one sets the objective). Docking at Halcyon Rest springs it:
--           the dockmaster hails a mayday.
--   chase   the cutter (CUTTER) tows the Grey Heron (a beam, the engine's orbit) towards Concord Station
--           Arbiter at TOW_SPEED, from START_U west of Halcyon; its escort (ESCORT) comes for the Magpie.
--           Within ENGAGE_U the cutter turns to fight; past DISENGAGE_U it tows on.
--           The cutter's impulse down (HACKED_AT hacked, or under HEALTH_AT): it surrenders, stops and can be
--           docked with; the escort stands down. Docked with it: the Heron's crew comes aboard the Magpie
--           and the tow is let go. Docked with the Heron: her crew back aboard, home to Halcyon: freed (PAY
--           from her crew, Independent +REP). The cutter destroyed before it is boarded: killed. Within
--           ARRIVE_U of Arbiter: seized. The Magpie lost (with or without them aboard): lost.

local M = {}
M.id             = "repo"
M.name           = "Repo"
M.summary        = "Concord customs are towing the Grey Heron to Arbiter with her crew locked aboard their cutter. "
    .. "Disable the cutter without destroying it, board it, and return the crew to their ship."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.UPGRADES_MIN = 1000     -- job tier 2, as the Collection
M.START_U      = 10       -- the cutter starts this far from Halcyon, towards Arbiter
M.TOW_SPEED    = 45       -- the cutter's impulse while towing (a stock Light Freighter does 60)
M.TOW_LENGTH   = 1.5      -- U the Grey Heron trails behind
M.ENGAGE_U     = 6        -- the Magpie this close: the cutter turns to fight
M.DISENGAGE_U  = 12       -- this far again: it tows on
M.ARRIVE_U     = 6        -- this close to Concord Station Arbiter: she is seized
M.HACKED_AT    = 0.90     -- the cutter disabled: impulse this hacked...
M.HEALTH_AT    = 0.15     -- ...or under this health
M.PAY          = 500      -- from the Heron's crew, out of their own pockets
M.HERON_SECS   = 300      -- freed, the Heron flies for Halcyon this long, then is gone
M.REP          = 150      -- Independent
M.CUTTER       = "Atlantis X23"
M.ESCORT       = "Phobos T3"
M.CUTTER_CS    = "CCS Due Diligence"
M.ESCORT_CS    = "CCS Fine Print"
M.FREIGHTER_CS = "Grey Heron"

local _HALCYON = "Halcyon Rest"
local _ARBITER = "Concord Station Arbiter"

function M.init_state()
    return {
        cutter    = nil,
        escort    = nil,
        freighter = nil,
        beam      = nil,     -- the tow beam (a beam effect)
        towing    = true,    -- the cutter still has her
        engaged   = false,   -- the cutter is fighting the Magpie
        disabled  = false,   -- its engines down: surrendered, waiting to be boarded
        rescued   = false,   -- boarded: the Heron's crew is aboard the Magpie
        asked     = false,   -- her captain's hail (dock with the Heron) got through
        next_ask  = 0,
        returned  = false,   -- docked with the Heron: her crew back aboard
        hailed    = false,   -- the dockmaster's mayday got through
        next_hail = 0,
        force_disable = false,
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local function _active(phase)
    return MISSIONS.statusOf("repo") == "active" and (phase == nil or MISSIONS.phaseOf("repo") == phase)
end

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

local function _station(cs)
    local s = RT.find(cs)
    return RT.valid(s) and s or nil
end

local function _finish(outcome)
    RT.flag("repo_arc_done", outcome)
    MISSIONS.phase("repo", "done")
end

-- Arbiter's position (world units), or its universe place.
local function _arbiterAt()
    local a = _station(_ARBITER)
    if a then return a:getPosition() end
    return -21 * U, -27 * U
end

-- ── The tow ─────────────────────────────────────────────────────────────────

local function _beamOn(st)
    if RT.valid(st.beam) or not (RT.valid(st.cutter) and RT.valid(st.freighter)) then return end
    local e = createEntity()
    local x, y = st.cutter:getPosition()
    e.components = {
        transform = {},
        beam_effect = {source = st.cutter, target = st.freighter, lifetime = 1.0, fade_speed = 0, fire_ring = false,
            beam_texture = TOW.BEAM_TEXTURE, beam_color = TOW.BEAM_COLOR},
    }
    e:setPosition(x, y)
    st.beam = e
end

local function _beamOff(st)
    if RT.valid(st.beam) then pcall(function() st.beam.components.beam_effect.fade_speed = TOW.BEAM_FADE end) end
    st.beam = nil
end

-- Let her go: off the line, adrift where she is (her crew comes back aboard from the Magpie).
local function _release(st)
    st.towing = false
    _beamOff(st)
    local f = st.freighter
    if RT.valid(f) then
        f.components.orbit = nil
        pcall(function() f:orderIdle() end)
    end
end

-- ── The cutter, its escort and the Grey Heron ───────────────────────────────

local _CUTTER_HAIL = "This is a Concord customs action. Stand off, or you will be seized with her."

function M.spawn(st)
    local h = _station(_HALCYON)
    local hx, hy = 42 * U, -23 * U
    if h then hx, hy = h:getPosition() end
    local ax, ay = _arbiterAt()
    local dx, dy = ax - hx, ay - hy
    local d = math.sqrt(dx * dx + dy * dy)
    local ux, uy = dx / d, dy / d
    local cx, cy = hx + ux * M.START_U * U, hy + uy * M.START_U * U
    local heading = (math.deg(math.atan(uy, ux)) + 90) % 360

    local c = CpuShip():setTemplate(M.CUTTER):setFaction("Concord Hostile"):setCallSign(M.CUTTER_CS)
    c:setPosition(cx, cy):setHeading(heading)
    c:setWarpDrive(false)
    pcall(function() c:setJumpDrive(false) end)
    c:setImpulseMaxSpeed(M.TOW_SPEED)
    c:setDescriptions("Concord customs cutter.", "Concord Customs Service cutter, towing a seized freighter. "
        .. "The freighter's crew is held aboard. Disable it (its impulse engines) and board it.")
    c:setCommsScript(""):setCommsFunction(function() setCommsMessage('"' .. _CUTTER_HAIL .. '"') end)
    c:orderFlyTowardsBlind(ax, ay)
    ARC.register(c)
    st.cutter = c

    local e = CpuShip():setTemplate(M.ESCORT):setFaction("Concord Hostile"):setCallSign(M.ESCORT_CS)
    e:setPosition(cx - uy * 1500, cy + ux * 1500):setHeading(heading)
    e:setWarpDrive(false)
    pcall(function() e:setJumpDrive(false) end)
    e:setDescriptions("Concord customs escort.", "Concord Customs Service escort.")
    e:setCommsScript(""):setCommsFunction(function() setCommsMessage('"Customs action in progress. Stand off."') end)
    local p = ARC.player()
    if p then e:orderAttack(p) else e:orderDefendTarget(c) end
    ARC.register(e)
    st.escort = e

    local f = CpuShip():setTemplate("Goods Freighter 3"):setFaction("Independent"):setCallSign(M.FREIGHTER_CS)
    f:setPosition(cx - ux * M.TOW_LENGTH * U, cy - uy * M.TOW_LENGTH * U):setHeading(heading)
    f:setCanBeDestroyed(false)   -- her crew is on the cutter: she is the prize, not a target
    f:setDescriptions("Independent freighter, under tow.", "The Grey Heron, out of Halcyon Rest. Seized by Concord customs; "
        .. "her crew is held aboard the cutter.")
    f:setCommsScript(""):setCommsFunction(function()
        if st.returned then
            setCommsMessage('"Grey Heron here. Thank you. We\'re going home."')
        elseif st.rescued then
            setCommsMessage("Nobody aboard answers: her crew is with you. Dock with her to bring them home.")
        else
            setCommsMessage("Nobody aboard answers: her crew is on the cutter.")
        end
    end)
    f:orderIdle()
    f.components.orbit = {target = c, center = {c:getPosition()}, distance = M.TOW_LENGTH * U, time = 0}
    ARC.register(f)
    st.freighter = f
    st.towing, st.engaged, st.disabled = true, false, false
    _beamOn(st)
end

-- Engines down: it surrenders, stops and can be docked with (as the Bounty's Long Odds). The tow stays
-- on until the crew boards and frees the Heron's people.
local function _disable(st)
    local c = st.cutter
    if st.disabled or not RT.valid(c) then return end
    st.disabled = true
    c:setImpulseMaxSpeed(0, 0)
    c:orderIdle()
    c:setFaction("Concord")   -- surrendered: nobody's enemy now, so it can be docked with
    pcall(function() c.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    ARC.hail(c, '"Engines down. All right, all right. We\'re not armed now. Come aboard and take them."')
    RT.setObjective("Board the cutter", true, "repo")
    ARC.log("[Repo] The cutter is dead in space and has surrendered. Dock with it to free the Grey Heron's crew.", "#FFCC80")
    -- The escort was sent to escort, not to die.
    if RT.valid(st.escort) then
        local ex, ey = st.escort:getPosition()
        st.escort:setFaction("Concord")
        pcall(function() st.escort:orderFlyTowardsBlind(ex - 40 * U, ey - 20 * U) end)
    end
end

-- Boarded the cutter: the Heron's crew comes aboard the Magpie, the tow is let go and she drifts, empty,
-- waiting for them. She can be docked with now.
local function _rescue(st)
    st.rescued = true
    _release(st)
    local f = st.freighter
    if RT.valid(f) then
        pcall(function() f.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    end
    ARC.hail(st.cutter, '"Take them. The tow\'s released. You\'ll answer for this."')
    RT.setObjective("Dock: the Grey Heron", true, "repo")
    ARC.log("[Repo] The Grey Heron's crew is aboard, shaken but whole. Dock with the Heron to put them back on their ship.", "#80FF80")
    st.asked, st.next_ask = false, 0   -- her captain asks to be taken to her (_tickChase, retried while comms are busy)
end

-- Her captain, from aboard the Magpie, on the Heron's channel (the user, 2026-12-03).
local _ASK = 'The Grey Heron\'s captain, patched through from your own deck: "That\'s our ship out there, drifting. '
    .. 'Bring us alongside her, would you? Dock with the Heron and we\'ll take her back ourselves."'

-- Docked with the Heron: her crew back aboard their own ship, home to Halcyon; they pay the crew themselves.
local function _return(st)
    st.returned = true
    local f = st.freighter
    if RT.valid(f) then
        local h = _station(_HALCYON)
        if h then pcall(function() f:orderDock(h) end) end
    end
    ARC.once("repo_rewarded", function()
        RT.addCredits(M.PAY, "Repo: the Grey Heron's crew")
        RT.addReputation("Independent", M.REP, "Repo: the Grey Heron freed")
    end)
    local msg = '"We\'re home. Well, nearly." The Grey Heron\'s captain wipes her eyes and laughs at herself. "It\'s not '
        .. 'much: ' .. _cr(M.PAY) .. ' credits, out of our own pockets. You didn\'t blow us up with that cutter, and that\'s '
        .. 'the part Halcyon will remember. Our name stays off their wall."'
    if not ARC.hail(f, msg) then ARC.log("[Grey Heron] " .. msg, "#C0C0FF") end
    _finish("freed")
end

-- ── The chase ───────────────────────────────────────────────────────────────

local _MAYDAY = 'Halcyon Rest\'s dockmaster, fast: "You\'re armed, you\'re here, and I need you now. Concord customs '
    .. 'just seized the Grey Heron ten minutes out of here: \'irregular manifest\'. They\'re towing her to Arbiter, and '
    .. 'they\'ve got her crew locked aboard their cutter. Catch them before Arbiter and stop that cutter. Its engines, '
    .. 'not its hull. Those are our people aboard. Blow it up and you kill them."'

local function _tickChase(st, now)
    if not st.hailed and now >= (st.next_hail or 0) then
        st.next_hail = now + 3
        if ARC.hail(_station(_HALCYON), _MAYDAY) then st.hailed = true end
    end
    local c, p = st.cutter, ARC.player()
    if st.rescued then
        -- Her crew is aboard the Magpie: take them back to the Heron. The cutter no longer matters.
        if not st.asked and now >= (st.next_ask or 0) then
            st.next_ask = now + 3
            if ARC.hail(st.freighter, _ASK) then st.asked = true end
        end
        if p and RT.valid(st.freighter) and p:isDocked(st.freighter) then _return(st) end
        return
    end
    if not RT.valid(c) then
        ARC.log("[Repo] The cutter is gone, and the Grey Heron's crew with it.", "#FF8080")
        _finish("killed")
        return
    end
    if st.disabled then
        -- Surrendered: waiting to be boarded.
        if p and p:isDocked(c) then _rescue(st) end
        return
    end
    if st.force_disable then st.force_disable = false; _disable(st); return end
    if ARC.systemDown(c, "impulse", M.HACKED_AT, M.HEALTH_AT) then _disable(st); return end
    local ax, ay = _arbiterAt()
    local cx, cy = c:getPosition()
    if ARC.dist(cx, cy, ax, ay) <= M.ARRIVE_U * U then
        ARC.log("[Repo] The cutter reached Arbiter. The Grey Heron and her crew are in Concord custody.", "#FF8080")
        _finish("seized")
        return
    end
    if p then
        local d = RT.dist(p, c)
        if not st.engaged and d <= M.ENGAGE_U * U then
            st.engaged = true
            c:orderAttack(p)
            ARC.hail(c, '"' .. _CUTTER_HAIL .. '"')
        elseif st.engaged and d > M.DISENGAGE_U * U then
            st.engaged = false
            c:orderFlyTowardsBlind(ax, ay)
        end
        if RT.valid(st.escort) and st.escort:getOrderTarget() ~= p then pcall(function() st.escort:orderAttack(p) end) end
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _LEAD = "Halcyon Rest has been picking up maydays off the lanes. Concord customs, they say, seizing freighters."
local _SEEDS = {
    "Concord customs have been seizing Border freighters for 'irregular manifests'. Crews and all.",
    "A Concord customs cutter's been working the lane between Halcyon and Arbiter. Tows them in and nobody hears from them.",
}

local function _seedRumors()
    RUMORS.removeCategory("REPO_SEED")
    for _, text in ipairs(_SEEDS) do
        RUMORS.add({text = text, priority = 2, faction = "Independent", category = "REPO_SEED"})
    end
    RUMORS.add({text = _LEAD, priority = 2, faction = "Independent", category = "REPO_SEED",
        on_heard = function()
            if _active("hook") then RT.setObjective("Halcyon Rest", false, "repo") end
        end})
end

-- The Magpie lost in the chase.
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _active("chase") then return end
    _finish("lost")
end)

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("repo_brief", {
    want = function() return RT.flag("repo_sprung") end,
    title = "Halcyon Rest: the Grey Heron",
    text = function()
        return table.concat({
            "THE JOB",
            "Concord customs seized the Grey Heron, out of Halcyon Rest, and are towing her to Concord Station Arbiter. "
                .. "Her crew is held aboard the cutter. Catch it before Arbiter and stop it.",
            "",
            "THE CUTTER",
            M.CUTTER_CS .. " (" .. M.CUTTER .. "), towing slowly, with an escort, " .. M.ESCORT_CS .. " (" .. M.ESCORT .. ").",
            "",
            "DISABLE, DON'T DESTROY, THEN BOARD",
            "Knock out its impulse engines (hack them, or shoot them out), then dock with it to take the Grey Heron's "
                .. "crew aboard, then dock with the Heron to put them back on their ship. Destroy the cutter before you "
                .. "board it and her crew dies with it.",
            "",
            "THE PAY",
            _cr(M.PAY) .. " cr from the Heron's crew, out of their own pockets.",
        }, "\n")
    end,
    kv = {["From"] = _HALCYON, ["To"] = _ARBITER, ["Pay"] = _cr(M.PAY) .. " cr"},
})

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    _beamOff(st)
    ARC.kill({st.cutter, st.escort, st.freighter})
    st.cutter, st.escort, st.freighter = nil, nil, nil
    PROX.resumeZone("the Arbiter Line")
    RUMORS.removeCategory("REPO_SEED")
    RUMORS.removeCategory("REPO_DONE")
    RT.clearObjective("repo")
end

function M.resolve(st)
    RUMORS.removeCategory("REPO_SEED")
    RT.clearObjective("repo")
    PROX.resumeZone("the Arbiter Line")
    local outcome = RT.flag("repo_arc_done")
    if outcome == "lost" then
        ARC.log("[Repo] With the Magpie gone, the cutter towed the Grey Heron into Arbiter.", "#FF8080")
    end
    if outcome ~= "freed" then _beamOff(st) end
    -- Whatever is still flying leaves the board after a while.
    -- The cutter and escort leave the board after a while; a freed Heron flies for her port for
    -- HERON_SECS first (the user, 2026-12-03), any other after the same while.
    local freed = outcome == "freed"
    RT.after(120, function()
        local cur = MISSIONS.stateOf("repo")
        if cur then
            _beamOff(cur)
            ARC.kill({cur.cutter, cur.escort})
            cur.cutter, cur.escort = nil, nil
            if not freed then ARC.kill(cur.freighter); cur.freighter = nil end
        end
    end, "repo_cleanup")
    if freed then
        RT.after(M.HERON_SECS, function()
            local cur = MISSIONS.stateOf("repo")
            if cur then ARC.kill(cur.freighter); cur.freighter = nil end
        end, "heron_home")
    end
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("repo_cleanup")
    RT.cancelTimer("repo_heron")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        -- A chase cut short by the session's end is sprung again when the crew next docks at Halcyon.
        ARC.route("repo", {
            {"repo_arc_done", "done"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _seedRumors() end,
    update = function(st, delta, now)
        local p, h = ARC.player(), _station(_HALCYON)
        if p and h and p:isDocked(h) then MISSIONS.phase("repo", "chase") end
    end,
    exit = function(st) RUMORS.removeCategory("REPO_SEED") end,
}

M.phases.chase = {
    enter = function(st)
        RT.flag("repo_sprung", true)
        PROX.suspendZone("the Arbiter Line")
        st.hailed, st.next_hail = false, 0
        M.spawn(st)
        RT.setObjective("Stop the cutter", true, "repo")
        ARC.log("[Repo] Mayday from Halcyon Rest: the Grey Heron seized, towed towards Arbiter. Disable the cutter: its engines, not its hull.", "#FFAA40")
    end,
    update = function(st, delta, now) _tickChase(st, now) end,
}

-- ── Trigger: Rezkov over and a ship that can take a fight ───────────────────

M.triggers = {
    upgrades_min   = M.UPGRADES_MIN,
    not_flagged    = {"repo_arc_done"},
    requires       = function() return (RT.flag("rezkov_arc_done") or RT.flag("rezkov_declined")) and true or false end,
    requires_label = "Rezkov over (or declined)",
}

M.phase_order = {"init", "hook", "chase"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"repo_"}

M.flags = {
    repo_sprung     = "docked at Halcyon Rest: the mayday and the chase (the briefing entry)",
    repo_rewarded   = "paid (once)",
    repo_arc_done   = 'outcome: "freed" (the cutter disabled and boarded, her crew returned to the Heron) | "killed" (the cutter destroyed, the crew with it) | "seized" (the cutter reached Arbiter) | "lost" (the Magpie lost)',
}
M.reads = {"rezkov_arc_done", "rezkov_declined"}

M.gm_state_fn = function()
    local st = MISSIONS.stateOf("repo") or {}
    local ph = MISSIONS.phaseOf("repo")
    if MISSIONS.statusOf("repo") == "done" then return "Complete (" .. tostring(RT.flag("repo_arc_done")) .. ")" end
    if ph == "chase" and RT.valid(st.cutter) then
        if st.rescued then return "Crew aboard: dock with the Heron" end
        if st.disabled then return "Cutter surrendered: board it" end
        local ax, ay = _arbiterAt()
        local cx, cy = st.cutter:getPosition()
        return string.format("%s, %.0fU from Arbiter", st.engaged and "Cutter fighting" or "Cutter towing",
            ARC.dist(cx, cy, ax, ay) / U)
    end
    return ph or MISSIONS.statusOf("repo")
end

M.gm_reset = function(st, target)
    RT.cancelTimer("repo_cleanup")
    RT.cancelTimer("heron_home")
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("repo", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("repo_sprung", true) end,
}

local _jump = ARC.jumper("repo")

M.gm_states = {
    {key = "hook",  label = "→ Hook",  fn = _jump("hook")},
    {key = "chase", label = "→ Chase", fn = _jump("chase")},
    {key = "done_freed",  label = "→ Done: Freed",  fn = _jump("done", function() RT.flag("repo_arc_done", "freed") end)},
    {key = "done_killed", label = "→ Done: Killed", fn = _jump("done", function() RT.flag("repo_arc_done", "killed") end)},
    {key = "done_seized", label = "→ Done: Seized", fn = _jump("done", function() RT.flag("repo_arc_done", "seized") end)},
    {key = "done_lost",   label = "→ Done: Lost",   fn = _jump("done", function() RT.flag("repo_arc_done", "lost") end)},
}

M.gm_actions = {
    ARC.travel("Halcyon", {"hook"}, _HALCYON),
    ARC.travel("Cutter", {"chase"}, function(st) return st.cutter end),
    ARC.travel("Heron", {"chase"}, function(st) return st.freighter end),
    {label = "Disable cutter", phases = {"chase"}, fn = function(st) st.force_disable = true end},
}

if ACH and ACH.define then
    ACH.define{id = "repossessed", name = "Repossessed", category = "story", hidden = true,
        desc = "Stop a Concord customs cutter without harming the crew it holds.",
        check = function(s) return RT.flag("repo_arc_done") == "freed" end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_repo_freed",
     when = function() return RT.flag("repo_arc_done") == "freed" end,
     text = "The Grey Heron came home to Halcyon with every one of her crew. Somebody stopped a Concord customs cutter dead and didn't scratch the people aboard."},
    {id = "aftermath_repo_killed",
     when = function() return RT.flag("repo_arc_done") == "killed" end,
     text = "Halcyon Rest put a new name on its wall: the Grey Heron's crew. They died aboard a Concord cutter. The Concord says pirates did it."},
    {id = "aftermath_repo_seized",
     when = function() local d = RT.flag("repo_arc_done") return d == "seized" or d == "lost" end,
     text = "The Grey Heron's in a Concord impound yard at Arbiter, and her crew in a Concord cell. Halcyon's still asking for them."},
}

MISSIONS.register(M)
