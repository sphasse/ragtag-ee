-- ee/ragtag/jobs/passenger.lua
-- Passenger job type: carry people from one port to another. Each fare has a request, and how the trip goes
-- changes the pay (m.reward, which is also the standing the job gives):
--   hurry      in a hurry: an urgent job (less time, more pay).
--   quiet      no Concord space: the ship in a Concord region (QUIET_REGIONS) cuts the fare by QUIET_CUT, once.
--              Only offered between non-Concord ports.
--   nervous    a calm flight: the ship's hull hit cuts the fare by NERVOUS_CUT, once.
--   sightseer  wants to see a port on the way (m.sight): within SIGHT_R of it before arriving adds SIGHT_BONUS.
--   plain      no request.
-- The passengers talk now and then in the ship log ("[Passenger] ..."). Docked at the destination: drop them off.
-- Test: tests/jobs/passenger.lua.

local M = {}
M.type      = "passenger"
M.weight    = 5          -- not in the board's tier table: offered at every tier
M.tier_min  = 0
M.type_mult = 1.3

M.QUIET_REGIONS = {["the Concord Core"] = true, ["the Arbiter Line"] = true, ["the Escrow Marches"] = true}
M.QUIET_CUT   = 0.4
M.NERVOUS_CUT = 0.3
M.SIGHT_BONUS = 0.3
M.SIGHT_R     = 6000
M.CHAT_FIRST  = 90       -- seconds after boarding before the first chatter, and between them
M.CHAT_EVERY  = 150

local _FARES = {
    {need = "hurry", who = "a surgeon", cargo = "Dr. Ilyas Brand",
     lore = "A surgeon called to an operation that can't wait.", board = '"I have bags and very little time. Go."',
     chat = {"The surgeon checks the time again. And again.", "\"If we're late, someone dies on a table. No pressure.\""},
     thanks = '"On time. I won\'t forget it."'},
    {need = "hurry", who = "a bride and her family", cargo = "the Okafor wedding party",
     lore = "A wedding at the other end, and the bride is on this side.", board = '"The ceremony starts without us if we\'re late. It will not start without me."',
     chat = {"Someone's practising a speech in the passenger bay. Badly.", "\"Are we nearly there? Asking for my mother.\""},
     thanks = '"We made it! Stay for the party, it\'s on us."'},
    {need = "quiet", who = "a man with no papers", cargo = "Mr. Smith",
     lore = "He gives his name as Smith. He pays in cash. He would rather not meet the Concord.",
     board = '"No Concord space. I mean it. Go round."',
     chat = {"Mr. Smith asks, for the third time, whether we'll be passing any Concord patrols.", "\"Nice ship. Quiet ship. Let's keep it that way.\""},
     thanks = '"Smooth. You never saw me."'},
    {need = "quiet", who = "a family leaving the Core", cargo = "the Halloran family",
     lore = "A family getting out from under Concord debt collectors. Their names are on a list.",
     board = '"Please, not through Concord space. They\'ll check the passenger manifests."',
     chat = {"The children have found the observation port. They have opinions about every star.", "The father keeps his hand on a battered case of documents."},
     thanks = '"A new start. Thank you for not asking why."'},
    {need = "nervous", who = "a nervous accountant", cargo = "Mr. Pell",
     lore = "First time off-world. He has read every accident report published in the last ten years.",
     board = '"Is it safe? It\'s safe, isn\'t it? Please tell me nothing will shoot at us."',
     chat = {"Mr. Pell asks what that noise was. It was the coolant pump.", "\"I read that most incidents happen in the first hour. Or the last. Or the middle.\""},
     thanks = '"Not a scratch. I may even fly again."'},
    {need = "nervous", who = "a retired opera singer", cargo = "Madame Aurelie Vass",
     lore = "A retired diva travelling with her prize-winning cat. Both dislike loud noises.",
     board = '"A gentle flight, darling. The cat has a weak heart and I have a strong temper."',
     chat = {"Madame Vass is singing to the cat. The whole ship can hear it.", "\"Is there champagne aboard? No? How rustic.\""},
     thanks = '"Divine. The cat approves, and so, I suppose, do I."'},
    {need = "sightseer", who = "two tourists", cargo = "the Lindqvists",
     lore = "A retired couple seeing the Drift at last. They've brought a camera and a list.",
     board = nil,   -- set per fare: names the sight
     chat = {"Mrs. Lindqvist would like to know the name of every star. Mr. Lindqvist is asleep.", "\"Could you fly a little slower past the pretty bits?\""},
     thanks = '"What a trip! We\'ll show everyone the pictures."'},
    {need = "sightseer", who = "a student of the Drift", cargo = "Ana Brightwater",
     lore = "A history student writing about the Settlement War, travelling to see the places in her notes.",
     board = nil,
     chat = {"Ana has filled half a notebook since she came aboard.", "\"Did you know the war started over a tariff on water filters? Water filters!\""},
     thanks = '"I\'ve got my last chapter. Thank you!"'},
    {need = "plain", who = "a mining crew on leave", cargo = "six miners from Breaker's Claim",
     lore = "Six miners with three weeks' leave and every intention of spending their pay.", board = '"Wake us when we get there."',
     chat = {"The miners have started a card game in the passenger bay. Your engineer is losing.", "Someone in the passenger bay is snoring loudly enough to show on Science."},
     thanks = '"Good flight. We\'ll ask for you next leave."'},
    {need = "plain", who = "a travelling preacher", cargo = "Brother Ennis",
     lore = "A wandering preacher with a bag of tracts and a kind word for everyone.", board = '"Bless this ship and all who fly in her."',
     chat = {"Brother Ennis is blessing the coolant pumps. Engineering hasn't the heart to stop him.", "\"The Drift is wide, friends, and so is mercy.\""},
     thanks = '"Go well. I\'ll remember this ship in my prayers."'},
    {need = "plain", who = "an off-duty dockhand", cargo = "Jory Teague",
     lore = "A dockhand going home to see her mother. She's flown more than you have.", board = '"Don\'t mind me. I\'ll just criticise your docking."',
     chat = {"Jory has opinions about your Helm officer's throttle work.", "\"My mother makes the best noodle soup in the Border. You can have some if we're early.\""},
     thanks = '"Decent docking. I\'ll tell my mother you were nearly competent."'},
}

local function _isConcordPort(cs) return JOBS.stationFaction(cs) == "Concord" end

function M.prepareOpts(ctx)
    if not ctx.valid(ctx.station_e) then return nil end
    local dest_cs = ctx.nextCandidate()
    if not dest_cs then return nil end
    local dest_e = ctx.findStation(dest_cs)
    if not ctx.valid(dest_e) then return nil end
    local ox, oy = ctx.station_e:getPosition()
    local dx, dy = dest_e:getPosition()
    local region = VERSE.regionAt(dx, dy)
    -- A port to see on the way (for a sightseer): any other friendly port.
    local sight = ctx.nextCandidate()
    if sight == dest_cs or sight == ctx.station_cs then sight = nil end
    return {
        origin = ctx.station_cs, origin_faction = JOBS.stationFaction(ctx.station_cs),
        dest = dest_cs, dest_faction = JOBS.stationFaction(dest_cs), sight = sight,
        tier = ctx.tier, distance_u = math.sqrt((dx - ox) ^ 2 + (dy - oy) ^ 2),
        danger_level = region and region.danger or 0, region_name = region and region.name or nil,
        distance_min_u = ctx.distanceRange.min, distance_max_u = ctx.distanceRange.max,
    }
end

function M.generate(opts)
    local tier = opts.tier or 0
    local pool = {}
    local concord = _isConcordPort(opts.origin) or _isConcordPort(opts.dest)
    for _, f in ipairs(_FARES) do
        if not (f.need == "quiet" and concord) and not (f.need == "sightseer" and not opts.sight) then
            pool[#pool + 1] = f
        end
    end
    local f = pool[math.random(#pool)]
    local urgent = f.need == "hurry"
    local reward = JOBS.calcReward(JOBS.ECONOMY.base_reward[tier], JOBS.ECONOMY.type_mult["passenger"],
        opts.distance_u, opts.danger_level, opts.distance_min_u, opts.distance_max_u, urgent and 1.5 or 1.0)
    local dest_short = JOBS.shortName(opts.dest)
    local ask = ({
        hurry = "In a hurry.",
        quiet = "Avoid Concord space (" .. math.floor(M.QUIET_CUT * 100) .. "% less if you don't).",
        nervous = "A calm flight: no hull damage (" .. math.floor(M.NERVOUS_CUT * 100) .. "% less if hit).",
        sightseer = opts.sight and ("Would like to see " .. opts.sight .. " on the way (+"
            .. math.floor(M.SIGHT_BONUS * 100) .. "% if you pass within " .. math.floor(M.SIGHT_R / 1000) .. "U).") or "",
        plain = "",
    })[f.need]
    local board = f.board or ('"We\'d love to see ' .. tostring(opts.sight) .. ' on the way, if it isn\'t any trouble."')
    return {
        id = JOBS.nextId(), type = "passenger", tier = tier,
        origin = opts.origin, dest = opts.dest, origin_faction = opts.origin_faction,
        cargo = f.cargo, who = f.who, need = f.need, sight = f.need == "sightseer" and opts.sight or nil,
        reward = reward, base_reward = reward,
        short = (urgent and "URGENT: " or "") .. "Passage: " .. f.cargo .. " → " .. dest_short,
        obj = "Take " .. f.cargo .. " to " .. dest_short,
        brief = f.lore .. (ask ~= "" and ("\n\n" .. ask) or "") .. "\n\n" .. board,
        complete_msg = f.thanks, chat = f.chat, ask = ask,
        urgent = urgent, distance_u = opts.distance_u or 0,
        region_name = opts.region_name, dest_faction = opts.dest_faction or "Independent",
    }
end

function M.duration(m)
    local d = m.distance_u or 60000
    if m.urgent then return math.floor(d / JOBS.SPEED.warp1 + 180) end
    return math.floor(d / JOBS.SPEED.impulse + 180)
end

function M.offerText(m, stats)
    return string.format("* %sCarry %s (%s) to %s.%s\n  %s", m.urgent and "URGENT: " or "", m.who, m.cargo, m.dest,
        (m.ask and m.ask ~= "") and (" " .. m.ask) or "", stats)
end

function M.spawn(m)
    local p = JOBS.owner(m)
    m._hull = p and p:getHull() or nil
    m._chat_at = getScenarioTime() + M.CHAT_FIRST
    m._chat_i = 0
end

function M.acceptLog(m)
    local dest_e = RT.find(m.dest)
    local where = RT.valid(dest_e) and (" (" .. JOBS.gridRef(dest_e:getPosition()) .. ")") or ""
    return string.format("Contract: %s. %dm to complete. Take them to %s%s.%s", m.short, math.floor(m._time_limit / 60),
        m.dest, where, (m.ask and m.ask ~= "") and (" " .. m.ask) or "")
end

local function _adjust(m, factor, why)
    m.reward = math.max(5, math.floor(m.base_reward * factor / 5 + 0.5) * 5)
    JOBS.log(m, string.format("[Passenger] %s The fare is now %d cr.", why, m.reward), "#E0C060")
end

function M.update(m, entry, ctx)
    local p = JOBS.owner(m)
    if not p then return nil end
    local now = ctx and ctx.now or getScenarioTime()
    if m.need == "quiet" and not m.breached then
        local x, y = p:getPosition()
        local r = VERSE.regionAt(x, y)
        if r and M.QUIET_REGIONS[r.name] then
            m.breached = true
            _adjust(m, 1 - M.QUIET_CUT, m.cargo .. " saw the Concord beacons. \"I said no Concord space.\"")
        end
    elseif m.need == "nervous" and not m.shaken then
        local h = p:getHull()
        if m._hull and h < m._hull - 0.5 then
            m.shaken = true
            _adjust(m, 1 - M.NERVOUS_CUT, m.cargo .. " felt that hit. \"You said it was safe!\"")
        end
        m._hull = math.max(m._hull or h, h)
    elseif m.need == "sightseer" and m.sight and not m.saw then
        local s = RT.find(m.sight)
        if RT.valid(s) and RT.dist(p, s) <= M.SIGHT_R then
            m.saw = true
            _adjust(m, 1 + M.SIGHT_BONUS, m.cargo .. " got to see " .. m.sight .. ". \"Oh, look at it!\"")
        end
    end
    if m.chat and now >= (m._chat_at or math.huge) then
        m._chat_i = (m._chat_i or 0) % #m.chat + 1
        m._chat_at = now + M.CHAT_EVERY
        JOBS.log(m, "[Passenger] " .. m.chat[m._chat_i], "#C0C0FF")
    end
    return nil
end

-- A hand-built fare (an arc's: Thin Air's charter). o = {origin, dest, cargo, who, reward, brief, complete_msg, chat,
-- ask, urgent, late_grace, on_late, tier}; the distance is computed. JOBS.build adds time_limit, on_accept/complete/fail.
function M.build(o)
    local oe, de = RT.find(o.origin), RT.find(o.dest)
    local dist = 0
    if RT.valid(oe) and RT.valid(de) then
        local ox, oy = oe:getPosition()
        local dx, dy = de:getPosition()
        dist = math.sqrt((dx - ox) ^ 2 + (dy - oy) ^ 2)
    end
    local dest_short = JOBS.shortName(o.dest)
    return {
        id = JOBS.nextId(), type = "passenger", tier = o.tier or 0,
        origin = o.origin, dest = o.dest, cargo = o.cargo, who = o.who or o.cargo, need = "plain",
        reward = o.reward, base_reward = o.reward,
        short = (o.urgent and "URGENT: " or "") .. "Passage: " .. o.cargo .. " → " .. dest_short,
        obj = "Take " .. o.cargo .. " to " .. dest_short,
        brief = o.brief or "", complete_msg = o.complete_msg, chat = o.chat, ask = o.ask or "",
        urgent = o.urgent or false, distance_u = dist, dest_faction = JOBS.stationFaction(o.dest),
        late_grace = o.late_grace, on_late = o.on_late,
    }
end

-- Out of time: a fare with late_grace (seconds) is late, not lost (Thin Air's charter: the user, 2026-12-19): half the
-- fare, and the clock runs on for late_grace more. Any other fare is lost as usual.
function M.expire(m)
    if m.late_grace and not m.late then
        m.late = true
        m.reward = math.max(5, math.floor(m.base_reward / 2 / 5 + 0.5) * 5)
        m._expires_at = getScenarioTime() + m.late_grace
        JOBS.log(m, string.format("[Passenger] We're late. %s will still pay, but only half: %d cr.", m.cargo, m.reward), "#FFAA40")
        if m.on_late then pcall(m.on_late, m) end
        return "extend"
    end
    return nil
end

function M.completable(m, cs) return m.dest == cs end

function M.completeReply(m, entry)
    return {label = string.format("Drop off %s (+%d cr)", m.cargo, m.reward),
            msg = entry.mission.complete_msg or '"Thank you for flying with us."'}
end

JOBS.register(M)
