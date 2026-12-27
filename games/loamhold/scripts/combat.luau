-- What the class skills are made of: who can be hit, stuns and slows, damage
-- over time, shields, buffs, dashes, ground that burns, beams and bolts.
-- world: none

local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")

local C = {}

local FOES = { gloomling = true, rattler = true, puffcap = true, warden = true, dummy = true }
C.FOES = FOES

local function at(e, up)
    return { x = e.pos.x, y = e.pos.y + (up or 1), z = e.pos.z }
end
C.at = at

local function unit(x, y, z)
    local l = math.sqrt(x * x + y * y + z * z)
    if l < 1e-6 then
        return { x = 1, y = 0, z = 0 }
    end
    return { x = x / l, y = y / l, z = z / l }
end
C.unit = unit

local flair = require("flair")

local function flat(v)
    return unit(v.x, 0, v.z)
end
C.flat = flat

local function foe(id)
    local e = id and game.entity(id)
    return if e and FOES[e.kind] then e else nil
end
C.foe = foe

---------------------------------------------------------------- pictures

local function cubes(name, pos, radius, n)
    for k = 1, n or 10 do
        local a = k / (n or 10) * math.pi * 2
        game.effect(name, { x = pos.x + math.cos(a) * radius, y = pos.y + 0.15, z = pos.z + math.sin(a) * radius })
    end
end

function C.ring(name, pos, radius, n)
    cubes(name, pos, radius, n)
    flair.wave(name, pos, radius)
end

function C.beam(name, from, to, step)
    flair.beam(name, from, to)
    local d = kit.dist(from, to)
    local n = math.clamp(math.ceil(d / (step or 0.8)), 1, 24)
    for k = 1, n do
        local t = k / n
        game.effect(name, { x = from.x + (to.x - from.x) * t, y = from.y + (to.y - from.y) * t, z = from.z + (to.z - from.z) * t })
    end
end

---------------------------------------------------------------- a player in a fight

local mine = {} -- player -> { buffs, soft, dash, channel }

function C.of(p)
    local m = mine[p]
    if not m then
        m = { buffs = {}, soft = 0, seen = 0 }
        mine[p] = m
    end
    return m
end

function C.forget(p)
    mine[p] = nil
end

-- Skills grow with the player's level.
function C.power(p)
    return 1 + 0.05 * math.min(20, (saves.data(p, "xp") or 0) // 100)
end

-- No harm from falling for a while (after a leap).
function C.soften(p, seconds)
    local m = C.of(p)
    m.soft = math.max(m.soft, game.time() + seconds)
end

function C.is_soft(p)
    return C.of(p).suited or C.of(p).soft > game.time()
end

local WALK, RUN, JUMP, GRAVITY = 4.4, 6.4, 1.235, 24

local function body(p)
    local m = C.of(p)
    local base = m.base or {}
    local speed, hidden = 1, nil
    local jump, gravity = base.jump or JUMP, base.gravity or GRAVITY
    for _, b in m.buffs do
        speed *= b.speed or 1
        jump = b.jump or jump
        gravity = b.gravity or gravity
        hidden = hidden or b.hidden
    end
    if m.dash then
        speed, jump = 0, 0 -- the dash carries them
    end
    if speed == 1 and jump == JUMP and gravity == GRAVITY and not next(base) and not m.air then
        game.set_movement(nil, p)
    else
        game.set_movement({ walk = (base.walk or WALK) * speed, run = (base.run or RUN) * speed, jump = jump, gravity = gravity, step = base.step, air_accel = m.air }, p)
    end
    game.set_prop(p, "hidden", hidden)
    -- unseen for real: other players and bots no longer see the body
    if hidden then
        game.hide(p)
    elseif game.hidden(p) then
        game.show(p)
    end
end

-- How someone moves before any buffs: { walk, run, jump, gravity, step }, or
-- nil for the usual (see suits.luau).
function C.base(p, moves)
    C.of(p).base = moves
    body(p)
end

-- Fly a player at the velocity v, called every tick. A push the player's own
-- machine knows of (game.set_motion), so the picture glides: a new launch each
-- tick would come as a surprise to it, and the view would shake. Gravity goes
-- on as ever. loose: the walking keys still pull at the speed.
function C.drive(p, v, loose)
    local m, now = C.of(p), game.motion(p)
    if not now then
        return
    end
    local air = if loose then nil else 0
    if m.air ~= air then
        m.air = air
        body(p)
    end
    m.driven = true
    local w, g = now.velocity, game.movement(p).gravity
    local a = { x = (v.x - w.x) * 30, y = (v.y - w.y) * 30 - g, z = (v.z - w.z) * 30 }
    if now.on_ground or a.x * a.x + a.y * a.y + a.z * a.z > 190 * 190 then
        game.launch(p, v)
        a = { x = 0, y = -g, z = 0 }
    end
    game.set_motion(p, { gravity = 0, accel = a })
end

function C.undrive(p)
    local m = mine[p]
    if m and m.driven then
        m.driven, m.air = nil, nil
        if game.entity(p) then
            game.set_motion(p, nil)
            body(p)
        end
    end
end

-- b: label, and any of cut (share of damage taken away), immune, hidden,
-- dmg (times), leech (share of damage healed), speed (times), jump, gravity,
-- regen (health a second), shield (damage it takes), charges (blows it
-- softens), thorns (slows who strikes), arm, rig, claws, on_end.
function C.buff(p, key, seconds, b)
    C.unbuff(p, key)
    b.ends = game.time() + seconds
    C.of(p).buffs[key] = b
    if b.rig then
        game.rig(p, b.rig)
    end
    body(p)
end

function C.unbuff(p, key)
    local m = C.of(p)
    local b = m.buffs[key]
    if b then
        m.buffs[key] = nil
        if game.entity(p) then
            if b.rig then
                game.rig(p, m.rig or game.prop(p, "body") or "player")
            end
            body(p)
            if b.on_end then
                b.on_end()
            end
        end
    end
end

function C.unbuff_all(p)
    for key in table.clone(C.of(p).buffs) do
        C.unbuff(p, key)
    end
end

function C.shape(p)
    for _, b in C.of(p).buffs do
        if b.claws then
            return b
        end
    end
    return nil
end

-- What reaches a player: shields and stances first.
health.filter(function(id, amount, by)
    local m = mine[id]
    if not m then
        local e = game.entity(id)
        if e and e.kind == "dummy" then
            -- the practice dummy never falls
            return math.min(amount, health.get(id) - 1)
        end
        return nil
    end
    if not by or by == id then
        return nil -- hunger, drowning and falls are your own business
    end
    for key, b in table.clone(m.buffs) do
        if b.immune then
            amount = 0
        end
        amount *= 1 - (b.cut or 0)
        if b.charges and amount > 0 then
            amount *= 0.25
            b.charges -= 1
            local e = game.entity(id)
            game.effect("bone_hit", at(e))
            if b.charges <= 0 then
                C.unbuff(id, key)
            end
        end
        if b.thorns and foe(by) then
            C.slow(by, 3, 0.4)
            game.effect("frost_hit", at(game.entity(by)))
        end
        if b.shield and amount > 0 then
            local k = math.min(amount, b.shield)
            b.shield -= k
            amount -= k
            game.effect(b.fx or "holy_hit", at(game.entity(id)))
            if b.shield <= 0 then
                C.unbuff(id, key)
            end
        end
    end
    if amount > 0 and m.gain then
        m.gain(amount * 0.5)
    end
    return amount
end)

-- Hurt a foe with a skill. Returns true if that ended it.
function C.hurt(p, id, amount, fx)
    local e = game.entity(id)
    if not e or (not FOES[e.kind] and e.kind ~= "animal") or game.hidden(id) then
        return false
    end
    local m = C.of(p)
    local leech = 0
    amount *= C.power(p)
    for key, b in table.clone(m.buffs) do
        amount *= b.dmg or 1
        leech += b.leech or 0
        if b.hidden then
            C.unbuff(p, key) -- striking gives you away
        end
    end
    m.target, m.seen = id, game.time()
    if fx then
        flair.effect(fx, at(e))
    end
    if leech > 0 then
        health.heal(p, amount * leech)
    end
    return game.damage(id, amount, p) == true
end

function C.heal(p, amount, fx)
    local e = game.entity(p)
    if e and not health.is_dead(p) then
        if C.on_heal then
            C.on_heal(p)
        end
        health.heal(p, amount * (1 + (C.power(p) - 1) * 0.6))
        flair.effect(fx or "heal_aura", e.pos)
    end
end

-- The player and friends close by.
function C.friends(p, radius)
    local e, list = game.entity(p), {}
    for _, q in kit.players() do
        if not health.is_dead(q.id) and kit.dist(q.pos, e.pos) <= radius then
            table.insert(list, q.id)
        end
    end
    return list
end

---------------------------------------------------------------- finding what to hit

function C.around(pos, radius)
    local list = {}
    for _, id in game.hit_sphere({ x = pos.x, y = pos.y + 0.8, z = pos.z }, radius) do
        if foe(id) then
            table.insert(list, id)
        end
    end
    return list
end

-- Foes in front: within range and within `wide` (cosine) of the aim.
function C.cone(pos, aim, range, wide)
    local list = {}
    local f = flat(aim)
    for _, id in C.around(pos, range) do
        local e = game.entity(id)
        local to = flat({ x = e.pos.x - pos.x, z = e.pos.z - pos.z })
        if to.x * f.x + to.z * f.z >= wide or kit.dist(e.pos, pos) < 1.2 then
            table.insert(list, id)
        end
    end
    return list
end

-- What the player means: what is under the crosshair, or the foe nearest to it.
function C.target(p, aim, eye, range)
    local pass = { p }
    for _, id in game.entities("companion") do
        table.insert(pass, id)
    end
    local hit = game.hit_scan(eye, aim, range, pass)
    if hit and hit.id then
        local e = game.entity(hit.id)
        if e and (FOES[e.kind] or e.kind == "animal") then
            return hit.id, e
        end
    end
    local best, best_dot
    for id, e in C.foes_near(eye, range) do
        local to = unit(e.pos.x - eye.x, e.pos.y + 0.8 - eye.y, e.pos.z - eye.z)
        local dot = to.x * aim.x + to.y * aim.y + to.z * aim.z
        local need = if kit.dist(e.pos, eye) < 4 then 0.75 else 0.94
        if dot > need and (not best or dot > best_dot) and game.can_see(p, id) then
            best, best_dot = id, dot
        end
    end
    if best then
        return best, game.entity(best)
    end
    return nil
end

function C.foes_near(pos, range)
    local list = {}
    for kind in FOES do
        for _, id in game.near(pos, range, kind) do
            list[id] = game.entity(id)
        end
    end
    return list
end

-- Where the player looks, on the ground, at most `range` away.
function C.spot(p, aim, eye, range)
    local _, e = C.target(p, aim, eye, range)
    if e then
        return { x = e.pos.x, y = e.pos.y, z = e.pos.z }
    end
    local hit = game.raycast(eye, aim, range)
    local pos = if hit then hit.point else { x = eye.x + aim.x * range, y = eye.y + aim.y * range, z = eye.z + aim.z * range }
    local down = game.raycast({ x = pos.x - aim.x * 0.3, y = pos.y + 0.6, z = pos.z - aim.z * 0.3 }, { x = 0, y = -1, z = 0 }, 30)
    return if down then down.point else pos
end

---------------------------------------------------------------- stuns, roots, slows, fear, poison

local ill = {} -- foe -> { stun, root, slow, by, fear, dots }

-- What a foe suffers now (its stun, root, slow, by, fear), or nil.
function C.status(id)
    return ill[id]
end

-- Foes that are not moved by the engine (zombies.luau) are thrown by this:
-- it returns true when it took care of one.
C.mover = nil
local function launch(id, v)
    if not (C.mover and C.mover(id, v)) then
        game.launch(id, v)
    end
end

local function of(id)
    local s = ill[id]
    if not s then
        s = { fx = "stars", stun = 0, root = 0, slow = 0, by = 1, fear = 0, dots = {} }
        ill[id] = s
    end
    return s
end

-- Stuns, roots and slows are the engine's movement effects: they multiply
-- with each other and leave a boss's own size and pace alone.
local function set_moves(id, s)
    if not game.entity(id) then
        return
    end
    local now = game.time()
    for _, k in { "stun", "root", "slow" } do
        if s[k] > now then
            local left = s[k] - now
            local how = if k == "stun" then { stun = true } elseif k == "root" then { speed = 0, jump = 0 } else { speed = s.by }
            -- things that do not walk (a sapling, a root) have no pace to change
            pcall(game.movement_effect, id, k, how, left)
        end
    end
end

local function length(id, seconds)
    local kind = game.entity(id).kind
    return if kind == "warden" then seconds * 0.4 elseif kind == "boss" then seconds * 0.25 else seconds
end

function C.stun(id, seconds, fx)
    local e = foe(id)
    if e then
        local s = of(id)
        s.stun = math.max(s.stun, game.time() + length(id, seconds))
        s.fx = fx or "stars"
        game.set_prop(id, "busy_until", math.max(s.stun, s.fear))
        game.stop(id)
        set_moves(id, s)
        game.effect(s.fx, at(e, 1.6))
    end
end

function C.root(id, seconds)
    if foe(id) then
        local s = of(id)
        s.root = math.max(s.root, game.time() + length(id, seconds))
        set_moves(id, s)
    end
end

function C.slow(id, seconds, by)
    if foe(id) then
        local s = of(id)
        s.slow, s.by = game.time() + seconds, by
        set_moves(id, s)
    end
end

function C.fear(id, from, seconds)
    local e = foe(id)
    if not e or e.kind == "dummy" or e.kind == "nest" then
        return
    end
    if e.kind == "zombie" then
        C.slow(id, seconds, 0.3) -- the dead know no fear, but they shrink back
        C.throw(id, from, 6, 3)
        return
    end
    if e.kind == "warden" or e.kind == "boss" then
        C.slow(id, seconds, 0.5)
        return
    end
    local s = of(id)
    s.fear = game.time() + seconds
    game.set_prop(id, "busy_until", math.max(s.stun, s.fear))
    game.stop(id)
    local away = flat({ x = e.pos.x - from.x, z = e.pos.z - from.z })
    for _, far in { 12, 7, 4 } do
        local x, z = e.pos.x + away.x * far, e.pos.z + away.z * far
        local y = game.ground(x, z)
        if y and math.abs(y - e.pos.y) < 6 then
            local ok, found = pcall(game.walk_to, id, { x = x, y = y, z = z }, { run = true })
            if ok and found then
                break
            end
        end
    end
end

-- A wound that goes on: `total` damage in `seconds`, once a second.
function C.dot(p, id, key, total, seconds, fx, more)
    if game.entity(id) then
        local m = more or {}
        of(id).dots[key] = { by = p, left = seconds, each = total / seconds, fx = fx, next = game.time() + 1, leech = m.leech or 0, on_death = m.on_death }
    end
end

-- Throw a foe: `speed` away from a place, `up` into the air.
function C.throw(id, from, speed, up)
    local e = foe(id)
    if e and e.kind ~= "dummy" and e.kind ~= "nest" then
        local k = if e.kind == "warden" then 0.3 else 1
        local away = flat({ x = e.pos.x - from.x, z = e.pos.z - from.z })
        launch(id, { x = away.x * speed * k, y = up * k, z = away.z * speed * k })
    end
end

-- Pull a foe through the air to a place.
function C.pull(id, to)
    local e = foe(id)
    if not e or e.kind == "dummy" or e.kind == "warden" or e.kind == "nest" then
        return
    end
    local d = kit.dist(e.pos, to)
    local t = math.clamp(d / 22, 0.3, 0.9)
    game.stop(id)
    launch(id, { x = (to.x - e.pos.x) / t, y = math.clamp((to.y - e.pos.y) / t + 0.5 * GRAVITY * t, 2, 25), z = (to.z - e.pos.z) / t })
    local s = of(id)
    s.stun = math.max(s.stun, game.time() + t + 0.8)
    game.set_prop(id, "busy_until", s.stun)
end

local function suffer(id, s, now)
    for key, d in s.dots do
        if now >= d.next then
            d.next += 1
            d.left -= 1
            local e = game.entity(id)
            local amount = d.each * C.power(d.by)
            game.effect(d.fx, at(e))
            if d.leech > 0 then
                health.heal(d.by, amount * d.leech)
            end
            if d.left <= 0 then
                s.dots[key] = nil
            end
            local ended = game.damage(id, amount, d.by) == true
            if ended then
                if d.on_death then
                    d.on_death(e)
                end
                return
            end
        end
    end
end

game.every(0.2, function()
    local now = game.time()
    for id, s in ill do
        local e = game.entity(id)
        if not e then
            ill[id] = nil
        else
            suffer(id, s, now)
            if not game.entity(id) then
                ill[id] = nil
            else
                if s.stun > now and (s.star or 0) < now then
                    s.star = now + 0.7
                    game.effect(s.fx, at(e, 1.6))
                end
                local sick = math.max(s.stun, s.root, s.slow)
                if sick < now and s.fear < now and not next(s.dots) then
                    ill[id] = nil
                end
            end
        end
    end
end)

function C.ailing(id)
    local s = ill[id]
    if not s then
        return nil
    end
    local now = game.time()
    return if s.stun > now then "stunned" elseif s.fear > now then "afraid" elseif s.root > now then "held" elseif s.slow > now then "slowed" elseif next(s.dots) then "wounded" else nil
end

---------------------------------------------------------------- bolts

local shots = {}

-- spec: from, dir, speed, gravity, model, life, trail (effect), radius;
-- on_hit(target or nil, pos).
function C.shoot(p, spec, on_hit, hops)
    local id = game.shoot({
        from = spec.from, dir = spec.dir, speed = spec.speed or 30, gravity = spec.gravity or 0, owner = p, life = spec.life or 2,
        radius = spec.radius or 0.3, model = spec.model, effect = spec.fx or "steel_hit", sound = "",
    })
    if id then
        shots[id] = { p = p, spec = spec, on_hit = on_hit, ends = game.time() + (spec.life or 2) + 0.5, hops = hops or 0 }
    end
    return id
end

game.on("projectile_hit", function(hit)
    local s = shots[hit.id]
    if not s then
        return
    end
    shots[hit.id] = nil
    local e = hit.target and game.entity(hit.target)
    if e and (e.is_player or e.kind == "companion" or e.kind == "oath") and s.hops < 3 then
        -- friends do not stop it
        local d = unit(s.spec.dir.x, s.spec.dir.y, s.spec.dir.z)
        local again = table.clone(s.spec)
        again.from = { x = hit.pos.x + d.x * 1.3, y = hit.pos.y + d.y * 1.3, z = hit.pos.z + d.z * 1.3 }
        C.shoot(s.p, again, s.on_hit, s.hops + 1)
        return
    end
    if not e and C.on_wall then
        C.on_wall(s.p, hit.pos) -- a wall of a dead city takes it too
    end
    s.on_hit(if e and (FOES[e.kind] or e.kind == "animal") then hit.target else nil, hit.pos)
end)

---------------------------------------------------------------- ground that does something

local zones = {}

-- z: pos, radius, seconds, every, fx, tick(), on_end()
function C.zone(z)
    z.ends, z.next, z.show = game.time() + z.seconds, 0, 0
    table.insert(zones, z)
    return z
end

---------------------------------------------------------------- dashes and everything by the tick

-- Move a player fast along dir for a while. step(pos) runs each tick. The
-- engine carries them (see C.drive), so the view does not shake.
function C.dash(p, dir, speed, seconds, step, done)
    local d, m = flat(dir), C.of(p)
    C.undrive(p)
    local up = if dir.y and dir.y > 0.2 then dir.y * speed else 0
    m.dash = { x = d.x * speed, z = d.z * speed, ends = game.time() + seconds, step = step, done = done, speed = speed }
    body(p)
    game.launch(p, { x = 0, y = 0, z = 0 })
    game.set_motion(p, { velocity = { x = d.x * speed, y = up - 0.8, z = d.z * speed }, gravity = 0 })
    C.soften(p, seconds + 1.5)
end

-- fn() every `every` seconds, `times` times, as long as the player stands
-- and holds the same weapon.
function C.channel(p, times, every, fn)
    C.of(p).channel = { left = times, every = every, next = 0, fn = fn }
end

function C.stop_dash(p)
    local m = C.of(p)
    if m.dash then
        m.dash = nil
        if game.entity(p) then
            game.set_motion(p, nil)
            body(p)
        end
    end
end

local function end_dash(p, m, e)
    local d = m.dash
    C.stop_dash(p)
    game.launch(p, { x = d.x * 0.15, y = 0, z = d.z * 0.15 })
    if d.done then
        d.done(e.pos)
    end
end
C.end_dash = end_dash

game.on("tick", function(dt)
    local now = game.time()
    for p, m in mine do
        local e = game.entity(p)
        if e and health.is_dead(p) then
            C.stop_dash(p)
            m.channel = nil
        elseif e then
            local d = m.dash
            if d then
                if now >= d.ends or (d.step and d.step(e.pos) == false) then
                    end_dash(p, m, e)
                else
                    -- a ledge one block high is jumped
                    local went = if d.last then kit.dist({ x = d.last.x, y = 0, z = d.last.z }, { x = e.pos.x, y = 0, z = e.pos.z }) else 1
                    d.last = e.pos
                    d.slow = if went < d.speed * dt * 0.3 then (d.slow or 0) + 1 else 0
                    if d.slow >= 2 and not d.hop then
                        d.hop = 4
                    end
                    if d.hop and d.hop > 0 then
                        d.hop -= 1
                        game.launch(p, { x = 0, y = if d.hop > 0 then 9.3 else 0, z = 0 })
                    end
                end
            end
            local c = m.channel
            if c and now >= c.next then
                c.next = now + c.every
                c.left -= 1
                if c.fn(e) == false or c.left <= 0 then
                    m.channel = nil
                end
            end
            for key, b in table.clone(m.buffs) do
                if now >= b.ends then
                    C.unbuff(p, key)
                elseif b.regen and now >= (b.beat or 0) then
                    b.beat = now + 1
                    health.heal(p, b.regen)
                end
            end
        end
    end
    for id, s in shots do
        if now > s.ends then
            shots[id] = nil
        elseif s.spec.trail and game.tick() % 2 == 0 then
            local e = game.entity(id)
            if e then
                game.effect(s.spec.trail, e.pos)
            end
        end
    end
    for i = #zones, 1, -1 do
        local z = zones[i]
        if now >= z.ends or z.over then
            table.remove(zones, i)
            if z.on_end then
                z.on_end()
            end
        else
            if now >= z.show then
                z.show = now + 0.5
                cubes(z.fx, z.pos, z.radius, math.ceil(z.radius * 2.5))
                for _ = 1, 3 do
                    local a, r = game.random() * 6.28, game.random() * z.radius
                    game.effect(z.fx, { x = z.pos.x + math.cos(a) * r, y = z.pos.y + 0.1, z = z.pos.z + math.sin(a) * r })
                end
            end
            if now >= z.next then
                z.next = now + (z.every or 1)
                z.tick(z)
            end
        end
    end
end)

---------------------------------------------------------------- standing somewhere else at once

-- Room for a person at this place?
function C.room(pos)
    for _, up in { 0.1, 0.9, 1.7 } do
        for _, s in { { 0.28, 0.28 }, { -0.28, 0.28 }, { 0.28, -0.28 }, { -0.28, -0.28 } } do
            local m = game.voxel({ x = pos.x + s[1], y = pos.y + up, z = pos.z + s[2] })
            if m and m ~= "water" then
                return false
            end
        end
    end
    return true
end

-- The furthest place along a flat direction a person can stand, up to `far`.
function C.beyond(pos, dir, far)
    local d = flat(dir)
    for k = far, 1, -0.5 do
        for _, up in { 0, 1, 2, -1, -2 } do
            local q = { x = pos.x + d.x * k, y = pos.y + up + 0.05, z = pos.z + d.z * k }
            if C.room(q) then
                local e = { x = pos.x, y = pos.y + 1.2, z = pos.z }
                local to = { x = q.x - e.x, y = q.y + 1.2 - e.y, z = q.z - e.z }
                local wall = game.hit_scan(e, unit(to.x, to.y, to.z), kit.dist(e, { x = q.x, y = q.y + 1.2, z = q.z }), game.entities())
                if not wall then
                    return q
                end
            end
        end
    end
    return nil
end

return C
