-- ee/ragtag/world/pit.lua
-- The Pit: an unsanctioned fighting ring south of the Deep Shroud (the station and region are the
-- universe extension verse/extensions/the_pit.lua). A ring of dense asteroids, 15U across, with one
-- opening on the west side, by the pit boss's station.
--
-- A bout, for one ship at a time (tier 2 and up: JOBS.maxTier):
--   1. Relay talks to the pit boss (the station's comms) and picks one of three opponents: easy, a good
--      match or hard (MATCH.offer, from the Drift's own enemy types). The purse grows with how tough
--      the opponents are. The rules are read out before signing.
--   2. The opponents spawn across the ring from the opening, hostile from the start, holding their
--      ground (they never chase out of the ring). The crew has PIT.COUNTDOWN seconds to get inside.
--      Scanning in the meantime is fine.
--   3. Once the crew is in, the opponents attack. The crew wins when every opponent is destroyed, or
--      when any opponent leaves the ring (it stands down at once). The crew loses if it doesn't get in
--      in time, leaves the ring, yields (to the pit boss) or is destroyed.
--   Nothing that dies in the ring costs standing (the opponents fly for PIT.FACTION, which has none).
--   The winner is paid the purse. Every bout is recorded in the fight log (BOUT, source "pit").
-- Rumors point crews at it, roughly. Test: tests/world/pit.lua.

require("ragtag/world/combat/bout.lua")
require("ragtag/world/combat/match.lua")

PIT = PIT or {}
local U = 1000

-- The pit boss's People entry (met the first time a crew talks to him; flag pit_met_pitboss).
if SCIDB and SCIDB.defineProfile then
    SCIDB.defineProfile("pitboss_profile", {
        who  = "pitboss",
        image = "ragtag/img/people/pitboss.png",   -- tools/make_portraits.py
        name = "Sione Taufa",
        desc = "The pit boss at the Pit, the fighting ring south of the Deep Shroud.\n\n" ..
               "A dockyard prize fighter before the Settlement War, and built like one still. Books the bouts, " ..
               "keeps the odds on a battered slate and pays every purse in clean credits, the same day, every " ..
               "time. Unhurried, friendly, and always sizing up the crew in front of him as if he might have " ..
               "to fight them.\n\n" ..
               "He has three rules for the ring and enforces all of them himself.",
        kv = {["Role"] = "Pit boss, the Pit", ["Formerly"] = "Dockyard prize fighter",
              ["Manner"] = "Easy-going, watchful", ["Known for"] = "Paying every purse"},
    })
end

PIT.REGION      = "the Pit"
PIT.STATION     = "The Pit"
PIT.BOSS        = "Sione Taufa"   -- the pit boss (tools/portraits: pitboss)
PIT.FACTION     = "Pit Fighters"
PIT.RING_R      = 7.5        -- U: the middle of the asteroid band
PIT.BAND_U      = 0.45       -- U: half the band's width
PIT.ASTEROIDS   = 170        -- dense: a ship that crosses the band hits rock (each one blows for 35)
PIT.OPEN_ANGLE  = 270        -- degrees, 0 = up, clockwise: the opening faces west, towards the station
PIT.OPEN_WIDTH  = 28         -- degrees (about 3.7U of the band)
PIT.INSIDE_U    = 6.8        -- inside the ring: nearer the centre than this
PIT.WALL_U      = 6.5        -- the opponents are held inside this (PIT.holdInside), just short of the rocks
PIT.OUTSIDE_U   = 8.6        -- out of the ring: further than this (the band itself is neither)
PIT.SPAWN_U     = 5          -- the opponents start this far out, across from the opening
PIT.COUNTDOWN   = 60         -- seconds to get inside after signing
PIT.SIGNUP_U    = 20         -- a crew signs up from within this distance of the ring's centre
PIT.COOLDOWN    = 120        -- seconds after a bout before the same ship may fight again
PIT.OFFER_SECS  = 300        -- an offer stands this long (asking again shows the same three)
PIT.MIN_TIER    = 2
-- The opponents: the Drift's own enemy types (Corsairs, Shroud Raiders, Relic drones, Concord).
PIT.TYPES = {"MT52 Hornet", "Adder MK5", "Adder MK8", "Piranha F12", "Phobos T3", "Phobos M3P", "Nirvana R5",
             "WX-Lindworm", "Stalker Q7", "Stalker R7", "Atlantis X23"}
-- The purse: PURSE_RATE x the opponents' threat (EHP + 30 x DPS, MATCH.typePower), times the slot's
-- premium for the risk, rounded to 25 and kept within PURSE_MIN..PURSE_MAX.
-- History: raised x3 on 2026-11-27 (the risk, and missiles at 15 cr each to restock) to rate 1.5 and premiums
-- 1.0 / 1.15 / 1.35. Lowered 2026-12-10 (the user: bouts paid several times what jobs do, and were rated easy):
-- rate 1.0, and a wider premium (1.0 / 1.3 / 1.7) so the harder cards are worth taking. The first logged
-- bouts would now pay about 450 (easy), 1,075 (good match) and 1,000 (hard; a lighter group) cr.
-- Docked at the pit boss's station a ship is repaired (1 hull a second), recharged and sold missiles,
-- like at any port.
PIT.PURSE_RATE  = 1.0
PIT.PREMIUM     = {easy = 1.0, match = 1.3, hard = 1.7}
PIT.PURSE_MIN, PIT.PURSE_MAX = 300, 9000

-- Skill: each ship's own rating for the Pit (its record's pit_skill: MATCH's r, the crews' damage scaled
-- by it), so a crew that wins easily is offered tougher cards. After each bout that was fought, how hard it
-- was ("strain", 0 a walkover to 1 lost) is set against what the slot should feel like (PIT.EXPECT), and
-- the skill moves by exp(PIT.LEARN x (expected - strain)), limited to PIT.STEP_MIN..STEP_MAX a bout and
-- PIT.SKILL_MIN..SKILL_MAX in all. Strain is the crew's 1-5 rating when given ((n - 1) / 4); else from the
-- stats, hull above all (a little hull lost is a bad fight): 0.7 x hull lost (all of it at 20% of max)
-- + 0.3 x the worse of shields and energy drawn down. A lost bout is strain 1. A ship with no skill yet
-- replays its Pit bouts in the fight log.
PIT.SKILL_DEFAULT, PIT.SKILL_MIN, PIT.SKILL_MAX = 1.0, 0.5, 4.0
PIT.LEARN = 0.8
PIT.STEP_MIN, PIT.STEP_MAX = 0.8, 1.3
-- What each slot should feel like, as strain. Aimed at hard fights (the user, 2026-12-20: "we want to target hard
-- battles, so we should gravitate toward that, not drop away from it"): a good match should feel hard (rating 4 =
-- 0.75, holds), a good fight (3) makes the next offers harder, and only far too hard (5) eases them. Was easy 0.25,
-- match 0.55, hard 0.8 (a "hard" match lowered the skill: 1.04 -> 0.89 at the 2026-12-20 playtest).
PIT.EXPECT = {easy = 0.5, match = 0.75, hard = 0.9}
PIT.HULL_FULL_PCT = 20

PIT.RUMORS = {
    "There's money in fighting, if you've got the hull for it. Someone runs bouts south of the Deep Shroud. Purses paid in clean credits.",
    "A crew I know came back from the Pit with a thousand credits and half a ship. Somewhere below the Deep Shroud, they said. Not as far as the Maw.",
    "They call it the Pit. A ring of rock out past the Rim, south of the Shroud's deep end. You fight whoever the pit boss puts in front of you.",
    "Don't take a stock freighter to the Pit. The pit boss won't even talk to you until you've spent real money on that hull.",
}

-- Spectators: luxury yachts parked round the outside of the ring in small parties (three, two, two and one
-- on her own), there to watch and bet. Each session a party settles somewhere near its usual spot (`angle`,
-- give or take PIT.PARTY_JITTER degrees, PIT.SPECTATOR_U to PIT.SPECTATOR_FAR out) and its yachts park
-- loosely round that point, each pointing at the ring give or take PIT.FACING_JITTER degrees. Always clear
-- of the opening and the station. Indestructible and idle; one that goes missing comes back to its party.
PIT.SPECTATOR_U, PIT.SPECTATOR_FAR = 10.0, 11.8
PIT.PARTY_JITTER  = 12      -- degrees round the ring
PIT.PARTY_SPREAD  = 0.9     -- U: how far a yacht parks from its party's point
PIT.YACHT_GAP     = 0.45    -- U: no two yachts closer than this
PIT.FACING_JITTER = 15      -- degrees off pointing straight at the ring
PIT.OPENING_CLEAR = 35      -- degrees either side of the opening kept free of yachts
PIT.YACHT = "Luxury Yacht"   -- ship_templates.lua; a Flavia stands in where that is not loaded
PIT.PARTIES = {
    {id = "high_rollers", angle = 40},    -- three
    {id = "officials",    angle = 140},   -- two
    {id = "traders",      angle = 205},   -- two
    {id = "veteran",      angle = 330},   -- one, on her own
}
PIT.SPECTATORS = {
    {party = "high_rollers", fac = "Independent", cs = "Gilded Wake",
     scan = "Registered to a Lumen shipping family. Here to watch the fights and bet on them: the observation lounge is full, and so is the bar."},
    {party = "high_rollers", fac = "Independent", cs = "Lady Fortune",
     scan = "A gambling syndicate's yacht. It takes bets from the other spectators and has never been known to lose money on a night."},
    {party = "high_rollers", fac = "Concord",     cs = "Off the Record",
     scan = "Registered to a Concord official, here to watch the fights and bet on them. Officially, it is not here. Unofficially, it has a large bet on the next bout."},
    {party = "officials",    fac = "Concord",     cs = "Recess",
     scan = "Concord-registered, transponder dimmed. Senate staff on a 'fact-finding' trip, here to watch and betting heavily on the house."},
    {party = "officials",    fac = "Concord",     cs = "Discretion",
     scan = "A Concord diplomatic yacht that has filed no flight plan. Here to watch, bet, and not be seen doing either."},
    {party = "traders",      fac = "Independent", cs = "Silk Margin",
     scan = "A trader's yacht, out to watch and bet. Its owner keeps a book on every crew that fights here."},
    {party = "traders",      fac = "Independent", cs = "Golden Hour",
     scan = "A Rim magnate's yacht, here to watch the fights and bet on them; the magnate's private bookmaker is aboard."},
    {party = "veteran",      fac = "Independent", cs = "Second Wind",
     scan = "A retired fighter's yacht. She fought here once; now she watches, bets, and heckles over open comms."},
}
PIT.SPECTATOR_LINES = {
    '"Ten thousand on the next bout. Don\'t make me regret it."',
    '"We\'re here for the show. Make it a good one."',
    '"Odds are against you, friend. That\'s what makes it interesting."',
    '"Win or lose, the drinks are on the house. The house always wins."',
}

local P = {id = "pit", name = "The Pit"}

-- The ring's centre: the region's (VERSE.at only knows stations and places, not regions).
function PIT.centre()
    if PIT._cx then return PIT._cx, PIT._cy end
    for _, r in ipairs(VERSE.REGIONS or {}) do
        if r.name == PIT.REGION then
            PIT._cx, PIT._cy = r.x * U, r.y * U
            return PIT._cx, PIT._cy
        end
    end
    error("the Pit: no region named " .. PIT.REGION)
end
local _centre = PIT.centre

local function _distU(e)
    local cx, cy = _centre()
    local x, y = e:getPosition()
    return math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / U
end

-- A point on the ring at `angle` (0 = up, clockwise) and `r_u` from the centre.
local function _at(angle, r_u)
    local cx, cy = _centre()
    local a = math.rad(angle)
    return cx + math.sin(a) * r_u * U, cy - math.cos(a) * r_u * U
end

local function _inOpening(angle)
    local d = math.abs(((angle - PIT.OPEN_ANGLE) + 180) % 360 - 180)
    return d <= PIT.OPEN_WIDTH / 2
end

function PIT.isInside(e) return RT.valid(e) and _distU(e) < PIT.INSIDE_U end
function PIT.isOutside(e) return (not RT.valid(e)) or _distU(e) > PIT.OUTSIDE_U end

-- The opponents' wall (playtest, 2026-12-20: they ran right at the start of a bout, likely the engine's path-finding
-- routing round the rocks or out through the opening). There is no navigation barrier in the engine, so an opponent
-- beyond PIT.WALL_U of the centre is put back on it every frame, its outward motion taken away; it slides along the
-- wall and comes back at the crew. The crew's own ship is free (leaving the ring still forfeits).
function PIT.holdInside(s)
    if not RT.valid(s) then return end
    local cx, cy = _centre()
    local x, y = s:getPosition()
    local d = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2)
    local lim = PIT.WALL_U * U
    if d <= lim or d <= 0 then return end
    local nx, ny = (x - cx) / d, (y - cy) / d
    s:setPosition(cx + nx * lim, cy + ny * lim)
    pcall(function()
        local vx, vy = s:getVelocity()
        local out = vx * nx + vy * ny
        if out > 0 then s.components.physics.velocity = {vx - out * nx, vy - out * ny} end
    end)
end

-- ── The ring ─────────────────────────────────────────────────────────────────
-- Asteroids blow up when something hits them, so the ring wears down. Between bouts it is filled up
-- again to PIT.ASTEROIDS (never on top of a ship).
function PIT.fillRing(st)
    st.rocks = st.rocks or {}
    local kept = {}
    for _, a in ipairs(st.rocks) do if RT.valid(a) then kept[#kept + 1] = a end end
    st.rocks = kept
    local tries = 0
    while #st.rocks < PIT.ASTEROIDS and tries < PIT.ASTEROIDS * 4 do
        tries = tries + 1
        local angle = math.random() * 360
        if not _inOpening(angle) then
            local x, y = _at(angle, PIT.RING_R + (math.random() * 2 - 1) * PIT.BAND_U)
            local clear = true
            for _, o in ipairs(getObjectsInRadius(x, y, 400)) do
                if o.components and o.components.typename ~= nil then clear = false end   -- a ship or station
            end
            if clear then
                st.rocks[#st.rocks + 1] = Asteroid():setPosition(x, y):setSize(80 + math.random() * 140)
            end
        end
    end
    PIT.placeMarkers(st)
    return #st.rocks
end

-- The route planner's fence (the user, 2026-12-20: "a barrier, naturally, like how they avoid mines"). The engine's
-- AI plans its routes round anything with an avoid_object (the rocks have one, so today the only way out is the
-- opening). PIT.MARKERS invisible markers (a position and an avoid range, nothing else: no model, blip or body) all
-- round the band, the opening included, overlapping, so an AI ship's routes stay inside; the crew's ship, flown by
-- hand, never plans and passes freely. It shapes routes only: PIT.holdInside stays as the backstop.
PIT.MARKERS = 48
PIT.MARKER_RANGE = 700       -- world units: neighbours (about 1U apart) overlap; the inner edge about 6.8U out
function PIT.placeMarkers(st)
    st.markers = st.markers or {}
    for i = 1, PIT.MARKERS do
        if not RT.valid(st.markers[i]) then
            local x, y = _at((i - 1) * 360 / PIT.MARKERS, PIT.RING_R)
            local e = createEntity()
            e.components.transform = {}
            e:setPosition(x, y)
            e.components.avoid_object = {range = PIT.MARKER_RANGE}
            st.markers[i] = e
        end
    end
end

-- The bearing (0 = up, clockwise) from the ring's centre to (x, y), and the distance in U.
local function _bearingFromCentre(x, y)
    local cx, cy = _centre()
    return math.deg(math.atan(x - cx, -(y - cy))) % 360, math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2) / U
end

local function _nearOpening(angle, clear)
    return math.abs(((angle - PIT.OPEN_ANGLE) + 180) % 360 - 180) < clear
end

-- Where a party settles this session: near its usual angle, at a random distance in the spectator band.
local function _partyPoint(st, party)
    st.party_at = st.party_at or {}
    local p = st.party_at[party.id]
    if p then return p.x, p.y end
    local angle = party.angle + (math.random() * 2 - 1) * PIT.PARTY_JITTER
    local x, y = _at(angle, PIT.SPECTATOR_U + 0.4 + math.random() * (PIT.SPECTATOR_FAR - PIT.SPECTATOR_U - 0.8))
    st.party_at[party.id] = {x = x, y = y}
    return x, y
end

-- A parking spot for one yacht of `party`: loosely round the party's point, in the spectator band, clear of
-- the opening and at least PIT.YACHT_GAP from every other yacht.
local function _yachtSpot(st, party)
    local px, py = _partyPoint(st, party)
    local fallback
    for _ = 1, 40 do
        local a, r = math.random() * 2 * math.pi, (0.3 + math.random() * 0.7) * PIT.PARTY_SPREAD * U
        local x, y = px + math.cos(a) * r, py + math.sin(a) * r
        local ang, d = _bearingFromCentre(x, y)
        fallback = fallback or {x, y}
        if d >= PIT.SPECTATOR_U and d <= PIT.SPECTATOR_FAR and not _nearOpening(ang, PIT.OPENING_CLEAR) then
            local clear = true
            for _, o in pairs(st.spectators) do
                if RT.valid(o) then
                    local ox, oy = o:getPosition()
                    if (ox - x) ^ 2 + (oy - y) ^ 2 < (PIT.YACHT_GAP * U) ^ 2 then clear = false end
                end
            end
            if clear then return x, y end
        end
    end
    return fallback[1], fallback[2]
end

-- The spectators: placed once, and any that went missing put back with their party (between bouts).
function PIT.placeSpectators(st)
    st.spectators = st.spectators or {}
    local tmpl = (__ship_templates and __ship_templates[PIT.YACHT]) and PIT.YACHT or "Flavia"
    local parties = {}
    for _, p in ipairs(PIT.PARTIES) do parties[p.id] = p end
    local n = 0
    for i, d in ipairs(PIT.SPECTATORS) do
        if not RT.valid(st.spectators[i]) then
            local x, y = _yachtSpot(st, parties[d.party])
            local s = CpuShip():setTemplate(tmpl):setFaction(d.fac):setCallSign(d.cs):setPosition(x, y)
            local from = _bearingFromCentre(x, y)
            s:setHeading((from + 180 + (math.random() * 2 - 1) * PIT.FACING_JITTER) % 360)   -- roughly at the ring
            s:setCanBeDestroyed(false)
            RT.hideFromRelay(s)   -- Independent: it would light up Relay's map
            s:setScanningParameters(1, 1)
            s:setDescriptions("A luxury yacht, parked by the ring.", d.scan)
            s:orderIdle()
            s:setCommsScript(""):setCommsFunction(function()
                setCommsMessage(PIT.SPECTATOR_LINES[math.random(#PIT.SPECTATOR_LINES)])
            end)
            st.spectators[i] = s
        end
        n = n + 1
    end
    return n
end

-- ── Factions and money ───────────────────────────────────────────────────────
local function _faction()
    local f = getFactionInfo(PIT.FACTION)
    if f == nil then
        f = FactionInfo():setName(PIT.FACTION):setLocaleName(PIT.FACTION)
        f:setGMColor(200, 70, 70)
        f:setDescription("Fighters booked by the Pit. Hostile in the ring, and only in the ring.")
    end
    local ind = getFactionInfo("Independent")
    if ind then f:setEnemy(ind) end
    return f
end

function PIT.purse(offer)
    local threat = 0
    for _, name in ipairs(offer.group) do
        local pw = MATCH.typePower(name)
        threat = threat + pw.ehp + 30 * pw.dps
    end
    local v = PIT.PURSE_RATE * threat * (PIT.PREMIUM[offer.slot] or 1)
    v = math.floor(v / 25 + 0.5) * 25
    return math.max(PIT.PURSE_MIN, math.min(PIT.PURSE_MAX, v))
end

-- ── Skill (see PIT.SKILL_DEFAULT) ────────────────────────────────────────────
-- How hard a fight was, 0 (a walkover) to 1 (lost): the crew's rating when it has one, else the stats.
function PIT.strain(row)
    if row.rating then
        local n = tonumber(row.rating) or 3
        if (row.v or 1) < 2 then n = n + 1 end   -- version 1 rows were rated 1-3
        return math.max(0, math.min(1, (n - 1) / 4))
    end
    if row.outcome ~= "won" then return 1 end
    local hull = math.min(1, (row.hull_lost_pct or 0) / PIT.HULL_FULL_PCT)
    local drawn = math.max((100 - (row.min_shield_pct or 100)) / 100, (100 - (row.energy_min_pct or 100)) / 100)
    return math.max(0, math.min(1, 0.7 * hull + 0.3 * drawn))
end

-- The skill after one more bout (`row`), from `r` before it.
function PIT.nextSkill(r, row)
    local expect = PIT.EXPECT[row.slot] or PIT.EXPECT.match
    local step = math.exp(PIT.LEARN * (expect - PIT.strain(row)))
    step = math.max(PIT.STEP_MIN, math.min(PIT.STEP_MAX, step))
    return math.max(PIT.SKILL_MIN, math.min(PIT.SKILL_MAX, r * step))
end

-- A ship's skill. The first time, its Pit bouts in the fight log are replayed (by callsign).
function PIT.skill(ship)
    local rec = RT.shipRecord(ship)
    if not rec then return PIT.SKILL_DEFAULT end
    if rec.pit_skill then return rec.pit_skill end
    local r, name = PIT.SKILL_DEFAULT, RT.valid(ship) and ship:getCallSign() or nil
    for _, row in ipairs(BOUT.rows()) do
        if row.source == "pit" and row.ship == name and (row.outcome == "won" or row.outcome == "lost") then
            r = PIT.nextSkill(r, row)
        end
    end
    rec.pit_skill = r
    return r
end

-- A bout was fought (or rated): move the ship's skill. A rating after the fact re-does that bout's step
-- from the skill it had before (only for the ship's latest bout).
function PIT.learn(ship, row)
    local rec = RT.shipRecord(ship)
    if not rec or not row then return end
    if row.skill_before == nil then
        row.skill_before = PIT.skill(ship)
        rec.pit_last = row.session .. ":" .. row.seq
    elseif rec.pit_last ~= row.session .. ":" .. row.seq then
        return   -- an older bout: too late to change the skill by it
    end
    rec.pit_skill = PIT.nextSkill(row.skill_before, row)
    row.skill_after = math.floor(rec.pit_skill * 100 + 0.5) / 100
    BOUT.save()
    RT.saveCampaign()
end

BOUT.on_rated[#BOUT.on_rated + 1] = function(row)
    if row.source ~= "pit" then return end
    for _, p in ipairs(RT.players) do
        if RT.valid(p) and p:getCallSign() == row.ship then PIT.learn(p, row) end
    end
end

-- The three opponents for a ship: the same three while PIT.OFFER_SECS last (no re-rolling by hailing).
function PIT.offers(st, ship)
    st.offers = st.offers or {}
    local o = st.offers[ship]
    if o and getScenarioTime() - o.at < PIT.OFFER_SECS then return o.list end
    local list = MATCH.offer(PIT.TYPES, {ship}, PIT.skill(ship)) or {}
    for _, x in ipairs(list) do x.purse = PIT.purse(x) end
    st.offers[ship] = {at = getScenarioTime(), list = list}
    return list
end

-- ── A bout ───────────────────────────────────────────────────────────────────
local function _shipLines(ship, text)
    if not RT.valid(ship) then return end
    for _, pos in ipairs({"relay", "helms", "weapons", "operations", "single"}) do
        pcall(function()
            if text then ship:addCustomInfo(pos, "pit_" .. pos, text, 30) else ship:removeCustom("pit_" .. pos) end
        end)
    end
end

local function _log(ship, text, color)
    if RT.valid(ship) then ship:addToShipLog("[The Pit] " .. text, color or "#E0A060") end
end

-- A crew the pit boss won't book for a while, and what he says (a story's call: the Rigged arc's thrown fight that
-- fooled nobody). This session only.
PIT._barred = PIT._barred or {}   -- ship -> {till, text}
function PIT.bar(ship, secs, text)
    if RT.valid(ship) then PIT._barred[ship] = {till = getScenarioTime() + (secs or 0), text = text} end
end
function PIT.unbar(ship) PIT._barred[ship] = nil end
function PIT.barredFor(ship)
    local b = ship and PIT._barred[ship]
    if b and getScenarioTime() < b.till then return b end
    if ship then PIT._barred[ship] = nil end
    return nil
end

-- Why a ship can't sign up now, or nil.
function PIT.whyNot(st, ship)
    if not RT.valid(ship) then return "No ship." end
    local bar = PIT.barredFor(ship)
    if bar then return bar.text or '"Not today. Not you."' end
    if JOBS and JOBS.maxTier(ship) < PIT.MIN_TIER then
        return '"That tub? Come back when you\'ve put a thousand credits of steel on it. I don\'t book funerals."'
    end
    if st.bout then
        return st.bout.ship == ship and '"You\'re already booked. Get in the ring."'
            or '"Ring\'s busy. Watch, bet, or wait your turn."'
    end
    local cd = (st.cooldown or {})[ship]
    if cd and getScenarioTime() < cd then
        return string.format('"Patch up first. I\'ll have another one for you in %d seconds."', math.ceil(cd - getScenarioTime()))
    end
    if _distU(ship) > PIT.SIGNUP_U then return '"Come out to the ring and ask me again. I book crews I can see."' end
    return nil
end

-- Sign `ship` up for `offer`: the opponents appear across the ring, and the countdown starts.
function PIT.signUp(st, ship, offer)
    local why = PIT.whyNot(st, ship)
    if why then return false, why end
    _faction()
    local enemies = {}
    local n = #offer.group
    local opposite = (PIT.OPEN_ANGLE + 180) % 360
    for i, name in ipairs(offer.group) do
        local spread = (i - (n + 1) / 2) * 12   -- degrees apart round the far side
        local x, y = _at(opposite + spread, PIT.SPAWN_U)
        local s = CpuShip():setTemplate(name):setFaction(PIT.FACTION):setPosition(x, y)
        s:setHeading(PIT.OPEN_ANGLE)   -- facing the opening
        s:setCallSign(JOBS and JOBS.corsairName and JOBS.corsairName() or name)
        s:setCommsScript(""):setCommsFunction(function() setCommsMessage('"Save your breath for the ring."') end)
        s:orderStandGround()   -- hostile, but they hold their ground until the crew comes in
        enemies[#enemies + 1] = s
    end
    local b = {ship = ship, enemies = enemies, slot = offer.slot, purse = offer.purse, group = offer.group,
               r_value = offer.r_value, phase = "countdown", signed_at = getScenarioTime(),
               deadline = getScenarioTime() + PIT.COUNTDOWN}
    st.bout = b
    st.offers[ship] = nil
    log(string.format("[PIT] %s booked %s (%s, R %.2f): purse %d", ship:getCallSign(), MATCH.groupText(offer.group),
        offer.slot, offer.r_value or 0, offer.purse))
    _log(ship, string.format("Booked: %s, purse %d cr. You have %d seconds to get inside the ring, through the "
        .. "opening. Leave the ring and you lose.", MATCH.groupText(offer.group), offer.purse, PIT.COUNTDOWN))
    RT.emit("pit_bout", {ship = ship:getCallSign(), phase = "booked", opponents = MATCH.groupText(offer.group),
        slot = offer.slot, purse = offer.purse}, "normal")
    return true
end

-- The opponents stop fighting: no longer hostile, and they fly off and go.
local function _standDown(b)
    for _, s in ipairs(b.enemies) do
        if RT.valid(s) then
            s:setFaction("Independent")
            RT.hideFromRelay(s)
            local x, y = s:getPosition()
            local cx, cy = _centre()
            s:orderFlyTowardsBlind(x + (x - cx) * 3, y + (y - cy) * 3)
        end
    end
    b.leaving_until = getScenarioTime() + 40
end

-- What the pit boss says when a bout is over, by how it ended (`b` the bout, `name` the opponent who ran).
-- No hail for a yield (the crew is on the line already) or a lost ship (nobody to hail).
PIT.BOSS_SAYS = {
    beaten  = function(b) return string.format('"Now THAT is a fight. The crowd\'s on its feet and the books are a mess. '
        .. '%d credits on your account. Dock and patch up; I\'ll have another card for you."', b.purse) end,
    ran     = function(b, name) return string.format('"%s turned tail and ran out of my ring. Coward\'s purse is yours: '
        .. '%d credits. They won\'t be fighting here again."', name or "Your opponent", b.purse) end,
    left    = function() return '"You left the ring. Rules are rules: that\'s a forfeit, and no purse. '
        .. 'The crowd paid to see a fight, not a retreat. Come back when you mean it."' end,
    no_show = function() return '"Clock ran out and you never came through the gate. Forfeit. My fighters got paid '
        .. 'to stand there, and you made me look bad in front of the yachts."' end,
}

-- The pit boss hails the crew with the result. A hail can't get through while the crew has a channel open
-- (often still the sign-up talk with the pit boss), so it is tried again every second for
-- PIT.HAIL_RETRY_SECS; only then does it go to the ship log. Returns whether a hail is on its way.
PIT.HAIL_RETRY_SECS = 30
PIT._hails = PIT._hails or {}

local function _trySend(h)
    local boss = RT.find(PIT.STATION)
    return RT.valid(boss) and RT.valid(h.ship) and boss:sendCommsMessage(h.ship, h.text) and true or false
end

function PIT.hailResult(b, reason, name)
    local say = PIT.BOSS_SAYS[reason]
    if not say or not RT.valid(b.ship) then return false end
    local h = {ship = b.ship, text = say(b, name), give_up = getScenarioTime() + PIT.HAIL_RETRY_SECS}
    if not _trySend(h) then PIT._hails[#PIT._hails + 1] = h end
    return true
end

-- After a bout that was fought, the pit boss asks the crew how it was: his result hail carries the question and the
-- five ratings as replies (BOUT.RATINGS), so the fight log gets the crew's verdict every time (the user,
-- 2026-12-09). The hail is an openCommsTo: answering it runs the station's comms, where PIT.hook puts the result
-- and the question first. It is tried every second while the crew's comms are busy; after PIT.ASK_RETRY_SECS a log
-- line asks the crew to call him. Until rated, the question opens every talk with the pit boss. Rated on Relay's
-- buttons or by the GM instead, it is dropped. The rating teaches the ship's Pit skill (BOUT.on_rated, PIT.learn).
PIT.ASK_RETRY_SECS = 60
PIT.ASK_REMIND_SECS = 30   -- unrated this long after the first hail's window: he hails once more
PIT.ASK ='"Before you patch up: how was that fight, honestly? I set your next card by it."'
PIT.THANKS = {
    [1] = '"Too easy? Then I\'ve wasted your time. The next card has teeth."',
    [2] = '"Easy, huh. I\'ll push you a bit harder next time."',
    [3] = '"That\'s what the yachts pay for. More like that, then."',
    [4] = '"A hard one. Good. I won\'t go much harder."',
    [5] = '"Too much? Fair enough. I\'ll find you a fairer fight."',
}
PIT._asks = PIT._asks or {}   -- ship -> {row, said, give_up, next_try, hailed}

-- The crew's question, if any: nil once the fight is rated (here, on Relay's buttons or by the GM).
function PIT.pendingAsk(ship)
    local a = PIT._asks[ship]
    if a and a.row and a.row.rating == nil then return a end
    PIT._asks[ship] = nil
    return nil
end

local function _tryAsk(ship)
    local boss = RT.find(PIT.STATION)
    if not (RT.valid(boss) and RT.valid(ship)) then return false end
    local ok, opened = pcall(function() return boss:openCommsTo(ship) end)
    return ok and opened == true
end

-- Ask the crew of `ship` to rate the bout in `row`, after the result `said` (the pit boss's words, or nil).
function PIT.askRating(ship, row, said)
    if not (RT.valid(ship) and row) then return false end
    local a = {row = row, said = said, give_up = getScenarioTime() + PIT.ASK_RETRY_SECS}
    PIT._asks[ship] = a
    a.hailed = _tryAsk(ship)
    a.next_try = getScenarioTime() + 1
    return true
end

-- The question's page in a talk with the pit boss: the result (once), the question and the five ratings.
function PIT.askPage(ship, a)
    local text = PIT.ASK
    if a.said and not a.said_shown then text = a.said .. "\n\n" .. PIT.ASK end
    a.said_shown = true
    setCommsMessage(text)
    for _, r in ipairs(BOUT.RATINGS) do
        local n, label = r[1], r[2]
        addCommsReply(label, function()
            BOUT.rate(a.row, n, "crew")
            BOUT.clearRating(ship)
            PIT._asks[ship] = nil
            _log(ship, "Fight rated: " .. label .. ". The pit boss has it.", "#C0C0C0")
            setCommsMessage(PIT.THANKS[n] or '"Noted."')
            addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
        end)
    end
end

-- Every frame: the hails still waiting for the crew's comms to be free.
function PIT.tickHails(now)
    for i = #PIT._hails, 1, -1 do
        local h = PIT._hails[i]
        if not RT.valid(h.ship) then
            table.remove(PIT._hails, i)
        elseif now >= (h.next_try or 0) then
            h.next_try = now + 1
            if _trySend(h) then
                table.remove(PIT._hails, i)
            elseif now >= h.give_up then
                _log(h.ship, "Pit boss: " .. h.text, "#E0A060")
                table.remove(PIT._hails, i)
            end
        end
    end
    -- The questions not yet put to the crew.
    for ship, a in pairs(PIT._asks) do
        if not RT.valid(ship) or not PIT.pendingAsk(ship) then
            PIT._asks[ship] = nil
        elseif a.hailed and not a.reminded and now >= (a.give_up or 0) + PIT.ASK_REMIND_SECS then
            -- Still unrated (the hail declined or closed): one reminder hail, tried like the first.
            a.reminded, a.hailed = true, false
            a.give_up, a.next_try = now + PIT.ASK_RETRY_SECS, now
        elseif not a.hailed and now >= (a.next_try or 0) then
            a.next_try = now + 1
            if _tryAsk(ship) then
                a.hailed = true
            elseif now >= a.give_up then
                a.hailed = true   -- stop trying: the question waits for the crew's next call
                _log(ship, (a.said and ("Pit boss: " .. a.said .. " ") or "")
                    .. "He wants a word about the fight: hail the Pit.", "#E0A060")
                a.said_shown = true
            end
        end
    end
end

-- The bout is over. outcome: "won" or "lost"; why: the ship-log line; reason: how it ended (PIT.BOSS_SAYS:
-- the pit boss hails the crew with it), name: the opponent who ran.
function PIT.finish(st, outcome, why, reason, name)
    local b = st.bout
    if not b then return end
    st.bout = nil
    st.cooldown = st.cooldown or {}
    st.cooldown[b.ship] = getScenarioTime() + PIT.COOLDOWN
    _standDown(b)
    st.leaving = st.leaving or {}
    st.leaving[#st.leaving + 1] = b
    _shipLines(b.ship, nil)
    local ask_row   -- a bout that was fought: the pit boss asks the crew to rate it
    if b.rec then
        -- The fight log, and the ship's skill moves by it (a bout never fought, or ended by the GM, teaches nothing).
        for _, row in ipairs(BOUT.finish(b.rec, outcome)) do
            if RT.valid(b.ship) and (outcome == "won" or outcome == "lost") then
                PIT.learn(b.ship, row)
                ask_row = row
            end
        end
    end
    if outcome == "won" then
        RT.addCredits(b.purse, "the Pit: purse", b.ship)
        if ACH and ACH.award then ACH.award("pit_winner") end
        if STATS and STATS.inc then STATS.inc("pit_wins", 1) end   -- (Champion of the Pit: 10)
    end
    -- A yield is answered on the channel already open (PIT.hook asks there); otherwise the pit boss hails with the
    -- result and the question. A bout never fought gets the plain result hail (in the ship log too); no hail, a log line.
    if ask_row and reason ~= "yield" then
        local say = PIT.BOSS_SAYS[reason]
        PIT.askRating(b.ship, ask_row, say and say(b, name) or nil)
    elseif ask_row then
        PIT._asks[b.ship] = {row = ask_row, hailed = true, give_up = getScenarioTime()}
    elseif not PIT.hailResult(b, reason, name) and not PIT.BOSS_SAYS[reason] then
        if outcome == "won" then _log(b.ship, why .. string.format(" The purse is yours: %d cr.", b.purse), "#80FF80")
        else _log(b.ship, why .. " No purse.", "#FF8080") end
    end
    RT.emit("pit_bout", {ship = RT.valid(b.ship) and b.ship:getCallSign() or "?", phase = outcome, why = why,
        reason = reason, purse = b.purse, slot = b.slot}, "normal")
end

local function _liveEnemies(b)
    local out = {}
    for _, s in ipairs(b.enemies) do if RT.valid(s) then out[#out + 1] = s end end
    return out
end

function PIT.tick(st, now)
    -- Opponents of finished bouts go once they are well away.
    for i = #(st.leaving or {}), 1, -1 do
        local b = st.leaving[i]
        if now > (b.leaving_until or 0) then
            for _, s in ipairs(b.enemies) do if RT.valid(s) then s:destroy() end end
            table.remove(st.leaving, i)
        end
    end
    local b = st.bout
    if not b then
        if now > (st.next_fill or 0) then st.next_fill = now + 60; PIT.fillRing(st); PIT.placeSpectators(st) end
        return
    end
    if not RT.valid(b.ship) then return PIT.finish(st, "lost", "The ship was lost.", "destroyed") end
    for _, s in ipairs(_liveEnemies(b)) do PIT.holdInside(s) end   -- they never leave the ring
    if b.phase == "countdown" then
        local left = math.ceil(b.deadline - now)
        _shipLines(b.ship, string.format("The Pit: get in! %d s", math.max(0, left)))
        if PIT.isInside(b.ship) then
            b.phase, b.entered_at = "fighting", now
            for _, s in ipairs(_liveEnemies(b)) do RT.orderAttack(s, b.ship, PIT.isInside) end
            b.rec = BOUT.start{source = "pit", ships = {b.ship}, enemies = _liveEnemies(b),
                info = {slot = b.slot, predicted_r = math.floor((b.r_value or 0) * 100 + 0.5) / 100, purse = b.purse,
                        skill_r = math.floor(PIT.skill(b.ship) * 100 + 0.5) / 100}}
            _shipLines(b.ship, "The Pit: FIGHT")
            _log(b.ship, "The gate's shut. Fight!", "#FFD060")
            RT.emit("pit_bout", {ship = b.ship:getCallSign(), phase = "fighting"}, "normal")
        elseif now >= b.deadline then
            return PIT.finish(st, "lost", "You never came into the ring. Forfeit.", "no_show")
        end
        return
    end
    -- Fighting.
    BOUT.tick(b.rec, now)
    if PIT.isOutside(b.ship) then return PIT.finish(st, "lost", "You left the ring. Forfeit.", "left") end
    for _, s in ipairs(_liveEnemies(b)) do
        if PIT.isOutside(s) then
            return PIT.finish(st, "won", s:getCallSign() .. " ran out of the ring: the bout is yours.", "ran", s:getCallSign())
        end
        -- Keep them on the crew (orders can drift after a target is lost).
        RT.orderAttack(s, b.ship, PIT.isInside)   -- (and its launches in the ring)
    end
    if #_liveEnemies(b) == 0 then return PIT.finish(st, "won", "Every opponent is down.", "beaten") end
end

-- ── The pit boss (the station's comms) ───────────────────────────────────────
PIT.RULES = "The rules: you get " .. PIT.COUNTDOWN .. " seconds to get inside the ring, and there's one way in, the "
    .. "opening by my station. Rock's dense everywhere else and it bites. Once you're in, you stay in: leave the "
    .. "ring and you lose. They stay in too: if one of mine runs, you win. What dies in there is nobody's "
    .. "business but ours. Win and the purse is yours."

-- Bouts are booked in person (the user, 2026-12-28: so the crew sees who else is at the station): docked at the pit
-- boss's station. PIT.signUp itself doesn't ask (the GM and the tests book from anywhere).
PIT.DOCK_TO_BOOK = true
PIT.DOCK_FIRST = '"Dock with my station first. I book crews I can look in the eye."'

function PIT.hook(source, target)
    if not RT.isPlayer(source) then return end
    local st = WORLD.state("pit")
    if not st then return end
    local ship = RT.playerShip(source) or source
    if st.bout and st.bout.ship == ship then
        addCommsReply("We yield.", function()
            PIT.finish(st, "lost", "You yielded.", "yield")
            local a = PIT.pendingAsk(ship)
            if a then
                a.said = '"Smart. Live to fight another day. No purse, mind."'
                PIT.askPage(ship, a)
            else
                setCommsMessage('"Smart. Live to fight another day. No purse, mind."')
                addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
            end
        end)
        return
    end
    -- A fight not yet rated: the pit boss asks first (his result hail, or any later call).
    local a = PIT.pendingAsk(ship)
    if a then
        PIT.askPage(ship, a)
        return
    end
    addCommsReply("Talk to the pit boss", function()
        -- Meeting him: his profile goes into the Science database (People), once.
        if SCIDB and SCIDB.meet and SCIDB.meet("pit", "pitboss_profile") then
            log("[PIT] " .. PIT.BOSS .. "'s profile added to the Science database")
        end
        local why = PIT.whyNot(st, ship)
        if not why and PIT.DOCK_TO_BOOK and not ship:isDocked(target) then why = PIT.DOCK_FIRST end
        if why then
            setCommsMessage(why)
            addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
            return
        end
        local offers = PIT.offers(st, ship)
        local lines = {'"Sione Taufa. I run the Pit. Looking for work with your fists? I\'ve got three on the card '
            .. 'for you."', "", PIT.RULES, ""}
        for _, o in ipairs(offers) do
            lines[#lines + 1] = string.format("%s: %s. Purse %d cr.", o.label, MATCH.groupText(o.group), o.purse)
        end
        setCommsMessage(table.concat(lines, "\n"))
        for _, o in ipairs(offers) do
            local offer = o
            addCommsReply(string.format("%s: %s (%d cr)", offer.label, MATCH.groupText(offer.group), offer.purse), function()
                setCommsMessage(string.format('"%s for %d credits. Last chance to walk away."\n\n%s',
                    MATCH.groupText(offer.group), offer.purse, PIT.RULES))
                addCommsReply("Sign us up.", function()
                    local ok, why2 = PIT.signUp(st, ship, offer)
                    setCommsMessage(ok and string.format('"Booked. They\'re in the ring now. You\'ve got %d seconds. Go."',
                        PIT.COUNTDOWN) or why2)
                end)
                addCommsReply("Not this one.", function(s2, t2) RT.stationComms(s2, t2) end)
            end)
        end
        addCommsReply("Not today.", function(s2, t2) RT.stationComms(s2, t2) end)
    end)
end

-- ── Open or closed (the GM's switch) ─────────────────────────────────────────
-- The plugin on is the Pit open. Off, it is gone altogether: the pit boss's station, the ring, the yachts,
-- the rumors and any bout (WORLD.disable runs P.cleanup). On again, it is all put back (P.init). For this
-- session only, like every World Plugins switch. The region's name stays on the map and in the Science DB.
function PIT.isOpen() return WORLD.isEnabled("pit") end

function PIT.setOpen(on)
    if on then WORLD.enable("pit") else WORLD.disable("pit") end
    log("[PIT] " .. (on and "opened" or "closed") .. " by the GM")
end

-- The pit boss's station, built again from the universe data after a close (its comms hooks kept).
function PIT.restoreStation()
    if RT.valid(RT.find(PIT.STATION)) then return RT.find(PIT.STATION) end
    for _, d in ipairs(VERSE.STATIONS or {}) do
        if d.cs == PIT.STATION then
            local old = RT.stations[d.cs]
            local s = RT.station({template = d.tmpl, faction = d.fac, callsign = d.cs, x = d.x * U, y = d.y * U,
                shop = d.shop or false, flavor = d.flavor, description = d.desc})
            RT.stations[d.cs].concord = d.concord or false
            if old then RT.stations[d.cs].hooks = old.hooks end
            s:setCanBeDestroyed(false)
            return s
        end
    end
end

local function _clearWorld(st)
    for _, a in ipairs(st.rocks or {}) do if RT.valid(a) then a:destroy() end end
    for _, m in pairs(st.markers or {}) do if RT.valid(m) then m:destroy() end end
    st.markers = {}
    for _, s in pairs(st.spectators or {}) do if RT.valid(s) then s:destroy() end end
    for _, b in ipairs(st.leaving or {}) do
        for _, s in ipairs(b.enemies) do if RT.valid(s) then s:destroy() end end
    end
    st.rocks, st.spectators, st.leaving = {}, {}, {}
    local stn = RT.find(PIT.STATION)
    if RT.valid(stn) then stn:destroy() end   -- a scripted destroy: no "station destroyed" report
end

-- The GM's "Pit status": open or closed, and for each ship whether the pit boss will book it, and why not.
function PIT.statusText()
    local lines = {}
    if not PIT.isOpen() then
        lines[1] = "THE PIT: CLOSED by the GM. The station, the ring, the yachts and its rumors are gone; "
            .. "\"The Pit: CLOSED\" in this menu opens it again."
        return table.concat(lines, "\n")
    end
    local st = WORLD.state("pit") or {}
    local need = JOBS and JOBS.TIER_SPEND and JOBS.TIER_SPEND[PIT.MIN_TIER] or 1000
    lines[#lines + 1] = "THE PIT: OPEN. The station, the ring and the yachts are always there while it is open; "
        .. string.format("the pit boss books a ship once it has %d cr of upgrades (job tier %d).", need, PIT.MIN_TIER)
    lines[#lines + 1] = ""
    RT.forEachPlayer(function(p)
        local spend = RT.upgradeSpend(p)
        local tier = JOBS and JOBS.maxTier(p) or 0
        local why
        if tier < PIT.MIN_TIER then
            why = string.format("not yet: %d more cr of upgrades", need - spend)
        elseif st.bout and st.bout.ship == p then
            why = "fighting now (" .. st.bout.phase .. ")"
        elseif st.bout then
            why = "can sign up once the ring is free (another ship's bout)"
        elseif (st.cooldown or {})[p] and getScenarioTime() < st.cooldown[p] then
            why = string.format("can sign up in %d s (cooldown after a bout)", math.ceil(st.cooldown[p] - getScenarioTime()))
        elseif _distU(p) > PIT.SIGNUP_U then
            why = string.format("can sign up: fly within %dU of the ring and talk to the pit boss (now %.0fU)",
                PIT.SIGNUP_U, _distU(p))
        else
            why = "can sign up now: talk to the pit boss"
        end
        lines[#lines + 1] = string.format("%s: %d cr of upgrades (tier %d, needs %d). %s.", p:getCallSign(), spend,
            tier, need, why:sub(1, 1):upper() .. why:sub(2))
    end)
    local b = st.bout
    lines[#lines + 1] = ""
    lines[#lines + 1] = b and string.format("Bout: %s vs %s (%s), purse %d cr.", RT.valid(b.ship) and b.ship:getCallSign()
        or "?", MATCH.groupText(b.group), b.phase, b.purse) or "No bout running."
    lines[#lines + 1] = string.format("Rumors pointing at it: %d (seeds, any station).",
        RUMORS and RUMORS.countCategory and RUMORS.countCategory("PIT") or 0)
    return table.concat(lines, "\n")
end

-- ── The plugin ───────────────────────────────────────────────────────────────
function P.init(st)
    _faction()
    PIT.restoreStation()   -- after a close
    pcall(PIT.seedWins)    -- (wins from before the counter, once per campaign)
    st.offers, st.cooldown, st.leaving = {}, {}, {}
    PIT.fillRing(st)
    PIT.placeSpectators(st)
    st.next_fill = getScenarioTime() + 60
    if not PIT._hooked then   -- the station's hooks outlive a close (restoreStation keeps them)
        PIT._hooked = true
        RT.addStationHook(PIT.STATION, PIT.hook)
    end
    if RUMORS and RUMORS.add then
        RUMORS.removeCategory("PIT")
        for i, text in ipairs(PIT.RUMORS) do
            RUMORS.add({id = "pit_rumor_" .. i, text = text, priority = 1, category = "PIT"})
        end
    end
end

-- The pit boss's station stays off Relay's map, like the yachts: an Independent station shares its
-- radar with the crews (friendly), which lit up the whole ring. Seen only when the crew is near it.
function PIT.hideStation(st)
    local stn = RT.find(PIT.STATION)
    if RT.valid(stn) then
        RT.hideFromRelay(stn)
        st.station_hidden = true
    end
end

function P.update(st, delta, now)
    if not st.station_hidden then PIT.hideStation(st) end
    PIT.tick(st, now)
    PIT.tickHails(now)
end

-- Every player ship gone (WORLD.shipsLost): the bout is lost, and logged.
function P.shipsLost(st, now)
    if st.bout then PIT.finish(st, "lost", "The ship was lost.", "destroyed") end
end

function P.cleanup(st)
    if st.bout then PIT.finish(st, "lost", "The Pit closed.", "closed") end
    if RUMORS and RUMORS.removeCategory then RUMORS.removeCategory("PIT") end
    PIT._hails = {}
    PIT._asks = {}
    _clearWorld(st)
end

function P.gmMenu(add, showSelf)
    local open = PIT.isOpen()
    add(open and "The Pit: OPEN" or "The Pit: CLOSED", function()
        PIT.setOpen(not open)
        showSelf()
    end)
    add("Pit status", function() addGMMessage(PIT.statusText()) end)
    if not open then return end
    local st = WORLD.state("pit") or {}
    local b = st.bout
    add(b and string.format("Bout: %s vs %s (%s)", RT.valid(b.ship) and b.ship:getCallSign() or "?",
            MATCH.groupText(b.group), b.phase) or "No bout running", function() end)
    if b then
        add("End bout (no result)", function()
            st.bout = nil
            _standDown(b)
            st.leaving[#st.leaving + 1] = b
            _shipLines(b.ship, nil)
            if b.rec then BOUT.finish(b.rec, "stopped") end
            showSelf()
        end)
    end
    add(string.format("Refill the ring (%d rocks)", #(st.rocks or {})), function() PIT.fillRing(st); showSelf() end)
    RT.forEachPlayer(function(p)
        add(string.format("%s: crew %s", p:getCallSign(), BOUT.crewOf(p) > 0 and tostring(BOUT.crewOf(p)) or "-"),
            function() BOUT.nextCrew(p); showSelf() end)
        -- The ship's skill, and the GM's 1-5 verdict on its last Pit fight (for a GM playing alone, too).
        local row
        for _, r in ipairs(BOUT.rows()) do
            if r.source == "pit" and r.ship == p:getCallSign() and r.session == BOUT.session then row = r end
        end
        add(string.format("%s: skill %.2f%s", p:getCallSign(), PIT.skill(p),
            row and (row.rating and string.format(" (last fight rated %d)", row.rating) or " (rate last fight)") or ""), function()
            if not row then return end
            clearGMFunctions()
            addGMFunction("← The Pit", showSelf)
            for _, rt in ipairs(BOUT.RATINGS) do
                local n = rt[1]
                addGMFunction(rt[2] .. (row.rating == n and " ■" or ""), function()
                    BOUT.rate(row, n, "gm")
                    BOUT.clearRating(p)
                    showSelf()
                end)
            end
        end)
    end)
end

-- Bouts won in the Pit, this campaign: STATS "pit_wins", counted from 2026-12-23. Wins from before then are taken from
-- the fight log once (rows for the Pit, won, by a ship of this campaign: the log is the server's, shared by campaigns).
PIT.WINS_FOR_CHAMPION = 10
function PIT.seedWins()
    if not (STATS and STATS.get and STATS.inc) or STATS.get("pit_wins_seeded") > 0 then return end
    STATS.inc("pit_wins_seeded", 1)
    local names, c = {}, RT.campaign or {}
    if c.ship_name then names[c.ship_name] = true end
    for _, e in ipairs(type(c.extra_ships) == "table" and c.extra_ships or {}) do
        if type(e) == "table" and e.name then names[e.name] = true end
    end
    local n = 0
    for _, row in ipairs(BOUT.rows()) do
        if row.source == "pit" and row.outcome == "won" and names[row.ship] then n = n + 1 end
    end
    if n > 0 then STATS.inc("pit_wins", n) end
end

if ACH and ACH.define then
    ACH.define{id = "pit_winner", name = "Blood on the Rocks", category = "combat",
        desc = "Win a bout in the Pit."}
    ACH.define{id = "pit_champion", name = "Champion of the Pit", category = "combat",   -- (the user, 2026-12-23)
        desc = "Win " .. PIT.WINS_FOR_CHAMPION .. " bouts in the Pit.",
        check = function() return STATS.get("pit_wins") >= PIT.WINS_FOR_CHAMPION end}
end

WORLD.register(P)
