-- world: none
-- The dungeon generator of the original, number for number: the same theme, level and seed give the same floor there and here.
-- Rooms, spawns and features are lists; a room's `id` counts from 0 as in the original, `map.rooms[id + 1]` is the room.
local DB = require("db")
local Gen = {W = 88, H = 54}
local floor, max, min = math.floor, math.max, math.min
local bxor, lshift, rshift, extract = bit32.bxor, bit32.lshift, bit32.rshift, bit32.band

-- xorshift32 ------------------------------------------------------------------------------------------------------------
local Rng = {}
Rng.__index = Rng
Gen.Rng = Rng
-- a * b modulo 2^32: the full product does not fit a number.
local function mul(a, b)
    a, b = a % 4294967296, b % 4294967296
    local hi, lo = floor(a / 65536), a % 65536
    return ((hi * b) % 65536 * 65536 + lo * b) % 4294967296
end
function Rng.new(seed)
    local x = (mul(seed, 2654435761) + 1013904223) % 4294967296
    x = bxor(x, rshift(x, 15))
    x = mul(x, 2246822519)
    x = bxor(x, rshift(x, 13))
    return setmetatable({s = x ~= 0 and x or 1}, Rng)
end
function Rng:next()
    local x = self.s
    x = bxor(x, lshift(x, 13))
    x = bxor(x, rshift(x, 17))
    x = bxor(x, lshift(x, 5))
    self.s = x
    return x
end
function Rng:int(lo, hi) if hi <= lo then return lo end return lo + self:next() % (hi - lo + 1) end
function Rng:chance(percent) return self:next() % 100 < percent end
function Rng:pick(list) return list[self:next() % #list + 1] end
-- The order of the keys is the original's: a Luau table forgets it.
local ORDER = {"combat", "ambush", "trap", "rest", "grunt", "champion", "elite"}
function Rng:weighted(weights)
    local total, keys = 0, {}
    for _, k in ORDER do if weights[k] then total += weights[k] table.insert(keys, k) end end
    local roll = self:next() % max(total, 1)
    for _, k in keys do
        roll -= weights[k]
        if roll < 0 then return k end
    end
    return keys[1]
end
function Rng:shuffled(list)
    local out = table.clone(list)
    for i = #out - 1, 1, -1 do
        local j = self:next() % (i + 1)
        out[i + 1], out[j + 1] = out[j + 1], out[i + 1]
    end
    return out
end

-- The Deep's rules (deep_config.gd) ---------------------------------------------------------------------------------------
local Deep = {}
Gen.Deep = Deep
function Deep.cfg() return DB.get("dungeons/deep_config") end
function Deep.curse_count(depth)
    local c = Deep.cfg()
    if depth < c.curse_from_depth then return 0 end
    return depth >= c.second_curse_from_depth and 2 or 1
end
-- {id, name, line, icon, percent} of each curse of a run, drawn from its seed.
function Deep.curses(depth, seed)
    local c, out = Deep.cfg(), {}
    local n = Deep.curse_count(depth)
    if n == 0 then return out end
    local order = Rng.new(seed * 64 + depth * 131 + 7000003):shuffled({1, 2, 3, 4, 5})
    for k = 1, n do
        local i = order[k]
        out[k] = {id = c.curse_ids[i], name = c.curse_names[i], icon = c.curse_icons[i], percent = c.curse_percents[i],
            line = (string.gsub(string.gsub(c.curse_lines[i], "%%d", tostring(c.curse_percents[i])), "%%%%", "%%"))}
        out[out[k].id] = out[k]
    end
    return out
end
function Deep.clock(depth, seed)
    local c, sand = Deep.cfg(), Deep.curses(depth, seed).fast_sand
    return floor(c.clock_ticks * 100 / (sand and sand.percent or 100))
end
function Deep.week(unix) return floor((floor(unix / 86400) + 3) / 7) end
function Deep.weekly_seed(week) return (week * 104729 + 7919) * 2654435 % 999983 + 1 end
function Deep.theme(seed) return Gen.THEMES[Rng.new(seed * 64 + 9000011):int(0, #Gen.THEMES - 1) + 1] end
function Gen.daily_seed(day) return (day * 7919 + 104729) * 2654435 % 999983 + 1 end

Gen.THEMES = {"crypt", "graveyard", "warcamp", "troll_caverns", "ember_forge", "dragons_roost"}
function Gen.theme(id) return DB.get("dungeons/themes/" .. id) end
function Gen.level(theme, number)
    for _, v in theme.levels do
        local l = DB.ref(v)
        if l and l.level == number then return l end
    end
    return nil
end
function Gen.floor_of(theme, level) return table.find(theme.floor_levels, level) or 0 end
-- The named Fighters of a race, in the roster's order.
function Gen.race_fighter(race, key)
    local list = {}
    for _, v in DB.get("race_fighters/rules").fighters do
        local f = DB.ref(v)
        if f and f.race == race then table.insert(list, f) end
    end
    return list[key % #list + 1]
end

-- Rectangles: {x, y, w, h} in tiles ----------------------------------------------------------------------------------------
local function rect(x, y, w, h) return {x = x, y = y, w = w, h = h} end
local function grow(r, n) return rect(r.x - n, r.y - n, r.w + 2 * n, r.h + 2 * n) end
local function has(r, x, y) return x >= r.x and y >= r.y and x < r.x + r.w and y < r.y + r.h end
local function center(r) return {x = r.x + floor(r.w / 2), y = r.y + floor(r.h / 2)} end
Gen.grow, Gen.has, Gen.center = grow, has, center

local DIRS = {{1, 0}, {0, 1}, {-1, 0}, {0, -1}}
-- Everything here counts rooms from 0, so tables are filled from 0 too.
local function room_rect(t, kind, cell, rng)
    local lo, hi = t.room_size_min, t.room_size_max
    if kind == "chest" then lo = t.big_room_size_min
    elseif kind == "start" then hi = {x = lo.x + 2, y = lo.y + 2} end
    local m = t.room_margin
    local ax, ay = t.cell_size.x - 2 * m, t.cell_size.y - 2 * m
    local w = rng:int(lo.x, min(hi.x, ax))
    local h = rng:int(lo.y, min(hi.y, ay))
    local ox = rng:int(0, ax - w)
    local oy = rng:int(0, ay - h)
    return rect(cell.x * t.cell_size.x + m + ox, cell.y * t.cell_size.y + m + oy, w, h)
end
local function corridor(t, rects, cells, a, b, rng)
    local along = cells[a].y == cells[b].y
    local ax, cr, al, cl = "x", "y", "w", "h"
    if not along then ax, cr, al, cl = "y", "x", "h", "w" end
    local function bar(a0, alen, c0, clen) if along then return rect(a0, c0, alen, clen) end return rect(c0, a0, clen, alen) end
    local lo = cells[a][ax] < cells[b][ax] and a or b
    local hi = lo == a and b or a
    local w = t.corridor_width
    local half = floor(w / 2)
    local edge = max(cells[a][ax], cells[b][ax]) * t.cell_size[ax]
    local lo_end, hi_start = rects[lo][ax] + rects[lo][al], rects[hi][ax]
    local c_lo = rng:int(rects[lo][cr] + half, rects[lo][cr] + rects[lo][cl] - 1 - half)
    local c_hi = rng:int(rects[hi][cr] + half, rects[hi][cr] + rects[hi][cl] - 1 - half)
    local door_lo, door_hi = bar(lo_end, 1, c_lo - half, w), bar(hi_start - 1, 1, c_hi - half, w)
    return {a = a, b = b, rects = {bar(lo_end, edge + half + 1 - lo_end, c_lo - half, w), bar(edge - half, w, min(c_lo, c_hi) - half, math.abs(c_lo - c_hi) + w),
        bar(edge - half, hi_start - (edge - half), c_hi - half, w)}, door_a = lo == a and door_lo or door_hi, door_b = lo == a and door_hi or door_lo}
end

local function layout(t, lvl, rng)
    local cx, cy = t.cells.x, t.cells.y
    local cells, parent, index, n = {[0] = {x = 0, y = rng:int(0, cy - 1)}}, {[0] = -1}, {}, 1
    index[cells[0].y * 100 + cells[0].x] = 0
    local count, guard = rng:int(t.rooms_min, t.rooms_max), 0
    while n < count and guard < 500 do
        guard += 1
        local src
        if rng:chance(60) then src = n - 1 else src = rng:int(0, n - 1) end
        local free = {}
        for _, d in DIRS do
            local x, y = cells[src].x + d[1], cells[src].y + d[2]
            if x >= 0 and y >= 0 and x < cx and y < cy and not index[y * 100 + x] then table.insert(free, {x = x, y = y}) end
        end
        if #free > 0 then
            local c = rng:pick(free)
            index[c.y * 100 + c.x] = n
            cells[n], parent[n] = c, src
            n += 1
        end
    end
    if n < count then return nil end
    local depth, child, deepest = {[0] = 0}, {}, 0
    for i = 1, n - 1 do
        depth[i] = depth[parent[i]] + 1
        child[parent[i]] = true
        deepest = max(deepest, depth[i])
    end
    local chest = -1
    local target = deepest
    while chest < 0 and target + 1 >= t.min_path_rooms do
        local c = {}
        for i = 1, n - 1 do if depth[i] == target and not child[i] then table.insert(c, i) end end
        if #c > 0 then chest = rng:shuffled(c)[1] end
        target -= 1
    end
    if chest < 0 then return nil end
    local edges = {}
    for i = 1, n - 1 do table.insert(edges, {parent[i], i}) end
    for i = 0, n - 1 do
        for j = i + 1, n - 1 do
            if i ~= 0 and i ~= chest and j ~= chest and math.abs(cells[i].x - cells[j].x) + math.abs(cells[i].y - cells[j].y) == 1
                and parent[j] ~= i and parent[i] ~= j and rng:chance(t.loop_percent) then table.insert(edges, {i, j}) end
        end
    end
    local main, on_main, at = {}, {}, chest
    while at >= 0 do
        table.insert(main, 1, at)
        on_main[at] = true
        at = parent[at]
    end
    local kinds, rests = {}, 0
    for i = 0, n - 1 do
        local kind = i == 0 and "start" or i == chest and "chest" or rng:weighted(t.room_kind_weights)
        if kind == "rest" then
            rests += 1
            if rests > t.max_rest_rooms then kind = "combat" end
        end
        kinds[i] = kind
    end
    -- The mini-bosses take the deepest side rooms, then the main path's last ones.
    local keys, order = {}, {}
    for i = 1, n - 1 do if not on_main[i] then table.insert(keys, depth[i] * 1000 + i) end end
    table.sort(keys, function(a, b) return a > b end)
    for _, k in keys do table.insert(order, k % 1000) end
    for k = #main - 1, 2, -1 do table.insert(order, main[k]) end
    for k = 1, min(lvl.mini_bosses, #order) do kinds[order[k]] = "mini_boss" end
    local rects, corridors = {}, {}
    for i = 0, n - 1 do rects[i] = room_rect(t, kinds[i], cells[i], rng) end
    for _, e in edges do table.insert(corridors, corridor(t, rects, cells, e[1], e[2], rng)) end
    return {n = n, cells = cells, parent = parent, depth = depth, edges = edges, main = main, on_main = on_main, kinds = kinds, chest = chest, rects = rects, corridors = corridors}
end

-- What stands in the rooms ---------------------------------------------------------------------------------------------------
local function base_seed(map) return map.seed * 64 + map.attempt end
local function enemy_level(map, t, rank)
    return math.clamp(map.monster_level + (t.rank_level_offset[rank] or 0), 1, map.depth > 0 and Deep.cfg().max_enemy_level or t.max_enemy_level)
end
local function spawn(map, t, room, tile, rank, trigger, unit)
    local fl = Gen.floor_of(t, map.level)
    if rank == "champion" and not unit and map.depth == 0 and fl >= 1 and fl < t.champion_from_floor and map.monster_level < t.champion_min_monster_level then rank = "grunt" end
    local s = {room = room, tile = tile, unit = unit or t.race .. "_" .. rank, rank = rank, level = enemy_level(map, t, rank), trigger = trigger}
    if rank == "fighter" then
        local f = Gen.race_fighter(t.race, Rng.new(base_seed(map) + 4000037 + room * 31 + tile.x * 7 + tile.y):int(0, 1000))
        s.fighter = f and f.id
    end
    table.insert(map.spawns, s)
    return s
end
local function scatter(map, room, count, taken, rng)
    local r = map.rooms[room + 1].rect
    local doors = {}
    for _, c in map.corridors do
        if c.a == room then table.insert(doors, grow(c.door_a, 3)) elseif c.b == room then table.insert(doors, grow(c.door_b, 3)) end
    end
    local cands, out = {}, {}
    for y = r.y + 1, r.y + r.h - 2 do for x = r.x + 1, r.x + r.w - 2 do table.insert(cands, {x = x, y = y}) end end
    for _, t in rng:shuffled(cands) do
        if #out >= count then break end
        local ok = true
        for _, d in doors do if has(d, t.x, t.y) then ok = false break end end
        if ok then for _, o in taken do if math.abs(o.x - t.x) < 2 and math.abs(o.y - t.y) < 2 then ok = false break end end end
        if ok then
            table.insert(out, t)
            table.insert(taken, t)
        end
    end
    return out
end
local function party_count(t, map, n) return n + floor(n * (map.party_size - 1) * t.party_extra_percent / 100) end
local function room_count(t, map, kind, rng) local r = t.enemies_per_room[kind] return party_count(t, map, rng:int(r[1], r[2])) end
local function gold(t, coins, level, potions) return {coins = coins, value = t.coin_value_base + t.coin_value_per_level * level, potions = potions} end

local function chest_room(map, t, lvl, lay, room, taken, rng)
    local r = map.rooms[room + 1].rect
    local from, here = lay.cells[lay.parent[room]], lay.cells[room]
    local far = {x = here.x - from.x, y = here.y - from.y}
    map.far = far
    local mid = center(r)
    for slot = 0, map.party_size - 1 do
        local o = slot * 2 - (map.party_size - 1)
        local tile
        if far.x ~= 0 then tile = {x = far.x > 0 and r.x + r.w - 2 or r.x + 1, y = mid.y + o}
        else tile = {x = mid.x + o, y = far.y > 0 and r.y + r.h - 2 or r.y + 1} end
        table.insert(map.features, {kind = "chest", room = room, tile = tile, slot = slot})
        table.insert(taken, tile)
    end
    table.insert(taken, mid)
    if lvl.boss_room then
        local s = spawn(map, t, room, mid, "boss", "enter", rng:pick(t.bosses))
        s.drop = gold(t, Rng.new(base_seed(map) + 3000017 + room):int(t.boss_coins.x, t.boss_coins.y), s.level, t.boss_potions)
        return
    end
    spawn(map, t, room, mid, lvl.end_rank, "idle")
    for _, tile in scatter(map, room, party_count(t, map, lvl.end_escorts), taken, rng) do spawn(map, t, room, tile, rng:weighted(lvl.rank_weights), "idle") end
end
local function populate(map, t, lvl, lay, rng)
    local sc = center(map.rooms[1].rect)
    for _, d in {{-1, -1}, {1, -1}, {-1, 1}, {1, 1}} do table.insert(map.start_tiles, {x = sc.x + d[1], y = sc.y + d[2]}) end
    for i = 0, lay.n - 1 do
        local room = map.rooms[i + 1]
        local kind, taken = room.kind, i == 0 and table.clone(map.start_tiles) or {}
        local function pack(which, trigger)
            for _, tile in scatter(map, i, room_count(t, map, which, rng), taken, rng) do spawn(map, t, i, tile, rng:weighted(lvl.rank_weights), trigger) end
        end
        if kind == "combat" then pack("combat", "idle")
        elseif kind == "ambush" then pack("ambush", "ambush")
        elseif kind == "trap" then
            local r = grow(room.rect, -1)
            local rows = rng:int(t.trap_rows.x, t.trap_rows.y)
            for k = 0, rows - 1 do
                local y = r.y + floor((k + 1) * r.h / (rows + 1))
                for x = r.x + 1, r.x + r.w - 2 do
                    local tile = {x = x, y = y}
                    table.insert(taken, tile)
                    table.insert(map.features, {kind = "spikes", room = i, tile = tile, period = t.trap_period, up = t.trap_up_frames, phase = floor(k * t.trap_period / rows), row = k})
                end
            end
            pack("trap", "idle")
        elseif kind == "rest" then table.insert(map.features, {kind = "spring", room = i, tile = center(room.rect)})
        elseif kind == "mini_boss" then
            local mid = center(room.rect)
            local s = spawn(map, t, i, mid, lvl.mini_boss_rank, "idle")
            s.drop = gold(t, Rng.new(base_seed(map) + 2000003 + i):int(t.mini_boss_coins.x, t.mini_boss_coins.y), s.level, t.mini_boss_potions)
            s.mini = true
            table.insert(taken, mid)
            pack("mini_boss", "idle")
        elseif kind == "chest" then chest_room(map, t, lvl, lay, i, taken, rng) end
    end
end

-- The Deep's changes: Elite packs, the roaming Fighter, the boss's second -------------------------------------------------------
local function rerank(map, t, s, rank)
    s.rank, s.unit, s.level = rank, t.race .. "_" .. rank, enemy_level(map, t, rank)
end
local function where(list, fn) local out = {} for _, v in list do if fn(v) then table.insert(out, v) end end return out end
local function elite_pack(map, t, room, pack, twin)
    local D = Deep.cfg()
    local function plain(rank) return where(pack, function(s) return (not rank or s.rank == rank) and not s.drop end) end
    local elites = #where(pack, function(s) return s.rank == "elite" end)
    local got = elites > 0
    if twin then
        local rng = Rng.new(base_seed(map) + 5500013 + room)
        while elites < 2 do
            local pool = plain("grunt")
            if #pool == 0 then pool = plain("champion") end
            if #pool == 0 then break end
            rerank(map, t, rng:pick(pool), "elite")
            elites += 1
        end
        got = elites > 0
    end
    if not got then
        local rng = Rng.new(base_seed(map) + 5000011 + room)
        local pool = plain("grunt")
        if #pool == 0 then pool = plain() end
        if #pool == 0 then pool = pack end
        rerank(map, t, rng:pick(pool), "elite")
    end
    local grunts = 0
    for _, s in pack do
        if s.rank == "grunt" then
            grunts += 1
            if map.depth >= D.elite_from_depth and D.champion_every > 0 and grunts % D.champion_every == 0 then rerank(map, t, s, "champion") end
        end
    end
end
local function taken_in(map, room)
    local out = {}
    for _, s in map.spawns do if s.room == room then table.insert(out, s.tile) end end
    for _, f in map.features do if f.room == room then table.insert(out, f.tile) end end
    return out
end
local function deepen(map, t)
    local D = Deep.cfg()
    local twin = Deep.curses(map.depth, map.seed).twin_elites ~= nil
    if map.depth >= D.elite_from_depth or twin then
        for room = 0, #map.rooms - 1 do
            local pack = where(map.spawns, function(s) return s.room == room and (s.rank == "grunt" or s.rank == "champion" or s.rank == "elite") end)
            if #pack > 0 then elite_pack(map, t, room, pack, twin) end
        end
    end
    if map.depth >= D.roam_from_depth and #map.main_path >= 4 then
        local middle = #map.main_path - 2
        local first = Rng.new(base_seed(map) + 8000009):int(0, middle - 1)
        local home, spot
        for k = 0, middle - 1 do
            local room = map.main_path[2 + (first + k) % middle]
            local found = scatter(map, room, 1, taken_in(map, room), Rng.new(base_seed(map) + 8000009 + k))
            if found[1] then home, spot = room, found[1] break end
        end
        if not home then
            home = map.main_path[2 + first]
            spot = center(map.rooms[home + 1].rect)
        end
        spawn(map, t, home, spot, "fighter", "roam")
    end
    if map.depth % D.fighter_every == 0 and map.boss_room >= 0 then
        for _, tile in scatter(map, map.boss_room, 1, taken_in(map, map.boss_room), Rng.new(base_seed(map) + 6000023)) do
            spawn(map, t, map.boss_room, tile, "fighter", "enter")
        end
    end
end
-- The last Grunt of a pack of three or more carries a bow.
local function archers(map)
    local count, last = {}, {}
    for _, s in map.spawns do
        if s.rank ~= "boss" and s.rank ~= "fighter" then
            count[s.room] = (count[s.room] or 0) + 1
            if s.rank == "grunt" then last[s.room] = s end
        end
    end
    for room, s in last do if count[room] >= 3 then s.archer = true end end
end

function Gen.is_floor(map, x, y) return x >= 0 and y >= 0 and x < Gen.W and y < Gen.H and map.floor[y * Gen.W + x + 1] == 1 end
function Gen.room_at(map, x, y)
    for _, r in map.rooms do if has(r.rect, x, y) then return r end end
    return nil
end
-- opts: theme (id), level (1..4), seed, party, monster_level, depth
function Gen.make(o)
    local t = Gen.theme(o.theme)
    local lvl = t and Gen.level(t, o.level)
    if not lvl then return nil end
    for attempt = 0, 63 do
        local lay = layout(t, lvl, Rng.new(o.seed * 64 + attempt))
        if lay then
            local map = {theme = o.theme, level = o.level, seed = o.seed, attempt = attempt, party_size = math.clamp(o.party or 1, 1, 4), monster_level = o.monster_level or 1,
                depth = o.depth or 0, w = Gen.W, h = Gen.H, floor = table.create(Gen.W * Gen.H, 0), rooms = {}, corridors = lay.corridors, spawns = {}, features = {}, start_tiles = {},
                main_path = lay.main, start_room = 0, chest_room = lay.chest, boss_room = lvl.boss_room and lay.chest or -1, name = lvl.name}
            local function fill(r) for y = r.y, r.y + r.h - 1 do for x = r.x, r.x + r.w - 1 do map.floor[y * Gen.W + x + 1] = 1 end end end
            for i = 0, lay.n - 1 do
                fill(lay.rects[i])
                local links = {}
                for _, e in lay.edges do if e[1] == i then table.insert(links, e[2]) elseif e[2] == i then table.insert(links, e[1]) end end
                table.insert(map.rooms, {id = i, kind = lay.kinds[i], rect = lay.rects[i], cell = lay.cells[i], depth = lay.depth[i], main = lay.on_main[i] == true, links = links})
            end
            for i, c in map.corridors do
                c.loop = i > lay.n - 1
                for _, r in c.rects do fill(r) end
            end
            populate(map, t, lvl, lay, Rng.new(o.seed * 64 + attempt + 1000003))
            if map.depth > 0 then deepen(map, t) end
            archers(map)
            return map
        end
    end
    return nil
end
return Gen
