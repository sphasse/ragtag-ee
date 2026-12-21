-- ee/ragtag/missions/list.lua
-- The List: Marit Sauvola's side mission. A small, skippable arc after the Boneyard. Sauvola runs
-- Lastchance; twenty years ago her parents stayed aboard the colony tender Kittiwake (PSC-0417) when
-- the Pale Sun went quiet, and she thinks they are still out there. Every Hollow ship still carries
-- its colony registry (HOLLOW, ee/ragtag/world/shared/hollow.lua), and she pays for full scans of them, matching
-- them one by one. GM guide: docs/GM_LIST_MISSION.md
--
-- Structure: init -> hook -> listing -> done ("found")
--   hook     a hook rumor (Independent ports); docked at Lastchance, Sauvola's [SPECIAL] reply: the
--            Kittiwake, and the first job.
--   listing  a job in hand: every Maw ship the Magpie fully scans that is not on her list yet is
--            recorded (PAY_EACH cr each, up to BUDGET cr a job; the Kittiwake always). Reported at
--            Lastchance: paid, saved to her list (list_paid, across jobs and sessions). Then she has
--            to earn the money again: the next job opens after a while (REOPEN_MIN-REOPEN_MAX s, or at
--            the next session). The Maw is finite (HOLLOW: garrisons, a patrol pool, the Kittiwake),
--            so the list cannot be farmed.
--   done     PSC-0417 reported: "Can you bring them back?" (list_arc_done = "found"). The Maw arc
--            reads it for Sauvola's thanks after the wake.

local M = {}
M.id             = "list"
M.name           = "The List"
M.summary        = "Marit Sauvola at Lastchance pays for full scans of Hollow ships, matching their Pale Sun registries "
    .. "against her list, hoping to find the Kittiwake and her parents. The crew works the list until they do."
M.repeatable     = false
M.locks_jobs     = false
M.auto_start     = true
M.start_phase    = "init"
M.no_auto_cancel = true

local U = 1000

-- ── Tuning ──────────────────────────────────────────────────────────────────
-- Playtest, 2026-12-20: the crew passed the List by. Pay 50 -> 100 a ship (the budget with it: still four ships a job),
-- and Sauvola asks rather than states.
M.PAY_EACH   = 100     -- cr for each new registry
M.BUDGET     = 400     -- the most she can pay for one job (all she has saved: four ships)
M.REOPEN_MIN = 900     -- s before she can hire the crew again (random between the two)
M.REOPEN_MAX = 1800
M.SCAN_R     = 30000   -- scanned ships are looked for within this of the Magpie, once a second

local _LASTCHANCE = "Lastchance Outpost"
M.KITTIWAKE_AT = {x = 170 * U, y = 136 * U}   -- drift.lua's placement

function M.init_state()
    return {
        open      = false,   -- a new job is on offer (she has the money again)
        reopen_at = nil,     -- when it opens again (scenario time)
        next_poll = 0,
        told      = {},      -- registries already logged this job (already on her list, or over budget)
        -- After the wake (_tickThanks): the objective set, when the hail was first tried, what it paid.
        told_dock = false,
        thanks_since = nil,
        thanks_pay = nil,
        next_thanks = 0,
    }
end

-- ── Small helpers ───────────────────────────────────────────────────────────

local _active, _st = ARC.accessors("list")


-- Saved registry sets as comma-separated strings (flags are plain values).
local function _split(s)
    local out = {}
    for r in tostring(s or ""):gmatch("[^,]+") do out[#out + 1] = r end
    return out
end
local function _has(list, x) for _, v in ipairs(list) do if v == x then return true end end return false end

function M.paid() return _split(RT.flag("list_paid")) end
function M.job() local j = RT.flag("list_job"); if j == nil then return nil end return _split(j) end
local function _setJob(list) RT.flag("list_job", table.concat(list, ",")) end

-- How many of the job's registries she pays for (the Kittiwake always, the rest up to the budget).
local function _payable(job)
    local n = 0
    for _, r in ipairs(job) do if r ~= HOLLOW.KITTIWAKE then n = n + 1 end end
    return n
end
function M.maxShips() return math.floor(M.BUDGET / M.PAY_EACH) end

-- The Kittiwake as it is in the world now (for the GM travel button), found by its registry.
local function _kittiwake()
    for _, o in ipairs(getObjectsInRadius(M.KITTIWAKE_AT.x, M.KITTIWAKE_AT.y, 15000)) do
        if HOLLOW.registryOf(o) == HOLLOW.KITTIWAKE then return o end
    end
end

-- ── Recording scans ─────────────────────────────────────────────────────────

-- One registry scanned by the Magpie: recorded for the job when it is new and within the budget.
function M.record(reg)
    local job = M.job()
    if not job or not HOLLOW.payable(reg) or _has(job, reg) then return false end
    local st = _st() or {}
    st.told = st.told or {}
    if _has(M.paid(), reg) then
        if not st.told[reg] then
            st.told[reg] = true
            ARC.log("[Science] Registry " .. reg .. ": already on Sauvola's list.", "#A0C0E0")
        end
        return false
    end
    if reg == HOLLOW.KITTIWAKE then
        job[#job + 1] = reg
        _setJob(job)
        ARC.log("[Science] Registry " .. reg .. ". The Kittiwake. That's Sauvola's ship.", "#FFE080")
        RT.setObjective("Tell Sauvola", true, "list")
        return true
    end
    if _payable(job) >= M.maxShips() then
        if not st.told[reg] then
            st.told[reg] = true
            ARC.log("[Science] Registry " .. reg .. " read. Sauvola can't pay for more than "
                .. M.maxShips() .. " this time: report at Lastchance.", "#A0C0E0")
        end
        return false
    end
    job[#job + 1] = reg
    _setJob(job)
    ARC.log(string.format("[Science] Registry %s recorded for Sauvola's list (%d of %d).", reg, _payable(job), M.maxShips()), "#80FF80")
    if _payable(job) >= M.maxShips() then RT.setObjective("Report to Sauvola", true, "list") end
    return true
end

local function _poll(st, now)
    if now < (st.next_poll or 0) then return end
    st.next_poll = now + 1
    local p = ARC.player()
    if not p or not M.job() then return end
    local x, y = p:getPosition()
    -- Nearest first: when several are scanned at once and the budget runs out, the ones closest to the ship
    -- count (getObjectsInRadius's own order follows the engine's entity layout, which any spawn can shuffle).
    local near = getObjectsInRadius(x, y, M.SCAN_R)
    local d2 = {}
    for _, o in ipairs(near) do
        local ox, oy = o:getPosition()
        d2[o] = ox and ((ox - x) ^ 2 + (oy - y) ^ 2) or math.huge
    end
    table.sort(near, function(a, b) return d2[a] < d2[b] end)
    for _, o in ipairs(near) do
        local reg = HOLLOW.registryOf(o)
        -- A ship the Lullaby woke is scanned for everyone and can answer for itself: not the list's
        -- work (except the Kittiwake, which still ends it).
        if reg and HOLLOW.isWoken(o) and reg ~= HOLLOW.KITTIWAKE then reg = nil end
        if reg and isObjectType(o, "CpuShip") then
            local ok, yes = pcall(function() return o:isFullyScannedBy(p) end)
            if ok and yes then M.record(reg) end
        end
    end
end

-- ── Sauvola's dialogs ───────────────────────────────────────────────────────

local _LINES = {
    "Not her.",
    "That one was a grain hauler. Forty families.",
    "A medical runner. I knew the pilot's brother.",
    "Ore tug. Six crew. They used to bring us ice.",
    "A school ship. I'm not going to think about that one.",
    "Survey cutter. Two people. Married, I think.",
    "Not her. A water carrier.",
    "That one never even left the yards before. Brand new, back then.",
}

local function _startJob()
    _setJob({})
    local st = _st()
    if st then st.open, st.reopen_at, st.told = false, nil, {} end
    RT.setObjective("Scan Hollow ships", true, "list")
end

local function _jobTerms()
    return M.PAY_EACH .. " credits for every Maw ship you fully scan that isn't on my list yet. It's everything "
        .. "I've put by: " .. M.BUDGET .. " credits. That's all there is, but it's yours."
end

local function _firstJob()
    setCommsMessage('The stationmaster is a woman in her thirties, short ash-blonde hair, a heavy green station coat, at a console '
        .. 'covered in handwritten registry numbers. She looks up before you\'re through the hatch. "You came. Thank you. '
        .. 'Marit Sauvola. I run Lastchance, for what that\'s worth. Please, sit a minute."\n\n'
        .. '"Twenty years ago I was sixteen, on the last shuttle out of the Pale Sun. My parents stayed aboard '
        .. 'the Kittiwake, a colony tender, to get the last families off. Registry PSC-0417. She\'s in no wreck '
        .. 'report. I think they\'re still out there. I have to think that."')
    addCommsReply("Go on.", function()
        setCommsMessage('"Every Hollow ship still carries its colony registry, under whatever they did to the hulls. '
            .. 'A full scan reads it. I\'ve been matching them against the colony rolls, one by one, for twenty years, '
            .. 'and almost nobody will fly out there for me any more."\n\n'
            .. '"' .. _jobTerms() .. ' Please. Bring me the registries."')
        addCommsReply("We'll do it.", function()
            RT.flag("list_met", true)
            ARC.meet("list", "sauvola_profile", "Marit Sauvola")
            _startJob()
            MISSIONS.phase("list", "listing")
            setCommsMessage('She lets out a breath she seems to have been holding for a long time. "Thank you. Get close '
                .. 'enough to scan them and they\'ll know you\'re there. Please, don\'t die for my list."')
        end)
        addCommsReply("Not right now.", function()
            setCommsMessage('"I understand. Everybody says that." She looks back at the numbers. "If you change your '
                .. 'mind, I\'ll be here. I\'m always here."')
        end)
    end)
end

local function _report()
    local job = M.job() or {}
    local paid = M.paid()
    local lines, found = {}, false
    for _, r in ipairs(job) do
        paid[#paid + 1] = r
        if r == HOLLOW.KITTIWAKE then found = true
        else lines[#lines + 1] = r .. ': "' .. _LINES[math.random(#_LINES)] .. '"' end
    end
    local pay = #job * M.PAY_EACH
    RT.flag("list_paid", table.concat(paid, ","))
    RT.clearFlag("list_job")
    if pay > 0 then RT.addCredits(pay, "The List: " .. #job .. " registries for Sauvola") end
    RT.clearObjective("list")
    local text = 'Sauvola reads the registries off your scan one by one, checking each against a list on her screen.\n\n'
        .. table.concat(lines, "\n") .. (#lines > 0 and "\n\n" or "")
        .. '"' .. pay .. ' credits. It\'s all I have."'
    if found then
        setCommsMessage(text)
        addCommsReply("There's one more.", function()
            -- (Reported before the wake: after it, she hails the crew herself, _tickThanks.)
            setCommsMessage('"PSC-0417." She reads it twice, then a third time. For a while she says nothing at all.\n\n'
                .. '"Running. On the far side of the Maw. Twenty years." Her voice is very level. "Then they\'re out there. '
                .. 'Whatever they are now, they\'re out there."\n\n'
                .. 'She finally looks up at you. "The Hob Works are building something, aren\'t they. Everybody out here has heard. '
                .. 'Can you bring them back?"')
            RT.flag("list_arc_done", "found")
            MISSIONS.phase("list", "done")
        end)
        return
    end
    local st = _st()
    if st then
        st.open = false
        st.reopen_at = getScenarioTime() + math.random(M.REOPEN_MIN, M.REOPEN_MAX)
    end
    setCommsMessage(text .. '\n\n"Come back in a while. I\'ll have scraped together more by then."')
end

-- ── After the wake: the List ends at the next docking at Lastchance ─────────
-- The Maw arc woke the Pale Sun while the List was still open (a job in hand or not, the Kittiwake
-- reported or not). Sauvola hails the crew as they dock: her parents are home (or the Kittiwake is
-- gone, if it was destroyed in the run), and she pays for the registries of the job in hand.
M.THANKS_RETRY = 30   -- s to keep trying the hail (comms busy) before it goes to the ship log

function M.thanksText(pay)
    local owed = pay > 0 and ('\n\n"And I owe you for the registries you brought in. ' .. pay .. ' credits. Don\'t argue."') or ""
    if RT.flag("maw_kittiwake_lost") then
        return '"Magpie. It\'s Sauvola." A long pause. "I read the registries from the wake. All of them. PSC-0417 isn\'t there."\n\n'
            .. '"I know what you did out there. I know you didn\'t mean for it. Three hundred people woke up who were never going '
            .. 'to, and I\'m going to go out and meet every one of them." Her voice holds. "Thank you. For looking."' .. owed
    end
    return '"Magpie. It\'s Sauvola." You can hear people behind her, a lot of them, and somebody laughing.\n\n'
        .. '"The Kittiwake docked an hour ago. My mother walked off it on her own feet. My father needs a chair, he says '
        .. 'temporarily." A pause she doesn\'t bother to hide. "Twenty years. Thank you, all of you, for everything you did '
        .. 'to bring them home."' .. owed .. '\n\n"Lastchance is yours, whenever you want it."'
end

-- Pay for the job in hand (every registry on it, the Kittiwake too) and put them on her list.
local function _settleJob()
    local job = M.job() or {}
    local paid = M.paid()
    for _, r in ipairs(job) do if not _has(paid, r) then paid[#paid + 1] = r end end
    local pay = #job * M.PAY_EACH
    RT.flag("list_paid", table.concat(paid, ","))
    RT.clearFlag("list_job")
    if pay > 0 then RT.addCredits(pay, "The List: " .. #job .. " registries for Sauvola") end
    return pay
end

local function _tickThanks(st, now)
    if not RT.flag("maw_arc_done") then return end
    if not st.told_dock then
        st.told_dock = true
        RT.setObjective("Lastchance: Sauvola", true, "list")
    end
    local p = ARC.player()
    local lc = RT.find(_LASTCHANCE)
    if not (p and RT.valid(lc) and p:isDocked(lc)) then return end
    if now < (st.next_thanks or 0) then return end
    st.next_thanks = now + 1
    st.thanks_since = st.thanks_since or now
    if not st.thanks_pay then st.thanks_pay = _settleJob() end   -- paid once, whether or not the hail gets through
    local text = M.thanksText(st.thanks_pay)
    local sent = ARC.hail(lc, text, "Marit Sauvola")
    if not sent and now - st.thanks_since < M.THANKS_RETRY then return end
    if not sent then ARC.log("[Lastchance] " .. text, "#C0E0FF") end
    RT.clearObjective("list")
    RT.flag("list_arc_done", "thanked")
    MISSIONS.phase("list", "done")
end

local function _lastchanceHook(src, tgt, info)
    if not ARC.docked(src, tgt) then return end
    if _active("hook") then
        addCommsReply("[SPECIAL] The stationmaster's list", _firstJob)
    elseif _active("listing") and RT.flag("maw_arc_done") then
        return   -- the Pale Sun is awake: she hails the crew herself (_tickThanks)
    elseif _active("listing") then
        local job = M.job()
        if job and #job > 0 then
            addCommsReply("[SPECIAL] Report to Sauvola", _report)
        elseif job then
            addCommsReply("[SPECIAL] Sauvola's list", function()
                setCommsMessage('"Nothing yet? The Maw\'s that way. Full scans: the registry is under the hull plating."')
            end)
        elseif (_st() or {}).open then
            addCommsReply("[SPECIAL] Sauvola's list", function()
                setCommsMessage('"I\'ve scraped together another ' .. M.BUDGET .. '. Same terms: ' .. M.PAY_EACH
                    .. ' a ship I haven\'t got. Please. There are still so many I haven\'t found."')
                addCommsReply("We'll do it.", function()
                    _startJob()
                    setCommsMessage('"Thank you. Same as before. Don\'t die for my list."')
                end)
                addCommsReply("Not right now.", function() setCommsMessage('"I\'ll be here. I\'m always here."') end)
            end)
        end
    end
end

-- ── Rumors ──────────────────────────────────────────────────────────────────

M.HOOK_TEXTS = {
    "Lastchance's stationmaster is paying for scans of Hollow ships. Don't ask her why.",
    "The stationmaster at Lastchance is asking every crew that docks: a hundred credits a ship, just for a full scan of "
        .. "a Hollow hull. She's looking for her parents. Good money, if you don't mind the Maw.",
    "Sauvola, out at Lastchance? Keeps a list of every Hollow ship anyone's ever scanned for her. Pays for new ones. "
        .. "Been doing it for twenty years, they say.",
}

-- Lead tier (4, RUMORS, weight 21): drawn with the other tiers under the same cooldown, not told on every
-- ask like a hook (a hook would crowd out every other rumor until acted on), but the heaviest tier: against
-- the background alone 21/29, about 72% of asks at an Independent port; less while seeds or news are loaded.
-- (As a seed it was about 1 in 80: a playtest found the List too easy to miss once the Maw waited on it.)
local function _hookRumor()
    RUMORS.removeCategory("LIST_HOOK")
    for _, text in ipairs(M.HOOK_TEXTS) do
        RUMORS.add({text = text, priority = 4, faction = "Independent", category = "LIST_HOOK",
            on_heard = function()
                if _active("hook") then RT.setObjective("Lastchance: Sauvola", false, "list") end
            end})
    end
end

-- ── Science database ────────────────────────────────────────────────────────

ARC.briefing("list_job", {
    want = function() return RT.flag("list_met") end,
    title = "Sauvola's list",
    text = function()
        return table.concat({
            "THE JOB",
            "Marit Sauvola, stationmaster of Lastchance, pays for full scans of Hollow ships in the Maw: " .. M.PAY_EACH
                .. " cr for each registry not already on her list, up to " .. M.BUDGET .. " cr a job (all she has). "
                .. "Report at Lastchance. She hires again when she has the money.",
            "",
            "WHY",
            "Every Hollow ship still carries its Pale Sun colony registry. Twenty years ago her parents stayed aboard the colony tender Kittiwake, PSC-0417. She thinks they are still out there.",
            "",
            "HOW",
            "A full scan (Science) of a Hollow ship reads its registry; the ship log notes each one recorded.",
        }, "\n")
    end,
    kv = {["Pay"] = M.PAY_EACH .. " cr a ship, " .. M.BUDGET .. " cr a job", ["Where"] = "The Maw", ["Report to"] = _LASTCHANCE},
})

-- ── Cleanup / resolve ───────────────────────────────────────────────────────

local function _clearWorld(st)
    RUMORS.removeCategory("LIST_HOOK")
    RT.clearObjective("list")
end

function M.resolve(st)
    _clearWorld(st)
end

function M.on_cancel(st) _clearWorld(st) end

-- ── Phases ──────────────────────────────────────────────────────────────────

M.phases = {}

M.phases.init = {
    no_skip = true,
    enter = function(st)
        ARC.stationHook(_LASTCHANCE, _lastchanceHook)
        ARC.route("list", {
            {"list_arc_done", "done"},
            {"list_met", "listing"},
        }, "hook")
    end,
}

M.phases.hook = {
    enter = function(st) _hookRumor() end,
    exit = function(st) RUMORS.removeCategory("LIST_HOOK") end,
}

M.phases.listing = {
    enter = function(st)
        st.told = {}
        if M.job() then
            local job = M.job()
            RT.setObjective(_has(job, HOLLOW.KITTIWAKE) and "Tell Sauvola"
                or (_payable(job) >= M.maxShips() and "Report to Sauvola" or "Scan Hollow ships"), true, "list")
        else
            st.open = true   -- a new session: she has had time to earn it
        end
    end,
    update = function(st, delta, now)
        _tickThanks(st, now)
        if MISSIONS.phaseOf("list") ~= "listing" then return end
        _poll(st, now)
        if not M.job() and not st.open and st.reopen_at and now >= st.reopen_at then
            st.open, st.reopen_at = true, nil
            ARC.log("[Lastchance] Sauvola has the money for another look at the Maw.", "#C0E0FF")
        end
    end,
}

-- ── Trigger: after the Boneyard ─────────────────────────────────────────────

M.triggers = {
    not_flagged    = {"list_arc_done"},
    requires       = function() return RT.flag("boneyard_arc_done") and true or false end,
    requires_label = "The Boneyard arc finished",
}

M.phase_order = {"init", "hook", "listing"}

-- ── GM console ──────────────────────────────────────────────────────────────

M.gm_flag_prefixes = {"list_"}

M.flags = {
    list_met         = "Sauvola told the crew about the Kittiwake and gave them the first job (the list job Science DB entry)",
    list_job         = 'the job in hand: the registries recorded so far, comma-separated ("" = taken, none yet); unset = no job',
    list_paid        = "the registries Sauvola has paid for, comma-separated (across jobs and sessions: only new ones pay)",
    list_arc_done    = 'outcome: "found" (PSC-0417 reported; she asked "Can you bring them back?"; the Maw arc thanks the '
        .. 'crew after the wake) or "thanked" (the List still open when the Pale Sun woke: she thanked and paid them at '
        .. 'the next docking at Lastchance)',
    ["list_met_*"]   = "Science DB profile met in this arc (sauvola), set by ARC.meet",
}
M.reads = {"boneyard_arc_done", "maw_arc_done", "maw_kittiwake_lost"}

-- The GM's state line inside a phase (the engine adds "Complete (...)" and the phase name: MISSIONS.stateLabel).
M.gm_detail = function(st, ph)
    if ph == "listing" then
        local job = M.job()
        local paid = #M.paid()
        if job then return string.format("Job: %d recorded, %d paid", #job, paid) end
        if st.open then return string.format("Offer open, %d paid", paid) end
        local left = st.reopen_at and math.max(0, st.reopen_at - getScenarioTime()) or 0
        return string.format("Reopens %ds, %d paid", math.floor(left), paid)
    end
end

M.gm_reset = function(st, target)
    _clearWorld(st)
    ARC.resetState(M, st)
    MISSIONS.gmClearFlags("list", function(name) return false end)
end

M.completed = {
    hook = function(st)
        RT.flag("list_met", true)
        ARC.meet("list", "sauvola_profile", "Marit Sauvola")
        _setJob({})
    end,
}

local _jump = ARC.jumper("list")

M.gm_states = {
    {key = "hook",       label = "→ Hook",        fn = _jump("hook")},
    {key = "listing",    label = "→ Listing",     fn = _jump("listing")},
    {key = "done_found", label = "→ Done: Found", fn = _jump("done", function() RT.flag("list_arc_done", "found") end)},
    {key = "done_thanked", label = "→ Done: Thanked", fn = _jump("done", function() RT.flag("list_arc_done", "thanked") end)},
}

M.gm_actions = {
    ARC.travel("Lastchance", {"hook", "listing"}, _LASTCHANCE),
    ARC.travel("Kittiwake", {"listing"}, function(st) return _kittiwake() end),
    {label = "Record Kittiwake", phases = {"listing"}, fn = function(st)
        if not M.job() then _startJob() end
        M.record(HOLLOW.KITTIWAKE)
    end},
    {label = "Reopen the list", phases = {"listing"}, fn = function(st)
        if not M.job() then st.open, st.reopen_at = true, nil end
    end},
}

if ACH and ACH.define then
    ACH.define{id = "next_of_kin", name = "Next of Kin", category = "story", hidden = true,
        desc = "Find the Kittiwake for Marit Sauvola.",
        check = function(s) return RT.flag("list_arc_done") == "found" end}
end

MISSIONS.register(M)
