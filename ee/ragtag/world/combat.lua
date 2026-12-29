-- ee/ragtag/world/combat.lua
-- Combat: the world plugin for what balances the combat experience (the files in world/combat/). It loads
-- the pieces the sandbox uses, BOUT (the fight log: one row per ship per fight, the crews' 1-5 verdict),
-- MATCH (opponents picked by a skill learned from those fights; the Pit's offers), TRIM (enemy levers and the
-- difficulty dial) and TUNE (the GM's live tuning of the enemies near the crews: each one's dial and combat AI,
-- and a dial for new enemies), ticks TUNE and shows the GM their state. PILOT (our own combat AI) is in the same
-- folder for the Combat Arena (scenario 65), not loaded by the sandbox yet. ENCOUNTER notices every fight a crew is in
-- and rates it by its numbers (the session report's FIGHTS, the director's "fight" events). Test: tests/world/combat.lua.

require("ragtag/world/combat/bout.lua")
require("ragtag/world/combat/match.lua")
require("ragtag/world/combat/trim.lua")
require("ragtag/world/combat/tune.lua")
require("ragtag/world/combat/encounter.lua")   -- ENCOUNTER: every fight, noticed and rated by its numbers

COMBAT = COMBAT or {}

-- The GM's "Combat status": the fight log, and each ship's crew number, skill and fights this run.
function COMBAT.statusText()
    local rows = BOUT.rows()
    local lines = {string.format("COMBAT: the fight log holds %d rows (all runs, all sources).", #rows), ""}
    local any = false
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) then
            any = true
            local cs = p:getCallSign()
            local fought, won, rated = 0, 0, 0
            for _, r in ipairs(rows) do
                if r.ship == cs and r.session == BOUT.session then
                    fought = fought + 1
                    if r.outcome == "won" then won = won + 1 end
                    if r.rating then rated = rated + 1 end
                end
            end
            local crew = BOUT.crewOf(p)
            local skill = (PIT and PIT.skill) and string.format("%.2f", PIT.skill(p)) or "-"
            lines[#lines + 1] = string.format("%s: crew %s, Pit skill %s; this run %d fights, %d won, %d rated.", cs,
                crew > 0 and tostring(crew) or "-", skill, fought, won, rated)
        end
    end
    if not any then lines[#lines + 1] = "No player ships." end
    lines[#lines + 1] = ""
    local tuned = 0
    for _ in pairs(TUNE.ships) do tuned = tuned + 1 end
    lines[#lines + 1] = string.format("Tuning: new enemies get dial %.2f; %d ship(s) tuned by hand or by default.",
        TUNE.default_dial, tuned)
    lines[#lines + 1] = "Sources: the Pit's bouts (the Combat Arena logs its own). PILOT: the Arena only."
    return table.concat(lines, "\n")
end

-- Pirates weigh their odds against a crew by MATCH (PARLEY, world/shared/parley.lua, asks the "fight_odds" service;
-- it never names MATCH): the crew's R against the gang's ships, with the ship's Pit skill.
RT.provide("fight_odds", function(ships, who)
    local powers = {}
    for _, s in ipairs(ships) do
        local ok, tn = pcall(function() return s:getTypeName() end)
        powers[#powers + 1] = {power = MATCH.power(s), name = ok and tn or "?"}
    end
    local skill = (PIT and PIT.skill) and PIT.skill(who) or 1
    return MATCH.ratioPowers(MATCH.crewPower({who}), powers, skill)
end)

local P = {id = "combat", name = "Combat"}

function P.update(st, delta, now)
    TUNE.tick(now)
    ENCOUNTER.tick(now)
end

-- Every player ship gone (WORLD.shipsLost): the open field fights close as lost (ENCOUNTER.tick closes a fight whose
-- ship is gone).
function P.shipsLost(st, now)
    ENCOUNTER.tick(now)
end

function P.gmMenu(add, showSelf)
    add("Combat status", function() addGMMessage(COMBAT.statusText()) end)
    add("Combat tuning...", function() TUNE.showGM(showSelf) end)
end

WORLD.register(P)
