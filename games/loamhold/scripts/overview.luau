-- The view from above: at the map table in the town center the player looks
-- down on the town, clicks people and buildings, and gives orders.
-- world: none
--
-- The player flies up (nobody can see or hurt them there) and looks down; a
-- screen with clickable slots then frees the mouse. While it is free the
-- number-key controls still come through with the direction the pointer is at,
-- so here they are bound to the mouse buttons and the keys that move the view.

local kit = require("kit/core")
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
local FOV = 70
local PAN, PAN_TIME = 16, 0.5
local UP = { 16, 22, 28, 36, 46 } -- heights the wheel goes through

local KEYS = {
    key1 = { "MouseLeft", "1" }, key2 = { "MouseRight", "2" }, key3 = { "W", "Up" }, key4 = { "S", "Down" }, key5 = { "A", "Left" }, key6 = { "D", "Right" },
    key7 = "Space", key8 = "Q", key9 = { "Tab", "Period" }, key0 = "F", drop = { "X", "Delete" }, inventory = "R", interact = "E",
    forward = false, back = false, left = false, right = false, jump = false, run = false, primary = false, secondary = false, own_menu = true,
}

-- (W, S, A, D: how far forward, how far right)
local MOVES = {
    key3 = { 1, 0 },
    key4 = { -1, 0 },
    key5 = { 0, -1 },
    key6 = { 0, 1 },
}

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
    game.sound_to(p, "ui_error", 0.12)
end

---------------------------------------------------------------- what is selected

local function unmark(v)
    for _, id in v.marks do
        game.unmark(id)
    end
    v.marks = {}
end

local function mark(v)
    unmark(v)
    for _, u in v.units do
        table.insert(v.marks, game.ring(u.id, 0.75, { color = "#8CFF6A", size = 5, seconds = 0, player = v.p }))
    end
    if v.build then
        local m = town.middle_of(v.build)
        local r = if v.build.len then v.build.len / 2 + 0.6 else B[v.build.kind].size * 0.74
        table.insert(v.marks, game.ring({ x = m.x, y = m.y + 0.3, z = m.z }, r, { color = "#8CFF6A", size = 6, seconds = 0, player = v.p }))
        local rally = v.build.rally
        if rally then
            table.insert(v.marks, game.ring({ x = rally.pos.x, y = rally.pos.y + 0.2, z = rally.pos.z }, 0.9, { color = "#FFD95E", size = 5, seconds = 0, player = v.p }))
        end
    end
    if v.corner then
        table.insert(v.marks, game.ring({ x = v.corner.x, y = v.corner.y + 0.2, z = v.corner.z }, 0.8, { color = "#FFFFFF", size = 6, seconds = 0, player = v.p }))
    end
end

local function select(v, units, build)
    v.units, v.build = units or {}, build
    v.place, v.corner = nil, nil
    mark(v)
    O.show(v)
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
            table.insert(out, { do_ = "raze", icon = "t_raze", tip = if b.prog == 0 then "Call it off (you get the cost back)" else "Tear it down" })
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
        return "Click a villager, then right click a tree, a bush or a rock"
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
    return "Click people or buildings. Right click: send them"
end

local function info(v)
    local t = v.t
    if v.place == "wall" then
        return "Stone wall", if v.corner then "Now click where it ends. X: done" else "Click where the wall starts. X: cancel"
    elseif v.place then
        return B[v.place].name, "Click where it goes. X: cancel"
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
    game.ui_set(p, "t_idle", if idle > 0 then "Tab: " .. idle .. " idle" else nil)
    game.ui_set(p, "t_night", host.clock())
    if v.look then
        return
    end
    local title, line = info(v)
    game.ui_set(p, "t_title", title)
    game.ui_set(p, "t_line", line)
    v.acts = actions(v)
    for i = 1, 10 do
        local a = v.acts[i]
        game.ui_set(p, "ta" .. i, if a then { icon = "i_" .. a.icon, tip = a.tip, dim = a.dim or nil, on = a.on or nil, count = a.count } else nil)
    end
end

---------------------------------------------------------------- going up and coming down

function O.open(p, t, from_yaw)
    if views[p] or not t or t.loading or not t.builds[1].done then
        return false
    end
    local e = game.entity(p)
    local m = town.middle_of(t.builds[1])
    local v = { p = p, t = t, from = { x = e.pos.x, y = e.pos.y, z = e.pos.z }, units = {}, marks = {}, pan = { x = 0, z = 0 }, pan_to = 0, up = 2, look = true, since = game.time() }
    views[p] = v
    combat.buff(p, "above", 1e6, { hidden = true, immune = true })
    game.set_prop(p, "above", true)
    game.set_keys(KEYS, p)
    game.set_camera({ view = "first", fov = FOV }, p)
    game.block_cursor(p, nil)
    game.hold(p, nil)
    local aim = game.aim(p) or { x = 1, y = 0, z = 0 }
    local flat = combat.flat(if math.abs(aim.x) + math.abs(aim.z) > 0.05 then aim else { x = 1, y = 0, z = 0 })
    local back = UP[v.up] * 0.75
    v.vel = nil
    game.set_motion(p, { mode = "fly", speed = 0.01, velocity = { x = 0, y = 0, z = 0 } })
    game.move(p, { x = m.x - flat.x * back, y = m.y + UP[v.up], z = m.z - flat.z * back })
    game.ui(p, "town_look")
    game.sound_to(p, "ui_click", 0.1)
    O.show(v)
    return true
end

function O.close(p)
    local v = views[p]
    if not v then
        return
    end
    unmark(v)
    views[p] = nil
    if game.entity(p) then
        combat.soften(p, 2)
        game.set_motion(p, nil)
        game.move(p, { x = v.from.x, y = v.from.y + 0.05, z = v.from.z })
        game.set_prop(p, "above", nil)
        combat.unbuff(p, "above")
        game.set_camera(nil, p)
    end
end

-- What the view looks at on the ground.
local function centre(v)
    local aim, eye = game.aim(v.p)
    if not aim then
        return nil
    end
    local hit = aim.y < -0.2 and game.raycast(eye, aim, 160)
    return hit and hit.point, aim, eye
end

local function go_to(v, pos)
    local at, aim, eye = centre(v)
    if not aim then
        return
    end
    local k = UP[v.up] / math.max(0.35, -aim.y)
    game.move(v.p, { x = pos.x - aim.x * k, y = pos.y + UP[v.up], z = pos.z - aim.z * k })
end

game.on("tick", function()
    local now = game.time()
    for p, v in views do
        local e = game.entity(p)
        if not e then
            continue
        end
        local aim = game.aim(p)
        if v.look and aim and aim.y < -0.66 and now > v.since + 0.4 then
            -- looking down at last: the mouse comes free
            v.look = nil
            game.ui(p, "town")
            O.show(v)
        end
        -- keep above the land, and move as the keys say
        local ground = game.ground(e.pos.x, e.pos.z) or 0
        local dy = math.max(0, ground) + UP[v.up] - e.pos.y
        local vy = if math.abs(dy) < 0.7 then 0 else math.clamp(math.round(dy * 1.5), -14, 14)
        local moving = now < v.pan_to
        local want = { x = if moving then v.pan.x else 0, y = vy, z = if moving then v.pan.z else 0 }
        local is = v.vel
        if not is or is.x ~= want.x or is.y ~= want.y or is.z ~= want.z then
            v.vel = want
            game.set_motion(p, { mode = "fly", speed = 0.01, velocity = want, drag = 0 })
        end
    end
end)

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

-- Is the pointer on the panel at the bottom? (A click on a slot also comes as
-- a press in the world.) FOV is across the screen; 16:9 or squarer.
local function on_panel(v, aim)
    local look = game.aim(v.p)
    if not look then
        return false
    end
    local side = combat.unit(-look.z, 0, look.x)
    -- up = side x look
    local ux, uy, uz = side.y * look.z - side.z * look.y, side.z * look.x - side.x * look.z, side.x * look.y - side.y * look.x
    local ahead = aim.x * look.x + aim.y * look.y + aim.z * look.z
    local up = aim.x * ux + aim.y * uy + aim.z * uz
    return ahead > 0.01 and up / ahead < -math.tan(math.rad(FOV / 2)) * 0.376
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

---------------------------------------------------------------- clicks

local function put(v, at)
    local t, kind = v.t, v.place
    local who = chosen(v, false)
    if kind == "wall" then
        if not v.corner then
            v.corner = at.pos
            mark(v)
            O.show(v)
            return
        end
        local b, why = town.wall(t, v.corner, at.pos, who)
        if not b then
            no(v.p, why)
            return
        end
        v.corner = at.pos -- the next piece goes on from here
        mark(v)
    else
        local b, why = town.build(t, kind, at.pos, who)
        if not b then
            no(v.p, why)
            return
        end
        v.place = nil
    end
    ping(v, at.pos, "#8CFF6A")
    game.sound_to(v.p, "build", 0.2)
    O.show(v)
end

local function left_click(v, aim, eye)
    local at = point(v, aim, eye)
    if v.place then
        if at.pos then
            put(v, at)
        end
        return
    end
    local now = game.time()
    if at.unit then
        if v.last == at.unit and now < v.last_at + 0.45 then
            -- twice: everyone like them
            local e, all = game.entity(at.unit.id), {}
            for _, u in v.t.units do
                local o = game.entity(u.id)
                if u.kind == at.unit.kind and o and kit.dist(o.pos, e.pos) < 30 then
                    table.insert(all, u)
                end
            end
            select(v, all)
        else
            select(v, { at.unit })
        end
        v.last, v.last_at = at.unit, now
        game.sound_to(v.p, "ui_click", 0.08)
    elseif at.build and at.build.t == v.t then
        select(v, {}, at.build)
        game.sound_to(v.p, "ui_click", 0.08)
    else
        select(v, {})
    end
end

local function right_click(v, aim, eye)
    if v.place then
        v.place, v.corner = nil, nil
        mark(v)
        O.show(v)
        return
    end
    local t = v.t
    local at = point(v, aim, eye)
    if not at.pos and not at.foe then
        return
    end
    local b = v.build
    if b and B[b.kind].trains then
        b.rally = { pos = at.pos, node = at.node }
        mark(v)
        ping(v, at.pos, "#FFD95E")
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
            no(v.p, "Nobody is idle: click a villager first")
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
    for i, u in who do
        if at.foe then
            local e = game.entity(at.foe)
            at.pos = at.pos or (e and e.pos)
            if u.def.soldier then
                color = "#FF5A4A"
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
            local pos = at.pos
            if at.build then
                pos = town.edge_of(at.build, at.pos)
            end
            town.order(t, u, { type = "move", pos = if #who > 1 then town.spread(pos, i) else pos })
        end
    end
    ping(v, at.pos, color)
    game.sound_to(v.p, "ui_click", 0.08)
    O.show(v)
end

-- The panel's slots.
function O.click(p, id)
    local v = views[p]
    if not v then
        return false
    end
    if id == "close" then
        host.close(p)
        return true
    elseif id == "t_turn" then
        v.look, v.since = true, game.time() + 1.2
        game.ui(p, "town_look")
        return true
    end
    local a = v.acts and v.acts[tonumber(string.match(id, "^ta(%d+)$") or "") or 0]
    if not a then
        return true
    end
    local why
    if a.do_ == "place" then
        why = town.lacks(v.t, B[a.arg].cost)
        if not why then
            v.place = if v.place == a.arg then nil else a.arg
            v.corner = nil
            mark(v)
        end
    elseif a.do_ == "train" then
        why = town.train(v.t, v.build, a.arg)
    elseif a.do_ == "deposit" then
        say(p, town.deposit(v.t))
    elseif a.do_ == "withdraw" then
        why = town.withdraw(v.t, a.arg)
    elseif a.do_ == "raze" then
        why = town.raze(v.t, v.build)
        if not why then
            select(v, {})
        end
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
        game.sound_to(p, "ui_click", 0.1)
    end
    O.show(v)
    return true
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

-- Keys and mouse. Returns true when the press was for this view.
function O.action(p, which, aim, eye)
    local v = views[p]
    if not v then
        return false
    end
    if which == "interact" then
        host.close(p)
        return true
    end
    local m = MOVES[which]
    if m then
        local look = game.aim(p)
        if look then
            local f = combat.flat(look)
            v.pan = { x = (f.x * m[1] - f.z * m[2]) * PAN, z = (f.z * m[1] + f.x * m[2]) * PAN }
            v.pan_to = game.time() + PAN_TIME
        end
        return true
    elseif which == "scroll_up" or which == "scroll_down" then
        v.up = math.clamp(v.up + (if which == "scroll_up" then -1 else 1), 1, #UP)
        return true
    elseif which == "key7" then
        local u = v.units[1]
        local e = u and game.entity(u.id)
        go_to(v, if e then e.pos elseif v.build then town.middle_of(v.build) else town.middle_of(v.t.builds[1]))
        return true
    end
    if v.look then
        return true
    end
    if which == "key1" or which == "key2" then
        if not on_panel(v, aim) then
            (if which == "key1" then left_click else right_click)(v, aim, eye)
        end
    elseif which == "key8" then
        -- everyone within a circle round the pointer
        local hit = game.raycast(eye, aim, 220)
        if hit then
            local q = hit.point
            game.ring({ x = q.x, y = q.y + 0.3, z = q.z }, 7, { color = "#8CFF6A", size = 5, seconds = 0.5, player = p })
            local all = pick_all(v, function(u)
                local e = game.entity(u.id)
                return e and (e.pos.x - q.x) ^ 2 + (e.pos.z - q.z) ^ 2 < 49
            end)
            local fighters = {}
            for _, u in all do
                if u.def.soldier then
                    table.insert(fighters, u)
                end
            end
            select(v, if #fighters > 0 then fighters else all)
        end
    elseif which == "key9" then
        local idle = pick_all(v, function(u)
            return not u.def.soldier and u.job.type == "idle"
        end)
        if #idle == 0 then
            say(p, "Everybody is at work")
        else
            v.turn = (v.turn or 0) % #idle + 1
            local u = idle[v.turn]
            select(v, { u })
            go_to(v, game.entity(u.id).pos)
        end
    elseif which == "key0" then
        select(v, pick_all(v, function(u)
            return u.def.soldier
        end))
        if #v.units == 0 then
            say(p, "No soldiers yet: build a barracks")
        end
    elseif which == "inventory" then
        select(v, pick_all(v, function(u)
            return not u.def.soldier
        end))
    elseif which == "drop" then
        if v.place then
            v.place, v.corner = nil, nil
            mark(v)
        elseif v.build then
            local why = town.raze(v.t, v.build)
            if why then
                no(p, why)
            else
                select(v, {})
            end
        end
        O.show(v)
    end
    return true
end

function O.forget(p)
    views[p] = nil
end

return O
