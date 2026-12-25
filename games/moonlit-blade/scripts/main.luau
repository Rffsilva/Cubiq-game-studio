-- world: temple
-- Moonlit Blade: a swordswoman in a temple at night.
-- Four styles, each with a three-cut combination and a special move; guard and
-- parry; dodge; bamboo and straw to cut; the bell calls opponents.
local moves = require("moves")

local STYLES = {
    {key = "water", name = "WATER", what = "round, flowing cuts", special = "Moonlit Lunge", color = "#7fd4ff",
        damage = {16, 16, 26}, sounds = {"swing_1", "swing_2", "swing_3"}, wait = 5},
    {key = "iai", name = "LIGHTNING", what = "draw, cut, sheathe", special = "Flash Draw", color = "#c9b8ff",
        damage = {24, 18, 30}, sounds = {"draw", "swing_2", "swing_1"}, wait = 6},
    {key = "wind", name = "WIND", what = "spins, kicks and leaps", special = "Petal Storm", color = "#ffb0cf",
        damage = {13, 18, 28}, sounds = {"swing_2", "swing_wind", "swing_3"}, wait = 7},
    {key = "stone", name = "MOUNTAIN", what = "slow, wide and heavy", special = "Earth Breaker", color = "#ffc46b",
        damage = {34, 30, 48}, sounds = {"swing_heavy", "swing_heavy", "swing_heavy"}, wait = 8},
}
-- the two who come before the Moon Oni; people, not shadows: they bow out when beaten
local RIVALS = {
    akari = {key = "fire", name = "AKARI", title = "Akari", what = "the flame", color = "#ff8a3c", hp = 210, damage = 13, reach = 2.7, wait = 0.52,
        special = "Falling Flame", sounds = {"swing_3", "swing_2", "swing_1"}, burst = "ember_burst", bye = "Akari bows. You are quick."},
    toru = {key = "storm", name = "TORU", title = "Toru", what = "the storm", color = "#5fc8ff", hp = 240, damage = 12, reach = 3.4, wait = 0.5,
        special = "Thunder Hammer", sounds = {"swing_wind", "swing_wind", "swing_heavy"}, burst = "storm_burst", bye = "Toru laughs. Good fight."},
}
local CUTTABLE = {bamboo = true, bamboo_b = true, bamboo_ring = true, bamboo_leaf = true, bamboo_leaf_b = true, straw = true, straw_b = true, rope = true}
local HOME = {x = 6, y = 0.1, z = 1.2}
local BELL = {x = 13, y = 1.2, z = 11.5}
local POSTS = {{-8.2, 8.0}, {-6.2, 9.4}, {-8.4, 11.0}, {-6.0, 12.2}, {-10.4, 9.6}, {-3.8, 11.0}}

local FALLS = 2.2   -- seconds into the falling clip when the body meets the ground
local ALOFT = moves.launched.len   -- how long somebody kicked into the air stays up there
local RIBBON = {"d8", "44", "30", "1e", "10"}
local fighters = {}   -- id -> state of a player or an opponent
local wave, waiting, music = 0, false, nil
local pieces = {}

game.set_digging(false)
game.set_movement{walk = 3.0, run = 6.6, jump = 1.5, gravity = 17, step = 0.6, height = 1.7, width = 0.55, eye_height = 1.55}

-- ------------------------------------------------------------------ small helpers
local function now() return game.time() end
-- starting a clip takes the engine a moment: when a tick is busy, wait for the next one
local later = {}
local function play(id, clip, how)
    if clip and game.time_left() < 34 then later[id] = {clip, how} return end
    later[id] = nil
    game.play(id, clip, how)
end
local function play_late()
    for id, c in later do
        if game.time_left() < 34 then return end
        later[id] = nil
        if game.entity(id) then game.play(id, c[1], c[2]) end
    end
end
-- the picture stands still for a moment when a blow lands: everybody in it holds the pose, and
-- what they were doing goes on that much later
local function hold(ids, seconds)
    local t = now()
    for _, id in ids do
        local f = fighters[id]
        local more = f and t + seconds - math.max(t, f.held or 0) or 0
        if more > 0 then
            f.held = t + seconds
            if f.act then f.act.t0 += more f.busy += more end
            if f.till then f.till += more end
            game.play_speed(id, 0)
            game.after(seconds, function() if fighters[id] == f and game.entity(id) and now() >= f.held - 0.02 then game.play_speed(id, 1) end end)
        end
    end
end
local function turned(yaw, f, r)   -- forward and right in the world
    local a = math.rad(yaw)
    local c, s = math.cos(a), math.sin(a)
    return f * c - r * s, f * s + r * c
end
local function dist(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) end
local function up(p, y) return {x = p.x, y = p.y + y, z = p.z} end
local function yaw_to(a, b) return math.deg(math.atan2(b.z - a.z, b.x - a.x)) end
local function turn_between(a, b) return math.abs((a - b + 180) % 360 - 180) end
local function enemies()
    local out = {}
    for id, f in fighters do if f.foe and not f.dead then table.insert(out, id) end end
    return out
end

local function push(id, m) if game.motion(id) then pcall(game.set_motion, id, m) end end
local function slow(id, name, how, t) if game.motion(id) then pcall(game.movement_effect, id, name, how, t) end end

-- the camera: one soft lean when a blow lands hard, a slightly wider look for the Flash Draw, and
-- a slow way back after a wall pulled it in. Everything eases, nothing adds up.
local CAM = {distance = 3.7, height = 0.25, side = 0.4, fov = 84}
local function lean(p, tilt)
    local f = fighters[p]
    if not f or f.foe or not f.cam then return end
    local c = f.cam
    if math.abs(c.tilt) > 0.1 then tilt = math.abs(tilt) * (c.tilt > 0 and 1 or -1) end   -- never across the middle
    if math.abs(tilt) > math.abs(c.lean) then c.lean = tilt end
end
local function room(p)   -- how much of the way back to the camera is free, 0 to 1
    local dir, eye = game.aim(p)
    if not dir then return 1 end
    local l = math.max(0.01, math.sqrt(dir.x * dir.x + dir.z * dir.z))
    local rx, rz = -dir.z / l, dir.x / l
    local x, y, z = rx * CAM.side - dir.x * CAM.distance, CAM.height - dir.y * CAM.distance, rz * CAM.side - dir.z * CAM.distance
    local len = math.sqrt(x * x + y * y + z * z)
    local way, free = {x = x / len, y = y / len, z = z / len}, 1
    for i = -1, 1 do
        local hit = game.raycast({x = eye.x + rx * i * 0.13, y = eye.y, z = eye.z + rz * i * 0.13}, way, len + 0.15)
        if hit and hit.material ~= "water" then free = math.min(free, (hit.distance - 0.15) / len) end
    end
    return math.max(0.12, free)
end
local function camera(p, fresh)
    local f = fighters[p]
    if fresh or not f.cam then f.cam = {tilt = 0, lean = 0, fov = CAM.fov, wide = CAM.fov, near = 1} end
    local c = f.cam
    if c.lean ~= 0 then   -- over in three ticks, then back
        c.tilt += (c.lean - c.tilt) * 0.5
        if math.abs(c.lean - c.tilt) < 0.25 then c.lean = 0 end
    elseif c.tilt ~= 0 then
        c.tilt *= 0.62
        if math.abs(c.tilt) < 0.06 then c.tilt = 0 end
    end
    c.fov += math.clamp(c.wide - c.fov, -1.5, 2.5)
    local free = room(p)
    c.near = free < c.near and free or math.min(free, c.near + 0.03)
    local new = string.format("%.2f %.1f %.2f", c.tilt, c.fov, c.near)
    if new == c.sent then return end
    c.sent = new
    game.set_camera({view = "third", distance = CAM.distance * c.near, height = CAM.height * c.near, side = CAM.side * c.near, fov = c.fov, tilt = c.tilt}, p)
end

-- ------------------------------------------------------------------ hurting
local function bar(f)
    return f.name .. "   " .. math.ceil(f.hp)
end
local fall, slip, rival_special
local function stop_acting(f) f.act = nil f.queued = nil end

local function hurt(id, amount, by, from, shove, heavy, launch)
    local f = fighters[id]
    if not f or f.dead or f.menu or now() < (f.safe or 0) then return false end
    local aloft = f.aloft and now() < f.aloft
    if aloft and not heavy then return false end   -- too high for a light cut
    local e = game.entity(id)
    if not e then return false end
    -- guard: hold the right button, facing them; just in time is a parry
    if f.guard and from and turn_between(e.yaw, yaw_to(e.pos, from)) < 80 then
        local mid = up(e.pos, 1.25)
        local fx, fz = turned(e.yaw, 0.55, 0)
        local at = {x = mid.x + fx, y = mid.y, z = mid.z + fz}
        if now() - f.guard < 0.28 then
            game.sound("parry", at, 1)
            game.effect("clash", at)
            game.ring(e.pos, 0.4, {to_radius = 2.4, seconds = 0.35, color = "#fff2c0"})
            game.float_text(id, "PARRY", {color = "#ffe28a", size = 40, seconds = 0.9})
            play(id, "parry")
            f.act = {clip = "parry", t0 = now(), m = moves.parry, shown = 99, cut = {}, hits = {}, free = 0.2}
            if f.ready then f.ready[f.n] = math.min(f.ready[f.n] or 0, now() + 0.5) end
            lean(id, 1.2)
            local g = by and fighters[by]
            if g and not g.dead then
                stop_acting(g)
                play(by, "hurt", {fade = 0.05})
                g.state, g.till = "open", now() + 1.7
                game.after(0.4, function() if fighters[by] == g and g.state == "open" and not g.dead then play(by, "kneel") end end)
                hold({id, by}, 0.13)
                game.float_text(by, "OPEN!", {color = "#ff9a7a", size = 30, seconds = 1.2, height = 2.2})
            end
            return false
        end
        game.sound("clang", at, 0.9)
        game.effect("clash_small", at)
        amount = amount * 0.2
        shove = (shove or 2) * 0.6
    elseif not f.foe or not (f.poise and f.act and not heavy) then
        stop_acting(f)
        f.flinch = not f.flinch
        local clip, rest = f.flinch and "hurt" or "hurt2", heavy and 0.8 or 0.45
        if f.poise then clip = "hurt"
        elseif aloft then   -- struck out of the air
            clip, rest, f.aloft = "slammed", moves.slammed.len + moves.getup.len, nil
            amount, shove = amount * 1.3, nil
        elseif launch and f.foe then
            clip, rest, shove = "launched", ALOFT + moves.slammed.len + moves.getup.len, nil
            f.aloft = now() + ALOFT
        elseif heavy then clip, rest, shove = "knock", moves.knock.len + 0.1, math.max(shove or 0, 5.5) end
        play(id, clip, {fade = 0.05})
        f.down = (clip == "launched" or clip == "slammed") and clip or nil
        f.busy = now() + (heavy and not f.foe and moves.knock.len or 0.36)
        f.reeling = clip == "knock"
        if f.foe and (f.down or f.state ~= "open") then f.state, f.till = f.down and "down" or "hurt", now() + rest end
    end
    if f.rival then   -- nobody holds these two in a corner: after a few blows they are gone, and come back angry
        f.taken = (now() - f.last_hurt < 2.5 and f.taken or 0) + 1
        if f.taken >= 4 and not f.down and not f.poise and f.hp > amount then f.taken = 0 slip(id, f) end
    end
    f.hp = math.max(0, f.hp - amount)
    f.last_hurt = now()
    local at = up(e.pos, 1.15)
    game.sound(f.foe and "cut" or "struck", at, 0.9)
    game.effect(f.foe and "shadow_cut" or "petal_cut", at)
    if amount >= 1 then
        game.float_text(id, tostring(math.floor(amount + 0.5)), {color = f.foe and "#ffffff" or "#ff6a5a", size = heavy and 44 or 32, seconds = 0.8})
    end
    if from and shove then
        local d = math.max(0.1, dist(e.pos, from))
        local k = shove / d
        push(id, {velocity = {x = (e.pos.x - from.x) * k, y = 0, z = (e.pos.z - from.z) * k}, seconds = f.reeling and 0.55 or 0.2})
    end
    f.reeling = nil
    if not f.foe then   -- away from the blow
        local side = 1
        if from then
            local a = math.rad(e.yaw)
            side = (from.x - e.pos.x) * -math.sin(a) + (from.z - e.pos.z) * math.cos(a) > 0 and -1 or 1
        end
        lean(id, (heavy and 2 or 1.2) * side)
    end
    if f.hp <= 0 then fall(id, heavy) elseif f.foe then game.label(id, bar(f), {color = "#ffb9a8", size = 20, height = 2.05}) end
    hold({id, by}, f.dead and 0.2 or heavy and 0.12 or 0.07)
    return true
end
-- somebody who was launched comes down, lies for a moment and springs up again
local function tumble(id, f)
    local left = f.till - now()
    if f.down == "launched" and left < moves.slammed.len + moves.getup.len then
        f.down, f.aloft = "slammed", nil
        play(id, "slammed", {fade = 0.05})
        game.after(0.15, function() local e = game.entity(id) if e then game.sound("body_fall", e.pos, 1) game.effect("dust_ring", up(e.pos, 0.1)) end end)
    elseif f.down == "slammed" and left < moves.getup.len then
        f.down = nil
        play(id, "getup")
    end
end

-- ------------------------------------------------------------------ cutting bamboo and straw
local function try_cut(f, a, x, y, z, dx, dz)
    local m = game.voxel({x, y, z})
    if not m or not CUTTABLE[m] or y < 0.25 then return end
    local key = math.floor(x * 1.6) .. "," .. math.floor(z * 1.6)
    if a.cut[key] or (a.cuts or 0) > 5 then return end
    a.cut[key] = true
    a.cuts = (a.cuts or 0) + 1
    f.pushing = {x = dx, z = dz, t = now()}
    local r = 0.24
    -- the second, tiny box high up makes the engine look at the whole stalk for loose parts
    game.edits({
        {min = {x - r, y - 0.035, z - r}, max = {x + r, y + 0.035, z + r}},
        {min = {x + 0.6, 7.6, z + 0.6}, max = {x + 0.66, 7.66, z + 0.66}},
    })
    local straw = m == "straw" or m == "straw_b" or m == "rope"
    game.sound(straw and "straw_cut" or "bamboo_cut", {x = x, y = y, z = z}, 1)
    game.effect(straw and "straw_bits" or "leaf_bits", {x = x, y = y, z = z})
    if straw then
        for i, p in POSTS do
            if (p[1] - x) ^ 2 + (p[2] - z) ^ 2 < 0.5 then
                game.after(6, function()
                    game.box({x = p[1] - 0.4, y = 0.02, z = p[2] - 0.4}, {x = p[1] + 0.4, y = 2.2, z = p[2] + 0.4}, nil)
                    game.stamp("straw_post", {x = p[1], y = 0, z = p[2]})
                end)
                break
            end
        end
    end
end
local function feel(f, a, x0, y0, z0, x1, y1, z1, dx, dz)
    local vx, vy, vz = x1 - x0, y1 - y0, z1 - z0
    local l = math.sqrt(vx * vx + vy * vy + vz * vz)
    if l < 0.05 then return end
    local hit = game.raycast({x = x0, y = y0, z = z0}, {x = vx / l, y = vy / l, z = vz / l}, l)
    if hit and CUTTABLE[hit.material or ""] then
        try_cut(f, a, hit.point.x + vx / l * 0.05, hit.point.y + vy / l * 0.05, hit.point.z + vz / l * 0.05, dx, dz)
    end
end
game.on("break", function(piece, voxels)
    if (voxels or 0) < 40 then   -- a leaf or a chip: it may lie for a moment
        game.after(2.5, function() if game.entity(piece) then game.remove(piece) end end)
        return
    end
    table.insert(pieces, piece)
    game.set_density(piece, 0.5)
    for _, p in game.players() do
        local f = fighters[p]
        if f and f.pushing and now() - f.pushing.t < 0.5 then
            local mass = game.impulse(piece, {0, 0, 0}) or 1
            local k = mass * 1.5
            game.impulse(piece, {x = f.pushing.x * k, y = mass * 0.6, z = f.pushing.z * k})
        end
    end
    game.after(9, function() if game.entity(piece) then game.remove(piece) end end)
    if #pieces > 24 then
        local old = table.remove(pieces, 1)
        if game.entity(old) then game.remove(old) end
    end
end)

-- ------------------------------------------------------------------ a move under way
local function reach_enemy(id, e, len)   -- the nearest one in front, to step the right length
    local best, bd
    for other, g in fighters do
        if other ~= id and not g.dead and (g.foe ~= fighters[id].foe) then
            local o = game.entity(other)
            if o then
                local d = dist(e.pos, o.pos)
                if d < len and turn_between(e.yaw, yaw_to(e.pos, o.pos)) < 50 and (not bd or d < bd) then best, bd = o, d end
            end
        end
    end
    return best, bd
end

local function act(id, clip, opts)
    local f, e = fighters[id], game.entity(id)
    if not f or not e then return end
    opts = opts or {}
    local m = moves[opts.move or (f.style.key .. "_" .. clip)]
    if not m then return end
    f.guard = nil
    play(id, clip, {fade = 0.08})
    f.act = {clip = clip, t0 = now(), m = m, shown = 0, cut = {}, hits = {}, opts = opts, damage = opts.damage or 10}
    f.busy = now() + m.len
    if not opts.moving then slow(id, "act", {speed = 0, jump = 0}, m.len * (opts.root or 0.8)) end
    -- the clip holds the body in place: the game carries it
    local far = m.go[3]
    if far > 0.05 then
        far += opts.further or 0
        local near, d = reach_enemy(id, e, far + 2.6)
        if near then far = math.clamp(d - 1.15, 0.05, far + 1.2) end
        local speed = far / m.go[2]
        local dx, dz = turned(e.yaw, speed, 0)
        game.after(m.go[1], function()
            if f.act and f.act.m == m then push(id, {velocity = {x = dx, y = 0, z = dz}, seconds = m.go[2]}) end
        end)
    end
    if opts.sound then game.after(math.max(0, (m.hit[1] or 0.2) - (opts.early or 0.14)), function() if f.act and f.act.m == m then game.sound(opts.sound, up(e.pos, 1.2), opts.volume or 0.9) end end) end
end

local function blade_step(id, f, a, e)
    local m, path = a.m, a.m.path
    local last = math.min(m.n, math.floor((now() - a.t0) * 30 + 0.5))
    if a.shown >= last then return end
    local first = a.shown
    a.shown = last
    local at, was = e.pos, a.at or e.pos   -- she travels while the blade does: each of its places goes with hers
    a.at = {x = at.x, y = at.y, z = at.z}
    local function world(k)
        local i, u = k * 6, (last - k) / (last - first)
        local at = {x = at.x + (was.x - at.x) * u, y = at.y + (was.y - at.y) * u, z = at.z + (was.z - at.z) * u}
        local bx, bz = turned(e.yaw, path[i + 1], path[i + 3])
        local tx, tz = turned(e.yaw, path[i + 4], path[i + 6])
        return at.x + bx, at.y + path[i + 2], at.z + bz, at.x + tx, at.y + path[i + 5], at.z + tz
    end
    for k = first + 1, last do
        local ax, ay, az, bx, by, bz = world(k - 1)
        local cx, cy, cz, dx, dy, dz = world(k)
        local v = math.sqrt((dx - bx) ^ 2 + (dy - by) ^ 2 + (dz - bz) ^ 2) * 30
        if v > 7 or (k / 30 >= (m.hit[1] or 99) - 0.02 and not a.landed) then
            -- the arc the blade leaves behind: a ribbon of lines along a smooth curve
            local px, py, pz, qx, qy, qz = world(math.max(0, k - 2))
            local nx, ny, nz, ox, oy, oz = world(math.min(m.n, k + 1))
            local c = f.foe and not f.rival and "#ff4a3a" or f.style.color
            local w = math.clamp(v / 14, 0.35, 1)
            local ribs = f.foe and 3 or 5
            local lx, ly, lz, hx, hy, hz = ax, ay, az, bx, by, bz
            for part = 1, 2 do
                local u = part / 2
                local function mid(p0, p1, p2, p3)
                    return 0.5 * (2 * p1 + (p2 - p0) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u + (3 * p1 - p0 - 3 * p2 + p3) * u * u * u)
                end
                local mx, my, mz = mid(px, ax, cx, nx), mid(py, ay, cy, ny), mid(pz, az, cz, nz)
                local tx, ty, tz = mid(qx, bx, dx, ox), mid(qy, by, dy, oy), mid(qz, bz, dz, oz)
                for q = 1, ribs do
                    local s = 1 - (q - 1) * (f.foe and 0.12 or 0.075)
                    game.beam({x = lx + (hx - lx) * s, y = ly + (hy - ly) * s, z = lz + (hz - lz) * s}, {x = mx + (tx - mx) * s, y = my + (ty - my) * s, z = mz + (tz - mz) * s},
                        {color = (q == 1 and not f.foe and "#ffffff" or c) .. RIBBON[q], size = math.max(1, w * (q == 1 and 5 or 25)), seconds = 0.12 + 0.015 * q})
                end
                lx, ly, lz, hx, hy, hz = mx, my, mz, tx, ty, tz
            end
            local ux, uz = (dx - bx), (dz - bz)
            local ul = math.max(0.01, math.sqrt(ux * ux + uz * uz))
            if not f.foe and not m.foot then   -- a kick cuts no bamboo
                -- feel along the blade, and along the way its tip has gone
                feel(f, a, at.x, cy, at.z, dx + (dx - at.x) * 0.12, dy, dz + (dz - at.z) * 0.12, ux / ul, uz / ul)
                feel(f, a, cx, cy, cz, dx, dy, dz, ux / ul, uz / ul)
                feel(f, a, bx, by, bz, dx, dy, dz, ux / ul, uz / ul)
            end
            if not a.opts or not a.opts.no_hits then
                for other, g in fighters do
                    if g.foe ~= f.foe and not g.dead and not a.hits[other] then
                        local o = game.entity(other)
                        if o and math.abs(o.pos.y - at.y) < 1.8 then
                            -- a blow lands on whoever stands before her at that moment, and on everybody
                            -- the blade meets on its way from the last place to this one
                            local due = not f.foe and k / 30 >= (m.hit[1] or 99) - 0.02 and k / 30 < (m.hit[1] or 0) + 0.06
                            local ahead = due and dist(o.pos, at) < 1.9 and turn_between(e.yaw, yaw_to(at, o.pos)) < 45
                            for q = 0, 14 do
                                local s, w = (q % 5) * 0.3, (q // 5 + 1) / 3
                                local hx, hz = ax + (cx - ax) * w, az + (cz - az) * w
                                local x, z = hx + (bx + (dx - bx) * w - hx) * s, hz + (bz + (dz - bz) * w - hz) * s
                                if ahead or (o.pos.x - x) ^ 2 + (o.pos.z - z) ^ 2 < 0.45 then
                                    a.hits[other] = true
                                    hurt(other, a.damage, id, at, a.opts.push or 2.5, a.opts.heavy, a.opts.launch)
                                    if a.opts.heavy then lean(id, 0.8) end
                                    break
                                end
                            end
                        end
                    end
                end
            end
            if k / 30 > (m.hit[1] or 99) + 0.04 then a.landed = true end
        end
    end
end

local function sweep(id, center, radius, damage, shove, heavy, lift)
    for other, g in fighters do
        if g.foe ~= fighters[id].foe and not g.dead then
            local o = game.entity(other)
            if o and dist(o.pos, center) < radius and math.abs(o.pos.y - center.y) < 2.5 then
                if hurt(other, damage, id, center, shove, heavy) and lift and not g.dead then
                    local d = math.max(0.3, dist(o.pos, center))
                    game.launch(other, {x = (o.pos.x - center.x) / d * 3, y = lift, z = (o.pos.z - center.z) / d * 3})
                end
            end
        end
    end
end
local function cut_round(id, f, radius, y)   -- everything that can be cut in a circle
    local e = game.entity(id)
    local a = {cut = {}, cuts = -8}
    for i = 0, 35 do
        local an = i / 36 * math.pi * 2
        for r = 1, math.floor(radius / 0.18) do
            local x, z = math.cos(an) * r * 0.18, math.sin(an) * r * 0.18
            try_cut(f, a, e.pos.x + x, e.pos.y + y, e.pos.z + z, -math.sin(an), math.cos(an))
        end
    end
end

-- ------------------------------------------------------------------ the four special moves
local specials = {}
function specials.water(id, f)
    act(id, "special", {damage = 55, push = 5, heavy = true, further = 1.6, root = 0.85})
    game.sound("water", game.entity(id).pos, 0.9)
    game.after(moves.water_special.go[1], function()
        local e = game.entity(id)
        if not e or not f.act or f.act.clip ~= "special" then return end
        game.sound("swing_3", e.pos, 1) game.sound("dash", e.pos, 0.8)
        game.ring(up(e.pos, 0.9), 0.3, {to_radius = 2, seconds = 0.3, color = "#7fd4ff"})
        if f.cam then f.cam.wide = 92 end
    end)
    game.after(0.8, function() if f.cam then f.cam.wide = CAM.fov end end)
    for i = 0, 11 do
        game.after(i * 0.08, function()
            local e = game.entity(id)
            if e and f.act and f.act.clip == "special" then game.effect("water_drops", up(e.pos, 0.9)) end
        end)
    end
end
function specials.iai(id, f)
    act(id, "special", {no_hits = true, root = 0.95})
    f.safe = now() + 0.95
    local e = game.entity(id)
    game.ring(e.pos, 2.2, {to_radius = 0.3, seconds = 0.6, color = "#c9b8ff"})
    game.follow_effect("sparks_blue", id, {every = 0.1, seconds = 0.6, height = 0.9})
    local marked = {}
    game.after(0.62, function()
        if not f.act or f.act.clip ~= "special" then return end
        local a = game.entity(id)
        local dx, dz = turned(a.yaw, 1, 0)
        local far = 7.5
        local wall = game.raycast(up(a.pos, 0.9), {x = dx, y = 0, z = dz}, far + 0.6)
        if wall and not CUTTABLE[wall.material or ""] then far = math.max(0.3, wall.distance - 0.6) end
        push(id, {velocity = {x = dx * far / 0.2, y = 0, z = dz * far / 0.2}, seconds = 0.2})
        game.sound("flash", a.pos, 1)
        if f.cam then f.cam.wide = 94 end
        for i = 0, 5 do
            local h = 0.5 + i * 0.22
            game.beam({x = a.pos.x, y = a.pos.y + h, z = a.pos.z}, {x = a.pos.x + dx * far, y = a.pos.y + h + 0.1, z = a.pos.z + dz * far}, {color = i % 2 == 0 and "#e8e0ffd0" or "#a58cffa0", size = math.max(1, 5 - i * 0.6), seconds = 0.35})
        end
        for i = 0, math.floor(far) do game.effect("sparks_blue", {x = a.pos.x + dx * i, y = a.pos.y + 1, z = a.pos.z + dz * i}) end
        for other, g in fighters do
            if g.foe ~= f.foe and not g.dead then
                local o = game.entity(other)
                if o then
                    local t = (o.pos.x - a.pos.x) * dx + (o.pos.z - a.pos.z) * dz
                    local s = math.abs(-(o.pos.x - a.pos.x) * dz + (o.pos.z - a.pos.z) * dx)
                    if t > -0.5 and t < far + 1 and s < 1.5 then
                        table.insert(marked, other)
                        g.state, g.till = "open", now() + 1.6
                        stop_acting(g)
                        play(other, "hurt", {from = 0.12, speed = 0, fade = 0.05})   -- cut, and not knowing it yet
                    end
                end
            end
        end
        local c = {cut = {}, cuts = -8}
        for i = 0, math.floor(far / 0.16) do
            for s = -3, 3 do
                try_cut(f, c, a.pos.x + dx * i * 0.16 - dz * s * 0.16, a.pos.y + 1.05 + s * 0.06, a.pos.z + dz * i * 0.16 + dx * s * 0.16, -dz, dx)
            end
        end
    end)
    game.after(0.95, function() if f.cam then f.cam.wide = CAM.fov end end)
    game.after(1.68, function() local a = game.entity(id) if a and f.act and f.act.clip == "special" then game.sound("sheathe", a.pos, 0.7) end end)
    game.after(1.93, function()   -- the blade clicks home, and only then they fall
        local a = game.entity(id)
        if not a then return end
        game.sound("click", a.pos, 1)
        for _, other in marked do
            local o = game.entity(other)
            if o then
                for i = 1, 3 do
                    local x, y = game.random() - 0.5, game.random() - 0.5
                    game.beam({x = o.pos.x - x * 2, y = o.pos.y + 1 - y, z = o.pos.z - 0.8}, {x = o.pos.x + x * 2, y = o.pos.y + 1 + y, z = o.pos.z + 0.8}, {color = "#f2ecff", size = 6, seconds = 0.3})
                end
                hurt(other, 80, id, a.pos, 1, true)
            end
        end
    end)
end
function specials.wind(id, f)
    act(id, "special", {no_hits = true, moving = true})
    slow(id, "act", {speed = 1.1, jump = 0}, 1.3)
    game.sound("whirl", game.entity(id).pos, 1)
    game.follow_effect("petal_storm", id, {every = 0.12, seconds = 1.25, height = 0.7})
    for i = 0, 3 do
        game.after(0.3 + i * 0.25, function()
            local e = game.entity(id)
            if not e or not f.act or f.act.clip ~= "special" then return end
            game.ring(up(e.pos, 0.05), 0.8, {to_radius = 3, seconds = 0.3, color = "#ffb0cfb0"})
            sweep(id, e.pos, 2.9, 15, 3, i == 3)
            cut_round(id, f, 1.7, 0.7 + i * 0.3)
        end)
    end
end
function specials.stone(id, f)
    act(id, "special", {damage = 40, push = 4, heavy = true})
    game.sound("drum", game.entity(id).pos, 0.7)
    if not f.foe then f.safe = now() + 1.05 end
    game.after(0.46, function()   -- up
        local e = game.entity(id)
        if e and f.act and f.act.clip == "special" then game.sound("stomp", e.pos, 1) game.sound("whirl", e.pos, 0.5) game.effect("dust_ring", up(e.pos, 0.1)) lean(id, 0.8) end
    end)
    game.after(1.07, function()
        local e = game.entity(id)
        if not e or not f.act or f.act.clip ~= "special" then return end
        local dx, dz = turned(e.yaw, 1.6, 0)
        local c = {x = e.pos.x + dx, y = e.pos.y + 0.06, z = e.pos.z + dz}
        game.sound("slam", c, 1)
        for i = 1, 3 do game.ring(c, 0.4 * i, {to_radius = 5.5 + i * 0.4, seconds = 0.45 + i * 0.12, color = "#ffc46b", size = 9 - i * 2}) end
        game.effect("rock_burst", c)
        for i = 0, 11 do
            local an = i / 12 * math.pi * 2
            game.after(0.05 + (i % 3) * 0.05, function() game.effect("dust_ring", {x = c.x + math.cos(an) * 2.6, y = c.y, z = c.z + math.sin(an) * 2.6}) end)
        end
        sweep(id, c, 5.6, 45, 5, true, 6)
        lean(id, 2)
    end)
end

-- ------------------------------------------------------------------ the player
local function hud(p, f)
    game.ui_set(p, "hp", math.floor(f.hp))
    game.ui_set(p, "style", f.style.name)
    game.ui_set(p, "what", f.style.what)
    game.ui_set(p, "special", f.style.special)
    game.ui_set(p, "style_color", f.style.color)
    for i, s in STYLES do game.ui_set(p, "c" .. i, f.style == s and s.color or "#8b929c") end
end
local function set_style(p, i, quiet)
    local f = fighters[p]
    if not f or f.dead then return end
    f.style = STYLES[i]
    f.n = i
    stop_acting(f)
    f.combo, f.busy = 0, 0
    f.told = now() >= (f.ready[i] or 0)
    game.end_movement_effect(p, "act")
    game.rig(p, "samurai_" .. f.style.key)
    play(p, nil)
    hud(p, f)
    if not quiet then
        local e = game.entity(p)
        game.sound("stance", e.pos, 0.8)
        game.ring(up(e.pos, 0.05), 0.3, {to_radius = 1.7, seconds = 0.45, color = f.style.color})
        game.float_text(p, f.style.name, {color = f.style.color, size = 40, seconds = 1.1, height = 2.1})
    end
end

local function attack(p)
    local f = fighters[p]
    if f.dead or f.resting then return end
    if f.act and now() < f.busy then
        local a = f.act
        local open = (a.m.hit[#a.m.hit] or a.m.len * 0.4) + 0.13
        if a.clip == "special" or now() - a.t0 < open then
            if now() - a.t0 > 0.08 then f.queued = "attack" end
            return
        end
    elseif now() < (f.busy or 0) then f.queued = "attack" return end
    f.queued = nil
    if now() - (f.last or -9) > 1.0 then f.combo = 0 end
    f.combo = f.combo % 3 + 1
    local i = f.combo
    act(p, tostring(i), {damage = f.style.damage[i], sound = f.style.sounds[i], push = i == 3 and 6 or 2.5, heavy = i == 3 or f.style.key == "stone", launch = f.style.key == "wind" and i == 3})
    f.last = now() + f.act.m.len
    if f.style.key == "stone" and i == 3 then
        game.after(f.act.m.hit[1], function()
            local e = game.entity(p)
            if not e or f.combo ~= 3 then return end
            local dx, dz = turned(e.yaw, 1.3, 0)
            local c = {x = e.pos.x + dx, y = e.pos.y + 0.06, z = e.pos.z + dz}
            game.ring(c, 0.3, {to_radius = 2.6, seconds = 0.35, color = "#ffc46b", size = 6}) game.effect("dust_ring", c) game.sound("slam", c, 0.6) lean(p, 1.4)
        end)
    end
end
local function dodge(p)
    local f = fighters[p]
    if f.dead or now() < (f.dodge or 0) or (f.act and f.act.clip == "special") then return end
    f.dodge = now() + 0.75
    f.safe = now() + 0.36
    f.guard = nil
    stop_acting(f)
    f.busy = now() + 0.34
    game.end_movement_effect(p, "act")
    local e, mo = game.entity(p), game.motion(p)
    local x, z = 0, 0
    if mo and mo.walking then x, z = mo.walking.x or 0, mo.walking.z or 0 end
    local l = math.sqrt(x * x + z * z)
    if l < 0.1 then x, z = turned(e.yaw, -1, 0) l = 1 end
    x, z = x / l, z / l
    local ahead, aside = turned(-e.yaw, x, z)   -- the way she goes, seen from where she looks
    local clip = math.abs(aside) > math.abs(ahead) and (aside > 0 and "side_r" or "side_l") or ahead > 0 and "dash" or "flip"
    local function step(v, t) game.set_motion(p, {velocity = {x = x * v, y = 0, z = z * v}, seconds = t}) end
    local function free() return not (f.act or f.dead or now() - f.last_hurt < 0.2) end
    if clip == "flip" then   -- over the hands and away
        f.safe, f.busy = now() + 0.5, now() + 0.62
        game.after(0.08, function() if free() then step(6.2, 0.5) end end)
    else
        step(12, 0.17)   -- quick away, then slower: the same way as far, without a dead stop
        game.after(0.13, function() if free() then step(8, 0.14) end end)
        game.after(0.23, function() if free() then step(4, 0.1) end end)
    end
    play(p, clip, {fade = 0.05, from = clip == "dash" and 0.2 or 0})
    game.after(clip == "flip" and 0.8 or 0.42, function() if not f.act and not f.dead and now() >= f.busy then play(p, nil) end end)
    game.sound("dash", e.pos, 0.8)
    game.effect("petal_puff", up(e.pos, 0.6))
end
local function special(p)
    local f = fighters[p]
    if f.dead or (f.act and f.act.clip == "special") then return end
    if now() < (f.ready[f.n] or 0) then game.sound_to(p, "not_ready", 0.7) return end
    f.ready[f.n] = now() + f.style.wait
    f.told = false
    f.queued = nil
    game.float_text(p, f.style.special, {color = f.style.color, size = 34, seconds = 1.2, height = 2.15})
    specials[f.style.key](p, f)
end

local ring_bell
game.on("join", function(p)
    fighters[p] = {hp = 100, max = 100, combo = 0, busy = 0, style = STYLES[1], n = 1, ready = {}, last_hurt = -9, told = true, help = true}
    game.set_inventory(p, false)
    game.set_keys({drop = false, inventory = false, own_menu = true, controls = {dodge = "Q", help = "H", again = "R"}}, p)
    camera(p, true)
    game.ui(p, "hud")
    game.ui_set(p, "help", true)
    set_style(p, 1, true)
    game.after(18, function() game.ui_set(p, "help", nil) if fighters[p] then fighters[p].help = false end end)
    game.sound_to(p, "gong", 0.35)
end)
game.on("leave", function(p) fighters[p] = nil end)
game.on("control", function(p, name, down)
    if not down or not fighters[p] or fighters[p].menu then return end
    if name == "dodge" then dodge(p)
    elseif name == "help" then
        fighters[p].help = not fighters[p].help
        game.ui_set(p, "help", fighters[p].help or nil)
    elseif name == "again" then
        game.move(p, HOME, 180)
    end
end)
local function shut(p)
    local f = fighters[p]
    if not f or not f.menu then return end
    f.menu, f.shut = nil, now()
    game.ui(p, "hud")
    game.sound_to(p, "click", 0.6)
end
game.on("ui_click", function(p, id)
    if id == "close" then shut(p)
    elseif id == "m_start" then shut(p) if not fighters[p].dead then game.move(p, HOME, 180) end
    elseif id == "m_quit" then game.quit(p) end
end)
game.on("action", function(p, which)
    local f = fighters[p]
    if not f or f.foe then return end
    if which == "menu" then
        -- Esc also presses the "close" button, before or after this: once shut, it stays shut for a moment
        if f.menu then shut(p) elseif now() - (f.shut or -9) > 0.3 then
            f.menu, f.queued = true, nil
            game.ui_set(p, "m_note", "The shadows wait while this is open.")
            game.sound_to(p, "click", 0.6)
            game.ui(p, "menu")
        end
        return
    end
    if f.menu then return end
    if which == "primary" then attack(p)
    elseif which == "interact" then
        if dist(game.entity(p).pos, BELL) < 3.4 then ring_bell(p) else special(p) end
    elseif which:sub(1, 3) == "key" then
        local n = tonumber(which:sub(4))
        if n and STYLES[n] and n ~= f.n then
            if f.act and f.act.clip == "special" then f.next_style = n else set_style(p, n) end
        end
    end
end)

-- ------------------------------------------------------------------ opponents
local alive = 0
local function rage(id, seconds)
    local f = fighters[id]
    if not f or f.dead then return end
    play(id, "power")
    game.follow_effect("shadow_smoke", id, {every = 0.12, seconds = seconds, height = 0.4})
    for i = 0, 3 do
        game.after(i * seconds / 4, function()
            local e = game.entity(id)
            if e and not f.dead then game.ring(up(e.pos, 0.06), 0.5, {to_radius = 3.4, seconds = 0.45, color = "#ff4a3a"}) game.sound("drum", e.pos, 0.6) end
        end)
    end
end
local function spawn_foe(kind, x, z, delay)
    alive += 1
    game.after(delay or 0, function()
        local master = kind == "master"
        local rival = RIVALS[kind]
        local st = rival or master and STYLES[4] or STYLES[game.random(1, 4)]
        local y = game.ground(x, z) or 0
        local id = game.spawn{kind = "opponent", name = rival and rival.title or master and "The Moon Oni" or "Shadow", pos = {x = x, y = y + 0.05, z = z}, yaw = yaw_to({x = x, z = z}, HOME), rig = (rival and kind .. "_" or master and "master_" or "ronin_") .. st.key}
        game.set_movement({walk = 2.3, run = rival and 6.4 or 4.6, height = 1.7, width = 0.55, scale = master and 1.22 or 1}, id)
        local hp = rival and rival.hp or master and 420 or 62 + wave * 8
        fighters[id] = {foe = true, hp = hp, max = hp, style = st, name = rival and rival.name or master and "THE MOON ONI" or "SHADOW", state = "arrive", till = now() + 1.1, master = master, poise = master, rival = rival, last_hurt = -9}
        if rival then   -- down from the roofs, in their own light
            fighters[id].till = now() + 1.6
            game.after(0.28, function()
                game.sound("slam", {x = x, y = y, z = z}, 0.7)
                game.effect(rival.burst, {x = x, y = y + 0.1, z = z})
                for i = 1, 2 do game.ring({x = x, y = y + 0.06, z = z}, 0.3 * i, {to_radius = 2.5 + i, seconds = 0.35 + i * 0.1, color = rival.color, size = 7 - i * 2}) end
            end)
        end
        if master then   -- out of the sky, and then he shows what is in him
            fighters[id].till = now() + 2.6
            game.after(0.28, function()
                game.sound("slam", {x = x, y = y, z = z}, 1)
                game.effect("rock_burst", {x = x, y = y + 0.1, z = z})
                for i = 1, 3 do game.ring({x = x, y = y + 0.06, z = z}, 0.4 * i, {to_radius = 4 + i, seconds = 0.4 + i * 0.1, color = "#ff5040", size = 8 - i * 2}) end
                for _, p in game.players() do lean(p, 1.6) end
            end)
            game.after(1.35, function() rage(id, 1.2) end)
        end
        if not rival then game.effect("shadow_smoke", {x = x, y = y + 0.9, z = z}) end
        game.sound("arrive", {x = x, y = y + 1, z = z}, 0.9)
        game.label(id, bar(fighters[id]), {color = "#ffb9a8", size = 20, height = 2.05})
        game.walk_to(id, {x = x + 0.3, y = y, z = z}, {later = true})
        play(id, (master or rival) and "arrive" or "bow", {fade = 0})
    end)
end

local WAVES = {
    {text = "First bell: one shadow", {"ronin", -8, 0}},
    {text = "Second bell: two shadows", {"ronin", -9, 4}, {"ronin", 1, -12}},
    {text = "Third bell: three shadows", {"ronin", -10, 0}, {"ronin", 3, -13}, {"ronin", 3, 13}},
    {text = "Fourth bell: Akari, the flame", sub = "a sword as quick as yours", {"akari", -9, 0}},
    {text = "Fifth bell: Toru, the storm", sub = "bare fists, and he is on you in a blink", {"toru", -10, 1}},
    {text = "Last bell: the Moon Oni", sub = "it does not flinch: parry it, then strike", {"master", -10, 0}},
}
local function say(text, sub, seconds)
    game.ui_set(nil, "title", text)
    game.ui_set(nil, "sub", sub)
    game.after(seconds or 3.2, function() game.ui_set(nil, "title", nil) game.ui_set(nil, "sub", nil) end)
end
local function next_wave()
    wave += 1
    local w = WAVES[wave]
    if not w then
        wave, waiting = 0, false
        say("THE NIGHT IS YOURS", "ring the bell to fight again", 7)
        game.sound("gong", nil, 0.7)
        return
    end
    say(w.text, w.sub)
    game.sound("drum", nil, 1)
    game.after(0.45, function() game.sound("drum", nil, 1) end)
    for i, s in ipairs(w) do spawn_foe(s[1], s[2], s[3], 1.2 + i * 0.5) end
end
function ring_bell(p)
    if now() < (waiting_bell or 0) then return end
    waiting_bell = now() + 3
    fighters[p].help = false   -- the help would cover the words of the bell
    game.ui_set(p, "help", nil)
    game.sound("gong", BELL, 1)
    game.ring({x = BELL.x, y = 0.08, z = BELL.z}, 0.5, {to_radius = 9, seconds = 1.4, color = "#d9a441"})
    if not waiting then
        waiting, wave = true, 0
        next_wave()
    end
end
waiting_bell = 0

function fall(id, flung)
    local f = fighters[id]
    f.dead = true
    stop_acting(f)
    f.guard = nil
    -- a hard last blow throws a shadow into the air; it does not get up again
    flung = f.foe and not f.master and not f.rival and (flung or f.down)
    local down = FALLS
    if f.rival then   -- on one knee, and that is that
        down = 0.3
        play(id, "kneel", {fade = 0.12})
        game.after(0.9, function() if fighters[id] == f then game.ui_set(nil, "title", f.rival.bye) end end)
        game.after(3.2, function() game.ui_set(nil, "title", nil) end)
    elseif flung then
        if f.down ~= "slammed" and f.down ~= "launched" then play(id, "launched", {fade = 0.05}) end
        if f.down == "slammed" then down = 0.7 else
            down = ALOFT + 0.35
            game.after(ALOFT + 0.18, function() if game.entity(id) then play(id, "slammed", {fade = 0.05}) end end)   -- the stop of the last blow counts too
        end
    else play(id, "dead") end
    slow(id, "dead", {stun = true}, 5)
    local at = game.entity(id).pos
    game.after(down, function() local e = game.entity(id) if e and f.dead then game.sound("body_fall", e.pos, 0.8) end end)
    if f.foe then
        game.stop(id)
        game.label(id, nil)
        game.after(down + (f.rival and 2.4 or 0.8), function()   -- lies still for a moment, then falls apart
            local e = game.entity(id)
            if e then
                if f.rival then game.sound("whirl", e.pos, 0.6) game.effect(f.rival.burst, up(e.pos, 0.6))
                else game.sound("fall_shadow", e.pos, 1) game.effect("shadow_smoke", up(e.pos, 0.4)) end
                game.effect("petal_burst", up(e.pos, 0.4))
                game.remove(id)
            end
            fighters[id] = nil
            alive -= 1
            if alive <= 0 and waiting then
                alive = 0
                for _, p in game.players() do local g = fighters[p] if g and not g.dead then g.hp = math.min(g.max, g.hp + 35) hud(p, g) end end
                game.after(2.2, next_wave)
            end
        end)
    else
        game.ui_set(id, "hp", 0)
        game.ui_set(id, "title", "YOU FELL")
        game.ui_set(id, "sub", "breathe, and stand up again")
        game.after(3.4, function()
            game.ui_set(id, "title", nil)
            game.ui_set(id, "sub", nil)
            for other, g in fighters do if g.foe then game.remove(other) fighters[other] = nil end end
            alive, waiting, wave = 0, false, 0
            f.dead, f.hp, f.combo = false, f.max, 0
            game.end_movement_effect(id)
            game.move(id, HOME, 180)
            play(id, nil)
            hud(id, f)
            game.sound_to(id, "rise", 0.8)
        end)
    end
end

-- away from a beating, over the hands and out of reach
function slip(id, f)
    game.after(0.12, function()
        local e = game.entity(id)
        if not e or fighters[id] ~= f or f.dead or f.down then return end
        stop_acting(f)
        f.chain, f.state, f.till, f.safe = nil, "rest", now() + moves.flip.len, now() + moves.flip.len * 0.8
        play(id, "flip", {fade = 0.05})
        game.sound("whirl", e.pos, 0.7)
        -- the next attack goes through whatever hits them: parry it or get away
        f.poise = true
        game.after(moves.flip.len, function() if fighters[id] == f and not f.dead then local at = game.entity(id).pos
            game.ring(up(at, 0.06), 0.3, {to_radius = 2.4, seconds = 0.4, color = f.rival.color, size = 6}) game.effect(f.rival.burst, up(at, 0.2)) end end)
        game.after(4, function() if fighters[id] == f and f.state ~= "cut" and f.state ~= "wind" then f.poise = nil end end)
        local dx, dz = turned(e.yaw, -9, 0)
        if dist(e.pos, {x = 0, y = e.pos.y, z = 0}) > 9 then   -- near the walls: sideways past the player, back into the yard
            dx, dz = turned(e.yaw, -2, 10)
            if dx * e.pos.x + dz * e.pos.z > 0 then dx, dz = turned(e.yaw, -2, -10) end
        end
        push(id, {velocity = {x = dx, y = 0, z = dz}, seconds = 0.45})
    end)
end
-- Falling Flame and Thunder Hammer: up, and down on the place where the player stood
function rival_special(id, f)
    local r, m = f.rival, moves[f.style.key .. "_special"]
    act(id, "special", {damage = 16, push = 5, heavy = true, no_hits = true})
    game.float_text(id, r.special, {color = r.color, size = 34, seconds = 1.1, height = 2.3})
    game.sound("whirl", game.entity(id).pos, 0.7)
    game.after(m.hit[1], function()
        local e = game.entity(id)
        if not e or not f.act or f.act.clip ~= "special" then return end
        local dx, dz = turned(e.yaw, 0.9, 0)
        local c = {x = e.pos.x + dx, y = e.pos.y + 0.06, z = e.pos.z + dz}
        game.sound("slam", c, 0.9)
        game.effect(r.burst, up(c, 0.1))
        for i = 1, 3 do game.ring(c, 0.3 * i, {to_radius = 2.6 + i * 0.4, seconds = 0.35 + i * 0.1, color = r.color, size = 8 - i * 2}) end
        sweep(id, c, 2.9, 20, 5, true)
        for _, p in game.players() do lean(p, 1.4) end
    end)
end

local function think(id, f, e)
    if f.dead then return end
    if f.down then tumble(id, f) return end
    if f.master and not f.raged and f.hp < f.max / 2 and f.state ~= "cut" and f.state ~= "open" then   -- half beaten: he gets angry, and quicker
        f.raged, f.chain, f.state, f.till, f.safe = true, nil, "rest", now() + 1.3, now() + 1.3
        game.stop(id)
        rage(id, 1.2)
        sweep(id, e.pos, 3.2, 1, 6, true)
        return
    end
    local target, d
    for _, p in game.players() do
        local g = fighters[p]
        if g and not g.dead and not g.menu then     -- they wait while the menu is open
            local q = game.entity(p)
            local k = dist(q.pos, e.pos)
            if not d or k < d then target, d = q, k end
        end
    end
    local t = now()
    if not target then if f.state ~= "idle" then game.stop(id) play(id, nil) f.state = "idle" end return end
    local face = yaw_to(e.pos, target.pos)
    local function look() if turn_between(e.yaw, face) > 4 then game.move(id, e.pos, face) end end
    if f.state == "arrive" or f.state == "hurt" or f.state == "open" or f.state == "rest" or f.state == "down" then
        if f.state == "rest" and t > f.till - 0.3 then look() end
        if t >= f.till then f.state = "walk" play(id, nil) f.step = 0 end
    elseif f.state == "idle" then f.state = "walk" f.step = 0
    elseif f.state == "walk" then
        local busy = 0
        for _, g in fighters do if g.foe and (g.state == "wind" or g.state == "cut") then busy += 1 end end
        local near = f.rival and f.rival.reach or f.master and 3.0 or 2.5
        if d < near and busy < 2 then
            game.stop(id)
            look()
            f.state, f.till = "wind", t + (f.rival and f.rival.wait or f.raged and 0.38 or f.master and 0.5 or 0.62)
            play(id, "guard")
            game.sound(f.master and "oni_draw" or "foe_draw", up(e.pos, 1.2), 0.8)
            game.ring(up(e.pos, 0.05), 1.6, {to_radius = 0.3, seconds = f.till - t, color = "#ff5040"})
            game.effect("glint", up(e.pos, 1.5))
        elseif t > (f.step or 0) then
            f.step = t + 0.5
            if d >= near then game.follow(id, target.id, busy >= 2 and 4 or 2.0, {run = d > (f.rival and 3.5 or 6), later = true}) else game.stop(id) look() end
        end
    elseif f.state == "wind" then
        look()
        if t >= f.till then
            local n = f.rival and (f.chain or game.random(1, 2)) or f.master and (f.chain or game.random(1, 3)) or (game.random() < 0.7 and game.random(1, 2) or 3)
            if f.rival and game.random() < 0.25 and not f.chain then
                f.state = "cut"
                rival_special(id, f)
                f.till = t + moves[f.style.key .. "_special"].len
            elseif f.master and game.random() < 0.22 and not f.chain then
                f.state = "cut"
                specials.stone(id, f)
                f.till = t + moves.stone_special.len
            else
                f.state = "cut"
                act(id, tostring(n), {damage = f.rival and f.rival.damage or f.master and 20 or 11, sound = f.style.sounds[n], push = 3.5, heavy = f.master or f.rival and n == 3})
                f.till = t + moves[f.style.key .. "_" .. n].len
            end
            f.chain = (f.master or f.rival) and n < 3 and (n + 1) or nil
        end
    elseif f.state == "cut" then
        if t >= f.till then
            stop_acting(f)
            if f.chain and d < 4 then f.state, f.till = "wind", t + 0.12 else
                f.chain = nil
                if f.rival then f.poise = nil end
                f.state, f.till = "rest", t + (f.raged and 0.4 or 0.7) + game.random() * 0.8
                play(id, nil)
                if d < 1.6 then local dx, dz = turned(e.yaw, -3, 0) push(id, {velocity = {x = dx, y = 0, z = dz}, seconds = 0.35}) end
            end
        end
    end
end

-- ------------------------------------------------------------------ every tick
game.on("tick", function()
    play_late()
    local t = now()
    for id, f in fighters do
        local e = game.entity(id)
        if not e then fighters[id] = nil continue end
        if f.act then
            blade_step(id, f, f.act, e)
            if f.act and t >= f.act.t0 + f.act.m.len then
                local was = f.act
                f.act = nil
                if not f.foe and not f.dead then
                    if f.next_style then set_style(id, f.next_style) f.next_style = nil
                    elseif f.queued then f.queued = nil attack(id)
                    elseif f.style.key == "iai" and (was.clip == "1" or was.clip == "2" or was.clip == "3") then
                        f.sheathing = true
                        f.clicked, f.slid = nil, nil
                        play(id, "sheathe")
                        f.sheathe_at = t
                    else play(id, nil) end
                end
            end
        end
        if f.foe then think(id, f, e) continue end
        camera(id)
        if f.dead then continue end
        -- let go of a queued cut as soon as the last one allows it
        if f.queued and f.act and f.act.clip ~= "special" and t - f.act.t0 > (f.act.m.hit[1] or 0.3) + 0.13 then f.queued = nil attack(id) end
        if f.sheathing then
            local mo = game.motion(id)
            if f.act or t - f.sheathe_at > 1.22 or (t < (f.busy or 0)) then
                f.sheathing = nil
                if not f.act and t >= (f.busy or 0) then play(id, nil) end
            elseif t - f.sheathe_at > 0.5 and not f.slid then f.slid = true game.sound("sheathe", up(e.pos, 1), 0.7)
            elseif t - f.sheathe_at > 1.0 and not f.clicked then f.clicked = true game.sound("click", e.pos, 0.7)
            elseif mo and mo.ground_speed and mo.ground_speed > 1 and t - f.sheathe_at > 0.1 then f.sheathing = nil play(id, nil) end
            if not f.sheathing then f.clicked = nil end
        end
        -- guard
        local wants = game.held(id, "secondary") and not f.act and t >= (f.busy or 0)
        if wants and not f.guard then
            f.guard = t
            f.sheathing = nil
            play(id, "guard")
            game.sound("guard_up", up(e.pos, 1.2), 0.6)
            slow(id, "guard", {speed = 0.45, jump = 0})
        elseif not wants and (f.guard or f.was_guard) then
            f.guard = nil
            game.end_movement_effect(id, "guard")
            if not f.act and t >= (f.busy or 0) then play(id, nil) end
        end
        f.was_guard = f.guard ~= nil
        if not f.act and not f.guard and not f.sheathing and f.busy and f.busy > 0 and t >= f.busy then f.busy = 0 play(id, nil) end
        if f.hp < f.max and t - (f.last_hurt or 0) > 5 and #enemies() == 0 then f.hp = math.min(f.max, f.hp + 0.6) end
        local left = math.max(0, (f.ready[f.n] or 0) - t)
        if left <= 0 and not f.told then f.told = true game.sound_to(id, "ready", 0.6) end
        game.ui_set(id, "hp", math.floor(f.hp))
        game.ui_set(id, "charge", math.floor((1 - left / f.style.wait) * 50) * 2)
        game.ui_set(id, "near_bell", (dist(e.pos, BELL) < 3.4 and not waiting) or nil)
        if e.pos.y < -4 or math.abs(e.pos.x - 8) > 95 or math.abs(e.pos.z) > 85 then game.move(id, HOME, 180) end
    end
end)

-- ------------------------------------------------------------------ the night itself
-- look every body over once while the game loads: the first look at one takes a moment
for _, rig in {"samurai_water", "samurai_iai", "samurai_wind", "samurai_stone", "ronin_water", "ronin_iai", "ronin_wind", "ronin_stone", "master_stone"} do
    local id = game.spawn{kind = "warm", pos = {x = 54, y = 6, z = 0}, rig = rig}
    game.play(id, "guard")
    game.remove(id)
end
for _, p in POSTS do game.stamp("straw_post", {x = p[1], y = 0, z = p[2]}) end
game.spawn{kind = "moon", name = "moon", pos = {x = -186, y = 72, z = 98}, model = "moon", scale = 2}
local TREES = {{-5.5, 5.4, -3.5}, {-9, 4.4, 31}, {17.5, 4.6, 31}, {37, 9.4, -16}, {37, 9.4, 16}, {-6, 4.4, -27}, {14.5, 4.6, -29}}
game.every(0.9, function()
    for _, p in game.players() do
        local e = game.entity(p)
        for i, t in TREES do
            if (t[1] - e.pos.x) ^ 2 + (t[3] - e.pos.z) ^ 2 < 900 then
                game.effect("petals", {x = t[1] + (game.random() - 0.5) * 5, y = t[2], z = t[3] + (game.random() - 0.5) * 5})
            end
        end
        if (e.pos.x - 4) ^ 2 + (e.pos.z - 39) ^ 2 < 900 then
            game.effect("fireflies", {x = 4 + (game.random() - 0.5) * 22, y = 0.8, z = 39 + (game.random() - 0.5) * 18})
        elseif e.pos.x < -18 then
            game.effect("fireflies", {x = e.pos.x + (game.random() - 0.5) * 12, y = e.pos.y + 1, z = e.pos.z + (game.random() - 0.5) * 12})
        end
    end
end)
game.loop("night", "night", {volume = 0.5, fade = 2})
-- calm music in two parts that take turns, each ringing out under the next; drums at once
-- while there is somebody to fight
local next_part, part, fighting = 0, 1, false
game.every(0.1, function()
    local t = now()
    if waiting ~= fighting then
        fighting = waiting
        game.loop("duel", waiting and "duel" or nil, {volume = 0.55, fade = waiting and 0.4 or 3})
        for i = 1, 2 do game.loop("calm_" .. i, nil, {fade = 1.5}) end
        next_part = t + 4
    end
    if fighting or t < next_part then return end
    part = 3 - part
    local slot = "calm_" .. part
    game.loop(slot, slot, {volume = 0.4, fade = 0})
    next_part = t + 15.24
    game.after(17, function() if not fighting then game.loop(slot, nil, {fade = 0.1}) end end)
end)
