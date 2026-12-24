-- world: none
-- Flies, mice, and now and then a wasp: the one thing in the house that can hurt a cat.
local P, U = require("places"), require("util")
local Y = { flies = {}, mice = {}, wasps = {}, cats = nil, on_sting = nil }      -- `on_sting(p, from)`: a wasp got somebody
local near_cat

local function wings(id) game.play(id, U.rate < 1 and "fly_slow" or "fly") end

-- One of a list that is near some cat, but not under its nose: two times in three, else any
function near_cat(list, at, least)
    local who = {}
    for _, c in Y.cats do who[#who + 1] = c end
    local c, fit = U.pick(who), {}
    if not c then return end
    for _, q in list do
        local d = U.flat(at(q), c.pos)
        if d > least then fit[#fit + 1] = { d + (game.random(3) == 3 and game.random() * 60 or game.random() * 8), q } end
    end
    table.sort(fit, function(a, b) return a[1] < b[1] end)
    return fit[1] and fit[1][2]
end

function Y.spawn_fly(at)
    local r = near_cat(P.rooms, function(q) return U.v((q.lo[1] + q.hi[1]) / 2, 0, (q.lo[2] + q.hi[2]) / 2) end, 0)
    if not r then return end
    local pos = at or U.v(U.between(r.lo[1], r.hi[1]), U.between(3, 6), U.between(r.lo[2], r.hi[2]))
    if game.voxel(pos) then return end
    local id = game.spawn { kind = "fly", name = "fly", pos = pos, rig = "fly", model = "fly" }
    wings(id)
    Y.flies[id] = { room = r, pos = pos, state = "air", till = U.now() + U.between(3, 7), yaw = game.random(360), slot = "fly" .. id }
end

function Y.spawn_mouse(hole)
    local h = hole or near_cat(P.holes, function(q) return q end, 6)
    if not h then return end
    local id = game.spawn { kind = "mouse", name = "mouse", pos = U.v(h.x, 0.05, h.z), rig = "mouse", model = "mouse", yaw = U.yaw(h.dx, h.dz) }
    game.set_movement({ walk = 3, run = 7.6, jump = 0, height = 0.4, width = 0.5, step = 0.3 }, id)
    if U.rate < 1 then game.movement_effect(id, "focus", { speed = U.rate }) end
    Y.mice[id] = { home = h, alert = 0, trips = 2 + game.random(3), wait = 0.4, state = "peek" }
    return id
end

local function fly_tick(id, f, dt)
    local now, near, who = U.now(), 99, nil
    for p, c in Y.cats do
        local d = U.dist(c.pos, f.pos)
        if d < near then near, who = d, c end
    end
    if f.state == "sit" then
        if now > f.till or (near < 3.2 and who.speed > 4) or (near < 1.2 and who.speed > 0.5 and not who.creep) then
            f.state, f.till, f.to = "air", now + U.between(3, 8), nil
            wings(id)
            game.loop(f.slot, "fly_buzz", { at = id, volume = 0.7 })
        end
        return
    end
    game.loop(f.slot, "fly_buzz", { at = id, volume = 0.7, fade = 0.2 })
    if not f.to or U.dist(f.pos, f.to) < 0.5 or now > f.turn then
        local r = f.room
        f.to = U.v(U.between(r.lo[1], r.hi[1]), U.between(1.4, 4.6), U.between(r.lo[2], r.hi[2]))
        local d = U.dist(f.pos, f.to)
        if d > 7 then for _, k in { "x", "y", "z" } do f.to[k] = f.pos[k] + (f.to[k] - f.pos[k]) * 7 / d end end
        f.turn = now + U.between(0.6, 1.8)
        if now > f.till then                                            -- time to sit: on whatever is below
            local hit = game.raycast(f.pos, U.v(0, -1, 0), 11)
            if hit and hit.point.y > -0.3 then f.to, f.land, f.turn = U.v(f.pos.x, hit.point.y + 0.02, f.pos.z), true, now + 6 end
        end
    end
    local d = math.max(U.dist(f.pos, f.to), 0.01)
    local sp = math.min((f.land and 2.6 or 3.6) * dt, d)
    local wob = f.land and 0 or 0.9 * dt
    local n = U.v(f.pos.x + (f.to.x - f.pos.x) / d * sp + math.sin(now * 13 + id) * wob, f.pos.y + (f.to.y - f.pos.y) / d * sp + math.sin(now * 17 + id) * wob, f.pos.z + (f.to.z - f.pos.z) / d * sp + math.cos(now * 11 + id) * wob)
    if not f.land and game.voxel(n) then f.to = nil return end
    if math.abs(f.to.x - f.pos.x) + math.abs(f.to.z - f.pos.z) > 0.1 then f.yaw = U.turn(f.yaw, U.yaw(f.to.x - f.pos.x, f.to.z - f.pos.z), 540 * dt) end
    f.pos = n
    game.move(id, n, f.yaw)
    if f.land and d < 0.12 then
        f.state, f.land, f.to, f.till = "sit", nil, nil, now + U.between(5, 11)
        game.play(id, nil)
        game.end_loop(f.slot)
    end
end

local function flee(id, m, e)
    local best, far
    for _, h in P.holes do
        local d = U.flat(e.pos, h)
        for _, c in Y.cats do if U.flat(c.pos, h) < d then d = d + 14 end end
        if not best or d < far then best, far = h, d end
    end
    m.state, m.home, m.till, m.playing = "flee", best, U.now() + 14, false
    game.play(id, nil)
    game.sound("squeak", e.pos, 1.3)
    game.walk_to(id, U.v(best.x, 0, best.z), { run = true, later = true })
end

local function gone(id) Y.mice[id] = nil game.remove(id) end

local function mouse_tick(id, m, dt)
    local e = game.entity(id)
    if not e then Y.mice[id] = nil return end
    local now = U.now()
    -- What it notices: a running cat from far off, a walking one closer, a creeping one hardly at all
    local fear, near = 0, 99
    for p, c in Y.cats do
        local d = U.dist(c.pos, e.pos)
        near = math.min(near, d)
        if d < 13 and (d < 2 or game.can_see(id, p)) then
            local loud = c.speed > 5 and 2.6 or c.speed > 0.4 and (c.creep and 0.16 or 1.1) or 0.02
            if c.pouncing then loud = 0.6 end
            fear = fear + loud * (1 - d / 14) * (d < 4 and 1.5 or 1)
        end
    end
    if m.state == "flee" then
        if U.flat(e.pos, m.home) < 0.9 then gone(id)
        elseif now > m.till then if near > 8 then gone(id) else flee(id, m, e) end
        elseif not game.walking(id) and now > (m.again or 0) then m.again = now + 0.5 game.walk_to(id, U.v(m.home.x, 0, m.home.z), { run = true, later = true }) end
        return
    end
    m.alert = U.clamp(m.alert + (fear > 0.05 and fear or -0.25) * dt, 0, 1)
    if m.alert > 0.45 and not m.warned then m.warned = true game.float_text(id, "?", { color = "#FFE2A0", size = 40, height = 0.7, seconds = 1.2 })
    elseif m.alert < 0.2 then m.warned = false end
    if m.alert >= 1 then game.float_text(id, "!", { color = "#FF8060", size = 52, height = 0.7, seconds = 1 }) return flee(id, m, e) end
    if m.alert > 0.45 and m.state == "go" and not m.froze then m.froze = true game.stop(id) m.state, m.wait = "peek", 1.6 end
    if m.state == "go" then
        if not game.walking(id) or now > m.till then
            if m.last then gone(id) return end
            m.state, m.wait, m.froze = "nibble", U.between(4, 8), false
            game.stop(id)
            game.play(id, "nibble")
        end
        return
    end
    m.wait = m.wait - dt
    if m.wait > 0 then return end
    game.play(id, nil)
    m.trips, m.state, m.till = m.trips - 1, "go", now + 9
    if m.trips <= 0 then m.last = true game.walk_to(id, U.v(m.home.x, 0, m.home.z), { later = true })
    else
        local a, r = math.atan2(m.home.dz, m.home.dx) + U.between(-1.1, 1.1), U.between(3, 9)
        game.walk_to(id, U.v(m.home.x + math.cos(a) * r, 0, m.home.z + math.sin(a) * r), { later = true })
    end
end

-- The wasp drifts about until a cat is near. Then it stops in the air, buzzing (that is the warning), and darts at
-- where the cat stands. Too quick to dodge by looking; slow enough for a cat that focuses.
local WASP = { sees = 7.5, warn = 0.75, dart = 15, away = 3.5 }
function Y.spawn_wasp(at)
    local r = near_cat(P.rooms, function(q) return U.v((q.lo[1] + q.hi[1]) / 2, 0, (q.lo[2] + q.hi[2]) / 2) end, 0)
    if not r then return end
    local pos = at or U.v(U.between(r.lo[1], r.hi[1]), U.between(3, 5), U.between(r.lo[2], r.hi[2]))
    if game.voxel(pos) then return end
    for _, c in Y.cats do if U.dist(c.pos, pos) < 6 and not at then return end end
    local id = game.spawn { kind = "wasp", name = "wasp", pos = pos, rig = "wasp", model = "wasp" }
    wings(id)
    Y.wasps[id] = { room = r, pos = pos, state = "drift", till = U.now() + 2, turn = 0, yaw = 0, slot = "wasp" .. id, leaves = U.now() + 100 }
    return id
end

local function wasp_tick(id, w, dt)
    local now, near, who, prey = U.now(), 99, nil, nil
    for p, c in Y.cats do
        local d = U.dist(c.pos, w.pos)
        if d < near and not c.rest and not c.out then near, who, prey = d, p, c end
    end
    game.loop(w.slot, "wasp_buzz", { at = id, volume = w.state == "drift" and 0.8 or 1.5, fade = 0.15 })
    local speed, to = 2.6, w.to
    if w.state == "warn" then
        if not prey then w.state, w.till = "drift", now + 2 return end
        w.yaw = U.turn(w.yaw, U.yaw(prey.pos.x - w.pos.x, prey.pos.z - w.pos.z), 720 * dt)
        game.move(id, U.v(w.pos.x + math.sin(now * 60) * 0.04, w.pos.y + math.sin(now * 47) * 0.04, w.pos.z), w.yaw)
        if now > w.till then
            local d = math.max(near, 0.1)
            local aim = U.v(prey.pos.x, prey.pos.y + 0.5, prey.pos.z)
            w.state, w.till = "dart", now + (d + 2) / WASP.dart
            w.dir = U.v((aim.x - w.pos.x) / d, (aim.y - w.pos.y) / d, (aim.z - w.pos.z) / d)
        end
        return
    elseif w.state == "dart" then
        local n = U.v(w.pos.x + w.dir.x * WASP.dart * dt, math.max(0.3, w.pos.y + w.dir.y * WASP.dart * dt), w.pos.z + w.dir.z * WASP.dart * dt)
        if game.voxel(n) or now > w.till then w.state, w.till, w.to = "drift", now + WASP.away, nil return end
        w.pos = n
        game.move(id, n, w.yaw)
        if prey and U.dist(U.v(prey.pos.x, prey.pos.y + 0.5, prey.pos.z), n) < 0.75 then
            w.state, w.till, w.to = "drift", now + WASP.away, nil
            Y.on_sting(who, n)
        end
        return
    end
    if prey and near < WASP.sees and now > w.till and game.can_see(w.pos, U.v(prey.pos.x, prey.pos.y + 0.6, prey.pos.z)) then
        w.state, w.till = "warn", now + WASP.warn
        game.float_text(id, "!", { color = "#FF8060", size = 52, height = 0.6, seconds = 0.8 })
        return
    end
    if now > w.leaves and near > 6 then game.end_loop(w.slot) Y.wasps[id] = nil game.remove(id) return end
    if not to or now > w.turn or U.dist(w.pos, to) < 0.4 then
        local r = w.room
        to = U.v(U.between(r.lo[1], r.hi[1]), U.between(1.6, 4), U.between(r.lo[2], r.hi[2]))
        if prey and near < 16 and now > w.till then to = U.v(prey.pos.x + U.between(-4, 4), prey.pos.y + U.between(1.6, 3), prey.pos.z + U.between(-4, 4)) end
        w.to, w.turn = to, now + U.between(1, 2.2)
    end
    local d = math.max(U.dist(w.pos, to), 0.01)
    local s = math.min(speed * dt, d) / d
    local n = U.v(w.pos.x + (to.x - w.pos.x) * s, w.pos.y + (to.y - w.pos.y) * s + math.sin(now * 9) * 0.6 * dt, w.pos.z + (to.z - w.pos.z) * s)
    if game.voxel(n) then w.to = nil return end
    w.yaw = U.turn(w.yaw, U.yaw(to.x - w.pos.x, to.z - w.pos.z), 360 * dt)
    w.pos = n
    game.move(id, n, w.yaw)
end

-- The world went slow, or back: wings and legs follow
function Y.pace()
    for id, f in Y.flies do if f.state == "air" then wings(id) end end
    for id in Y.wasps do wings(id) end
    for id in Y.mice do if U.rate < 1 then game.movement_effect(id, "focus", { speed = U.rate }) else game.end_movement_effect(id, "focus") end end
end

local next_fly, next_mouse, next_wasp = 2, 10, 75
function Y.tick(dt, hour)
    local now = U.now()
    for id, f in Y.flies do if game.entity(id) then fly_tick(id, f, dt) else Y.flies[id] = nil end end
    for id, m in Y.mice do mouse_tick(id, m, dt) end
    for id, w in Y.wasps do if game.entity(id) then wasp_tick(id, w, dt) else Y.wasps[id] = nil end end
    local nf, nm = 0, 0
    for _ in Y.flies do nf = nf + 1 end
    for _ in Y.mice do nm = nm + 1 end
    local day = hour > 6 and hour < 21.5
    if now > next_fly then next_fly = now + U.between(5, 14) if day and nf < 4 then Y.spawn_fly() end end
    if now > next_mouse then next_mouse = now + U.between(14, 32) if nm < (day and 2 or 3) then Y.spawn_mouse() end end
    if now > next_wasp then next_wasp = now + U.between(70, 130) if day and not next(Y.wasps) then Y.spawn_wasp() end end
end

-- The nearest creature a cat could go for: within `range`, roughly ahead
function Y.target(pos, dir, range)
    local best, score, kind
    for k, list in { fly = Y.flies, mouse = Y.mice, wasp = Y.wasps } do for id in list do
        local e = game.entity(id)
        if e then
            local dx, dz = e.pos.x - pos.x, e.pos.z - pos.z
            local f = math.sqrt(dx * dx + dz * dz)
            local cosine = f < 0.6 and 1 or (dx * dir.x + dz * dir.z) / f
            local d = U.dist(e.pos, pos)
            if d < range and cosine > 0.72 and e.pos.y - pos.y < 6 then
                local s = d * (2 - cosine)
                if not best or s < score then best, score, kind = id, s, k end
            end
        end
    end end
    return best, kind
end

-- What the paws reach right now
function Y.caught(pos, reach)
    for k, list in { mouse = Y.mice, wasp = Y.wasps, fly = Y.flies } do for id in list do
        local e = game.entity(id)
        if e and U.flat(e.pos, pos) < reach and math.abs(e.pos.y - pos.y - 0.4) < (k == "mouse" and 1.3 or 1.9) then
            if k ~= "mouse" then game.end_loop(list[id].slot) end
            list[id] = nil
            game.remove(id)
            return k, e.pos
        end
    end end
end

function Y.clear()
    for id, f in Y.flies do game.end_loop(f.slot) game.remove(id) end
    for id in Y.mice do game.remove(id) end
    for id, w in Y.wasps do game.end_loop(w.slot) game.remove(id) end
    Y.flies, Y.mice, Y.wasps = {}, {}, {}
end

return Y
