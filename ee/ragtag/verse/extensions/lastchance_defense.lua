-- Last Chance Outpost defense platforms
-- Adds laser defense stations between Last Chance Outpost and the Maw
-- to protect the last inhabited outpost from Hollow incursions.

VERSE.extend({
    id = "lastchance_defense",
    title = "Last Chance Outpost defense perimeter",

    -- Defense platforms protecting the approach from the Maw: an arc just outside the Maw's edge (the Maw is
    -- 39U round (156, 109); these are 42U out), facing Lastchance, about 20 degrees apart. (Moved 2026-12-02:
    -- they used to run in a line deep into the Maw, the last 9U from its heart, and shot the Maw arc's Hollow.)
    garrisons = {
        {fac = "Independent", x = 126, y = 80, ships = {"Defense platform"}, role = "port"},
        {fac = "Independent", x = 138, y = 71, ships = {"Defense platform"}, role = "port"},
        {fac = "Independent", x = 152, y = 67, ships = {"Defense platform"}, role = "port"},
    },

    lore = {
        "Last Chance Outpost maintains a perimeter of automated defense platforms. They keep the Hollow at bay. Mostly.",
    },

    rumors = {
        "Three defense platforms guard the route to Lastchance. If they're not shooting at you, you're doing something right.",
        "The platforms around Lastchance are old Concord hardware. Still got teeth, though.",
    },
})
