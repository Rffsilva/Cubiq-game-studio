-- The dead of the five cities: what they are, what they notice, and how a
-- crowd of them finds its way.
-- world: none
--
-- No zombie looks for a path of its own. Each city keeps one map of steps to
-- the nearest player, spread out from the players over the city's grid
-- (streets, floors, steps, drops), a few milliseconds each tick. A wall may be
-- walked "through" at a price, so when there is no better way they break it.
-- Every zombie just goes to the best cell beside it: two hundred cost little
-- more than ten.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local city = require("city")
local C = require("combat")
local moves = require("moves")

local M = {}
local S, H = city.S, city.H
local AIR, OTHER = 0, city.CODE.OTHER
local host = {} -- give, xp, flag, break_other, note: set by main

C.FOES.zombie, C.FOES.nest = true, true

-- wreck: harm to a wall with each blow. sight: how far they notice someone.
local KINDS = {
    walker = { name = "Walker", hp = 40, damage = 8, speed = 1.7, every = 1.4, wreck = 14, sight = 15, xp = 8 },
    runner = { name = "Runner", hp = 26, damage = 6, speed = 4.3, every = 1, wreck = 8, sight = 20, xp = 10 },
    spitter = { name = "Spitter", hp = 45, damage = 9, speed = 1.6, every = 2.8, wreck = 10, sight = 20, range = 16, rig = "zombie_spitter", xp = 14 },
    brute = { name = "Brute", hp = 280, damage = 22, speed = 2.2, every = 2, wreck = 90, sight = 16, scale = 1.5, reach = 2.4, rig = "zombie_brute", xp = 40 },
}
M.KINDS = KINDS
M.cap = 60 -- how many walk at once for one player; each friend adds 15
local POOL = 120 -- how many a city has in all
local NEST_HP = 350

local all = {} -- entity id -> zombie
local count = 0
local active = {} -- city id -> { c, dist, back, left, nests }
M.stats = { field_ms = 0, field_cells = 0, think_ms = 0, move_ms = 0 }

---------------------------------------------------------------- the way to the players

local FAR = 65535

local function enter_cost(c, x, y, z)
    -- what it costs to step into a cell: more where something must be broken
    local cost = 1
    for up = 0, 1 do
        local code = c:get(x, y + up, z)
        if code ~= AIR then
            cost += 5 + math.min(24, c.hp[code] // 5)
        end
    end
    return cost
end

local DIRS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

-- Spread out from the players. Runs as a coroutine, some cells a tick.
local function spread(a, starts, rest)
    local c, dist = a.c, a.back
    local cells = c.cells
    buffer.fill(dist, 0, 255)
    local buckets, top = {}, 0
    local function push(at, cost)
        if cost < 220 and cost < buffer.readu16(dist, at * 2) then
            buffer.writeu16(dist, at * 2, cost)
            local b = buckets[cost]
            if b then
                b[#b + 1] = at
            else
                buckets[cost] = { at }
            end
            if cost > top then
                top = cost
            end
        end
    end
    for _, at in starts do
        push(at, 0)
    end
    local readu8, readu16 = buffer.readu8, buffer.readu16
    local LAYER = S * S
    local looked, cost = 0, 0
    while cost <= top do
        local bucket = buckets[cost]
        local i = 1
        while bucket and bucket[i] do
            local at = bucket[i]
            i += 1
            if readu16(dist, at * 2) ~= cost then
                continue
            end
            looked += 1
            if looked % 40 == 0 then
                rest()
            end
            local y = at // LAYER
            local z = (at - y * LAYER) // S
            local x = at - y * LAYER - z * S
            -- what it costs to come into this cell from beside it
            local low, high = readu8(cells, at), if y < H - 1 then readu8(cells, at + LAYER) else 0
            local into = cost + 1
            local shut = low ~= AIR or high ~= AIR
            if low ~= AIR then
                into += 5 + math.min(24, c.hp[low] // 5)
            end
            if high ~= AIR then
                into += 5 + math.min(24, c.hp[high] // 5)
            end
            for d = 1, 4 do
                local nx, nz = x + DIRS[d][1], z + DIRS[d][2]
                if nx >= 0 and nz >= 0 and nx < S and nz < S then
                    local column = nz * S + nx
                    -- from one lower (a step up) to three higher (a drop)
                    for ny = math.max(0, y - 1), math.min(H - 3, if shut then y else y + 3) do
                        local to = ny * LAYER + column
                        if ny == 0 or readu8(cells, to - LAYER) ~= AIR then
                            local open = readu8(cells, to) == AIR and readu8(cells, to + LAYER) == AIR
                            if ny == y then
                                push(to, into) -- open, or to be broken on the way
                            elseif open and ny < y then
                                if not shut and readu8(cells, to + 2 * LAYER) == AIR then
                                    push(to, into)
                                end
                            elseif open and ny > y then
                                local clear = true
                                for up = y + 2, ny + 1 do
                                    if readu8(cells, up * LAYER + z * S + x) ~= AIR then
                                        clear = false
                                        break
                                    end
                                end
                                if clear then
                                    push(to, into)
                                end
                            end
                        end
                    end
                end
            end
        end
        buckets[cost] = nil
        cost += 1
    end
    a.dist, a.back = a.back, a.dist
    a.looked = looked
    a.fresh = game.time()
end

-- The cell a player stands in, or the floor below them.
local function cell_of(c, pos)
    local x, z = math.floor(pos.x - c.ox), math.floor(pos.z - c.oz)
    if x < -14 or z < -14 or x > S + 13 or z > S + 13 then
        return nil
    end
    x, z = math.clamp(x, 0, S - 1), math.clamp(z, 0, S - 1)
    local y = math.clamp(math.floor(pos.y - c.oy + 0.3), 0, H - 3)
    while y > 0 and c:get(x, y - 1, z) == AIR do
        y -= 1
    end
    return (y * S + z) * S + x
end

---------------------------------------------------------------- noise

-- Something loud: who hears it comes looking.
city.on_noise = function(c, pos, far)
    local a = active[c.id]
    if not a then
        return
    end
    for id in a.z do
        local z = all[id]
        if z.state == "idle" and (z.x - pos.x) ^ 2 + (z.z - pos.z) ^ 2 < far * far then
            z.wake = math.min(z.wake or math.huge, game.time() + 0.2 + game.random() * 1.5)
        end
    end
    a.loud = game.time()
end

local function rouse(z)
    if z.state ~= "hunt" then
        z.state = "hunt"
        z.lost = nil
        z.wake = nil
        -- a groan the others close by hear
        z.call = game.time() + 0.6 + game.random()
    end
end

---------------------------------------------------------------- coming and going

local function spawn(a, kind, x, y, z, how)
    local c = a.c
    local k = KINDS[kind]
    local scale = (k.scale or 1) * (0.94 + 0.12 * game.random())
    local pos = { x = c.ox + x + 0.5, y = c.oy + y, z = c.oz + z + 0.5 }
    local id = game.spawn({
        kind = "zombie", name = k.name, pos = pos, yaw = game.random(360), rig = k.rig or c.zombie, scale = if scale > 1.2 then scale else nil,
        props = { hp = k.hp, max_hp = k.hp, type = kind },
    })
    if not id then
        return nil
    end
    all[id] = {
        id = id, a = a, k = k, kind = kind, x = pos.x, y = pos.y, z = pos.z, yaw = game.random(360), state = how or "idle",
        speed = k.speed * (0.85 + 0.3 * game.random()), next = 0, think = game.random() * 0.25, side = (game.random() - 0.5) * 0.6,
        home = { x = pos.x, z = pos.z },
    }
    a.z[id] = true
    a.n += 1
    count += 1
    return id
end

local function gone(id)
    local z = all[id]
    if z then
        all[id] = nil
        z.a.z[id] = nil
        z.a.n -= 1
        count -= 1
    end
end

local function pick_kind()
    local hour = game.time_of_day() or 12
    local night = hour > 19 or hour < 5.5
    local r = game.random()
    if r < 0.05 then
        return "brute"
    elseif r < 0.15 then
        return "spitter"
    elseif r < (if night then 0.5 else 0.3) then
        return "runner"
    end
    return "walker"
end

-- A place to stand, in the streets or inside, away from every player.
local function somewhere(a, clear)
    local c = a.c
    for _ = 1, 12 do
        local x, z = game.random(2, S - 3), game.random(2, S - 3)
        local y = if game.random() < 0.4 then game.random(0, 3) * 4 else 0
        if c:get(x, y, z) == AIR and c:get(x, y + 1, z) == AIR and (y == 0 or c:get(x, y - 1, z) ~= AIR) then
            local pos = { x = c.ox + x, y = c.oy + y, z = c.oz + z }
            local ok = true
            for _, p in kit.players() do
                ok = ok and kit.dist(p.pos, pos) > clear
            end
            if ok then
                return x, y, z
            end
        end
    end
    return nil
end

local function open_city(c)
    local a = { c = c, z = {}, n = 0, left = POOL, nests = {}, dist = buffer.create(S * S * H * 2), back = buffer.create(S * S * H * 2), loud = -100, opened = game.time() }
    buffer.fill(a.dist, 0, 255)
    active[c.id] = a
    for _, n in c.nests do
        if not n.dead then
            local id = game.spawn({
                kind = "nest", name = "Nest", pos = { x = c.ox + n.x + 0.5, y = c.oy + n.y, z = c.oz + n.z + 0.5 }, model = "zombie_nest",
                size = { x = 1.8, y = 1.9, z = 1.8 }, props = { hp = NEST_HP, max_hp = NEST_HP },
            })
            if id then
                a.nests[id] = n
                n.light = game.light(id, 7, { color = "#9cff5a", strength = 1.2, flicker = 0.3, height = 1.6 })
            end
        end
    end
    return a
end

local function close_city(a)
    for id in table.clone(a.z) do
        gone(id)
        game.remove(id)
    end
    for id, n in a.nests do
        if n.light then
            game.unmark(n.light)
        end
        game.remove(id)
    end
    active[a.c.id] = nil
end

local function near_players(c, more)
    local list = {}
    for _, p in kit.players() do
        if not health.is_dead(p.id) and city.at(p.pos.x, p.pos.z, more) == c then
            table.insert(list, p)
        end
    end
    return list
end

-- Which cities are awake, and who comes out of the nests.
game.every(0.5, function()
    local now = game.time()
    for _, c in city.LIST do
        local a = active[c.id]
        if c.ready and not c.free then
            local close = near_players(c, 45)
            if not a and #close > 0 then
                a = open_city(c)
            elseif a and #close > 0 then
                a.seen = now
            elseif a and now - (a.seen or a.opened) > 25 then
                close_city(a)
                a = nil
            end
            if a and not a.quiet then
                local cap = M.cap + 15 * math.max(0, #close - 1)
                -- at first they stand about; later the nests send more
                local want = if now - a.opened < 12 then math.min(cap, 36) else 0
                for _ = 1, 5 do
                    if a.n < want and a.left > 0 then
                        local x, y, z = somewhere(a, 16)
                        if x and spawn(a, pick_kind(), x, y, z) then
                            a.left -= 1
                        end
                    end
                end
                if now - a.loud < 20 and now - (a.sent or 0) > 1.5 then
                    a.sent = now
                    for _, n in a.nests do
                        if a.n < cap and a.left > 0 then
                            local x, z = n.x + game.random(-2, 2), n.z + game.random(-2, 2)
                            if c:get(x, n.y, z) == AIR and c:get(x, n.y + 1, z) == AIR then
                                if spawn(a, pick_kind(), x, n.y, z, "hunt") then
                                    a.left -= 1
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end)

---------------------------------------------------------------- blows

local function bite(z, p)
    local now = game.time()
    if now < z.next then
        return
    end
    z.next = now + z.k.every
    moves.foe(z.id, "attack")
    game.after(0.35, function()
        local e = game.entity(p)
        if all[z.id] ~= z or not e or health.is_dead(p) then
            return
        end
        if (e.pos.x - z.x) ^ 2 + (e.pos.z - z.z) ^ 2 < ((z.k.reach or 1.7) + 0.5) ^ 2 and math.abs(e.pos.y - z.y) < 2.2 then
            sound.at(if z.kind == "brute" then "thump" else "zombie_bite", e.pos, 0.35)
            game.damage(p, z.k.damage, z.id)
        end
    end)
end

-- Break what is in the way: the cell ahead and the one above it.
local function bash(z, x, y, zz)
    local now = game.time()
    if now < z.next then
        return
    end
    z.next = now + z.k.every
    moves.foe(z.id, "attack")
    local c = z.a.c
    game.after(0.35, function()
        if all[z.id] ~= z then
            return
        end
        for up = 1, 0, -1 do
            local code = c:get(x, y + up, zz)
            local pos = { x = c.ox + x + 0.5, y = c.oy + y + up + 0.5, z = c.oz + zz + 0.5 }
            if code == OTHER then
                -- something a player built
                local at = ((y + up) * S + zz) * S + x
                local harm = (c.hurt[at] or 0) + z.k.wreck
                sound.at("dig", pos, 0.35, "bark")
                if harm >= c.hp[OTHER] then
                    c.hurt[at] = nil
                    host.break_other(c.ox + x, c.oy + y + up, c.oz + zz)
                else
                    c.hurt[at] = harm
                end
                return
            elseif code ~= AIR then
                city.hit(pos, 0.6, z.k.wreck, nil)
                return
            end
        end
    end)
end

local spat = {}
local function spit(z, e)
    local now = game.time()
    if now < z.next then
        return
    end
    z.next = now + z.k.every
    moves.foe(z.id, "attack")
    local from = { x = z.x, y = z.y + 1.5, z = z.z }
    local to = { x = e.pos.x, y = e.pos.y + 1.2, z = e.pos.z }
    local d = kit.dist(from, to)
    local t = d / 15
    local id = game.shoot({
        from = from, dir = { x = to.x - from.x, y = to.y - from.y + 0.5 * 9 * t * t, z = to.z - from.z }, speed = 15, gravity = 9, life = 3, owner = z.id,
        radius = 0.25, model = "p_spit", effect = "nature_hit", sound = "",
    })
    if id then
        spat[id] = z.k.damage
        sound.at("zombie_spit", from, 0.25)
    end
end
game.on("projectile_hit", function(hit)
    local harm = spat[hit.id]
    if harm then
        spat[hit.id] = nil
        local e = hit.target and game.entity(hit.target)
        sound.at("slime_squish", hit.pos, 0.25)
        if e and e.is_player then
            game.damage(hit.target, harm, hit.owner)
        end
    end
end)

---------------------------------------------------------------- one zombie decides

local AROUND = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }
local taken = {} -- cell -> how many stand in it, made new now and then

-- The best cell beside this one, by the map: its x, y, z and whether
-- something must be broken first.
local function best_step(z, x, y, zz)
    local c, dist = z.a.c, z.a.dist
    local here = buffer.readu16(dist, ((y * S + zz) * S + x) * 2)
    local best, bx, by, bz, shut = here + 6, nil, nil, nil, false
    local open = {}
    for i, w in AROUND do
        local nx, nz = x + w[1], zz + w[2]
        if nx >= 0 and nz >= 0 and nx < S and nz < S then
            -- never across a corner
            if i > 4 and not ((open[if w[1] > 0 then 1 else 2]) and open[if w[2] > 0 then 3 else 4]) then
                continue
            end
            for ny = math.min(y + 1, H - 3), math.max(0, y - 3), -1 do
                if ny == 0 or c:get(nx, ny - 1, nz) ~= AIR then
                    local at = (ny * S + nz) * S + nx
                    local free = c:get(nx, ny, nz) == AIR and c:get(nx, ny + 1, nz) == AIR
                    local d = buffer.readu16(dist, at * 2)
                    if free and ny > y and c:get(x, y + 2, zz) ~= AIR then
                        free = false
                        d = FAR
                    elseif free and ny < y then
                        for up = ny + 2, y + 1 do
                            if c:get(nx, up, nz) ~= AIR then
                                d = FAR
                            end
                        end
                    end
                    if i <= 4 and free and ny == y then
                        open[i] = true
                    end
                    if d < FAR and (free or (ny == y and i <= 4)) then
                        local cost = d + (if i > 4 then 0.4 else 0) + (if free then 0 else enter_cost(c, nx, ny, nz)) + math.min(4, (taken[at] or 0) * 1.5)
                        if cost < best and d <= here then
                            best, bx, by, bz, shut = cost, nx, ny, nz, not free
                        end
                    end
                    if free then
                        break
                    end
                end
            end
        end
    end
    return bx, by, bz, shut
end

local function think(z, now, players)
    local c = z.a.c
    local ail = C.status(z.id)
    if ail and (ail.stun > now or ail.root > now) then
        z.go = nil
        return
    end
    z.pace = if ail and ail.slow > now then ail.by else 1
    if z.fly then
        return
    end
    local near, d2 = nil, math.huge
    for _, p in players do
        local d = (p.pos.x - z.x) ^ 2 + (p.pos.z - z.z) ^ 2 + ((p.pos.y - z.y) * 1.5) ^ 2
        if d < d2 and not game.hidden(p.id) then
            near, d2 = p, d
        end
    end
    if z.wake and now >= z.wake then
        rouse(z)
    end
    if z.call and now >= z.call then
        z.call = nil
        if game.random() < 0.35 then
            sound.at("zombie_groan", { x = z.x, y = z.y + 1.5, z = z.z }, 0.2)
        end
        for id in z.a.z do
            local o = all[id]
            if o.state == "idle" and (o.x - z.x) ^ 2 + (o.z - z.z) ^ 2 < 36 then
                o.wake = o.wake or now + 0.5 + game.random()
            end
        end
    end
    if z.state == "idle" then
        if near and d2 < z.k.sight ^ 2 and now >= (z.look or 0) then
            z.look = now + 0.7
            if d2 < 9 or game.can_see({ x = z.x, y = z.y + 1.6, z = z.z }, near.id) then
                rouse(z)
                return
            end
        end
        -- shuffle about
        if not z.go and game.random() < 0.03 then
            local x, zz = math.floor(z.x - c.ox) + game.random(-1, 1), math.floor(z.z - c.oz) + game.random(-1, 1)
            local y = math.floor(z.y - c.oy + 0.3)
            if x >= 0 and zz >= 0 and x < S and zz < S and c:get(x, y, zz) == AIR and c:get(x, y + 1, zz) == AIR and (y == 0 or c:get(x, y - 1, zz) ~= AIR) then
                z.go = { x = c.ox + x + 0.5, y = c.oy + y, z = c.oz + zz + 0.5, slow = true }
            end
        end
        return
    end
    -- hunting
    if near then
        local reach = z.k.reach or 1.7
        local dy = math.abs(near.pos.y - z.y)
        if d2 < (reach * 1.05) ^ 2 + 1 and dy < 1.7 and (near.pos.x - z.x) ^ 2 + (near.pos.z - z.z) ^ 2 < reach * reach then
            z.go = nil
            z.face = near.pos
            bite(z, near.id)
            return
        elseif z.k.range and d2 < z.k.range ^ 2 and d2 > 16 then
            if now >= (z.look or 0) then
                z.look = now + 0.6
                z.sees = game.can_see({ x = z.x, y = z.y + 1.6, z = z.z }, near.id)
            end
            if z.sees then
                z.go = nil
                z.face = near.pos
                spit(z, near)
                return
            end
        end
    end
    if z.go and not z.go.shut then
        return -- on the way to the next cell
    end
    local x, y, zz = math.clamp(math.floor(z.x - c.ox), 0, S - 1), math.clamp(math.floor(z.y - c.oy + 0.3), 0, H - 3), math.clamp(math.floor(z.z - c.oz), 0, S - 1)
    local bx, by, bz, shut = best_step(z, x, y, zz)
    if bx then
        z.lost = nil
        local at = (by * S + bz) * S + bx
        if (taken[at] or 0) >= 2 and not shut then
            z.go = nil -- full: wait behind, looking at them
            z.face = near and near.pos
            return
        end
        taken[at] = (taken[at] or 0) + 1
        if shut then
            z.go = nil
            z.face = { x = c.ox + bx + 0.5, z = c.oz + bz + 0.5 }
            bash(z, bx, by, bz)
        else
            z.go = { x = c.ox + bx + 0.5 + z.side, y = c.oy + by, z = c.oz + bz + 0.5 + z.side * 0.7 }
        end
    else
        z.go = nil
        z.lost = z.lost or now
        if now - z.lost > 9 then
            z.state = "idle"
        end
    end
end

---------------------------------------------------------------- every tick

local turn = 0
game.on("tick", function(dt)
    if next(active) == nil then
        return
    end
    turn += 1
    local now = game.time()
    if turn % 12 == 0 then
        taken = {}
        for _, z in all do
            local c = z.a.c
            local at = (math.max(0, math.floor(z.y - c.oy + 0.3)) * S + math.floor(z.z - c.oz)) * S + math.floor(z.x - c.ox)
            taken[at] = (taken[at] or 0) + 1
        end
    end
    -- the maps, a few milliseconds a tick
    local t0 = game.clock()
    for _, a in active do
        if a.job then
            a.until_ms = game.clock() + 3.5
            local ok, err = coroutine.resume(a.job)
            if not ok then
                a.job = nil
                error(err)
            elseif coroutine.status(a.job) == "dead" then
                a.job = nil
            end
        elseif a.n > 0 and now - (a.fresh or 0) > 0.35 then
            local starts = {}
            for _, p in near_players(a.c, 14) do
                if not game.hidden(p.id) then
                    local at = cell_of(a.c, p.pos)
                    if at then
                        table.insert(starts, at)
                    end
                end
            end
            if #starts > 0 then
                a.job = coroutine.create(function()
                    spread(a, starts, function()
                        if game.clock() > a.until_ms then
                            coroutine.yield()
                        end
                    end)
                end)
            elseif not a.blank then
                a.blank = true
                buffer.fill(a.dist, 0, 255)
            end
            a.blank = #starts == 0 and a.blank or nil
        end
    end
    local t1 = game.clock()
    local lists = {}
    for id, a in active do
        lists[id] = near_players(a.c, 20)
    end
    for _, z in all do
        if now >= z.think then
            z.think = now + 0.2
            think(z, now, lists[z.a.c.id])
        end
    end
    local t2 = game.clock()
    for id, z in all do
        local c = z.a.c
        local moved = false
        local f = z.fly
        if f then
            -- thrown: until it lands or meets a wall
            f.y -= 24 * dt
            local nx, ny, nz = z.x + f.x * dt, z.y + f.y * dt, z.z + f.z * dt
            local gx, gz = math.clamp(math.floor(nx - c.ox), 0, S - 1), math.clamp(math.floor(nz - c.oz), 0, S - 1)
            if c:get(gx, math.max(0, math.floor(z.y - c.oy + 0.5)), gz) == AIR then
                z.x, z.z = math.clamp(nx, c.ox + 0.3, c.ox + S - 0.3), math.clamp(nz, c.oz + 0.3, c.oz + S - 0.3)
            else
                f.x, f.z = 0, 0
                gx, gz = math.clamp(math.floor(z.x - c.ox), 0, S - 1), math.clamp(math.floor(z.z - c.oz), 0, S - 1)
            end
            local floor = c.oy
            for y = math.clamp(math.floor(z.y - c.oy + 0.3), 0, H - 1), 1, -1 do
                if c:get(gx, y - 1, gz) ~= AIR then
                    floor = c.oy + y
                    break
                end
            end
            if ny <= floor and f.y < 0 then
                z.y, z.fly, z.go = floor, nil, nil
            else
                z.y = ny
            end
            moved = true
        elseif z.go then
            local g = z.go
            local dx, dz = g.x - z.x, g.z - z.z
            local d = math.sqrt(dx * dx + dz * dz)
            local step = z.speed * (z.pace or 1) * (if g.slow then 0.5 else 1) * dt
            if d <= step then
                z.x, z.z, z.y = g.x, g.z, g.y
                z.go = nil
                z.think = math.min(z.think, now) -- the next cell at once
            else
                z.x += dx / d * step
                z.z += dz / d * step
                z.yaw = math.deg(math.atan2(dz, dx))
                if g.y > z.y then
                    z.y = math.min(g.y, z.y + 7 * dt)
                elseif g.y < z.y and d < 0.6 then
                    z.y = math.max(g.y, z.y - 10 * dt)
                end
            end
            moved = true
        elseif z.face then
            z.yaw = math.deg(math.atan2(z.face.z - z.z, z.face.x - z.x))
            z.face = nil
            moved = true
        end
        if moved and (id + turn) % 2 == 0 then
            if game.entity(id) then
                game.move(id, { x = z.x, y = z.y, z = z.z }, z.yaw)
            else
                gone(id) -- taken away by something else
            end
        end
    end
    local t3 = game.clock()
    local s = M.stats
    s.field_ms, s.think_ms, s.move_ms = s.field_ms * 0.95 + (t1 - t0) * 0.05, s.think_ms * 0.95 + (t2 - t1) * 0.05, s.move_ms * 0.95 + (t3 - t2) * 0.05
    for _, a in active do
        s.field_cells = a.looked or 0
    end
end)

-- The floor under a zombie may be gone.
city.on_change = function(c)
    local a = active[c.id]
    for id in if a then a.z else {} do
        local z = all[id]
        local x, y, zz = math.floor(z.x - c.ox), math.floor(z.y - c.oy + 0.3), math.floor(z.z - c.oz)
        if not z.fly and y > 0 and c:get(x, y - 1, zz) == AIR then
            z.fly = { x = 0, y = 0, z = 0 }
        end
    end
end

-- Knocked back or thrown (combat.luau asks): true if it is one of ours.
C.mover = function(id, v)
    local z = all[id]
    if z then
        local k = if z.kind == "brute" then 0.35 else 1
        z.fly = { x = v.x * k, y = math.max(2, v.y * k), z = v.z * k }
        return true
    end
    return false
end

---------------------------------------------------------------- hurt and dead

kit.on("damage", function(id, _, by)
    local z = all[id]
    if z then
        if by and z.state == "idle" then
            rouse(z)
        end
    elseif by then
        local e = game.entity(id)
        if e and e.kind == "nest" then
            for _, a in active do
                if a.nests[id] then
                    a.loud = game.time()
                    city.on_noise(a.c, e.pos, 40)
                end
            end
        end
    end
end)

local corpses = 0
kit.on("death", function(id, by)
    local z = all[id]
    if z then
        gone(id)
        local pos = { x = z.x, y = z.y, z = z.z }
        sound.at("zombie_die", pos, 0.2)
        if corpses < 24 then
            corpses += 1
            local e = game.entity(id)
            local body = game.spawn({ kind = "corpse", pos = pos, yaw = z.yaw, rig = e.rig, scale = e.scale })
            if body then
                pcall(game.play, body, "die")
            end
            game.after(2.6, function()
                corpses -= 1
                if body then
                    game.effect("dust", { x = pos.x, y = pos.y + 0.3, z = pos.z }, { x = 0, y = 1, z = 0 }, "dirt")
                    game.remove(body)
                end
            end)
        end
        if by and game.entity(by) and game.entity(by).is_player then
            game.track("zombie_fell", by)
            host.fell(by, z.kind, pos, z.k.xp)
        end
        return
    end
    for _, a in active do
        local n = a.nests[id]
        if n then
            local e = game.entity(id)
            a.nests[id] = nil
            n.dead = true
            game.track("nest_gone", if by and kit.is_player(by) then by else nil)
            if n.light then
                game.unmark(n.light)
            end
            game.effect("nature_burst", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
            sound.at("nest_burst", e.pos, 0.4)
            local left = 0
            for _ in a.nests do
                left += 1
            end
            a.left = math.max(0, a.left - 20)
            for _, p in near_players(a.c, 30) do
                if left > 0 then
                    host.note(p.id, "A nest is gone. " .. left .. " left in " .. a.c.name .. ".", 5)
                end
            end
            if left == 0 then
                a.quiet = true
                a.c.free = true
                for zid in table.clone(a.z) do
                    game.after(game.random() * 2.5, function()
                        if all[zid] then
                            game.damage(zid, 9999, nil)
                        end
                    end)
                end
                for _, p in near_players(a.c, 30) do
                    host.freed(p.id, a.c)
                end
                game.after(6, function()
                    if active[a.c.id] == a then
                        close_city(a)
                    end
                end)
                -- the dead come back in the end
                game.after(1500, function()
                    a.c.free = nil
                    for _, m in a.c.nests do
                        m.dead = nil
                    end
                end)
            end
            return
        end
    end
end)

---------------------------------------------------------------- for the others

function M.setup(h)
    host = h
end

-- What a player in or near a city should know: nests and dead about.
function M.report(pos)
    local c = city.at(pos.x, pos.z, 20)
    local a = c and active[c.id]
    if not a then
        return c, nil
    end
    local n = 0
    for _ in a.nests do
        n += 1
    end
    return c, { nests = n, near = a.n, loud = game.time() - a.loud < 20 }
end

function M.count()
    return count
end

-- One of the dead at a place in a city (the developer menu); nil if there is no room.
function M.put(c, kind, pos)
    local x, y, z = math.floor(pos.x) - c.ox, math.floor(pos.y + 0.5) - c.oy, math.floor(pos.z) - c.oz
    if y < 0 or c:get(x, y, z) ~= AIR or c:get(x, y + 1, z) ~= AIR then
        return nil
    end
    return spawn(active[c.id] or open_city(c), kind, x, y, z, "hunt")
end

-- For load tests: this many awake in the streets at once.
function M.crowd(c, n, kind)
    local a = active[c.id] or open_city(c)
    a.seen = game.time()
    M.cap = math.max(M.cap, n)
    local function more()
        for _ = 1, 4 do
            if a.n < n then
                local x, y, z = somewhere(a, 8)
                if x then
                    spawn(a, kind or pick_kind(), x, y, z, "hunt")
                end
            end
        end
        if a.n < n and active[c.id] == a then
            game.after(0, more)
        end
    end
    more()
end
M.all = all

-- The world is closed: main.luau takes the bodies away.
function M.clear()
    for _, a in table.clone(active) do
        close_city(a)
    end
    table.clear(all)
end

return M
