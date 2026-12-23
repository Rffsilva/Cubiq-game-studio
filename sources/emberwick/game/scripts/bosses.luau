-- The four bosses. Each is a table of attacks and one trick that opens it up:
--   Bellringer: the caged tide flame pulses, and freezes the pools: lure him into one.
--   Old Cinder: strike the burning coal he throws back at him, and his plates come off.
--   The Vane: it leaps; step aside, and its beak is stuck in the rock.
--   The Moth King: light the four mirrors, and the light brings him down.
-- world: none
local U = require("util")
local Look = require("look")
local S = require("state")
local C = require("cast")
local F = require("foes")
local H = require("hero")
local T = require("things")
local L = require("stage")
local health = require("kit/health")
local kit = require("kit/core")
local B = {now = nil, on_won = {}}
local DANGER = U.COLOR.danger

local function floor_ring(b, x, z, r, t, color) game.ring({x, b.floor + 0.06, z}, r, {seconds = t, color = color or DANGER, size = 7}) end
local function strike_circle(b, x, z, r, damage, shove, high)
    for _, p in game.players() do
        local e = game.entity(p)
        if e and (e.pos.x - x) ^ 2 + (e.pos.z - z) ^ 2 < (r + 0.25) ^ 2 and e.pos.y < b.floor + (high or 2.4) then
            H.hurt(p, damage, b.id, {from = {x = x, y = b.floor, z = z}, shove = shove or 6})
        end
    end
end
-- a shock that runs out along the ground: jump over it
local function shock(b, x, z, to, damage, color)
    local r, speed = 0.8, 8.5
    game.ring({x, b.floor + 0.08, z}, r, {to_radius = to, seconds = (to - r) / speed, color = color or DANGER, size = 9})
    local hit = {}
    local steps = math.floor((to - r) / speed / 0.066)
    for i = 1, steps do
        game.after(i * 0.066, function()
            if B.now ~= b then return end
            local at = r + i * 0.066 * speed
            for _, p in game.players() do
                local e = game.entity(p)
                if e and not hit[p] and math.abs(math.sqrt((e.pos.x - x) ^ 2 + (e.pos.z - z) ^ 2) - at) < 0.55 and e.pos.y < b.floor + 0.45 then
                    if H.hurt(p, damage, b.id, {from = {x = x, y = b.floor, z = z}, shove = 4}) then hit[p] = true end
                end
            end
        end)
    end
end
local function ahead(b, f, r) local e = game.entity(b.id) return U.front(e, f, r or 0, 0) end
local function shake_all(k) for p in H.list do H.shake(p, k) end end
local function open(b, clip, seconds, text)     -- the boss is down and takes everything
    b.state, b.till, b.open = "open", U.now() + seconds, true
    b.turns = (b.turns or 0) + 1
    game.stop(b.id)
    U.slow(b.id, "open", {stun = true}, seconds)
    U.rest(b.id)
    game.play(b.id, clip)
    game.label(b.id, "OPEN", {color = "#ffe28a", size = 34, height = b.c.height * 0.75})
    U.note(nil, text, 3)
    game.sound("checkpoint", game.entity(b.id).pos, 0.8)
    if b.c.hover then game.loop("hover", nil, {fade = 0.4}) end
end
local function closed(b)
    b.open = false
    if b.c.hover then game.loop("hover", b.c.hover, {at = b.id, volume = 0.5, fade = 0.8}) end
    b.state = "chase"
    b.ready = U.now() + 0.8
    game.label(b.id, nil)
    game.end_movement_effect(b.id, "open")
    U.rest(b.id)
end

local DEF = {}
-- ------------------------------------------------------------------ the drowned bellringer
DEF.bellringer = {
    hp = 460, near = 3.4, armour = 0.55, music = "m_boss", after = "tide", wait = {0.9, 1.7},
    taunt = "He rings for a village that cannot hear.",
    attacks = {
        {clip = "slam", len = 3.0, hits = {1.4}, min = 0, max = 5, weight = 3, start = function(b, a) local q = ahead(b, 2.9) a.at = q floor_ring(b, q.x, q.z, 2.3, 1.4) end,
            hit = function(b, a) game.sound("bell_slam", a.at, 1) game.effect("ground_burst", U.up(a.at, 0.2)) strike_circle(b, a.at.x, a.at.z, 2.3, 26, 8) shake_all(4) if b.phase > 1 then shock(b, a.at.x, a.at.z, 7, 12, U.COLOR.tide) end end},
        {clip = "sweep", len = 2.8, hits = {1.12}, min = 0, max = 4.5, weight = 2, start = function(b) local e = game.entity(b.id) floor_ring(b, e.pos.x, e.pos.z, 4.2, 1.1) end,
            hit = function(b) local e = game.entity(b.id) game.sound("swing_1", e.pos, 1) strike_circle(b, e.pos.x, e.pos.z, 4.2, 20, 8) end},
        {clip = "toll", len = 3.7, hits = {1.42, 2.12}, min = 0, max = 30, weight = 2, note = "The bell! Jump the ring.",
            hit = function(b, a, i) local e = game.entity(b.id) game.sound("bell_toll", e.pos, i == 1 and 1 or 0.5) shock(b, e.pos.x, e.pos.z, 12, 14, U.COLOR.gloom) shake_all(2) end},
    },
    begin = function(b) b.pulse = U.now() + 9 end,
    think = function(b, e)
        local now = U.now()
        if not b.frozen and now > b.pulse then
            b.frozen, b.freeze_at, b.thaw_at = true, now + 2.2, now + 7.5
            game.sound("bolt_tide", {b.q.pos[1] - 7.9, b.floor + 1.5, b.q.pos[3]}, 1)
            U.note(nil, "The caged tide flame flares: the pools are freezing!", 2.6)
            for _, q in b.q.pools do game.ring({q[1], b.floor + 0.1, q[3]}, 0.3, {to_radius = b.q.pool_radius + 0.4, seconds = 2.2, color = U.COLOR.tide, size = 9}) end
        elseif b.frozen and b.freeze_at and now > b.freeze_at then
            b.freeze_at = nil
            local e2 = {}
            for _, q in b.q.pools do
                game.ring({q[1], b.floor + 0.1, q[3]}, b.q.pool_radius + 0.3, {seconds = 5.2, color = "#bfefff", size = 10})
                game.effect("frost_breath", {q[1], b.floor + 0.4, q[3]}, {x = 0, y = 1, z = 0})
                game.sound("freeze", {q[1], b.floor, q[3]}, 0.7)
            end
        elseif b.frozen and not b.freeze_at then
            if not b.open and not b.stuck_done then
                for _, q in b.q.pools do
                    if (e.pos.x - q[1]) ^ 2 + (e.pos.z - q[3]) ^ 2 < (b.q.pool_radius + 1.0) ^ 2 then
                        b.stuck_done = true
                        B.cancel(b)
                        game.sound("ice_crack", e.pos, 1)
                        open(b, "stuck", 5.5, "His feet are frozen fast. Now!")
                        return true
                    end
                end
            end
            if now > b.thaw_at then b.frozen, b.stuck_done = nil, nil b.pulse = now + (b.phase > 1 and 8 or 10) game.sound("ice_crack", e.pos, 0.6) end
        end
    end,
    half = function(b)
        U.note(nil, "The water answers his bell...", 3)
        for i = 1, 2 do local x, z = U.turned(i * 180, 6, 0) F.make("gloomling", {b.q.pos[1] + x, b.floor, b.q.pos[3] + z}, 0, {group = "boss", awake = true}) end
    end,
}
-- ------------------------------------------------------------------ old cinder
local coals = {}
local function drop_coal(at) for id in coals do if not at or id == at then coals[id] = nil U.hittable[id] = nil H.targets[id] = nil if game.entity(id) then game.remove(id) end end end end
local function coal(b, x, z)
    local id = game.spawn{kind = "burning_coal", name = "burning coal (strike it back)", pos = {x, b.floor, z}, model = "coal_rock", scale = 1.1, size = {1.2, 1.2, 1.2}}
    coals[id] = true
    H.targets[id] = {x = x, y = b.floor + 0.6, z = z}
    floor_ring(b, x, z, 2.4, 4.2, U.COLOR.blast)
    U.hittable[id] = function(by, how)
        if not coals[id] then return end
        drop_coal(id)
        local e = B.now == b and game.entity(b.id)
        if not e then return end
        game.sound("hit_rock", {x, b.floor + 0.6, z}, 1)
        local from = {x = x, y = b.floor + 1, z = z}
        local to = U.up(e.pos, 2.4)
        local shot = game.shoot{from = from, dir = U.dir(from, to), speed = 20, life = 3, owner = by, radius = 0.5, model = "coal_rock", name = "coal"}
        game.after(math.max(0.1, U.dist(from, to) / 20), function()
            if B.now ~= b or not game.entity(b.id) then return end
            if shot and game.entity(shot) then game.remove(shot) end
            local at = U.up(game.entity(b.id).pos, 2.4)
            game.effect("boom", at) game.sound("boom", at, 1) shake_all(4)
            B.wound(b, 24, by)
            if not b.open and B.now == b then
                B.cancel(b)
                game.sound("cinder_crack", at, 1)
                open(b, "open", 6.5, "His plates are off! Strike the fire inside.")
                game.after(1.2, function() if b.open and game.entity(b.id) then game.play(b.id, "open_idle") end end)
                b.closing = function() U.act(b.id, "close", 1.2) end
            end
        end)
    end
    game.after(4.2, function()
        if not coals[id] then return end
        drop_coal(id)
        game.effect("boom", {x, b.floor + 0.5, z}) game.sound("boom", {x, b.floor, z}, 0.9)
        if B.now == b then strike_circle(b, x, z, 2.4, 16, 7) end
    end)
end
DEF.cinder = {
    hp = 640, near = 3.6, armour = 0.35, music = "m_boss", after = "blast", wait = {0.8, 1.5},
    taunt = "Somebody has to keep the fire, he says. Somebody has to.",
    attacks = {
        {clip = "punch", len = 1.9, hits = {0.97}, min = 0, max = 4.6, weight = 3, start = function(b, a) a.at = ahead(b, 2.7) floor_ring(b, a.at.x, a.at.z, 2.0, 0.95) end,
            hit = function(b, a) game.sound("cinder_step", a.at, 1) game.effect("ember_burst", U.up(a.at, 0.6)) strike_circle(b, a.at.x, a.at.z, 2.0, 24, 9) shake_all(3) end},
        {clip = "stomp", len = 2.15, hits = {1.11}, min = 0, max = 9, weight = 2, note = "Jump!", hit = function(b) local e = game.entity(b.id) game.sound("cinder_step", e.pos, 1) game.sound("boom", e.pos, 0.5) game.effect("ground_burst", U.up(e.pos, 0.2)) shock(b, e.pos.x, e.pos.z, 11, 16, U.COLOR.blast) shake_all(4) end},
        {clip = "throw", len = 2.2, hits = {1.27}, min = 3.5, max = 40, weight = 4, hit = function(b)
            local e = game.entity(b.id)
            local p = U.nearest(e.pos)
            if not p then return end
            for i = 1, b.phase do
                local t = game.entity(p).pos
                local x, z = t.x + (i == 1 and 0 or U.rand(-4, 4)), t.z + (i == 1 and 0 or U.rand(-4, 4))
                local dx, dz = x - b.q.pos[1], z - b.q.pos[3]
                local n = math.sqrt(dx * dx + dz * dz)
                local most = b.q.radius - 1.6
                if n > most then x, z = b.q.pos[1] + dx / n * most, b.q.pos[3] + dz / n * most end
                local from = U.up(U.front(e, 1.2, 1, 0), 3.4)
                local far = math.max(1, math.sqrt((x - from.x) ^ 2 + (z - from.z) ^ 2))
                local time = 0.85
                local g = 16
                local v = {x = (x - from.x) / time, y = (b.floor - from.y) / time + 0.5 * g * time, z = (z - from.z) / time}
                local n2 = math.sqrt(v.x ^ 2 + v.y ^ 2 + v.z ^ 2)
                game.shoot{from = from, dir = {x = v.x / n2, y = v.y / n2, z = v.z / n2}, speed = n2, gravity = g, life = time + 0.02, owner = b.id, model = "coal_rock", name = "coal"}
                floor_ring(b, x, z, 1.6, time)
                game.after(time, function() if B.now == b then game.sound("cinder_step", {x, b.floor, z}, 0.9) game.effect("ember_burst", {x, b.floor + 0.4, z}) strike_circle(b, x, z, 1.3, 14, 5) coal(b, x, z) end end)
            end
            if not b.told then b.told = true U.note(nil, "The coal is still burning. Strike it back at him!", 4) end
        end},
        {clip = "roar", len = 2.5, hits = {0.95}, min = 0, max = 40, weight = 1, phase = 2, hit = function(b)
            local e = game.entity(b.id)
            game.sound("cinder_roar", e.pos, 1) shake_all(5)
            for i = 1, 6 do
                local x, z = U.turned(game.random(360), U.rand(2, b.q.radius - 1.5), 0)
                x += b.q.pos[1] z += b.q.pos[3]
                game.after(i * 0.22, function() if B.now == b then floor_ring(b, x, z, 1.4, 1.0) game.after(1.0, function() if B.now == b then game.effect("ember_burst", {x, b.floor + 0.3, z}) game.sound("rock_break", {x, b.floor, z}, 0.6) strike_circle(b, x, z, 1.4, 14, 4) end end) end end)
            end
        end},
    },
    stop = function() drop_coal() end,
}
-- ------------------------------------------------------------------ the vane
DEF.vane = {
    hp = 700, near = 3.2, armour = 0.5, music = "m_boss", after = "gale", wait = {0.6, 1.3},
    taunt = "It has pointed at the storm for a hundred years. Tonight it is the storm.",
    attacks = {
        {clip = "peck", len = 1.6, hits = {0.79}, min = 0, max = 4.6, weight = 3, start = function(b, a) a.at = ahead(b, 2.8) floor_ring(b, a.at.x, a.at.z, 1.6, 0.78) end,
            hit = function(b, a) game.sound("vane_stomp", a.at, 0.8) strike_circle(b, a.at.x, a.at.z, 1.6, 20, 6) end},
        {clip = "gust", len = 2.5, hits = {0.98, 1.38, 1.78}, min = 3, max = 14, weight = 2, note = "Brace: get close, or get behind it.", hit = function(b, a, i)
            local e = game.entity(b.id)
            game.sound("vane_flap", e.pos, 1)
            game.effect("gale_gust", U.front(e, 1.5, 0, 1.4), {x = math.cos(math.rad(e.yaw)), y = 0.1, z = math.sin(math.rad(e.yaw))})
            for _, p in game.players() do
                local q = game.entity(p)
                if q and U.between(e.yaw, U.yaw_to(e.pos, q.pos)) < 45 and U.flat(e.pos, q.pos) > 2 then
                    local x, z = U.unit(e.pos, q.pos)
                    H.push(p, {velocity = {x = x * 8, y = 0, z = z * 8}, seconds = 0.35})
                    H.hurt(p, 7, b.id, {})
                end
            end
        end},
        {clip = "leap", len = 2.3, hits = {0.55, 1.47}, min = 4, max = 30, weight = 4, hit = function(b, a, i)
            local e = game.entity(b.id)
            if i == 1 then
                local p = U.nearest(e.pos)
                local t = p and game.entity(p).pos or e.pos
                a.at = {x = t.x, y = b.floor, z = t.z}
                local dx, dz = t.x - b.q.pos[1], t.z - b.q.pos[3]
                local n = math.sqrt(dx * dx + dz * dz)
                if n > b.q.radius - 1.4 then local k = (b.q.radius - 1.4) / n a.at.x, a.at.z = b.q.pos[1] + dx * k, b.q.pos[3] + dz * k end
                floor_ring(b, a.at.x, a.at.z, 2.4, 0.92)
                game.sound("vane_screech", e.pos, 0.9)
                U.push(b.id, {velocity = {x = (a.at.x - e.pos.x) / 0.9, y = 0, z = (a.at.z - e.pos.z) / 0.9}, seconds = 0.9})
                return
            end
            game.sound("vane_stomp", a.at, 1) game.effect("ground_burst", U.up(a.at, 0.2)) shake_all(4)
            local before = b.hits_landed or 0
            strike_circle(b, a.at.x, a.at.z, 2.4, 26, 9)
            b.leaps = (b.leaps or 0) + 1
            if b.leaps % (b.phase > 1 and 2 or 1) == 0 then
                game.after(0.25, function() if B.now == b and not b.open and game.entity(b.id) then B.cancel(b) open(b, "stunned", 4.6, "Its beak is stuck in the rock!") end end)
            end
        end},
    },
    begin = function(b) U.note(nil, "When it leaps, step aside.", 4) end,
    think = function(b, e) if math.sqrt((e.pos.x - b.q.pos[1]) ^ 2 + (e.pos.z - b.q.pos[3]) ^ 2) > b.q.radius + 1 or e.pos.y < b.floor - 1.5 then game.move(b.id, {b.q.pos[1], b.floor + 0.1, b.q.pos[3]}) end end,
}
-- ------------------------------------------------------------------ the moth king
local mirrors = {}
function B.mirror_ids() return mirrors end
local function stand_mirror(m, lit)
    if m.id and game.entity(m.id) then game.remove(m.id) end
    m.lit = lit
    m.id = game.spawn{kind = lit and "mirror_lit" or "mirror", name = m.q.name, pos = m.q.pos, yaw = m.q.yaw, model = lit and "mirror_lit" or "mirror", props = {what = lit and "throwing light" or "dark: needs a bolt of fire"}}
    H.targets[m.q.name] = (not lit and B.now and B.now.name == "mothking") and U.up(U.v(m.q.pos), 1.1) or nil
end
for _, q in T.by_kind.mirror or {} do table.insert(mirrors, {q = q}) end
function B.stand_mirrors() for _, m in mirrors do stand_mirror(m, S.is("q_dawn")) end end
table.insert(T.fires, function(pos, r, by)
    local b = B.now
    if not b or b.name ~= "mothking" or b.open then return end
    for _, m in mirrors do
        if not m.lit and U.dist(U.up(U.v(m.q.pos), 1.1), pos) < r + 0.3 then
            stand_mirror(m, true)
            game.sound("brazier_light", U.v(m.q.pos), 1)
            local n = 0
            for _, o in mirrors do if o.lit then n += 1 end end
            m.beam = game.beam(U.up(U.v(m.q.pos), 1.1), b.id, {color = "#ffdc8ae0", size = 10, seconds = 0})
            B.wound(b, 12, by)
            if n < #mirrors then U.note(nil, n .. " of " .. #mirrors .. " mirrors hold him.", 2.5)
            else
                B.cancel(b)
                game.sound("moth_shriek", game.entity(b.id).pos, 1)
                U.push(b.id, nil)
                b.down = true
                open(b, "stunned", 9, "The light has him! He is down!")
                b.closing = function()
                    b.down = nil
                    for _, o in mirrors do if o.beam then game.unmark(o.beam) o.beam = nil end stand_mirror(o, false) end
                    U.note(nil, "He tears the light from the mirrors. Light them again!", 3)
                end
            end
        end
    end
end)
local function fly_to(b, e, x, y, z, speed)
    local d, n = U.dir(e.pos, {x = x, y = y, z = z})
    local s = math.min(speed, n * 2.2)
    U.push(b.id, {gravity = 0, velocity = {x = d.x * s, y = d.y * s, z = d.z * s}})
end
DEF.mothking = {
    hp = 1300, near = 6, armour = 0.5, music = "m_mothking", after = "king", wait = {1.0, 1.9}, flies = true,
    taunt = "One flame, he said. Only one.",
    attacks = {
        {clip = "dive", len = 2.4, hits = {0.5, 1.22}, min = 0, max = 40, weight = 3, hit = function(b, a, i)
            local e = game.entity(b.id)
            if i == 1 then
                local p = U.nearest(e.pos)
                local t = p and game.entity(p).pos or e.pos
                a.at = {x = t.x, y = b.floor, z = t.z}
                floor_ring(b, t.x, t.z, 2.7, 0.72)
                game.sound("moth_wing", e.pos, 1)
                U.push(b.id, {gravity = 0, velocity = {x = (t.x - e.pos.x) / 0.7, y = (b.floor + 0.4 - e.pos.y) / 0.7, z = (t.z - e.pos.z) / 0.7}, seconds = 0.7})
                return
            end
            game.effect("ground_burst", U.up(a.at, 0.2)) game.sound("slam", a.at, 1) shake_all(4)
            strike_circle(b, a.at.x, a.at.z, 2.7, 26, 9)
        end},
        {clip = "dust", len = 2.5, hits = {1.0, 1.66}, min = 0, max = 40, weight = 2, hit = function(b)
            local e = game.entity(b.id)
            game.sound("moth_dust", e.pos, 1)
            for i = 1, 2 + b.phase do
                local p = i == 1 and U.nearest(e.pos)
                local x, z = U.turned(game.random(360), U.rand(1, 9), 0)
                local at = p and game.entity(p).pos or {x = b.q.pos[1] + x, y = b.floor, z = b.q.pos[3] + z}
                local from = U.up(e.pos, 1.5)
                local to = {x = at.x, y = b.floor + 0.2, z = at.z}
                game.shoot{from = from, dir = U.dir(from, to), speed = math.max(4, U.dist(from, to) / 0.7), life = 0.72, owner = b.id, model = "moth_dust", name = "dust"}
                floor_ring(b, to.x, to.z, 1.7, 0.7, U.COLOR.gloom)
                game.after(0.7, function()
                    for k = 0, 5 do game.after(k * 0.5, function() if B.now == b then if k % 2 == 0 then game.effect("dust_cloud", U.up(to, 0.4)) floor_ring(b, to.x, to.z, 1.7, 1.0, U.COLOR.gloom) end strike_circle(b, to.x, to.z, 1.7, 7, 1) end end) end
                end)
            end
        end},
        {clip = "shriek", len = 2.5, hits = {1.0}, min = 0, max = 40, weight = 1.4, hit = function(b)
            local e = game.entity(b.id)
            game.sound("moth_shriek", e.pos, 1) shake_all(5)
            for _, m in mirrors do      -- he puts one light out
                if m.lit and not b.open then if m.beam then game.unmark(m.beam) m.beam = nil end stand_mirror(m, false) U.note(nil, "His cry puts a mirror out.", 2.5) break end
            end
            if F.count("boss") < 3 + b.phase then
                for i = 1, 2 + b.phase do local x, z = U.turned(i * 90 + 30, 5, 0) F.make("moth", {b.q.pos[1] + x, b.floor + 1.6, b.q.pos[3] + z}, 0, {group = "boss", awake = true}) end
            end
        end},
    },
    begin = function(b)
        for _, m in mirrors do if m.beam then game.unmark(m.beam) m.beam = nil end stand_mirror(m, false) end
        U.note(nil, "The mirrors around the lamp are dark. A bolt of fire would wake them.", 5)
        b.around = 0
    end,
    think = function(b, e)
        if b.open then if e.pos.y > b.floor + 0.15 then U.push(b.id, {velocity = {x = 0, y = -4, z = 0}, seconds = 0.2}) end return end
        if b.state == "chase" then
            b.around += 0.1 * (b.phase > 1 and 0.55 or 0.38)
            local x, z = b.q.pos[1] + math.cos(b.around) * 6.5, b.q.pos[3] + math.sin(b.around) * 6.5
            fly_to(b, e, x, b.floor + 3.2 + math.sin(U.now() * 1.3) * 0.6, z, 7)
            local p = U.nearest(e.pos)
            if p then U.look(b.id, game.entity(p).pos) end
        end
    end,
    stop = function() for _, m in mirrors do if m.beam then game.unmark(m.beam) m.beam = nil end end end,
}
B.DEF = DEF

-- ------------------------------------------------------------------ what they share
function B.cancel(b) b.act = (b.act or 0) + 1 if game.motion(b.id) then game.set_motion(b.id, nil) end end
local function walls(b, on)
    for _, id in b.walls or {} do if game.entity(id) then game.remove(id) end end
    b.walls = {}
    if not on then return end
    local gates = b.q.gates or {}
    if b.q.gate then gates = {b.q.gate} end
    if b.q.door then gates = {b.q.door} end
    for _, g in gates do
        local w = b.q.gate_size or {3.4, 4, 3.4}
        local yaw = U.yaw_to(U.v(g), U.v(b.q.pos))
        table.insert(b.walls, game.spawn{kind = "platform", name = "wall of dark", pos = {g[1], g[2] - 0.2, g[3]}, size = w})
        table.insert(b.walls, game.spawn{kind = "gloom_wall", name = "wall of dark", pos = {g[1], g[2] - 0.2, g[3]}, yaw = yaw, model = "gloom_wall"})
    end
end
local function hud(b)
    local e = game.entity(b.id)
    local left = e and health.get(b.id) or 0
    for _, p in game.players() do game.ui_set(p, "boss", b.c.name) game.ui_set(p, "boss_hp", math.ceil(left / b.def.hp * 100)) end
end
function B.stop(b, keep)
    b = b or B.now
    if not b then return end
    if b.def.stop then b.def.stop(b) end
    if not keep and b.id and game.entity(b.id) then game.remove(b.id) end
    walls(b, false)
    F.clear("boss")
    U.hittable[b.id] = nil
    H.targets["boss"] = nil
    if b.c.hover then game.loop("hover", nil, {fade = 0.6}) end
    for _, p in game.players() do game.ui_set(p, "boss", nil) end
    B.now = nil
    L.boss = nil
end
function B.wound(b, amount, by)
    if B.now ~= b or b.dead then return end
    local e = game.entity(b.id)
    if not e then return end
    if b.open then amount *= 1.5 else amount *= b.def.armour end
    game.float_text(U.up(e.pos, b.c.height * 0.7), tostring(math.floor(amount + 0.5)), {color = b.open and "#ffe28a" or "#b8c4d0", size = b.open and 42 or 26, seconds = 0.8})
    game.damage(b.id, amount, by)
    if b.dead or B.now ~= b then return end
    hud(b)
    if b.phase == 1 and health.get(b.id) < b.def.hp * 0.5 then
        b.phase = 2
        if b.def.half then b.def.half(b) end
        U.note(nil, "It is angry now.", 2.5)
    end
end
function B.start(q, name)
    if B.now or S.busy then return end
    local def, c = DEF[name], C.bosses[name]
    local b = {name = name, def = def, c = c, q = q, floor = q.pos[2], phase = 1, state = "wake", till = U.now() + 3.4, ready = U.now() + 4, act = 0, pulse = U.now() + 9, around = 0}
    B.now = b
    L.boss = def.music
    local at = q.spawn and U.v(q.spawn) or U.v(q.pos)
    if def.flies then at = U.up(at, 6) end
    local p = U.nearest(U.v(q.pos))
    b.id = game.spawn{kind = "boss", name = c.name, pos = at, yaw = p and U.yaw_to(at, game.entity(p).pos) or 0, rig = Look.rig(c.rig), props = {hp = def.hp, max_hp = def.hp, keep = true}}
    game.set_movement({walk = c.walk, run = c.run, height = math.min(c.height, 3.6), width = c.width, jump = 0, step = 0.6, gravity = 18}, b.id)
    U.wake(b.id)
    if c.steps then U.steps(b.id, c.steps) end
    if c.hover then game.loop("hover", c.hover, {at = b.id, volume = 0.5, fade = 0.8}) end
    game.light(b.id, 12, {color = c.glow or "#b4e4da", strength = 0.8, flicker = 0.3, height = c.height * 0.55, ahead = 0.6})
    if def.flies then U.push(b.id, {gravity = 0, velocity = {x = 0, y = -0.8, z = 0}, seconds = 3}) end
    if def.begin then def.begin(b) end
    walls(b, true)
    H.targets["boss"] = function() local e = B.now == b and game.entity(b.id) return e and U.up(e.pos, c.height * 0.5) end
    U.hittable[b.id] = function(by, how, amount)
        if how == "blast" and b.name == "vane" and not b.open then amount *= 1.6 end
        if how == "tide" and b.name == "cinder" then amount *= 3 end
        local e = game.entity(b.id)
        if e then game.effect("hit_spark", U.up(e.pos, 1.6)) game.sound(c.hit, e.pos, 1) end
        B.wound(b, amount, by)
    end
    local voice = {bellringer = "bell_toll", cinder = "cinder_roar", vane = "vane_screech", mothking = "moth_shriek"}
    game.sound(voice[name], at, 1)
    U.banner(c.name, def.taunt, 4)
    shake_all(3)
    hud(b)
    if name == "cinder" then U.act(b.id, "roar", 2.5) elseif name == "mothking" then U.act(b.id, "shriek", 2.5) elseif name == "bellringer" then U.act(b.id, "toll", 3.3) end
    game.track("boss_" .. name, p)
end
local function attack(b, a, e, target)
    b.state = "attack"
    b.act += 1
    local mine = b.act
    game.stop(b.id)
    if target then U.face(b.id, game.entity(target).pos) end
    local mark = {}
    for k, v in a do mark[k] = v end
    U.act(b.id, a.clip, a.len)
    if a.note and not b["told_" .. a.clip] then b["told_" .. a.clip] = true U.note(nil, a.note, 3) end
    if a.start then a.start(b, mark) end
    for i, t in a.hits do game.after(t, function() if B.now == b and b.act == mine and game.entity(b.id) then a.hit(b, mark, i) end end) end
    b.till = U.now() + a.len
    b.last = a.clip
end
kit.on("death", function(id, by)
    local b = B.now
    if not b then return end
    if id == b.id then
        b.dead = true
        B.cancel(b)
        game.stop(id)
        U.rest(id)
        game.label(id, nil)
        game.play(id, "dead")
        if b.def.flies then U.push(id, {velocity = {x = 0, y = -3, z = 0}, seconds = 2}) end
        local at = game.entity(id).pos
        B.stop(b, true)
        L.silent = true
        shake_all(6)
        game.sound(({bellringer = "bell_toll", cinder = "cinder_crack", vane = "vane_screech", mothking = "moth_shriek"})[b.name], at, 1)
        T.drop(at, 14)
        S.set("boss_" .. b.name)
        for i = 1, 6 do game.after(i * 0.55, function() if game.entity(id) then game.effect("gloom_die", U.up(game.entity(id).pos, U.rand(0.4, 2.5))) end end) end
        game.after(5.2, function() L.silent = nil if game.entity(id) then game.effect("lamp_burst", U.up(game.entity(id).pos, 1)) game.remove(id) end end)
        game.track("beat_" .. b.name, by)
        if B.on_won[b.name] then B.on_won[b.name](at, by) end
    end
end)
-- the arena wakes when somebody walks in; it sleeps again when nobody is left standing
game.every(0.1, function()
    if S.busy or not S.started then return end
    local b = B.now
    if not b then
        for _, q in T.by_kind.boss_arena or {} do
            local name = q.boss or q.what
            if not S.done["boss_" .. name] and (name ~= "mothking" or S.flames.gale) then
                for _, p in game.players() do
                    local e = game.entity(p)
                    if e and not e.props.dead and math.abs(e.pos.y - q.pos[2]) < 2 and U.flat(e.pos, U.v(q.pos)) < q.radius - 2.2 then B.start(q, name) return end
                end
            end
        end
        return
    end
    local e = b.id and game.entity(b.id)
    if not e then B.stop(b) return end
    local target, far = nil, nil
    for _, p in game.players() do
        local t = game.entity(p)
        if t and not t.props.dead and U.flat(t.pos, U.v(b.q.pos)) < b.q.radius + 14 and math.abs(t.pos.y - b.floor) < 12 then
            local d = U.flat(t.pos, e.pos)
            if not far or d < far then target, far = p, d end
        end
    end
    if not target then
        b.alone = (b.alone or 0) + 0.1
        if b.alone > 2.5 then B.stop(b) end
        return
    end
    b.alone = 0
    if S.paused and b.state == "chase" then if game.walking(b.id) then game.stop(b.id) end return end
    local now = U.now()
    -- a boss is solid: whoever stands in its body is pushed out of it
    local body = b.c.width * 0.5 + 0.35
    for _, p in game.players() do
        local t = game.entity(p)
        local d = t and not t.props.dead and math.abs(t.pos.y - e.pos.y) < 2 and U.flat(t.pos, e.pos)
        if d and d < body and now > (H.list[p] and H.list[p].shoved or 0) then      -- softly at the edge, harder further in
            local x, z = U.turned(d > 0.1 and U.yaw_to(e.pos, t.pos) or e.yaw, (body - d) * 9, 0)
            H.push(p, {velocity = {x = x, y = 0, z = z}, seconds = 0.2})
        end
    end
    if b.def.think and b.def.think(b, e) then return end
    if b.state == "wake" or b.state == "attack" then if now < b.till then return end
        if b.state == "attack" then b.ready = now + U.rand(b.def.wait[1], b.def.wait[2]) / (b.phase > 1 and 1.35 or 1) end
        b.state = "chase"
    elseif b.state == "open" then
        if now < b.till then return end
        local c = b.closing
        closed(b)
        if c then b.closing = nil c() b.ready = now + 1.6 end
        return
    end
    if now > b.ready then
        local list, sum = {}, 0
        for _, a in b.def.attacks do
            if far >= a.min and far <= a.max and (a.phase or 1) <= b.phase then
                local w = a.weight * (b.last == a.clip and 0.35 or 1)
                sum += w
                table.insert(list, {a, w})
            end
        end
        local r = game.random() * sum
        for _, l in list do r -= l[2] if r <= 0 then attack(b, l[1], e, target) return end end
    end
    if b.def.flies then return end
    if far < b.def.near then
        if game.walking(b.id) then game.stop(b.id) end
        U.look(b.id, game.entity(target).pos)
    elseif now > (b.step or 0) then b.step = now + 1.1 game.follow(b.id, target, b.def.near * 0.8, {later = true, run = b.phase > 1 or far > 7}) end
end)
return B
