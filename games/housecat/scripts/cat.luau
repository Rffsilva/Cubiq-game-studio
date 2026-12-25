-- world: none
-- You. One table per cat: how it moves, rests, hunts, eats, and what it can do right here with E.
local P, U, H, Y, M, F = require("places"), require("util"), require("house"), require("prey"), require("him"), require("fight")
local C = { cats = {}, on = nil }                                           -- `on(p, what, extra)` hears what a cat did
Y.cats = C.cats

local MOVE = { walk = 3.4, run = 8.6, jump = 4.5, gravity = 30, height = 1, width = 0.8, eye_height = 0.95, step = 0.5 }

function C.join(p)
    game.set_movement(MOVE, p)
    game.hide(p)
    game.set_keys({ own_menu = true, controls = { settle = "R", meow = { "Q", "MouseMiddle" }, focus = "F", zoomies = "C" }, primary = "MouseLeft", drop = false }, p)
    game.set_inventory(p, false)
    local e = game.entity(p)
    -- The cat one sees is a figure of its own that goes with the player: the engine turns a player's figure
    -- with the camera, and a cat should face where it goes, and stay curled up while you look around.
    local body = game.spawn { kind = "cat", name = "you", pos = e.pos, rig = "cat", model = "cat", yaw = 180 }
    C.cats[p] = { id = p, body = body, pos = e.pos, yaw = 180, face = 180, speed = 0, food = 60, health = 100, till = 0, last = e.pos }
    return C.cats[p]
end

function C.leave(p) local c = C.cats[p] if c then if c.ball then game.remove(c.ball) end game.remove(c.body) C.cats[p] = nil end end

local function dir_of(p) local d = game.aim(p) local l = math.max(math.sqrt(d.x ^ 2 + d.z ^ 2), 0.01) return { x = d.x / l, y = 0, z = d.z / l } end
-- Another body: with its eyes shut. nil: the cat that walks
local function body(c, model) if c.model ~= model then c.model = model game.set_model(c.body, model) end end
local function act(c, clip, seconds, o)
    c.clip, c.till = clip, game.time() + seconds
    body(c, nil)
    game.play(c.body, clip, o or { once = true, fade = 0.1 })
end
-- Lying curled up it is a figure of its own: a ball of fur has no legs to bend
local function curl(c, clip, shut)
    if not c.ball and clip then
        c.ball = game.spawn { kind = "cat", name = "you", pos = c.pos, rig = "rest", model = "rest", yaw = c.face }
        game.hide(c.body)
    elseif c.ball and not clip then game.remove(c.ball) c.ball = nil game.show(c.body) return end
    if not clip then return end
    game.play(c.ball, clip, { fade = 0.8 })
    game.set_model(c.ball, shut and "rest_shut" or nil)
end
function C.wash(c) game.play(c.body, "wash", { fade = 0.35 }) body(c, "cat_shut") end
local function stay(c, on) game.set_movement(on and { walk = 0, run = 0, jump = 0 } or MOVE, c.id) c.stay = on end

-- What a cat can do that a cat cannot. All of it runs on food: with an empty belly you are only a cat.
C.COST = { focus = 5, focus_least = 4, zoomies = 12 }                       -- focus: food a second; zoomies: a go
C.SLOW = 0.25                                                               -- how fast the world goes while you focus
local ZOOM = { speed = 21, seconds = 0.42 }

function C.focus(c, on)
    if (c.focus or false) == on then return end
    if on and (c.rest or c.out) then return end
    if on and c.food < C.COST.focus_least then return C.on(c.id, "too_hungry") end
    c.focus = on or nil
    game.sound_to(c.id, on and "focus_in" or "focus_out", 0.9)
    game.loop_to(c.id, "focus", on and "focus_loop" or nil, { volume = 0.9, fade = 0.3 })
    if not on then game.set_lighting(nil, c.id) end                           -- main.luau sets the pale look, by the hour
    C.on(c.id, "focus", on)
end

-- A dash that catches or knocks over whatever is in the way
function C.zoomies(c)
    if c.rest or c.stay or c.zoom or c.out or game.time() < c.till then return end
    if c.food < C.COST.zoomies then return C.on(c.id, "too_hungry") end
    c.food = c.food - C.COST.zoomies
    local dir = dir_of(c.id)
    c.zoom, c.swept, c.yaw, c.leap = { till = game.time() + ZOOM.seconds, dir = dir }, 0, U.yaw(dir.x, dir.z), nil
    c.clip = nil
    game.play(c.body, nil)
    game.set_motion(c.id, { velocity = { x = dir.x * ZOOM.speed, y = 0, z = dir.z * ZOOM.speed }, seconds = ZOOM.seconds })
    game.sound("whoosh", c.pos, 1)
    C.on(c.id, "zoomies")
end

-- A wasp and a cat: from here on it is fight.luau's, until one of them has had enough
function C.duel(c, wasp, hits)
    if c.duel or c.out or c.rest then return end
    if c.doing then c.doing.stop() end
    if c.mouse then C.drop(c) end
    C.focus(c, false)
    c.leap, c.zoom, c.clip, c.back = nil, nil, nil, c.pos
    Y.take(wasp)
    game.play(c.body, nil)
    C.on(c.id, "duel")
    F.start(c, not game.data(c.id, "duelled"), hits)
    game.set_data(c.id, "duelled", true)
end

-- Back in the room, and nothing has happened: a cat washes a paw
function C.home(c, won)
    game.move(c.id, c.back)
    stay(c, false)
    c.view, c.pitch, c.idle = nil, nil, nil
    if won then act(c, "wash", 2.6, { fade = 0 }) body(c, "cat_shut") end
end

-- Resting -----------------------------------------------------------------
function C.spot(pos)
    for _, s in P.spots do
        local a, b = s[3], s[4]
        if pos.x > a[1] and pos.x < b[1] and pos.y > a[2] and pos.y < b[2] and pos.z > a[3] and pos.z < b[3] then return s[1], s[2] end
    end
end

-- The sun itself decides: is there a clear line from this fur to it?
function C.in_sun(pos, hour)
    if hour < 6.7 or hour > 17.4 then return false end
    local a, h = (hour - 6) / 12 * math.pi, math.rad(44)
    local d = { x = math.cos(a), y = math.sin(h) * math.sin(a), z = math.cos(h) * math.sin(a) }
    local from = { x = pos.x, y = pos.y + 0.75, z = pos.z }
    return game.can_see(from, { x = from.x + d.x * 70, y = from.y + d.y * 70, z = from.z + d.z * 70 })
end

function C.settle(c, lap)
    if c.rest or c.zoom then return end
    C.focus(c, false)
    local m = game.motion(c.id)
    if not lap and (not m or not m.on_ground) then return end
    c.rest = { since = game.time(), lap = lap }
    stay(c, true)
    if lap then
        game.set_motion(c.id, { gravity = 0, drag = 8 })
        game.move(c.id, lap.at)
        c.yaw, c.face = lap.yaw + 180, lap.yaw + 180
        curl(c, "cuddle", true)
        M.stroke(true)
    else game.play(c.body, "loaf", { fade = 0.3 }) end
    game.loop_to(c.id, "purr", "purr", { volume = 0.55, fade = 3 })
    local key, name = C.spot(c.pos)
    if lap then key, name = "lap", "his lap" elseif C.sunny then key, name = key or "sun", name or "a patch of sun" end
    c.rest.key = key
    C.on(c.id, "settle", { key = key, name = name, sun = c.sun })
end

function C.rise(c)
    if not c.rest then return end
    local lap = c.rest.lap
    curl(c, nil)
    c.rest = nil
    stay(c, false)
    game.set_motion(c.id, nil)
    game.loop_to(c.id, "purr", nil, { fade = 0.8 })
    if lap then
        M.stroke(false)
        game.play(c.body, nil)
        local pos, yaw = M.pos(), 180
        local side = U.ahead(pos, yaw, 1.6)
        if M.asleep() then side = { x = 11.8, y = 2.5, z = 7.2 } else side.y = 0.1 end
        game.move(c.id, side)
        c.yaw = yaw
    else act(c, "stretch", 1.2) end
    C.on(c.id, "rise")
end

-- Hunting -------------------------------------------------------------------
local function grab(c, reach)
    local at = U.ahead(c.pos, c.yaw, 0.7)
    local kind, where = Y.caught(at, reach)
    if not kind then return false end
    game.sound("catch", where, 1.2)
    if kind == "wasp" then c.leap = nil C.duel(c, nil, 1) return true end
    if kind ~= "mouse" then
        c.food = math.min(100, c.food + 5)
        game.sound("eat", c.pos, 0.7)
    else
        c.mouse = true
        game.attach(c.body, "head", "mouse", { scale = 0.8, offset = { 0.56, -0.16, 0 }, turn = { 90, 0, 0 } })
        game.sound("squeak", c.pos, 1)
    end
    c.leap = nil
    C.on(c.id, kind, where)
    return true
end

-- Where a paw meets a thing: on the side that is turned to the cat, a little above its middle (how wide, how high)
local ROUND = { prop_mug = { 0.17, 0.2 }, prop_glass = { 0.12, 0.2 }, prop_vase = { 0.2, 0.3 }, prop_pot = { 0.2, 0.2 } }
local function side_of(e, from)
    local r = ROUND[e.name]
    if not r then return end
    local p = U.ahead({ x = 0, y = 0, z = 0 }, from - (e.yaw or 0), -r[1])
    return { x = p.x, y = r[2], z = p.z }
end

function C.strike(c)
    if c.rest or c.stay or c.zoom or game.time() < c.till then return end
    local m, dir = game.motion(c.id), dir_of(c.id)
    if not m or c.mouse then return end
    local face = U.yaw(dir.x, dir.z)
    local t, kind = Y.target(c.pos, dir, 9.5)
    local e = t and game.entity(t)
    local hand = { x = c.pos.x + dir.x * 0.3, y = c.pos.y + 0.4, z = c.pos.z + dir.z * 0.3 }
    local _, thing = H.near(hand, dir, 1.9)
    if e and thing and U.dist(e.pos, c.pos) > thing + 0.5 then e = nil end
    if e and m.on_ground and U.dist(e.pos, c.pos) > (kind == "mouse" and 1.3 or 0.9) then             -- a leap that lands on it
        local dx, dz = e.pos.x - c.pos.x, e.pos.z - c.pos.z
        local d = math.max(math.sqrt(dx * dx + dz * dz), 0.01)
        local rise = kind ~= "mouse" and math.max(0, e.pos.y - c.pos.y - 0.6) or math.max(0, e.pos.y - c.pos.y)
        local reach = math.max(0, d - 0.7)
        local time = U.clamp(0.3 + reach * 0.035 + rise * 0.05, 0.3, 0.75)
        -- flies are met at the top of the leap; mice are landed on
        local vy = kind ~= "mouse" and math.max(5, (rise + 15 * time * time) / time) or 15 * time + rise / time
        c.yaw = U.yaw(dx, dz)
        game.launch(c.id, { x = dx / d * reach / time, y = math.min(vy, 17), z = dz / d * reach / time })
        c.leap = game.time() + time + 0.35
        act(c, "pounce", time + 0.12)
        game.sound("jump", c.pos, 0.8)
        return
    end
    act(c, "swat", 0.42)
    c.yaw = face
    local id = H.near(hand, dir, 1.9)
    local q = id and game.entity(id)
    if q then                                                               -- the paw goes to the very thing
        id = H.loosen(id)
        c.yaw = U.yaw(q.pos.x - c.pos.x, q.pos.z - c.pos.z)
        c.face = c.yaw
        local d = U.flat(q.pos, c.pos)
        if math.abs(q.pos.y - c.pos.y) < 0.5 and d > 0.86 then              -- half a step nearer, so that the paw gets there
            local to = U.ahead({ x = q.pos.x, y = c.pos.y, z = q.pos.z }, c.yaw, -0.84)
            c.step = { x = c.pos.x - to.x, z = c.pos.z - to.z, t = 1 }
            game.move(c.id, to)
        end
        game.reach(c.body, "hand_r", side_of(q, c.yaw) and { entity = id, offset = side_of(q, c.yaw) } or id, { from = 0.04, hit = 0.2, to = 0.3, back = 0.12 })
    end
    game.sound("swipe", c.pos, 0.7)
    game.after(q and 0.2 or 0.14, function()
        if not C.cats[c.id] then return end
        if grab(c, 1.5) then return end
        if H.push(hand, dir, 1.9) then C.on(c.id, "push") end
    end)
end

function C.meow(c)
    if c.mouse or game.time() < (c.quiet or 0) then return end
    c.quiet = game.time() + 1.1
    game.sound("meow", { x = c.pos.x, y = c.pos.y + 0.8, z = c.pos.z }, 1)
    if not c.rest then act(c, "meow", 0.7) end
    C.on(c.id, "meow")
end

-- What E does right here: text and a function -------------------------------
function C.option(c, hour)
    local pos, him = c.pos, M.pos()
    if c.rest then
        if C.may_sleep(hour) then return "Sleep until morning", function() C.on(c.id, "sleep") end end
        return "Get up", function() C.rise(c) end
    end
    if c.doing then return "Enough", function() c.doing.stop() end end
    if c.mouse then
        if U.flat(pos, him) < 4.5 then return M.asleep() and "Leave it on his bed" or "Give him the mouse", function() C.drop(c) M.gift() C.on(c.id, "gift") end end
        return "Eat the mouse", function()
            C.drop(c)
            act(c, "eat", 1.6, { fade = 0.15 })
            game.after(1.6, function() if C.cats[c.id] and not c.rest and not c.doing then game.play(c.body, nil) end end)
            game.sound("eat", pos, 1)
            c.food = math.min(100, c.food + 30)
            C.on(c.id, "eat_mouse")
        end
    end
    local treat = H.treat_near(pos)
    if treat then
        return "Eat the sausage", function()
            H.treats[treat] = nil
            game.remove(treat)
            act(c, "eat", 1.1, { fade = 0.15 })
            game.after(1.1, function() if C.cats[c.id] and not c.rest and not c.doing then game.play(c.body, nil) end end)
            game.sound("eat", pos, 1)
            c.food = math.min(100, c.food + 20)
            C.on(c.id, "treat")
        end
    end
    if U.flat(pos, P.food) < 2.3 and pos.y < 1 then
        if H.food <= 0 then return "The bowl is empty. Meow", function() C.meow(c) end end
        return "Eat", function() C.at_bowl(c, P.food, true) end
    end
    if U.flat(pos, P.water) < 2.1 and pos.y < 1 then return "Drink", function() C.at_bowl(c, P.water, false) end end
    local lap, face = M.lap_at()
    if lap and U.flat(pos, lap) < 3.6 then return "Climb on his lap", function() C.settle(c, { at = lap, yaw = face }) M.say("lap") end end
    if M.still and not M.asleep() and U.flat(pos, him) < 3 and pos.y < 1 then
        return "Rub against him", function()
            c.yaw = U.yaw(him.x - pos.x, him.z - pos.z) + 60
            act(c, "rub", 1.5)
            c.health = math.min(100, c.health + 5)
            if M.pet() then c.health = math.min(100, c.health + 5) end
            C.on(c.id, "rub")
        end
    end
    if U.flat(pos, P.post) < 1.9 and pos.y < 1 then
        return "Scratch", function() C.hold_on(c, "scratch", P.post, 0.95, function(dt) c.health = math.min(100, c.health + 4 * dt) end, "scratch") end
    end
    if U.flat(pos, P.lanyard) < 2.6 then return "Sniff the badge", function() C.on(c.id, "badge") end end
    if U.flat(pos, P.crate) < 3 and pos.y < 2 then return "Sniff the crate", function() C.on(c.id, "crate") end end
    if C.may_sleep(hour) then return "Curl up for the night", function() C.settle(c) end end
    if c.sun then return "Settle in the sun", function() C.settle(c) end end
    local _, name = C.spot(pos)
    if name then return "Settle: " .. name, function() C.settle(c) end end
    return nil
end

function C.may_sleep(hour) return hour >= 21.5 or hour < 5.5 end

function C.drop(c) c.mouse = nil game.detach(c.body, "head") end

-- Do something to a thing for as long as you like: walk or E ends it
-- `side`: from where, if not from here; then the paws stand as high as the thing
function C.hold_on(c, clip, at, away, each, what, side)
    local a = side or U.yaw(at.x - c.pos.x, at.z - c.pos.z)
    local from = U.ahead({ x = at.x, y = side and at.y or c.pos.y, z = at.z }, a, -away)
    game.move(c.id, from)
    c.yaw = a
    stay(c, true)
    game.play(c.body, clip, { fade = 0.25 })
    c.doing = { each = each, since = game.time(), what = what, at = side and from, stop = function() c.doing = nil stay(c, false) game.play(c.body, nil) end }
end

function C.at_bowl(c, at, food)
    local bite = 0
    C.hold_on(c, "dinner", at, 1.25, function(dt)
        bite = bite - dt
        if bite <= 0 then bite = 0.85 game.sound("eat", at, food and 0.9 or 0.35) end
        if food then
            H.eat(dt * 0.22)
            c.food = math.min(100, c.food + 13 * dt)
            if H.food <= 0 or c.food >= 100 then c.doing.stop() C.on(c.id, "ate") end
        else
            c.health = math.min(100, c.health + 1.5 * dt)
            if game.time() - c.doing.since > 4 then c.doing.stop() C.on(c.id, "drank") end
        end
    end, food and "eat" or "drink", 0)
end

function C.act(c, hour)
    if game.time() < c.till then return end
    local _, fn = C.option(c, hour)
    if fn then fn() else C.settle(c) end
end

-- The camera. Furniture is often behind a cat this low, and the engine then pulls the camera into its fur.
-- So the camera looks down on the cat by as much as it must to have room behind it: 0, 24, 48 or 72 degrees more.
local DOWN, REST_DOWN = { 0, 24, 48, 72 }, { 18, 36, 55, 74 }
local function watch(c)
    local d, now = game.aim(c.id), game.time()
    local look, yaw = math.deg(math.asin(U.clamp(d.y, -1, 1))), math.atan2(d.z, d.x)
    local eye, far, up = { x = c.pos.x, y = c.pos.y + 0.95, z = c.pos.z }, c.rest and 5 or 4.4, c.rest and -0.2 or 0.7
    local best, room, pitch = 1, -1, look
    for i, down in c.rest and REST_DOWN or DOWN do
        local a = math.max(look - down, math.min(look, -80))
        local r = math.rad(a)
        local to = { x = -math.cos(yaw) * math.cos(r) * far, y = up - math.sin(r) * far, z = -math.sin(yaw) * math.cos(r) * far }
        local long = math.sqrt(to.x ^ 2 + to.y ^ 2 + to.z ^ 2)
        local hit = game.raycast(eye, to, long + 0.3)
        local free = hit and hit.distance - 0.3 or long
        if c.view == i and free > 2.6 and now < (c.view_till or 0) then best, room, pitch = i, free, a break end
        if free > room + 0.4 then best, room, pitch = i, free, a end
        if room > long - 0.8 then break end
    end
    local rest = c.rest ~= nil
    local change = best ~= c.view or c.view_rest ~= rest
    if change or (best > 1 or rest) and math.abs(pitch - (c.pitch or 0)) > 0.3 then
        if change then c.view, c.view_rest, c.view_till, c.ease_till = best, rest, now + 0.9, now + 0.4 end
        c.pitch = pitch
        game.set_camera({ view = "third", height = up, distance = far, fov = rest and 64 or 72, hide_within = 0, pitch = (best > 1 or rest) and pitch or nil,
            ease = change and (rest and 0.9 or 0.4) or math.max(0.05, c.ease_till - now) }, c.id)
    end
    -- Squeezed under something: watch from above it
    if room < 1.4 then
        c.view, c.pitch = 0, nil
        game.set_camera({ view = "third", at = { x = c.pos.x - math.cos(yaw) * 2.5, y = c.pos.y + 4.6, z = c.pos.z - math.sin(yaw) * 2.5 }, look_at = c.pos, fov = 72, ease = 0.4 }, c.id)
    end
end

-- Every tick ----------------------------------------------------------------
function C.tick(p, c, dt, hour)
    local e, m = game.entity(p), game.motion(p)
    if not e or not m then return end
    if c.duel then return end                                               -- fight.luau has both of them
    local now = game.time()
    c.pos, c.speed, c.pouncing = e.pos, m.ground_speed or 0, c.leap ~= nil
    local moving = m.walking and (math.abs(m.walking.x) + math.abs(m.walking.z) > 0.1) or m.jumping
    if m.velocity and c.speed > 0.6 and not c.stay then c.yaw = U.yaw(m.velocity.x, m.velocity.z) end
    c.face = U.turn(c.face, c.yaw, (c.leap and 1400 or 620) * dt)
    local at = c.doing and c.doing.at or e.pos
    if c.step then
        c.step.t = c.step.t - dt / 0.15
        if c.step.t <= 0 then c.step = nil else at = { x = at.x + c.step.x * c.step.t, y = at.y, z = at.z + c.step.z * c.step.t } end
    end
    game.move(c.body, at, c.face)
    if c.ball then game.move(c.ball, c.rest and c.rest.lap and c.rest.lap.at or e.pos, c.face) end
    watch(c)
    if c.focus then
        c.food = math.max(0, c.food - C.COST.focus * dt)
        if c.food <= 0 then C.focus(c, false) C.on(c.id, "too_hungry") end
    end
    if c.zoom then
        c.yaw = U.yaw(c.zoom.dir.x, c.zoom.dir.z)
        if not c.mouse then grab(c, 2) end
        if now > c.swept then c.swept = now + 0.08 if H.push({ x = c.pos.x, y = c.pos.y + 0.4, z = c.pos.z }, c.zoom.dir, 2) then C.on(c.id, "push") end end
        if now > c.zoom.till then c.zoom = nil end
    end
    if c.leap then if grab(c, 1.55) or now > c.leap then c.leap = nil end end
    if c.doing then
        if moving and now - c.doing.since > 0.4 then c.doing.stop() else c.doing.each(dt) end
        return
    end
    if c.rest then
        local r = c.rest
        if r.lap then local at = M.lap_at() if at then if U.dist(at, e.pos) > 0.05 then game.move(p, at) end else return C.rise(c) end end
        if moving and now - r.since > 0.6 then return C.rise(c) end
        if not r.lap then
            if not r.down and now - r.since > 0.35 then r.down = true curl(c, "rest") end
            if not r.curled and now - r.since > 4 then r.curled = true curl(c, "nap") end
            if r.curled and not r.shut and now - r.since > 4.5 then r.shut = true game.set_model(c.ball, "rest_shut") end
        end
        c.health = math.min(100, c.health + dt * ((r.lap or c.sun) and 3 or r.key and 2 or 1))
        return
    end
    -- Creeping: hold the right mouse button
    c.creep = game.held(p, "secondary") and not c.stay
    if c.creep ~= c.was_creep then
        c.was_creep = c.creep
        if c.creep then game.movement_effect(p, "creep", { speed = 0.5 }) else game.end_movement_effect(p, "creep") c.clip = nil game.play(c.body, nil) end
    end
    if now >= c.till and m.on_ground then
        local want = c.creep and (c.speed > 0.4 and "sneak" or "crouch") or nil
        if not want and not moving and c.speed < 0.3 then
            c.idle = c.idle or now
            if now - c.idle > 7 then want = (math.floor((now - c.idle) / 7) % 3 == 2) and "groom" or "sit" end
        else c.idle = nil end
        if want ~= c.clip then c.clip = want if want == "groom" then C.wash(c) else game.play(c.body, want, { fade = 0.2 }) end end
        if want ~= "groom" then body(c, nil) end
    elseif now >= c.till and c.clip and not m.on_ground then body(c, nil) c.clip = nil game.play(c.body, nil) end
    H.nudge(c.pos, m.velocity)
end

-- Four times a second: the slow things
function C.slow(p, c, dt, hour, napping)
    c.sun = C.in_sun(c.pos, hour)
    if not c.focus and not c.duel then c.food = math.max(0, c.food - dt * (napping and 0.06 or 0.08)) end
end

return C
