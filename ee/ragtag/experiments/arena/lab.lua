-- ee/ragtag/experiments/arena/lab.lua
-- LAB: one SIM series run unattended in a headless game, for tools/combat_lab.py. The tool writes a scenario
-- that sets LAB_CONFIG, loads the Combat Arena, then this file, and calls LAB.run(LAB_CONFIG) after init and
-- LAB.tick() every frame. Every fight-log row is printed as "[LAB] ROW <json>" as it is written, and
-- "[LAB] DONE" when the series ends; the tool reads them from the game's log. The rows go to their own
-- script-storage key (BOUT.LOG_KEY below), never the real fight log.
--   LAB_CONFIG = {kind = "mirror" | "singles" | "spread", repeats = 3, dials = {0.8, 1.0, 1.25, 1.5},
--                 pilot = nil | "rookie" | "veteran" | "ace", loadout = "decent", shard = {i, n}, max_secs = 240,
--                 enemy_ai = nil | "hull" | "default" | "fighter" | "missilevolley" | "evasion"}
-- Test: tests/core/sim.lua.

LAB = LAB or {}

function LAB.run(cfg)
    cfg = cfg or {}
    BOUT.LOG_KEY = "ragtag.fightlog.lab"
    BOUT._log = nil
    BOUT.clearLog()
    LAB.printed = 0
    local st = SIM.state
    st.repeats = math.max(1, math.floor(tonumber(cfg.repeats) or SIM.REPEATS))
    st.dials = cfg.dials or {}
    st.pilot = cfg.pilot
    st.shard = cfg.shard
    if cfg.loadout then st.loadout = cfg.loadout end
    if cfg.max_secs then SIM.MAX_SECS = cfg.max_secs end
    ARENA.state.enemy_ai = cfg.enemy_ai   -- nil: as built; "hull"; or an engine AI id (ARENA.applyEnemyAI)
    SIM.GAP_SECS = 1
    local n, why = SIM.start(cfg.kind or "mirror")
    if not n then
        print("[LAB] NOTHING " .. tostring(why))
        print("[LAB] DONE")
        return false
    end
    print(string.format("[LAB] START %d fights", n))
    LAB.active = true
    return true
end

function LAB.tick()
    if not LAB.active then return end
    local rows = BOUT.rows()
    for i = (LAB.printed or 0) + 1, #rows do print("[LAB] ROW " .. toJSON(rows[i])) end
    LAB.printed = #rows
    if not SIM.running() then
        LAB.active = false
        print("[LAB] DONE")
    end
end
