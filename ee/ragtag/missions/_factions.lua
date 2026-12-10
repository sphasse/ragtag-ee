-- ee/ragtag/missions/_factions.lua
-- Factions the story brings, shared by several arcs, registered with the universe (VERSE.addFaction):
-- VERSE.setupFactions makes them after the universe's own. Loaded by missions.lua before the arcs.
-- (A faction one module owns is registered there: Pale Sun by missions/maw/cure.lua, Relic Active by the
-- Boneyard's Annex battle.)

-- Concord Surrendered: a Concord post whose crew has given up (the Corsair arc's Forward Depot Anvil once
-- its guards are down; the Hob Works' convoy once boarded). Enemy of nobody, so nothing keeps firing on it
-- and it can be docked with and boarded. (Plain Concord would do, but the Corsairs are its enemies and
-- their ships fire on it whenever they are near it and not docking.)
VERSE.addFaction{name = "Concord Surrendered", color = {140, 160, 200},
    desc = "Concord personnel who have surrendered their post. Not fighting anyone."}

-- Concord Republic: Kael's side of the Concord (The Broadcast and the Road to Ostia). Friendly to
-- Independent ships; the rest of the Concord is its enemy. Teal on the GM screen: of the Concord family,
-- but plainly not its blue (the user, 2026-12-08).
VERSE.addFaction{name = "Concord Republic", color = {90, 220, 190},
    desc = "Concord officers and crews who sided with Commander Kael for a Concord that answers to its citizens. "
        .. "The rest of the Concord calls them mutineers.",
    friends = {"Independent"},
    enemies = {"Concord", "Concord Hostile", "Hollow", "Relic", "Shroud Raiders"}}
