-- new_job: the GM writes a delivery job in the director console's "Post a job" form, with typed cargo,
-- briefing and completion message (EE's GM screen has no text box; its in-game "Jobs... → New
-- delivery..." picks them from the delivery archetypes). GM only: it changes the game.
-- args: origin, dest (ports, by name), cargo, brief, done (typed text; empty keeps an archetype's),
--       pay (credits) and minutes (empty: what the board would offer), urgent = "yes" | "no",
--       kind = "special" | "normal", ship = a player ship's callsign | "any" (empty: the primary ship),
--       mode = "post" (on the origin's board) | "assign" (straight to the ship)
DIR.ACTIONS.new_job = function(a, cmd)
    local h = DIR._h
    if not h.fromGM(cmd) then return false, "GM only" end
    if not (GMCONSOLE and GMCONSOLE.buildDelivery) then return false, "this scenario has no GM jobs" end
    if not RT.anyPlayerAlive() then return false, "no player ship" end

    -- Ports: one of the board's ports, by exact name (the form offers the list).
    local function port(v)
        local name = h.str(v, 60, "")
        for _, cs in ipairs(GMCONSOLE.ports()) do
            if cs == name then return cs end
        end
        return nil
    end
    local origin, dest = port(a.origin), port(a.dest)
    if not origin then return false, "unknown starting port: " .. h.str(a.origin, 60, "(none)") end
    if not dest then return false, "unknown ending port: " .. h.str(a.dest, 60, "(none)") end

    -- Ship: a live player ship by callsign, "any", or the primary ship.
    local who = RT.player
    local ship_name = h.str(a.ship, 40, "")
    if ship_name == "any" then
        who = "any"
    elseif ship_name ~= "" then
        who = nil
        RT.forEachPlayer(function(p) if p:getCallSign() == ship_name then who = p end end)
        if not who then return false, "no player ship called " .. ship_name end
    end

    local pay = h.num(a.pay, 0, 20000, nil)
    local minutes = h.num(a.minutes, 1, 240, nil)
    local spec = {
        origin = origin, dest = dest,
        cargo = h.str(a.cargo, 60, nil), brief = h.str(a.brief, 800, nil), done = h.str(a.done, 400, nil),
        pay = pay and math.floor(pay + 0.5) or nil, secs = minutes and math.floor(minutes * 60) or nil,
        urgent = a.urgent == "yes", special = a.kind ~= "normal", who = who,
    }
    local mode = a.mode == "assign" and "assign" or "post"
    if mode == "assign" and who == "any" then return false, "pick a ship to assign it to, or post it" end
    local m, text
    if mode == "assign" then
        m, text = GMCONSOLE.assignDelivery(spec)
    else
        m, text = GMCONSOLE.postDelivery(spec)
    end
    if not m then return false, text end
    return true, (mode == "assign" and "given: " or "posted: ") .. m.short .. ", " .. m.reward .. "cr, "
        .. math.floor(m.time_limit / 60) .. "m"
end
