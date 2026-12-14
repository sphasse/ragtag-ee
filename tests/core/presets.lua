-- Engineering presets (RT.PRESETS, ee/ragtag/core/presets.lua): the six buttons on Engineering and Engineering+,
-- saving the sliders (power and coolant requests) as preset A, moving them, restoring A (the requests set back),
-- an empty slot, the summary the crew sees, and the presets read back from script storage (as after a restart),
-- kept by ship name.
--
-- Not covered: pressing the buttons on a real Engineering screen (the functions they call are tested), and the
-- power and coolant settling to the requests (the engine's own ramp).

T.suite("core")

local A
local P = RT.PRESETS
local function near(a, b) return math.abs((a or -1) - b) < 0.01 end

T.step("setup", function()
    A = T.P()
    P.KEY = "ragtag.engpresets.test"   -- never the real presets
    P._data = nil
    getScriptStorage():set(P.KEY, "")
end)

T.step("the buttons", function()
    local names, captions = {}, {}
    local f = A.components.custom_ship_functions
    for i = 1, #f do names[tostring(f[i].name)] = true; captions[tostring(f[i].caption)] = true end
    for _, st in ipairs({"engineering", "engineering+"}) do
        for _, s in ipairs({"A", "B", "C"}) do
            T.check("buttons: Save " .. s .. " on " .. st, names["rt_preset_save_" .. s .. "_" .. st])
            T.check("buttons: Restore " .. s .. " on " .. st, names["rt_preset_restore_" .. s .. "_" .. st])
        end
    end
    T.check("buttons: the captions", captions["Save A"] and captions["Restore C"])
    -- Restore A, B, C first, then Save A, B, C.
    local order = {}
    for i = 1, #f do
        local n = tostring(f[i].name)
        if n:sub(-12) == "_engineering" then
            local ok, o = pcall(function() return f[i].order end)
            order[#order + 1] = {name = n, order = ok and o or 0}
        end
    end
    table.sort(order, function(a, b) return a.order < b.order end)
    local seq = {}
    for _, o in ipairs(order) do
        local kind, slot = o.name:match("^rt_preset_(%a+)_(%a)_engineering$")
        if kind then seq[#seq + 1] = (kind == "restore" and "Restore " or "Save ") .. slot end
    end
    T.eq("buttons: restores first, then saves", table.concat(seq, ", "),
        "Restore A, Restore B, Restore C, Save A, Save B, Save C")
end)

T.step("save A", function()
    A:commandSetSystemPowerRequest("impulse", 1.5)
    A:commandSetSystemPowerRequest("beamweapons", 1.2)
    A:commandSetSystemCoolantRequest("impulse", 4)
    local pw, cl = P.request(A, "impulse")
    T.check("sliders: impulse 150%, coolant 4", near(pw, 1.5) and near(cl, 4), pw .. " / " .. cl)
    local preset = P.save(A, "A")
    T.check("saved: impulse", preset and near(preset.impulse[1], 1.5) and near(preset.impulse[2], 4))
    T.check("saved: beams", near(preset.beamweapons[1], 1.2))
    T.check("saved: every system the ship has", preset.reactor ~= nil and preset.frontshield ~= nil)
    local s = P.summary(preset)
    T.check("summary: what changed", s:find("impulse 150% (coolant 4)", 1, true) ~= nil and s:find("beams 120%", 1, true) ~= nil, s)
    T.check("summary: not what didn't", s:find("reactor", 1, true) == nil, s)
end)

T.step("move the sliders, restore A", function()
    A:commandSetSystemPowerRequest("impulse", 0.5)
    A:commandSetSystemPowerRequest("beamweapons", 1.0)
    A:commandSetSystemCoolantRequest("impulse", 0)
    T.check("moved", near((P.request(A, "impulse")), 0.5))
    local function messages()
        local n, f = 0, A.components.custom_ship_functions
        for i = 1, #f do if tostring(f[i].name):find("rt_preset_msg", 1, true) then n = n + 1 end end
        return n
    end
    local before = messages()
    T.check("restore: done", P.restore(A, "A"))
    T.eq("restore: no pop-up", messages(), before)
    local pw, cl = P.request(A, "impulse")
    T.check("restore: impulse back to 150%, coolant 4", near(pw, 1.5) and near(cl, 4), pw .. " / " .. cl)
    T.check("restore: beams back to 120%", near((P.request(A, "beamweapons")), 1.2))
end)

T.step("an empty slot", function()
    T.check("empty: B has nothing", P.get(A, "B") == nil)
    T.check("empty: restoring B does nothing", not P.restore(A, "B"))
    T.check("empty: impulse untouched", near((P.request(A, "impulse")), 1.5))
end)

T.step("kept across restarts, by ship name", function()
    P._data = nil   -- read back from script storage, as a new session would
    local preset = P.get(A, "A")
    T.check("storage: A read back", preset ~= nil and near(preset.impulse[1], 1.5) and near(preset.impulse[2], 4))
    local raw = getScriptStorage():get(P.KEY)
    T.check("storage: under the ship's name", type(raw) == "string" and raw:find(A:getCallSign(), 1, true) ~= nil)
end)

T.step("tidy up", function()
    for _, sys in ipairs(P.SYSTEMS) do
        pcall(function() A:commandSetSystemPowerRequest(sys, 1) end)
        pcall(function() A:commandSetSystemCoolantRequest(sys, 0) end)
    end
    getScriptStorage():set(P.KEY, "")
    P.KEY, P._data = "ragtag.engpresets", nil
end)
