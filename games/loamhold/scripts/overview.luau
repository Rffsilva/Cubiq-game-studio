-- The view from above: at the map table in the town center the player looks
-- down on the town, chooses people and buildings, and gives orders.
-- world: none
--
-- The player is the camera: they hang in the air (nobody can see or hurt them
-- there), look down at a fixed slant, and the mouse is free. Everything the
-- mouse does comes with the "pointer" event.
--
-- Keys. While the mouse is free the game window sends only presses of the
-- engine's own sixteen controls: not whether a key is still down, and no
-- controls of our own. So W A S D have a control each, 1 to 9 too, and every
-- other key presses three at once: two of the numbers and then key0. How long
-- a key is held is told from its repeats. Where our own controls do arrive (the
-- editor, test players, a later engine), they are used instead.
-- (Tab finds idle villagers too, but the window of engine 0.7 keeps it to
-- itself, and takes no other key after it until Esc: the hints say the dot.)

local sound = require("sound")
local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")
local combat = require("combat")
local nodes = require("nodes")
local town = require("town")
local O = {}

local host = {}
function O.setup(h)
    host = h
end

local views = {} -- player -> view
local B, U = town.B, town.U
local FOV, PITCH = 70, -55
local TAN = math.tan(math.rad(FOV / 2)) -- half the screen's width, one metre away
local UP = { 15, 20, 26, 33, 41, 50 } -- heights the wheel goes through
local EDGE = 0.006 -- this close to the screen's edge (of its width or height) the mouse pushes the view
local TURN_TIME = 0.3
local TAPS = 0.21 -- seconds: presses of one key closer than this are taps, not the first repeat
local CONFIRM = 2 -- seconds a key must have been quiet to say yes: longer than any keyboard waits to repeat
local GREEN, AMBER, RED = "#8CFF6A", "#FFD95E", "#FF5A4A"

---------------------------------------------------------------- keys

local PAN = { -- control -> name, keys, how far forward and right
    primary = { "ahead", { "W", "Up" }, 1, 0 },
    secondary = { "back", { "S", "Down" }, -1, 0 },
    drop = { "left", { "A", "Left" }, 0, -1 },
    inventory = { "right", { "D", "Right" }, 0, 1 },
}
local HOTKEYS = { "Z", "X", "C", "V", "B", "N", "M", "J", "K", "L" } -- of the slots in the panel
local OTHER = {
    { "cancel", { "Escape" } }, { "turn_left", { "Q" } }, { "turn_right", { "R" } }, { "look", { "Space" } }, { "home", { "H" } }, { "idle", { "Period", "Tab" } },
    { "soldiers", { "F" } }, { "workers", { "G" } }, { "raze", { "Delete", "Backspace" } }, { "help", { "F1" } },
}
for i, key in HOTKEYS do
    table.insert(OTHER, { "slot" .. i, { key } })
end

local KEYS = { forward = false, back = false, left = false, right = false, jump = false, run = false, menu = false, interact = "E", own_menu = true, key0 = {}, controls = { dev = "F3" } }
local CODE = {} -- two numbers (tens and ones) -> what the key does
local MOVES = {}
for control, m in PAN do
    KEYS[control] = m[2]
    KEYS.controls["town_" .. m[1]] = m[2]
    MOVES[m[1]] = { m[3], m[4] }
end
for i = 1, 9 do
    KEYS["key" .. i] = { tostring(i) }
    KEYS.controls["town_g" .. i] = tostring(i)
end
do
    local a, b = 1, 1
    for _, o in OTHER do
        b += 1
        if b > 9 then
            a += 1
            b = a + 1
        end
        CODE[a * 10 + b] = o[1]
        KEYS.controls["town_" .. o[1]] = o[2]
        for _, key in o[2] do
            table.insert(KEYS["key" .. a], key)
            table.insert(KEYS["key" .. b], key)
            table.insert(KEYS.key0, key)
        end
    end
end

function O.on(p)
    return views[p] ~= nil
end
town.above = O.on

-- Where the player stood at the table (what a save should remember).
function O.from(p)
    return views[p] and views[p].from
end

local function say(p, text, seconds)
    host.note(p, text, seconds or 3)
end

local function no(p, text)
    say(p, text, 3)
    sound.to(p, "ui_error", 0.12)
end

---------------------------------------------------------------- the camera

-- Which way the view looks, its right and its up.
local function basis(yaw)
    local y, t = math.rad(yaw), math.rad(PITCH)
    local c, s = math.cos(y), math.sin(y)
    return { x = c * math.cos(t), y = math.sin(t), z = s * math.cos(t) }, { x = -s, y = 0, z = c }, { x = -c * math.sin(t), y = math.cos(t), z = -s * math.sin(t) }
end

-- The place on the ground in the middle of the view.
local function focus(v)
    local e = game.entity(v.p)
    local k = (v.level - e.pos.y - v.eye) / v.f.y
    return { x = e.pos.x + v.f.x * k, y = v.level, z = e.pos.z + v.f.z * k }
end

local function eye_over(v, at)
    local k = UP[v.up] / v.f.y
    return { x = at.x + v.f.x * k, y = v.level + UP[v.up], z = at.z + v.f.z * k }
end

local function camera(v)
    game.set_camera({ view = "first", fov = FOV, pitch = PITCH, yaw = v.yaw, at = v.at }, v.p)
end

local function motion(v, x, y, z)
    if not v.vel or math.abs(v.vel.x - x) + math.abs(v.vel.y - y) + math.abs(v.vel.z - z) > 1e-3 then
        v.vel = { x = x, y = y, z = z }
        game.set_motion(v.p, { mode = "fly", speed = 0.01, velocity = v.vel, drag = 0 })
    end
end

-- Straight to another place. The camera is held there by itself while the
-- player's body follows, so that both change in the same picture.
local function jump(v, at)
    v.vx, v.vz = 0, 0
    motion(v, 0, 0, 0)
    v.at = eye_over(v, at)
    v.held_till = game.time() + 0.2
    camera(v)
    game.move(v.p, { x = v.at.x, y = v.at.y - v.eye, z = v.at.z })
end

-- Is this place on the screen? Its place there, 0 to 1 from the left and the
-- top. `from` is where the camera is. The screen's shape is learned from the
-- pointer (v.tv: half its height, one metre away), so this fits every window.
local function project(v, from, x, y, z)
    local dx, dy, dz = x - from.x, y - from.y, z - from.z
    local f, r, u = v.f, v.r, v.u
    local far = dx * f.x + dy * f.y + dz * f.z
    if far < 0.5 then
        return nil
    end
    return 0.5 + (dx * r.x + dz * r.z) / (far * 2 * TAN), 0.5 - (dx * u.x + dy * u.y + dz * u.z) / (far * 2 * v.tv)
end

local function learn_shape(v, at)
    local d, f, r, u = at.dir, v.f, v.r, v.u
    local far = d.x * f.x + d.y * f.y + d.z * f.z
    if far < 0.1 or math.abs(at.y - 0.5) < 0.05 then
        return
    end
    local across = (d.x * r.x + d.z * r.z) / far
    local tv = (d.x * u.x + d.y * u.y + d.z * u.z) / far / (1 - 2 * at.y)
    -- (only if the ray fits the view as it is now, not half way through a turn)
    if math.abs(across - (at.x * 2 - 1) * TAN) < 0.03 and tv > TAN / 4 and tv < TAN * 2 then
        v.tv = tv
    end
end

-- Where someone is on the screen: left, top, right, bottom.
local function on_screen(v, from, e)
    local x, foot = project(v, from, e.pos.x, e.pos.y, e.pos.z)
    local _, top = project(v, from, e.pos.x, e.pos.y + 1.8, e.pos.z)
    if not x or not top then
        return nil
    end
    local half = (foot - top) * 0.2
    return x - half, top, x + half, foot
end

local function turn(v, way)
    if v.turning then
        return
    end
    v.turning = { from = v.yaw, to = v.yaw + 45 * way, at = focus(v), since = game.time(), up = game.entity(v.p).pos.y + v.eye }
    v.vx, v.vz = 0, 0
    motion(v, 0, 0, 0)
end

-- Was another key pressed since? (A moment ago: the presses of one key can
-- arrive a little mixed with the next one's.)
local function other_key(list, name, now)
    return list.latest ~= list[name] and now - list.latest.last > 0.1
end

-- Is this press only a held key repeating? The first repeat comes a quarter to
-- half a second after the press (`first`: the longest to expect), the others
-- soon after each other; two taps in a row come faster than the first repeat.
-- A keyboard repeats only the key pressed last: after another key it is a new
-- press. `list` remembers each key's last press.
function O.again(list, name, first)
    local now = game.time()
    local k = list[name]
    local gap = if k then now - k.last else 99
    local held = gap < first and (if k.held then gap < 0.3 else gap > TAPS and not other_key(list, name, now))
    list[name] = { last = now, held = held }
    list.latest = list[name]
    return held, gap
end

-- A direction key went down, or repeated.
local function push(v, name)
    local now = game.time()
    local k = v.keys[name]
    local gap = if k then now - k.last else 99
    if gap < 0.2 and k.gap and k.gap > 0.2 and k.gap < 1.2 then
        v.wait = math.clamp(k.gap + 0.1, 0.3, 1.1) -- how long this keyboard waits before it repeats
    end
    local held = k and now < k.till
    -- (the game hears a key at most every tenth of a second, some repeats only every fifth)
    local till = now + (if held and gap < 0.4 then math.max(0.26, gap * 1.4) else v.wait)
    -- only the last key repeats: another one that was held goes on too, for a
    -- second (nobody tells when it is let go)
    for other, o in v.keys do
        if other ~= name and now < o.till then
            local a, b = MOVES[name], MOVES[other]
            if a[1] == -b[1] and a[2] == -b[2] then
                o.till = 0
            elseif o.sure then
                o.till = math.max(o.till, math.min(till, o.last + 1))
            end
        end
    end
    v.keys[name] = { last = now, gap = gap, till = till, sure = held and (k.sure or gap > TAPS) }
end

-- Which way the view is pushed: forward, right, and how hard.
local function pushed(v, now)
    local a, r, hard = 0, 0, 1
    local tapped = true
    for name, m in MOVES do
        local k = v.keys[name]
        if v.down[name] or (k and now < k.till) then
            a += m[1]
            r += m[2]
            tapped = tapped and not v.down[name] and not k.sure
        end
    end
    if a ~= 0 or r ~= 0 then
        return a, r, if tapped then 0.6 else 1
    end
    local at = v.ptr
    if not at then
        return 0, 0, 0
    end
    if v.mid and at.buttons.middle and now - v.ptr_at >= 0.25 then
        return 0, 0, 0 -- let go outside the window, maybe
    elseif v.mid and at.buttons.middle then
        -- pulled with the middle button: the further, the faster
        a, r = v.mid.y - at.y, (at.x - v.mid.x) * TAN / v.tv
        hard = math.min(1.6, math.max(0, math.sqrt(a * a + r * r) - 0.02) * 6)
    elseif not v.box and now - v.ptr_at < 0.25 and now > v.since + 0.6 then
        -- (the pointer speaks up every tick while the view moves; silent, it left the window)
        a = if at.y < EDGE then 1 elseif at.y > 1 - EDGE then -1 else 0
        r = if at.x < EDGE then -1 elseif at.x > 1 - EDGE then 1 else 0
    end
    return a, r, hard
end

local function ease(from, to, step)
    return if from < to then math.min(to, from + step) else math.max(to, from - step)
end

-- One tick of the view. Holding a key gives one steady speed: the player's own
-- machine then moves the view and nothing has to be corrected.
local function fly(v, now, dt)
    local e = game.entity(v.p)
    local turning = v.turning
    if turning then
        local k = math.min(1, (now - turning.since) / TURN_TIME)
        v.yaw = turning.from + (turning.to - turning.from) * k * k * (3 - 2 * k)
        v.f, v.r, v.u = basis(v.yaw)
        local far = (v.level - turning.up) / v.f.y
        v.at = { x = turning.at.x - v.f.x * far, y = turning.up, z = turning.at.z - v.f.z * far }
        if k >= 1 then
            v.yaw = (v.yaw + 180) % 360 - 180
            v.turning = nil
            v.held_till = now + 0.2
            game.move(v.p, { x = v.at.x, y = v.at.y - v.eye, z = v.at.z })
        end
        camera(v)
        return
    end
    if v.at then
        if now < v.held_till then
            return
        end
        v.at = nil
        camera(v)
    end
    local a, r, hard = pushed(v, now)
    local x, z = 0, 0
    if a ~= 0 or r ~= 0 then
        local flat = math.sqrt(v.f.x * v.f.x + v.f.z * v.f.z)
        local n = math.sqrt(a * a + r * r)
        local speed = (6 + 0.75 * UP[v.up]) * hard / n
        x = (v.f.x / flat * a + v.r.x * r) * speed
        z = (v.f.z / flat * a + v.r.z * r) * speed
    end
    -- not away from the town
    local at = focus(v)
    local ox, oz = at.x - v.home.x, at.z - v.home.z
    local out = math.sqrt(ox * ox + oz * oz)
    if out > v.reach then
        local away = (x * ox + z * oz) / out
        if away > 0 then
            x -= ox / out * away
            z -= oz / out * away
            v.vx, v.vz = x, z
        end
    end
    -- a short start and a shorter stop
    local dx, dz = x - v.vx, z - v.vz
    local d = math.sqrt(dx * dx + dz * dz)
    local step = (if x == 0 and z == 0 then 130 else 100) * dt
    if d <= step then
        v.vx, v.vz = x, z
    else
        v.vx += dx / d * step
        v.vz += dz / d * step
    end
    -- the height: the wheel moves along the line of sight; hills lift it slowly
    v.level = ease(v.level, v.want, 5 * dt)
    local err = v.level + UP[v.up] - v.eye - e.pos.y
    local vy = if math.abs(err) < 0.02 then 0 else math.clamp(err * 7, -40, 40)
    local zx, zz = 0, 0
    if v.zooming then
        zx, zz = v.f.x / v.f.y * vy, v.f.z / v.f.y * vy
        if vy == 0 then
            v.zooming = nil
        end
    end
    motion(v, v.vx + zx, vy, v.vz + zz)
end

-- The height the view keeps is that of the land it is over, but only when that
-- is really another height: not every bump, roof or tree.
local function land_level(v)
    local at = focus(v)
    local sum, n = 0, 0
    for _, q in { { 0, 0 }, { 9, 0 }, { -9, 0 }, { 0, 9 }, { 0, -9 } } do
        local y = game.ground(at.x + q[1], at.z + q[2])
        if y then
            sum += math.max(0, y)
            n += 1
        end
    end
    if n > 0 and math.abs(sum / n - v.want) > 4 then
        v.want = math.round(sum / n)
    end
    -- never into a mountain
    local e = game.entity(v.p)
    local under = game.ground(e.pos.x, e.pos.z)
    if under and under + 10 > v.want + UP[v.up] then
        v.want = math.round(under + 10 - UP[v.up])
    end
end

---------------------------------------------------------------- what is selected

local function wipe(list)
    for _, id in list do
        game.unmark(id)
    end
    table.clear(list)
end

local function well(u)
    local k = health.get(u.id) / u.def.hp
    return if k > 0.66 then GREEN elseif k > 0.33 then AMBER else RED
end

local function mark(v)
    wipe(v.marks)
    local look = {}
    for _, u in v.units do
        local color = well(u)
        table.insert(look, color)
        table.insert(v.marks, game.ring(u.id, 0.75, { color = color, size = 5, seconds = 0, player = v.p }))
    end
    v.health = table.concat(look)
    if v.build then
        local m = town.middle_of(v.build)
        local r = if v.build.len then v.build.len / 2 + 0.6 else B[v.build.kind].size * 0.74
        table.insert(v.marks, game.ring({ x = m.x, y = m.y + 0.3, z = m.z }, r, { color = GREEN, size = 6, seconds = 0, player = v.p }))
        local rally = v.build.rally
        if rally then
            local q = { x = rally.pos.x, y = rally.pos.y + 0.2, z = rally.pos.z }
            table.insert(v.marks, game.ring(q, 0.9, { color = AMBER, size = 5, seconds = 0, player = v.p }))
            table.insert(v.marks, game.beam({ x = m.x, y = m.y + 0.3, z = m.z }, q, { color = "#FFD95E90", size = 2, seconds = 0, player = v.p }))
        end
    end
end

local function select(v, units, build)
    v.units, v.build = units or {}, build
    v.place, v.corner, v.sure = nil, nil, nil
    wipe(v.ghost)
    mark(v)
    O.show(v)
end

-- Put people to those chosen (Shift): the ones there already leave if `toggle`.
local function add(v, units, toggle)
    local out = table.clone(v.units)
    for _, u in units do
        local i = table.find(out, u)
        if not i then
            table.insert(out, u)
        elseif toggle then
            table.remove(out, i)
        end
    end
    select(v, out)
end

local function chosen(v, soldier)
    local out = {}
    for _, u in v.units do
        if (u.def.soldier or false) == soldier and v.t.by_id[u.id] then
            table.insert(out, u)
        end
    end
    return out
end

local function pick_all(v, fn)
    local out = {}
    for _, u in v.t.units do
        if fn(u) then
            table.insert(out, u)
        end
    end
    return out
end

local DOING = { idle = "waiting", move = "walking", farm = "farming", build = "building", attack = "fighting", follow = "guarding you" }

local function doing(u)
    return if u.job.type == "gather" then "gathering " .. u.job.res else DOING[u.job.type]
end

---------------------------------------------------------------- the panel

-- The slots under the town, by what is selected: { id, icon, tip, cost, dim, on }
local function actions(v)
    local t, out = v.t, {}
    local b = v.build
    if b then
        local def = B[b.kind]
        for _, kind in def.trains or {} do
            local u = U[kind]
            table.insert(out, { do_ = "train", arg = kind, icon = u.icon, tip = "Hire a " .. string.lower(u.name) .. "\n" .. town.cost_text(u.cost), dim = not b.done or not town.can_pay(t, u.cost) })
        end
        if b.kind == "center" then
            table.insert(out, { do_ = "deposit", icon = "t_gift", tip = "Give the town what you carry\nLogs, stone, gold, wheat, berries, meat" })
            for _, res in town.KINDS do
                local o = town.OUT[res]
                table.insert(out, { do_ = "withdraw", arg = res, icon = o[1], count = o[2], tip = "Take " .. o[2] .. " " .. host.label(o[1]) .. " for yourself\n" .. o[3] .. " " .. res, dim = t.stock[res] < o[3] })
            end
        else
            table.insert(out, { do_ = "raze", icon = "t_raze", tip = if b.prog == 0 then "Call it off (Delete)\nYou get the cost back" else "Tear it down (Delete)\nClick twice, or press Delete twice with a pause" })
        end
    elseif #v.units > 0 and #chosen(v, false) == 0 then
        table.insert(out, { do_ = "guard", icon = "t_follow", tip = "Guard me\nThey come with you when you leave the table" })
        table.insert(out, { do_ = "stop", icon = "t_stop", tip = "Stay here" })
    else
        for _, kind in town.BUILD do
            local def = B[kind]
            table.insert(out, { do_ = "place", arg = kind, icon = def.icon, tip = def.name .. ": " .. town.cost_text(def.cost) .. (if kind == "wall" then " a metre" else "") .. "\n" .. def.about, dim = not town.can_pay(t, def.cost), on = v.place == kind })
        end
        if #v.units > 0 then
            table.insert(out, { do_ = "stop", icon = "t_stop", tip = "Stop and wait" })
        end
    end
    return out
end

-- What would help the town most now.
local function next_step(t)
    local have, soldiers, busy, wall = {}, 0, 0, false
    for _, b in t.builds do
        have[b.kind] = true
    end
    for _, u in t.units do
        soldiers += if u.def.soldier then 1 else 0
        busy += if u.job.type ~= "idle" then 1 else 0
    end
    if busy == 0 and #t.units > 0 then
        return "Pull a box over your villagers, then right click a tree, a bush or a rock"
    elseif town.heads(t) >= town.homes(t) then
        return "No room for more people: build houses"
    elseif #t.units < 6 and t.stock.food >= 50 then
        return "Click the town center to hire more villagers"
    elseif not have.farm then
        return "Berries run out: build farms"
    elseif not have.barracks and not have.range then
        return "Raiders come at night: build a barracks"
    elseif soldiers == 0 then
        return "Click the barracks to train war villagers"
    elseif not have.wall then
        return "Walls keep raiders out. Put gates in them for your people"
    end
    return "Pull a box over people to choose them. Right click: send them"
end

local function info(v)
    local t = v.t
    if v.place == "wall" then
        return "Stone wall", v.why or (if v.corner then v.long .. " m, " .. v.long * 3 .. " stone. Click where it ends. Right click: done" else "Press where it starts and pull to where it ends")
    elseif v.place then
        return B[v.place].name, v.why or "Click where it goes. Shift: more than one. Right click: cancel"
    end
    local b = v.build
    if b then
        local def = B[b.kind]
        local line
        if not b.done then
            line = if b.prog == 0 then "Waiting for a builder" else "Being built: " .. math.floor(b.prog * 100) .. "%"
        elseif b.queue[1] then
            line = "Training: " .. string.lower(U[b.queue[1]].name) .. ", " .. math.ceil(b.left) .. " s" .. (if #b.queue > 1 then " (" .. #b.queue - 1 .. " more waiting)" else "")
        elseif def.trains then
            line = "Right click the ground: where new people go"
        elseif b.kind == "farm" then
            local n = 0
            for _, u in t.units do
                n += if u.job.type == "farm" and u.job.b == b then 1 else 0
            end
            line = n .. " of 2 farmers. Select a villager, right click here"
        else
            line = def.about
        end
        return def.name .. "   " .. math.ceil(b.hp) .. " / " .. b.max, line
    elseif #v.units == 1 then
        local u = v.units[1]
        return u.def.name .. "   " .. math.ceil(health.get(u.id)) .. " / " .. u.def.hp, "Is " .. doing(u) .. (if u.carry and u.carry.n > 0 then ", carries " .. u.carry.n .. " " .. u.carry.res else "")
    elseif #v.units > 1 then
        local n = {}
        for _, u in v.units do
            n[u.kind] = (n[u.kind] or 0) + 1
        end
        local parts = {}
        for _, kind in { "villager", "warrior", "archer" } do
            if n[kind] then
                table.insert(parts, n[kind] .. " " .. (if n[kind] == 1 then string.lower(U[kind].name) else U[kind].plural))
            end
        end
        return table.concat(parts, ", "), "Right click: send them there, to work, to build or to fight"
    end
    return "Your town", next_step(t)
end

function O.show(v)
    local p, t = v.p, v.t
    for _, k in town.KINDS do
        game.ui_set(p, "t_" .. k, tostring(math.floor(t.stock[k])))
    end
    local idle, soldiers = 0, 0
    for _, u in t.units do
        if u.def.soldier then
            soldiers += 1
        elseif u.job.type == "idle" then
            idle += 1
        end
    end
    local homes = town.homes(t)
    game.ui_set(p, "t_pop", #t.units .. " / " .. homes)
    game.ui_set(p, "t_idle", if idle > 0 then idle .. " idle: press . (dot)" else nil)
    game.ui_set(p, "t_night", host.clock())
    local groups = {}
    for i = 1, 9 do
        local n = 0
        for _, u in t.groups and t.groups[i] or {} do
            n += if t.by_id[u.id] then 1 else 0
        end
        if n > 0 then
            table.insert(groups, i .. ": " .. n)
        end
    end
    game.ui_set(p, "t_groups", if #groups > 0 then "Groups  " .. table.concat(groups, "   ") else nil)
    local title, line = info(v)
    game.ui_set(p, "t_title", title)
    game.ui_set(p, "t_line", line)
    v.acts = actions(v)
    for i = 1, 10 do
        local a = v.acts[i]
        game.ui_set(p, "ta" .. i, if a then { icon = "i_" .. a.icon, tip = a.tip, dim = a.dim or nil, on = a.on or nil, count = a.count } else nil)
        game.ui_set(p, "tk" .. i, if a then HOTKEYS[i] else nil)
    end
end

---------------------------------------------------------------- going up and coming down

local function help(v, on)
    v.help = on
    game.ui_set(v.p, "t_help", on or nil)
end

function O.open(p, t)
    if views[p] or not t or t.loading or not t.builds[1].done then
        return false
    end
    local e = game.entity(p)
    local m = town.middle_of(t.builds[1])
    local aim, eye = game.aim(p)
    local yaw = if aim and math.abs(aim.x) + math.abs(aim.z) > 0.05 then math.round(math.deg(math.atan2(aim.z, aim.x)) / 45) * 45 else 0
    local v = {
        p = p, t = t, from = { x = e.pos.x, y = e.pos.y, z = e.pos.z }, since = game.time(), units = {}, marks = {}, ghost = {}, lines = {},
        home = m, up = 3, yaw = yaw, level = m.y, want = m.y, eye = if eye then eye.y - e.pos.y else 1.62, tv = TAN * 9 / 16, vx = 0, vz = 0,
        keys = {}, down = {}, presses = {}, did = {}, wait = 0.55, long = 1,
    }
    v.f, v.r, v.u = basis(yaw)
    v.reach = 80
    for _, b in t.builds do
        v.reach = math.max(v.reach, kit.dist(town.middle_of(b), m) + 50)
    end
    views[p] = v
    combat.buff(p, "above", 1e6, { hidden = true, immune = true })
    combat.soften(p, 1e6) -- coming down with the wheel is no fall
    game.set_prop(p, "above", true)
    game.set_keys(KEYS, p)
    game.set_pointer({ free = true, events = true }, p)
    game.block_cursor(p, nil)
    require("aim").off(p)
    game.hold(p, nil)
    jump(v, m)
    game.ui(p, "town")
    help(v, not saves.data(p, "town_keys"))
    saves.set_data(p, "town_keys", 1)
    sound.to(p, "ui_click", 0.1)
    O.show(v)
    return true
end

-- The view is gone, and what was drawn for it.
function O.forget(p)
    local v = views[p]
    if v then
        wipe(v.marks)
        wipe(v.ghost)
        wipe(v.lines)
        views[p] = nil
    end
end

function O.close(p)
    local v = views[p]
    if not v then
        return
    end
    O.forget(p)
    if game.entity(p) then
        combat.of(p).soft = 0
        combat.soften(p, 2)
        game.set_motion(p, nil)
        game.move(p, { x = v.from.x, y = v.from.y + 0.05, z = v.from.z })
        game.set_prop(p, "above", nil)
        combat.unbuff(p, "above")
        game.set_camera(nil, p)
        game.set_pointer(nil, p)
    end
end

game.every(0.25, function()
    for _, v in views do
        -- who comes to fight, easy to see in the dark
        local n = 0
        for kind in combat.FOES do
            for _, id in if kind == "dummy" then {} else game.entities(kind) do
                local e = game.entity(id)
                local me = game.entity(v.p)
                if e and me and n < 40 and kit.dist(e.pos, me.pos) < 90 and e.pos.y > (nodes.ground(e.pos.x, e.pos.z) or 0) - 2 then
                    n += 1
                    game.ring(id, 0.9, { color = "#FF4A3A", size = 5, seconds = 0.3, player = v.p })
                end
            end
        end
        if not v.turning and not v.at then
            land_level(v)
        end
        -- who was lost is not selected any more
        local left = {}
        for _, u in v.units do
            if v.t.by_id[u.id] then
                table.insert(left, u)
            end
        end
        if #left ~= #v.units or (v.build and v.build.gone) then
            select(v, left, if v.build and v.build.gone then nil else v.build)
        else
            local look = {}
            for _, u in v.units do
                table.insert(look, well(u))
            end
            if table.concat(look) ~= v.health then
                mark(v)
            end
            O.show(v)
        end
    end
end)

---------------------------------------------------------------- pointing

-- How far a point is from a ray, and how far along.
local function off(eye, aim, q)
    local dx, dy, dz = q.x - eye.x, q.y - eye.y, q.z - eye.z
    local along = dx * aim.x + dy * aim.y + dz * aim.z
    if along < 1 then
        return math.huge, along
    end
    return math.sqrt(math.max(0, dx * dx + dy * dy + dz * dz - along * along)), along
end

-- What is under the pointer: { unit, foe, build, node, pos }
local function point(v, aim, eye)
    local out = {}
    local hit = game.raycast(eye, aim, 220)
    local far = if hit then hit.distance else 220
    local best = math.huge
    for _, u in v.t.units do
        local e = game.entity(u.id)
        if e then
            local d, along = off(eye, aim, { x = e.pos.x, y = e.pos.y + 0.9, z = e.pos.z })
            if d < math.max(0.9, along * 0.028) and along < far + 4 and d < best then
                best, out.unit = d, u
            end
        end
    end
    for kind in combat.FOES do
        for _, id in game.entities(kind) do
            local e = game.entity(id)
            if e then
                local d, along = off(eye, aim, { x = e.pos.x, y = e.pos.y + 0.8, z = e.pos.z })
                if d < math.max(1, along * 0.03) and along < far + 4 and d < best then
                    best, out.foe, out.unit = d, id, nil
                end
            end
        end
    end
    if not hit then
        return out
    end
    local q = hit.point
    out.pos = { x = q.x, y = q.y, z = q.z }
    local ix, iz = q.x + aim.x * 0.3, q.z + aim.z * 0.3
    out.build = town.building_at(ix, iz) or town.building_at(q.x, q.z)
    if not out.build then
        for _, s in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
            local b = town.building_at(q.x + s[1], q.z + s[2])
            if b and q.y > b.y + 2 then -- the edge of a roof
                out.build = b
            end
        end
    end
    if not out.build then
        out.node = nodes.at(q.x, q.y - 0.4, q.z)
        if not out.node and (string.find(hit.material, "lea") or string.find(hit.material, "bark") or string.find(hit.material, "wood")) then
            out.node = nodes.tree(ix, q.y, iz)
            if out.node then
                out.pos = { x = out.node.x, y = out.node.y, z = out.node.z }
            end
        end
        if not out.node then
            out.pos.y = nodes.ground(q.x, q.z) or q.y
        end
    end
    return out
end

local function ping(v, pos, color)
    game.ring({ x = pos.x, y = pos.y + 0.25, z = pos.z }, 1.8, { color = color, size = 7, to_radius = 0.3, seconds = 0.5, player = v.p })
end

-- The ground the pointer is over, through trees and roofs (for putting things down).
local function spot(at)
    local q = at.point
    if not q or at.dir.y > -0.1 then
        return nil
    end
    local over = town.building_at(q.x, q.z)
    if over and over.kind == "wall" then
        return { x = q.x, y = over.y, z = q.z } -- a gate goes in it
    end
    local y = q.y
    for _ = 1, 3 do
        local k = (y - at.from.y) / at.dir.y
        q = { x = at.from.x + at.dir.x * k, y = y, z = at.from.z + at.dir.z * k }
        y = nodes.ground(q.x, q.z) or y
    end
    return { x = q.x, y = y, z = q.z }
end

-- The edges of a block of air, green or red.
local function frame(v, q, color)
    local x0, z0, x1, z1, y, top = q[1], q[2], q[3], q[4], q[5] + 0.1, q[5] + q[6]
    local c = { { x0, z0 }, { x1, z0 }, { x1, z1 }, { x0, z1 } }
    for i = 1, 4 do
        local a, b = c[i], c[i % 4 + 1]
        table.insert(v.ghost, game.beam({ x = a[1], y = y, z = a[2] }, { x = b[1], y = y, z = b[2] }, { color = color, size = 5, seconds = 0, player = v.p }))
        table.insert(v.ghost, game.beam({ x = a[1], y = top, z = a[2] }, { x = b[1], y = top, z = b[2] }, { color = color .. "A0", size = 2, seconds = 0, player = v.p }))
        table.insert(v.ghost, game.beam({ x = a[1], y = y, z = a[2] }, { x = a[1], y = top, z = a[2] }, { color = color .. "A0", size = 2, seconds = 0, player = v.p }))
    end
end

-- What would stand under the pointer, and whether it may.
local function preview(v)
    local at = v.ptr
    if not v.place or not at or at.on_screen then
        if #v.ghost > 0 then
            wipe(v.ghost)
            v.cell = nil
        end
        return
    end
    local now = game.time()
    if now < (v.drawn or 0) + 0.06 then
        return
    end
    local pos = spot(at)
    if not pos then
        return
    end
    local cell = v.place .. math.floor(pos.x * 2) .. "," .. math.floor(pos.z * 2)
    if cell == v.cell and now < v.drawn + 0.5 then
        return
    end
    v.cell, v.drawn = cell, now
    wipe(v.ghost)
    local why
    if v.place == "wall" then
        local runs
        runs, v.long, why = town.wall_outline(v.t, v.corner or pos, pos)
        if v.corner and kit.dist(v.corner, pos) < 1.5 then
            why = nil -- where the last piece ended
        end
        for i, q in runs do
            if i <= 9 then
                frame(v, q, if why then RED else GREEN)
            end
        end
    else
        local q
        q, why = town.outline(v.t, v.place, pos)
        frame(v, q, if why then RED else GREEN)
    end
    if why ~= v.why or v.corner then
        v.why = why
        O.show(v)
    end
end

-- The box pulled with the left button: four lines, hung in the
-- air far behind the town so that they lie flat on the screen.
local function draw_box(v)
    wipe(v.lines)
    local at, a = v.ptr, v.press
    if not v.box or not at or not a then
        return
    end
    local far = 60
    local function corner(x, y)
        local r, u = (x * 2 - 1) * TAN * far, (1 - y * 2) * v.tv * far
        return { x = at.from.x + v.f.x * far + v.r.x * r + v.u.x * u, y = at.from.y + v.f.y * far + v.u.y * u, z = at.from.z + v.f.z * far + v.r.z * r + v.u.z * u }
    end
    local x0, x1, y0, y1 = math.min(a.x, at.x), math.max(a.x, at.x), math.min(a.y, at.y), math.max(a.y, at.y)
    local function line(ax, ay, bx, by, color, size)
        table.insert(v.lines, game.beam(corner(ax, ay), corner(bx, by), { color = color, size = size, seconds = 0, player = v.p }))
    end
    line(x0, y0, x1, y0, "#D8FFC8", 2)
    line(x0, y1, x1, y1, "#D8FFC8", 2)
    line(x0, y0, x0, y1, "#D8FFC8", 2)
    line(x1, y0, x1, y1, "#D8FFC8", 2)
end

---------------------------------------------------------------- clicks

local function put(v, at)
    local t, kind, pos = v.t, v.place, spot(at)
    if not pos then
        return
    end
    local who = chosen(v, false)
    if kind == "wall" then
        if not v.corner then
            v.corner, v.cell = pos, nil
            return
        end
        local b, why = town.wall(t, v.corner, pos, who)
        if not b then
            no(v.p, why)
            return
        end
        v.corner = pos -- the next piece goes on from here
    else
        local b, why = town.build(t, kind, pos, who)
        if not b then
            no(v.p, why)
            return
        end
        if not at.shift then
            v.place = nil
            wipe(v.ghost)
        end
    end
    v.cell, v.why = nil, nil
    ping(v, pos, GREEN)
    sound.to(v.p, "build", 0.2)
    O.show(v)
end

local function drop_place(v)
    v.place, v.corner, v.why, v.cell = nil, nil, nil, nil
    wipe(v.ghost)
    O.show(v)
end

-- Everyone like someone, as far as the screen shows.
local function alike(v, from, kind)
    return pick_all(v, function(u)
        local e = u.kind == kind and game.entity(u.id)
        if not e then
            return false
        end
        local x0, y0, x1, y1 = on_screen(v, from, e)
        return x0 and x1 > 0 and x0 < 1 and y1 > 0 and y0 < 1
    end)
end

local function left_click(v, at)
    local hit = point(v, at.dir, at.from)
    local now = game.time()
    if hit.unit then
        local twice = v.last == hit.unit and now < v.last_at + 0.45
        local who = if twice then alike(v, at.from, hit.unit.kind) else { hit.unit }
        if at.shift then
            add(v, who, not twice)
        else
            select(v, who)
        end
        v.last, v.last_at = hit.unit, now
        sound.to(v.p, "ui_click", 0.08)
    elseif at.shift then
        return -- a miss does not lose the group
    elseif hit.build and hit.build.t == v.t then
        select(v, {}, hit.build)
        sound.to(v.p, "ui_click", 0.08)
    else
        select(v, {})
    end
end

-- Everyone the box touches. Soldiers and villagers together: the soldiers.
local function box_select(v, a, at)
    local x0, x1, y0, y1 = math.min(a.x, at.x), math.max(a.x, at.x), math.min(a.y, at.y), math.max(a.y, at.y)
    local soldiers = {}
    local all = pick_all(v, function(u)
        local e = game.entity(u.id)
        if not e then
            return false
        end
        local ax, ay, bx, by = on_screen(v, at.from, e)
        local inside = ax and bx >= x0 and ax <= x1 and by >= y0 and ay <= y1
        if inside and u.def.soldier then
            table.insert(soldiers, u)
        end
        return inside
    end)
    local who = if #soldiers > 0 then soldiers else all
    if at.shift then
        add(v, who)
    else
        select(v, who)
    end
    if #who > 0 then
        sound.to(v.p, "ui_click", 0.08)
    end
end

-- Send people to a place, in rows.
local function march(v, who, pos)
    local cx, cz, n, places = 0, 0, 0, {}
    for _, u in who do
        local e = game.entity(u.id)
        if e then
            cx, cz, n = cx + e.pos.x, cz + e.pos.z, n + 1
            table.insert(places, { u = u, x = e.pos.x, z = e.pos.z })
        end
    end
    if n == 0 then
        return
    end
    local dx, dz = pos.x - cx / n, pos.z - cz / n
    local d = math.sqrt(dx * dx + dz * dz)
    if d < 0.5 then
        dx, dz, d = 1, 0, 1
    end
    dx, dz = dx / d, dz / d
    -- those who fight hand to hand in front, then villagers, archers last; the
    -- nearest first within that
    local RANK = { warrior = 1, villager = 2, archer = 3 }
    table.sort(places, function(a, b)
        local ra, rb = RANK[a.u.kind], RANK[b.u.kind]
        if ra ~= rb then
            return ra < rb
        end
        return a.x * dx + a.z * dz > b.x * dx + b.z * dz
    end)
    local slots = if n == 1 then { pos } else town.formation(pos, n, dx, dz)
    local wide = math.ceil(math.sqrt(n * 1.7))
    for from = 1, n, wide do
        -- in each row from left to right, so that nobody crosses
        local row = {}
        for i = from, math.min(n, from + wide - 1) do
            table.insert(row, places[i])
        end
        table.sort(row, function(a, b)
            return a.z * dx - a.x * dz < b.z * dx - b.x * dz
        end)
        for i, q in row do
            town.order(v.t, q.u, { type = "move", pos = slots[from + i - 1], now = true })
        end
    end
end

local function right_click(v, ptr)
    if v.place then
        drop_place(v)
        return
    end
    local t = v.t
    local at = point(v, ptr.dir, ptr.from)
    if not at.pos and not at.foe then
        return
    end
    local b = v.build
    if b and B[b.kind].trains then
        if at.build == b then
            b.rally = nil
        else
            b.rally = { pos = at.pos, node = at.node }
            ping(v, at.pos, AMBER)
        end
        mark(v)
        sound.to(v.p, "ui_click", 0.08)
        return
    end
    local who = v.units
    if #who == 0 then
        -- nobody chosen: the nearest villager with nothing to do goes
        local best, u0
        for _, u in t.units do
            local e = u.job.type == "idle" and not u.def.soldier and game.entity(u.id)
            if e and at.pos then
                local d = kit.dist(e.pos, at.pos)
                if not best or d < best then
                    best, u0 = d, u
                end
            end
        end
        if not u0 then
            no(v.p, "Nobody is idle: choose a villager first")
            return
        end
        who = { u0 }
    end
    local color = "#FFFFFF"
    local farmers = 0
    if at.build and at.build.kind == "farm" then
        for _, u in t.units do
            if u.job.type == "farm" and u.job.b == at.build and not table.find(who, u) then
                farmers += 1
            end
        end
    end
    if at.foe then
        local e = game.entity(at.foe)
        at.pos = at.pos or (e and e.pos)
    end
    local walkers = {}
    for _, u in who do
        if at.foe then
            if u.def.soldier then
                color = RED
                town.order(t, u, { type = "attack", id = at.foe })
            end
        elseif not u.def.soldier and at.node then
            color = town.TINT[at.node.res]
            town.order(t, u, { type = "gather", res = at.node.res, node = at.node })
        elseif not u.def.soldier and at.build and (not at.build.done or at.build.hp < at.build.max) then
            color = "#8CC8FF"
            town.order(t, u, { type = "build", b = at.build })
        elseif not u.def.soldier and at.build and at.build.kind == "farm" then
            if farmers < 2 then
                farmers += 1
                color = town.TINT.food
                town.order(t, u, { type = "farm", b = at.build })
            else
                no(v.p, "This farm has its 2 farmers")
            end
        else
            table.insert(walkers, u)
        end
    end
    if #walkers > 0 then
        march(v, walkers, if at.build then town.edge_of(at.build, at.pos) else at.pos)
    end
    if at.pos then
        ping(v, at.pos, color)
    end
    sound.to(v.p, "ui_click", 0.08)
    O.show(v)
end

-- Take the chosen building down: at the second time of asking. `sure`: this
-- can not be a held key repeating.
local function raze(v, sure)
    local b = v.build
    if not b then
        return
    end
    local now = game.time()
    if b.prog > 0 and b.kind ~= "center" and not (sure and v.sure and now < v.sure + 8) then
        v.sure = now
        say(v.p, "Tear down the " .. string.lower(B[b.kind].name) .. "? Click it again, or wait " .. CONFIRM .. " seconds and press the key again", 6)
        return
    end
    local why = town.raze(v.t, b)
    if why then
        no(v.p, why)
    else
        select(v, {})
    end
end

-- A slot of the panel, clicked or by its key.
local function use(v, a, sure)
    local p, why = v.p, nil
    if a.do_ == "place" then
        why = town.lacks(v.t, B[a.arg].cost)
        if not why then
            v.place, v.corner, v.cell, v.why = a.arg, nil, nil, nil
        end
    elseif a.do_ == "train" then
        why = town.train(v.t, v.build, a.arg)
    elseif a.do_ == "deposit" then
        say(p, town.deposit(v.t))
    elseif a.do_ == "withdraw" then
        why = town.withdraw(v.t, a.arg)
    elseif a.do_ == "raze" then
        raze(v, sure)
    elseif a.do_ == "guard" then
        for _, u in v.units do
            town.order(v.t, u, { type = "follow", who = p })
        end
        say(p, "They will come with you")
    elseif a.do_ == "stop" then
        for _, u in v.units do
            town.order(v.t, u, { type = "idle" })
        end
    end
    if why then
        no(p, why)
    else
        sound.to(p, "ui_click", 0.1)
    end
    O.show(v)
end

-- The panel's slots and buttons.
function O.click(p, id)
    local v = views[p]
    if not v then
        return false
    end
    if id == "close" then
        host.close(p)
    elseif id == "t_keys" or id == "t_ok" then
        help(v, not v.help)
    else
        local a = v.acts and v.acts[tonumber(string.match(id, "^ta(%d+)$") or "") or 0]
        if a then
            use(v, a, true)
        end
    end
    return true
end

---------------------------------------------------------------- the mouse

game.on("pointer", function(p, at)
    local v = views[p]
    if not v then
        return
    end
    v.ptr, v.ptr_at = at, game.time()
    learn_shape(v, at)
    if at.phase == "press" then
        if at.on_screen then
            return -- the panel's
        elseif at.button == "left" then
            v.press = { x = at.x, y = at.y }
            if v.place == "wall" and not v.corner then
                put(v, at)
                v.pulling = v.corner
            end
        elseif at.button == "right" then
            right_click(v, at)
        elseif at.button == "middle" then
            v.mid = { x = at.x, y = at.y }
        end
    elseif at.phase == "drag" then
        local a = v.press
        if a and at.buttons.left and not v.place and not v.box then
            v.box = math.abs(at.x - a.x) > 0.008 or math.abs(at.y - a.y) > 0.012 or nil
        end
    elseif at.phase == "release" and at.button == "middle" then
        v.mid = nil
    elseif at.phase == "release" and at.button == "left" and v.press then
        local a, box, pulling = v.press, v.box, v.pulling
        v.press, v.box, v.pulling = nil, nil, nil
        if v.place then
            local pos = pulling and spot(at)
            if not pulling or (pos and kit.dist(pos, pulling) > 1.5) then
                put(v, at)
            end
        elseif box or math.abs(at.x - a.x) > 0.008 or math.abs(at.y - a.y) > 0.012 then
            box_select(v, a, at)
        else
            left_click(v, at)
        end
    elseif at.phase == "move" then
        v.press, v.box, v.mid, v.pulling = nil, nil, nil, nil -- let go outside the window
    end
end)

---------------------------------------------------------------- the keys

local function middle_of(units)
    local x, z, n = 0, 0, 0
    for _, u in units do
        local e = game.entity(u.id)
        if e then
            x, z, n = x + e.pos.x, z + e.pos.z, n + 1
        end
    end
    return n > 0 and { x = x / n, z = z / n }
end

local function group(v, i)
    local t = v.t
    t.groups = t.groups or {}
    if v.ptr and v.ptr.ctrl then
        if #v.units > 0 then
            t.groups[i] = table.clone(v.units)
            say(v.p, "Group " .. i .. ": press " .. i .. " to choose them again")
            O.show(v)
        end
        return
    end
    local who = {}
    for _, u in t.groups[i] or {} do
        if t.by_id[u.id] then
            table.insert(who, u)
        end
    end
    if #who == 0 then
        say(v.p, "Nobody is in group " .. i .. ". Choose people and press Ctrl and " .. i)
        return
    end
    local now = game.time()
    if v.group == i and now < v.group_at + 0.5 then
        jump(v, middle_of(who) or v.home)
    end
    select(v, who)
    v.group, v.group_at = i, now
end

local KEY = {}

function KEY.cancel(v)
    if v.help then
        help(v, false)
    elseif v.place then
        drop_place(v)
    elseif #v.units > 0 or v.build then
        select(v, {})
    else
        host.close(v.p, true)
    end
end

function KEY.turn_left(v)
    turn(v, -1)
end

function KEY.turn_right(v)
    turn(v, 1)
end

function KEY.home(v)
    jump(v, v.home)
end

function KEY.look(v)
    jump(v, middle_of(v.units) or (if v.build then town.middle_of(v.build) else v.home))
end

function KEY.help(v)
    help(v, not v.help)
end

function KEY.idle(v)
    local idle = pick_all(v, function(u)
        return not u.def.soldier and u.job.type == "idle"
    end)
    if #idle == 0 then
        say(v.p, "Everybody is at work")
        return
    end
    v.turn = (v.turn or 0) % #idle + 1
    select(v, { idle[v.turn] })
    jump(v, middle_of(v.units) or v.home)
end

function KEY.soldiers(v)
    select(v, pick_all(v, function(u)
        return u.def.soldier
    end))
    if #v.units == 0 then
        say(v.p, "No soldiers yet: build a barracks")
    end
end

function KEY.workers(v)
    select(v, pick_all(v, function(u)
        return not u.def.soldier
    end))
end

KEY.raze = raze

-- `real`: a control of our own, which comes once for every press.
local function press(v, name, real)
    if MOVES[name] then
        push(v, name)
        v.did.latest = v.keys[name]
        return
    end
    local held, gap = O.again(v.did, name, math.max(0.55, v.wait))
    if held and not real then
        return
    end
    local sure = real or gap > CONFIRM
    local slot = string.match(name, "^slot(%d+)$")
    if string.match(name, "^g%d$") then
        group(v, tonumber(string.sub(name, 2)))
    elseif slot then
        local a = v.acts and v.acts[tonumber(slot)]
        if a then
            use(v, a, sure)
        end
    elseif KEY[name] then
        KEY[name](v, sure)
    end
end

-- The presses since the last tick, as keys.
local function read_keys(v, tick)
    local keep, digits = {}, {}
    for _, q in v.presses do
        if v.told then
            continue -- our own controls told it already
        elseif PAN[q.which] then
            press(v, PAN[q.which][1])
        elseif q.which == "key0" then
            local n = #digits
            local name = n >= 2 and CODE[digits[n - 1].n * 10 + digits[n].n]
            v.coded = tick
            if name then
                if n == 3 then
                    press(v, "g" .. digits[1].n)
                end
                press(v, name)
            end
            digits = {}
        else
            table.insert(digits, { n = tonumber(string.sub(q.which, 4)), tick = q.tick, which = q.which })
        end
        if not views[v.p] then
            return
        end
    end
    -- a number by itself (the rest of a key may still be on its way)
    if #digits > 0 and tick - digits[1].tick < 2 then
        keep = digits
    elseif #digits == 1 and tick - (v.coded or -9) > 4 then
        press(v, "g" .. digits[1].n)
    end
    v.presses, v.told = keep, nil
end

game.on("control", function(p, name, down)
    local v = views[p]
    name = string.match(name, "^town_(.+)$")
    if not v or not name then
        return
    end
    if down then
        v.told = true
        if MOVES[name] then
            v.down[name] = true
        else
            press(v, name, true)
        end
    else
        v.told = true
        v.down[name], v.keys[name] = nil, nil
    end
end)

-- Presses of the engine's controls. True: it was for this view.
function O.action(p, which)
    local v = views[p]
    if not v then
        return false
    end
    if which == "interact" then
        host.close(p)
    elseif which == "scroll_up" or which == "scroll_down" then
        local up = math.clamp(v.up + (if which == "scroll_up" then -1 else 1), 1, #UP)
        if up ~= v.up and not v.turning then
            v.up, v.zooming = up, true
        end
    else
        table.insert(v.presses, { which = which, tick = v.tick or 0 })
    end
    return true
end

game.on("tick", function(dt)
    local now = game.time()
    for p, v in table.clone(views) do
        if not game.entity(p) then
            continue
        end
        v.tick = (v.tick or 0) + 1
        read_keys(v, v.tick - 1)
        if views[p] then
            fly(v, now, dt)
            preview(v)
            if v.box or #v.lines > 0 then
                draw_box(v)
            end
        end
    end
end)

return O
