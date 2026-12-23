-- Loamhold's data: items, blocks, tools, armour, recipes.
-- world: none

local M = {}

-- Every item, in the order saves number them: only ever add at the end.
M.ORDER = {
    "dirt", "stone", "sand", "log", "leaves", "planks", "glass", "brick", "stone_brick", "wool", "snow",
    "workbench", "kiln", "chest", "door", "bed", "lantern", "slab", "stairs", "keg", "heartstone",
    "stick", "coal", "raw_iron", "ingot", "glowshard", "starstone", "hide", "feather", "gloom", "bone", "arrow",
    "seeds", "wheat", "berries", "raw_meat", "cooked_meat", "bread", "tonic", "bow", "hoe",
    "wood_pick", "stone_pick", "iron_pick", "star_pick", "wood_axe", "stone_axe", "iron_axe", "star_axe",
    "wood_shovel", "stone_shovel", "iron_shovel", "star_shovel", "wood_sword", "stone_sword", "iron_sword", "star_sword",
    "hide_helmet", "hide_plate", "hide_legs", "hide_boots", "iron_helmet", "iron_plate", "iron_legs", "iron_boots",
    "star_helmet", "star_plate", "star_legs", "star_boots",
    "oathcleaver", "dawnhammer", "farwind", "quiet_twins", "vesper", "skybreaker", "everprism", "hollow_lantern", "stillwater", "elderbough", "duskfangs", "gravetide", "emberheart",
    "town_center", "gold",
    "harrow_crown", "bramble_mantle", "crag_greaves", "dune_treads", "rimefang", "loamsong",
    "maul", "breach_charge",
}

local I = {}
M.I = I
local function item(id, label, tip, more)
    local t = more or {}
    t.label, t.tip, t.max = label, tip, t.max or 64
    I[id] = t
end

item("dirt", "Dirt")
item("stone", "Stone")
item("sand", "Sand", "Falls when nothing holds it. Melts into glass in a kiln")
item("log", "Log", "Four planks. Burns in a kiln, or becomes coal")
item("leaves", "Leaves")
item("planks", "Planks")
item("glass", "Glass")
item("brick", "Brick")
item("stone_brick", "Cut stone")
item("wool", "Wool")
item("snow", "Snow")
item("workbench", "Workbench", "Right click it to craft on a 3 x 3 grid")
item("kiln", "Kiln", "Right click it to smelt and cook")
item("chest", "Chest", "Right click it to store things")
item("door", "Door", "Right click to open and close", { max = 16 })
item("bed", "Bed", "Right click it at night to sleep; it becomes your home", { max = 1 })
item("lantern", "Lantern", "Keeps creatures of the night away")
item("slab", "Plank slab", "Half a block: no need to jump")
item("stairs", "Plank stairs")
item("keg", "Blast keg", "Right click it to light it, then run", { max = 16 })
item("heartstone", "Heartstone", "Wakes the Warden. Be ready", { max = 1 })
item("stick", "Stick")
item("coal", "Coal", "Smelts eight things in a kiln")
item("raw_iron", "Raw iron", "Smelt it in a kiln")
item("ingot", "Iron ingot")
item("glowshard", "Glowshard")
item("starstone", "Starstone", "The strongest tools and armour")
item("hide", "Hide")
item("feather", "Feather")
item("gloom", "Gloom dust")
item("bone", "Bone", "Wolves like these")
item("arrow", "Arrow", "For a bow")
item("seeds", "Seeds", "Plant them on tilled soil")
item("wheat", "Wheat", "Three make bread. Sheep, cows and pigs like it")
item("berries", "Berries", "Hold right click to eat", { food = 12 })
item("raw_meat", "Raw meat", "Better cooked in a kiln", { food = 10 })
item("cooked_meat", "Cooked meat", "Hold right click to eat", { food = 45 })
item("bread", "Bread", "Hold right click to eat", { food = 35 })
item("tonic", "Glow tonic", "Hold right click to drink: heals you", { heals = 80, food = 0, max = 16 })
item("bow", "Bow", "Hold right click to draw, let go to shoot", { max = 1, uses = 240, damage = 5 })
item("town_center", "Town center", "Right click on open ground to found your town.\nInside, press E at the map table to run it from above", { max = 1 })
item("gold", "Gold nugget", "Your town pays its soldiers with it")
item("hoe", "Hoe", "Right click on grass or dirt to till it", { max = 1, uses = 130, damage = 5 })

M.TIERS = { wood = 1, stone = 2, iron = 3, star = 4 }
local TIER_NAME = { wood = "Wooden", stone = "Stone", iron = "Iron", star = "Starstone", hide = "Hide" }
local USES = { 60, 132, 251, 1200 }
M.SPEED = { 2, 4, 6, 9 }
local HIT = { pick = { 10, 14, 18, 24 }, axe = { 14, 18, 24, 30 }, shovel = { 8, 10, 12, 15 }, sword = { 18, 24, 32, 46 } }
local DOES = { pick = "Mines stone and ores", axe = "Chops wood", shovel = "Digs dirt and sand", sword = "Hits for " }
for name, tier in M.TIERS do
    for _, tool in { "pick", "axe", "shovel", "sword" } do
        local does = DOES[tool] .. (if tool == "sword" then HIT.sword[tier] .. " damage" else "")
        item(name .. "_" .. tool, TIER_NAME[name] .. " " .. tool, does, { max = 1, uses = USES[tier], tool = tool, tier = tier, damage = HIT[tool][tier] })
    end
end
-- Armour: which slot, and the share of a blow it takes.
M.PARTS = { "helmet", "plate", "legs", "boots" }
local SHARE = { helmet = 0.17, plate = 0.38, legs = 0.30, boots = 0.15 }
for name, set in { hide = { 0.3, 90 }, iron = { 0.6, 240 }, star = { 0.8, 600 } } do
    for i, part in M.PARTS do
        local cut = set[1] * SHARE[part]
        local label = ({ helmet = "helmet", plate = "chestplate", legs = "leggings", boots = "boots" })[part]
        item(name .. "_" .. part, TIER_NAME[name] .. " " .. label, "Turns away " .. math.round(cut * 100) .. "% of every blow", { max = 1, uses = set[2], part = i, cut = cut })
    end
end

-- Trophies: what the biome bosses leave behind.
item("harrow_crown", "Harrow Crown", "The Harrow King's rusted crown.\nTurns away 15% of every blow", { max = 1, uses = 4000, part = 1, cut = 0.15 })
item("bramble_mantle", "Bramble Mantle", "Mother Bramblehart's living bark.\nTurns away 33% of every blow", { max = 1, uses = 4000, part = 2, cut = 0.33 })
item("crag_greaves", "Crag Greaves", "Stone from Cragmaw's knees.\nTurns away 26% of every blow", { max = 1, uses = 4000, part = 3, cut = 0.26 })
item("dune_treads", "Dune Treads", "The Sand Tyrant's shell, made into boots.\nTurns away 13% of every blow", { max = 1, uses = 4000, part = 4, cut = 0.13 })
item("rimefang", "Rimefang", "A tooth of Rimewarden's ice. Hits for 52 damage", { max = 1, uses = 4000, tool = "sword", tier = 4, damage = 52 })
item("loamsong", "Loamsong", "Grown from the Loam Heart itself. Hits for 64 damage", { max = 1, uses = 6000, tool = "sword", tier = 4, damage = 64 })

-- For the dead cities: what brings a wall down.
item("maul", "Wrecker's maul", "Breaks the walls of the dead cities, three blocks at a time.\nHits for 34 damage", { max = 1, uses = 900, tool = "pick", tier = 3, damage = 34 })
item("breach_charge", "Breach charge", "Right click to throw it. It sticks, and takes a wall with it", { max = 16 })

-- The class weapons (classes.luau): they never wear out, and bring five skills.
for _, c in require("classes").LIST do
    item(c.weapon, c.label, c.name .. ". " .. c.about .. "\nIn the hand, 1 to 5 are its skills", { max = 1, class = c.id })
end

M.NUMBER = {}
for i, id in M.ORDER do
    M.NUMBER[id] = i
    assert(I[id], id)
end

---------------------------------------------------------------- blocks

-- What can stand in a cell of the world, in the order saves number them
-- (only ever add at the end). fill: a cube of that material; model: a prefab.
-- hard: seconds by hand; tool: what speeds it up; tier: the least that keeps the drop.
M.BLOCKS = {
    { "air" }, { "water", fill = "water" },
    { "dirt", fill = "dirt", hard = 0.75, tool = "shovel" },
    { "grass", hard = 0.9, tool = "shovel", drop = "dirt" },
    { "stone", fill = "rock", hard = 2.2, tool = "pick", tier = 1 },
    { "sand", fill = "sand", hard = 0.75, tool = "shovel" },
    { "snow", fill = "snow", hard = 0.4, tool = "shovel" },
    { "log", model = "i_log", hard = 2.4, tool = "axe" },
    { "leaves", fill = "lib_leaf", hard = 0.3 },
    { "planks", model = "i_planks", hard = 2.2, tool = "axe" },
    { "glass", model = "i_glass", hard = 0.4 },
    { "brick", model = "i_brick", hard = 2.8, tool = "pick", tier = 1 },
    { "stone_brick", model = "i_stone_brick", hard = 2.2, tool = "pick", tier = 1 },
    { "wool", fill = "cloth_white", hard = 0.9 },
    { "coal_ore", fill = "coal_ore", hard = 3.6, tool = "pick", tier = 1, drop = "coal", xp = 6 },
    { "iron_ore", fill = "iron_ore", hard = 4, tool = "pick", tier = 2, drop = "raw_iron", xp = 6 },
    { "glow_ore", fill = "glowshard", hard = 3, tool = "pick", tier = 1, drop = "glowshard", xp = 6 },
    { "star_ore", fill = "starstone", hard = 6, tool = "pick", tier = 3, drop = "starstone", xp = 25 },
    { "bedrock", fill = "lib_black" },
    { "workbench", model = "i_workbench", hard = 2.4, tool = "axe", use = true },
    { "kiln", model = "i_kiln", hard = 3.4, tool = "pick", tier = 1, use = true, faces = true },
    { "chest", model = "i_chest", hard = 2.4, tool = "axe", use = true, faces = true },
    { "door", hard = 2.2, tool = "axe", use = true, size = 2 },
    { "bed", model = "i_bed", hard = 0.6, use = true, size = 2 },
    { "lantern", model = "i_lantern", hard = 0.2 },
    { "wall_lantern", model = "i_lantern", hard = 0.2, drop = "lantern" },
    { "slab", model = "i_slab", hard = 1.6, tool = "axe" },
    { "stairs", model = "i_stairs", hard = 1.8, tool = "axe", faces = true },
    { "keg", model = "i_keg", hard = 0.6, use = true },
    { "heartstone", model = "i_heartstone", hard = 6, tool = "pick", tier = 1 },
    { "tilled", model = "b_tilled", hard = 0.75, tool = "shovel", drop = "dirt" },
    { "crop1", model = "b_crop1", hard = 0.05 }, { "crop2", model = "b_crop2", hard = 0.05 },
    { "crop3", model = "b_crop3", hard = 0.05 }, { "crop4", model = "b_crop4", hard = 0.05 },
    { "bush", model = "b_bush", hard = 0.5 },
    { "gold_ore", fill = "gold_ore", hard = 3.4, tool = "pick", tier = 1, drop = "gold", xp = 6 },
}
M.B = {}
for i, b in M.BLOCKS do
    b.name, b.number = b[1], i
    b.drop = b.drop or (I[b.name] and b.name)
    M.B[b.name] = b
end

-- The world's own ground, told by its material.
M.GROUND = {
    grass = "grass", undergrowth = "grass", dirt = "dirt", sand = "sand", snow = "snow", water = "water",
    rock = "stone", moss_rock = "stone", lib_stone = "stone", lib_stone_dark = "stone", ruin_stone = "stone",
    bark = "log", lib_bark = "log", leaves = "leaves", leaves_dark = "leaves", lib_leaf = "leaves", lib_leaf_dark = "leaves", lib_leaf_light = "leaves",
    coal_ore = "coal_ore", iron_ore = "iron_ore", glowshard = "glow_ore", starstone = "star_ore", gold_ore = "gold_ore", lib_black = "bedrock", cloth_white = "wool",
}

for material, block in require("city").GROUND do
    M.GROUND[material] = M.GROUND[material] or block
end

---------------------------------------------------------------- recipes

-- What is made, how many, and the pattern on the grid (letters below).
local L = { p = "planks", s = "stone", o = "log", t = "stick", c = "coal", i = "ingot", m = "starstone", h = "hide", w = "wool", g = "glowshard",
    f = "feather", d = "gloom", a = "sand", e = "wheat", b = "berries" }
M.RECIPES = {}
local function recipe(out, n, ...)
    local rows, cost, cells, wide = { ... }, {}, {}, 0
    for y, row in rows do
        wide = math.max(wide, #row)
        for x = 1, #row do
            local id = L[string.sub(row, x, x)]
            if id then
                cost[id] = (cost[id] or 0) + 1
                cells[(y - 1) * 3 + x] = id
            end
        end
    end
    table.insert(M.RECIPES, { out = out, n = n, wide = wide, tall = #rows, cells = cells, cost = cost, hand = wide <= 2 and #rows <= 2 })
end
recipe("planks", 4, "o")
recipe("stick", 4, "p", "p")
recipe("workbench", 1, "pp", "pp")
recipe("lantern", 4, "c", "t")
recipe("stone_brick", 4, "ss", "ss")
recipe("tonic", 1, "gb")
for _, set in { { "wood", "p" }, { "stone", "s" }, { "iron", "i" }, { "star", "m" } } do
    local n, x = set[1], set[2]
    recipe(n .. "_pick", 1, x .. x .. x, " t ", " t ")
    recipe(n .. "_axe", 1, x .. x, x .. "t", " t")
    recipe(n .. "_shovel", 1, x, "t", "t")
    recipe(n .. "_sword", 1, x, x, "t")
end
for _, set in { { "hide", "h" }, { "iron", "i" }, { "star", "m" } } do
    local n, x = set[1], set[2]
    local three, two = x .. x .. x, x .. " " .. x
    recipe(n .. "_helmet", 1, three, two)
    recipe(n .. "_plate", 1, two, three, three)
    recipe(n .. "_legs", 1, three, two, two)
    recipe(n .. "_boots", 1, two, two)
end
recipe("kiln", 1, "sss", "s s", "sss")
recipe("chest", 1, "ppp", "p p", "ppp")
recipe("door", 3, "pp", "pp", "pp")
recipe("bed", 1, "www", "ppp")
recipe("slab", 6, "ppp")
recipe("stairs", 4, "p  ", "pp ", "ppp")
recipe("bread", 1, "eee")
recipe("hoe", 1, "ss", " t", " t")
recipe("bow", 1, " th", "t h", " th")
recipe("arrow", 4, "s", "t", "f")
recipe("keg", 1, "dad", "ada", "dad")
recipe("maul", 1, "iii", "iti", " t ")
recipe("breach_charge", 2, "cdc", "dad", "cic")
recipe("heartstone", 1, "dmd", "mim", "dmd")
recipe("town_center", 1, "ppp", "pop", "sss")

-- The recipe laid out on a grid (3 wide, cells 1 to 9), or nil. Patterns may
-- sit anywhere on it, and be mirrored.
function M.match(grid)
    local x0, x1, y0, y1 = 4, 0, 4, 0
    for i = 1, 9 do
        if grid[i] then
            local x, y = (i - 1) % 3 + 1, (i - 1) // 3 + 1
            x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
        end
    end
    if x1 == 0 then
        return nil
    end
    for _, r in M.RECIPES do
        if r.wide == x1 - x0 + 1 and r.tall == y1 - y0 + 1 then
            local same, mirrored = true, true
            for y = 1, r.tall do
                for x = 1, r.wide do
                    local at = grid[(y0 + y - 2) * 3 + x0 + x - 1]
                    local id = at and at.id
                    same = same and id == r.cells[(y - 1) * 3 + x]
                    mirrored = mirrored and id == r.cells[(y - 1) * 3 + r.wide + 1 - x]
                end
            end
            if same or mirrored then
                return r
            end
        end
    end
    return nil
end

M.SMELT = { raw_iron = "ingot", raw_meat = "cooked_meat", sand = "glass", stone = "brick", log = "coal" }
M.FUEL = { coal = 40, log = 10, planks = 8, stick = 3, slab = 4, stairs = 8, workbench = 10, chest = 10 }
M.SMELT_TIME = 5

return M
