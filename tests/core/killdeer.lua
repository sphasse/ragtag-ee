-- the killdeer (core/killdeer.lua): the "killdeer" upgrade, sold with the probe upgrades; a probe linked to Science
-- gives Relay a "Killdeer" button; pressed, the probe fakes a distress call. Concord patrols (PROX), port guards and
-- lane pickets (world/defenders.lua) within reach go to look, search, and go back to work; each answers a call once;
-- one out of reach, one in a fight, one with a ship stopped, a pirate patrol and a ship a mission spawned do not.
-- Caught near the probe: Concord standing. The call ends. The ship's systems page arrives with the upgrade.
--
-- The patrol here is a group put straight into PROX's list (its slower checks held off, so only the decoy runs);
-- the guards and pickets are the plugin's own. Not covered: pressing the button on a real Relay screen (Relay's link
-- is set directly), the ships flying there (they are moved), how long a search really takes (the clock is moved).

T.suite("core", {proximity = true})

local U = 1000
local CB = RT.KILLDEER
local A, st, probe, group, far, pirate, rogue, caught, rep0, fight, stop, slot, pk
local ox, oy = -700 * U, 700 * U    -- open space, far from every port and zone

local function stateOf(p) return RT.shipState(p) end
local function link(p, pr) p.components.radar_link.linked_entity = pr end
local function at(dx, dy) return function() return ox + dx * U, oy + dy * U end end
-- A real probe: launched by the ship (the engine's ScanProbe() helper is broken in this build), then found, put
-- where `where()` says and linked to Science. Steps, so call it at the top level: `probe` is set when they are done.
local _seen = {}
local function newProbe(where)
    T.step("launch a probe", function()
        for _, o in ipairs(getObjectsInRadius(0, 0, 3000000)) do
            if o.components.allow_radar_link then _seen[o] = true end
        end
        A:setScanProbeCount(A:getMaxScanProbeCount())
        local x, y = where()
        A:commandLaunchProbe(x, y)
    end)
    T.waitFor("the probe is out", function()
        local ax, ay = A:getPosition()
        for _, o in ipairs(getObjectsInRadius(ax, ay, 3000)) do
            if o.components.allow_radar_link and not _seen[o] then
                probe = o
                local x, y = where()
                probe:setPosition(x, y)
                pcall(function() probe:setTarget(x, y) end)
                link(A, probe)
                return true
            end
        end
        return false
    end, 3)
end
local function concordShip(x, y)
    return CpuShip():setTemplate("MT52 Hornet"):setFaction("Concord"):setPosition(x, y):orderIdle()
end
local function groupAt(x, y, fields)
    local g = {ships = {concordShip(x, y)}, concord = true, region_name = "the Concord Core", target = A,
               spawn_x = x, spawn_y = y, is_shakedown = true, shakedown_state = "approaching"}
    for k, v in pairs(fields or {}) do g[k] = v end
    st.active[#st.active + 1] = g
    return g
end
local function arrive(ships)
    local px, py = probe:getPosition()
    for _, s in ipairs(ships) do if RT.valid(s) then s:setPosition(px + 500, py) end end
end
local function endCalls() for _, b in ipairs(CB.active()) do b.ends = T.now() end end
RT.on(function(ev) if ev.type == "killdeer_caught" then caught = (caught or 0) + 1 end end)

T.step("on sale with the probe upgrades", function()
    A = T.P()
    st = T.world("proximity")
    local u = RT.upgradeById("killdeer")
    T.check("catalogue: there", u ~= nil)
    T.eq("catalogue: the probe line", u.line, "probes")
    T.eq("catalogue: a modest price", u.cost, 300)
    T.check("catalogue: the description says why it's called a killdeer", u.desc:find("dragging a wing", 1, true) ~= nil, u.desc)
    local n = 0
    for cs, info in pairs(RT.stations) do
        T.eq("sold at " .. cs .. ": where probe upgrades are", RT.stocks(info, "killdeer"), RT.stocks(info, "fast_probes"))
        if RT.stocks(info, "killdeer") then n = n + 1 end
    end
    T.check("sold somewhere", n > 0, n)
    T.check("the ship has a radar link (Relay's Link to Science)", A.components.radar_link ~= nil)
    st.next_check = 1e12      -- no spawns and no slow checks: only the per-tick passes run on our group
    T.moveTo(ox, oy)
end)
newProbe(at(15, 0))
T.wait(1)
T.step("without the upgrade: no button", function()
    T.check("no button", not stateOf(A).cb_button, tostring(stateOf(A).cb_button))
    T.check("can't call", not CB.trigger(A))
    T.check("no page yet", SCIDB.get("killdeer_manual") == nil)
    RT.grantUpgrade("killdeer", "test", A)
end)
T.waitFor("fitted: the button for the linked probe", function()
    return type(stateOf(A).cb_button) == "string" and stateOf(A).cb_button:find("Killdeer", 1, true) == 1
end, 3)
T.waitFor("fitted: the ship's systems page", function() return SCIDB.get("killdeer_manual") ~= nil end, 5)
T.step("the page", function()
    local d = SCIDB.get("killdeer_manual"):getLongDescription()
    for _, part in ipairs({"links it to Science", "\"Killdeer\"", CB.SECS .. " seconds", CB.REACH_U .. "U", CB.EXPOSE_U .. "U",
                           math.abs(CB.EXPOSE_REP) .. " Concord standing", "Pirates don't answer",
                           "WHY \"KILLDEER\"", "as if it were broken", "The probe is the broken wing"}) do
        T.check("page: " .. part, d:find(part, 1, true) ~= nil, d)
    end
    -- The scene: a Concord patrol 10U from the probe, another 30U off, a pirate patrol and a Concord ship of nobody's.
    group = groupAt(ox + 25 * U, oy)
    far = groupAt(ox + 45 * U, oy)
    pirate = groupAt(ox + 20 * U, oy + 3 * U, {concord = false})
    pirate.ships[1]:setFaction("Corsairs")
    rogue = concordShip(ox + 18 * U, oy - 3 * U)
end)

-- ── The call ────────────────────────────────────────────────────────────────
T.step("call", function()
    T.check("call: works", CB.trigger(A))
    T.check("call: once per probe", not CB.trigger(A))
    T.eq("call: one call", #CB.active(), 1)
end)
T.waitFor("the patrol in reach answers", function() return group.decoyed == true end, 3)
T.step("who answered", function()
    T.check("countdown on Relay", type(stateOf(A).cb_info) == "string" and stateOf(A).cb_info:find("Killdeer", 1, true) == 1,
        tostring(stateOf(A).cb_info))
    T.check("no button while it calls", not stateOf(A).cb_button)
    T.check("out of reach (30U): no", not far.decoyed)
    T.check("pirates: no", not pirate.decoyed)
    local ok, order = pcall(function() return rogue:getOrder() end)
    T.eq("a Concord ship of nobody's (a mission's): its orders untouched", ok and order or "?", "Idle")
    arrive(group.ships)
end)
T.waitFor("searching at the probe", function() return group.cb.call and group.cb.call.arrived ~= nil end, 3)
T.step("the search ends, nobody near", function()
    group.cb.call.arrived = T.now() - CB.SEARCH_SECS - 1
    rep0 = T.rep("Concord", A)
end)
T.waitFor("back to its patrol", function() return not group.decoyed end, 3)
T.step("found nothing", function()
    T.eq("standing unchanged (15U off)", T.rep("Concord", A), rep0)
    T.check("not caught", caught == nil)
end)
T.wait(1)
T.step("each call answered once", function()
    T.check("not again for the same call", not group.decoyed)
    endCalls()
end)
T.wait(1)
T.step("the call ends", function()
    T.eq("no calls", #CB.active(), 0)
    T.check("no countdown", not stateOf(A).cb_info)
    T.check("a probe calls once: no button for it", not stateOf(A).cb_button)
    T.moveTo(ox + 26 * U, oy + 10 * U)      -- 4U from the next probe: inside the 8U
end)

-- ── Caught: the ship beside its probe when they arrive ──────────────────────
newProbe(at(30, 10))                         -- about 17U from where the patrol searched: in reach
T.waitFor("a new probe, a new button", function() return stateOf(A).cb_button ~= nil end, 3)
T.step("call again", function() T.check("call 2", CB.trigger(A)) end)
T.waitFor("the patrol answers the new call", function() return group.decoyed == true end, 3)
T.step("they arrive", function()
    arrive(group.ships)
    rep0 = T.rep("Concord", A)
end)
T.waitFor("searching", function() return group.cb.call and group.cb.call.arrived ~= nil end, 3)
T.step("search over", function() group.cb.call.arrived = T.now() - CB.SEARCH_SECS - 1 end)
T.waitFor("done", function() return not group.decoyed end, 3)
T.step("caught", function()
    T.eq("caught: standing", T.rep("Concord", A) - rep0, CB.EXPOSE_REP)
    T.eq("caught: the event", caught, 1)
    endCalls()
    T.moveTo(ox, oy - 40 * U)
    fight = groupAt(ox + 3 * U, oy - 40 * U, {is_shakedown = false})
    stop = groupAt(ox - 3 * U, oy - 40 * U, {shakedown_state = "pending"})
end)

-- ── Who won't leave what it's doing ─────────────────────────────────────────
newProbe(at(12, -40))
T.step("call near a fight and a stop", function() T.check("call 3", CB.trigger(A)) end)
T.wait(1.5)
T.step("they stay", function()
    T.check("in a fight: stays", not fight.decoyed)
    T.check("ship stopped: stays", not stop.decoyed)
    endCalls()
    for _, g in ipairs({group, far, pirate, fight, stop}) do
        for _, s in ipairs(g.ships) do if RT.valid(s) then s:destroy() end end
    end
    st.active = {}
    rogue:destroy()
    slot = T.world("defenders").slots["Concord Station Arbiter"]
    T.check("guard: on duty", slot and RT.valid(slot.ship))
    local gx, gy = slot.ship:getPosition()
    T.moveTo(gx + 30 * U, gy)
end)

-- ── A port guard and a lane picket ──────────────────────────────────────────
newProbe(function() local gx, gy = slot.ship:getPosition(); return gx + 10 * U, gy end)
T.step("call by the port", function() T.check("call 4", CB.trigger(A)) end)
T.waitFor("guard: answers", function() return slot.cb and slot.cb.call ~= nil end, 3)
T.step("guard: arrives", function() arrive({slot.ship}) end)
T.waitFor("guard: searching", function() return slot.cb.call and slot.cb.call.arrived ~= nil end, 3)
T.step("guard: search over", function() slot.cb.call.arrived = T.now() - CB.SEARCH_SECS - 1 end)
T.waitFor("guard: back to its post", function() return slot.cb.call == nil end, 3)
T.step("guard: defending its port again", function()
    local ok, order = pcall(function() return slot.ship:getOrder() end)
    T.eq("guard: its order", ok and order or "?", "Defend Target")
    endCalls()
    pk = T.world("defenders").pickets[1]
    T.check("picket: there", pk ~= nil and #DEFENDERS.picketShips() > 0)
    for _, s in ipairs(pk.ships) do if RT.valid(s) then local lx, ly = s:getPosition(); T.moveTo(lx + 30 * U, ly); break end end
end)
newProbe(function()
    for _, s in ipairs(pk.ships) do if RT.valid(s) then local lx, ly = s:getPosition(); return lx + 10 * U, ly end end
end)
T.step("call by the picket", function() T.check("call 5", CB.trigger(A)) end)
T.waitFor("picket: answers", function() return pk.decoyed == true end, 3)
T.step("picket: they arrive", function() arrive(pk.ships) end)
T.waitFor("picket: searching", function() return pk.cb.call and pk.cb.call.arrived ~= nil end, 3)
T.step("picket: done", function() pk.cb.call.arrived = T.now() - CB.SEARCH_SECS - 1 end)
T.waitFor("picket: back to its beat", function() return not pk.decoyed end, 3)
T.step("taken off", function()
    endCalls()
    T.moveTo(ox, oy)
end)
newProbe(at(10, 0))
T.step("revoke", function() RT.revokeUpgrade("killdeer", A) end)
T.wait(1)
T.step("gone with the upgrade", function()
    T.check("no button", not stateOf(A).cb_button)
    SCIDB.sync()
    T.check("no page (after a sync)", SCIDB.get("killdeer_manual") == nil)
end)
