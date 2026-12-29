-- ee/ragtag/core/names.lua
-- RT.pickName: ship names drawn like cards from a shuffled deck, so a pool's names all come up before any
-- repeats (the user, 2026-12-10: names were reused too soon). Loaded by core.lua.
--
--   RT.pickName(pool, names)   -- pool: any key that names the deck (a string, or the names table itself)
--
-- * Every name in `names` is drawn once before any is drawn again (a session's deck; a new session shuffles anew).
-- * When the deck is reshuffled, the names drawn most recently (the last quarter of the pool) go to the bottom,
--   so a name never comes straight back across the reshuffle.
-- * A name a live object already has (RT.find) is passed over for now; it stays in the deck for later.
-- * Every name in use: the next one numbered ("Blackjack 2"), never a duplicate.
-- The pools themselves stay with the modules that own them (patrols in world/proximity.lua, freighters in
-- jobs/_engine.lua, ...); one used by more than one layer lives here (RT.CORSAIR_NAMES: job targets and the Pit's
-- opponents). The Maw's Hollow registries are not names: a finite pool on purpose (HOLLOW).

RT._name_decks = RT._name_decks or {}   -- pool -> {deck = {...} (drawn from the end), recent = {...}}

local function _inUse(name)
    return RT.valid(RT.find(name))
end

-- A fresh shuffle of `names`, with the most recently drawn at the bottom (drawn last).
local function _shuffle(names, recent)
    local held, deck = {}, {}
    for _, n in ipairs(recent or {}) do held[n] = true end
    local fresh, late = {}, {}
    for _, n in ipairs(names) do
        if held[n] then late[#late + 1] = n else fresh[#fresh + 1] = n end
    end
    for i = #fresh, 2, -1 do local j = math.random(i); fresh[i], fresh[j] = fresh[j], fresh[i] end
    for i = #late, 2, -1 do local j = math.random(i); late[i], late[j] = late[j], late[i] end
    -- Drawn from the end: the late ones first in the table, so they come out last.
    for _, n in ipairs(late) do deck[#deck + 1] = n end
    for _, n in ipairs(fresh) do deck[#deck + 1] = n end
    return deck
end

function RT.pickName(pool, names)
    if type(names) ~= "table" or #names == 0 then return nil end
    local d = RT._name_decks[pool]
    if not d then
        d = {deck = {}, recent = {}}
        RT._name_decks[pool] = d
    end
    local hold = math.max(1, math.floor(#names / 4))   -- how many recent names a reshuffle keeps back
    -- Draw: the next card not in use; at most one pass through a fresh deck.
    for _ = 1, #names * 2 do
        if #d.deck == 0 then d.deck = _shuffle(names, d.recent) end
        local name = table.remove(d.deck)
        if not _inUse(name) then
            d.recent[#d.recent + 1] = name
            while #d.recent > hold do table.remove(d.recent, 1) end
            return name
        end
        table.insert(d.deck, 1, name)   -- on the map now: to the bottom of the deck, for later
    end
    -- Every name is on the map: number one.
    for n = 2, 99 do
        local name = names[math.random(#names)] .. " " .. n
        if not _inUse(name) then return name end
    end
    return names[1] .. " " .. math.random(100, 999)
end

-- Corsair ship names: the job board's targets (boarding, destroy, tailing) and the Pit's opponents, one deck. They
-- are job targets: "Destroy <name>" must fit Relay's 20-character line, so new ones are 12 characters or fewer.
RT.CORSAIR_NAMES = {
    "Blackjack", "Cutthroat", "Rogue Star", "Night Runner", "Silent Edge",
    "Red Drift", "Ghost Hound", "Dark Current", "Bone Cutter", "Scarlet Wake",
    "Shadow Play", "Viper's Run", "Iron Thorn", "Void Walker", "Cruel Fortune",
    "Wild Card", "Blood Money", "Fast Poison", "Dead Reckoning", "Sharp Practice",
    "Quick Silver", "Bad Penny", "Loose Cannon", "Dirty Business", "Hard Bargain",
    "Last Chance", "Cold Comfort", "Rough Justice", "Dark Horse", "Free Radical",
    "Brass Neck", "Black Flag", "Snake Eyes", "Cut Purse", "Pay Dirt",
    "Grave Robber", "Marauder", "Hellcat", "Wolfsbane", "Nightshade",
    "Hangman", "Sidewinder", "Copperhead", "Barracuda", "Moray",
    "Stingray", "Jackal", "Hyena", "Carrion", "Vulture",
    "Sharp Tongue", "Fat Purse", "Long Knife", "Short Temper", "Bad Blood",
    "Ill Wind", "Foul Play", "Sucker Punch", "Low Blow", "Cheap Shot",
    "Gut Check", "Blind Luck", "Hard Cash", "Quick Draw", "Back Alley",
    "Brigand", "Freebooter", "Buccaneer", "Privateer", "Plunder",
    "Ransom", "Swindle", "Grifter", "Hustler", "Pickpocket",
    "Wrecker", "Ripsaw", "Hacksaw", "Buzzsaw", "Skullduggery",
}
function RT.corsairName() return RT.pickName(RT.CORSAIR_NAMES, RT.CORSAIR_NAMES) end
