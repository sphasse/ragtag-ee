-- ee/ragtag/CustomObjects/whale/whale.lua
-- Space whales: peaceful giants that drift around a home point, flapping as they go.
--
-- EmptyEpsilon has no model animation here, so the flap is a flipbook: whale_00.obj .. whale_47.obj
-- are one full stroke. Changing mesh_render.mesh does NOT work: the engine caches the loaded mesh and
-- never reloads it. So every pose is its own visual-only entity, and only the current one has a
-- non-zero scale (scale is re-read on every draw, and replicates to clients).
-- Regenerate the meshes and textures with tools/make_space_whale.py.
--
-- Usage:
--   require("ragtag/CustomObjects/whale/whale.lua")
--   WHALES.spawn{x = x, y = y}                                -- in init()
--   WHALES.spawn{x = x, y = y, size = 4, callsign = "Calf"}
--   WHALES.update(delta)                                      -- in update(delta)

WHALES = WHALES or {}

local ASSETS = "ragtag/CustomObjects/whale/"
local FRAMES = 48
local SONGS = 3             -- song_1.wav .. song_3.wav, from tools/make_whale_sounds.py

-- Any of these can be overridden per whale in spawn{...}.
WHALES.defaults = {
    size = 10,              -- mesh scale; 10 is about 1u nose to tail
    speed = 60,             -- cruising speed (1u = 1000)
    startle_speed = 180,    -- speed while moving away from a ship that got close
    startle_range = 1500,   -- how close a player ship has to be to startle it
    turn_rate = 6,          -- degrees per second
    home_radius = 8000,     -- turns back if it drifts further than this from where it spawned
    flap_period = 4,        -- seconds per fin stroke when cruising
    song_range = 10000,     -- whales sing while a player ship is this close
    song_pitch = 1.0,       -- higher = higher voice (and shorter call)
}

WHALES.list = {}
local _count = 0
local _quiet_until = 0      -- so two whales don't sing over each other
local _sounds = {}          -- playing sound entities, removed once they've finished

-- A sound entity with no transform is replicated to every client and plays once, not positioned,
-- so the volume is set here from the distance. (A positional sound is nearly silent at 10u.)
local function sing(w, d)
    local s = createEntity()
    local near = 1 - math.min(1, d / w.song_range)
    s.components.sfx = {sound = string.format("%ssong_%d.wav", ASSETS, irandom(1, SONGS)),
        volume = 30 + 70 * near, pitch = w.song_pitch}
    table.insert(_sounds, {entity = s, expires = getScenarioTime() + 20})
end

local function frameMesh(i)
    return string.format("%swhale_%02d.obj", ASSETS, i)
end

local function makePose(w, i)
    local p = createEntity()
    p.components.transform = {rotation = w.heading}
    p.components.mesh_render = {
        mesh = frameMesh(i),
        texture = ASSETS .. "whale.png",
        illumination_texture = ASSETS .. "whale_illumination.png",
        scale = 0,
    }
    p:setPosition(w.x, w.y)
    return p
end

local function angleDiff(a, b)
    return (b - a + 180) % 360 - 180
end

--- Creates a whale. Returns its entity. opts needs x and y.
function WHALES.spawn(opts)
    assert(opts and opts.x and opts.y, "WHALES.spawn needs x and y")
    local w = {}
    for k, v in pairs(WHALES.defaults) do w[k] = v end
    for k, v in pairs(opts) do w[k] = v end

    _count = _count + 1
    w.phase = random(0, 1)
    w.frame = math.floor(w.phase * FRAMES)
    w.heading = w.heading or random(0, 360)
    w.wander = w.heading
    w.wander_timer = 0
    w.home_x, w.home_y = w.x, w.y
    w.song_timer = random(3, 6)

    local e = Artifact()
    e.components.mesh_render = nil      -- the body is drawn by the pose entities
    e.components.physics = {type = "sensor", size = w.size * 40}
    e.components.radar_trace = {icon = ASSETS .. "whale_radar.png", radius = w.size * 50, min_size = 24,
        max_size = 256, color = {120, 220, 255, 255}, rotate = true}
    e.components.radar_signature = {gravity = 0.1, electrical = 0.2, biological = 1.0}
    e:setPosition(w.x, w.y)
    e:setRotation(w.heading)
    e:setCallSign(w.callsign or string.format("Leviathan %d", _count))
    e:setDescriptions("A very large contact. Its outline keeps changing.",
        "A living creature, gliding on broad fins. It shows no weapons and no hostile intent.")
    e:setScanningParameters(1, 2)

    w.obj = e
    w.poses = {}
    for f = 0, FRAMES - 1 do w.poses[f] = makePose(w, f) end
    w.poses[w.frame].components.mesh_render.scale = w.size
    table.insert(WHALES.list, w)
    return e
end

local function nearestPlayer(e)
    local best, best_d = nil, nil
    for _, p in ipairs(getActivePlayerShips()) do
        if p:isValid() then
            local d = distance(e, p)
            if best_d == nil or d < best_d then best, best_d = p, d end
        end
    end
    return best, best_d
end

--- Moves, steers and animates every whale. Call from update(delta).
function WHALES.update(delta)
    local now = getScenarioTime()
    for i = #_sounds, 1, -1 do
        if now >= _sounds[i].expires then
            if _sounds[i].entity:isValid() then _sounds[i].entity:destroy() end
            table.remove(_sounds, i)
        end
    end

    for i = #WHALES.list, 1, -1 do
        local w = WHALES.list[i]
        local e = w.obj
        if not e:isValid() then
            for _, p in pairs(w.poses) do p:destroy() end
            table.remove(WHALES.list, i)
        else
            local x, y = e:getPosition()
            local ship, d = nearestPlayer(e)
            local speed, period, turn = w.speed, w.flap_period, w.turn_rate
            local want

            if ship and d < w.startle_range then
                want = angleRotation(ship, e)           -- away from the ship
                speed, period, turn = w.startle_speed, w.flap_period * 0.5, w.turn_rate * 3
            elseif distance(x, y, w.home_x, w.home_y) > w.home_radius then
                want = angleRotation(x, y, w.home_x, w.home_y)
            else
                w.wander_timer = w.wander_timer - delta
                if w.wander_timer <= 0 then
                    w.wander_timer = random(15, 40)
                    w.wander = w.heading + random(-60, 60)
                end
                want = w.wander
            end

            local step = turn * delta
            w.heading = (w.heading + math.max(-step, math.min(step, angleDiff(w.heading, want)))) % 360
            local dx, dy = vectorFromAngle(w.heading, speed * delta)
            x, y = x + dx, y + dy
            e:setPosition(x, y)

            -- Sing on arrival (after a short delay), then every so often while a ship stays close.
            if ship and d <= w.song_range then
                w.song_timer = w.song_timer - delta
                if w.song_timer <= 0 and now >= _quiet_until then
                    sing(w, d)
                    w.song_timer = random(20, 35)
                    _quiet_until = now + 10
                end
            else
                w.song_timer = math.min(w.song_timer, 2)
            end
            e:setRotation(w.heading)

            w.phase = (w.phase + delta / period) % 1
            local frame = math.floor(w.phase * FRAMES) % FRAMES
            if frame ~= w.frame then
                w.poses[w.frame].components.mesh_render.scale = 0
                w.poses[frame].components.mesh_render.scale = w.size
                w.frame = frame
            end
            -- Only the visible pose needs to follow; hidden ones catch up when shown.
            w.poses[w.frame]:setPosition(x, y)
            w.poses[w.frame]:setRotation(w.heading)
        end
    end
end
