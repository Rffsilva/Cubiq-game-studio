-- The player: walking, the pole, the lantern's four flames, dodging, gliding, falling in the water.
-- world: none
local U = require("util")
local Look = require("look")
local S = require("state")
local C = require("cast")
local F = require("foes")
local Ice = require("ice")
local health = require("kit/health")
local kit = require("kit/core")
local H = {list = {}, lit = function() return false end, targets = {}, updrafts = {}, interact_hint = nil, on_boom = nil, on_fire = nil}
local COST = {ember = 12, tide = 22, blast = 26, gale = 14}
local WAIT = {ember = 0.42, tide = 0.7, blast = 0.8, gale = 0.6}
local WALK, RUN = 3.2, 6.4
local bolts = {}       -- projectile -> what it is
H.NAMES = {ember = "Ember", tide = "Tide", blast = "Blast", gale = "Gale"}
H.WHAT = {ember = "a bolt of fire: lights braziers", tide = "freezes water and foes", blast = "a bomb: breaks cracked rock", gale = "pushes, lifts, and glides"}

function H.max_fuel() return 100 + 20 * S.oil end
function H.max_hp() return 100 + 15 * S.hearts end
local function lantern(p, flame)
    local l = C.hero.lantern
    pcall(game.attach, p, l.part, string.format(l.model, flame), {offset = l.offset, turn = l.turn})
    U.shine("lantern" .. p, p, 9, {color = U.COLOR[flame], strength = 1.3, flicker = 0.2, height = 0.95, side = 0.35, ahead = 0.4})
end
local function camera(p, tilt) game.set_camera({view = "third", distance = 4.2, height = 0.5, side = 0.45, fov = 80, tilt = tilt or 0}, p) end
H.camera = camera
-- a hit pushes the camera over like a door on a spring: it swings back by itself, and two hits add up
function H.shake(p, k)
    local h = H.list[p]
    if h then h.sway, h.sway_v = h.sway or 0, math.clamp((h.sway_v or 0) + k * 9, -42, 42) end
end
local function sway(p, h, dt)
    if not h.sway then return end
    for _ = 1, 2 do
        h.sway_v += (-420 * h.sway - 15 * h.sway_v) * dt / 2
        h.sway += h.sway_v * dt / 2
    end
    if math.abs(h.sway) < 0.04 and math.abs(h.sway_v) < 1.5 then h.sway, h.sway_v = nil, nil end
    camera(p, h.sway or 0)
end

function H.slots(p)
    local h = H.list[p]
    for i, f in S.FLAMES do
        local have = S.flames[f]
        game.ui_set(p, "slot" .. i, have and {icon = "flame_" .. f, on = h.flame == f, tip = H.NAMES[f] .. ": " .. H.WHAT[f]} or nil)
    end
    game.ui_set(p, "flame_name", H.NAMES[h.flame])
    game.ui_set(p, "flame_what", H.WHAT[h.flame])
    game.ui_set(p, "flame_color", U.COLOR[h.flame])
end
function H.choose(p, flame)
    local h = H.list[p]
    if not S.flames[flame] or h.flame == flame then return end
    h.flame = flame
    lantern(p, flame)
    H.slots(p)
    game.sound_to(p, "ui_move", 0.6)
end
function H.numbers(p)
    game.ui_set(p, "glimmers", S.glimmers)
    game.ui_set(p, "buns", S.bun_max > 0 and S.buns or nil)
    game.ui_set(p, "buns_show", S.bun_max > 0)
end
function H.refresh_all() for p in H.list do H.numbers(p) H.slots(p) end end
function H.set_max()
    for p in H.list do
        local e = game.entity(p)
        if e and not e.props.dead then health.set_max(p, H.max_hp()) end
    end
end
function H.join(p)
    H.list[p] = {fuel = H.max_fuel(), flame = "ember", combo = 0, combo_at = 0, busy = 0, cast_at = 0, dodge_at = 0, dry = game.entity(p).pos, dry_t = 0, wet = 0, air = 0}
    game.set_keys({own_menu = true}, p)
    Look.join(p)
    game.rig(p, Look.rig(C.hero.rig))
    lantern(p, "ember")
    camera(p)
    game.set_inventory(p, false)
    H.slots(p)
    H.numbers(p)
    game.set_prop(p, "max_hp", H.max_hp())
end
function H.leave(p) H.list[p] = nil H.menu() end
-- a player's open menu ("menu", "journal") or nil; the world waits when everybody has one open
function H.menu(p, what)
    if p and H.list[p] then
        H.list[p].menu = what
        if not what then H.list[p].shut = U.now() end
    end
    S.paused = next(H.list) ~= nil
    for _, h in H.list do if not h.menu then S.paused = false end end
end

-- ------------------------------------------------------------------ getting hurt
-- pushed by a boss: whoever is gliding glides on once the push is over
function H.push(p, m)
    U.push(p, m)
    if H.list[p] then H.list[p].regain = U.now() + m.seconds end
end
function H.hurt(p, amount, by, how)
    local h, e = H.list[p], game.entity(p)
    if not h or not e or e.props.dead or S.busy or S.paused or U.now() < (h.safe or 0) then return false end
    how = how or {}
    h.safe = U.now() + 0.55
    h.hurt_at = U.now()
    game.damage(p, amount, by)
    game.sound("hurt_wick", e.pos, 0.9)
    game.effect("hit_spark", U.up(e.pos, 1.1))
    H.shake(p, amount > 15 and 4 or 2)
    game.ui_set(p, "hurt", true)
    game.after(0.25, function() if game.entity(p) then game.ui_set(p, "hurt", nil) end end)
    if not game.prop(p, "dead") then
        if U.now() > h.busy or amount > 14 then U.act(p, "hurt", 0.36) h.busy = math.max(h.busy, U.now() + 0.25) end
        if how.from and how.shove then
            local x, z = U.unit(how.from, e.pos)
            U.push(p, {velocity = {x = x * how.shove, y = 0, z = z * how.shove}, seconds = 0.2}) h.gliding = nil
            h.shoved = U.now() + 0.2
        end
    end
    return true
end
F.hurt_player = H.hurt
kit.on("death", function(p)
    local h = H.list[p]
    if not h then return end
    U.act(p, "dead")
    h.gliding = nil
    game.set_motion(p, nil)
    game.sound_to(p, "dark_closes", 0.6)
    U.banner("The dark closes in", "...but a lamp is still burning for you", 3)
    H.deaths = (H.deaths or 0) + 1
    if H.on_death then H.on_death(p) end
end)
kit.on("respawn", function(p)
    local h = H.list[p]
    if not h then return end
    U.rest(p)
    game.sound_to(p, "checkpoint", 0.45)
    h.fuel, h.busy, h.wet = H.max_fuel(), 0, 0
    h.dry = game.entity(p).pos
    h.safe = U.now() + 2
end)

-- ------------------------------------------------------------------ aiming
-- where the player is pointing: foes, braziers and mirrors close to the middle of the view win
local function aim_point(p, dir, eye, range, wide)
    local yaw = math.deg(math.atan2(dir.z, dir.x))
    local rx, rz = U.turned(yaw, 0, 0.45)
    local cam = {x = eye.x - dir.x * 4 + rx, y = eye.y + 0.5 - dir.y * 4, z = eye.z - dir.z * 4 + rz}
    local best, bs, bid
    local function try(at, id, size)
        local d, n = U.dir(eye, at)
        if n > range then return end
        local c = U.dir(cam, at)
        local a = math.max(d.x * dir.x + d.y * dir.y + d.z * dir.z, c.x * dir.x + c.y * dir.y + c.z * dir.z)
        local off = math.deg(math.acos(math.clamp(a, -1, 1)))
        if off < (wide or 7) + math.deg(math.atan(size / math.max(n, 0.5))) and (not bs or off + n * 0.15 < bs) then best, bs, bid = at, off + n * 0.15, id end
    end
    for id, f in F.list do
        local e = not f.dead and game.entity(id)
        if e then try(U.up(e.pos, f.d.height * 0.55), id, f.d.width) end
    end
    for id, t in H.targets do
        local at = type(t) == "function" and t() or t
        if at then try(at, id, 0.6) end
    end
    if best then return best, bid end
    local hit = game.hit_scan({cam.x + dir.x * 4.3, cam.y + dir.y * 4.3, cam.z + dir.z * 4.3}, dir, range, p)
    if hit then return hit.point end
    return {x = cam.x + dir.x * range, y = cam.y + dir.y * range, z = cam.z + dir.z * range}
end

-- ------------------------------------------------------------------ the pole
local function swing(p)
    local h, e = H.list[p], game.entity(p)
    local now = U.now()
    if now < h.busy then
        if now > h.busy - 0.34 and not h.queued then h.queued = true game.after(h.busy - now, function() if H.list[p] == h then h.queued = nil if not S.busy then swing(p) end end end) end
        return
    end
    if e.props.dead or h.gliding then return end
    h.combo = now - h.combo_at < 0.7 and h.combo % 3 + 1 or 1
    local a = C.hero.swings[h.combo]
    h.busy, h.combo_at = now + a.len * 0.86, now + a.len
    U.act(p, a.clip, a.len)
    U.slow(p, "swing", {speed = 0.3, jump = 0}, a.len * 0.8)
    game.after(math.max(0, a.hit - 0.12), function() if game.entity(p) then game.sound(a.sound, game.entity(p).pos, 0.8) end end)
    -- step to the nearest one in front
    local best, bd
    for id, f in F.list do
        local q = not f.dead and game.entity(id)
        if q then
            local d = U.dist(q.pos, e.pos)
            if d < 3.6 and U.between(e.yaw, U.yaw_to(e.pos, q.pos)) < 60 and (not bd or d < bd) then best, bd = q, d end
        end
    end
    local yaw = best and U.yaw_to(e.pos, best.pos) or e.yaw
    local step = best and math.clamp(bd - 1.1, 0, 2.2) or 0.35
    if step > 0.05 and e and game.motion(p) and game.motion(p).on_ground then
        local x, z = U.turned(yaw, step / 0.2, 0)
        U.push(p, {velocity = {x = x, y = 0, z = z}, seconds = 0.2})
    end
    game.after(a.hit, function()
        local q = game.entity(p)
        if not q or q.props.dead then return end
        q.yaw = yaw
        local at = U.front(q, a.reach * 0.75, 0, 0.9)
        local far = a.reach * 0.75 + a.radius
        local c = U.COLOR[h.flame]
        for i = -3, 2 do   -- the light the lantern leaves behind
            local a1, a2 = (i * 24) * (h.combo == 2 and -1 or 1), ((i + 1) * 24) * (h.combo == 2 and -1 or 1)
            local x1, z1 = U.turned(yaw + a1, 1.75, 0)
            local x2, z2 = U.turned(yaw + a2, 1.75, 0)
            game.beam({x = q.pos.x + x1, y = q.pos.y + 1.05 + i * 0.07, z = q.pos.z + z1}, {x = q.pos.x + x2, y = q.pos.y + 1.05 + (i + 1) * 0.07, z = q.pos.z + z2}, {color = c .. "90", size = 10, seconds = 0.14})
        end
        local n = 0
        for id, f in F.list do
            local o = not f.dead and game.entity(id)
            if o then
                local flat = U.flat(o.pos, q.pos) - f.d.width * 0.5
                if flat < far and math.abs(o.pos.y - q.pos.y) < 2 and (flat < 0.9 or U.between(yaw, U.yaw_to(q.pos, o.pos)) < 80) then
                    n += 1
                    F.strike(id, a.damage * (1 + 0.3 * S.pole), p, {heavy = a.heavy, shove = a.heavy and 6 or 2.5, from = q.pos})
                end
            end
        end
        for id, fn in U.hittable do
            local o = game.entity(id)
            if o and U.dist(U.up(o.pos, 0.6), at) < a.radius + 0.8 then n += 1 fn(p, "pole", a.damage * (1 + 0.3 * S.pole)) end
        end
        if n > 0 then
            H.shake(p, a.heavy and 2.2 or 1.1)
            h.fuel = math.min(H.max_fuel(), h.fuel + 4 * n)
        end
        if a.heavy then game.effect("ground_burst", U.front(q, a.reach, 0, 0.1)) end
    end)
end

-- ------------------------------------------------------------------ the four flames
local casts = {}
function casts.ember(p, e, h, dir, eye)
    game.after(C.hero.cast.hit, function()
        local q = game.entity(p)
        if not q then return end
        local from = U.front(q, 0.5, 0.25, 1.45)
        local to = aim_point(p, dir, eye, 34)
        local id = game.shoot{from = from, dir = U.dir(from, to), speed = 27, life = 1.6, owner = p, radius = 0.3, model = "ember_bolt", name = "ember_bolt", effect = "ember_burst"}
        if id then game.light(id, 6, {color = U.COLOR.ember, strength = 1.6, height = 0}) bolts[id] = {kind = "ember", by = p} end
        game.sound("bolt_ember", from, 0.8)
    end)
end
function casts.tide(p, e, h, dir, eye)
    game.after(C.hero.cast.hit, function()
        local q = game.entity(p)
        if not q then return end
        local yaw = math.deg(math.atan2(dir.z, dir.x))
        local n = Ice.freeze(q.pos, yaw)
        local from = U.front(q, 0.6, 0.2, 1.3)
        game.effect("frost_breath", from, {x = dir.x, y = dir.y * 0.4, z = dir.z})
        game.sound(n > 0 and "freeze" or "bolt_tide", q.pos, 0.9)
        for id, f in F.list do
            local o = not f.dead and game.entity(id)
            if o and U.dist(o.pos, q.pos) < 7 and U.between(yaw, U.yaw_to(q.pos, o.pos)) < 32 then F.strike(id, 6, p, {from = q.pos, shove = 0}) F.freeze(id, 3.2) end
        end
        for id, fn in U.hittable do
            local o = game.entity(id)
            if o and U.dist(o.pos, q.pos) < 7.5 and U.between(yaw, U.yaw_to(q.pos, o.pos)) < 35 then fn(p, "tide", 8) end
        end
    end)
end
function casts.blast(p, e, h, dir, eye)
    game.after(C.hero.throw.hit, function()
        local q = game.entity(p)
        if not q then return end
        local from = U.front(q, 0.4, 0.3, 1.7)
        local to = aim_point(p, dir, eye, 20)
        local far = U.dist(from, to)
        local T, g = math.clamp(far / 12, 0.3, 1.4), 15
        local v = {x = (to.x - from.x) / T, y = (to.y - from.y) / T + 0.5 * g * T, z = (to.z - from.z) / T}
        local n = math.sqrt(v.x ^ 2 + v.y ^ 2 + v.z ^ 2)
        local id = game.shoot{from = from, dir = {x = v.x / n, y = v.y / n, z = v.z / n}, speed = n, gravity = g, life = 6, owner = p, radius = 0.25, model = "bomb", name = "bomb"}
        if id then game.light(id, 5, {color = U.COLOR.blast, strength = 1.3, flicker = 0.5, height = 0}) bolts[id] = {kind = "blast", by = p} end
        game.sound("bomb_throw", from, 0.8)
    end)
end
function casts.gale(p, e, h, dir, eye)
    game.sound("gust", e.pos, 0.9)
    local yaw = math.deg(math.atan2(dir.z, dir.x))
    local m = game.motion(p)
    if m and not m.on_ground and not h.hopped then
        h.hopped = true h.gliding = nil
        game.set_motion(p, nil)
        game.launch(p, {x = dir.x * 5, y = 8, z = dir.z * 5})
        game.effect("gale_puff", e.pos, {x = 0, y = -1, z = 0})
        return
    end
    game.effect("gale_gust", U.front(e, 0.6, 0, 1.1), {x = dir.x, y = 0.1, z = dir.z})
    for id, f in F.list do
        local o = not f.dead and game.entity(id)
        if o and U.dist(o.pos, e.pos) < 7.5 and U.between(yaw, U.yaw_to(e.pos, o.pos)) < 40 then F.strike(id, 9, p, {from = e.pos, shove = 9, lift = not f.d.heavy and 4.5 or nil, heavy = true}) end
    end
    for _, id in game.near(U.front(e, 3, 0, 1), 4.5, "projectile") do      -- spit blown back
        if F.shots()[id] then F.shots()[id] = nil game.remove(id) end
    end
    for id, fn in U.hittable do
        local o = game.entity(id)
        if o and U.dist(o.pos, e.pos) < 7.5 and U.between(yaw, U.yaw_to(e.pos, o.pos)) < 45 then fn(p, "gale", 10) end
    end
end
function H.boom(pos, by)
    game.effect("boom", pos)
    game.light(pos, 14, {color = "#ffb060", strength = 5, seconds = 0.45})
    game.sound("boom", pos, 1)
    game.ring({pos.x, pos.y + 0.1, pos.z}, 0.5, {to_radius = 3.4, seconds = 0.35, color = U.COLOR.blast})
    F.area(pos, 3.1, 48, by, {heavy = true, shove = 7, lift = 4, from = pos})
    for id, fn in U.hittable do
        local o = game.entity(id)
        if o and U.dist(U.up(o.pos, 0.8), pos) < 3.6 then fn(by, "blast", 48) end
    end
    for p in H.list do local e = game.entity(p) if e and U.dist(e.pos, pos) < 14 then H.shake(p, 3) end end
    if H.on_boom then H.on_boom(pos, by) end
    if H.on_fire then H.on_fire(pos, 2.2, by) end
end
game.on("projectile_hit", function(hit)
    local b = bolts[hit.id]
    if not b then return end
    bolts[hit.id] = nil
    if b.kind == "blast" then H.boom(hit.pos, b.by) return end
    if hit.target and F.is(hit.target) then F.strike(hit.target, 15 * (1 + 0.15 * S.pole), b.by, {from = hit.pos, shove = 1.5})
    elseif hit.target and U.hittable[hit.target] then U.hittable[hit.target](b.by, "ember", 15) end
    if H.on_fire then H.on_fire(hit.pos, 1.3, b.by) end
end)
local function cast(p, dir, eye)
    local h, e = H.list[p], game.entity(p)
    local now = U.now()
    if e.props.dead or now < h.cast_at or (now < h.busy and h.flame ~= "gale") then return end
    local cost = COST[h.flame]
    if h.fuel < cost then
        if now > (h.dry_note or 0) then h.dry_note = now + 3 U.note(p, "The lantern is low. It fills up again by itself, faster near a lit lamp.", 3) game.sound_to(p, "low_health", 0.4) end
        return
    end
    h.fuel -= cost
    h.fuel_at = now
    h.cast_at = now + WAIT[h.flame]
    h.busy = now + 0.3
    if not h.gliding then
        local a = h.flame == "blast" and C.hero.throw or C.hero.cast
        U.act(p, a.clip, a.len)
        if h.flame ~= "gale" then U.slow(p, "cast", {speed = 0.5}, 0.3) end
    end
    casts[h.flame](p, e, h, dir, eye)
end
local function dodge(p)
    local h, e, m = H.list[p], game.entity(p), game.motion(p)
    local now = U.now()
    if e.props.dead or now < h.dodge_at or not m or not m.on_ground then return end
    h.dodge_at = now + 0.75
    h.busy = now + 0.32
    h.safe = math.max(h.safe or 0, now + 0.42)
    local x, z = m.walking.x, m.walking.z
    if math.abs(x) + math.abs(z) < 0.2 then x, z = U.turned(e.yaw, -1, 0) end
    local n = math.max(0.1, math.sqrt(x * x + z * z))
    U.act(p, "dodge", C.hero.dodge.len)
    U.push(p, {velocity = {x = x / n * 6.5, y = 0, z = z / n * 6.5}, seconds = 0.36})
    game.sound("dodge", e.pos, 0.7)
end
function H.eat(p)
    local e = game.entity(p)
    if S.bun_max < 1 or e.props.dead then return end
    if S.buns < 1 or health.get(p) >= health.max(p) then
        U.note(p, S.buns < 1 and "No buns left. A lamp fills the bag again." or "You are not hurt. The bun keeps.", 2)
        game.sound_to(p, "low_health", 0.25)
        return
    end
    S.buns -= 1
    health.heal(p, 50)
    S.save()
    H.refresh_all()
    game.sound_to(p, "heart_up", 0.6)
    game.float_text(p, "+50", {color = "#9dff9d", size = 34})
end
game.on("action", function(p, which, dir, eye)
    local h = H.list[p]
    if not h or S.busy then return end
    if h.menu then return end
    if which == "primary" then swing(p)
    elseif which == "secondary" then cast(p, dir, eye)
    elseif which == "drop" then dodge(p)
    elseif which == "key1" or which == "key2" or which == "key3" or which == "key4" then H.choose(p, S.FLAMES[tonumber(string.sub(which, 4))])
    elseif which == "key5" then H.eat(p)
    elseif which == "scroll_up" or which == "scroll_down" then
        local i = table.find(S.FLAMES, h.flame)
        for _ = 1, 4 do
            i = (i - 1 + (which == "scroll_up" and -1 or 1)) % 4 + 1
            if S.flames[S.FLAMES[i]] then H.choose(p, S.FLAMES[i]) break end
        end
    end
end)

-- ------------------------------------------------------------------ every tick
-- the rising wind at a place: the one that goes highest, where two meet. `on` carries already:
-- it holds on a little past its edge and its top, so that nobody drops in and out of it
local function in_updraft(pos, on)
    local best
    for _, u in H.updrafts do
        local flat = (pos.x - u.pos.x) ^ 2 + (pos.z - u.pos.z) ^ 2
        if pos.y < u.top and pos.y > u.pos.y - 2 and flat < (u.radius + 0.5) ^ 2 and (not best or u.top > best.top) then best = u end
    end
    if not best and on and pos.y < on.top + 0.8 and (pos.x - on.pos.x) ^ 2 + (pos.z - on.pos.z) ^ 2 < (on.radius + 0.9) ^ 2 then best = on end
    return best
end
local n = 0
game.on("tick", function(dt)
    n += 1
    -- a bolt lights what it passes: braziers and mirrors have open bowls, with nothing for it to hit
    for id, b in bolts do
        local e = b.kind == "ember" and game.entity(id)
        if e then
            for name, t in H.targets do
                if type(t) == "table" and U.dist(e.pos, t) < 0.75 then
                    bolts[id] = nil
                    game.effect("hit_spark", t)
                    game.remove(id)
                    if H.on_fire then H.on_fire(t, 1.3, b.by) end
                    break
                end
            end
        end
    end
    for p, h in H.list do
        local e, m = game.entity(p), game.motion(p)
        if e then sway(p, h, dt) end
        if (h.gliding ~= nil) ~= (h.airy == true) then      -- the air under the coat, for as long as it carries
            h.airy = h.gliding ~= nil
            game.loop_to(p, "glide", h.airy and "glide_wind" or nil, {volume = 0.5, fade = h.airy and 0.5 or 0.35})
        end
        if e and m and not e.props.dead then
            local now = U.now()
            -- gliding
            if m.on_ground then h.air = 0 h.hopped = nil else h.air += dt end
            local want = S.flames.gale and h.air > 0.22 and game.held(p, "jump") and not m.in_water and not S.busy
            if want and (m.velocity.y < 0.5 or h.gliding) then
                local up = in_updraft(e.pos, h.gliding == "up" and h.draft)
                local mode = up and "up" or "glide"
                local again = h.regain and now >= h.regain
                if h.gliding ~= mode or up ~= h.draft or again then      -- also from one rising wind into the next, and after a push
                    h.draft, h.regain = up, nil
                    if again and h.gliding then U.act(p, "glide") end
                    if not h.gliding then U.act(p, "glide") game.sound("glide", e.pos, 0.7) end
                    h.gliding = mode
                    if up then
                        h.lift = 7.5
                        game.set_motion(p, {gravity = 0, drag = 0.4, velocity = {x = 0, y = h.lift, z = 0}})
                        if now > (h.gust_at or 0) then game.sound("gust", e.pos, 0.6) end
                        h.gust_at = now + 3
                    else game.set_motion(p, {mode = "glide", sink = 2.0}) end
                end
                if up and n % 2 == 0 and e.pos.y > up.top - 3 then     -- slower towards the top, and there it holds you
                    local lift = math.clamp((up.top - e.pos.y) * 2.5, -2, 7.5)
                    if math.abs(lift - h.lift) > 0.12 then
                        h.lift = lift
                        game.set_motion(p, {gravity = 0, drag = 0.4, velocity = {x = 0, y = lift, z = 0}})
                    end
                end
            elseif h.gliding then
                h.gliding = nil
                game.set_motion(p, nil)
                U.rest(p)
            end
            if n % 3 == 0 then
                -- the black water
                if m.in_water and not S.paused then
                    h.wet += 0.1
                    if now > (h.wet_at or 0) then
                        h.wet_at = now + 0.5
                        h.safe = 0
                        game.damage(p, 7)
                        game.sound("black_water", e.pos, 0.6)
                        game.effect("gloom_splash", U.up(e.pos, 0.8))
                        U.note(p, "The black water pulls you under!", 1.5)
                    end
                    if h.wet > (S.flames.tide and 2.2 or 0.8) and not game.prop(p, "dead") then
                        h.wet = 0
                        game.set_motion(p, nil) h.gliding = nil
                        game.move(p, U.up(h.dry, 0.1))
                        U.note(p, "Washed back to dry ground.", 3)
                    end
                elseif not m.in_water then
                    h.wet = 0
                    if m.on_ground and now - h.dry_t > 0.8 and not Ice.is_ice(e.pos) then
                        h.dry_t = now
                        h.dry, h.dry_next = h.dry_next or e.pos, e.pos
                    end
                end
                -- the lantern fills
                local lit = H.lit(e.pos)
                local top = H.max_fuel()
                if h.fuel < top then h.fuel = math.min(top, h.fuel + (lit and 30 or (now - (h.fuel_at or 0) > 1.2 and 9 or 3)) * 0.1) end
                if lit and now - (h.hurt_at or 0) > 3 and n % 15 == 0 and health.get(p) < health.max(p) then health.heal(p, 4) end
                game.ui_set(p, "fuel", math.floor(h.fuel / top * 100))
                game.ui_set(p, "hp", math.ceil(health.get(p) / health.max(p) * 100))
                game.ui_set(p, "hp_text", math.ceil(health.get(p)) .. " / " .. health.max(p))
                if health.get(p) < 28 and now > (h.beat or 0) then h.beat = now + 1.1 game.sound_to(p, "low_health", 0.5) end
            end
        end
    end
end)
return H
