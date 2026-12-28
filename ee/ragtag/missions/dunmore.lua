-- ee/ragtag/missions/dunmore.lua
-- The Raider Captain: the last Shroud bounty (after The Claim Jumper). Cass Dunmore runs the Shroud Raiders from
-- the Gallows Bird; Petra Corran (The Lamplighter) named him, and last winter his raiders burned Saint Brennan's
-- relief convoy. The Mission posts the warrant. GM guide: docs/GM_DUNMORE_MISSION.md
--
-- Structure: init -> hook -> hunt -> deliver -> done ("justice" | "blackwater" | "lost")
--   hook     The Claim Jumper over and BOARD_JOBS more board jobs; seed rumors; docked at Saint Brennan's, Sister
--            Aud's [SPECIAL] warrant (two pages).
--   hunt     the Gallows Bird and its wing hold the heart of the Shroud (ambient Shroud patrols suspended meanwhile).
--            Found within FOUND_R or by a full scan: they attack. The Gallows Bird cannot be destroyed: at STRIKE_AT
--            of its hull Dunmore strikes his colours (it stops, its wing breaks off). Dock to take him.
--   deliver  Blackwater hails: hand him to the Corsairs instead (Shroud Raiders never answered to Blackwater).
--            Docked at Saint Brennan's: justice (PAY, Independent +REP). Docked with Blackwater's cutter, the Black
--            Tithe, waiting at CUTTER (any standing: "Corsair Friendly"): blackwater (PAY_BLACKWATER, Corsairs
--            +REP_CORSAIR, Independent REP_BLACKWATER).
--   lost     the Magpie lost with him aboard.

local M = {}
M.id             = "dunmore"
M.name           = "Raider Captain"   -- the GM's Missions list fits 18 characters with its mark
M.summary        = "Saint Brennan's Mission wants Cass Dunmore, captain of the Shroud Raiders, for burning its relief "
    .. "convoy. Beat his flagship and wing in the heart of the Shroud; then Blackwater offers more for him."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.BOARD_JOBS     = 2
M.HIDES          = {{72, -4}, {64, -12}, {70, -14}}   -- the heart of the Shroud (U)
M.FOUND_R        = 8 * U
M.HULL           = 450
M.SHIELDS        = 200
M.STRIKE_AT      = 0.35     -- the Gallows Bird's hull fraction at which Dunmore strikes his colours
M.WING           = {"Adder MK5", "Adder MK5", "MT52 Hornet"}
M.WING_CS        = {"Carrion", "Gibbet", "Tar Bucket"}
M.ZONE           = "the Shroud"   -- PROX zone suspended during the hunt
M.PAY            = 3000
M.REP            = 150
M.PAY_BLACKWATER = 3500
M.REP_CORSAIR    = 200
M.REP_BLACKWATER = -100
M.CUTTER         = {x = 72, y = 68}   -- Blackwater's cutter waits here, east of the Gauntlet's end (U)

local _BRENNAN = "Saint Brennan's Mission"
local _CUTTER_CS = "Black Tithe"
local _spawnCutter, _handover   -- (defined with the drops, below; the cutter's offer calls _handover)
local _FLAG_CS = "Gallows Bird"

function M.init_state()
    return {
        flag     = nil,   -- the Gallows Bird
        wing     = {},
        hide_x   = nil, hide_y = nil,
        found    = false,
        struck   = false,
        force_strike = false,
        cutter   = nil,   -- Blackwater's Black Tithe (with the offer)
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local _active, _st = ARC.accessors("dunmore")

local function _cr(n)
    local s = tostring(math.floor(n))
    while true do
        local r, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = r
        if k == 0 then break end
    end
    return s
end

local function _sector(x, y)
    local ok, s = pcall(getSectorName, x, y)
    return ok and s or "?"
end


local function _pickHide(st)
    if st.hide_x then return end
    local h = M.HIDES[math.random(#M.HIDES)]
    st.hide_x, st.hide_y = (h[1] + math.random() * 4 - 2) * U, (h[2] + math.random() * 4 - 2) * U
end

-- ── The Gallows Bird and its wing ───────────────────────────────────────────

local function _spawn(st)
    if RT.valid(st.flag) then return end
    _pickHide(st)
    local x, y = st.hide_x, st.hide_y
    local f = CpuShip():setTemplate("Phobos T3"):setFaction("Shroud Raiders")
    f:setCallSign(_FLAG_CS):setPosition(x, y)
    f:setHullMax(M.HULL):setHull(M.HULL)
    f:setShieldsMax(M.SHIELDS, M.SHIELDS):setShields(M.SHIELDS, M.SHIELDS)
    f:setWarpDrive(false):setJumpDrive(false)
    f:setCanBeDestroyed(false)   -- the warrant wants him alive
    f:setScanningParameters(1, 2)
    f:setDescriptions("A raider flagship.", "The Gallows Bird: Cass Dunmore's flagship, the Shroud Raiders' captain. "
        .. "Its hull is painted with the names of ships it has taken.")
    f:orderDefendLocation(x, y)
    f:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt)
        local cur = _st()
        if cur and cur.struck then setCommsMessage('"I\'ve struck. Come aboard and get it over with."')
        else setCommsMessage('"The Mission sent you? The Mission should have stayed out of the Shroud."') end
    end, '"Not now."'))
    ARC.register(f)
    st.flag = f
    st.wing = {}
    for i, tmpl in ipairs(M.WING) do
        local a = (i / #M.WING) * 2 * math.pi
        local w = CpuShip():setTemplate(tmpl):setFaction("Shroud Raiders")
        w:setCallSign(M.WING_CS[i] or ("Raider " .. i))
        w:setPosition(x + math.cos(a) * 1500, y + math.sin(a) * 1500)
        w:setWarpDrive(false):setJumpDrive(false)
        w:setScanningParameters(1, 1)
        w:setDescriptions("A raider gunship.", "One of the Gallows Bird's wing.")
        w:orderDefendTarget(f)
        ARC.register(w)
        RT.reportKills(w)
        st.wing[#st.wing + 1] = w
    end
end

local function _despawn(st)
    ARC.kill(st.flag); st.flag = nil
    ARC.kill(st.wing); st.wing = {}
    ARC.kill(st.cutter); st.cutter = nil
end

local function _found(st)
    if st.found then return end
    st.found = true
    RT.flag("dunmore_found", true)
    local p = ARC.player()
    if RT.valid(st.flag) then
        if p then RT.orderAttack(st.flag, p) end
        ARC.hail(st.flag, '"The Mission sent you? The Mission should have stayed out of the Shroud."', _FLAG_CS)
    end
    for _, w in ipairs(st.wing) do if RT.valid(w) and p then RT.orderAttack(w, p) end end
    ARC.log("[Raider Captain] The Gallows Bird and its wing are coming about. Dunmore wants a fight.", "#FF8040")
    RT.setObjective("Beat Gallows Bird", true, "dunmore")
end

local function _strike(st)
    local f = st.flag
    if st.struck or not RT.valid(f) then return end
    st.struck = true
    f:setFaction("Independent")
    f:setImpulseMaxSpeed(0, 0)
    f:orderIdle()
    pcall(function() f.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    for _, w in ipairs(st.wing) do
        if RT.valid(w) then
            local wx, wy = w:getPosition()
            w:orderFlyTowards(wx + 40 * U, wy + 40 * U)
        end
    end
    ARC.hail(f, '"Enough. Enough! I\'ve struck. Come aboard and get it over with."', _FLAG_CS)
    ARC.log("[Raider Captain] Dunmore has struck his colours. His wing is running. Dock with the Gallows Bird.", "#FFCC80")
    RT.setObjective("Dock: Gallows Bird", true, "dunmore")
end

local function _tickHunt(st)
    local p = ARC.player()
    local f = st.flag
    if not RT.valid(f) then return end
    if st.force_strike then st.force_strike = false; _found(st); _strike(st) end
    if not st.found and p then
        local ok, full = pcall(function() return f:isFullyScannedBy(p) end)
        if RT.dist(f, p) <= M.FOUND_R or (ok and full) then _found(st) end
    end
    if st.found and not st.struck and f:getHull() <= f:getHullMax() * M.STRIKE_AT then _strike(st) end
    if st.struck and p and p:isDocked(f) then
        RT.flag("dunmore_captured", true)
        ARC.log("[Raider Captain] Dunmore is in the brig.", "#80FF80")
        MISSIONS.phase("dunmore", "deliver")
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _SEEDS = {
    "The Shroud Raiders burned a Saint Brennan's relief convoy last winter. Medicine, blankets, two hundred meals a day. Nobody's forgotten.",
    "They say the Shroud Raiders' captain paints the name of every ship he takes on his hull. He's running out of hull.",
}
local _NOTICE_RUMOR = "Saint Brennan's Mission has issued a warrant. First time anyone can remember. It's for the Shroud Raiders' captain."

local function _seedRumors()
    RUMORS.removeCategory("DUNMORE_SEED")
    if RT.flag("dunmore_briefed") then return end
    for _, text in ipairs(_SEEDS) do
        RUMORS.add({text = text, priority = 2, faction = "Independent", category = "DUNMORE_SEED"})
    end
    RUMORS.add({text = _NOTICE_RUMOR, priority = 2, faction = "Independent", category = "DUNMORE_SEED",
        on_heard = function()
            if _active("hook") then RT.setObjective("Warrant at Brennan's", false, "dunmore") end
        end})
end

-- ── The warrant (Sister Aud, Saint Brennan's) ───────────────────────────────

local function _howWeKnow()
    local l = RT.flag("lamplighter_arc_done")
    if l == "bounty" then return "Petra Corran named him at her trial at Halcyon." end
    if l == "dead" then return "The Lamplight's beacon log had his orders in it." end
    if l == "released" then return "The haulers traced the ambush schedule you bought back to him." end
    return "Every crew that's come out of the Shroud alive knows his name."
end

local function _notice(st)
    _pickHide(st)
    setCommsMessage('Sister Aud is small and grey and very calm. The order has never issued a warrant before. It has one now.\n\n'
        .. 'WARRANT: CASS DUNMORE, captain of the Shroud Raiders. Last winter his raiders burned the Mission\'s relief convoy '
        .. 'in the Shroud: eleven dead, and the food for three settlements. ' .. _howWeKnow() .. ' '
        .. _cr(M.PAY) .. ' credits, from the order\'s own fund. Alive.')
    addCommsReply("Where is he?", function()
        setCommsMessage('"In the heart of the Shroud, near ' .. _sector(st.hide_x, st.hide_y) .. ', on his flagship, the Gallows '
            .. 'Bird, with three gunships around him. He will fight. He has never lost.\n\nWe will not ask you to kill him. '
            .. 'His ship is too stubborn to die anyway. Break it far enough and he will strike his colours: men like Dunmore '
            .. 'always choose to live. Then bring him here."')
        addCommsReply("We'll take it.", function()
            RT.flag("dunmore_briefed", true)
            MISSIONS.phase("dunmore", "hunt")
            setCommsMessage('"Go carefully. We would rather have you back than him."')
        end)
        addCommsReply("Not right now.", function() setCommsMessage('"The order is patient. It has had to be."') end)
    end)
end

-- ── Blackwater's offer, and the drops ───────────────────────────────────────

local _OFFER = '"This is Blackwater. We hear you have Cass Dunmore. The Shroud Raiders never answered to us, and they have '
    .. 'cost us more than they ever cost the Mission. Hand him to our cutter instead, the Black Tithe, waiting east of the '
    .. 'Gauntlet\'s end near ' .. _sector(M.CUTTER.x * U, M.CUTTER.y * U) .. '. Dock with it, and we will see to him: '
    .. _cr(M.PAY_BLACKWATER) .. ' credits, and Blackwater\'s friendship. The Sisters will forgive you. They forgive everyone."'

local function _offer(st)
    if RT.flag("dunmore_offered") then return end
    RT.flag("dunmore_offered", true)
    if not RT.voice.exists("dunmore_blackwater") then
        RT.voice.create("dunmore_blackwater", {name = "Blackwater", tree = {text = _OFFER,
            replies = {{label = "We'll think about it.", say = '"Blackwater keeps its word. Ask anyone who has crossed us."'}}}})
    end
    if not ARC.hail(RT.voice.get("dunmore_blackwater"), _OFFER, "Blackwater") then ARC.log("[Blackwater] " .. _OFFER, "#C0C0FF") end
    M._addOfferEntry()
    _spawnCutter(st)
end

local function _finish(outcome, fn)
    ARC.once("dunmore_rewarded", fn)
    RT.flag("dunmore_arc_done", outcome)
    MISSIONS.phase("dunmore", "done")
end

local function _brennanHook(src, tgt, info)
    if not ARC.docked(src, tgt) or MISSIONS.statusOf("dunmore") ~= "active" then return end
    local phase, st = MISSIONS.phaseOf("dunmore"), _st()
    if phase == "hook" and st then
        addCommsReply("[SPECIAL] Warrant: Cass Dunmore", function() _notice(st) end)
    elseif phase == "hunt" and st then
        addCommsReply("Ask Sister Aud about Dunmore", function()
            setCommsMessage('"The heart of the Shroud, near ' .. _sector(st.hide_x, st.hide_y) .. '. Break the Gallows Bird and '
                .. 'he will strike."')
        end)
    elseif phase == "deliver" then
        addCommsReply("Hand Dunmore to the Mission", function()
            ARC.confirm("The Mission takes Dunmore to answer for the eleven, and nobody else gets him.",
                "Yes, hand him over.", function()
                setCommsMessage('Sister Aud meets Dunmore at the airlock and looks at him for a long moment. Then she reads him the '
                    .. 'names of the eleven, one by one, and the order takes him below.\n\n"' .. _cr(M.PAY) .. ', from the fund. '
                    .. 'And our thanks, which are worth more than you might think."')
                _finish("justice", function()
                    RT.addCredits(M.PAY, "The Raider Captain: Cass Dunmore to Saint Brennan's")
                    RT.addReputation("Independent", M.REP, "The Raider Captain: Dunmore brought to justice")
                end)
            end)
        end)
    end
end

-- Blackwater's cutter, waiting for Dunmore (spawned with the offer): docked with it, it hails; hand him across (confirmed).
_spawnCutter = function(st)
    if RT.valid(st.cutter) then return end
    st.cutter = ARC.meetingShip({callsign = _CUTTER_CS, x = M.CUTTER.x * U, y = M.CUTTER.y * U, faction = "Corsair Friendly",
        desc = "A Corsair cutter out of Blackwater, holding station.",
        says = '"You have Dunmore? Dock, and hand him across. Blackwater pays on delivery."',
        offer = {label = "Hand Dunmore across",
                 docked_says = '"Docked. Send Dunmore across. Blackwater pays on delivery."',
                 what = "Dunmore goes to Blackwater, not to the Mission's justice. Saint Brennan's will hear where he went.",
                 yes = "Yes, hand him across.",
                 fn = function()
                     if _active("deliver") then _handover(st) end
                     setCommsMessage('"He\'s ours now."')
                 end}})
end

_handover = function(st)
    ARC.log("[Raider Captain] Four Corsairs take Dunmore across to the Black Tithe without a word. The transfer lands "
        .. "before the airlock closes: " .. _cr(M.PAY_BLACKWATER) .. " credits. Nobody says what happens to him next. "
        .. "Saint Brennan's will hear where he went.", "#FFAA40")
    _finish("blackwater", function()
        RT.addCredits(M.PAY_BLACKWATER, "The Raider Captain: Cass Dunmore to Blackwater")
        RT.addReputation("Corsairs", M.REP_CORSAIR, "The Raider Captain: Dunmore to Blackwater")
        RT.addReputation("Independent", M.REP_BLACKWATER, "The Raider Captain: Dunmore not brought to the Mission")
    end)
end

RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _active("deliver") then return end
    RT.flag("dunmore_arc_done", "lost")
    MISSIONS.phase("dunmore", "done")
end)

-- ── Science database ────────────────────────────────────────────────────────

local function _addNoticeEntry()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("dunmore_notice") then return end
    local st = _st() or {}
    SCIDB.addEntryOnce("dunmore_notice", "briefings", "Warrant: Cass Dunmore", table.concat({
        "WARRANT: CASS DUNMORE",
        "Captain of the Shroud Raiders. His raiders burned Saint Brennan's relief convoy last winter: eleven dead. Posted by the Mission: " .. _cr(M.PAY) .. " cr. Alive.",
        "",
        "WHERE",
        "The heart of the Shroud" .. (st.hide_x and (", near " .. _sector(st.hide_x, st.hide_y)) or "") .. ", aboard the Gallows Bird with three gunships.",
        "",
        "THE GALLOWS BIRD",
        "A raider flagship, tougher than its hull suggests: it cannot be destroyed. Break it to about a third of its hull and Dunmore strikes his colours; his wing runs. Dock to take him.",
    }, "\n"), {["Wanted"] = "Alive", ["Reward"] = _cr(M.PAY) .. " cr", ["Last seen"] = "The Shroud's heart"})
end

function M._addOfferEntry()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("dunmore_offer") then return end
    SCIDB.addEntryOnce("dunmore_offer", "briefings", "Blackwater's offer", table.concat({
        "THE OFFER",
        "Blackwater wants Dunmore: the Shroud Raiders never answered to the Corsairs and have cost them dearly. Hand him to its cutter, the Black Tithe, waiting east of the Gauntlet's end near " .. _sector(M.CUTTER.x * U, M.CUTTER.y * U) .. ": dock with it. " .. _cr(M.PAY_BLACKWATER) .. " cr and Blackwater's friendship. Saint Brennan's will hear of it.",
        "",
        "OR",
        "Bring him to Saint Brennan's Mission, as the warrant says: " .. _cr(M.PAY) .. " cr, and the Independents' thanks.",
    }, "\n"), {["Offer"] = _cr(M.PAY_BLACKWATER) .. " cr", ["Drop"] = "The Black Tithe"})
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    _despawn(st)
    PROX.resumeZone(M.ZONE)
    if RT.voice.exists("dunmore_blackwater") then RT.voice.destroy("dunmore_blackwater") end
    RUMORS.removeCategory("DUNMORE_SEED")
    RT.clearObjective("dunmore")
end

function M.resolve(st)
    PROX.resumeZone(M.ZONE)
    RUMORS.removeCategory("DUNMORE_SEED")
    RT.clearObjective("dunmore")
    if RT.voice.exists("dunmore_blackwater") then RT.voice.destroy("dunmore_blackwater") end
    RT.after(60, function()
        local cur = _st()
        if cur then _despawn(cur) end
    end, "dunmore_cleanup")
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("dunmore_cleanup")
    RT.cancelTimer("dunmore_offer")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_BRENNAN, _brennanHook)
        ARC.route("dunmore", {
            {"dunmore_arc_done", "done"},
            {"dunmore_captured", "deliver"},
            {"dunmore_briefed", "hunt"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _seedRumors() end,
    exit = function(st) RUMORS.removeCategory("DUNMORE_SEED") end,
}

M.phases.hunt = {
    enter = function(st)
        PROX.suspendZone(M.ZONE)   -- the fight is the Gallows Bird's, not the ambient raiders'
        _spawn(st)
        _addNoticeEntry()
        RT.setObjective("Find Gallows Bird", true, "dunmore")
    end,
    update = function(st) _tickHunt(st) end,
    exit = function(st) PROX.resumeZone(M.ZONE) end,
}

M.phases.deliver = {
    enter = function(st)
        RT.setObjective("Deliver Dunmore", true, "dunmore")
        if RT.flag("dunmore_offered") then _spawnCutter(st) end   -- (a new session: the cutter is still waiting)
        RT.after(5, function() if _active("deliver") then _offer(_st()) end end, "dunmore_offer")
    end,
    update = function(st)
        local p = ARC.player()
        if p and RT.valid(st.cutter) then ARC.hailOnDock(st, "cutter_hailed", st.cutter) end   -- (handing him over: its comms)
        for i, w in ipairs(st.wing or {}) do
            if RT.valid(w) and (not p or RT.dist(w, p) > 20 * U) then ARC.kill(w); st.wing[i] = nil end
        end
        if RT.valid(st.flag) and (not p or RT.dist(st.flag, p) > 10 * U) then ARC.kill(st.flag); st.flag = nil end
    end,
    exit = function(st) RT.cancelTimer("dunmore_offer") end,
}

-- ── Trigger: The Claim Jumper over, then a couple of board jobs ─────────────

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

local function _available()
    local ok = RT.flag("claimjumper_arc_done") ~= nil
    if not RT.campaign then return ok end
    local base = RT.flag("dunmore_jobs_base")
    if ok and base == nil then
        RT.flag("dunmore_jobs_base", _jobsDone())
    elseif not ok and base ~= nil then
        RT.clearFlag("dunmore_jobs_base")
    end
    return ok
end

M.triggers = {
    not_flagged    = {"dunmore_arc_done"},
    requires       = _available,
    requires_label = "The Claim Jumper over (any outcome)",
    custom = function()
        if not _available() then return false end
        return _jobsDone() - (RT.flag("dunmore_jobs_base") or _jobsDone()) >= M.BOARD_JOBS
    end,
    custom_label = function()
        local base = RT.flag("dunmore_jobs_base")
        local n = base ~= nil and math.max(0, _jobsDone() - base) or 0
        return M.BOARD_JOBS .. " board jobs done by the primary ship since then  (now: "
            .. (n >= M.BOARD_JOBS and (M.BOARD_JOBS .. "+") or tostring(n)) .. ")"
    end,
}

M.phase_order = {"init", "hook", "hunt", "deliver"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"dunmore_"}

M.flags = {
    dunmore_jobs_base = "board jobs the primary ship had done when The Claim Jumper was over (the hook waits for M.BOARD_JOBS more)",
    dunmore_briefed   = "took Sister Aud's warrant (the notice Science DB entry)",
    dunmore_found     = "found the Gallows Bird",
    dunmore_captured  = "Dunmore in the brig",
    dunmore_offered   = "Blackwater made its offer (the offer Science DB entry)",
    dunmore_rewarded  = "paid (once)",
    dunmore_arc_done  = 'outcome: "justice" (to Saint Brennan\'s) | "blackwater" (to the Corsairs) | "lost" (the Magpie lost with him aboard)',
}
M.reads = {"claimjumper_arc_done", "lamplighter_arc_done", "bounty_arc_done"}
M.keep_flags = {"dunmore_jobs_base"}

-- The GM's state line inside a phase (the engine adds "Complete (...)" and the phase name: MISSIONS.stateLabel).
M.gm_detail = function(st, ph)
    if ph == "hunt" then
        local hull = RT.valid(st.flag) and string.format(" %d%%", math.floor(st.flag:getHull() / st.flag:getHullMax() * 100)) or ""
        return (st.struck and "Struck" or (st.found and "Fighting" or "Waiting")) .. hull
            .. string.format(", wing %d", #ARC.alive(st.wing or {}))
    end
end

M.gm_reset = function(st, target)
    RT.cancelTimer("dunmore_cleanup")
    RT.cancelTimer("dunmore_offer")
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("dunmore", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("dunmore_briefed", true) end,
    hunt = function(st)
        RT.flag("dunmore_found", true)
        RT.flag("dunmore_captured", true)
    end,
}

local _jump = ARC.jumper("dunmore")

M.gm_states = {
    {key = "hook",    label = "→ Hook",    fn = _jump("hook")},
    {key = "hunt",    label = "→ Hunt",    fn = _jump("hunt")},
    {key = "deliver", label = "→ Deliver", fn = _jump("deliver")},
    {key = "done_justice",    label = "→ Done: Justice",    fn = _jump("done", function() RT.flag("dunmore_arc_done", "justice") end)},
    {key = "done_blackwater", label = "→ Done: Blackwater", fn = _jump("done", function() RT.flag("dunmore_arc_done", "blackwater") end)},
    {key = "done_lost",       label = "→ Done: Lost",       fn = _jump("done", function() RT.flag("dunmore_arc_done", "lost") end)},
}

M.gm_actions = {
    ARC.travel("Brennan's", {"hook", "deliver"}, _BRENNAN),
    ARC.travel("Gallows", {"hunt"}, function(st) return st.flag end),
    ARC.travel("Black Tithe", {"deliver"}, function(st) return st.cutter or {x = M.CUTTER.x * U, y = M.CUTTER.y * U} end),
    {label = "Satisfy done jobs", phases = {"inactive"}, fn = function(st)
        if not _available() then addGMMessage("The Raider Captain waits for The Claim Jumper to be over: the job count starts then."); return end
        RT.flag("dunmore_jobs_base", _jobsDone() - M.BOARD_JOBS)
    end},
    {label = "Strike his colours", phases = {"hunt"}, fn = function(st) st.force_strike = true end},
    {label = "Kill the wing", phases = {"hunt", "deliver"}, fn = function(st) ARC.kill(st.wing); st.wing = {} end},
}

if SCIDB and SCIDB.rule then
    SCIDB.rule("dunmore_notice", {want = function() return RT.flag("dunmore_briefed") end, add = function() _addNoticeEntry() end})
    SCIDB.rule("dunmore_offer", {want = function() return RT.flag("dunmore_offered") end, add = function() M._addOfferEntry() end})
end

if ACH and ACH.define then
    ACH.define{id = "the_eleven", name = "The Eleven", category = "story", hidden = true,
        desc = "Bring Cass Dunmore to Saint Brennan's Mission to answer for the relief convoy.",
        check = function(s) return RT.flag("dunmore_arc_done") == "justice" end}
    ACH.define{id = "shroud_bounty_hunter", name = "The Shroud's Bounty Hunter", category = "story", hidden = true,
        desc = "Close all four Shroud bounties.",
        check = function(s)
            return RT.flag("bounty_arc_done") and RT.flag("lamplighter_arc_done") and RT.flag("claimjumper_arc_done")
                and RT.flag("dunmore_arc_done") and true or false
        end}
end

M.news = {
    {id = "aftermath_dunmore_justice",
     when = function() return RT.flag("dunmore_arc_done") == "justice" end,
     text = "Cass Dunmore is in the Mission's cells, and the Sisters read him the eleven names every morning. The Shroud Raiders haven't picked a new captain yet."},
    {id = "aftermath_dunmore_blackwater",
     when = function() return RT.flag("dunmore_arc_done") == "blackwater" end,
     text = "Blackwater says the Shroud Raiders answer to it now. Nobody has seen Cass Dunmore since he went through Blackwater's airlock."},
}

MISSIONS.register(M)
