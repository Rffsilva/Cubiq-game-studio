-- The people you can play as: how they look and the small gift each of them
-- sets out with. Every rig here has the same parts, joints and moves as
-- "player", so armour, weapons and moves fit them all.
-- world: none

local M = {}

-- arm: what the player sees of themselves (the first-person arm).
-- gift: { item, how many }, given once when a new world starts.
M.LIST = {
    { id = "wayfarer", name = "Wayfarer", about = "Hood up, scarf on, ready for any road.", rig = "player", arm = "arm_wayfarer",
        gift = { { "bread", 3 }, { "lantern", 1 } }, gift_text = "3 bread and a lantern" },
    { id = "smith", name = "Smith", about = "Strong arms, a warm forge and a very big beard.", rig = "hero_smith", arm = "arm_smith",
        gift = { { "stone_pick", 1 }, { "coal", 6 } }, gift_text = "A stone pick and 6 coal" },
    { id = "ranger", name = "Ranger", about = "Knows every path, and most of the birds.", rig = "hero_ranger", arm = "arm_ranger",
        gift = { { "bow", 1 }, { "arrow", 16 } }, gift_text = "A bow and 16 arrows" },
    { id = "scholar", name = "Scholar", about = "Has read all about the wild. Now to see it.", rig = "hero_scholar", arm = "arm_scholar",
        gift = { { "tonic", 2 }, { "glowshard", 2 } }, gift_text = "2 glow tonics and 2 glowshards" },
    { id = "sailor", name = "Sailor", about = "Far from the sea, and still singing.", rig = "hero_sailor", arm = "arm_sailor",
        gift = { { "cooked_meat", 3 }, { "planks", 16 } }, gift_text = "3 cooked meat and 16 planks" },
    { id = "gardener", name = "Gardener", about = "Give this one a little rain and a lot of soil.", rig = "hero_gardener", arm = "arm_gardener",
        gift = { { "hoe", 1 }, { "seeds", 12 }, { "berries", 4 } }, gift_text = "A hoe, 12 seeds and 4 berries" },
    { id = "tinker", name = "Tinker", about = "Can fix it. May have broken it first.", rig = "hero_tinker", arm = "arm_tinker",
        gift = { { "workbench", 1 }, { "stone_axe", 1 } }, gift_text = "A workbench and a stone axe" },
    { id = "minstrel", name = "Minstrel", about = "A song for every monster, a cloak for every mood.", rig = "hero_minstrel", arm = "arm_minstrel",
        gift = { { "stone_sword", 1 }, { "bone", 3 } }, gift_text = "A stone sword and 3 bones for new friends" },
}

M.BY_ID = {}
local PERSON = { player = true, person_dark = true }
for _, h in M.LIST do
    M.BY_ID[h.id] = h
    PERSON[h.rig] = true
end

-- The rig of a hero; today's wayfarer for one we do not know.
function M.rig_of(id)
    local h = id and M.BY_ID[id]
    return if h then h.rig else "player"
end

-- The first-person arm of a hero.
function M.arm_of(id)
    local h = id and M.BY_ID[id]
    return if h then h.arm else "arm_wayfarer"
end

-- Who each player is playing as right now. `wear` puts the body on;
-- `rig(p)` and `arm(p)` are for whoever changed it (a suit, a spell) and
-- wants the player's own body back.
local now = {}

function M.wear(p, id)
    now[p] = if M.BY_ID[id] then id else "wayfarer"
    game.rig(p, M.rig(p))
end

function M.of(p)
    return now[p] or "wayfarer"
end

function M.rig(p)
    return M.rig_of(now[p])
end

function M.arm(p)
    return M.arm_of(now[p])
end

-- When a player leaves.
function M.forget(p)
    now[p] = nil
end

-- Is this the body of a person (so it has a person's moves and wears
-- armour)? A player without a rig of their own is one.
function M.is_person(rig)
    return rig == nil or PERSON[rig] == true
end

return M
