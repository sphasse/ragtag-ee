-- ee/ragtag/world.lua
-- Loader for the world plugin system.
-- Add one require() line per plugin below.

require("ragtag/world/_engine.lua")
require("ragtag/world/sciencedb.lua")
require("ragtag/world/rumors.lua")
require("ragtag/world/defenders.lua")
require("ragtag/world/proximity.lua")
require("ragtag/world/salvage.lua")
require("ragtag/world/traffic.lua")
require("ragtag/world/combat.lua")    -- COMBAT: BOUT and MATCH (world/combat/), before the Pit that uses them
require("ragtag/world/pit.lua")
require("ragtag/world/whales.lua")    -- WHALES: space whales (Kuri148, PR #2): lone whales, migrations, their songs
require("ragtag/world/doors.lua")     -- DOORS: the doors, folds in space opened by a beam note into a wormhole (2026-12-25)
