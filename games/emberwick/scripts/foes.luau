-- The creatures of the dark: gloomlings, spitters, husks and moths.
-- world: none
local U = require("util")
local Look = require("look")
local S = require("state")
local C = require("cast")
local health = require("kit/health")
local kit = require("kit/core")
local F = {list = {}, on_dead = {}, drop = nil, hurt_player = nil}   -- drop and hurt_player are filled in by things and hero
local shots = {}       -- spit in the air: projectile -> damage
local attacking = 0

function F.is(id) return F.list[id] ~= nil and not F.list[id].dead end
function F.count(group)
    local n = 0
    for _, f in F.list do if not f.dead and (not group or f.group == group) then n += 1 end end
    return n
end
function F.make(what, pos, yaw, opts)
    opts = opts or {}
    local d = C.foes[what]
    local id = game.spawn{kind = what, name = opts.name or d.name, pos = pos, yaw = yaw or game.random(360), rig = Look.rig(d.rig), props = {hp = d.hp, max_hp = d.hp, keep = true}}
    game.set_movement({walk = d.walk, run = d.run, height = d.height, width = d.width, jump = d.heavy and 0 or 1.1, step = 0.55, gravity = 18}, id)
    U.wake(id)
    F.list[id] = {id = id, what = what, d = d, group = opts.group, state = "spawn", till = U.now() + d.spawn, home = U.v(pos), ready = U.now() + d.spawn + U.rand(0.2, 1), awake = opts.awake, voice = 0, slot = id % 3}
    if not d.flies then U.act(id, "spawn", d.spawn) end
    if d.steps then U.steps(id, d.steps) end
    if d.spawn > 1 then game.sound("rise", pos, 0.45) game.ring(pos, 0.2, {to_radius = 1.1, seconds = d.spawn * 0.8, color = U.COLOR.gloom}) game.effect("gloom_rise", U.up(U.v(pos), 0.1)) end
    return id
end
function F.clear(group)
    for id, f in F.list do
        if not group or f.group == group then F.list[id] = nil if game.entity(id) then game.remove(id) end end
    end
end
local function shove(id, from, how, lift)
    local e = game.entity(id)
    if not e or not from then return end
    U.turn(id, nil)         -- a turn would hold it on the spot
    local x, z = U.unit(from, e.pos)
    if lift then pcall(game.launch, id, {x = x * how, y = lift, z = z * how})
    else U.push(id, {velocity = {x = x * how, y = 0, z = z * how}, seconds = 0.18}) end
end
-- every hit on a creature comes through here; how = {heavy, shove, from, lift, kind}
function F.strike(id, amount, by, how)
    local f, e = F.list[id], game.entity(id)
    if not f or f.dead or not e then return false end
    how = how or {}
    if f.state == "frozen" then amount *= 1.6 F.thaw(id) game.sound("ice_crack", e.pos, 1) end
    f.awake = true
    local at = U.up(e.pos, f.d.height * 0.6)
    game.effect("hit_spark", at)
    game.sound("hit_gloom", at, 0.9)
    game.float_text(id, tostring(math.floor(amount + 0.5)), {color = how.heavy and "#ffe28a" or "#ffffff", size = how.heavy and 42 or 30, seconds = 0.7})
    if game.damage(id, amount, by) then return true end
    if not f.d.heavy or how.heavy then
        if f.state == "attack" then attacking = math.max(0, attacking - 1) end
        f.state, f.till = "hurt", U.now() + (how.heavy and 0.75 or f.d.hurt)
        game.stop(id)
        U.act(id, "hurt", f.d.hurt)
        shove(id, how.from, (how.shove or 3) * (f.d.heavy and 0.4 or 1), how.lift)
    end
    return false
end
function F.freeze(id, seconds)
    local f, e = F.list[id], game.entity(id)
    if not f or f.dead or not e then return end
    if f.state == "attack" then attacking = math.max(0, attacking - 1) end
    f.state, f.till = "frozen", U.now() + seconds * (f.d.heavy and 0.7 or 1)
    game.stop(id)
    U.turn(id, nil)
    U.slow(id, "frozen", {stun = true}, seconds)
    game.follow_effect("frost", id, {every = 0.4, seconds = seconds, height = f.d.height * 0.5})
    game.label(id, "frozen", {color = U.COLOR.tide, size = 20, height = f.d.height + 0.3})
end
function F.thaw(id)
    local f = F.list[id]
    if not f then return end
    f.state = "idle"
    if game.motion(id) then game.end_movement_effect(id, "frozen") end
    game.label(id, nil)
end
-- everything within r of a point; returns how many were hit
function F.area(pos, r, amount, by, how)
    local n = 0
    for id, f in F.list do
        local e = not f.dead and game.entity(id)
        if e and U.dist(U.up(e.pos, f.d.height * 0.4), pos) < r + f.d.width * 0.5 then
            n += 1
            how.from = how.from or pos
            F.strike(id, amount, by, how)
        end
    end
    return n
end
kit.on("death", function(id, by)
    local f = F.list[id]
    if not f or f.dead then return end
    if f.state == "attack" then attacking = math.max(0, attacking - 1) end
    f.dead = true
    game.stop(id)
    game.label(id, nil)
    U.slow(id, "dead", {stun = true})
    U.act(id, "dead")
    local e = game.entity(id)
    game.sound(f.d.die, e.pos, 0.9)
    if F.drop then F.drop(e.pos, f.d.drops) end
    game.after(f.d.dead * 0.75, function() if game.entity(id) then game.effect("gloom_die", U.up(game.entity(id).pos, 0.4)) end end)
    game.after(f.d.dead + 0.1, function() F.list[id] = nil if game.entity(id) then game.remove(id) end end)
    local left = F.count(f.group)
    if left == 0 and f.group and F.on_dead[f.group] then
        local fn = F.on_dead[f.group]
        F.on_dead[f.group] = nil
        fn(e.pos)
    end
end)
local function attack(id, f, e, target)
    local list = {}
    local t = game.entity(target)
    for _, a in f.d.attacks do table.insert(list, a) end
    local a = U.pick(list)
    game.stop(id)
    U.turn(id, nil)
    game.move(id, e.pos, U.yaw_to(e.pos, t.pos))
    f.state, f.till = "attack", U.now() + a.len
    f.ready = f.till + U.rand(f.d.wait[1], f.d.wait[2])
    f.swing = (f.swing or 0) + 1
    attacking += 1
    local mine = f.swing
    U.act(id, a.clip, a.len)
    if U.now() > f.voice then f.voice = U.now() + 3 game.sound(f.d.voice, e.pos, 0.7) end
    local function still() return F.list[id] == f and f.state == "attack" and f.swing == mine and game.entity(id) end
    if a.lunge then game.after(math.max(0, a.hit - 0.2), function()
        if still() then local x, z = U.turned(game.entity(id).yaw, a.lunge, 0) U.push(id, {velocity = {x = x, y = 0, z = z}, seconds = 0.22}) end
    end) end
    if a.ring then local x, z = U.turned(U.yaw_to(e.pos, t.pos), a.reach, 0) game.ring({e.pos.x + x, e.pos.y + 0.05, e.pos.z + z}, a.radius, {seconds = a.hit, color = U.COLOR.danger}) end
    game.after(a.hit, function()
        if not still() then return end
        local me, you = game.entity(id), game.entity(target)
        if a.shot then
            if not you then return end
            local from = U.front(me, 0.5, 0, f.d.height * 0.8)
            local m = game.motion(target)
            local far = U.dist(from, you.pos)
            local lead = m and far / 15 * 0.6 or 0
            local to = {x = you.pos.x + (m and m.velocity.x or 0) * lead, y = you.pos.y + 1.0, z = you.pos.z + (m and m.velocity.z or 0) * lead}
            local shot = game.shoot{from = from, dir = U.dir(from, to), speed = 13, life = 2.5, owner = id, radius = 0.22, model = "gloom_spit", name = "gloom_spit", effect = "gloom_splash"}
            if shot then shots[shot] = a.damage end
            game.sound("spit", from, 0.9)
            return
        end
        if a.sound then game.sound(a.sound, me.pos, 0.9) end
        local at = U.front(me, a.reach, 0, f.flies and 0 or 0.6)
        if a.ring then game.effect("ground_burst", U.up(at, -0.5)) end
        for _, p in game.players() do
            local q = game.entity(p)
            if q and U.dist(U.up(q.pos, 0.8), at) < a.radius + 0.35 then F.hurt_player(p, a.damage, id, {from = me.pos, shove = f.d.heavy and 6 or 3}) end
        end
    end)
    game.after(a.len, function() if F.list[id] == f and f.state == "attack" and f.swing == mine then f.state = "chase" attacking = math.max(0, attacking - 1) end end)
end
game.on("projectile_hit", function(hit)
    local d = shots[hit.id]
    if not d then return end
    shots[hit.id] = nil
    if hit.target and game.entity(hit.target) and game.entity(hit.target).is_player then F.hurt_player(hit.target, d, hit.owner, {from = hit.pos, shove = 2}) end
end)
function F.shots() return shots end

local function think(id, f)
    local e = game.entity(id)
    if not e then F.list[id] = nil return end
    if e.pos.y < f.home.y - 25 then game.move(id, f.home) return end
    local now = U.now()
    if f.state == "spawn" or f.state == "hurt" or f.state == "attack" then
        if now < f.till then return end
        if f.state == "attack" then attacking = math.max(0, attacking - 1) end
        f.state = "idle"
    elseif f.state == "frozen" then
        if now < f.till then return end
        F.thaw(id)
    end
    if S.busy or S.paused then if game.walking(id) then game.stop(id) end return end
    local d = f.d
    local target, far = U.nearest(e.pos, f.awake and 34 or d.sight)
    if not target then
        if f.awake and U.dist(e.pos, f.home) > 3 then f.awake = false game.walk_to(id, f.home, {later = true}) end
        return
    end
    local t = game.entity(target)
    if not f.awake then
        if math.abs(t.pos.y - e.pos.y) > 5 or not game.can_see(id, target) then return end
        f.awake = true
        for _, g in F.list do if g.group and g.group == f.group then g.awake = true end end
        game.sound(d.voice, e.pos, 1)
        game.float_text(id, "!", {color = U.COLOR.danger, size = 40, seconds = 0.8})
    end
    local can = now > f.ready and attacking < 2
    if d.flies then
        local x, z = U.unit(e.pos, t.pos)
        local up = (t.pos.y + d.flies - e.pos.y) * 1.5
        local s = far > d.near and d.run or -0.8
        U.push(id, {gravity = 0, velocity = {x = x * s + math.sin(now * 3 + id) * 1.2, y = up + math.sin(now * 5 + id) * 0.6, z = z * s + math.cos(now * 2.6 + id) * 1.2}})
        U.face(id, t.pos)
        if can and far < d.near + 0.6 then attack(id, f, e, target) end
        return
    end
    if d.far then      -- keeps its distance
        if far < d.far and now > (f.step or 0) then
            f.step = now + 1.2
            local x, z = U.unit(t.pos, e.pos)
            game.walk_to(id, {e.pos.x + x * 4, e.pos.y, e.pos.z + z * 4}, {run = true, later = true})
        elseif far < d.near + 2 and game.can_see(id, target) then
            if far >= d.far and game.walking(id) then game.stop(id) end
            U.look(id, t.pos)
            if can then attack(id, f, e, target) end
        elseif now > (f.step or 0) then f.step = now + 1.5 game.follow(id, target, d.near, {later = true, run = true}) end
        return
    end
    if far < d.near + 0.25 and math.abs(t.pos.y - e.pos.y) < 1.5 then
        if game.walking(id) then game.stop(id) end
        U.look(id, t.pos)
        if can then attack(id, f, e, target) end
    elseif now > (f.step or 0) or not game.walking(id) and now > (f.step or 0) - 0.7 then
        f.step = now + 1.4
        game.follow(id, target, d.near * (can and 0.75 or 1.4), {run = true, later = true})
    end
end
local turn = 0
game.on("tick", function()
    turn = (turn + 1) % 3
    if turn == 0 and attacking > 0 then      -- the count can never go stale
        local n = 0
        for _, f in F.list do if f.state == "attack" and not f.dead then n += 1 end end
        attacking = n
    end
    for id, f in F.list do
        if f.slot == turn and not f.dead then
            if game.time_left() < 12 then return end
            think(id, f)
        end
    end
end)
return F
