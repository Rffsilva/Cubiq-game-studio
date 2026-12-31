-- What lies on the ground to gather: berry bushes, boulders, gold and trees.
-- world: none
--
-- A node is { res, cells, x, y, z, left }: `cells` are its blocks, each worth
-- EACH[res]; a block goes from the world when it is used up. Bushes, boulders
-- and gold are laid over the land as players come near, always in the same
-- places; what was taken stays gone (land.luau remembers the blocks). Trees
-- are part of the land: they become nodes when someone goes to fell them.

local sound = require("sound")
local kit = require("kit/core")
local land = require("land")
local M = {}

local EACH = { wood = 12, stone = 25, gold = 20, food = 40 }
M.EACH = EACH
local CELL = 28
local GROUNDS = { grass = true, dirt = true, sand = true, snow = true, stone = true }

M.on = false -- true while a world is open
M.list = {} -- every node laid, but not the trees
local trees = {} -- "x,z" -> node
local laid = {}
local free = function()
    return true
end -- may something stand here? (town.luau)

function M.setup(fn)
    free = fn
end

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

-- The ground itself, not the trees on it.
function M.ground(x, z)
    local y = game.ground(x, z)
    if not y then
        return nil
    end
    y = math.round(y)
    local cx, cz = math.floor(x), math.floor(z)
    for _ = 1, 14 do
        local name = land.name(cx, y - 1, cz)
        if name ~= "leaves" and name ~= "log" and name ~= "air" and name ~= "bush" then
            break
        end
        y -= 1
    end
    return y
end
local ground = M.ground

---------------------------------------------------------------- bushes, boulders, gold

local SHAPES = {
    food = { { 0, 0 }, { 2, 1 }, { -1, 2 }, { 1, -2 } },
    stone = { { 0, 0, 2 }, { 1, 0 }, { 0, 1 }, { 1, 1, 2 }, { -1, 0 }, { 0, -1 } },
    gold = { { 0, 0, 2 }, { 1, 0 }, { 0, 1 }, { -1, 1 } },
}
local BLOCK = { food = "bush", stone = "stone", gold = "gold_ore" }

local function lay(res, x, z)
    local base = ground(x + 0.5, z + 0.5)
    if not base then
        return nil
    end
    local node = { res = res, x = x + 0.5, y = base, z = z + 0.5, cells = {}, left = EACH[res] }
    for _, c in SHAPES[res] do
        local cx, cz = x + c[1], z + c[2]
        local y = ground(cx + 0.5, cz + 0.5)
        if y and math.abs(y - base) <= 1 and free(cx, cz) then
            for up = 0, (c[3] or 1) - 1 do
                if land.name(cx, y + up, cz) == "air" and not land.changed(cx, y + up, cz) then
                    land.set(nil, BLOCK[res], cx, y + up, cz, 0, true)
                    table.insert(node.cells, { cx, y + up, cz })
                end
            end
        end
    end
    if #node.cells == 0 then
        return nil
    end
    table.insert(M.list, node)
    return node
end

-- Is this a fair place for one: dry, level, open, nothing in the way?
local function fair(x, z)
    local low, high = math.huge, -math.huge
    for dx = -1, 2 do
        for dz = -1, 2 do
            if (dx + dz) % 2 == 0 then
                local y = game.ground(x + dx + 0.5, z + dz + 0.5)
                if not y or not free(x + dx, z + dz) then
                    return false
                end
                low, high = math.min(low, y), math.max(high, y)
            end
        end
    end
    return low >= 1 and high - low <= 1.1 and GROUNDS[land.name(x, math.round(low) - 1, z)] == true
end

function M.put(res, x, z)
    return lay(res, x, z)
end

-- A fair place about `far` from a point, or nil.
function M.place_near(x, z, far, salt)
    for k = 0, 23 do
        local a = (hash(x, z, salt) + k / 24) * math.pi * 2
        local r = far + (k % 3) * 3
        local nx, nz = math.floor(x + math.cos(a) * r), math.floor(z + math.sin(a) * r)
        if fair(nx, nz) then
            return nx, nz
        end
    end
    return nil
end

local function cell(cx, cz)
    local h = hash(cx, cz, 3)
    if h > 0.62 then
        return
    end
    local res = if h < 0.24 then "food" elseif h < 0.46 then "stone" else "gold"
    for k = 1, 3 do
        local x = math.floor((cx + 0.15 + 0.7 * hash(cx, cz, 10 + k)) * CELL)
        local z = math.floor((cz + 0.15 + 0.7 * hash(cx, cz, 20 + k)) * CELL)
        if fair(x, z) then
            lay(res, x, z)
            return
        end
    end
end

-- One piece of land at a time, the nearest first.
game.every(0.2, function()
    if not M.on or land.waiting() > 0 then
        return
    end
    for _, p in kit.players() do
        local px, pz = math.floor(p.pos.x / CELL), math.floor(p.pos.z / CELL)
        for r = 0, 3 do
            for dx = -r, r do
                for dz = -r, r do
                    if math.max(math.abs(dx), math.abs(dz)) == r then
                        local key = (px + dx) .. "," .. (pz + dz)
                        if not laid[key] then
                            laid[key] = true
                            cell(px + dx, pz + dz)
                            return
                        end
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------- trees

-- The tree whose trunk is nearest to a point, as a node, or nil.
function M.tree(x, y, z)
    local cx, cz = math.floor(x), math.floor(z)
    local best, at
    for dx = -3, 3 do
        for dz = -3, 3 do
            local d = dx * dx + dz * dz
            if d <= 13 and (not best or d < best) then
                local g = ground(cx + dx + 0.5, cz + dz + 0.5)
                if g and math.abs(g - y) < 12 then
                    for up = 0, 2 do
                        if land.name(cx + dx, g + up, cz + dz) == "log" and not land.thing(cx + dx, g + up, cz + dz) then
                            best, at = d, { cx + dx, g + up, cz + dz }
                            break
                        end
                    end
                end
            end
        end
    end
    if not at then
        return nil
    end
    local key = at[1] .. "," .. at[3]
    if trees[key] then
        return trees[key]
    end
    local top, n = at[2], 0
    while n < 14 and land.name(at[1], top, at[3]) == "log" do
        top += 1
        n += 1
    end
    local wide = 2
    for dy = 0, -3, -1 do
        for _, s in { { 3, 0 }, { -3, 0 }, { 0, 3 }, { 0, -3 } } do
            if land.name(at[1] + s[1], top + dy, at[3] + s[2]) == "leaves" and land.name(at[1] + s[1] * 2, top + dy, at[3] + s[2] * 2) ~= "leaves" then
                wide = 3
            end
        end
    end
    local node = { res = "wood", tree = true, x = at[1] + 0.5, y = at[2], z = at[3] + 0.5, top = top, wide = wide, amount = math.max(2, n) * EACH.wood, key = key }
    trees[key] = node
    return node
end

-- Take a tree away, leaves and all. Also used to build a save again.
function M.clear_tree(x, y, z, top, wide)
    local low = math.max(y + 2, top - 5)
    land.box({ x = x, y = y, z = z }, { x = x + 1, y = top + 1, z = z + 1 }, nil)
    land.box({ x = x - wide, y = low, z = z - wide }, { x = x + wide + 1, y = top + 4, z = z + wide + 1 }, nil)
end

function M.forget_tree(node)
    trees[node.key] = nil
end

---------------------------------------------------------------- gathering

-- Take up to n from a node for player p. Returns how much came, and whether
-- it was the last of it (for a tree: it falls).
function M.take(p, node, n)
    if node.gone then
        return 0, false
    end
    if node.tree then
        local k = math.min(n, node.amount)
        node.amount -= k
        if node.amount <= 0 then
            node.gone = true
            M.forget_tree(node)
            M.clear_tree(math.floor(node.x), node.y, math.floor(node.z), node.top, node.wide)
            game.effect("poof", { x = node.x, y = node.top, z = node.z })
            sound.at("break", { x = node.x, y = node.y + 1, z = node.z }, 0.3, "bark")
            return k, true
        end
        return k, false
    end
    -- blocks someone mined by hand are gone already
    while #node.cells > 0 do
        local c = node.cells[#node.cells]
        if land.name(c[1], c[2], c[3]) == BLOCK[node.res] then
            break
        end
        table.remove(node.cells)
        node.left = EACH[node.res]
    end
    local c = node.cells[#node.cells]
    if not c then
        node.gone = true
        return 0, true
    end
    local k = math.min(n, node.left)
    node.left -= k
    if node.left <= 0 then
        table.remove(node.cells)
        node.left = EACH[node.res]
        land.remove(p, c[1], c[2], c[3])
        game.effect(if node.res == "food" then "nature_hit" else "earth_hit", { x = c[1] + 0.5, y = c[2] + 0.5, z = c[3] + 0.5 })
        node.gone = #node.cells == 0
    end
    return k, node.gone == true
end

-- The node at a place on the ground (within 1.6 m), or nil.
function M.at(x, y, z)
    for _, node in M.list do
        if not node.gone and math.abs(node.x - x) < 5 and math.abs(node.z - z) < 5 then
            for _, c in node.cells do
                if math.abs(c[1] + 0.5 - x) < 1.1 and math.abs(c[3] + 0.5 - z) < 1.1 and math.abs(c[2] + 0.5 - y) < 2 then
                    return node
                end
            end
        end
    end
    return nil
end

-- The nearest bush, boulder or gold. For trees see M.seek.
function M.nearest(res, x, z, far)
    local best, at = far * far, nil
    for _, node in M.list do
        if node.res == res and not node.gone then
            local d = (node.x - x) ^ 2 + (node.z - z) ^ 2
            if d < best then
                best, at = d, node
            end
        end
    end
    return at
end

-- Look for a tree outwards from a point, some looks at a time: keep `s` (start
-- with {}) between calls. Returns the tree; s.over when there is none.
function M.seek(s, x, y, z)
    for _ = 1, 24 do
        s.k = (s.k or 0) + 1
        if s.k > 620 then
            s.over = true
            return nil
        end
        local r, a = 1.7 * math.sqrt(s.k), s.k * 2.39996
        local hx, hz = x + math.cos(a) * r, z + math.sin(a) * r
        local hit = game.raycast({ x = hx, y = y + 24, z = hz }, { x = 0, y = -1, z = 0 }, 40)
        if hit and (string.find(hit.material, "leaf") or string.find(hit.material, "leaves")) then
            local node = M.tree(hx, hit.point.y - 4, hz)
            if node and not node.gone then
                return node
            end
        end
    end
    return nil
end

return M
