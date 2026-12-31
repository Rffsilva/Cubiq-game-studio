-- Twelve suits, and what each does to the way you move. Worn from the
-- inventory; Space, Shift and R do the rest. No fall hurts in a suit.
-- world: none

local sounds = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local land = require("land")
local city = require("city")
local C = require("combat")
local acts = require("moves")

local M = {}

-- id, name, what it is, what Space does, what R does
M.LIST = {
    { "cinderwing", "Cinderwing", "A copper stove you wear. It flies", "Space in the air: take off. W flies where you look, Shift faster, Space climbs. Space twice: engine off", "R: afterburner" },
    { "threadneedle", "Threadneedle", "A tailor's suit with a mile of thread", "Hold Space in the air: swing from a thread, let go to fly on. Hold it at a wall: climb", "R: slingshot where you look" },
    { "morel", "Morel", "One bite to grow, one to shrink", "Space: jumps as big as you are. Small: fits through one-block gaps. Giant: walks through trees", "R: small, giant, your own size" },
    { "anvilgale", "Anvilgale", "A smith who never learned to let go", "Space while flying: let go and leap on", "R: throw the maul and be dragged behind it. R again: slam" },
    { "marshleap", "Marshleap", "Ninety percent legs", "Hold Space: wind up, let go to leap up to 80 m. Hold it at a wall: cling and leap again", "R in the air: belly flop" },
    { "harebell", "Harebell", "Late for something, since forever", "Hold Shift: faster and faster, over water and straight up walls", "R: full speed at once" },
    { "lamplighter", "Lamplighter", "Is wherever the light is", "Space in the air: flicker forward, three times", "R: throw the lamp. R again: be where it is" },
    { "rimewalker", "Rimewalker", "Makes the road as it goes", "Hold Space in the air: slide on ice where you look", "R: a pillar of ice lifts you" },
    { "moldwarp", "Moldwarp", "Swims in soil", "Space underground: burst out", "R: dive into the ground and swim where you look. It closes behind you" },
    { "kitewright", "Kitewright", "Paper, string and nerve", "Space in the air: open the wings. Dive for speed, pull up to climb", "R: a gust from below" },
    { "jackspring", "Jackspring", "Out of the box and not going back", "Space in the air: three more jumps, or a kick off a wall. Hold Space: bounce higher each time", "R in the air: stomp, and bounce off it" },
    { "linesman", "Linesman", "Has a rope for that", "Space on the line: let go and fly on", "R: shoot a line up to 80 m and ride it. Hang there, shoot the next" },
}
-- The same in three short lines, for the corner of the screen.
local KEYS = {
    cinderwing = { "Space in the air: take off, climb", "Space twice: engine off", "R: afterburner" },
    threadneedle = { "Hold Space in the air: swing", "Hold Space at a wall: climb", "R: slingshot" },
    morel = { "R: small, giant, your own size", "Small: run at one-block gaps", "Giant: run through trees" },
    anvilgale = { "R: throw the maul, fly behind it", "Space: let go and leap on", "R again: slam down" },
    marshleap = { "Hold Space, let go: leap", "Hold Space at a wall: cling", "R in the air: belly flop" },
    harebell = { "Hold Shift: ever faster", "Over water, up walls", "R: full speed at once" },
    lamplighter = { "Space in the air: flicker, 3 times", "R: throw the lamp", "R again: be where it is" },
    rimewalker = { "Hold Space in the air: ice slide", "Look up or down to steer", "R: ice pillar" },
    moldwarp = { "R: dive into the ground", "Shift: swim faster", "Space: burst out" },
    kitewright = { "Space in the air: wings on, off", "Look down: speed. Up: height", "R: gust from below" },
    jackspring = { "Space in the air: jump again, 3 times", "Hold Space: bounce higher", "R in the air: stomp" },
    linesman = { "R: shoot a line and ride it", "Space: let go and fly on", "Hanging: R shoots the next" },
}
M.BY_ID = {}
for i, s in M.LIST do
    local t = { number = i, id = s[1], name = s[2], about = s[3], space = s[4], r = s[5] }
    M.LIST[i], M.BY_ID[t.id] = t, t
end

M.on_smash = nil -- function(p, x, y, z): the giant Morel walks through a tree
local DT = 1 / 30
local worn = {} -- player -> u

---------------------------------------------------------------- small help

local unit, flat = C.unit, C.flat
local function add(a, b, k)
    return { x = a.x + b.x * k, y = a.y + b.y * k, z = a.z + b.z * k }
end
local function dot(a, b)
    return a.x * b.x + a.y * b.y + a.z * b.z
end
local function size(v)
    return math.sqrt(dot(v, v))
end
local function level(v)
    return math.sqrt(v.x * v.x + v.z * v.z)
end
local function cap(v, max)
    local l = size(v)
    return if l > max then { x = v.x / l * max, y = v.y / l * max, z = v.z / l * max } else v
end

local function sound(name, u, volume, what)
    sounds.at(name, u.at, volume, what)
end

-- The velocity from now on: set off at the end of the tick (`set_off`).
-- loose: the walking keys go on pulling at it.
local function go(u, v, loose)
    v = cap(v, 58)
    u.sent, u.want, u.loose = v, v, loose
end

-- While a mode goes on (or `steady` is set for this tick) the player is
-- driven, which looks smooth to them; a single leap is a launch.
local function set_off(u, going)
    local v = u.want
    u.want = nil
    if v and (going or C.of(u.p).driven) then
        C.drive(u.p, v, u.loose)
    else
        C.undrive(u.p)
        if v then
            game.launch(u.p, v)
        end
    end
end

-- The speed so far, without what the engine pulled it towards the walking speed.

local function coast(u)
    local v, s = { x = u.v.x, y = u.v.y, z = u.v.z }, u.sent
    if s then
        for _, k in { "x", "z" } do
            if math.abs(v[k] - s[k]) < 0.6 then
                v[k] = s[k]
            end
        end
    end
    return v
end

local function ray(u, from, dir, far)
    return game.hit_scan(from, dir, far, u.p)
end

-- A wall within reach: straight ahead, or on any side.
local function wall(u, dir, far)
    local f = flat(dir)
    for _, up in { 1.2, 0.3 } do
        local h = ray(u, { x = u.at.x, y = u.at.y + up, z = u.at.z }, f, far)
        if h and not h.id and math.abs(h.normal.y) < 0.5 then
            return h
        end
    end
    return nil
end

local SIDES = { { x = 1, y = 0, z = 0 }, { x = -1, y = 0, z = 0 }, { x = 0, y = 0, z = 1 }, { x = 0, y = 0, z = -1 } }
local function any_wall(u, far)
    for _, d in SIDES do
        local h = wall(u, d, far)
        if h then
            return h
        end
    end
    return nil
end

local function standing(u)
    if u.v.y > 1 then
        return false
    end
    for _, s in { { 0, 0 }, { 0.27, 0.27 }, { -0.27, 0.27 }, { 0.27, -0.27 }, { -0.27, -0.27 } } do
        if ray(u, { x = u.at.x + s[1], y = u.at.y + 0.2, z = u.at.z + s[2] }, { x = 0, y = -1, z = 0 }, 0.28) then
            return true
        end
    end
    return false
end

-- How this suit walks (nil: like anyone).
local function moves(u, m)
    local key = if m then string.format("%.1f %.1f %.2f %.1f %.2f", m.walk or 0, m.run or 0, m.jump or -1, m.gravity or 0, m.step or 0) else ""
    if u.moves ~= key then
        u.moves = key
        C.base(u.p, m)
    end
end

local function shape(u, rig, arm)
    C.of(u.p).rig, C.of(u.p).arm = rig, arm
    if not C.shape(u.p) then
        game.rig(u.p, rig)
    end
end

local function meter(u, share)
    local n = if share then math.floor(100 * share) else nil
    if u.meter ~= n then
        u.meter = n
        game.ui_set(u.p, "draw", n)
    end
end

-- A heavy landing: dust, and what stands close is thrown.
local function slam(u, radius, harm, fx)
    game.ring(u.at, 0.5, { to_radius = radius, seconds = 0.45, size = 5, color = "#ffe9b0" })
    game.effect("earth_burst", add(u.at, { x = 0, y = 1, z = 0 }, 0.3))
    C.ring(fx or "earth_hit", u.at, radius * 0.5, 8)
    sound("giant_step", u, 0.35)
    for _, id in C.foes_near(u.at, radius) do
        C.hurt(u.p, id, harm)
        C.throw(id, u.at, 9, 7)
    end
    city.hit(add(u.at, { x = 0, y = 1, z = 0 }, 0.8), radius * 0.6, harm * 5, u.p)
end

local function free(u)
    u.mode, u.rope, u.line, u.sent = nil, nil, nil, nil
    if u.mark then
        game.unmark(u.mark)
        u.mark = nil
    end
end

local function drop_thing(u)
    if u.thing and game.entity(u.thing.id) then
        game.remove(u.thing.id)
    end
    u.thing = nil
end

-- Fly on with the speed there is, turning a little to where one looks.
local function soar(u, steer, pull)
    local v = coast(u)
    local f, s = flat(u.aim), level(v)
    if s > 1 and steer > 0 then
        local k = math.min(1, steer * DT)
        local x, z = v.x + (f.x * s - v.x) * k, v.z + (f.z * s - v.z) * k
        local l = math.sqrt(x * x + z * z)
        if l > 0.1 then
            v.x, v.z = x / l * s, z / l * s
        end
    end
    v.y += pull or 0
    go(u, v)
end

---------------------------------------------------------------- the suits

local S = {}

-- Cinderwing: flight.
S.cinderwing = {
    tick = function(u)
        if u.mode ~= "fly" then
            moves(u, { jump = 1.6 })
            if u.press and not u.ground then
                u.mode, u.since = "fly", u.now
                sound("suit_jet", u, 0.22)
                go(u, { x = u.v.x, y = math.max(u.v.y, 6), z = u.v.z })
            end
            return
        end
        moves(u, { walk = 13, run = 28, gravity = 1, jump = 1.6 })
        if (u.press and u.now - (u.tap or -1) < 0.32) or (u.ground and u.now - u.since > 0.4 and not u.jump) then
            free(u)
            sound("suit_off", u, 0.2)
            return
        end
        if u.press then
            u.tap = u.now
        end
        local v, s = u.v, level(u.v)
        if u.burn and u.now < u.burn then
            go(u, { x = u.aim.x * 46, y = u.aim.y * 46, z = u.aim.z * 46 })
        else
            local want = 0
            if s > 2 then
                -- climb and dive along the look, forwards or backwards
                local along = (v.x * u.aim.x + v.z * u.aim.z) / s / math.max(0.15, level(u.aim))
                want = math.clamp(u.aim.y / math.max(0.3, level(u.aim)) * s * along, -26, 26)
            end
            if u.jump then
                want = math.max(want, 0) + 11
            end
            local q = u.sent
            local x, z = if q then v.x - q.x else 0, if q then v.z - q.z else 0
            local drop = math.sqrt(x * x + z * z)
            local idle = q and drop > 0.3 and drop < 0.6 and x * q.x + z * q.z < -0.97 * drop * level(q)
            -- no key down: stop sooner than the air alone would
            local k = if idle then math.max(0, 1 - 1.1 / math.max(s, 1.2)) else 1
            go(u, { x = v.x * k, y = v.y + math.clamp(want - v.y, -1.6, 1.6) + DT, z = v.z * k }, true)
        end
        if u.n % 3 == 0 then
            game.effect("fire_trail", add(u.at, flat(u.aim), -0.4))
        end
    end,
    r = function(u)
        if u.mode ~= "fly" then
            u.mode, u.since = "fly", u.now
        end
        u.burn = u.now + 0.9
        sound("fire_cast", u, 0.22)
        return 2.5
    end,
}

-- Where a thread holds: what one looks at, else something above, else the sky.
local function catch(u, far)
    local from = add(u.at, { x = 0, y = 1.5, z = 0 }, 1)
    local f = flat(u.aim)
    local side = { x = -f.z, y = 0, z = f.x }
    local best, score
    for _, up in { 0.5, 0.9, 1.5 } do
        for _, k in { 0, 0.5, -0.5 } do
            local d = unit(f.x + side.x * k, up, f.z + side.z * k)
            local h = ray(u, from, d, far)
            if h and h.distance > 5 and (not score or h.distance < score) then
                best, score = h.point, h.distance
            end
        end
    end
    local look = ray(u, from, u.aim, far)
    if look and look.distance > 5 and look.point.y > u.at.y + 4 then
        best = look.point
    end
        if best then
        return best
    end
    -- nothing there: it catches on the wind, lower the higher one is already
    local floor = ray(u, from, { x = 0, y = -1, z = 0 }, 40)
    local high = if floor then floor.distance else 40
    -- left, then right, so the thread is not in the middle of the view
    u.side = -(u.side or -1)
    return add(add(add(u.at, f, 12), side, 6 * u.side), { x = 0, y = math.clamp(21 - high * 0.5, 4, 17), z = 0 }, 1)
end

S.threadneedle = {
    tick = function(u)
        moves(u, { walk = 5.5, run = 8.5, jump = 2.2, gravity = 20 })
        if u.jump and not u.rope and not (u.mode == "soar" and u.v.y > 4) then
            local w = wall(u, u.aim, 0.75)
            if w then
                u.mode = "climb"
                go(u, { x = -w.normal.x * 2, y = 8, z = -w.normal.z * 2 })
                return
            elseif u.mode == "climb" then
                free(u)
                go(u, add({ x = 0, y = 7, z = 0 }, flat(u.aim), 5))
                return
            end
        end
        if u.press and not u.ground and not u.rope then
            local at = catch(u, 42)
            u.rope = { at = at, long = math.max(6, kit.dist(at, u.at) * 0.92) }
            u.mode = "swing"
            u.mark = game.beam(u.p, at, { color = "#f2d98a", size = 4, seconds = 0, height = 1.1 })
            sound("suit_rope", u, 0.2)
            if not u.sent then
                u.sent = u.v
            end
        end
        if u.rope then
            local r = u.rope
            local v = coast(u)
            local to = { x = r.at.x - u.at.x, y = r.at.y - u.at.y - 1.2, z = r.at.z - u.at.z }
            local d = size(to)
            local n = unit(to.x, to.y, to.z)
            if not u.jump or d < 2.5 then
                -- let go: the swing carries on, and a little more
                free(u)
                u.mode = "soar"
                go(u, { x = v.x * 1.06, y = v.y + 3.5, z = v.z * 1.06 })
                sound("whoosh", u, 0.10)
                return
            end
            r.long = math.max(6, r.long - 2.5 * DT)
            local f = flat(u.aim)
            if level(v) < 30 then
                v = add(v, f, 13 * DT)
            end
            if d > r.long then
                local out = dot(v, n)
                if out < 0 then
                    v = add(v, n, -out)
                end
                -- a little shorter each time, without gaining speed from it
                local s = size(v)
                v = add(v, n, math.min((d - r.long) * 3, 6))
                v = cap(v, math.max(s, 8))
            end
            local low = ray(u, add(u.at, SIDES[1], 0), { x = 0, y = -1, z = 0 }, 2.5)
            if low and v.y < 0 then
                v.y *= 0.5 -- skim the ground instead of hitting it
            end
            go(u, cap(v, 38))
        elseif u.mode == "soar" then
            if u.ground then
                free(u)
            else
                soar(u, 1.2)
            end
        elseif u.mode == "climb" and not u.jump then
            free(u)
        end
        if u.ground then
            u.flung = nil
        end
    end,
    r = function(u)
        if u.flung then
            return nil, "Touch the ground first"
        end
        u.flung = not u.ground
        free(u)
        u.mode = "soar"
        for _, k in { 0.6, -0.6 } do
            local f = flat(u.aim)
            game.beam(u.p, add(add(u.at, u.aim, 14), { x = -f.z, y = 1, z = f.x }, k * 6), { color = "#f2d98a", size = 4, seconds = 0.25, height = 1.1 })
        end
        go(u, { x = u.aim.x * 30, y = math.max(u.aim.y * 30, 5) + 4, z = u.aim.z * 30 })
        sound("suit_rope", u, 0.24)
        return 1
    end,
}

-- Morel: three sizes.
local SIZES = {
    [0] = { rig = "suit_morel", arm = "arm_morel", moves = { walk = 4.8, run = 7.5, jump = 1.6 }, name = "Your own size" },
    { rig = "suit_morel_small", arm = "arm_morel_small", moves = { walk = 6.5, run = 13, jump = 4, gravity = 14, step = 1.05 }, name = "Small" },
    { rig = "suit_morel_giant", arm = "arm_morel_giant", moves = { walk = 9, run = 17, jump = 7, gravity = 28, step = 2 }, name = "Giant" },
}
S.morel = {
    on = function(u)
        u.size = 0
    end,
    tick = function(u)
        local z = SIZES[u.size]
        moves(u, z.moves)
        if u.size == 1 and u.ground then
            -- a gap one block high: through it
            local f = flat(u.aim)
            local head = ray(u, add(u.at, { x = 0, y = 1.45, z = 0 }, 1), f, 0.9)
            local feet = head and ray(u, add(u.at, { x = 0, y = 0.5, z = 0 }, 1), f, 1.6)
            if head and not head.id and not feet and (u.run or u.jump) then
                for k = 1.5, 12, 0.5 do
                    local q = add(u.at, f, k)
                    if game.voxel({ x = q.x, y = q.y + 0.5, z = q.z }) then
                        break
                    elseif C.room({ x = q.x, y = q.y + 0.05, z = q.z }) then
                        game.move(u.p, { x = q.x, y = q.y + 0.05, z = q.z })
                        u.last = nil
                        game.effect("poof", u.at)
                        sound("whoosh", u, 0.08)
                        return
                    end
                end
            end
        elseif u.size == 2 then
            if u.n % 2 == 0 and M.on_smash and (level(u.v) > 1 or u.run) then
                local f = flat(u.aim)
                if u.n % 6 == 0 then
                    -- a giant walks through houses
                    city.hit({ x = u.at.x + f.x * 1.8, y = u.at.y + 2.6, z = u.at.z + f.z * 1.8 }, 2.6, 90, u.p)
                end
                local done = 0
                for _, far in { 0.8, 1.6 } do
                    for _, k in { 0, 0.9, -0.9 } do
                        for up = 0, 4 do
                            local q = { x = math.floor(u.at.x + f.x * far - f.z * k), y = math.floor(u.at.y + 0.1) + up, z = math.floor(u.at.z + f.z * far + f.x * k) }
                            local name = land.name(q.x, q.y, q.z)
                            if done < 4 and (name == "leaves" or name == "log") then
                                done += 1
                                M.on_smash(u.p, q.x, q.y, q.z)
                            end
                        end
                    end
                end
            end
            if u.landed and u.landed > 12 then
                slam(u, 6, 24)
            elseif u.ground and level(u.v) > 4 and u.now - (u.thud or 0) > 0.42 then
                u.thud = u.now
                sound("giant_step", u, 0.22)
                game.effect("earth_hit", u.at)
            end
        end
    end,
    r = function(u)
        u.size = (u.size + 1) % 3
        local z = SIZES[u.size]
        shape(u, z.rig, z.arm)
        game.effect("nature_burst", add(u.at, SIDES[1], 0))
        sound("suit_size", u, 0.24)
        return 0.35, z.name
    end,
    off = function(u)
        u.size = 0
    end,
}

-- Anvilgale: the maul flies, the smith follows.
S.anvilgale = {
    tick = function(u)
        moves(u, { jump = 1.6 })
        local t = u.thing
        if t then
            local near = math.min(1, 3.2 * DT)
            t.dir = unit(t.dir.x + (u.aim.x - t.dir.x) * near, t.dir.y + (u.aim.y - t.dir.y) * near, t.dir.z + (u.aim.z - t.dir.z) * near)
            t.speed = math.min(34, t.speed + 60 * DT)
            local h = ray(u, t.at, t.dir, t.speed * DT + 0.8)
            t.at = add(t.at, t.dir, t.speed * DT)
            if (h and not h.id) or u.now > t.ends or u.press then
                local hit = h and not h.id
                drop_thing(u)
                free(u)
                u.mode = "soar"
                local v = coast(u)
                if hit then
                    slam(u, 5, 26, "fire_hit")
                    go(u, { x = t.dir.x * 7, y = 10, z = t.dir.z * 7 })
                else
                    go(u, { x = t.dir.x * 27, y = math.max(t.dir.y * 27, 0) + 7, z = t.dir.z * 27 })
                    sound("whoosh", u, 0.10)
                end
                return
            end
            game.move(t.id, t.at, math.deg(math.atan2(-t.dir.z, t.dir.x)))
            for _, id in C.foes_near(t.at, 1.8) do
                if not t.hit[id] then
                    t.hit[id] = true
                    C.hurt(u.p, id, 22, "steel_hit")
                    C.throw(id, u.at, 10, 6)
                end
            end
            -- the hand is 2.6 m behind the maul's head
            local want = add(t.at, t.dir, -2.6)
            local pull = { x = want.x - u.at.x, y = want.y - u.at.y - 1.2, z = want.z - u.at.z }
            go(u, add({ x = t.dir.x * t.speed, y = t.dir.y * t.speed + 0.5, z = t.dir.z * t.speed }, pull, 7))
            if u.n % 2 == 0 then
                game.effect("fire_trail", t.at)
            end
        elseif u.mode == "slam" then
            go(u, { x = u.v.x * 0.8, y = -42, z = u.v.z * 0.8 })
            if u.ground then
                free(u)
                slam(u, 7, 34, "fire_hit")
            end
        elseif u.mode == "soar" then
            if u.ground then
                free(u)
            else
                soar(u, 1)
            end
        end
    end,
    r = function(u)
        if u.thing then
            drop_thing(u)
            free(u)
            u.mode = "slam"
            return 0.2
        end
        local at = add(add(u.at, { x = 0, y = 1.3, z = 0 }, 1), u.aim, 1.2)
        local dir = if u.ground then unit(u.aim.x, math.max(u.aim.y, 0.18), u.aim.z) else u.aim
        u.mode = "haul"
        u.thing = { id = game.spawn({ kind = "maul", pos = at, model = "maul", props = {} }), at = at, dir = dir, speed = 20, ends = u.now + 2.4, hit = {} }
        acts.swing(u.p, "slash")
        sound("throw", u, 0.24)
        return 0.25
    end,
}

-- Marshleap: the longer the wind-up, the further the leap.
S.marshleap = {
    tick = function(u)
        moves(u, { walk = 4.6, run = 7, jump = 0, gravity = 20 })
        local cling = not u.ground and u.jump and (u.mode == "cling" or u.v.y < 6) and any_wall(u, 0.75)
        if cling then
            u.mode = "cling"
            go(u, { x = -cling.normal.x * 0.5, y = 20 * DT, z = -cling.normal.z * 0.5 })
        elseif u.mode == "cling" and u.jump then
            free(u)
        end
        if u.ground or u.mode == "cling" then
            if u.jump then
                u.charge = math.min(1, (u.charge or 0) + DT / 0.9)
                meter(u, u.charge)
            elseif u.charge then
                local c = u.charge
                u.charge = nil
                meter(u, nil)
                if c < 0.2 and u.mode ~= "cling" then
                    go(u, { x = u.v.x, y = 8, z = u.v.z }) -- a plain hop
                    u.sent = nil
                else
                    local s = 12 + 20 * c
                    local d = unit(u.aim.x, math.clamp(u.aim.y + 0.35, 0.45, 2), u.aim.z)
                    go(u, { x = d.x * s, y = d.y * s, z = d.z * s })
                    u.big = c
                    sound("slime_squish", u, 0.2)
                end
                u.mode = if c < 0.2 then nil else "soar"
                return
            end
        elseif u.charge and not u.jump then
            u.charge = nil
            meter(u, nil)
        end
        if u.mode == "flop" then
            go(u, { x = u.v.x * 0.9, y = -40, z = u.v.z * 0.9 })
        elseif u.mode == "soar" then
            soar(u, 1.2)
        end
        if u.landed then
            if u.mode == "flop" then
                slam(u, 6, 26, "nature_hit")
            elseif (u.big or 0) > 0.6 then
                slam(u, 3.5, 12, "nature_hit")
            end
            u.big = nil
            if u.mode == "flop" or u.mode == "soar" then
                free(u)
            end
        end
    end,
    r = function(u)
        if u.ground then
            return nil, "In the air only"
        end
        free(u)
        u.mode = "flop"
        return 0.5
    end,
}

-- The height of the water's surface just under (or over) someone, or nil.
local function surface(at)
    -- a ray sees the lake; game.voxel does not
    local h = game.raycast({ x = at.x, y = at.y + 2.2, z = at.z }, { x = 0, y = -1, z = 0 }, 2.9)
    return if h and h.material == "water" then h.point.y else nil
end

-- Harebell: speed.
S.harebell = {
    on = function(u)
        u.pace = 8
    end,
    tick = function(u)
        local s = level(u.v)
        if u.run and (s > 4 or u.mode == "wall") then
            u.pace = math.min(28, u.pace + 9 * DT)
        else
            u.pace = math.max(8, u.pace - 40 * DT)
        end
        moves(u, { walk = 5.5, run = math.floor(u.pace * 2) / 2, jump = 2.4, step = 1.05 })
        u.fast = if s > 9 then u.now else u.fast
        local quick = u.run and u.now - (u.fast or -9) < 0.5
        local w = u.run and (quick or u.mode == "wall") and wall(u, u.aim, 0.9)
        if w and (u.climbed or 0) < 3 then
            u.mode = "wall"
            u.climbed = (u.climbed or 0) + DT
            u.fast = u.now
            go(u, { x = -w.normal.x * 3, y = 17, z = -w.normal.z * 3 })
            if u.n % 4 == 0 then
                sound("foot", u, 0.14, "stone")
            end
            return
        elseif u.mode == "wall" then
            free(u)
            go(u, add({ x = 0, y = 6, z = 0 }, flat(u.aim), 12))
        end
        if u.ground then
            u.climbed = 0
        end
        -- quick feet do not sink
        if u.run and s > 6 and u.v.y < 3 then
            local top = surface(u.at)
            if top then
                go(u, { x = u.v.x, y = math.clamp((top + 0.12 - u.at.y) * 12, -2, 9) + 0.8, z = u.v.z }, true)
                u.sent, u.steady = nil, true
                if u.n % 8 == 0 then
                    game.effect("splash", { x = u.at.x, y = top, z = u.at.z })
                    sound("foot", u, 0.1, "water")
                end
            end
        end
        if s > 16 and u.n % 3 == 0 then
            game.effect("storm_trail", add(u.at, { x = 0, y = 0.4, z = 0 }, 1))
        end
    end,
    r = function(u)
        u.pace = 28
        local f = flat(u.aim)
        go(u, { x = f.x * 28, y = if u.ground then 2 else math.max(u.v.y, 2), z = f.z * 28 })
        u.sent = nil
        game.effect("storm_burst", u.at)
        sound("whoosh", u, 0.14)
        return 1.5
    end,
}

-- Lamplighter: here, then there.
S.lamplighter = {
    tick = function(u)
        moves(u, { walk = 5, run = 8, jump = 2.2, gravity = 16 })
        if u.ground then
            u.flicks = 0
        end
        if u.press and not u.ground and (u.flicks or 0) < 3 then
            local from = add(u.at, { x = 0, y = 1.2, z = 0 }, 1)
            local h = ray(u, from, u.aim, 10)
            for far = (if h then h.distance - 0.5 else 9), 1.5, -0.5 do
                local q = add(u.at, u.aim, far)
                if C.room(q) then
                    u.flicks = (u.flicks or 0) + 1
                    game.effect("holy_burst", from)
                    game.move(u.p, q)
                    game.beam(from, add(q, { x = 0, y = 1.2, z = 0 }, 1), { color = "#ffe08a", size = 6, seconds = 0.35 })
                    u.last = nil
                    go(u, { x = u.aim.x * 9, y = math.max(u.aim.y * 9, 3), z = u.aim.z * 9 })
                    u.sent = nil
                    sound("suit_off", u, 0.2)
                    break
                end
            end
        end
        local t = u.thing
        if t and not t.rest then
            t.v.y -= 16 * DT
            local s = size(t.v)
            local d = unit(t.v.x, t.v.y, t.v.z)
            local h = ray(u, t.at, d, s * DT + 0.25)
            if h and not h.id then
                t.at = add(h.point, h.normal, 0.3)
                t.rest = true
            else
                t.at = add(t.at, t.v, DT)
            end
            game.move(t.id, t.at)
            if t.at.y < -60 then
                drop_thing(u)
            end
        end
    end,
    r = function(u)
        local t = u.thing
        if t then
            -- the closest place to the lamp with room to stand
            for _, up in { 0, -0.3, -1, 0.5, -1.7 } do
                for _, s in { { 0, 0 }, { 0.5, 0 }, { -0.5, 0 }, { 0, 0.5 }, { 0, -0.5 } } do
                    local q = { x = t.at.x + s[1], y = t.at.y + up, z = t.at.z + s[2] }
                    if C.room(q) then
                        local from = add(u.at, { x = 0, y = 1.2, z = 0 }, 1)
                        game.effect("holy_burst", from)
                        game.beam(from, t.at, { color = "#ffe08a", size = 6, seconds = 0.5 })
                        game.move(u.p, q)
                        u.last, u.flicks = nil, 0
                        go(u, if t.rest then { x = 0, y = 2, z = 0 } else { x = t.v.x * 0.7, y = math.max(t.v.y, 4), z = t.v.z * 0.7 })
                        u.sent = nil
                        drop_thing(u)
                        game.effect("holy_aura", q)
                        sound("suit_blink", u, 0.24)
                        return 0.3
                    end
                end
            end
            drop_thing(u)
            return nil, "No room at the lamp"
        end
        local at = add(add(u.at, { x = 0, y = 1.5, z = 0 }, 1), u.aim, 0.7)
        u.thing = { id = game.spawn({ kind = "lamp", pos = at, model = "wisp_lamp", props = {} }), at = at, v = { x = u.aim.x * 30, y = u.aim.y * 30 + 4, z = u.aim.z * 30 } }
        acts.swing(u.p, "slash")
        sound("throw", u, 0.18)
        return 0.15
    end,
    off = drop_thing,
}

-- Rimewalker: ice that was not there, and soon is not again.
local ice = {} -- { lo, hi, ends }
local function grid(v)
    return math.floor(v * 16 + 0.5) / 16
end
-- half: a multiple of 0.25 (ice melts in pieces half a metre wide)
local function freeze(x, top, z, half, thick, seconds)
    local lo = { x = grid(x) - half, y = grid(top - thick), z = grid(z) - half }
    local hi = { x = grid(x) + half, y = grid(top), z = grid(z) + half }
    local mid = (lo.y + hi.y) / 2
    for _, sx in { 0.05, 0.5, 0.95 } do
        for _, sz in { 0.05, 0.5, 0.95 } do
            local m = game.voxel({ x = lo.x + (hi.x - lo.x) * sx, y = mid, z = lo.z + (hi.z - lo.z) * sz })
            if m and m ~= "su_ice" then
                return false
            end
        end
    end
    game.box(lo, hi, "su_ice")
    table.insert(ice, { lo = lo, hi = hi, ends = game.time() + seconds })
    return true
end
game.on("tick", function()
    local now, list = game.time(), {}
    while ice[1] and now > ice[1].ends and #list < 12 do
        local i = table.remove(ice, 1)
        -- all of it goes, unless something was built there since
        local mine = true
        for x = i.lo.x + 0.125, i.hi.x, 0.25 do
            for z = i.lo.z + 0.125, i.hi.z, 0.25 do
                local m = game.voxel({ x = x, y = (i.lo.y + i.hi.y) / 2, z = z })
                mine = mine and (m == nil or m == "su_ice")
            end
        end
        if mine then
            table.insert(list, { min = i.lo, max = i.hi })
        elseif i.ends + 60 > now then
            -- look again later: what stands there may go
            i.ends += 5
            table.insert(ice, i)
        end
    end
    if #list > 0 then
        game.edits(list)
    end
end)

S.rimewalker = {
    tick = function(u)
        moves(u, { walk = 5, run = 8.5, jump = 1.8 })
        if u.press and not u.ground then
            u.mode, u.pace = "slide", math.max(12, level(u.v))
            sound("ice_cast", u, 0.16)
        end
        if u.mode == "slide" then
            if not u.jump then
                free(u)
                u.mode = "soar"
                soar(u, 0)
                return
            end
            u.pace = math.clamp(u.pace + (4 - u.aim.y * 14) * DT, 9, 30)
            local f, up = flat(u.aim), math.clamp(u.aim.y, -0.7, 0.6)
            if up < 0 and (u.ground or ray(u, u.at, { x = 0, y = -1, z = 0 }, 0.5)) then
                up = 0 -- along the ground, not into it
            end
            local v = { x = f.x * u.pace, y = up * u.pace, z = f.z * u.pace }
            go(u, { x = v.x, y = v.y + 24 * DT, z = v.z })
            local top = u.at.y - 0.12 - (if up < 0 then -up * 1.1 + 0.1 else 0)
            for _, far in { 0, 0.5 } do
                freeze(u.at.x + v.x * DT * far, top + (if up > 0 then v.y * DT * far else 0), u.at.z + v.z * DT * far, 0.75, 0.19, 4)
            end
            if u.n % 5 == 0 then
                game.effect("frost_trail", u.at)
                sound("foot", u, 0.07, "glass")
            end
        elseif u.mode == "rise" then
            if u.now > u.ends then
                free(u)
            else
                freeze(u.at.x, u.at.y - 0.06, u.at.z, 0.75, 0.5, 5)
                go(u, { x = 0, y = 17, z = 0 })
            end
        elseif u.mode == "soar" then
            if u.ground then
                free(u)
            else
                soar(u, 0.6)
            end
        end
    end,
    r = function(u)
        u.mode, u.ends = "rise", u.now + 0.6
        game.effect("frost_burst", u.at)
        sound("ice_cast", u, 0.2)
        return 1.5
    end,
}

-- Moldwarp: the ground opens in front and closes behind.
local closing = {} -- cells taken out for a moment: { x, y, z, low, top, ends }
local open_at = {}
local function swim_out(u, x, y, z)
    local key = land.key(x, y, z)
    if open_at[key] then
        open_at[key].ends = u.now + 1.4
        return true
    end
    local low = game.voxel({ x = x + 0.5, y = y + 0.4, z = z + 0.5 })
    local top = game.voxel({ x = x + 0.5, y = y + 0.95, z = z + 0.5 })
    if (not low or low == "water") and (not top or top == "water") then
        return true
    end
    if land.thing(x, y, z) or low == "lib_black" or y < -46 then
        return false -- nothing somebody made, and not through the bottom
    end
    local c = { x = x, y = y, z = z, low = low, top = top, ends = u.now + 1.4 }
    open_at[key] = c
    table.insert(closing, c)
    table.insert(u.out, { min = { x = x, y = y, z = z }, max = { x = x + 1, y = y + 1, z = z + 1 } })
    return true
end
game.on("tick", function()
    local now, list = game.time(), {}
    for i = #closing, 1, -1 do
        local c = closing[i]
        if now > c.ends and #list < 60 then
            local busy = false
            for _, p in game.players() do
                local e = game.entity(p)
                if e and math.abs(e.pos.x - c.x - 0.5) < 0.85 and math.abs(e.pos.z - c.z - 0.5) < 0.85 and e.pos.y > c.y - 1.9 and e.pos.y < c.y + 1.05 then
                    busy = true
                end
            end
            if busy then
                c.ends = now + 0.3
            else
                table.remove(closing, i)
                open_at[land.key(c.x, c.y, c.z)] = nil
                if c.low then
                    table.insert(list, { min = { x = c.x, y = c.y, z = c.z }, max = { x = c.x + 1, y = c.y + 1, z = c.z + 1 }, material = c.low })
                end
                if c.top ~= c.low then
                    table.insert(list, { min = { x = c.x, y = c.y + 0.875, z = c.z }, max = { x = c.x + 1, y = c.y + 1, z = c.z + 1 }, material = c.top })
                end
            end
        end
    end
    if #list > 0 then
        game.edits(list)
    end
end)

local function earth_near(u, dir)
    for _, far in { 0, 0.9, 1.8 } do
        for _, up in { -0.4, 0.9, 2.2 } do
            local q = add(add(u.at, dir, far), { x = 0, y = up, z = 0 }, 1)
            local m = game.voxel(q)
            if (m and m ~= "water") or open_at[land.key(math.floor(q.x), math.floor(q.y), math.floor(q.z))] then
                return true
            end
        end
    end
    return false
end

S.moldwarp = {
    tick = function(u)
        moves(u, { walk = 4.8, run = 7.5, jump = 1.3 })
        if u.mode ~= "swim" then
            if u.mode == "soar" then
                if u.ground then
                    free(u)
                else
                    soar(u, 0.8)
                end
            end
            return
        end
        local dir = u.aim
        if u.now - u.since < 0.45 then
            dir = unit(dir.x, math.min(dir.y, -0.75), dir.z)
        end
        if u.press or (u.now - u.since > 0.6 and not earth_near(u, dir)) then
            free(u)
            u.mode = "soar"
            go(u, { x = dir.x * 14, y = math.max(dir.y * 14, 0) + 11, z = dir.z * 14 })
            game.effect("earth_burst", u.at)
            sound("dig", u, 0.25, "dirt")
            return
        end
        local clear = true
        u.out = {} -- the cells to empty, all in one change
        local next_ = add(u.at, dir, 0.75)
        for x = math.floor(math.min(u.at.x, next_.x) - 0.34), math.floor(math.max(u.at.x, next_.x) + 0.34) do
            for z = math.floor(math.min(u.at.z, next_.z) - 0.34), math.floor(math.max(u.at.z, next_.z) + 0.34) do
                for y = math.floor(math.min(u.at.y, next_.y) - 0.04), math.floor(math.max(u.at.y, next_.y) + 1.84) do
                    clear = swim_out(u, x, y, z) and clear
                end
            end
        end
        if #u.out > 0 then
            game.edits(u.out)
        end
        local s = if u.run then 16 else 10
        go(u, { x = dir.x * s, y = dir.y * s + 24 * DT, z = dir.z * s })
        if u.n % 5 == 0 then
            -- a crumb of glowshard, to see by; the ground closes over it
            local q = add(add(u.at, dir, -1.7), { x = 0, y = 1, z = 0 }, 1)
            local c = open_at[land.key(math.floor(q.x), math.floor(q.y), math.floor(q.z))]
            if c and c.low and c.low ~= "water" then
                local x, y, z = c.x + 0.4375, c.y + 0.4375, c.z + 0.4375
                game.box({ x = x, y = y, z = z }, { x = x + 0.1875, y = y + 0.1875, z = z + 0.1875 }, "glowshard")
            end
        end
        if u.n % 6 == 0 then
            sound("dig", u, 0.12, "dirt")
            game.effect("earth_hit", next_)
        end
    end,
    r = function(u)
        if u.mode == "swim" then
            free(u)
            return 0.3
        end
        if not u.ground and not earth_near(u, u.aim) then
            return nil, "No ground to dive into"
        end
        u.mode, u.since = "swim", u.now
        game.effect("earth_burst", u.at)
        sound("dig", u, 0.3, "dirt")
        return 0.3
    end,
}

-- Kitewright: wings that trade height for speed and back.
S.kitewright = {
    tick = function(u)
        moves(u, { walk = 4.8, run = 8, jump = 2.4, gravity = 20 })
        if u.press and not u.ground then
            if u.mode == "glide" then
                free(u)
            else
                u.mode = "glide"
                u.sent = { x = u.v.x, y = u.v.y, z = u.v.z }
                local f = flat(u.aim)
                if level(u.v) < 9 then
                    go(u, { x = f.x * 9, y = u.v.y, z = f.z * 9 })
                end
                sound("whoosh", u, 0.10)
                return
            end
        end
        if u.mode == "glide" then
            if u.ground then
                free(u)
                return
            end
            local v = coast(u)
            v.y = u.sent.y -- gravity is in the sums below
            if u.v.y - u.sent.y > 1 or (u.v.y > -0.5 and u.sent.y < -3) then
                v.y = u.v.y
            end
            local s = math.max(4, size(v))
            s += (-u.aim.y * 17 - 0.0026 * s * s) * DT
            s = math.clamp(s, 4, 50)
            -- the nose turns to the look, quicker when fast; slow wings sink
            local k = math.min(1, (2.2 + s * 0.07) * DT)
            local d = unit(v.x, v.y, v.z)
            local n = unit(d.x + (u.aim.x - d.x) * k, d.y + (u.aim.y - d.y) * k, d.z + (u.aim.z - d.z) * k)
            local sink = math.max(0, 12 - s) * 0.9 * DT
            local w = { x = n.x * s, y = n.y * s - sink, z = n.z * s }
            go(u, { x = w.x, y = w.y + 20 * DT, z = w.z })
            u.sent = w
            if s > 22 and u.n % 3 == 0 then
                game.effect("steel_trail", u.at)
            end
        end
    end,
    r = function(u)
        local f = flat(u.aim)
        if u.ground then
            u.mode = nil
        end
        local v = { x = u.v.x + f.x * 6, y = math.max(u.v.y, 0) + 17, z = u.v.z + f.z * 6 }
        go(u, v)
        if u.mode ~= "glide" then
            u.sent = nil
        end
        game.effect("steel_burst", u.at)
        game.ring(u.at, 0.5, { to_radius = 3, seconds = 0.5, color = "#f7efe0" })
        sound("whoosh", u, 0.15)
        return 3
    end,
}

-- Jackspring: nothing stays down.
S.jackspring = {
    tick = function(u)
        moves(u, { walk = 5, run = 8.5, jump = 1.8, gravity = 24 })
        if u.ground and not u.jump and u.mode ~= "stomp" then
            u.bounce = 0
        end
        if u.ground then
            u.jumps = 3
        end
        if u.landed and (u.jump or u.mode == "stomp") then
            u.bounce = if u.mode == "stomp" then math.max(4, (u.bounce or 0) + 1) else math.min(5, (u.bounce or 0) + 1)
            if u.mode == "stomp" then
                slam(u, 4, 20, "steel_hit")
            end
            u.mode = nil
            go(u, { x = u.v.x, y = math.min(30, 9 + 4 * u.bounce), z = u.v.z })
            u.sent = nil
            u.hold_press = true
            sound("suit_spring", u, 0.2)
            game.ring(u.at, 0.4, { to_radius = 1.6, seconds = 0.3, color = "#7fdcb4" })
            return
        end
        if u.mode == "stomp" then
            go(u, { x = u.v.x * 0.9, y = -40, z = u.v.z * 0.9 })
            return
        end
        if u.press and not u.ground then
            local w = any_wall(u, 0.8)
            if w then
                u.jumps = 3
                u.mode = "soar"
                local f = flat(u.aim)
                go(u, { x = w.normal.x * 9 + f.x * 4, y = 11.5, z = w.normal.z * 9 + f.z * 4 })
                sound("leap", u, 0.2, "wood")
            elseif (u.jumps or 0) > 0 then
                u.jumps -= 1
                local f = flat(u.aim)
                go(u, { x = u.v.x + f.x * 3, y = 11, z = u.v.z + f.z * 3 })
                u.sent = nil
                sound("suit_spring", u, 0.16)
                game.effect("steel_hit", u.at)
            end
        elseif u.mode == "soar" then
            if u.ground then
                free(u)
            else
                soar(u, 1)
            end
        end
    end,
    r = function(u)
        if u.ground then
            go(u, { x = u.v.x, y = 22, z = u.v.z })
            u.sent = nil
            sound("suit_spring", u, 0.24)
            return 1
        end
        u.mode = "stomp"
        return 0.4
    end,
}

-- Linesman: a straight line to anywhere.
S.linesman = {
    tick = function(u)
        moves(u, { walk = 5, run = 8, jump = 1.8 })
        local l = u.line
        if l then
            local to = { x = l.at.x - u.at.x, y = l.at.y - u.at.y - 1.3, z = l.at.z - u.at.z }
            local d = size(to)
            if u.press then
                local v = if l.hang then { x = u.aim.x * 12, y = math.max(u.aim.y * 12, 0) + 8, z = u.aim.z * 12 } else { x = u.v.x, y = math.max(u.v.y, 0) + 6, z = u.v.z }
                free(u)
                u.mode = "soar"
                go(u, v)
                sound("whoosh", u, 0.10)
                return
            end
            if l.hang then
                go(u, { x = to.x * 4, y = to.y * 4 + 24 * DT, z = to.z * 4 })
                return
            end
            l.speed = math.min(34, l.speed + 45 * DT)
            -- stuck behind an edge: up and over
            l.stuck = if size(u.v) < 3 and u.now - l.since > 0.3 then (l.stuck or 0) + 1 else 0
            local s = math.min(l.speed, d * 9 + 3)
            if d < 1.1 or l.stuck > 12 then
                l.hang = true
                l.at = { x = u.at.x, y = u.at.y + 1.3, z = u.at.z }
                sound("thump", u, 0.3, "metal")
                return
            end
            go(u, { x = to.x / d * s, y = to.y / d * s + 24 * DT + (if l.stuck > 2 then 9 else 0), z = to.z / d * s })
            if u.n % 5 == 0 then
                sound("suit_rail", u, 0.12)
            end
        elseif u.mode == "soar" then
            if u.ground then
                free(u)
            else
                soar(u, 1)
            end
        end
    end,
    r = function(u)
        local from = add(u.at, { x = 0, y = 1.5, z = 0 }, 1)
        local h = ray(u, from, u.aim, 80)
        if not h or h.distance < 2 then
            return nil, if h then "Too close" else "Nothing to hold on to there (80 m)"
        end
        free(u)
        u.mode = "line"
        u.line = { at = add(h.point, h.normal, 0.6), speed = 12, since = u.now }
        u.mark = game.beam(u.p, h.point, { color = "#e8d2a6", size = 5, seconds = 0, height = 1.1 })
        sound("suit_rope", u, 0.24)
        sounds.at("arrow_hit", h.point, 0.4)
        return 0.4
    end,
}

---------------------------------------------------------------- wearing one

function M.of(p)
    return worn[p] and worn[p].suit
end

function M.state(p)
    return worn[p]
end

function M.wear(p, id)
    local u = worn[p]
    if u then
        free(u)
        C.undrive(p)
        drop_thing(u)
        meter(u, nil)
        if S[u.suit.id].off then
            S[u.suit.id].off(u)
        end
        worn[p] = nil
    end
    local m = C.of(p)
    local suit = id and M.BY_ID[id]
    m.suited, m.rig, m.arm = suit ~= nil, nil, nil
    C.base(p, nil)
    game.ui_set(p, "suit", suit and suit.name or nil)
    for i = 1, 3 do
        game.ui_set(p, "suit_" .. i, suit and KEYS[id][i] or nil)
    end
    game.ui_set(p, "suit_i", suit and { icon = "i_su_" .. id } or nil)
    if not suit then
        C.soften(p, 4)
        game.rig(p, game.prop(p, "body") or "player")
        return nil
    end
    u = { p = p, suit = suit, v = { x = 0, y = 0, z = 0 }, n = 0, ready = 0, jump = true, now = game.time() }
    worn[p] = u
    shape(u, "suit_" .. id, "arm_" .. id)
    if S[id].on then
        S[id].on(u)
    end
    local e = game.entity(p)
    if e then
        game.effect("magic_sparkle", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
        sounds.at("equip", e.pos, 0.4)
    end
    return suit
end

function M.forget(p)
    local u = worn[p]
    if u then
        drop_thing(u)
        free(u)
    end
    worn[p] = nil
end

-- The R key. Returns a word to show, if there is one.
function M.press(p)
    local u = worn[p]
    if not u or not u.at or not u.aim then
        return nil
    end
    u.now = game.time()
    if u.now < u.ready then
        return nil
    end
    local wait, word = S[u.suit.id].r(u)
    if u.want then
        set_off(u, false)
    end
    if wait then
        u.ready = u.now + wait
        game.track("suit_" .. u.suit.id, p)
        if wait >= 1 then
            game.ui_set(p, "suit_i", { icon = "i_su_" .. u.suit.id, cooldown_until = u.ready, cooldown_for = wait })
        end
    end
    return word
end

-- Let go of whatever the suit is doing.
function M.let_go(p)
    local u = worn[p]
    if not u then
        return
    end
    if u.mode or u.thing then
        free(u)
        drop_thing(u)
    end
    C.undrive(p)
    u.last, u.jump = nil, true
    u.charge, u.want = nil, nil
end

-- busy(p): a menu is open, or the player is not there yet
function M.tick(busy)
    for p, u in worn do
        local e = game.entity(p)
        if not e or health.is_dead(p) or busy(p) or C.of(p).dash then
            M.let_go(p)
        else
            u.now, u.n, u.at = game.time(), u.n + 1, e.pos
            local v = if u.last then { x = (e.pos.x - u.last.x) / DT, y = (e.pos.y - u.last.y) / DT, z = (e.pos.z - u.last.z) / DT } else u.sent or { x = 0, y = 0, z = 0 }
            if size(v) > 75 then
                v = { x = 0, y = 0, z = 0 } -- moved by the game
            end
            local before = u.v
            u.v, u.last = v, e.pos
            local aim = game.aim(p)
            u.aim = aim or u.aim or { x = 1, y = 0, z = 0 }
            local j = game.held(p, "jump")
            u.press, u.jump = j and not u.jump, j
            u.run = game.held(p, "run")
            local g = standing(u)
            u.landed = if g and not u.ground then math.max(0.1, -before.y) else nil
            u.ground = g
            if g and u.press then
                u.press = false -- the jump itself
            end
            u.steady = nil
            S[u.suit.id].tick(u)
            if u.want and not u.mode and not u.steady then
                C.undrive(p)
            end
            set_off(u, u.mode ~= nil or u.steady)
        end
    end
end

return M
