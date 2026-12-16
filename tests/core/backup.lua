-- Campaign backups (core/gm_tools.lua): a slot is stamped with the session number and how far into it it was made
-- (EmptyEpsilon's scripts have no wall clock), shown on its button ("2: S1 0h00 160cr", at most 18 characters) and
-- in full before a restore; big balances in thousands; an older backup (no stamp) still reads; an empty slot says so.
-- Not covered: restoring (it freezes saving until the scenario restarts).

T.suite("core")

T.step("an empty slot", function()
    getScriptStorage():set(RT.backupKey(6), "")
    T.eq("empty: label", RT.backupLabel(6), "6: empty")
    T.check("empty: details", RT.backupDetails(6):find("is empty", 1, true) ~= nil)
end)
T.wait(2)
T.step("backed up", function()
    RT.setCredits(4200)
    T.check("backup: done", RT.backupCampaign(6))
    local label = RT.backupLabel(6)
    local session = RT.campaign.stats.sessions
    T.check("label: the session", label:find("6: S" .. session .. " ", 1, true) == 1, label)
    T.check("label: the time into it", label:find("0h0%d") ~= nil, label)
    T.check("label: the credits", label:find("4200cr", 1, true) ~= nil, label)
    T.check("label: fits the GM button (18)", #label <= 18, label)
    local d = RT.backupDetails(6)
    T.check("details: made in session N", d:find("made in session " .. session, 1, true) ~= nil, d)
    T.check("details: the credits", d:find("4200 cr", 1, true) ~= nil, d)
    T.check("the live campaign is not stamped", RT.campaign._backup == nil)
end)
T.step("a big balance", function()
    RT.setCredits(123456)
    RT.backupCampaign(6)
    local label = RT.backupLabel(6)
    T.check("big: in thousands", label:find("123k", 1, true) ~= nil, label)
    T.check("big: still fits", #label <= 18, label)
end)
T.step("an older backup (no stamp)", function()
    local raw = getScriptStorage():get(RT.backupKey(6))
    local c = fromJSON(raw)
    c._backup = nil
    c.credits = 900
    getScriptStorage():set(RT.backupKey(6), toJSON(c))
    local label = RT.backupLabel(6)
    T.check("old: still reads (play time)", label:find("^6: %d+h%d%d 900cr$") ~= nil, label)
    T.check("old: details say so", RT.backupDetails(6):find("before backups were stamped", 1, true) ~= nil)
    getScriptStorage():set(RT.backupKey(6), "")
end)
