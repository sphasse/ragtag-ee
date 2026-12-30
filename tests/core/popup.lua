-- RT.popup (core.lua): what a console notices is a pop-up on that console, not a ship's-log line "from" it (the user,
-- 2026-12-30). A console name reaches every screen that has it (Tactical, Operations, Single Pilot), a list of
-- consoles reaches each once, the record goes on RT.popups, an unknown console name is an error, and nothing reaches
-- the ship's log. ARC.popup is the same for the arc ship.
--
-- Not covered: what a real screen draws (a headless game shows no pop-ups; RT.popups is what the tests read).

T.suite("core")

local A

T.step("one console", function()
    A = T.P()
    local n0 = #RT.popups
    T.check("popup: returns true", RT.popup(A, "science", "Science sensors show a test.") == true)
    local r = RT.popups[#RT.popups]
    T.eq("popup: recorded", #RT.popups, math.min(n0 + 1, 40))
    T.check("popup: the ship", r.ship == A)
    T.eq("popup: the console", r.consoles[1], "science")
    T.eq("popup: the text", r.text, "Science sensors show a test.")
    T.eq("screens: science", table.concat(RT.CONSOLE_SCREENS.science, ","), "Science,Operations,SinglePilot")
    T.eq("screens: helm", table.concat(RT.CONSOLE_SCREENS.helm, ","), "Helms,Tactical,SinglePilot")
end)

T.step("a list of consoles, an arc's, and bad names", function()
    T.check("list: returns true", RT.popup(A, {"engineering", "helm"}, "A tow line just locked on."))
    local r = RT.popups[#RT.popups]
    T.eq("list: both kept", table.concat(r.consoles, ","), "engineering,helm")
    T.check("arc: ARC.popup reaches the arc ship", ARC.popup("relay", "Relay hears a test."))
    T.check("arc: its ship", RT.popups[#RT.popups].ship == ARC.player())
    T.check("bad: an unknown console is an error", not pcall(RT.popup, A, "sciense", "typo"))
    T.check("bad: no ship, no pop-up", RT.popup(nil, "science", "nobody") == false)
end)

T.step("at most 40 kept", function()
    for i = 1, 45 do RT.popup(A, "weapons", "flood " .. i) end
    T.eq("cap: 40", #RT.popups, 40)
    T.eq("cap: newest last", RT.popups[40].text, "flood 45")
end)
