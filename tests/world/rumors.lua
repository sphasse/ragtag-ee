-- Rumors: what stations and freighters say to "any news?". The background pool and its
-- per-source cooldown, injected seeds (foreshadowing) and hooks (quest leads), the faction
-- filter, tell-once rumors, removal by category, and the plugin switch.

T.suite("world")

local function in_list(list, text)
    for _, t in ipairs(list) do if t == text then return true end end
    return false
end
local function is_pool(text) return in_list(RUMORS.pool, text) end
local function is_no_news(text) return in_list(RUMORS.no_news, text) end
local n = 0
local function fresh_source() n = n + 1; return "Test Source " .. n end

T.step("setup", function()
    T.check("setup: the plugin is running", WORLD.isEnabled("rumors"))
    T.check("setup: a pool of background rumors", #RUMORS.pool >= 100, #RUMORS.pool)
    -- The Pit's seeds (world/pit.lua) are always on: set them aside, so only the test's own rumors are told.
    local listed = 0
    for _, id in ipairs(WORLD._order) do if id == "rumors" then listed = listed + 1 end end
    T.eq("setup: one Rumors entry in World Plugins (the file is required twice)", listed, 1)
    T.eq("setup: the Pit's four seeds", T.rumors("PIT"), 4)
    RUMORS.removeCategory("PIT")
    -- The Maw's food-shortage chatter (M.chatter) is on from the start too: disabling the arc takes it off and
    -- keeps it off (AFTERMATH.sync leaves a disabled arc's chatter out).
    T.check("setup: the Maw's shortage talk is on from the start", T.rumors("MAW_CHATTER") > 0, T.rumors("MAW_CHATTER"))
    MISSIONS._enabled["maw"] = false
    AFTERMATH.sync()
    T.eq("setup: a disabled arc's chatter is off", T.rumors("MAW_CHATTER"), 0)
    T.eq("setup: nothing else injected (every arc is off)", #RUMORS._injected, 0)
end)

-- ── Background chatter and its cooldown ──────────────────────────────────────
T.step("background", function()
    local first = RUMORS.get("Asker One", "Independent")
    T.check("pool: a first ask gets a background rumor", is_pool(first), first)
    local again = RUMORS.get("Asker One", "Independent")
    T.check("cooldown: the same asker gets 'no news' straight after", is_no_news(again), again)
    local other = RUMORS.get("Asker Two", "Independent")
    T.check("cooldown: it is per asker", is_pool(other), other)
    T.check("pool: no repeat until the pool is used up", other ~= first)
    RUMORS._cooldowns["Asker One"] = T.now() - RUMORS.COOLDOWN_SECONDS - 1
    local later = RUMORS.get("Asker One", "Independent")
    T.check("cooldown: five minutes later there is news again", is_pool(later), later)
end)
T.step("the whole pool is told before any repeat", function()
    local seen, repeats = {}, 0
    for _ = 1, #RUMORS.pool do
        local t = RUMORS.get(fresh_source(), "Independent")
        if seen[t] then repeats = repeats + 1 end
        seen[t] = true
    end
    T.check("pool: at most the few already told above repeat in a full cycle", repeats <= 3, repeats)
end)

-- ── Hooks: quest leads ───────────────────────────────────────────────────────
local hook, concord_hook
T.step("a hook replaces the chatter", function()
    hook = RUMORS.add({text = "HOOK: someone at Dustmote is asking for you.", priority = 5, category = "TEST_HOOK"})
    T.check("hook: add returns an id", hook ~= nil)
    for i = 1, 5 do
        T.eq("hook: told every time, ask " .. i, RUMORS.get("Asker One", "Independent"), "HOOK: someone at Dustmote is asking for you.")
    end
    T.eq("hook: any faction's stations tell it", RUMORS.get(fresh_source(), "Concord"), "HOOK: someone at Dustmote is asking for you.")
end)
T.step("faction filter", function()
    RUMORS.remove(hook)
    concord_hook = RUMORS.add({text = "HOOK: Concord only.", priority = 5, faction = "Concord", category = "TEST_HOOK"})
    T.eq("faction: told at Concord stations", RUMORS.get(fresh_source(), "Concord"), "HOOK: Concord only.")
    local elsewhere = RUMORS.get(fresh_source(), "Independent")
    T.check("faction: not told elsewhere", elsewhere ~= "HOOK: Concord only.", elsewhere)
end)
T.step("the higher priority wins", function()
    RUMORS.add({text = "HOOK: urgent.", priority = 7, category = "TEST_HOOK"})
    for i = 1, 5 do
        T.eq("priority: the urgent hook, ask " .. i, RUMORS.get(fresh_source(), "Concord"), "HOOK: urgent.")
    end
end)
T.step("removal by category", function()
    T.eq("category: three hooks were added, two remain", T.rumors("TEST_HOOK"), 2)
    RUMORS.removeCategory("TEST_HOOK")
    T.eq("category: all removed", T.rumors("TEST_HOOK"), 0)
    T.check("category: chatter is back", is_pool(RUMORS.get(fresh_source(), "Concord")))
    T.check("remove: an unknown id is a no-op", RUMORS.remove("no_such_rumor") == false)
end)
T.step("a tell-once hook", function()
    RUMORS.add({text = "HOOK: said once.", priority = 5, once = true, category = "TEST_ONCE"})
    T.eq("once: told", RUMORS.get(fresh_source(), "Independent"), "HOOK: said once.")
    T.eq("once: then removed", T.rumors("TEST_ONCE"), 0)
    T.check("once: not told again", RUMORS.get(fresh_source(), "Independent") ~= "HOOK: said once.")
end)

-- ── In play a hook is told on 30% of asks (the tests set 100%: tests/_harness.lua) ──
T.step("in play, a hook on 30% of asks", function()
    T.eq("hook chance: 30% in play", RUMORS.DEFAULT_HOOK_CHANCE, 0.3)
    T.eq("hook chance: 100% in the tests", RUMORS.HOOK_CHANCE, 1)
    RUMORS.HOOK_CHANCE = RUMORS.DEFAULT_HOOK_CHANCE
    local text = "HOOK: some of the time."
    local id = RUMORS.add({text = text, priority = 5, category = "TEST_CHANCE"})
    local roll = RUMORS.roll
    RUMORS.roll = function() return 0.29 end
    T.eq("hook chance: a roll under 30% tells it", RUMORS.get(fresh_source(), "Independent"), text)
    RUMORS.roll = function() return 0.31 end
    T.check("hook chance: a roll over 30% gets the usual news", is_pool(RUMORS.get(fresh_source(), "Independent")))
    local src = fresh_source()
    RUMORS.get(src, "Independent")
    T.check("hook chance: the usual news keeps its cooldown", is_no_news(RUMORS.get(src, "Independent")))
    RUMORS.roll = function() return 0.1 end
    T.eq("hook chance: a hook ignores the cooldown", RUMORS.get(src, "Independent"), text)
    RUMORS.roll = roll
    local c, pool, hooks = RUMORS.chances("Independent")
    T.check("chances: the hook 30%, the rest 70%", math.abs(c[id] - 0.3) < 1e-9 and math.abs(pool - 0.7) < 1e-9 and hooks,
        tostring(c[id]) .. " / " .. tostring(pool))
    T.check("status: the GM sees 30%", RUMORS.statusText():find("told on 30% of asks", 1, true) ~= nil)
    local told = 0
    for _ = 1, 2000 do if RUMORS.get(fresh_source(), "Independent") == text then told = told + 1 end end
    T.check("hook chance: about 30% of 2,000 real asks", told > 500 and told < 700, told)
    RUMORS.removeCategory("TEST_CHANCE")
    RUMORS.HOOK_CHANCE = 1
end)

-- ── Seeds: foreshadowing mixed into the chatter ──────────────────────────────
T.step("seeds", function()
    local W = RUMORS.TIER_WEIGHTS
    local bg = W[0]
    W[0] = 0                          -- no background: a seed is always drawn
    RUMORS.add({text = "SEED: one.", priority = 2, category = "TEST_SEED"})
    RUMORS.add({text = "SEED: two.", priority = 2, category = "TEST_SEED"})
    local a = RUMORS.get(fresh_source(), "Independent")
    local b = RUMORS.get(fresh_source(), "Independent")
    T.check("seed: both are heard before either repeats",
        (a == "SEED: one." and b == "SEED: two.") or (a == "SEED: two." and b == "SEED: one."), a .. " / " .. b)
    local c = RUMORS.get(fresh_source(), "Independent")
    T.check("seed: then they come round again", c == "SEED: one." or c == "SEED: two.", c)
    local src = fresh_source()
    RUMORS.get(src, "Independent")
    T.check("seed: seeds respect the cooldown (hooks do not)", is_no_news(RUMORS.get(src, "Independent")))
    W[0] = bg
    local seed = W[2]
    W[2] = 0
    T.check("seed: with no tier weight only chatter is told", is_pool(RUMORS.get(fresh_source(), "Independent")))
    W[2] = seed
    RUMORS.removeCategory("TEST_SEED")
end)

-- ── Tier weights: a tier's odds come from its weight, not from how many rumors it holds ──
local function near(a, b) return math.abs(a - b) < 1e-9 end
T.step("tier weights", function()
    local W = RUMORS.TIER_WEIGHTS
    T.check("weights: 4 > 3 > 2 = background > 1", W[4] > W[3] and W[3] > W[2] and W[2] == W[0] and W[1] < W[0])
    local _, pool, hooks, tiers = RUMORS.chances("Independent")
    T.check("weights: nothing injected, the background is every ask", near(pool, 1) and near(tiers[0], 1) and not hooks, pool)
    RUMORS.add({id = "tw_seed", text = "SEED: tier two.", priority = 2, category = "TEST_TIER"})
    local c
    c, pool, _, tiers = RUMORS.chances("Independent")
    T.check("weights: a seed and the background: 8 / (8 + 8)", near(tiers[2], 0.5) and near(c.tw_seed, 0.5), tiers[2])
    for i = 1, 4 do RUMORS.add({text = "SEED: more " .. i, priority = 2, category = "TEST_TIER"}) end
    c, pool, _, tiers = RUMORS.chances("Independent")
    T.check("weights: five seeds are still half the asks", near(tiers[2], 0.5), tiers[2])
    T.check("weights: shared within the tier", near(c.tw_seed, 0.1), c.tw_seed)
    RUMORS.add({id = "tw_bg", text = "BACKGROUND: injected.", priority = 0, category = "TEST_TIER"})
    c, pool, _, tiers = RUMORS.chances("Independent")
    T.check("weights: a bigger background is no likelier", near(tiers[0], 0.5), tiers[0])
    T.check("weights: an injected background line is one among the pool",
        near(c.tw_bg, 0.5 / (#RUMORS.pool + 1)) and near(pool + c.tw_bg, 0.5), c.tw_bg)
    RUMORS.removeCategory("TEST_TIER")
    RUMORS.add({id = "tw_flavor", text = "FLAVOR.", priority = 1, category = "TEST_TIER"})
    c = RUMORS.chances("Independent")
    T.check("weights: flavor is about 1 ask in 5 against the background", near(c.tw_flavor, W[1] / (W[1] + W[0]))
        and c.tw_flavor > 0.15 and c.tw_flavor < 0.25, c.tw_flavor)
    RUMORS.add({id = "tw_news", text = "NEWS.", priority = 3, category = "TEST_TIER"})
    RUMORS.add({id = "tw_lead", text = "LEAD.", priority = 4, faction = "Independent", category = "TEST_TIER"})
    c, pool, _, tiers = RUMORS.chances("Independent")
    local sum = W[4] + W[3] + W[1] + W[0]
    T.check("weights: every tier in play over the sum", near(c.tw_lead, W[4] / sum) and near(c.tw_news, W[3] / sum)
        and near(c.tw_flavor, W[1] / sum) and near(pool, W[0] / sum), c.tw_lead)
    c = RUMORS.chances("Concord")
    T.check("weights: a tier with nothing to tell at that port is left out", c.tw_lead == nil
        and near(c.tw_news, W[3] / (W[3] + W[1] + W[0])), c.tw_news)
    -- The draw follows the odds: news 13, flavor 2, background 8 at a Concord port (57%, 9%, 35%).
    local told = {news = 0, flavor = 0, bg = 0}
    for _ = 1, 400 do
        RUMORS._heard.tw_news, RUMORS._heard.tw_flavor = nil, nil
        local t = RUMORS.get(fresh_source(), "Concord")
        if t == "NEWS." then told.news = told.news + 1
        elseif t == "FLAVOR." then told.flavor = told.flavor + 1
        elseif is_pool(t) then told.bg = told.bg + 1 end
    end
    T.check("draw: news over half the asks", told.news > 180 and told.news < 270, told.news)
    T.check("draw: flavor about 1 in 11", told.flavor > 15 and told.flavor < 65, told.flavor)
    T.check("draw: background about a third", told.bg > 100 and told.bg < 180, told.bg)
    RUMORS.removeCategory("TEST_TIER")
end)

-- ── Leads: a side mission's way in, the heaviest tier, never on every ask ──
T.step("leads", function()
    local id = RUMORS.add({text = "LEAD: the stationmaster pays.", priority = 4, category = "TEST_LEAD"})
    local src = fresh_source()
    RUMORS.get(src, "Independent")
    T.check("lead: under the cooldown (not a hook)", is_no_news(RUMORS.get(src, "Independent")))
    local c, pool = RUMORS.chances("Independent")
    local W = RUMORS.TIER_WEIGHTS
    T.check("lead: the lead tier's weight against the background's", near(c[id], W[4] / (W[4] + W[0])), c[id])
    T.check("lead: likely, not certain", c[id] > 0.5 and c[id] < 0.9, c[id])
    local told = 0
    for _ = 1, 200 do
        RUMORS._heard[id] = nil
        if RUMORS.get(fresh_source(), "Independent") == "LEAD: the stationmaster pays." then told = told + 1 end
    end
    T.check("lead: drawn about as often as its chance", told > 200 * c[id] * 0.75 and told < 200 * c[id] * 1.25, told)
    T.check("status: leads named", RUMORS.statusText():find("Priority 4 (leads, weight 21)", 1, true) ~= nil)
    RUMORS.removeCategory("TEST_LEAD")
end)

-- ── The GM's Rumor status ────────────────────────────────────────────────────
T.step("rumor status", function()
    local s = RUMORS.statusText()
    T.check("status: the background pool as <random> at priority 0", s:find("Priority 0 (background, weight 8)", 1, true) ~= nil
        and s:find("<random> " .. #RUMORS.pool .. " background rumors", 1, true) ~= nil, s)
    T.check("status: all background when nothing is injected", s:find("100% per ask", 1, true) ~= nil, s)
    RUMORS.add({text = "HOOK: A.", priority = 5, category = "TEST_STATUS"})
    RUMORS.add({text = "HOOK: B.", priority = 5, category = "TEST_STATUS"})
    RUMORS.add({text = "HOOK: Independent only.", priority = 5, faction = "Independent", category = "TEST_STATUS"})
    RUMORS.add({text = "SEED: low.", priority = 2, category = "TEST_STATUS"})
    s = RUMORS.statusText()
    T.check("status: hooks listed at their priority", s:find("Priority 5 (hooks)", 1, true) ~= nil, s)
    T.check("status: a faction rumor names where it is told", s:find("Independent stations only", 1, true) ~= nil, s)
    T.check("status: an any-station hook: 1 in 3 at Independent stations, 1 in 2 elsewhere",
        s:find("Independent stations 33% · other stations 50%", 1, true) ~= nil, s)
    T.check("status: the faction hook: 1 in 3 there", s:find("Independent stations only (", 1, true) ~= nil
        and s:find("33% per ask", 1, true) ~= nil, s)
    T.check("status: the seed is crowded out by the hooks", s:find("0%: hooks are told instead", 1, true) ~= nil, s)
    local c, pool = RUMORS.chances("Concord")
    T.eq("chances: no seed or pool while a hook is in play", pool, 0)
    RUMORS.removeCategory("TEST_STATUS")
    RUMORS.add({id = "status_seed", text = "SEED: alone.", priority = 2, category = "TEST_STATUS"})
    c, pool = RUMORS.chances("Concord")
    T.check("chances: a seed is half the asks", near(c.status_seed, 0.5), c.status_seed)
    T.check("chances: the pool takes the rest", near(pool, 0.5), pool)
    s = RUMORS.statusText()
    T.check("status: the seed tier's chance on its line", s:find("Priority 2 (seeds, weight 8): 50% per ask", 1, true) ~= nil, s)
    RUMORS.removeCategory("TEST_STATUS")
end)

-- ── Through real comms ───────────────────────────────────────────────────────
T.step("a hook is waiting at Port Vesper", function()
    RUMORS.add({text = "HOOK: ask at the dock.", priority = 5, category = "TEST_COMMS"})
end)
T.talk("Port Vesper", {"Any news worth hearing?"})
T.step("the station tells it", function()
    T.check("comms: the station passes the hook on", T.msg():find("HOOK: ask at the dock.", 1, true) ~= nil, T.msg())
end)

-- ── Off ──────────────────────────────────────────────────────────────────────
T.step("plugin off", function() WORLD.disable("rumors") end)
T.talk("Port Vesper", {"Any news worth hearing?"})
T.step("stations have nothing to say", function()
    T.check("off: RUMORS.get answers nil", RUMORS.get(fresh_source(), "Independent") == nil)
    T.check("off: the station says so", T.msg():find("Nothing worth repeating", 1, true) ~= nil, T.msg())
    T.eq("off: injected rumors are dropped", #RUMORS._injected, 0)
    WORLD.enable("rumors")
end)
T.wait(0.5)
T.step("on again", function()
    T.check("on: chatter is back", is_pool(RUMORS.get(fresh_source(), "Independent")))
end)
T.closeComms()

-- ── Aftermath: the news that follows an arc's outcome (missions/_aftermath.lua) ──
-- Told once: kept for the session it is heard in, not put back in a later session; a rewind
-- (the outcome flag cleared) lets it be told again.
local function aftermath_on_pool(id)
    for _, r in ipairs(RUMORS._injected) do if r.id == id then return r end end
end
T.step("aftermath entries", function()
    local ids, texts = {}, {}
    for _, e in ipairs(AFTERMATH.ENTRIES) do
        T.check("aftermath: unique id " .. e.id, not ids[e.id]); ids[e.id] = true
        T.check("aftermath: unique text " .. e.id, not texts[e.text]); texts[e.text] = true
        T.check("aftermath: fits a comms line " .. e.id, #e.text <= 220, #e.text)
    end
    T.eq("aftermath: news is the news tier, never a hook", AFTERMATH.PRIORITY, RUMORS.NEWS_PRIORITY)
    RT.campaign.rumors_heard = {}
    AFTERMATH._session_heard = {}
    RT.flag("ledger_arc_done", "full")
    AFTERMATH.sync()
    T.eq("aftermath: a full Ledger puts two lines out", T.rumors("LEDGER_DONE"), 2)
    T.check("aftermath: the resignations line is one of them", aftermath_on_pool("aftermath_ledger_resignations") ~= nil)
    AFTERMATH.sync()
    T.eq("aftermath: a second sync adds no duplicates", T.rumors("LEDGER_DONE"), 2)
    RT.flag("ledger_arc_done", "lost")
    AFTERMATH.sync()
    T.check("aftermath: the outcome changed, the lines follow",
        aftermath_on_pool("aftermath_ledger_commendation") ~= nil and aftermath_on_pool("aftermath_ledger_resignations") == nil)
    RT.flag("ledger_arc_done", "full")
    AFTERMATH.sync()
end)
T.step("aftermath: hearing one marks it in the save", function()
    local text = aftermath_on_pool("aftermath_ledger_resignations").text
    T.check("aftermath: told once", aftermath_on_pool("aftermath_ledger_resignations").once == true)
    local told, again = nil, 0
    for _ = 1, 2000 do
        local t = RUMORS.get(fresh_source(), "Independent")
        if t == text then
            if told then again = again + 1 else told = t end
        end
        if told then AFTERMATH.sync() end   -- what MISSIONS.update does every second
    end
    T.check("aftermath: the line is told", told ~= nil)
    T.eq("aftermath: marked heard in the campaign", RT.campaign.rumors_heard.aftermath_ledger_resignations, true)
    T.check("aftermath: gone from the pool once told", aftermath_on_pool("aftermath_ledger_resignations") == nil)
    T.eq("aftermath: never told again this session, syncs or not", again, 0)
end)
T.step("aftermath: a new session does not repeat it", function()
    -- What a restart does: the rumor pool is rebuilt and nothing is heard yet this session.
    RUMORS.removeCategory("LEDGER_DONE")
    AFTERMATH._session_heard = {}
    RT.campaign.rumors_heard.aftermath_ledger_audit_stopped = nil   -- (the draw above may have told it too)
    AFTERMATH.sync()
    T.check("next session: the heard line is retired", aftermath_on_pool("aftermath_ledger_resignations") == nil)
    T.check("next session: the unheard line comes back", aftermath_on_pool("aftermath_ledger_audit_stopped") ~= nil)
end)
T.step("aftermath: a rewind lets it be told again", function()
    RT.clearFlag("ledger_arc_done")
    AFTERMATH.sync()
    T.eq("rewind: the lines go", T.rumors("LEDGER_DONE"), 0)
    T.check("rewind: the heard mark is cleared", RT.campaign.rumors_heard.aftermath_ledger_resignations == nil)
    RT.flag("ledger_arc_done", "full")
    AFTERMATH.sync()
    T.eq("replay: both lines are back", T.rumors("LEDGER_DONE"), 2)
    RT.clearFlag("ledger_arc_done")
    AFTERMATH.sync()
    RT.campaign.rumors_heard = {}
end)
