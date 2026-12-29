-- ee/ragtag/world/sciencedb.lua
-- Science station encyclopedia for the Drift universe.
-- Runs in init(): removes the stock sections listed in SCIDB.REMOVE_STOCK (EE builds the stock
-- database before the scenario starts), then builds the Drift's top-level sections: "The Drift"
-- (overview), Factions, Regions, Ports (one entry per friendly/neutral universe station, from
-- VERSE.STATIONS), Ship Upgrades, Achievements, People, Records and Mission Briefings, beside the stock
-- Natural, Technologies, Weapons and Ships (Ships cut to the templates the game uses).
--
-- API:
--   SCIDB.unlock(key)              -- reveal a locked entry
--   SCIDB.get(key)                 -- return entry handle for further edits
--   SCIDB.addEntry(parent_key, name, desc, kv, lock_key, locked_desc)
--                                  -- add a child entry at runtime (missions use this)
--   SCIDB.meet(arc_id, profile_key) -- the crew met someone: flag "<arc>_met_<who>", add profile
--   SCIDB.rule(key, spec)          -- tie a locked entry or a runtime entry to campaign flags
--   SCIDB.sync()                   -- make the database match the flags (session start, GM jumps)
--   SCIDB.quietly(fn)              -- run fn without the ship-log announcements (a restore, not news)
--
-- Every entry added (SCIDB.addEntry, profiles) or revealed (SCIDB.unlock) during play is announced
-- in the ship log, where Relay sees it, with where it is: "[Science] Database entry added: People >
-- Thresh.", and as a pop-up on Science, Operations and Single Pilot ("Science database updated:
-- New: People > Thresh"; entries within a second share one pop-up). Building the database and
-- SCIDB.sync (restoring what a save already earned) are quiet: no log line, no pop-up.
-- Arcs therefore never write their own "database updated" lines; a narrative line ("Survivor
-- records received.") goes before the change, so it reads first.
--
-- State rule: every arc-dependent entry is derived from campaign flags. Profiles exist while any
-- "<arc>_met_<who>" flag is set; rules say when a locked entry is unlocked or a runtime entry
-- exists. Arcs add entries as the story happens (with their log lines); SCIDB.sync() then
-- removes, re-adds, locks or unlocks whatever no longer matches, e.g. after a GM jump back.

SCIDB = SCIDB or {}

SCIDB._entries = {}   -- key → ScienceDatabase handle
SCIDB._locked  = {}   -- key → {entry, description, kv, locked_desc, on_unlock, unlocked}
SCIDB._rules   = SCIDB._rules or {}   -- key → spec (see SCIDB.rule); survives _build
SCIDB._paths   = {}   -- entry handle → where it is, "People > Thresh" (for the announcements)
SCIDB._quiet   = 0    -- > 0: no announcements (building, sync)
SCIDB.announced = {}  -- the last announcements, newest last (tests read it: the ship log can't be)

-- The Science screen's key/value column is narrow (400 px, 37% key / 63% value): a value longer
-- than about 30 characters runs into the description beside it (playtest: Rezkov's "Method").
-- Every key/value goes through SCIDB.setKV, which records what was set (SCIDB.kv_set: tests
-- check the lengths) and logs a value that is too long.
SCIDB.KV_VALUE_MAX = 28
SCIDB.KV_KEY_MAX   = 16
SCIDB.kv_set = {}     -- {path, key, value} for every key/value set this session

function SCIDB.setKV(entry, k, v)
    v = tostring(v)
    entry:setKeyValue(k, v)
    SCIDB.kv_set[#SCIDB.kv_set + 1] = {path = SCIDB._paths and SCIDB._paths[entry] or "?", key = k, value = v}
    if #v > SCIDB.KV_VALUE_MAX or #tostring(k) > SCIDB.KV_KEY_MAX then
        log("[SCIDB] WARNING: key/value too long for the Science screen: " .. tostring(k) .. " = " .. v)
    end
end

-- Remember where an entry sits: its parent's place, then its name.
local function _place(entry, parent, name)
    local up = parent and SCIDB._paths[parent]
    SCIDB._paths[entry] = up and (up .. " > " .. name) or name
    return entry
end

-- The Science pop-up: the consoles that have the database, and how long to gather entries that
-- arrive together (the Boneyard archive unlocks three at once) into one pop-up.
SCIDB.POPUP_CONSOLES = {"Science", "Operations", "SinglePilot"}
SCIDB.POPUP_GATHER   = 1      -- seconds
SCIDB.popups   = {}           -- the last pop-up texts, newest last (tests read it: pop-ups can't be)
SCIDB._pending = {}           -- places waiting for the next pop-up
SCIDB._popup_n = 0

-- Show the gathered entries as one dismissable pop-up on the database consoles of every player ship.
function SCIDB._flushPopup()
    if #SCIDB._pending == 0 then return end
    local text = "Science database updated:\n" .. table.concat(SCIDB._pending, "\n")
    SCIDB._pending = {}
    SCIDB._popup_n = SCIDB._popup_n + 1
    SCIDB.popups[#SCIDB.popups + 1] = text
    while #SCIDB.popups > 20 do table.remove(SCIDB.popups, 1) end
    if not (RT and RT.forEachPlayer) then return end
    RT.forEachPlayer(function(p)
        for _, pos in ipairs(SCIDB.POPUP_CONSOLES) do
            pcall(function() p:addCustomMessage(pos, "scidb_popup_" .. SCIDB._popup_n .. "_" .. pos, text) end)
        end
    end)
end

-- Tell the crew that an entry was added or updated: a line in every player ship's log (Relay reads
-- it) and, gathered with anything else that changes within a second, a pop-up on Science.
local function _announce(entry, verb)
    if SCIDB._quiet > 0 then return end
    local where = SCIDB._paths[entry] or "the database"
    local line = "[Science] Database entry " .. verb .. ": " .. where .. "."
    SCIDB.announced[#SCIDB.announced + 1] = line
    while #SCIDB.announced > 20 do table.remove(SCIDB.announced, 1) end
    if RT and RT.shipLog then RT.shipLog(line, "#00CCAA") end
    SCIDB._pending[#SCIDB._pending + 1] = (verb == "added" and "New: " or "Updated: ") .. where
    if #SCIDB._pending == 1 then
        if RT and RT.after then RT.after(SCIDB.POPUP_GATHER, SCIDB._flushPopup, "scidb_popup")
        else SCIDB._flushPopup() end
    end
end

-- Run fn(...) with the announcements off (a restore of what the crew already had, not news).
function SCIDB.quietly(fn, ...)
    SCIDB._quiet = SCIDB._quiet + 1
    local ok, err = pcall(fn, ...)
    SCIDB._quiet = SCIDB._quiet - 1
    if not ok then error(err, 0) end
end

-- ─── Public API ──────────────────────────────────────────────────────────────

-- Reveal a locked entry by key.  No-op if already unlocked or key unknown.
function SCIDB.unlock(key)
    local L = SCIDB._locked[key]
    if not L or L.unlocked then return end
    L.unlocked = true
    if L.rewritten then return end   -- a rewrite shows instead (SCIDB.rewrite); restored when it ends
    if L.description then L.entry:setLongDescription(L.description) end
    if L.kv then
        for k, v in pairs(L.kv) do SCIDB.setKV(L.entry, k, v) end
    end
    if L.on_unlock then pcall(L.on_unlock, L.entry) end
    log("[SCIDB] unlocked: " .. key)
    _announce(L.entry, "updated")
end

-- Return an entry handle so missions can setKeyValue / setLongDescription.
function SCIDB.get(key)
    return SCIDB._entries[key]
end

-- Is there an entry under this key?
function SCIDB.has(key)
    return SCIDB._entries[key] ~= nil
end

-- A locked entry's state: "locked", "unlocked", or nil when there is no locked entry by that key.
function SCIDB.lockState(key)
    local L = SCIDB._locked[key]
    if not L then return nil end
    return L.unlocked and "unlocked" or "locked"
end

-- Add an entry under `key`, once: SCIDB.addEntry, remembered so SCIDB.get / SCIDB.has / SCIDB.sync know
-- it. Returns the entry (the existing one when it is already there). For arcs that add their own runtime
-- entries (ARC.briefing is the usual way, for Mission Briefings tied to a flag).
function SCIDB.addEntryOnce(key, parent_key, name, desc, kv)
    if SCIDB._entries[key] then return SCIDB._entries[key] end
    local e = SCIDB.addEntry(parent_key, name, desc, kv)
    SCIDB._entries[key] = e
    return e
end

-- Add a top-level section (the Science screen's first column) at runtime, once, under `key`: for a layer above
-- that owns a whole section (the missions layer's Ancient Alien Artifacts). Announced like any entry. Returns it.
-- SCIDB.removeEntry(key) takes it away with everything under it.
function SCIDB.addSection(key, name, desc)
    if SCIDB._entries[key] then return SCIDB._entries[key] end
    local e = _place(ScienceDatabase():setName(name), nil, name)
    if desc then e:setLongDescription(desc) end
    SCIDB._entries[key] = e
    _announce(e, "added")
    return e
end

-- Add a child entry under an existing parent at runtime.
-- parent_key : SCIDB key of the parent ("people", "records", "briefings", ...)
-- name       : display name
-- desc       : long description (shown immediately)
-- kv         : table of {key=value} pairs, or nil
-- lock_key   : if set, entry starts locked and SCIDB.unlock(lock_key) reveals desc
-- locked_desc: placeholder shown while locked (nil → generic "CLASSIFIED" text)
function SCIDB.addEntry(parent_key, name, desc, kv, lock_key, locked_desc)
    local parent = SCIDB._entries[parent_key]
    if not parent then
        log("[SCIDB] addEntry: unknown parent key '" .. tostring(parent_key) .. "'")
        return nil
    end
    local entry = _place(parent:addEntry(name), parent, name)
    local display_desc = desc
    if lock_key then
        display_desc = locked_desc or "[ CLASSIFIED — access restricted ]"
        SCIDB._locked[lock_key] = {
            entry       = entry,
            description = desc,
            kv          = kv,
            locked_desc = display_desc,
        }
    else
        if kv then
            for k, v in pairs(kv) do SCIDB.setKV(entry, k, v) end
        end
    end
    entry:setLongDescription(display_desc)
    _announce(entry, "added")
    return entry
end

-- Character profiles under People, added when the crew first meets someone. The plugin holds no
-- people of its own: the story's are registered by the missions layer (missions/_people.lua) with
-- SCIDB.defineProfile, and a world plugin can register its own (the Pit's pit boss).
-- Arcs call SCIDB.meet(arc_id, key): it sets the flag "<arc_id>_met_<who>" (cleared by that
-- arc's GM resets like any of its flags) and adds the entry, returning true only the first time
-- (so callers can log "records added"). A profile exists while any arc's met-flag is set.
SCIDB.PROFILES = SCIDB.PROFILES or {}

-- Register a profile (the missions layer's _people.lua; a world plugin's own, e.g. the Pit's pit boss).
-- def: {who, name, desc, kv, image, known, later}. Registered at load, before the database is built.
--   known = true   a public figure: in the database from the start, no meeting needed (SCIDB.known)
--   later = {when = fn, desc = "...", kv = {...}}   a later chapter: shown instead of desc/kv while when()
--                  holds (announced as "updated" when it turns true in play; a GM rewind puts the first back)
function SCIDB.defineProfile(key, def)
    SCIDB.PROFILES[key] = def
end

SCIDB._profile_ch = SCIDB._profile_ch or {}   -- key -> "first" | "later": the chapter the entry shows

-- The chapter a profile should show now, with its text and keys.
local function _profileChapter(p)
    if p.later and p.later.when then
        local ok, now = pcall(p.later.when)
        if ok and now then return "later", p.later.desc, p.later.kv end
    end
    return "first", p.desc, p.kv
end

-- Add a profile entry (no flag). Returns true if it was newly added.
function SCIDB.addProfile(key)
    local p = SCIDB.PROFILES[key]
    if not p or SCIDB._entries[key] or not SCIDB._entries["people"] then return false end
    local ch, desc, kv = _profileChapter(p)
    local e = SCIDB.addEntry("people", p.name, desc, kv)
    SCIDB._entries[key] = e
    SCIDB._profile_ch[key] = ch
    -- The portrait (tools/portraits/: one style for all, 512x512) beside the description.
    if e and p.image then pcall(function() e:setImage(p.image) end) end
    return true
end

-- Bring a shown profile to the chapter it should show (its `later`). Announced as "updated" unless quiet
-- (SCIDB.sync). Returns true if it changed.
function SCIDB.updateProfile(key)
    local p, e = SCIDB.PROFILES[key], SCIDB._entries[key]
    if not (p and e and p.later) then return false end
    local ch, desc, kv = _profileChapter(p)
    if SCIDB._profile_ch[key] == ch then return false end
    local old = SCIDB._profile_ch[key] == "later" and p.later.kv or p.kv
    for name in pairs(old or {}) do pcall(function() e:removeKey(name) end) end
    e:setLongDescription(desc)
    for name, v in pairs(kv or {}) do SCIDB.setKV(e, name, v) end
    SCIDB._profile_ch[key] = ch
    log("[SCIDB] profile " .. key .. ": " .. ch)
    _announce(e, "updated")
    return true
end

-- The crew met someone in an arc. Returns true the first time the profile appears.
function SCIDB.meet(arc_id, key)
    local p = SCIDB.PROFILES[key]
    if not p then return false end
    RT.flag(arc_id .. "_met_" .. p.who, true)
    return SCIDB.addProfile(key)
end

-- True while any arc's "<arc>_met_<who>" flag is set.
function SCIDB.known(key)
    local p = SCIDB.PROFILES[key]
    if not p then return false end
    if p.known then return true end   -- a public figure: always
    local suffix = "_met_" .. p.who
    for name, v in pairs((RT.campaign and RT.campaign.flags) or {}) do
        if v and name:sub(-#suffix) == suffix then return true end
    end
    return false
end

-- Remove an entry (and any children) from the database.
function SCIDB.removeEntry(key)
    local e = SCIDB._entries[key]
    SCIDB._entries[key] = nil
    if not e then return false end
    local function _kill(node)
        local ok, kids = pcall(function() return node:getEntries() end)
        for _, c in ipairs(ok and kids or {}) do _kill(c) end
        pcall(function() node:destroy() end)
    end
    _kill(e)
    log("[SCIDB] removed: " .. key)
    return true
end

-- Put an unlocked entry back behind its placeholder (description and revealed keys).
function SCIDB.relock(key)
    local L = SCIDB._locked[key]
    if not L or not L.unlocked then return end
    L.unlocked = false
    if L.rewritten then return end   -- a rewrite shows instead; restored when it ends
    L.entry:setLongDescription(L.locked_desc or "[ CLASSIFIED — access restricted ]")
    for k in pairs(L.kv or {}) do pcall(function() L.entry:removeKey(k) end) end
    log("[SCIDB] relocked: " .. key)
end

-- Replace a lockable entry's text and keys with a later chapter (the world has changed: the Maw after the
-- Pale Sun wakes), or (on = false) put back what its lock state shows. desc and kv may be functions.
-- Turning it on is announced like an unlock ("updated"), unless quiet (SCIDB.sync).
function SCIDB.rewrite(lock_key, on, desc, kv)
    local L = SCIDB._locked[lock_key]
    if not L then return end
    if on then
        if L.rewritten then return end
        local d = type(desc) == "function" and desc() or desc
        local k = type(kv) == "function" and kv() or kv or {}
        for name in pairs(L.kv or {}) do pcall(function() L.entry:removeKey(name) end) end
        L.rewritten = {kv = k}
        L.entry:setLongDescription(d)
        for name, v in pairs(k) do SCIDB.setKV(L.entry, name, v) end
        log("[SCIDB] rewritten: " .. lock_key)
        _announce(L.entry, "updated")
    else
        if not L.rewritten then return end
        for name in pairs(L.rewritten.kv or {}) do pcall(function() L.entry:removeKey(name) end) end
        L.rewritten = nil
        if L.unlocked then
            if L.description then L.entry:setLongDescription(L.description) end
            for name, v in pairs(L.kv or {}) do SCIDB.setKV(L.entry, name, v) end
        else
            L.entry:setLongDescription(L.locked_desc or "[ CLASSIFIED — access restricted ]")
        end
        log("[SCIDB] rewrite undone: " .. lock_key)
    end
end

-- Tie an entry to campaign flags. Registered once by its owner (sciencedb or an arc module):
--   SCIDB.rule("ashgrave_research", {lock = true, want = function() return RT.flag("x") end})
--   SCIDB.rule("boneyard_survivors", {want = fn, add = function() ... end})   -- runtime entry
-- lock = true: unlocked while want() is true, relocked otherwise. Otherwise: add() creates the
-- entry (stored in SCIDB._entries[key]) while want() is true; it is removed otherwise.
-- live = true: also checked every couple of seconds during play (SCIDB.tickLive), so the entry
-- appears, announced in the ship log, as soon as want() turns true, with no add() call at the
-- moment it happens. Removal still waits for SCIDB.sync (a GM jump or the next session).
-- rewrite = {lock_key, desc, kv}: SCIDB.rewrite of that lockable entry while want() is true (live too).
function SCIDB.rule(key, spec)
    SCIDB._rules[key] = spec
end

function SCIDB.tickLive()
    if not (RT and RT.campaign) then return end
    -- A profile's later chapter, as soon as it comes true in play (announced).
    for key, p in pairs(SCIDB.PROFILES) do
        if p.later and SCIDB._entries[key] then
            local ok, err = pcall(SCIDB.updateProfile, key)
            if not ok then log("[SCIDB] " .. key .. " update error: " .. tostring(err)) end
        end
    end
    for key, spec in pairs(SCIDB._rules) do
        if spec.live and spec.rewrite then
            local L = SCIDB._locked[spec.rewrite[1]]
            if L and not L.rewritten then
                local ok, want = pcall(spec.want)
                if ok and want then
                    local ok2, err = pcall(SCIDB.rewrite, spec.rewrite[1], true, spec.rewrite[2], spec.rewrite[3])
                    if not ok2 then log("[SCIDB] " .. key .. " rewrite error: " .. tostring(err)) end
                end
            end
        elseif spec.live and not spec.lock and not SCIDB._entries[key] and spec.add then
            local ok, want = pcall(spec.want)
            if ok and want then
                local ok2, err = pcall(spec.add)
                if not ok2 then log("[SCIDB] " .. key .. " add error: " .. tostring(err)) end
            end
        end
    end
end

-- Functions run at the start of every sync (SCIDB.onSync): a layer above that owns some of the content
-- puts things right first (missions/_people.lua: old saves' profile flags).
SCIDB._sync_hooks = SCIDB._sync_hooks or {}
function SCIDB.onSync(fn)
    SCIDB._sync_hooks[#SCIDB._sync_hooks + 1] = fn
end

-- Story lore the database itself doesn't know (registered by the missions layer, missions/_lore.lua):
--   SCIDB.defineLore{key, section, name, locked, text, kv, lock}
--       a whole entry under a section ("records", ...), behind a placeholder (`locked`) until
--       SCIDB.unlock(lock) reveals `text` and `kv`
--   SCIDB.defineReveal(lock, entry_key, text, kv)
--       what one of the database's own entries (the Maw region, the Hollow faction: what any spacer
--       knows) reveals when SCIDB.unlock(lock) is called
-- Registered at load; the database applies them when it is built, in the order registered.
SCIDB._lore    = SCIDB._lore or {}
SCIDB._reveals = SCIDB._reveals or {}
function SCIDB.defineLore(spec) SCIDB._lore[#SCIDB._lore + 1] = spec end
function SCIDB.defineReveal(lock, entry_key, text, kv)
    SCIDB._reveals[#SCIDB._reveals + 1] = {lock = lock, entry = entry_key, text = text, kv = kv}
end

-- Make the database match the campaign flags. Quiet (server log only): it restores what the
-- campaign already earned, or follows a GM jump.
function SCIDB.sync()
    SCIDB.quietly(SCIDB._sync)
end

function SCIDB._sync()
    if not (RT and RT.campaign and SCIDB._entries["people"]) then return end
    for _, fn in ipairs(SCIDB._sync_hooks) do
        local ok, err = pcall(fn)
        if not ok then log("[SCIDB] sync hook error: " .. tostring(err)) end
    end
    for key in pairs(SCIDB.PROFILES) do
        if SCIDB.known(key) then
            SCIDB.addProfile(key)
            SCIDB.updateProfile(key)   -- the chapter the campaign has reached (or back to the first)
        elseif SCIDB._entries[key] then
            SCIDB.removeEntry(key)
            SCIDB._profile_ch[key] = nil
        end
    end
    for key, spec in pairs(SCIDB._rules) do
        local ok, want = pcall(spec.want)
        want = ok and want
        if spec.rewrite then
            pcall(SCIDB.rewrite, spec.rewrite[1], want and true or false, spec.rewrite[2], spec.rewrite[3])
        elseif spec.lock then
            if want then SCIDB.unlock(key) else SCIDB.relock(key) end
        elseif want then
            if not SCIDB._entries[key] and spec.add then pcall(spec.add) end
        elseif SCIDB._entries[key] then
            SCIDB.removeEntry(key)
        end
    end
end

-- ─── Internal builder helpers ─────────────────────────────────────────────────

local function _entry(parent, name, desc, kv)
    -- parent == nil makes a top-level section (the Science screen's first column).
    local e = _place(parent and parent:addEntry(name) or ScienceDatabase():setName(name), parent, name)
    if desc then e:setLongDescription(desc) end
    if kv then for k, v in pairs(kv) do SCIDB.setKV(e, k, v) end end
    return e
end

local function _locked(parent, name, locked_desc, real_desc, real_kv, lock_key)
    local e = _place(parent and parent:addEntry(name) or ScienceDatabase():setName(name), parent, name)
    e:setLongDescription(locked_desc)
    SCIDB._locked[lock_key] = {
        entry       = e,
        description = real_desc,
        kv          = real_kv,
        locked_desc = locked_desc,
    }
    return e
end

-- ─── Ports directory ──────────────────────────────────────────────────────────
-- One entry per universe station (VERSE.STATIONS, so extension stations appear automatically).
-- Hostile havens (Corsairs, Hollow) are left out: the crew has no directory entry for them.
-- Stations spawned by story arcs (Rezkov's station, the Ashgrave Annex) are not universe
-- stations and never appear here.
SCIDB.PORT_EXCLUDE_FACTIONS = {Corsairs = true, Hollow = true}

local _PORT_U = 1000

-- The named area a port sits in: the smallest region containing it that is not just the port's
-- own namesake pocket (e.g. the "Calder's Reach" region around Calder's Reach). Ports outside
-- every other region get "Near <closest region>".
local function _portArea(d)
    local own = d.cs:lower()
    local best, best_r, near, near_gap
    for _, r in ipairs(VERSE.REGIONS or {}) do
        local name = r.name:lower():gsub("^the ", "")
        if not own:find(name, 1, true) and r.r > 1 then
            local dist = math.sqrt((d.x - r.x) ^ 2 + (d.y - r.y) ^ 2)
            if dist <= r.r then
                if not best_r or r.r < best_r then best, best_r = r, r.r end
            elseif not near_gap or dist - r.r < near_gap then
                near, near_gap = r, dist - r.r
            end
        end
    end
    if best then return best.name end
    if near then return "near " .. near.name end
    return "open space"
end

local function _cap(s) return (s:gsub("^%l", string.upper)) end

local function _buildPorts()
    if not (VERSE and VERSE.STATIONS) then return end
    local ports = {}
    for _, d in ipairs(VERSE.STATIONS) do
        if not SCIDB.PORT_EXCLUDE_FACTIONS[d.fac] then ports[#ports + 1] = d end
    end
    if #ports == 0 then return end
    table.sort(ports, function(a, b) return a.cs < b.cs end)

    local root = _entry(nil, "Ports",
        "Stations of the Drift that will take a freighter's docking request, with where to find " ..
        "them and what they offer. Grid references are the same ones the job board uses.")
    SCIDB._entries["ports"] = root

    for _, d in ipairs(ports) do
        local grid = getSectorName(d.x * _PORT_U, d.y * _PORT_U)
        local area = _cap(_portArea(d))
        -- The shipwright is a base for upgrade lines: "Base for hull, reactor and beam upgrades".
        local shop = {}
        for _, id in ipairs(d.shop or {}) do
            local u = RT and RT.upgradeById and RT.upgradeById(id)
            shop[#shop + 1] = u and u.name or (RT and RT.upgradeLineName and RT.upgradeLineName(id)) or id
        end
        local base = #shop > 1 and (table.concat(shop, ", ", 1, #shop - 1) .. " and " .. shop[#shop]) or shop[1]
        local services = {"Job board", "Repairs and resupply"}
        if #shop > 0 then services[#services + 1] = "Shipwright" end
        if d.concord then services[#services + 1] = "Concord customs" end

        local lines = {d.desc or "", ""}
        if d.lore then lines[#lines + 1] = d.lore; lines[#lines + 1] = "" end
        for _, l in ipairs({
            "LOCATION\nGrid " .. grid .. ", " .. area .. ".", "",
            "SERVICES\n" .. table.concat(services, ", ") .. "."}) do lines[#lines + 1] = l end
        if #shop > 0 then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "SHIPWRIGHT\nBase for " .. base .. " upgrades. Every level of those is fitted here."
        end
        if d.concord then
            lines[#lines + 1] = ""
            lines[#lines + 1] = "STANDING\nA Concord port. Work here dries up as your Concord standing falls: few jobs below -200, none below -400."
        end
        -- The key/value column fits about 28 characters (SCIDB.KV_VALUE_MAX): the lines themselves
        -- when they fit ("hull, reactor, beam"), else how many (the description lists them).
        local short = table.concat(shop, ", ")
        local kv_shop = (#shop == 0 and "None") or (#short <= SCIDB.KV_VALUE_MAX and short)
            or (#shop .. " upgrade lines")
        local kv = {["Grid"] = grid, ["Area"] = area, ["Authority"] = d.fac, ["Shipwright"] = kv_shop}
        SCIDB._entries["port_" .. d.cs] = _entry(root, d.cs, table.concat(lines, "\n"), kv)
    end
end

-- ─── Ship Upgrades ────────────────────────────────────────────────────────────
-- A top-level section rolling up the upgrade catalogue (RT.UPGRADES): one entry per component line
-- (RT.UPGRADE_LINES), with every level's name, effect, price and prerequisite, and the ports whose
-- shipwright fits that line (VERSE.STATIONS `shop`, read through RT.stocks, the shipwright's own test).
SCIDB.UPGRADE_LINE_TITLES = {
    hull = "Hull", shields = "Shields", beams = "Beam weapons", missiles = "Missile racks",
    tubes = "Torpedo tubes", engines = "Engines", thrusters = "Thrusters", reactor = "Reactor",
    repair = "Repair drones", sensors = "Sensors", probes = "Probes",
}

local function _fmtCr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s .. " cr"
end

-- The ports whose shipwright fits an upgrade, sorted by name (hostile havens are left out, as in Ports).
local function _fittedAt(id)
    local out = {}
    for _, d in ipairs((VERSE and VERSE.STATIONS) or {}) do
        if not SCIDB.PORT_EXCLUDE_FACTIONS[d.fac] and RT and RT.stocks and RT.stocks(d, id) then
            out[#out + 1] = d
        end
    end
    table.sort(out, function(a, b) return a.cs < b.cs end)
    return out
end

local function _buildUpgrades()
    if not (RT and RT.UPGRADES and RT.UPGRADE_LINES) then return end
    local root = _entry(nil, "Ship Upgrades",
        "What the Drift's shipwrights can fit to a Light Freighter, by component, with prices and where " ..
        "to buy them.\n\n" ..
        "HOW TO BUY\nDock at a port with a shipwright and open Shipwright in the station's comms. A " ..
        "shipwright fits every level of the components it is a base for; a level is offered once the " ..
        "one it needs is fitted.\n\n" ..
        "WHO OWNS IT\nAn upgrade belongs to the ship that bought it, and stays with it from session to " ..
        "session, even if the ship is lost and rebuilt.\n\n" ..
        "BETTER WORK\nThe more a ship has invested in upgrades, the better the work the job boards " ..
        "offer it: hacking jobs from 500 cr invested, destroy and boarding jobs from 1,000 cr.",
        {["Components"] = tostring(#RT.UPGRADE_LINES), ["Upgrades"] = tostring(#RT.UPGRADES)})
    SCIDB._entries["upgrades"] = root

    for _, line in ipairs(RT.UPGRADE_LINES) do
        local ups = {}
        -- (A gift, the heavy bow tube, is never sold: not listed, so it stays a surprise.)
        for _, u in ipairs(RT.UPGRADES) do if u.line == line.id and not u.gift then ups[#ups + 1] = u end end
        if #ups > 0 then
            -- Ports: those that fit any level of the line (a base sells every level).
            local ports = _fittedAt(ups[1].id)
            local where = {}
            for _, d in ipairs(ports) do
                where[#where + 1] = d.cs .. " (" .. getSectorName(d.x * _PORT_U, d.y * _PORT_U) .. ")"
            end
            local lo, hi = ups[1].cost, ups[1].cost
            local levels = {}
            for _, u in ipairs(ups) do
                lo, hi = math.min(lo, u.cost), math.max(hi, u.cost)
                local need = RT.upgradeNeedsText(u)
                levels[#levels + 1] = u.name .. ", " .. _fmtCr(u.cost) ..
                    (need and (" (needs " .. need .. ")") or "") .. "\n" .. u.desc
            end
            local title = SCIDB.UPGRADE_LINE_TITLES[line.id] or _cap(line.name)
            local desc = "FITTED AT\n" .. (#where > 0 and (table.concat(where, ", ") .. ".") or "No shipwright in the Drift fits these.") ..
                "\n\nUPGRADES\n" .. table.concat(levels, "\n\n")
            local kv = {
                ["Upgrades"]    = tostring(#ups),
                ["Price"]       = lo == hi and _fmtCr(lo) or (_fmtCr(lo) .. " - " .. _fmtCr(hi)),
                ["Shipwrights"] = #ports == 1 and ports[1].cs or (#ports .. " ports"),
            }
            SCIDB._entries["upgrades_" .. line.id] = _entry(root, title, desc, kv)
        end
    end
end

-- The fake transponder code (core/transponder.lua): under Ship Upgrades once the campaign has
-- earned it (Marchetti's offer at the end of the Hob Works arc). A consumable, not a component.
local function _addTransponderEntry()
    local root = SCIDB._entries["upgrades"]
    if not (root and RT and RT.TRANSPONDER) or SCIDB._entries["upgrades_transponder"] then return end
    local T = RT.TRANSPONDER
    local where = {}
    for _, d in ipairs((VERSE and VERSE.STATIONS) or {}) do
        if T.sold_at[d.cs] then where[#where + 1] = d.cs .. " (" .. getSectorName(d.x * _PORT_U, d.y * _PORT_U) .. ")" end
    end
    local desc = "SOLD AT\n" .. table.concat(where, ", ") .. ": the Hob Works, which made the first one for the Treasury convoy job.\n\n" ..
        "WHAT IT DOES\n" .. T.name .. ", " .. _fmtCr(T.cost) .. ". It goes on Engineering's board as \"Change transponder\". " ..
        "Press it and for " .. (T.secs // 60) .. " minutes the Concord reads the ship as clean: a wanted ship's patrols find " ..
        "nothing to stop it for, and port guards and lane pickets let it pass. Then the Concord rotates its keys and the code is spent.\n\n" ..
        "ONE AT A TIME\nEach code works once, and a ship carries one at a time: buy the next once the last is spent. " ..
        "An unused code stays with the ship.\n\n" ..
        "WHAT IT DOES NOT DO\nIt does not change your standing, and it does not hide what you do: fire on the Concord and they know who you are."
    local e = root:addEntry("Fake transponder")
    SCIDB._paths[e] = (SCIDB._paths[root] or "Ship Upgrades") .. " > Fake transponder"
    e:setLongDescription(desc)
    SCIDB.setKV(e, "Price", _fmtCr(T.cost))
    SCIDB.setKV(e, "Uses", "One per code")
    SCIDB.setKV(e, "Lasts", (T.secs // 60) .. " minutes")
    SCIDB._entries["upgrades_transponder"] = e
    _announce(e, "added")
end
SCIDB.rule("upgrades_transponder", {want = function() return RT.transponderUnlocked and RT.transponderUnlocked() end,
    add = _addTransponderEntry})
if RT and RT.on then
    RT.on(function(ev)
        if ev.type == "transponder_unlocked" then _addTransponderEntry() end
    end)
end

-- ─── Achievements ─────────────────────────────────────────────────────────────
-- A top-level entry listing every achievement (ACH, stats.lua) and which the campaign has. A
-- hidden one shows as "???" until it is earned. Kept current by _P.update (no announcement: the
-- ship log already says "[Achievement] ...").
SCIDB.ACH_TITLES = {jobs = "Jobs", money = "Money", exploration = "Exploration", ship = "Ship", combat = "Combat", story = "Story"}
-- One column (no key/values beside it), drawn with the Science screen's formatting tags (<h2>, <color=#..>,
-- </> back to normal): a gold diamond for an earned one, a grey hollow one for the rest. The font
-- (Big Shoulders Display) has ◆ and ◇; it has no check marks or stars.
SCIDB.ACH_EARNED  = "<color=#ffd45a>\u{25C6}</> "      -- ◆, gold
SCIDB.ACH_PENDING = "<color=#7d8a99>\u{25C7} "         -- ◇, the whole line grey
SCIDB.ACH_HEADING = "#9fc4ff"

function SCIDB.achievementsText()
    local groups, order, earned, total = {}, {}, 0, 0
    for _, id in ipairs((ACH and ACH.order) or {}) do
        local def = ACH.defs[id]
        if def then
            local cat = def.category or "other"
            if not groups[cat] then groups[cat] = {}; order[#order + 1] = cat end
            local has = ACH.has(id)
            total = total + 1
            if has then earned = earned + 1 end
            local line
            if has then line = SCIDB.ACH_EARNED .. def.name .. ": " .. (def.desc or "")
            elseif def.hidden then line = SCIDB.ACH_PENDING .. "???  (a secret, for now)</>"
            else line = SCIDB.ACH_PENDING .. def.name .. ": " .. (def.desc or "") .. "</>" end
            table.insert(groups[cat], line)
        end
    end
    local out = {"<h2>Earned " .. earned .. " of " .. total .. "</>",
        "Every achievement in the campaign. " .. SCIDB.ACH_EARNED .. "earned, "
        .. SCIDB.ACH_PENDING .. "not yet</>. A new one is announced in the ship log.", ""}
    for _, cat in ipairs(order) do
        out[#out + 1] = "<color=" .. SCIDB.ACH_HEADING .. ">" .. string.upper(SCIDB.ACH_TITLES[cat] or cat) .. "</>"
        for _, l in ipairs(groups[cat]) do out[#out + 1] = l end
        out[#out + 1] = ""
    end
    return table.concat(out, "\n"), earned, total
end

function SCIDB.refreshAchievements()
    local e = SCIDB._entries["achievements"]
    if not e or not ACH then return end
    local text, earned, total = SCIDB.achievementsText()
    local sig = earned .. "/" .. total
    if sig == SCIDB._ach_sig then return end
    SCIDB._ach_sig = sig
    e:setLongDescription(text)
end

-- ── <Ship> Systems: the crew's own ship's manual (the user, 2026-12-19) ───────
-- A top-level section named after the campaign's ship ("Magpie Systems"): how the ship's own gear works. Always
-- there: Engineering presets and the tow beam. The launch's page arrives with the shuttle bay (a live rule). Other
-- layers add their own pages under SCIDB.SHIP_SYSTEMS as they become part of the ship (a story's part, a cloaking
-- device once there is one): SCIDB.addEntryOnce(key, SCIDB.SHIP_SYSTEMS, name, text) or a rule / defineLore of theirs.
SCIDB.SHIP_SYSTEMS = "ship_systems"

function SCIDB.shipSystemsName()
    local name = RT and RT.campaign and RT.campaign.ship_name
    return ((type(name) == "string" and name ~= "") and name or "Ship") .. " Systems"
end

function SCIDB.presetsText()
    local P = RT.PRESETS or {}
    local slots = table.concat(P.SLOTS or {"A", "B", "C"}, ", ")
    return "ENGINEERING PRESETS\n\n" ..
        "Engineering (and Engineering+) has six buttons: Restore A, Restore B, Restore C, then Save A, Save B, Save C. " ..
        "A preset holds every system's power and coolant: set the sliders the way you like them (a combat setup, a " ..
        "cruising setup, a quiet one), press Save, and Restore puts them back later. Presets: " .. slots .. ".\n\n" ..
        "Restoring moves the sliders the way a hand would: power and coolant change at their usual rate, with the " ..
        "usual heat. Coolant is let go before it is taken, so one system's share is free when another asks for it.\n\n" ..
        "The presets belong to the ship, by name, and are kept on the server between sessions: whichever console " ..
        "runs Engineering next time, they are there.\n"
end

function SCIDB.towText()
    local T = TOW or {}
    local reach = math.floor((T.REACH or 2000) / 100 + 0.5) / 10
    local len = math.floor((T.LENGTH or 1500) / 100 + 0.5) / 10
    return "TOW BEAM\n\n" ..
        "The ship carries a tow beam for recovery work: the tow jobs on the boards (a broken-down ship brought home), " ..
        "and anything else worth hauling.\n\n" ..
        "Within " .. reach .. "U of something that can be towed, Engineering gets an \"Attach tow line\" button. The " ..
        "line holds it " .. len .. "U behind and nothing knocks it loose.\n\n" ..
        "LIMITS\n" ..
        "Speed: no faster than " .. (T.LIMIT_TEXT or "half of warp 1") .. ". Faster and the line snaps. Science reads " ..
        "the tow speed; with warp power at about half, warp 1 is right at the limit.\n" ..
        "Power: hauling costs up to " .. (T.DRAIN or 3) .. " extra energy a second at full impulse or at warp.\n" ..
        "A tow is slow: anything faster can catch it. Raiders know it, and some come for the prize.\n" ..
        "Engineering lets go with the same button.\n"
end

function SCIDB.launchText()
    local S = RT.SHUTTLE or {}
    local names = S.NAMES or {"Finch", "Linnet"}
    local hold = RT.LAUNCH_HOLD_MAX or 6
    return "THE LAUNCH\n\n" ..
        "The shuttle bay puts a clamp on the hull and a small launch in it, the " .. names[1] .. "; the heavy frame has " ..
        "room for a second, the " .. (names[2] or "second") .. ". One forward laser, one forward tube with three HVLI, " ..
        "warp 1 and no higher, and " .. ((S.REPAIR_CREW or 1) == 1 and "a single repair drone" or
        ((S.REPAIR_CREW or 1) .. " repair drones")) .. ".\n\n" ..
        "IN THE CLAMP\n" ..
        "Built once the ship is in open space, it rides the clamp on the hull at the stern (one on each flank with " ..
        "two), where the main screen shows it. It has no blip of its own: the ship's radar icon shows it instead. " ..
        "Docked, it is recharged, repaired and reloaded: one HVLI every " .. (S.RELOAD or 10) .. " seconds, out of the " ..
        "ship's own racks (none left there, none for it). The ship list shows it as \"Independent Launch " .. names[1] ..
        "\": pick it there and take its Helm or Single Pilot, one crew member or several.\n\n" ..
        "OUT\n" ..
        "Launch with its Helm's Undock. It keeps up at warp 1; when the ship goes faster it rides the clamp. Dock back " ..
        "with Helm's Dock, close to the ship.\n\n" ..
        "THE SHIP'S BOOKS\n" ..
        "It has no money or standing of its own: it spends and earns the ship's. What it picks up counts for the ship: " ..
        "salvage credits ride home in its hold and go to the ship's account when it docks, and the ship's own " ..
        "salvage-job cargo is the ship's to deliver. Its Relay and Operations show both: the ship's account " ..
        "(\"<ship> credits: N\") and its hold (\"" .. names[1] .. " salvage: N cr\").\n\n" ..
        "THE HOLD\n" ..
        "Goods for the ship (munitions crates, hull patch kits, power cells) ride home in the launch's hold and go to " ..
        "the ship when it docks back. Docked at a port, it can buy supplies for the ship the same way: missile packs " ..
        "for the ship's racks (6 HVLI, 4 Homing; her racks take what fits), a hull patch, an energy cell (\"Buy " ..
        "supplies for the ship\"; one load each, up to " .. hold .. " loads at a " ..
        "time; free at a port that gives missiles away). Its own HVLI it restocks like any ship.\n\n" ..
        "LOST\n" ..
        "A launch destroyed in a fight leaves its crew's remains where it died. Fly into them to bring them home; " ..
        "whatever was in its hold comes with them.\n\n" ..
        "Shipwrights fit the ship, not its launch. A launch lost stays lost until a shipwright that fits shuttle bays " ..
        "(Port Vesper, Hob's Landing, Dustmote Salvage) builds a new one: " .. ((RT.SHUTTLE and RT.SHUTTLE.REPLACE_COST) or 800) ..
        " credits. The clamp survives.\n"
end

function SCIDB.killdeerText()
    local C = RT.KILLDEER or {}
    return "KILLDEER\n\n" ..
        "A distress-call spoofer wired into the probe launcher: any probe the ship launches can fake an emergency " ..
        "once, a mayday on every Concord channel.\n\n" ..
        "WHY \"KILLDEER\"\n" ..
        "The killdeer is a small plover that nests on open ground. When a predator comes near its nest, it runs off " ..
        "crying, dragging one wing as if it were broken: an easy meal. The predator follows, and once it is far " ..
        "enough from the nest the bird flies off. The probe is the broken wing; the ship is the nest.\n\n" ..
        "USING IT\n" ..
        "Relay selects a probe and links it to Science. While it is linked, Relay (and Operations) has a \"Killdeer\" " ..
        "button. Press it and the linked probe calls for " .. (C.SECS or 90) .. " seconds, or until " ..
        "it is gone. Each probe calls once; launch another for the next.\n\n" ..
        "WHO COMES\n" ..
        "The Concord's own: its patrols, its port guards and its lane pickets within " .. (C.REACH_U or 20) .. "U of " ..
        "the probe break off and go to look, search about a minute, then go back to what they were doing. A ship " ..
        "already in a fight, or with a ship stopped for inspection, stays where it is. Pirates don't answer maydays.\n\n" ..
        "DON'T BE THERE\n" ..
        "If they find the probe with the ship within " .. (C.EXPOSE_U or 8) .. "U of it, they know where the call " ..
        "came from: " .. math.abs(C.EXPOSE_REP or 50) .. " Concord standing. Drop it and get clear.\n"
end

local function _buildShipSystems()
    SCIDB._entries[SCIDB.SHIP_SYSTEMS] = _entry(nil, SCIDB.shipSystemsName(),
        "How the ship's own gear works: the crew's manual, added to as the ship changes.")
    SCIDB._entries["presets_manual"] = _entry(SCIDB._entries[SCIDB.SHIP_SYSTEMS], "Engineering Presets",
        SCIDB.presetsText())
    SCIDB._entries["tow_manual"] = _entry(SCIDB._entries[SCIDB.SHIP_SYSTEMS], "Tow Beam", SCIDB.towText())
end

-- The launch's page: from the moment the primary ship has a bay (bought, granted, or the heavy frame), announced.
SCIDB.rule("launch_manual", {live = true,
    want = function()
        local p = RT.players and RT.players[1]
        return RT.valid(p) and RT.SHUTTLE and RT.SHUTTLE.slots and RT.SHUTTLE.slots(p) > 0
    end,
    add = function() SCIDB.addEntryOnce("launch_manual", SCIDB.SHIP_SYSTEMS, "The Launch", SCIDB.launchText()) end})

-- the killdeer's page: from the moment the primary ship has the spoofer, announced.
SCIDB.rule("killdeer_manual", {live = true,
    want = function()
        local p = RT.players and RT.players[1]
        return RT.valid(p) and RT.KILLDEER ~= nil and RT.KILLDEER.fitted(p)
    end,
    add = function() SCIDB.addEntryOnce("killdeer_manual", SCIDB.SHIP_SYSTEMS, "Killdeer", SCIDB.killdeerText()) end})

local function _buildAchievements()
    SCIDB._entries["achievements"] = _entry(nil, "Achievements", "")
    SCIDB._ach_sig = nil
    SCIDB.refreshAchievements()
end

-- ─── Database construction ────────────────────────────────────────────────────

-- The region maps (entry key -> image), drawn by tools/make_region_maps.py (keep its MAPS in step).
SCIDB.REGION_MAPS = {
    regions           = "ragtag/img/maps/drift.png",
    region_core       = "ragtag/img/maps/region_core.png",
    region_escrow     = "ragtag/img/maps/region_escrow.png",
    region_border     = "ragtag/img/maps/region_border.png",
    region_rim        = "ragtag/img/maps/region_rim.png",
    region_shroud     = "ragtag/img/maps/region_shroud.png",
    region_gauntlet   = "ragtag/img/maps/region_gauntlet.png",
    region_blackwater = "ragtag/img/maps/region_blackwater.png",
    region_boneyard   = "ragtag/img/maps/region_boneyard.png",
    region_maw        = "ragtag/img/maps/region_maw.png",
}

local function _build()

    -- Root
    local root = ScienceDatabase():setName("The Drift")
    root:setLongDescription(
        "Independent space spanning five solar systems from the wealthy Concord Core " ..
        "to the deadly Maw. Law is thin, distances are long, and credits are tight. " ..
        "The Settlement War ended twenty years ago. The Concord won. " ..
        "Border and Rim worlds remember losing."
    )
    SCIDB._entries["root"] = root

    -- ── Regions ──────────────────────────────────────────────────────────────

    -- Regions, Factions, People, Records and Mission Briefings are top-level sections beside the stock Natural / Technologies /
    -- Weapons / Ships / Stations ones; "The Drift" above is the overview entry.
    local regions = _entry(nil, "Regions",
        "The Drift is divided into named regions with distinct hazard profiles and " ..
        "political climates. Knowing where you are matters. Each region's entry has its own map; " ..
        "the letters and numbers on the maps' edges are the sectors, as on Relay."
    )
    SCIDB._entries["regions"] = regions

    SCIDB._entries["region_core"] = _entry(regions, "The Core",
        "The innermost systems, orbiting the white star Lumen. Rich Concord worlds, " ..
        "heavy patrols, and expensive docking fees. Safe for ships with clean transponders.",
        { ["Star"] = "Lumen (white)", ["Law"] = "Heavy Concord presence", ["Danger"] = "Low — unless you're wanted" }
    )

    SCIDB._entries["region_escrow"] = _entry(regions, "The Escrow Marches",
        "Concord space south of the Core and the Arbiter Line, reaching almost to the Cinder Fields. " ..
        "The Concord calls it a buffer held 'in trust' for the Border worlds until they are 'ready' for " ..
        "full membership; the Border calls it the Concord's front yard. Checkpoints and patrols, the same " ..
        "as on the Arbiter Line: a clean transponder passes, a flagged one gets stopped.",
        { ["Control"] = "Concord", ["Law"] = "Checkpoints and patrols", ["Danger"] = "Low — unless you're wanted" }
    )

    SCIDB._entries["region_border"] = _entry(regions, "The Border",
        "Independent trading posts around the red star Cinder. Port Vesper is the " ..
        "largest neutral hub in the Drift. Busy lanes, loose law. Where most deals get made.",
        { ["Star"] = "Cinder (red)", ["Law"] = "Nominal — sparse patrols", ["Danger"] = "Low to moderate" }
    )

    SCIDB._entries["region_rim"] = _entry(regions, "The Rim",
        "Frontier worlds around the gold star Kestrel. Long distances, rough folk, " ..
        "and opportunities that don't appear in official trade registers. " ..
        "Concord presence is thin. Locals prefer it that way.",
        { ["Star"] = "Kestrel (gold)", ["Law"] = "Minimal", ["Danger"] = "Moderate" }
    )

    SCIDB._entries["region_shroud"] = _entry(regions, "The Shroud",
        "A vast nebula cutting through the mid-Drift. Sensors degrade inside it. " ..
        "Ships go missing. Spacers tell stories. Navigation relies on signal buoys " ..
        "that sometimes go offline without explanation. The Shroud Raiders hunt inside it, " ..
        "and in the Deep Shroud beyond.",
        { ["Hazard"] = "Blind sensors, raiders", ["Danger"] = "Moderate to high" }
    )

    SCIDB._entries["region_gauntlet"] = _entry(regions, "The Gauntlet",
        "A dense asteroid belt notorious for Corsair ambushes. The rocks provide " ..
        "cover for attack craft and make pursuit difficult. Avoid unless you're armed " ..
        "or you have business there.",
        { ["Hazard"] = "Corsairs, debris fields", ["Danger"] = "High" }
    )

    SCIDB._entries["region_blackwater"] = _entry(regions, "Blackwater Reach",
        "Corsair-controlled territory. Mined approaches, fortified outposts, " ..
        "and no Concord presence. Ships without Corsair clearance do not return. " ..
        "Corsair faction vessels operate freely here.",
        { ["Control"] = "Corsair-held", ["Law"] = "None — Corsair rules apply", ["Danger"] = "Extreme for neutrals" }
    )

    SCIDB._entries["region_boneyard"] = _entry(regions, "The Boneyard",
        "Settlement War battlefield surrounding the dead world Ashgrave. " ..
        "Relic war drones still patrol the debris fields, still following " ..
        "twenty-year-old targeting orders. Salvage value is high. " ..
        "Life expectancy is not.",
        { ["Hazard"] = "Active Relic war drones", ["Danger"] = "High — no warning given" }
    )

    -- What any spacer knows; the story's reveal (lock "maw_full") is registered by missions/_lore.lua.
    SCIDB._entries["region_maw"] = _entry(regions, "The Maw",
        "Pale Sun sector. Access restricted by Concord order. No authorised traffic. " ..
        "Ships that enter do not return. Reason for restriction: classified.")

    -- Maps: the whole Drift on the section, one region on each entry. tools/make_region_maps.py draws them
    -- from the universe data (its MAPS table matches this one); check.py fails when one is stale.
    for key, img in pairs(SCIDB.REGION_MAPS) do
        local e = SCIDB._entries[key]
        if e then pcall(function() e:setImage(img) end) end
    end

    -- ── Factions ─────────────────────────────────────────────────────────────

    local factions = _entry(nil, "Factions",
        "Known groups operating in the Drift. Reputation with each faction affects " ..
        "how they respond to your ship."
    )
    SCIDB._entries["factions"] = factions

    SCIDB._entries["faction_concord"] = _entry(factions, "Concord",
        "The dominant authority in the Core and controlling power in the Drift. " ..
        "Concord patrols enforce trade law, collect tariffs, and conduct inspections. " ..
        "At good standing they wave you through. At bad standing, expect warp jammers " ..
        "and compliance timers. Below -200 reputation they treat your ship as hostile " ..
        "and attack on sight.",
        { ["At rep 0+"] = "Routine, courteous checks", ["At rep < -200"] = "Shoot on sight", ["Warp jammer"] = "Comply in 60s or hostile" }
    )

    SCIDB._entries["faction_corsairs"] = _entry(factions, "Corsairs",
        "Organised raiders operating primarily from Blackwater Reach and the Gauntlet. " ..
        "Attack traders on sight unless you have an arrangement with them. " ..
        "More organised than they appear — attacks in Concord-patrolled space " ..
        "suggest coordination and insider knowledge.",
        { ["Territory"] = "Blackwater Reach, Gauntlet", ["Attitude"] = "Hostile to unknown ships", ["Note"] = "Rep affects spawn rate" }
    )

    SCIDB._entries["faction_shroud_raiders"] = _entry(factions, "Shroud Raiders",
        "Corsair crews who never answered to Blackwater. When the Settlement War ended, " ..
        "Blackwater made its peace with what was left of the Free Ships and set rules for " ..
        "its crews. The ones who wouldn't keep them went into the Shroud. They hide in the " ..
        "nebulae of the Shroud and the Deep Shroud and take whatever comes through. " ..
        "No arrangement with Blackwater protects you from them, and they don't negotiate.",
        { ["Territory"] = "The Shroud, the Deep Shroud", ["Attitude"] = "Hostile to outsiders", ["Note"] = "No standing to win or lose" }
    )

    SCIDB._entries["faction_independent"] = _entry(factions, "Independent",
        "Traders, salvagers, and freelancers with no faction alignment. " ..
        "Includes your own ship. Neutral to other Independents by default. " ..
        "Most stations in the Border and Rim cater to Independent traffic.",
        { ["Attitude"] = "Neutral", ["Common locations"] = "Border, Rim, Port Vesper" }
    )

    SCIDB._entries["faction_relic"] = _entry(factions, "Relic",
        "Settlement War-era automated combat drones. Still operational in the Boneyard " ..
        "twenty years after the war ended. No communications capability — they attack " ..
        "anything that enters their patrol radius without the correct military IFF codes, " ..
        "which Concord never published. Origin: Concord military procurement, " ..
        "deployed during the Ashgrave campaign.",
        { ["Location"] = "Boneyard", ["Attitude"] = "Hostile to all — no comms", ["IFF"] = "Unknown — codes classified" }
    )

    -- What any spacer knows; the story's reveal (lock "hollow_true_nature") is in missions/_lore.lua.
    SCIDB._entries["faction_hollow"] = _entry(factions, "Hollow",
        "Unknown faction. Encountered only in Maw sector. No communications established. " ..
        "Ships do not match any known template. Extreme aggression toward intruders. " ..
        "Origin: unknown.")

    -- ── The Bootlegger's Guide to Concord Patrols ────────────────────────────
    -- A top-level field guide (the user, 2026-12-07): how the Concord's patrols (world/proximity.lua, PROX)
    -- work, in a bootlegger's voice. Every number here is the patrol code's: tests/world/sciencedb.lua
    -- checks them against PROX, so a change to the patrols that breaks this text fails the test.
    -- One column, no key/values (the playtest, 2026-12-16: easier to read; every number is in the text), and a
    -- short name for the database's button: the full title heads the text.
    SCIDB.PATROL_GUIDE = "Concord Patrol Guide"
    local _J = (PROX and PROX.JAMMER) or {range_u = 2, hull = 30}
    local function _hitsWord(n)
        return ({"one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"})[n] or tostring(n)
    end
    local _CB = RT.KILLDEER or {REACH_U = 20, EXPOSE_U = 8, EXPOSE_REP = -50}
    local function _killdeerCost()
        local u = RT.upgradeById and RT.upgradeById("killdeer")
        return u and u.cost or 300
    end
    SCIDB._entries["patrol_guide"] = _entry(nil, SCIDB.PATROL_GUIDE,
        "THE BOOTLEGGER'S GUIDE TO CONCORD PATROLS\n\n" ..
        "WHERE THEY ARE\n" ..
        "The Concord patrols the shipping lanes and open space of the territory it holds: the Concord Core, " ..
        "the Arbiter Line and the Escrow Marches (tinted on the long-range radar). Each region keeps one " ..
        "Atlantis-class interceptor on the hunt at a time, and sends out the next some ten minutes after the " ..
        "last. They don't work round the ports: nothing jumps you within 15U of a station.\n\n" ..
        "THE STOP\n" ..
        "Let one close to 5U and it drops a warp jammer right behind you and hails: all stop for transponder " ..
        "verification. The jammer reaches " .. _J.range_u .. "U and brakes you dead. You have 60 seconds to answer. Relay can " ..
        "stall twice (\"running checks on our end\"), and each stall buys another minute.\n\n" ..
        "WHAT YOUR STANDING BUYS YOU\n" ..
        "500 or better: they know your callsign and wave you through with a compliment.\n" ..
        "200 or better: records clean, carry on.\n" ..
        "0 or better: nothing flagged, move along.\n" ..
        "Below 0, down to -200: an inspection fee, 100 credits. Pay it and your standing goes up 100; refuse " ..
        "and they turn on you (-150).\n" ..
        "Below -200: no stop. They come for you hostile and shoot on sight.\n\n" ..
        "GETTING OUT OF A STOP (AND WHAT IT COSTS)\n" ..
        "Run: get 10U clear of the patrol and they let you go. -100 standing.\n" ..
        "Shoot the jammer: once it's gone you're free. -50 standing.\n" ..
        "Ignore the hail past the minute: they go hostile. -100 standing.\n" ..
        "Firing on a Concord ship makes you its enemy, whatever your standing.\n\n" ..
        "KEEPING GOOD STANDING\n" ..
        "The smart bootlegger keeps the Concord friendly before it needs to be. Stop at Concord Waypoint Galen on " ..
        "the Arbiter Line now and then and give to the Galen Medical Relief Fund: 100 credits a time, +50 standing " ..
        "a time, as often as you like. The Concord is quietly fond of people who give to it, and a record kept clean " ..
        "costs a lot less than one put right. Pay an inspection fee rather than argue it. And don't leave it until " ..
        "you're wanted: below -200 you won't get as far as Galen's docks.\n" ..
        "But if things have gotten too bad to fix, proceed carefully, and have your science officer keep their head " ..
        "on a swivel to spot Concord patrols so they can be avoided before they get close enough to want a look.\n\n" ..
        "WHEN THEY'RE HOSTILE\n" ..
        "A hostile Concord ship that gets within 5U drops a combat jammer behind you: " .. _J.range_u .. "U, brakes you to a stop, " ..
        "lasts 2 minutes, and the next can't come until 2 minutes after the last.\n\n" ..
        "KILLING A JAMMER\n" ..
        "Every Concord jammer is armoured: " .. _J.hull .. " hull, " .. _hitsWord(math.ceil(_J.hull / 6)) ..
        " hits from a 6-damage beam. It sits a quarter of a unit behind you, so bring the ship round until it's in a " ..
        "beam arc and keep Weapons on it.\n\n" ..
        "THE KILLDEER\n" ..
        "The Concord answers a mayday. A killdeer (a distress spoofer named for the bird that drags a wing as if " ..
        "broken to lead hunters away from its nest; the probe shipwrights fit one for " ..
        _killdeerCost() .. " credits) lets any probe fake one: link it to Science and Relay sets it calling. Every " ..
        "Concord patrol, port guard and lane picket within " .. _CB.REACH_U .. "U goes to look, searches a minute, " ..
        "and goes back to work. Park a probe on the far side of a patrol's beat and slip past while it's busy. A " ..
        "ship already shooting at you, or with you stopped for inspection, won't leave you for it. And don't be " ..
        "within " .. _CB.EXPOSE_U .. "U of the probe when they get there: they'll know whose it was, and it costs " ..
        math.abs(_CB.EXPOSE_REP) .. " standing. Corsairs and Shroud Raiders don't answer maydays.\n")

    -- ── The Bootlegger's Guide to Shroud Raiders ─────────────────────────────
    -- Its companion (the user, 2026-12-14): the Shroud Raider gangs (world/proximity.lua) and how they talk
    -- (PARLEY, world/shared/parley.lua): the toll, the choices, a halt mid-fight, surrender. The numbers are
    -- the code's (formatted from PARLEY here, and checked again in tests/world/sciencedb.lua).
    local PY = PARLEY or {}
    local stop_u, answer_s = PY.STOP_U or 7, PY.ANSWER_SECS or 45
    local run_u, grace = PY.RUN_U or 12, PY.GRACE or 4
    local prison_u = PY.PRISONER_U or 3
    SCIDB.RAIDER_GUIDE = "Shroud Raider Guide"
    SCIDB._entries["raider_guide"] = _entry(nil, SCIDB.RAIDER_GUIDE,
        "THE BOOTLEGGER'S GUIDE TO SHROUD RAIDERS\n\n" ..
        "WHO THEY ARE\n" ..
        "Corsair crews who never answered to Blackwater. They hide in the Shroud's nebulae: the Shroud, Halcyon " ..
        "Rest and the Deep Shroud (tinted on the long-range radar). No standing to win with them, no friends to " ..
        "call on, and nobody mourns one you kill. A region sends a gang every four minutes or so while you're in " ..
        "it: a lone Hornet for a small crew in quiet water, up to Phobos frigates and a Nirvana for a crew with " ..
        "a name in the deep places. Like everyone else, they don't work within 15U of a station.\n\n" ..
        "THE WHITE FLAG\n" ..
        "About half the time they come in under a white flag: neither side's beams fire while it flies. They stop " ..
        stop_u .. "U out and hail with a toll. You have " .. answer_s .. " seconds to answer, and talking buys " ..
        "time. Go quiet, or get " .. run_u .. "U clear, and they fight. The other half skip the talk and come in " ..
        "shooting.\n\n" ..
        "THE TOLL\n" ..
        "They price you by the work you take and the ships they brought: 30 credits a hull for a crew running " ..
        "deliveries, 60 for one doing hacking work, 90 for a crew taking boarding contracts.\n\n" ..
        "YOUR CHOICES\n" ..
        "Pay: they fly home, and that's the end of it.\n" ..
        "Haggle, once: they knock it down by half, or take offence and want half again.\n" ..
        "Threaten them: it works when you clearly outgun them. Against an even match, about one try in ten; " ..
        "three times their strength, about half; never better than about six in seven. Fail and they open fire.\n" ..
        "Bluff that the Concord is on its way: seven in ten with a Concord ship or port within 20U to make it " ..
        "ring true, one in five without. Fail and they open fire.\n" ..
        "Refuse: they open fire.\n" ..
        "Blackwater's name buys nothing here. That works on Blackwater's own crews in the Gauntlet, not on these.\n\n" ..
        "A DEAL HOLDS\n" ..
        "Paid, talked down or bluffed, they head home under the white flag. Shots already in flight are forgiven " ..
        "for " .. grace .. " seconds. Open fire after that and the deal is off.\n\n" ..
        "WHEN IT COMES TO SHOOTING\n" ..
        "A gang that's lost half its strength will often run up the white flag and offer to pay you to let it go: " ..
        "take the money, demand their surrender, or fight on. A gang that has you under half your hull, while it " ..
        "still has most of its own, may offer to leave you be for half again the toll. Either way, the flag holds " ..
        "while you talk, and you have half a minute to answer.\n" ..
        "You can hail them mid-fight too: demand their surrender (the harder you've hit them, the likelier they " ..
        "yield) or pay them to break off.\n\n" ..
        "SURRENDER\n" ..
        "A crew that yields stops dead and waits. Bring the ship within " .. prison_u .. "U and hail them: take " ..
        "them prisoner for the bounty on Shroud Raiders (20 credits a hull for a small crew, up to 60 for a big " ..
        "one), and the Concord thinks better of you for it. Or let them go. Firing on a ship that has surrendered " ..
        "is murder, and the Concord hears about that too.\n\n" ..
        "WHERE ELSE YOU'LL MEET THEM\n" ..
        "On a tow: once a crew has a few upgrades, some recovery jobs draw raiders posing as a rival outfit. They " ..
        "come for the prize as the tow beam locks on, hail to warn you off, then fire. They don't parley.\n")

    _buildShipSystems()

    -- ── People, Records, Mission Briefings ───────────────────────────────────
    -- What used to be one Lore section (split 2026-11-26): People are the profiles (SCIDB.PROFILES, added as
    -- the crew meets them), Records the history and recovered documents, Mission Briefings what an arc gives
    -- the crew for a job (its arc adds them). Arcs name the section: SCIDB.addEntry("records"|"briefings", ...).

    _buildPorts()
    _buildUpgrades()
    _buildAchievements()

    SCIDB._entries["people"] = _entry(nil, "People",
        "People the crew has met: who they are and what they are like. Added as you meet them."
    )
    SCIDB._entries["records"] = _entry(nil, "Records",
        "Historical records, research summaries, and recovered documents. " ..
        "Updated as new information is retrieved."
    )
    SCIDB._entries["briefings"] = _entry(nil, "Mission Briefings",
        "What the crew has been told about the jobs it has taken on: the task, where, the pay, and what to expect."
    )
    local lore = SCIDB._entries["records"]

    SCIDB._entries["lore_settlement_war"] = _entry(lore, "The Settlement War",
        "Twenty years ago, Border and Rim colonial worlds attempted to break from " ..
        "Concord governance over tariff disputes and trade route control. " ..
        "The war lasted four years. Concord won by attrition — not decisive battle, " ..
        "but economic blockade and systematic destruction of Rim infrastructure. " ..
        "The peace treaty restored Concord authority with new 'transitional' tariffs " ..
        "that have not transitioned. Ashgrave was destroyed during the final campaign. " ..
        "The Relic drones were left running. Nobody has explained why.",
        { ["Duration"] = "~4 years, ended 20 years ago", ["Outcome"] = "Concord victory", ["Unresolved"] = "Drones active; Maw sealed" }
    )

    -- The story's lore (missions/_lore.lua): whole entries behind a placeholder, and the reveals of the
    -- database's own entries (the Maw, the Hollow). Without the missions layer, neither is there.
    for _, spec in ipairs(SCIDB._lore) do
        local parent = SCIDB._entries[spec.section]
        if parent then
            SCIDB._entries[spec.key] = _locked(parent, spec.name, spec.locked, spec.text, spec.kv, spec.lock)
        else
            log("[SCIDB] defineLore " .. tostring(spec.key) .. ": no section " .. tostring(spec.section))
        end
    end
    for _, r in ipairs(SCIDB._reveals) do
        local e = SCIDB._entries[r.entry]
        if e then
            SCIDB._locked[r.lock] = {entry = e, description = r.text, kv = r.kv,
                                     locked_desc = e:getLongDescription()}
        else
            log("[SCIDB] defineReveal " .. tostring(r.lock) .. ": no entry " .. tostring(r.entry))
        end
    end

    -- Re-add entries earned in a previous session (the database is rebuilt every init).
    SCIDB.sync()

    log("[SCIDB] Drift database built.")
end

-- ─── WORLD plugin ─────────────────────────────────────────────────────────────

local _P = {}
_P.id               = "sciencedb"
_P.name             = "Science Database"
_P.default_enabled  = true
_P.defaults         = {}

-- Stock top-level sections the Drift replaces (EE builds the stock database in science_db.lua
-- before the scenario's init). The stock Factions list the stock universe (Human Navy, Kraylor,
-- Exuari...); the Drift has its own top-level Factions. The stock Stations section is only generic
-- station templates (the Drift's own stations are in Ports), so it goes too; a scanned station's
-- "Database" button on Science then has no template entry to open. Natural, Technologies,
-- Weapons and Ships stay: generic gameplay help, and that button looks a ship's template up in Ships.
SCIDB.REMOVE_STOCK = {"Factions", "Stations"}

local function _destroyTree(node)
    local ok, kids = pcall(function() return node:getEntries() end)
    for _, c in ipairs(ok and kids or {}) do _destroyTree(c) end
    pcall(function() node:destroy() end)
end

local function _removeStockSections()
    local remove = {}
    for _, n in ipairs(SCIDB.REMOVE_STOCK) do remove[n] = true end
    for _, top in ipairs(getScienceDatabases() or {}) do
        local ok, name = pcall(function() return top:getName() end)
        if ok and remove[name] then
            _destroyTree(top)
            log("[SCIDB] removed stock section: " .. name)
        end
    end
end

-- The stock Ships section lists every EmptyEpsilon template; keep the ones the game uses
-- (SCIDB.SHIPS_USED, ships_used.lua: generated by check.py from every template the Lua names) and drop
-- the rest, and any hull class left empty. A scanned ship's "Database" button still finds its entry.
require("ragtag/ships_used.lua")

function SCIDB.pruneShips()
    local keep = {}
    for _, shown in pairs(SCIDB.SHIPS_USED or {}) do keep[shown] = true end
    keep[SCIDB.FREIGHTER or "Light Freighter"] = true      -- the crew's ship (SCIDB.addFreighterEntry)
    local kept, dropped = 0, 0
    for _, top in ipairs(getScienceDatabases() or {}) do
        local ok, name = pcall(function() return top:getName() end)
        if ok and name == "Ships" then
            local _, classes = pcall(function() return top:getEntries() end)
            for _, class in ipairs(classes or {}) do
                local _, ships = pcall(function() return class:getEntries() end)
                local left = 0
                for _, ship in ipairs(ships or {}) do
                    local _, sname = pcall(function() return ship:getName() end)
                    if keep[sname] then left = left + 1; kept = kept + 1
                    else _destroyTree(ship); dropped = dropped + 1 end
                end
                if left == 0 then _destroyTree(class) end
            end
        end
    end
    log("[SCIDB] Ships: kept " .. kept .. " the game uses, removed " .. dropped)
    return kept, dropped
end

-- The crew's own ship. Its template (ragtag/ship_templates.lua) is defined after EmptyEpsilon builds the
-- stock database, so it has no entry: add one beside the Flavia P.Falcon it is copied from, with the same
-- facts the stock entries show (read from the live template), and what the Drift does to it.
SCIDB.FREIGHTER = "Light Freighter"
SCIDB.FREIGHTER_TEXT =
    "The crew's own ship, and every independent hauler's: a Flavia-class transport running independent colors. " ..
    "Solid, unglamorous, and surprisingly hard to kill.\n\n" ..
    "AS SHE LEAVES THE YARD\nTwo homing missiles in the racks, no nukes or mines, and two repair drones: small " ..
    "tracked robots that roll from room to room under Engineering's orders, patching whatever is broken. Everything else " ..
    "is bought: hull, shields, beams, tubes, engines, thrusters, reactor and coolant, sensors and probes at the " ..
    "shipwrights (see Ship Upgrades). What a ship has fitted stays with it.\n\n" ..
    "LAUNCHES AND THE HEAVY FRAME\nPort Vesper fits a shuttle bay and a small launch, the Finch, flown from its own " ..
    "screens. At the top end, the hull shipwrights rebuild the whole ship on a heavy corvette frame, every fitting " ..
    "moved across: more hull, shields and racks, a third beam, a rear mine tube, and room for a second launch."

local function _dirLabel(d)
    d = ((d or 0) + 180) % 360 - 180
    if math.abs(d) <= 45 then return "Front" elseif math.abs(d) >= 135 then return "Rear" end
    return d > 0 and "Right" or "Left"
end

function SCIDB.addFreighterEntry()
    local t = __ship_templates and __ship_templates[SCIDB.FREIGHTER]
    if not t then return nil end
    local parent
    for _, top in ipairs(getScienceDatabases() or {}) do
        if top:getName() == "Ships" then
            for _, class in ipairs(top:getEntries() or {}) do
                for _, s in ipairs(class:getEntries() or {}) do
                    if s:getName() == SCIDB.FREIGHTER then return s end      -- already there
                    if s:getName() == "Flavia P.Falcon" then parent = class end
                end
            end
            parent = parent or top:addEntry("Frigate")
        end
    end
    if not parent then return nil end
    local e = parent:addEntry(SCIDB.FREIGHTER)
    SCIDB._paths[e] = "Ships > " .. tostring(parent:getName()) .. " > " .. SCIDB.FREIGHTER
    e:setLongDescription(SCIDB.FREIGHTER_TEXT)
    local function kv(k, v) pcall(function() e:addKeyValue(k, tostring(v)) end) end
    pcall(function()
        local dp = t.docking_port
        kv("Class", dp and dp.dock_class or parent:getName())
        if dp and dp.dock_subclass then kv("Sub-class", dp.dock_subclass) end
    end)
    pcall(function() if t.__model_data_name then e:setModelDataName(t.__model_data_name) end end)
    pcall(function() if t.radar_trace then e:setImage(t.radar_trace.icon) end end)
    pcall(function()
        local sz = t.physics.size
        kv("Size", math.floor(type(sz) == "table" and sz[1] or sz))
    end)
    pcall(function()
        local sh = {}
        for _, d in ipairs(t.shields) do sh[#sh + 1] = tostring(math.floor(d.max)) end
        if #sh > 0 then kv("Shield", table.concat(sh, "/")) end
    end)
    pcall(function() kv("Hull", math.floor(t.hull.max)) end)
    pcall(function()
        kv("Move speed", string.format("%.1f u/min", t.impulse_engine.max_speed_forward * 60 / 1000))
        kv("Reverse move speed", string.format("%.1f u/min", t.impulse_engine.max_speed_reverse * 60 / 1000))
    end)
    pcall(function() kv("Turn speed", string.format("%.1f deg/sec", t.maneuvering_thrusters.speed)) end)
    pcall(function() kv("Warp speed", string.format("%.1f u/min", t.warp_drive.speed_per_level * 60 / 1000)) end)
    pcall(function()
        for _, d in ipairs(t.beam_weapons) do
            if d.range > 0 then kv(_dirLabel(d.direction) .. " beam weapon", string.format("%.1f Dmg / %.1f sec", d.damage, d.cycle_time)) end
        end
    end)
    pcall(function()
        for _, d in ipairs(t.missile_tubes) do kv(_dirLabel(d.direction) .. " tube", string.format("%.1f sec", d.load_time)) end
    end)
    return e
end

function _P.init(state)
    _removeStockSections()
    SCIDB.pruneShips()
    pcall(SCIDB.addFreighterEntry)
    SCIDB.quietly(_build)   -- the database as it stands at session start is not news
end

function _P.update(state, delta, now)
    -- Achievements: arcs define theirs as they load, and awards come any time.
    if now >= (state.next_ach or 0) then
        state.next_ach = now + 2
        SCIDB.refreshAchievements()
        SCIDB.tickLive()   -- mission briefings and other live entries, as their flags turn on
    end
end

function _P.gmMenu(addButton, showSelf)
    -- Test buttons: every locked entry at once, whatever layer registered it.
    addButton("Test: unlock all", function()
        for key in pairs(SCIDB._locked) do SCIDB.unlock(key) end
        showSelf()
    end)
    addButton("Test: relock all", function()
        SCIDB.sync()   -- back to what the campaign's flags have earned
        showSelf()
    end)
end

WORLD.register(_P)
