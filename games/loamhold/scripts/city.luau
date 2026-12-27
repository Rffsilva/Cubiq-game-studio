-- The five dead cities, one in each biome: what they are built of, how they
-- break, and what falls when too little is left to hold it up.
-- world: none
--
-- A city is a grid of 1 m cells, S x S wide and H high, kept in one buffer:
-- 0 is air, anything else says which of the style's materials stands there.
-- The builders in city_styles.luau write to it; what they wrote is joined into
-- boxes and laid with the engine's batch edits. Damage, falling pieces and the
-- zombies' way finding (zombies.luau) read and change the same buffer.

local sound = require("sound")
local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")

local M = {}
local S, H = 96, 48
M.S, M.H = S, H

-- What the builders may put in a cell.
local AIR, WALL, FRAME, FLOOR, ROOF, GLASS, STONE, TRIM, LIGHT, CLOTH, RUBBLE, OTHER = 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11
M.CODE = { AIR = AIR, WALL = WALL, FRAME = FRAME, FLOOR = FLOOR, ROOF = ROOF, GLASS = GLASS, STONE = STONE, TRIM = TRIM, LIGHT = LIGHT, CLOTH = CLOTH, RUBBLE = RUBBLE, OTHER = OTHER }

-- mats: the material of each code; hp: how much a block of it takes; ground,
-- street: what lies underfoot; under: what the city stands on.
M.LIST = {
    {
        id = "harrowgate", name = "Harrowgate", biome = "plains", at = { 0, 0 }, about = "a market town of timber and plaster",
        mats = { "city_plaster", "city_beam", "city_planks", "city_redtile", "glass", "city_cobble", "city_beam", "lantern_light", "cloth_red", "city_plaster", "planks" },
        hp = { 34, 60, 40, 26, 5, 100, 50, 5, 6, 16, 45 }, ground = "grass", street = "city_cobble", under = "dirt", zombie = "zombie_farmer",
    },
    {
        id = "rootholm", name = "Rootholm", biome = "forest", at = { 0, 0 }, about = "a town hung in giant trees",
        mats = { "city_log", "city_trunk", "city_planks", "city_moss", "glass", "city_cobble", "city_rope", "glowshard", "lib_leaf", "city_log", "planks" },
        hp = { 42, 70, 36, 18, 5, 100, 30, 5, 4, 16, 45 }, ground = "grass", street = "dirt", under = "dirt", zombie = "zombie_moss",
    },
    {
        id = "cinderforge", name = "Cinderforge", biome = "mountains", at = { 0, 0 }, about = "a foundry town of brick and iron",
        mats = { "city_brick", "city_steel", "city_concrete", "city_slate", "glass", "city_blocks", "city_rust", "lib_ember", "city_rust", "city_brick", "planks" },
        hp = { 62, 130, 80, 40, 5, 110, 90, 5, 40, 24, 45 }, ground = "city_gravel", street = "city_blocks", under = "rock", zombie = "zombie_smith",
    },
    {
        id = "sunspire", name = "Sunspire", biome = "desert", at = { 0, 0 }, about = "a walled town of sun-dried clay",
        mats = { "city_adobe", "city_beam", "city_adobe_d", "city_teal", "glass", "city_sandstone", "city_gold", "lantern_light", "city_awning", "city_adobe", "planks" },
        hp = { 38, 60, 38, 45, 5, 85, 45, 5, 6, 16, 45 }, ground = "sand", street = "city_sandstone", under = "sand", zombie = "zombie_dust",
    },
    {
        id = "frostport", name = "Frostport", biome = "tundra", at = { 0, 0 }, about = "a frozen city of concrete and glass",
        mats = { "city_concrete", "city_steel", "city_concrete", "snow", "city_pane", "city_blocks", "city_rust", "city_lamp", "su_ice", "city_concrete", "planks" },
        hp = { 80, 140, 80, 14, 8, 120, 70, 5, 20, 26, 45 }, ground = "snow", street = "asphalt", under = "rock", zombie = "zombie_frost",
    },
}
M.BY = {}
for _, c in M.LIST do
    M.BY[c.id] = c
end

-- Mined block by block, a city gives what its walls look like.
M.GROUND = {
    city_plaster = "stone", city_beam = "planks", city_planks = "planks", city_redtile = "brick", city_cobble = "stone", city_log = "planks", city_trunk = "log",
    city_moss = "leaves", city_rope = "wool", city_brick = "brick", city_steel = "stone_brick", city_concrete = "stone_brick", city_slate = "stone",
    city_blocks = "stone_brick", city_rust = "stone_brick", city_gravel = "stone", city_adobe = "stone", city_adobe_d = "stone", city_teal = "brick",
    city_sandstone = "stone", city_gold = "gold_ore", city_awning = "wool", city_pane = "glass", city_lamp = "glow_ore", asphalt = "stone", cloth_red = "wool",
    planks = "planks", glass = "glass",
}

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end
M.hash = hash

---------------------------------------------------------------- edits, a slice each tick

local pending, first = {}, 1
local SLICE = 600

local function lay(x0, y0, z0, x1, y1, z1, material)
    table.insert(pending, { min = { x0, y0, z0 }, max = { x1, y1, z1 }, material = material })
end

game.on("tick", function()
    local n = #pending
    if first > n then
        return
    end
    local slice = table.move(pending, first, math.min(n, first + SLICE - 1), 1, {})
    first += #slice
    game.edits(slice)
    if first > n then
        pending, first = {}, 1
    end
end)

-- The engine takes boxes up to 64 m on a side.
local function wide(x0, y0, z0, x1, y1, z1, material)
    for x = x0, x1 - 1, 48 do
        for z = z0, z1 - 1, 48 do
            lay(x, y0, z, math.min(x + 48, x1), y1, math.min(z + 48, z1), material)
        end
    end
end

---------------------------------------------------------------- the grid

-- What the builders write with. Cells outside the grid are left out.
local Grid = {}
Grid.__index = Grid

function Grid.put(c, x0, y0, z0, x1, y1, z1, code)
    x0, y0, z0 = math.max(0, x0), math.max(0, y0), math.max(0, z0)
    x1, y1, z1 = math.min(S, x1), math.min(H, y1), math.min(S, z1)
    if x1 <= x0 then
        return
    end
    for y = y0, y1 - 1 do
        for z = z0, z1 - 1 do
            buffer.fill(c.cells, (y * S + z) * S + x0, code, x1 - x0)
        end
    end
end

function Grid.get(c, x, y, z)
    if x < 0 or z < 0 or x >= S or z >= S or y >= H then
        return AIR
    elseif y < 0 then
        return STONE
    end
    return buffer.readu8(c.cells, (y * S + z) * S + x)
end

-- Paint the ground itself (the top metre).
function Grid.pave(c, x0, z0, x1, z1, material)
    table.insert(c.paint, { math.max(0, x0), math.max(0, z0), math.min(S, x1), math.min(S, z1), material })
end

-- Something that can fall: a box around it. It stands on its lowest layer.
function Grid.building(c, x0, z0, x1, z1, y1, kind)
    table.insert(c.buildings, { x0 = x0, z0 = z0, x1 = x1, z1 = z1, y1 = math.min(H, y1), kind = kind })
end

-- A nest of the dead: broken, it sends no more.
function Grid.nest(c, x, y, z)
    table.insert(c.nests, { x = x, y = y, z = z })
end

-- Join equal cells into boxes and lay them.
local function lay_cells(c, breathe)
    local cells, done = c.cells, buffer.create(S * S * H)
    local boxes = 0
    for y = 0, H - 1 do
        for z = 0, S - 1 do
            local row = (y * S + z) * S
            local x = 0
            while x < S do
                local code = buffer.readu8(cells, row + x)
                if code == AIR or buffer.readu8(done, row + x) ~= 0 then
                    x += 1
                    continue
                end
                local x1 = x + 1
                while x1 < S and buffer.readu8(cells, row + x1) == code and buffer.readu8(done, row + x1) == 0 do
                    x1 += 1
                end
                local function same(yy, zz)
                    local r = (yy * S + zz) * S
                    for xx = x, x1 - 1 do
                        if buffer.readu8(cells, r + xx) ~= code or buffer.readu8(done, r + xx) ~= 0 then
                            return false
                        end
                    end
                    return true
                end
                local z1 = z + 1
                while z1 < S and same(y, z1) do
                    z1 += 1
                end
                local y1 = y + 1
                while y1 < H do
                    local all = true
                    for zz = z, z1 - 1 do
                        if not same(y1, zz) then
                            all = false
                            break
                        end
                    end
                    if not all then
                        break
                    end
                    y1 += 1
                end
                for yy = y, y1 - 1 do
                    for zz = z, z1 - 1 do
                        buffer.fill(done, (yy * S + zz) * S + x, 1, x1 - x)
                    end
                end
                -- the engine takes boxes up to 64 m on a side
                for bx = x, x1 - 1, 48 do
                    for bz = z, z1 - 1, 48 do
                        lay(c.ox + bx, c.oy + y, c.oz + bz, c.ox + math.min(bx + 48, x1), c.oy + y1, c.oz + math.min(bz + 48, z1), c.mats[code])
                        boxes += 1
                    end
                end
                x = x1
            end
            breathe()
        end
    end
    return boxes
end

---------------------------------------------------------------- building

local styles = require("city_styles")

-- How much stands in each quarter of a building on each level: what holds up
-- the rest.
local function quarter(b, x, z)
    return (if x * 2 >= b.x0 + b.x1 then 1 else 0) + (if z * 2 >= b.z0 + b.z1 then 2 else 0)
end

local function weigh(c, b)
    b.sup, b.was = {}, {}
    for y = 0, b.y1 - 1 do
        local n = { [0] = 0, 0, 0, 0 }
        for z = b.z0, b.z1 - 1 do
            for x = b.x0, b.x1 - 1 do
                if buffer.readu8(c.cells, (y * S + z) * S + x) ~= AIR then
                    n[quarter(b, x, z)] += 1
                end
            end
        end
        b.sup[y], b.was[y] = n, table.clone(n)
    end
end

local function build(c, ground, breathe, found)
    local ys = {}
    for dx = -40, 40, 16 do
        for dz = -40, 40, 16 do
            table.insert(ys, ground(c.at[1] + dx + 0.5, c.at[2] + dz + 0.5) or 2)
            breathe()
        end
    end
    table.sort(ys)
    c.oy = found[c.id] or math.max(3, ys[math.ceil(#ys / 2)])
    found[c.id] = c.oy
    local x0, y, z0 = c.ox, c.oy, c.oz
    -- a level place, with terraces up or down to the land around
    for k = 9, 1, -1 do
        for _, s in { { -k, -k, S + k, 1 - k }, { -k, S + k - 1, S + k, S + k }, { -k, -k, 1 - k, S + k }, { S + k - 1, -k, S + k, S + k } } do
            wide(x0 + s[1], y + k, z0 + s[2], x0 + s[3], y + 40, z0 + s[4], nil)
            wide(x0 + s[1], y - 14, z0 + s[2], x0 + s[3], y - k, z0 + s[4], c.under)
        end
    end
    wide(x0, y, z0, x0 + S, y + 48, z0 + S, nil)
    wide(x0, y - 14, z0, x0 + S, y - 1, z0 + S, c.under)
    wide(x0, y - 1, z0, x0 + S, y, z0 + S, c.ground)
    setmetatable(c, Grid)
    c.cells = buffer.create(S * S * H)
    c.paint, c.buildings, c.nests = {}, {}, {}
    styles[c.id](c, breathe)
    for _, p in c.paint do
        wide(x0 + p[1], y - 1, z0 + p[2], x0 + p[3], y, z0 + p[4], p[5])
    end
    for _, b in c.buildings do
        weigh(c, b)
        breathe()
    end
    c.boxes = lay_cells(c, breathe)
    c.hurt = {} -- cell -> damage taken so far
    table.insert(pending, { min = { x0, y + H + 30, z0 }, max = { x0 + 1, y + H + 31, z0 + 1 } })
    c.ready = true
end

-- Build the cities of a world, a little each tick: at[id] = { x, z } (lands.luau).
local turn = 0
function M.place(at, ground)
    turn += 1
    local mine = turn
    M.built = false
    for _, c in M.LIST do
        c.at, c.ready = at[c.id], false
        c.ox, c.oz = c.at[1] - S / 2, c.at[2] - S / 2
    end
    local job = coroutine.create(function()
        for _, c in M.LIST do
            build(c, ground, function()
                if game.time_left() < 38 then
                    coroutine.yield()
                end
            end, at.found)
            coroutine.yield()
        end
        M.built = true
    end)
    local function go()
        if turn ~= mine then
            return -- the world was closed meanwhile
        end
        local ok, err = coroutine.resume(job)
        if not ok then
            error(err)
        elseif coroutine.status(job) ~= "dead" then
            game.after(0, go)
        end
    end
    game.after(0.1, go)
end

-- The world is closed.
function M.clear()
    turn += 1
    M.built = false
    for _, c in M.LIST do
        c.ready, c.cells = false, nil
    end
    pending, first = {}, 1
end

function M.waiting()
    return #pending - first + 1
end

---------------------------------------------------------------- where things are

-- The city whose grounds (and `more` metres around) hold this place.
function M.at(x, z, more)
    more = more or 0
    for _, c in M.LIST do
        if c.ox and x >= c.ox - more and z >= c.oz - more and x < c.ox + S + more and z < c.oz + S + more then
            return c
        end
    end
    return nil
end

-- Does a block of the city itself stand in this cell of the world?
function M.owns(x, y, z)
    local c = M.at(x, z)
    if not c or not c.ready or y < c.oy or y >= c.oy + H then
        return false
    end
    local code = c:get(x - c.ox, y - c.oy, z - c.oz)
    return code ~= AIR and code ~= OTHER, c
end

---------------------------------------------------------------- breaking

M.on_noise = function(_c, _pos, _far) end -- set by zombies.luau
M.on_change = function(_c) end

local falling = {} -- pieces on their way down

local PIECE = { [ROOF] = 4, [STONE] = 3, [GLASS] = 5 }
local function chunk(c, x, y, z, code)
    if #falling > 90 then
        return
    end
    local id = game.spawn({ kind = "rubble", pos = { x = x, y = y, z = z }, yaw = game.random(360), model = "chunk_" .. c.id .. "_" .. (PIECE[code] or game.random(1, 2)) })
    if id then
        table.insert(falling, { id = id, x = x, y = y, z = z, vy = 0, vx = (game.random() - 0.5) * 3, vz = (game.random() - 0.5) * 3, yaw = game.random(360), turn = (game.random() - 0.5) * 240, c = c })
    end
end

game.on("tick", function(dt)
    for i = #falling, 1, -1 do
        local f = falling[i]
        f.vy -= 22 * dt
        f.x += f.vx * dt
        f.y += f.vy * dt
        f.z += f.vz * dt
        f.yaw += f.turn * dt
        local c = f.c
        if c:get(math.floor(f.x - c.ox), math.floor(f.y - c.oy), math.floor(f.z - c.oz)) ~= AIR or f.y < c.oy - 1 then
            if i % 3 == 0 then
                game.effect("dust", { x = f.x, y = f.y + 0.6, z = f.z }, { x = 0, y = 1, z = 0 }, c.mats[RUBBLE])
            end
            game.remove(f.id)
            falling[i] = falling[#falling]
            falling[#falling] = nil
        else
            game.move(f.id, { x = f.x, y = f.y, z = f.z }, f.yaw)
        end
    end
end)

-- Take cells (lists of { x, y, z } in the grid) out of the world, joined
-- along x where they can be.
local function take_out(c, list)
    table.sort(list, function(a, b)
        if a[2] ~= b[2] then
            return a[2] < b[2]
        elseif a[3] ~= b[3] then
            return a[3] < b[3]
        end
        return a[1] < b[1]
    end)
    local i = 1
    while i <= #list do
        local a, long = list[i], 1
        while list[i + long] and list[i + long][2] == a[2] and list[i + long][3] == a[3] and list[i + long][1] == a[1] + long do
            long += 1
        end
        lay(c.ox + a[1], c.oy + a[2], c.oz + a[3], c.ox + a[1] + long, c.oy + a[2] + 1, c.oz + a[3] + 1, nil)
        i += long
    end
end

-- One cell is gone: the books of the grid and of the building it was in.
local function clear(c, x, y, z)
    local at = (y * S + z) * S + x
    buffer.writeu8(c.cells, at, AIR)
    c.hurt[at] = nil
    for _, b in c.buildings do
        if x >= b.x0 and x < b.x1 and z >= b.z0 and z < b.z1 and y < b.y1 then
            local n = b.sup[y]
            local q = quarter(b, x, z)
            n[q] -= 1
            b.touched = true
            if not b.low or y < b.low then
                b.low = y
            end
            return
        end
    end
end

-- Cells fall: they leave the world from the bottom up, pieces drop, and a
-- heap is left on the ground.
local function drop(c, list, p)
    local spots, low, x0, x1, z0, z1 = {}, H, S, 0, S, 0
    for _, q in list do
        q[4] = c:get(q[1], q[2], q[3])
        clear(c, q[1], q[2], q[3])
        spots[q[3] * S + q[1]] = true
        low = math.min(low, q[2])
        x0, x1, z0, z1 = math.min(x0, q[1]), math.max(x1, q[1] + 1), math.min(z0, q[3]), math.max(z1, q[3] + 1)
    end
    take_out(c, list)
    local mid = { x = c.ox + (x0 + x1) / 2, y = c.oy + low, z = c.oz + (z0 + z1) / 2 }
    local big = #list > 60
    local every = math.max(3, #list // 34)
    for i = 1, #list, every do
        local q = list[i]
        chunk(c, c.ox + q[1] + 0.5, c.oy + q[2], c.oz + q[3] + 0.5, q[4])
    end
    for _ = 1, math.min(8, 1 + #list // 40) do
        game.effect("earth_burst", { x = c.ox + x0 + game.random() * (x1 - x0), y = mid.y, z = c.oz + z0 + game.random() * (z1 - z0) })
    end
    sound.at(if big then "quake" else "rock_break", mid, if big then 0.5 else 0.25)
    M.on_noise(c, mid, if big then 70 else 24)
    if not big then
        return
    end
    game.after(0.7, function()
        -- whoever stands under it
        local wide_ = math.max(x1 - x0, z1 - z0) / 2 + 1
        for _, id in game.near({ x = mid.x, y = c.oy + 1, z = mid.z }, wide_ + 4) do
            local e = game.entity(id)
            if e and type(e.props.hp) == "number" or e and e.is_player then
                local gx, gz = math.floor(e.pos.x - c.ox), math.floor(e.pos.z - c.oz)
                if spots[gz * S + gx] and e.pos.y < mid.y + 1 then
                    game.damage(id, if e.is_player then 25 else 220, p)
                end
            end
        end
        -- the heap
        for at in spots do
            local x, z = at % S, at // S
            if hash(x, z, #list) < 0.38 then
                local y = low
                while y > 0 and c:get(x, y - 1, z) == AIR do
                    y -= 1
                end
                if c:get(x, y, z) == AIR then
                    buffer.writeu8(c.cells, (y * S + z) * S + x, RUBBLE)
                    lay(c.ox + x, c.oy + y, c.oz + z, c.ox + x + 1, c.oy + y + 1, c.oz + z + 1, c.mats[RUBBLE])
                end
            end
        end
        sound.at("boss_slam", mid, 0.4)
        M.on_change(c)
    end)
end

-- Too little left on some level: every quarter above it comes down.
local HOLDS = 0.42
local function check_building(c, b, p)
    b.touched = false
    local total = 0
    for y = b.low or 0, b.y1 - 1 do
        local n, was = b.sup[y], b.was[y]
        local gone, weak = {}, 0
        for q = 0, 3 do
            if was[q] > 3 and n[q] < was[q] * HOLDS then
                gone[q] = true
                weak += 1
            end
        end
        if weak > 0 then
            weak += b.fell or 0 -- corners that came down before count too
        end
        if weak >= 2 then
            gone = { [0] = true, true, true, true } -- half of it: the rest goes too
        end
        if weak > 0 then
            local list = {}
            for yy = y, b.y1 - 1 do
                for z = b.z0, b.z1 - 1 do
                    for x = b.x0, b.x1 - 1 do
                        if gone[quarter(b, x, z)] and buffer.readu8(c.cells, (yy * S + z) * S + x) ~= AIR then
                            table.insert(list, { x, yy, z })
                        end
                    end
                end
            end
            if y < b.y1 // 2 then
                for _ in gone do
                    b.fell = (b.fell or 0) + 1
                end
            end
            for yy = y, b.y1 - 1 do
                for q in gone do
                    b.was[yy][q] = 0
                end
            end
            if #list > 0 then
                drop(c, list, p)
                total += #list
            end
            break
        end
    end
    b.low = nil
    return total
end

-- Small pieces that hang on nothing after cells went.
local WAYS = { { 1, 0, 0 }, { -1, 0, 0 }, { 0, 1, 0 }, { 0, -1, 0 }, { 0, 0, 1 }, { 0, 0, -1 } }
local function check_loose(c, gone, p)
    local held, tries = {}, 0
    for _, g in gone do
        for _, w in WAYS do
            local x, y, z = g[1] + w[1], g[2] + w[2], g[3] + w[3]
            local at = (y * S + z) * S + x
            if y > 0 and tries < 24 and c:get(x, y, z) ~= AIR and not held[at] then
                tries += 1
                local list, seen, k, up = { { x, y, z } }, { [at] = true }, 1, false
                while list[k] and #list < 260 and not up do
                    local q = list[k]
                    k += 1
                    for _, v in WAYS do
                        local a, b, d = q[1] + v[1], q[2] + v[2], q[3] + v[3]
                        if b < 0 then
                            up = true
                            break
                        end
                        local to = (b * S + d) * S + a
                        if not seen[to] and c:get(a, b, d) ~= AIR then
                            if held[to] then
                                up = true
                                break
                            end
                            seen[to] = true
                            table.insert(list, { a, b, d })
                        end
                    end
                end
                if up or list[k] then
                    for to in seen do
                        held[to] = true
                    end
                else
                    drop(c, list, p)
                end
            end
        end
    end
end

-- Hit everything within `radius` of a place with `power`. p: who did it.
-- Returns how many blocks broke.
function M.hit(pos, radius, power, p)
    local c = M.at(pos.x, pos.z, 3)
    if not c or not c.ready or pos.y > c.oy + H + 3 or pos.y < c.oy - 3 then
        return 0
    end
    local lx, ly, lz = pos.x - c.ox, pos.y - c.oy, pos.z - c.oz
    local gone, touched, seen_mat = {}, false, nil
    for y = math.max(0, math.floor(ly - radius)), math.min(H - 1, math.floor(ly + radius)) do
        for z = math.max(0, math.floor(lz - radius)), math.min(S - 1, math.floor(lz + radius)) do
            for x = math.max(0, math.floor(lx - radius)), math.min(S - 1, math.floor(lx + radius)) do
                local at = (y * S + z) * S + x
                local code = buffer.readu8(c.cells, at)
                if code ~= AIR and code ~= OTHER then
                    -- from the nearest point of the block
                    local dx = math.max(0, math.abs(x + 0.5 - lx) - 0.5)
                    local dy = math.max(0, math.abs(y + 0.5 - ly) - 0.5)
                    local dz = math.max(0, math.abs(z + 0.5 - lz) - 0.5)
                    local d = math.sqrt(dx * dx + dy * dy + dz * dz)
                    if d < radius then
                        touched = true
                        seen_mat = seen_mat or c.mats[code]
                        local harm = (c.hurt[at] or 0) + power * (1 - 0.6 * d / radius)
                        if harm >= c.hp[code] then
                            table.insert(gone, { x, y, z, code })
                        else
                            c.hurt[at] = harm
                        end
                    end
                end
            end
        end
    end
    if not touched then
        return 0
    end
    M.on_noise(c, pos, if #gone > 0 then 14 + math.min(40, #gone) else 10)
    game.effect("debris", pos, { x = 0, y = 1, z = 0 }, seen_mat)
    if #gone == 0 then
        sound.at("dig", pos, 0.22, seen_mat)
        return 0
    end
    for _, g in gone do
        clear(c, g[1], g[2], g[3])
    end
    take_out(c, gone)
    for i = 1, math.min(#gone, 24), 5 do
        local g = gone[i]
        chunk(c, c.ox + g[1] + 0.5, c.oy + g[2] + 0.2, c.oz + g[3] + 0.5, g[4])
    end
    sound.at("rock_break", pos, math.min(0.4, 0.16 + #gone * 0.008))
    if p then
        game.track("city_broke", p, #gone)
    end
    M.after(c, gone, p)
    return #gone
end

-- Cells went, by whatever hand: what does not hold comes down.
function M.after(c, gone, p)
    for _, b in c.buildings do
        if b.touched then
            check_building(c, b, p)
        end
    end
    check_loose(c, gone, p)
    M.on_change(c)
end

-- A player took or put one block by hand (land.luau says so).
function M.changed_cell(x, y, z, solid, p)
    local c = M.at(x, z)
    if not c or not c.ready or y < c.oy or y >= c.oy + H then
        return
    end
    local gx, gy, gz = x - c.ox, y - c.oy, z - c.oz
    if solid then
        buffer.writeu8(c.cells, (gy * S + gz) * S + gx, OTHER)
        M.on_change(c)
    elseif c:get(gx, gy, gz) ~= AIR then
        clear(c, gx, gy, gz)
        M.on_noise(c, { x = x, y = y, z = z }, 10)
        M.after(c, { { gx, gy, gz } }, p)
    end
end

---------------------------------------------------------------- for players

-- The nearest city this player has not freed.
function M.next(p, pos)
    local best, far
    for _, c in M.LIST do
        if c.ready and not saves.data(p, "city_" .. c.id) then
            local d = math.sqrt((pos.x - c.at[1]) ^ 2 + (pos.z - c.at[2]) ^ 2)
            if not far or d < far then
                best, far = c, d
            end
        end
    end
    return best, best and { x = best.at[1], y = best.oy, z = best.at[2] }
end

M.kit, M.health = kit, health
return M
