-- ee/ragtag/missions/claimjumper.lua
-- The Claim Jumper: the third Shroud bounty (after The Lamplighter). Juno Marsh killed a mining crew on a rich claim
-- and took their ore hauler, the Honest Day. Breaker's Claim wants her, and the hauler back intact: the dead crew's
-- families get the ore. GM guide: docs/GM_CLAIMJUMPER_MISSION.md
--
-- Never at the same time as The Holdout (holdout.lua), the other Breaker's Claim mission: neither starts while the
-- other is active (hook included). The gate below, and The Holdout's own.
--
-- Structure: init -> hook -> hunt -> tow -> done ("delivered" | "sold" | "lost")
--   hook     The Lamplighter over, BOARD_JOBS more board jobs, The Holdout not running; seed rumors; docked at
--            Breaker's Claim, Foreman Calloway's [SPECIAL] notice (two pages).
--   hunt     the Honest Day runs dark in the lone rocks east of the Gauntlet (shields off, a faint radar signature),
--            inside a ring of MINES mines with a gap. Found within FOUND_R or by a full scan; disabled like the Bounty's
--            ship (impulse and rear shield down together); it cannot be destroyed. Dock to take Marsh.
--   tow      Marsh in the brig; the hauler on the tow beam (TOW). The first time the line goes on her two partners
--            come for the ore (TOW.intercept). Marsh's offer: cut the hauler loose and hand her to Blackwater's
--            cutter, the Black Ferry, waiting at CUTTER (any standing: it is "Corsair Friendly").
--            The hauler within DELIVER_R of Breaker's Claim: delivered (PAY, Independent +REP). Docked with the
--            Black Ferry: sold (PAY_SOLD, Corsairs +REP_CORSAIR, Independent REP_SOLD).
--   lost     the Magpie lost with her aboard.
-- The last bounty, The Raider Captain (dunmore.lua), waits for this one to be over.

local M = {}
M.id             = "claimjumper"
M.name           = "The Claim Jumper"
M.summary        = "Breaker's Claim wants Juno Marsh, who murdered a mining crew and took their ore hauler: her alive, "
    .. "and the hauler towed home intact. She hides it dark among mined rocks."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.BOARD_JOBS   = 2
M.HIDES        = {{131, 74}, {128, 82}, {124, 72}}   -- in the lone rocks east of the Gauntlet (U); 10U+ off the
                                                     -- Twelve Fragments' rock_east spot
M.FOUND_R      = 4 * U
M.MINE_R       = 3 * U    -- the ring of mines round the hauler
M.MINES        = 12       -- places on the ring; two in a row are left out (the way in)
M.HULL         = 300
M.HACKED_AT    = 0.90
M.HEALTH_AT    = 0.10
M.DELIVER_R    = 5 * U
M.RAIDERS      = 2
M.PAY          = 2500
M.REP          = 100
M.PAY_SOLD     = 1800
M.REP_CORSAIR  = 100
M.REP_SOLD     = -150
M.CUTTER       = {x = 72, y = 68}   -- Blackwater's cutter waits here, east of the Gauntlet's end (U)

local _BREAKERS = "Breaker's Claim"
local _CUTTER_CS = "Black Ferry"
local _HAULER_CS = "Honest Day"

function M.init_state()
    return {
        hauler   = nil,
        mines    = {},
        hide_x   = nil, hide_y = nil,
        found    = false,
        disabled = false,
        force_disable = false,
        towing   = false,
        raided   = false,
        raiders  = nil,
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local _active, _st = ARC.accessors("claimjumper")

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

local function _down(ship, sys) return ARC.systemDown(ship, sys, M.HACKED_AT, M.HEALTH_AT) end

local function _pickHide(st)
    if st.hide_x then return end
    local h = M.HIDES[math.random(#M.HIDES)]
    st.hide_x, st.hide_y = h[1] * U, h[2] * U
end

-- ── The Honest Day and its mines ────────────────────────────────────────────

local function _spawn(st)
    if RT.valid(st.hauler) then return end
    _pickHide(st)
    local x, y = st.hide_x, st.hide_y
    local h = CpuShip():setTemplate("Equipment Freighter 3"):setFaction("Fugitive")
    h:setCallSign(_HAULER_CS):setPosition(x, y)
    h:setHullMax(M.HULL):setHull(M.HULL)
    h:setShieldsMax(60, 60):setShields(0, 0)     -- running dark: shields down
    h:setWarpDrive(false):setJumpDrive(false)
    h:setImpulseMaxSpeed(0, 0)                   -- sitting still among the rocks
    h:setCanBeDestroyed(false)                   -- Breaker's wants it back
    h:setRadarSignatureInfo(0.05, 0.05, 0.05)
    h:setScanningParameters(2, 2)
    h:setDescriptionForScanState("notscanned", "Faint contact. Rock, or something cold.")
    h:setDescriptionForScanState("simplescan", "An ore hauler running dark: reactor at idle, shields down.")
    h:setDescriptionForScanState("fullscan", "The Honest Day, an ore hauler registered to a Breaker's Claim crew. Its "
        .. "holds are full of ore. One life sign aboard.")
    h:orderIdle()
    h:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt)
        local cur = _st()
        if cur and cur.disabled then setCommsMessage('"All right. You win. Come and get me."')
        else setCommsMessage('"This claim\'s taken. Turn around before you find a mine the hard way."') end
    end, "Static."))
    ARC.register(h)
    st.hauler = h
    -- The mines: a ring, with two places in a row left out.
    st.mines = {}
    local gap = math.random(M.MINES)
    for i = 1, M.MINES do
        if i ~= gap and i ~= (gap % M.MINES) + 1 then
            local a = (i / M.MINES) * 2 * math.pi
            st.mines[#st.mines + 1] = Mine():setPosition(x + math.cos(a) * M.MINE_R, y + math.sin(a) * M.MINE_R)
        end
    end
end

local function _despawn(st)
    if st.hauler then TOW.withdraw(st.hauler) end
    ARC.kill(st.hauler); st.hauler = nil
    ARC.kill(st.mines); st.mines = {}
    ARC.kill(st.cutter); st.cutter = nil
    TOW.removeRaiders(st.raiders); st.raiders = nil
end

local function _found(st)
    if st.found then return end
    st.found = true
    RT.flag("claimjumper_found", true)
    local h = st.hauler
    if RT.valid(h) then
        h:setShields(60, 60)
        h:setScanned(true)
        ARC.hail(h, '"This claim\'s taken. Turn around before you find a mine the hard way."', _HAULER_CS)
    end
    ARC.log("[Claim Jumper] That's the Honest Day, and its shields just came up. Mind the mines.", "#FFAA40")
    RT.setObjective("Disable Honest Day", true, "claimjumper")
end

local function _disable(st)
    local h = st.hauler
    if st.disabled or not RT.valid(h) then return end
    st.disabled = true
    h:setFaction("Independent")
    pcall(function() h.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    RT.setObjective("Dock with Honest Day", true, "claimjumper")
    ARC.log("[Claim Jumper] The Honest Day is dead in space. Dock with it to take Marsh.", "#FFCC80")
    ARC.hail(h, '"All right. You win. Come and get me."', _HAULER_CS)
end

local function _tickHunt(st)
    local p = ARC.player()
    local h = st.hauler
    if not RT.valid(h) then return end
    if st.force_disable then st.force_disable = false; _found(st); _disable(st) end
    if not st.found then h:setShields(0, 0) end   -- running dark until found (they would recharge on their own)
    if not st.found and p then
        local ok, full = pcall(function() return h:isFullyScannedBy(p) end)
        if RT.dist(h, p) <= M.FOUND_R or (ok and full) then _found(st) end
    end
    if st.found and not st.disabled and _down(h, "impulse") and _down(h, "rearshield") then _disable(st) end
    if st.disabled and p and p:isDocked(h) then
        RT.flag("claimjumper_captured", true)
        ARC.log("[Claim Jumper] Marsh is in the brig. Now the Honest Day: Engineering can put the tow beam on it.", "#80FF80")
        MISSIONS.phase("claimjumper", "tow")
    end
end

-- ── The tow ─────────────────────────────────────────────────────────────────

local function _offerTow(st)
    if not RT.valid(st.hauler) then return end
    TOW.offer(st.hauler, {ship = ARC.player(), name = "The Honest Day",
        on_attach = function(ship, obj)
            local s = _st()
            if s then s.towing = true end
            if _active("tow") then RT.setObjective("Tow it to Breaker's", true, "claimjumper") end
            if s and _active("tow") and not s.raided then
                s.raided = true
                s.raiders = TOW.intercept(ship, obj, M.RAIDERS, {hail =
                    '"That\'s Juno\'s hauler, and Juno\'s ore, and half of it\'s ours. Cut it loose. We\'ll take it from '
                    .. 'here, and you can keep Juno."'})
            end
        end,
        on_release = function(ship, obj, why)
            local s = _st()
            if s then s.towing = false end
            if _active("tow") and (why == "cast off" or why == "snapped") then
                RT.setObjective("Pick up Honest Day", true, "claimjumper")
            end
        end})
end

function M.towPressed() local p = ARC.player(); if p then TOW.press(p) end end

local function _finish(outcome, _, fn)
    ARC.once("claimjumper_rewarded", fn)
    RT.flag("claimjumper_arc_done", outcome)
    MISSIONS.phase("claimjumper", "done")
end

local _sold, _spawnCutter   -- (defined with Marsh's offer, below)

local function _tickTow(st)
    local p = ARC.player()
    if p and RT.valid(st.cutter) then ARC.hailOnDock(st, "cutter_hailed", st.cutter) end   -- (handing her over: its comms)
    if not RT.valid(st.hauler) then return end
    local b = RT.find(_BREAKERS)
    if RT.valid(b) and RT.dist(b, st.hauler) <= M.DELIVER_R then
        TOW.withdraw(st.hauler)
        TOW.breakOff(st.raiders)
        st.towing = false
        local msg = '"That\'s the Honest Day. That\'s really her." Calloway is quiet a moment. "The families get the ore. '
            .. 'Marsh gets a trial. You get ' .. _cr(M.PAY) .. '. Thank you."'
        if not ARC.hail(b, msg, "Foreman Calloway") then ARC.log("[Breaker's Claim] " .. msg, "#C0C0FF") end
        _finish("delivered", "", function()
            RT.addCredits(M.PAY, "The Claim Jumper: the Honest Day and Juno Marsh to Breaker's Claim")
            RT.addReputation("Independent", M.REP, "The Claim Jumper: the Honest Day home")
        end)
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _SEEDS = {
    "A crew on a rich seam out past Breaker's Claim went quiet a month back. Their hauler went quiet too, and then it went missing.",
    "Somebody's selling Breaker's-grade ore cheap at Blackwater. Breaker's Claim would like to know who.",
}
local _NOTICE_RUMOR = "Breaker's Claim has a bounty up. Claim jumper. They want the hauler back too, and they mean it."

local function _seedRumors()
    RUMORS.removeCategory("CLAIMJUMPER_SEED")
    if RT.flag("claimjumper_briefed") then return end
    for _, text in ipairs(_SEEDS) do
        RUMORS.add({text = text, priority = 2, faction = "Independent", category = "CLAIMJUMPER_SEED"})
    end
    RUMORS.add({text = _NOTICE_RUMOR, priority = 2, faction = "Independent", category = "CLAIMJUMPER_SEED",
        on_heard = function()
            if _active("hook") then RT.setObjective("Bounty at Breaker's", false, "claimjumper") end
        end})
end

-- ── The notice (Foreman Calloway, Breaker's Claim) ──────────────────────────

local function _notice(st)
    _pickHide(st)
    setCommsMessage('Foreman Ines Calloway keeps the notice in her pocket, not on the wall.\n\nBOUNTY: JUNO MARSH. Claim '
        .. 'jumper. Killed the four-person crew of the Honest Day on their own seam and took the hauler, ore and all. '
        .. _cr(M.PAY) .. ' credits: Marsh alive, and the Honest Day home intact.')
    addCommsReply("Where's the hauler?", function()
        setCommsMessage('"She\'s hiding it dark in the rocks out east of the Gauntlet, near ' .. _sector(st.hide_x, st.hide_y)
            .. ': reactor at idle, shields down, cold as the rocks. You\'ll need your Science officer and probes to find '
            .. 'her. And she\'ll have mined the way in; she always did, on the claims she jumped. Look for the gap.\n\n'
            .. 'Stop the hauler the usual way, engines and rear shield, then dock and take her. Then tow it home on your '
            .. 'beam. The ore is all those families have left."')
        addCommsReply("We'll take it.", function()
            RT.flag("claimjumper_briefed", true)
            MISSIONS.phase("claimjumper", "hunt")
            setCommsMessage('"Bring her home. Both of them."')
        end)
        addCommsReply("Not right now.", function() setCommsMessage('"The ore will keep. The families might not."') end)
    end)
end

-- ── Marsh's offer, and Blackwater ───────────────────────────────────────────

local _OFFER = '"Juno Marsh. You\'ve got me. Here\'s the thing: that ore\'s worth more at Blackwater than Breaker\'s will '
    .. 'ever pay you. Cut the hauler loose, let my partners have it, and hand me to Blackwater\'s cutter, the Black Ferry: '
    .. 'it\'s waiting east of the Gauntlet\'s end, near ' .. _sector(M.CUTTER.x * U, M.CUTTER.y * U) .. '. Dock with it. The '
    .. 'buyer pays you my share: ' .. _cr(M.PAY_SOLD) .. ', and the Corsairs remember a friend."'

local function _offer(st)
    if RT.flag("claimjumper_offered") then return end
    RT.flag("claimjumper_offered", true)
    if not RT.voice.exists("claimjumper_marsh") then
        RT.voice.create("claimjumper_marsh", {name = "Juno Marsh", tree = {text = _OFFER,
            replies = {{label = "We'll think about it.", say = '"Blackwater. They don\'t ask where ore comes from."'}}}})
    end
    if not ARC.hail(RT.voice.get("claimjumper_marsh"), _OFFER, "Juno Marsh") then ARC.log("[Juno Marsh] " .. _OFFER, "#C0C0FF") end
    M._addMarshEntry()
    _spawnCutter(st)
end

local function _breakersHook(src, tgt, info)
    if not ARC.docked(src, tgt) or MISSIONS.statusOf("claimjumper") ~= "active" then return end
    local phase, st = MISSIONS.phaseOf("claimjumper"), _st()
    if phase == "hook" and st then
        addCommsReply("[SPECIAL] Bounty: Juno Marsh", function() _notice(st) end)
    elseif phase == "hunt" and st then
        addCommsReply("Ask about the Honest Day", function()
            setCommsMessage('"East of the Gauntlet, near ' .. _sector(st.hide_x, st.hide_y) .. '. Dark, mined. Look for the gap."')
        end)
    elseif phase == "tow" then
        addCommsReply("Ask about the hauler", function()
            setCommsMessage('"Tow it within ' .. math.floor(M.DELIVER_R / U) .. 'U of the camp and our tugs take it in. '
                .. 'Marsh stays aboard until it\'s here."')
        end)
    end
end

-- Blackwater's cutter, waiting for Marsh (spawned with her offer). Docked with it, it hails: hand her across (confirmed).
_spawnCutter = function(st)
    if RT.valid(st.cutter) then return end
    st.cutter = ARC.meetingShip({callsign = _CUTTER_CS, x = M.CUTTER.x * U, y = M.CUTTER.y * U, faction = "Corsair Friendly",
        desc = "A Corsair cutter out of Blackwater, holding station.",
        says = '"Got Juno? Dock, and hand her across. Leave the hauler: her partners know where it is."',
        offer = {label = "Hand Marsh across",
                 docked_says = '"Docked. Send Juno across and leave the hauler: her partners know where it is."',
                 what = "Marsh goes to Blackwater, the Honest Day to her partners. Breaker's Claim and the dead crew's "
                     .. "families get nothing, and Breaker's will hear where she went.",
                 yes = "Yes, hand her across.",
                 fn = function()
                     if _active("tow") then _sold(st) end
                     setCommsMessage('"Pleasure doing business."')
                 end}})
end

_sold = function(st)
    if st.hauler then TOW.withdraw(st.hauler); st.towing = false end
    ARC.log("[Claim Jumper] Marsh walks across to the Black Ferry like an old friend. The transfer lands before the "
        .. "airlock closes: " .. _cr(M.PAY_SOLD) .. " credits. Somewhere out east, her partners are already hooking up "
        .. "the Honest Day. Breaker's Claim will hear where she went.", "#FFAA40")
    _finish("sold", "", function()
        RT.addCredits(M.PAY_SOLD, "The Claim Jumper: Juno Marsh handed to Blackwater")
        RT.addReputation("Corsairs", M.REP_CORSAIR, "The Claim Jumper: Marsh's ore to Blackwater")
        RT.addReputation("Independent", M.REP_SOLD, "The Claim Jumper: the Honest Day lost to Marsh's partners")
    end)
end

RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _active("tow") then return end
    RT.flag("claimjumper_arc_done", "lost")
    MISSIONS.phase("claimjumper", "done")
end)

-- ── Science database ────────────────────────────────────────────────────────

local function _addNoticeEntry()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("claimjumper_notice") then return end
    local st = _st() or {}
    SCIDB.addEntryOnce("claimjumper_notice", "briefings", "Bounty: Juno Marsh", table.concat({
        "BOUNTY: JUNO MARSH",
        "Claim jumper. Killed the crew of the ore hauler Honest Day and took it. Posted at Breaker's Claim: " .. _cr(M.PAY) .. " cr for Marsh alive and the hauler home intact.",
        "",
        "WHERE",
        "Hiding dark in the rocks east of the Gauntlet" .. (st.hide_x and (", near " .. _sector(st.hide_x, st.hide_y)) or "") .. ": reactor idle, shields down, a faint signature. Probes and Science. The approach is mined: a ring of mines with a gap in it.",
        "",
        "THE HONEST DAY",
        "Cannot be destroyed. Take its impulse engines and rear shield down together, dock to take Marsh, then tow it within " .. math.floor(M.DELIVER_R / U) .. "U of Breaker's Claim on the tow beam (" .. TOW.LIMIT_TEXT .. ").",
    }, "\n"), {["Wanted"] = "Alive, and the hauler", ["Reward"] = _cr(M.PAY) .. " cr", ["Last seen"] = "East of the Gauntlet"})
end

function M._addMarshEntry()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("claimjumper_marsh") then return end
    SCIDB.addEntryOnce("claimjumper_marsh", "briefings", "Juno Marsh's offer", table.concat({
        "THE OFFER",
        "Cut the Honest Day loose for her partners and hand Marsh to Blackwater's cutter, the Black Ferry, waiting east of the Gauntlet's end near " .. _sector(M.CUTTER.x * U, M.CUTTER.y * U) .. ": dock with it. The ore buyer pays " .. _cr(M.PAY_SOLD) .. " cr, and the Corsairs remember it. Breaker's Claim and the dead crew's families get nothing.",
        "",
        "OR",
        "Tow the hauler to Breaker's Claim with Marsh in the brig: " .. _cr(M.PAY) .. " cr.",
    }, "\n"), {["Offer"] = _cr(M.PAY_SOLD) .. " cr", ["Drop"] = "The Black Ferry"})
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    _despawn(st)
    st.towing = false
    if RT.voice.exists("claimjumper_marsh") then RT.voice.destroy("claimjumper_marsh") end
    RUMORS.removeCategory("CLAIMJUMPER_SEED")
    RT.clearObjective("claimjumper")
end

function M.resolve(st)
    RUMORS.removeCategory("CLAIMJUMPER_SEED")
    RT.clearObjective("claimjumper")
    if RT.voice.exists("claimjumper_marsh") then RT.voice.destroy("claimjumper_marsh") end
    if st.hauler then TOW.withdraw(st.hauler) end
    st.towing = false
    RT.after(60, function()
        local cur = _st()
        if cur then _despawn(cur) end
    end, "claimjumper_cleanup")
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("claimjumper_cleanup")
    RT.cancelTimer("claimjumper_offer")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_BREAKERS, _breakersHook)
        ARC.route("claimjumper", {
            {"claimjumper_arc_done", "done"},
            {"claimjumper_captured", "tow"},   -- the hauler back where she hid it next session, disabled
            {"claimjumper_briefed", "hunt"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _seedRumors() end,
    exit = function(st) RUMORS.removeCategory("CLAIMJUMPER_SEED") end,
}

M.phases.hunt = {
    enter = function(st)
        _spawn(st)
        _addNoticeEntry()
        RT.setObjective("Find Honest Day", true, "claimjumper")
    end,
    update = function(st) _tickHunt(st) end,
}

M.phases.tow = {
    enter = function(st)
        _spawn(st)
        if not st.disabled then st.found = true; _disable(st) end
        _offerTow(st)
        st.towing = false
        RT.setObjective("Pick up Honest Day", true, "claimjumper")
        if RT.flag("claimjumper_offered") then _spawnCutter(st) end   -- (a new session: the cutter is still waiting)
        RT.after(3, function() if _active("tow") then _offer(_st()) end end, "claimjumper_offer")
    end,
    update = function(st) _tickTow(st) end,
    exit = function(st) RT.cancelTimer("claimjumper_offer") end,
}

-- ── Trigger: The Lamplighter over, a couple of board jobs, and not with The Holdout ───────

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

local function _available()
    local ok = RT.flag("lamplighter_arc_done") ~= nil
    if not RT.campaign then return ok end
    local base = RT.flag("claimjumper_jobs_base")
    if ok and base == nil then
        RT.flag("claimjumper_jobs_base", _jobsDone())
    elseif not ok and base ~= nil then
        RT.clearFlag("claimjumper_jobs_base")
    end
    return ok
end

-- The Holdout is the other Breaker's Claim mission: never both at once.
function M.holdoutRunning() return MISSIONS.statusOf("holdout") == "active" end

M.triggers = {
    not_flagged    = {"claimjumper_arc_done"},
    requires       = function() return _available() and not M.holdoutRunning() end,
    requires_label = "The Lamplighter over (any outcome), and The Holdout not running (both are at Breaker's Claim)",
    custom = function()
        if not _available() then return false end
        return _jobsDone() - (RT.flag("claimjumper_jobs_base") or _jobsDone()) >= M.BOARD_JOBS
    end,
    custom_label = function()
        local base = RT.flag("claimjumper_jobs_base")
        local n = base ~= nil and math.max(0, _jobsDone() - base) or 0
        return M.BOARD_JOBS .. " board jobs done by the primary ship since then  (now: "
            .. (n >= M.BOARD_JOBS and (M.BOARD_JOBS .. "+") or tostring(n)) .. ")"
    end,
}

M.phase_order = {"init", "hook", "hunt", "tow"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"claimjumper_"}

M.flags = {
    claimjumper_jobs_base = "board jobs the primary ship had done when The Lamplighter was over (the hook waits for M.BOARD_JOBS more)",
    claimjumper_briefed   = "took Calloway's bounty (the notice Science DB entry)",
    claimjumper_found     = "found the Honest Day in the rocks",
    claimjumper_captured  = "Marsh in the brig; the hauler to tow",
    claimjumper_offered   = "Marsh made her offer (her offer Science DB entry)",
    claimjumper_rewarded  = "paid (once)",
    claimjumper_arc_done  = 'outcome: "delivered" (the hauler and Marsh at Breaker\'s) | "sold" (Marsh handed to Blackwater\'s cutter) | "lost" (the Magpie lost with her aboard)',
}
M.reads = {"lamplighter_arc_done"}
M.keep_flags = {"claimjumper_jobs_base"}

-- The GM's state line inside a phase (the engine adds "Complete (...)" and the phase name: MISSIONS.stateLabel).
M.gm_detail = function(st, ph)
    if ph == "hunt" then return st.disabled and "Hauler disabled" or (st.found and "Hauler found" or "Hauler dark") end
    if ph == "tow" then
        local b = RT.find(_BREAKERS)
        local d = (RT.valid(b) and RT.valid(st.hauler)) and string.format("%.0fU", RT.dist(b, st.hauler) / U) or "?"
        return (st.towing and "Towing, " or "Adrift, ") .. d
    end
end

M.gm_reset = function(st, target)
    RT.cancelTimer("claimjumper_cleanup")
    RT.cancelTimer("claimjumper_offer")
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("claimjumper", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("claimjumper_briefed", true) end,
    hunt = function(st)
        RT.flag("claimjumper_found", true)
        RT.flag("claimjumper_captured", true)
    end,
}

local _jump = ARC.jumper("claimjumper")

M.gm_states = {
    {key = "hook", label = "→ Hook", fn = _jump("hook")},
    {key = "hunt", label = "→ Hunt", fn = _jump("hunt")},
    {key = "tow",  label = "→ Tow",  fn = _jump("tow")},
    {key = "done_delivered", label = "→ Done: Delivered", fn = _jump("done", function() RT.flag("claimjumper_arc_done", "delivered") end)},
    {key = "done_sold",      label = "→ Done: Sold",      fn = _jump("done", function() RT.flag("claimjumper_arc_done", "sold") end)},
    {key = "done_lost",      label = "→ Done: Lost",      fn = _jump("done", function() RT.flag("claimjumper_arc_done", "lost") end)},
}

M.gm_actions = {
    ARC.travel("Breaker's", {"hook", "tow"}, _BREAKERS),
    ARC.travel("Honest Day", {"hunt", "tow"}, function(st) return st.hauler end),
    ARC.travel("Black Ferry", {"tow"}, function(st) return st.cutter or {x = M.CUTTER.x * U, y = M.CUTTER.y * U} end),
    {label = "Satisfy done jobs", phases = {"inactive"}, fn = function(st)
        if not _available() then addGMMessage("The Claim Jumper waits for The Lamplighter to be over: the job count starts then."); return end
        RT.flag("claimjumper_jobs_base", _jobsDone() - M.BOARD_JOBS)
    end},
    {label = "Disable Honest Day", phases = {"hunt"}, fn = function(st) st.force_disable = true end},
    {label = "Clear the mines", phases = {"hunt", "tow"}, fn = function(st) ARC.kill(st.mines); st.mines = {} end},
    {label = "Attach the beam", phases = {"tow"}, fn = function(st)
        local p = ARC.player()
        if not p or not RT.valid(st.hauler) or st.towing then return end
        local hx, hy = st.hauler:getPosition()
        local px, py = p:getPosition()
        local d = math.max(1, ARC.dist(px, py, hx, hy))
        if d > TOW.REACH then st.hauler:setPosition(px + (hx - px) / d * TOW.LENGTH, py + (hy - py) / d * TOW.LENGTH) end
        TOW.attach(p, st.hauler)
    end},
}

if SCIDB and SCIDB.rule then
    SCIDB.rule("claimjumper_notice", {want = function() return RT.flag("claimjumper_briefed") end, add = function() _addNoticeEntry() end})
    SCIDB.rule("claimjumper_marsh", {want = function() return RT.flag("claimjumper_offered") end, add = function() M._addMarshEntry() end})
end

if ACH and ACH.define then
    ACH.define{id = "honest_day", name = "An Honest Day's Work", category = "story", hidden = true,
        desc = "Tow the Honest Day home to Breaker's Claim, with Juno Marsh in the brig.",
        check = function(s) return RT.flag("claimjumper_arc_done") == "delivered" end}
end

M.news = {
    {id = "aftermath_claimjumper_home",
     when = function() return RT.flag("claimjumper_arc_done") == "delivered" end,
     text = "The Honest Day is back at Breaker's Claim. The camp sold its ore and sent every credit to the families of the crew Marsh killed."},
    {id = "aftermath_claimjumper_sold",
     when = function() return RT.flag("claimjumper_arc_done") == "sold" end,
     text = "Juno Marsh was seen drinking at Blackwater, paying in ore money. Breaker's Claim has taken the bounty notice down and put up a list of names instead."},
}

MISSIONS.register(M)
