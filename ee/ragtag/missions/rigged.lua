-- ee/ragtag/missions/rigged.lua
-- Rigged: Jarek Sloane (the Lone Survivor's con man, missions/survivor.lua) is out of Hob's lockup and turns up at the
-- Pit on a yacht, the Sure Thing. The real money there isn't the purse but the yachts' betting, and he offers the crew
-- three times their next purse to throw the bout: one shield to zero and a quarter of the hull gone, then out of the
-- ring. He means to bet against them and never pay, and he has the Lady Fortune syndicate's money in it too, on the
-- promise of a share they'll never see. (The user, 2026-12-28.) GM guide: docs/GM_RIGGED_MISSION.md
--
-- Structure: init -> offer -> rigged -> payback -> done
--   (gate)   the Lone Survivor ended with Sloane caught or escaped, the crew has heard that news (AFTERMATH: his walk
--            out of Hob's lockup, or the charming fellow buying rounds in Blackwater), then BOARD_JOBS board jobs
--   offer    the Sure Thing moored by the Pit's station; docked there, hailing it opens on "You recognize your old
--            nemesis, Jarek Sloane..." and "Talk with Jarek Sloane" (or hail the yacht). He opens on the Finch; his
--            pitch: throw the next bout for PAY_MULT x the purse. Declined: the offer stands
--   rigged   accepted: the crew's next bout at the Pit is the fix. Run out of the ring (or yield, or never show) and he
--            has his money: he laughs, pays nothing and his yacht jumps out ("conned"); a dive that fools nobody
--            (no shield to zero, or under LOOK_HULL of the hull lost) and the pit boss bars the crew for BAR_SECS too
--            ("dived"). Win anyway: the purse as usual; the yacht jumps out, and...
--   payback  ...Sloane tells the Lady Fortune syndicate (whose stake he lost) that the crew was to blame, and
--            PAYBACK_FROM_U out from the Pit its enforcers (the crew's hard card) jump them under an indestructible
--            warp jammer (JAMMER_U across), gone once the crew is out of its reach or the guns are dead. Done when the
--            guns are dead or shaken off ("crossed"). Every way, the Lady Fortune lost its stake to him: conned too.
-- The yacht always leaves by jump drive, nothing to chase: Sloane stays at large for another story.

local M = {}
M.id             = "rigged"
M.name           = "Rigged"
M.summary        = "Jarek Sloane, out of Hob's lockup, turns up at the Pit on a yacht and offers the crew three times the "
    .. "purse to throw their next bout by running from the ring. He means to bet against them and never pay."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.BOARD_JOBS     = 2       -- board jobs after the crew hears of his escape
M.PAY_MULT       = 3       -- his promise: this many times the bout's purse (never paid)
M.LOOK_HULL      = 0.25    -- a throw that looks good (the user, 2026-12-28): this share of the hull lost...
M.LOOK_SHIELD    = 0.01    -- ...and at least one shield down to this (zero, near enough), before running
M.BAR_SECS       = 1800    -- a dive that fools nobody: the pit boss books the crew no bouts for this long
M.YACHT_CS       = "Sure Thing"
M.YACHT_AT       = {-0.9, 0.6}   -- U from the pit boss's station: moored across from a docked crew, in plain view
M.LEAVE_SECS     = 15      -- the yacht spools its jump drive and is gone this long after (no pursuit)
M.PAYBACK_FROM_U = 20      -- won anyway: the syndicate's enforcers jump the crew this far out from the ring's centre
M.PAYBACK_U      = 6       -- they turn up this far from the Magpie
M.JAMMER_U       = 15      -- the warp jammer's reach (indestructible; gone once the crew is out of it or the guns are dead)
M.SHOOK_U        = 30      -- the Magpie this far from every gun: shaken off
M.GUNS           = {"Phobos T3", "Adder MK5", "Adder MK5"}   -- if MATCH has no "hard" card for the crew
M.GUN_FACTION    = "Fugitive"
M.HAIL_TRIES     = 30      -- his hails retry every second (the pit boss is often on the line), then go to the log
-- The news of his escape the crew must have heard (missions/survivor.lua's M.news), by how the Lone Survivor ended.
M.NEWS = {caught = "aftermath_survivor_caught", escaped = "aftermath_survivor_escaped"}

M.SHAKEDOWN = '"Magpie. Jarek Sloane told us you were to blame for the pit fight: you took his money to lose and '
    .. 'won anyway, and our stake went with it. We\'re here to teach you not to cross the Lady Fortune syndicate."'

M.CONVINCING = "at least one shield down to zero and a quarter of your hull gone before you run"

local _JAREK = "Jarek Sloane"
local _FORTUNE = "Lady Fortune"

function M.init_state()
    return {
        yacht = nil,      -- the Sure Thing (the entity)
        bout = nil,       -- the Pit's record of the crew's bout while it runs (WORLD.state("pit").bout)
        purse = nil,      -- that bout's purse
        fight_t = nil,    -- when the fighting started
        hull0 = nil, hull_min = nil, shield_min = nil,   -- shield_min: the lowest any one shield went (a share)
        result = nil,     -- {outcome, reason} from the Pit's "pit_bout" event
        guns = {},
        jammer = nil,
        leaving = false,  -- the yacht on its way out
    }
end

local _active, _st = ARC.accessors("rigged")

local function _jobsDone()
    local rec = RT.shipRecord()
    return rec and rec.jobs_done or 0
end

local function _finish(outcome)
    RT.flag("rigged_arc_done", outcome)
    MISSIONS.phase("rigged", "done")
end

local function _pitDistU(p)
    local cx, cy = PIT.centre()
    local x, y = p:getPosition()
    return ARC.dist(x, y, cx, cy) / U
end

-- ── Sloane's yacht ──────────────────────────────────────────────────────────

local _YACHT_DESC = "A luxury yacht, parked by the ring."
local _YACHT_FULL = "A luxury yacht, freshly registered: the paint on the name is still bright. Its owner's papers are "
    .. "in order, and in three different names. A military-grade jump drive, which no yacht needs. The bar is open "
    .. "and the betting screens are on."

local function _yachtPoint()
    local s = RT.find(PIT.STATION)
    local sx, sy
    if RT.valid(s) then sx, sy = s:getPosition() else sx, sy = PIT.centre() end
    return sx + M.YACHT_AT[1] * U, sy + M.YACHT_AT[2] * U
end

local _sloanePage   -- (below)

local function _spawnYacht(st)
    if RT.valid(st.yacht) then return st.yacht end
    local x, y = _yachtPoint()
    local tmpl = (__ship_templates and __ship_templates[PIT.YACHT]) and PIT.YACHT or "Flavia"
    local y_ = CpuShip():setTemplate(tmpl):setFaction("Independent"):setPosition(x, y)
    ARC.register(y_, M.YACHT_CS)
    local cx, cy = PIT.centre()
    y_:setRotation(math.deg(math.atan(cy - y, cx - x)))   -- facing the ring
    y_:setCanBeDestroyed(false)
    RT.hideFromRelay(y_)
    y_:setScanningParameters(1, 1)
    y_:setDescriptions(_YACHT_DESC, _YACHT_FULL)
    y_:orderIdle()
    y_:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _sloanePage(src, tgt, false) end,
        '"Private party, friend. Watch the fights."'))
    st.yacht = y_
    return y_
end

-- The yacht leaves by jump drive (the user, 2026-12-28: no pursuit; Sloane stays at large for another story). It
-- spools up where it is (it can't be destroyed) and is gone LEAVE_SECS later, wherever the jump took it.
local function _yachtLeaves(st)
    local y_ = st.yacht
    if not RT.valid(y_) or st.leaving then return end
    st.leaving = true
    ARC.log("[Science] The " .. M.YACHT_CS .. " is spooling a jump drive. No flight plan filed. A jump: there's no "
        .. "following that.", "#A0E0FF")
    pcall(function() y_:setJumpDrive(true) end)
    local cx, cy = PIT.centre()
    local x, y = y_:getPosition()
    y_:orderFlyTowardsBlind(x + (x - cx) * 30, y + (y - cy) * 30)
    RT.after(M.LEAVE_SECS, function()
        local s = _st()
        if s and RT.valid(s.yacht) then ARC.kill(s.yacht); s.yacht = nil end
        ARC.log("[Science] The " .. M.YACHT_CS .. " is gone: jumped.", "#A0E0FF")
    end, "rigged_leave")
end

-- Sloane hails (from the yacht, or `from`); comms busy (the pit boss's result, his question): every second, then the
-- ship log.
function M.hail(st, text, from, tries)
    tries = tries or 0
    from = RT.valid(from) and from or st.yacht
    if RT.valid(from) and ARC.hail(from, _JAREK .. ": " .. text, _JAREK) then return end
    if tries + 1 >= M.HAIL_TRIES or not RT.valid(from) then ARC.log("[" .. _JAREK .. "] " .. text, "#E0D0A0"); return end
    RT.after(1, function()
        local s = _st()
        if s then M.hail(s, text, from, tries + 1) end
    end, "rigged_hail")
end

-- ── The pitch (the Pit's channel, or the yacht's) ────────────────────────────

M.RECOGNIZE = "You recognize your old nemesis, Jarek Sloane, on the observation deck of the yacht moored across from "
    .. "you, the " .. M.YACHT_CS .. ": a far better suit than Hob's lockup gave him, and a drink in his hand. He's seen "
    .. "you too. He raises his glass."

local function _purseText(st)
    if st.purse then return string.format("%d credits", st.purse * M.PAY_MULT) end
    return "three times the purse"
end

local function _accept(s, t, from_pit)
    RT.flag("rigged_accepted", true)
    setCommsMessage('"I knew I liked you."\n\n"Now listen. Make it convincing: the pit boss has eyes, and so do the '
        .. 'yachts. I want ' .. M.CONVINCING .. '. Then out of the ring, fast, like you mean it. Three times the purse, '
        .. 'whatever the card. My word on it."')
    addCommsReply("Back", function(s2, t2)
        if from_pit then RT.stationComms(s2, t2) else _sloanePage(s2, t2, false) end
    end)
    MISSIONS.phase("rigged", "rigged")
end

_sloanePage = function(src, tgt, from_pit)
    local st = _st()
    if not st then return end
    ARC.meet("rigged", "sloane_profile", _JAREK)
    local function back(s2, t2)
        if from_pit then RT.stationComms(s2, t2) else _sloanePage(s2, t2, false) end
    end
    if _active("offer") then
        local p = ARC.player()
        local finch = p and RT.SHUTTLE.of(p, 1)
        local opener = finch and '"Magpie! And how\'s the Finch? Still flying, I hope. Lovely little boat. I was very '
                .. 'sorry to give her back."'
            or '"Magpie! No Finch today? Pity. Lovely little boat. I was very sorry to give her back."'
        setCommsMessage(opener .. '\n\nHe grins. "No hard feelings, I hope. You did me a favour, really. Hob\'s lockup '
            .. 'has terrible food and wonderful company: I shared a cell with a man who keeps books for half the yachts '
            .. 'out here."\n\n'
            .. '"Here\'s what nobody tells the fighters. The purse is pocket change. The real money\'s out there," he '
            .. 'tips his glass at the yachts, "on the betting. Thousands, on every bout."\n\n'
            .. '"So. Your next bout: lose it. Make it convincing, ' .. M.CONVINCING .. ', then run for it, out of the '
            .. 'ring. I pay you three times the purse, whatever the card. The yachts never know, the pit boss never '
            .. 'knows, and we all go home richer."')
        addCommsReply("Deal. We'll throw the next bout.", function(s, t)
            ARC.confirm('"Three times the purse, for running out of the ring in your next bout: ' .. M.CONVINCING .. '."',
                "Deal.",
                function(s2, t2) _accept(s2, t2, from_pit) end,
                function(s2, t2) _sloanePage(s2, t2, from_pit) end)
        end)
        addCommsReply("How did you get out of Hob's?", function(s, t)
            setCommsMessage('"Tokens. The marshals like tokens." He smiles. "They\'ll like them less when they try to '
                .. 'spend them."')
            addCommsReply("Back", function(s2, t2) _sloanePage(s2, t2, from_pit) end)
        end)
        addCommsReply("Not interested.", function(s, t)
            setCommsMessage('"Suit yourselves. The offer stands, Magpie. I\'m not going anywhere. Well. Not yet."')
            addCommsReply("Back", back)
        end)
    elseif _active("rigged") then
        setCommsMessage('"Next bout. Remember: ' .. M.CONVINCING .. '. Then run. ' .. _purseText(st) .. ', my word on '
            .. 'it. And smile for the yachts: they paid for a show."')
        addCommsReply("Back", back)
    else
        setCommsMessage('"Busy, Magpie. Busy."')
        addCommsReply("Back", back)
    end
end

local function _pitHook(src, tgt, info)
    if not (_active("offer") or _active("rigged")) then return end
    if not ARC.docked(src, tgt) then return end                     -- (docked: he's there in plain view)
    local pst = WORLD.state("pit")
    if pst and pst.bout and pst.bout.ship == src then return end   -- (mid-bout: the pit boss's "We yield." only)
    if PIT.pendingAsk(src) then return end                          -- (his question about the last fight comes first)
    local flavor = (info and info.flavor and info.flavor ~= "") and info.flavor or ("This is " .. tgt:getCallSign() .. ".")
    setCommsMessage(M.RECOGNIZE .. "\n\n" .. flavor)
    addCommsReply("Talk with Jarek Sloane", function(s, t) _sloanePage(s, t, true) end)
end

-- ── The fix: the crew's next bout ───────────────────────────────────────────

-- The lowest of the ship's shields, as a share of its own maximum (1 with no shields).
local function _lowestShield(p)
    local low = 1
    local ok, count = pcall(function() return p:getShieldCount() end)
    for i = 0, (ok and count or 0) - 1 do
        local max = p:getShieldMax(i)
        if max and max > 0 then low = math.min(low, p:getShieldLevel(i) / max) end
    end
    return low
end

-- Did the dive look like a fight? (the hull lost and the lowest any one shield went, as shares)
function M.looksGood(hull_lost, shield_min)
    return hull_lost >= M.LOOK_HULL - 1e-6 and shield_min <= M.LOOK_SHIELD
end

local function _watchBout(st, p, now)
    local pst = WORLD.state("pit")
    local b = pst and pst.bout
    if not (b and b.ship == p) then return end
    if st.bout ~= b then
        st.bout, st.purse, st.result = b, b.purse, nil
        st.fight_t, st.hull0, st.hull_min, st.shield_min = nil, nil, nil, nil
    end
    if b.phase == "fighting" then
        if not st.fight_t then st.fight_t, st.hull0, st.hull_min, st.shield_min = now, p:getHull(), p:getHull(), 1 end
        st.hull_min = math.min(st.hull_min, p:getHull())
        st.shield_min = math.min(st.shield_min, _lowestShield(p))
    end
end

local function _fortuneConned(how)
    ARC.log("[" .. _FORTUNE .. "] \"" .. how .. "\"", "#E0C060")
end

local function _thrown(st, p, now, reason)
    local hull_lost = (st.hull0 and p:getHullMax() > 0) and ((st.hull0 - (st.hull_min or st.hull0)) / p:getHullMax()) or 0
    local good = M.looksGood(hull_lost, st.shield_min or 1)
    if reason == "no_show" then good = false end
    log(string.format("[RIGGED] thrown (%s): hull lost %.0f%%, lowest shield %.0f%%: %s", tostring(reason),
        hull_lost * 100, (st.shield_min or 1) * 100, good and "convincing" or "a dive"))
    local promised = _purseText(st)
    if good then
        M.hail(st, '"Beautiful. The yachts never saw it coming."\n\n"Neither did you, I\'m afraid. I had my own money on '
            .. 'you losing, on the same book, and a man can\'t pay out twice on one bout. ' .. promised .. '? Call it '
            .. 'tuition."\n\n"Nothing personal, Magpie. It never is."')
    else
        M.hail(st, '"Oh, that was AWFUL. ' .. M.CONVINCING:sub(1, 1):upper() .. M.CONVINCING:sub(2) .. ', I said. The '
            .. 'whole ring saw you run. You\'d have fooled a child, on a good day."\n\n'
            .. '"Still, the book paid, and nobody pays out on a dive. ' .. promised .. '? Not for that."\n\n'
            .. '"Do try to look surprised when the pit boss calls."')
        PIT.bar(p, M.BAR_SECS, '"The yachts saw a dive, and so did I. Nobody throws a fight in my ring. You\'re done here '
            .. 'for today. Come back when you mean to fight."')
        ARC.log("[The Pit] The pit boss won't book you again for a while: the whole ring saw a thrown fight.", "#FF8080")
    end
    _fortuneConned("Sloane had our stake on that bout, on the promise of half his winnings. He's jumped out with all of "
        .. "it. If you see him, tell him the Lady Fortune never forgets a debt.")
    _yachtLeaves(st)
    _finish(good and "conned" or "dived")
end

local function _wonAnyway(st, p)
    RT.flag("rigged_won", true)
    M.hail(st, '"You... you WON? Do you know whose money that was? Not mine. Not ALL mine."\n\n'
        .. '"Well. Somebody has to explain this to the Lady Fortune, and it isn\'t going to be me. Good luck, Magpie. '
        .. 'You\'ll need it."')
    _yachtLeaves(st)
    MISSIONS.phase("rigged", "payback")
end

-- The Pit tells the story what happened to a bout (its "pit_bout" event); the crew's ship only.
RT.on(function(ev)
    if ev.type ~= "pit_bout" or not _active("rigged") then return end
    local st, p = _st(), ARC.player()
    if not (st and p and st.bout and ev.data.ship == p:getCallSign()) then return end
    if ev.data.phase == "won" or ev.data.phase == "lost" then st.result = {outcome = ev.data.phase, reason = ev.data.reason} end
end)

-- The Magpie lost: the story is over (whatever he made on it).
RT.on(function(ev)
    if ev.type ~= "ship_lost" or not ev.data.primary then return end
    if _active("offer") or _active("rigged") or _active("payback") then _finish("lost") end
end)

-- ── Payback: the Lady Fortune's enforcers, under a warp jammer ─────────────
-- (The user, 2026-12-28: not Sloane's own guns. He lost the syndicate's stake and told them the crew was to blame.)

local function _dropJammer(st, x, y)
    local j = WarpJammer():setPosition(x, y)
    if j.components.physics then j.components.physics.velocity = {0, 0} end
    j:setRange(M.JAMMER_U * U)
    j:setFaction(M.GUN_FACTION)
    j:setCallSign("")
    j:setDescriptions("A warp jammer.", "A warp jammer, armoured far past anything your guns can touch. Syndicate "
        .. "work: it was dropped here to hold you. Its reach is " .. M.JAMMER_U .. "U.")
    pcall(function() j.components.hull = {current = 1000, max = 1000, allow_destruction = false} end)
    st.jammer = j
end

local function _liftJammer(st, why)
    if not RT.valid(st.jammer) then st.jammer = nil; return end
    ARC.kill(st.jammer); st.jammer = nil
    ARC.log("[Science] " .. why .. " Warp and jump are clear.", "#80FF80")
end

function M.spawnGuns(st)
    local p = ARC.player()
    if not p or #ARC.alive(st.guns) > 0 then return false end
    local group = M.GUNS
    local ok, offers = pcall(MATCH.offer, PIT.TYPES, {p}, PIT.skill(p))
    if ok and type(offers) == "table" then
        for _, o in ipairs(offers) do if o.slot == "hard" and o.group then group = o.group end end
    end
    local x, y = p:getPosition()
    _dropJammer(st, x, y)
    local h = math.rad(p:getRotation())
    st.guns = {}
    for i, tmpl in ipairs(group) do
        local a = h + (i - (#group + 1) / 2) * 0.5   -- across the bow: waiting for them
        local g = CpuShip():setTemplate(tmpl):setFaction(M.GUN_FACTION)
        g:setPosition(x + math.cos(a) * M.PAYBACK_U * U, y + math.sin(a) * M.PAYBACK_U * U)
        ARC.register(g, JOBS and JOBS.corsairName and JOBS.corsairName() or tmpl)
        g:setDescriptions("A fighter, running hot.", "Enforcers for the " .. _FORTUNE .. " syndicate, the Pit's richest "
            .. "betting house: they collect its debts.")
        RT.orderAttack(g, p)
        st.guns[#st.guns + 1] = g
    end
    RT.setObjective("The " .. _FORTUNE .. "'s enforcers", true, "rigged")
    local who = _FORTUNE .. " enforcer"
    if not (RT.valid(st.guns[1]) and ARC.hail(st.guns[1], who .. ": " .. M.SHAKEDOWN, who)) then
        ARC.log("[" .. who .. "] " .. M.SHAKEDOWN, "#E0C060")
    end
    ARC.log("[Science] A warp jammer just dropped on us, " .. M.JAMMER_U .. "U of reach, and it's armoured past "
        .. "anything we carry. Contacts closing: " .. #st.guns .. " fighters, weapons hot. Fight, or fly out of its "
        .. "reach.", "#FF8080")
    return true
end

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    RT.cancelTimer("rigged_hail")
    RT.cancelTimer("rigged_leave")
    ARC.kill(st.yacht); st.yacht = nil
    ARC.kill(st.guns); st.guns = {}
    ARC.kill(st.jammer); st.jammer = nil
    RUMORS.removeCategory("RIGGED_HOOK")
    RUMORS.removeCategory("RIGGED_DONE")
    RT.clearObjective("rigged")
end

function M.resolve(st)
    RT.clearObjective("rigged")
    RUMORS.removeCategory("RIGGED_HOOK")
    ARC.kill(st.jammer); st.jammer = nil
    if not st.leaving then ARC.kill(st.yacht); st.yacht = nil end   -- (leaving: it jumps out on its own timer)
    AFTERMATH.sync()
end

function M.on_cancel(st) _clearWorld(st) end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(PIT.STATION, _pitHook)
        ARC.route("rigged", {
            {"rigged_arc_done", "done"},
            {"rigged_won", "payback"},       -- won anyway, the guns not met yet
            {"rigged_accepted", "rigged"},   -- the deal stands: the next bout is the fix
        }, "offer")
    end,
}

M.phases.offer = {
    enter = function(st)
        _spawnYacht(st)
        RT.setObjective("Sloane at the Pit", false, "rigged")
        RUMORS.removeCategory("RIGGED_HOOK")
        RUMORS.add({text = "Jarek Sloane's at the Pit, I hear. Turned up on a yacht with a fresh coat of paint, buying "
            .. "the high rollers drinks. Hob's marshals would love a word.", priority = 5, category = "RIGGED_HOOK"})
    end,
    exit = function(st) RUMORS.removeCategory("RIGGED_HOOK") end,
}

M.phases.rigged = {
    enter = function(st)
        _spawnYacht(st)
        RT.setObjective("Throw the next bout", true, "rigged")
    end,
    update = function(st, delta, now)
        local p = ARC.player()
        if not p then return end
        _watchBout(st, p, now)
        local r = st.result
        if not r then return end
        st.result = nil
        if r.outcome == "won" then _wonAnyway(st, p) else _thrown(st, p, now, r.reason) end
    end,
}

M.phases.payback = {
    enter = function(st)
        RT.flag("rigged_won", true)
        RT.clearObjective("rigged")
    end,
    update = function(st, delta, now)
        local p = ARC.player()
        if not p then return end
        if #st.guns == 0 then
            if not p:getDockedWith() and _pitDistU(p) >= M.PAYBACK_FROM_U then M.spawnGuns(st) end
            return
        end
        local alive = ARC.alive(st.guns)
        if #alive == 0 then
            _liftJammer(st, "The jammer's gone dead with the last of them.")
            ARC.log("[Science] The last of the syndicate's enforcers is down.", "#80FF80")
            _finish("crossed")
            return
        end
        if RT.valid(st.jammer) and RT.dist(st.jammer, p) > M.JAMMER_U * U then
            _liftJammer(st, "We're out of the jammer's reach, and it's shut down.")
        end
        for _, g in ipairs(alive) do
            if RT.dist(g, p) < M.SHOOK_U * U then return end
        end
        ARC.log("[Science] The syndicate's enforcers have lost us.", "#80FF80")
        _finish("crossed")
    end,
}

-- ── Trigger ─────────────────────────────────────────────────────────────────

local function _newsId() return M.NEWS[RT.flag("survivor_arc_done") or ""] end

M.triggers = {
    not_flagged    = {"rigged_arc_done"},
    -- (Notes when the crew first hears of his escape: requires runs every frame, whatever the arc's status.)
    requires       = function()
        local id = _newsId()
        if not id then return false end
        if RT.flag("rigged_heard_at") == nil and AFTERMATH.heard(id) then RT.flag("rigged_heard_at", _jobsDone()) end
        return true
    end,
    requires_label = "The Lone Survivor over with Sloane caught or escaped",
    custom         = function()
        local h = tonumber(RT.flag("rigged_heard_at"))
        return h ~= nil and _jobsDone() >= h + M.BOARD_JOBS
    end,
    custom_label   = function()
        local h = tonumber(RT.flag("rigged_heard_at"))
        if not h then return "The crew hears the news of Sloane's escape, then " .. M.BOARD_JOBS .. " board jobs (not heard yet)" end
        return string.format("Heard of his escape, then %d board jobs (%d of %d)", M.BOARD_JOBS,
            math.max(0, _jobsDone() - h), M.BOARD_JOBS)
    end,
}

M.phase_order = {"init", "offer", "rigged", "payback"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"rigged_"}
M.keep_flags = {"rigged_heard_at"}   -- a campaign record (when the news was heard), not the arc's progress

M.flags = {
    rigged_heard_at  = "board jobs done when the crew first heard of Sloane's escape (number): the arc opens "
        .. "BOARD_JOBS after",
    rigged_accepted  = "the crew took Sloane's deal: their next bout at the Pit is the fix",
    rigged_won       = "they won the fixed bout anyway (the Lady Fortune's enforcers come: Sloane blamed them)",
    rigged_arc_done  = 'outcome: "conned" (threw it, and he paid nothing) | "dived" (threw it so badly the pit boss '
        .. 'barred them too) | "crossed" (won anyway: the syndicate\'s enforcers beaten or shaken off) | "lost" (the Magpie lost). '
        .. 'Every way, Sloane jumped out at large',
    ["rigged_met_*"] = "Science DB profile met, set by ARC.meet (Jarek Sloane)",
}
M.reads = {"survivor_arc_done"}

M.gm_detail = function(st, ph)
    if ph == "rigged" then
        local pst = WORLD.state("pit")
        local b = pst and pst.bout
        if b and b.ship == ARC.player() then
            return st.fight_t and string.format("The fix: fighting %ds", math.floor(getScenarioTime() - st.fight_t))
                or "The fix: booked"
        end
        return "Waiting for the crew's next bout"
    elseif ph == "payback" then
        local p = ARC.player()
        if #st.guns == 0 then
            return p and string.format("Enforcers at %dU from the Pit (now %.0fU)", M.PAYBACK_FROM_U, _pitDistU(p))
                or "Enforcers once out from the Pit"
        end
        return string.format("%d enforcers left%s", #ARC.alive(st.guns), RT.valid(st.jammer) and ", jammer up" or "")
    end
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("rigged")
end

M.completed = {
    offer  = function(st) RT.flag("rigged_accepted", true) end,
    rigged = function(st) RT.flag("rigged_won", true) end,
}

local _jump = ARC.jumper("rigged")

M.gm_states = {
    {key = "offer",   label = "→ Offer",   fn = _jump("offer")},
    {key = "rigged",  label = "→ Rigged",  fn = _jump("rigged")},
    {key = "payback", label = "→ Payback", fn = _jump("payback")},
    {key = "done_conned",  label = "→ Done: Conned",  fn = _jump("done", function() RT.flag("rigged_arc_done", "conned") end)},
    {key = "done_dived",   label = "→ Done: Dived",   fn = _jump("done", function() RT.flag("rigged_arc_done", "dived") end)},
    {key = "done_crossed", label = "→ Done: Crossed", fn = _jump("done", function() RT.flag("rigged_arc_done", "crossed") end)},
    {key = "done_lost",    label = "→ Done: Lost",    fn = _jump("done", function() RT.flag("rigged_arc_done", "lost") end)},
}

M.gm_actions = {
    ARC.travel("The Pit", {"offer", "rigged", "payback"}, PIT.STATION),
    {label = "Enforcers now", phases = {"payback"}, fn = function(st) M.spawnGuns(st) end},
    {label = "Lift the jammer", phases = {"payback"}, fn = function(st) _liftJammer(st, "The jammer's down (GM).") end},
    {label = "Pit: lift the bar", phases = {"done"}, fn = function(st)
        local p = ARC.player()
        if p then PIT.unbar(p); addGMMessage("The pit boss books the crew again.") end
    end},
}

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("rigged_job", {want = function() return RT.flag("rigged_accepted") end,
    title = "Sloane's fix",
    text = "THE DEAL\nJarek Sloane, aboard the yacht " .. M.YACHT_CS .. " at the Pit, pays three times the purse if the "
        .. "crew loses its next bout there by leaving the ring. It has to be convincing: " .. M.CONVINCING .. ".\n\n"
        .. "THE MAN\nThe same Jarek Sloane who stole the Finch.",
    kv = {["Who"] = _JAREK, ["Where"] = "The Pit", ["Pay"] = "3x the purse (promised)",
          ["Convincing"] = "A shield to zero, 25% hull lost"}})

if ACH and ACH.define then
    ACH.define{id = "not_for_sale", name = "Not for Sale", category = "story", hidden = true,
        desc = "Take Jarek Sloane's money to throw a fight at the Pit, then win it anyway.",
        check = function(s) return RT.flag("rigged_arc_done") == "crossed" end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome) ─────────────────
M.news = {
    {id = "aftermath_rigged_conned",
     when = function() return RT.flag("rigged_arc_done") == "conned" end,
     text = "Somebody cleaned out the Pit's books on one bout, then jumped out on a yacht called the Sure Thing with "
         .. "the Lady Fortune syndicate's stake too. The crew that lost fought well enough, they say. Right up until "
         .. "they ran."},
    {id = "aftermath_rigged_dived",
     when = function() return RT.flag("rigged_arc_done") == "dived" end,
     text = "The pit boss is telling everyone about a crew that ran from his ring like their ship was on fire. "
         .. "Somebody on a yacht made a fortune on it, with the Lady Fortune's money, and jumped out."},
    {id = "aftermath_rigged_crossed",
     when = function() return RT.flag("rigged_arc_done") == "crossed" end,
     text = "The Lady Fortune syndicate lost a fortune on a fixed bout at the Pit and sent enforcers after the crew "
         .. "who won it. The crew came back. The fixer, a Jarek Sloane, jumped out."},
}

MISSIONS.register(M)
