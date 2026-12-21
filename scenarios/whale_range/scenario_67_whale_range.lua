-- Name: Whale Range
-- Description: A test range for the space whales: one adult and one calf drifting near your ship. Fly within 1.5U of a whale to startle it; they sing while you are within 10U. From the GM screen, send lone whales or a migration past the ship and switch where the songs play (server or clients). Nothing is saved.
---
--- The Drift's space whales (WHALES, ee/ragtag/world/whales.lua: the world plugin the sandbox uses) in open space, by
--- Kuri148 (PR #2). Stand-alone: no universe is built and no campaign save is touched.
-- Type: The Drift Universe

require("utils.lua")
require("ragtag/core.lua")
require("ragtag/verse.lua")           -- the factions; WHALES reads the regions for its migration routes
require("ragtag/ship_templates.lua")
require("ragtag/world/_engine.lua")
require("ragtag/world/whales.lua")

-- The GM screen is the sandbox's World Plugins -> Whales menu.
local function showGM()
    WORLD.showPluginMenu("whales", showGM)
end

function init()
    RT.useCampaign("whale_range")
    RT.loadCampaign(true)
    RT._saves_frozen = true
    RT.PLAYER_TEMPLATE = "Light Freighter"
    RT.spawnPlayer(0, 0, 90, {callsign = "Test Ship"})
    onNewPlayerShip(function(ship)
        ship:setFaction(RT.PLAYER_FACTION)
        RT.adoptPlayer(ship)
    end)
    VERSE.setupFactions()
    WHALES.spawn{x = 2500, y = -500, heading = 100, callsign = "Old Mother", linger = 0}
    WHALES.spawn{x = 2800, y = 900, heading = 100, size = 4, callsign = "Calf", pitch = 1.6, linger = 0}
    showGM()
end

function update(delta)
    RT.update(delta)
    WORLD.update(delta)
end
