-- ee/ragtag/world/shared/hollow.lua
-- HOLLOW: every Hollow ship's registry. The Hollow are the Pale Sun colonists (scenarios/sandbox/plan.md,
-- Arc 5), and their ships were colony ships: each one carries a Pale Sun colony registry ("PSC-0213") as
-- its callsign. The Maw is a finite set of them, so the same ship keeps its number across sessions and
-- Sauvola's list (the List arc) can only pay for so many:
--   * the verse's Hollow garrisons: fixed registries by slot (GARRISON, in VERSE.GARRISONS order; the
--     defense platforms carry none: something the Hollow built, not a colony ship),
--   * the Kittiwake, PSC-0417, a fixed placement of its own on the Maw's far side (the List's end),
--   * the Maw's proximity patrols: a POOL; each patrol ship takes one that is not flying now, and when
--     every one is out the Maw sends no more (world/proximity.lua),
--   * the Maw arc's own field: FIELD, by slot.
-- When the Lullaby wakes a ship (the Maw arc), it takes a friendlier name (HOLLOW.name).
-- Loaded by core.lua (before the verse builds its garrisons).
--
--   HOLLOW.registry(n)                "PSC-0213"
--   HOLLOW.dress(ship, reg)           callsign and the scan descriptions of a Hollow colony ship
--   HOLLOW.registryOf(ship)           its registry, or nil
--   HOLLOW.nextGarrison()             the next garrison registry (the verse, in order)
--   HOLLOW.poolPick()                 a pool registry not flying now, or nil when all are out
--   HOLLOW.name(reg)                  the ship's own name ("Kittiwake", "Long Furrow", ...)
--   HOLLOW.payable(reg)               one of the Maw's registries (garrison, pool, field or the Kittiwake)

HOLLOW = HOLLOW or {}

function HOLLOW.registry(n) return string.format("PSC-%04d", n) end

HOLLOW.KITTIWAKE = "PSC-0417"

local function _regs(list)
    local out = {}
    for i, n in ipairs(list) do out[i] = HOLLOW.registry(n) end
    return out
end

-- The verse's Hollow garrison ships, in order (drift.lua: the Maw's three groups).
HOLLOW.GARRISON = _regs({112, 138, 151, 203, 229, 264, 288, 305, 331})

-- The Maw's patrols draw from these (24).
HOLLOW.POOL = (function()
    local t = {}
    for i = 1, 24 do t[i] = 340 + i * 3 end   -- 0343 .. 0412
    return _regs(t)
end)()

-- The Maw arc's own field, by slot (50: 36 spread from the heart out, 13 in the outer ring, spares).
HOLLOW.FIELD = (function()
    local t = {}
    for i = 1, 50 do t[i] = 500 + i * 11 end  -- 0511 .. 1050
    return _regs(t)
end)()

local _payable = {[HOLLOW.KITTIWAKE] = true}
for _, set in ipairs({HOLLOW.GARRISON, HOLLOW.POOL, HOLLOW.FIELD}) do
    for _, r in ipairs(set) do _payable[r] = true end
end
function HOLLOW.payable(reg) return reg ~= nil and _payable[reg] == true end

function HOLLOW.registryOf(ship)
    local ok, cs = pcall(function() return ship:getCallSign() end)
    if ok and type(cs) == "string" and cs:match("^PSC%-%d%d%d%d$") then return cs end
    -- A woken ship has its name: the registry is kept on the side.
    return HOLLOW._woken and HOLLOW._woken[ship] or nil
end

-- What Science reads on a Hollow colony ship.
HOLLOW.DESC_SIMPLE = "Hollow vessel."
function HOLLOW.descFull(reg)
    return "Registry: overwritten. Partial hull markings: " .. reg .. ", a Pale Sun colony registry. "
        .. "The hull has been rebuilt around something that is not in any shipyard's catalogue."
end

function HOLLOW.dress(ship, reg)
    pcall(function()
        ship:setCallSign(reg)
        ship:setDescriptions(HOLLOW.DESC_SIMPLE, HOLLOW.descFull(reg))
    end)
    return ship
end

-- The verse's garrisons, in order (VERSE.buildGarrisons calls this once per Hollow ship).
HOLLOW._garrison_i = 0
function HOLLOW.resetGarrisons() HOLLOW._garrison_i = 0 end
function HOLLOW.nextGarrison()
    HOLLOW._garrison_i = HOLLOW._garrison_i + 1
    return HOLLOW.GARRISON[HOLLOW._garrison_i]
end

-- The patrol pool: registries flying now are taken.
HOLLOW._out = HOLLOW._out or {}   -- registry -> the ship flying it (true: held while a patrol is made)
local function _busy(s) return s == true or (s ~= nil and s ~= true and s:isValid()) end
function HOLLOW.poolPick()
    local free = {}
    for _, r in ipairs(HOLLOW.POOL) do
        if not _busy(HOLLOW._out[r]) then HOLLOW._out[r] = nil; free[#free + 1] = r end
    end
    if #free == 0 then return nil end
    return free[math.random(#free)]
end
function HOLLOW.take(reg, ship) HOLLOW._out[reg] = ship end
function HOLLOW.poolFree()
    local n = 0
    for _, r in ipairs(HOLLOW.POOL) do
        if not _busy(HOLLOW._out[r]) then n = n + 1 end
    end
    return n
end

-- ── Names, for the wake ─────────────────────────────────────────────────────
local _FIRST = {"Long", "Seventh", "Patient", "Green", "Early", "Quiet", "Second", "Northern", "Golden", "Late",
                "Low", "Steady", "Gentle", "Wide", "Kind", "Far"}
local _SECOND = {"Furrow", "Harvest", "Orchard", "Meadow", "Fallow", "Granary", "Plough", "Hearth", "Rain",
                 "Season", "Acre", "Thresher", "Lantern", "Heron", "Sparrow", "Willow", "Barley", "Morning"}

function HOLLOW.name(reg)
    if reg == HOLLOW.KITTIWAKE then return "Kittiwake" end
    local n = tonumber((reg or ""):match("(%d+)$")) or 0
    return _FIRST[n % #_FIRST + 1] .. " " .. _SECOND[(n // #_FIRST) % #_SECOND + 1]
end

-- A ship the wake reached takes its own name; its registry is kept (HOLLOW.registryOf).
HOLLOW._woken = HOLLOW._woken or {}
function HOLLOW.wakeName(ship)
    local reg = HOLLOW.registryOf(ship)
    if not reg then return nil end
    HOLLOW._woken[ship] = reg
    local name = HOLLOW.name(reg)
    pcall(function() ship:setCallSign(name) end)
    return name
end

-- Has the wake reached this ship (HOLLOW.wakeName)?
function HOLLOW.isWoken(ship) return HOLLOW._woken[ship] ~= nil end
