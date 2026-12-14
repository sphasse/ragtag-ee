-- ee/ragtag/core/presets.lua
-- Engineering presets: three named settings (A, B, C) of every system's power and coolant, saved and
-- restored with six buttons on Engineering and Engineering+ ("Restore A", "Restore B", "Restore C", then "Save A",
-- "Save B", "Save C"). Saving (with a pop-up of what was kept) records each
-- system's requested power (0-300%) and coolant (the sliders); restoring sends the same requests the sliders
-- do, so power and coolant move at the engine's usual rate (no instant jump, heat as normal).
--
-- Kept in the server's script storage (scriptstorage.json, beside the fight log), by ship name, so a ship's
-- presets outlast restarting the game and starting a new session on the same server, whichever PC runs
-- Engineering. A scenario cannot store anything on a client PC.
-- Part of core (RT). Loaded by ee/ragtag/core.lua; do not require directly. Test: tests/core/presets.lua.

RT.PRESETS = RT.PRESETS or {}
local P = RT.PRESETS

P.KEY      = "ragtag.engpresets"
P.SLOTS    = {"A", "B", "C"}
P.STATIONS = {"engineering", "engineering+"}
P.SYSTEMS  = {"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive",
              "frontshield", "rearshield"}
P.NAMES    = {reactor = "reactor", beamweapons = "beams", missilesystem = "missiles", maneuver = "maneuver",
              impulse = "impulse", warp = "warp", jumpdrive = "jump", frontshield = "front shield",
              rearshield = "rear shield"}
P.ORDER    = 300   -- the buttons' place on the station (after anything else core adds)

P._shown = P._shown or {}   -- ship -> true: its buttons are on

-- ── Storage ──────────────────────────────────────────────────────────────────
-- {callsign = {A = {system = {power, coolant}}, ...}}, read once and written back after each save.
function P.all()
    if P._data then return P._data end
    local raw = getScriptStorage():get(P.KEY)
    local t
    if type(raw) == "string" and raw ~= "" then
        local ok, v = pcall(fromJSON, raw)
        if ok and type(v) == "table" then t = v end
    end
    P._data = t or {}
    return P._data
end

local function _write() getScriptStorage():set(P.KEY, toJSON(P.all())) end

function P.get(ship, slot)
    if not RT.valid(ship) then return nil end
    local mine = P.all()[ship:getCallSign()]
    return mine and mine[slot] or nil
end

-- ── Reading and setting the sliders ──────────────────────────────────────────
local function _has(ship, sys)
    local ok, yes = pcall(function() return ship:hasSystem(sys) end)
    return ok and yes
end

-- The ship's requested power and coolant for one system (the slider positions).
function P.request(ship, sys)
    local pw, cl = 1, 0
    pcall(function() pw = __getSystemPropertyByName(ship, sys, "power_request") or 1 end)
    pcall(function() cl = __getSystemPropertyByName(ship, sys, "coolant_request") or 0 end)
    return pw, cl
end

local function _pct(x) return math.floor((x or 0) * 100 + 0.5) end

-- "impulse 150%, beams 120% (coolant 4)": every system off its defaults (100%, no coolant).
function P.summary(preset)
    local parts = {}
    for _, sys in ipairs(P.SYSTEMS) do
        local v = preset[sys]
        if v and (math.abs(v[1] - 1) > 0.005 or (v[2] or 0) > 0.005) then
            local s = string.format("%s %d%%", P.NAMES[sys], _pct(v[1]))
            if (v[2] or 0) > 0.005 then s = s .. string.format(" (coolant %g)", math.floor(v[2] * 10 + 0.5) / 10) end
            parts[#parts + 1] = s
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or "everything at 100%, no coolant"
end

local function _say(ship, text)
    local key = "rt_preset_msg_" .. math.floor(getScenarioTime() * 10)
    for _, st in ipairs(P.STATIONS) do pcall(function() ship:addCustomMessage(st, key .. st, text) end) end
end

-- Save the ship's sliders as preset `slot`. Returns the preset.
function P.save(ship, slot)
    if not RT.valid(ship) then return nil end
    local preset = {}
    for _, sys in ipairs(P.SYSTEMS) do
        if _has(ship, sys) then
            local pw, cl = P.request(ship, sys)
            preset[sys] = {math.floor(pw * 1000 + 0.5) / 1000, math.floor(cl * 1000 + 0.5) / 1000}
        end
    end
    local all = P.all()
    local cs = ship:getCallSign()
    all[cs] = all[cs] or {}
    all[cs][slot] = preset
    _write()
    _say(ship, string.format("Preset %s saved: %s.", slot, P.summary(preset)))
    return preset
end

-- Set the ship's sliders to preset `slot`. Returns true, or false when nothing is saved there.
-- Coolant is lowered before it is raised, so a system's share is free when another asks for it.
function P.restore(ship, slot)
    if not RT.valid(ship) then return false end
    local preset = P.get(ship, slot)
    if not preset then
        _say(ship, string.format("Preset %s is empty: set the power and coolant, then press Save %s.", slot, slot))
        return false
    end
    local raise = {}
    for _, sys in ipairs(P.SYSTEMS) do
        local v = preset[sys]
        if v and _has(ship, sys) then
            pcall(function() ship:commandSetSystemPowerRequest(sys, v[1]) end)
            local _, cl = P.request(ship, sys)
            if (v[2] or 0) <= cl then
                pcall(function() ship:commandSetSystemCoolantRequest(sys, v[2] or 0) end)
            else
                raise[#raise + 1] = {sys, v[2]}
            end
        end
    end
    for _, r in ipairs(raise) do pcall(function() ship:commandSetSystemCoolantRequest(r[1], r[2]) end) end
    return true   -- no pop-up: the sliders moving say it (the playtest, 2026-12-13)
end

-- ── The buttons ──────────────────────────────────────────────────────────────
function P.addButtons(ship)
    if not RT.valid(ship) then return end
    for _, st in ipairs(P.STATIONS) do
        for i, slot in ipairs(P.SLOTS) do
            local s = slot
            pcall(function()
                -- Restore A, B, C first, then Save A, B, C (the playtest, 2026-12-13).
                ship:addCustomButton(st, "rt_preset_restore_" .. s .. "_" .. st, "Restore " .. s,
                    function() P.restore(ship, s) end, P.ORDER + i)
                ship:addCustomButton(st, "rt_preset_save_" .. s .. "_" .. st, "Save " .. s,
                    function() P.save(ship, s) end, P.ORDER + #P.SLOTS + i)
            end)
        end
    end
    P._shown[ship] = true
end

-- Per frame (RT.update): every player ship gets its buttons once.
function P.update()
    for _, p in ipairs(RT.players) do
        if RT.valid(p) and not P._shown[p] then P.addButtons(p) end
    end
end
