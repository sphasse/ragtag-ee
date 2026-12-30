-- ee/ragtag/world/sciencedb.lua
-- Science station encyclopedia for the Drift universe: the engine (entries, locks, rules, profiles, announcements,
-- sync) and the world plugin. What it says is world/sciencedb/pages.lua (split out 2026-12-29).
-- Runs in init(): removes the stock sections listed in SCIDB.REMOVE_STOCK (EE builds the stock
-- database before the scenario starts), then builds the Drift's top-level sections (SCIDB.buildPages): "The Drift"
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

-- The builder, for the Drift's pages (world/sciencedb/pages.lua, one of SCIDB's owner files).
SCIDB._entry = _entry
SCIDB._announce = _announce
require("ragtag/world/sciencedb/pages.lua")   -- SCIDB.buildPages: what the database says

-- ─── Database construction ────────────────────────────────────────────────────
-- The Drift's pages (SCIDB.buildPages), then the story's lore and reveals on them, then the campaign's flags.
local function _build()
    SCIDB.buildPages()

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
