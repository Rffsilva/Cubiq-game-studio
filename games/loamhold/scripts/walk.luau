-- Walking over whole 1 m blocks, for townsfolk and raiders. The engine's own
-- walkers (game.walk_to) do not find ways up a step of a whole block, so the
-- way is found here, on a map of one height per metre, and the walker is moved
-- along it. A walker is any table with an `id`.
-- world: none

local land = require("land")
local nodes = require("nodes")
local W = {}

-- What a building says of a cell: false (blocked), a height, or nil (the land).
local rule = function()
    return nil
end
function W.setup(fn)
    rule = fn
end

---------------------------------------------------------------- the map

local OFF = 4096
local map, fresh = {}, 0 -- heights known, thrown away every few seconds
local STAND_IN = { log = true, bush = true, water = true }

local function height(x, z)
    local key = (x + OFF) * 8192 + z + OFF
    local h = map[key]
    if h == nil then
        h = rule(x, z)
        if h == nil then
            h = nodes.ground(x + 0.5, z + 0.5) or false
            if h and (STAND_IN[land.name(x, h, z)] or h < 0) then
                h = false
            end
        end
        map[key] = h
    end
    return h
end
W.height = height

function W.changed()
    map, fresh = {}, game.time()
end

local WAYS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.42, 1, 3 }, { 1, -1, 1.42, 1, 4 }, { -1, 1, 1.42, 2, 3 }, { -1, -1, 1.42, 2, 4 } }

-- From a place to within `near` of another: a list of { x, z }, and whether it
-- gets there (else it ends as close as it could come).
local function find(from, to, near, most)
    local sx, sz = math.floor(from.x), math.floor(from.z)
    local function guess(x, z)
        local dx, dz = math.abs(x + 0.5 - to.x), math.abs(z + 0.5 - to.z)
        return math.max(dx, dz) + 0.42 * math.min(dx, dz)
    end
    -- a binary heap of nodes by cost
    local heap, n = {}, 0
    local function push(node)
        n += 1
        local i = n
        while i > 1 do
            local up = i // 2
            if heap[up].f <= node.f then
                break
            end
            heap[i] = heap[up]
            i = up
        end
        heap[i] = node
    end
    local function pop()
        local top, last = heap[1], heap[n]
        heap[n] = nil
        n -= 1
        if n > 0 then
            local i = 1
            while true do
                local c = i * 2
                if c > n then
                    break
                end
                if c < n and heap[c + 1].f < heap[c].f then
                    c += 1
                end
                if heap[c].f >= last.f then
                    break
                end
                heap[i] = heap[c]
                i = c
            end
            heap[i] = last
        end
        return top
    end
    local first = { x = sx, z = sz, y = height(sx, sz) or from.y, g = 0 }
    first.h = guess(sx, sz)
    first.f = first.h
    push(first)
    local best = first
    local seen = { [(sx + OFF) * 8192 + sz + OFF] = 0 }
    local looked = 0
    while n > 0 do
        local c = pop()
        local ckey = (c.x + OFF) * 8192 + c.z + OFF
        if not c.old and seen[ckey] >= c.g then
            c.old = true
            looked += 1
            if c.h < best.h then
                best = c
            end
            if c.h <= near or looked >= most then
                break
            elseif looked % 250 == 0 then
                coroutine.yield() -- the rest next tick
            end
            local open = { false, false, false, false }
            for i, w in WAYS do
                -- not across a corner
                if i <= 4 or (open[w[4]] and open[w[5]]) then
                    local x, z = c.x + w[1], c.z + w[2]
                    local y = height(x, z)
                    if y and y - c.y <= 1.05 and c.y - y <= 3 then
                        if i <= 4 then
                            open[i] = true
                        end
                        local key = (x + OFF) * 8192 + z + OFF
                        local g = c.g + w[3] + math.abs(y - c.y) * 0.5
                        if not seen[key] or g < seen[key] then
                            seen[key] = g
                            local h = guess(x, z)
                            push({ x = x, z = z, y = y, g = g, h = h, f = g + h * 1.25, from = c })
                        end
                    end
                end
            end
        end
    end
    local way = {}
    local c = best
    while c do
        table.insert(way, 1, { c.x + 0.5, c.z + 0.5 })
        c = c.from
    end
    if #way > 1 then
        table.remove(way, 1)
    end
    return way, best.h <= near + 0.01
end
W.find = find

---------------------------------------------------------------- the walkers

local walking = {} -- walker -> true
local asked, head = {}, 1
local job -- the search going on

function W.halt(w)
    walking[w] = nil
    w.way, w.to = nil, nil
end

-- Put a walker somewhere at once.
function W.place(w, pos, yaw)
    W.halt(w)
    w.at = { x = pos.x, y = pos.y, z = pos.z }
    game.move(w.id, w.at, yaw)
end

function W.face(w, to)
    local e = game.entity(w.id)
    if e then
        w.yaw = math.deg(math.atan2(to.z - e.pos.z, to.x - e.pos.x))
        game.move(w.id, e.pos, w.yaw)
    end
end

-- Walk to within `near` of a place at `speed`. "there" once there, "stuck"
-- when there is no way (the walker is then as close as it could come).
function W.go(w, e, pos, near, speed, most)
    local dx, dz = pos.x - e.pos.x, pos.z - e.pos.z
    if dx * dx + dz * dz <= near * near and math.abs(pos.y - e.pos.y) < 5 then
        W.halt(w)
        w.short = nil
        return "there"
    end
    w.speed = speed
    if w.to and (w.to.x - pos.x) ^ 2 + (w.to.z - pos.z) ^ 2 < 1 then
        if w.way then
            return "walking"
        elseif w.asked then
            return "waiting"
        elseif w.short and game.time() < w.again then
            return "stuck"
        end
    end
    if not w.asked then
        w.asked = true
        table.insert(asked, w)
    end
    w.to, w.near, w.most = pos, near, most or 2200
    return if w.way then "walking" else "waiting"
end

local tick = 0
game.on("tick", function(dt)
    tick += 1
    local now = game.time()
    if now > fresh + 4 then
        W.changed()
    end
    -- one search at a time, a long one over several ticks
    if job then
        local ok, err = coroutine.resume(job)
        if not ok then
            error(err)
        elseif coroutine.status(job) == "dead" then
            job = nil
        end
    end
    while not job and asked[head] do
        local w = asked[head]
        asked[head] = false
        head += 1
        w.asked = nil
        local e = w.to and game.entity(w.id)
        if e then
            w.asked = true
            job = coroutine.create(function()
                local to = w.to
                local way, all = find(e.pos, to, math.max(0.75, w.near), w.most)
                w.asked = nil
                if w.to ~= to or not game.entity(w.id) then
                    return -- called off meanwhile
                end
                w.way, w.k = way, 1
                w.short = not all
                w.again = game.time() + 3 + (w.id % 7) * 0.2
                local here = game.entity(w.id).pos
                w.at = { x = here.x, y = here.y, z = here.z }
                walking[w] = true
            end)
            local ok, err = coroutine.resume(job)
            if not ok then
                error(err)
            elseif coroutine.status(job) == "dead" then
                job = nil
            end
            break
        end
    end
    if not asked[head] and head > 1 then
        asked, head = {}, 1
    end
    for w in walking do
        if not game.entity(w.id) then
            walking[w] = nil
            continue
        end
        local way = w.way
        local at = w.at
        local left = w.speed * dt
        while left > 0 do
            local q = way[w.k]
            local dx, dz = q[1] - at.x, q[2] - at.z
            local d = math.sqrt(dx * dx + dz * dz)
            if d <= left then
                at.x, at.z = q[1], q[2]
                left -= d
                w.k += 1
                if not way[w.k] then
                    break
                end
            else
                at.x += dx / d * left
                at.z += dz / d * left
                w.yaw = math.deg(math.atan2(dz, dx))
                left = 0
            end
        end
        local y = height(math.floor(at.x), math.floor(at.z))
        if y then
            at.y += math.clamp(y + 0.02 - at.y, -9 * dt, 7 * dt)
        end
        if not way[w.k] then
            walking[w] = nil
            w.way = nil
            game.move(w.id, at, w.yaw)
        elseif (tick + w.id) % 2 == 0 then
            game.move(w.id, at, w.yaw)
        end
    end
end)

return W
