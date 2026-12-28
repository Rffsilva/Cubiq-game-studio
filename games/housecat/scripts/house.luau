-- world: none
-- The house itself: lamps, screens, bowls, things on edges, toys, the crate and the light over the garden.
local P, U, LAMPS = require("places"), require("util"), require("lamps")
local H = { props = {}, toys = {}, lit = {}, treats = {}, on_broken = nil, food = 0 }

local function box(b, m) game.box({ x = b[1][1], y = b[1][2], z = b[1][3] }, { x = b[2][1], y = b[2][2], z = b[2][3] }, m) end

-- A lamp is switched by changing the blocks of its shade; one lamp a call, so an evening never costs a slow tick
local busy = 0
-- The light each gives: where, how far, how strong
local SHINE = {
    floor_lamp = { 17.6, 5.6, 21.6, 19, 5 }, kitchen = { 36.5, 5.4, 29.3, 20, 5 }, bed_lamp = { 5.2, 4.4, 1.9, 14, 3 }, desk_lamp = { 41.4, 4.4, 2.4, 10, 2.5 },
    entry = { 51, 7, 9, 14, 3.5 }, hall_w = { 10, 7.4, 15.5, 13, 3 }, hall_e = { 34, 7.4, 15.5, 13, 3 },
}
H.shine = {}
function H.lamp(name, on)
    if (H.lit[name] or false) == on or busy == game.tick() then return end
    busy, H.lit[name] = game.tick(), on
    local list, m = {}, on and "lamp_glow" or "lamp_shade"
    for i, b in LAMPS[name] do list[i] = { min = { x = b[1], y = b[2], z = b[3] }, max = { x = b[4], y = b[5], z = b[6] }, material = m } end
    game.edits(list)
    if on then local q = SHINE[name] H.shine[name] = game.light({ x = q[1], y = q[2], z = q[3] }, q[4], { color = "#ffc27a", strength = q[5] * 0.36 })
    elseif H.shine[name] then game.unmark(H.shine[name]) H.shine[name] = nil end
end

function H.screen(name, on)
    if (H.lit[name] or false) == on then return end
    H.lit[name] = on
    box(P.screens[name], on and "screen_on" or "screen_off")
    if name ~= "tv" then return end
    if on then H.tv = game.light({ x = 2.6, y = 4.4, z = 27.5 }, 15, { color = "#ffcf9e", strength = 1.6, flicker = 0.25 }) elseif H.tv then game.unmark(H.tv) H.tv = nil end
end

-- The smooth furniture stands over the blocks one bumps into
function H.furnish()
    if H.set then return end
    H.set = {}
    for _, q in require("furniture") do
        H.set[q[1]] = game.spawn { kind = "furniture", name = q[1], pos = { x = q[2], y = q[3], z = q[4] }, rig = q[5] and q[1] or nil, model = q[1] }
    end
    H.bowl = game.spawn { kind = "bowl", name = "your bowl", pos = P.food, rig = "bowl", model = "bowl" }
    H.water = game.spawn { kind = "bowl", name = "your water", pos = P.water, rig = "bowl_water", model = "bowl_water" }
    for _, id in { H.bowl, H.water } do game.set_movement({ scale = 0.75 }, id) end
    H.show_food()
end

function H.show_food() if H.bowl then game.set_model(H.bowl, H.food <= 0 and "bowl_empty" or nil) end end
function H.fill_bowl()
    H.food = 3
    H.show_food()
    game.sound("pour", P.food, 1.5)
end
-- He sets it down a little away and pushes it to you: `t` seconds into his clip "feed", as far as his hand has it
function H.serve(t)
    local u = U.clamp((t - 0.25) / 0.6, 0, 1)
    game.move(H.bowl, { x = P.food.x + 0.38 * (1 - u * u * (3 - 2 * u)), y = P.food.y, z = P.food.z })
end
function H.eat(n)
    H.food = math.max(0, H.food - n)
    if H.food <= 0.01 then H.food = 0 H.show_food() end
end

-- Something to eat, dropped or forgotten: a few new ones every morning
function H.treat(at)
    local hit = game.raycast(at, { x = 0, y = -1, z = 0 }, 8)
    if hit then H.treats[game.spawn { kind = "treat", name = "a piece of sausage", pos = hit.point, yaw = game.random(360), model = "prop_treat" }] = true end
end
function H.new_treats()
    for id in H.treats do game.remove(id) end
    H.treats = {}
    local left = table.clone(P.treats)
    for _ = 1, 4 do
        local q = table.remove(left, game.random(#left))
        H.treat({ x = q[1], y = q[2], z = q[3] })
    end
end
-- What is left of a wasp. A cat may eat it
function H.dead_wasp(at)
    at.y = at.y + 0.8
    local hit = game.raycast(at, { x = 0, y = -1, z = 0 }, 3)
    at.y = hit and hit.point.y + 0.22 or at.y - 0.6
    local id = game.spawn { kind = "treat", name = "a wasp", pos = at, yaw = 165, rig = "wasp", model = "wasp" }
    game.play(id, "dead")
    H.treats[id] = true
end
function H.treat_near(pos)
    for id in H.treats do
        local e = game.entity(id)
        if e and U.dist(e.pos, pos) < 1.7 then return id end
    end
end

local LOOSE = { prop_book = "never", prop_remote = "never" }
function H.set_table()
    for _, id in H.props do if game.entity(id) then game.remove(id) end end
    for _, id in game.entities("debris") do game.remove(id) end
    H.props = {}
    for _, q in P.props do
        local id = game.spawn { kind = "prop", name = q[1], pos = { x = q[2], y = q[3], z = q[4] }, yaw = q[5] or 0, model = q[1] }
        game.set_prop(id, "breaks", { strength = LOOSE[q[1]] or 2, style = q[1] == "prop_glass" and "glass" or "stone", drop = not LOOSE[q[1]] and 5 or nil, pieces = 12 })
        H.props[#H.props + 1] = id
    end
    for _, id in H.toys do if game.entity(id) then game.remove(id) end end
    H.toys = {}
    for _, q in P.toys do
        local id = game.spawn { kind = "toy", name = q[1], pos = { x = q[2], y = q[3], z = q[4] }, model = q[1] }
        game.set_prop(id, "breaks", { strength = "never", loose = true })
        H.toys[#H.toys + 1] = id
    end
end

-- What stands within a paw's reach, ahead
function H.near(from, dir, reach)
    local best, near
    for _, list in { H.props, H.toys } do for _, id in list do
        local e = game.entity(id)
        if e then
            local dx, dz, d = e.pos.x - from.x, e.pos.z - from.z, U.dist(e.pos, from)
            if d < reach and dx * dir.x + dz * dir.z > -0.1 and (not near or d < near) then best, near = id, d end
        end
    end end
    return best, near
end

-- What stands is put back loose: only that can be moved. Returns the thing as it is now
function H.loosen(id)
    local b, e = game.prop(id, "breaks"), game.entity(id)
    if b.loose then return id end
    b.loose = true
    local new = game.spawn { kind = "prop", name = e.name, pos = e.pos, yaw = e.yaw, model = e.name }
    game.set_prop(new, "breaks", b)
    H.props[table.find(H.props, id)] = new
    game.remove(id)
    return new
end

-- A paw pushes it. Returns true if something moved.
function H.push(from, dir, reach)
    local best = H.near(from, dir, reach)
    if not best then return false end
    local was = best
    best = H.loosen(best)
    local function shove()
        if not game.entity(best) then return end
        local m = game.impulse(best, { x = 0, y = 0, z = 0 }) or 1
        game.impulse(best, { x = dir.x * 3.4 * m, y = 1.4 * m, z = dir.z * 3.4 * m })
    end
    if best == was then shove() else game.after(0.05, shove) end             -- a new thing can be pushed from its second tick
    return true
end

-- Toys roll away from a cat that walks into them
function H.nudge(pos, vel)
    local sp = math.sqrt(vel.x ^ 2 + vel.z ^ 2)
    if sp < 1 then return end
    for _, id in H.toys do
        local e = game.entity(id)
        if e and math.abs(e.pos.y - pos.y) < 1 and U.flat(e.pos, pos) < 1.1 then
            local m = game.impulse(id, { x = 0, y = 0, z = 0 }) or 1
            game.impulse(id, { x = vel.x * 0.35 * m, y = 0.3 * m, z = vel.z * 0.35 * m })
        end
    end
end

-- What falls or flies falls slowly while a cat focuses. The engine moves these bodies, so they are held back by hand:
-- when it starts they lose speed, every tick most of the pull of the ground is taken off, and at the end they get the speed back.
local G, held = 14, {}
local function land(id, pos, fell)                                          -- a slow fall still breaks a glass
    local b = game.prop(id, "breaks")
    if b and b.drop and fell > b.drop then game.strike({ pos = pos, radius = 0.4, power = 4, push = 2, world = false }) end
end
function H.pace(dt)
    if U.rate >= 1 and not next(held) then return end
    local k, seen = U.rate, {}
    for _, list in { H.props, H.toys, game.entities("debris") } do for _, id in list do
        local e = game.entity(id)
        local h = held[id]
        if e and #list < 60 then
            seen[id] = true
            if not h then held[id] = { pos = e.pos }
            else
                local v = U.v((e.pos.x - h.pos.x) / dt, (e.pos.y - h.pos.y) / dt, (e.pos.z - h.pos.z) / dt)
                if U.dist(v, U.v(0, 0, 0)) > 0.15 or h.slow then
                    local f, up = 0, 0
                    if k < 1 then
                        if not h.slow and v.y ~= 0 then f, h.slow, h.wait, h.low = k - 1, true, game.tick() + 3, 0 end
                        if h.slow and v.y < 0.05 then up = G * (1 - k * k) * dt end
                        if h.slow and math.abs(v.y) < 0.02 and f == 0 then h.slow, up = nil, 0 end          -- it lies still
                    elseif h.slow then f = 1 / 0.25 - 1 end
                    local m = (f ~= 0 or up ~= 0) and game.impulse(id, U.v(0, 0, 0))
                    if m then game.impulse(id, U.v(v.x * f * m, (v.y * f + up) * m, v.z * f * m)) end
                end
                if h.slow and k < 1 and game.tick() > h.wait then                   -- `low`: how fast it fell at most
                    if h.low < -0.6 and v.y > h.low * 0.4 then land(id, e.pos, -h.low / k) h.low = 0 else h.low = math.min(h.low, v.y) end
                end
                h.pos = e.pos
            end
        end
    end end
    for id in held do if k >= 1 or not seen[id] then held[id] = nil end end
end

game.on("broken", function(b) if H.on_broken then H.on_broken(b) end end)

-- The lamps follow the hour and where he is
function H.evening(hour, doing)
    local dark, late = hour > 17.6 or hour < 6.7, hour > 22.9 or hour < 6.7
    H.lamp("kitchen", dark and not late)
    H.lamp("hall_e", dark and not late)
    H.lamp("hall_w", dark and not late)
    H.lamp("entry", dark)
    H.lamp("floor_lamp", dark and not late)
    H.lamp("bed_lamp", hour > 22 and hour < 22.95)
    H.lamp("desk_lamp", doing == "work")
    H.screen("monitor", doing == "work")
    H.screen("tv", doing == "sofa")
end

-- What is odd here. The crate hums at night; from the second night something looks down at the garden.
function H.odd(hour, day)
    local night = hour >= 22.8 or hour < 5
    game.loop("crate", night and "crate_hum" or nil, { at = P.crate, volume = 0.9, fade = 6 })
    if night and not H.crate_light then H.crate_light = game.light({ x = 42, y = 1.2, z = 10.8 }, 6, { color = "#7dffd0", strength = 1.6, flicker = 0.3 })
    elseif not night and H.crate_light then game.unmark(H.crate_light) H.crate_light = nil end
    local over = day >= 2 and hour >= 23.4 and hour < 24
    if over and not H.sky then
        H.sky = game.spawn { kind = "sky_light", pos = { x = -10, y = 14, z = 54 } }
        H.sky_mark = game.light(H.sky, 30, { color = "#b9ffe8", strength = 6, height = 0 })
        game.sound("odd_chord", { x = 16, y = 6, z = 44 }, 1.4)
    elseif over then
        local t = (hour - 23.4) / 0.6
        game.move(H.sky, { x = -10 + 70 * t, y = 14 + 2 * math.sin(t * 9), z = 54 - 6 * math.sin(t * 3) })
    elseif H.sky then game.unmark(H.sky_mark) game.remove(H.sky) H.sky = nil end
end

return H
