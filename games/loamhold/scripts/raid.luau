-- Night raids: creatures that come for a town, its people and its walls.
-- world: none
--
-- A raider is a gloomling or a rattler whose kit behaviour is kept asleep
-- (`busy_until`), so that the class skills work on it as on any other; here
-- it is walked over whole blocks (walk.luau) and fights.

local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local nodes = require("nodes")
local combat = require("combat")
local town = require("town")
local walk = require("walk")
local foes = require("foes")
local R = {}

local FAR = 120 -- a town further away than this from its player gets no raids
local ASLEEP = 1e8

local host = {}
function R.setup(h)
    host = h
end

local all = {} -- id -> raider

local function clip(w, name)
    if w.clip ~= name then
        w.clip = name
        pcall(game.play, w.id, name)
    end
end

-- A building next to a raider, the one towards `to` first.
local function beside(e, to)
    local d = combat.flat({ x = to.x - e.pos.x, y = 0, z = to.z - e.pos.z })
    for _, s in { { d.x, d.z }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
        for _, r in { 0.8, 1.5 } do
            local b = town.building_at(e.pos.x + s[1] * r, e.pos.z + s[2] * r)
            if b and b.prog > 0 and b.kind ~= "farm" and e.pos.y < b.y + 5 then
                return b
            end
        end
    end
    return nil
end

local function think(w, now)
    local e = game.entity(w.id)
    if not e then
        all[w.id] = nil
        walk.halt(w)
        return
    end
    local busy = game.prop(w.id, "busy_until") or 0
    if busy < ASLEEP then
        if busy > now then
            walk.halt(w) -- stunned, frozen or scared
            return
        end
        game.set_prop(w.id, "busy_until", ASLEEP * 2)
        game.stop(w.id)
    end
    local t = w.t
    if not t.builds[1] or now < (w.stay or 0) then -- in the middle of a blow
        return
    end
    local far = e.kind == "rattler"
    -- the nearest of the people, else the town center
    local best, prey = 13, nil
    for _, u in t.units do
        local o = game.entity(u.id)
        local d = o and kit.dist(o.pos, e.pos)
        if d and d < best then
            best, prey = d, o
        end
    end
    for _, q in kit.players() do
        local d = kit.dist(q.pos, e.pos)
        if d < best and not health.is_dead(q.id) and not game.prop(q.id, "hidden") then
            best, prey = d, game.entity(q.id)
        end
    end
    local goal = if prey then prey.pos else town.middle_of(t.builds[1])
    if prey and best < (if far then 11 else 1.7) and (not far or game.can_see(w.id, prey.id)) then
        walk.halt(w)
        if now >= w.next then
            w.next = now + (if far then 2.6 else 1.3)
            walk.face(w, prey.pos)
            w.clip = nil
            if far then
                w.stay = now + foes.SHOT
                foes.draw(w.id, prey.id, { speed = 22, gravity = 4, damage = 6, sound = "bow_shot" })
            else
                w.stay = now + 0.6
                foes.blow(w.id, "attack", 0.6, 0.35, function(at)
                    local o = foes.still(at, prey.id, 2.1)
                    if o then
                        game.damage(prey.id, 6, w.id)
                        sound.at("tool_hit", o.pos, 0.3)
                        game.effect("hit", { x = o.pos.x, y = o.pos.y + 1, z = o.pos.z })
                    end
                end)
            end
        end
        return
    end
    local how = walk.go(w, e, goal, if prey then (if far then 8 else 1.2) else 1, 3.4, 1300)
    clip(w, if how == "walking" then "walk" else nil)
    if how == "stuck" or not prey then
        local b = beside(e, goal)
        if b and (how == "stuck" or b.kind ~= "wall" or not w.way) then
            walk.halt(w)
            w.to = { x = goal.x, y = goal.y, z = goal.z }
            w.short, w.again = true, now + 2
            if now >= w.next then
                w.next = now + 1.2
                walk.face(w, town.middle_of(b))
                w.clip = nil
                w.stay = now + 0.6
                foes.blow(w.id, "attack", 0.6, 0.35, function(at)
                    town.hurt(b, 9, at.pos)
                end)
            end
        end
    end
end

local tick = 0
game.on("tick", function()
    tick += 1
    local now = game.time()
    for id, w in all do
        if (id + tick) % 7 == 0 then
            think(w, now)
        end
    end
end)

local COMPASS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }

-- A raid comes out of the dark towards the town.
function R.raid(t, n)
    local home = t.builds[1]
    local m = town.middle_of(home)
    local side = game.random(0, 7)
    local made = 0
    for try = 1, n * 8 do
        if made >= n then
            break
        elseif made == 0 and try % 6 == 0 then
            side = (side + 1) % 8 -- water on this side
        end
        local a = side * math.pi / 4 + (game.random() - 0.5) * 0.7
        local r = 34 + game.random() * 12
        local x, z = m.x + math.cos(a) * r, m.z + math.sin(a) * r
        local y = nodes.ground(x, z)
        if y and y >= 1 and not town.building_at(x, z) and walk.height(math.floor(x), math.floor(z)) then
            local roll = game.random()
            local id = host.spawn_foe(if roll < 0.7 then "gloomling" else "rattler", { x = x, y = y + 0.05, z = z }, false, 1, { raid = true, busy_until = ASLEEP * 2 })
            if id then
                all[id] = { id = id, t = t, next = 0 }
                made += 1
            end
        end
    end
    if made > 0 then
        t.alarmed = game.time() + 8
        host.note(t.p, "Raiders from the " .. COMPASS[side + 1] .. "! " .. made .. " of them")
        sound.to(t.p, "horn", 0.35)
    end
    return made
end

-- One raider at a place (the developer menu).
function R.one(t, kind, pos)
    local id = host.spawn_foe(kind, pos, false, 1, { raid = true, busy_until = ASLEEP * 2 })
    if id then
        all[id] = { id = id, t = t, next = 0 }
    end
    return id
end

-- Called when night falls.
function R.nightfall(day)
    for p, t in town.towns do
        local e = game.entity(p)
        if e and not t.loading and t.builds[1].done and kit.dist(e.pos, town.middle_of(t.builds[1])) < FAR then
            t.nights = (t.nights or 0) + 1
            if t.nights > 1 then -- the first night is quiet
                R.raid(t, math.min(14, 2 + t.nights + #t.units // 6))
            end
            t.dirty = true
        end
    end
end

function R.clear()
    table.clear(all)
end

return R
