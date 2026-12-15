-- ee/ragtag/missions/broadcast.lua
-- The Broadcast (6a of the finale, scenarios/sandbox/plan.md, designed with the user 2026-12-03): after the
-- Maw, Rezkov and Kael (or, with Kael dead, her deputy Haddad) mean to air everything the crew has dug up
-- on every Concord channel at once. The crew hacks three broadcast relays deep in Concord space, one in
-- each Concord region, past their guards and spinning lasers, uploads the broadcast to each, and the
-- third starts it. How much evidence it carries (broadcast_strength, 1-3) decides how much of the Concord
-- goes over to the Republic, Kael's side, in the final mission. GM guide: docs/GM_BROADCAST_MISSION.md
--
-- Structure: init -> hook -> meet -> relays -> done ("aired")
--   hook    after the Maw's celebration, the Magpie CALL_U from Hob's Landing: Thresh hails, "the boss
--           wants a word". Rezkov's station is back in its nebula (the Ledger removed it at its end),
--           Kael's ship beside it (the Concord Republic).
--   meet    docked at Rezkov's station: Rezkov's speech (lines for every earlier outcome), Kael's plan,
--           the briefing entry. The three relays and their guards appear.
--   relays  hack a relay (any system to HACK_AT) and hail it: "Disable defense lasers", "Upload the
--           broadcast and wait for broadcast initiation"; the third uploaded initiates instead. Patrols
--           spawn at their normal rate, but not within NO_SPAWN_U of a relay not yet uploaded.
--   done    the broadcast is on the air: Rezkov's station, Kael's ship and a Republic escort move to a
--           forward base near Port Vesper. Reporting there is the final mission's hook (Road to Ostia,
--           ostia.lua, which takes over from here).

local M = {}
M.id             = "broadcast"
M.name           = "The Broadcast"
M.summary        = "Rezkov and Kael want everything the crew uncovered aired on every Concord channel. Hack "
    .. "three guarded broadcast relays deep in Concord space and start the broadcast."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
M.CALL_U      = 10        -- Thresh hails once the Magpie is this far from Hob's Landing
M.HACK_AT     = 0.75      -- a relay is hacked when any of its systems is this hacked (the hacking job's rule)
M.BEAM_DAMAGE = 20        -- per hit (the hacking job's relays do 10)
M.NO_SPAWN_U  = 20        -- no patrol spawns this close to a relay not yet uploaded
M.BASE_AT     = {x = 6, y = -8}   -- the forward base, U (about 10U from Port Vesper at 0, 0)

-- Rezkov's station in its nebula (the Rezkov and Ledger arcs' spot, ~(115, -72)).
local _RWX, _RWY = 115000, -72000
local _NEBULA_POS = {
    {112000, -69000}, {116000, -68000}, {120000, -70000}, {121000, -74000},
    {119000, -78000}, {114000, -78000}, {110000, -74000},
}
local _STATION_CS = "Rezkov's station"
local _HOB        = "Hob's Landing"
local _DUSTMOTE   = "Dustmote Salvage"

-- The relays, one per Concord region, away from the main ports (U), and their guards (harder deeper in).
M.RELAYS = {
    {key = "arbiter", region = "the Arbiter Line",   cs = "Broadcast Relay Arbiter", x = -40,  y = -70,
     where = "between Waypoint Galen and the Boneyard",
     guards = {{"Phobos T3", "CPV Watchful"}, {"Phobos T3", "CPV Steadfast"}}},
    {key = "marches", region = "the Escrow Marches", cs = "Broadcast Relay Marches", x = -180, y = 55,
     where = "in the far west of the Marches",
     guards = {{"Atlantis X23", "CNS Bulwark"}}},
    {key = "core",    region = "the Concord Core",   cs = "Broadcast Relay Core",    x = -175, y = -120,
     where = "behind Lumen, past Ostia Highport",
     guards = {{"Atlantis X23", "CNS Sovereign"}, {"Phobos T3", "CPV Diligent"}}},
}
local _BY_KEY = {}
for _, r in ipairs(M.RELAYS) do _BY_KEY[r.key] = r end

-- The systems a relay can be hacked through (the hacking job's list).
local _SYSTEMS = {"reactor", "beamweapons", "missilesystem", "maneuver", "impulse", "warp", "jumpdrive",
    "frontshield", "rearshield"}

function M.init_state()
    return {
        station   = nil,     -- Rezkov's station
        nebulas   = {},
        kael_ship = nil,     -- CWS Meridian (Kael) or Haddad's courier
        escort    = nil,     -- the Republic escort at the forward base
        relays    = {},      -- key -> the relay entity
        guards    = {},      -- key -> {guard entities}
        hacked    = {},      -- key -> true: hacked this session (Relay's hack, latched)
        lasers_off = {},     -- key -> true
        called    = false,   -- Thresh's hail got through
        next_call = 0,
        force_hack = {},     -- key -> true: the GM's "Hack <relay>"
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local function _active(phase)
    return MISSIONS.statusOf("broadcast") == "active" and (phase == nil or MISSIONS.phaseOf("broadcast") == phase)
end

local function _station(cs)
    local s = RT.find(cs)
    return RT.valid(s) and s or nil
end

-- Kael is alive unless the Meridian was destroyed (a crew that never met her has no kael_alive flag).
function M.kaelAlive()
    return RT.flag("kael_alive") ~= false
end

local function _she()      return M.kaelAlive() and "Kael" or "Haddad" end
local function _shipCs()   return M.kaelAlive() and "CWS Meridian" or "CWS Quiet Hours" end

-- The evidence the broadcast carries: the Pale Sun testimony always (the crew's own logs of the waking),
-- the Ledger's accounts and the Ashgrave archive if the crew brought them out.
function M.strength()
    local n = 1
    if RT.flag("ledger_evidence") then n = n + 1 end
    if RT.flag("boneyard_hack_done") then n = n + 1 end
    return n
end

local function _uploaded(key) return RT.flag("broadcast_up_" .. key) == true end

function M.uploadCount()
    local n = 0
    for _, r in ipairs(M.RELAYS) do if _uploaded(r.key) then n = n + 1 end end
    return n
end

local function _relayObjective()
    RT.setObjective(string.format("Broadcast relays %d/3", M.uploadCount()), true, "broadcast")
end

-- ── Rezkov's station and Kael's ship ────────────────────────────────────────

local _stationComms   -- forward

local function _spawnStation(st, x, y, nebula)
    if not RT.valid(st.station) then
        local wp = CpuShip():setTemplate("Defense platform"):setFaction("Unknown")
        wp:setCallSign(_STATION_CS)
        wp:setPosition(x, y)
        wp:setCanBeDestroyed(false)
        wp:orderIdle()
        wp:setRotationMaxSpeed(0):setSpin(6)
        wp:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _stationComms(src, tgt) end,
            "[Rezkov's station] No response on this frequency."))
        ARC.register(wp)
        st.station = wp
    end
    if nebula and #st.nebulas == 0 then
        for _, pos in ipairs(_NEBULA_POS) do
            st.nebulas[#st.nebulas + 1] = Nebula():setPosition(pos[1], pos[2])
        end
    end
    if not RT.valid(st.kael_ship) then
        local alive = M.kaelAlive()
        local k = CpuShip():setTemplate(alive and "Phobos T3" or "Flavia P.Falcon"):setFaction("Concord Republic")
        k:setCallSign(_shipCs())
        k:setPosition(x + 1800, y + 600)
        k:setCanBeDestroyed(false)
        k:orderIdle()
        k:setDescriptions(alive and "Concord Intelligence vessel." or "Concord courier.",
            alive and "CWS Meridian, Commander Kael's ship. Its transponder now reads Concord Republic."
                or "A Concord Intelligence courier, Lieutenant Commander Haddad's. Its transponder now reads Concord Republic.")
        k:setCommsScript(""):setCommsFunction(function()
            setCommsMessage(alive and '"Kael here. Talk to Rezkov; we\'re of one mind on this."'
                or '"Haddad. Rezkov speaks for both of us. Go on."')
        end)
        ARC.register(k)
        st.kael_ship = k
    end
end

local function _despawnStation(st)
    for _, n in ipairs(st.nebulas or {}) do
        if n and n:isValid() then n:destroy() end
    end
    st.nebulas = {}
    for _, e in ipairs({st.station, st.kael_ship, st.escort}) do
        if RT.valid(e) then e:setCanBeDestroyed(true) end
    end
    ARC.kill({st.station, st.kael_ship, st.escort})
    st.station, st.kael_ship, st.escort = nil, nil, nil
    RT.named[_STATION_CS] = nil
end

-- The broadcast is on: Rezkov's station, Kael's ship and a Republic escort to the forward base near Vesper.
local function _toForwardBase(st)
    local bx, by = M.BASE_AT.x * U, M.BASE_AT.y * U
    for _, n in ipairs(st.nebulas or {}) do
        if n and n:isValid() then n:destroy() end
    end
    st.nebulas = {}
    if RT.valid(st.station) then st.station:setPosition(bx, by) end
    if RT.valid(st.kael_ship) then st.kael_ship:setPosition(bx + 1800, by + 600) end
    _spawnStation(st, bx, by, false)
    if not RT.valid(st.escort) then
        local e = CpuShip():setTemplate("Phobos T3"):setFaction("Concord Republic"):setCallSign("CWS Resolve")
        e:setPosition(bx - 1500, by + 1200)
        e:setDescriptions("Concord Republic frigate.", "A Concord frigate that answered the broadcast. Its "
            .. "transponder reads Concord Republic.")
        e:orderDefendLocation(bx, by)
        ARC.register(e)
        st.escort = e
    end
end

-- ── The relays ──────────────────────────────────────────────────────────────

local _relayComms   -- forward

local function _lasers(relay, on)
    for i = 0, 5 do
        if on then
            relay:setBeamWeapon(i, 30, i * 60, 5000, 1.5, M.BEAM_DAMAGE)
        else
            relay:setBeamWeapon(i, 0, 0, 0, 0, 0)
        end
    end
end

local function _spawnRelays(st)
    for _, r in ipairs(M.RELAYS) do
        local x, y = r.x * U, r.y * U
        if not RT.valid(st.relays[r.key]) then
            local s = CpuShip():setTemplate("Defense platform"):setFaction("Concord Hostile")
            s:setCallSign(r.cs):setTypeName("Broadcast Relay")
            s:setPosition(x, y):orderStandGround():setImpulseMaxSpeed(0):setRotationMaxSpeed(0):setSpin(4)
            s:setCanBeDestroyed(false)
            s:setDescriptions("Concord broadcast relay.", "A Concord broadcast relay on every public channel in "
                .. r.region:gsub("^the ", "") .. ". Hack it, then hail it to upload the broadcast.")
            local key = r.key
            s:setCommsScript(""):setCommsFunction(ARC.comms(function(src, tgt) _relayComms(key, src, tgt) end,
                "Concord Broadcast Relay. Access denied."))
            _lasers(s, not (_uploaded(key) or st.lasers_off[key]))
            ARC.register(s)
            st.relays[key] = s
        end
        -- Guards for the relays still to upload (a later session finds them on post again).
        if not _uploaded(r.key) and not st.guards[r.key] then
            local list = {}
            for i, g in ipairs(r.guards) do
                local ship = CpuShip():setTemplate(g[1]):setFaction("Concord Hostile"):setCallSign(g[2])
                local a = (i - 1) * 2.1
                ship:setPosition(x + math.cos(a) * 3000, y + math.sin(a) * 3000)
                ship:setDescriptions("Concord relay guard.", "Guarding a Concord broadcast relay.")
                ship:orderDefendLocation(x, y)
                ARC.register(ship)
                list[#list + 1] = ship
            end
            st.guards[r.key] = list
        end
        if _uploaded(r.key) then PROX.clearNoSpawn("broadcast_" .. r.key)
        else PROX.noSpawnZone("broadcast_" .. r.key, x, y, M.NO_SPAWN_U) end
    end
end

local function _despawnRelays(st)
    st.relays, st.guards = st.relays or {}, st.guards or {}   -- (a reset may hand over an empty table)
    for _, r in ipairs(M.RELAYS) do
        if RT.valid(st.relays[r.key]) then st.relays[r.key]:setCanBeDestroyed(true) end
        ARC.kill(st.relays[r.key])
        ARC.kill(st.guards[r.key] or {})
        PROX.clearNoSpawn("broadcast_" .. r.key)
    end
    st.relays, st.guards = {}, {}
end

-- Any of its systems at HACK_AT or more (Relay's hack), latched: EE lets the level decay.
local function _checkHack(st, key)
    if st.hacked[key] then return true end
    local s = st.relays[key]
    if not RT.valid(s) then return false end
    if st.force_hack[key] then   -- the GM's "Hack <relay>": the first system the relay has
        st.force_hack[key] = nil
        for _, sys in ipairs(_SYSTEMS) do
            local ok, has = pcall(function() return s:hasSystem(sys) end)
            if ok and has then pcall(function() s:setSystemHackedLevel(sys, 1.0) end); break end
        end
    end
    for _, sys in ipairs(_SYSTEMS) do
        local ok, lvl = pcall(function() return s:hasSystem(sys) and s:getSystemHackedLevel(sys) or 0 end)
        if ok and lvl and lvl >= M.HACK_AT then
            st.hacked[key] = true
            ARC.log("[The Broadcast] " .. _BY_KEY[key].cs .. " breached. Hail it to upload the broadcast.", "#80FF80")
            return true
        end
    end
    return false
end

local _initiate   -- forward

local function _upload(st, key)
    if _uploaded(key) then return end
    RT.flag("broadcast_up_" .. key, true)
    PROX.clearNoSpawn("broadcast_" .. key)
    if M.uploadCount() >= 3 then
        _initiate(st)
    else
        _relayObjective()
        ARC.log(string.format("[The Broadcast] Broadcast uploaded to %s (%d/3). It waits for the others.",
            _BY_KEY[key].cs, M.uploadCount()), "#80FF80")
    end
end

_relayComms = function(key, src, tgt)
    local st = MISSIONS.stateOf("broadcast")
    if not (st and _active("relays")) then
        setCommsMessage(_uploaded(key) and "Concord Broadcast Relay. Upload complete. Waiting."
            or "Concord Broadcast Relay. Access denied.")
        return
    end
    if _uploaded(key) then
        setCommsMessage("Concord Broadcast Relay. Upload complete. Waiting for broadcast initiation.")
        return
    end
    if not st.hacked[key] then
        setCommsMessage("Concord Broadcast Relay. Access denied. (Relay: hack any of its systems to 75% to break in.)")
        return
    end
    local menu
    menu = function(text)
        setCommsMessage(text)
        if not st.lasers_off[key] then
            addCommsReply("Disable defense lasers", function()
                st.lasers_off[key] = true
                if RT.valid(st.relays[key]) then _lasers(st.relays[key], false) end
                menu("Defense lasers offline.")
            end)
        end
        local last = M.uploadCount() == 2
        addCommsReply(last and "Upload the broadcast and initiate the broadcast"
            or "Upload the broadcast and wait for broadcast initiation", function()
            _upload(st, key)
            setCommsMessage(last and "Upload complete. Broadcast initiated on all Concord channels."
                or "Upload complete. Waiting for broadcast initiation.")
        end)
    end
    menu("Concord Broadcast Relay. Maintenance access granted.")
end

-- ── Thresh's hail ───────────────────────────────────────────────────────────

local _CALL = 'Thresh, on Dustmote\'s channel: "Well, friends, interesting things do seem to happen when you are '
    .. 'around. Big things are happening fast now, and the boss wants a word. You know where. Save all of your '
    .. 'ship logs from the Pale Sun waking. You might find that a Concord transponder changer will come in handy."'

local function _tickHook(st, now)
    local p, hob = ARC.player(), _station(_HOB)
    if not (p and hob) then return end
    if p:getDockedWith() then return end
    if RT.dist(p, hob) < M.CALL_U * U then return end
    if now < (st.next_call or 0) then return end
    st.next_call = now + 3
    if ARC.hail(_station(_DUSTMOTE), _CALL, "Thresh") then MISSIONS.phase("broadcast", "meet") end
end

-- ── Rezkov's meeting ────────────────────────────────────────────────────────

-- What Rezkov says about the crew's last dealings with him (the Rezkov arc's ending).
function M.pastLine()
    local d = RT.flag("rezkov_arc_done")
    if d == "concord_won" then
        return 'Rezkov, dry: "Yes, I know whose side you took at Dustmote. So does she. It turns out the three of '
            .. 'us wanted the same thing."'
    elseif d == "meridian_destroyed" then
        return '"I\'m sorry about the Meridian. We all are. Her deputy came to me."'
    elseif not d and RT.flag("rezkov_declined") then
        return '"You turned Thresh down once. I\'m glad you didn\'t twice."'
    end
    return nil
end

-- The evidence, piece by piece, then how far it will go.
function M.evidenceLines()
    local t = {}
    if RT.flag("ledger_evidence") then
        t[#t + 1] = "I've been holding the irregular accounting information you brought me for a time like this,"
    else
        t[#t + 1] = "We lost the Ledger's accounts, but Kael has enough of her own to show the money moved,"
    end
    if RT.flag("boneyard_hack_done") then
        t[#t + 1] = "and the Ashgrave archive shows what the money was for,"
    else
        t[#t + 1] = "though without the Ashgrave archive they'll call it bookkeeping,"
    end
    t[#t + 1] = "and when we combine that with irrefutable evidence of the atrocities the Concord leadership "
        .. "perpetrated and hid at the Pale Sun, your own logs of the waking, it might be enough of a push to tip "
        .. "things in a much better direction."
    if RT.flag("maw_arc_done") == "mercy" then
        t[#t + 1] = "Not all of them woke. The leadership will say that was you. We'll say who put them there."
    end
    local s = M.strength()
    t[#t + 1] = s >= 3 and "It will be enough." or (s == 2 and "It may be enough." or "It's what we have.")
    return table.concat(t, " ")
end

-- The meeting comes a page at a time, each short enough for the comms window without scrolling (the user,
-- 2026-12-09: one page holding Rezkov's and Kael's whole speeches scrolled). M.PAGE_MAX is the length the arc test
-- holds every page to.
M.PAGE_MAX = 520

-- Page 1: Rezkov's welcome, and who his guest is.
function M.greeting()
    local who = M.kaelAlive()
        and "This is Commander Kael."
        or "This is Lieutenant Commander Haddad. She served with Commander Kael, and she has Kael's files."
    return 'Rezkov spreads his hands. "Welcome, my talented friends. You are probably surprised to see a Concord '
        .. 'officer as my guest here. Let me explain. ' .. who .. ' She has a close view of the corrupt Concord '
        .. 'leadership. With all the lost Concord ships creating economic and political pressure, things are at a '
        .. 'critical inflection point."'
end

-- Page 2: the evidence, and how far it will go.
function M.evidenceText()
    return 'Rezkov: "' .. M.evidenceLines() .. '"'
end

local _HADDAD_FIRST = '"Lieutenant Commander Haddad. I kept Commander Kael\'s files. She told me that if anything '
    .. 'happened to her I would know who to give them to. I didn\'t expect it to be you."'

-- Pages 3-6, each {text, the crew's reply}: Rezkov (with his remark on the crew's past, if any), Kael on the
-- relays, Kael on the broadcast and Vane, Rezkov on the job. The last reply accepts.
function M.planPages()
    local she, past = _she(), M.pastLine()
    return {
        {(past and (past .. "\n\n") or "") .. 'Rezkov: "' .. she .. ' is here as an ally of ours, interested in seeing '
            .. 'the Concord become a force for good in the Drift. She\'s brought key information about how best to '
            .. 'broadcast the damning information we have to all of the citizens of the Concord."', "How?"},
        {she .. ': "Three broadcast relays carry every public channel in the Concord, one in each region: the Arbiter '
            .. 'Line, the Escrow Marches and the Core. They sit away from the main ports, so the traffic doesn\'t see '
            .. 'them, and they\'re guarded: a few warships each, and the relays defend themselves with lasers, harder '
            .. 'than anything you\'ve met on a hacking job."', "And then?"},
        {she .. ': "Break into each one and load the broadcast. When the third has it, it goes out everywhere at once. '
            .. 'Marshal Vane will call it treason, and he holds Ostia and what remains of the fleet. The broadcast will '
            .. 'cause him problems."', "Go on."},
        {'Rezkov: "And that is where you come in. We need you to sneak through Concord lines, hack each of those '
            .. 'relays, and initiate the broadcast. Your database has been updated with where they are."', "We're in."},
    }
end

-- The whole plan in one text (the GM guide's and the test's view of it).
function M.planText()
    local t = {}
    for _, p in ipairs(M.planPages()) do t[#t + 1] = p[1] end
    return table.concat(t, "\n\n")
end

-- Every page of the meeting, in order (the arc test checks each fits).
function M.meetingPages()
    local out = {M.greeting(), M.evidenceText()}
    if not M.kaelAlive() then table.insert(out, 2, _HADDAD_FIRST) end
    for _, p in ipairs(M.planPages()) do out[#out + 1] = p[1] end
    return out
end

local function _accept(st)
    if not _active("meet") then return end
    RT.flag("broadcast_accepted", true)   -- the briefing entry
    MISSIONS.phase("broadcast", "relays")
end

_stationComms = function(src, tgt)
    local st = MISSIONS.stateOf("broadcast")
    if _active("meet") then
        if not ARC.docked(src, tgt, '"Dock first. Some of what we have to say doesn\'t go over the air."') then return end
        if M.kaelAlive() then ARC.meet("broadcast", "kael_profile", "Kael")
        else ARC.meet("broadcast", "haddad_profile", "Haddad") end
        setCommsMessage(M.greeting())
        -- Pages 3-6 in turn; the last reply ("We're in.") accepts.
        local function page(i)
            local pages = M.planPages()
            setCommsMessage(pages[i][1])
            addCommsReply(pages[i][2], function()
                if i < #pages then
                    page(i + 1)
                else
                    _accept(st)
                    setCommsMessage('"Then go. Quietly, where you can. ' .. _she() .. ' and I will be ready."')
                end
            end)
        end
        local function evidence()
            setCommsMessage(M.evidenceText())
            addCommsReply("What do you need from us?", function() page(1) end)
        end
        if not M.kaelAlive() then
            addCommsReply("Lieutenant Commander?", function()
                setCommsMessage(_HADDAD_FIRST)
                addCommsReply("Go on.", evidence)
            end)
        else
            addCommsReply("Go on.", evidence)
        end
        return
    end
    if _active("relays") then
        setCommsMessage(string.format('"%d of the three relays have it. Keep going."', M.uploadCount()))
        return
    end
    if RT.flag("broadcast_arc_done") then
        if not RT.flag("broadcast_reported") then
            RT.flag("broadcast_reported", true)
            RT.clearObjective("broadcast")
        end
        -- The final mission, Road to Ostia (ostia.lua), takes it from here: its own hook at the forward base.
        setCommsMessage('Rezkov, at the forward base: "It\'s on every channel in the Concord. Now we see who listens. '
            .. _she() .. ' needs a little time to count her friends. When she has, you\'ll be the first to know."')
        return
    end
    setCommsMessage("[Rezkov's station] No response on this frequency.")
end

-- ── The broadcast goes out ──────────────────────────────────────────────────

_initiate = function(st)
    RT.flag("broadcast_strength", M.strength())
    RT.flag("broadcast_arc_done", "aired")
    MISSIONS.phase("broadcast", "done")
end

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("broadcast_brief", {
    want = function() return RT.flag("broadcast_accepted") end,
    title = "Rezkov: the Broadcast",
    text = function()
        local lines = {
            "THE JOB",
            "Hack three Concord broadcast relays, one in each Concord region, and upload the broadcast to each. "
                .. "The third one uploaded starts it on every Concord channel at once.",
            "",
            "THE RELAYS",
        }
        for _, r in ipairs(M.RELAYS) do
            lines[#lines + 1] = string.format("- %s: grid %s, %s.", r.cs, JOBS.gridRef(r.x * U, r.y * U), r.where)
        end
        for _, l in ipairs({
            "",
            "THE DEFENCES",
            "Each relay has an armed Concord guard, and spinning defense lasers (six arcs, gaps between them) that hit "
                .. "twice as hard as a hacking job's relay. Relay: hack any of its systems to 75%, then hail it to disable "
                .. "the lasers and upload the broadcast. No docking.",
            "",
            "GETTING THERE",
            "Concord space. Patrols as usual on the way, though not round the relays themselves. A fake transponder "
                .. "code (the Hob Works) buys ten minutes; firing on the Concord ends it.",
            "",
            "AFTERWARDS",
            "Rezkov and " .. _she() .. " will set up a forward base near Port Vesper. Report there once the broadcast "
                .. "is running.",
        }) do lines[#lines + 1] = l end
        return table.concat(lines, "\n")
    end,
    kv = function() return {["From"] = "Rezkov and " .. _she(), ["Relays"] = "3, one per Concord region"} end,
})

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    _despawnRelays(st)
    _despawnStation(st)
    RT.clearObjective("broadcast")
end

function M.resolve(st)
    for _, r in ipairs(M.RELAYS) do PROX.clearNoSpawn("broadcast_" .. r.key) end
    -- The relays stay a while, then leave the board; the guards with them.
    local relays, guards = st.relays, st.guards
    st.relays, st.guards = {}, {}
    RT.after(120, function()
        for _, r in pairs(relays or {}) do if RT.valid(r) then r:setCanBeDestroyed(true) end end
        ARC.kill(relays or {})
        for _, g in pairs(guards or {}) do ARC.kill(g) end
    end, "broadcast_cleanup")
    _toForwardBase(st)
    if not RT.flag("broadcast_reported") then
        RT.setObjective("Report to Rezkov", true, "broadcast")
    end
    ARC.log("[The Broadcast] The broadcast is on every Concord channel. Rezkov and " .. _she()
        .. " are moving to a forward base near Port Vesper. Report there.", "#80FF80")
    AFTERMATH.sync()
end

function M.on_cancel(st)
    RT.cancelTimer("broadcast_cleanup")
    _clearWorld(st)
end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.route("broadcast", {
            {"broadcast_arc_done", "done"},
            {"broadcast_accepted", "relays"},
            {"broadcast_called",   "meet"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) st.next_call = 0 end,
    update = function(st, delta, now) _tickHook(st, now) end,
}

M.phases.meet = {
    enter = function(st)
        RT.flag("broadcast_called", true)
        _spawnStation(st, _RWX, _RWY, true)
        RT.setObjective("Meet Rezkov", true, "broadcast")
    end,
}

M.phases.relays = {
    enter = function(st)
        _spawnStation(st, _RWX, _RWY, true)
        _spawnRelays(st)
        _relayObjective()
    end,
    update = function(st, delta, now)
        for _, r in ipairs(M.RELAYS) do
            if not _uploaded(r.key) then _checkHack(st, r.key) end
        end
    end,
}

-- ── Trigger: the Maw done and celebrated ────────────────────────────────────

M.triggers = {
    not_flagged    = {"broadcast_arc_done"},
    requires       = function() return RT.flag("maw_celebrated") and true or false end,
    requires_label = "The Maw done and celebrated at Hob's Landing",
}

M.phase_order = {"init", "hook", "meet", "relays"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"broadcast_"}

M.flags = {
    broadcast_called   = "Thresh's hail got through: Rezkov's station is back (the meeting)",
    broadcast_accepted = "the crew took the job at Rezkov's station (the briefing entry; the relays)",
    ["broadcast_up_*"] = "broadcast_up_<arbiter|marches|core>: the broadcast uploaded to that relay",
    broadcast_strength = "how much evidence it carried, 1-3: the Pale Sun testimony, + the Ledger, + the Ashgrave archive",
    broadcast_reported = "reported to Rezkov at the forward base (the final mission's hook, when built)",
    ["broadcast_met_*"] = "Science DB profile met at Rezkov's station (kael, or haddad when Kael is dead), set by ARC.meet",
    broadcast_arc_done = 'outcome: "aired" (the broadcast started)',
}
M.reads = {"maw_celebrated", "maw_arc_done", "kael_alive", "rezkov_arc_done", "rezkov_declined",
    "ledger_evidence", "boneyard_hack_done"}

M.gm_state_fn = function()
    local st = MISSIONS.stateOf("broadcast") or {}
    local ph = MISSIONS.phaseOf("broadcast")
    if MISSIONS.statusOf("broadcast") == "done" then
        return string.format("Aired (strength %s)%s", tostring(RT.flag("broadcast_strength")),
            RT.flag("broadcast_reported") and ", reported" or ": report at the base")
    end
    if ph == "relays" then
        local hacked = {}
        for _, r in ipairs(M.RELAYS) do
            if not _uploaded(r.key) and st.hacked and st.hacked[r.key] then hacked[#hacked + 1] = r.key end
        end
        return string.format("Relays %d/3 uploaded%s (strength %d)", M.uploadCount(),
            #hacked > 0 and ("; hacked: " .. table.concat(hacked, ", ")) or "", M.strength())
    end
    if ph == "hook" then return "Waiting: the Magpie " .. M.CALL_U .. "U from Hob's" end
    if ph == "meet" then return "Meet Rezkov (" .. _she() .. " aboard)" end
    return ph or MISSIONS.statusOf("broadcast")
end

M.gm_reset = function(st, target)
    RT.cancelTimer("broadcast_cleanup")
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("broadcast", function(name) return false end)
end

M.completed = {
    hook = function(st) RT.flag("broadcast_called", true) end,
    meet = function(st)
        RT.flag("broadcast_accepted", true)
        if M.kaelAlive() then SCIDB.quietly(SCIDB.meet, "broadcast", "kael_profile")
        else SCIDB.quietly(SCIDB.meet, "broadcast", "haddad_profile") end
    end,
    relays = function(st)
        for _, r in ipairs(M.RELAYS) do RT.flag("broadcast_up_" .. r.key, true) end
    end,
}

local _jump = ARC.jumper("broadcast")

M.gm_states = {
    {key = "hook",   label = "→ Hook",   fn = _jump("hook")},
    {key = "meet",   label = "→ Meet",   fn = _jump("meet")},
    {key = "relays", label = "→ Relays", fn = _jump("relays")},
    {key = "done_aired", label = "→ Done: Aired", fn = _jump("done", function()
        RT.flag("broadcast_strength", M.strength())
        RT.flag("broadcast_arc_done", "aired")
    end)},
}

local function _hackHelper(key, label)
    return {label = label, phases = {"relays"}, fn = function(st)
        if not _uploaded(key) then st.force_hack[key] = true end
    end}
end

M.gm_actions = {
    ARC.travel("Rezkov's", {"meet"}, function(st) return st.station end),
    ARC.travel("Arbiter", {"relays"}, function(st) return st.relays.arbiter end),
    ARC.travel("Marches", {"relays"}, function(st) return st.relays.marches end),
    ARC.travel("Core", {"relays"}, function(st) return st.relays.core end),
    _hackHelper("arbiter", "Hack Arbiter"),
    _hackHelper("marches", "Hack Marches"),
    _hackHelper("core", "Hack Core"),
}

if ACH and ACH.define then
    ACH.define{id = "on_every_channel", name = "On Every Channel", category = "story", hidden = true,
        desc = "Start the broadcast that told the Concord the truth.",
        check = function(s) return RT.flag("broadcast_arc_done") ~= nil end}
end

-- ── Aftermath news (missions/_aftermath.lua: told once each, after the outcome): by how much the broadcast
-- carried (broadcast_strength) ───────────────────────────────────────────────────────────────────────
M.news = {
    {id = "aftermath_broadcast_3",
     when = function() return RT.flag("broadcast_arc_done") ~= nil and (RT.flag("broadcast_strength") or 1) >= 3 end,
     text = "Did you see it? Every Concord channel at once: the accounts, the Ashgrave files, the Pale Sun. Whole crews are walking off their ships in the Core, and the Concord's not saying anything."},
    {id = "aftermath_broadcast_2",
     when = function() return RT.flag("broadcast_arc_done") ~= nil and RT.flag("broadcast_strength") == 2 end,
     text = "That broadcast's all anyone in the Concord talks about. Half of them believe it. The other half are being told not to."},
    {id = "aftermath_broadcast_1",
     when = function() return RT.flag("broadcast_arc_done") ~= nil and (RT.flag("broadcast_strength") or 1) <= 1 end,
     text = "Somebody hijacked every Concord channel to show the Pale Sun waking. The Concord calls it a hoax. Some of its own crews have stopped saying so."},
}

MISSIONS.register(M)
