-- ee/ragtag/world/combat/tune.lua
-- TUNE: the GM's hand on how hard the enemies near the crews fight, live. Each enemy ship can have its own
-- difficulty dial (TRIM.dialSettings: 0.8 to 1.5, 1 = as built; speed, fire rate and reload by the dial,
-- acceleration by its root, turn and missile agility by half its change; never beam range or damage per hit)
-- and its own combat AI (the engine's: "default" closes to beam range and brawls, "fighter" makes strafing
-- passes, "missilevolley" lines up missile shots from long range, "evasion" keeps its distance).
-- The GM screen (Combat tuning..., under World Plugins... -> Combat...) lists the enemies within TUNE.RANGE_U of
-- any player ship, or the ships selected on the map, nearest first.
--
-- New enemies: TUNE.default_dial is set on every enemy ship the first time it is seen hostile within range of
-- a player ship (patrols, the Pit's opponents, arc fleets, a GM spawn), so nothing that spawns ships needs to
-- know about it. 1 (the default) leaves them as built. A ship already tuned by hand keeps its own.
-- AI by hull (TUNE.HULL_AI, on unless the GM switches it off): at the same first sight, a hull listed there gets
-- that combat AI. Fast, forward-armed light hulls fly as fighters (strafing passes); everything else keeps the
-- engine's base AI (side-armed, slow-turning and missile-boat hulls fight worse as fighters). The middle
-- frigates (Phobos, Stalker, Nirvana) stay on the base AI until the combat lab's mirror matches say otherwise
-- (tools/combat_lab.py --enemy-ai fighter). A ship given an AI by hand keeps it. The arena uses the same table
-- (ARENA.state.enemy_ai = "hull").
-- Missiles: an enemy missile in flight near the crews, fired by a tuned ship, gets that ship's missile agility.
-- Loaded by the Combat world plugin (world/combat.lua), which ticks it. Test: tests/world/combat.lua.

TUNE = TUNE or {}

TUNE.RANGE_U       = 20
TUNE.SCAN_SECS     = 1.0      -- new enemies are looked for this often
TUNE.MISSILE_SECS  = 0.5      -- ... and their missiles
TUNE.MISSILE_U     = 12       -- missiles are looked for this far from each player ship
TUNE.PAGE          = 8        -- ships per page on the GM screen
TUNE.AIS = {
    {id = "default",       label = "base"},
    {id = "fighter",       label = "fighter"},
    {id = "missilevolley", label = "missile volley"},
    {id = "evasion",       label = "evasion"},
}

-- Combat AI by hull (the stock template name). The MT52 Hornet is a fighter already (its template's default).
-- Kept as the base AI (not listed): Phobos T3/M3, Stalker Q7/R7, Nirvana R5 (to be decided in the lab), Fiend G4,
-- Piranha F12, Ranus U, Atlantis X23, Starhammer II, Defense platform.
TUNE.HULL_AI = {
    ["MT52 Hornet"] = "fighter",
    ["Adder MK5"]   = "fighter",
    ["Adder MK8"]   = "fighter",
    ["WX-Lindworm"] = "fighter",
}
if TUNE.hull_ai_on == nil then TUNE.hull_ai_on = true end

TUNE.ships = TUNE.ships or {}     -- ship -> {dial = D, ai = id or nil (as built), ai_by = "hull" | "gm", settings}
TUNE.seen = TUNE.seen or {}       -- ship -> true: already looked at for the default dial
TUNE.default_dial = TUNE.default_dial or 1.0
TUNE._next_scan, TUNE._next_missiles = 0, 0

local U = 1000

-- ── Which ships ──────────────────────────────────────────────────────────────
local function _isShip(o)
    local ok, yes = pcall(function() return isObjectType(o, "CpuShip") end)
    return ok and yes
end

local function _hostileTo(s, p)
    local ok, yes = pcall(function() return s:isEnemy(p) end)
    return ok and yes
end

-- Flown by PILOT (no engine AI to change): left alone.
local function _piloted(s) return PILOT and PILOT.isPiloted and PILOT.isPiloted(s) end

-- The enemy ships within TUNE.RANGE_U of any player ship: {{ship, dist}, ...}, nearest first (each ship once,
-- at its distance to the nearest player ship it is hostile to).
function TUNE.nearby()
    local best = {}
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) then
            local x, y = p:getPosition()
            for _, o in ipairs(getObjectsInRadius(x, y, TUNE.RANGE_U * U)) do
                if _isShip(o) and RT.valid(o) and not _piloted(o) and _hostileTo(o, p) then
                    local d = RT.dist(p, o)
                    if not best[o] or d < best[o] then best[o] = d end
                end
            end
        end
    end
    local out = {}
    for s, d in pairs(best) do out[#out + 1] = {ship = s, dist = d} end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

-- The ships selected on the GM's map (AI ships only), in the same form (distance to the nearest player ship).
function TUNE.selected()
    local out = {}
    local ok, sel = pcall(getGMSelection)
    for _, o in ipairs(ok and sel or {}) do
        if _isShip(o) and RT.valid(o) and not _piloted(o) then
            local d = math.huge
            for _, p in ipairs(RT.players or {}) do if RT.valid(p) then d = math.min(d, RT.dist(p, o)) end end
            out[#out + 1] = {ship = o, dist = d}
        end
    end
    table.sort(out, function(a, b) return a.dist < b.dist end)
    return out
end

-- ── Tuning one ship ──────────────────────────────────────────────────────────
function TUNE.dialOf(s) return TUNE.ships[s] and TUNE.ships[s].dial or 1.0 end
function TUNE.aiOf(s) return TUNE.ships[s] and TUNE.ships[s].ai or nil end

local function _rec(s)
    local r = TUNE.ships[s]
    if not r then r = {dial = 1.0}; TUNE.ships[s] = r end
    return r
end

-- Set a ship's dial (kept within TRIM's range, to two places). Returns the dial set, or nil.
function TUNE.setDial(s, D)
    if not (RT.valid(s) and TRIM) then return nil end
    local settings = TRIM.dialSettings(D)
    TRIM.capture(s)
    if not TRIM.apply(s, settings) then return nil end
    local r = _rec(s)
    r.dial, r.settings = settings.dial or 1.0, settings
    TUNE.seen[s] = true
    return r.dial
end

function TUNE.nudgeDial(s, step) return TUNE.setDial(s, TUNE.dialOf(s) + step) end

-- Set a ship's combat AI (an id from TUNE.AIS). `by`: "gm" (default) or "hull". Returns the id, or nil.
function TUNE.setAI(s, id, by)
    if not RT.valid(s) then return nil end
    local ok = pcall(function() s:setAI(id) end)
    if not ok then return nil end
    local r = _rec(s)
    r.ai, r.ai_by = id, by or "gm"
    return id
end

-- The AI TUNE.HULL_AI gives a ship's hull, or nil.
function TUNE.hullAI(s)
    local ok, tn = pcall(function() return s:getTypeName() end)
    return ok and TUNE.HULL_AI[tn] or nil
end

-- Give a ship its hull's AI, unless the GM gave it one. Returns the id set, or nil.
function TUNE.applyHullAI(s)
    local r = TUNE.ships[s]
    if r and r.ai_by == "gm" then return nil end
    local id = TUNE.hullAI(s)
    if not id then return nil end
    return TUNE.setAI(s, id, "hull")
end

-- The next AI in TUNE.AIS after the ship's.
function TUNE.cycleAI(s)
    local cur, i = TUNE.aiOf(s) or "default", 1
    for k, a in ipairs(TUNE.AIS) do if a.id == cur then i = k end end
    return TUNE.setAI(s, TUNE.AIS[i % #TUNE.AIS + 1].id)
end

function TUNE.aiLabel(id)
    if not id then return "as built" end
    for _, a in ipairs(TUNE.AIS) do if a.id == id then return a.label end end
    return id
end

function TUNE.setDefaultDial(D)
    local s = TRIM and TRIM.dialSettings(D) or {dial = 1.0}
    TUNE.default_dial = s.dial or 1.0
    return TUNE.default_dial
end

-- ── Every frame (from the Combat plugin) ─────────────────────────────────────
-- New enemies get the default dial; tuned ships' missiles get their agility.
function TUNE.tick(now)
    now = now or getScenarioTime()
    if now >= TUNE._next_scan then
        TUNE._next_scan = now + TUNE.SCAN_SECS
        for s in pairs(TUNE.ships) do if not RT.valid(s) then TUNE.ships[s] = nil end end
        for s in pairs(TUNE.seen) do if not RT.valid(s) then TUNE.seen[s] = nil end end
        for _, e in ipairs(TUNE.nearby()) do
            local s = e.ship
            if not TUNE.seen[s] then
                TUNE.seen[s] = true
                if not TUNE.ships[s] and math.abs(TUNE.default_dial - 1) > 1e-9 then TUNE.setDial(s, TUNE.default_dial) end
                if TUNE.hull_ai_on then TUNE.applyHullAI(s) end
            end
        end
    end
    if now >= TUNE._next_missiles and TRIM then
        TUNE._next_missiles = now + TUNE.MISSILE_SECS
        TUNE.tuneMissiles()
    end
end

-- Enemy missiles near the crews, fired by a ship with a dial: its missile agility (once per missile).
function TUNE.tuneMissiles()
    if not next(TUNE.ships) then return 0 end
    local n = 0
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) then
            local x, y = p:getPosition()
            for _, o in ipairs(getObjectsInRadius(x, y, TUNE.MISSILE_U * U)) do
                local ok, owner = pcall(function()
                    return o.components.missile_flight and o.components.explode_on_touch and o.components.explode_on_touch.owner
                end)
                local r = ok and owner and TUNE.ships[owner]
                if r and r.settings and TRIM.onMissile(o, r.settings) then n = n + 1 end
            end
        end
    end
    return n
end

-- ── The GM screen ────────────────────────────────────────────────────────────
local function _shipLine(e)
    local s = e.ship
    local ok, tn = pcall(function() return s:getTypeName() end)
    return string.format("%s (%s) %.1fU: dial %.2f, %s", s:getCallSign(), ok and tn or "?", e.dist / U,
        TUNE.dialOf(s), TUNE.aiLabel(TUNE.aiOf(s)))
end

-- What the list shows, as text for the GM.
function TUNE.listText(list, title)
    local L = {title or string.format("Enemies within %dU of the crews: %d", TUNE.RANGE_U, #list)}
    for _, e in ipairs(list) do L[#L + 1] = "  " .. _shipLine(e) end
    if #list == 0 then L[#L + 1] = "  (none)" end
    L[#L + 1] = string.format("New enemies get dial %.2f; AI by hull %s.", TUNE.default_dial,
        TUNE.hull_ai_on and "on (fighters: Hornet, Adder MK5/MK8, WX-Lindworm)" or "off")
    return table.concat(L, "\n")
end

local showList, showShip

showShip = function(s, back)
    clearGMFunctions()
    addGMFunction("← Enemies", back)
    if not RT.valid(s) then addGMFunction("(gone)", back); return end
    addGMFunction(string.format("%s: dial %.2f", s:getCallSign(), TUNE.dialOf(s)), function() end)
    addGMFunction("Dial - (easier)", function() TUNE.nudgeDial(s, -TRIM.DIAL_STEP); showShip(s, back) end)
    addGMFunction("Dial + (harder)", function() TUNE.nudgeDial(s, TRIM.DIAL_STEP); showShip(s, back) end)
    addGMFunction("Dial 1 (as built)", function() TUNE.setDial(s, 1.0); showShip(s, back) end)
    addGMFunction("AI: " .. TUNE.aiLabel(TUNE.aiOf(s)), function() TUNE.cycleAI(s); showShip(s, back) end)
end

-- source: "range" (enemies near the crews) or "selection" (the GM's map selection).
showList = function(back, source, page)
    clearGMFunctions()
    page = page or 1
    local list = (source == "selection") and TUNE.selected() or TUNE.nearby()
    local function again() showList(back, source, page) end
    addGMFunction("← Combat", back)
    addGMFunction(string.format("New enemies: %.2f -", TUNE.default_dial), function()
        TUNE.setDefaultDial(TUNE.default_dial - TRIM.DIAL_STEP); again()
    end)
    addGMFunction(string.format("New enemies: %.2f +", TUNE.default_dial), function()
        TUNE.setDefaultDial(TUNE.default_dial + TRIM.DIAL_STEP); again()
    end)
    addGMFunction("AI by hull: " .. (TUNE.hull_ai_on and "ON" or "OFF"), function()
        TUNE.hull_ai_on = not TUNE.hull_ai_on; again()
    end)
    addGMFunction(source == "selection" and "Show: map selection" or string.format("Show: within %dU", TUNE.RANGE_U),
        function() showList(back, source == "selection" and "range" or "selection", 1) end)
    addGMFunction(string.format("Refresh (%d)", #list), function()
        addGMMessage(TUNE.listText(list, source == "selection"
            and string.format("Ships selected on the map: %d", #list) or nil))
        again()
    end)
    if #list > 0 then
        addGMFunction("All: dial -", function() for _, e in ipairs(list) do TUNE.nudgeDial(e.ship, -TRIM.DIAL_STEP) end; again() end)
        addGMFunction("All: dial +", function() for _, e in ipairs(list) do TUNE.nudgeDial(e.ship, TRIM.DIAL_STEP) end; again() end)
        for _, a in ipairs(TUNE.AIS) do
            local id = a.id
            addGMFunction("All: " .. a.label .. " AI", function() for _, e in ipairs(list) do TUNE.setAI(e.ship, id) end; again() end)
        end
    end
    local pages = math.max(1, math.ceil(#list / TUNE.PAGE))
    page = math.min(page, pages)
    for i = (page - 1) * TUNE.PAGE + 1, math.min(#list, page * TUNE.PAGE) do
        local s = list[i].ship
        addGMFunction(_shipLine(list[i]), function() showShip(s, again) end)
    end
    if page > 1 then addGMFunction("< Previous page", function() showList(back, source, page - 1) end) end
    if page < pages then addGMFunction(string.format("Next page > (%d/%d)", page, pages), function() showList(back, source, page + 1) end) end
end

-- The GM screen, with `back` returning to the caller's.
function TUNE.showGM(back) showList(back, "range", 1) end
