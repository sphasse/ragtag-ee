-- HOLLOW (ee/ragtag/world/shared/hollow.lua): Hollow ships' registries. The verse's Maw garrisons carry fixed registries
-- (platforms none), the Kittiwake its own on the far side; the patrol pool hands out registries not flying
-- now and runs dry when all are out; every set is payable and nothing else is; names are fixed per registry.
-- Not covered: a real Maw patrol spawning (world/proximity.lua uses HOLLOW.poolPick; patrols are off in tests).

T.suite("core")

local held = {}

T.step("the verse's registries", function()
    for i, reg in ipairs(HOLLOW.GARRISON) do
        local s = T.find(reg)
        T.check("garrison " .. i .. ": " .. reg, s ~= nil)
        if s then T.eq("garrison " .. i .. ": Hollow", s:getFaction(), "Hollow") end
    end
    local k = T.find(HOLLOW.KITTIWAKE)
    T.check("the Kittiwake", k ~= nil)
    if k then
        local x, y = k:getPosition()
        T.check("the Kittiwake: far side of the Maw", math.abs(x - 170000) < 2000 and math.abs(y - 136000) < 2000)
    end
    local platforms, unnamed = 0, 0
    for _, o in ipairs(getObjectsInRadius(156000, 109000, 40000)) do
        if isObjectType(o, "CpuShip") and o:getFaction() == "Hollow" and o:getTypeName() == "Defense platform" then
            platforms = platforms + 1
            if HOLLOW.registryOf(o) == nil then unnamed = unnamed + 1 end
        end
    end
    T.check("platforms: in the Maw", platforms >= 2)
    T.eq("platforms: no registry", unnamed, platforms)
end)

T.step("the patrol pool", function()
    T.eq("pool: 24", #HOLLOW.POOL, 24)
    T.eq("pool: all free", HOLLOW.poolFree(), 24)
    for i = 1, 24 do
        local r = HOLLOW.poolPick()
        T.check("pool: a registry " .. i, r ~= nil)
        local s = CpuShip():setTemplate("Phobos T3"):setFaction("Hollow"):setPosition(-500000 - i * 1000, 500000)
        s:orderIdle()
        HOLLOW.dress(s, r)
        HOLLOW.take(r, s)
        held[#held + 1] = s
    end
    T.eq("pool: none left", HOLLOW.poolPick(), nil)
    T.eq("pool: none free", HOLLOW.poolFree(), 0)
    local seen, dup = {}, false
    for _, s in ipairs(held) do
        local r = HOLLOW.registryOf(s)
        if seen[r] then dup = true end
        seen[r] = true
    end
    T.check("pool: no registry twice", not dup)
    local freed = HOLLOW.registryOf(held[1])
    held[1]:destroy()
    T.eq("pool: one back when a ship goes", HOLLOW.poolFree(), 1)
    T.eq("pool: and it is that one", HOLLOW.poolPick(), freed)
end)

T.step("payable and names", function()
    T.check("payable: garrison", HOLLOW.payable(HOLLOW.GARRISON[1]))
    T.check("payable: pool", HOLLOW.payable(HOLLOW.POOL[1]))
    T.check("payable: field", HOLLOW.payable(HOLLOW.FIELD[1]))
    T.check("payable: the Kittiwake", HOLLOW.payable("PSC-0417"))
    T.check("payable: not a stranger", not HOLLOW.payable("PSC-9999"))
    T.eq("total: 9 + 24 + 50 + 1", 9 + #HOLLOW.POOL + #HOLLOW.FIELD + 1, 84)
    T.check("field: room for the Maw arc's whole field", #HOLLOW.FIELD >= MISSIONS._registry["maw"].FIELD,
        #HOLLOW.FIELD .. " registries")
    local seen, dup = {}, nil
    for _, set in ipairs({HOLLOW.GARRISON, HOLLOW.POOL, HOLLOW.FIELD, {HOLLOW.KITTIWAKE}}) do
        for _, r in ipairs(set) do if seen[r] then dup = r end; seen[r] = true end
    end
    T.check("registries: no two ships share one", dup == nil, tostring(dup))
    T.eq("name: the Kittiwake", HOLLOW.name("PSC-0417"), "Kittiwake")
    T.eq("name: fixed per registry", HOLLOW.name(HOLLOW.FIELD[3]), HOLLOW.name(HOLLOW.FIELD[3]))
    T.check("name: two words", HOLLOW.name(HOLLOW.FIELD[3]):match("^%a+ %a+$") ~= nil, HOLLOW.name(HOLLOW.FIELD[3]))
    local s = held[2]
    local reg = HOLLOW.registryOf(s)
    HOLLOW.wakeName(s)
    T.eq("woken: named", s:getCallSign(), HOLLOW.name(reg))
    T.eq("woken: registry kept", HOLLOW.registryOf(s), reg)
    for _, x in ipairs(held) do if x:isValid() then x:destroy() end end
end)
