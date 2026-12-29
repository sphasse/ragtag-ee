-- The event bus (RT.emit / RT.on), scripted beats, state providers, and the AI director's
-- mailbox on top of them. The director only observes: it hears events and state, and its side of the
-- mailbox carries no commands (one written there anyway is ignored).
--
-- Not covered: the HTTP side (tools/smoke_test.py drives the real mailbox over /exec.lua) and the
-- Python director itself.

T.suite("core")

local heard = {}
local function count(etype)
    local n = 0
    for _, ev in ipairs(heard) do if ev.type == etype then n = n + 1 end end
    return n
end
local function last(etype)
    for i = #heard, 1, -1 do if heard[i].type == etype then return heard[i] end end
end

-- ── The bus ──────────────────────────────────────────────────────────────────
T.step("subscribe and emit", function()
    RT.on(function(ev) heard[#heard + 1] = ev end)
    RT.emit("test_event", {n = 7}, "high")
    local ev = last("test_event")
    T.check("bus: a listener hears an event", ev ~= nil)
    T.eq("bus: its data", ev and ev.data.n, 7)
    T.eq("bus: its priority", ev and ev.pri, "high")
    T.check("bus: it is timestamped", ev and type(ev.t) == "number")
    RT.emit("test_plain")
    T.eq("bus: priority defaults to normal", last("test_plain").pri, "normal")
    T.eq("bus: data defaults to an empty table", next(last("test_plain").data), nil)
end)
T.step("a broken listener does not break the game", function()
    local logged = T.expectLogged(function()
        RT.on(function(ev) if ev.type == "test_boom" then error("listener blew up") end end)
        RT.emit("test_boom")
    end)
    T.check("bus: the error is logged", #logged == 1, table.concat(logged, " / "))
    T.check("bus: the other listeners still heard it", last("test_boom") ~= nil)
end)

-- ── The game reports through the bus ─────────────────────────────────────────
T.step("game code emits", function()
    RT.setObjective("Test objective", true)
    T.eq("emit: objective", last("objective") and last("objective").data.text, "Test objective")
    RT.grantUpgrade("sensor_suite", "test", T.P())
    T.eq("emit: upgrade", last("upgrade") and last("upgrade").data.id, "sensor_suite")
    T.eq("emit: upgrade names the ship", last("upgrade").data.ship, T.P():getCallSign())
end)

-- ── Beats ────────────────────────────────────────────────────────────────────
local fired_by = {}
T.step("a beat fires once", function()
    RT.defineBeat("test_beat", {desc = "A test beat", fn = function(src) fired_by[#fired_by + 1] = src end})
    T.check("beat: not fired yet", not RT.beatFired("test_beat"))
    local ok = RT.fireBeat("test_beat", "script")
    T.check("beat: fired", ok and RT.beatFired("test_beat"))
    T.eq("beat: told who fired it", fired_by[1], "script")
    T.eq("beat: reported", last("beat") and last("beat").data.id, "test_beat")
    T.check("beat: not twice", not RT.fireBeat("test_beat", "gm"))
    T.eq("beat: the function ran once", #fired_by, 1)
    T.check("beat: unknown beat refused", not RT.fireBeat("no_such_beat"))
    T.check("beat: the scenario's own beat is on the list", RT.beats["first_undock"] ~= nil)
end)

-- ── State providers ──────────────────────────────────────────────────────────
T.step("state providers are merged", function()
    RT.addStateProvider(function() return {test_value = 42} end)
    RT.addStateProvider(function() error("provider blew up") end)
    local st = RT.extraState()
    T.eq("state: a provider's value", st.test_value, 42)
    T.check("state: the universe's provider", st.region ~= nil)
    T.check("state: the scenario's provider", st.phase ~= nil)
end)

-- ── Services: a lower layer asks, an upper layer answers (2026-12-29) ────────
T.step("services: asked, answered, defaults", function()
    T.eq("ask: nobody provides, the default", RT.ask("test_nobody", "dflt", 1), "dflt")
    RT.provide("test_sum", function(a, b) return a + b end)
    T.eq("ask: answered", RT.ask("test_sum", 0, 2, 3), 5)
    -- (An error gives the default too, and logs "[RT] service ... failed", which the harness counts as an engine
    -- error, so it isn't exercised here.)
    RT.provide("test_nil", function() return nil end)
    T.eq("ask: nil gives the default", RT.ask("test_nil", 7), 7)
    -- The ones the game provides, each from the layer above the one that asks.
    T.check("station_news: the rumors plugin answers", type(RT._services.station_news) == "function")
    T.check("fight_odds: the combat plugin answers", type(RT._services.fight_odds) == "function")
    T.eq("patrolled: the Gauntlet is", RT.ask("patrolled", false, "the Gauntlet"), true)
    T.eq("patrolled: open space is not", RT.ask("patrolled", false, "nowhere at all"), false)
end)

-- ── The world on hold (RT.hold) ──────────────────────────────────────────────
T.step("the world on hold: per key", function()
    T.check("hold: nothing holds it", not RT.held())
    RT.hold("test_a", true); RT.hold("test_b", true)
    RT.hold("test_a", false)
    T.check("hold: one letting go doesn't free the other's", RT.held())
    RT.hold("test_b", false)
    T.check("hold: both let go", not RT.held())
end)

-- ── The director's mailbox listens ───────────────────────────────────────────
T.step("the mailbox queues what the game reports", function()
    T.check("dir: enabled in this scenario", DIR.enabled)
    local before = #DIR.events
    RT.emit("test_for_director", {x = 1}, "low")
    T.eq("dir: one more queued event", #DIR.events, before + 1)
    local ev = DIR.events[#DIR.events]
    T.eq("dir: it is that event", ev.type, "test_for_director")
    T.check("dir: with an id for the director to acknowledge", type(ev.id) == "number")
    local st = DIR.buildState()
    T.eq("dir: snapshot has the objective", st.objective, "Test objective")
    T.eq("dir: snapshot has the primary ship", st.player.callsign, T.P():getCallSign())
    T.eq("dir: snapshot has provider values", st.extra.test_value, 42)
    local found = false
    for _, b in ipairs(st.beats) do if b.id == "test_beat" and b.fired == 1 then found = true end end
    T.check("dir: snapshot lists beats", found)
end)
T.step("each ship is reported with its own balance", function()
    local B = T.secondShip()
    RT.setCredits(55, B)
    local st = DIR.buildState()
    T.eq("dir: two ships in the snapshot", #st.players, 2)
    T.eq("dir: the primary ship's credits", st.players[1].credits, T.credits(T.P()))
    T.eq("dir: the second ship's credits are its own", st.players[2].credits, 55)
end)
T.step("the queue stays bounded with nobody reading it", function()
    for i = 1, 100 do RT.emit("test_flood", {i = i}, "low") end
    T.check("dir: at most 60 queued", #DIR.events <= 60, #DIR.events)
end)

-- ── Observation only: the mailbox carries no commands ────────────────────────
-- The director's side of the mailbox is a heartbeat (what it has read, whether its console is open). A command
-- written into it, by an old director or anyone else, is never read: nothing changes in the game.
T.step("a command in the director's mailbox is ignored", function()
    T.check("dir: no command handler", DIR.execute == nil and DIR.ACTIONS == nil)
    local objective, name = RT.objective, T.P():getCallSign()
    local pending = #DIR.events
    getScriptStorage():set(DIR.KEY_IN, string.format(
        '{"proto":2,"run":"%s","hb":777,"event_ack":0,"gm":0,"cmds":['
        .. '{"id":1,"action":"set_objective","args":{"text":"Obey the director"},"source":"gm"},'
        .. '{"id":2,"action":"rename_ship","args":{"name":"Hacked"},"source":"gm"}]}', DIR.run))
    DIR.last_pump = -100
    DIR.update(0)
    T.eq("dir: the heartbeat was read", DIR.last_hb, 777)
    T.eq("dir: the objective is unchanged", RT.objective, objective)
    T.eq("dir: the ship keeps its name", T.P():getCallSign(), name)
    T.eq("dir: nothing acknowledged away", #DIR.events >= pending, true)
    getScriptStorage():set(DIR.KEY_IN, "")
end)

-- ── The director console: the status panels ──────────────────────────────────
T.step("the console's status panels go out only while it is open", function()
    DIR.gm_until, DIR._gm_cache = 0, nil
    T.check("gm: not in the snapshot with the console closed", DIR.buildState().gm == nil)
    DIR.gm_until = getScenarioTime() + 15
    local st = DIR.buildState()
    T.check("gm: in the snapshot while it is open", st.gm ~= nil and #st.gm.panels > 0)
    T.check("gm: no job form any more", st.gm ~= nil and st.gm.job == nil)
    T.check("gm: never in what the model reads (state.player)", st.player.gm == nil)
    DIR.gm_until, DIR._gm_cache = 0, nil
end)

-- ── With the director switched off the game does not queue for it ────────────
T.step("director off", function()
    DIR.enabled = false
    local before = #DIR.events
    local n = count("test_off")
    RT.emit("test_off")
    T.eq("off: nothing queued for the director", #DIR.events, before)
    T.eq("off: other listeners still hear it", count("test_off"), n + 1)
    DIR.enabled = true
end)
