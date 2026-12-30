-- ee/ragtag/world/shared/flipbook.lua
-- FLIPBOOK: animated models. EmptyEpsilon has no model animation (a mesh is a fixed shape, and a script can only
-- move an entity, turn it about the vertical axis and scale it), so anything that bends is a flipbook: a set of
-- fixed meshes, one per pose, shown in turn. The space whales (world/whales.lua) are the first; a new animated model
-- is defined here once by its files and drawn by whatever layer uses it. Loaded by core.lua. Test: tests/world/whales.lua.
--
-- Why one entity per pose: a model caches its mesh the first time it is drawn and ignores a later change of name
-- (MeshRenderComponent::getMesh), and clients are sent only the new name, so swapping one entity's mesh never shows on
-- the bridge screens (taking the component off and putting it back in the same frame reaches only the server's own
-- screen). So each pose is its own visual-only entity and only the one shown has a non-zero scale (scale is read on
-- every draw and replicates). The engine still draws the hidden poses (it does not skip scale 0) and loads every pose
-- the first time the model comes into view: keep the meshes light. An engine change that reloads a mesh when its name
-- changes would let one entity do the job (docs/BACKLOG.md). Technique from Kuri148's space whales (PR #2).
--
-- The files: ee/ragtag/models/<model>/ (installed to scripts/ragtag/models/<model>/), made by a generator in
-- tools/ (the whale's: tools/make_space_whale.py), never edited by hand. Every client draws them, so they go in the
-- client zip (tools/package.py), like the Science database's pictures; a client without them draws nothing.
--
--   FLIPBOOK.define("whale", {frames = 24, mesh = "ragtag/models/whale/whale_%02d.obj",
--                             texture = "ragtag/models/whale/whale.jpg", illumination = "...png"})
--   local book = FLIPBOOK.create("whale", x, y, rotation, scale, phase, z)
--   FLIPBOOK.advance(book, delta, period)   -- the cycle moves on by delta / period
--   FLIPBOOK.place(book, x, y, rotation)    -- every frame the model moves
--   FLIPBOOK.setHeight(book, z)             -- metres above (+) or below (-) the plane
--   FLIPBOOK.destroy(book)
--
-- Height (the user, 2026-12-29: whales above and below the plane): the game is flat, but a model can be drawn off
-- its plane with mesh_render.mesh_offset {0, 0, z}. The engine applies it after the model's turn and before its scale
-- (rendering.cpp calculateModelMatrix), so z is plain metres, up whatever the heading. Only the 3D views see it: the
-- radars, Science and everything the game decides stay at the flat position.

FLIPBOOK = FLIPBOOK or {}
FLIPBOOK.models = FLIPBOOK.models or {}   -- name -> {frames, mesh (a format with one %d), texture, ...}

-- A model: frames (poses in one cycle, numbered from 0), mesh (a string.format pattern for the pose files),
-- texture, and optionally illumination, specular and normal textures.
function FLIPBOOK.define(name, spec)
    assert(type(name) == "string" and spec and spec.frames and spec.frames > 0 and spec.mesh,
        "FLIPBOOK.define(name, {frames, mesh, texture, ...})")
    FLIPBOOK.models[name] = spec
end

-- The file of one pose.
function FLIPBOOK.poseFile(name, frame)
    local m = FLIPBOOK.models[name]
    return m and string.format(m.mesh, frame)
end

-- The GM screen can select and drag anything with a position, so a pose may be moved or deleted from under the
-- book (the user, 2026-12-21: selecting a whale picked up its poses, and a drag was undone). The book records where
-- it put each pose (book.at[f]); FLIPBOOK.movedTo says where one went, so the owner can follow it, and a deleted pose
-- is made again when its turn comes.
FLIPBOOK.MOVED_U = 5   -- world units: a pose further than this from where it was put has been moved

local function _put(book, f, x, y, rotation)
    local p = book.poses[f]
    p:setPosition(x, y)
    p:setRotation(rotation)
    book.at[f] = {x, y}
end

local function _pose(book, f)
    local m = FLIPBOOK.models[book.model]
    local p = createEntity()
    p.components.transform = {rotation = book.rotation}
    p.components.mesh_render = {mesh = string.format(m.mesh, f), texture = m.texture,
        illumination_texture = m.illumination, specular_texture = m.specular, normal_texture = m.normal, scale = 0,
        mesh_offset = {0, 0, book.z}}
    book.poses[f] = p
    _put(book, f, book.x, book.y, book.rotation)
    return p
end

-- Draws a model at (x, y), `z` metres off the plane (default 0): every pose made, the first one shown (or the pose
-- at `phase`, 0..1). Returns the book: {model, poses (0-based), at (where each pose was put), frame, phase, scale, z}.
function FLIPBOOK.create(name, x, y, rotation, scale, phase, z)
    local m = FLIPBOOK.models[name]
    assert(m, "FLIPBOOK.create: no model called " .. tostring(name))
    local book = {model = name, frames = m.frames, poses = {}, at = {}, scale = scale or 1, phase = (phase or 0) % 1,
                  x = x, y = y, rotation = rotation or 0, z = z or 0}
    for f = 0, m.frames - 1 do _pose(book, f) end
    book.frame = math.floor(book.phase * m.frames) % m.frames
    book.poses[book.frame].components.mesh_render.scale = book.scale
    book._z_put = book.z
    return book
end

-- The entity of the pose on show.
function FLIPBOOK.shown(book)
    return book and book.poses[book.frame]
end

-- Where a pose was moved to (x, y), if someone (the GM) moved one away from where the book put it; else nil.
function FLIPBOOK.movedTo(book)
    for f, p in pairs(book.poses) do
        local at = book.at[f]
        if at and p:isValid() then
            local x, y = p:getPosition()
            if (x - at[1]) ^ 2 + (y - at[2]) ^ 2 > FLIPBOOK.MOVED_U ^ 2 then return x, y end
        end
    end
end

-- Moves the model. Only the pose on show follows: a hidden one is put in place when it is shown.
function FLIPBOOK.place(book, x, y, rotation)
    book.x, book.y, book.rotation = x, y, rotation or book.rotation
    local p = book.poses[book.frame]
    if p and p:isValid() then _put(book, book.frame, x, y, book.rotation) end
end

-- Shows the pose at `phase` (0..1 through the cycle).
function FLIPBOOK.setPhase(book, phase)
    book.phase = phase % 1
    local frame = math.floor(book.phase * book.frames) % book.frames
    if frame == book.frame then return end
    local new = book.poses[frame]
    if not (new and new:isValid()) then new = _pose(book, frame) end   -- deleted (by the GM): made again
    _put(book, frame, book.x, book.y, book.rotation)                    -- in place before it shows
    new.components.mesh_render.mesh_offset = {0, 0, book.z}             -- (at the height now, not when it last showed)
    book._z_put = book.z
    new.components.mesh_render.scale = book.scale
    local old = book.poses[book.frame]
    if old and old:isValid() then old.components.mesh_render.scale = 0 end
    book.frame = frame
end

-- Moves the cycle on: a whole cycle every `period` seconds.
function FLIPBOOK.advance(book, delta, period)
    FLIPBOOK.setPhase(book, book.phase + delta / math.max(0.05, period))
end

-- A new size for the pose on show (and every pose shown after it).
function FLIPBOOK.setScale(book, scale)
    book.scale = scale
    local p = book.poses[book.frame]
    if p and p:isValid() then p.components.mesh_render.scale = scale end
end

-- A new height, metres above (+) or below (-) the plane, for the pose on show (and every pose shown after it).
-- The pose is written when the height moved a metre or more since it was last written, or once it stops changing
-- (so it settles exactly), not every frame (each write is sent to every client).
FLIPBOOK.HEIGHT_STEP = 1
function FLIPBOOK.setHeight(book, z)
    local was = book.z
    book.z = z
    local put = book._z_put or was
    local p = book.poses[book.frame]
    if p and p:isValid() and z ~= put and (z == was or math.abs(z - put) >= FLIPBOOK.HEIGHT_STEP) then
        p.components.mesh_render.mesh_offset = {0, 0, z}
        book._z_put = z
    end
end

-- The height of the pose on show, as the engine has it (nil if none).
function FLIPBOOK.height(book)
    local p = book and book.poses[book.frame]
    local o = p and p:isValid() and p.components.mesh_render.mesh_offset
    return o and o[3]
end

function FLIPBOOK.destroy(book)
    if not book then return end
    for _, p in pairs(book.poses) do
        if p:isValid() then p:destroy() end
    end
    book.poses, book.at = {}, {}
end
