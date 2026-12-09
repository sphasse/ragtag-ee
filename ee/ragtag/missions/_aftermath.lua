-- ee/ragtag/missions/_aftermath.lua
-- AFTERMATH: the rumors that follow the crew's exploits, in one list.
--
-- Each entry is a rumor with a fixed id, the category of the arc it belongs to (so an arc's reset
-- still removes it with RUMORS.removeCategory) and a condition on the saved arc flags. AFTERMATH.sync
-- puts on the rumor pool every entry whose condition holds and takes off every entry whose condition
-- no longer holds (a GM rewind). It runs every second from MISSIONS.update, at session start and
-- whenever an arc resolves, so the rumors come back every session.
--
-- News is told once: when a ship hears an aftermath rumor it leaves the rumor pool at once (`once`)
-- and is marked in the campaign save (`campaign.rumors_heard`), so it is not put back this session or
-- any later one. A rumor whose condition stops holding loses its mark, so a GM replay of an arc
-- brings its news back.
--
-- Rumors that need two arcs go here too: give the entry a condition on both arcs' flags.
-- All entries are priority 3 (news tier, weight 13: above arc seeds): they share the rumor cooldown with
-- the other weighted tiers; never use a hook priority (>= 5) for news, it drowns out everything else.

AFTERMATH = AFTERMATH or {}

local F = function(name) return RT.flag(name) end

-- The Boneyard fight: won (with or without the drones) or the fleet left alive.
local function _bnyBeaten()
    -- boneyard_fleet_beaten is set at resolve; saves from before it have only the command ship flag.
    return F("boneyard_fleet_beaten") or F("boneyard_battlegroup_destroyed")
end
local function _bnyDone() return F("boneyard_arc_done") end

AFTERMATH.ENTRIES = {
    -- ── Boneyard ────────────────────────────────────────────────────────────
    {id = "aftermath_boneyard_torn_apart", category = "BONEYARD_DONE",
     when = function() return _bnyDone() and _bnyBeaten() and F("boneyard_drone_flip") end,
     text = "Word's out — a Concord battle group got torn apart in the Boneyard. Something woke those drones up. Official Concord statement: none."},
    {id = "aftermath_boneyard_lost_group", category = "BONEYARD_DONE",
     when = function() return _bnyDone() and _bnyBeaten() and not F("boneyard_drone_flip") end,
     text = "A Concord battle group went into the Boneyard and didn't come out. Official Concord statement: none."},
    {id = "aftermath_boneyard_swept", category = "BONEYARD_DONE",
     when = function() return _bnyDone() and not _bnyBeaten() end,
     text = "Concord swept the Boneyard. Called it a routine security operation. Nobody's buying it."},
    {id = "aftermath_boneyard_pale_sun", category = "BONEYARD_DONE",
     when = _bnyDone,
     text = "Whatever Concord had locked in the Boneyard, someone got to it. The rumors about the Pale Sun are getting louder."},
    {id = "aftermath_boneyard_senate", category = "BONEYARD_DONE",
     when = function() return _bnyDone() and _bnyBeaten() end,
     text = "The Senate's defence committee wants to know how a full battle group was lost on a 'routine security operation'. Marshal Vane has asked for the hearing to be held in closed session."},
    {id = "aftermath_boneyard_recalled", category = "BONEYARD_DONE",
     when = function() return _bnyDone() and not _bnyBeaten() end,
     text = "The battle group that swept the Boneyard went straight back to Ostia. No shore leave, no comms, and a Senate aide says nobody will tell them what it was guarding."},
    -- The drones after the arc (the user, 2026-12-09): awake, thinking, the Annex their god, hostile to all
    -- (so no ally against the Concord). Whatever the outcome; the arc turns the Boneyard hostile again.
    {id = "aftermath_boneyard_drones_think", category = "BONEYARD_DONE",
     when = _bnyDone,
     text = "A Hob's Landing engineer listened in on the Boneyard drones for a week. Says they're not running war code any more. They're thinking. Talking to each other, and not about us."},
    {id = "aftermath_boneyard_drones_annex", category = "BONEYARD_DONE",
     when = _bnyDone,
     text = "Scavenger crew got close to the Ashgrave Annex. The drones were circling it in slow rings, like a procession. Then every one of them turned and came for the scavengers."},
    {id = "aftermath_boneyard_drones_god", category = "BONEYARD_DONE",
     when = _bnyDone,
     text = "The Boneyard drones don't answer to the Concord, or the Corsairs, or anyone. Old spacers say they've made the Annex their god, and they don't want visitors at the shrine."},

    -- ── Ledger ──────────────────────────────────────────────────────────────
    {id = "aftermath_ledger_audit_stopped", category = "LEDGER_DONE",
     when = function() return F("ledger_arc_done") == "full" end,
     text = "Concord's audit at Lumen just stopped. Nobody closed it. Nobody explains it. The auditors look scared."},
    {id = "aftermath_ledger_resignations", category = "LEDGER_DONE",
     when = function() return F("ledger_arc_done") == "full" end,
     text = "Two senior Treasury clerks at Lumen resigned the same morning. Word is Deputy Secretary Voss has stopped taking meetings."},
    {id = "aftermath_ledger_audit_closed", category = "LEDGER_DONE",
     when = function() return F("ledger_arc_done") == "lost" end,
     text = "Concord closed its audit at Lumen. Official word: an accounting error, corrected."},
    {id = "aftermath_ledger_commendation", category = "LEDGER_DONE",
     when = function() return F("ledger_arc_done") == "lost" end,
     text = "The Audit Service got a commendation and a bigger budget after Lumen. Whatever they caught, the Treasury's very pleased about it."},

    -- ── Corsair ─────────────────────────────────────────────────────────────
    {id = "aftermath_corsair_second_settlement", category = "CORSAIR_DONE",
     when = function() return F("corsair_arc_done") == "defended" end,
     text = "A whole Concord battle group died off Blackwater. The Corsairs are calling it the Second Settlement."},
    {id = "aftermath_corsair_squadrons", category = "CORSAIR_DONE",
     when = function() return F("corsair_arc_done") == "defended" end,
     text = "Fleet Command pulled two squadrons off the Arbiter Line to cover the hole Blackwater left. Border captains say they're stretched thin, and the tariff collectors are nervous."},
    {id = "aftermath_corsair_vane", category = "CORSAIR_DONE",
     when = function() return F("corsair_arc_done") == "defended" end,
     text = "Marshal Vane told the Senate Blackwater was a setback, not a defeat. He wants a new battle group, and he wants it built at Sentinel."},
    {id = "aftermath_corsair_burning", category = "CORSAIR_DONE",
     when = function() return F("corsair_arc_done") == "failed" end,
     text = "Blackwater's burning, they say. The Concord calls it a clean-up. The Corsair families scattered into the Gauntlet."},
    {id = "aftermath_corsair_medals", category = "CORSAIR_DONE",
     when = function() return F("corsair_arc_done") == "failed" end,
     text = "Marshal Vane's handing out medals for Blackwater. Half the Border stations wouldn't fly the flag for the ceremony."},

    -- ── Hob Works (the Treasury convoy) ─────────────────────────────────────
    {id = "aftermath_hob_robbed", category = "HOB_DONE",
     when = function() return F("hob_heist") == "boarded" end,
     text = "A Treasury transport was stopped and stripped inside the Core, two Navy escorts and all. The Concord says it was a training exercise."},
    {id = "aftermath_hob_wreck", category = "HOB_DONE",
     when = function() return F("hob_heist") == "destroyed" end,
     text = "A Treasury convoy blew up on the lane to Sentinel. Fleet Command says an accident; the Senate wants to know why a payroll needed warships."},
    {id = "aftermath_hob_yard", category = "HOB_DONE",
     when = function() local h = F("hob_heist") return h == "boarded" or h == "destroyed" end,
     text = "Sentinel Fleet Yard laid off half its yard crews this week. The pay from Lumen never arrived, and Marshal Vane's new hulls are sitting unfinished."},
    {id = "aftermath_hob_senate", category = "HOB_DONE",
     when = function() local h = F("hob_heist") return h == "boarded" or h == "destroyed" end,
     text = "Two senators are asking how the Treasury lost a convoy inside the Core. Somebody at Lumen is going to lose their job over it."},

    -- ── Cold Chain (the Tamsin fever) ───────────────────────────────────────
    {id = "aftermath_coldchain_broke", category = "COLDCHAIN_DONE",
     when = function() return F("coldchain_arc_done") == "delivered" end,
     text = "Tamsin's fever broke. Dr. Varga's sending fresh bread to every crew that docks there."},
    {id = "aftermath_coldchain_half", category = "COLDCHAIN_DONE",
     when = function() return F("coldchain_arc_done") == "spoiled" end,
     text = "Half of Tamsin's sick are back on their feet. The other half are still waiting on the Concord's proper channels."},
    {id = "aftermath_coldchain_ghost", category = "COLDCHAIN_DONE",
     when = function() local d = F("coldchain_arc_done") return F("coldchain_seen") == "code" and (d == "delivered" or d == "spoiled") end,
     text = "Somebody walked into Ostia's medical depot with an approved order and walked out with a case of fever cure. The Concord says it never happened."},
    {id = "aftermath_coldchain_notice", category = "COLDCHAIN_DONE",
     when = function() local d = F("coldchain_arc_done") return F("coldchain_seen") == "seen" and (d == "delivered" or d == "spoiled") end,
     text = "The Concord's posted a notice on a freighter that robbed its own medical depot at Ostia. Border captains keep buying that crew drinks."},

    -- ── The Bounty (Pell Ashby) ─────────────────────────────────────────────
    {id = "aftermath_bounty_trial", category = "BOUNTY_DONE",
     when = function() return F("bounty_arc_done") == "bounty" end,
     text = "The Rimward Haulers Guild got its bookkeeper back. Nobody's seen him since, and nobody's seen the payroll either."},
    {id = "aftermath_bounty_books", category = "BOUNTY_DONE",
     when = function() return F("bounty_arc_done") == "bounty" end,
     text = "Rimward Haulers' crews are asking why the guild wanted that bookkeeper alive so badly. Somebody's going through the old pay slips."},
    {id = "aftermath_bounty_sanctuary", category = "BOUNTY_DONE",
     when = function() return F("bounty_arc_done") == "released" end,
     text = "Pell Ashby was seen at Saint Brennan's, sweeping the chapel floor. The guild's bounty is still posted. Nobody's collecting."},
    {id = "aftermath_bounty_backpay", category = "BOUNTY_DONE",
     when = function() return F("bounty_arc_done") == "released" end,
     text = "Some Rimward Haulers crews got back pay this month from an account nobody can trace. The guild says it wasn't them."},

    -- ── The Holdout (Breaker's Claim) ───────────────────────────────────────
    {id = "aftermath_holdout_held", category = "HOLDOUT_DONE",
     when = function() return F("holdout_arc_done") == "defended" end,
     text = "Breaker's Claim held off the Shroud Raiders. Calloway's crews are back on the rocks, and they've put a new name on their wall."},
    {id = "aftermath_holdout_fog", category = "HOLDOUT_DONE",
     when = function() return F("holdout_arc_done") == "defended" end,
     text = "The Shroud Raiders lost three waves of ships at Breaker's Claim. They're quieter in the fog these days."},
    {id = "aftermath_holdout_fallen", category = "HOLDOUT_DONE",
     when = function() local d = F("holdout_arc_done") return d == "fallen" or d == "lost" end,
     text = "The Shroud Raiders burned Breaker's Claim. Calloway's crews got out in the lifeboats. She says they'll be back on the rocks by spring."},
    -- ── The Collection (Calder's Reach) ─────────────────────────────────────
    {id = "aftermath_collection_held", category = "COLLECTION_DONE",
     when = function() return F("collection_arc_done") == "defended" end,
     text = "A Concord collection crew came to Calder's Reach and didn't leave. Ostrander says the Reach's taxes are paid, and the Concord can come and argue about it."},
    {id = "aftermath_collection_collected", category = "COLLECTION_DONE",
     when = function() local d = F("collection_arc_done") return d == "fled" or d == "lost" end,
     text = "The Concord collected at Calder's Reach. Twice, the miners say. Ostrander's keeping the receipts."},
    -- ── Repo (Halcyon Rest) ─────────────────────────────────────────────────
    {id = "aftermath_repo_freed", category = "REPO_DONE",
     when = function() return F("repo_arc_done") == "freed" end,
     text = "The Grey Heron came home to Halcyon with every one of her crew. Somebody stopped a Concord customs cutter dead and didn't scratch the people aboard."},
    {id = "aftermath_repo_killed", category = "REPO_DONE",
     when = function() return F("repo_arc_done") == "killed" end,
     text = "Halcyon Rest put a new name on its wall: the Grey Heron's crew. They died aboard a Concord cutter. The Concord says pirates did it."},
    {id = "aftermath_repo_seized", category = "REPO_DONE",
     when = function() local d = F("repo_arc_done") return d == "seized" or d == "lost" end,
     text = "The Grey Heron's in a Concord impound yard at Arbiter, and her crew in a Concord cell. Halcyon's still asking for them."},
    {id = "aftermath_icehaul_water", category = "ICEHAUL_DONE",
     when = function() return F("icehaul_arc_done") == "delivered" end,
     text = "Hob's Landing lifted the water rationing. Somebody towed in a whole chunk of the Kestrel comet, and the Landing's drinking it."},
    {id = "aftermath_maw_liberation", category = "MAW_DONE",
     when = function() return F("maw_arc_done") == "liberation" end,
     text = "Ships are coming out of the Maw with their running lights on, asking the way to Lastchance. They say they're from the Pale Sun. They say they've been asleep."},
    {id = "aftermath_maw_mercy", category = "MAW_DONE",
     when = function() return F("maw_arc_done") == "mercy" end,
     text = "The Hollow are gone. Woke up as people, the ones that were left. There are wrecks all through the Maw, and Lastchance is reading every registry."},
    -- ── The Road to Ostia (the finale) ──────────────────────────────────────
    {id = "aftermath_ostia_republic", category = "OSTIA_DONE",
     when = function() return F("ostia_arc_done") == "victory" end,
     text = "Ostia's flying the Republic's colours. They say Kael's going to open the Senate's doors and let the Border in to watch."},
    {id = "aftermath_ostia_vane", category = "OSTIA_DONE",
     when = function() return F("ostia_arc_done") == "victory" end,
     text = "Marshal Vane went down with the Sovereign Will. Half the Core's mourning him. The other half's dancing in the corridors."},
    {id = "aftermath_ostia_magpie", category = "OSTIA_DONE",
     when = function() return F("ostia_arc_done") == "victory" end,
     text = "Every port from Arbiter to Ostia has a free round waiting for the crew of the Magpie. Most of them have a plaque, too."},
    -- ── The Broadcast: by how much it carried (broadcast_strength) ──────────
    {id = "aftermath_broadcast_3", category = "BROADCAST_DONE",
     when = function() return F("broadcast_arc_done") ~= nil and (F("broadcast_strength") or 1) >= 3 end,
     text = "Did you see it? Every Concord channel at once: the accounts, the Ashgrave files, the Pale Sun. Whole crews are walking off their ships in the Core, and the Concord's not saying anything."},
    {id = "aftermath_broadcast_2", category = "BROADCAST_DONE",
     when = function() return F("broadcast_arc_done") ~= nil and F("broadcast_strength") == 2 end,
     text = "That broadcast's all anyone in the Concord talks about. Half of them believe it. The other half are being told not to."},
    {id = "aftermath_broadcast_1", category = "BROADCAST_DONE",
     when = function() return F("broadcast_arc_done") ~= nil and (F("broadcast_strength") or 1) <= 1 end,
     text = "Somebody hijacked every Concord channel to show the Pale Sun waking. The Concord calls it a hoax. Some of its own crews have stopped saying so."},
}

AFTERMATH.PRIORITY      = 3
AFTERMATH.SYNC_INTERVAL = 1     -- seconds between syncs from MISSIONS.update
AFTERMATH._session_heard = AFTERMATH._session_heard or {}   -- id -> true: heard this session
AFTERMATH._next_sync    = 0

-- The saved "heard" marks (id -> true). nil when there is no campaign (nothing is saved then).
local function _saved()
    local c = RT.campaign
    if type(c) ~= "table" then return nil end
    if type(c.rumors_heard) ~= "table" then c.rumors_heard = {} end
    return c.rumors_heard
end

local function _onPool(id)
    for _, r in ipairs(RUMORS._injected) do if r.id == id then return true end end
    return false
end

local function _heard(e)
    AFTERMATH._session_heard[e.id] = true
    local saved = _saved()
    if saved and not saved[e.id] then
        saved[e.id] = true
        RT.saveCampaign()
    end
end

-- Bring the rumor pool in line with the arc flags.
function AFTERMATH.sync()
    if not RUMORS or not RUMORS.add then return end
    local saved = _saved() or {}
    for _, e in ipairs(AFTERMATH.ENTRIES) do
        local ok, holds = pcall(e.when)
        holds = ok and holds and true or false
        if holds then
            -- Told once (this session or an earlier one, saved or not): retired.
            local retired = saved[e.id] or AFTERMATH._session_heard[e.id]
            if not retired and not _onPool(e.id) then
                RUMORS.add({id = e.id, text = e.text, priority = AFTERMATH.PRIORITY, category = e.category,
                            once = true, on_heard = function() _heard(e) end})
            elseif retired and _onPool(e.id) then
                RUMORS.remove(e.id)
            end
        else
            if _onPool(e.id) then RUMORS.remove(e.id) end
            if saved[e.id] then saved[e.id] = nil end   -- a rewind: the news can be told again
            AFTERMATH._session_heard[e.id] = nil
        end
    end
end

function AFTERMATH.update()
    local now = getScenarioTime and getScenarioTime() or 0
    if now < AFTERMATH._next_sync then return end
    AFTERMATH._next_sync = now + AFTERMATH.SYNC_INTERVAL
    AFTERMATH.sync()
end
