-- Passenger jobs: generated with a request (hurry, quiet, nervous, sightseer, plain); a "no Concord space" fare is
-- never offered from or to a Concord port; taken at the origin through the board and dropped off docked at the
-- destination (paid the fare); quiet: the ship in a Concord region cuts the fare by 40%, once; nervous: a hull hit
-- cuts it by 30%, once; sightseer: passing within 6U of the sight adds 30%; the passengers chatter in the log.
-- Not covered: what the log lines look like on Relay.

T.suite("jobs")

local HOME = "Port Vesper"
local M_p = JOBS._registry.passenger
local fares, m, c0 = {}, nil, nil

local function cut(base, f) return math.max(5, math.floor(base * f / 5 + 0.5) * 5) end

T.step("fares of every kind", function()
    for _ = 1, 200 do
        local j = T.makeJob("passenger", HOME)
        fares[j.need] = fares[j.need] or j
    end
    for _, need in ipairs({"hurry", "quiet", "nervous", "sightseer", "plain"}) do
        T.check("a " .. need .. " fare", fares[need] ~= nil)
    end
    T.check("hurry: urgent", fares.hurry.urgent)
    T.check("sightseer: a sight that is neither end", fares.sightseer.sight and fares.sightseer.sight ~= HOME
        and fares.sightseer.sight ~= fares.sightseer.dest)
    T.check("the request in the brief", fares.quiet.brief:find("Avoid Concord space", 1, true) ~= nil, fares.quiet.brief)
    T.check("reward a multiple of 5", fares.plain.reward % 5 == 0)
    -- From a Concord port: never a fare that must avoid Concord space.
    local quiet = 0
    for _ = 1, 60 do
        if T.makeJob("passenger", "Concord Station Arbiter").need == "quiet" then quiet = quiet + 1 end
    end
    T.eq("no quiet fares from a Concord port", quiet, 0)
end)

-- ── A plain fare through the board ───────────────────────────────────────────
T.step("post a plain fare", function() m = T.postJob(fares.plain) end)
T.takeJob(function() return m end)
T.step("taken", function()
    T.check("taken: active", T.activeEntry(m) ~= nil)
    m._chat_at = T.now()   -- the passengers talk
end)
T.wait(2)
T.step("chatter", function() T.check("they talk", (m._chat_i or 0) >= 1) end)
T.dock(function() return T.find(m.dest) end)
T.wait(5)   -- arriving in a new region pays survey credits (checked every few seconds): let that land first
T.step("credits", function() c0 = T.credits() end)
T.talk(function() return T.find(m.dest) end, {"Drop off"})
T.step("dropped off", function()
    T.eq("paid the fare", T.credits() - c0, m.reward)
    T.check("done", T.activeEntry(m) == nil)
end)
T.closeComms()

-- ── Quiet: Concord space ─────────────────────────────────────────────────────
T.step("quiet fare, into Concord space", function()
    T.undock()
    m = fares.quiet
    JOBS.accept(m, true)
    local x, y = T.find("Lumen Exchange"):getPosition()   -- the Concord Core
    T.moveTo(x + 8000, y)
end)
T.wait(2)
T.step("the fare cut", function()
    T.check("quiet: noticed", m.breached)
    T.eq("quiet: 40% less", m.reward, cut(m.base_reward, 0.6))
    T.moveTo(-60000, 80000)
end)
T.wait(2)
T.step("only once", function()
    T.eq("quiet: still 40% less", m.reward, cut(m.base_reward, 0.6))
    JOBS.complete(T.activeEntry(m))
end)

-- ── Nervous: a hull hit ──────────────────────────────────────────────────────
T.step("nervous fare", function()
    m = fares.nervous
    JOBS.accept(m, true)
end)
T.wait(1)
T.step("a hit", function()
    T.check("nervous: calm so far", not m.shaken)
    T.P():setHull(T.P():getHull() - 10)
end)
T.wait(2)
T.step("shaken", function()
    T.check("nervous: shaken", m.shaken)
    T.eq("nervous: 30% less", m.reward, cut(m.base_reward, 0.7))
    T.P():setHull(T.P():getHullMax())
    JOBS.complete(T.activeEntry(m))
end)

-- ── Sightseer: the sight on the way ──────────────────────────────────────────
T.step("sightseer fare", function()
    m = fares.sightseer
    JOBS.accept(m, true)
    T.check("sightseer: not yet", not m.saw)
    local x, y = T.find(m.sight):getPosition()
    T.moveTo(x + 4000, y)
end)
T.wait(2)
T.step("saw it", function()
    T.check("sightseer: saw it", m.saw)
    T.eq("sightseer: 30% more", m.reward, cut(m.base_reward, 1.3))
    JOBS.complete(T.activeEntry(m))
end)
