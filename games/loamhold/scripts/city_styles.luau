-- How each of the five dead cities looks. A builder gets the city's grid
-- (city.luau): put(x0, y0, z0, x1, y1, z1, code) fills cells, pave() paints
-- the street, building() names something that can fall, nest() a nest.
-- world: none

local AIR, WALL, FRAME, FLOOR, ROOF, GLASS, STONE, TRIM, LIGHT, CLOTH = 0, 1, 2, 3, 4, 5, 6, 7, 8, 9
local S = 96
local M = {}

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

-- Sixteen lots of 17 x 17 m with streets between and a wide road each way.
local LOTS = { 3, 25, 54, 76 }
local LOT = 17
local STREETS = { { 0, 3 }, { 20, 25 }, { 42, 54 }, { 71, 76 }, { 93, 96 } }

local function streets(c, material)
    for _, s in STREETS do
        c:pave(s[1], 0, s[2], S, material)
        c:pave(0, s[1], S, s[2], material)
    end
end

local function lots(fn, breathe)
    for i, x in LOTS do
        for k, z in LOTS do
            fn(x, z, i, k)
            breathe()
        end
    end
end

-- Steps inside, up one storey (4 m), along x from (x, z); `back` runs the
-- other way. The floor above is open over them.
local function steps(c, x, y, z, back, code)
    for i = 0, 3 do
        local sx = if back then x + 4 - i else x + i
        c:put(sx, y, z, sx + 1, y + i + 1, z + 1, code)
    end
    c:put(x, y + 3, z, x + 5, y + 4, z + 1, AIR)
    local last = if back then x + 1 else x + 3
    c:put(last, y + 3, z, last + 1, y + 4, z + 1, code)
    c:put(x, y + 4, z, x + 5, y + 7, z + 1, AIR)
end

-- A house of storeys 4 m high: walls, windows, floors, steps and a door.
-- o: wall, low (the ground floor's wall), beams, glass (how many windows are
-- whole), over (the upper storeys reach out), bay (metres between windows).
local function house(c, x0, z0, w, d, floors, seed, o)
    local x1, z1 = x0 + w, z0 + d
    for f = 0, floors - 1 do
        local y = f * 4
        local out = if o.over and f > 0 then 1 else 0
        local a0, b0, a1, b1 = x0 - out, z0 - out, x1 + out, z1 + out
        local wall = if f == 0 then o.low or o.wall else o.wall
        c:put(a0, y, b0, a1, y + 4, b1, wall)
        c:put(a0 + 1, y, b0 + 1, a1 - 1, y + 3, b1 - 1, AIR)
        c:put(a0, y + 3, b0, a1, y + 4, b1, FLOOR)
        if o.beams and (f > 0 or not o.low) then
            for _, x in { a0, a1 - 1 } do
                for _, z in { b0, b1 - 1 } do
                    c:put(x, y, z, x + 1, y + 4, z + 1, FRAME)
                end
            end
            for x = a0 + 4, a1 - 4, 4 do
                c:put(x, y, b0, x + 1, y + 3, b0 + 1, FRAME)
                c:put(x, y, b1 - 1, x + 1, y + 3, b1, FRAME)
            end
            for z = b0 + 4, b1 - 4, 4 do
                c:put(a0, y, z, a0 + 1, y + 3, z + 1, FRAME)
                c:put(a1 - 1, y, z, a1, y + 3, z + 1, FRAME)
            end
            c:put(a0, y + 3, b0, a1, y + 4, b0 + 1, FRAME)
            c:put(a0, y + 3, b1 - 1, a1, y + 4, b1, FRAME)
        end
        -- windows, some whole, some broken
        local bay = o.bay or 4
        local function window(x, z, ax)
            local h = hash(x * 3 + seed, z * 7, f)
            local code = if h < (o.glass or 0.5) then GLASS else AIR
            local wide = o.wide or 1
            if h < 0.93 then
                if ax then
                    c:put(x, y + 1, z, x + wide, y + (o.tall or 2), z + 1, code)
                else
                    c:put(x, y + 1, z, x + 1, y + (o.tall or 2), z + wide, code)
                end
            end
        end
        for x = a0 + 2, a1 - 2 - (o.wide or 1), bay do
            window(x, b0, true)
            window(x, b1 - 1, true)
        end
        for z = b0 + 2, b1 - 2 - (o.wide or 1), bay do
            window(a0, z, false)
            window(a1 - 1, z, false)
        end
    end
    -- doors front and back
    local mx, mz = x0 + w // 2, z0 + d // 2
    if hash(seed, 1, 1) < 0.5 then
        c:put(mx, 0, z0, mx + 2, 3, z0 + 1, AIR)
        c:put(mx - 1, 0, z1 - 1, mx + 1, 3, z1, AIR)
    else
        c:put(x0, 0, mz, x0 + 1, 3, mz + 2, AIR)
        c:put(x1 - 1, 0, mz - 1, x1, 3, mz + 1, AIR)
    end
    for f = 0, floors - 1 - (if o.no_roof_way then 1 else 0) do
        if w >= 8 and d >= 6 then
            steps(c, x0 + 1, f * 4, if f % 2 == 0 then z0 + 1 else z1 - 2, false, FLOOR)
        end
    end
    return floors * 4
end

-- A pitched roof along x or z.
local function gable(c, x0, z0, x1, z1, y, code, gable_code)
    local along_x = x1 - x0 >= z1 - z0
    local half = (if along_x then z1 - z0 else x1 - x0) // 2
    for i = 0, half do
        if along_x then
            if z0 + i < z1 - i then
                c:put(x0, y + i, z0 + i, x1, y + i + 1, z1 - i, gable_code)
                c:put(x0 + 1, y + i, z0 + i, x1 - 1, y + i + 1, z1 - i, AIR)
                c:put(x0, y + i, z0 + i, x1, y + i + 1, z0 + i + 1, code)
                c:put(x0, y + i, z1 - i - 1, x1, y + i + 1, z1 - i, code)
            end
        elseif x0 + i < x1 - i then
            c:put(x0 + i, y + i, z0, x1 - i, y + i + 1, z1, gable_code)
            c:put(x0 + i, y + i, z0 + 1, x1 - i, y + i + 1, z1 - 1, AIR)
            c:put(x0 + i, y + i, z0, x0 + i + 1, y + i + 1, z1, code)
            c:put(x1 - i - 1, y + i, z0, x1 - i, y + i + 1, z1, code)
        end
    end
    return y + half + 1
end

local function ball(c, x, y, z, r, code, low)
    for yy = low or -r, r do
        local a = math.sqrt(math.max(0, r * r - yy * yy))
        for zz = -math.floor(a), math.floor(a) do
            local b = math.floor(math.sqrt(math.max(0, a * a - zz * zz)))
            c:put(x - b, y + yy, z + zz, x + b + 1, y + yy + 1, z + zz + 1, code)
        end
    end
end

local function lamp(c, x, z, tall)
    c:put(x, 0, z, x + 1, tall or 4, z + 1, FRAME)
    c:put(x, tall or 4, z, x + 1, (tall or 4) + 1, z + 1, LIGHT)
end

local function lamps(c, tall)
    for _, x in { 22, 42, 53, 73 } do
        for _, z in { 12, 34, 62, 84 } do
            if hash(x, z, 5) < 0.75 then
                lamp(c, x, z, tall)
            end
        end
    end
end

---------------------------------------------------------------- Harrowgate: timber and plaster

function M.harrowgate(c, breathe)
    streets(c, c.street)
    lots(function(x, z, i, k)
        local seed = i * 10 + k
        if i == 3 and k == 2 then
            -- the church: a long nave and a steeple
            c:put(x + 5, 0, z, x + 17, 9, z + 17, STONE)
            c:put(x + 6, 0, z + 1, x + 16, 9, z + 16, AIR)
            for w = z + 2, z + 13, 4 do
                c:put(x + 5, 3, w, x + 6, 7, w + 2, GLASS)
                c:put(x + 16, 3, w, x + 17, 7, w + 2, GLASS)
            end
            gable(c, x + 5, z, x + 17, z + 17, 9, ROOF, STONE)
            c:put(x, 0, z + 5, x + 7, 24, z + 12, STONE)
            c:put(x + 1, 0, z + 6, x + 6, 24, z + 11, AIR)
            for f = 6, 18, 6 do
                c:put(x, f, z + 5, x + 7, f + 1, z + 12, FLOOR)
            end
            c:put(x, 19, z + 7, x + 7, 22, z + 10, AIR)
            c:put(x + 2, 19, z + 5, x + 5, 22, z + 12, AIR)
            for s = 0, 3 do
                c:put(x + s, 24 + s * 3, z + 5 + s, x + 7 - s, 27 + s * 3, z + 12 - s, ROOF)
            end
            c:put(x, 0, z + 7, x + 7, 4, z + 10, AIR)
            c:building(x, z + 5, x + 7, z + 12, 37, "steeple")
            c:building(x + 5, z, x + 17, z + 17, 17, "church")
            c:nest(x + 11, 0, z + 8)
        elseif hash(seed, 2, 0) < 0.68 then
            -- two houses side by side
            for n = 0, 1 do
                local hx, w = x + 1 + n * 9, 7
                local f = 2 + math.floor(hash(seed, n, 3) * 2)
                local deep = 11 + math.floor(hash(seed, n, 4) * 5)
                w = 8
                hx = x + n * 9
                local top = house(c, hx, z + 1, w, deep - 1, f, seed + n, { wall = WALL, low = if hash(seed, n, 9) < 0.6 then STONE else WALL, beams = true, glass = 0.5 })
                top = gable(c, hx, z + 1, hx + w, z + deep, top, ROOF, WALL)
                c:building(hx, z + 1, hx + w, z + deep, top, "house")
            end
        else
            -- a big inn whose upper storeys reach out
            local top = house(c, x + 2, z + 2, 13, 13, 3, seed, { wall = WALL, low = STONE, beams = true, over = true, glass = 0.5 })
            top = gable(c, x + 1, z + 1, x + 16, z + 16, top, ROOF, WALL)
            c:building(x + 1, z + 1, x + 16, z + 16, top, "inn")
        end
        if (i == 1 and k == 1) or (i == 4 and k == 1) or (i == 1 and k == 4) then
            c:nest(x + 4, 0, z + 5)
        end
    end, breathe)
    -- the market in the middle: stalls and a well
    for n = 0, 7 do
        local x, z = 43 + (n % 2) * 7, 26 + n * 6
        if z < 44 or z > 52 then
            for _, q in { { 0, 0 }, { 3, 0 }, { 0, 3 }, { 3, 3 } } do
                c:put(x + q[1], 0, z + q[2], x + q[1] + 1, 3, z + q[2] + 1, FRAME)
            end
            c:put(x, 3, z, x + 4, 4, z + 4, CLOTH)
            c:put(x + 1, 0, z, x + 3, 1, z + 1, FLOOR)
        end
    end
    c:put(46, 0, 46, 50, 1, 50, STONE)
    c:put(47, 0, 47, 49, 1, 49, AIR)
    -- a palisade with four gates
    for n = 0, S - 1 do
        if (n < 42 or n >= 54) and hash(n, 1, 7) < 0.93 then
            local h = 4 + math.floor(hash(n, 2, 7) * 2)
            for _, e in { 0, S - 1 } do
                c:put(n, 0, e, n + 1, h, e + 1, FRAME)
                c:put(e, 0, n, e + 1, h, n + 1, FRAME)
            end
        end
    end
    lamps(c, 4)
end

---------------------------------------------------------------- Rootholm: a town in giant trees

function M.rootholm(c, breathe)
    streets(c, c.street)
    local DECK = 11
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 100
        local mx, mz = x + 8, z + 8
        if (i + k) % 2 == 0 then
            -- a tree as wide as a house, steps winding round it, a deck above
            local tall = 27 + math.floor(hash(seed, 1, 1) * 8)
            c:put(mx - 2, 0, mz - 2, mx + 3, tall, mz + 3, FRAME)
            for _, r in { { -3, 0 }, { 3, 0 }, { 0, -3 }, { 0, 3 } } do
                c:put(mx + r[1], 0, mz + r[2], mx + r[1] + 1, 3, mz + r[2] + 1, FRAME)
            end
            ball(c, mx, tall, mz, 8, CLOTH, -4)
            c:put(mx - 2, tall - 6, mz - 2, mx + 3, tall + 3, mz + 3, FRAME)
            for _, r in { { -7, 3 }, { 7, -3 }, { 2, 7 }, { -3, -7 } } do
                ball(c, mx + r[1], tall - 4, mz + r[2], 4, CLOTH, -2)
            end
            c:put(mx - 6, DECK - 1, mz - 6, mx + 7, DECK, mz + 7, FLOOR)
            -- a ring of cells around the trunk, one step up at each
            local ring = {}
            for a = -3, 3 do table.insert(ring, { a, -3 }) end
            for a = -2, 3 do table.insert(ring, { 3, a }) end
            for a = 2, -3, -1 do table.insert(ring, { a, 3 }) end
            for a = 2, -2, -1 do table.insert(ring, { -3, a }) end
            for s = 0, DECK - 1 do
                local q = ring[s + 1]
                c:put(mx + q[1], 0, mz + q[2], mx + q[1] + 1, s + 6, mz + q[2] + 1, AIR)
                c:put(mx + q[1], math.max(0, s - 1), mz + q[2], mx + q[1] + 1, s + 1, mz + q[2] + 1, FLOOR)
            end
            -- a cabin on the deck and a rail
            c:put(mx + 3, DECK, mz - 6, mx + 7, DECK + 4, mz + 2, WALL)
            c:put(mx + 4, DECK, mz - 5, mx + 6, DECK + 3, mz + 1, AIR)
            c:put(mx + 4, DECK, mz + 1, mx + 5, DECK + 2, mz + 2, AIR)
            c:put(mx + 6, DECK + 1, mz - 3, mx + 7, DECK + 2, mz - 1, GLASS)
            c:put(mx + 2, DECK + 4, mz - 7, mx + 8, DECK + 5, mz + 3, ROOF)
            for a = -6, 6, 3 do
                c:put(mx - 6, DECK, mz + a, mx - 5, DECK + 1, mz + a + 1, TRIM)
            end
            c:building(x, z, x + LOT, z + LOT, 47, "tree")
            -- bridges to the trees beside it
            for _, w in { { 1, 1 }, { 1, -1 } } do
                local ni, nk = i + w[1], k + w[2]
                if LOTS[ni] and LOTS[nk] then
                    local tx, tz = LOTS[ni] + 8, LOTS[nk] + 8
                    local n = math.max(math.abs(tx - mx), math.abs(tz - mz))
                    for t = 6, n - 6 do
                        local bx, bz = math.round(mx + (tx - mx) * t / n), math.round(mz + (tz - mz) * t / n)
                        c:put(bx, DECK - 1, bz, bx + 2, DECK, bz + 2, FLOOR)
                    end
                end
            end
        else
            -- log cabins under a roof of moss
            local f = 1 + math.floor(hash(seed, 2, 2) * 2)
            local w = 11 + math.floor(hash(seed, 3, 2) * 4)
            local top = house(c, x + 2, z + 3, w, 10, f, seed, { wall = WALL, glass = 0.5, bay = 4, no_roof_way = true })
            top = gable(c, x + 1, z + 2, x + 3 + w, z + 14, top, ROOF, WALL)
            c:building(x + 1, z + 2, x + 3 + w, z + 14, top, "cabin")
            if (i == 1 and k == 2) or (i == 4 and k == 3) or (i == 3 and k == 4) or (i == 2 and k == 1) then
                c:nest(x + 8, 0, z + 8)
            end
        end
    end, breathe)
    for n = 1, 30 do
        -- roots, stumps and glowing caps between
        local x, z = math.floor(hash(n, 1, 21) * 92) + 2, math.floor(hash(n, 2, 21) * 92) + 2
        if c:get(x, 0, z) == AIR and c:get(x, 1, z) == AIR then
            if n % 3 == 0 then
                c:put(x, 0, z, x + 1, 2, z + 1, TRIM)
                c:put(x, 2, z, x + 1, 3, z + 1, LIGHT)
            else
                c:put(x, 0, z, x + 2, 1, z + 1, FRAME)
            end
        end
    end
end

---------------------------------------------------------------- Cinderforge: brick and iron

function M.cinderforge(c, breathe)
    streets(c, c.street)
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 200
        local r = hash(seed, 1, 1)
        if r < 0.4 or (i == 2 and k == 2) then
            -- a foundry hall with a saw-tooth roof and a chimney
            c:put(x, 0, z, x + 17, 10, z + 13, WALL)
            c:put(x + 1, 0, z + 1, x + 16, 10, z + 12, AIR)
            for a = 0, 16, 4 do
                c:put(x + a, 0, z, x + a + 1, 10, z + 1, FRAME)
                c:put(x + a, 0, z + 12, x + a + 1, 10, z + 13, FRAME)
                if a < 16 then
                    c:put(x + a + 1, 3, z, x + a + 4, 7, z + 1, if hash(seed, a, 2) < 0.6 then GLASS else AIR)
                    c:put(x + a + 1, 3, z + 12, x + a + 4, 7, z + 13, if hash(seed, a, 3) < 0.6 then GLASS else AIR)
                    for s = 0, 3 do
                        c:put(x + a + s, 10 + s, z, x + a + s + 1, 11 + s, z + 13, ROOF)
                    end
                    c:put(x + a + 3, 10, z + 1, x + a + 4, 13, z + 12, GLASS)
                end
            end
            c:put(x, 0, z + 4, x + 1, 5, z + 9, AIR)
            c:put(x + 16, 0, z + 4, x + 17, 5, z + 9, AIR)
            -- the furnace
            c:put(x + 7, 0, z + 5, x + 10, 4, z + 8, STONE)
            c:put(x + 8, 1, z + 5, x + 9, 2, z + 8, LIGHT)
            c:put(x + 1, 6, z + 6, x + 16, 7, z + 7, FRAME)
            c:building(x, z, x + 17, z + 13, 15, "foundry")
            c:put(x + 11, 0, z + 13, x + 15, 30, z + 17, WALL)
            c:put(x + 12, 0, z + 14, x + 14, 30, z + 16, AIR)
            c:put(x + 11, 28, z + 13, x + 15, 29, z + 17, FRAME)
            c:put(x + 11, 14, z + 13, x + 15, 15, z + 17, FRAME)
            c:building(x + 11, z + 13, x + 15, z + 17, 30, "chimney")
            c:put(x + 1, 0, z + 14, x + 8, 2, z + 16, TRIM)
        elseif r < 0.75 then
            -- workers' blocks, four or five storeys
            local f = 4 + math.floor(hash(seed, 2, 1) * 2)
            local top = house(c, x + 1, z + 1, 15, 14, f, seed, { wall = WALL, low = STONE, bay = 3, glass = 0.55, tall = 3 })
            c:put(x + 1, top, z + 1, x + 16, top + 1, z + 15, FRAME)
            c:put(x + 2, top, z + 2, x + 15, top + 1, z + 14, AIR)
            c:building(x + 1, z + 1, x + 16, z + 15, top + 1, "block")
        else
            -- a gas tank in an iron frame
            local mx, mz = x + 8, z + 8
            for y = 0, 13 do
                for zz = -6, 6 do
                    local w = math.floor(math.sqrt(math.max(0, 38 - zz * zz)))
                    c:put(mx - w, y, mz + zz, mx + w + 1, y + 1, mz + zz + 1, TRIM)
                    if y > 0 and y < 13 and math.abs(zz) < 6 then
                        local q = math.floor(math.sqrt(math.max(0, 27 - zz * zz)))
                        c:put(mx - q, y, mz + zz, mx + q + 1, y + 1, mz + zz + 1, AIR)
                    end
                end
            end
            c:put(mx - 1, 1, mz - 7, mx + 2, 4, mz - 4, AIR)
            c:put(mx - 1, 0, mz - 7, mx + 2, 1, mz - 6, FLOOR)
            for _, q in { { -7, -7 }, { 7, -7 }, { -7, 7 }, { 7, 7 } } do
                c:put(mx + q[1], 0, mz + q[2], mx + q[1] + 1, 17, mz + q[2] + 1, FRAME)
            end
            c:put(mx - 7, 16, mz - 7, mx + 8, 17, mz - 6, FRAME)
            c:put(mx - 7, 16, mz + 7, mx + 8, 17, mz + 8, FRAME)
            c:put(mx - 7, 16, mz - 7, mx - 6, 17, mz + 8, FRAME)
            c:put(mx + 7, 16, mz - 7, mx + 8, 17, mz + 8, FRAME)
            c:building(mx - 7, mz - 7, mx + 8, mz + 8, 17, "tank")
        end
        if (i == 1 and k == 1) or (i == 4 and k == 2) or (i == 1 and k == 4) or (i == 3 and k == 4) then
            c:nest(x + 8, if r >= 0.75 then 1 else 0, z + 3)
        end
    end, breathe)
    -- a railway on pillars over the wide road
    for z = 2, 93, 7 do
        c:put(45, 0, z, 46, 7, z + 1, FRAME)
        c:put(50, 0, z, 51, 7, z + 1, FRAME)
        c:put(45, 6, z, 51, 7, z + 1, FRAME)
    end
    c:put(45, 7, 0, 51, 8, 40, FLOOR)
    c:put(45, 7, 47, 51, 8, 96, FLOOR)
    c:put(46, 8, 0, 47, 9, 38, FRAME)
    c:put(49, 8, 0, 50, 9, 38, FRAME)
    c:put(46, 8, 55, 50, 11, 66, TRIM)
    c:put(47, 9, 56, 49, 11, 65, AIR)
    lamps(c, 5)
end

---------------------------------------------------------------- Sunspire: sun-dried clay

function M.sunspire(c, breathe)
    streets(c, c.street)
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 300
        if i == 2 and k == 3 then
            -- the great dome and its two spires
            c:put(x, 0, z, x + 17, 9, z + 17, STONE)
            c:put(x + 1, 0, z + 1, x + 16, 9, z + 16, AIR)
            c:put(x, 8, z, x + 17, 9, z + 17, STONE)
            ball(c, x + 8, 9, z + 8, 7, ROOF, 0)
            ball(c, x + 8, 9, z + 8, 6, AIR, -1)
            c:put(x + 8, 16, z + 8, x + 9, 19, z + 9, TRIM)
            for a = 3, 13, 5 do
                c:put(x + a, 0, z, x + a + 2, 5, z + 1, AIR)
                c:put(x + a, 0, z + 16, x + a + 2, 5, z + 17, AIR)
                c:put(x, 3, z + a, x + 1, 6, z + a + 2, AIR)
            end
            c:building(x, z, x + 17, z + 17, 20, "dome")
            c:nest(x + 8, 0, z + 8)
        elseif (i == 1 and k == 3) or (i == 3 and k == 3) then
            local mx, mz = x + 6, z + 6
            c:put(mx, 0, mz, mx + 6, 26, mz + 6, WALL)
            c:put(mx + 1, 0, mz + 1, mx + 5, 26, mz + 5, AIR)
            for f = 8, 24, 8 do
                c:put(mx - 1, f, mz - 1, mx + 7, f + 1, mz + 7, STONE)
            end
            c:put(mx, 25, mz, mx + 6, 29, mz + 6, WALL)
            c:put(mx, 26, mz + 1, mx + 6, 28, mz + 5, AIR)
            c:put(mx + 1, 26, mz, mx + 5, 28, mz + 6, AIR)
            ball(c, mx + 2, 29, mz + 2, 3, ROOF, 0)
            c:put(mx + 2, 33, mz + 2, mx + 3, 35, mz + 3, TRIM)
            c:put(mx + 2, 0, mz, mx + 4, 3, mz + 1, AIR)
            c:building(mx - 1, mz - 1, mx + 7, mz + 7, 36, "spire")
        else
            -- flat houses, each storey smaller than the one below
            local f = 2 + math.floor(hash(seed, 1, 1) * 3)
            local x0, z0, w, d = x, z, LOT, LOT
            local top = 0
            for n = 0, f - 1 do
                local y = n * 4
                c:put(x0, y, z0, x0 + w, y + 4, z0 + d, WALL)
                c:put(x0 + 1, y, z0 + 1, x0 + w - 1, y + 3, z0 + d - 1, AIR)
                c:put(x0 + 1, y + 3, z0 + 1, x0 + w - 1, y + 4, z0 + d - 1, FLOOR)
                for a = 2, w - 3, 3 do
                    if hash(seed + n, a, 2) < 0.7 then
                        c:put(x0 + a, y + 1, z0, x0 + a + 1, y + 2, z0 + 1, AIR)
                        c:put(x0 + a, y + 1, z0 + d - 1, x0 + a + 1, y + 2, z0 + d, AIR)
                    end
                end
                -- a low wall round the roof, beam ends below it
                c:put(x0, y + 4, z0, x0 + w, y + 5, z0 + d, WALL)
                c:put(x0 + 1, y + 4, z0 + 1, x0 + w - 1, y + 5, z0 + d - 1, AIR)
                for a = 1, w - 2, 3 do
                    c:put(x0 + a, y + 3, z0 - 1, x0 + a + 1, y + 4, z0, FRAME)
                end
                top = y + 5
                local cut = 3 + math.floor(hash(seed, n, 4) * 2)
                if hash(seed, n, 5) < 0.5 then
                    x0 += cut
                end
                if hash(seed, n, 6) < 0.5 then
                    z0 += cut
                end
                w -= cut
                d -= cut
            end
            for n = 0, f - 1 do
                -- a way up, clear of the storey above
                c:put(x + LOT - 3, 0, z + 6, x + LOT - 1, 3, z + 7, AIR)
            end
            steps(c, x + 6, 0, z + 9, false, FLOOR)
            c:put(x + 7, 0, z, x + 9, 3, z + 1, AIR)
            c:put(x, 0, z + 11, x + 1, 3, z + 13, AIR)
            if hash(seed, 7, 7) < 0.45 then
                ball(c, x + 5, 5, z + 4, 3, ROOF, 0)
            end
            -- an awning over the door
            c:put(x + 5, 4, z - 3, x + 12, 5, z, CLOTH)
            c:put(x + 5, 0, z - 3, x + 6, 4, z - 2, FRAME)
            c:put(x + 11, 0, z - 3, x + 12, 4, z - 2, FRAME)
            c:building(x, z, x + LOT, z + LOT, top, "house")
        end
        if (i == 1 and k == 1) or (i == 4 and k == 1) or (i == 4 and k == 4) then
            c:nest(x + 3, 0, z + 3)
        end
    end, breathe)
    -- the town wall, with a gate on each side
    for _, e in { 0, S - 2 } do
        for _, r in { { 0, 43 }, { 53, S } } do
            c:put(r[1], 0, e, r[2], 7, e + 2, WALL)
            c:put(e, 0, r[1], e + 2, 7, r[2], WALL)
        end
        c:put(43, 5, e, 53, 7, e + 2, STONE)
        c:put(e, 5, 43, e + 2, 7, 53, STONE)
    end
    for n = 0, S - 1, 2 do
        for _, e in { 0, S - 1 } do
            c:put(n, 7, e, n + 1, 8, e + 1, WALL)
            c:put(e, 7, n, e + 1, 8, n + 1, WALL)
        end
    end
    lamps(c, 3)
end

---------------------------------------------------------------- Frostport: concrete and glass

function M.frostport(c, breathe)
    streets(c, c.street)
    c:pave(47, 0, 49, S, "snow")
    c:pave(0, 47, S, 49, "snow")
    lots(function(x, z, i, k)
        local seed = i * 10 + k + 400
        local mid = math.abs(i - 2.5) + math.abs(k - 2.5)
        local f = math.floor(if mid < 1.5 then 8 + hash(seed, 1, 1) * 3 elseif mid < 2.5 then 5 + hash(seed, 1, 1) * 3 else 3 + hash(seed, 1, 1) * 2)
        local x0, z0, w, d = x + 1, z + 1, 15, 15
        local ruin = hash(seed, 2, 2) < 0.3 -- its top is torn open
        for n = 0, f - 1 do
            local y = n * 4
            c:put(x0, y, z0, x0 + w, y + 3, z0 + d, if n == 0 then WALL else GLASS)
            c:put(x0 + 1, y, z0 + 1, x0 + w - 1, y + 3, z0 + d - 1, AIR)
            c:put(x0, y + 3, z0, x0 + w, y + 4, z0 + d, FLOOR)
            for _, a in { 0, 4, 10, 14 } do
                for _, e in { 0, 14 } do
                    c:put(x0 + a, y, z0 + e, x0 + a + 1, y + 4, z0 + e + 1, FRAME)
                    c:put(x0 + e, y, z0 + a, x0 + e + 1, y + 4, z0 + a + 1, FRAME)
                end
            end
            -- the core: lifts, and steps round it
            c:put(x0 + 6, y, z0 + 6, x0 + 9, y + 4, z0 + 9, WALL)
            steps(c, x0 + 4, y, if n % 2 == 0 then z0 + 4 else z0 + 10, false, FLOOR)
            for a = 1, 13 do
                if n > 0 and hash(seed + n, a, 6) < 0.16 then
                    local e = if a % 2 == 0 then 0 else 14
                    if a ~= 4 and a ~= 10 then
                        c:put(x0 + a, y, z0 + e, x0 + a + 1, y + 3, z0 + e + 1, AIR)
                        c:put(x0 + 14 - e, y, z0 + a, x0 + 15 - e, y + 3, z0 + a + 1, AIR)
                    end
                end
            end
        end
        c:put(x0 + 5, 0, z0, x0 + 10, 3, z0 + 1, AIR)
        c:put(x0 + 5, 0, z0 + 14, x0 + 10, 3, z0 + 15, AIR)
        c:put(x0 + 1, 1, z0, x0 + 4, 3, z0 + 1, GLASS)
        c:put(x0 + 11, 1, z0, x0 + 14, 3, z0 + 1, GLASS)
        local top = f * 4
        if ruin then
            for a = 0, 14 do
                for b = 0, 14 do
                    local cut = math.floor(hash(a // 3, b // 3, seed) * 6 + (a + b) * 0.25)
                    c:put(x0 + a, top - cut, z0 + b, x0 + a + 1, top, z0 + b + 1, AIR)
                end
            end
        else
            c:put(x0, top, z0, x0 + w, top + 1, z0 + d, ROOF)
            c:put(x0 + 4, top, z0 + 10, x0 + 9, top + 1, z0 + 11, AIR)
            c:put(x0 + 4, top, z0 + 4, x0 + 9, top + 1, z0 + 5, AIR)
            if f >= 8 and f < 10 then
                c:put(x0 + 7, top, z0 + 7, x0 + 8, top + 7, z0 + 8, FRAME)
                c:put(x0 + 7, top + 7, z0 + 7, x0 + 8, top + 8, z0 + 8, LIGHT)
            end
        end
        c:building(x0, z0, x0 + w, z0 + d, math.min(48, top + 1), "tower")
        if (i == 1 and k == 1) or (i == 4 and k == 1) or (i == 2 and k == 3) or (i == 4 and k == 4) then
            c:nest(x0 + 11, 0, z0 + 7)
        end
    end, breathe)
    -- cars left where they stopped, and drifts of ice
    for n = 1, 16 do
        local along = n % 2 == 0
        local a = 4 + math.floor(hash(n, 1, 41) * 84)
        local b = 43 + math.floor(hash(n, 2, 41) * 8)
        if a < 40 or a > 56 then
            local x, z = if along then a else b, if along then b else a
            c:put(x, 0, z, x + (if along then 4 else 2), 1, z + (if along then 2 else 4), if n % 3 == 0 then TRIM else FRAME)
            c:put(x + (if along then 1 else 0), 1, z + (if along then 0 else 1), x + (if along then 3 else 2), 2, z + (if along then 2 else 3), GLASS)
        end
    end
    for n = 1, 14 do
        local x, z = 43 + math.floor(hash(n, 3, 41) * 9), 2 + math.floor(hash(n, 4, 41) * 90)
        if n % 2 == 0 then
            x, z = z, x
        end
        if c:get(x, 0, z) == AIR then
            c:put(x, 0, z, x + 2, 1, z + 2, CLOTH)
            c:put(x, 1, z, x + 1, 2, z + 1, CLOTH)
        end
    end
    lamps(c, 6)
end

return M
