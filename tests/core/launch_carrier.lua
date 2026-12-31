-- A launch lives and dies with its carrier (core/shuttle.lua, S.dropWithCarrier; the user, 2026-12-30). The Magpie
-- lost with the Finch in the clamp: the Finch goes too, not marked lost, nothing charged for it, and no ship is left
-- (the world waits); the rebuilt Magpie (picked on the ship list) has the Finch back in the clamp. The Finch out
-- flying when the Magpie is lost: it goes too, and comes back the same way. A Finch already lost stays lost: the
-- rebuilt Magpie has none until one is bought. A = the Magpie, N / M / R = it rebuilt.
--
-- Not covered: a crew aboard the Finch being sent back to the ship screen (the engine does that for any destroyed
-- player ship), and the Linnet (the heavy frame's second launch goes by the same code, per slot).

T.suite("core")

local S = RT.SHUTTLE
local A, N, M, R, F
local NAME

-- The Magpie rebuilt the way the crew does it: a Light Freighter from the ship list's entry for it.
local function rebuild()
    for _, e in ipairs(getSpawnablePlayerShips()) do
        if e[2] == "Light Freighter: " .. NAME then return e[1]() end
    end
end
local function lostMark()
    local l = RT.campaign.launches_lost
    return l ~= nil and l["1"] == true
end

T.step("the Magpie with a bay", function()
    A = T.P()
    NAME = RT.campaign.ship_name
    RT.grantUpgrade("shuttle_bay", "test", A)
    T.undock()
    T.moveTo(-60000, -60000)
end)
T.waitFor("the Finch in the clamp", function() return S.of(A) ~= nil and S.isAboard(S.of(A)) end, 20)

-- ── Lost with the Finch aboard ───────────────────────────────────────────────
T.step("the Magpie is lost with the Finch aboard", function()
    F = S.of(A)
    RT.setCredits(1000, A)
    A:destroy()
end)
T.wait(2)
T.step("the Finch went with it", function()
    T.check("aboard: the Finch is gone", not RT.valid(F))
    T.check("aboard: no ship left, so the world waits", not RT.anyPlayerAlive())
    T.check("aboard: not marked lost", not lostMark())
    T.eq("aboard: charged once, for the Magpie", RT.campaign.credits, 500)
    T.check("aboard: not a craft any more", not RT.isCraft(F))
end)
T.step("the Magpie rebuilt", function() N = rebuild() end)
T.waitFor("the Finch back in the clamp", function()
    return RT.valid(N) and S.of(N) ~= nil and S.isAboard(S.of(N))
end, 20)
T.step("back as it was", function()
    T.check("rebuilt: the campaign ship", RT.players[1] == N)
    T.check("rebuilt: a new Finch, the new Magpie's launch", S.of(N) ~= F and RT.carrierOf(S.of(N)) == N)
    T.eq("rebuilt: still 500", RT.campaign.credits, 500)
end)

-- ── Lost with the Finch out flying ───────────────────────────────────────────
T.step("the Finch flies out", function() F = S.of(N); F:commandUndock() end)
T.waitFor("the Finch out", function() return not S.isAboard(F) end, 5)
T.wait(1)
T.step("the Magpie is lost with the Finch out", function() N:destroy() end)
T.wait(2)
T.step("the Finch went with it", function()
    T.check("flying: the Finch is gone", not RT.valid(F))
    T.check("flying: no ship left", not RT.anyPlayerAlive())
    T.check("flying: not marked lost", not lostMark())
    T.eq("flying: charged once, for the Magpie", RT.campaign.credits, 250)
end)
T.step("the Magpie rebuilt again", function() M = rebuild() end)
T.waitFor("the Finch back in the clamp again", function()
    return RT.valid(M) and S.of(M) ~= nil and S.isAboard(S.of(M))
end, 20)

-- ── A Finch already lost stays lost ──────────────────────────────────────────
T.step("the Finch lost, then the Magpie", function()
    T.check("markLost: done", S.markLost(M, 1))
    T.check("markLost: marked", lostMark())
end)
T.wait(1)
T.step("the Magpie is lost", function() M:destroy() end)
T.wait(2)
T.step("rebuilt without one", function() R = rebuild() end)
T.wait(3)
T.step("no free Finch", function()
    T.check("lost: the campaign ship", RT.valid(R) and RT.players[1] == R)
    T.check("lost: no Finch", S.of(R) == nil)
    T.check("lost: still marked lost", lostMark() and S.isLost(R, 1))
end)
