-- ee/ragtag/gm_console.lua
-- The campaign GM console: Campaign Status, Reputation..., Jobs..., Ship Upgrades...
-- Sits on top of everything (it reads RT, JOBS, STATS and friends), so it is loaded by the
-- scenario, not by core. A scenario's addSessionGMFunctions() calls GMCONSOLE.add{...} and then
-- adds its own buttons (story arcs, world plugins, campaign tools).
--
--   GMCONSOLE.add{session = <session number shown in Campaign Status>}
--
-- Submenus return to the main screen with clearGMFunctions() + addSessionGMFunctions(), the
-- global every campaign scenario defines.

GMCONSOLE = GMCONSOLE or {}

-- ── Texts and jobs shared by the in-game menus and the director's browser console ──────────
-- The GM screen can only show them in its small pop-up (addGMMessage); the director console
-- (director/console.html) shows the same texts full height and has real text boxes for jobs.

-- What a faction's standing does, as lines (the Reputation status).
local function _repEffects(faction, rep)
    local lines = {}
    if faction == "Concord" then
        if rep < -500 then
            lines[#lines+1] = "  Action: Shakedowns suspended (treated as wanted)"
        elseif rep < -200 then
            lines[#lines+1] = "  Action: Inspection — detention threat, patrol goes hostile"
        elseif rep < 0 then
            lines[#lines+1] = "  Action: Inspection — fine offer"
        elseif rep < 200 then
            lines[#lines+1] = "  Action: Inspection — nothing flagged"
        elseif rep < 500 then
            lines[#lines+1] = "  Action: Inspection — clean pass"
        else
            lines[#lines+1] = "  Action: Inspection — callsign recognized, compliment"
        end
    elseif faction == "Corsairs" then
        if rep <= -400 then
            lines[#lines+1] = "  Action: Patrols 50% more frequent (very aggressive)"
        elseif rep <= -200 then
            lines[#lines+1] = "  Action: Patrols 30% more frequent"
        else
            lines[#lines+1] = "  Action: Patrol spawn rate normal"
        end
    elseif faction == "Hollow" or faction == "Relic" then
        lines[#lines+1] = "  Action: Always hostile — no rep effects"
        return lines
    end
    if rep < -400 then
        lines[#lines+1] = "  Jobs: board closed at this faction's stations"
    elseif rep < -200 then
        lines[#lines+1] = "  Jobs: 2 fewer offers at this faction's stations"
    elseif rep < 0 then
        lines[#lines+1] = "  Jobs: 1 fewer offer at this faction's stations"
    else
        lines[#lines+1] = "  Jobs: full board at this faction's stations"
    end
    return lines
end

-- One ship's standing with every faction and what it does.
function GMCONSOLE.repText(p)
    if not RT.valid(p) then return "That ship is gone." end
    local msg = {"REPUTATION STATUS: " .. p:getCallSign()}
    for _, faction in ipairs({"Concord", "Corsairs", "Independent", "Hollow", "Relic"}) do
        local rep = RT.getReputation(faction, p) or 0
        msg[#msg+1] = ""
        msg[#msg+1] = string.format("%s: %+d", faction, rep)
        for _, line in ipairs(_repEffects(faction, rep)) do msg[#msg+1] = line end
    end
    return table.concat(msg, "\n")
end

-- "Campaign Status": the primary ship's record, the other ships, and the STATS overview.
function GMCONSOLE.campaignText(session)
    session = session or GMCONSOLE._session
    local lines = {"=== CAMPAIGN STATUS ===\n"}
    if RT.campaign then
        table.insert(lines, string.format("Session: %d", (session or 1)))
        -- The primary ship's record (the arc ship). Other ships: see OTHER SHIPS below.
        local primary = RT.player
        table.insert(lines, string.format("Credits: %d", RT.credits(primary)))

        -- Upgrades and investment
        local total_invested = RT.upgradeSpend(primary)
        local upgrade_lines = {}
        for _, id in ipairs(RT.upgrades(primary)) do
            local u = RT.upgradeById(id)
            if u then upgrade_lines[#upgrade_lines+1] = string.format("  %s (%dcr)", u.name, u.cost) end
        end
        local tier = JOBS.maxTier(primary)
        local next_threshold = tier == 0 and 500 or (tier == 1 and 1000 or nil)
        local tier_note = next_threshold
            and string.format(" — tier %d (next tier at %dcr)", tier, next_threshold)
            or  string.format(" — tier %d (max)", tier)
        table.insert(lines, string.format("\nUPGRADES: %dcr invested%s", total_invested, tier_note))
        if #upgrade_lines == 0 then
            table.insert(lines, "  (none)")
        else
            for _, l in ipairs(upgrade_lines) do table.insert(lines, l) end
        end

        table.insert(lines, "\nREPUTATION:")
        local factions = {"Concord", "Corsairs", "Independent", "Hollow", "Relic", "Unknown"}
        for _, faction in ipairs(factions) do
            local rep = RT.getReputation(faction, primary)
            local standing = ""
            if rep >= 50 then standing = " (Friendly)"
            elseif rep >= 20 then standing = " (Liked)"
            elseif rep >= -20 then standing = " (Neutral)"
            elseif rep >= -50 then standing = " (Disliked)"
            else standing = " (Hostile)" end
            table.insert(lines, string.format("  %s: %+d%s", faction, rep, standing))
        end

        -- Every other player ship has its own credits, standing and upgrades.
        local others = {}
        for i = 2, #RT.players do
            local p = RT.players[i]
            if RT.valid(p) then
                others[#others + 1] = string.format("  %s: %dcr, %dcr in upgrades (tier %d), Concord %+d, Independent %+d",
                    p:getCallSign(), RT.credits(p), RT.upgradeSpend(p), JOBS.maxTier(p),
                    RT.getReputation("Concord", p), RT.getReputation("Independent", p))
            end
        end
        if #others > 0 then
            table.insert(lines, "\nOTHER SHIPS:")
            for _, l in ipairs(others) do table.insert(lines, l) end
        end
    end
    -- Overall overview: money, jobs by type, regions, story arcs, achievements.
    if STATS then
        table.insert(lines, "")
        table.insert(lines, STATS.reportText())
    end
    return table.concat(lines, "\n")
end

-- ── GM jobs: a delivery the GM writes (in-game "Jobs... → New delivery...") ──
GMCONSOLE.GM_JOBS = "GM_JOBS"   -- their JOBS.inject category

local function _delivery() return JOBS.module("delivery") end

-- The ports a delivery can run between: universe stations with a job board, by name.
function GMCONSOLE.ports()
    local out = {}
    for _, s in ipairs(VERSE.STATIONS or {}) do
        if s.fac ~= "Corsairs" and s.fac ~= "Hollow" and RT.valid(RT.find(s.cs)) then
            out[#out + 1] = s.cs
        end
    end
    table.sort(out)
    return out
end

-- Posted GM jobs still in the engine (waiting on a board or taken and under way).
function GMCONSOLE.gmJobs()
    return JOBS.injectedIn(GMCONSOLE.GM_JOBS)
end

local function _whoName(who)
    if who == "any" then return "any ship" end
    return RT.valid(who) and who:getCallSign() or "?"
end

-- spec = {origin, dest, arch (a delivery archetype, or nil: random from the origin's), cargo, brief,
-- done (typed text: each replaces the archetype's, nil or "" keeps it), urgent, pay, secs (nil: what
-- the board would offer), special, who = a player ship | "any" | nil (the primary ship)}.
-- Returns the job record, or nil and why not.
function GMCONSOLE.buildDelivery(spec)
    if not spec.origin then return nil, "Pick a starting port first." end
    if not spec.dest then return nil, "Pick an ending port first." end
    if spec.origin == spec.dest then return nil, "The starting and ending ports are the same." end
    local who = spec.who ~= "any" and spec.who or nil
    local pay, secs = _delivery().suggest{origin = spec.origin, dest = spec.dest, urgent = spec.urgent,
                                          arch = spec.arch, ship = who}
    if not pay then return nil, "One of the ports is gone." end
    local arch = spec.arch
    if not arch then
        local pool = _delivery().archetypesFor(JOBS.stationFaction(spec.origin), spec.origin)
        arch = pool[math.random(#pool)]
    end
    local function typed(s) return type(s) == "string" and s ~= "" and s or nil end
    local cargo = typed(spec.cargo)
    local brief = typed(spec.brief)
    if not brief then
        -- The archetype's story is about its own cargo: typed cargo gets a plain line instead.
        brief = cargo and string.format("%s for %s. Mind it on the way.", cargo, spec.dest)
            or (arch.lore .. "\n\n" .. arch.accept_msg)
    end
    local m = JOBS.build("delivery", {
        origin = spec.origin, dest = spec.dest, cargo = cargo or arch.cargo, urgent = spec.urgent,
        reward = spec.pay or pay, time_limit = spec.secs or secs,
        brief = brief, complete_msg = typed(spec.done) or (not cargo and arch.recv_msg or nil),
        story = spec.special or nil, category = GMCONSOLE.GM_JOBS,
    })
    m.tier = math.min(JOBS.maxTier(who), 1)
    return m
end

function GMCONSOLE.jobSummary(m, where, who)
    return string.format("%s%s: %s\n%dm, %dcr, for %s.\n\n%s",
        m.special and "[SPECIAL] " or "", where, m.short, math.floor(m.time_limit / 60), m.reward,
        _whoName(who or RT.player), m.brief)
end

-- Post the job on its starting port's board. Returns the record (nil if not) and a summary or why not.
function GMCONSOLE.postDelivery(spec)
    local m, why = GMCONSOLE.buildDelivery(spec)
    if not m then return nil, why end
    local inj_id
    local function gone() JOBS.removeInjected(inj_id) end
    m.on_complete, m.on_fail = gone, gone   -- finished either way: off the GM list, never re-offered
    local who = spec.who or RT.player
    inj_id = JOBS.inject{
        category = GMCONSOLE.GM_JOBS, priority = 5, origin = spec.origin, record = m,
        any_ship = (who == "any") or nil,
        for_ship = (who ~= "any" and who ~= RT.player) and who or nil,
    }
    return m, GMCONSOLE.jobSummary(m, "Posted at " .. spec.origin, who)
end

-- Give the job straight to a ship (spec.who, or the primary ship). Returns the record and a summary.
function GMCONSOLE.assignDelivery(spec)
    local ship = (spec.who ~= "any" and spec.who) or RT.player
    local m, why = GMCONSOLE.buildDelivery(spec)
    if not m then return nil, why end
    if not RT.valid(ship) then return nil, "No ship to give it to." end
    if not JOBS.accept(m, false, ship) then
        return nil, ship:getCallSign() .. " already has " .. JOBS.config.max_active
            .. " jobs. Make it [SPECIAL] (no cap), or post it."
    end
    JOBS.log(m, m.brief)
    return m, GMCONSOLE.jobSummary(m, "Given to " .. ship:getCallSign(), ship)
end

-- The end-of-session report (STATS.sessionReportText): shown on every crew console of every player ship (a
-- dismissable message), and a line in each ship's log. Returns how many ships got it.
GMCONSOLE.REPORT_CONSOLES = {"helms", "weapons", "engineering", "science", "relay", "tactical", "engineering+",
                             "operations", "singlepilot", "altrelay"}
GMCONSOLE._report_n = 0
function GMCONSOLE.showSessionReport()
    local text = STATS and STATS.sessionReportText and STATS.sessionReportText()
    if not text then return 0 end
    GMCONSOLE._report_n = GMCONSOLE._report_n + 1
    GMCONSOLE.last_report = text
    local n = 0
    for _, p in ipairs(RT.players or {}) do
        if RT.valid(p) then
            n = n + 1
            for _, pos in ipairs(GMCONSOLE.REPORT_CONSOLES) do
                pcall(function() p:addCustomMessage(pos, "session_report_" .. GMCONSOLE._report_n .. "_" .. pos, text) end)
            end
            pcall(function() p:addToShipLog("[Session] The end-of-session report is on every console.", "#FFD060") end)
        end
    end
    -- The end of the session for the director too: it writes and saves the session's summary from this report and
    -- its fights (director/brain.py). Observation only: nothing comes back to the game from it.
    local fights = {}
    for i, rec in ipairs((ENCOUNTER and ENCOUNTER.session) or {}) do fights[i] = rec end
    RT.emit("session_report", {text = text, fights = fights,
        session_num = STATS.sessionNumber and STATS.sessionNumber() or nil}, "high")
    return n
end

function GMCONSOLE.add(opts)
    opts = opts or {}
    GMCONSOLE._session = opts.session
    addGMFunction("Campaign Status", function() addGMMessage(GMCONSOLE.campaignText(opts.session)) end)
    addGMFunction("Session report...", function()
        clearGMFunctions()
        addGMFunction("← Back to Main", function() clearGMFunctions(); addSessionGMFunctions() end)
        addGMFunction("Preview (GM only)", function()
            addGMMessage((STATS and STATS.sessionReportText and STATS.sessionReportText()) or "No session yet.")
        end)
        addGMFunction("Show the crew", function()
            local n = GMCONSOLE.showSessionReport()
            addGMMessage(n > 0 and ("The report is on every console of " .. n .. " ship(s).") or "No ship to show it to.")
        end)
    end)

    local function _toMain()
        clearGMFunctions()
        addSessionGMFunctions()
    end

    -- Every player ship alive, primary first.
    local function _liveShips()
        local ships = {}
        RT.forEachPlayer(function(p) ships[#ships + 1] = p end)
        return ships
    end

    -- Reputation submenu. Standing is per ship: with several ships the GM picks one first
    -- (skipped when only one ship is in play).
    local showReputation, showReputationFactionList  -- forward declarations (mutual recursion)

    local function showRepStatusPopup(p) addGMMessage(GMCONSOLE.repText(p)) end

    local function showFactionDetail(faction, p)
        clearGMFunctions()
        addGMFunction("← Back to Factions", function() showReputationFactionList(p) end)
        if not RT.valid(p) then return end
        local current = RT.getReputation(faction, p) or 0
        addGMFunction(string.format("%s %s: %+d", p:getCallSign(), faction, current), function() end)
        addGMFunction("↑  +50", function()
            if RT.valid(p) then RT.addReputation(faction, 50, "GM adjustment", p) end
            RT.saveCampaign()
            showFactionDetail(faction, p)
        end)
        addGMFunction("↓  -50", function()
            if RT.valid(p) then RT.addReputation(faction, -50, "GM adjustment", p) end
            RT.saveCampaign()
            showFactionDetail(faction, p)
        end)
    end

    showReputationFactionList = function(p)
        clearGMFunctions()
        if #_liveShips() > 1 then
            addGMFunction("← Back to Ships", showReputation)
        else
            addGMFunction("← Back to Main", _toMain)
        end
        if not RT.valid(p) then return end
        addGMFunction("Rep Status: " .. p:getCallSign(), function() showRepStatusPopup(p) end)
        local factions = {"Concord", "Corsairs", "Independent", "Hollow", "Relic"}
        for _, faction in ipairs(factions) do
            local rep = RT.getReputation(faction, p) or 0
            addGMFunction(string.format("%s (%+d)...", faction, rep), function()
                showFactionDetail(faction, p)
            end)
        end
    end

    showReputation = function()
        local ships = _liveShips()
        if #ships == 1 then showReputationFactionList(ships[1]); return end
        clearGMFunctions()
        addGMFunction("← Back to Main", _toMain)
        if #ships == 0 then addGMFunction("(no active ships)", function() end) end
        for _, p in ipairs(ships) do
            addGMFunction(p:getCallSign() .. "...", function() showReputationFactionList(p) end)
        end
    end

    addGMFunction("Reputation...", showReputation)

    local showJobsMenu

    WORLD.addGMButton(function()
        clearGMFunctions()
        addSessionGMFunctions()
    end)

    -- ── New delivery (Jobs... → New delivery...) ─────────────────────────────────
    -- The GM writes a delivery job: starting and ending port, cargo, time, pay and who it is for,
    -- then posts it on the starting port's board or hands it straight to a ship. EE's GM screen
    -- has buttons but no text box, so the cargo and its lines come from the delivery archetypes
    -- (picked, or Random). Time and pay
    -- start at what the board would offer ("suggested") and follow the ports until the GM changes
    -- them. The draft is kept between visits. Building and posting: GMCONSOLE.buildDelivery & co.
    local showNewDelivery, showPostedJobs, showPortPicker, showCargoPicker, showAdjust
    local PAGE = 12
    local _ports, _gmJobs = GMCONSOLE.ports, GMCONSOLE.gmJobs

    local function _draft()
        local d = GMCONSOLE._draft
        if not d then
            d = {arch_i = 0, urgent = false, special = true}
            GMCONSOLE._draft = d
        end
        if d.who ~= "any" and not RT.valid(d.who) then d.who = RT.player end
        return d
    end

    local function _arch(d)
        return d.arch_i > 0 and _delivery().archetypes()[d.arch_i] or nil
    end

    local function _who(d)
        if d.who == "any" then return nil end
        return d.who
    end

    local function _whoName(d)
        if d.who == "any" then return "any ship" end
        return RT.valid(d.who) and d.who:getCallSign() or "?"
    end

    -- The board's pay and time for the draft, or nil until both ports are set.
    local function _suggested(d)
        if not (d.origin and d.dest) then return nil end
        return _delivery().suggest{origin = d.origin, dest = d.dest, urgent = d.urgent,
                                   arch = _arch(d), ship = _who(d)}
    end

    local function _mins(secs) return string.format("%dm", math.floor(secs / 60)) end

    -- The draft as GMCONSOLE.buildDelivery's spec.
    local function _spec(d)
        return {origin = d.origin, dest = d.dest, arch = _arch(d), urgent = d.urgent, pay = d.pay,
                secs = d.secs, special = d.special, who = d.who}
    end

    local function _post(d)
        local _, text = GMCONSOLE.postDelivery(_spec(d))
        addGMMessage(text)
    end

    local function _assign(d)
        local _, text = GMCONSOLE.assignDelivery(_spec(d))
        addGMMessage(text)
    end

    showNewDelivery = function()
        clearGMFunctions()
        local d = _draft()
        addGMFunction("← Back to Jobs", function() showJobsMenu() end)
        addGMFunction("From: " .. (d.origin or "(pick)") .. "...", function() showPortPicker("origin", 1) end)
        addGMFunction("To: " .. (d.dest or "(pick)") .. "...", function() showPortPicker("dest", 1) end)
        local arch = _arch(d)
        addGMFunction("Cargo: " .. (arch and arch.cargo or "Random") .. "...", function() showCargoPicker(1) end)
        addGMFunction("Urgent: " .. (d.urgent and "yes" or "no"), function()
            d.urgent = not d.urgent
            showNewDelivery()
        end)
        local pay, secs = _suggested(d)
        local function adj(val, sug, fmt)
            if not sug then return "(pick ports)" end
            if not val or val == sug then return fmt(sug) .. " (suggested)" end
            return fmt(val) .. " (sugg. " .. fmt(sug) .. ")"
        end
        addGMFunction("Time: " .. adj(d.secs, secs, _mins) .. "...", function() showAdjust("secs") end)
        addGMFunction("Pay: " .. adj(d.pay, pay, function(v) return v .. "cr" end) .. "...", function() showAdjust("pay") end)
        addGMFunction("Kind: " .. (d.special and "[SPECIAL]" or "normal work"), function()
            d.special = not d.special
            showNewDelivery()
        end)
        addGMFunction("For: " .. _whoName(d), function()
            -- Cycle: each live ship (primary first), then any ship.
            local list = {}
            RT.forEachPlayer(function(p) list[#list + 1] = p end)
            list[#list + 1] = "any"
            local at = 0
            for i, w in ipairs(list) do if w == d.who then at = i end end
            d.who = list[at % #list + 1]
            showNewDelivery()
        end)
        addGMFunction("Post at " .. (d.origin and JOBS.shortName(d.origin) or "start"), function()
            _post(d); showNewDelivery()
        end)
        if d.who ~= "any" then
            addGMFunction("Assign now to " .. _whoName(d), function() _assign(d); showNewDelivery() end)
        end
        addGMFunction("Clear draft", function()
            GMCONSOLE._draft = nil
            showNewDelivery()
        end)
    end

    -- A paged list: header buttons, then PAGE entries from `items` (label, fn) with Previous/Next.
    local function _paged(items, page, reopen)
        local pages = math.max(1, math.ceil(#items / PAGE))
        page = math.max(1, math.min(page, pages))
        for i = (page - 1) * PAGE + 1, math.min(#items, page * PAGE) do
            addGMFunction(items[i].label, items[i].fn)
        end
        if page > 1 then addGMFunction("◀ Previous", function() reopen(page - 1) end) end
        if page < pages then addGMFunction("Next ▶", function() reopen(page + 1) end) end
    end

    showPortPicker = function(field, page)
        clearGMFunctions()
        local d = _draft()
        addGMFunction("← Back to the job", function() showNewDelivery() end)
        addGMFunction("Use map selection", function()
            local picked
            for _, obj in ipairs(getGMSelection() or {}) do
                for _, cs in ipairs(_ports()) do
                    if RT.find(cs) == obj then picked = cs end
                end
            end
            if not picked then
                addGMMessage("Select one port on the map first (not a Corsair or Hollow station).")
                return
            end
            d[field] = picked
            showNewDelivery()
        end)
        local items = {}
        for _, cs in ipairs(_ports()) do
            items[#items + 1] = {label = (d[field] == cs and "* " or "") .. cs, fn = function()
                d[field] = cs
                showNewDelivery()
            end}
        end
        _paged(items, page, function(p) showPortPicker(field, p) end)
    end

    showCargoPicker = function(page)
        clearGMFunctions()
        local d = _draft()
        addGMFunction("← Back to the job", function() showNewDelivery() end)
        addGMFunction((d.arch_i == 0 and "* " or "") .. "Random", function()
            d.arch_i = 0
            showNewDelivery()
        end)
        local items = {}
        for i, a in ipairs(_delivery().archetypes()) do
            local label = a.cargo .. (a.urgent and " (urgent)" or "") .. (a.fac and (" [" .. a.fac .. "]") or "")
            items[#items + 1] = {label = (d.arch_i == i and "* " or "") .. label, fn = function()
                d.arch_i = i
                d.urgent = a.urgent and true or false
                showNewDelivery()
            end}
        end
        _paged(items, page, showCargoPicker)
    end

    -- field = "secs" (time limit) or "pay". nil in the draft = follow the suggestion.
    showAdjust = function(field)
        clearGMFunctions()
        local d = _draft()
        local pay, secs = _suggested(d)
        local sug = (field == "secs") and secs or pay
        if not sug then addGMMessage("Pick both ports first."); return showNewDelivery() end
        local cur = d[field] or sug
        local steps, floor, show
        if field == "secs" then
            steps, floor, show = {{"−5 min", -300}, {"−1 min", -60}, {"+1 min", 60}, {"+5 min", 300}}, 60, _mins
        else
            steps, floor, show = {{"−100cr", -100}, {"−25cr", -25}, {"+25cr", 25}, {"+100cr", 100}}, 5,
                                 function(v) return v .. "cr" end
        end
        addGMFunction("← Done (" .. show(cur) .. ")", function() showNewDelivery() end)
        for _, s in ipairs(steps) do
            local delta = s[2]
            addGMFunction(s[1], function()
                d[field] = math.max(floor, cur + delta)
                showAdjust(field)
            end)
        end
        addGMFunction("Use suggested (" .. show(sug) .. ")", function()
            d[field] = nil
            showAdjust(field)
        end)
    end

    showPostedJobs = function()
        clearGMFunctions()
        addGMFunction("← Back to Jobs", function() showJobsMenu() end)
        local list = _gmJobs()
        if #list == 0 then addGMFunction("(none posted)", function() end) end
        for _, e in ipairs(list) do
            local m = e.record
            if m and JOBS.isTaken(m) then
                local who = RT.valid(m.ship) and m.ship:getCallSign() or "?"
                addGMFunction("Taken (" .. who .. "): " .. m.short, function() end)
            elseif m then
                addGMFunction("Withdraw: " .. m.short .. " @ " .. JOBS.shortName(m.origin), function()
                    JOBS.removeInjected(e.id)
                    showPostedJobs()
                end)
            end
        end
    end

    local _DISTANCE_MODES = {"short", "medium", "long"}
    local _DISTANCE_NAMES = {short = "Short", medium = "Medium", long = "Long"}

    showJobsMenu = function()
        clearGMFunctions()
        addGMFunction("← Back to Main", function()
            clearGMFunctions()
            addSessionGMFunctions()
        end)

        addGMFunction("New delivery...", function() showNewDelivery() end)
        addGMFunction("Posted GM jobs (" .. #_gmJobs() .. ")...", function() showPostedJobs() end)

        local cool_on = JOBS.config.work_cooldown_enabled
        addGMFunction("Work Cooldown: " .. (cool_on and "ON" or "OFF"), function()
            JOBS.config.work_cooldown_enabled = not JOBS.config.work_cooldown_enabled
            showJobsMenu()
        end)

        local cur_dist = JOBS.config.mission_distance_mode
        for _, mode in ipairs(_DISTANCE_MODES) do
            local cap_mode = mode
            addGMFunction((mode == cur_dist and "■ " or "□ ") .. "Dist: " .. _DISTANCE_NAMES[mode], function()
                JOBS.config.mission_distance_mode = cap_mode
                showJobsMenu()
            end)
        end

        -- Credits are per ship: one pair of buttons per ship (named when there are several).
        local ships = _liveShips()
        for _, p in ipairs(ships) do
            local who = (#ships > 1) and (p:getCallSign() .. " ") or ""
            addGMFunction(who .. "Credits +50", function()
                if RT.valid(p) then RT.addCredits(50, "GM reward", p) end
                showJobsMenu()
            end)
            addGMFunction(who .. "Credits -50", function()
                if RT.valid(p) then RT.addCredits(-50, "GM penalty", p) end
                showJobsMenu()
            end)
        end
    end
    addGMFunction("Jobs...", showJobsMenu)

    GMCONSOLE.addUpgradesButton()
end

-- The upgrade lines as the GM menu shows them (tests/core/upgrades.lua: every upgrade is listed).
GMCONSOLE.UPGRADE_GROUPS = {
    {label = "Hull",      ids = {"hull_plating", "hull_plating_2", "hull_plating_3", "heavy_frame"}},
    {label = "Shields",   ids = {"shield_mk2", "shield_mk3", "shield_mk4"}},
    {label = "Beams",     ids = {"forward_beams", "beam_coils", "beam_coils_2", "heavy_beams", "sniper_beam"}},
    {label = "Missiles",  ids = {"missile_racks", "missile_racks_2"}},
    {label = "Tubes",     ids = {"front_tube", "side_tubes", "heavy_bow"}},
    {label = "Impulse",   ids = {"engine_tune", "engine_tune_2"}},
    {label = "Accel",     ids = {"impulse_accel", "impulse_accel_2", "impulse_accel_3"}},
    {label = "Thrusters", ids = {"combat_thrusters"}},
    {label = "Turn",      ids = {"maneuver_thrusters", "maneuver_thrusters_2", "maneuver_thrusters_3"}},
    {label = "Reactor",   ids = {"reactor_overhaul", "coolant_pump", "coolant_pump_2"}},
    {label = "Repair",    ids = {"repair_crew", "repair_crew_2", "repair_crew_3"}},
    {label = "Sensors",   ids = {"sensor_suite", "sensor_suite_2", "sensor_suite_3", "resonance_coupler"}},
    {label = "Probes",    ids = {"fast_probes", "ludicrous_probes", "killdeer"}},
    {label = "Shuttle",   ids = {"shuttle_bay"}},
}

-- "Ship Upgrades...": pick a player ship, then grant or revoke its upgrades and see its status sheet.
-- `back` is what "← Back" does: by default the campaign's main GM screen (addSessionGMFunctions);
-- the Combat Arena passes its own.
-- Where a docked launch's model sits on its carrier (RT.SHUTTLE.PLACE: aft, out, up, size), nudged live for every
-- seated launch; the numbers are shown so they can be kept in core/shuttle.lua. Not saved.
local _PLACEMENT_NUDGES = {
    {"Aft +5", "aft", 5}, {"Aft -5", "aft", -5}, {"Out +5", "out", 5}, {"Out -5", "out", -5},
    {"Up +2", "up", 2}, {"Up -2", "up", -2}, {"Size +10%", "scale", 0.1}, {"Size -10%", "scale", -0.1},
}
function GMCONSOLE.showLaunchPlacement(p, back)
    clearGMFunctions()
    addGMFunction("← Back", back)
    addGMFunction("Show numbers", function() addGMMessage(RT.SHUTTLE.placementText()) end)
    for _, n in ipairs(_PLACEMENT_NUDGES) do
        local key, delta = n[2], n[3]
        addGMFunction(n[1], function()
            RT.SHUTTLE.nudge(key, delta)
            GMCONSOLE.showLaunchPlacement(p, back)
        end)
    end
end

function GMCONSOLE.addUpgradesButton(back)
    back = back or function() clearGMFunctions(); addSessionGMFunctions() end
    local _UPGRADE_GROUPS = GMCONSOLE.UPGRADE_GROUPS
    local showUpgradesMenu
    local showShipUpgradesMenu

    -- Upgrades are per ship: every function below works on `p`, the ship picked in the list.
    local function _upgradeLabel(group_label, idx, u, p)
        local locked = not RT.hasUpgrade(u.id, p) and not RT.upgradeOpen(u, p)
        local glyph
        if locked then
            glyph = "×"
        elseif u.crew then
            glyph = (RT.valid(p) and p:getRepairCrewCount() < 8) and "□" or "■"
        else
            glyph = RT.hasUpgrade(u.id, p) and "■" or "□"
        end
        return glyph .. " " .. (u.gm_label or (group_label .. " lvl " .. (idx + 1)))
    end

    -- A ship's status sheet (upgrades and what they give). Also the director console's ship panels,
    -- once a scenario has added this menu.
    function GMCONSOLE.shipText(p)
        if not RT.valid(p) then return "That ship is gone." end

        local total_invested = RT.upgradeSpend(p)

        local function uline(id)
            local u = RT.upgradeById(id)
            if not u then return end
            if RT.hasUpgrade(id, p) then
                return string.format("  ■ %s (%dcr)", u.name, u.cost)
            elseif RT.upgradeExcludedBy(u, p) then
                return string.format("  × %s (%dcr)  instead of: %s", u.name, u.cost, RT.upgradeExcludedBy(u, p).name)
            elseif not RT.upgradeNeedsMet(u, p) then
                return string.format("  × %s (%dcr)  needs: %s", u.name, u.cost, RT.upgradeNeedsText(u))
            else
                return string.format("  □ %s (%dcr)", u.name, u.cost)
            end
        end

        local L = {"=== SHIP STATUS: " .. p:getCallSign() .. " ===\n"}
        local function add(s) L[#L+1] = s end
        local function sec(s) add("\n" .. s) end

        add(string.format("Invested: %dcr  |  Job tier: %d\n", total_invested, (JOBS and JOBS.maxTier(p) or 0)))

        sec("HULL")
        add(uline("hull_plating")); add(uline("hull_plating_2")); add(uline("hull_plating_3"))
        add(string.format("  hp: %d / %d", math.floor(p:getHull()), math.floor(p:getHullMax())))

        sec("SHIELDS")
        add(uline("shield_mk2")); add(uline("shield_mk3")); add(uline("shield_mk4"))
        local sc = p:getShieldCount()
        if sc >= 2 then
            add(string.format("  front %d/%d  rear %d/%d",
                math.floor(p:getShieldLevel(0)), math.floor(p:getShieldMax(0)),
                math.floor(p:getShieldLevel(1)), math.floor(p:getShieldMax(1))))
        elseif sc == 1 then
            add(string.format("  shield %d/%d", math.floor(p:getShieldLevel(0)), math.floor(p:getShieldMax(0))))
        end

        sec("BEAMS")
        add(uline("forward_beams")); add(uline("beam_coils")); add(uline("beam_coils_2")); add(uline("heavy_beams")); add(uline("sniper_beam"))
        for i = 0, 7 do
            local range = p:getBeamWeaponRange(i)
            if range ~= nil and range > 0 then
                add(string.format("  [%d] dir %d°  arc %d°  rng %dm  %.1fs  %.0fdmg",
                    i, math.floor(p:getBeamWeaponDirection(i)), math.floor(p:getBeamWeaponArc(i)),
                    math.floor(range), p:getBeamWeaponCycleTime(i), p:getBeamWeaponDamage(i)))
            end
        end

        sec("WEAPONS")
        add(uline("missile_racks")); add(uline("missile_racks_2")); add(uline("front_tube")); add(uline("side_tubes"))
        add(uline("heavy_bow"))
        add(string.format("  tubes: %d  homing: %d/%d  HVLI: %d/%d",
            p:getWeaponTubeCount(),
            p:getWeaponStorage("Homing"), p:getWeaponStorageMax("Homing"),
            p:getWeaponStorage("HVLI"), p:getWeaponStorageMax("HVLI")))

        sec("IMPULSE")
        add(uline("engine_tune")); add(uline("engine_tune_2"))
        local fwd, rev = p:getImpulseMaxSpeed()
        add(string.format("  fwd %.0f / rev %.0f u/s", fwd, rev))
        add(uline("impulse_accel")); add(uline("impulse_accel_2")); add(uline("impulse_accel_3"))
        add(string.format("  acceleration: %.0f", p:getAcceleration()))

        sec("THRUSTERS")
        add(uline("combat_thrusters"))
        add("  combat maneuver: " .. (RT.hasUpgrade("combat_thrusters", p) and "enhanced" or "default"))
        add(uline("maneuver_thrusters")); add(uline("maneuver_thrusters_2")); add(uline("maneuver_thrusters_3"))
        add(string.format("  turn rate: %.0f°/s", p:getRotationMaxSpeed()))

        sec("REACTOR")
        add(uline("reactor_overhaul")); add(uline("coolant_pump")); add(uline("coolant_pump_2"))
        add(string.format("  energy: %.0f / %.0f  coolant: %.0f%%", p:getEnergy(), p:getMaxEnergy(), p:getMaxCoolant() * 10))

        sec("REPAIR DRONES")
        add(uline("repair_crew")); add(uline("repair_crew_2")); add(uline("repair_crew_3"))
        add(string.format("  drones: %d / 8 max", p:getRepairCrewCount()))

        sec("SENSORS")
        add(uline("sensor_suite")); add(uline("sensor_suite_2")); add(uline("sensor_suite_3"))
        add(uline("resonance_coupler"))
        add(string.format("  LR: %.0fu  SR: %.0fu",
            p:getLongRangeRadarRange() / 1000, p:getShortRangeRadarRange() / 1000))

        sec("PROBES")
        add(uline("fast_probes")); add(uline("ludicrous_probes"))
        local spd = RT.PROBE_SPEED_STOCK
        for _, id in ipairs({"ludicrous_probes", "fast_probes"}) do
            if RT.hasUpgrade(id, p) then spd = RT.upgradeById(id).probe_speed; break end
        end
        add(string.format("  speed: %d wu/s (%d U/min)", spd, spd * 60 / 1000))
        add(uline("killdeer"))
        for _, b in ipairs(RT.KILLDEER.active()) do
            if b.ship == p then add(string.format("  killdeer calling: %ds left", math.max(0, math.floor(b.ends - getScenarioTime())))) end
        end

        sec("FRAME AND LAUNCHES")
        add(uline("heavy_frame")); add(uline("shuttle_bay"))
        local launches = RT.SHUTTLE.launches(p)
        for _, launch in ipairs(launches) do
            add(string.format("  %s: %s, hull %.0f/%.0f, HVLI %d/%d", RT.SHUTTLE.nameOf(launch) or "?",
                RT.SHUTTLE.isAboard(launch) and "aboard" or "out", launch:getHull(), launch:getHullMax(),
                launch:getWeaponStorage("HVLI"), launch:getWeaponStorageMax("HVLI")))
            local hold = RT.SHUTTLE.holdOf(launch)
            if #hold > 0 then add("    in its hold: " .. table.concat(hold, ", ")) end
        end
        if #launches < RT.SHUTTLE.slots(p) then
            add(string.format("  %d of %d launches: a lost one is rebuilt next session", #launches, RT.SHUTTLE.slots(p)))
        end

        return table.concat(L, "\n")
    end
    local function showShipStatusPopup(p) addGMMessage(GMCONSOLE.shipText(p)) end

    showShipUpgradesMenu = function(p)
        clearGMFunctions()
        addGMFunction("← Ships", function() showUpgradesMenu() end)
        if not RT.valid(p) then return end
        addGMFunction("Ship Status", function() showShipStatusPopup(p) end)
        if RT.SHUTTLE.slots(p) > 0 then
            addGMFunction("Launch placement...", function() GMCONSOLE.showLaunchPlacement(p, function() showShipUpgradesMenu(p) end) end)
            -- A lost launch waits to be bought again; the GM can replace it free, or mark one lost (a loss the save
            -- never recorded, or a story reason): then the hangar yards offer a replacement.
            for slot = 1, RT.SHUTTLE.slots(p) do
                local name = RT.SHUTTLE.NAMES[slot] or "launch"
                if RT.SHUTTLE.isLost(p, slot) then
                    addGMFunction("Replace " .. name, function()
                        RT.SHUTTLE.replace(p, slot)
                        showShipUpgradesMenu(p)
                    end)
                else
                    addGMFunction(name .. " lost", function()
                        local ok, why = RT.SHUTTLE.markLost(p, slot)
                        addGMMessage(ok and string.format("The %s is marked lost. A hangar yard (Port Vesper, Hob's Landing, "
                            .. "Dustmote Salvage) will sell %s a replacement for %d cr, or use Replace %s here.",
                            name, p:getCallSign(), RT.SHUTTLE.REPLACE_COST, name)
                            or ("Not marked lost: " .. tostring(why) .. "."))
                        showShipUpgradesMenu(p)
                    end)
                end
            end
        end
        for _, group in ipairs(_UPGRADE_GROUPS) do
            for idx, uid in ipairs(group.ids) do
                local u = RT.upgradeById(uid)
                if u then
                    local cap_id   = uid
                    local cap_crew = u.crew
                    addGMFunction(_upgradeLabel(group.label, idx, u, p), function()
                        local prereq_ok = RT.upgradeOpen(u, p)
                        if cap_crew then
                            if prereq_ok and RT.valid(p) and p:getRepairCrewCount() < 8 then
                                if RT.hasUpgrade(cap_id, p) then
                                    RT.applyUpgrade(p, cap_id)   -- owned but crew died; restore
                                else
                                    RT.grantUpgrade(cap_id, "GM", p)
                                end
                            end
                        else
                            if RT.hasUpgrade(cap_id, p) then
                                RT.revokeUpgrade(cap_id, p)
                            elseif prereq_ok then
                                RT.grantUpgrade(cap_id, "GM", p)
                            end
                        end
                        showShipUpgradesMenu(p)
                    end)
                end
            end
        end
    end

    showUpgradesMenu = function()
        clearGMFunctions()
        addGMFunction("← Back", back)
        local count = 0
        RT.forEachPlayer(function(p)
            count = count + 1
            addGMFunction(p:getCallSign(), function() showShipUpgradesMenu(p) end)
        end)
        if count == 0 then
            addGMFunction("(no active ships)", function() end)
        end
    end
    addGMFunction("Ship Upgrades...", showUpgradesMenu)
end

-- ── For the director's browser console ────────────────────────────────────────
-- director.lua sends this with its state snapshot while the console is open (director/console.html:
-- "Game status" shows the panels full height). Read-only.

-- A ship's active jobs, one line each.
function GMCONSOLE.jobsText(p)
    if not RT.valid(p) then return "That ship is gone." end
    local L = {"JOBS: " .. p:getCallSign()}
    local list = JOBS.activeFor(p)
    if #list == 0 then L[#L + 1] = "  (none)" end
    for _, e in ipairs(list) do
        local m = e.mission or {}
        L[#L + 1] = string.format("  %s%s — %s, %dcr, phase %s", m.special and "[SPECIAL] " or "",
            tostring(m.short or "?"), tostring(m.type or "?"), m.reward or 0, tostring(e.phase or "?"))
    end
    local posted = GMCONSOLE.gmJobs()
    if #posted > 0 then
        L[#L + 1] = "\nGM JOBS POSTED (every ship):"
        for _, e in ipairs(posted) do
            local m = e.record
            if m then
                local taken = JOBS.isTaken(m) and RT.valid(m.ship) and (" — taken by " .. m.ship:getCallSign()) or ""
                L[#L + 1] = string.format("  %s @ %s%s", m.short, JOBS.shortName(m.origin), taken)
            end
        end
    end
    return table.concat(L, "\n")
end

-- {panels = {{group, title, text}, ...}}: the director console's read-only Game status tab. Each panel is
-- built in a pcall: one that fails shows its error, the rest still come.
function GMCONSOLE.consoleState()
    local panels = {}
    local function add(group, title, fn)
        local ok, text = pcall(fn)
        panels[#panels + 1] = {group = group, title = title,
                               text = ok and tostring(text or "") or ("(could not build: " .. tostring(text) .. ")")}
    end
    if RT.campaign then add("Campaign", "Campaign status", function() return GMCONSOLE.campaignText() end) end
    RT.forEachPlayer(function(p)
        local cs = p:getCallSign()
        add("Ships", cs .. ": jobs", function() return GMCONSOLE.jobsText(p) end)
        add("Ships", cs .. ": standing", function() return GMCONSOLE.repText(p) end)
        if GMCONSOLE.shipText then add("Ships", cs .. ": ship", function() return GMCONSOLE.shipText(p) end) end
    end)
    if MISSIONS and MISSIONS.ids then
        for _, id in ipairs(MISSIONS.ids()) do
            add("Story arcs", MISSIONS.nameOf(id), function()
                return MISSIONS.stateText(id) .. "\n\n" .. MISSIONS.criteriaText(id)
            end)
        end
    end
    if RUMORS and RUMORS.statusText then add("World", "Rumors", RUMORS.statusText) end
    if PIT and PIT.statusText then add("World", "The Pit", PIT.statusText) end
    if COMBAT and COMBAT.statusText then add("World", "Combat", COMBAT.statusText) end
    return {panels = panels}
end
