-- ee/ragtag/missions/ledger.lua
-- The Ledger Arc: carry the rogue accounting AI out of Concord space.
--
-- Trigger: Rezkov arc finished or declined, upgrade investment >= 800cr.
-- Structure: init -> hook -> meet -> relay_run -> carry -> done   (GM guide: docs/GM_LEDGER_MISSION.md)
--
--   hook       vague rumors send the crew to Dustmote; Thresh says the big guy wants to see them
--   meet       Rezkov's station is back in the nebula; docking gets the real briefing
--   relay_run  three AI fragments parked near Valcourt, Ostia and Waypoint Galen (fly into them)
--   carry      the assembled AI drains 3 energy/s; 60 s later a Concord Audit Service fleet
--              spawns ahead of the ship. Energy at zero kills the AI (lost). Dock at Rezkov's
--              station to deliver (full).
--
-- RT.flag keys (prefix "ledger_"):
--   thresh        Thresh passed on the meeting request (go to Rezkov)
--   accepted      Rezkov's briefing accepted
--   frag_1..3     fragment recovered
--   arc_done      "full" | "lost"
--   lost_reason   "power" | "surrender" | "destroyed" (the ship died carrying it) | "ejected"
--   evidence      true when the ledger reached Rezkov (Maw finale input)
--   rewarded      pay-once guard for resolve
-- Reads: rezkov_ai_planted (crew planted the AI at Galen), SCIDB.known("rezkov_profile").
-- Science DB: ledger_met_thresh / ledger_met_rezkov (profiles), ledger_findings (rule below).

require("ragtag/missions/ledger/audit.lua")   -- AUDIT: the carry and the audit stop (also the Audit Lab)

local M = {}
M.id             = "ledger"
M.name           = "Ledger Arc"
M.summary        = "The program from the Galen hack found a twenty-year Concord account paying for the Maw, then split "
    .. "into three fragments inside Concord space. Rezkov wants the crew to carry them out."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

-- Board jobs the primary ship must finish after the Rezkov arc ends before Thresh comes looking
-- (playtest: the Rezkov arc ends at Dustmote, and the hook was on offer right there).
M.JOBS_AFTER_REZKOV = 2

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

-- Is the Rezkov arc over? Also keeps the job count's starting point (ledger_jobs_base): noted the
-- first time Rezkov is seen over, forgotten if the GM rewinds it. Done here because the engine
-- checks `requires` every frame (MISSIONS update), whatever the other triggers say; the custom
-- trigger below only runs once upgrades_min and not_flagged hold, so noting the count there
-- started it only when the crew reached 800 cr of upgrades (playtest: jobs done before that
-- did not count, and the hook did not come).
local function _rezkovOver()
    local over = (RT.flag("rezkov_arc_done") or RT.flag("rezkov_declined")) and true or false
    if not RT.campaign then return over end
    local base = RT.flag("ledger_jobs_base")
    if over and base == nil then
        RT.flag("ledger_jobs_base", _jobsDone())
    elseif not over and base ~= nil then
        RT.clearFlag("ledger_jobs_base")
    end
    return over
end

M.triggers = {
    upgrades_min = 800,
    not_flagged  = {"ledger_arc_done"},
    -- The AI was planted at Galen in the Rezkov arc; a crew that declined Rezkov hears that
    -- someone else planted it.
    requires       = _rezkovOver,
    requires_label = "Rezkov arc finished or declined",
    -- Then some breathing room: M.JOBS_AFTER_REZKOV board jobs by the primary ship since the
    -- Rezkov arc ended (counted from ledger_jobs_base, see _rezkovOver).
    custom = function()
        if not _rezkovOver() then return false end
        return _jobsDone() - (RT.flag("ledger_jobs_base") or _jobsDone()) >= M.JOBS_AFTER_REZKOV
    end,
    -- With the count so far (0, 1, ... up to "N+"; 0 until the Rezkov arc is over).
    custom_label = function()
        local base = RT.flag("ledger_jobs_base")
        local n = base ~= nil and math.max(0, _jobsDone() - base) or 0
        local now = n >= M.JOBS_AFTER_REZKOV and (M.JOBS_AFTER_REZKOV .. "+") or tostring(n)
        return M.JOBS_AFTER_REZKOV .. " board jobs done by the primary ship since the Rezkov arc ended  (now: " .. now .. ")"
    end,
}

M.phase_order = {"init", "hook", "meet", "relay_run", "carry"}

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
-- The carry (the AI's power drain and the Concord Audit Service stop) is AUDIT, in ledger/audit.lua,
-- shared with the Audit Lab (scenario 64); its tuning is there. Aliases the tests read:
M.AUDIT_TIMEOUT = AUDIT.TIMEOUT
M.MAX_STALLS    = AUDIT.MAX_STALLS
M.EJECT_CONFIRM = AUDIT.EJECT_CONFIRM

-- Rezkov's station (same place as the Rezkov arc, verse ~(115, -72)) and its nebula.
local _RWX, _RWY = 115000, -72000
local _NEBULA_POS = {
    {112000, -69000}, {116000, -68000}, {120000, -70000}, {121000, -74000},
    {119000, -78000}, {114000, -78000}, {110000, -74000},
}

-- The three fragments, deep in Concord space.
local _FRAGS = {
    {n = 1, x = -172000, y =  -70000, where = "near Valcourt"},
    {n = 2, x = -128000, y = -120000, where = "near Ostia"},
    {n = 3, x =  -80000, y =  -62000, where = "near Waypoint Galen"},
}

function M.init_state()
    return {
        station   = nil,   -- Rezkov's station
        nebulas   = {},
        frags     = {},    -- n -> Artifact
        cells     = {},    -- n -> SupplyDrop: the emergency power cell near each fragment
        cells_taken = {},  -- n -> true once picked up (this session)
        fleet     = {},    -- audit fleet ships
        fleet_due = nil,   -- scenario time the fleet arrives
        audit     = nil,   -- the stop (see "Concord Audit Service fleet")
        fleet_spawned = false,
        jammers   = {},    -- audit fleet combat jammers (PROX.tickCombatJammers)
        drain_on  = false,
        warned    = {},
    }
end

-- ── Helpers ─────────────────────────────────────────────────────────────────

local function _fragCount()
    local n = 0
    for i = 1, #_FRAGS do if RT.flag("ledger_frag_" .. i) then n = n + 1 end end
    return n
end

local function _fragList()
    local lines = {}
    for _, f in ipairs(_FRAGS) do
        lines[#lines + 1] = string.format("- Fragment %d: grid %s, %s", f.n, JOBS.gridRef(f.x, f.y), f.where)
    end
    return table.concat(lines, "\n")
end

local function _relayObjective()
    RT.setObjective(string.format("AI fragments %d/3", _fragCount()), true, "ledger")
end

local function _unlockLedger(quiet)
    if not (SCIDB and SCIDB.lockState) or SCIDB.lockState("ledger_findings") ~= "locked" then return end
    if quiet then
        SCIDB.quietly(SCIDB.unlock, "ledger_findings")
    else
        ARC.log("[Science] The Containment Ledger indexed.", "#00CCAA")   -- SCIDB announces the entry
        SCIDB.unlock("ledger_findings")
    end
end

-- ── Rezkov's station ────────────────────────────────────────────────────────

local _stationComms   -- forward

local function _spawnStation(st)
    if RT.valid(st.station) then return end
    for _, pos in ipairs(_NEBULA_POS) do
        st.nebulas[#st.nebulas + 1] = Nebula():setPosition(pos[1], pos[2])
    end
    local wp = CpuShip():setTemplate("Defense platform"):setFaction("Unknown")
    wp:setCallSign("Rezkov's station")
    wp:setPosition(_RWX, _RWY)
    wp:setCanBeDestroyed(false)
    wp:orderIdle()
    wp:setRotationMaxSpeed(0):setSpin(6)
    wp:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _stationComms(src, tgt) end,
        "[Rezkov's station] No response on this frequency."))
    ARC.register(wp)
    st.station = wp
end

local function _despawnStation(st)
    for _, n in ipairs(st.nebulas or {}) do
        if n and n:isValid() then n:destroy() end
    end
    st.nebulas = {}
    if RT.valid(st.station) then
        st.station:setCanBeDestroyed(true)
        st.station:destroy()
    end
    st.station = nil
    RT.named["Rezkov's station"] = nil
end

-- ── Fragments ───────────────────────────────────────────────────────────────

local function _onFragment(n)
    if RT.flag("ledger_frag_" .. n) then return end
    RT.flag("ledger_frag_" .. n, true)
    local st = MISSIONS.stateOf("ledger")
    if st then st.frags[n] = nil end
    local got = _fragCount()
    ARC.log(string.format("[Ledger Arc] AI fragment %d recovered (%d/3).", n, got), "#80FF80")
    if got >= 3 then
        if MISSIONS.statusOf("ledger") == "active" and MISSIONS.phaseOf("ledger") == "relay_run" then
            MISSIONS.phase("ledger", "carry")
        end
    else
        _relayObjective()
    end
end

local function _spawnFrags(st)
    for _, f in ipairs(_FRAGS) do
        if not RT.flag("ledger_frag_" .. f.n) and not RT.valid(st.frags[f.n]) then
            local n = f.n
            local a = Artifact():setPosition(f.x, f.y):allowPickup(true)
            a:setCallSign("Data core")
            a:setDescriptions("Small object, cold.",
                "Encrypted data core, powered down to a trickle. The handshake matches the key Rezkov gave us. Fly into it to take it aboard.")
            a:setScanningParameters(1, 2)
            a:onPickUp(function() _onFragment(n) end)
            st.frags[n] = a
        end
    end
end

local function _despawnFrags(st)
    ARC.kill(st.frags)
    st.frags = {}
end

-- An emergency power cell near each fragment (a SupplyDrop): flying into it refills the ship's
-- energy to full. One per fragment, once per session; they stay out through the carry (the
-- drain starts at the last fragment) and go when the arc ends or is reset.
local _CELL_OFFSET = {2000, 1500}   -- world units from the fragment
local function _spawnCells(st)
    st.cells, st.cells_taken = st.cells or {}, st.cells_taken or {}
    for _, f in ipairs(_FRAGS) do
        local n = f.n
        if not st.cells_taken[n] and not RT.valid(st.cells[n]) then
            local c = SupplyDrop():setFaction("Independent"):setPosition(f.x + _CELL_OFFSET[1], f.y + _CELL_OFFSET[2])
            c:setCallSign("Power cell")
            c:setDescriptions("Small object, warm.",
                "Concord emergency power cell, still charged. Fly into it to tap it: it will fill the reactor.")
            c:setScanningParameters(1, 1)
            c:onPickUp(function(_, ship)
                st.cells_taken[n] = true
                st.cells[n] = nil
                if RT.valid(ship) then   -- (a launch carries it home to the ship: RT.toHold)
                    RT.toHold(ship, "an emergency power cell", function(s)
                        s:setEnergyLevel(s:getMaxEnergy())
                        pcall(function() s:addToShipLog("[Engineering] Emergency power cell tapped. Reactor at 100%.", "#80FF80") end)
                    end)
                end
            end)
            st.cells[n] = c
        end
    end
end

local function _despawnCells(st)
    ARC.kill(st.cells)
    st.cells = {}
end

-- The other ways to lose the AI while carrying it (power, eject, the ship destroyed); all end in
-- the "lost" state. The audit has nothing left to collect: it stands down at once.
local function _loseAI(st, reason, ...)
    AUDIT.drainOff(st)
    AUDIT.standDown(st)
    RT.flag("ledger_lost_reason", reason)
    RT.flag("ledger_arc_done", "lost")
    for _, line in ipairs({...}) do ARC.log(line, "#FF8080") end
    MISSIONS.phase("ledger", "done")
end

local function _carrying()
    return MISSIONS.statusOf("ledger") == "active" and MISSIONS.phaseOf("ledger") == "carry"
end

-- How the carry ends, for AUDIT (ledger/audit.lua).
local _HOOKS = {
    active = _carrying,
    surrender = function()
        RT.flag("ledger_lost_reason", "surrender")
        RT.flag("ledger_arc_done", "lost")
        ARC.log("[Ledger Arc] Data transmitted to the Concord Audit Service. The AI is gone.", "#FF8080")
        MISSIONS.phase("ledger", "done")
    end,
    lost = function(reason, ...)
        local st = MISSIONS.stateOf("ledger")
        if st then _loseAI(st, reason, ...) end
    end,
    objective = function(text) RT.setObjective(text, true, "ledger") end,
}

-- What the Engineering button does (tests press it): one press arms, a second within
-- EJECT_CONFIRM seconds ejects the AI.
M.ejectPressed = function()
    local st = MISSIONS.stateOf("ledger")
    if st then AUDIT.eject(st, _HOOKS) end
end

-- The arc ship destroyed with the AI aboard: the AI dies with it. Heard on the event bus
-- (RT.chargeLoss), which also runs when the crew's only ship is lost and the session ends.
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _carrying() then return end
    local st = MISSIONS.stateOf("ledger")
    if st then
        _loseAI(st, "destroyed", "[Ledger Arc] The ship is gone, and the AI with it.")
    end
end)

-- ── Comms ───────────────────────────────────────────────────────────────────

local function _briefingText()
    local opener
    if RT.flag("rezkov_ai_planted") or RT.flag("rezkov_m2_done") then
        opener = '"Sit. The Galen job was never about a traffic log. The card you carried had a second payload, and when you hacked Galen it went into the Concord accounting system. A program. It has spent months reading their books.'
    else
        opener = '"Sit. Some months ago I had a crew put a program into the Concord accounting system at Waypoint Galen. Quiet work. It has spent months reading their books.'
    end
    return opener .. '\n\nIt has finished. It found a large and suspicious account that has not closed in twenty years: \'Maw containment\', \'Ashgrave remediation\'. '
        .. 'Maintenance for drones that officially do not exist. Upkeep for an archive that officially does not exist. Every transfer signed, by people whose names you would know.\n\n'
        .. 'Now it needs a pickup. It cannot leave over Concord comms; they would see it. So it split itself into three fragments and went dark inside Concord space."'
end

local function _accept()
    RT.flag("ledger_accepted", true)
    ARC.log("[Ledger Arc] Recover three AI fragments in Concord space, then bring the AI to Rezkov's station.\n" .. _fragList(), "#A0C0FF")
    MISSIONS.phase("ledger", "relay_run")
end

_stationComms = function(src, tgt)
    local phase = MISSIONS.phaseOf("ledger")
    if phase == "meet" then
        if not ARC.docked(src, tgt, '"Dock. We do not do business at a distance."') then return end
        ARC.meet("ledger", "rezkov_profile", "Orlan Rezkov")
        setCommsMessage(_briefingText())
        addCommsReply("Where are the fragments?", function()
            setCommsMessage('"Here.\n\n' .. _fragList() .. '\n\nSmall cold cores. Science will have to pick them out; they look like nothing. '
                .. 'Fly into one and it comes aboard. Once all three are together, it wakes up.\n\n'
                .. 'The Concord will not wave you through their space. Watch your scopes and stay off the patrol lanes. '
                .. 'The Concord accounting unit has a notorious strike force that you really don\'t want to run across. '
                .. 'Bring the assembled AI to me here."\n')   -- the trailing line keeps the last line clear of the dialog's bottom edge
            addCommsReply("We'll bring it home.", function()
                _accept()
                setCommsMessage('"Good. You will want full energy when the AI is assembled. It runs hot.\n\nDo not linger in Concord space. '
                    .. 'If you do not have a copy of The Bootlegger\'s Guide to Concord Patrols, you might want to pick one up '
                    .. 'and review it on the way. Your science officer will know where to find it."\n')
            end)
            addCommsReply("Not yet.", function()
                setCommsMessage('"It will keep. Not forever."')
            end)
        end)
        addCommsReply("Not our kind of work.", function()
            setCommsMessage('"Then come back when it is."')
        end)
    elseif phase == "relay_run" then
        setCommsMessage(string.format('"%d of three. Keep going."', _fragCount()))
    elseif phase == "carry" then
        if not ARC.docked(src, tgt, '"Is it with you? Dock."') then return end
        setCommsMessage('"Rezkov watches the transfer finish, then sits back.\n\nTwenty years of it. Names, dates, signatures."')
        -- He is already looking at it: no "hand it over", just the crew's reply.
        addCommsReply("You were right, this thing runs hot.", function()
            local st = MISSIONS.stateOf("ledger")
            if st then AUDIT.drainOff(st) end
            RT.flag("ledger_arc_done", "full")
            MISSIONS.phase("ledger", "done")
            -- Kael, if she lived through the Rezkov arc, turns out to be on the inside (plan.md: the
            -- Concord's fracture; Arc 6 is an option, not a commitment).
            local kael = ""
            if RT.flag("kael_alive") then
                kael = '\n\nWe received some surprising back-channel communication from your old \'friend\' Commander Kael. '
                    .. 'She managed to bury the Audit Service\'s report on you. We\'re not fully sure why, but our interests might '
                    .. 'now be more aligned than we thought. Potentially big changes in the Concord, but we\'ve all got work to do '
                    .. 'before that. Keep an ear to the ground and head on a swivel, Magpie.'
            end
            setCommsMessage('"It is safe now. So is what it carries.\n\nI will not release this yet. Put it out today and they bury it by the end of the week. '
                .. 'I will release it when it cannot be buried.' .. kael .. '\n\nYou did well, Magpie. Go and charge your reactor."')
        end)
    elseif phase == "done" or MISSIONS.statusOf("ledger") == "done" then
        setCommsMessage('"It is safe. When the time comes, the whole Drift will hear it."')
    else
        setCommsMessage("[Rezkov's station] No response on this frequency.")
    end
end

local function _dustmoteHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    if MISSIONS.statusOf("ledger") ~= "active" or MISSIONS.phaseOf("ledger") ~= "hook" then return end
    -- A crew that already knows Thresh (the Rezkov arc introduces him) asks for him by name.
    local knows = SCIDB and SCIDB.known and SCIDB.known("thresh_profile")
    addCommsReply(knows and "Heard Thresh was looking for us again." or "Heard someone here was asking about us.", function()
        ARC.meet("ledger", "thresh_profile", "Thresh")
        local met = SCIDB and SCIDB.known and SCIDB.known("rezkov_profile")
        -- A crew that asked for Thresh by name already knows who was looking for them.
        local opener = knows and "" or "That was me. "
        local lead = met and ('"' .. opener .. 'Got another one for you. Not my job, though. The big guy wants to see you in person again. Same place."')
                          or ('"' .. opener .. 'My associate has work, and he wants to see you in person. Head out at bearing 15 until you hit a nebula cloud. You\'ll find him there."')
        setCommsMessage(lead .. '\n\nThresh turns back to work.')
        RT.flag("ledger_thresh", true)
        MISSIONS.phase("ledger", "meet")
    end)
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _SEED_RUMORS = {
    "Concord's got auditors crawling all over Lumen Exchange. Accountants with sidearms.",
    "Word is something's wrong with the Concord's books. Nobody's saying what.",
    "A Treasury clerk at Lumen walked out mid-shift last week and didn't come back.",
}

local _HOOK_RUMORS = {
    "A guy at Dustmote was asking about you. Didn't say what for.",
    "Somebody at Dustmote's been asking which crew did that run out to the Arbiter Line.",
    "If you're passing Dustmote, someone there wants a word. That's all I was told to say.",
}

function M.on_load(st)
    RUMORS.removeCategory("LEDGER_SEED")
    if RT.flag("ledger_arc_done") then return end
    for _, text in ipairs(_SEED_RUMORS) do
        RUMORS.add({text = text, priority = 2, category = "LEDGER_SEED"})
    end
end

function M.on_unload(st)
    RUMORS.removeCategory("LEDGER_SEED")
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    for _, t in ipairs({"ledger_fleet_timer", "ledger_cleanup"}) do RT.cancelTimer(t) end
    AUDIT.drainOff(st)
    AUDIT.despawnFleet(st)
    _despawnFrags(st)
    _despawnCells(st)
    _despawnStation(st)
    RT.voice.destroy("ledger_ai")
    RUMORS.removeCategory("LEDGER_HOOK")
    RT.clearObjective("ledger")
end

function M.resolve(st)
    local outcome = RT.flag("ledger_arc_done") or "lost"
    AUDIT.drainOff(st)
    RT.clearObjective("ledger")
    RT.voice.destroy("ledger_ai")
    _despawnFrags(st)
    _despawnCells(st)
    if outcome == "full" then
        RT.flag("ledger_evidence", true)
        _unlockLedger(false)
    end
    ARC.once("ledger_rewarded", function()
        if outcome == "full" then
            RT.addCredits(600, "Ledger Arc: AI delivered to Rezkov")
            RT.addReputation("Concord", -200, "Ledger Arc: Concord's books are in someone else's hands")
            RT.addReputation("Independent", 200, "Ledger Arc: AI delivered to Rezkov")
        end
        ARC.log("[Ledger Arc] Arc complete. Outcome: " .. outcome .. ".", outcome == "full" and "#80FF80" or "#FF8080")
    end)
    AFTERMATH.sync()   -- the aftermath rumors follow ledger_arc_done (missions/_aftermath.lua)
    -- The audit fleet and Rezkov's station leave the board a little later.
    RT.after(90, function()
        local cur = MISSIONS.stateOf("ledger")
        if cur then AUDIT.despawnFleet(cur); _despawnStation(cur) end
    end, "ledger_cleanup")
end

function M.on_cancel(st)
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook("Dustmote Salvage", _dustmoteHook)
        ARC.route("ledger", {
            {"ledger_arc_done", "done"},
            {function() return _fragCount() >= 3 end, "carry"},
            {"ledger_accepted", "relay_run"},
            {"ledger_thresh", "meet"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st)
        RUMORS.removeCategory("LEDGER_HOOK")
        for _, text in ipairs(_HOOK_RUMORS) do
            RUMORS.add({text = text, priority = 5, category = "LEDGER_HOOK"})
        end
    end,
    exit = function(st)
        RUMORS.removeCategory("LEDGER_HOOK")
    end,
}

M.phases.meet = {
    enter = function(st)
        _spawnStation(st)
        RT.setObjective("Meet Rezkov", true, "ledger")
    end,
}

M.phases.relay_run = {
    enter = function(st)
        _spawnStation(st)
        _spawnFrags(st)
        _spawnCells(st)
        _relayObjective()
    end,
}

M.phases.carry = {
    enter = function(st)
        _spawnStation(st)
        _despawnFrags(st)
        _spawnCells(st)   -- the power cells stay out for the carry
        AUDIT.start(st, _HOOKS)   -- the drain, the AI's hello, the audit fleet in 60 s
    end,
    update = function(st, delta, now)
        AUDIT.tick(st, _HOOKS, delta, now)
    end,
}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"ledger_"}

-- Saved flags this arc owns: every RT.flag name it sets, with what it means (a "*" suffix covers
-- a family of names). M.reads lists other arcs' flags it looks at. check.py and the arc tests
-- reject any flag that is not declared here. See missions_api.md, "Flags".
M.flags = {
    ledger_thresh      = "Thresh passed on Rezkov's invitation (hook finished)",
    ledger_accepted    = "took the pickup from Rezkov",
    ["ledger_frag_*"]  = "AI fragment N recovered (ledger_frag_1 .. ledger_frag_3)",
    ledger_arc_done    = 'outcome: "full" (AI delivered to Rezkov) | "lost"',
    ledger_lost_reason = '"power" (reactor hit zero) | "surrender" (data transmitted to the auditors) | "destroyed" (the ship died carrying it) | "ejected" (Engineering ejected the core)',
    ledger_evidence    = "Rezkov holds the Containment Ledger (set on full; unlocks the Science DB entry)",
    ledger_rewarded    = "reputation and credits were paid (an end state pays once)",
    ledger_jobs_base   = "board jobs the primary ship had done when the Rezkov arc was first seen over (the hook waits for M.JOBS_AFTER_REZKOV more)",
    ["ledger_met_*"]   = "Science DB profile met in this arc (thresh, rezkov), set by ARC.meet",
}
M.reads = {"rezkov_ai_planted", "rezkov_m2_done", "rezkov_arc_done", "rezkov_declined", "kael_alive"}
-- The job count's starting point records the campaign, not this arc's progress: no GM reset
-- (Enable/Disable, a jump, -> Inactive) clears it, so the jobs done since Rezkov still count.
-- It is forgotten only when the Rezkov arc is rewound (_rezkovOver).
M.keep_flags = {"ledger_jobs_base"}

M.gm_state_fn = function()
    local ph = MISSIONS.phaseOf("ledger")
    if MISSIONS.statusOf("ledger") == "done" then
        return "Complete (" .. tostring(RT.flag("ledger_arc_done")) .. ")"
    end
    if ph == "relay_run" then return string.format("Relay run (%d/3)", _fragCount()) end
    return ph or MISSIONS.statusOf("ledger")
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("ledger", function(name)
        if name == "ledger_rewarded" then return target == "done" end
        return false
    end)
end

M.completed = {
    hook = function(st)
        RT.flag("ledger_thresh", true)
        ARC.meet("ledger", "thresh_profile", "Thresh")
    end,
    meet = function(st)
        RT.flag("ledger_accepted", true)
        ARC.meet("ledger", "rezkov_profile", "Orlan Rezkov")
    end,
    relay_run = function(st)
        for i = 1, #_FRAGS do RT.flag("ledger_frag_" .. i, true) end
    end,
}

local _jump = ARC.jumper("ledger")

local function _done(outcome, reason)
    return _jump("done", function()
        RT.flag("ledger_arc_done", outcome)
        if reason then RT.flag("ledger_lost_reason", reason) end
    end)   -- earlier phases replay: they only set flags and the Thresh/Rezkov profiles
end

M.gm_states = {
    {key = "hook",      label = "→ Hook",        fn = _jump("hook")},
    {key = "meet",      label = "→ Meet Rezkov", fn = _jump("meet")},
    {key = "relay_run", label = "→ Relay run",   fn = _jump("relay_run")},
    {key = "carry",     label = "→ Carry AI",    fn = _jump("carry")},
    {key = "done_full", label = "→ Done: Full",  fn = _done("full")},
    {key = "done_lost", label = "→ Done: Lost",  fn = _done("lost", "power")},
}

-- The next fragment still out there (for the travel shortcut).
local function _nextFragment()
    for _, f in ipairs(_FRAGS) do
        if not RT.flag("ledger_frag_" .. f.n) then return {x = f.x, y = f.y} end
    end
end

M.gm_actions = {
    -- Travel shortcuts for playtesting (the arc ship to 5U from where the phase sends it).
    ARC.travel("Dustmote", {"hook"}, "Dustmote Salvage"),
    ARC.travel("Rezkov", {"meet", "carry"}, function(st) return st.station end),
    ARC.travel("fragment", {"relay_run"}, function(st) return _nextFragment() end),
    -- While waiting: count the board jobs as done, so the gate's job condition is met at once
    -- (the other triggers still apply: Rezkov over, 800 cr of upgrades).
    {label = "Satisfy done jobs", phases = {"inactive"}, fn = function(st)
        if not (RT.flag("rezkov_arc_done") or RT.flag("rezkov_declined")) then
            addGMMessage("The Rezkov arc is not over yet: the job count starts when it ends.")
            return
        end
        RT.flag("ledger_jobs_base", _jobsDone() - M.JOBS_AFTER_REZKOV)
    end},
    {label = "Give fragment", phases = {"relay_run"}, fn = function(st)
        for _, f in ipairs(_FRAGS) do
            if not RT.flag("ledger_frag_" .. f.n) then
                if RT.valid(st.frags[f.n]) then st.frags[f.n]:destroy() end
                _onFragment(f.n)
                return
            end
        end
    end},
    {label = "Fleet now", phases = {"carry"}, fn = function(st) AUDIT.spawnFleet(st, _HOOKS) end},
    {label = function(st) return st.drain_on and "Pause drain" or "Resume drain" end, phases = {"carry"},
     fn = function(st)
        if st.drain_on then AUDIT.drainOff(st) else AUDIT.resumeDrain(st) end
    end},
    {label = "Refill energy", phases = {"carry"}, fn = function(st)
        ARC.withPlayer(function(p) if RT.valid(p) then p:setEnergyLevel(p:getMaxEnergy()) end end)
    end},
    -- A smaller nudge than a refill: 100 more energy (up to the ship's maximum).
    {label = "+100 energy", phases = {"relay_run", "carry"}, fn = function(st)
        ARC.withPlayer(function(p)
            if RT.valid(p) then p:setEnergyLevel(math.min(p:getMaxEnergy(), p:getEnergy() + 100)) end
        end)
    end},
}

-- The Containment Ledger is readable exactly while the evidence flag is set (SCIDB.sync).
if SCIDB and SCIDB.rule then
    SCIDB.rule("ledger_findings", {lock = true, want = function() return RT.flag("ledger_evidence") end})
end

-- ── Mission Briefings (Science DB): what the crew was told, one per job ───────
ARC.briefing("ledger_brief_fragments", {
    want  = function() return RT.flag("ledger_accepted") end,
    title = "Ledger: the three fragments",
    kv    = {["Client"] = "Orlan Rezkov", ["Pickups"] = "3 AI fragments"},
    text  = function() return table.concat({
        "THE JOB",
        "Rezkov's program has spent months reading the Concord's books, and found an account twenty years old: 'Maw containment', 'Ashgrave remediation'. It can't leave over Concord comms, so it split itself into three fragments and went dark inside Concord space. Pick them up and bring the assembled AI to Rezkov's station in the nebula, grid " .. JOBS.gridRef(_RWX, _RWY) .. ".",
        "",
        "THE FRAGMENTS",
        _fragList(),
        "Small cold cores: Science has to pick them out. Fly into one and it comes aboard. Once all three are together, it wakes up.",
        "",
        "WHAT TO EXPECT",
        "The Concord will not wave you through their space. Watch your scopes and stay off the patrol lanes. The Concord accounting unit has a notorious strike force you don't want to run across.",
        "You will want full energy when the AI is assembled. It runs hot. Don't linger in Concord space.",
    }, "\n") end,
})
ARC.briefing("ledger_brief_carry", {
    want  = function() return RT.flag("ledger_frag_3") end,
    title = "Ledger: carrying the AI",
    kv    = {["Deliver to"] = "Rezkov's station", ["Power drain"] = AUDIT.DRAIN_PER_S .. " energy/s"},
    text  = function() return table.concat({
        "THE AI IS ABOARD",
        "All three fragments are together and the AI is awake. It runs on the ship's reactor: Engineering shows an unknown process drawing about " .. AUDIT.DRAIN_PER_S .. " energy a second.",
        "",
        "KEEP THE POWER UP",
        "If the reactor reaches zero, the AI is lost. Docking at any Independent station recharges the ship. Each fragment had an emergency power cell beside it, good for one full recharge.",
        "",
        "LAST RESORT",
        "Engineering can eject the AI (press twice to confirm). It is gone for good.",
        "",
        "DELIVER",
        "To Rezkov's station in the nebula, grid " .. JOBS.gridRef(_RWX, _RWY) .. ". Dock to hand it over.",
    }, "\n") end,
})

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_ledger_audit_stopped",
     when = function() return RT.flag("ledger_arc_done") == "full" end,
     text = "Concord's audit at Lumen just stopped. Nobody closed it. Nobody explains it. The auditors look scared."},
    {id = "aftermath_ledger_resignations",
     when = function() return RT.flag("ledger_arc_done") == "full" end,
     text = "Two senior Treasury clerks at Lumen resigned the same morning. Word is Deputy Secretary Voss has stopped taking meetings."},
    {id = "aftermath_ledger_audit_closed",
     when = function() return RT.flag("ledger_arc_done") == "lost" end,
     text = "Concord closed its audit at Lumen. Official word: an accounting error, corrected."},
    {id = "aftermath_ledger_commendation",
     when = function() return RT.flag("ledger_arc_done") == "lost" end,
     text = "The Audit Service got a commendation and a bigger budget after Lumen. Whatever they caught, the Treasury's very pleased about it."},
}

MISSIONS.register(M)
