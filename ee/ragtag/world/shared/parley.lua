-- ee/ragtag/world/shared/parley.lua
-- PARLEY: pirates who talk. A Corsair or Shroud Raider patrol (world/proximity.lua) may stop short and demand a
-- toll before it fights, and in a fight either side may call a halt: a gang that is losing offers to pay its way
-- out, one that is winning offers to leave for a price, and the crew can demand a surrender at any time. A crew
-- that surrenders waits to be taken prisoner or let go. Idea from Frontier Reach (zaibach333, MIT).
--
-- While a gang talks, has made a deal, or has surrendered, its ships fly the "Parley" faction (white flag, at war
-- with nobody: VERSE.setupFactions), so neither side's beams fire by themselves. Shots already in flight are
-- forgiven for PARLEY.GRACE seconds after a halt or a deal; a crew that opens fire after that breaks it, and the
-- gang fights on.
--
-- A toll (PARLEY.TOLL_CHANCE per faction; never from Corsairs once the crew's standing is at -400 or below):
--   approach  the gang flies at the ship it hunts under the white flag and stops PARLEY.STOP_U from it
--   demand    it hails with a toll (PARLEY.tollFor): pay, haggle (once: halved or raised), threaten (odds from
--             MATCH's R: a much stronger crew can talk them down), bluff that the Concord is coming (better odds
--             near a Concord ship or port), call in Blackwater's friendship (Corsairs, standing 200+), or refuse.
--             No answer within PARLEY.ANSWER_SECS (talking resets it), or running PARLEY.RUN_U away: they attack.
--   deal      paid, talked down or befriended: they fly home and are gone (PROX's despawn).
-- In a fight (every Corsair or Shroud Raider patrol):
--   losing    under half its strength (hull and shields): PARLEY.CEASEFIRE_CHANCE that it hails to pay the crew
--             to let it go; the crew takes the money, demands a surrender, or refuses
--   winning   the crew under half its hull, the gang over 60%: it offers to leave for a price
--   hailing the gang mid-fight: demand a surrender (likelier as it is hurt) or pay it to break off
--   a halt lasts PARLEY.HALT_SECS without an answer (talking keeps it, up to PARLEY.HALT_MAX), then they fight on
-- Surrender: the ships stop and wait. Hail one within PARLEY.PRISONER_U to take them prisoner (credits per ship,
-- Concord standing up, Corsair standing down) or let them go (Corsairs remember the mercy). Destroying a ship that
-- surrendered costs standing (Corsairs, Concord).
-- Standing moves only for Corsair gangs (the Shroud Raiders have none) and the Concord.
-- Loaded by core.lua; driven by world/proximity.lua (PARLEY.attach, PARLEY.tick, PARLEY.holds).
-- Test: tests/core/parley.lua.

PARLEY = PARLEY or {}

local U = 1000

PARLEY.FACTION        = "Parley"
PARLEY.TOLL_CHANCE    = {Corsairs = 0.7, ["Shroud Raiders"] = 0.5}
PARLEY.CORSAIR_HUNT   = -400   -- at or below this Corsair standing, Corsair patrols demand nothing
PARLEY.FRIEND_REP     = 200    -- Corsair standing that buys a free pass
PARLEY.STOP_U         = 7      -- a toll gang stops and hails this far from the ship (beyond beam range; the
                               -- engine AI seldom got to 3U, 2026-12-12)
PARLEY.RUN_U          = 12     -- a ship this far from a gang that is demanding has run
PARLEY.ANSWER_SECS    = 45     -- seconds to answer a toll demand
PARLEY.GRACE          = 4      -- seconds of shots in flight forgiven after a halt or a deal
PARLEY.HALT_SECS      = 30     -- a mid-fight halt waits this long for an answer
PARLEY.HALT_MAX       = 90     -- ... and never longer than this, talking or not
PARLEY.HAIL_RETRY     = 3      -- seconds between tries to open a hail (the crew may be busy)
PARLEY.CEASEFIRE_CHANCE = {losing = 0.6, winning = 0.5}
PARLEY.PRISONER_U     = 3
PARLEY.DESPAWN_SECS   = 90     -- a gang that made a deal is gone this long after
PARLEY.TICK           = 0.5
-- Standing changes (Corsair gangs only, except the Concord's).
PARLEY.REP = {paid = 10, mercy = 30, prisoners_corsairs = -20, prisoners_concord = 20, broke_deal = -50,
              broke_halt = -30, killed_surrendered = -100, killed_surrendered_concord = -50}

PARLEY.enabled = (PARLEY.enabled == nil) and true or PARLEY.enabled

local HOLDING = {approach = true, demand = true, deal = true, halt = true, surrender = true}

-- ── Small helpers ────────────────────────────────────────────────────────────
local function _now() return getScenarioTime() end
local function _round5(x) return math.max(5, math.floor(x / 5 + 0.5) * 5) end
local function _clamp(x, lo, hi) return math.max(lo, math.min(hi, x)) end

local function _live(group)
    local out = {}
    for _, s in ipairs(group.ships) do if RT.valid(s) then out[#out + 1] = s end end
    return out
end

local function _target(group) return RT.valid(group.target) and group.target or nil end

local function _leader(group) return _live(group)[1] end

local function _dist(a, b)
    local ax, ay = a:getPosition()
    local bx, by = b:getPosition()
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- The nearest live gang ship to a point (or a ship), and its distance.
local function _nearest(group, who)
    local best, bd = nil, math.huge
    for _, s in ipairs(_live(group)) do
        local d = _dist(s, who)
        if d < bd then best, bd = s, d end
    end
    return best, bd
end

local function _log(group, msg, color)
    local t = _target(group)
    if t then t:addToShipLog(msg, color or "#FFC080") end
end

local POPUP_STATIONS = {"Helms", "Weapons", "Engineering", "Engineering+", "Science", "Relay", "Tactical",
                        "Operations", "AltRelay"}   -- as the Concord shake-down's
local function _popup(group, msg)
    local t = _target(group)
    if not t then return end
    local key = "parley_" .. math.floor(_now() * 10)
    for _, st in ipairs(POPUP_STATIONS) do pcall(function() t:addCustomMessage(st, key .. st, msg) end) end
end

local function _rep(group, who, amount, reason)
    if group.faction == "Corsairs" and amount ~= 0 then RT.addReputation("Corsairs", amount, reason, who) end
end

local function _tier(who) return (JOBS and JOBS.maxTier) and (JOBS.maxTier(who) or 0) or 0 end

local function _name(group)
    local l = _leader(group)
    return l and l:getCallSign() or (group.faction or "The gang")
end

-- Strength left: hull and shields of the live ships over what they had at full.
local function _strengthNow(group)
    local cur = 0
    for _, s in ipairs(_live(group)) do
        cur = cur + (s:getHull() or 0)
        pcall(function()
            for i = 0, (s:getShieldCount() or 0) - 1 do cur = cur + (s:getShieldLevel(i) or 0) end
        end)
    end
    return cur
end

local function _strengthMax(group)
    local m = 0
    for _, s in ipairs(group.ships) do
        if RT.valid(s) then
            m = m + (s:getHullMax() or 0)
            pcall(function()
                for i = 0, (s:getShieldCount() or 0) - 1 do m = m + (s:getShieldMax(i) or 0) end
            end)
        end
    end
    return m
end

-- ── State changes ────────────────────────────────────────────────────────────
local function _setFaction(group, fac)
    for _, s in ipairs(_live(group)) do s:setFaction(fac) end
end

local function _stop(group)
    for _, s in ipairs(_live(group)) do
        s:orderIdle()
        pcall(function() s:commandImpulse(0) end)
    end
end

-- Back to fighting: the gang's own colours, after the ship it hunts.
function PARLEY.fight(group, line)
    local p = group.parley
    p.state, p.since, p.connected = "fight", _now(), true
    p.next_halt_check = _now() + 5
    _setFaction(group, group.faction)
    local t = _target(group)
    for _, s in ipairs(_live(group)) do if t then RT.orderAttack(s, t) end end
    if line then _log(group, "[" .. _name(group) .. '] "' .. line .. '"', "#FF6060") end
    p.strength_max = p.strength_max or _strengthMax(group)
end

-- They go home, and PROX removes them (group.despawn_at).
local function _leave(group)
    local p = group.parley
    p.state, p.since = "deal", _now()
    _setFaction(group, PARLEY.FACTION)
    for _, s in ipairs(_live(group)) do s:orderFlyTowards(group.spawn_x or 0, group.spawn_y or 0) end
    group.despawn_at = _now() + PARLEY.DESPAWN_SECS
end

local function _surrender(group)
    local p = group.parley
    p.state, p.since = "surrender", _now()
    _setFaction(group, PARLEY.FACTION)
    _stop(group)
    _popup(group, string.format("%s: surrendered. They have stopped and are waiting. Hail them within %dU to take them " ..
        "prisoner, or let them go.", _name(group), PARLEY.PRISONER_U))
end

-- Open a hail to the ship (retried by PARLEY.tick until the crew's comms are free).
local function _hail(group)
    local p = group.parley
    p.connected, p.next_hail = false, _now()
end

-- ── The offer prices ─────────────────────────────────────────────────────────
-- A toll: by the ship's job tier and the gang's size.
function PARLEY.tollFor(group, who)
    return _round5((30 + 30 * _tier(who)) * math.max(1, #_live(group)))
end

-- What a losing gang offers to get away: a little less than its toll would have been.
function PARLEY.payoffFor(group, who)
    return _round5((15 + 15 * _tier(who)) * math.max(1, #_live(group)))
end

-- The prisoners' bounty, per ship.
function PARLEY.bountyFor(who) return _round5(20 + 20 * _tier(who)) end

-- ── Odds ─────────────────────────────────────────────────────────────────────
-- The crew's R against the gang as it is now (MATCH), with the ship's Pit skill; 1 without MATCH.
function PARLEY.ratio(group, who)
    if not (MATCH and MATCH.crewPower and MATCH.ratioPowers) then return 1 end
    local powers = {}
    for _, s in ipairs(_live(group)) do
        local ok, tn = pcall(function() return s:getTypeName() end)
        powers[#powers + 1] = {power = MATCH.power(s), name = ok and tn or "?"}
    end
    if #powers == 0 then return math.huge end
    local skill = (PIT and PIT.skill) and PIT.skill(who) or 1
    local R = MATCH.ratioPowers(MATCH.crewPower({who}), powers, skill)
    return R or 1
end

-- Talking them down: about 10% when even, 50% at three times their strength, at most 85%.
function PARLEY.threatOdds(group, who)
    return _clamp(0.1 + 0.2 * (PARLEY.ratio(group, who) - 1), 0.05, 0.85)
end

-- A Concord ship or port within 20U of the ship makes the bluff believable.
function PARLEY.concordNear(who)
    local x, y = who:getPosition()
    for _, o in ipairs(getObjectsInRadius(x, y, 20 * U)) do
        local ok, fac = pcall(function() return o:getFaction() end)
        if ok and (fac == "Concord" or fac == "Concord Hostile" or fac == "Concord Republic") and o ~= who then return true end
    end
    return false
end

function PARLEY.bluffOdds(who) return PARLEY.concordNear(who) and 0.7 or 0.2 end

-- A surrender demand: likelier the more the gang has lost.
function PARLEY.surrenderOdds(group)
    local p = group.parley
    local frac = (p.strength_max and p.strength_max > 0) and (_strengthNow(group) / p.strength_max) or 1
    return _clamp(0.1 + (0.6 - frac) * 1.2, 0.05, 0.85)
end

PARLEY.roll = function(chance) return math.random() < chance end   -- tests replace it

-- ── Attaching a gang ─────────────────────────────────────────────────────────
-- Does this patrol stop for a toll first?
function PARLEY.wantsToll(faction, who)
    if not PARLEY.enabled then return false end
    local chance = PARLEY.TOLL_CHANCE[faction]
    if not chance or chance <= 0 then return false end
    if faction == "Corsairs" and RT.getReputation("Corsairs", who) <= PARLEY.CORSAIR_HUNT then return false end
    return PARLEY.roll(chance)
end

-- Called by PROX for every Corsair or Shroud Raider patrol it spawns (group.faction set). toll: start with a demand
-- (the ships fly over under the white flag); otherwise they attack and may parley mid-fight.
function PARLEY.attach(group, toll)
    group.parley = {state = toll and "approach" or "fight", since = _now(), connected = true, next_tick = 0,
                    toll = nil, haggled = false}
    local p = group.parley
    for _, s in ipairs(_live(group)) do
        s:setCommsScript(""):setCommsFunction(function(src) PARLEY.comms(group, src) end)
        PARLEY._hookHits(group, s)
        RT.onKill(s, function(dead, instigator) PARLEY._onKill(group, dead, instigator) end)
    end
    p.strength_max = _strengthMax(group)
    if toll then
        _setFaction(group, PARLEY.FACTION)
        local t = _target(group)
        if t then
            local tx, ty = t:getPosition()
            for _, s in ipairs(_live(group)) do s:orderFlyTowards(tx, ty) end
        end
    end
end

-- Does PARLEY hold the gang (talking, a deal, a surrender)? PROX leaves its orders alone then.
function PARLEY.holds(group)
    return group.parley ~= nil and HOLDING[group.parley.state] == true
end

-- ── The crew opening fire ────────────────────────────────────────────────────
function PARLEY._hookHits(group, s)
    local function hit(_, instigator)
        if not RT.isPlayer(instigator) then return end
        PARLEY.onCrewFire(group, RT.playerShip(instigator))
    end
    s:onTakingDamage(hit)
    s:onTakingShieldDamage(hit)
end

function PARLEY.onCrewFire(group, who)
    local p = group.parley
    if not p then return end
    local since = _now() - (p.since or 0)
    if p.state == "approach" or p.state == "demand" then
        PARLEY.fight(group, "Shooting first? Your funeral.")
    elseif p.state == "deal" and since > PARLEY.GRACE then
        _rep(group, who, PARLEY.REP.broke_deal, "broke a deal with a Corsair crew")
        group.despawn_at = nil
        PARLEY.fight(group, "Double-cross! You'll regret that.")
    elseif p.state == "halt" and since > PARLEY.GRACE then
        _rep(group, who, PARLEY.REP.broke_halt, "fired under a white flag")
        PARLEY.fight(group, "Shooting under a white flag? Weapons free!")
    end
    -- A surrendered ship fired on fights no more: destroying it is the crime (PARLEY._onKill).
end

function PARLEY._onKill(group, dead, instigator)
    local p = group.parley
    if not (p and p.state == "surrender") then return end
    local who = RT.playerShip(instigator)
    if not who then return end
    _rep(group, who, PARLEY.REP.killed_surrendered, "destroyed a ship that had surrendered")
    RT.addReputation("Concord", PARLEY.REP.killed_surrendered_concord, "destroyed a ship that had surrendered", who)
end

-- ── Every frame (from PROX) ──────────────────────────────────────────────────
function PARLEY.tick(group, now)
    local p = group.parley
    if not p then return end
    now = now or _now()
    if now < (p.next_tick or 0) then return end
    p.next_tick = now + PARLEY.TICK
    local t = _target(group)
    if #_live(group) == 0 then return end

    -- An open hail that has not reached the crew yet.
    if not p.connected and t and now >= (p.next_hail or 0) then
        p.next_hail = now + PARLEY.HAIL_RETRY
        local l = _leader(group)
        local ok, opened = pcall(function() return l:openCommsTo(t) end)
        if ok and opened then p.connected = true end
    end

    if p.state == "approach" then
        if not t then return end
        local s, d = _nearest(group, t)
        if d <= PARLEY.STOP_U * U then
            _stop(group)
            p.state, p.since = "demand", now
            p.toll = PARLEY.tollFor(group, t)
            p.answer_by = now + PARLEY.ANSWER_SECS
            _popup(group, string.format("%s is hailing: they want %d credits to let you pass. Answer on Relay within %d seconds.",
                _name(group), p.toll, PARLEY.ANSWER_SECS))
            _hail(group)
        else
            local tx, ty = t:getPosition()
            for _, sh in ipairs(_live(group)) do sh:orderFlyTowards(tx, ty) end
        end
    elseif p.state == "demand" then
        if not t then return end
        local _, d = _nearest(group, t)
        if d > PARLEY.RUN_U * U then
            PARLEY.fight(group, "Running? You won't get far.")
        elseif now > (p.answer_by or now) then
            PARLEY.fight(group, "No answer? Then we take it out of your hull.")
        end
    elseif p.state == "halt" then
        -- Talking to them (PARLEY.comms) buys time, up to PARLEY.HALT_MAX.
        if now > (p.answer_by or now) or now - p.since > PARLEY.HALT_MAX then
            PARLEY.fight(group, "No answer? Fine. Weapons free!")
        end
    elseif p.state == "fight" then
        PARLEY._checkHalt(group, t, now)
    end
end

-- In a fight: does either side's state call for a halt? Each kind is tried once a fight.
function PARLEY._checkHalt(group, t, now)
    local p = group.parley
    if not (PARLEY.enabled and t) or now < (p.next_halt_check or 0) then return end
    p.next_halt_check = now + 1
    local _, d = _nearest(group, t)
    if d > 8 * U then return end   -- not engaged yet
    local max = p.strength_max or _strengthMax(group)
    local frac = max > 0 and _strengthNow(group) / max or 1
    local hull = t:getHull() / math.max(1, t:getHullMax())
    if not p.tried_losing and frac < 0.5 and frac > 0.1 then
        p.tried_losing = true
        if PARLEY.roll(PARLEY.CEASEFIRE_CHANCE.losing) then PARLEY.halt(group, "losing") end
    elseif not p.tried_winning and hull < 0.5 and frac > 0.6 then
        p.tried_winning = true
        if PARLEY.roll(PARLEY.CEASEFIRE_CHANCE.winning) then PARLEY.halt(group, "winning") end
    end
end

-- A mid-fight halt ("losing": they offer to pay; "winning": they offer to leave for a price).
function PARLEY.halt(group, kind)
    local p = group.parley
    local t = _target(group)
    if not t then return end
    p.state, p.since, p.kind = "halt", _now(), kind
    p.answer_by = _now() + PARLEY.HALT_SECS
    p.offer = (kind == "losing") and PARLEY.payoffFor(group, t) or _round5(PARLEY.tollFor(group, t) * 1.5)
    _setFaction(group, PARLEY.FACTION)
    _stop(group)
    local line = (kind == "losing") and "Enough! Hold your fire! We want to talk terms."
        or "Hold your fire! You're bleeding air, Captain. Let's make a deal."
    _popup(group, string.format('%s: "%s"\nThey have stopped shooting and are hailing you. Answer on Relay, and hold your ' ..
        "own fire, or the ceasefire ends.", _name(group), line))
    _hail(group)
end

-- ── Comms ────────────────────────────────────────────────────────────────────
local function _close(text)
    setCommsMessage(text)
end

local function _q(text) return '"' .. text .. '"' end

-- The comms of every ship in a gang (setCommsFunction): what is on offer depends on the state.
function PARLEY.comms(group, src)
    local p = group.parley
    local who = RT.playerShip(src)
    local t = _target(group)
    if not p or not who then setCommsMessage(_q("Wrong channel.")); return end
    if who ~= t and p.state ~= "surrender" then
        setCommsMessage(_q("This isn't about you. Keep clear."))
        return
    end
    p.connected = true
    if p.state == "demand" then
        p.answer_by = math.max(p.answer_by or 0, _now() + PARLEY.ANSWER_SECS)   -- talking buys time
        PARLEY._demandMenu(group, who)
    elseif p.state == "halt" then
        p.answer_by = math.max(p.answer_by or 0, _now() + PARLEY.HALT_SECS)   -- talking buys time
        PARLEY._haltMenu(group, who)
    elseif p.state == "surrender" then
        PARLEY._surrenderMenu(group, who)
    elseif p.state == "fight" then
        PARLEY._fightMenu(group, who)
    elseif p.state == "deal" then
        setCommsMessage(_q("We had a deal. Don't make us regret it."))
    else
        setCommsMessage(_q("Keep your distance."))
    end
end

local DEMAND_LINES = {
    Corsairs = {"This lane belongs to Blackwater. Passage costs %d credits.",
                "Toll road, friend. %d credits and you fly on in one piece.",
                "Nobody crosses the Gauntlet for free. %d credits, and quick."},
    ["Shroud Raiders"] = {"Out here, you pay or you drift. %d credits.",
                          "Blackwater's rules don't reach the Shroud. Ours do. %d credits.",
                          "Cut your engines. %d credits and we forget we saw you."},
}

function PARLEY._demandMenu(group, who)
    local p = group.parley
    if not p.line then
        local pool = DEMAND_LINES[group.faction] or DEMAND_LINES.Corsairs
        p.line = pool[math.random(#pool)]
    end
    setCommsMessage(_q(string.format(p.line, p.toll)))
    addCommsReply(string.format("Pay the toll (%d cr)", p.toll), function()
        if RT.credits(who) < p.toll then
            setCommsMessage(_q("You don't have it. Find it, or we take it out of your hull."))
            addCommsReply("Back", function() PARLEY._demandMenu(group, who) end)
            return
        end
        RT.addCredits(-p.toll, "toll to " .. _name(group), who)
        _rep(group, who, PARLEY.REP.paid, "paid the Corsair toll")
        _leave(group)
        _close(_q("Pleasure doing business. Fly safe now."))
    end)
    if not p.haggled then
        addCommsReply("Haggle", function()
            p.haggled = true
            if PARLEY.roll(0.5) then
                p.toll = _round5(p.toll / 2)
                setCommsMessage(_q(string.format("Fine. %d, and that's generous.", p.toll)))
            else
                p.toll = _round5(p.toll * 1.5)
                setCommsMessage(_q(string.format("Insulting. Now it's %d.", p.toll)))
            end
            addCommsReply("Back", function() PARLEY._demandMenu(group, who) end)
        end)
    end
    if not p.threatened then
        addCommsReply("Threaten them", function()
            p.threatened = true
            if PARLEY.roll(PARLEY.threatOdds(group, who)) then
                _leave(group)
                _close(_q("Easy! No need for that. We were just leaving."))
            else
                PARLEY.fight(group, "Big words. Let's see your guns back them up.")
                _close(_q("Big words. Let's see your guns back them up."))
            end
        end)
    end
    if not p.bluffed then
        addCommsReply("Bluff: a Concord patrol is on its way", function()
            p.bluffed = true
            if PARLEY.roll(PARLEY.bluffOdds(who)) then
                _leave(group)
                _close(_q("Concord? Not worth it. Another time."))
            else
                PARLEY.fight(group, "Nice try. There's nobody coming.")
                _close(_q("Nice try. There's nobody coming."))
            end
        end)
    end
    if group.faction == "Corsairs" and RT.getReputation("Corsairs", who) >= PARLEY.FRIEND_REP then
        addCommsReply("We're friends of Blackwater", function()
            _leave(group)
            _close(_q("Friend of Blackwater? Why didn't you say. On your way."))
        end)
    end
    addCommsReply("Refuse", function()
        PARLEY.fight(group, "Your choice. A bad one.")
        _close(_q("Your choice. A bad one."))
    end)
end

function PARLEY._haltMenu(group, who)
    local p = group.parley
    if p.kind == "losing" then
        setCommsMessage(_q(string.format("We've had enough. %d credits if you let us go.", p.offer)))
        addCommsReply(string.format("Take the money (%d cr)", p.offer), function()
            RT.addCredits(p.offer, "paid off by " .. _name(group), who)
            _leave(group)
            _close(_q("Done. We're gone."))
        end)
        addCommsReply("Demand their surrender", function()
            if PARLEY.roll(PARLEY.surrenderOdds(group)) then
                _surrender(group)
                _close(_q("Alright, alright! We yield. Don't shoot."))
            else
                PARLEY.fight(group, "Never! Weapons free!")
                _close(_q("Never! Weapons free!"))
            end
        end)
    else
        setCommsMessage(_q(string.format("You're losing, Captain. %d credits and we leave you to patch your hull.", p.offer)))
        addCommsReply(string.format("Pay them (%d cr)", p.offer), function()
            if RT.credits(who) < p.offer then
                setCommsMessage(_q("You can't cover it. Shame."))
                addCommsReply("Back", function() PARLEY._haltMenu(group, who) end)
                return
            end
            RT.addCredits(-p.offer, "paid off " .. _name(group), who)
            _leave(group)
            _close(_q("Smart. We're done here."))
        end)
    end
    addCommsReply("Refuse", function()
        PARLEY.fight(group, "Then we finish this.")
        _close(_q("Then we finish this."))
    end)
end

function PARLEY._fightMenu(group, who)
    local p = group.parley
    setCommsMessage(_q("What? We're busy shooting you."))
    if (p.next_demand or 0) <= _now() then
        addCommsReply("Demand their surrender", function()
            p.next_demand = _now() + 20
            if PARLEY.roll(PARLEY.surrenderOdds(group)) then
                _surrender(group)
                _close(_q("Alright! We yield! Hold your fire!"))
            else
                _close(_q("Surrender? Come and make us."))
            end
        end)
    end
    local price = _round5(PARLEY.tollFor(group, who) * 1.5)
    addCommsReply(string.format("Pay them to break off (%d cr)", price), function()
        if RT.credits(who) < price then
            _close(_q("With what money?"))
            return
        end
        RT.addCredits(-price, "paid off " .. _name(group), who)
        _leave(group)
        _close(_q("Credits talk. We're gone."))
    end)
end

function PARLEY._surrenderMenu(group, who)
    local p = group.parley
    setCommsMessage(_q("We yield. What happens to us?"))
    local _, d = _nearest(group, who)
    local n = #_live(group)
    if d <= PARLEY.PRISONER_U * U then
        local pay = PARLEY.bountyFor(who) * n
        addCommsReply(string.format("Take them prisoner (%d cr bounty)", pay), function()
            RT.addCredits(pay, "prisoners from " .. _name(group), who)
            _rep(group, who, PARLEY.REP.prisoners_corsairs, "took a Corsair crew prisoner")
            RT.addReputation("Concord", PARLEY.REP.prisoners_concord, "brought pirates to justice", who)
            p.state = "gone"
            for _, s in ipairs(_live(group)) do s:destroy() end
            _close(string.format("%d crew taken aboard and locked in the hold. The empty hulls are scuttled.", n))
        end)
    else
        addCommsReply(string.format("[Come within %dU to take them prisoner]", PARLEY.PRISONER_U), function()
            _close("Bring the ship closer to take them aboard.")
        end)
    end
    addCommsReply("Let them go", function()
        _rep(group, who, PARLEY.REP.mercy, "let a surrendered Corsair crew go")
        _leave(group)
        _close(_q("We won't forget this."))
    end)
end
