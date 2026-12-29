-- ee/ragtag/missions.lua
-- Loader for the modular story mission system.
-- Add one require() line per mission module below. A module's own extra files live in a folder named
-- after it (missions/maw/cure.lua, missions/ledger/audit.lua) and are required by the module itself.

require("ragtag/world/rumors.lua")
require("ragtag/missions/_engine.lua")
require("ragtag/missions/_helpers.lua")   -- ARC: helpers shared by the arcs below
require("ragtag/missions/_aftermath.lua") -- AFTERMATH: the rumors that follow the arcs' outcomes
require("ragtag/missions/_factions.lua")  -- the story's factions (Concord Republic, Concord Surrendered)
require("ragtag/missions/_people.lua")    -- the story's people (Science DB profiles)
require("ragtag/missions/_lore.lua")      -- the story's secrets (Science DB lore the arcs unlock)
require("ragtag/missions/rezkov.lua")
require("ragtag/missions/boneyard.lua")
require("ragtag/missions/ledger.lua")
require("ragtag/missions/corsair.lua")
require("ragtag/missions/hob.lua")
require("ragtag/missions/coldchain.lua")
require("ragtag/missions/bounty.lua")
require("ragtag/missions/lamplighter.lua")   -- the Shroud bounties, in order: The Bounty, then these
require("ragtag/missions/claimjumper.lua")
require("ragtag/missions/dunmore.lua")
require("ragtag/missions/holdout.lua")
require("ragtag/missions/icehaul.lua")
require("ragtag/missions/collection.lua")
require("ragtag/missions/repo.lua")
require("ragtag/missions/list.lua")
require("ragtag/missions/maw.lua")
require("ragtag/missions/broadcast.lua")
require("ragtag/missions/ostia.lua")
require("ragtag/missions/fragments.lua")
require("ragtag/missions/thinair.lua")      -- Thin Air: a fare, a dead power bus, the launch sent for the part
require("ragtag/missions/crossing.lua")     -- The Crossing: survey a leviathan pod for a naturalist; then a whaler
require("ragtag/missions/survivor.lua")     -- The Lone Survivor: a derelict's survivor cons the crew and steals the Finch
require("ragtag/missions/rigged.lua")       -- Rigged: Sloane again, at the Pit, paying the crew to throw a bout
