-- Where a world lies and what stands where in it. All worlds share one
-- endless land: each world gets a piece of its own, far from the others, that
-- begins in the kind of land the player chose. The lairs, dead cities and
-- ruins then look for a fair place around that start.
-- world: none
local M = {}

M.LIST = {
    { id = "overland", name = "The Overland", about = "Rolling grass and scattered trees. The kindest place to begin.", biome = "plains" },
    { id = "deepwood", name = "Deepwood", about = "Forest on every side: timber at your door, and dark under the leaves.", biome = "forest" },
    { id = "highcrags", name = "High Crags", about = "Steep mountains with coal and iron near the top. Mind your step.", biome = "mountains" },
    { id = "sunreach", name = "Sunreach", about = "Open desert. Wide views, little wood: look for trees early.", biome = "desert" },
    { id = "frostmark", name = "Frostmark", about = "Snow and pines, far from anywhere.", biome = "tundra" },
}
M.HARDS = {
    { id = "peaceful", name = "Peaceful", about = "No creatures come at night or underground, and you never starve.", harm = 0.6, calm = true },
    { id = "normal", name = "Normal", about = "The game as it is meant to be.", harm = 1 },
    { id = "hard", name = "Hard", about = "Creatures hit half again as hard, and you get hungry sooner.", harm = 1.5, hunger = 1.5 },
}
M.BY, M.HARD = {}, {}
for _, l in M.LIST do
    M.BY[l.id] = l
end
for _, h in M.HARDS do
    M.HARD[h.id] = h
end

-- The names in a layout, in the order they are saved, with their kind of
-- land, how far from the start they may be, and how much room they need.
local SITES = {
    { "harrow", "plains", 130, 24 }, { "bramble", "forest", 110, 24 }, { "crag", "mountains", 130, 24 }, { "dune", "desert", 130, 24 }, { "rime", "tundra", 130, 24 },
    { "harrowgate", "plains", 200, 62 }, { "rootholm", "forest", 200, 62 }, { "cinderforge", "mountains", 200, 62 }, { "sunspire", "desert", 200, 62 }, { "frostport", "tundra", 200, 62 },
    { "heart", nil, 280, 24 },
}

-- The land every world before 0.15 was in.
M.FIRST = {
    start = { 36, 18 },
    harrow = { 185, -215 }, bramble = { -80, -100 }, crag = { 55, 172 }, dune = { 182, 262 }, rime = { -160, 100 }, heart = { -4, -339 },
    harrowgate = { 100, -280 }, rootholm = { 0, -422 }, cinderforge = { -96, 222 }, sunspire = { -360, -140 }, frostport = { -190, 14 },
}

local function hash(a, b)
    local v = math.sin(a * 12.9898 + b * 78.233) * 43758.5453
    return v - math.floor(v)
end

-- A seed of letters or digits as a number.
local function number_of(text)
    local n = 7
    for i = 1, #text do
        n = (n * 31 + string.byte(text, i)) % 1000003
    end
    return n
end

local STEP, WIDE = 40, 16 -- the grid places are looked for on: 40 m apart, 16 each way

-- How uneven the ground is around a place, and how low it lies.
local function rough(ground, x, z, r)
    local low, high = math.huge, -math.huge
    for dx = -r, r, r do
        for dz = -r, r, r do
            local y = ground(x + dx + 0.5, z + dz + 0.5) or -20
            low, high = math.min(low, y), math.max(high, y)
        end
    end
    return high - low, low
end

-- same: how many of the eight places around the start must be the same kind of land.
local function try(want, sx, sz, ground, rest, same)
    if game.biome(sx, sz) ~= want then
        return nil
    end
    for k = 0, 7 do
        local a = k * math.pi / 4
        if game.biome(sx + math.cos(a) * 45, sz + math.sin(a) * 45) == want then
            same -= 1
        end
    end
    if same > 0 then
        return nil
    end
    local uneven, low = rough(ground, sx, sz, 6)
    if low < 1 or uneven > 9 then
        return nil
    end
    -- the kinds of land around
    local cells, seen = {}, {}
    for i = -WIDE, WIDE do
        for k = -WIDE, WIDE do
            local x, z = sx + i * STEP, sz + k * STEP
            local b = game.biome(x, z)
            local far = math.sqrt(i * i + k * k) * STEP
            if b then
                table.insert(cells, { x = x, z = z, biome = b, far = far })
                seen[b] = (seen[b] or 0) + 1
            end
        end
        rest()
    end
    for _, b in { "plains", "forest", "mountains", "desert", "tundra" } do
        if (seen[b] or 0) < 10 then
            return nil
        end
    end
    table.sort(cells, function(a, b)
        return if a.far ~= b.far then a.far < b.far elseif a.x ~= b.x then a.x < b.x else a.z < b.z
    end)
    local at, taken = { start = { sx, sz } }, { { sx, sz, 90 } }
    for _, s in SITES do
        local best, cost, looks = nil, nil, 0
        for _, c in cells do
            if c.far >= s[3] and (not s[2] or c.biome == s[2]) and looks < 14 then
                local clear = true
                for _, t in taken do
                    if math.abs(c.x - t[1]) < s[4] + t[3] + 6 and math.abs(c.z - t[2]) < s[4] + t[3] + 6 then
                        clear = false
                        break
                    end
                end
                if clear then
                    looks += 1
                    local bumps, deep = rough(ground, c.x, c.z, if s[4] > 30 then 40 else 13)
                    local bad = bumps + c.far * 0.03 + (if deep < 1 then 12 else 0)
                    if not cost or bad < cost then
                        best, cost = c, bad
                    end
                    rest()
                end
            end
        end
        if not best then
            return nil
        end
        at[s[1]] = { best.x, best.z }
        table.insert(taken, { best.x, best.z, s[4] })
    end
    return at
end

-- Find a piece of land for a new world. `ground(x, z)`: the height there;
-- rest(): called often, may wait for the next tick. Always the same piece for
-- the same kind of land and seed.
function M.find(land, seed, ground, rest)
    local want, n = M.BY[land].biome, number_of(land .. seed)
    for k = 1, 20000 do
        local a, r = hash(n, k) * math.pi * 2, 1600 + 9000 * hash(k, n)
        local at = try(want, math.floor(math.cos(a) * r), math.floor(math.sin(a) * r), ground, rest, if k < 8000 then 8 elseif k < 14000 then 5 else 0)
        if at then
            return at, k
        elseif k % 20 == 0 then
            rest()
        end
    end
    return M.FIRST, 0
end

local ORDER = { "start" }
for _, s in SITES do
    table.insert(ORDER, s[1])
end

function M.write(at)
    local out = {}
    for _, k in ORDER do
        table.insert(out, at[k][1] .. "," .. at[k][2])
    end
    return table.concat(out, " ")
end

function M.read(text)
    local at, i = {}, 0
    for x, z in string.gmatch(text, "(%-?%d+),(%-?%d+)") do
        i += 1
        at[ORDER[i]] = { tonumber(x), tonumber(z) }
    end
    return if i == #ORDER then at else nil
end

return M
