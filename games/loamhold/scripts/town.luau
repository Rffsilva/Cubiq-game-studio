-- Your town: buildings, the people in it, what they do, raids and saving.
-- world: none
--
-- Each player can found one town (the Town center item). Its stores, people
-- and buildings are in towns[p]. The view from above, where the player gives
-- orders, is overview.luau; what lies on the ground to gather is nodes.luau.

local sound = require("sound")
local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")
local land = require("land")
local bag = require("bag")
local nodes = require("nodes")
local combat = require("combat")
local foes_of = require("foes")
local walk = require("walk")
local T = {}

local host = {} -- main.luau's functions, see T.setup
function T.setup(h)
    host = h
end

local towns = {} -- player -> town
T.towns = towns
local used = {} -- "x,z" -> the building standing there

local KINDS = { "food", "wood", "stone", "gold" }
T.KINDS = KINDS
local TINT = { food = "#ff9a8a", wood = "#e0b070", stone = "#d0d6dc", gold = "#ffd95e" }
T.TINT = TINT
local MOST = 30 -- people in one town

---------------------------------------------------------------- buildings

local function shell(s, h, wall, post, floor, door)
    -- a room s x s with corner posts and a way in on the side of +z
    local m, l = s // 2, {}
    local function box(...)
        table.insert(l, { ... })
    end
    box(0, -1, 0, s, 0, s, floor)
    if s > 7 then
        box(1, -1, 1, s - 1, 0, s - 1, "planks")
    end
    for _, c in { { 0, 0 }, { s - 1, 0 }, { 0, s - 1 }, { s - 1, s - 1 } } do
        box(c[1], 0, c[2], c[1] + 1, h, c[2] + 1, post)
    end
    local w = door // 2
    for y = 0, h - 1 do
        box(1, y, 0, s - 1, y + 1, 1, wall)
        box(0, y, 1, 1, y + 1, s - 1, wall)
        box(s - 1, y, 1, s, y + 1, s - 1, wall)
        if y < 3 then
            box(1, y, s - 1, m - w, y + 1, s, wall)
            box(m + w + 1, y, s - 1, s - 1, y + 1, s, wall)
        else
            box(1, y, s - 1, s - 1, y + 1, s, wall)
        end
    end
    return l, box
end

local function roof(box, s, h, mat, trim, steps)
    for i = 0, steps - 1 do
        box(i - 1, h + i, i - 1, s + 1 - i, h + i + 1, s + 1 - i, if i == 0 then trim else mat)
    end
end

-- size: of the square it stands on; tall: how much air it needs; work:
-- seconds for one villager; plan: its boxes, the lowest first.
local B = {
    center = {
        name = "Town center", about = "Villagers are hired here and bring here what they gather", icon = "town_center", size = 11, tall = 14, hp = 900, work = 14, homes = 8, cost = {}, store = true,
        trains = { "villager" },
        plan = function()
            local l, box = shell(11, 5, "planks", "lib_bark", "lib_stone", 3)
            for _, w in { { 3, 0 }, { 7, 0 } } do
                box(w[1], 2, 0, w[1] + 1, 4, 1, "glass")
                box(0, 2, w[1], 1, 4, w[1] + 1, "glass")
                box(10, 2, w[1], 11, 4, w[1] + 1, "glass")
            end
            for _, c in { { 1, 1 }, { 9, 1 }, { 1, 9 }, { 9, 9 } } do
                box(c[1] + 0.25, 3.5, c[2] + 0.25, c[1] + 0.75, 4, c[2] + 0.75, "lantern_light")
            end
            -- a lamp over the map table
            box(5.375, 3.75, 5.375, 5.625, 5, 5.625, "lib_wood_dark")
            box(5, 3, 5, 6, 3.75, 6, "lantern_light")
            roof(box, 11, 5, "su_blue", "lib_wood_dark", 5)
            box(5, 10, 5, 6, 11, 6, "lib_wood_dark")
            return l
        end,
    },
    house = {
        name = "House", about = "Room for 5 more people", icon = "t_house", size = 5, tall = 8, hp = 250, work = 10, homes = 5, cost = { wood = 25 },
        plan = function()
            local l, box = shell(5, 3, "planks", "lib_bark", "lib_wood_dark", 1)
            box(0, 1, 2, 1, 2, 3, "glass")
            box(4, 1, 2, 5, 2, 3, "glass")
            roof(box, 5, 3, "lib_cloth_red", "lib_wood_dark", 3)
            return l
        end,
    },
    store = {
        name = "Storehouse", about = "Villagers can bring what they gather here too: build it near the work", icon = "t_store", size = 5, tall = 5, hp = 250, work = 10, cost = { wood = 60 }, store = true,
        plan = function()
            local l = { { 0, -1, 0, 5, 0, 5, "lib_stone" } }
            for _, c in { { 0, 0 }, { 4, 0 }, { 0, 4 }, { 4, 4 } } do
                table.insert(l, { c[1], 0, c[2], c[1] + 1, 3, c[2] + 1, "lib_bark" })
            end
            table.insert(l, { 1, 0, 0, 4, 2, 1, "planks" })
            table.insert(l, { 1, 0, 1, 2, 1, 2, "lib_wood_dark" })
            table.insert(l, { 3, 0, 1, 4, 1, 2, "lib_stone_dark" })
            table.insert(l, { -0.5, 3, -0.5, 5.5, 3.5, 5.5, "lib_wood_dark" })
            table.insert(l, { 0.5, 3.5, 0.5, 4.5, 4, 4.5, "planks" })
            return l
        end,
    },
    farm = {
        name = "Farm", about = "Food that never runs out, for up to 2 farmers", icon = "t_farm", size = 7, tall = 3, hp = 120, work = 8, cost = { wood = 60 }, flat = true,
        plan = function()
            local l = { { 0, -1, 0, 7, 0, 7, "tilled" } }
            for x = 1, 5, 2 do
                for z = 1, 5 do
                    table.insert(l, { x + 0.25, 0, z + 0.1, x + 0.75, 0.75, z + 0.9, if (x + z) % 3 == 0 then "crop_green" else "crop_gold" })
                end
            end
            for _, c in { { 0, 0 }, { 6, 0 }, { 0, 6 }, { 6, 6 } } do
                table.insert(l, { c[1] + 0.375, 0, c[2] + 0.375, c[1] + 0.625, 1, c[2] + 0.625, "lib_wood_dark" })
            end
            return l
        end,
    },
    barracks = {
        name = "Barracks", about = "Trains war villagers: sword and shield", icon = "t_barracks", size = 9, tall = 8, hp = 500, work = 22, cost = { wood = 120, stone = 20 }, trains = { "warrior" },
        plan = function()
            local l, box = shell(9, 4, "lib_stone", "lib_stone_dark", "lib_stone_dark", 3)
            box(-0.5, 4, -0.5, 9.5, 4.5, 9.5, "lib_wood_dark")
            for k = 0, 8, 2 do
                box(k, 4.5, 0, k + 1, 5.5, 1, "lib_stone")
                box(k, 4.5, 8, k + 1, 5.5, 9, "lib_stone")
                box(0, 4.5, k, 1, 5.5, k + 1, "lib_stone")
                box(8, 4.5, k, 9, 5.5, k + 1, "lib_stone")
            end
            box(1, 1, 9, 2.5, 4, 9.25, "su_tab")
            box(6.5, 1, 9, 8, 4, 9.25, "su_tab")
            box(3, 4.5, 3, 6, 5, 6, "su_tab")
            return l
        end,
    },
    range = {
        name = "Archery range", about = "Trains archer villagers: they shoot from afar", icon = "t_range", size = 9, tall = 7, hp = 350, work = 18, cost = { wood = 120 }, trains = { "archer" },
        plan = function()
            local l = { { 0, -1, 0, 9, 0, 9, "dirt" } }
            local function box(...)
                table.insert(l, { ... })
            end
            for _, c in { { 0, 0 }, { 8, 0 }, { 0, 4 }, { 8, 4 } } do
                box(c[1], 0, c[2], c[1] + 1, 4, c[2] + 1, "lib_bark")
            end
            box(1, 0, 0, 8, 4, 1, "planks")
            box(0, 0, 1, 1, 2, 4, "planks")
            box(8, 0, 1, 9, 2, 4, "planks")
            box(-0.5, 4, -0.5, 9.5, 4.5, 5.5, "lib_wood_dark")
            box(0.5, 4.5, 0.5, 8.5, 5, 4.5, "su_hood")
            for _, x in { 1, 6 } do
                box(x, 0, 7.5, x + 2, 2, 8, "straw")
                box(x + 0.5, 0.5, 7.25, x + 1.5, 1.5, 7.5, "lib_white")
                box(x + 0.75, 0.75, 7, x + 1.25, 1.25, 7.25, "lib_red")
            end
            return l
        end,
    },
    tower = {
        name = "Watchtower", about = "Shoots at raiders by itself", icon = "t_tower", size = 3, tall = 11, hp = 500, work = 20, cost = { wood = 25, stone = 90 },
        plan = function()
            local l = { { 0, -1, 0, 3, 0, 3, "lib_stone_dark" } }
            for y = 0, 6 do
                table.insert(l, { 0, y, 0, 3, y + 1, 3, if y % 3 == 2 then "lib_stone_dark" else "lib_stone" })
            end
            table.insert(l, { -0.5, 7, -0.5, 3.5, 7.5, 3.5, "lib_wood_dark" })
            for _, c in { { -0.5, -0.5 }, { 2.5, -0.5 }, { -0.5, 2.5 }, { 2.5, 2.5 } } do
                table.insert(l, { c[1], 7.5, c[2], c[1] + 1, 8.5, c[2] + 1, "lib_stone" })
            end
            table.insert(l, { 1.25, 7.5, 1.25, 1.75, 8.5, 1.75, "lantern_light" })
            return l
        end,
    },
    -- walls and gates stand along a line, not on a square
    wall = { name = "Stone wall", about = "3 stone a metre. Click where it starts, then where it ends", icon = "t_wall", hp = 60, work = 1, cost = { stone = 3 }, line = true },
    gate = { name = "Gate", about = "Opens for your people, shuts when raiders are near", icon = "t_gate", hp = 400, work = 10, cost = { stone = 30, wood = 10 }, line = true },
}
T.B = B
T.BUILD = { "house", "farm", "store", "barracks", "range", "wall", "gate", "tower" }
local NUMBERED = { "center", "house", "store", "farm", "barracks", "range", "tower", "wall", "gate" } -- only add at the end
local NUMBER = {}
for i, k in NUMBERED do
    NUMBER[k] = i
end

-- People. every: seconds between blows.
local U = {
    villager = { name = "Villager", plural = "villagers", icon = "t_villager", cost = { food = 50 }, hp = 35, time = 7, damage = 4, range = 1.9, every = 1.2 },
    warrior = { name = "War villager", plural = "war villagers", icon = "t_warrior", cost = { food = 60, gold = 20 }, hp = 90, time = 9, damage = 12, range = 2.1, every = 0.9, soldier = true, sight = 13 },
    archer = { name = "Archer villager", plural = "archer villagers", icon = "t_archer", cost = { wood = 30, gold = 30 }, hp = 45, time = 9, damage = 9, range = 14, every = 1.4, soldier = true, sight = 16 },
}
T.U = U
local ROLES = { "villager", "warrior", "archer" }

-- A plan turned so that its front (+z) looks another way: 0 +z, 1 -x, 2 -z, 3 +x.
local function turned(b, s, turn)
    local x0, z0, x1, z1 = b[1], b[3], b[4], b[6]
    for _ = 1, turn do
        x0, z0, x1, z1 = s - z1, x0, s - z0, x1
    end
    return x0, z0, x1, z1
end

local FRONT = { [0] = { 0, 1 }, { -1, 0 }, { 0, -1 }, { 1, 0 } }

local function cost_text(cost, times)
    local out = {}
    for _, k in KINDS do
        if cost[k] then
            table.insert(out, math.ceil(cost[k] * (times or 1)) .. " " .. k)
        end
    end
    return if #out > 0 then table.concat(out, ", ") else "Free"
end
T.cost_text = cost_text

local function can_pay(t, cost, times)
    for k, n in cost do
        if t.stock[k] < math.ceil(n * (times or 1)) then
            return false
        end
    end
    return true
end
T.can_pay = can_pay

local function pay(t, cost, times)
    if not can_pay(t, cost, times) then
        return false
    end
    for k, n in cost do
        t.stock[k] -= math.ceil(n * (times or 1))
    end
    t.dirty = true
    return true
end

local function lacks(t, cost, times)
    for _, k in KINDS do
        if cost[k] and t.stock[k] < math.ceil(cost[k] * (times or 1)) then
            return "Not enough " .. k .. ": " .. cost_text(cost, times)
        end
    end
    return nil
end
T.lacks = lacks

function T.homes(t)
    local n = 0
    for _, b in t.builds do
        if b.done then
            n += B[b.kind].homes or 0
        end
    end
    return math.min(n, MOST)
end

-- People there are, and on the way.
function T.heads(t)
    local n = #t.units
    for _, b in t.builds do
        n += #b.queue
    end
    return n
end

-- Every cell a building stands on.
local function cells_of(b)
    local out = {}
    if b.len then
        for k = 0, b.len - 1 do
            table.insert(out, { b.x + (if b.turn == 0 then k else 0), b.z + (if b.turn == 0 then 0 else k) })
        end
    else
        local s = B[b.kind].size
        for dx = 0, s - 1 do
            for dz = 0, s - 1 do
                table.insert(out, { b.x + dx, b.z + dz })
            end
        end
    end
    return out
end

local function claim(b, on)
    for _, c in cells_of(b) do
        used[c[1] .. "," .. c[2]] = if on then b else nil
    end
end

function T.building_at(x, z)
    return used[math.floor(x) .. "," .. math.floor(z)]
end

-- The building whose block this is (nil: not a town's, or something the player put there).
function T.owns(x, y, z)
    local b = used[x .. "," .. z]
    if b and y >= b.y - 1 and y < b.y + (B[b.kind].tall or 6) and not land.thing(x, y, z) and not land.changed(x, y, z) then
        return b
    end
    return nil
end

local function middle_of(b)
    if b.len then
        local k = b.len / 2
        return { x = b.x + (if b.turn == 0 then k else 0.5), y = b.y, z = b.z + (if b.turn == 0 then 0.5 else k) }
    end
    local s = B[b.kind].size / 2
    return { x = b.x + s, y = b.y, z = b.z + s }
end
T.middle_of = middle_of

-- The ground before the door.
local edge_of -- below

local function door_of(b, out)
    local m = middle_of(b)
    if b.len then
        return m
    end
    local s, f = B[b.kind].size / 2 + (out or 1.6), FRONT[b.turn]
    local x, z = m.x + f[1] * s, m.z + f[2] * s
    if not walk.height(math.floor(x), math.floor(z)) then
        return edge_of(b, { x = x, y = b.y, z = z }) -- built up: round the side
    end
    return { x = x, y = nodes.ground(x, z) or b.y, z = z }
end
T.door_of = door_of

---------------------------------------------------------------- drawing buildings

local function wall_boxes(b)
    local l = {}
    for k, c in cells_of(b) do
        local x, z = c[1], c[2]
        local y = b.ys[k]
        table.insert(l, { x, y - 2, z, x + 1, y + 3, z + 1, if (x + z) % 4 == 0 then "lib_stone_dark" else "lib_stone" })
        if (x + z) % 2 == 0 then
            table.insert(l, { x, y + 3, z, x + 1, y + 3.5, z + 1, "lib_stone" })
        end
    end
    return l
end

local function gate_boxes(b)
    local l, y = {}, b.y
    local function put(k0, y0, k1, y1, mat, thin)
        local d0, d1 = if thin then 0.375 else 0, if thin then 0.625 else 1
        if b.turn == 0 then
            table.insert(l, { b.x + k0, y + y0, b.z + d0, b.x + k1, y + y1, b.z + d1, mat })
        else
            table.insert(l, { b.x + d0, y + y0, b.z + k0, b.x + d1, y + y1, b.z + k1, mat })
        end
    end
    put(0, -2, 5, 0, "lib_stone_dark")
    put(0, 0, 1, 4, "lib_stone_dark")
    put(4, 0, 5, 4, "lib_stone_dark")
    put(0, 4, 5, 5, "lib_stone")
    for k = 0, 4, 2 do
        put(k, 5, k + 1, 5.5, "lib_stone")
    end
    put(0, 5, 1, 6, "su_blue")
    put(4, 5, 5, 6, "su_blue")
    return l
end

local function boxes_of(b)
    if b.boxes then
        return b.boxes
    end
    if b.kind == "wall" then
        b.boxes = wall_boxes(b)
    elseif b.kind == "gate" then
        b.boxes = gate_boxes(b)
    else
        local def, l = B[b.kind], {}
        for _, q in def.plan() do
            local x0, z0, x1, z1 = turned(q, def.size, b.turn)
            table.insert(l, { b.x + x0, b.y + q[2], b.z + z0, b.x + x1, b.y + q[5], b.z + z1, q[7] })
        end
        b.boxes = l
    end
    return b.boxes
end

local function put_box(q, fill)
    land.box({ x = q[1], y = q[2], z = q[3] }, { x = q[4], y = q[5], z = q[6] }, fill)
end

-- As much of it stands as work was done.
local function raise(b)
    local l = boxes_of(b)
    local n = if b.done then #l else math.floor(b.prog * #l)
    while b.up < n do
        b.up += 1
        put_box(l[b.up], l[b.up][7])
    end
end

local function bars(b, shut)
    if b.shut == shut then
        return
    end
    b.shut = shut
    walk.changed()
    for k = 1, 3 do
        local lo = if b.turn == 0 then { x = b.x + k + 0.25, y = b.y, z = b.z + 0.25 } else { x = b.x + 0.25, y = b.y, z = b.z + k + 0.25 }
        land.box(lo, { x = lo.x + 0.5, y = b.y + 4, z = lo.z + 0.5 }, if shut then "lib_wood_dark" else nil)
    end
    sound.at(if shut then "door_shut" else "door_creak", middle_of(b), 0.25)
end

-- What stands for itself in a finished building.
local function furnish(t, b)
    if b.kind == "center" then
        local m = middle_of(b)
        if b.table_id and game.entity(b.table_id) then
            game.remove(b.table_id)
        end
        b.table_id = game.spawn({ kind = "war_table", name = "Map table", pos = m, yaw = if b.turn % 2 == 0 then 0 else 90, model = "war_table", size = { x = 2, y = 1.1, z = 2 }, props = { owner = t.p } })
        b.flag = game.spawn({ kind = "flag", pos = { x = m.x, y = b.y + 11, z = m.z }, yaw = 45, model = "town_flag" })
    end
end

local function site(b)
    local s = B[b.kind].size
    -- fell whole trees, then make it level: earth below, air above
    for dx = -1, s, 2 do
        for dz = -1, s, 2 do
            local x, z = b.x + dx + 0.5, b.z + dz + 0.5
            local hit = game.raycast({ x = x, y = b.y + 22, z = z }, { x = 0, y = -1, z = 0 }, 30)
            if hit and string.find(hit.material, "lea") then
                local tree = nodes.tree(x, b.y, z)
                if tree and tree.x > b.x - 2 and tree.x < b.x + s + 2 and tree.z > b.z - 2 and tree.z < b.z + s + 2 then
                    nodes.forget_tree(tree)
                    nodes.clear_tree(math.floor(tree.x), tree.y, math.floor(tree.z), tree.top, tree.wide)
                end
            end
        end
    end
    land.box({ x = b.x - 1, y = b.y, z = b.z - 1 }, { x = b.x + s + 1, y = b.y + B[b.kind].tall, z = b.z + s + 1 }, nil)
    land.box({ x = b.x, y = b.y - 6, z = b.z }, { x = b.x + s, y = b.y - 1, z = b.z + s }, "dirt")
    land.box({ x = b.x, y = b.y - 1, z = b.z }, { x = b.x + s, y = b.y, z = b.z + s }, "dirt")
end

local function finish(t, b)
    b.done, b.prog = true, 1
    raise(b)
    furnish(t, b)
    t.dirty = true
end

local function wreck(t, b)
    claim(b, false)
    walk.changed()
    local i = table.find(t.builds, b)
    if i then
        table.remove(t.builds, i)
    end
    b.gone = true
    if b.len then
        for k, c in cells_of(b) do
            local y = b.ys and b.ys[k] or b.y
            land.box({ x = c[1], y = y, z = c[2] }, { x = c[1] + 1, y = y + 7, z = c[2] + 1 }, nil)
        end
    else
        local s = B[b.kind].size
        land.box({ x = b.x - 1, y = b.y, z = b.z - 1 }, { x = b.x + s + 1, y = b.y + B[b.kind].tall, z = b.z + s + 1 }, nil)
        land.box({ x = b.x, y = b.y - 1, z = b.z }, { x = b.x + s, y = b.y, z = b.z + s }, "dirt")
    end
    for _, id in { b.table_id or 0, b.flag or 0 } do
        if id ~= 0 and game.entity(id) then
            game.remove(id)
        end
    end
    t.dirty = true
end

---------------------------------------------------------------- putting buildings down

local function new_build(t, kind, x, y, z, turn, len)
    local b = { kind = kind, x = x, y = y, z = z, turn = turn, len = len, prog = 0, up = 0, queue = {}, left = 0, t = t }
    b.max = B[kind].hp * (if kind == "wall" then len else 1)
    b.hp = b.max
    if kind == "wall" then
        b.ys = {}
        for k, c in cells_of(b) do
            b.ys[k] = nodes.ground(c[1] + 0.5, c[2] + 0.5) or y
        end
    end
    table.insert(t.builds, b)
    claim(b, true)
    walk.changed()
    t.dirty = true
    return b
end

-- Room for a square building with its middle here? Returns the corner, or nil
-- and why not.
local function room_for(kind, x, z)
    local s = B[kind].size
    local x0, z0 = math.floor(x - s / 2 + 0.5), math.floor(z - s / 2 + 0.5)
    local low, high, sum, n = math.huge, -math.huge, 0, 0
    for dx = -1, s do
        for dz = -1, s do
            if used[(x0 + dx) .. "," .. (z0 + dz)] then
                return nil, "Too close to another building"
            end
            if (dx + dz) % 2 == 0 and dx >= 0 and dz >= 0 and dx < s and dz < s then
                local y = nodes.ground(x0 + dx + 0.5, z0 + dz + 0.5)
                if not y or y < 1 then
                    return nil, "Not on water"
                end
                low, high, sum, n = math.min(low, y), math.max(high, y), sum + y, n + 1
            end
        end
    end
    if high - low > (if kind == "center" then 5 else 4) then
        return nil, "The ground is too steep here"
    end
    -- (trees are cleared by the builders)
    for _, node in nodes.list do
        if not node.gone and node.res ~= "wood" and math.abs(node.x - x) < s / 2 + 3 and math.abs(node.z - z) < s / 2 + 3 then
            for _, c in node.cells do
                if c[1] >= x0 - 1 and c[1] <= x0 + s and c[3] >= z0 - 1 and c[3] <= z0 + s then
                    return nil, "Do not build on " .. (if node.res == "food" then "berry bushes" else node.res)
                end
            end
        end
    end
    local y = math.round(sum / n)
    if host.avoid(x, z, s / 2) then
        return nil, "Old stones stand here: choose another place"
    end
    for dx = 0, s - 1 do
        for dz = 0, s - 1 do
            for dy = -1, 4 do
                local thing = land.thing(x0 + dx, y + dy, z0 + dz)
                if thing and thing.owner then
                    return nil, "Something you built is in the way"
                end
            end
        end
    end
    return { x = x0, y = y, z = z0 }
end

local function turn_to(from, to)
    local dx, dz = to.x - from.x, to.z - from.z
    if math.abs(dx) > math.abs(dz) then
        return if dx > 0 then 3 else 1
    end
    return if dz > 0 then 0 else 2
end

-- Which villagers come to build when nobody was told to.
local function send_builders(t, b, who)
    local n = 0
    for _, u in who or {} do
        if u.kind == "villager" then
            T.order(t, u, { type = "build", b = b })
            n += 1
        end
    end
    if n == 0 then
        local best, at
        for _, u in t.units do
            local e = u.kind == "villager" and game.entity(u.id)
            if e and u.job.type ~= "build" then
                local d = kit.dist(e.pos, middle_of(b)) + (if u.job.type == "idle" then 0 else 60)
                if not best or d < best then
                    best, at = d, u
                end
            end
        end
        if at then
            T.order(t, at, { type = "build", b = b })
            n = 1
        end
    end
    return n
end

-- Lay a building down at a point on the ground. Returns it, or nil and why not.
function T.build(t, kind, pos, who)
    local def = B[kind]
    local why = lacks(t, def.cost) or (#t.builds > 170 and "The town is as big as it can be")
    if why then
        return nil, why
    end
    if kind == "gate" then
        return T.gate(t, pos, who)
    end
    local at, no = room_for(kind, pos.x, pos.z)
    if not at then
        return nil, no
    end
    pay(t, def.cost)
    local home = t.builds[1]
    local turn = turn_to({ x = at.x + def.size / 2, z = at.z + def.size / 2 }, if home then middle_of(home) else pos)
    local b = new_build(t, kind, at.x, at.y, at.z, turn)
    site(b)
    sound.at("build", middle_of(b), 0.3, "planks")
    send_builders(t, b, who)
    return b
end

local function clear_for_line(x, z)
    local b = used[x .. "," .. z]
    return not b and not host.avoid(x + 0.5, z + 0.5, 0)
end

-- The straight runs of cells from a to b: first along the longer way.
local function runs(a, b)
    local ax, az, bx, bz = math.floor(a.x), math.floor(a.z), math.floor(b.x), math.floor(b.z)
    local list = {}
    local function add(x, z)
        if clear_for_line(x, z) then
            table.insert(list, { x, z })
        end
    end
    local sx, sz = if bx >= ax then 1 else -1, if bz >= az then 1 else -1
    if math.abs(bx - ax) >= math.abs(bz - az) then
        for x = ax, bx, sx do
            add(x, az)
        end
        for z = az + sz, bz, sz do
            if bz ~= az then
                add(bx, z)
            end
        end
    else
        for z = az, bz, sz do
            add(ax, z)
        end
        for x = ax + sx, bx, sx do
            if bx ~= ax then
                add(x, bz)
            end
        end
    end
    return list
end

-- A wall from one place to another, in pieces of at most 6 m.
function T.wall(t, a, b, who)
    local list = {}
    for _, c in runs(a, b) do
        local y = nodes.ground(c[1] + 0.5, c[2] + 0.5)
        if y and y >= 0 then
            table.insert(list, { c[1], c[2], y })
        end
    end
    if #t.builds + #list // 4 > 170 then
        return nil, "The town has all the walls it can hold"
    elseif #list == 0 then
        return nil, "No room for a wall there"
    elseif #list > 60 then
        return nil, "Too long: at most 60 m at once"
    end
    local why = lacks(t, B.wall.cost, #list)
    if why then
        return nil, why
    end
    pay(t, B.wall.cost, #list)
    local first
    local i = 1
    while i <= #list do
        local c, n = list[i], 1
        local nxt = list[i + 1]
        local dx, dz = if nxt then nxt[1] - c[1] else 1, if nxt then nxt[2] - c[2] else 0
        if math.abs(dx) + math.abs(dz) ~= 1 then
            dx, dz = 1, 0
        end
        while n < 6 and list[i + n] and list[i + n][1] == c[1] + dx * n and list[i + n][2] == c[2] + dz * n do
            n += 1
        end
        local last = list[i + n - 1]
        local x, z = math.min(c[1], last[1]), math.min(c[2], last[2])
        local tree = nodes.tree(c[1] + 0.5, c[3], c[2] + 0.5)
        if tree and math.abs(tree.x - c[1] - 0.5) < 1.5 and math.abs(tree.z - c[2] - 0.5) < 1.5 then
            nodes.forget_tree(tree)
            nodes.clear_tree(math.floor(tree.x), tree.y, math.floor(tree.z), tree.top, tree.wide)
        end
        local piece = new_build(t, "wall", x, c[3], z, if dx ~= 0 then 0 else 1, n)
        first = first or piece
        i += n
    end
    send_builders(t, first, who)
    return first
end

-- Where a gate for this point goes: { x, z, y, turn, olds }, or nil and why not.
local function gate_spot(t, pos)
    local over = T.building_at(pos.x, pos.z)
    if not over then
        -- close to a wall: in it
        local near
        for dx = -3, 3 do
            for dz = -3, 3 do
                local b, d = T.building_at(pos.x + dx, pos.z + dz), dx * dx + dz * dz
                if b and b.kind == "wall" and (not near or d < near) then
                    near, over = d, b
                end
            end
        end
        if over then
            -- slide along it to where it has room
            pos = { x = if over.turn == 0 then pos.x else over.x + 0.5, y = pos.y, z = if over.turn == 0 then over.z + 0.5 else pos.z }
        end
    end
    if over and over.kind ~= "wall" then
        return nil, "Too close to another building"
    end
    local turn = over and over.turn
    if not turn then
        turn = 0
        local home = t.builds[1]
        if home then
            local m = middle_of(home)
            turn = if math.abs(m.x - pos.x) > math.abs(m.z - pos.z) then 1 else 0
        end
    end
    local x, z = math.floor(pos.x), math.floor(pos.z)
    if turn == 0 then
        x -= 2
        if over then
            z = over.z
        end
    else
        z -= 2
        if over then
            x = over.x
        end
    end
    local low, high = math.huge, -math.huge
    local olds = {}
    for k = 0, 4 do
        local cx, cz = x + (if turn == 0 then k else 0), z + (if turn == 0 then 0 else k)
        local b = used[cx .. "," .. cz]
        local y = nil
        if b and b.kind ~= "wall" then
            return nil, "Too close to another building"
        elseif b then
            olds[b] = true
            y = b.ys[(if b.turn == 0 then cx - b.x else cz - b.z) + 1]
        elseif host.avoid(cx, cz, 0) then
            return nil, "Old stones stand here: choose another place"
        else
            y = nodes.ground(cx + 0.5, cz + 0.5)
        end
        if not y or y < 1 then
            return nil, "Not on water"
        end
        low, high = math.min(low, y), math.max(high, y)
    end
    if high - low > 2 then
        return nil, "The ground is too steep here"
    end
    return { x = x, z = z, y = low, turn = turn, olds = olds }
end

-- A gate where a wall is (it takes the wall's place), or on open ground.
function T.gate(t, pos, who)
    local at, no = gate_spot(t, pos)
    if not at then
        return nil, no
    end
    local x, z, low, turn, olds = at.x, at.z, at.y, at.turn, at.olds
    pay(t, B.gate.cost)
    for old in olds do
        -- what is left of the old wall on both sides
        local rest = {}
        for k, c in cells_of(old) do
            local inside = if turn == 0 then c[1] >= x and c[1] <= x + 4 and c[2] == z else c[2] >= z and c[2] <= z + 4 and c[1] == x
            if not inside then
                local last = rest[#rest]
                if last and last.k + last.n == k then
                    last.n += 1
                else
                    table.insert(rest, { k = k, n = 1, x = c[1], z = c[2], y = old.ys[k] })
                end
            end
        end
        local done, ys = old.done, old.ys
        wreck(t, old)
        for _, r in rest do
            local piece = new_build(t, "wall", r.x, r.y, r.z, old.turn, r.n)
            piece.ys = table.move(ys, r.k, r.k + r.n - 1, 1, {})
            if done then
                finish(t, piece)
            end
        end
    end
    local b = new_build(t, "gate", x, low, z, turn, 5)
    for k = 0, 4 do
        local cx, cz = x + (if turn == 0 then k else 0), z + (if turn == 0 then 0 else k)
        land.box({ x = cx, y = low, z = cz }, { x = cx + 1, y = low + 7, z = cz + 1 }, nil)
        -- the way through, level on both sides
        for _, d in { -1, 1 } do
            local sx, sz = cx + (if turn == 0 then 0 else d), cz + (if turn == 0 then d else 0)
            if k > 0 and k < 4 and not used[sx .. "," .. sz] then
                land.box({ x = sx, y = low, z = sz }, { x = sx + 1, y = low + 4, z = sz + 1 }, nil)
            end
        end
    end
    send_builders(t, b, who)
    return b
end

-- What a building would take up if it were put here: { x0, z0, x1, z1, y, tall },
-- and why it may not stand there (nil: it may). For the outline under the mouse.
function T.outline(t, kind, pos)
    local why = lacks(t, B[kind].cost)
    if kind == "gate" then
        local at, no = gate_spot(t, pos)
        if at then
            return { at.x, at.z, at.x + (if at.turn == 0 then 5 else 1), at.z + (if at.turn == 0 then 1 else 5), at.y, 5 }, why
        end
        local x, z = math.floor(pos.x), math.floor(pos.z)
        return { x - 2, z, x + 3, z + 1, pos.y, 5 }, no
    end
    local s = B[kind].size
    local at, no = room_for(kind, pos.x, pos.z)
    local x, z = math.floor(pos.x - s / 2 + 0.5), math.floor(pos.z - s / 2 + 0.5)
    return { x, z, x + s, z + s, if at then at.y else pos.y, if B[kind].flat then 1 else B[kind].tall - 2 }, no or why
end

-- The same for a wall between two points: its straight runs, how long it is, and why not.
function T.wall_outline(t, a, b)
    local list = runs(a, b)
    local out, last = {}, nil
    for _, c in list do
        local y = nodes.ground(c[1] + 0.5, c[2] + 0.5)
        if y and y >= 0 then
            if last and y == last[5] and ((c[2] == last[2] and last[4] - last[2] == 1 and (c[1] == last[3] or c[1] == last[1] - 1)) or (c[1] == last[1] and last[3] - last[1] == 1 and (c[2] == last[4] or c[2] == last[2] - 1))) then
                last[1], last[2] = math.min(last[1], c[1]), math.min(last[2], c[2])
                last[3], last[4] = math.max(last[3], c[1] + 1), math.max(last[4], c[2] + 1)
            else
                last = { c[1], c[2], c[1] + 1, c[2] + 1, y, 3 }
                table.insert(out, last)
            end
        end
    end
    local why = if #list == 0 then "No room for a wall there" elseif #list > 60 then "Too long: at most 60 m at once" else lacks(t, B.wall.cost, #list)
    return out, #list, why
end

-- Take a building down. What was not begun is paid back.
function T.raze(t, b)
    if b.kind == "center" then
        return "The town center stays"
    end
    if b.prog == 0 then
        for k, n in B[b.kind].cost do
            t.stock[k] += math.ceil(n * (b.len and b.kind == "wall" and b.len or 1))
        end
    end
    for _, kind in b.queue do
        for k, n in U[kind].cost do
            t.stock[k] += n
        end
    end
    sound.at("rock_break", middle_of(b), 0.2)
    game.effect("poof", middle_of(b))
    wreck(t, b)
    return nil
end

---------------------------------------------------------------- where people can walk

walk.setup(function(x, z)
    local b = used[x .. "," .. z]
    if not b then
        return nil
    elseif b.kind == "farm" then
        return b.y
    elseif b.kind == "gate" then
        local k = if b.turn == 0 then x - b.x else z - b.z
        return if k > 0 and k < 4 and not b.shut then b.y else false
    elseif b.len and b.prog == 0 then
        return nil
    end
    return false
end)

---------------------------------------------------------------- people

local function add_unit(t, kind, pos, hp)
    local def = U[kind]
    local id = game.spawn({ kind = "town", name = def.name, pos = { x = pos.x, y = pos.y + 0.05, z = pos.z }, rig = "town_" .. kind, script = "townsman", props = { role = kind, owner = t.p, max_hp = def.hp, hp = hp or def.hp } })
    t.count = (t.count or 0) + 1
    local u = { id = id, n = t.count, kind = kind, def = def, t = t, job = { type = "idle" }, carry = nil, wait = 0, next_hit = 0, lost = 0 }
    table.insert(t.units, u)
    t.by_id[id] = u
    if def.soldier then
        foes_of.arm(id, if kind == "archer" then "bow" else "sword")
    end
    return u
end

-- (move with `now`: soldiers go without stopping to fight)
-- order: { type = "move" | "gather" | "farm" | "build" | "attack" | "follow" | "idle", ... }
function T.order(t, u, job)
    if u.job.type == "gather" or u.job.type == "farm" then
        u.before = u.job
    end
    u.job, u.seek, u.back, u.lost = job, nil, nil, 0
    if job.type == "move" then
        u.post = job.pos
    elseif job.type == "idle" then
        local e = game.entity(u.id)
        u.post = e and e.pos
    end
    walk.halt(u)
    t.dirty = true
end

-- Each kind of work has its own clip in assets/rigs/town_villager.toml (from
-- assets/motions/town_villager/*.kata) and its own tool: how long one swing
-- lasts, when it lands, and how the tool sits in the hand. Change these when
-- a clip changes.
local TURN = { 180, -75, -180 }
local WORK = {
    chop = { swing = 1.2, blow = 0.66, tool = "tl_axe", offset = { x = 0.079, y = -0.038, z = -0.004 } },
    mine = { swing = 1.3, blow = 0.7, tool = "tl_pick", offset = { x = 0.069, y = -0.036, z = -0.004 } },
    hoe = { swing = 1.6, blow = 0.7, tool = "tl_hoe", offset = { x = 0.084, y = -0.039, z = -0.004 } },
    hammer = { swing = 0.8, blow = 0.42, tool = "tl_hammer", offset = { x = 0.089, y = -0.041, z = -0.004 } },
    gather = { swing = 1.5, blow = 0.55, tool = "tl_basket", part = "hand_l" },
}
local DUST = { chop = "bark", mine = "stone", hoe = "dirt", hammer = "planks" }
local DOES = { wood = "chop", stone = "mine", gold = "mine", food = "gather" }

-- The clip for what a villager is set to do.
local function doing(u)
    local job = u.job
    return if job.type == "gather" then DOES[job.res] elseif job.type == "farm" then "hoe" elseif job.type == "build" then "hammer" else nil
end

-- The tool in the hand and the load on the back: put on only when they change.
local function carry_gear(u)
    if u.def.soldier or not game.entity(u.id) then
        return
    end
    local w = WORK[doing(u) or ""]
    local tool = w and w.tool
    if u.tool ~= tool then
        if u.tool then
            game.detach(u.id, u.tool_part)
        end
        u.tool, u.tool_part = tool, w and (w.part or "hand_r")
        if tool then
            game.attach(u.id, u.tool_part, tool, { offset = w.offset, turn = if w.offset then TURN else nil })
        end
    end
    local load = u.carry and u.carry.n >= 3 and u.carry.res or nil
    if u.load ~= load then
        u.load = load
        if load then
            game.attach(u.id, "chest", "ld_" .. load, { offset = { x = -0.27, y = 0.14, z = 0 } })
        else
            game.detach(u.id, "chest")
        end
    end
end
-- Players see others move this much late (the engine smooths them), but hear a
-- sound at once: the sound of a blow waits as long.
local SEEN_LATE = 0.1

local function clip(u, name)
    if u.clip ~= name then
        u.clip = name
        u.beat = if WORK[name] then game.time() + WORK[name].blow else nil
        pcall(game.play, u.id, name)
    end
end

local function face(u, e, to)
    walk.face(u, to)
end

-- Walk to within `near` metres of a place. True once there.
local function go(u, e, pos, near, run)
    local how = walk.go(u, e, pos, near, if run then 5.6 else 4.2)
    if how == "there" then
        u.lost = 0
        return true
    elseif how == "walking" then
        clip(u, if run then "run" else "walk")
        u.lost = 0
    else
        clip(u, nil)
        -- No way there for a while: help them over whatever is in between.
        u.lost += 1
        if u.lost > 35 and kit.dist(e.pos, pos) < 70 then
            u.lost = 0
            for k = 0, 11 do
                local a, d = k * 0.785, if k < 8 then near * 0.8 else near + 1.5
                local x, z = pos.x + math.cos(a) * d, pos.z + math.sin(a) * d
                local y = walk.height(math.floor(x), math.floor(z))
                if y and math.abs(y - pos.y) < 3 then
                    game.effect("poof", e.pos)
                    walk.place(u, { x = x, y = y + 0.02, z = z })
                    break
                end
            end
        end
    end
    return false
end

-- The i-th place round a point, so that a group does not stand in one spot.
function T.spread(pos, i)
    local r, a = 1.1 * math.sqrt(i - 0.5), i * 2.39996
    local x, z = math.floor(pos.x + math.cos(a) * r) + 0.5, math.floor(pos.z + math.sin(a) * r) + 0.5
    local y = walk.height(math.floor(x), math.floor(z))
    return if y and math.abs(y - pos.y) < 3 then { x = x, y = y, z = z } else pos
end

-- Places for a group of n sent to a point: rows across the way they come
-- (dx, dz: that way, length 1), the front row first.
function T.formation(pos, n, dx, dz)
    local wide, out = math.ceil(math.sqrt(n * 1.7)), {}
    for i = 1, n do
        local row = (i - 1) // wide
        local in_row = math.min(wide, n - row * wide)
        local side, back = ((i - 1) % wide - (in_row - 1) / 2) * 1.5, row * 1.5
        local x, z = pos.x - dz * side - dx * back, pos.z + dx * side - dz * back
        local y = walk.height(math.floor(x), math.floor(z))
        out[i] = if y and math.abs(y - pos.y) < 3 then { x = x, y = y, z = z } else T.spread(pos, i)
    end
    return out
end

-- A place to stand beside a node, each one another.
local function beside(u, node)
    if u.spot and u.spot_of == node then
        return u.spot
    end
    u.spot_of = node
    for k = 0, 9 do
        local a = u.n * 2.4 + k * 0.63
        local r = if node.tree then 1.3 else 2
        local x, z = node.x + math.cos(a) * r, node.z + math.sin(a) * r
        local y = walk.height(math.floor(x), math.floor(z))
        if y and math.abs(y - node.y) <= 1.1 then
            u.spot = { x = x, y = y, z = z }
            return u.spot
        end
    end
    u.spot = { x = node.x + 1.3, y = node.y, z = node.z }
    return u.spot
end

local function nearest_store(t, pos)
    local best, at
    for _, b in t.builds do
        if b.done and B[b.kind].store then
            local d = kit.dist(door_of(b), pos)
            if not best or d < best then
                best, at = d, b
            end
        end
    end
    return at
end

-- Where to stand beside a building: the open cell round it nearest to someone.
function edge_of(b, pos, n)
    local x0, z0, x1, z1 = b.x, b.z, b.x, b.z
    if b.len then
        x1, z1 = x0 + (if b.turn == 0 then b.len - 1 else 0), z0 + (if b.turn == 0 then 0 else b.len - 1)
    else
        x1, z1 = x0 + B[b.kind].size - 1, z0 + B[b.kind].size - 1
    end
    if n then
        -- builders spread along the sides
        local a = n * 2.4
        pos = { x = pos.x + math.cos(a) * 2.5, y = pos.y, z = pos.z + math.sin(a) * 2.5 }
    end
    local best, at
    for x = x0 - 1, x1 + 1 do
        for z = z0 - 1, z1 + 1 do
            if x < x0 or x > x1 or z < z0 or z > z1 then
                local y = walk.height(x, z)
                if y and math.abs(y - b.y) <= 4 then
                    local d = (x + 0.5 - pos.x) ^ 2 + (z + 0.5 - pos.z) ^ 2
                    if not best or d < best then
                        best, at = d, { x = x + 0.5, y = y, z = z + 0.5 }
                    end
                end
            end
        end
    end
    return at or { x = x0 - 0.5, y = b.y, z = z0 - 0.5 }
end
T.edge_of = edge_of

-- What a tool sounds like when it lands: sound, material, volume.
local SOUND = {
    wood = { "dig", "bark", 0.13 }, stone = { "dig", "rock", 0.11 }, gold = { "dig", "rock", 0.11 }, food = { "dig", "grass", 0.12 },
    farm = { "dig", "dirt", 0.1 }, build = { "build", "planks", 0.15 },
}

-- Bring what is carried to the nearest store. True when the hands are empty.
local function deliver(t, u, e)
    if not u.carry or u.carry.n <= 0 then
        u.carry = nil
        return true
    end
    local store = nearest_store(t, e.pos)
    if not store then
        return false
    end
    if u.back ~= store then
        u.back = store
        local d, f = door_of(store, 1.4), FRONT[store.turn]
        local side = (u.n % 5 - 2) * 0.6
        u.drop = { x = d.x + f[2] * side, y = d.y, z = d.z + f[1] * side }
    end
    if go(u, e, u.drop, 1.3) then
        local c = u.carry
        t.stock[c.res] += c.n
        t.got[c.res] = (t.got[c.res] or 0) + c.n
        game.float_text({ x = e.pos.x, y = e.pos.y + 2, z = e.pos.z }, "+" .. c.n .. " " .. c.res, { color = TINT[c.res], height = 0, size = 24, player = t.p })
        u.carry, u.back = nil, nil
        t.dirty = true
        return true
    end
    return false
end

local LOAD = 10
local BETWEEN = { wood = 0.75, stone = 0.8, gold = 0.9, food = 0.7 }

local work = {}

function work.idle(t, u, e)
    if u.carry and u.carry.n > 0 then
        deliver(t, u, e)
        return
    end
    clip(u, nil)
    for _, o in t.units do
        if o.n < u.n and o.job.type == "idle" then
            local q = game.entity(o.id)
            if q and math.abs(q.pos.x - e.pos.x) < 0.6 and math.abs(q.pos.z - e.pos.z) < 0.6 then
                -- not in one another's place
                T.order(t, u, { type = "move", pos = T.spread(e.pos, u.n % 9 + 2) })
                return
            end
        end
    end
end

function work.move(t, u, e)
    if go(u, e, u.job.pos, 0.9, true) then
        T.order(t, u, { type = "idle" })
    end
end

function work.gather(t, u, e, now)
    local job = u.job
    if u.carry and (u.carry.res ~= job.res or u.carry.n >= LOAD) then
        u.full = true
    end
    if u.full then
        if deliver(t, u, e) then
            u.full = nil
        end
        return
    end
    local node = job.node
    if not node or node.gone then
        -- the next one like it, near where the last one was
        local from = job.at or e.pos
        if job.res == "wood" then
            u.seek = u.seek or {}
            job.node = nodes.seek(u.seek, from.x, from.y, from.z)
        else
            job.node = nodes.nearest(job.res, from.x, from.z, 55)
        end
        if job.node then
            u.seek = nil
        elseif job.res ~= "wood" or u.seek.over then
            u.seek = nil
            if not deliver(t, u, e) then
                return
            end
            host.note(t.p, "No more " .. job.res .. " near here: a villager is waiting")
            T.order(t, u, { type = "idle" })
        end
        return
    end
    job.at = { x = node.x, y = node.y, z = node.z }
    if go(u, e, beside(u, node), 1) then
        if u.clip ~= doing(u) then
            face(u, e, node)
            clip(u, doing(u))
            u.wait = now + BETWEEN[job.res]
        elseif now >= u.wait then
            u.wait = now + BETWEEN[job.res]
            local n, last = nodes.take(t.p, node, 1)
            u.carry = u.carry or { res = job.res, n = 0 }
            u.carry.n += n
            if last and node.tree then
                t.felled[math.floor(node.x) .. "," .. math.floor(node.z)] = { math.floor(node.x), math.floor(node.z), node.y, node.top - node.y, node.wide }
                table.insert(t.fell_order, math.floor(node.x) .. "," .. math.floor(node.z))
            end
        end
    end
end

function work.farm(t, u, e, now)
    local b = u.job.b
    if u.carry and (u.carry.res ~= "food" or u.carry.n >= LOAD) then
        u.full = true
    end
    if u.full then
        if deliver(t, u, e) then
            u.full = nil
        end
        return
    end
    if b.gone then
        T.order(t, u, { type = "gather", res = "food", at = e.pos })
        return
    end
    local k = u.n % 4
    local at = { x = b.x + (if k % 2 == 0 then 2.5 else 4.5), y = b.y, z = b.z + (if k < 2 then 2 else 5) }
    if go(u, e, at, 0.9) then
        if u.clip ~= doing(u) then
            face(u, e, middle_of(b))
            clip(u, doing(u))
            u.wait = now + 1
        elseif now >= u.wait then
            u.wait = now + 1
            u.carry = u.carry or { res = "food", n = 0 }
            u.carry.n += 1
        end
    end
end

-- After building: the next thing to build, then work that fits, then the old job.
local function next_job(t, u, b)
    local e = game.entity(u.id)
    local best, at
    for _, o in t.builds do
        if not o.done then
            local d = kit.dist(middle_of(o), e.pos)
            if d < 45 and (not best or d < best) then
                best, at = d, o
            end
        end
    end
    if at then
        T.order(t, u, { type = "build", b = at })
    elseif b.kind == "farm" then
        T.order(t, u, { type = "farm", b = b })
    elseif u.before and not (u.before.b and u.before.b.gone) then
        T.order(t, u, u.before)
    elseif b.kind == "store" or b.kind == "center" then
        T.order(t, u, { type = "gather", res = "wood", at = middle_of(b) })
    else
        T.order(t, u, { type = "idle" })
    end
end

function work.build(t, u, e, now)
    local b = u.job.b
    if b.gone or (b.done and b.hp >= b.max) then
        next_job(t, u, b)
        return
    end
    if not u.job.at or u.job.of ~= b then
        u.job.at, u.job.of = edge_of(b, e.pos, u.n), b
    end
    if go(u, e, u.job.at, 1.6) then
        if u.clip ~= doing(u) then
            face(u, e, middle_of(b))
            clip(u, doing(u))
            u.wait = now
        end
        local dt = math.min(0.5, now - (u.worked or now))
        local def = B[b.kind]
        local all = def.work * (if b.kind == "wall" then b.len else 1)
        if not b.done then
            b.prog = math.min(1, b.prog + dt / all)
            raise(b)
            if b.prog >= 1 then
                finish(t, b)
                sound.at("build", middle_of(b), 0.4, "planks")
                if b.kind ~= "wall" then
                    host.note(t.p, def.name .. " is ready")
                    game.track("built_" .. b.kind, t.p)
                end
            end
        else
            b.hp = math.min(b.max, b.hp + dt * b.max / math.max(all, 10))
        end
        u.worked = now
    else
        u.worked = now
    end
end

function work.follow(t, u, e)
    local o = game.entity(u.job.who)
    if not o then
        T.order(t, u, { type = "idle" })
        return
    end
    if T.above and T.above(u.job.who) then
        clip(u, nil)
        return -- they are at the table: wait where they left
    end
    if kit.dist(o.pos, e.pos) > 45 then
        walk.place(u, { x = o.pos.x + (u.n % 3 - 1), y = o.pos.y + 0.1, z = o.pos.z + 1 })
        return
    end
    local a = u.n * 2.4
    go(u, e, { x = o.pos.x + math.cos(a) * 2.4, y = o.pos.y, z = o.pos.z + math.sin(a) * 2.4 }, 2.2, true)
end

function work.attack(t, u, e)
    -- (fighting comes first, below; nothing left to fight)
    T.order(t, u, { type = "idle" })
end

---------------------------------------------------------------- fighting

local foes = {} -- everyone to fight, looked up a few times a second

local function fight(t, u, e, now)
    local def = u.def
    local target
    if u.job.type == "attack" then
        target = foes[u.job.id]
        if not target then
            return false
        end
    else
        local post = if u.job.type == "idle" and u.post then u.post else e.pos
        local best
        for id, f in foes do
            local d = kit.dist(f.pos, e.pos)
            if d < def.sight and kit.dist(f.pos, post) < def.sight + 6 and (not best or d < best) then
                best, target = d, f
            end
        end
        if not target then
            return false
        end
    end
    target = game.entity(target.id)
    if not target then
        return false
    end
    local d = kit.dist(target.pos, e.pos)
    if d <= def.range and (def.range < 4 or game.can_see(u.id, target.id)) then
        if u.way then
            walk.halt(u)
        end
        if now >= u.next_hit then
            u.next_hit = now + def.every
            face(u, e, target.pos)
            u.clip = "fight"
            pcall(game.play, u.id, if def.range > 4 then "shoot" else "attack", { once = true, fade = 0.08 })
            if def.range > 4 then
                local from = { x = e.pos.x, y = e.pos.y + 1.4, z = e.pos.z }
                game.shoot({ from = from, dir = { x = target.pos.x - from.x, y = target.pos.y + 0.8 - from.y + d * 0.04, z = target.pos.z - from.z }, speed = 28, gravity = 5, owner = u.id, damage = 0, model = "p_arrow", sound = "" })
                sound.at("bow_shot", e.pos, 0.18)
                local id = target.id
                game.after(d / 28, function()
                    if game.entity(id) then
                        game.damage(id, def.damage, u.id)
                    end
                end)
            else
                local id = target.id
                game.after(0.2, function() -- when the blade gets there
                    local o = game.entity(id)
                    if o and game.entity(u.id) then
                        game.effect("hit", { x = o.pos.x, y = o.pos.y + 0.9, z = o.pos.z })
                        sound.at("sword_hit", o.pos, 0.16)
                        game.damage(id, def.damage, u.id)
                    end
                end)
            end
        end
    else
        go(u, e, target.pos, math.max(1.2, def.range - 1), true)
    end
    return true
end

-- A villager with a foe at their heels runs home.
local function flee(t, u, e, now)
    if (u.scared or 0) < now then
        local near
        for _, f in foes do
            if kit.dist(f.pos, e.pos) < 6 then
                near = true
                break
            end
        end
        if not near then
            return false
        end
        u.scared = now + 5
    end
    local home = t.builds[1]
    local d = door_of(home, 1.2)
    if not go(u, e, d, 1.5, true) then
        return true
    end
    clip(u, nil)
    return true
end

local function think(t, u, now)
    local e = game.entity(u.id)
    if not e then
        return
    end
    if u.def.soldier then
        if not (u.job.type == "move" and u.job.now) and fight(t, u, e, now) then
            return
        end
        if u.job.type == "idle" and u.post and kit.dist(u.post, e.pos) > 4 then
            go(u, e, u.post, 1.5) -- back to where they stood
            return
        end
    elseif flee(t, u, e, now) then
        return
    end
    if u.clip == "fight" then
        clip(u, nil)
    end
    work[u.job.type](t, u, e, now)
    carry_gear(u)
end

-- Can the player hear this (a town works on when they are far off)?
function T.heard(t, pos)
    local e = game.entity(t.p)
    return e ~= nil and kit.dist(e.pos, pos) < 45
end

-- The tool of `u` lands: its sound. With many at work each is heard only every
-- few swings, and never two at the same moment: a murmur, not a machine.
local function strike(t, u, now)
    local w = WORK[u.clip]
    if not w then
        u.beat = nil
        return
    end
    u.beat += w.swing
    if u.clip ~= "gather" and game.entity(u.id) and T.heard(t, game.entity(u.id).pos) then
        -- chips fly where the tool lands
        local at, way = game.entity(u.id).pos, math.rad(game.entity(u.id).yaw)
        local low = u.clip == "hoe"
        game.effect("dust", { x = at.x + math.cos(way) * 0.95, y = at.y + (if low then 0.1 else 0.9), z = at.z + math.sin(way) * 0.95 }, { x = -math.cos(way), y = 0.6, z = -math.sin(way) }, DUST[u.clip])
    end
    u.swings = (u.swings or u.n) + 1
    local s = SOUND[if u.job.type == "gather" then u.job.res else u.job.type]
    if not s or u.swings % math.ceil((t.busy or 1) / 4) ~= 0 then
        return
    elseif now - (t.struck or 0) < 0.08 then
        u.swings -= 1 -- somebody else is heard right now: the next swing then
        return
    end
    local e = game.entity(u.id)
    if e and T.heard(t, e.pos) then
        t.struck = now
        -- (sent on its way now, so the last blow before walking off is heard too)
        game.after(SEEN_LATE, function()
            sound.at(s[1], e.pos, s[3] * (0.75 + math.random() * 0.4), s[2])
        end)
    end
end

local tick = 0
game.on("tick", function(dt)
    tick += 1
    local now = game.time()
    if tick % 8 == 0 and next(towns) then
        foes = {}
        for kind in combat.FOES do
            if kind ~= "dummy" then
                for _, id in game.entities(kind) do
                    foes[id] = game.entity(id)
                end
            end
        end
    end
    for _, t in towns do
        if not t.loading then
            local busy = 0
            for i, u in t.units do
                if (i + tick) % 6 == 0 then
                    think(t, u, now)
                end
                if u.beat then
                    busy += 1
                    if now + dt / 2 >= u.beat then
                        strike(t, u, now)
                    end
                end
            end
            t.busy = busy
            for _, b in t.builds do
                if b.kind == "center" and not b.done then
                    -- the first building goes up by itself, with everybody helping
                    b.prog = math.min(1, b.prog + dt / B.center.work)
                    raise(b)
                    if b.prog >= 1 then
                        finish(t, b)
                        sound.at("bell", middle_of(b), 0.3)
                        T.settled(t)
                    end
                elseif b.queue[1] then
                    b.left -= dt
                    if b.left <= 0 then
                        local kind = table.remove(b.queue, 1)
                        local u = add_unit(t, kind, door_of(b))
                        if b.queue[1] then
                            b.left = U[b.queue[1]].time
                        end
                        sound.at("door_creak", middle_of(b), 0.2)
                        game.track("hired_" .. kind, t.p)
                        local r = b.rally
                        if r then
                            T.order(t, u, if r.node and kind == "villager" and not r.node.gone then { type = "gather", res = r.node.res, node = r.node } else { type = "move", pos = r.pos })
                        else
                            T.order(t, u, { type = "move", pos = T.spread(door_of(b, 4), u.n % 12 + 1) })
                        end
                        t.dirty = true
                    end
                end
            end
        end
    end
end)

-- Hire or train. Returns why not, or nil.
function T.train(t, b, kind)
    if not b.done then
        return "It is not built yet"
    elseif #b.queue >= 5 then
        return "Five are waiting already"
    elseif T.heads(t) >= T.homes(t) then
        return if T.homes(t) >= MOST then "The town is full" else "No room: build a house"
    end
    local why = lacks(t, U[kind].cost)
    if why then
        return why
    end
    pay(t, U[kind].cost)
    table.insert(b.queue, kind)
    if #b.queue == 1 then
        b.left = U[kind].time
    end
    return nil
end

-- Someone was lost (from townsman.luau).
function T.lost(id)
    for _, t in towns do
        local u = t.by_id[id]
        if u then
            t.by_id[id] = nil
            table.remove(t.units, table.find(t.units, u))
            t.dirty = true
            return t, u
        end
    end
    return nil
end

kit.on("death", function(id)
    local t, u = T.lost(id)
    if t then
        local e = game.entity(id)
        if e then
            game.effect("poof", e.pos)
        end
        host.note(t.p, "You lost a " .. string.lower(u.def.name))
    end
end)

---------------------------------------------------------------- towers, gates, raiders at the walls

game.every(0.4, function()
    local now = game.time()
    for _, t in towns do
        for _, b in table.clone(t.builds) do
            if b.kind == "tower" and b.done and now >= (b.next or 0) then
                local m = middle_of(b)
                local from = { x = m.x, y = b.y + 8.2, z = m.z }
                local best, target
                for _, f in foes do
                    local d = kit.dist(f.pos, m)
                    if d < 22 and (not best or d < best) then
                        best, target = d, f
                    end
                end
                if target and game.entity(target.id) then
                    b.next = now + 1.2
                    game.shoot({ from = { x = from.x, y = from.y + 0.6, z = from.z }, dir = { x = target.pos.x - from.x, y = target.pos.y + 0.6 - from.y, z = target.pos.z - from.z }, speed = 32, gravity = 2, damage = 0, model = "p_arrow", sound = "" })
                    sound.at("bow_shot", from, 0.25)
                    game.after(best / 32, function()
                        if game.entity(target.id) then
                            game.damage(target.id, 10)
                        end
                    end)
                end
            elseif b.kind == "gate" and b.done then
                local m = middle_of(b)
                local danger = false
                for _, f in foes do
                    danger = danger or kit.dist(f.pos, m) < 10
                end
                if danger and not b.shut then
                    -- not on somebody's head
                    for _, u in t.units do
                        local e = game.entity(u.id)
                        if e and kit.dist(e.pos, m) < 2.5 then
                            danger = false
                        end
                    end
                    for _, q in kit.players() do
                        danger = danger and kit.dist(q.pos, m) > 2.5
                    end
                end
                bars(b, danger)
            end
        end
    end
end)

-- Raiders break a building down.
function T.hurt(b, n, pos)
    local t = b.t
    b.hp -= n
    sound.at("dig", pos, 0.25, "rock")
    game.effect("earth_hit", { x = pos.x, y = pos.y + 1, z = pos.z })
    T.alarm(t, "Raiders are breaking your " .. string.lower(B[b.kind].name) .. "!")
    if b.hp <= 0 then
        if b.kind == "center" then
            b.hp = 1 -- it holds, whatever happens
        else
            game.effect("explosion", middle_of(b))
            sound.at("rock_break", middle_of(b), 0.35)
            host.note(t.p, "Your " .. string.lower(B[b.kind].name) .. " fell")
            wreck(t, b)
        end
    end
end

function T.alarm(t, text)
    local now = game.time()
    if now > (t.alarmed or 0) then
        t.alarmed = now + 12
        host.note(t.p, text)
        sound.to(t.p, "bell", 0.25)
    end
end

---------------------------------------------------------------- founding

local function new_town(p)
    local t = { p = p, stock = { food = 200, wood = 200, stone = 100, gold = 60 }, got = {}, builds = {}, units = {}, by_id = {}, felled = {}, fell_order = {}, extra = {}, dirty = true }
    towns[p] = t
    return t
end

-- Right click with the Town center in the hand. Returns why not, or nil.
function T.found(p, pos)
    if towns[p] then
        return "You have a town already"
    end
    local at, no = room_for("center", pos.x, pos.z)
    if not at then
        return no
    end
    local t = new_town(p)
    local e = game.entity(p)
    local b = new_build(t, "center", at.x, at.y, at.z, turn_to({ x = at.x + 5.5, z = at.z + 5.5 }, e.pos))
    site(b)
    -- nobody is left standing in a wall
    if e.pos.x > at.x - 1 and e.pos.x < at.x + 12 and e.pos.z > at.z - 1 and e.pos.z < at.z + 12 then
        local d = door_of(b, 3)
        game.move(p, { x = d.x, y = d.y + 0.1, z = d.z })
    end
    for k = -1, 1 do
        local d, f = door_of(b, 2.5), FRONT[b.turn]
        local x, z = d.x + f[2] * k * 2, d.z + f[1] * k * 2
        add_unit(t, "villager", { x = x, y = nodes.ground(x, z) or d.y, z = z })
    end
    return nil
end

-- The town center stands: make sure there is something to gather close by.
function T.settled(t)
    local m = middle_of(t.builds[1])
    for i, want in { { "food", 14 }, { "stone", 17 }, { "gold", 20 }, { "food", 22 } } do
        local x, z = nodes.place_near(m.x, m.z, want[2], i)
        if x and nodes.put(want[1], x, z) then
            table.insert(t.extra, { table.find(KINDS, want[1]), x, z })
        end
    end
    t.dirty = true
    host.founded(t.p)
end

---------------------------------------------------------------- what the player carries, and the stores

T.WORTH = {
    log = { "wood", 5 }, planks = { "wood", 1 }, stone = { "stone", 5 }, gold = { "gold", 10 }, berries = { "food", 4 }, wheat = { "food", 4 }, bread = { "food", 12 },
    raw_meat = { "food", 8 }, cooked_meat = { "food", 12 },
}
T.OUT = { wood = { "log", 8, 40 }, stone = { "stone", 8, 40 }, gold = { "gold", 4, 40 }, food = { "bread", 3, 45 } }

-- Everything of use the player carries goes into the stores.
function T.deposit(t)
    local got = {}
    for id, w in T.WORTH do
        local n = host.count(t.p, id)
        if n > 0 and host.take(t.p, id, n) then
            got[w[1]] = (got[w[1]] or 0) + n * w[2]
            t.stock[w[1]] += n * w[2]
        end
    end
    t.dirty = true
    return if next(got) then "Stored " .. cost_text(got) else "You carry nothing the town can use"
end

function T.withdraw(t, res)
    local o = T.OUT[res]
    if t.stock[res] < o[3] then
        return "Not enough " .. res
    end
    t.stock[res] -= o[3]
    t.dirty = true
    host.give(t.p, o[1], o[2])
    return nil
end

---------------------------------------------------------------- saving

local num = bag.num
local JOBS = { "food", "wood", "stone", "gold", "farm" }

local function save_list(p, key, list, per, most)
    for i = 1, most do
        local part = {}
        for k = (i - 1) * per + 1, math.min(#list, i * per) do
            table.insert(part, list[k])
        end
        saves.set_data(p, key .. i, if #part > 0 then table.concat(part) else nil)
    end
end

function T.save(p)
    local t = towns[p]
    if not t or t.loading or (not t.dirty and game.time() < (t.saved or 0) + 20) then
        return
    end
    t.dirty, t.saved = false, game.time()
    local s = t.stock
    saves.set_data(p, "town", string.format("%d,%d,%d,%d,%d", s.food, s.wood, s.stone, s.gold, t.nights or 0))
    local list = {}
    for _, b in t.builds do
        table.insert(list, num(NUMBER[b.kind], 1) .. num(b.x + 100000, 3) .. num(b.z + 100000, 3) .. num(b.y + 64, 2) .. num(b.turn, 1) .. num(b.len or 0, 1) .. num(math.ceil(60 * math.max(0, b.hp) / b.max), 1) .. num(math.floor(60 * b.prog), 1))
    end
    save_list(p, "tb", list, 23, 8)
    list = {}
    for _, u in t.units do
        local e = game.entity(u.id)
        if e then
            local j = u.job.type == "build" and u.before or u.job
            local job = if j.type == "gather" then table.find(JOBS, j.res) elseif j.type == "farm" then 5 else 0
            table.insert(list, num(table.find(ROLES, u.kind), 1) .. num(math.floor(e.pos.x) + 100000, 3) .. num(math.floor(e.pos.z) + 100000, 3) .. num(job or 0, 1))
        end
    end
    save_list(p, "tu", list, 30, 1)
    list = {}
    for k = math.max(1, #t.fell_order - 179), #t.fell_order do
        local f = t.felled[t.fell_order[k]]
        table.insert(list, num(f[1] + 100000, 3) .. num(f[2] + 100000, 3) .. num(f[3] + 64, 2) .. num(math.min(63, f[4]), 1) .. num(f[5], 1))
    end
    save_list(p, "tf", list, 30, 6)
    list = {}
    for _, x in t.extra do
        table.insert(list, num(x[1], 1) .. num(x[2] + 100000, 3) .. num(x[3] + 100000, 3))
    end
    save_list(p, "tx", list, 30, 1)
end

local function read_list(p, key, per, most)
    local out = {}
    for i = 1, most do
        local text = saves.data(p, key .. i)
        for at = 1, #(text or "") - per + 1, per do
            table.insert(out, string.sub(text, at, at + per - 1))
        end
    end
    return out
end

-- Before land.restore: the buildings and felled trees are queued first, so
-- that what the player changed afterwards goes on top.
function T.restore(p)
    local text = saves.data(p, "town")
    if not text then
        return false
    end
    local read = bag.read
    local t = new_town(p)
    t.loading = true
    local f, w, s, g, nights = string.match(text, "^(%d+),(%d+),(%d+),(%d+),(%d+)$")
    t.stock = { food = tonumber(f) or 0, wood = tonumber(w) or 0, stone = tonumber(s) or 0, gold = tonumber(g) or 0 }
    t.nights = tonumber(nights) or 0
    for _, q in read_list(p, "tf", 10, 6) do
        local x, z, y, h, wide = read(q, 1, 3) - 100000, read(q, 4, 3) - 100000, read(q, 7, 2) - 64, read(q, 9, 1), read(q, 10, 1)
        t.felled[x .. "," .. z] = { x, z, y, h, wide }
        table.insert(t.fell_order, x .. "," .. z)
        nodes.clear_tree(x, y, z, y + h, wide)
    end
    for _, q in read_list(p, "tb", 13, 8) do
        local kind = NUMBERED[read(q, 1, 1)]
        local len = read(q, 11, 1)
        local b = new_build(t, kind, read(q, 2, 3) - 100000, read(q, 8, 2) - 64, read(q, 5, 3) - 100000, read(q, 10, 1), if len > 0 then len else nil)
        b.hp = math.max(1, b.max * read(q, 12, 1) / 60)
        b.prog = read(q, 13, 1) / 60
        if not b.len then
            site(b)
        elseif kind == "gate" then
            for k = 0, 4 do
                for d = -1, 1 do
                    if d == 0 or (k > 0 and k < 4) then
                        local x, z = b.x + (if b.turn == 0 then k else d), b.z + (if b.turn == 0 then d else k)
                        land.box({ x = x, y = b.y, z = z }, { x = x + 1, y = b.y + 5, z = z + 1 }, nil)
                    end
                end
            end
        end
        if b.prog >= 1 then
            finish(t, b)
        else
            raise(b)
        end
    end
    return true
end

-- After land.restore: the people, and what they were doing.
function T.wake(p)
    local t = towns[p]
    if not t or not t.loading then
        return
    end
    local read = bag.read
    for _, q in read_list(p, "tx", 7, 1) do
        local x = { read(q, 1, 1), read(q, 2, 3) - 100000, read(q, 5, 3) - 100000 }
        table.insert(t.extra, x)
        nodes.put(KINDS[x[1]], x[2], x[3])
    end
    for _, q in read_list(p, "tu", 8, 1) do
        local x, z, job = read(q, 2, 3) - 99999.5, read(q, 5, 3) - 99999.5, JOBS[read(q, 8, 1)]
        local y = nodes.ground(x, z)
        if not y or not combat.room({ x = x, y = y, z = z }) then
            local d = door_of(t.builds[1], 3)
            x, y, z = d.x, d.y, d.z
        end
        local u = add_unit(t, ROLES[read(q, 1, 1)], { x = x, y = y, z = z })
        u.post = { x = x, y = y, z = z }
        if job == "farm" then
            local best, at
            for _, b in t.builds do
                local d = b.kind == "farm" and b.done and kit.dist(middle_of(b), u.post)
                if d and (not best or d < best) then
                    best, at = d, b
                end
            end
            if at then
                T.order(t, u, { type = "farm", b = at })
            end
        elseif job then
            T.order(t, u, { type = "gather", res = job, at = { x = x, y = y, z = z } })
        end
    end
    t.loading = nil
end

function T.forget(p)
    local t = towns[p]
    if not t then
        return
    end
    for _, u in t.units do
        if game.entity(u.id) then
            game.remove(u.id)
        end
    end
    for _, b in t.builds do
        claim(b, false)
        for _, id in { b.table_id or 0, b.flag or 0 } do
            if id ~= 0 and game.entity(id) then
                game.remove(id)
            end
        end
    end
    towns[p] = nil
end

return T
