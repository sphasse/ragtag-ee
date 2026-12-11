-- ee/ragtag/world/combat/match.lua
-- MATCH: how hard a fight should be, as a race. Each ship has three numbers: defense (effective hit points:
-- hull + 1.25 x shields), offense (damage a second: beams and missiles) and agility (turn rate, top speed and
-- acceleration). The crews take the enemies on one at a time; for each enemy ship i:
--   a_i      = the crews' agility relative to that ship's (MATCH.agility; 1 = as agile)
--   t_i      = EHP_i / (crew DPS x r x a_i^(K/2))      r: the crews' skill rating (1 = plays as the numbers say)
--   enemy DPS counts as DPS_i x f_type x a_i^(-K/2)     f_type: a measured per-type correction (MATCH.TYPE_FACTOR)
--   T_crews  = the sum of t_i;  T_enemy = crew EHP / the sum of the enemies' DPS
--   R        = T_enemy / T_crews                        above 1 favours the crews; a ship against its twin is 1
-- Agility multiplies both sides of the exchange: the nimbler side lands more and takes less.
-- Reach (MATCH.reachLoss): the side whose beams reach further keeps the other at the edge, so the out-ranged
-- side's beam damage counts for less. Relative, from stock ranges (each side's damage-weighted beam range), and
-- tapering: 1.25 times the reach costs the other side about a third of its beam damage, 1.5 times not much
-- more, never more than MATCH.REACH_CAP; a faster out-ranged side closes, so the loss shrinks by the speed
-- ratio. Missiles are not affected.
-- MATCH.offer builds every group of 1-4 ships from a list of types and picks one near each target R:
-- easy, a good match and hard. MATCH.dialFor finds the difficulty dial (TRIM.dialFactors) that puts a group on
-- a target R. Weights, K and the reach curve are first guesses, to be fitted from the fight log (BOUT,
-- tools/fight_stats.py, tools/combat_lab.py). Loaded by the Combat world plugin (world/combat.lua) and the
-- Combat Arena, not by core. Test: tests/core/bout.lua.

MATCH = MATCH or {}

MATCH.SHIELD_WEIGHT = 1.25    -- shields regenerate: a point of shield is worth a little more than hull
MATCH.FIGHT_SECS    = 90      -- missiles: a ship's whole stock is spread over a fight about this long
MATCH.MAX_GROUP     = 4
MATCH.TARGETS = {             -- target R for each slot, and the order they are offered in
    {slot = "easy",  r = 2.0, label = "Easy"},
    {slot = "match", r = 1.3, label = "Good match"},
    {slot = "hard",  r = 0.9, label = "Hard"},
}
MATCH.NEAR = 5                -- pick at random among this many groups nearest a target (variety) ...
MATCH.TOLERANCE = 0.15        -- ... that are within this of it (|log(R / target)|: about 15%)
-- Damage per missile (EmptyEpsilon's missilesystem.cpp); EMP only hits shields, counted at half.
MATCH.MISSILE_DAMAGE = {Homing = 35, HVLI = 10, Nuke = 160, Mine = 160, EMP = 80}
-- Measured per type: how much harder (above 1) or softer a type fights than its numbers (its damage a second
-- counts this many times). 1 until the fight log says otherwise. From the combat lab's PILOT Veteran series
-- (2026-12-10, a decent-loadout Light Freighter against each type alone, 9 fights each at dials 1.0-1.5):
--   Fiend G4      predicted R 3.4-5.3, yet the pilot lost 2 of 3 or won with 97-99% of its hull gone
--                 (an effective R of about 1): about 4 times its numbers.
--   Atlantis X23  predicted R 0.74-1.08, the pilot lost all 9: at least 1.5 times its numbers.
MATCH.TYPE_FACTOR = {["Fiend G4"] = 4.0, ["Atlantis X23"] = 1.5}
-- Agility (see the top): each ratio's weight in a ship's agility, and K, how much agility counts in the
-- exchange (split evenly between landing hits and taking them). Each ratio is held within 1/AGILITY_CLAMP ..
-- AGILITY_CLAMP (a ship that cannot move at all is not infinitely clumsy). First guesses (2026-12-10).
MATCH.AGILITY_W     = {turn = 0.4, speed = 0.4, accel = 0.2}
MATCH.AGILITY_K     = 0.5
MATCH.AGILITY_CLAMP = 4
-- Reach (see the top): the out-ranged side loses REACH_CAP x (1 - e^(-(q - 1) / REACH_SCALE)) of its beam
-- damage at a reach ratio q: about 32% at 1.25, 43% at 1.5, near the cap by 2. First guesses, from the first
-- Pit fights (2026-11-27: a ship with heavy emitters, 1.4-1.6U beams, won a "hard" bout against four
-- short-beamed ships without losing hull).
MATCH.REACH_CAP   = 0.5
MATCH.REACH_SCALE = 0.25
-- A ship flown by PILOT (ee/ragtag/world/combat/pilot.lua) fights above its numbers: its damage a second counts this many
-- times. First guesses (2026-11-30): one solo crew's duels, rated 2 / 3 / 4, would put them at about 1.0 / 2.5 /
-- 5.4 for R to land on the easy / match / hard targets; set lower as the pilots' missiles were reined in after.
-- The engine's own AI is 1 (and fights below its numbers: the sim series). Fit from the log (duel_skill rows).
MATCH.PILOT_FACTOR = {rookie = 0.8, veteran = 2.0, ace = 4.0}

-- ── One ship's numbers ───────────────────────────────────────────────────────
-- {ehp, dps, beam_dps, reach, reach_w, speed, turn, accel, missile_rate, missile_cap, missile_mult}:
-- effective hit points; damage a second (beams, plus missiles: as fast as the tubes load (missile_rate), but
-- no more than the stock spread over MATCH.FIGHT_SECS (missile_cap)), and the beams' part of it; the longest
-- beam's range and the beams' range weighted by their damage (a long sniper beam beside short main guns counts
-- for little), in world units; impulse speed, turn rate (degrees a second) and acceleration. missile_mult
-- (default 1) scales the missiles' damage (TRIM's mdamage lever is set on each missile in flight, so the ship
-- cannot show it).
function MATCH.power(s, missile_mult)
    local ehp, dps, reach, reach_sum = s:getHullMax() or 0, 0, 0, 0
    pcall(function()
        for i = 0, (s:getShieldCount() or 0) - 1 do ehp = ehp + MATCH.SHIELD_WEIGHT * (s:getShieldMax(i) or 0) end
    end)
    for i = 0, 15 do
        local r = s:getBeamWeaponRange(i)
        if r and r > 0 then
            local cyc = s:getBeamWeaponCycleTime(i)
            if cyc and cyc > 0 then
                local d = (s:getBeamWeaponDamage(i) or 0) / cyc
                dps, reach_sum = dps + d, reach_sum + d * r
            end
            reach = math.max(reach, r)
        end
    end
    local beam_dps = dps
    local reach_w = beam_dps > 0 and reach_sum / beam_dps or reach
    local rate, cap = 0, 0
    local tubes = s:getWeaponTubeCount() or 0
    if tubes > 0 then
        local stock, count = 0, 0
        for w, dmg in pairs(MATCH.MISSILE_DAMAGE) do
            local ok, n = pcall(function() return s:getWeaponStorage(w) end)
            n = ok and n or 0
            if n > 0 then
                stock = stock + n * dmg
                count = count + n
            end
        end
        if count > 0 then
            local load = 0
            for i = 0, tubes - 1 do
                local ok, t = pcall(function() return s:getTubeLoadTime(i) end)
                load = load + ((ok and t and t > 0) and t or 10)
            end
            rate = tubes * (stock / count) / (load / tubes)
            cap = stock / MATCH.FIGHT_SECS
            dps = dps + math.min(rate, cap) * (missile_mult or 1)
        end
    end
    local speed, turn, accel = 0, 0, 0
    pcall(function() speed = (s:getImpulseMaxSpeed()) or 0 end)
    pcall(function() turn = s:getRotationMaxSpeed() or 0 end)
    pcall(function() accel = (s:getAcceleration()) or 0 end)
    return {ehp = ehp, dps = dps, beam_dps = beam_dps, reach = reach, reach_w = reach_w, speed = speed, turn = turn,
            accel = accel, missile_rate = rate, missile_cap = cap, missile_mult = missile_mult or 1}
end

-- A type's numbers, measured once on a ship spawned out of the way (cached).
MATCH._type_cache = {}
function MATCH.typePower(name)
    local c = MATCH._type_cache[name]
    if c then return c end
    local ok, res = pcall(function()
        local s = CpuShip():setTemplate(name):setFaction("Independent"):setPosition(-950000, -950000)
        s:orderIdle()
        local pw = MATCH.power(s)
        s:destroy()
        return pw
    end)
    c = ok and res or {ehp = 1, dps = 0, beam_dps = 0, reach = 0, reach_w = 0, speed = 0, turn = 0, accel = 0,
                       missile_rate = 0, missile_cap = 0, missile_mult = 1}
    MATCH._type_cache[name] = c
    return c
end

-- The crews' side: every live player ship given (default: all). Reach, speed, turn and acceleration are the
-- shortest and the slowest of them (a group can only kite and dodge as well as its weakest ship).
function MATCH.crewPower(ships)
    local c = {ehp = 0, dps = 0, beam_dps = 0, reach = math.huge, reach_w = math.huge, speed = math.huge,
               turn = math.huge, accel = math.huge}
    local n = 0
    for _, p in ipairs(ships or RT.players) do
        if RT.valid(p) then
            local pw = MATCH.power(p)
            n = n + 1
            c.ehp, c.dps, c.beam_dps = c.ehp + pw.ehp, c.dps + pw.dps, c.beam_dps + pw.beam_dps
            for _, k in ipairs({"reach", "reach_w", "speed", "turn", "accel"}) do c[k] = math.min(c[k], pw[k]) end
        end
    end
    if n == 0 then c.reach, c.reach_w, c.speed, c.turn, c.accel = 0, 0, 0, 0, 0 end
    return c
end

-- ── Agility and reach ────────────────────────────────────────────────────────
-- a's agility relative to b's (two power tables): the product of each ratio (turn, speed, accel) to its weight
-- (MATCH.AGILITY_W), each held within 1/AGILITY_CLAMP .. AGILITY_CLAMP. A number either side lacks counts as 1.
function MATCH.agility(a, b)
    local C, x = MATCH.AGILITY_CLAMP, 1
    for k, w in pairs(MATCH.AGILITY_W) do
        local va, vb = a[k], b[k]
        local q = 1
        if va and vb then
            if va <= 0 and vb <= 0 then q = 1
            elseif vb <= 0 then q = C
            elseif va <= 0 then q = 1 / C
            else q = math.max(1 / C, math.min(C, va / vb)) end
        end
        x = x * q ^ w
    end
    return x
end

-- The share of its beam damage the out-ranged side loses (0 .. MATCH.REACH_CAP): `long` and `short` are the
-- two sides' reach (world units), `speed_long` and `speed_short` their speeds. Nothing is lost when either side
-- has no beams.
function MATCH.reachLoss(long, short, speed_long, speed_short)
    if not (long and short) or long <= 0 or short <= 0 or long <= short then return 0 end
    local loss = MATCH.REACH_CAP * (1 - math.exp(-(long / short - 1) / MATCH.REACH_SCALE))
    if (speed_short or 0) > 0 then loss = loss * math.min(1, (speed_long or 0) / speed_short) end
    return loss
end

-- One enemy ship against the crews: the crews' damage a second that lands on it, and its own that lands on
-- them (before r, the type factor and the pilot factor). Both sides' beams are cut by reach, both by agility.
function MATCH.exchange(crew, pw)
    local k2 = MATCH.AGILITY_K / 2
    local ag = MATCH.agility(crew, pw)
    local crew_beam = crew.beam_dps or crew.dps or 0
    local crew_miss = (crew.dps or 0) - crew_beam
    local en_beam = pw.beam_dps or pw.dps or 0
    local en_miss = (pw.dps or 0) - en_beam
    local cr, er = crew.reach_w or crew.reach or 0, pw.reach_w or pw.reach or 0
    if en_beam > 0 and crew_beam > 0 then
        if cr > er then en_beam = en_beam * (1 - MATCH.reachLoss(cr, er, crew.speed, pw.speed))
        elseif er > cr then crew_beam = crew_beam * (1 - MATCH.reachLoss(er, cr, pw.speed, crew.speed)) end
    end
    return (crew_beam + crew_miss) * ag ^ k2, (en_beam + en_miss) * ag ^ (-k2), ag
end

-- R for a group (a list of type names) against the crews' power, with skill rating r (default 1).
function MATCH.ratio(crew, group, r)
    local powers = {}
    for i, name in ipairs(group) do powers[i] = {power = MATCH.typePower(name), name = name} end
    return MATCH.ratioPowers(crew, powers, r)
end

-- The same for ships as they are ({{power = MATCH.power(ship), name = type name, factor = pilot factor}, ...}):
-- a spawned, trimmed group.
function MATCH.ratioPowers(crew, powers, r)
    if (crew.dps or 0) <= 0 or #powers == 0 then return 0 end
    local t_crews, dps = 0, 0
    for _, e in ipairs(powers) do
        local pw = e.power
        local mine, theirs = MATCH.exchange(crew, pw)
        mine = mine * (r or 1)
        if mine <= 0 then return 0 end   -- the crews cannot hurt it (out-ranged and nothing else)
        t_crews = t_crews + (pw.ehp or 0) / mine
        dps = dps + theirs * (MATCH.TYPE_FACTOR[e.name] or 1) * (e.factor or 1)
    end
    if t_crews <= 0 then return 0 end
    if dps <= 0 then return math.huge end
    local t_enemy = crew.ehp / dps
    return t_enemy / t_crews, t_crews, t_enemy
end

-- ── The difficulty dial ──────────────────────────────────────────────────────
-- A type's numbers as they would be at dial D (TRIM.dialFactors: faster, nimbler, quicker to fire and reload).
function MATCH.dialPower(pw, D)
    if not (TRIM and TRIM.dialFactors) then return pw end
    local f = TRIM.dialFactors(D)
    local beam = (pw.beam_dps or 0) * f.fire
    local miss = math.min((pw.missile_rate or 0) * f.reload, pw.missile_cap or 0) * (pw.missile_mult or 1)
    local out = {}
    for k, v in pairs(pw) do out[k] = v end
    out.beam_dps, out.dps = beam, beam + miss
    out.missile_rate = (pw.missile_rate or 0) * f.reload
    out.speed, out.accel, out.turn = (pw.speed or 0) * f.speed, (pw.accel or 0) * f.accel, (pw.turn or 0) * f.turn
    return out
end

-- The dial (TRIM.DIAL_MIN .. TRIM.DIAL_MAX) that puts a group (type names) nearest a target R against the crews
-- (MATCH.crewPower), and the R it gives. Harder dials give lower R, so it is found by halving the interval.
-- Without TRIM: 1 and the group's own R.
function MATCH.dialFor(crew, group, target, r)
    local function R(D)
        local powers = {}
        for i, name in ipairs(group) do powers[i] = {power = MATCH.dialPower(MATCH.typePower(name), D), name = name} end
        return (MATCH.ratioPowers(crew, powers, r))
    end
    if not (TRIM and TRIM.dialFactors) then return 1, R(1) end
    local lo, hi = TRIM.DIAL_MIN, TRIM.DIAL_MAX
    if R(lo) <= target then return lo, R(lo) end
    if R(hi) >= target then return hi, R(hi) end
    for _ = 1, 24 do
        local mid = (lo + hi) / 2
        if R(mid) > target then lo = mid else hi = mid end
    end
    local D = math.floor((lo + hi) / 2 * 100 + 0.5) / 100
    return D, R(D)
end

-- Every group of 1..MATCH.MAX_GROUP ships from `types` (repeats allowed, order ignored).
function MATCH.groups(types)
    local out, cur = {}, {}
    local function walk(from, left)
        if #cur > 0 then
            local g = {}
            for i, v in ipairs(cur) do g[i] = v end
            out[#out + 1] = g
        end
        if left == 0 then return end
        for i = from, #types do
            cur[#cur + 1] = types[i]
            walk(i, left - 1)
            cur[#cur] = nil
        end
    end
    walk(1, MATCH.MAX_GROUP)
    return out
end

-- "2 x Adder MK5, Phobos T3"
function MATCH.groupText(group)
    local counts, order = {}, {}
    for _, n in ipairs(group) do
        if not counts[n] then order[#order + 1] = n end
        counts[n] = (counts[n] or 0) + 1
    end
    table.sort(order)
    local parts = {}
    for _, n in ipairs(order) do parts[#parts + 1] = (counts[n] > 1 and (counts[n] .. " x ") or "") .. n end
    return table.concat(parts, ", ")
end

-- Three opponents for the crews: for each MATCH.TARGETS slot, one group (at random among the
-- MATCH.NEAR nearest its target R, never the same group twice). Returns
-- {{slot, label, target, group, r_value, t_crews, t_enemy}, ...}, or nil when there is nothing to offer.
function MATCH.offer(types, ships, r)
    local crew = MATCH.crewPower(ships)
    if crew.dps <= 0 or #types == 0 then return nil end
    local scored = {}
    for _, g in ipairs(MATCH.groups(types)) do
        local R, tc, te = MATCH.ratio(crew, g, r)
        if R > 0 and R < math.huge then scored[#scored + 1] = {group = g, r_value = R, t_crews = tc, t_enemy = te} end
    end
    if #scored == 0 then return nil end
    -- Slots are filled in order (easy, match, hard); each must be harder than the one before (a lower R),
    -- so the three always read easy > good > hard however few groups fit. Within a slot, a group is picked
    -- at random among the MATCH.NEAR nearest its target that are within MATCH.TOLERANCE of it (variety),
    -- or the nearest one when none is that close.
    local used, out, below = {}, {}, math.huge
    for _, t in ipairs(MATCH.TARGETS) do
        table.sort(scored, function(a, b)
            return math.abs(math.log(a.r_value / t.r)) < math.abs(math.log(b.r_value / t.r))
        end)
        local near, nearest = {}, nil
        for _, s in ipairs(scored) do
            local key = MATCH.groupText(s.group)
            if not used[key] and s.r_value < below then
                nearest = nearest or s
                if math.abs(math.log(s.r_value / t.r)) <= MATCH.TOLERANCE then near[#near + 1] = s end
            end
            if #near >= MATCH.NEAR then break end
        end
        local pick = (#near > 0) and near[math.random(#near)] or nearest
        if pick then below = pick.r_value end
        if pick then
            used[MATCH.groupText(pick.group)] = true
            out[#out + 1] = {slot = t.slot, label = t.label, target = t.r, group = pick.group,
                             r_value = pick.r_value, t_crews = pick.t_crews, t_enemy = pick.t_enemy}
        end
    end
    return out
end
