-- ee/ragtag/core/stations.lua
-- Campaign stations and their comms menu: hooks, shipwright, restock (RT.station, RT.stationComms, ...).
-- Part of core (RT). Loaded by ee/ragtag/core.lua; do not require directly.

--------------------------------------------------------------------------------
-- Stations and comms
--------------------------------------------------------------------------------

-- Create a station that uses the campaign comms menu.
--   opts: template, faction, callsign, x, y, shop (bool), flavor (string), description
function RT.station(opts)
    local s = SpaceStation():setTemplate(opts.template or "Small Station")
    s:setFaction(opts.faction or "Independent"):setPosition(opts.x, opts.y)
    if opts.callsign then s:setCallSign(opts.callsign) end
    if opts.description then s:setDescription(opts.description) end
    local cs = s:getCallSign()
    RT.stations[cs] = {entity = s, shop = opts.shop or false, flavor = opts.flavor or "", hooks = {}}
    RT.named[cs] = s
    s:setCommsFunction(RT.stationComms)
    return s
end

-- Add scenario-specific comms replies to a station.
-- fn(source, target, info) is called while the menu is built; it may call addCommsReply.
function RT.addStationHook(callsign, fn)
    local info = RT.stations[callsign]
    if info then table.insert(info.hooks, fn) end
end

-- Returns a one-line reputation-flavored aside appended to the station greeting,
-- or nil when standing is neutral. Only Concord and Independent have voiced drift.
local function _repDrift(source, faction)
    local rep = RT.getReputation(faction, source)   -- the hailing ship's own standing
    local cs  = source:getCallSign()
    if faction == "Concord" then
        if     rep >  1000 then return '"Your record here is noted, ' .. cs .. '. We appreciate crews that keep their word."'
        elseif rep >   250 then return '"Welcome, ' .. cs .. '. You\'re known here."'
        elseif rep < -1000 then return '"This channel is monitored, ' .. cs .. '. State your business and go."'
        elseif rep <  -250 then return '"We\'re watching your transponder, ' .. cs .. '. Keep this brief."'
        end
    elseif faction == "Independent" then
        if     rep >  1000 then return '"You\'ve made some friends out here, ' .. cs .. '. That matters."'
        elseif rep >   250 then return '"Word\'s gotten around. Good word, in your case."'
        elseif rep < -1000 then return '"You\'re not exactly popular right now. What do you need?"'
        elseif rep <  -250 then return '"Heard a few things about your crew lately. Not all of them good."'
        end
    end
    return nil
end

function RT.stationComms(source, target)
    local info = RT.stations[target:getCallSign()] or {flavor = "", hooks = {}}
    if source:isEnemy(target) then
        setCommsMessage("Static. Then a click. They've cut the channel.")
        return
    end
    local msg = info.flavor ~= "" and info.flavor or ("This is " .. target:getCallSign() .. ". State your business.")
    local drift = _repDrift(source, target:getFaction())
    if drift then msg = msg .. "\n\n" .. drift end
    if source:isDocked(target) then
        msg = msg .. "\n\nYou're docked. Balance: " .. RT.credits(source) .. " credits."
    end
    setCommsMessage(msg)

    for _, hook in ipairs(info.hooks) do
        local ok, err = pcall(hook, source, target, info)
        if not ok then log("[RT] station hook failed: " .. tostring(err)) end
    end

    if source:isDocked(target) then
        if info.shop then
            addCommsReply("Shipwright: browse upgrades", function(s, t) RT.shipwrightMenu(s, t) end)
        end
        local price = RT.missilePrice(target)
        addCommsReply(price > 0 and string.format("Restock missiles (%d cr each)", price) or "Restock missiles (free)",
            function(s, t) RT.restockMenu(s, t) end)
        -- A launch also buys for the ship it belongs to (carried home in its hold).
        local carrier = RT.carrierOf and RT.carrierOf(source)
        if RT.valid(carrier) then
            addCommsReply("Buy supplies for the " .. carrier:getCallSign(), function(s, t) RT.suppliesMenu(s, t) end)
        end
    end

    addCommsReply("Any news worth hearing?", function(s, t)
        -- What the station has heard: the "station_news" service (the rumors plugin provides it; core never names
        -- it). Nothing when it has nothing, is switched off or isn't loaded.
        local rumor = RT.ask("station_news", nil, s:getCallSign(), t:getFaction())
        local rumor_text = "\"" .. (rumor or "Nothing worth repeating right now.") .. "\""
        setCommsMessage(rumor_text)
        RT.emit("comms_ask", {station = t:getCallSign(), faction = t:getFaction(), topic = "rumours"}, "normal")
        addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
    end)
end

-- Does this station's shipwright sell the upgrade? shop = true sells everything; otherwise the
-- station is a base for component lines ("hull", "beams", ...: RT.UPGRADE_LINES) and sells every
-- level of them. A single upgrade id is still accepted (an extension may list one).
function RT.stocks(info, id)
    local g = RT.upgradeById(id)
    if g and g.gift then return false end   -- a gift (Lisk's resonance coupler) is never on sale
    if info.shop == true then return true end
    if type(info.shop) ~= "table" then return false end
    local u = RT.upgradeById(id)
    for _, s in ipairs(info.shop) do
        if s == id or (u and s == u.line) then return true end
    end
    return false
end

-- What the shipwright says after fitting an upgrade (never the same line twice in a row).
RT.SHIPWRIGHT_QUIPS = {
    "Try not to scratch it.",
    "She'll fly better for it. Probably.",
    "No refunds once it's been shot at.",
    "Torqued to spec. Mostly to spec.",
    "Read the manual. Or don't. Nobody does.",
    "If it rattles, that's normal. If it hums, call me.",
    "Warranty's good until you clear the docking clamps.",
    "Go easy on it for the first few runs. It's still settling in.",
    "Fresh out of the crate. Mind the packing foam in the vents.",
    "Pleasure doing business. Come back in one piece.",
    "We tested it. Well, we turned it on.",
    "Bring it back dented and I'll know what you've been up to.",
    "Keep the receipt. You won't need it, but keep it.",
}
function RT.shipwrightQuip()
    local q = RT.SHIPWRIGHT_QUIPS
    local i = math.random(#q)
    if #q > 1 and i == RT._last_quip then i = i % #q + 1 end
    RT._last_quip = i
    return q[i]
end

function RT.shipwrightMenu(source, target)
    if RT.isCraft and RT.isCraft(source) then   -- a launch (core/shuttle.lua): the yard works on its carrier
        setCommsMessage('"We fit the ship, not its launch. Bring her in and we\'ll talk."')
        return
    end
    local info = RT.stations[target:getCallSign()] or {shop = true}
    local lines = {"Shipwright. Balance: " .. RT.credits(source) .. " credits.\n"}
    local any = false
    for _, u in ipairs(RT.UPGRADES) do
        local why_locked = RT.stocks(info, u.id) and not RT.hasUpgrade(u.id, source) and RT.upgradeLocked(u, source)
        if why_locked then
            -- Locked (the launch's job gate): listed with the reason, not sold.
            table.insert(lines, string.format("%s (%d cr): not yet: %s.", u.name, u.cost, why_locked))
        elseif RT.stocks(info, u.id) and not RT.hasUpgrade(u.id, source) and RT.upgradeOpen(u, source)
           and (u.available == nil or u.available(source)) then
            any = true
            table.insert(lines, string.format("%s (%d cr): %s", u.name, u.cost, u.desc))
            -- Repair drones (u.crew): Engineering's crew are robots (2026-12-21). Bought in pairs, not "installed".
            local label = u.crew and string.format("Buy two repair drones (%d)", u.cost)
                or string.format("Buy %s (%d)", u.name, u.cost)
            addCommsReply(label, function(s, t)
                if RT.credits(s) < u.cost then
                    setCommsMessage(u.crew and "\"Drones are cash up front. They don't come back if you can't pay.\""
                        or "\"Come back when you can pay for it.\"")
                elseif not RT.installUpgrade(u.id, s) then   -- on the buying ship, and in its record only
                    -- Fitted (or ruled out) since the menu was opened, e.g. by the GM: no charge.
                    setCommsMessage("\"Looks like that's already been seen to. No charge.\"")
                else
                    RT.addCredits(-u.cost, "bought " .. u.name, s)
                    setCommsMessage(u.crew and ("Two more repair drones, unpacked and rolling. They'll take their orders from Engineering.")
                        or ("Installed: " .. u.name .. ". " .. RT.shipwrightQuip()))
                    RT.emit("upgrade", {id = u.id, how = "bought", station = t:getCallSign(), ship = s:getCallSign()})
                end
                addCommsReply("Back to shipwright", function(s2, t2) RT.shipwrightMenu(s2, t2) end)
            end)
        end
    end
    local tp = RT.transponderShopReply and RT.transponderShopReply(source, target)
    if tp then any = true; table.insert(lines, tp) end
    local ln = RT.launchShopReply and RT.launchShopReply(source, target)   -- a lost launch, bought again (core/shuttle.lua)
    if ln then any = true; table.insert(lines, ln) end
    if not any then table.insert(lines, "Nothing here I can bolt onto that hull. Try another yard.") end
    -- Point the crew at where else to look.
    local elsewhere = {}
    for cs, other in pairs(RT.stations) do
        if cs ~= target:getCallSign() and other.shop then
            for _, u in ipairs(RT.UPGRADES) do
                if RT.stocks(other, u.id) and not RT.hasUpgrade(u.id, source) and not RT.stocks(info, u.id) then
                    elsewhere[u.name] = elsewhere[u.name] or cs
                end
            end
        end
    end
    local tips = {}
    for name, cs in pairs(elsewhere) do table.insert(tips, name .. " (" .. cs .. ")") end
    table.sort(tips)
    if #tips > 0 then
        table.insert(lines, "\nHeard you can get elsewhere: " .. table.concat(tips, ", ", 1, math.min(#tips, 6)) .. ".")
    end
    setCommsMessage(table.concat(lines, "\n"))
    addCommsReply("Back", function(s, t) RT.stationComms(s, t) end)
end

-- What a missile costs at a station: RT.MISSILE_PRICE, unless the station has its own price
-- (RT.setMissilePrice: The Road to Ostia makes them free at the ports the crew takes).
RT.MISSILE_PRICE = 15
RT._missile_price = RT._missile_price or {}   -- callsign -> price (this session)

function RT.setMissilePrice(callsign, price)
    RT._missile_price[callsign] = price
end

function RT.missilePrice(station)
    local cs = type(station) == "string" and station or (RT.valid(station) and station:getCallSign())
    local p = cs and RT._missile_price[cs]
    if p == nil then return RT.MISSILE_PRICE end
    return p
end

-- ── Supplies a launch buys for its ship (the user, 2026-12-19) ──────────────
-- Docked at a port, a launch (core/shuttle.lua) can buy for the ship it belongs to: missiles for the ship's racks, a
-- hull patch, an energy cell. They ride home in its hold (RT.toHold) and go to the ship when it docks back, paid from
-- the ship's account (a launch has none of its own). Its own missiles it restocks like any ship (Restock missiles).
RT.SUPPLIES = {
    {key = "hull",   label = "a hull patch",   reply = "Hull patch (+%d hull, %d cr)",     amount = 50,  cost = 120},
    {key = "energy", label = "an energy cell", reply = "Energy cell (+%d energy, %d cr)", amount = 300, cost = 60},
}
-- Missile packs, one hold slot each, at the port's missile price apiece (playtest, 2026-12-20: with the racks full no
-- missiles were offered at all; now always, for every kind of rack the ship has). Docked back, her racks take what
-- fits. Mines only for a ship with mine racks (the heavy frame).
RT.MISSILE_PACKS = {{w = "HVLI", n = 6}, {w = "Homing", n = 4}, {w = "Mine", n = 2}}
RT.LAUNCH_HOLD_MAX = 6   -- loads a launch's hold carries at once

local function _supplyApply(key, amount)
    if key == "hull" then
        return function(c) c:setHull(math.min(c:getHullMax(), c:getHull() + amount)) end
    end
    return function(c) c:setEnergyLevel(math.min(c:getEnergyLevelMax(), c:getEnergyLevel() + amount)) end
end

function RT.suppliesMenu(source, target)
    local carrier = RT.carrierOf and RT.carrierOf(source)
    if not RT.valid(carrier) then
        setCommsMessage('"Supplies for what ship?"')
        addCommsReply("Back", function(s, t) RT.stationComms(s, t) end)
        return
    end
    local held = #RT.SHUTTLE.holdOf(source)
    local cname = carrier:getCallSign()
    if held >= RT.LAUNCH_HOLD_MAX then
        setCommsMessage(string.format('"Your hold\'s full. Take this lot home to the %s first."', cname))
        addCommsReply("Back", function(s, t) RT.stationComms(s, t) end)
        return
    end
    setCommsMessage(string.format('"Supplies for the %s: they ride home in your hold."\n\nBalance: %d credits. Hold: %d of %d.',
        cname, RT.credits(source), held, RT.LAUNCH_HOLD_MAX))
    local function bought(s, cost, why, label, fn)
        if RT.credits(s) < cost then
            setCommsMessage("\"You're short.\"")
        else
            if cost > 0 then RT.addCredits(-cost, "supplies: " .. why, s) end
            RT.toHold(s, label, fn)
            setCommsMessage(string.format('"Loaded. %s goes to the %s when you dock with her."', label:gsub("^%l", string.upper), cname))
        end
        addCommsReply("More supplies", function(s2, t2) RT.suppliesMenu(s2, t2) end)
        addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
    end
    -- Missile packs (RT.MISSILE_PACKS): one for every kind of rack the ship has, full or not.
    for _, pack in ipairs(RT.MISSILE_PACKS) do
        local w, n = pack.w, pack.n
        if carrier:getWeaponStorageMax(w) > 0 then
            addCommsReply(string.format("%d %s (%d cr)", n, w, n * RT.missilePrice(target)), function(s, t)
                bought(s, n * RT.missilePrice(t), w, string.format("%d %s", n, w), function(c)
                    c:setWeaponStorage(w, math.min(c:getWeaponStorageMax(w), c:getWeaponStorage(w) + n))
                end)
            end)
        end
    end
    -- A port that gives missiles away (a port the Road to Ostia has taken: RT.setMissilePrice(cs, 0)) gives the rest
    -- free too: the launch is how a crew resupplies mid-fight there (the user, 2026-12-23: it replaced the supply drop).
    local free = RT.missilePrice(target) == 0
    for _, sup in ipairs(RT.SUPPLIES) do
        local cost = free and 0 or sup.cost
        addCommsReply(string.format(sup.reply, sup.amount, cost), function(s, t)
            bought(s, cost, sup.key, string.format("%s (+%d %s)", sup.label, sup.amount, sup.key), _supplyApply(sup.key, sup.amount))
        end)
    end
    addCommsReply("Back", function(s, t) RT.stationComms(s, t) end)
end

function RT.restockMenu(source, target)
    local price = RT.missilePrice(target)
    setCommsMessage((price > 0 and ("Missiles are " .. price .. " credits apiece.")
        or "Missiles are on the Republic: take what you need.") .. " Balance: " .. RT.credits(source))
    for _, w in ipairs({"Homing", "HVLI", "Mine"}) do   -- (mines: only a ship with mine racks, the heavy frame)
        local missing = source:getWeaponStorageMax(w) - source:getWeaponStorage(w)
        if missing > 0 then
            addCommsReply(string.format("Fill %s (%d for %d cr)", w, missing, missing * price), function(s, t)
                local m = s:getWeaponStorageMax(w) - s:getWeaponStorage(w)
                local cost = m * RT.missilePrice(t)
                if RT.credits(s) < cost then
                    setCommsMessage("\"You're short.\"")
                else
                    if cost > 0 then RT.addCredits(-cost, "restocked " .. w, s) end
                    s:setWeaponStorage(w, s:getWeaponStorageMax(w))
                    setCommsMessage("Loaded.")
                end
                addCommsReply("Back", function(s2, t2) RT.stationComms(s2, t2) end)
            end)
        end
    end
    addCommsReply("Back", function(s, t) RT.stationComms(s, t) end)
end
