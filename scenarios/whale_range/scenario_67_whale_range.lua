-- Name: Whale Range (test)
-- Description: Test range for the ragtag space whales: one adult and one calf drifting near your ship.
---
--- They sing while you are within 10u. Fly within 1.5u of a whale to startle it.
--- Stand-alone: doesn't load the universe or touch campaign saves.
-- Type: The Drift Universe

require("utils.lua")
require("ragtag/CustomObjects/whale/whale.lua")

function init()
    PlayerSpaceship():setTemplate("Flavia P.Falcon"):setFaction("Independent"):setCallSign("Test Ship")
        :setPosition(0, 0):setRotation(0)

    WHALES.spawn{x = 2500, y = -500, heading = 100, callsign = "Old Mother"}
    WHALES.spawn{x = 2800, y = 900, heading = 100, size = 4, callsign = "Calf", song_pitch = 1.6}

    addGMFunction("Whale info", function()
        local lines = {}
        for _, w in ipairs(WHALES.list) do
            local x, y = w.obj:getPosition()
            table.insert(lines, string.format("%s: pose %d, heading %.0f, at %.0f, %.0f",
                w.obj:getCallSign(), w.frame, w.heading, x, y))
        end
        addGMMessage(table.concat(lines, "\n"))
    end)
end

function update(delta)
    WHALES.update(delta)
end
