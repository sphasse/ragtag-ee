-- ee/ragtag/missions/boneyard/annex.lua
-- BATTLE.annex: the Annex battle, the Boneyard arc's climax, built on BATTLE (ragtag/world/shared/battle.lua,
-- loaded by core). Required by missions/boneyard.lua and by the Battle Lab's Annex mode (scenario 63, parked
-- in scenarios/_battlelab/), so tuning found there carries over. Also registers the Relic Active faction.
--
-- Side a: a Concord battle group (Concord Hostile) spawns active on a line 15U north-west of the
-- Annex, running north-east to south-west, and heads for five combat points on a line 3U
-- north-west of it. Side b: small, fast Relic drones (Relic Active: enemies of the Concord only)
-- come out of the two Boneyard nebulae north-east and south-west of the Annex; every drone that
-- dies is replaced from the nebula it came from while any Concord ship is left. Once armed, the
-- Annex's own lasers fire on the nearest Concord ship in range. Once the last Concord ship is gone,
-- the drones fall back to defend the Annex (until more Concord spawn). All positions are relative to the
-- Annex, in U; bearings in degrees (0 = north).

local U = 1000

-- Relic Active: war drones with IFF override. Hostile to Concord forces only; neutral to Independent and
-- Corsairs so the player can observe without being targeted. Made by VERSE.setupFactions.
VERSE.addFaction{name = "Relic Active", color = {230, 210, 70},
    desc = "Relic war drones with targeting override active. Concord transponders designated hostile.",
    enemies = {"Concord", "Concord Hostile"}}

BATTLE.ANNEX = {
    -- The command ship is the middle one (CNS Vanguard, as before); hulls repeat for bigger groups.
    concord_hulls = {"Atlantis X23", "Phobos T3", "Atlantis X23", "Phobos T3", "Atlantis X23", "Phobos T3", "Atlantis X23"},
    concord_names = {"Edict", "Statute", "Decree", "Mandate", "Writ", "Summons", "Levy", "Remand", "Injunction",
                     "Distraint", "Tariff", "Retribution"},
    command_name  = "CNS Vanguard",
    command_hull  = "Phobos T3",
    concord       = 7,
    drones        = 24,
    bearing       = 315,   -- both lines are north-west of the Annex ...
    concord_u     = 15,    -- ... the Concord's starting line this far out,
    points_u      = 3,     -- ... the combat points this far,
    line_heading  = 45,    -- ... and both run north-east / south-west (45 degrees, not north-south).
    ship_gap_u    = 2,     -- between Concord ships on the starting line
    spacing_u     = 1.5,   -- between combat points
    points        = 5,
    -- Drone gates: just inside the Boneyard nebulae north-east (12.5U) and south-west (11.5U) of
    -- the Annex, the far side of each cloud. The south-west gate keeps 6.6U from Ashgrave's centre
    -- (radius 3.4U); drones appear within gate_scatter_u of a gate.
    gates         = {{7.2, -10.2}, {-10.1, 5.6}},
    gate_scatter_u = 1.2,
    drone_hull    = "MT52 Hornet",   -- a small fighter, yellow like the Relic's other drones
    drone_beam    = 18,              -- 3x a stock drone's 6 (Ktlitan Drone, Stalker); 12 could not break an Atlantis X23
    drone_speed   = 1.5,             -- x the fastest Concord ship's impulse (no warp)
    drone_turn    = 30,
    drone_accel   = 35,
    lasers        = {count = 3, range = 4500, cycle = 3, damage = 16},  -- the Annex's, once armed (8 was too weak; 32 made it the first pick and took apart the fleet: playtest 2026-11-22)
}

local Annex = {}
Annex.__index = Annex

local function bearingXY(x, y, bearing, d)
    local h = math.rad(bearing)
    return x + math.sin(h) * d, y - math.cos(h) * d
end

-- annex: the station entity; opts override BATTLE.ANNEX fields.
function BATTLE.annex(annex, opts)
    local cfg = setmetatable(opts or {}, {__index = BATTLE.ANNEX})
    local ax, ay = annex:getPosition()
    local px, py = bearingXY(ax, ay, cfg.bearing, cfg.points_u * U)
    local hulls = {cfg.drone_hull, cfg.command_hull}
    for _, h in ipairs(cfg.concord_hulls) do hulls[#hulls + 1] = h end
    local b = BATTLE.new{x = px, y = py, points = cfg.points, spacing_u = cfg.spacing_u,
                         line_heading = cfg.line_heading, hulls = hulls, norm_hulls = BATTLE.REF_HULLS}
    b:start()   -- every ship spawns active
    local fastest = 0
    for _, h in ipairs(hulls) do
        if h ~= cfg.drone_hull then fastest = math.max(fastest, b:stat(h, "impulse")) end
    end
    return setmetatable({cfg = cfg, annex = annex, ax = ax, ay = ay, b = b,
        concord = {}, drones = {}, quota = {0, 0}, serial = 0, replaced = 0,
        drone_impulse = fastest * cfg.drone_speed, armed = false, next_at = 0}, Annex)
end

-- Spawn n Concord ships on the starting line, facing the Annex. Returns them; the command ship
-- (the middle one) is also self.cmd.
function Annex:spawnConcord(n)
    local cfg = self.cfg
    n = n or cfg.concord
    local cx, cy = bearingXY(self.ax, self.ay, cfg.bearing, cfg.concord_u * U)
    local mid = (n + 1) // 2
    local out = {}
    for i = 1, n do
        local x, y = bearingXY(cx, cy, cfg.line_heading, (i - (n + 1) / 2) * cfg.ship_gap_u * U)
        local cmd = i == mid and not (self.cmd and self.cmd:isValid())
        local hull = cmd and cfg.command_hull or cfg.concord_hulls[(i - 1) % #cfg.concord_hulls + 1]
        local name = cmd and cfg.command_name or ("CNS " .. cfg.concord_names[(#self.concord) % #cfg.concord_names + 1])
        local s = self.b:spawn("a", hull, "Concord Hostile", name, x, y, (cfg.bearing + 180) % 360)
        s:setWeaponStorageMax("Nuke", 0):setWeaponStorage("Nuke", 0)
        if cmd then self.cmd = s end
        self.concord[#self.concord + 1] = s
        out[#out + 1] = s
    end
    self.b:assign("a")
    if self.home then   -- the drones were guarding the Annex: back to the points
        self.home = false
        self.b:assign("b")
    end
    return out
end

function Annex:spawnDrone(k)
    local cfg = self.cfg
    local g = cfg.gates[k]
    local sc = cfg.gate_scatter_u * U
    local x = self.ax + g[1] * U + random(-sc, sc)
    local y = self.ay + g[2] * U + random(-sc, sc)
    self.serial = self.serial + 1
    local heading = (math.deg(math.atan(self.ay - y, self.ax - x)) + 90) % 360
    local s, r = self.b:spawn("b", cfg.drone_hull, "Relic Active", "Relic drone " .. self.serial, x, y, heading,
        {impulse = self.drone_impulse, turn = cfg.drone_turn, accel = cfg.drone_accel, beam_damage = cfg.drone_beam})
    r.gate = k
    if VERSE and VERSE.droneComms then s:setCommsScript(""):setCommsFunction(VERSE.droneComms) end   -- base64
    self.drones[#self.drones + 1] = s
    return s
end

-- Spawn n drones, alternating between the two gates; each gate keeps its share topped up.
function Annex:spawnDrones(n)
    n = n or self.cfg.drones
    for i = 1, n do
        local k = (i - 1) % 2 + 1
        self.quota[k] = self.quota[k] + 1
        self:spawnDrone(k)
    end
    self.b:assign("b")
    if self.home then self:goHome() end
end

-- No Concord left: every drone defends the Annex.
function Annex:goHome()
    self.home = true
    for _, s in ipairs(self.b:ships("b")) do s:orderDefendTarget(self.annex) end
end

-- The Annex's lasers: the station takes the drones' side (Relic Active: enemies of the Concord
-- only, so they never fire on the crew) and its beams fire on the nearest Concord ship in range.
function Annex:armAnnex()
    if self.armed or not self.annex:isValid() then return end
    self.armed = true
    local L = self.cfg.lasers
    self.annex:setFaction("Relic Active")
    for i = 0, L.count - 1 do
        self.annex:setBeamWeapon(i, 360, i * 360 / L.count, L.range, L.cycle, L.damage)
        pcall(function() self.annex:setBeamWeaponHeatPerFire(i, 0); self.annex:setBeamWeaponEnergyPerFire(i, 0) end)
    end
end

function Annex:aimLasers()
    if not self.armed or not self.annex:isValid() then return end
    local best, best_d = nil, self.cfg.lasers.range
    for _, s in ipairs(self.b:ships("a")) do
        local x, y = s:getPosition()
        local d = math.sqrt((x - self.ax) ^ 2 + (y - self.ay) ^ 2)
        if d <= best_d then best, best_d = s, d end
    end
    self.laser_target = best
    pcall(function() self.annex.components.weapons_target = best and {entity = best} or nil end)
end

function Annex:concordAlive() return self.b:alive("a") end
function Annex:dronesAlive() return self.b:alive("b") end

-- Every frame: the battle's own tick, then once a second: replace dead drones from their gate
-- (while any Concord ship is left) and aim the Annex's lasers.
function Annex:tick(now)
    self.b:tick(now)
    if now < self.next_at then return end
    self.next_at = now + 1
    -- Forget dead drones (in place: the arc's st.rein_drones is this same list), so a long fight
    -- with a steady stream of replacements does not grow every per-tick loop without end.
    for _, list in ipairs({self.b.sides.b, self.drones}) do
        for i = #list, 1, -1 do
            local e = list[i]
            local ship = e.ship or e
            if not ship:isValid() then table.remove(list, i) end
        end
    end
    if self.b:alive("a") > 0 then
        local alive = {0, 0}
        for _, r in ipairs(self.b.sides.b) do
            if r.gate and r.ship:isValid() then alive[r.gate] = alive[r.gate] + 1 end
        end
        for k = 1, 2 do
            for _ = alive[k] + 1, self.quota[k] do
                self:spawnDrone(k)
                self.replaced = self.replaced + 1
            end
        end
    elseif #self.concord > 0 and not self.home and self.annex:isValid() then
        self:goHome()
    end
    self:aimLasers()
end

-- Remove every ship of the battle and disarm the Annex (back to Relic).
function Annex:clear()
    self.b:clear()
    self.concord, self.drones, self.quota, self.cmd, self.home = {}, {}, {0, 0}, nil, false
    if self.armed and self.annex:isValid() then
        pcall(function()
            self.annex.components.weapons_target = nil
            self.annex.components.beam_weapons = nil
            self.annex:setFaction("Relic")
        end)
    end
    self.armed = false
end
