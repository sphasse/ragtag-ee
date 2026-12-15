-- ee/ragtag/missions/fragments/coupler.lua
-- Professor Lisk's resonance coupler: the gift she fits at the breakthrough (missions/fragments.lua). Registered in
-- the upgrade catalogue as a gift (never sold, left out of the Science DB's Ship Upgrades, in the GM's Ship Upgrades
-- menu) and kept. It changes nothing on its own: within reach of the hub, the arc gives Engineering its buttons
-- (Power the socket / Power the hub / Open the gate) while the ship has it. Required by missions/fragments.lua.

RT.registerUpgrade{id = "resonance_coupler", line = "sensors", name = "Resonance coupler (Lisk's)", gm_name = "Coupler",
    cost = 0, gift = true,
    desc = "Professor Lisk's own rig: a power coupler tuned to the fragments' emissions. Within 1.5U of the hub it lets "
        .. "Engineering feed the ship's power into the alien machine. A gift of the Academy of Ostia, not for sale.",
    apply = function(p) end}
