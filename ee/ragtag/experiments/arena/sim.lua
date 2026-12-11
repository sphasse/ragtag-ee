-- ee/ragtag/experiments/arena/sim.lua
-- SIM: unattended fights in the Combat Arena, one after another. An AI-flown Light Freighter with a chosen
-- loadout of the Drift's upgrades (the stand-in, ARENA.state.side) meets each matchup in a series, a few
-- times over, at the arena's distance, faction and trim. Every fight is logged by BOUT with source "sim"
-- (plus sim_series, sim_run, sim_loadout), and a summary goes to the GM at the end:
--   tools/fight_stats.py --source sim --sim   reads them back.
-- The AI flies nothing like a crew (no power or coolant, no repairs, no kiting), so the results rank
-- enemies and groups against each other, and test MATCH's R against outcomes; they are not how hard a fight
-- feels to people. Fights run far from the real player ships (SIM.HOME), which take no part.
--
-- Mirror matches (kind "mirror"): each ship type against its twin, both flown by the engine's AI (or the
-- stand-in by PILOT): even on paper (R 1), so the spread of the outcomes is the fights' natural noise.
-- Dials (SIM.state.dials): every matchup is fought at each difficulty dial in the list (TRIM.dialSettings, on
-- the enemies only), so a series measures how far the dial moves wins, hull lost and fight length.
-- tools/combat_lab.py runs series in several headless games at once (SIM.shard: this game's share of them).
-- Loaded by the arena scenario after arena.lua; ticked from its update(). Test: tests/core/sim.lua.

SIM = SIM or {}

local U = 1000
SIM.HOME = {0, 120000}       -- where the stand-in fights: 120U south of the arena's player ships
SIM.MAX_SECS = 240           -- a fight not over by then is logged as "timeout"
SIM.GAP_SECS = 3             -- between fights
SIM.REPEATS = 3
SIM.REPEATS_MAX = 10
SIM.SPREAD = {0.5, 0.7, 0.9, 1.1, 1.3, 1.6, 2.0, 2.6}   -- target R for the "spread" series
SIM.NAME = "SIM"

-- Loadouts: upgrade ids (RT.UPGRADES) given to the stand-in. Only what changes a fight: crew, sensors and
-- probes do nothing for an AI ship.
SIM.LOADOUTS = {
    {id = "decent", label = "Decent (the sandbox Magpie, 2026-11-30)",
     upgrades = {"engine_tune", "reactor_overhaul", "missile_racks", "combat_thrusters", "hull_plating",
                 "forward_beams", "beam_coils", "hull_plating_2", "heavy_beams", "beam_coils_2"}},
    {id = "stock", label = "Stock Light Freighter", upgrades = {}},
    {id = "strong", label = "Strong (decent + Shield II, Turn II, Accel II, bow tube)",
     upgrades = {"engine_tune", "reactor_overhaul", "missile_racks", "combat_thrusters", "hull_plating",
                 "forward_beams", "beam_coils", "hull_plating_2", "heavy_beams", "beam_coils_2",
                 "shield_mk2", "maneuver_thrusters", "maneuver_thrusters_2", "impulse_accel", "impulse_accel_2",
                 "front_tube"}},
}
SIM.KINDS = {
    {id = "singles", label = "Each ship type alone"},
    {id = "mirror",  label = "Each ship type vs its twin"},
    {id = "roster",  label = "The arena's roster"},
    {id = "spread",  label = "A spread of groups, R 0.5 to 2.6"},
}
-- The dial lists the GM can pick (TRIM.dialSettings on the enemies; 1 = as built). The first, none, fights
-- with the arena's own trim (Trim...).
SIM.DIAL_SETS = {{}, {1.0}, {0.8, 1.0, 1.25, 1.5}, {1.0, 1.5}}

function SIM.reset()
    SIM.state = {phase = "idle", loadout = SIM.LOADOUTS[1].id, repeats = SIM.REPEATS, queue = {}, i = 0,
                 results = {}, order = {}, series = 0, dials = SIM.DIAL_SETS[1],
                 shard = nil,   -- {i, n}: only every n-th matchup from the i-th (tools/combat_lab.py)
                 pilot = nil}   -- nil: the engine's AI flies the stand-in; else a PILOT skill id
end

function SIM.dialsText(d)
    local parts = {}
    for _, v in ipairs(d or SIM.state.dials) do parts[#parts + 1] = string.format("%.2f", v) end
    return #parts > 0 and table.concat(parts, ", ") or "the arena's trim"
end

function SIM.cycleDials()
    local i = 1
    for k, d in ipairs(SIM.DIAL_SETS) do if SIM.dialsText(d) == SIM.dialsText() then i = k end end
    SIM.state.dials = SIM.DIAL_SETS[i % #SIM.DIAL_SETS + 1]
    return SIM.state.dials
end
if not SIM.state then SIM.reset() end

local function _now() return getScenarioTime() end

function SIM.loadout(id)
    for _, l in ipairs(SIM.LOADOUTS) do if l.id == (id or SIM.state.loadout) then return l end end
    return SIM.LOADOUTS[1]
end

function SIM.cycleLoadout()
    local i = 1
    for k, l in ipairs(SIM.LOADOUTS) do if l.id == SIM.state.loadout then i = k end end
    SIM.state.loadout = SIM.LOADOUTS[i % #SIM.LOADOUTS + 1].id
    return SIM.state.loadout
end

function SIM.running() return SIM.state.phase ~= "idle" end

-- Who flies the stand-in: the engine's AI -> each PILOT skill -> the engine's AI.
function SIM.cyclePilot()
    if not PILOT then SIM.state.pilot = nil; return nil end
    local cur = SIM.state.pilot
    if not cur then SIM.state.pilot = PILOT.SKILLS[1].id; return SIM.state.pilot end
    for i, sk in ipairs(PILOT.SKILLS) do
        if sk.id == cur then
            SIM.state.pilot = PILOT.SKILLS[i + 1] and PILOT.SKILLS[i + 1].id or nil
            return SIM.state.pilot
        end
    end
    SIM.state.pilot = nil
    return nil
end

function SIM.pilotLabel()
    return SIM.state.pilot and (PILOT.skill(SIM.state.pilot).label .. " (PILOT)") or "engine AI"
end

-- ── The stand-in ─────────────────────────────────────────────────────────────
-- An AI Light Freighter with the loadout's upgrades and full missile racks, at (x, y), idle. Faction and
-- callsign default to the crews' faction and "SIM <loadout>" (the arena's duelist passes its own). With
-- `template` (a mirror match's twin), that ship type as built instead: no upgrades.
function SIM.makeShip(x, y, heading, loadout_id, faction, callsign, template)
    local l = SIM.loadout(loadout_id)
    local s = CpuShip():setTemplate(template or "Light Freighter"):setFaction(faction or RT.PLAYER_FACTION)
    s:setCallSign(callsign or (SIM.NAME .. " " .. (template or l.id)))
    s:setPosition(x, y)
    s:setHeading(heading or 0)
    s:orderIdle()
    if not template then RT.applyUpgrades(s, l.upgrades) end
    s:setHull(s:getHullMax())
    pcall(function()
        local levels = {}
        for i = 0, (s:getShieldCount() or 0) - 1 do levels[#levels + 1] = s:getShieldMax(i) end
        if #levels > 0 then s:setShields(table.unpack(levels)) end
    end)
    for _, w in ipairs(ARENA.MISSILES) do
        pcall(function() s:setWeaponStorage(w, s:getWeaponStorageMax(w)) end)
    end
    return s
end

-- ── Series ───────────────────────────────────────────────────────────────────
-- The groups a series of `kind` fights (each a list of type names, with a label), or nil and why not.
function SIM.groups(kind)
    if kind == "singles" or kind == "mirror" then
        local out = {}
        for _, name in ipairs(ARENA.templates()) do
            -- Ships that move: no gun platforms (a hacking job's Defense platform)
            if not MATCH or (MATCH.typePower(name).speed or 0) > 0 then out[#out + 1] = {name} end
        end
        return out
    elseif kind == "roster" then
        local list = ARENA.rosterList()
        if #list == 0 then return nil, "The roster is empty: add enemies first (Enemies...)." end
        return {list}
    elseif kind == "spread" then
        if not MATCH then return nil, "MATCH is not loaded." end
        local s = SIM.makeShip(-980000, -980000, 0)   -- measured out of the way
        local crew = MATCH.crewPower({s})
        s:destroy()
        local scored = {}
        for _, g in ipairs(MATCH.groups(ARENA.templates())) do
            local R = MATCH.ratio(crew, g, 1)
            if R > 0 and R < math.huge then scored[#scored + 1] = {group = g, r = R} end
        end
        local out, used = {}, {}
        for _, target in ipairs(SIM.SPREAD) do
            local best, bd
            for _, sc in ipairs(scored) do
                local key = MATCH.groupText(sc.group)
                local d = math.abs(math.log(sc.r / target))
                if not used[key] and (not bd or d < bd) then best, bd = sc, d end
            end
            if best then used[MATCH.groupText(best.group)] = true; out[#out + 1] = best.group end
        end
        return out
    end
    return nil, "Unknown series: " .. tostring(kind)
end

-- Start a series: each group, SIM.state.repeats times (all of one group before the next). Returns the number
-- of fights queued, or nil and why not.
function SIM.start(kind)
    if SIM.running() then return nil, "A series is already running." end
    if ARENA.state.phase == "frozen" or ARENA.state.phase == "fighting" then
        return nil, "Clear the arena's enemies first."
    end
    local groups, why = SIM.groups(kind)
    if not groups then return nil, why end
    if #groups == 0 then return nil, "Nothing to fight." end
    local st = SIM.state
    if st.shard then
        local mine = {}
        for i, g in ipairs(groups) do
            if (i - 1) % st.shard[2] == st.shard[1] - 1 then mine[#mine + 1] = g end
        end
        groups = mine
        if #groups == 0 then return nil, "Nothing in this shard." end
    end
    st.queue, st.results, st.order, st.i = {}, {}, {}, 0
    st.series = st.series + 1
    st.kind = kind
    st.saved_roster = ARENA.state.roster
    st.saved_trim = ARENA.state.trim
    local dials = (TRIM and #st.dials > 0) and st.dials or {false}   -- false: the arena's own trim
    for _, g in ipairs(groups) do
        local text = MATCH and MATCH.groupText(g) or table.concat(g, ", ")
        for _, d in ipairs(dials) do
            local D = d or nil
            local label = text .. (D and string.format(" @ dial %.2f", D) or "")
            if not st.results[label] then
                st.results[label] = {n = 0, won = 0, lost = 0, timeout = 0, secs = 0, hull = 0, r = nil}
                st.order[#st.order + 1] = label
            end
            for _ = 1, st.repeats do
                st.queue[#st.queue + 1] = {group = g, label = label, dial = D,
                                           twin = (kind == "mirror") and g[1] or nil}
            end
        end
    end
    st.phase, st.next_at = "gap", _now()
    ARENA.state.quiet, ARENA.state.source = true, "sim"
    log(string.format("[SIM] series %d (%s, %s, dials %s): %d fights", st.series, kind, st.loadout,
        SIM.dialsText(), #st.queue))
    return #st.queue
end

local function _cleanup()
    local st = SIM.state
    if RT.valid(st.ship) then st.ship:destroy() end
    st.ship = nil
end

-- The next fight: a fresh stand-in at SIM.HOME facing a random way, the group spawned ahead of it, released.
function SIM.launch(entry)
    local st, a = SIM.state, ARENA.state
    _cleanup()
    local heading = math.random(0, 359)
    st.ship = SIM.makeShip(SIM.HOME[1], SIM.HOME[2], heading, nil, nil, nil, entry.twin)
    a.side = {st.ship}
    ARENA.clearRoster()
    for _, name in ipairs(entry.group) do ARENA.add(name, 1) end
    if entry.dial and TRIM then a.trim = TRIM.dialSettings(entry.dial) end
    a.bout_info = {sim_series = st.series, sim_run = st.i, sim_loadout = entry.twin and "twin" or st.loadout,
                   sim_kind = st.kind, sim_pilot = st.pilot or "engine", sim_dial = entry.dial,
                   sim_stand_in = entry.twin or "Light Freighter"}
    if st.pilot and PILOT then
        PILOT.take(st.ship, {skill = st.pilot, foes = function()
            local out = {}
            for _, e in ipairs(a.enemies) do out[#out + 1] = e.ship end
            return out
        end})
    end
    -- A piloted stand-in fights above its numbers: its skill is the crews' skill rating r for MATCH's R.
    -- A mirror match's twin fights above or below its numbers as the enemy does (MATCH.TYPE_FACTOR).
    local r0 = a.skill_r
    if st.pilot and MATCH and MATCH.PILOT_FACTOR[st.pilot] then a.skill_r = MATCH.PILOT_FACTOR[st.pilot] end
    if entry.twin and MATCH then a.skill_r = (a.skill_r or 1) * (MATCH.TYPE_FACTOR[entry.twin] or 1) end
    local n, why = ARENA.spawn()
    a.skill_r = r0
    if not n then return false, why end
    entry.r = a.predicted_r
    local ok, why2 = ARENA.start()
    if not ok then return false, why2 end
    if PILOT and PILOT.isPiloted(st.ship) then PILOT.engage(st.ship) else st.ship:orderRoaming() end
    st.started_at = _now()
    st.phase = "fighting"
    return true
end

local function _record(entry, rows)
    local st = SIM.state
    local res = st.results[entry.label]
    local row = rows and rows[1]
    if not (res and row) then return end
    res.n = res.n + 1
    if row.outcome == "won" then res.won = res.won + 1
    elseif row.outcome == "lost" then res.lost = res.lost + 1
    else res.timeout = res.timeout + 1 end
    res.secs = res.secs + (row.secs or 0)
    res.hull = res.hull + (row.hull_lost_pct or 0)
    res.r = entry.r or res.r
end

-- Per frame (after ARENA.tick).
function SIM.tick(now)
    local st = SIM.state
    if st.phase == "idle" then return end
    now = now or _now()
    if st.phase == "fighting" then
        local entry = st.queue[st.i]
        if ARENA.state.phase == "over" then
            _record(entry, ARENA.state.last_rows)
            ARENA.clear()
        elseif now - (st.started_at or now) > SIM.MAX_SECS then
            _record(entry, ARENA.clear("timeout"))
        else
            return
        end
        _cleanup()
        st.phase, st.next_at = "gap", now + SIM.GAP_SECS
        return
    end
    if st.phase == "gap" and now >= (st.next_at or 0) then
        st.i = st.i + 1
        local entry = st.queue[st.i]
        if not entry then SIM.finish(); return end
        local ok, why = SIM.launch(entry)
        if not ok then
            log("[SIM] fight " .. st.i .. " failed: " .. tostring(why))
            ARENA.clear()
            st.phase, st.next_at = "gap", now + SIM.GAP_SECS
        end
    end
end

-- Stop (or the series is done): the arena is the GM's again; the summary goes to the GM.
function SIM.finish(stopped)
    local st = SIM.state
    if st.phase == "fighting" then
        local entry = st.queue[st.i]
        local rows = ARENA.clear("stopped")
        if not stopped then _record(entry, rows) end
    end
    _cleanup()
    ARENA.state.side, ARENA.state.quiet, ARENA.state.source, ARENA.state.bout_info = nil, nil, nil, nil
    ARENA.state.roster = st.saved_roster or {}
    if st.saved_trim then ARENA.state.trim = st.saved_trim end
    st.phase = "idle"
    local text = SIM.summary(stopped)
    log("[SIM] " .. text:gsub("\n", " | "))
    pcall(addGMMessage, text)
    return text
end

local function _mmss(t)
    t = math.max(0, math.floor(t or 0))
    return string.format("%d:%02d", t // 60, t % 60)
end

-- Every matchup so far: won / lost / timed out, average time and hull lost, MATCH's R (as spawned).
function SIM.summary(stopped)
    local st = SIM.state
    local L = {string.format("=== SIM SERIES %d%s: %s, %s, flown by %s, %d fight(s) ===", st.series,
        stopped and " (stopped)" or "", st.kind or "?", st.kind == "mirror" and "each type's twin" or SIM.loadout().label,
        SIM.pilotLabel(), math.max(0, math.min(st.i, #st.queue)))}
    if ARENA.state.trim and TRIM then L[#L + 1] = "Trim: " .. TRIM.text(ARENA.state.trim) end
    if TRIM then L[#L + 1] = "Dials: " .. SIM.dialsText() end
    L[#L + 1] = "Enemy AI: " .. ARENA.enemyAILabel()
    for _, label in ipairs(st.order) do
        local r = st.results[label]
        if r.n > 0 then
            L[#L + 1] = string.format("%s: won %d/%d%s, avg %s, hull -%.0f%%%s", label, r.won, r.n,
                r.timeout > 0 and string.format(" (%d timed out)", r.timeout) or "", _mmss(r.secs / r.n), r.hull / r.n,
                r.r and string.format(", R %.2f", r.r) or "")
        end
    end
    L[#L + 1] = "Every fight is in the fight log (source sim): tools/fight_stats.py --source sim --sim"
    return table.concat(L, "\n")
end

-- ── The GM screen (from the arena's) ─────────────────────────────────────────
function SIM.buttonLabel()
    local st = SIM.state
    if not SIM.running() then return "Sim series..." end
    return string.format("Sim series: %d/%d (stop...)", math.max(st.i, 0), #st.queue)
end

function SIM.showGM(back)
    clearGMFunctions()
    local st = SIM.state
    addGMFunction("← Arena", back)
    if SIM.running() then
        addGMFunction("Progress so far", function() addGMMessage(SIM.summary()) end)
        addGMFunction("STOP the series", function() SIM.finish(true); back() end)
        return
    end
    addGMFunction("Loadout: " .. SIM.loadout().label, function() SIM.cycleLoadout(); SIM.showGM(back) end)
    if PILOT then addGMFunction("Flown by: " .. SIM.pilotLabel(), function() SIM.cyclePilot(); SIM.showGM(back) end) end
    if TRIM then addGMFunction("Dials: " .. SIM.dialsText(), function() SIM.cycleDials(); SIM.showGM(back) end) end
    addGMFunction(string.format("Repeats - (%d)", st.repeats), function()
        st.repeats = math.max(1, st.repeats - 1); SIM.showGM(back)
    end)
    addGMFunction(string.format("Repeats + (%d)", st.repeats), function()
        st.repeats = math.min(SIM.REPEATS_MAX, st.repeats + 1); SIM.showGM(back)
    end)
    for _, k in ipairs(SIM.KINDS) do
        local id = k.id
        addGMFunction("Run: " .. k.label, function()
            local n, why = SIM.start(id)
            addGMMessage(n and string.format("Sim series started: %d fights, up to %s each, at %dU, %s, trim %s. " ..
                "They run 120U south of the arena; the arena's buttons come back when it ends.", n, _mmss(SIM.MAX_SECS),
                ARENA.state.dist_u, ARENA.state.faction, TRIM and TRIM.text(ARENA.state.trim) or "-") or why)
            back()
        end)
    end
end
