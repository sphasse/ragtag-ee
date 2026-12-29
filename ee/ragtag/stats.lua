-- ee/ragtag/stats.lua
-- Campaign statistics and achievements. Tracks, persistently (in RT.campaign, saved with the
-- campaign): play time, money earned and spent (and by source), jobs accepted / completed /
-- failed by type, regions visited, story arcs (started / completed / cancelled, status,
-- outcome), free-form counters, and achievements.
--
-- Nothing here shows itself to the crew; the GM decides (gm_console.lua). The report builders:
--   STATS.summary()      -> structured table (totals, per-type jobs, regions, arcs, achievements,
--                           plus "this session" deltas)
--   STATS.reportText()   -> the same as a multi-line string (the GM's Campaign Status)
--   STATS.sessionReportText() -> the end-of-session report for the crews (GM "Session report..." ->
--                           "Show the crew" puts it on every console): money by ship, jobs, story, new
--                           achievements, new places, kills, standing, all since this session began.
--
-- Hooks (called from the engines, all defensive: a stats error never breaks gameplay):
--   STATS.jobAccepted(m) / jobCompleted(m) / jobFailed(m)     jobs/_engine.lua
--   STATS.regionEntered(name, first_ever)                     verse.lua
--   STATS.arcEvent(id, "started"|"completed"|"cancelled")     missions/_engine.lua
--   STATS.arc_source = function() return {{id, name, status, phase}, ...} end   (set by the
--       missions engine: the live arc list for STATS.summary; stats never reads MISSIONS)
--   STATS.noteCredits(amount, reason)                         RT.addCredits
--   STATS.update(delta)                                       RT.update (play time, credit deltas, achievements)
-- Free-form: STATS.inc("kills_corsair", 1), STATS.get("kills_corsair").
-- Kills: every "combat_kill" event (a ship RT.reportKills watches, destroyed by a player ship) counts
-- as STATS.killKey(faction), e.g. "kills_shroud_raiders". Warp jammers the crew destroys count as
-- "jammers_destroyed" (PROX.makeJammer). Launches destroyed in a fight count as "launches_lost" (core/shuttle.lua).
--
-- Achievements: ACH.define{id, name, desc, hidden, category, check = function(S) return bool end}
-- is evaluated every few seconds; ACH.award(id) grants one directly (from an arc or event).
-- Awards persist. ACH.announce (on) puts "[Achievement] Name: what it was for" in every player ship's
-- log (Relay reads it); the Science database's Achievements entry lists them all (world/sciencedb.lua).

STATS = STATS or {}
ACH   = ACH   or {}

STATS.VERSION = 1
ACH.announce  = true    -- tell the crew in the ship log (Relay)
ACH.defs      = ACH.defs or {}
ACH.order     = ACH.order or {}

local function _guard(name, fn)
    return function(...)
        local ok, res = pcall(fn, ...)
        if not ok then log("[STATS] " .. name .. " error: " .. tostring(res)) end
        return res
    end
end

local function _tbl(parent, key)
    if type(parent[key]) ~= "table" then parent[key] = {} end
    return parent[key]
end

-- Make sure the persisted tables exist (toJSON/fromJSON can turn empty tables into arrays).
function STATS.ensure()
    local c = RT.campaign
    if not c then return nil end
    local s = _tbl(c, "stats")
    s.version         = s.version or STATS.VERSION
    s.play_seconds    = s.play_seconds    or 0
    s.sessions        = s.sessions        or 0
    s.credits_earned  = s.credits_earned  or 0
    s.credits_spent   = s.credits_spent   or 0
    _tbl(s, "earned_by")     -- source -> credits (jobs, survey, other attributed sources)
    local jobs = _tbl(s, "jobs")
    _tbl(jobs, "accepted"); _tbl(jobs, "completed"); _tbl(jobs, "failed"); _tbl(jobs, "earned")
    s.story_jobs_completed = s.story_jobs_completed or 0
    _tbl(s, "regions")       -- name -> {visits, first_at}
    _tbl(s, "arcs")          -- id -> {started, completed, cancelled, last, outcome}
    _tbl(s, "counters")
    _tbl(c, "achievements")  -- id -> {at, session}
    return s
end

local function _s() return STATS.ensure() end

-- ── Free-form counters ───────────────────────────────────────────────────────
STATS.inc = _guard("inc", function(key, n)
    local s = _s(); if not s then return end
    s.counters[key] = (s.counters[key] or 0) + (n or 1)
end)

function STATS.get(key)
    local s = _s(); if not s then return 0 end
    return s.counters[key] or 0
end

-- ── Money ────────────────────────────────────────────────────────────────────
-- Totals come from watching each player ship's credit balance (positive change = earned,
-- negative = spent), so every source is counted, including pod pickups that bypass
-- RT.addCredits. addCredits also reports a source label so the report can split it.
STATS._bal = STATS._bal or {}   -- callsign -> last seen balance

STATS.noteCredits = _guard("noteCredits", function(amount, reason)
    if not amount or amount <= 0 then return end
    local s = _s(); if not s then return end
    local src = "other"
    if type(reason) == "string" then
        if reason:find("^job") then src = "jobs"
        elseif reason:find("survey") then src = "survey"
        end
    end
    s.earned_by[src] = (s.earned_by[src] or 0) + amount
end)

local function _pollCredits()
    local s = _s(); if not s then return end
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) then
            local cs = p:getCallSign()
            local bal = RT.credits(p)
            local last = STATS._bal[cs]
            if last ~= nil then
                if bal > last then s.credits_earned = s.credits_earned + (bal - last)
                elseif bal < last then s.credits_spent = s.credits_spent + (last - bal) end
            end
            STATS._bal[cs] = bal
        end
    end
end

-- ── Jobs ─────────────────────────────────────────────────────────────────────
local function _jobType(m) return (m and m.type) or "unknown" end

STATS.jobAccepted = _guard("jobAccepted", function(m)
    local s = _s(); if not s then return end
    local t = _jobType(m)
    s.jobs.accepted[t] = (s.jobs.accepted[t] or 0) + 1
end)

STATS.jobCompleted = _guard("jobCompleted", function(m)
    local s = _s(); if not s then return end
    local t = _jobType(m)
    s.jobs.completed[t] = (s.jobs.completed[t] or 0) + 1
    s.jobs.earned[t]    = (s.jobs.earned[t] or 0) + (m.reward or 0)
    if m.story then s.story_jobs_completed = s.story_jobs_completed + 1 end
end)

STATS.jobFailed = _guard("jobFailed", function(m)
    local s = _s(); if not s then return end
    local t = _jobType(m)
    s.jobs.failed[t] = (s.jobs.failed[t] or 0) + 1
end)

-- ── Regions ──────────────────────────────────────────────────────────────────
STATS.regionEntered = _guard("regionEntered", function(name, first_ever)
    local s = _s(); if not s or not name then return end
    local r = s.regions[name]
    if not r then
        r = {visits = 0, first_at = math.floor(s.play_seconds)}
        s.regions[name] = r
    end
    r.visits = r.visits + 1
end)

-- ── Story arcs ───────────────────────────────────────────────────────────────
STATS.arcEvent = _guard("arcEvent", function(id, event)
    local s = _s(); if not s then return end
    local a = s.arcs[id]
    if not a then a = {started = 0, completed = 0, cancelled = 0}; s.arcs[id] = a end
    if event == "started" then
        a.started = a.started + 1; a.last = "active"
    elseif event == "completed" then
        a.completed = a.completed + 1; a.last = "completed"
        local f = RT.flag and RT.flag(id .. "_arc_done")
        if f then a.outcome = tostring(f) end
    elseif event == "cancelled" then
        a.cancelled = a.cancelled + 1; a.last = "cancelled"
    end
end)

-- ── Achievements ─────────────────────────────────────────────────────────────
function ACH.define(def)
    assert(def.id and def.name, "ACH.define needs id and name")
    if not ACH.defs[def.id] then ACH.order[#ACH.order + 1] = def.id end
    ACH.defs[def.id] = def
end

function ACH.has(id)
    local c = RT.campaign
    return c ~= nil and type(c.achievements) == "table" and c.achievements[id] ~= nil
end

ACH.award = _guard("award", function(id)
    if ACH.has(id) then return false end
    local s = _s(); if not s then return false end
    local def = ACH.defs[id]
    RT.campaign.achievements[id] = {at = math.floor(s.play_seconds), session = s.sessions}
    log("[ACH] earned: " .. (def and def.name or id))
    if ACH.announce and def then
        RT.shipLog("[Achievement] " .. def.name .. ": " .. (def.desc or ""), "#FFD060")
    end
    RT.emit("achievement", {id = id, name = def and def.name or id}, "low")
    RT.saveCampaign()
    return true
end)

-- ── Summary / report ─────────────────────────────────────────────────────────
local function _count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end
local function _sum(t) local n = 0; for _, v in pairs(t or {}) do n = n + v end; return n end
local function _sortedKeys(t)
    local k = {}; for key in pairs(t or {}) do k[#k + 1] = key end; table.sort(k); return k
end

function STATS.jobsCompleted() local s = _s(); return s and _sum(s.jobs.completed) or 0 end

function STATS.summary()
    local s = _s(); if not s then return nil end
    local sum = {
        play_seconds = s.play_seconds, sessions = s.sessions,
        credits = {earned = s.credits_earned, spent = s.credits_spent, by_source = {}},
        jobs = {by_type = {}, completed = _sum(s.jobs.completed), accepted = _sum(s.jobs.accepted),
                failed = _sum(s.jobs.failed), story_completed = s.story_jobs_completed},
        regions = {visited = {}, total = 0},
        arcs = {}, achievements = {earned = {}, total = #ACH.order},
        counters = s.counters,
    }
    local attributed = 0
    for src, v in pairs(s.earned_by) do sum.credits.by_source[src] = v; attributed = attributed + v end
    if s.credits_earned > attributed then
        sum.credits.by_source.other = (sum.credits.by_source.other or 0) + (s.credits_earned - attributed)
    end
    for _, t in ipairs(_sortedKeys(s.jobs.accepted)) do
        sum.jobs.by_type[t] = {accepted = s.jobs.accepted[t], completed = s.jobs.completed[t] or 0,
                               failed = s.jobs.failed[t] or 0, earned = s.jobs.earned[t] or 0}
    end
    for t in pairs(s.jobs.completed) do   -- completed types never "accepted" (e.g. injected)
        if not sum.jobs.by_type[t] then
            sum.jobs.by_type[t] = {accepted = 0, completed = s.jobs.completed[t], failed = 0, earned = s.jobs.earned[t] or 0}
        end
    end
    for _, n in ipairs(_sortedKeys(s.regions)) do
        sum.regions.visited[#sum.regions.visited + 1] = {name = n, visits = s.regions[n].visits}
    end
    sum.regions.total = (VERSE and VERSE.REGIONS and #VERSE.REGIONS) or 0
    -- Arcs: whatever the layer that runs them reports (STATS.arc_source, set by the missions
    -- engine), merged with the saved counters. Core does not know what an arc is beyond this.
    for _, live in ipairs(STATS.arc_source and STATS.arc_source() or {}) do
        local a = s.arcs[live.id] or {started = 0, completed = 0, cancelled = 0}
        local status
        if live.status == "active" then status = "in progress (" .. tostring(live.phase) .. ")"
        elseif live.status == "done" or a.last == "completed" then status = "completed"
        elseif live.status == "triggered" then status = "available"
        elseif a.last == "cancelled" then status = "cancelled"
        else status = "not started" end
        sum.arcs[#sum.arcs + 1] = {id = live.id, name = live.name or live.id, status = status,
            outcome = a.outcome, started = a.started, completed = a.completed, cancelled = a.cancelled}
    end
    for _, id in ipairs(ACH.order) do
        local def = ACH.defs[id]
        if ACH.has(id) then
            sum.achievements.earned[#sum.achievements.earned + 1] = {id = id, name = def.name, desc = def.desc, hidden = def.hidden}
        end
    end
    -- This session
    local b = STATS._s0
    if b then
        sum.session = {
            play_seconds = s.play_seconds - b.play_seconds,
            credits_earned = s.credits_earned - b.credits_earned,
            jobs_completed = sum.jobs.completed - b.jobs_completed,
            regions_new = _count(s.regions) - b.regions,
            achievements_new = _count(RT.campaign.achievements) - b.achievements,
        }
    end
    return sum
end

local function _mmss(sec)
    sec = math.floor(sec or 0)
    return string.format("%dh %02dm", math.floor(sec / 3600), math.floor((sec % 3600) / 60))
end

function STATS.reportText()
    local sum = STATS.summary()
    if not sum then return "No campaign loaded." end
    local L = {}
    L[#L + 1] = "=== Campaign report ==="
    L[#L + 1] = string.format("Play time: %s  (%d session%s)", _mmss(sum.play_seconds), sum.sessions, sum.sessions == 1 and "" or "s")
    if sum.session then
        L[#L + 1] = string.format("This session: %s, +%d cr, %d jobs, %d new regions, %d achievements",
            _mmss(sum.session.play_seconds), sum.session.credits_earned, sum.session.jobs_completed,
            sum.session.regions_new, sum.session.achievements_new)
    end
    L[#L + 1] = ""
    L[#L + 1] = string.format("Money: earned %d, spent %d", sum.credits.earned, sum.credits.spent)
    local srcs = {}
    for _, k in ipairs(_sortedKeys(sum.credits.by_source)) do srcs[#srcs + 1] = k .. " " .. sum.credits.by_source[k] end
    if #srcs > 0 then L[#L + 1] = "  by source: " .. table.concat(srcs, ", ") end
    L[#L + 1] = ""
    L[#L + 1] = string.format("Jobs: %d completed, %d failed, %d accepted (%d story)",
        sum.jobs.completed, sum.jobs.failed, sum.jobs.accepted, sum.jobs.story_completed)
    for _, t in ipairs(_sortedKeys(sum.jobs.by_type)) do
        local j = sum.jobs.by_type[t]
        L[#L + 1] = string.format("  %-10s done %d / taken %d, failed %d, paid %d", t, j.completed, j.accepted, j.failed, j.earned)
    end
    L[#L + 1] = ""
    L[#L + 1] = string.format("Regions visited: %d of %d", #sum.regions.visited, sum.regions.total)
    local names = {}
    for _, r in ipairs(sum.regions.visited) do names[#names + 1] = r.name end
    if #names > 0 then L[#L + 1] = "  " .. table.concat(names, ", ") end
    L[#L + 1] = ""
    L[#L + 1] = "Story arcs:"
    for _, a in ipairs(sum.arcs) do
        L[#L + 1] = string.format("  %s: %s%s", a.name, a.status, a.outcome and (" [" .. a.outcome .. "]") or "")
    end
    L[#L + 1] = ""
    L[#L + 1] = string.format("Achievements: %d of %d", #sum.achievements.earned, sum.achievements.total)
    for _, a in ipairs(sum.achievements.earned) do
        L[#L + 1] = "  * " .. a.name .. (a.desc and (" - " .. a.desc) or "")
    end
    local left = {}
    for _, id in ipairs(ACH.order) do
        local def = ACH.defs[id]
        if def and not def.hidden and not ACH.has(id) then
            left[#left + 1] = "  - " .. def.name .. (def.desc and (" - " .. def.desc) or "")
        end
    end
    if #left > 0 then
        L[#L + 1] = "Still to earn:"
        for _, l in ipairs(left) do L[#L + 1] = l end
    end
    return table.concat(L, "\n")
end

-- ── The end-of-session report (the GM shows it to the crews: GMCONSOLE "Session report...") ───────────
-- What happened since this session started: STATS._s0 (taken on the first frame: money, jobs, regions,
-- achievements, counters) and STATS._s1 (taken once the world has settled, SESSION_SETTLE s in: the arcs'
-- states, each ship's balance, the primary ship's standing). Arcs are named only when the crew finished one or
-- one moved on past its hook this session (an arc lists phases the report keeps quiet in M.report_quiet: the
-- Twelve Fragments before Lisk), so it gives nothing away.
STATS.SESSION_SETTLE = 5
local _QUIET_PHASES = {init = true, hook = true}

local function _copy(t) local o = {}; for k, v in pairs(t or {}) do o[k] = v end; return o end

local function _arcStates()
    local out = {}
    for _, a in ipairs(STATS.arc_source and STATS.arc_source() or {}) do
        out[a.id] = {status = a.status, phase = a.phase, name = a.name, quiet = a.quiet}
    end
    return out
end

local function _settleSnapshot()
    local bal = {}
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) and not (RT.isCraft and RT.isCraft(p)) then bal[p:getCallSign()] = RT.credits(p) end
    end
    local rec = RT.shipRecord and RT.shipRecord()
    STATS._s1 = {arcs = _arcStates(), balances = bal, rep = _copy(rec and rec.reputation)}
end

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

-- Which session of the campaign this is (counted at the session's first frame), or nil before then.
function STATS.sessionNumber()
    local s = _s()
    return s and STATS._s0 and s.sessions or nil
end

-- Sections other layers add to the end of the report (STATS knows nothing of them): fn() -> title, {lines} or nil.
-- The combat plugin's FIGHTS (ENCOUNTER, world/combat/encounter.lua).
STATS._report_sections = STATS._report_sections or {}
function STATS.addReportSection(fn)
    for _, f in ipairs(STATS._report_sections) do if f == fn then return end end
    STATS._report_sections[#STATS._report_sections + 1] = fn
end

-- The report's text (nil before the session's snapshot is taken).
function STATS.sessionReportText()
    local s = _s(); local b0, b1 = STATS._s0, STATS._s1
    if not (s and b0) then return nil end
    local L = {}
    L[#L + 1] = string.format("END OF SESSION %d  (%s played)", s.sessions, _mmss(s.play_seconds - b0.play_seconds))
    -- Money, by ship.
    L[#L + 1] = ""
    L[#L + 1] = "MONEY"
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) and not (RT.isCraft and RT.isCraft(p)) then
            local cs, now = p:getCallSign(), RT.credits(p)
            local was = b1 and b1.balances[cs]
            L[#L + 1] = string.format("  %s: %s cr%s", cs, _cr(now),
                was and string.format("  (%s%s this session)", now >= was and "+" or "", _cr(now - was)) or "")
        end
    end
    L[#L + 1] = string.format("  Earned %s cr, spent %s cr", _cr(s.credits_earned - b0.credits_earned),
        _cr(s.credits_spent - b0.credits_spent))
    -- Jobs.
    local done, failed, kinds = 0, 0, {}
    for t, n in pairs(s.jobs.completed) do
        local d = n - (b0.jobs_by_type[t] or 0)
        if d > 0 then done = done + d; kinds[#kinds + 1] = t .. " " .. d end
    end
    table.sort(kinds)
    failed = _sum(s.jobs.failed) - (b0.jobs_failed or 0)
    L[#L + 1] = ""
    L[#L + 1] = "JOBS"
    L[#L + 1] = string.format("  %d done%s%s", done, #kinds > 0 and (": " .. table.concat(kinds, ", ")) or "",
        failed > 0 and string.format("; %d failed", failed) or "")
    -- Story.
    local story = {}
    if b1 then
        for id, now in pairs(_arcStates()) do
            local was = b1.arcs[id] or {}
            local quiet = now.quiet or {}
            if now.status == "done" and was.status ~= "done" then
                local o = RT.flag(id .. "_arc_done")
                story[#story + 1] = "  Finished: " .. tostring(now.name)
                    .. ((type(o) == "string") and (" (" .. o:gsub("_", " ") .. ")") or "")
            elseif now.status == "active" and now.phase ~= was.phase and not _QUIET_PHASES[now.phase or "init"]
                    and not quiet[now.phase or ""] then
                story[#story + 1] = "  Under way: " .. tostring(now.name)
            end
        end
    end
    table.sort(story)
    if #story > 0 then
        L[#L + 1] = ""
        L[#L + 1] = "STORY"
        for _, l in ipairs(story) do L[#L + 1] = l end
    end
    -- Achievements earned this session.
    local new = {}
    for _, id in ipairs(ACH.order) do
        if ACH.has(id) and not b0.achievement_ids[id] then
            local def = ACH.defs[id]
            new[#new + 1] = "  * " .. def.name .. (def.desc and (": " .. def.desc) or "")
        end
    end
    if #new > 0 then
        L[#L + 1] = ""
        L[#L + 1] = "NEW ACHIEVEMENTS"
        for _, l in ipairs(new) do L[#L + 1] = l end
    end
    -- Places, kills, standing.
    local places = {}
    for name in pairs(s.regions) do if not b0.region_names[name] then places[#places + 1] = name end end
    table.sort(places)
    local kills = {}
    for k, v in pairs(s.counters) do
        local d = v - (b0.counters[k] or 0)
        if k:find("^kills_") and d > 0 then
            kills[#kills + 1] = k:gsub("^kills_", ""):gsub("_", " ") .. " " .. d
        end
    end
    table.sort(kills)
    local rep = {}
    local rec = RT.shipRecord and RT.shipRecord()
    for f, v in pairs(rec and rec.reputation or {}) do
        local d = v - ((b1 and b1.rep[f]) or 0)
        if b1 and d ~= 0 then rep[#rep + 1] = string.format("%s %s%d", f, d > 0 and "+" or "", d) end
    end
    table.sort(rep)
    if #places > 0 or #kills > 0 or #rep > 0 then
        L[#L + 1] = ""
        L[#L + 1] = "THE DRIFT"
        if #places > 0 then L[#L + 1] = "  New places: " .. table.concat(places, ", ") end
        if #kills > 0 then L[#L + 1] = "  Ships destroyed: " .. table.concat(kills, ", ") end
        if #rep > 0 then L[#L + 1] = "  Standing: " .. table.concat(rep, ", ") end
    end
    for _, fn in ipairs(STATS._report_sections) do
        local ok, title, lines = pcall(fn)
        if ok and title and lines and #lines > 0 then
            L[#L + 1] = ""
            L[#L + 1] = title
            for _, l in ipairs(lines) do L[#L + 1] = l end
        end
    end
    return table.concat(L, "\n")
end

-- ── Per-frame ────────────────────────────────────────────────────────────────
STATS._ach_next = 0
STATS.update = _guard("update", function(delta)
    local s = _s(); if not s then return end
    if not STATS._s0 then   -- first frame of this run: snapshot for "this session" deltas
        s.sessions = s.sessions + 1
        local ids = {}
        for id in pairs(RT.campaign.achievements) do ids[id] = true end
        local names = {}
        for name in pairs(s.regions) do names[name] = true end
        STATS._s0 = {play_seconds = s.play_seconds, credits_earned = s.credits_earned,
                     jobs_completed = _sum(s.jobs.completed), regions = _count(s.regions),
                     achievements = _count(RT.campaign.achievements),
                     credits_spent = s.credits_spent, jobs_by_type = _copy(s.jobs.completed),
                     jobs_failed = _sum(s.jobs.failed), counters = _copy(s.counters),
                     achievement_ids = ids, region_names = names}
    end
    s.play_seconds = s.play_seconds + delta
    _pollCredits()
    local now = getScenarioTime()
    if not STATS._s1 and now >= STATS.SESSION_SETTLE then _settleSnapshot() end
    if now >= STATS._ach_next then
        STATS._ach_next = now + 5
        for _, id in ipairs(ACH.order) do
            local def = ACH.defs[id]
            if def.check and not ACH.has(id) then
                local ok, res = pcall(def.check, s)
                if ok and res then ACH.award(id) end
            end
        end
    end
end)

-- ── Initial achievements (derived from tracked stats and arc results) ────────
-- How many of the board's job types the crew has completed at least once. Only registered types count, so a type
-- that is removed or renamed can't stand in for a new one. The job board tells STATS each type it registers
-- (STATS.addJobType, from JOBS.register; 2026-12-29: STATS used to ask JOBS.types(), a reach up from core).
STATS._job_types = STATS._job_types or {}
function STATS.addJobType(t)
    for _, have in ipairs(STATS._job_types) do if have == t then return end end
    STATS._job_types[#STATS._job_types + 1] = t
end
local function _jobTypes() return STATS._job_types end
local function _typesCompleted(s)
    local n = 0
    for _, t in ipairs(_jobTypes()) do
        if (s.jobs.completed[t] or 0) > 0 then n = n + 1 end
    end
    return n
end

-- The counter a faction's kills go in: "Shroud Raiders" -> "kills_shroud_raiders". A kill made while
-- a ship flies under a disguise faction counts for the real one ("Concord Hostile" -> Concord).
local _REAL = {["Concord Hostile"] = "Concord", ["Corsair Friendly"] = "Corsairs"}
function STATS.killKey(faction)
    faction = _REAL[faction] or tostring(faction or "unknown")
    return "kills_" .. faction:lower():gsub("[^%w]+", "_")
end
RT.on(function(ev)
    if ev.type == "combat_kill" then STATS.inc(STATS.killKey(ev.data.faction), 1) end
end)

-- What the upgrades fitted to every ship in the campaign cost (all ship records: the primary's and
-- every other ship's), at the catalogue price. Achievements, once earned, stay earned.
function STATS.upgradeValue()
    local c = RT.campaign
    if not c then return 0 end
    local total = 0
    local function add(list)
        for _, id in ipairs(type(list) == "table" and list or {}) do
            local u = RT.upgradeById and RT.upgradeById(id)
            total = total + (u and u.cost or 0)
        end
    end
    add(c.upgrades)
    for _, e in ipairs(type(c.extra_ships) == "table" and c.extra_ships or {}) do add(e.upgrades) end
    return total
end

ACH.define{id = "first_contract", name = "First Contract", category = "jobs",
    desc = "Complete your first job.",
    check = function(s) return _sum(s.jobs.completed) >= 1 end}
ACH.define{id = "steady_work", name = "Steady Work", category = "jobs",
    desc = "Complete 10 jobs.",
    check = function(s) return _sum(s.jobs.completed) >= 10 end}
ACH.define{id = "old_hand", name = "Old Hand", category = "jobs",
    desc = "Complete 50 jobs.",
    check = function(s) return _sum(s.jobs.completed) >= 50 end}
ACH.define{id = "lifer", name = "Lifer", category = "jobs",
    desc = "Complete 100 jobs.",
    check = function(s) return _sum(s.jobs.completed) >= 100 end}
ACH.define{id = "jack_of_all_trades", name = "Jack of All Trades", category = "jobs",
    desc = "Complete every type of job at least once.",
    check = function(s)
        local total = #_jobTypes()
        return total > 0 and _typesCompleted(s) >= total
    end}
-- The tow job (jobs/tow.lua): broken-down ships brought home.
ACH.define{id = "we_got_a_call", name = "We Got a Call", category = "jobs",
    desc = "Tow a broken-down ship home.",
    check = function(s) return (s.jobs.completed.tow or 0) >= 1 end}
ACH.define{id = "recovery_crew", name = "Recovery Crew", category = "jobs",
    desc = "Tow 10 broken-down ships home.",
    check = function(s) return (s.jobs.completed.tow or 0) >= 10 end}
ACH.define{id = "pay_day", name = "Pay Day", category = "money",
    desc = "Earn 1,000 credits in total.",
    check = function(s) return s.credits_earned >= 1000 end}
ACH.define{id = "deep_pockets", name = "Deep Pockets", category = "money",
    desc = "Earn 5,000 credits in total.",
    check = function(s) return s.credits_earned >= 5000 end}
ACH.define{id = "shiny", name = "Shiny", category = "money",   -- (the user, 2026-12-23)
    desc = "Earn 100,000 credits in total.",
    check = function(s) return s.credits_earned >= 100000 end}
-- Ship upgrades: what the fitted upgrades cost, every ship together.
ACH.define{id = "fresh_paint", name = "Fresh Paint", category = "ship",
    desc = "Fit 1,000 credits' worth of upgrades.",
    check = function() return STATS.upgradeValue() >= 1000 end}
ACH.define{id = "custom_job", name = "Custom Job", category = "ship",
    desc = "Fit 5,000 credits' worth of upgrades.",
    check = function() return STATS.upgradeValue() >= 5000 end}
ACH.define{id = "ship_of_theseus", name = "Ship of Theseus", category = "ship",
    desc = "Fit 10,000 credits' worth of upgrades.",
    check = function() return STATS.upgradeValue() >= 10000 end}
-- The launch (core/shuttle.lua; the user, 2026-12-23).
ACH.define{id = "man_overboard", name = "Man Overboard", category = "ship",
    desc = "Lose a launch in a fight.",
    check = function() return STATS.get("launches_lost") >= 1 end}
-- Combat.
ACH.define{id = "clear_signal", name = "Clear Signal", category = "combat",
    desc = "Destroy a warp jammer.",
    check = function() return STATS.get("jammers_destroyed") >= 1 end}
ACH.define{id = "jammer_junkyard", name = "Jammer Junkyard", category = "combat",
    desc = "Destroy 10 warp jammers.",
    check = function() return STATS.get("jammers_destroyed") >= 10 end}
ACH.define{id = "lights_in_the_shroud", name = "Lights in the Shroud", category = "combat",
    desc = "Destroy 5 Shroud Raider ships.",
    check = function() return STATS.get(STATS.killKey("Shroud Raiders")) >= 5 end}
ACH.define{id = "shroud_hunter", name = "Shroud Hunter", category = "combat",
    desc = "Destroy 20 Shroud Raider ships.",
    check = function() return STATS.get(STATS.killKey("Shroud Raiders")) >= 20 end}
ACH.define{id = "cartographer", name = "Cartographer", category = "exploration",
    desc = "Visit every region of the Drift.",
    check = function(s)
        local total = VERSE and VERSE.REGIONS and #VERSE.REGIONS or 0
        return total > 0 and _count(s.regions) >= total
    end}
ACH.define{id = "into_the_teeth", name = "Into the Teeth", category = "exploration",
    desc = "Enter a deadly region.",
    check = function(s)
        if not (VERSE and VERSE.REGIONS) then return false end
        for _, r in ipairs(VERSE.REGIONS) do
            if (r.danger or 0) >= 3 and s.regions[r.name] then return true end
        end
        return false
    end}
ACH.define{id = "nothing_to_see", name = "Nothing to See Here", category = "exploration",
    desc = "Swap in a fake transponder code.",
    check = function(s) return STATS.get("transponder_swaps") >= 1 end}
-- Story-arc achievements are defined by the arcs themselves (ee/ragtag/missions/<arc>.lua).
