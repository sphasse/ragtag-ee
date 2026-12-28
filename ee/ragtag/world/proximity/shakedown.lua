-- ee/ragtag/world/proximity/shakedown.lua
-- Part of the proximity plugin (world/proximity.lua, which loads it): what a Concord patrol says when it stops a
-- ship (the shake-down): stall replies, threats, the outcome by standing, the fine.
-- Public: PROX.shakedownComms(group), the comms function a shake-down patrol is given.
-- Split out of proximity.lua 2026-12-17 (architecture plan item 5).

PROX = PROX or {}

local _STALL_RESPONSES = {
    "Copy that. Initiating compliance procedures... still initiating.",
    "Transponder's been glitching since the last jump. Tech filed a ticket. We're in the queue.",
    "One moment, I need to find the manifest. It's definitely on this ship.",
    "Our compliance officer is currently indisposed. This may take a moment.",
    "We just did an inspection two sectors back. They gave us a sticker and everything.",
    "Could you repeat that? Our comms filter flagged your signal as potential spam.",
    "We're flagged as a pre-Compact heritage registry. Different documentation requirements. Very old forms.",
    "The captain is on a call with Concord Command right now. Can we reschedule?",
    "We switched cargo management systems last port and the data migration isn't quite done.",
    "Our cargo hold is sealed under a separate Concord court order. We'd need a counter-order to open it.",
    "Per regulation 7-Delta, we require that inspection request in writing before we can proceed.",
    "We're carrying live animals. The documentation is extensive and emotionally complex.",
    "According to the Compact of -- [static] -- section -- [static] -- we have the right to -- [static].",
    "Oh, is THIS the Concord checkpoint? We thought this was the scenic bypass.",
    "Your scanner might be miscalibrated. Our readings look fine from here. Have you tried restarting it?",
    "We're actually undercover. Can't say more than that. You understand.",
    "The manifest says 'miscellaneous.' What additional information do you require?",
    "We're running a little behind -- medical cargo. Medical-adjacent. It's for a doctor. A friend of a doctor.",
    "One moment -- our ship's lawyer is currently waking up.",
    "We have no idea what's in those containers either, honestly. That's what the inspection will tell us both.",
    "We're observing a registered religious fast that prohibits stopping between jumps. We can schedule something for next week.",
    "We were already inspected by a patrol called the Quiet Authority forty minutes ago. Can you check with them?",
    "Copy that. We're pulling over right now. Our pilot is just finishing a very important sandwich.",
    "Ah yes, the inspection. We've been expecting you. Please hold while we absolutely do not panic.",
    "Have you considered that perhaps YOUR ship is the one that needs inspecting?",
    "Our entire crew is currently testifying in an unrelated matter via remote link. We'll be right with you.",
    "We're under a non-disclosure agreement regarding the nature of this cargo. Ironically, it's with Concord.",
    "The hold is sealed. The seals are certified. The certifications are filed. The filing office is closed. It's a whole thing.",
    "Understood. We are cooperating fully. This is what full cooperation looks like.",
    "I'm going to be completely transparent with you -- and that's going to take some time.",
}


local _THREAT_MSGS = {
    "Prepare to have your ship remnants brought into custody.",
    "Your vessel is flagged for seizure. Resistance will be noted.",
    "Non-compliance logged. This stop is now a detention.",
    "Final notice. After this transmission, we are authorized to use force.",
    "Your cooperation window has closed. Stand by for boarding — or don't.",
    "Your standing is confirmed hostile. Weapons free.",
    "We've been waiting for you. This stop wasn't random.",
}

-- What a patrol says as it turns hostile (here, and when an ignored stop times out: proximity.lua's watchdog).
PROX.HOSTILE_LINES = {
    "Standby for disassembly.",
    "Your hull has been reclassified as scrap.",
    "Prepare for unscheduled decommissioning.",
    "You've been designated a navigation hazard.",
    "Your flight plan has been permanently cancelled.",
    "Transmitting termination order now.",
}
local _HOSTILE_LINES = PROX.HOSTILE_LINES

function PROX.shakedownComms(group)
    return function(src, tgt)
        if group.shakedown_done then
            if group.shakedown_hostile then
                setCommsMessage('"Concord Hostile. Your vessel is under arrest."')
            else
                setCommsMessage('"Move along."')
            end
            return
        end

        -- The patrol talks only to the ship it is stopping, and judges it by its own standing.
        local player = PROX.groupTarget(group)
        if not player or RT.playerShip(src) ~= player then
            setCommsMessage('"This stop is not about you. Keep clear and keep moving."')
            return
        end
        -- The stopped ship's Relay opened the channel — reset the 60-second compliance timer.
        group.last_comms_activity = getScenarioTime()
        local rep    = RT.concordSees(player)   -- a fake transponder code reads as clean
        local fine   = 100
        group._stall_count = group._stall_count or 0

        local function doGoHostile()
            group.shakedown_done    = true
            group.shakedown_hostile = true
            RT.addReputation("Concord", -150, "escalated Concord inspection to hostile", player)
            player:addToShipLog("[Concord] Inspection escalated. Patrol is hostile.", "#FF4444")
            if player then
                for _, s in ipairs(group.ships) do
                    if RT.valid(s) then
                        s:setCommsScript(""):setCommsFunction(function(src2, tgt2)
                            setCommsMessage('"Concord Hostile. Your vessel is under arrest."')
                        end)
                        s:setFaction("Concord Hostile")
                        RT.orderAttack(s, player)
                    end
                end
            end
        end

        local function doThreat(after_fn)
            setCommsMessage('"' .. _THREAT_MSGS[math.random(#_THREAT_MSGS)] .. '"')
            addCommsReply("[Acknowledge.]", function(s3, t3)
                after_fn()
                setCommsMessage("The channel closes.")
            end)
        end

        local function doOutcome()
            if rep >= 500 then
                group.shakedown_done    = true
                group.shakedown_hostile = false
                setCommsMessage('"' .. src:getCallSign() .. ' — your record precedes you. The Concord values operators who keep their word. Safe travels."')
                addCommsReply("Acknowledged.", function() setCommsMessage("The channel closes.") end)

            elseif rep >= 200 then
                group.shakedown_done    = true
                group.shakedown_hostile = false
                setCommsMessage('"Records are clean. Carry on."')
                addCommsReply("Acknowledged.", function() setCommsMessage("The channel closes.") end)

            elseif rep >= 0 then
                group.shakedown_done    = true
                group.shakedown_hostile = false
                setCommsMessage('"Nothing flagged. Move along."')
                addCommsReply("Acknowledged.", function() setCommsMessage("The channel closes.") end)

            elseif rep >= -200 then
                setCommsMessage('"Your record raises some flags. Inspection fee: ' .. fine .. ' credits."')
                addCommsReply("Pay the fine (" .. fine .. " cr).", function(s2, t2)
                    if RT.credits(player) < fine then
                        -- Can't pay: the stop is still open (pay later, refuse, or let it time out).
                        setCommsMessage('"Your account doesn\'t cover it. Find the credits or we do this the hard way."')
                        addCommsReply("Refuse to pay.", function(s3, t3) doThreat(doGoHostile) end)
                        return
                    end
                    RT.addCredits(-fine, "Concord inspection fee", player)
                    RT.addReputation("Concord", 100, "paid Concord inspection fee", player)
                    player:addToShipLog("[Concord] Inspection fee: -" .. fine .. "cr. Standing improved.", "#8888FF")
                    group.shakedown_done    = true
                    group.shakedown_hostile = false
                    setCommsMessage('"Fee received. Move along."')
                    addCommsReply("Acknowledged.", function() setCommsMessage("The channel closes.") end)
                end)
                addCommsReply("Refuse to pay.", function(s2, t2)
                    doThreat(doGoHostile)
                end)

            else
                -- rep < -200: no negotiation
                setCommsMessage('"You\'re not welcome in Concord space. ' .. _HOSTILE_LINES[math.random(#_HOSTILE_LINES)] .. '"')
                doGoHostile()
                addCommsReply("[Cut channel.]", function(s2, t2)
                    setCommsMessage("The channel closes.")
                end)
            end
        end

        -- Opening message reflects whether crew has stalled before
        if group._stall_count > 0 then
            setCommsMessage('"Concord patrol. We\'re still waiting on your compliance confirmation."')
        else
            setCommsMessage('"Concord patrol. All stop. Stand by for transponder verification."')
        end

        addCommsReply("Confirmed. Standing by.", function(s2, t2)
            doOutcome()
        end)

        if group._stall_count < 2 then
            addCommsReply(group._stall_count == 0
                    and "One moment — running checks on our end."
                    or  "Still working on it...", function(s2, t2)
                group._stall_count = group._stall_count + 1
                group.last_comms_activity = getScenarioTime()  -- delay option buys another minute
                local line = _STALL_RESPONSES[math.random(#_STALL_RESPONSES)]
                local patience = group._stall_count >= 2
                    and '\n\n[Concord]: "Final warning. Comply immediately."'
                    or  '\n\n[Concord]: "Move it along."'
                setCommsMessage('"' .. line .. '"' .. patience)
                addCommsReply("Confirmed. Standing by.", function(s3, t3)
                    doOutcome()
                end)
                if group._stall_count < 2 then
                    addCommsReply("Still working on it...", function(s3, t3)
                        group._stall_count = group._stall_count + 1
                        group.last_comms_activity = getScenarioTime()  -- each stall buys another minute
                        setCommsMessage('"' .. _STALL_RESPONSES[math.random(#_STALL_RESPONSES)] .. '"'
                            .. '\n\n[Concord]: "Final warning. Comply immediately."')
                        addCommsReply("Confirmed. Standing by.", function(s4, t4)
                            doOutcome()
                        end)
                        addCommsReply("[Cut the channel.]", function(s4, t4)
                            doThreat(doGoHostile)
                        end)
                    end)
                end
                addCommsReply("[Cut the channel.]", function(s3, t3)
                    doThreat(doGoHostile)
                end)
            end)
        end

        addCommsReply("Tell them where to file their inspection.", function(s2, t2)
            doThreat(doGoHostile)
        end)
    end
end
