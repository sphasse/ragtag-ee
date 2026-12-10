-- ee/ragtag/world/shared/battle.lua
-- BATTLE: set-piece battles between two lines of NPC ships, fought over a few invisible combat
-- points so they stay spread out instead of collapsing into one mass. Worked out in the Battle Lab
-- (scenarios/_battlelab) and used by it, by the Corsair arc's battle at Blackwater and, through
-- BATTLE.annex (missions/boneyard/annex.lua: the missions layer's), by the Boneyard arc's fight at the
-- Ashgrave Annex.
--
--   local b = BATTLE.new{x = cx, y = cy, points = 5, spacing_u = 1.5, hulls = {...}, topup = {"b"},
--                        line_heading = 180, norm_hulls = BATTLE.REF_HULLS}
--   b:spawn("a", "Atlantis X23", "Concord Hostile", "CNS Writ", x, y, 90)   -- side "a" or "b"
--   b:spawn("b", "MT52 Hornet", "Corsairs", "Raider 7", x, y, 0, {impulse = 156, beam_damage = 12})
--   b:start()            -- ships spawned before start() wait frozen (no impulse, no turning)
--   b:tick(now)          -- every frame: retargeting and missile top-ups, every RETARGET_EVERY s
--   b:alive("a")         -- live ships on a side
--
-- The rules:
-- * No warp or jump drive for any ship of the battle.
-- * Speeds are normalized: each hull's impulse, turn rate and acceleration are mapped linearly
--   from the range the battle's hulls have stock (`hulls`, measured once; or `norm_hulls`, so one
--   battle keeps another's speeds) onto BATTLE.NORM; then BATTLE.HULL_TWEAKS adjusts single hulls;
--   then the side's impulse multiplier. spawn's `over` replaces single stats for one ship
--   (impulse, turn, accel) and sets its beam damage (beam_damage).
-- * The combat points sit on a line through (x, y), spacing_u apart, running towards line_heading
--   (degrees, 0 = north; default 180: a north-south line, point 1 northernmost). Each side's ships,
--   ordered along that line, are mapped proportionally onto them, so ships head straight across
--   rather than through each other's lanes. A ship spawned after start() joins the nearest point
--   that has live enemies (fewest of its own side on a tie); assign(side) re-deals a whole side.
-- * A ship whose point has no living enemy targeting it moves to the nearest point that has some.
-- * Ships of the sides listed in `topup` refill their missiles when down to TOPUP_AT (beamless
--   missile boats otherwise leave the fight to look for a restock once they run dry).

BATTLE = BATTLE or {}

BATTLE.NORM = {
    impulse = {80, 120},   -- forward impulse
    turn    = {15, 28},    -- degrees per second
    accel   = {15, 25},    -- forward (and reverse) acceleration
}
BATTLE.HULL_TWEAKS = {
    ["Piranha F12"] = {turn = 1.3, accel = 1.3},   -- broadside boats need to swing round
}
-- The Battle Lab's hulls: the speed range every Concord battle group is normalized over, so the
-- Concord flies the same in every battle (Atlantis X23 80, Phobos T3 104, Adder MK5 120 impulse).
BATTLE.REF_HULLS = {"Atlantis X23", "Phobos T3", "Adder MK5", "Piranha F12"}
BATTLE.TOPUP_AT       = 0.25
BATTLE.RETARGET_EVERY = 2

local U = 1000
local MISSILES = {"Homing", "HVLI", "EMP", "Nuke", "Mine"}

local Battle = {}
Battle.__index = Battle

-- Stock stats of each hull into `st` (from throwaway ships, far away). Unless `stats_only`, the
-- hulls also set the range each stat is normalized over.
local function measure(st, hulls, stats_only)
    st = st or {hulls = {}, impulse = {math.huge, -math.huge}, turn = {math.huge, -math.huge}, accel = {math.huge, -math.huge}}
    for _, hull in ipairs(hulls) do
        if not st.hulls[hull] then
            local s = CpuShip():setTemplate(hull):setPosition(0, -900000)
            local v = {impulse = (s:getImpulseMaxSpeed()), turn = s:getRotationMaxSpeed(), accel = s:getAcceleration()}
            s:destroy()
            st.hulls[hull] = v
            if not stats_only then
                for stat, x in pairs(v) do
                    st[stat][1] = math.min(st[stat][1], x)
                    st[stat][2] = math.max(st[stat][2], x)
                end
            end
        end
    end
    return st
end

function BATTLE.new(opts)
    local b = setmetatable({
        x = opts.x or 0, y = opts.y or 0,
        n_points = opts.points or 5, spacing_u = opts.spacing_u or 1.5,
        line_heading = opts.line_heading or 180,
        sides = {a = {}, b = {}}, mult = {a = 1, b = 1},
        topup = {}, started = false, next_tick = 0, retargets = 0, topups = 0,
    }, Battle)
    for _, side in ipairs(opts.topup or {}) do b.topup[side] = true end
    b.stock = measure(nil, opts.norm_hulls or opts.hulls or {})
    measure(b.stock, opts.hulls or {}, opts.norm_hulls ~= nil)   -- with norm_hulls: stats only, the range stays
    b:layout()
    return b
end

-- A hull's final stat: normalized, then its tweak.
function Battle:stat(hull, stat)
    local v = self.stock.hulls[hull]
    if not v then return nil end
    local lo, hi = self.stock[stat][1], self.stock[stat][2]
    local a, z = BATTLE.NORM[stat][1], BATTLE.NORM[stat][2]
    local x = hi > lo and a + (v[stat] - lo) / (hi - lo) * (z - a) or z
    local t = BATTLE.HULL_TWEAKS[hull]
    return x * (t and t[stat] or 1)
end

-- The unit vector along the points' line (heading 0 = north, 90 = east; y grows southward).
function Battle:axis()
    local h = math.rad(self.line_heading)
    return math.sin(h), -math.cos(h)
end

function Battle:layout()
    local ux, uy = self:axis()
    self.points = {}
    for k = 1, self.n_points do
        local d = (k - (self.n_points + 1) / 2) * self.spacing_u * U
        self.points[k] = {self.x + ux * d, self.y + uy * d}
    end
end

local function speeds(self, r)
    r.ship:setImpulseMaxSpeed(r.fwd * self.mult[r.side], r.rev)
    r.ship:setRotationMaxSpeed(r.turn)
    r.ship:setAcceleration(r.accel, r.accel)
end

-- Spawn one ship of a side; frozen until start() if the battle has not started (frozen, not idle:
-- an idle ship can turn away from the enemy and then take a long time to swing back; playtest),
-- else it joins a point at once (enlist). `over` (optional): {impulse =, turn =, accel =} replace
-- those stats, beam_damage sets every beam's damage. Returns the ship and its record.
function Battle:spawn(side, hull, faction, name, x, y, heading, over)
    if not self.stock.hulls[hull] then measure(self.stock, {hull}, true) end   -- not listed up front: stats only
    over = over or {}
    local s = CpuShip():setTemplate(hull):setFaction(faction):setCallSign(name)
    s:setPosition(x, y):setHeading(heading)
    s:setWarpDrive(false)
    pcall(function() s:setJumpDrive(false) end)
    if over.beam_damage then
        for i = 0, 15 do
            local range = s:getBeamWeaponRange(i)
            if range and range > 0 then
                s:setBeamWeapon(i, s:getBeamWeaponArc(i), s:getBeamWeaponDirection(i), range,
                    s:getBeamWeaponCycleTime(i), over.beam_damage)
            end
        end
    end
    local _, rev = s:getImpulseMaxSpeed()
    local r = {ship = s, side = side, hull = hull, rev = rev,
               fwd = over.impulse or self:stat(hull, "impulse"), turn = over.turn or self:stat(hull, "turn"),
               accel = over.accel or self:stat(hull, "accel")}
    self.sides[side][#self.sides[side] + 1] = r
    if self.started then
        speeds(self, r)
        self:enlist(r)
    else
        s:setImpulseMaxSpeed(0, 0):setRotationMaxSpeed(0)
        s:orderIdle()
    end
    return s, r
end

function Battle:defend(r)
    local p = self.points[r.pos]
    r.ship:orderDefendLocation(p[1], p[2])
end

-- Map a side's ships, ordered along the points' line by where they are, proportionally onto them.
function Battle:assign(side)
    local ships = {}
    for _, r in ipairs(self.sides[side]) do if r.ship:isValid() then ships[#ships + 1] = r end end
    local ux, uy = self:axis()
    local along = {}
    for _, r in ipairs(ships) do
        local x, y = r.ship:getPosition()
        along[r] = x * ux + y * uy
    end
    table.sort(ships, function(p, q) return along[p] < along[q] end)
    local n = #ships
    for i, r in ipairs(ships) do
        r.pos = n > 1 and math.floor((i - 1) * (self.n_points - 1) / (n - 1) + 0.5) + 1 or (self.n_points + 1) // 2
        self:defend(r)
    end
end

function Battle:start()
    if self.started then return end
    self.started = true
    for _, side in ipairs({"a", "b"}) do
        for _, r in ipairs(self.sides[side]) do if r.ship:isValid() then speeds(self, r) end end
        self:assign(side)
    end
end

function Battle:alive(side)
    local n = 0
    for _, r in ipairs(self.sides[side]) do if r.ship:isValid() then n = n + 1 end end
    return n
end

function Battle:ships(side)
    local out = {}
    for _, r in ipairs(self.sides[side]) do if r.ship:isValid() then out[#out + 1] = r.ship end end
    return out
end

local function hasEnemies(k, enemies)
    for _, e in ipairs(enemies) do
        if e.pos == k and e.ship:isValid() then return true end
    end
    return false
end

-- A ship joining after start(): the nearest point that has live enemies (any point if none do),
-- the one with fewest of its own side on a tie.
function Battle:enlist(r)
    local enemies = self.sides[r.side == "a" and "b" or "a"]
    local any_live = false
    for k = 1, self.n_points do if hasEnemies(k, enemies) then any_live = true; break end end
    local x, y = r.ship:getPosition()
    local best, best_d, best_n
    for k = 1, self.n_points do
        if not any_live or hasEnemies(k, enemies) then
            local p = self.points[k]
            local d = math.floor(math.sqrt((p[1] - x) ^ 2 + (p[2] - y) ^ 2) / 500)   -- 0.5U buckets: near-ties
            local n = 0
            for _, f in ipairs(self.sides[r.side]) do if f ~= r and f.pos == k and f.ship:isValid() then n = n + 1 end end
            if not best or d < best_d or (d == best_d and n < best_n) then best, best_d, best_n = k, d, n end
        end
    end
    r.pos = best
    self:defend(r)
end

-- Ships whose point has no living enemy targeting it move to the nearest point that has some.
function Battle:retarget(side, other)
    local enemies = self.sides[other]
    local live = {}
    for k = 1, self.n_points do if hasEnemies(k, enemies) then live[#live + 1] = k end end
    if #live == 0 then return end
    for _, r in ipairs(self.sides[side]) do
        if r.ship:isValid() and r.pos and not hasEnemies(r.pos, enemies) then
            local best, best_d = {}, math.huge
            for _, k in ipairs(live) do
                local d = math.abs(k - r.pos)
                if d < best_d then best, best_d = {k}, d elseif d == best_d then best[#best + 1] = k end
            end
            r.pos = best[math.random(#best)]
            self:defend(r)
            self.retargets = self.retargets + 1
        end
    end
end

function Battle:topUp(side)
    for _, r in ipairs(self.sides[side]) do
        local s = r.ship
        if s:isValid() then
            local have, max = 0, 0
            for _, w in ipairs(MISSILES) do
                local m = s:getWeaponStorageMax(w) or 0
                if m > 0 then max = max + m; have = have + (s:getWeaponStorage(w) or 0) end
            end
            if max > 0 and have <= max * BATTLE.TOPUP_AT then
                for _, w in ipairs(MISSILES) do
                    local m = s:getWeaponStorageMax(w) or 0
                    if m > 0 then s:setWeaponStorage(w, m) end
                end
                self.topups = self.topups + 1
            end
        end
    end
end

function Battle:tick(now)
    if not self.started or now < self.next_tick then return end
    self.next_tick = now + BATTLE.RETARGET_EVERY
    self:retarget("a", "b")
    self:retarget("b", "a")
    for side in pairs(self.topup) do self:topUp(side) end
end

-- Live changes (the Battle Lab's GM buttons).
function Battle:setImpulse(side, mult)
    self.mult[side] = mult
    if not self.started then return end
    for _, r in ipairs(self.sides[side]) do if r.ship:isValid() then speeds(self, r) end end
end

function Battle:setSpacing(u)
    self.spacing_u = u
    self:layout()
    for _, side in ipairs({"a", "b"}) do
        for _, r in ipairs(self.sides[side]) do if r.ship:isValid() and r.pos then self:defend(r) end end
    end
end

-- Remove every ship of the battle.
function Battle:clear()
    for _, side in ipairs({"a", "b"}) do
        for _, r in ipairs(self.sides[side]) do
            if r.ship:isValid() then
                pcall(function() r.ship:setCanBeDestroyed(true) end)
                r.ship:destroy()
            end
        end
        self.sides[side] = {}
    end
end

