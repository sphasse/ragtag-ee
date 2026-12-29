-- ee/ragtag/missions/_engine.lua
-- Modular story mission engine. Missions are self-contained phase machines.
-- Load via ee/ragtag/missions.lua, not directly.

MISSIONS = MISSIONS or {}

MISSIONS._registry   = {}   -- id -> module
MISSIONS._state      = {}   -- id -> mutable state table
MISSIONS._status     = {}   -- id -> "inactive"|"triggered"|"active"|"done"|"cancelled"
MISSIONS._cur_phase  = {}   -- id -> current phase name (nil when inactive/done)
MISSIONS._entered_at = {}   -- id -> scenario time when current phase was entered
MISSIONS._order      = {}   -- insertion order for consistent GM display
MISSIONS._enabled    = {}   -- id -> bool (false = GM-disabled: no triggers, no seeds)
MISSIONS._loaded     = {}   -- id -> bool (M.on_load has run and M.on_unload has not)

-- ── Public read access (arcs use these, never the tables above: check.py) ──────
-- An arc reads its own state, phase and status through these; reading another arc's is allowed
-- (a phase or status is public), writing them is the engine's job only.
function MISSIONS.stateOf(id)  return MISSIONS._state[id] end
function MISSIONS.phaseOf(id)  return MISSIONS._cur_phase[id] end
function MISSIONS.statusOf(id) return MISSIONS._status[id] end
-- Is the arc running (status "active"), and in `phase` when one is given?
function MISSIONS.isActive(id, phase)
    return MISSIONS._status[id] == "active" and (phase == nil or MISSIONS._cur_phase[id] == phase)
end
function MISSIONS.isEnabled(id) return MISSIONS._enabled[id] == true end
-- The arcs, in load order (a copy), and an arc's display name.
function MISSIONS.ids()
    local out = {}
    for i, id in ipairs(MISSIONS._order or {}) do out[i] = id end
    return out
end
function MISSIONS.nameOf(id)
    local M = MISSIONS._registry[id]
    return M and M.name or id
end
-- The GM's texts for an arc: its state and its trigger criteria (the GM screen and the director console).
function MISSIONS.stateText(id) return MISSIONS._stateText(id) end
function MISSIONS.criteriaText(id) return MISSIONS._criteriaText(id) end

-- The statistics report lists every arc with its live status. Stats (core) does not read this
-- engine; the engine hands it a source instead.
if STATS then
    STATS.arc_source = function()
        local out = {}
        for _, id in ipairs(MISSIONS._order) do
            local M = MISSIONS._registry[id]
            -- M.report_quiet: phases the end-of-session report doesn't mention (nothing the crew has seen yet).
            local quiet = {}
            for _, p in ipairs(M and M.report_quiet or {}) do quiet[p] = true end
            out[#out + 1] = {id = id, name = M and M.name or id, quiet = quiet,
                             status = MISSIONS._status[id], phase = MISSIONS._cur_phase[id]}
        end
        return out
    end
end

-- Register a mission module. Called by each mission file at the bottom.
function MISSIONS.register(M)
    assert(M.id,           "mission module missing .id")
    assert(M.name,         "mission module missing .name")
    assert(M.phases,       "mission module missing .phases")
    assert(M.start_phase,  "mission module missing .start_phase")
    MISSIONS._registry[M.id]   = M
    MISSIONS._status[M.id]     = "inactive"
    MISSIONS._state[M.id]      = {}
    MISSIONS._enabled[M.id]    = true
    MISSIONS._loaded[M.id]     = false
    MISSIONS._cur_phase[M.id]  = nil
    MISSIONS._order[#MISSIONS._order + 1] = M.id
    -- Declared flags must carry one of the arc's prefixes, or a GM reset would not clear them.
    for name in pairs(M.flags or {}) do
        local ok = false
        for _, pre in ipairs(M.gm_flag_prefixes or {M.id .. "_"}) do
            if name:sub(1, #pre) == pre then ok = true end
        end
        assert(ok, "mission " .. M.id .. ": flag '" .. name .. "' does not start with one of its gm_flag_prefixes")
    end
    -- The arc's aftermath news (M.news): told once each, after its outcome (missions/_aftermath.lua).
    if M.news and AFTERMATH and AFTERMATH.add then AFTERMATH.add(M.id, M.news) end
    -- Its background chatter (M.chatter): the world before the arc changes it, while its condition holds.
    if M.chatter and AFTERMATH and AFTERMATH.add then AFTERMATH.add(M.id, M.chatter, "chatter") end
end

-- ── Flag declarations ─────────────────────────────────────────────────────────
-- Arcs declare the saved flags they own in M.flags = {name = "meaning", ["family_*"] = "..."}
-- and the other arcs' flags they read in M.reads = {"name", ...}. tools/check.py checks every
-- flag literal in the code against these, and the arc tests check every flag set at run time.

local function _declares(M, name)
    for key, desc in pairs(M.flags or {}) do
        if key == name then return desc end
        if key:sub(-1) == "*" and name:sub(1, #key - 1) == key:sub(1, -2) then return desc end
    end
end

-- The arc that declares this flag, and the declared meaning. nil when no arc declares it.
function MISSIONS.flagOwner(name)
    for _, id in ipairs(MISSIONS._order) do
        local desc = _declares(MISSIONS._registry[id], name)
        if desc then return id, desc end
    end
end

-- The arc whose flag prefix this name carries (it "looks like" that arc's flag), declared or not.
function MISSIONS.flagNamespace(name)
    for _, id in ipairs(MISSIONS._order) do
        local M = MISSIONS._registry[id]
        for _, pre in ipairs(M.gm_flag_prefixes or {id .. "_"}) do
            if name:sub(1, #pre) == pre then return id end
        end
    end
end

-- Start a mission (GM or auto_start).
function MISSIONS.start(id)
    local M = MISSIONS._registry[id]
    if not M then return end
    if MISSIONS._status[id] == "active" then return end

    MISSIONS._unload(id)
    MISSIONS._state[id]  = M.init_state and M.init_state() or {}
    MISSIONS._status[id] = "active"
    if STATS then STATS.arcEvent(id, "started") end

    if M.locks_jobs then RT.hold("arc:" .. id, true) end   -- no work, no new patrols while it runs

    MISSIONS._enterPhase(id, M.start_phase)
end

-- Arcs are linear (see missions_api.md, "Linear arcs"): from a phase the arc may go to the
-- next phase in phase_order, to "done", or back to an earlier phase (a failure restart).
-- Leaving "init" (start-of-session routing by saved flags) and GM jumps are exempt.
-- Anything else is logged as a warning, not refused.
local function _phaseIndex(M, name)
    for i, p in ipairs(M.phase_order or {}) do if p == name then return i end end
end

function MISSIONS._checkLinear(id, from, to)
    local M = MISSIONS._registry[id]
    if not M or not M.phase_order or MISSIONS._gm_jumping then return true end
    if from == nil or from == "init" or to == "done" or from == to then return true end
    local i, j = _phaseIndex(M, from), _phaseIndex(M, to)
    if i and j and (j == i + 1 or j < i) then return true end
    log("[MISSIONS] WARNING: " .. id .. " non-linear transition " .. tostring(from) .. " -> " .. tostring(to)
        .. " (arcs go to the next phase, done, or back to an earlier phase)")
    return false
end

-- Transition to a named phase. Called from comms callbacks or phase update functions.
function MISSIONS.phase(id, phase_name)
    if MISSIONS._status[id] ~= "active" then return end
    MISSIONS._checkLinear(id, MISSIONS._cur_phase[id], phase_name)
    MISSIONS._enterPhase(id, phase_name)
end

-- Lifecycle hooks. A mission that is enabled and waiting (inactive/triggered) is
-- "loaded": M.on_load(st) runs once (seed rumors, ambient set-up) and M.on_unload(st)
-- runs when it starts, is disabled, or is otherwise no longer waiting. A cancel
-- returns the mission to waiting, so it loads again. Both hooks must be idempotent
-- (the engine does not persist across a scenario restart).
--
-- An arc that can never start (one of its triggers' not_flagged flags is set: finished or declined,
-- usually in an earlier session) is not waiting, though its status stays "inactive" (its triggers
-- are never met, so it is not restarted and routed to "done"): it is not loaded, so its seeds are
-- not told forever after.
function MISSIONS.settled(id)
    local M = MISSIONS._registry[id]
    local t = M and M.triggers
    for _, flag in ipairs(t and t.not_flagged or {}) do
        if RT.flag(flag) then return true end
    end
    return false
end
function MISSIONS._load(id)
    local M = MISSIONS._registry[id]
    if not M or MISSIONS._loaded[id] then return end
    MISSIONS._loaded[id] = true
    if M.on_load then
        local ok, err = pcall(M.on_load, MISSIONS._state[id] or {})
        if not ok then log("[MISSIONS] " .. id .. " on_load error: " .. tostring(err)) end
    end
end

function MISSIONS._unload(id)
    local M = MISSIONS._registry[id]
    if not M or not MISSIONS._loaded[id] then return end
    MISSIONS._loaded[id] = false
    if M.on_unload then
        local ok, err = pcall(M.on_unload, MISSIONS._state[id] or {})
        if not ok then log("[MISSIONS] " .. id .. " on_unload error: " .. tostring(err)) end
    end
end

-- Enable or disable a waiting mission. Disabled: triggers ignored, on_unload runs. Low level: it
-- keeps the arc's flags and state; the GM button resets the arc too (MISSIONS.gmToggleEnabled).
function MISSIONS.setEnabled(id, on)
    if not MISSIONS._registry[id] then return end
    MISSIONS._enabled[id] = on and true or false
    if not on then MISSIONS._unload(id) end
end

-- Cancel an active mission (GM action).
function MISSIONS.cancel(id)
    local M  = MISSIONS._registry[id]
    local st = MISSIONS._state[id]
    if not M then return end

    local phase_name = MISSIONS._cur_phase[id]
    if phase_name then
        local pdef = M.phases[phase_name]
        if pdef and pdef.exit then pcall(pdef.exit, st) end
    end

    if M.on_cancel then pcall(M.on_cancel, st) end
    if M.locks_jobs then RT.hold("arc:" .. id, false) end
    if STATS then STATS.arcEvent(id, "cancelled") end

    MISSIONS._status[id]    = "inactive"
    MISSIONS._cur_phase[id] = nil
    MISSIONS._state[id]     = {}
end

-- Internal: run phase exit, advance pointer, run phase enter.
function MISSIONS._enterPhase(id, phase_name)
    local M  = MISSIONS._registry[id]
    local st = MISSIONS._state[id]
    if not M then return end

    local old = MISSIONS._cur_phase[id]
    if old then
        local old_def = M.phases[old]
        if old_def and old_def.exit then
            local ok, err = pcall(old_def.exit, st)
            if not ok then
                log("[MISSIONS] " .. id .. "." .. old .. " exit error: " .. tostring(err))
            end
        end
    end

    MISSIONS._cur_phase[id]  = phase_name
    MISSIONS._entered_at[id] = getScenarioTime()

    if phase_name == "done" then
        MISSIONS._status[id] = "done"
        if M.locks_jobs then RT.hold("arc:" .. id, false) end
        if STATS then STATS.arcEvent(id, "completed") end
        if M.resolve then
            local ok, err = pcall(M.resolve, st)
            if not ok then
                log("[MISSIONS] " .. id .. " resolve error: " .. tostring(err))
            end
        end
        return
    end

    local pdef = M.phases[phase_name]
    if not pdef then
        log("[MISSIONS] " .. id .. ": unknown phase '" .. tostring(phase_name) .. "'")
        return
    end
    if pdef.enter then
        local ok, err = pcall(pdef.enter, st)
        if not ok then
            log("[MISSIONS] " .. id .. "." .. phase_name .. " enter error: " .. tostring(err))
        end
    end
end

-- Upgrade spend for trigger checks: the arc ship's (the primary ship; arcs belong to it).
local function _upgradeSpend()
    if not RT.campaign then return 0 end
    return RT.upgradeSpend()
end

-- Check whether all trigger conditions for a mission are met.
function MISSIONS._checkTriggers(id)
    local M = MISSIONS._registry[id]
    local t = M and M.triggers
    if not t then return false end

    if t.rep_min then
        for fac, min_val in pairs(t.rep_min) do
            if (RT.getReputation(fac) or 0) < min_val then return false end
        end
    end
    if t.rep_max then
        for fac, max_val in pairs(t.rep_max) do
            if (RT.getReputation(fac) or 0) > max_val then return false end
        end
    end
    if t.upgrades_min then
        if _upgradeSpend() < t.upgrades_min then return false end
    end
    if t.not_flagged then
        for _, flag in ipairs(t.not_flagged) do
            if RT.flag(flag) then return false end
        end
    end
    if t.custom then
        local ok, result = pcall(t.custom, MISSIONS._state[id] or {})
        if not ok or not result then return false end
    end
    if t.requires and not MISSIONS._requiresMet(id) then return false end
    return true
end

-- An arc's prerequisite (M.triggers.requires, e.g. "the Rezkov arc is finished"): needed to
-- start, like any trigger, and also watched while the arc runs. If it stops holding (the GM
-- rewinds the arc it depends on), the arc is reset to "never happened" and waits to trigger
-- again. Only a change from met to unmet stops an arc: a GM jump straight into an arc whose
-- prerequisite was never met still works.
function MISSIONS._requiresMet(id)
    local t = MISSIONS._registry[id] and MISSIONS._registry[id].triggers
    if not (t and t.requires) then return true end
    local ok, result = pcall(t.requires)
    return ok and result and true or false
end

MISSIONS._requires_seen = {}   -- id -> the prerequisite's value on the last update

local function _watchRequires(id)
    local M = MISSIONS._registry[id]
    if not (M.triggers and M.triggers.requires) then return end
    local met  = MISSIONS._requiresMet(id)
    local was  = MISSIONS._requires_seen[id]
    MISSIONS._requires_seen[id] = met
    if was and not met and MISSIONS._status[id] == "active" then
        log("[MISSIONS] " .. M.name .. ": prerequisite no longer met ("
            .. tostring(M.triggers.requires_label or "requires") .. "); arc reset")
        if M.gm_reset then
            local ok, err = pcall(M.gm_reset, MISSIONS._state[id] or {}, nil)
            if not ok then log("[MISSIONS] " .. id .. " gm_reset error: " .. tostring(err)) end
        end
        MISSIONS.cancel(id)
        MISSIONS._syncScienceDB()
    end
end

-- Called every frame from the scenario update().
function MISSIONS.update(delta)
    if not RT.anyPlayerAlive() then return end
    if AFTERMATH then AFTERMATH.update() end   -- the arcs' aftermath rumors follow their flags

    for _, id in ipairs(MISSIONS._order) do
        local M      = MISSIONS._registry[id]
        _watchRequires(id)
        local status = MISSIONS._status[id]

        -- Lifecycle: waiting + enabled missions are loaded (e.g. seed rumors in place); a finished or
        -- declined arc is not waiting (MISSIONS.settled).
        if (status == "inactive" or status == "triggered") and MISSIONS._enabled[id] and not MISSIONS.settled(id) then
            MISSIONS._load(id)
        else
            MISSIONS._unload(id)
        end

        -- Trigger checking for non-active missions that have trigger conditions.
        if (status == "inactive" or status == "triggered") and M.triggers
           and MISSIONS._enabled[id] then
            local met = MISSIONS._checkTriggers(id)
            if met and status == "inactive" then
                MISSIONS._status[id] = "triggered"
                log("[MISSIONS] " .. M.name .. ": trigger conditions met")
            elseif not met and status == "triggered" then
                MISSIONS._status[id] = "inactive"
            end
            if met and M.auto_start then
                MISSIONS.start(id)
                status = MISSIONS._status[id]
            end
        end

        -- Run active mission's current phase update.
        if status == "active" then
            local phase_name = MISSIONS._cur_phase[id]
            if phase_name then
                local pdef = M.phases[phase_name]
                if pdef and pdef.update then
                    local now = getScenarioTime()
                    local ok, err = pcall(pdef.update, MISSIONS._state[id], delta, now)
                    if not ok then
                        log("[MISSIONS] " .. id .. "." .. phase_name
                              .. " update error: " .. tostring(err))
                    end
                end
            end
        end
    end
end

-- ── GM interface ──────────────────────────────────────────────────────────────

-- Build a human-readable criteria status string for the GM popup.
-- The GM's one-line state for an arc (its state and criteria texts). The engine gives the frame:
--   done → "Complete (<outcome>)"; otherwise M.gm_detail(st, phase) when the arc gives one and it returns text
--   (what is going on inside a phase: "Wave 2: 3 left, Claim 80%"); otherwise the phase, or the status.
-- M.gm_state_fn(), when an arc defines it, replaces all of this (an arc whose ending reads differently).
function MISSIONS.stateLabel(id)
    local M = MISSIONS._registry[id]
    if not M then return nil end
    if M.gm_state_fn then
        local ok, lbl = pcall(M.gm_state_fn)
        if ok then return lbl end
        return nil
    end
    local status, ph = MISSIONS._status[id], MISSIONS._cur_phase[id]
    if status == "done" then return "Complete (" .. tostring(MISSIONS.outcome(id) or "?") .. ")" end
    if M.gm_detail and ph then
        local ok, d = pcall(M.gm_detail, MISSIONS._state[id] or {}, ph)
        if ok and d then return d end
        if not ok then log("[MISSIONS] " .. id .. " gm_detail error: " .. tostring(d)) end
    end
    return ph or status
end

-- How a finished arc ended, as text, or nil while it has not finished: M.outcome_fn() when the arc
-- defines one, else the value of its "<id>_arc_done" flag.
function MISSIONS.outcome(id)
    local M = MISSIONS._registry[id]
    if not M then return nil end
    if M.outcome_fn then
        local ok, v = pcall(M.outcome_fn)
        if ok then return v end
        return nil
    end
    local v = RT.flag and RT.flag(id .. "_arc_done")
    if v == nil or v == false then return nil end
    return tostring(v)
end

function MISSIONS._criteriaText(id)
    local M = MISSIONS._registry[id]
    local t = M and M.triggers
    if not t then return "(no trigger conditions defined)" end

    local lines = {"=== " .. M.name .. " ===\n"}
    -- What the mission is, in a sentence or two (M.summary), before its conditions.
    if M.summary then lines[#lines+1] = M.summary .. "\n" end
    -- Enabled or disabled (the GM's Disable / Enable): a switch over the conditions below.
    lines[#lines+1] = (MISSIONS._enabled[id]
        and "Mission is enabled and can start when the criteria are met."
        or  "Mission is disabled and will not start regardless of other criteria.") .. "\n"
    lines[#lines+1] = "Trigger conditions:"

    if t.rep_min then
        for fac, min_val in pairs(t.rep_min) do
            local cur = (RT.getReputation and RT.getReputation(fac)) or 0
            local met = cur >= min_val
            lines[#lines+1] = string.format("  %s %s rep >= %+d  (now: %+d)",
                met and "[MET]" or "[ ? ]", fac, min_val, cur)
        end
    end

    if t.rep_max then
        for fac, max_val in pairs(t.rep_max) do
            local cur = (RT.getReputation and RT.getReputation(fac)) or 0
            local met = cur <= max_val
            lines[#lines+1] = string.format("  %s %s rep <= %+d  (now: %+d)",
                met and "[MET]" or "[ ? ]", fac, max_val, cur)
        end
    end

    if t.upgrades_min then
        local spent = _upgradeSpend()
        local met   = spent >= t.upgrades_min
        lines[#lines+1] = string.format("  %s Upgrade investment >= %dcr  (now: %dcr)",
            met and "[MET]" or "[ ? ]", t.upgrades_min, spent)
    end

    if t.not_flagged then
        for _, flag in ipairs(t.not_flagged) do
            local val = RT.flag and RT.flag(flag)
            local met = not val
            local val_str = val and tostring(val) or "not set"
            lines[#lines+1] = string.format("  %s Flag '%s' not set  (now: %s)",
                met and "[MET]" or "[ ? ]", flag, val_str)
        end
    end

    if t.custom then
        local ok, result = pcall(t.custom, MISSIONS._state[id] or {})
        local met = ok and result
        -- custom_label: a string, or a function returning one (e.g. with a live count)
        local label = t.custom_label or "Custom condition"
        if type(label) == "function" then
            local okl, s = pcall(label)
            label = (okl and s) and tostring(s) or "Custom condition"
        end
        lines[#lines+1] = string.format("  %s %s", met and "[MET]" or "[ ? ]", label)
    end

    if t.requires then
        lines[#lines+1] = string.format("  %s %s  (needed while running too)",
            MISSIONS._requiresMet(id) and "[MET]" or "[ ? ]", t.requires_label or "Prerequisite")
    end

    local overall = MISSIONS._checkTriggers(id)
    local status  = MISSIONS._status[id]
    lines[#lines+1] = string.format("\nResult: %s  |  Status: %s",
        overall and "ALL MET" or "do not start", status)

    -- Completed (this session, or in an earlier one: the arc's outcome is saved) and how it ended.
    local outcome = MISSIONS.outcome(id)
    local completed = status == "done" or outcome ~= nil
    lines[#lines+1] = "Mission completed: " .. tostring(completed)
    if completed then
        lines[#lines+1] = "Mission outcome: " .. tostring(outcome or "(not recorded)")
    end

    local lbl = MISSIONS.stateLabel(id)
    if lbl then lines[#lines+1] = "State:  " .. tostring(lbl) end

    return table.concat(lines, "\n")
end

-- Add the single top-level "Missions..." button to the GM menu.
-- backToMainFn: rebuilds the main GM screen (clearGMFunctions + addSessionGMFunctions).
function MISSIONS.addGMButton(backToMainFn)
    addGMFunction("Missions...", function()
        MISSIONS._showList(backToMainFn)
    end)
end

-- The mark in front of each arc on the Missions list, its state at a glance (the same box glyphs as
-- the upgrades menu; finished is filled, like a bought upgrade):
--   ■ finished · ▶ running · □ available (its triggers are met, or it has none and the GM can start
--   it) · × not available (triggers not met yet, or the arc is disabled)
MISSIONS.MARKS = {done = "■", active = "▶", available = "□", unavailable = "×"}
function MISSIONS.stateMark(id)
    local M, status = MISSIONS._registry[id], MISSIONS._status[id]
    if status == "done" then return MISSIONS.MARKS.done end
    -- Finished in an earlier session: the arc reloads as "inactive", its ending kept in the save
    -- (the same test as the state popup's "Mission completed").
    if status ~= "active" and MISSIONS.outcome(id) ~= nil then return MISSIONS.MARKS.done end
    -- An arc still in "init" or "hook" has only put out its rumor or contact: not started yet.
    local phase = MISSIONS._cur_phase[id]
    if status == "active" and (phase == "init" or phase == "hook") then return MISSIONS.MARKS.available end
    if status == "active" then return MISSIONS.MARKS.active end
    if MISSIONS._enabled[id] and (status == "triggered" or not (M and M.triggers)) then
        return MISSIONS.MARKS.available
    end
    return MISSIONS.MARKS.unavailable
end

function MISSIONS._showList(backToMainFn)
    clearGMFunctions()
    addGMFunction("← Back to Main", backToMainFn)
    for _, id in ipairs(MISSIONS._order) do
        local M      = MISSIONS._registry[id]
        local lbl = MISSIONS.stateMark(id) .. " " .. M.name
        local mid = id
        addGMFunction(lbl, function()
            MISSIONS._showDetail(mid, backToMainFn)
        end)
    end
end

-- GM buttons must fit the console: 18 characters max. Over-long labels are
-- truncated and logged so the offending arc gets fixed (not silently clipped).
MISSIONS.GM_LABEL_MAX = 18
function MISSIONS._gmLabel(lbl, id)
    lbl = tostring(lbl or "?")
    -- Count characters, not bytes: "→" is 3 bytes in UTF-8 but one character.
    local function nchars(str) return select(2, str:gsub("[^\128-\191]", "")) end
    local n = nchars(lbl)
    if n > MISSIONS.GM_LABEL_MAX then
        log("[MISSIONS] GM label too long (" .. n .. " > " .. MISSIONS.GM_LABEL_MAX .. ") in '" .. tostring(id) .. "': " .. lbl)
        local out, count = {}, 0
        for ch in lbl:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            count = count + 1
            if count > MISSIONS.GM_LABEL_MAX then break end
            out[#out + 1] = ch
        end
        lbl = table.concat(out)
    end
    return lbl
end

-- ── GM state popup ────────────────────────────────────────────────────────────

local function _fmtVal(v)
    local t = type(v)
    if t == "boolean" or t == "number" or t == "string" or t == "nil" then return tostring(v) end
    if t == "function" then return nil end
    -- Entities (userdata or table-like): show callsign, or "(gone)" once destroyed.
    local ok, cs = pcall(function() return v:getCallSign() end)
    if ok and cs then return RT.valid(v) and ("ship " .. tostring(cs)) or "(destroyed)" end
    if t == "table" then
        local n, live = 0, 0
        for _, x in pairs(v) do
            n = n + 1
            local ok2 = pcall(function() return x:getCallSign() end)
            if ok2 and RT.valid(x) then live = live + 1 end
        end
        if live > 0 then return string.format("%d items (%d alive)", n, live) end
        return string.format("%d items", n)
    end
    return "(" .. t .. ")"
end

-- Everything the GM needs to know about a mission at a glance: status, phase, the arc's own
-- state label, its campaign flags (prefix list) and every variable in its state table.
function MISSIONS._stateText(id)
    local M = MISSIONS._registry[id]
    if not M then return "(unknown mission)" end
    local st = MISSIONS._state[id] or {}
    local lines = {"=== " .. M.name .. " -- State ===\n"}
    lines[#lines+1] = "Status:  " .. tostring(MISSIONS._status[id])
    lines[#lines+1] = "Phase:   " .. tostring(MISSIONS._cur_phase[id] or "-")
    local lbl = MISSIONS.stateLabel(id)
    if lbl then lines[#lines+1] = "State:   " .. tostring(lbl) end
    lines[#lines+1] = "Enabled: " .. tostring(MISSIONS._enabled[id])
    if MISSIONS._entered_at[id] and MISSIONS._cur_phase[id] then
        lines[#lines+1] = string.format("In phase: %ds", math.floor(getScenarioTime() - MISSIONS._entered_at[id]))
    end

    local prefixes = M.gm_flag_prefixes or {id .. "_"}
    local flags = {}
    for name, val in pairs((RT.campaign and RT.campaign.flags) or {}) do
        for _, pre in ipairs(prefixes) do
            if name:sub(1, #pre) == pre then flags[#flags+1] = name; break end
        end
    end
    table.sort(flags)
    lines[#lines+1] = "\nFlags (saved):"
    if #flags == 0 then lines[#lines+1] = "  (none set)" end
    for _, name in ipairs(flags) do
        lines[#lines+1] = string.format("  %s = %s", name, tostring(RT.campaign.flags[name]))
        if not _declares(M, name) then lines[#lines+1] = "      (not declared in M.flags)" end
    end

    local rows = {}
    for k, v in pairs(st) do rows[#rows+1] = {tostring(k), v} end
    table.sort(rows, function(x, y) return x[1] < y[1] end)
    lines[#lines+1] = "\nVariables (this run):"
    local shown = 0
    for _, row in ipairs(rows) do
        local v = _fmtVal(row[2])
        if v then
            lines[#lines+1] = string.format("  %s = %s", row[1], v)
            shown = shown + 1
        end
    end
    if shown == 0 then lines[#lines+1] = "  (none)" end
    return table.concat(lines, "\n")
end

-- ── GM state transitions ──────────────────────────────────────────────────────

-- Make sure the mission is running so a "->" button can jump into any state, even from
-- inactive or done. Starting runs the arc's start phase; the button's fn then jumps on.
function MISSIONS._ensureActive(id)
    local M = MISSIONS._registry[id]
    if not M or MISSIONS._status[id] == "active" then return end
    local st = MISSIONS._state[id]
    if MISSIONS._status[id] == "done" and M.on_cancel then pcall(M.on_cancel, st or {}) end
    MISSIONS._status[id] = "inactive"
    MISSIONS.start(id)
end

-- Remove the arc's saved flags (those starting with one of M.gm_flag_prefixes, default
-- "<id>_") so a GM jump starts from a clean slate. `keep(name)` returns true to keep a flag.
-- Profiles are recorded as "<arc>_met_<who>" flags, so they clear with the arc's other flags
-- and SCIDB.sync removes the entry.
function MISSIONS.gmClearFlags(id, keep)
    local M = MISSIONS._registry[id]
    local prefixes = (M and M.gm_flag_prefixes) or {id .. "_"}
    -- M.keep_flags: flags that record the campaign rather than the arc's progress (the Ledger's
    -- job count since Rezkov). No reset clears them; the arc manages them itself.
    local always = {}
    for _, n in ipairs((M and M.keep_flags) or {}) do always[n] = true end
    local names = {}
    for name in pairs((RT.campaign and RT.campaign.flags) or {}) do
        for _, pre in ipairs(prefixes) do
            if name:sub(1, #pre) == pre then names[#names + 1] = name; break end
        end
    end
    for _, name in ipairs(names) do
        if not always[name] and not (keep and keep(name)) then
            RT.clearFlag(name)
        end
    end
end

-- Jump to a phase from ANY state (forward, back, or from done/inactive) with the whole context
-- the phase expects:
--   1. make the mission active;
--   2. M.gm_reset(st, target): remove everything the arc spawned or scheduled, reset its state
--      table to init_state, clear its flags and the objective;
--   3. M.completed[p](st) for every phase p before the target, in M.phase_order: the lasting
--      effects of having finished p (spawned stations/ships, flags, DB entries);
--   4. setup(st): extra flags or objects specific to this jump (e.g. an end-state's outcome);
--   5. enter the target phase normally.
-- opts.skip_completed = true skips step 3 (end states that should leave a clean world);
-- opts.skip = {phase=true} skips individual completed hooks.
function MISSIONS.gmJump(id, phase_name, setup, opts)
    local M = MISSIONS._registry[id]
    if not M then return end
    opts = opts or {}
    MISSIONS._ensureActive(id)
    local st = MISSIONS._state[id]
    MISSIONS._enabled[id] = true
    -- Starting an arc re-routes by its saved flags (Rezkov's init sends a finished arc straight
    -- back to "done"), so force it active before the reset clears those flags.
    MISSIONS._status[id] = "active"
    if M.gm_reset then
        local ok, err = pcall(M.gm_reset, st, phase_name)
        if not ok then log("[MISSIONS] " .. id .. " gm_reset error: " .. tostring(err)) end
    end
    if M.completed and not opts.skip_completed then
        for _, p in ipairs(M.phase_order or {}) do
            if p == phase_name then break end
            if M.completed[p] and not (opts.skip and opts.skip[p]) then
                local ok, err = pcall(M.completed[p], st)
                if not ok then log("[MISSIONS] " .. id .. ".completed[" .. p .. "] error: " .. tostring(err)) end
            end
        end
    end
    if setup then
        local ok, err = pcall(setup, st)
        if not ok then log("[MISSIONS] " .. id .. " gm setup error: " .. tostring(err)) end
    end
    MISSIONS._gm_jumping = true
    local ok, err = pcall(MISSIONS.phase, id, phase_name)
    MISSIONS._gm_jumping = false
    if not ok then log("[MISSIONS] " .. id .. " gm jump error: " .. tostring(err)) end
    MISSIONS._syncScienceDB()
end

-- Bring the Science database in line with the campaign flags after a GM state change
-- (entries for states the arc is no longer in are removed or relocked; see sciencedb.lua).
function MISSIONS._syncScienceDB()
    if SCIDB and SCIDB.sync then
        local ok, err = pcall(SCIDB.sync)
        if not ok then log("[MISSIONS] SCIDB.sync error: " .. tostring(err)) end
    end
end

-- Reset an arc to "never happened", from any status (active, done or waiting): M.gm_reset with
-- no target (world, timers, flags), stop it, clear EVERY saved flag of the arc (its "done" flag
-- included, whatever gm_reset keeps), rebuild its state table, leave it waiting (inactive) and
-- resync the Science database so nothing the arc revealed remains. Enabled is left as it was.
function MISSIONS.gmResetArc(id)
    local M = MISSIONS._registry[id]
    if not M then return end
    if M.gm_reset then
        local ok, err = pcall(M.gm_reset, MISSIONS._state[id] or {}, nil)
        if not ok then log("[MISSIONS] " .. id .. " gm_reset error: " .. tostring(err)) end
    end
    if MISSIONS._status[id] == "active" then
        MISSIONS.cancel(id)
    elseif MISSIONS._status[id] == "done" and M.on_cancel then
        pcall(M.on_cancel, MISSIONS._state[id] or {})
    end
    MISSIONS.gmClearFlags(id)
    MISSIONS._status[id]    = "inactive"
    MISSIONS._cur_phase[id] = nil
    MISSIONS._state[id]     = M.init_state and M.init_state() or {}
    MISSIONS._unload(id)   -- an enabled arc loads again next frame (fresh seeds)
    MISSIONS._syncScienceDB()
end

-- Default "-> Inactive": reset the arc (gmResetArc) and keep it from re-triggering until re-enabled.
function MISSIONS.gmDeactivate(id)
    MISSIONS.gmResetArc(id)
    MISSIONS.setEnabled(id, false)
end

-- The GM's "Enable arc" / "Disable arc" button: either way the arc is reset first (gmResetArc),
-- so a finished arc ("done", or its done flag from an earlier session) starts over when enabled.
function MISSIONS.gmToggleEnabled(id)
    if not MISSIONS._registry[id] then return end
    local on = MISSIONS._enabled[id]
    MISSIONS.gmResetArc(id)
    MISSIONS.setEnabled(id, not on)
end

-- The phase each GM jump button goes to (ARC.jumper records it): fn -> phase. Weak keys.
MISSIONS._jumpTo = MISSIONS._jumpTo or setmetatable({}, {__mode = "k"})

-- Is this GM state button the arc's current state? (The GM screen shows it "▶ ..." instead of "→ ...".)
-- An entry may say so itself (`current = function() ... end`, for two buttons that land in one phase);
-- otherwise: a phase button while the arc is running in that phase; a "done" button when the arc is
-- finished (now, or in an earlier session) with that outcome: the entry's `outcome`, or its key's
-- "done_<outcome>", matched against the start of MISSIONS.outcome(id). A waiting or disabled arc has none.
function MISSIONS.isCurrentState(id, def)
    if not MISSIONS._enabled[id] then return false end
    if def.current then
        local ok, v = pcall(def.current)
        return ok and v and true or false
    end
    local target = MISSIONS._jumpTo[def.fn]
    if not target then return false end
    local status = MISSIONS._status[id]
    if target == "done" then
        local outcome = MISSIONS.outcome(id)
        if not outcome or status == "active" then return false end
        local want = def.outcome or (def.key and def.key:match("^done_(.+)$"))
        return want ~= nil and outcome:sub(1, #want) == want
    end
    return status == "active" and MISSIONS._cur_phase[id] == target
end

-- GM detail screen, same shape for every arc:
--   <- Missions | Mission criteria (what it is, then its conditions) | Mission state
--   the state buttons from M.gm_states, in the arc's order: "→ Name" jumps there; the arc's current
--   state shows "▶ Name" (MISSIONS.isCurrentState; a waiting or disabled arc has none)
--   Disable (reset it and keep it off) / Enable (reset it and let it start on its own again)
--   phase helpers from M.gm_actions entries that carry `phases = {...}`
-- M.gm_states = { {key=, label="→ Name" (max 18 chars), fn=function(st) end, [outcome=], [current=]}, ... }
-- fn runs after the mission is made active (a fresh state table when it had to be started).
function MISSIONS._showDetail(id, backToMainFn)
    local M      = MISSIONS._registry[id]
    local status = MISSIONS._status[id]
    local phase  = MISSIONS._cur_phase[id]
    local st     = MISSIONS._state[id]
    if not M then return end

    clearGMFunctions()
    addGMFunction("← Missions", function()
        MISSIONS._showList(backToMainFn)
    end)

    if M.triggers and not M.no_criteria_button then
        addGMFunction("Mission criteria", function()
            addGMMessage(MISSIONS._criteriaText(id))
        end)
    end
    addGMFunction("Mission state", function()
        addGMMessage(MISSIONS._stateText(id))
    end)

    if M.gm_states then
        for _, d in ipairs(M.gm_states) do
            local def = d
            local lbl = def.label
            if MISSIONS.isCurrentState(id, def) then lbl = tostring(lbl):gsub("^→", "▶") end
            addGMFunction(MISSIONS._gmLabel(lbl, id), function()
                MISSIONS._ensureActive(id)
                MISSIONS._enabled[id] = true
                -- fn typically calls MISSIONS.gmJump(id, phase, setup, opts)
                local ok, err = pcall(def.fn, MISSIONS._state[id])
                if not ok then log("[MISSIONS] " .. id .. " gm state '" .. tostring(def.label) .. "' error: " .. tostring(err)) end
                globalMessage("[GM] " .. M.name .. ": " .. tostring(def.label) .. ".", 4)
                MISSIONS._showDetail(id, backToMainFn)
            end)
        end
    elseif status == "inactive" or status == "triggered" then
        -- Arcs without gm_states keep the old Start / phase-jump / Cancel buttons.
        addGMFunction("Start " .. M.name, function()
            MISSIONS.start(id)
            MISSIONS._showDetail(id, backToMainFn)
        end)
    elseif status == "active" and M.phase_order then
        for _, pname in ipairs(M.phase_order) do
            local pdef = M.phases[pname]
            if pdef and not pdef.no_skip and pname ~= phase then
                local pn = pname
                addGMFunction("> " .. pn, function()
                    MISSIONS._gm_jumping = true   -- legacy GM skip: exempt from the linear check
                    pcall(MISSIONS.phase, id, pn)
                    MISSIONS._gm_jumping = false
                    MISSIONS._showDetail(id, backToMainFn)
                end)
            end
        end
        if not M.no_auto_cancel then
            addGMFunction("Cancel arc", function()
                MISSIONS.cancel(id)
                MISSIONS._showDetail(id, backToMainFn)
            end)
        end
    end

    -- Enabled or disabled: a switch, not a state. Either way the arc is reset (gmResetArc). Disabled, it
    -- never starts; enabled again, it starts on its own once its conditions are met.
    local on = MISSIONS._enabled[id]
    addGMFunction(on and "Disable" or "Enable", function()
        if on then MISSIONS.gmDeactivate(id) else MISSIONS.gmToggleEnabled(id) end
        globalMessage("[GM] " .. M.name .. ": reset and " .. (on and "disabled" or "enabled") .. ".", 4)
        MISSIONS._showDetail(id, backToMainFn)
    end)

    -- State-specific helpers ("Complete hack"): only for the phase they apply to.
    if M.gm_actions then
        for _, action in ipairs(M.gm_actions) do
            local a = action
            local show = false
            if a.phases then
                -- "done" and "inactive" (waiting for its triggers) count as phases here
                local cur = status == "done" and "done" or (phase or status)
                for _, p in ipairs(a.phases) do
                    if p == cur then show = true; break end
                end
            elseif not M.gm_states and status == "active" then
                show = true   -- legacy arcs: unscoped actions show while active
            end
            if show then
                local lbl = MISSIONS._gmLabel(type(a.label) == "function" and a.label(st) or a.label, id)
                addGMFunction(lbl, function()
                    pcall(a.fn, MISSIONS._state[id])
                    MISSIONS._showDetail(id, backToMainFn)
                end)
            end
        end
    end
end
