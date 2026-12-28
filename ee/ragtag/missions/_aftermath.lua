-- ee/ragtag/missions/_aftermath.lua
-- AFTERMATH: the rumors that follow the crew's exploits.
--
-- Each arc keeps its own news as M.news = {{id = "aftermath_<arc>_...", when = fn, text = "..."}, ...};
-- the engine hands it here when the arc registers (AFTERMATH.add). AFTERMATH.ENTRIES below holds only
-- news that needs two arcs (a condition on both arcs' flags, and the category of the one whose reset should
-- take it off).
--
-- Each entry is a rumor with a fixed id, the category of the arc it belongs to ("<ARC>_DONE": so an arc's reset
-- still removes it with RUMORS.removeCategory) and a condition on the saved arc flags. AFTERMATH.sync
-- puts on the rumor pool every entry whose condition holds and takes off every entry whose condition
-- no longer holds (a GM rewind). It runs every second from MISSIONS.update, at session start and
-- whenever an arc resolves, so the rumors come back every session.
--
-- News is told once: when a ship hears an aftermath rumor it leaves the rumor pool at once (`once`)
-- and is marked in the campaign save (`campaign.rumors_heard`), so it is not put back this session or
-- any later one. A rumor whose condition stops holding loses its mark, so a GM replay of an arc
-- brings its news back.
--
-- News entries are priority 3 (news tier, weight 13: above arc seeds): they share the rumor cooldown with
-- the other weighted tiers; never use a hook priority (>= 5) for news, it drowns out everything else.
--
-- Chatter: an arc's M.chatter = {{id, when, text}, ...} is background talk (priority 0, in with the background
-- pool) while `when` holds, told as often as any background line (not once), and taken off the moment it stops
-- holding. For the world as it is before an arc changes it (the Maw: food shortages until the Pale Sun wakes).
-- Category "<ARC>_CHATTER".

AFTERMATH = AFTERMATH or {}

-- News that needs two arcs (none yet): {id, category, when, text}, the category of the arc whose reset
-- should take it off. Each arc's own news is its M.news, added below by the engine.
AFTERMATH.ENTRIES = AFTERMATH.ENTRIES or {}

-- An arc's news (the engine calls this for M.news when the arc registers) or chatter (M.chatter, with
-- kind = "chatter"). entries: {{id, when, text}, ...}; the category defaults to "<ARC_ID>_DONE" (news) or
-- "<ARC_ID>_CHATTER". Adding an id again replaces it (a reloaded arc).
function AFTERMATH.add(arc_id, entries, kind)
    local index = {}
    for i, e in ipairs(AFTERMATH.ENTRIES) do index[e.id] = i end
    for _, e in ipairs(entries) do
        assert(e.id and e.when and e.text, "AFTERMATH.add(" .. tostring(arc_id) .. "): an entry needs id, when, text")
        if kind == "chatter" then
            e.chatter = true
            e.arc = arc_id   -- off while the arc is disabled (like its seed rumors)
            e.category = e.category or (arc_id:upper() .. "_CHATTER")
        end
        e.category = e.category or (arc_id:upper() .. "_DONE")
        if index[e.id] then
            AFTERMATH.ENTRIES[index[e.id]] = e
        else
            AFTERMATH.ENTRIES[#AFTERMATH.ENTRIES + 1] = e
            index[e.id] = #AFTERMATH.ENTRIES
        end
    end
end

AFTERMATH.PRIORITY      = 3
AFTERMATH.SYNC_INTERVAL = 1     -- seconds between syncs from MISSIONS.update
AFTERMATH._session_heard = AFTERMATH._session_heard or {}   -- id -> true: heard this session
AFTERMATH._next_sync    = 0

-- The saved "heard" marks (id -> true). nil when there is no campaign (nothing is saved then).
local function _saved()
    local c = RT.campaign
    if type(c) ~= "table" then return nil end
    if type(c.rumors_heard) ~= "table" then c.rumors_heard = {} end
    return c.rumors_heard
end

local function _onPool(id) return RUMORS.has(id) end

local function _heard(e)
    AFTERMATH._session_heard[e.id] = true
    local saved = _saved()
    if saved and not saved[e.id] then
        saved[e.id] = true
        RT.saveCampaign()
    end
end

-- Has the crew heard this news (this session, or an earlier one)? For an arc that follows a piece of news (Rigged:
-- the news of Sloane's escape).
function AFTERMATH.heard(id)
    local saved = _saved()
    return ((saved and saved[id]) or AFTERMATH._session_heard[id]) and true or false
end

-- Bring the rumor pool in line with the arc flags.
function AFTERMATH.sync()
    if not RUMORS or not RUMORS.add then return end
    local saved = _saved() or {}
    for _, e in ipairs(AFTERMATH.ENTRIES) do
        local ok, holds = pcall(e.when)
        holds = ok and holds and true or false
        if e.chatter then
            -- Background talk: on the pool while it holds and its arc is enabled, told like any background line.
            if holds and e.arc and MISSIONS and MISSIONS.isEnabled and not MISSIONS.isEnabled(e.arc) then holds = false end
            if holds and not _onPool(e.id) then
                RUMORS.add({id = e.id, text = e.text, priority = RUMORS.BACKGROUND_PRIORITY, category = e.category})
            elseif not holds and _onPool(e.id) then
                RUMORS.remove(e.id)
            end
        elseif holds then
            -- Told once (this session or an earlier one, saved or not): retired.
            local retired = saved[e.id] or AFTERMATH._session_heard[e.id]
            if not retired and not _onPool(e.id) then
                RUMORS.add({id = e.id, text = e.text, priority = AFTERMATH.PRIORITY, category = e.category,
                            once = true, on_heard = function() _heard(e) end})
            elseif retired and _onPool(e.id) then
                RUMORS.remove(e.id)
            end
        else
            if _onPool(e.id) then RUMORS.remove(e.id) end
            if saved[e.id] then saved[e.id] = nil end   -- a rewind: the news can be told again
            AFTERMATH._session_heard[e.id] = nil
        end
    end
end

function AFTERMATH.update()
    local now = getScenarioTime and getScenarioTime() or 0
    if now < AFTERMATH._next_sync then return end
    AFTERMATH._next_sync = now + AFTERMATH.SYNC_INTERVAL
    AFTERMATH.sync()
end
