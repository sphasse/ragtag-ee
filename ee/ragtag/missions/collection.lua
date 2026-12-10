-- ee/ragtag/missions/collection.lua
-- The Collection: a one-off fight with the Concord (scenarios/sandbox/plan.md, "The finale", one-off 1,
-- the user's design, 2026-12-03). Calder's Reach has paid its taxes; a Concord collection crew is
-- coming to collect again, and it wants the Magpie too. The Concord warp-jams the whole area round the
-- Reach, so the crew cannot run: it fights one heavy and two lighter Concord ships, alone. Practice for
-- the long fight at the capital. GM guide: docs/GM_COLLECTION_MISSION.md
--
-- Structure: init -> hook -> jammed -> done ("defended" | "fled" | "lost")
--   hook     seed rumors at Independent ports (one sets the objective). Docking at Calder's Reach
--            springs it.
--   jammed   a warp jammer that cannot be destroyed covers JAM_U round the Reach, and Foreman
--            Ostrander hails with the bad news. ARRIVE_SECS later the collectors (HEAVY and LIGHT)
--            come in COME_IN_U from the Magpie, faster than it (SPEED_MULT x its top impulse), hail
--            ("Stand down and prepare to be collected") and attack it at once: the Magpie, not the
--            Reach. All destroyed: defended (PAY, Independent +REP). The Magpie more than FLED_U from
--            the Reach while they hunt it (a fallback: the jammer and their speed should not allow
--            it): fled. The Magpie lost: lost.

local M = {}
M.id             = "collection"
M.name           = "The Collection"
M.summary        = "A Concord collection crew comes for Calder's Reach, and for the Magpie, with the whole area warp "
    .. "jammed. The crew can't run: they fight one heavy Concord ship and two lighter ones, alone."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.UPGRADES_MIN = 1000    -- job tier 2: a ship that can take a fight
M.JAM_U        = 20      -- the jammer's reach round Calder's Reach (U)
M.ARRIVE_SECS  = 30      -- from the Foreman's hail to the collectors coming in
M.COME_IN_U    = 8       -- how far from the Magpie they come in
M.SPEED_MULT   = 1.4     -- their top impulse, times the Magpie's: they always catch it
M.FLED_U       = 25      -- the Magpie this far from the Reach while they hunt it: fled
M.PAY          = 2500
M.REP          = 150     -- Independent
M.HEAVY        = "Atlantis X23"
M.LIGHT        = {"Phobos T3", "Phobos T3"}
M.NAMES        = {"CNS Assessment", "CNS Levy", "CNS Arrears"}   -- the heavy first

local _REACH = "Calder's Reach"

function M.init_state()
    return {
        jammer     = nil,    -- the warp jammer over the Reach
        collectors = {},     -- the Concord collection crew (the heavy first)
        arrive_at  = nil,    -- when they come in (nil: in, or not yet sprung)
        hailed     = false,  -- the Foreman's hail got through
        next_hail  = 0,
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local function _active(phase)
    return MISSIONS.statusOf("collection") == "active" and (phase == nil or MISSIONS.phaseOf("collection") == phase)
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

local function _reach()
    local r = RT.find(_REACH)
    return RT.valid(r) and r or nil
end
M.reach = _reach

local function _finish(outcome)
    RT.flag("collection_arc_done", outcome)
    MISSIONS.phase("collection", "done")
end

-- ── The jammer ──────────────────────────────────────────────────────────────

local function _jam(st)
    if RT.valid(st.jammer) then return end
    local r = _reach()
    if not r then return end
    local x, y = r:getPosition()
    -- Over the Reach, covering JAM_U all round. Nothing to see or shoot (the user, 2026-12-03): no blip, no
    -- model, no collision, no hull, no name. Only the jamming stays (warp_jammer), and with it the faint
    -- range circle the engine draws for any jammer, which shows the crew where the jammed area ends.
    st.jammer = PROX.makeJammer(x, y, M.JAM_U)
    for _, c in ipairs({"radar_trace", "mesh_render", "physics", "hull", "callsign", "science_description"}) do
        pcall(function() st.jammer.components[c] = nil end)
    end
end

local function _unjam(st)
    ARC.kill(st.jammer)
    st.jammer = nil
end

-- ── The collectors ──────────────────────────────────────────────────────────

-- Where they come in: COME_IN_U from the Magpie, from the Arbiter Line's side (north-west).
local function _comeInAt(p)
    local px, py = p:getPosition()
    local a = math.atan(-42 - 18, -62 - (-29))   -- from the Reach towards the Arbiter Line's centre
    return px + math.cos(a) * M.COME_IN_U * U, py + math.sin(a) * M.COME_IN_U * U
end

function M.spawnCollectors(st)
    local p = ARC.player()
    if not p then return end
    local cx, cy = _comeInAt(p)
    local px, py = p:getPosition()
    local fwd = p:getImpulseMaxSpeed()
    local hulls = {M.HEAVY}
    for _, h in ipairs(M.LIGHT) do hulls[#hulls + 1] = h end
    st.collectors = {}
    for i, hull in ipairs(hulls) do
        local s = CpuShip():setTemplate(hull):setFaction("Concord Hostile")
        s:setCallSign(M.NAMES[i] or ("CNS Collector " .. i))
        local side = (i - 1) * 1200 * ((i % 2 == 0) and 1 or -1)
        s:setPosition(cx + side * 0.5, cy + side)
        s:setHeading((math.deg(math.atan(py - cy, px - cx)) + 90) % 360)
        s:setWarpDrive(false)
        pcall(function() s:setJumpDrive(false) end)
        -- Faster than the Magpie, always: there is no outrunning them.
        local own = s:getImpulseMaxSpeed()
        s:setImpulseMaxSpeed(math.max(own, math.ceil(fwd * M.SPEED_MULT)))
        s:setDescriptions("Concord collection ship.", i == 1
            and "Concord Treasury collection crew, lead ship. Here to collect from Calder's Reach, by force, and to collect you."
            or "Concord Treasury collection crew, escort.")
        s:setCommsScript(""):setCommsFunction(function()
            setCommsMessage('"You had your chance to stand down. Collection is in progress."')
        end)
        s:orderAttack(p)
        ARC.register(s)
        st.collectors[i] = s
    end
    st.arrive_at = nil
    local msg = p:getCallSign() .. ", we've been looking for you. Stand down and prepare to be collected."
    if not ARC.hail(st.collectors[1], msg) then ARC.log("[" .. M.NAMES[1] .. "] " .. msg, "#FF8080") end
    ARC.log(string.format("[Collection] Concord collectors inbound: %s and %d escorts. No warping out.", M.NAMES[1], #M.LIGHT), "#FFAA40")
    RT.setObjective("Fight the collectors", true, "collection")
end

-- ── The fight ───────────────────────────────────────────────────────────────

local _FOREMAN_HAIL = 'Foreman Bram Ostrander: "Bad news. The whole area is being warp jammed by the Concord, and '
    .. 'they\'ve got collectors on the way. We paid our taxes, every credit. They\'re coming to collect again, and '
    .. 'from what I hear on their channel, they\'re coming for you as well. Nobody\'s warping out of here. Get '
    .. 'your ship ready."'

local function _tickJammed(st, now)
    -- The Foreman's hail (retried while the crew's comms are busy).
    if not st.hailed and now >= (st.next_hail or 0) then
        st.next_hail = now + 3
        if ARC.hail(_reach(), _FOREMAN_HAIL) then st.hailed = true end
    end
    if st.arrive_at then
        if now >= st.arrive_at then M.spawnCollectors(st) end
        return
    end
    local alive = ARC.alive(st.collectors)
    local p = ARC.player()
    if #alive == 0 then
        ARC.once("collection_rewarded", function()
            RT.addCredits(M.PAY, "The Collection: the collectors seen off")
            RT.addReputation("Independent", M.REP, "The Collection: Calder's Reach defended")
        end)
        local msg = '"That\'s all three. The Reach\'s taxes are paid, and the Concord can come and argue about it." '
            .. 'Ostrander sounds like he\'s grinning. "' .. _cr(M.PAY) .. ' credits from the miners\' fund. We\'ll make that '
            .. 'back and more from the Concord ship scrap. They wanted that money to rebuild their fleet, but they\'re '
            .. 'getting spread so thin they\'ll think twice about coming around here again. Calder\'s Reach doesn\'t forget."'
        if not ARC.hail(_reach(), msg) then ARC.log("[Bram Ostrander] " .. msg, "#C0C0FF") end
        _finish("defended")
        return
    end
    -- Keep them on the Magpie (they are the Magpie's, not the Reach's).
    for _, s in ipairs(alive) do
        if p and s:getOrderTarget() ~= p then pcall(function() s:orderAttack(p) end) end
    end
    local r = _reach()
    if p and r and RT.dist(p, r) > M.FLED_U * U then
        ARC.log("[Collection] Out past the jammer, the collectors turn back for Calder's Reach. The Concord collects.", "#FF8080")
        _finish("fled")
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _LEAD = "Calder's Reach is having some tax collector problems and could use some muscle."
local _SEEDS = {
    "The miners at Calder's Reach paid their taxes. The Concord says they didn't.",
    "The Foreman at Calder's Reach is asking which crews can handle themselves against a Concord cutter.",
}

local function _seedRumors()
    RUMORS.removeCategory("COLLECTION_SEED")
    for _, text in ipairs(_SEEDS) do
        RUMORS.add({text = text, priority = 2, faction = "Independent", category = "COLLECTION_SEED"})
    end
    RUMORS.add({text = _LEAD, priority = 2, faction = "Independent", category = "COLLECTION_SEED",
        on_heard = function()
            if _active("hook") then RT.setObjective("Calder's Reach", false, "collection") end
        end})
end

-- The Magpie lost in the fight.
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _active("jammed") then return end
    _finish("lost")
end)

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("collection_brief", {
    want = function() return RT.flag("collection_sprung") end,
    title = "Calder's Reach: the collection",
    text = function()
        return table.concat({
            "WHAT HAPPENED",
            "Calder's Reach paid its taxes. A Concord collection crew came to collect again, by force, and for the ship that docked there too.",
            "",
            "THE JAMMER",
            "The Concord warp-jams " .. M.JAM_U .. "U round the Reach. No warping or jumping out: the collectors are faster at impulse.",
            "",
            "THE COLLECTORS",
            M.NAMES[1] .. " (" .. M.HEAVY .. ") and two escorts (" .. table.concat(M.LIGHT, ", ") .. "). They go for the ship, not the Reach.",
            "",
            "THE PAY",
            "Foreman Bram Ostrander: " .. _cr(M.PAY) .. " cr from the miners' fund if the collectors are seen off.",
        }, "\n")
    end,
    kv = {["Where"] = _REACH, ["Pay"] = _cr(M.PAY) .. " cr", ["Collectors"] = "3"},
})

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    ARC.kill(st.collectors); st.collectors = {}
    _unjam(st)
    st.arrive_at = nil
    PROX.resumeZone("the Arbiter Line")
    RUMORS.removeCategory("COLLECTION_SEED")
    RUMORS.removeCategory("COLLECTION_DONE")
    RT.clearObjective("collection")
end

function M.resolve(st)
    RUMORS.removeCategory("COLLECTION_SEED")
    RT.clearObjective("collection")
    _unjam(st)
    PROX.resumeZone("the Arbiter Line")
    if RT.flag("collection_arc_done") == "lost" then
        ARC.log("[Collection] With the Magpie gone, the Concord collected at Calder's Reach.", "#FF8080")
    end
    -- Collectors still flying go home.
    for _, s in ipairs(ARC.alive(st.collectors or {})) do
        local x, y = s:getPosition()
        pcall(function() s:orderFlyTowardsBlind(x - 40 * U, y - 40 * U) end)
    end
    RT.after(90, function()
        local cur = MISSIONS.stateOf("collection")
        if cur then ARC.kill(cur.collectors); cur.collectors = {} end
    end, "collection_cleanup")
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("collection_cleanup")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        -- A fight cut short by the session's end is sprung again when the crew next docks at the Reach.
        ARC.route("collection", {
            {"collection_arc_done", "done"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _seedRumors() end,
    update = function(st, delta, now)
        local p, r = ARC.player(), _reach()
        if p and r and p:isDocked(r) then MISSIONS.phase("collection", "jammed") end
    end,
    exit = function(st) RUMORS.removeCategory("COLLECTION_SEED") end,
}

M.phases.jammed = {
    enter = function(st)
        RT.flag("collection_sprung", true)
        ARC.meet("collection", "ostrander_profile", "Bram Ostrander")
        PROX.suspendZone("the Arbiter Line")
        _jam(st)
        st.collectors, st.hailed, st.next_hail = {}, false, 0
        st.arrive_at = getScenarioTime() + M.ARRIVE_SECS
        RT.setObjective("Collectors inbound", true, "collection")
        ARC.log(string.format("[Collection] Warp jammed: %dU round Calder's Reach. Concord collectors in about %d seconds.",
            M.JAM_U, M.ARRIVE_SECS), "#FFAA40")
    end,
    update = function(st, delta, now) _tickJammed(st, now) end,
}

-- ── Trigger: Rezkov over and a ship that can take a fight ───────────────────

M.triggers = {
    upgrades_min   = M.UPGRADES_MIN,
    not_flagged    = {"collection_arc_done"},
    requires       = function() return (RT.flag("rezkov_arc_done") or RT.flag("rezkov_declined")) and true or false end,
    requires_label = "Rezkov over (or declined)",
}

M.phase_order = {"init", "hook", "jammed"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"collection_"}

M.flags = {
    collection_sprung    = "docked at Calder's Reach: the jammer and the collectors (the briefing entry)",
    collection_rewarded  = "paid (once)",
    collection_arc_done  = 'outcome: "defended" (all three collectors destroyed) | "fled" (got away from the Reach) | "lost" (the Magpie lost)',
    ["collection_met_*"] = "Science DB profile met in this arc (ostrander), set by ARC.meet",
}
M.reads = {"rezkov_arc_done", "rezkov_declined"}

M.gm_state_fn = function()
    local st = MISSIONS.stateOf("collection") or {}
    local ph = MISSIONS.phaseOf("collection")
    if MISSIONS.statusOf("collection") == "done" then return "Complete (" .. tostring(RT.flag("collection_arc_done")) .. ")" end
    if ph == "jammed" then
        if st.arrive_at then return string.format("Collectors in %ds", math.max(0, math.ceil(st.arrive_at - getScenarioTime()))) end
        return string.format("Fighting: %d of 3 left", #ARC.alive(st.collectors or {}))
    end
    return ph or MISSIONS.statusOf("collection")
end

M.gm_reset = function(st, target)
    RT.cancelTimer("collection_cleanup")
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("collection", function(name) return false end)
end

M.completed = {
    hook = function(st)
        RT.flag("collection_sprung", true)
        ARC.meet("collection", "ostrander_profile", "Bram Ostrander")
    end,
}

local _jump = ARC.jumper("collection")

M.gm_states = {
    {key = "hook",   label = "→ Hook",   fn = _jump("hook")},
    {key = "jammed", label = "→ Jammed", fn = _jump("jammed")},
    {key = "done_defended", label = "→ Done: Defended", fn = _jump("done", function() RT.flag("collection_arc_done", "defended") end)},
    {key = "done_fled",     label = "→ Done: Fled",     fn = _jump("done", function() RT.flag("collection_arc_done", "fled") end)},
    {key = "done_lost",     label = "→ Done: Lost",     fn = _jump("done", function() RT.flag("collection_arc_done", "lost") end)},
}

M.gm_actions = {
    ARC.travel("Reach", {"hook", "jammed"}, _REACH),
    {label = "Collectors now", phases = {"jammed"}, fn = function(st)
        if st.arrive_at then st.arrive_at = getScenarioTime() end
    end},
    {label = "Kill collectors", phases = {"jammed"}, fn = function(st)
        ARC.kill(st.collectors)
    end},
}

if ACH and ACH.define then
    ACH.define{id = "not_collected", name = "Not Collected", category = "story", hidden = true,
        desc = "See off a Concord collection crew at Calder's Reach.",
        check = function(s) return RT.flag("collection_arc_done") == "defended" end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_collection_held",
     when = function() return RT.flag("collection_arc_done") == "defended" end,
     text = "A Concord collection crew came to Calder's Reach and didn't leave. Ostrander says the Reach's taxes are paid, and the Concord can come and argue about it."},
    {id = "aftermath_collection_collected",
     when = function() local d = RT.flag("collection_arc_done") return d == "fled" or d == "lost" end,
     text = "The Concord collected at Calder's Reach. Twice, the miners say. Ostrander's keeping the receipts."},
}

MISSIONS.register(M)
