-- ee/ragtag/missions/lamplighter.lua
-- The Lamplighter: the second Shroud bounty (after The Bounty). Petra Corran has been moving and spoofing the
-- navigation buoys on the Halcyon run so freighters stray into Shroud Raider ambushes; the raiders pay her a cut.
-- Halcyon Rest posts the bounty. GM guide: docs/GM_LAMPLIGHTER_MISSION.md
--
-- Structure: init -> hook -> hunt -> deliver -> done ("bounty" | "released" | "dead" | "lost")
--   hook     The Bounty over and BOARD_JOBS more board jobs; seed rumors; docked at Halcyon Rest, the [SPECIAL]
--            notice (two pages).
--   hunt     BUOYS navigation buoys in the Shroud west of its heart; one is Corran's ship, the Lamplight, wearing
--            a buoy's blip and callsign. SPOOFED of the real buoys have been tampered with: a full scan resets one
--            (Halcyon pays FIX_PAY each, at once). The Lamplight unmasked (a full scan, or within FOUND_R): it runs
--            and drops a mine every MINE_EVERY s (MINES at most). Disabled (impulse and rear shield down together,
--            ARC.systemDown), dock to take her. Destroyed: dead.
--   deliver  alive: her offer (she names the raiders' captain, Cass Dunmore, and offers their ambush schedule).
--            Docked at Halcyon Rest: the bounty (PAY_BOUNTY; dead: PAY_DEAD). Docked at Dustmote Salvage, alive:
--            let her go for the schedule (PAY_RELEASE from the haulers, Independent standing).
--   lost     the Magpie lost with her aboard.
-- The next bounty, The Claim Jumper (claimjumper.lua), waits for this one to be over.

local M = {}
M.id             = "lamplighter"
M.name           = "The Lamplighter"
M.summary        = "Halcyon Rest wants Petra Corran, who moves the Shroud's navigation buoys to lead freighters into "
    .. "raider ambushes. She hides among the buoys, disguised as one."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.BOARD_JOBS   = 2        -- board jobs after The Bounty before this one is posted
M.BUOYS        = 10       -- buoys in the field, the Lamplight among them
M.SPOOFED      = 4        -- of the real buoys, tampered with
M.FIELD        = {x = 54, y = -12, r = 7}   -- the buoy field: in the Shroud, between Halcyon Rest and its heart (U)
M.FOUND_R      = 2 * U    -- this close (or a full scan) and the Lamplight is unmasked
M.RUN_SPEED    = 60
M.RUN_LEG      = 15 * U
M.HULL         = 250
M.SHIELDS      = 120
M.HACKED_AT    = 0.90
M.HEALTH_AT    = 0.10
M.MINE_EVERY   = 15       -- seconds between mines while she runs
M.MINES        = 6
M.MINE_BEHIND  = 1200     -- dropped this far behind her
M.FIX_PAY      = 50       -- each tampered buoy reset
M.PAY_BOUNTY   = 2000
M.PAY_DEAD     = 1000
M.PAY_RELEASE  = 800      -- the haulers pay for the ambush schedule
M.REP_BOUNTY   = 100
M.REP_DEAD     = 50
M.REP_RELEASE  = 150

local _HALCYON, _DUSTMOTE = "Halcyon Rest", "Dustmote Salvage"
local _SHIP_CS = "Lamplight"
local _SHROUD = {x = 68, y = -8, r = 31}

function M.init_state()
    return {
        ship     = nil,   -- the Lamplight
        buoys    = {},    -- the real buoys
        spoofed  = {},    -- buoy -> tampered (not yet reset)
        disguise = nil,   -- the buoy number the Lamplight answers to
        found    = false,
        disabled = false,
        dead     = false,
        mines    = {},
        mine_at  = 0,
        leg_x    = nil, leg_y = nil, leg_at = 0,
        force_disable = false,
        trace    = nil,   -- the Lamplight's own radar trace, while it wears a buoy's
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local _active, _st = ARC.accessors("lamplighter")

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


local _BUOY_TRACE = {icon = "radar/blip.png", radius = 150, min_size = 8, max_size = 8,
                     color = {150, 210, 255, 255}, color_by_faction = false, rotate = false, arrow_if_not_scanned = false}

local function _nextLeg(x, y)
    for _ = 1, 12 do
        local a = math.random() * 2 * math.pi
        local nx, ny = x + math.cos(a) * M.RUN_LEG, y + math.sin(a) * M.RUN_LEG
        if ARC.dist(nx, ny, _SHROUD.x * U, _SHROUD.y * U) < (_SHROUD.r - 8) * U then return nx, ny end
    end
    return _SHROUD.x * U, _SHROUD.y * U
end

-- ── The buoy field ──────────────────────────────────────────────────────────

local function _buoyAt(i, x, y, tampered)
    local b = Artifact():setPosition(x, y)
    b:setModel("artifact" .. (1 + i % 3))
    b.components.physics = nil   -- nothing to fly into
    b.components.radar_trace = _BUOY_TRACE
    b:setCallSign("Nav Buoy " .. i)
    b:setScanningParameters(1, 2)
    b:setDescriptionForScanState("notscanned", "Navigation buoy.")
    b:setDescriptionForScanState("simplescan", "Navigation buoy, Halcyon run. Beacon transmitting.")
    b:setDescriptionForScanState("fullscan", tampered
        and "Navigation buoy, Halcyon run. Its beacon was reprogrammed to give a false position, 4U off, toward the "
            .. "raiders' side of the nebula. The full scan reset it."
        or "Navigation buoy, Halcyon run. Beacon true.")
    return b
end

local function _spawn(st)
    if RT.valid(st.ship) then return end
    local cx, cy = M.FIELD.x * U, M.FIELD.y * U
    local spots = {}
    for i = 1, M.BUOYS do
        local a = (i / M.BUOYS) * 2 * math.pi + math.random() * 0.4
        local d = (0.3 + 0.7 * math.random()) * M.FIELD.r * U
        spots[i] = {cx + math.cos(a) * d, cy + math.sin(a) * d}
    end
    st.disguise = st.disguise or math.random(M.BUOYS)
    -- Which real buoys are tampered with.
    local real = {}
    for i = 1, M.BUOYS do if i ~= st.disguise then real[#real + 1] = i end end
    for i = #real, 2, -1 do local j = math.random(i); real[i], real[j] = real[j], real[i] end
    local tampered = {}
    for k = 1, M.SPOOFED do tampered[real[k]] = true end
    st.buoys, st.spoofed = {}, {}
    for i = 1, M.BUOYS do
        if i ~= st.disguise then
            local b = _buoyAt(i, spots[i][1], spots[i][2], tampered[i])
            st.buoys[#st.buoys + 1] = b
            if tampered[i] then st.spoofed[b] = true end
        end
    end
    -- The Lamplight, wearing a buoy's blip and name.
    local x, y = spots[st.disguise][1], spots[st.disguise][2]
    local s = CpuShip():setTemplate("Phobos T3"):setFaction("Independent")
    s:setCallSign("Nav Buoy " .. st.disguise):setPosition(x, y)
    s:setHullMax(M.HULL):setHull(M.HULL)
    s:setShieldsMax(M.SHIELDS, M.SHIELDS):setShields(M.SHIELDS, M.SHIELDS)
    s:setWarpDrive(false):setJumpDrive(false)
    s:setImpulseMaxSpeed(M.RUN_SPEED, M.RUN_SPEED / 2)
    s:setScanningParameters(1, 2)
    s:setDescriptionForScanState("notscanned", "Navigation buoy.")
    s:setDescriptionForScanState("friendorfoeidentified", "Navigation buoy.")
    s:setDescriptionForScanState("simplescan", "Navigation buoy, Halcyon run. Beacon transmitting. The signal is strong for a buoy.")
    s:setDescriptionForScanState("fullscan", "Not a buoy: a small trader running a buoy's beacon. The Lamplight, Petra "
        .. "Corran's ship.")
    s:orderIdle()
    pcall(function()
        local t = s.components.radar_trace
        st.trace = {icon = t.icon, radius = t.radius, min_size = t.min_size, max_size = t.max_size}
    end)
    s.components.radar_trace = _BUOY_TRACE
    s:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt)
        local cur = _st()
        if cur and cur.disabled then setCommsMessage('"Fine. Come aboard. I won\'t make it hard."')
        elseif cur and cur.found then setCommsMessage('"Every crew that ever followed one of my lights is dead. Think about it."')
        else setCommsMessage("A buoy's carrier tone. Nothing more.") end
    end, "A carrier tone."))
    ARC.register(s)
    RT.onKill(s, function(ship, instigator)
        local cur = _st()
        if cur and _active("hunt") then cur.dead = true end
    end)
    st.ship = s
end

local function _despawn(st)
    ARC.kill(st.ship); st.ship = nil
    ARC.kill(st.buoys); st.buoys = {}; st.spoofed = {}
    ARC.kill(st.mines); st.mines = {}
end

local function _unmask(st)
    if st.found then return end
    st.found = true
    RT.flag("lamplighter_found", true)
    local s = st.ship
    if RT.valid(s) then
        s:setCallSign(_SHIP_CS)
        s:setFaction("Fugitive")
        s.components.radar_trace = {icon = (st.trace and st.trace.icon) or "radar/ship.png",
            radius = (st.trace and st.trace.radius) or 300, min_size = (st.trace and st.trace.min_size) or 16,
            max_size = (st.trace and st.trace.max_size) or 256, color_by_faction = true, rotate = true}
        s:setScanned(true)
        ARC.hail(s, '"Every crew that ever followed one of my lights is dead. Think about it."', _SHIP_CS)
    end
    ARC.log("[Lamplighter] That buoy is a ship: the Lamplight. Corran's running, and she's dropping mines behind her.", "#FFAA40")
    RT.setObjective("Disable Lamplight", true, "lamplighter")
    st.leg_at = 0
end

local function _disable(st)
    local s = st.ship
    if st.disabled or not RT.valid(s) then return end
    st.disabled = true
    s:setImpulseMaxSpeed(0, 0)
    s:orderIdle()
    s:setFaction("Independent")
    s:setCanBeDestroyed(false)
    pcall(function() s.components.docking_bay = {external_dock_classes = {"Frigate"}} end)
    RT.setObjective("Dock with Lamplight", true, "lamplighter")
    ARC.log("[Lamplighter] The Lamplight is dead in space. Dock with it to take Corran.", "#FFCC80")
    ARC.hail(s, '"Fine. Come aboard. I won\'t make it hard."', _SHIP_CS)
end

-- A tampered buoy fully scanned: reset, and Halcyon pays for it.
local function _tickBuoys(st, p)
    for b in pairs(st.spoofed) do
        if not RT.valid(b) then
            st.spoofed[b] = nil
        else
            local ok, full = pcall(function() return b:isFullyScannedBy(p) end)
            if ok and full then
                st.spoofed[b] = nil
                RT.flag("lamplighter_fixed", (tonumber(RT.flag("lamplighter_fixed")) or 0) + 1)
                RT.addCredits(M.FIX_PAY, "The Lamplighter: " .. b:getCallSign() .. " reset")
                ARC.log("[Lamplighter] " .. b:getCallSign() .. " was giving a false position. Reset; Halcyon pays "
                    .. M.FIX_PAY .. " for it.", "#A0E0FF")
            end
        end
    end
end

local function _tickHunt(st, now)
    local p = ARC.player()
    local s = st.ship
    if p then _tickBuoys(st, p) end
    if st.dead then
        RT.flag("lamplighter_captured", "dead")
        ARC.log("[Lamplighter] The Lamplight is gone, and Corran with it. Halcyon pays for proof: the wreck's beacon "
            .. "log is aboard.", "#FFAA40")
        MISSIONS.phase("lamplighter", "deliver")
        return
    end
    if not RT.valid(s) then return end
    if st.force_disable then st.force_disable = false; _unmask(st); _disable(st) end
    if not st.found and p then
        local ok, full = pcall(function() return s:isFullyScannedBy(p) end)
        if RT.dist(s, p) <= M.FOUND_R or (ok and full) then _unmask(st) end
    end
    if st.found and not st.disabled then
        local x, y = s:getPosition()
        if not st.leg_x or now >= st.leg_at or ARC.dist(x, y, st.leg_x, st.leg_y) < 2 * U then
            st.leg_x, st.leg_y = _nextLeg(x, y)
            st.leg_at = now + 80
            s:orderFlyTowards(st.leg_x, st.leg_y)
        end
        if now >= st.mine_at and #ARC.alive(st.mines) < M.MINES then
            st.mine_at = now + M.MINE_EVERY
            -- Behind her (on her own position it goes off under her).
            local r = math.rad(s:getRotation())
            st.mines[#st.mines + 1] = Mine():setPosition(x - math.cos(r) * M.MINE_BEHIND, y - math.sin(r) * M.MINE_BEHIND)
        end
        if _down(s, "impulse") and _down(s, "rearshield") then _disable(st) end
    end
    if st.disabled and p and p:isDocked(s) then
        RT.flag("lamplighter_captured", "alive")
        ARC.log("[Lamplighter] Corran is aboard, in the brig. She wants to talk.", "#80FF80")
        MISSIONS.phase("lamplighter", "deliver")
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

local _SEEDS = {
    "Three freighters lost on the Halcyon run this year, every one of them following the buoys. Halcyon's added three names to the wall.",
    "The buoys in the Shroud aren't where the charts say. Ask any pilot who's had to swing wide round a raider pack.",
}
local _NOTICE_RUMOR = "Halcyon Rest has posted a bounty: somebody's been moving the Shroud buoys. Alive, if you can."

local function _seedRumors()
    RUMORS.removeCategory("LAMPLIGHTER_SEED")
    if RT.flag("lamplighter_briefed") then return end
    for _, text in ipairs(_SEEDS) do
        RUMORS.add({text = text, priority = 2, faction = "Independent", category = "LAMPLIGHTER_SEED"})
    end
    RUMORS.add({text = _NOTICE_RUMOR, priority = 2, faction = "Independent", category = "LAMPLIGHTER_SEED",
        on_heard = function()
            if _active("hook") then RT.setObjective("Bounty at Halcyon", false, "lamplighter") end
        end})
end

-- ── The notice (Halcyon Rest) ───────────────────────────────────────────────

local function _notice(st)
    setCommsMessage('Halcyon\'s dockmaster taps the wall of names in the mess hall: three new ones, no marks beside them.\n\n'
        .. 'BOUNTY: ILSE CORRAN. Wrecker. She moves the navigation buoys on the Halcyon run and spoofs their beacons, so '
        .. 'freighters stray into Shroud Raider ambushes, and the raiders pay her a cut. ' .. _cr(M.PAY_BOUNTY)
        .. ' credits alive. ' .. _cr(M.PAY_DEAD) .. ' dead.')
    addCommsReply("Where is she?", function()
        setCommsMessage('"Out among the buoys, near ' .. _sector(M.FIELD.x * U, M.FIELD.y * U) .. ', and we think she '
            .. 'hides as one of them: her ship runs a buoy\'s beacon. Your Science officer will have to scan them, one '
            .. 'by one. A full scan tells a ship from a buoy, and it\'ll catch the buoys she has tampered with too: '
            .. 'reset those and we pay ' .. M.FIX_PAY .. ' apiece.\n\nWhen she runs she drops mines. Take out her engines '
            .. 'and rear shield together, then dock. We\'d rather she stood trial."')
        addCommsReply("We'll take it.", function()
            RT.flag("lamplighter_briefed", true)
            MISSIONS.phase("lamplighter", "hunt")
            setCommsMessage('"Bring her in. Halcyon has a lot of questions."')
        end)
        addCommsReply("Not right now.", function() setCommsMessage('"The wall can wait. It\'s waited this long."') end)
    end)
end

-- ── Her offer, and the drops ────────────────────────────────────────────────

local _OFFER = '"Petra Corran. Yes, I moved the lights. The raiders paid well, and their captain doesn\'t take no: Cass '
    .. 'Dunmore, off the Gallows Bird. He runs the Shroud.\n\nHalcyon will hang me. Let me off at Dustmote Salvage instead '
    .. 'and I\'ll give you Dunmore\'s ambush schedule. Every hauler on the run can steer clear for a season. The haulers '
    .. 'will pay you for it: ' .. _cr(M.PAY_RELEASE) .. '."'

local function _offer(st)
    if RT.flag("lamplighter_offered") then return end
    RT.flag("lamplighter_offered", true)
    if not RT.voice.exists("lamplighter_corran") then
        RT.voice.create("lamplighter_corran", {name = "Petra Corran", tree = {text = _OFFER,
            replies = {{label = "We'll think about it.", say = '"Dustmote. Before Halcyon gets its rope out."'}}}})
    end
    if not ARC.hail(RT.voice.get("lamplighter_corran"), _OFFER, "Petra Corran") then ARC.log("[Petra Corran] " .. _OFFER, "#C0C0FF") end
    M._addCorranEntry()
end

local function _finish(outcome, pay, rep, why)
    ARC.once("lamplighter_rewarded", function()
        RT.addCredits(pay, why)
        RT.addReputation("Independent", rep, why)
    end)
    RT.flag("lamplighter_arc_done", outcome)
    MISSIONS.phase("lamplighter", "done")
end

local function _halcyonHook(src, tgt, info)
    if not ARC.docked(src, tgt) or MISSIONS.statusOf("lamplighter") ~= "active" then return end
    local phase, st = MISSIONS.phaseOf("lamplighter"), _st()
    if phase == "hook" and st then
        addCommsReply("[SPECIAL] Bounty: Petra Corran", function() _notice(st) end)
    elseif phase == "hunt" then
        addCommsReply("Ask about Corran", function()
            setCommsMessage('"Among the buoys near ' .. _sector(M.FIELD.x * U, M.FIELD.y * U) .. '. Scan them all. One of '
                .. 'them isn\'t a buoy."')
        end)
    elseif phase == "deliver" then
        if RT.flag("lamplighter_captured") == "dead" then
            addCommsReply("Hand over the Lamplight's log", function()
                ARC.confirm("Halcyon takes the log as proof, and pays what it pays for a dead wrecker.",
                    "Yes, hand over the log.", function()
                    setCommsMessage('The dockmaster reads the beacon log twice, then adds a mark beside three names on the wall.\n\n"'
                        .. _cr(M.PAY_DEAD) .. '. We\'d have liked the trial. This will do."')
                    _finish("dead", M.PAY_DEAD, M.REP_DEAD, "The Lamplighter: the Lamplight's log to Halcyon")
                end)
            end)
        else
            addCommsReply("Hand Corran to Halcyon", function()
                ARC.confirm("Halcyon takes Corran to stand trial, and the bounty is yours. The raiders' schedule she offered goes with her.",
                    "Yes, hand her over.", function()
                    setCommsMessage('Halcyon\'s people walk Corran down the dock past the wall of names. Nobody says anything. '
                        .. 'Nobody has to.\n\n"' .. _cr(M.PAY_BOUNTY) .. '. She\'ll stand trial. Thank you."')
                    _finish("bounty", M.PAY_BOUNTY, M.REP_BOUNTY, "The Lamplighter: Petra Corran handed to Halcyon")
                end)
            end)
        end
    end
end

local function _dustmoteHook(src, tgt, info)
    if not ARC.docked(src, tgt) or not _active("deliver") or RT.flag("lamplighter_captured") ~= "alive" then return end
    addCommsReply("Let Corran off here", function()
        ARC.confirm("Corran walks free at Dustmote, for the raiders' schedule. Halcyon's bounty is gone, and Halcyon will hear she walked.",
            "Yes, let her go.", function()
            setCommsMessage('Corran writes out the raiders\' schedule from memory, every ambush for the next three months, and '
                .. 'walks off into Dustmote\'s crowds. The haulers\' masters pay for the schedule within the hour: '
                .. _cr(M.PAY_RELEASE) .. ' credits.')
            ARC.log("[Lamplighter] Halcyon will hear she walked. The haulers won't complain.", "#FFAA40")
            _finish("released", M.PAY_RELEASE, M.REP_RELEASE, "The Lamplighter: let Petra Corran go for the raiders' schedule")
        end)
    end)
end

RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary or not _active("deliver") then return end
    if RT.flag("lamplighter_captured") ~= "alive" then return end
    RT.flag("lamplighter_arc_done", "lost")
    MISSIONS.phase("lamplighter", "done")
end)

-- ── Science database ────────────────────────────────────────────────────────

local function _addNoticeEntry()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("lamplighter_notice") then return end
    SCIDB.addEntryOnce("lamplighter_notice", "briefings", "Bounty: Petra Corran", table.concat({
        "BOUNTY: ILSE CORRAN",
        "Wrecker. Moves the Shroud's navigation buoys and spoofs their beacons, so freighters on the Halcyon run stray into Shroud Raider ambushes. Posted at Halcyon Rest: " .. _cr(M.PAY_BOUNTY) .. " cr alive, " .. _cr(M.PAY_DEAD) .. " cr dead.",
        "",
        "WHERE",
        "Among the buoys in the Shroud near " .. _sector(M.FIELD.x * U, M.FIELD.y * U) .. ". Her ship, the Lamplight, runs a buoy's beacon and shows as a buoy. A full scan tells a ship from a buoy, and finds the buoys she has tampered with: resetting one pays " .. M.FIX_PAY .. " cr.",
        "",
        "THE LAMPLIGHT",
        "A small trader. Found, it runs and drops mines behind it. Take its impulse engines and rear shield down together (90% hacked, or under 10% health), then dock.",
    }, "\n"), {["Wanted"] = "Alive (or dead)", ["Reward"] = _cr(M.PAY_BOUNTY) .. " cr", ["Last seen"] = "The Shroud buoys"})
end

function M._addCorranEntry()
    if not (SCIDB and SCIDB.addEntryOnce) or SCIDB.has("lamplighter_corran") then return end
    SCIDB.addEntryOnce("lamplighter_corran", "briefings", "Petra Corran's side", table.concat({
        "WHAT SHE SAYS",
        "The Shroud Raiders paid her to move the buoys, and their captain does not take no: Cass Dunmore, of the Gallows Bird. He runs the Shroud.",
        "",
        "THE CHOICE",
        "Hand her to Halcyon Rest for trial: " .. _cr(M.PAY_BOUNTY) .. " cr. Or let her off at Dustmote Salvage for Dunmore's ambush schedule, which the haulers will pay " .. _cr(M.PAY_RELEASE) .. " cr for, and the Independents remember.",
    }, "\n"), {["Names"] = "Cass Dunmore", ["Offer"] = _cr(M.PAY_RELEASE) .. " cr", ["Drop"] = "Dustmote Salvage"})
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    _despawn(st)
    if RT.voice.exists("lamplighter_corran") then RT.voice.destroy("lamplighter_corran") end
    RUMORS.removeCategory("LAMPLIGHTER_SEED")
    RT.clearObjective("lamplighter")
end

function M.resolve(st)
    RUMORS.removeCategory("LAMPLIGHTER_SEED")
    RT.clearObjective("lamplighter")
    if RT.voice.exists("lamplighter_corran") then RT.voice.destroy("lamplighter_corran") end
    RT.after(120, function()
        local cur = _st()
        if cur then _despawn(cur) end
    end, "lamplighter_cleanup")
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("lamplighter_cleanup")
    RT.cancelTimer("lamplighter_offer")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_HALCYON, _halcyonHook)
        ARC.stationHook(_DUSTMOTE, _dustmoteHook)
        ARC.route("lamplighter", {
            {"lamplighter_arc_done", "done"},
            {"lamplighter_captured", "deliver"},
            {"lamplighter_briefed", "hunt"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _seedRumors() end,
    exit = function(st) RUMORS.removeCategory("LAMPLIGHTER_SEED") end,
}

M.phases.hunt = {
    enter = function(st)
        _addNoticeEntry()
        _spawn(st)
        RT.setObjective("Find the Lamplight", true, "lamplighter")
    end,
    update = function(st, delta, now) _tickHunt(st, now) end,
}

M.phases.deliver = {
    enter = function(st)
        if RT.flag("lamplighter_captured") == "dead" then
            RT.setObjective("Proof to Halcyon", true, "lamplighter")
        else
            RT.setObjective("Deliver Corran", true, "lamplighter")
            RT.after(3, function() if _active("deliver") then _offer(_st()) end end, "lamplighter_offer")
        end
    end,
    update = function(st, delta, now)
        local p = ARC.player()
        if RT.valid(st.ship) and (not p or RT.dist(st.ship, p) > 10 * U) then ARC.kill(st.ship); st.ship = nil end
    end,
    exit = function(st) RT.cancelTimer("lamplighter_offer") end,
}

-- ── Trigger: The Bounty over, then a couple of board jobs ───────────────────

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

-- The Bounty over. Notes the job count's start (lamplighter_jobs_base) the first time this holds.
local function _available()
    local ok = RT.flag("bounty_arc_done") ~= nil
    if not RT.campaign then return ok end
    local base = RT.flag("lamplighter_jobs_base")
    if ok and base == nil then
        RT.flag("lamplighter_jobs_base", _jobsDone())
    elseif not ok and base ~= nil then
        RT.clearFlag("lamplighter_jobs_base")
    end
    return ok
end

M.triggers = {
    not_flagged    = {"lamplighter_arc_done"},
    requires       = _available,
    requires_label = "The Bounty over (any outcome)",
    custom = function()
        if not _available() then return false end
        return _jobsDone() - (RT.flag("lamplighter_jobs_base") or _jobsDone()) >= M.BOARD_JOBS
    end,
    custom_label = function()
        local base = RT.flag("lamplighter_jobs_base")
        local n = base ~= nil and math.max(0, _jobsDone() - base) or 0
        return M.BOARD_JOBS .. " board jobs done by the primary ship since then  (now: "
            .. (n >= M.BOARD_JOBS and (M.BOARD_JOBS .. "+") or tostring(n)) .. ")"
    end,
}

M.phase_order = {"init", "hook", "hunt", "deliver"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"lamplighter_"}

M.flags = {
    lamplighter_jobs_base = "board jobs the primary ship had done when The Bounty was over (the hook waits for M.BOARD_JOBS more)",
    lamplighter_briefed   = "took Halcyon's bounty (the notice Science DB entry)",
    lamplighter_found     = "unmasked the Lamplight among the buoys",
    lamplighter_fixed     = "tampered buoys reset (each paid at once)",
    lamplighter_captured  = '"alive" (Corran aboard) | "dead" (the Lamplight destroyed: its log aboard)',
    lamplighter_offered   = "Corran made her offer (her side Science DB entry)",
    lamplighter_rewarded  = "paid (once)",
    lamplighter_arc_done  = 'outcome: "bounty" (handed to Halcyon) | "released" (let go at Dustmote) | "dead" (the log to Halcyon) | "lost" (the Magpie lost with her aboard)',
}
M.reads = {"bounty_arc_done"}
M.keep_flags = {"lamplighter_jobs_base"}

-- The GM's state line inside a phase (the engine adds "Complete (...)" and the phase name: MISSIONS.stateLabel).
M.gm_detail = function(st, ph)
    if ph == "hunt" then
        return st.disabled and "Lamplight disabled" or (st.found and "Lamplight running" or ("Buoy " .. tostring(st.disguise)))
    end
    if ph == "deliver" then return "Deliver: " .. tostring(RT.flag("lamplighter_captured")) end
end

M.gm_reset = function(st, target)
    RT.cancelTimer("lamplighter_cleanup")
    RT.cancelTimer("lamplighter_offer")
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("lamplighter", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("lamplighter_briefed", true) end,
    hunt = function(st)
        RT.flag("lamplighter_found", true)
        RT.flag("lamplighter_captured", "alive")
    end,
}

local _jump = ARC.jumper("lamplighter")

M.gm_states = {
    {key = "hook",    label = "→ Hook",    fn = _jump("hook")},
    {key = "hunt",    label = "→ Hunt",    fn = _jump("hunt")},
    {key = "deliver", label = "→ Deliver", fn = _jump("deliver")},
    {key = "done_bounty",   label = "→ Done: Bounty",   fn = _jump("done", function() RT.flag("lamplighter_arc_done", "bounty") end)},
    {key = "done_released", label = "→ Done: Released", fn = _jump("done", function() RT.flag("lamplighter_arc_done", "released") end)},
    {key = "done_dead",     label = "→ Done: Dead",     fn = _jump("done", function() RT.flag("lamplighter_arc_done", "dead") end)},
    {key = "done_lost",     label = "→ Done: Lost",     fn = _jump("done", function() RT.flag("lamplighter_arc_done", "lost") end)},
}

M.gm_actions = {
    ARC.travel("Halcyon", {"hook", "deliver"}, _HALCYON),
    ARC.travel("Lamplight", {"hunt"}, function(st) return st.ship end),
    ARC.travel("Dustmote", {"deliver"}, _DUSTMOTE),
    {label = "Satisfy done jobs", phases = {"inactive"}, fn = function(st)
        if not _available() then addGMMessage("The Lamplighter waits for The Bounty to be over: the job count starts then."); return end
        RT.flag("lamplighter_jobs_base", _jobsDone() - M.BOARD_JOBS)
    end},
    {label = "Unmask Lamplight", phases = {"hunt"}, fn = function(st) _unmask(st) end},
    {label = "Disable Lamplight", phases = {"hunt"}, fn = function(st) st.force_disable = true end},
}

if SCIDB and SCIDB.rule then
    SCIDB.rule("lamplighter_notice", {want = function() return RT.flag("lamplighter_briefed") end, add = function() _addNoticeEntry() end})
    SCIDB.rule("lamplighter_corran", {want = function() return RT.flag("lamplighter_offered") end, add = function() M._addCorranEntry() end})
end

if ACH and ACH.define then
    ACH.define{id = "lights_out", name = "Lights Out", category = "story", hidden = true,
        desc = "Bring Petra Corran to Halcyon Rest to stand trial.",
        check = function(s) return RT.flag("lamplighter_arc_done") == "bounty" end}
end

M.news = {
    {id = "aftermath_lamplighter_trial",
     when = function() return RT.flag("lamplighter_arc_done") == "bounty" end,
     text = "Halcyon Rest tried Petra Corran in the mess hall, under the wall of names. The buoys on the Halcyon run are true again."},
    {id = "aftermath_lamplighter_dead",
     when = function() return RT.flag("lamplighter_arc_done") == "dead" end,
     text = "Halcyon put three marks on its wall of names this month. The Lamplight's beacon log said where each freighter went down."},
    {id = "aftermath_lamplighter_schedule",
     when = function() return RT.flag("lamplighter_arc_done") == "released" end,
     text = "Somebody's selling the Shroud Raiders' ambush schedule to the haulers. Three raids came up empty this month, and Dunmore is said to be furious."},
}

MISSIONS.register(M)
