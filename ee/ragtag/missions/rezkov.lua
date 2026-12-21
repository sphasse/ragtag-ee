-- ee/ragtag/missions/rezkov.lua
-- The Rezkov Arc: three missions for the sandbox campaign.
--
-- Trigger: Independent rep >= +500 AND upgrade investment >= 600cr AND Concord rep >= 0 on first contact
-- Structure: hook -> m1_navigate -> m2_active -> m2_deliver -> m3_active -> m3_deliver -> done
--
-- RT.flag keys used (prefix "rezkov_"):
--   hook              rumor phase active
--   declined          player declined The Fixer (arc ends permanently)
--   m1_done           player met Rezkov and accepted M2
--   m2_done           hack + data delivery complete
--   m3_accepted       intercept accepted
--   m3_data           data wiped from CWS Meridian
--   ai_planted        the Galen hack installed the AI (read by the Ledger arc)
--   arc_done          arc complete (value = outcome string)
--
-- Long-term flags (no prefix, available to future arcs):
--   kael_alive        true if Cmdr Kael survived the arc; false if Meridian was destroyed


local M = {}
M.id          = "rezkov"
M.name        = "Rezkov Arc"
M.summary     = "A fixer at Dustmote hires the crew for a quiet data job that turns political: a Concord investigator "
    .. "is watching, and the crew must decide whether to help her or protect the people who hired them."
M.repeatable         = false
M.locks_jobs         = false
M.auto_start         = true
M.start_phase        = "init"
M.no_auto_cancel     = true   -- navigation handled by gm_actions

M.triggers = {
    rep_min      = {Independent = 500},
    upgrades_min = 600,
    not_flagged  = {"rezkov_declined", "rezkov_arc_done"},
}

M.phase_order = {
    "init", "hook", "m1_navigate",
    "m2_active", "m2_deliver",
    "m3_active", "m3_deliver",
}

function M.init_state()
    return {
        waypoint    = nil,   -- Rezkov's Waypoint entity
        nebulas     = {},    -- nebula cluster entities
        galen       = nil,   -- Waypoint Galen SpaceStation (hack detection target)
        hack_done   = false,
        meridian    = nil,   -- M3 CWS Meridian
        m3_disabled = false,
        m3_boarded  = false,
    }
end

-- ── Coordinates ─────────────────────────────────────────────────────────────

-- Rezkov's Waypoint: between Dustmote (104,-36) and Boneyard (36,-96)
local _RWX = 115000  -- verse ~(115, -72)
local _RWY = -72000

-- CWS Meridian start: monitoring position between Dustmote (104,-36) and Rezkov's station
local _MX = 110000   -- verse ~(110, -55)
local _MY = -55000

-- Nebula cluster surrounding the waypoint (irregular arrangement, world units)
local _NEBULA_POS = {
    {112000, -69000},
    {116000, -68000},
    {120000, -70000},
    {121000, -74000},
    {119000, -78000},
    {114000, -78000},
    {110000, -74000},
}

-- Concord Waypoint Galen: verse (-75, -52). Terminal spawns slightly NE.


-- ── Spawn helpers ────────────────────────────────────────────────────────────

local function _spawnWaypoint(st)
    if RT.valid(st.waypoint) then return end

    for _, pos in ipairs(_NEBULA_POS) do
        local n = Nebula():setPosition(pos[1], pos[2])
        st.nebulas[#st.nebulas + 1] = n
    end

    local wp = CpuShip():setTemplate("Defense platform"):setFaction("Unknown")
    wp:setCallSign("Rezkov's station")
    wp:setPosition(_RWX, _RWY)
    wp:setCanBeDestroyed(false)
    wp:orderIdle()
    -- Slow tumble, a little faster than the hacking Comms Relays (spin 4), so a Science scan
    -- of the station shows it turning.
    wp:setRotationMaxSpeed(0):setSpin(6)
    wp:setCommsFunction(ARC.comms(function(src, tgt)
        local phase = MISSIONS.phaseOf("rezkov")
        local art = MISSIONS.stateOf("rezkov")

        -- Comms are phase-driven so GM can jump to any phase cleanly.
        if phase == "m1_navigate" then
            if not ARC.docked(src, tgt, '"Approach and dock. We do not do business at a distance."') then
                addCommsReply("Back", function() setCommsMessage("The channel closes.") end)
                return
            end
            ARC.meet("rezkov", "rezkov_profile", "Orlan Rezkov")
            setCommsMessage('"You found it.\n\nI am Orlan Rezkov. Reputation got you to my door. What you do after the door opens -- that is what matters.\n\nI need something from a Concord station. Not a fleet base, nothing dramatic. Concord Waypoint Galen on the Arbiter Line. I want the traffic log -- ninety days of docking records. I need to know if someone in my organization is talking.\n\nI will tell you this: your name does not raise flags with their patrols. Keep it that way until the job is finished."')
            addCommsReply("We're up for the challenge.", function(s2, t2)
                local concord_rep = RT.getReputation("Concord") or 0
                if concord_rep < 0 then
                    setCommsMessage('"Not yet. The patrols are watching you. When your name stops raising flags, come back."')
                    addCommsReply("Understood.", function(s3, t3) setCommsMessage("The channel closes.") end)
                    return
                end
                ARC.log("[Rezkov] Job accepted: Concord Waypoint Galen (grid " .. JOBS.gridRef(-75000, -52000) .. "), Arbiter Line. Hack the station's front shield generator up to 100% hacked. Retrieve 90-day traffic log. Deliver storage card to Thresh at Dustmote Salvage. 600cr.", "#A0C0FF")
                RT.setObjective("Hack Waypoint Galen", true)
                RT.flag("rezkov_m1_done", true)
                MISSIONS.phase("rezkov", "m2_active")
                setCommsMessage('"Waypoint Galen. Small Concord checkpoint, Arbiter Line. Dock with the station and hack their front shield generators up to 100% hacked to download the traffic log to the storage card.\n\nThen bring the card to my contact at Dustmote Salvage. Ask for Thresh.\n\n600 credits on delivery. Make your way over there but do not make it look suspicious. Pick up some jobs along the way to get you closer."')
                addCommsReply("Understood.", function() setCommsMessage("Rezkov ends the channel.") end)
            end)
            addCommsReply("Not our kind of work.", function(s2, t2)
                setCommsMessage('"The door stays open. Come back when you change your mind."')
                addCommsReply("Back", function() setCommsMessage("Rezkov ends the channel.") end)
            end)
            return
        elseif phase == "m2_active" then
            setCommsMessage('"Waypoint Galen is not far. I am still waiting."')
            addCommsReply("Understood.", function() setCommsMessage("Rezkov ends the channel.") end)
        elseif phase == "m2_deliver" then
            setCommsMessage('"The job is done. Take the card to Thresh at Dustmote Salvage."')
            addCommsReply("Understood.", function() setCommsMessage("Rezkov ends the channel.") end)
        elseif phase ~= nil then
            setCommsMessage('"I will have more work. Keep flying."')
            addCommsReply("Understood.", function() setCommsMessage("Rezkov ends the channel.") end)
        else
            setCommsMessage("[Rezkov's station] No response on this frequency.")
        end
    end, "[Rezkov's station] No response on this frequency."))
    ARC.register(wp)
    st.waypoint = wp
end

local function _despawnWaypoint(st)
    for _, n in ipairs(st.nebulas or {}) do
        if n and n:isValid() then n:destroy() end
    end
    st.nebulas = {}
    if RT.valid(st.waypoint) then
        st.waypoint:setCanBeDestroyed(true)
        st.waypoint:destroy()
    end
    st.waypoint = nil
    RT.named["Rezkov's station"] = nil
end

local function _spawnHackTerminal(st)
    if st.galen then return end
    for _, obj in ipairs(getObjectsInRadius(-75000, -52000, 3000)) do
        if isObjectType(obj, "SpaceStation") then
            st.galen = obj
            break
        end
    end
end

local function _checkHack(st, now)
    if st.hack_done then return end
    if not RT.valid(st.galen) then return end

    local ok, lvl = pcall(function() return st.galen:getSystemHackedLevel("frontshield") end)
    local hack_lvl = (ok and lvl) and lvl or 0

    -- EE decays hacked_level by 1/180 per second before scripts run, so a finished hack reads
    -- just under 1.0 by the time this runs; 0.99 leaves a ~2 s window.
    if hack_lvl >= 0.99 then
        st.hack_done = true
        RT.flag("rezkov_ai_planted", true)   -- read by the Ledger arc
        ARC.log("[Hack] Rogue AI successfully installed in the Concord accounting systems.", "#80FF80")
        RT.after(4, function()
            ARC.log("[Hack] Station traffic downloaded to the storage card.", "#80FF80")
            ARC.log("[Mission] Deliver the storage card to Thresh at Dustmote Salvage (grid " .. JOBS.gridRef(104000, -36000) .. ").", "#A0C0FF")
            RT.setObjective("Card to Thresh", true)
            MISSIONS.phase("rezkov", "m2_deliver")
        end, "rezkov_hack_msg2")
    end
end

-- Meridian comms: the arc ship only (ARC.comms), and an error never leaves the channel dead.
local function _safeComms(fn)
    return ARC.comms(function(src, tgt)
        local ok, err = pcall(fn, src, tgt)
        if not ok then
            log("[RZKOV][COMMS] pcall error: " .. tostring(err))
            setCommsMessage("[Meridian comms error — check server log]")
        end
    end, '"CWS Meridian. This is a restricted Concord vessel. Stand clear."')
end

local function _spawnMeridian(st)
    if RT.valid(st.meridian) then return end
    -- Spawn as Concord (neutral to Independent) so she doesn't pick fights with traffic.
    -- Switches to Concord Hostile when player closes to weapons range, making her targetable.
    -- Rep tracking is cancelled before any scripted despawn; the arc handles all rep manually.
    local meridian = CpuShip():setTemplate("Phobos T3"):setFaction("Concord")
    meridian:setCallSign("CWS Meridian"):setTypeName("CpuShip")
    meridian:setWeaponStorage("Nuke", 0):setWeaponStorageMax("Nuke", 0)
    meridian:setPosition(_MX, _MY)
    -- Moderate speed: faster than player impulse so warp is needed to intercept, but slow enough
    -- that the player can get sustained beam fire once alongside.
    meridian:setImpulseMaxSpeed(200):orderFlyTowards(-21000, -27000)
    meridian:setCommsScript(""):setCommsFunction(_safeComms(function(src, tgt)
        setCommsMessage('"CWS Meridian. This is a restricted Concord vessel. Stand clear."')
    end))
    ARC.register(meridian)
    st.meridian = meridian
    st.m3_hostile = false
    ARC.log("[Intel] CWS Meridian spotted at grid " .. JOBS.gridRef(_MX, _MY) .. ", headed toward Concord Station Arbiter. Disable and board before she gets there.", "#FFAA00")
end

-- The disabled Meridian hails the crew, inviting them aboard. If comms are busy, retry once and
-- then fall back to a ship-log line, so the hail is never lost.
local _MERIDIAN_SURRENDER = '"You got us. We give up. But I\'d like to meet you in person to discuss an offer just between us."'

local function _meridianSurrenderHail(st)
    local m = st.meridian
    if not RT.valid(m) then return end
    if ARC.hail(m, _MERIDIAN_SURRENDER, "CWS Meridian") then return end
    RT.after(15, function()
        local cur = MISSIONS.stateOf("rezkov")
        if not (cur and RT.valid(cur.meridian)) or cur.m3_boarded then return end
        if not ARC.hail(cur.meridian, _MERIDIAN_SURRENDER, "CWS Meridian") then
            ARC.log("[CWS Meridian] " .. _MERIDIAN_SURRENDER, "#FFCC80")
        end
    end, "rezkov_meridian_hail_retry")
end

local function _checkMeridianDisabled(st)
    if not RT.valid(st.meridian) or st.m3_disabled then return end
    local ok1, hull     = pcall(function() return st.meridian:getHull() end)
    local ok2, hmax     = pcall(function() return st.meridian:getHullMax() end)
    local ok3, impulse_h = pcall(function() return st.meridian:getSystemHealth("impulse") end)
    local hull_low    = ok1 and ok2 and hmax > 0 and hull / hmax < 0.25
    local impulse_low = ok3 and impulse_h and impulse_h < 0.3
    if not ok1 or not ok2 or not ok3 then
        log(string.format("[RZKOV] _checkMeridianDisabled ERROR: hull_ok=%s hmax_ok=%s impulse_ok=%s",
            tostring(ok1), tostring(ok2), tostring(ok3)))
    end
    if hull_low or impulse_low then
        st.m3_disabled = true
        st.meridian:setCanBeDestroyed(false)
        st.meridian:setImpulseMaxSpeed(0)   -- bleed off the 500u/s transit speed immediately
        st.meridian:setWarpSpeed(0)
        st.meridian:orderIdle()
        st.meridian:setFaction("Independent")
        local ok_dock, dock_err = pcall(function()
            st.meridian.components.docking_bay = {external_dock_classes = {"Frigate"}}
        end)
        log(string.format("[RZKOV] docking_bay set: ok=%s err=%s", tostring(ok_dock), tostring(dock_err)))
        st.meridian:setCommsScript(""):setCommsFunction(_safeComms(function(src, tgt)
            log(string.format("[RZKOV] disabled-comms opened: src=%s tgt_valid=%s faction=%s",
                tostring(src and src:getCallSign()), tostring(RT.valid(tgt)),
                tostring(RT.valid(tgt) and tgt:getFaction())))
            setCommsMessage('"CWS Meridian -- engines are down. We\'re not going anywhere. Close to within 1U and dock to board."')
            addCommsReply("Understood.", function()
                log("[RZKOV] disabled-comms: Understood clicked")
                setCommsMessage('"Meridian out."')
            end)
        end))
        log("[RZKOV] Meridian disabled — faction=Independent, commsFunction set, m3_disabled=true")
        ARC.log("[CWS Meridian] Ship disabled. Close to within 1U and dock to board.", "#FFCC80")
        RT.setObjective("Board CWS Meridian", true)
        RT.after(3, function()
            local cur = MISSIONS.stateOf("rezkov")
            if cur and cur.m3_disabled and not cur.m3_boarded then _meridianSurrenderHail(cur) end
        end, "rezkov_meridian_hail")
    end
end

local function _setupKaelComms(st)
    log(string.format("[RZKOV] _setupKaelComms: called — m3_boarded was %s, meridian_valid=%s",
        tostring(st.m3_boarded), tostring(RT.valid(st.meridian))))
    st.m3_boarded = true
    RT.setObjective("Talk to Kael", true)
    ARC.meet("rezkov", "kael_profile", "Commander Kael")
    -- Kael's choice, each side confirmed first (playtest, 2026-12-20: the decisions that settle an arc get a second page).
    local kaelPage
    kaelPage = function()
        setCommsMessage('"CWS Meridian -- engines disabled. I\'ll be direct.\n\nI\'m Commander Kael, Concord Intelligence. I\'ve been monitoring traffic out of Dustmote for three months. I have comms intercepts, cargo manifests, ship registrations -- yours is in the file. So is Rezkov\'s.\n\nYou have a choice. Stand down and let us proceed to Concord space. The Concord will remember that you cooperated, and Rezkov will take the fall. Or wipe the data and run -- but know this won\'t be the last time you see me."')
        addCommsReply("Let the Concord go.", function(s2, t2)
            log("[RZKOV] kael-comms: 'Let the Concord go' clicked")
            ARC.confirm("Kael takes the file to Concord space and Rezkov takes the fall. The Concord will think better of "
                .. "you; the Independents never will. The job for Rezkov ends here.", "Yes, let them go.", function(s3, t3)
                log("[RZKOV] kael-comms: let go confirmed")
                RT.addReputation("Independent", -1000, "Rezkov Arc: cooperated with Concord against Rezkov")
                RT.addReputation("Concord", 500, "Rezkov Arc: cooperated with Concord investigator")
                ARC.log("[Rezkov Arc] Done. Concord proceeds with investigation.", "#FF8080")
                RT.flag("kael_alive", true)
                RT.flag("rezkov_arc_done", "concord_won")
                if RT.valid(st.meridian) then
                    st.meridian:setFaction("Concord")
                    st.meridian:setImpulseMaxSpeed(500):orderFlyTowards(-21000, -27000)
                end
                setCommsMessage('"Wise. The Concord will remember.\n\nMeridian out."')
                MISSIONS.phase("rezkov", "done")
            end, kaelPage)
        end)
        addCommsReply("Wipe the data.", function(s2, t2)
            log("[RZKOV] kael-comms: 'Wipe the data' clicked")
            ARC.confirm("Wiping Kael's file protects Rezkov, and the Concord will hold it against you, hard. Kael "
                .. "won't forget it either.", "Yes, wipe the data.", function(s3, t3)
                log("[RZKOV] kael-comms: wipe confirmed")
                RT.addReputation("Concord", -1000, "Rezkov Arc: wiped Concord investigation data")
                ARC.log("[Rezkov Arc] Data wiped. Let Thresh know at Dustmote Salvage (grid " .. JOBS.gridRef(104000, -36000) .. ").", "#FFCC80")
                RT.flag("kael_alive", true)
                RT.flag("rezkov_m3_data", true)
                RT.setObjective("Report to Thresh", true)
                if RT.valid(st.meridian) then
                    st.meridian:setFaction("Independent")
                    st.meridian:orderIdle()
                end
                MISSIONS.phase("rezkov", "m3_deliver")
                setCommsMessage('"Take it then.\n\nUntil we meet again, Magpie."')
                addCommsReply("We like our odds, Kael.", function(s4, t4)
                    log("[RZKOV] kael-comms: 'We like our odds Kael' clicked")
                    setCommsMessage('"Meridian out."')
                    ARC.log("[Rezkov Arc] Report the data wipe to Thresh at Dustmote Salvage.", "#FFCC80")
                end)
            end, kaelPage)
        end)
    end
    st.meridian:setCommsScript(""):setCommsFunction(_safeComms(function(src, tgt)
        log(string.format("[RZKOV] kael-comms opened: src=%s tgt_valid=%s faction=%s",
            tostring(src and src:getCallSign()), tostring(RT.valid(tgt)),
            tostring(RT.valid(tgt) and tgt:getFaction())))
        kaelPage()
    end))
    ARC.log("[CWS Meridian] Docked. Hail Commander Kael.", "#FFCC80")
end

-- ── Station hooks ─────────────────────────────────────────────────────────

local function _dustmoteHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    local phase = MISSIONS.phaseOf("rezkov")
    local st = MISSIONS.stateOf("rezkov")

    -- M1 hook phase: The Fixer makes contact
    if phase == "hook" and not RT.flag("rezkov_declined") then
        addCommsReply("Heard you were looking for an independent operator.", function(s2, t2)
            ARC.meet("rezkov", "thresh_profile", "Thresh")
            setCommsMessage('"Word travels in the Drift, and your name has been mentioned. My name\'s Thresh and I\'m looking for a crew that can take on serious work and keep quiet about it.\n\nInterested in hearing more?"')
            addCommsReply("Sure, what\'s the job?", function(s3, t3)
                setCommsMessage('"My associate likes to meet people in person. Doesn\'t do business through go-betweens. If you are interested, he has arranged a meeting.\n\nHead out at bearing 15. You\'ll hit a nebula cloud. You\'ll find what you are looking for there.\n\nMind what you say when you get there. He remembers everything."')
                addCommsReply("We\'ll head out.", function(s4, t4)
                    ARC.log("[Navigation] Bearing 15. Nebula field. Find the contact.", "#A0C0FF")
                    RT.setObjective("Find the waypoint", true)
                    RT.flag("rezkov_hook", true)
                    MISSIONS.phase("rezkov", "m1_navigate")
                    setCommsMessage('"Good. He will be expecting you."\n\nThresh turns back to work.')
                end)
                addCommsReply("Not right now.", function(s4, t4)
                    setCommsMessage('"The offer stays open. I\'m usually around Dustmote."')
                    addCommsReply("Back", function() setCommsMessage("Thresh nods.") end)
                end)
            end)
            addCommsReply("Not interested.", function(s3, t3)
                setCommsMessage('"Suit yourself."')
                addCommsReply("Back", function()
                    RT.flag("rezkov_declined", "player_declined")
                    setCommsMessage("Thresh shrugs and goes back to work.")
                end)
            end)
        end)
        return
    end

    -- M2 delivery: bring data card to Thresh
    if phase == "m2_deliver" then
        addCommsReply("Delivery for Thresh.", function(s2, t2)
            setCommsMessage('"Thresh takes the card and pockets it without looking at it.\n\n"Good. Payment\'s being arranged--"\n\nHis comm unit chirps. He glances at it, expression unreadable.\n\n"Urgent call. Give me a moment. Don\'t go anywhere."')
            addCommsReply("Sure.", function(s3, t3)
                RT.addCredits(600, "Rezkov Arc M2: data delivery")
                ARC.log("[Rezkov Arc] M2 complete. 600cr received. Rezkov's station has gone dark.", "#80FF80")
                RT.flag("rezkov_m2_done", true)
                if st then _despawnWaypoint(st) end
                MISSIONS.phase("rezkov", "m3_active")
                setCommsMessage('"Thresh comes back. His jaw is set.\n\n"We have a problem.\n\nThe Concord had a monitoring ship running surveillance on Dustmote. They have traffic logs, comms intercepts -- yours and mine both. That ship, the CWS Meridian, is burning for Concord space right now. If she makes it there we\'re all humped.\n\nWe need to board her and wipe that data before she gets there. No credits for this one -- you\'re doing it to keep yourself out of a Concord cell as much as anything.\n\nShe was spotted at grid ' .. JOBS.gridRef(_MX, _MY) .. ', headed toward Concord Station Arbiter. Move fast."')
                addCommsReply("We\'re on it.", function(s4, t4)
                    RT.flag("rezkov_m3_accepted", true)
                    ARC.log("[Rezkov Arc] M3: Intercept CWS Meridian. Last spotted at grid " .. JOBS.gridRef(_MX, _MY) .. ", burning for the Arbiter Line. Disable and board before she gets there.", "#A0C0FF")
                    RT.setObjective("Board CWS Meridian", true)
                    setCommsMessage("Thresh disappears into the back.")
                end)
                addCommsReply("Not right now.", function(s4, t4)
                    setCommsMessage('"She\'s not waiting. The offer closes when that ship hits Concord space."')
                    addCommsReply("Back", function() setCommsMessage("Thresh shrugs.") end)
                end)
            end)
        end)
        return
    end

    -- M3 re-offer: shown on re-hail if crew said "not right now" after M2 delivery
    if phase == "m3_active" and RT.flag("rezkov_m2_done") and not RT.flag("rezkov_m3_accepted") then
        addCommsReply("Thresh -- that Concord ship.", function(s2, t2)
            setCommsMessage('"She\'s still running. Last grid ' .. JOBS.gridRef(_MX, _MY) .. ', headed for Concord Station Arbiter. You need to move."')
            addCommsReply("We\'re on it.", function(s3, t3)
                RT.flag("rezkov_m3_accepted", true)
                ARC.log("[Rezkov Arc] M3: Intercept CWS Meridian before she reaches the Arbiter Line. Disable and board.", "#A0C0FF")
                RT.setObjective("Board CWS Meridian", true)
                setCommsMessage('"Move."\n\nThresh disappears into the back.')
            end)
            addCommsReply("Not yet.", function(s3, t3)
                setCommsMessage('"Clock\'s running."')
                addCommsReply("Back", function() setCommsMessage("Thresh nods.") end)
            end)
        end)
        return
    end

    -- M3 report: tell Thresh the Meridian data was wiped
    if phase == "m3_deliver" and RT.flag("rezkov_m3_data") and not RT.flag("rezkov_arc_done") then
        addCommsReply("Thresh -- the Meridian data is wiped.", function(s2, t2)
            RT.addReputation("Independent", 200, "Rezkov Arc: reported Meridian data wipe to Thresh")
            ARC.log("[Rezkov Arc] Mission complete.", "#80FF80")
            RT.flag("rezkov_arc_done", "data_delivered")
            MISSIONS.phase("rezkov", "done")
            setCommsMessage('"We barely got out of that. Concord space is going to be tough to navigate for a while. I\'m going to lay low and I suggest you do the same. But you\'ve proved yourself, more work is headed your way. Fly safe Magpie."')
        end)
        return
    end
end


-- ── Resolve and cancel ────────────────────────────────────────────────────

function M.resolve(st)
    ARC.log("[Rezkov Arc] Arc complete. Outcome: " .. tostring(RT.flag("rezkov_arc_done")), "#80FF80")
    globalMessage("Rezkov Arc complete.", 8)
    -- Despawn Meridian 90s after arc ends (she may still be flying away on concord_won path)
    RT.after(90, function()
        if RT.valid(st.meridian) then
            RT.cancelKillTracking(st.meridian)
            st.meridian:setCanBeDestroyed(true)
            st.meridian:destroy()
            st.meridian = nil
        end
    end, "rezkov_meridian_despawn")
end

function M.on_cancel(st)
    _despawnWaypoint(st)
    if RT.valid(st.meridian) then
        RT.cancelKillTracking(st.meridian)
        st.meridian:setCanBeDestroyed(true)
        st.meridian:destroy()
        st.meridian = nil
        RT.named["CWS Meridian"] = nil
    end
    RUMORS.removeCategory("REZKOV_HOOK")
end

-- ── GM actions ────────────────────────────────────────────────────────────

local function _gmStateLabel()
    local phase = MISSIONS.phaseOf("rezkov")
    if not phase or phase == "init" then
        return RT.flag("rezkov_declined") and "Declined" or "Waiting"
    elseif phase == "hook" then
        if RT.flag("rezkov_declined") then return "Declined" end
        return "Rumors"
    elseif phase == "m1_navigate"                          then return "Meeting"
    elseif phase == "m2_active" or phase == "m2_deliver"   then return "Hacking"
    elseif phase == "m3_active"                             then return "Intercept"
    elseif phase == "m3_deliver"                            then return "Data Run"
    elseif phase == "done" then
        return "Complete (" .. tostring(RT.flag("rezkov_arc_done")) .. ")"
    end
    return "Unknown (" .. tostring(phase) .. ")"
end

M.gm_state_fn = _gmStateLabel

-- The GM criteria page's "Mission outcome": how it ended (rezkov_arc_done), or declined (the crew
-- turned Thresh down, or the GM's "→ Done: Declined"; "gm_inactivated" is what older saves have).
M.outcome_fn = function()
    local done = RT.flag("rezkov_arc_done")
    if done then return tostring(done) end
    local d = RT.flag("rezkov_declined")
    if d == "player_declined" then return "declined (the crew turned Thresh down)" end
    if d then return "declined (by the GM)" end
    return nil
end

M.gm_flag_prefixes = {"rezkov_", "kael_"}

-- Saved flags this arc owns: every RT.flag name it sets, with what it means (a "*" suffix covers
-- a family of names). M.reads lists other arcs' flags it looks at. check.py and the arc tests
-- reject any flag that is not declared here. See missions_api.md, "Flags".
M.flags = {
    rezkov_hook        = "the crew took Thresh's invitation (hook finished)",
    rezkov_declined    = '"player_declined": the crew turned Thresh down (or the GM\'s "→ Done: Declined"); "gm_inactivated": the GM\'s old "→ Inactive" (older saves). Suppresses the arc; Phase II arcs treat it like a finished arc',
    rezkov_m1_done     = "took the Galen job from Rezkov",
    rezkov_ai_planted  = "the Galen hack finished: Rezkov's AI is in the Concord accounting system (read by the Ledger arc)",
    rezkov_m2_done     = "storage card delivered to Thresh; Rezkov's station has gone dark",
    rezkov_m3_accepted = "agreed to intercept the CWS Meridian",
    rezkov_m3_data     = "the Meridian's data was wiped; report to Thresh pending",
    rezkov_arc_done    = 'outcome: "concord_won" | "data_delivered" | "meridian_destroyed" | "meridian_escaped"',
    kael_alive         = "true unless the Meridian was destroyed (false then); unset before M3 resolves",
    ["rezkov_met_*"]   = "Science DB profile met in this arc (thresh, rezkov, kael), set by ARC.meet",
}

-- GM jumps (see MISSIONS.gmJump): reset the arc to a blank slate, replay the lasting effects of
-- every earlier phase, then enter the target. Reset removes everything this arc spawns or
-- schedules (Rezkov's station and nebula, the Meridian, Galen's hack level, pending timers, cover
-- jobs, hook rumors, the objective), restores the state table and clears rezkov_* / kael_* flags.
-- It cannot undo reputation, credits or Science DB entries already given.
M.gm_reset = function(st, target)
    for _, t in ipairs({"rezkov_hack_msg2", "rezkov_meridian_hail", "rezkov_meridian_hail_retry",
                        "rezkov_meridian_despawn"}) do
        RT.cancelTimer(t)
    end
    -- Galen's frontshield hack level must go back to 0, or m2_active would complete instantly.
    local galen = st.galen
    if not RT.valid(galen) then
        for _, obj in ipairs(getObjectsInRadius(-75000, -52000, 3000)) do
            if isObjectType(obj, "SpaceStation") then galen = obj; break end
        end
    end
    if RT.valid(galen) then pcall(function() galen:setSystemHackedLevel("frontshield", 0) end) end
    _despawnWaypoint(st)
    if RT.valid(st.meridian) then
        RT.cancelKillTracking(st.meridian)
        st.meridian:setCanBeDestroyed(true)
        st.meridian:destroy()
    end
    RT.named["CWS Meridian"] = nil
    ARC.resetState(M, st)
    JOBS.removeCategory("REZKOV_COVER")
    RUMORS.removeCategory("REZKOV_HOOK")
    RT.clearObjective("main")   -- only this arc's line; other arcs' objectives stay
    MISSIONS.gmClearFlags("rezkov")
end

-- Lasting effects of having FINISHED each phase (replayed in order by a jump to a later phase).
-- Phase ENTER code still runs for the target itself.
M.completed = {
    hook        = function(st) RT.flag("rezkov_hook", true);   ARC.meet("rezkov", "thresh_profile", "Thresh") end,
    m1_navigate = function(st) RT.flag("rezkov_m1_done", true); ARC.meet("rezkov", "rezkov_profile", "Orlan Rezkov") end,
    m2_active   = function(st) st.hack_done = true; RT.flag("rezkov_ai_planted", true) end,
    m2_deliver  = function(st)
        RT.flag("rezkov_m2_done", true)
        _despawnWaypoint(st)                      -- "Rezkov's station has gone dark"
    end,
    m3_active   = function(st)                    -- the crew met Kael aboard the Meridian
        RT.flag("rezkov_m3_accepted", true)
        ARC.meet("rezkov", "kael_profile", "Commander Kael")
    end,
}

local _jump = ARC.jumper("rezkov")

-- An end state: outcome flags, whether Kael lived, and whether the crew met her (skip the
-- m3_active effects otherwise: no Kael record). Reputation and credits are NOT applied.
local function _done(outcome, kael_alive, met_kael, extra)
    return _jump("done", function(st)
        RT.flag("rezkov_m3_accepted", true)
        for k, v in pairs(extra or {}) do RT.flag(k, v) end
        RT.flag("rezkov_arc_done", outcome)
        RT.flag("kael_alive", kael_alive)
    end, met_kael and {} or {skip = {m3_active = true}})
end

-- GM "→" buttons (labels max 18 chars). Each jumps from any state with the full context.
-- Rumors and Declined both land in the hook phase: which one is current depends on rezkov_declined.
local function _hookCurrent(declined)
    return function()
        return MISSIONS.statusOf("rezkov") == "active" and MISSIONS.phaseOf("rezkov") == "hook"
            and (RT.flag("rezkov_declined") ~= nil) == declined
    end
end

M.gm_states = {
    {key = "rumors",    label = "→ Rumors",    fn = _jump("hook"), current = _hookCurrent(false)},
    {key = "meeting",   label = "→ Meeting",   fn = _jump("m1_navigate")},
    {key = "hacking",   label = "→ Hacking",   fn = _jump("m2_active")},
    {key = "cardrun",   label = "→ Card run",  fn = _jump("m2_deliver", function(st)
        _spawnWaypoint(st)                         -- Rezkov's station is still up until the card is delivered
        _spawnHackTerminal(st)
        RT.setObjective("Card to Thresh", true)
    end)},
    {key = "intercept", label = "→ Intercept", fn = _jump("m3_active", function()
        RT.flag("rezkov_m3_accepted", true)
    end)},
    {key = "datarun",   label = "→ Data run",  fn = _jump("m3_deliver", function()
        RT.flag("rezkov_m3_data", true)
        RT.flag("kael_alive", true)
        RT.setObjective("Report to Thresh", true)
    end)},
    -- End states: the four real outcomes (see the header for what each means).
    {key = "done_concord",   label = "→ Done: Concord",   fn = _done("concord_won", true, true), outcome = "concord_won"},
    {key = "done_data",      label = "→ Done: Data",      fn = _done("data_delivered", true, true, {rezkov_m3_data = true}), outcome = "data_delivered"},
    {key = "done_destroyed", label = "→ Done: Destroyed", fn = _done("meridian_destroyed", false, false), outcome = "meridian_destroyed"},
    {key = "done_escaped",   label = "→ Done: Escaped",   fn = _done("meridian_escaped", true, false), outcome = "meridian_escaped"},
    -- Declined: as if the crew had told Thresh "Not interested" (parked in the hook, the flag set: no
    -- hook rumors, no trigger; Phase II arcs treat it like a finished arc).
    {key = "done_declined",  label = "→ Done: Declined",  fn = _jump("hook", function()
        RT.flag("rezkov_declined", "player_declined")
    end), current = _hookCurrent(true)},
}

-- State-specific helpers: only shown in the phase they apply to.
M.gm_actions = {
    {label = "Complete hack", phases = {"m2_active"},
     fn = function(st)
        if not st.hack_done and RT.valid(st.galen) then
            st.galen:setSystemHackedLevel("frontshield", 1.0)
        end
    end},
    -- Travel shortcuts for playtesting (the arc ship to 5U from where the phase sends it).
    ARC.travel("Dustmote", {"hook", "m2_deliver", "m3_deliver"}, "Dustmote Salvage"),
    ARC.travel("Rezkov", {"m1_navigate"}, function(st) return st.waypoint end),
    ARC.travel("Galen", {"m2_active"}, "Concord Waypoint Galen"),
    ARC.travel("Meridian", {"m3_active"}, function(st) return st.meridian end),
    {label = "Disable Meridian", phases = {"m3_active"},
     fn = function(st)
        if RT.valid(st.meridian) then
            local ok, hmax = pcall(function() return st.meridian:getHullMax() end)
            if ok and hmax then st.meridian:setHull(hmax * 0.1) end
        end
    end},
}

-- ── Phases ─────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook("Dustmote Salvage", _dustmoteHook)

        -- Route to the appropriate phase based on saved flags
        ARC.route("rezkov", {
            {"rezkov_arc_done", "done"},
            {"rezkov_m3_data", "m3_deliver"},
            {"rezkov_m3_accepted", "m3_active"},
            {"rezkov_m2_done", "m3_active"},
            {"rezkov_m1_done", "m2_active"},
            {"rezkov_hook", "m1_navigate"},
        }, "hook")
    end,
}

-- Lifecycle seeds (loaded while the arc waits for its trigger). Priority 2 (seed tier): vague,
-- never naming Rezkov or the contact. Mixed into the normal rumor rotation.
local _SEED_RUMORS = {
    "I heard there's a station that appears and disappears somewhere around Dustmote. Sensors catch it for a minute, then nothing.",
    "Dustmote's yard crews keep a ship's worth of berth empty. Nobody says who for.",
    "Somebody's been paying cash for sensor logs of the nebula past Dustmote. No questions, no receipts.",
    "A Concord officer went into the nebula off Dustmote last month and filed no flight plan. Nobody's said he came back.",
    "There's a salvage run out of Dustmote that pays three times the going rate. The catch is you never get told what you're carrying.",
    "Dustmote's got a regular who tips well and never gives a name. Keeps asking who's flying independent these days.",
    "If a stranger offers you a quiet job near Dustmote, know a good hacker first.",
    "There's a ship out by Dustmote that Concord pretends not to see. Everyone else sees it fine.",
}

function M.on_load(st)
    RUMORS.removeCategory("REZKOV_SEED")   -- idempotent
    for _, text in ipairs(_SEED_RUMORS) do
        RUMORS.add({text = text, priority = 2, category = "REZKOV_SEED"})
    end
end

function M.on_unload(st)
    RUMORS.removeCategory("REZKOV_SEED")
end

M.phases.hook = {
    no_skip = true,
    enter = function(st)
        if RT.flag("rezkov_declined") then return end
        RUMORS.add({text = "Heard there is a contact at Dustmote Salvage asking for independent crews. Someone with money, looking for a discreet run.", priority = 5, category = "REZKOV_HOOK"})
        RUMORS.add({text = "Word is someone has been spreading credits around Dustmote Salvage. Looking for a crew that knows how to keep quiet.", priority = 5, category = "REZKOV_HOOK"})
        RUMORS.add({text = "If you haven\'t been to Dustmote lately, there might be work. Someone there is looking for independent operators.", priority = 5, category = "REZKOV_HOOK"})
    end,
    exit = function(st)
        RUMORS.removeCategory("REZKOV_HOOK")
    end,
}

M.phases.m1_navigate = {
    no_skip = true,
    enter = function(st)
        RUMORS.removeCategory("REZKOV_HOOK")
        _spawnWaypoint(st)
        ARC.log("[Navigation] Bearing 15. Nebula field. Find the contact.", "#A0C0FF")
        RT.setObjective("Find the waypoint", true)
    end,
}

-- M2 cover jobs. Rezkov: "Pick up some jobs along the way to get you closer." While the
-- crew is on the Galen hack, the arc watches for them docking at one of the stations on the
-- way. When they do, an ordinary-looking delivery to Concord Waypoint Galen is added to THAT
-- station's board only (ensure = true: it is on the board when they open "Any work?"). It is
-- deliberately not special: no tag, normal rewards, nothing that says "story". Just a lucky
-- break. One per station per session.
local _COVER_JOBS = {
    ["Halcyon Rest"]            = {cargo = "ration crates",           reward = 100, brief = "Galen's galley keeps running short. Nobody wants the long haul out to the Arbiter Line, so the pay's decent."},
    ["Port Vesper"]             = {cargo = "replacement relay cores", reward =  85, brief = "Galen's comms array has been dropping packets for a month. Concord won't pay for the parts, a private buyer will."},
    ["Calder's Reach"]          = {cargo = "spare filter units",      reward =  75, brief = "Galen's air scrubbers are due. Small station, small order, steady money."},
    ["Concord Station Arbiter"] = {cargo = "sealed legal pouches",    reward =  65, brief = "Arbiter's clerks send paper to Galen by hand. They don't trust the net with it."},
}

local function _addCoverJob(cs)
    local j = _COVER_JOBS[cs]
    JOBS.inject({
        category = "REZKOV_COVER", priority = 3, ensure = true, origin = cs,
        record = function(station)
            return JOBS.build("delivery", {
                id = "rezkov_cover_" .. station, origin = station, dest = "Concord Waypoint Galen",
                cargo = j.cargo, reward = j.reward, brief = j.brief,
            })
        end,
    })
end

-- Called from m2_active.update: when a player ship is docked at a cover station that has not
-- had its job yet, add that station's job. getDockedWith() returns false when undocked.
local function _watchCoverDocks(st)
    st.cover_given = st.cover_given or {}
    for _, p in ipairs({ARC.player()}) do   -- the arc ship only
        if RT.valid(p) then
            local d = p:getDockedWith()
            if d and RT.valid(d) then
                local cs = d:getCallSign()
                if _COVER_JOBS[cs] and not st.cover_given[cs] then
                    st.cover_given[cs] = true
                    _addCoverJob(cs)
                end
            end
        end
    end
end

M.phases.m2_active = {
    no_skip = true,
    exit = function(st)
        JOBS.removeCategory("REZKOV_COVER")
    end,
    enter = function(st)
        st.hack_done = false
        st.cover_given = {}
        JOBS.removeCategory("REZKOV_COVER")   -- idempotent for GM re-entry
        _spawnWaypoint(st)
        _spawnHackTerminal(st)
        RT.setObjective("Hack Waypoint Galen", true)
    end,

    update = function(st, delta, now)
        _checkHack(st, now)
        _watchCoverDocks(st)
    end,
}

M.phases.m2_deliver = {
    no_skip = true,
    -- The Dustmote hook handles the delivery interaction.
    -- This phase persists until the hook fires _despawnWaypoint and transitions to m3_active.
}

M.phases.m3_active = {
    no_skip = true,
    enter = function(st)
        -- Spawn Meridian immediately — she's already burning whether the crew accepts or not
        _spawnMeridian(st)
        if RT.flag("rezkov_m3_accepted") then
            RT.setObjective("Board CWS Meridian", true)
        end
    end,

    update = function(st, delta, now)
        if RT.flag("rezkov_arc_done") then return end

        -- Meridian destroyed before boarding
        if st.meridian and not RT.valid(st.meridian) and not st.m3_disabled then
            RT.addReputation("Concord", -1000, "Rezkov Arc: destroyed Concord investigation vessel")
            RT.addReputation("Independent", 200, "Rezkov Arc: destroyed Concord investigation vessel")
            ARC.log("[Rezkov Arc] CWS Meridian destroyed. All data lost.", "#FF8080")
            RT.flag("kael_alive", false)
            RT.flag("rezkov_arc_done", "meridian_destroyed")
            MISSIONS.phase("rezkov", "done")
            return
        end

        -- Meridian reached Concord Station Arbiter — data delivered to Concord
        if RT.valid(st.meridian) and not st.m3_disabled then
            local mx, my = st.meridian:getPosition()
            local dx, dy = mx - (-21000), my - (-27000)
            if dx * dx + dy * dy < 10000 * 10000 then
                RT.addReputation("Concord", -1000, "Rezkov Arc: Concord investigation data reached Concord space")
                RT.addReputation("Independent", -500, "Rezkov Arc: Concord investigation completed, Rezkov network compromised")
                ARC.log("[Rezkov Arc] CWS Meridian reached the Arbiter Line. Data delivered to Concord.", "#FF8080")
                RT.flag("kael_alive", true)
                RT.flag("rezkov_arc_done", "meridian_escaped")
                MISSIONS.phase("rezkov", "done")
                return
            end
        end

        if not RT.flag("rezkov_m3_accepted") then return end

        -- Switch Meridian to hostile faction when player closes to weapons range (~5U).
        -- While Concord she is neutral and ignores all traffic; Concord Hostile makes her targetable.
        if not st.m3_hostile and not st.m3_disabled and RT.valid(st.meridian) then
            local mx, my = st.meridian:getPosition()
            for _, p in ipairs({ARC.player()}) do   -- the arc ship only
                if RT.valid(p) then
                    local px, py = p:getPosition()
                    local dx, dy = px - mx, py - my
                    if dx * dx + dy * dy < 5000 * 5000 then
                        st.m3_hostile = true
                        st.meridian:setFaction("Concord Hostile")
                        st.meridian:setCommsScript(""):setCommsFunction(_safeComms(function(src, tgt)
                            setCommsMessage('"CWS Meridian. We have your ship on record — registration, manifests, comms intercepts going back three months. Stand down and let us proceed.\n\nCooperate now and the Concord will remember that when it matters. Fight us and we file everything. Let\'s make a deal before this gets worse for everyone."')
                            addCommsReply("Not happening.", function()
                                setCommsMessage('"Your choice. The charges will be waiting when you dock anywhere in Concord space."')
                            end)
                        end))
                        log("[RZKOV] Meridian switched to Concord Hostile — player within 5U")
                        break
                    end
                end
            end
        end

        _checkMeridianDisabled(st)

        if st.m3_disabled and not st.m3_boarded and RT.valid(st.meridian) then
            for _, p in ipairs({ARC.player()}) do   -- the arc ship only
                if RT.valid(p) and p:isDocked(st.meridian) then
                    log(string.format("[RZKOV] docking detected: player=%s — calling _setupKaelComms", p:getCallSign()))
                    _setupKaelComms(st)
                    break
                end
            end
        end
    end,
}

M.phases.m3_deliver = {
    no_skip = true,
    -- Dustmote hook handles the data delivery interaction.
}

-- Achievements (the arc defines its own; stats.lua knows nothing about arcs).
if ACH and ACH.define then
    ACH.define{id = "fixers_friend", name = "The Fixer's Friend", category = "story", hidden = true,
        desc = "Finish the Rezkov arc.",
        check = function(s) return s.arcs.rezkov ~= nil and (s.arcs.rezkov.completed or 0) > 0 end}
end

-- ── Mission Briefings (Science DB): what the crew was told, one per job ───────
ARC.briefing("rezkov_brief_meeting", {
    want  = function() return RT.flag("rezkov_hook") end,
    title = "Rezkov: the meeting",
    kv    = {["Contact"] = "Thresh, Dustmote Salvage", ["Where"] = "Bearing 15 from Dustmote"},
    text  = function() return table.concat({
        "THE INVITATION",
        "Thresh at Dustmote Salvage passed on an invitation: someone wants to meet an independent crew in person, for serious work.",
        "",
        "WHERE",
        "Head out from Dustmote at bearing 15 until you hit a nebula cloud, around grid " .. JOBS.gridRef(_RWX, _RWY) .. ". There is a station inside.",
        "",
        "WHAT TO EXPECT",
        "The station only talks to a ship that docks with it.",
    }, "\n") end,
})
ARC.briefing("rezkov_brief_galen", {
    want  = function() return RT.flag("rezkov_m1_done") end,
    title = "Rezkov: Waypoint Galen",
    kv    = {["Client"] = "Orlan Rezkov", ["Target"] = "Concord Waypoint Galen", ["Pay"] = "600 cr"},
    text  = function() return table.concat({
        "THE JOB",
        "Orlan Rezkov wants Concord Waypoint Galen's traffic log: ninety days of docking records. He needs to know whether someone in his organization is talking.",
        "",
        "WHERE",
        "Concord Waypoint Galen, a small Concord checkpoint on the Arbiter Line, grid " .. JOBS.gridRef(-75000, -52000) .. ".",
        "",
        "HOW",
        "Hack the station's front shield generator until Relay's hacking screen shows it 100% hacked: two successful hacks in a row, before the first one fades. The log downloads to a storage card.",
        "",
        "COVER",
        "Don't make it look suspicious. Pick up jobs along the way that take you towards Galen.",
        "",
        "THEN",
        "Bring the card to Thresh at Dustmote Salvage, grid " .. JOBS.gridRef(104000, -36000) .. ". 600 credits on delivery.",
    }, "\n") end,
})
ARC.briefing("rezkov_brief_meridian", {
    want  = function() return RT.flag("rezkov_m3_accepted") end,
    title = "Rezkov: CWS Meridian",
    kv    = {["Target"] = "CWS Meridian", ["Pay"] = "None", ["Deadline"] = "Before she reaches Arbiter"},
    text  = function() return table.concat({
        "THE PROBLEM",
        "A Concord monitoring ship, the CWS Meridian, ran surveillance on Dustmote. It has traffic logs and comms intercepts on Thresh, on Rezkov and on you, and it is burning for Concord space.",
        "",
        "WHERE",
        "Last spotted at grid " .. JOBS.gridRef(_MX, _MY) .. ", headed for Concord Station Arbiter, grid " .. JOBS.gridRef(-21000, -27000) .. ".",
        "",
        "THE JOB",
        "Disable her and board her before she gets there, and wipe the data. Badly damaged (hull or impulse engines), she will give up; then close within 1U and dock. If she gets within 10U of Arbiter, she is gone.",
        "",
        "PAY",
        "None. You're doing it to keep yourselves out of a Concord cell.",
    }, "\n") end,
})

MISSIONS.register(M)
