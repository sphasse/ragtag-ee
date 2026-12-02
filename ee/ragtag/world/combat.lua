-- ee/ragtag/world/combat.lua
-- Combat: the world plugin for what balances the combat experience (the files in world/combat/). It loads
-- the pieces the sandbox uses, BOUT (the fight log: one row per ship per fight, the crews' 1-5 verdict) and
-- MATCH (opponents picked by a skill learned from those fights; the Pit's offers), and shows the GM their
-- state. TRIM (enemy levers, mercy as the crews' hull goes) and PILOT (our own combat AI) are in the same
-- folder for the Combat Arena (scenario 65), not loaded by the sandbox yet. Test: tests/world/combat.lua.

require("ragtag/world/combat/bout.lua")
require("ragtag/world/combat/match.lua")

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
    lines[#lines + 1] = "Sources: the Pit's bouts (the Combat Arena logs its own). TRIM and PILOT: the Arena only."
    return table.concat(lines, "\n")
end

local P = {id = "combat", name = "Combat"}

function P.gmMenu(add, showSelf)
    add("Combat status", function() addGMMessage(COMBAT.statusText()) end)
end

WORLD.register(P)
