-- ee/ragtag/world/combat/encounter.lua
-- ENCOUNTER: every fight a player ship is in, whoever started it (a patrol, raiders on a tow, a job's target, an arc's
-- fleet, the Pit), noticed from the outside: no system has to report its fights. A fight opens when a hostile ship
-- is within OPEN_U and damage is flowing (the ship or a hostile near it loses hull or shields); it closes when no
-- hostile has been within STAY_U for QUIET_SECS, nobody has taken damage for IDLE_SECS, or the ship is destroyed.
-- Each closed fight is rated by its numbers (no buttons: the crews rate only the Pit's and the arena's bouts, BOUT):
--   brutal  the ship was lost, or fell below 25% hull
--   hard    below 50% hull, or 40% of the hull lost
--   solid   10% of the hull lost
--   easy    less
-- and given the odds MATCH saw (R: the crews' time to kill the enemy against the enemy's time to kill the crews;
-- MATCH.TARGETS: 2.0 easy, 1.3 a good match, 0.9 hard). A closed fight goes out as a "fight" event (the director's
-- session summaries) and into ENCOUNTER.session (this run's fights: the end-of-session report's FIGHTS section).
-- The fight log too (the user, 2026-12-20: field fights were only in the director's short record): each fight is
-- recorded by BOUT as it runs and saved as a row with source "field" (fight_stats.py --source field), with the
-- region, factions, toughness, odds, and the Concord's warp jammers (jammers_seen: dropped near the ship;
-- jammers_killed: shot down by the crew; jammed_secs: inside a hostile jammer's reach), and the crews' 1-5 rating
-- buttons. Not the Pit's bouts (they have their own rows) nor the Combat Arena's.
-- Loaded and ticked by the combat world plugin (world/combat.lua). Test: tests/world/combat.lua.

ENCOUNTER = ENCOUNTER or {}
local U = 1000

ENCOUNTER.OPEN_U     = 5      -- a hostile this close, with damage flowing, starts a fight
ENCOUNTER.STAY_U     = 8      -- the fight goes on while a hostile is within this
ENCOUNTER.QUIET_SECS = 20     -- no hostile within STAY_U this long: over
ENCOUNTER.IDLE_SECS  = 45     -- no damage either way this long: over (a standoff, a halt to talk)
ENCOUNTER.MIN_SECS   = 5      -- shorter (a stray shot) is not a fight
ENCOUNTER.CHECK_SECS = 1
ENCOUNTER.session = ENCOUNTER.session or {}   -- this run's closed fights, oldest first
ENCOUNTER._open   = ENCOUNTER._open or {}     -- player ship -> its open fight
ENCOUNTER._owner  = ENCOUNTER._owner or {}    -- enemy ship -> the fight it is in (its kill is credited there)
ENCOUNTER._hooked = ENCOUNTER._hooked or {}   -- enemy ship -> its kill hook is in (RT.onKill)
ENCOUNTER._seen   = ENCOUNTER._seen or {}     -- ship -> {total = hull + shields, hull} at the last look
ENCOUNTER._next   = 0

local function _r(x, n) local m = 10 ^ (n or 0); return math.floor(x * m + 0.5) / m end

-- Hull plus shields, the hull alone, and the hull's maximum.
local function _health(s)
    local hull, hmax, sh = 0, 1, 0
    pcall(function()
        hull, hmax = s:getHull(), s:getHullMax()
        for i = 0, (s:getShieldCount() or 0) - 1 do sh = sh + (s:getShieldLevel(i) or 0) end
    end)
    return hull + sh, hull, math.max(1, hmax or 1)
end

-- Look at a ship: true when it has lost hull or shields since the last look.
local function _hurt(s)
    local total, hull = _health(s)
    local was = ENCOUNTER._seen[s]
    ENCOUNTER._seen[s] = {total = total, hull = hull}
    return was ~= nil and total < was.total - 0.5, was
end

local function _hostilesNear(p, r)
    local out = {}
    local px, py = p:getPosition()
    for _, o in ipairs(getObjectsInRadius(px, py, r) or {}) do
        if o ~= p and RT.valid(o) and isObjectType(o, "CpuShip") then
            local ok, yes = pcall(function() return o:isEnemy(p) end)
            if ok and yes then out[#out + 1] = o end
        end
    end
    return out
end

-- A fight's toughness from its numbers.
function ENCOUNTER.rate(f)
    if f.outcome == "lost" or f.min_hull_pct < 25 then return "brutal" end
    if f.min_hull_pct < 50 or f.hull_lost_pct >= 40 then return "hard" end
    if f.hull_lost_pct >= 10 then return "solid" end
    return "easy"
end

-- The odds as words (R as above; nil when MATCH could not price the enemies).
function ENCOUNTER.oddsText(r)
    if not r or r <= 0 then return nil end
    if r < 1.0 then return "outmatched" elseif r < 1.6 then return "even" else return "favoured" end
end

-- An enemy joins a fight: its type and faction are noted, and its death (by a player ship) is credited to the fight.
local function _see(f, e)
    if f.enemies[e] then return end
    local faction, tname = "?", "?"
    pcall(function() faction, tname = e:getFaction(), e:getTypeName() end)
    f.enemies[e] = {type = tname, faction = faction}
    f.order[#f.order + 1] = e
    ENCOUNTER._owner[e] = f
    if not ENCOUNTER._hooked[e] then
        ENCOUNTER._hooked[e] = true
        RT.onKill(e, ENCOUNTER.creditKill)
    end
    if f.bout and BOUT and BOUT.addEnemy then BOUT.addEnemy(f.bout, e) end
end

-- Field fights go into the fight log, except where another system already logs them (the Pit). A lab that loads
-- ENCOUNTER and logs its own fights sets LOG_FIELD = false (the Combat Arena doesn't load it).
ENCOUNTER.LOG_FIELD = true
local function _logsField(region)
    if not ENCOUNTER.LOG_FIELD or not (BOUT and BOUT.start) then return false end
    return not (PIT and PIT.REGION and region == PIT.REGION)
end

-- Hostile warp jammers near the ship: note each one, and count the seconds the ship sits inside one's reach.
local function _jammers(f, p, dt)
    local px, py = p:getPosition()
    local jammed = false
    for _, o in ipairs(getObjectsInRadius(px, py, 4 * U) or {}) do
        local ok, wj = pcall(function() return o.components.warp_jammer end)
        if ok and wj then
            local hostile = false
            pcall(function() hostile = o:isEnemy(p) end)
            if hostile then
                f.jammers[o] = true
                local range = 0
                pcall(function() range = wj.range or 0 end)
                local ox, oy = o:getPosition()
                if (ox - px) ^ 2 + (oy - py) ^ 2 <= range * range then jammed = true end
            end
        end
    end
    if jammed then f.jammed_secs = f.jammed_secs + dt end
end

local function _jammersDestroyed() return (STATS and STATS.get and tonumber(STATS.get("jammers_destroyed"))) or 0 end

-- An enemy destroyed: a kill for the fight it is in when a player ship did it (RT.onKill; tests call it too, a
-- script cannot deal damage with an instigator).
function ENCOUNTER.creditKill(s, instigator)
    local owner = ENCOUNTER._owner[s]
    if owner and not owner.closed and RT.playerShip(instigator) and owner.enemies[s] then
        owner.kills = owner.kills + 1
        owner.enemies[s].killed = true
    end
end

local function _open(p, near, now, hull_before)
    local _, hull, hmax = _health(p)
    local start = math.max(hull, hull_before or hull)
    local f = {ship = p, name = p:getCallSign(), started = now, last_near = now, last_damage = now,
               hull_max = hmax, hull_prev = hull, min_hull = hull, hull_lost = start - hull,
               enemies = {}, order = {}, kills = 0, jammers = {}, jammed_secs = 0, jam_kills0 = _jammersDestroyed()}
    local px, py = p:getPosition()
    local reg = VERSE and VERSE.regionAt and VERSE.regionAt(px, py)
    f.region = reg and reg.name or "open space"
    if _logsField(f.region) then f.bout = BOUT.start{source = "field", ships = {p}, enemies = near} end
    for _, e in ipairs(near) do _see(f, e) end
    ENCOUNTER._open[p] = f
    return f
end

-- Close a fight: rate it, keep it for the session, tell the director. Returns the record (nil: too short to count).
function ENCOUNTER.close(f, now, lost)
    if f.closed then return nil end
    f.closed = true
    ENCOUNTER._open[f.ship] = nil
    local types, factions, fseen, all_dead = {}, {}, {}, #f.order > 0
    for _, e in ipairs(f.order) do
        local info = f.enemies[e]
        types[#types + 1] = info.type
        if not fseen[info.faction] then fseen[info.faction] = true; factions[#factions + 1] = info.faction end
        if not info.killed then all_dead = false end
        ENCOUNTER._owner[e] = nil
    end
    local secs = now - f.started
    if secs < ENCOUNTER.MIN_SECS and not lost then
        if f.bout then BOUT.discard(f.bout) end
        return nil
    end
    table.sort(factions)
    local r
    if MATCH and MATCH.ratio and MATCH.crewPower and RT.valid(f.ship) then
        pcall(function() r = MATCH.ratio(MATCH.crewPower({f.ship}), types) end)
    end
    local rec = {
        ship = f.name, region = f.region, secs = math.floor(secs),
        enemies = (MATCH and MATCH.groupText) and MATCH.groupText(types) or table.concat(types, ", "),
        count = #types, factions = table.concat(factions, ", "), kills = f.kills,
        hull_lost_pct = _r(f.hull_lost / f.hull_max * 100), min_hull_pct = lost and 0 or _r(f.min_hull / f.hull_max * 100),
        outcome = lost and "lost" or (all_dead and "won" or "broke off"),
        odds = (r and r > 0) and _r(r, 2) or nil,
    }
    rec.toughness = ENCOUNTER.rate(rec)
    rec.odds_text = ENCOUNTER.oddsText(rec.odds)
    -- The Concord's warp jammers in this fight.
    local seen = 0
    for _ in pairs(f.jammers) do seen = seen + 1 end
    rec.jammers_seen, rec.jammed_secs = seen, math.floor(f.jammed_secs + 0.5)
    rec.jammers_killed = math.max(0, _jammersDestroyed() - f.jam_kills0)
    if f.bout then
        for k, v in pairs({region = rec.region, factions = rec.factions, toughness = rec.toughness, odds = rec.odds,
                           odds_text = rec.odds_text, jammers_seen = rec.jammers_seen,
                           jammers_killed = rec.jammers_killed, jammed_secs = rec.jammed_secs}) do
            f.bout.info[k] = v   -- (merged: BOUT.start may have noted the enemies' dial there)
        end
        local rows = BOUT.finish(f.bout, rec.outcome)
        rec.logged = #rows
    end
    ENCOUNTER.session[#ENCOUNTER.session + 1] = rec
    RT.emit("fight", rec, rec.toughness == "brutal" and "high" or "normal")
    return rec
end

-- One line for the session report: "Hard: 2 x MT52 Hornet (Shroud Raiders) in the Shroud, 1m40s; Magpie down to 41%
-- hull; 2 destroyed, won; the odds even".
function ENCOUNTER.line(rec)
    return string.format("%s: %s (%s) in %s, %dm%02ds; %s down to %d%% hull; %d destroyed, %s%s",
        (rec.toughness:gsub("^%l", string.upper)), rec.enemies, rec.factions, rec.region,
        rec.secs // 60, rec.secs % 60, rec.ship, rec.min_hull_pct, rec.kills,
        rec.outcome == "lost" and "ship lost" or rec.outcome,
        rec.odds_text and ("; the odds " .. rec.odds_text) or "")
end

function ENCOUNTER.tick(now)
    -- The fight log samples every BOUT.SAMPLE_SECS (missiles in flight, beam arcs): every frame, not every check.
    for _, f in pairs(ENCOUNTER._open) do if f.bout then BOUT.tick(f.bout, now) end end
    if now < ENCOUNTER._next then return end
    local dt = ENCOUNTER.CHECK_SECS
    ENCOUNTER._next = now + ENCOUNTER.CHECK_SECS
    for p, f in pairs(ENCOUNTER._open) do
        if not RT.valid(p) then ENCOUNTER.close(f, now, true) end   -- the ship is gone: lost
    end
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) and not (RT.SHUTTLE and RT.SHUTTLE.isAboard and RT.SHUTTLE.isAboard(p)) then
            local f = ENCOUNTER._open[p]
            local near = _hostilesNear(p, (f and ENCOUNTER.STAY_U or ENCOUNTER.OPEN_U) * U)
            local hurt, was = _hurt(p)
            local _, hull = _health(p)
            local dealt = false
            for _, e in ipairs(near) do
                if _hurt(e) then dealt = true end
            end
            if not f then
                if #near > 0 and (hurt or dealt) then _open(p, near, now, was and was.hull) end
            else
                for _, e in ipairs(near) do _see(f, e) end
                _jammers(f, p, dt)
                if #near > 0 then f.last_near = now end
                if hurt or dealt then f.last_damage = now end
                if hull < f.min_hull then f.min_hull = hull end
                if hull < f.hull_prev then f.hull_lost = f.hull_lost + (f.hull_prev - hull) end
                f.hull_prev = hull
                if now - f.last_near >= ENCOUNTER.QUIET_SECS or now - f.last_damage >= ENCOUNTER.IDLE_SECS then
                    ENCOUNTER.close(f, now, false)
                end
            end
        end
    end
end

-- This run's fights for the end-of-session report (STATS.addReportSection).
function ENCOUNTER.reportSection()
    if #ENCOUNTER.session == 0 then return nil end
    local lines = {}
    for _, rec in ipairs(ENCOUNTER.session) do lines[#lines + 1] = "  " .. ENCOUNTER.line(rec) end
    return "FIGHTS", lines
end
if STATS and STATS.addReportSection then STATS.addReportSection(ENCOUNTER.reportSection) end
