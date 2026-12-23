-- The thirteen class weapons: what each is called, what it runs on, how it
-- strikes, and the five skills on keys 1 to 5. What the skills do is in
-- spells.luau, in the same order.
-- world: none

local M = {}

local RAGE = { name = "Rage", kind = "rage", colour = "#D8432F" }
local FURY = { name = "Fury", kind = "rage", colour = "#B04CE0" }
local RUNES = { name = "Runes", kind = "rage", colour = "#3FC4E8" }
local ENERGY = { name = "Energy", kind = "energy", colour = "#F0D040" }
local FOCUS = { name = "Focus", kind = "energy", colour = "#E08A3C" }
local CHI = { name = "Breath", kind = "energy", colour = "#3FD8A0" }
local MANA = { name = "Mana", kind = "mana", colour = "#3D7DF0" }
local ESSENCE = { name = "Essence", kind = "mana", colour = "#35C8B0" }

-- strike: what left click does. melee: damage, every (seconds), reach, fx;
-- bolt: damage, every, speed, model, fx, gravity.
-- skill: name, cost, cd (seconds), tip.
M.LIST = {
    {
        id = "warrior", name = "Warrior", weapon = "oathcleaver", label = "Oathcleaver", about = "A greatsword that hits harder the angrier you get",
        power = RAGE, colour = "#D9A66C", strike = { damage = 19, every = 0.55, reach = 3.9, fx = "steel" },
        skills = {
            { "Rending Blow", 20, 4, "A heavy cut: 34 damage, and the wound bleeds" },
            { "Charge", 0, 9, "Rush at what you look at, stun it and gain 25 rage" },
            { "Steel Cyclone", 30, 8, "Spin: three cuts at everything around you" },
            { "Iron Stance", 10, 20, "Take 60% less damage for 6 seconds" },
            { "Last Word", 30, 6, "A finishing blow: up to three times the damage on a badly hurt foe" },
        },
    },
    {
        id = "paladin", name = "Paladin", weapon = "dawnhammer", label = "Dawnhammer", about = "A hammer of morning light: it judges and it mends",
        power = MANA, colour = "#F58CBA", strike = { damage = 17, every = 0.55, reach = 3.6, fx = "holy" },
        skills = {
            { "Sunstrike", 12, 4, "A blow of light: 32 damage, and a third of it heals you" },
            { "Verdict", 15, 12, "Throw a hammer of light: stuns for 3 seconds" },
            { "Hallowed Ground", 25, 14, "The ground around you burns foes and mends you for 8 seconds" },
            { "Mending Light", 30, 10, "Heal yourself and friends close by for 45" },
            { "Dawnward", 20, 40, "Nothing can hurt you for 5 seconds" },
        },
    },
    {
        id = "hunter", name = "Hunter", weapon = "farwind", label = "Farwind", about = "A longbow that never runs out of arrows, and a friend with teeth",
        power = FOCUS, colour = "#A8D46F", strike = { damage = 15, every = 0.6, speed = 42, model = "p_arrow", fx = "steel", gravity = 3 },
        skills = {
            { "Deadeye Shot", 30, 6, "A long, hard shot: 55 damage" },
            { "Fan of Arrows", 25, 6, "Five arrows at once" },
            { "Frost Snare", 15, 14, "Lay a trap: it freezes whatever walks in" },
            { "Leap Away", 10, 10, "Spring backwards and slow what is close" },
            { "Call of the Wild", 30, 35, "A great wolf hunts at your side for 25 seconds" },
        },
    },
    {
        id = "rogue", name = "Rogue", weapon = "quiet_twins", label = "Quiet Twins", about = "Two daggers for work nobody sees",
        power = ENERGY, colour = "#FFF27A", strike = { damage = 12, every = 0.34, reach = 3.4, fx = "steel" },
        skills = {
            { "Twin Fangs", 25, 3, "Two stabs that leave poison behind" },
            { "Shadowstep", 15, 10, "Appear behind what you look at, up to 18 m away" },
            { "Vanish", 20, 24, "Unseen for 6 seconds; your next hit does 2.5 times the damage" },
            { "Smoke Bomb", 20, 18, "Foes in the smoke stand blind for 4 seconds" },
            { "Storm of Knives", 35, 7, "Knives at everything within 7 m" },
        },
    },
    {
        id = "priest", name = "Priest", weapon = "vesper", label = "Vesper", about = "A staff with a star in it: light for friends, whispers for foes",
        power = MANA, colour = "#FFFFFF", strike = { damage = 14, every = 0.6, speed = 30, model = "p_holy", fx = "holy" },
        skills = {
            { "Whispered Pain", 12, 3, "A curse: 40 damage over 8 seconds, half of it heals you" },
            { "Renewal", 20, 8, "Heals you and friends close by: 20 at once, 40 over 8 seconds" },
            { "Word of Warding", 20, 12, "A shield that takes the next 50 damage" },
            { "Night Terror", 20, 20, "Foes within 9 m run from you for 4 seconds" },
            { "Starfire Lance", 25, 7, "A lance of light: 50 damage to everything in its path" },
        },
    },
    {
        id = "shaman", name = "Shaman", weapon = "skybreaker", label = "Skybreaker", about = "A totem mace: storm, stone, fire and water listen to it",
        power = MANA, colour = "#3F8CFF", strike = { damage = 16, every = 0.5, reach = 3.6, fx = "storm" },
        skills = {
            { "Forked Lightning", 18, 5, "Lightning that jumps between up to four foes" },
            { "Molten Burst", 18, 7, "Lava: 34 damage, and it goes on burning" },
            { "Spring Totem", 25, 18, "A totem that heals everyone near it for 12 seconds" },
            { "Earthshaker", 25, 14, "The ground heaves: foes around you are thrown and stunned" },
            { "Spirit Wolf", 10, 14, "Run as a wolf: 60% faster for 8 seconds" },
        },
    },
    {
        id = "mage", name = "Mage", weapon = "everprism", label = "Everprism", about = "A staff that splits magic into fire, frost and a way out",
        power = MANA, colour = "#5FD4F5", strike = { damage = 14, every = 0.6, speed = 32, model = "p_arcane", fx = "arcane" },
        skills = {
            { "Fireball", 18, 3, "40 damage, and half of it to what stands close" },
            { "Frost Ring", 20, 14, "Freeze everything within 7 m to the spot for 4 seconds" },
            { "Blink", 12, 8, "Be 9 m further on, at once" },
            { "Frost Barrier", 20, 16, "Ice takes 40 damage for you and slows who strikes it" },
            { "Falling Star", 40, 18, "Call a star down where you look: 80 damage" },
        },
    },
    {
        id = "warlock", name = "Warlock", weapon = "hollow_lantern", label = "Hollow Lantern", about = "A skull on a stick with a green fire in it. It whispers back",
        power = MANA, colour = "#9A8CF0", strike = { damage = 13, every = 0.6, speed = 28, model = "p_fel", fx = "fel" },
        skills = {
            { "Creeping Blight", 15, 4, "A curse: 48 damage over 8 seconds. It spreads when its victim dies" },
            { "Ruin Bolt", 25, 7, "A slow, heavy bolt: 60 damage" },
            { "Drink Life", 20, 10, "Drain what you look at for 3 seconds; it all heals you" },
            { "Bind Imp", 30, 35, "An imp throws fire at your foes for 25 seconds" },
            { "Night Gate", 15, 12, "Leave a gate; press again within a minute to be back at it" },
        },
    },
    {
        id = "monk", name = "Monk", weapon = "stillwater", label = "Stillwater", about = "A jade-capped staff. The rest is in the feet",
        power = CHI, colour = "#2FE8A0", strike = { damage = 12, every = 0.36, reach = 3.7, fx = "jade" },
        skills = {
            { "Hundred Palms", 25, 5, "Five quick blows at what is in front of you" },
            { "Tumble", 10, 5, "Roll the way you walk; nothing hits you as you do" },
            { "Low Sweep", 20, 12, "Knock everything around you off its feet for 3 seconds" },
            { "Mountain Tea", 25, 16, "Heal 45 over 6 seconds and take 30% less damage" },
            { "Skyward Kick", 30, 9, "Kick a foe into the air: 42 damage, and the landing hurts too" },
        },
    },
    {
        id = "druid", name = "Druid", weapon = "elderbough", label = "Elderbough", about = "A living branch. Holding it, you are only mostly a person",
        power = MANA, colour = "#FF9A3C", strike = { damage = 14, every = 0.6, speed = 30, model = "p_nature", fx = "nature" },
        skills = {
            { "Moonfall", 14, 4, "Moonlight strikes: 20 damage, and 24 more over 6 seconds" },
            { "Grasping Roots", 18, 14, "Roots hold foes where you look for 5 seconds" },
            { "Regrowth", 22, 9, "Heal 25 at once and 30 over 6 seconds" },
            { "Bear Shape", 20, 16, "15 seconds as a bear: half damage taken, heavy claws" },
            { "Cat Shape", 20, 16, "Pounce, then 12 seconds as a cat: fast, with bleeding claws" },
        },
    },
    {
        id = "demonhunter", name = "Demon Hunter", weapon = "duskfangs", label = "Duskfangs", about = "Two crescent blades, for those who ate the dark to fight it",
        power = FURY, colour = "#B04CE0", strike = { damage = 14, every = 0.4, reach = 3.6, fx = "fel" },
        skills = {
            { "Glaive Toss", 10, 4, "A blade that jumps between up to three foes" },
            { "Ember Rush", 0, 6, "Dash through foes, burning them; gives 20 fury" },
            { "Searing Gaze", 35, 12, "Two seconds of green fire from your eyes" },
            { "Torn Wings", 0, 12, "Leap high, then glide down softly" },
            { "Inner Demon", 40, 35, "12 seconds: 40% more damage, faster, and hits heal you" },
        },
    },
    {
        id = "deathknight", name = "Death Knight", weapon = "gravetide", label = "Gravetide", about = "A cold sword with runes that should not be read aloud",
        power = RUNES, colour = "#E0384F", strike = { damage = 18, every = 0.55, reach = 3.8, fx = "frost" },
        skills = {
            { "Grave Strike", 20, 5, "30 damage; heals you, more the worse you are hurt" },
            { "Cold Grasp", 0, 12, "Drag a foe to you from up to 20 m, and hold it a moment" },
            { "Defiled Ground", 25, 14, "Foul ground: foes in it rot and slow for 8 seconds" },
            { "Raise the Fallen", 30, 35, "A skeleton fights for you for 25 seconds" },
            { "Bone Ward", 15, 20, "Four bones circle you; each takes most of one blow" },
        },
    },
    {
        id = "evoker", name = "Evoker", weapon = "emberheart", label = "Emberheart", about = "A dragon's claw around its own heart. It still beats",
        power = ESSENCE, colour = "#33C0A0", strike = { damage = 14, every = 0.6, speed = 30, model = "p_fire", fx = "fire" },
        skills = {
            { "Living Flame", 14, 3, "Burns a foe for 34, or heals you for 20 if there is none" },
            { "Dragonbreath", 25, 10, "Fire in a wide cone; everything in it burns" },
            { "Deep Flight", 25, 18, "Take off and fly on, setting fire to what is below" },
            { "Verdant Bloom", 25, 12, "A flower opens after a second: heals everyone near for 45" },
            { "Wing Buffet", 12, 12, "Beat your wings: foes in front are thrown back" },
        },
    },
}

M.BY_WEAPON, M.BY_ID = {}, {}
for i, c in M.LIST do
    c.number = i
    M.BY_WEAPON[c.weapon], M.BY_ID[c.id] = c, c
    for k, s in c.skills do
        c.skills[k] = { name = s[1], cost = s[2], cd = s[3], tip = s[4], icon = "i_k_" .. c.id .. "_" .. k }
    end
end

return M
