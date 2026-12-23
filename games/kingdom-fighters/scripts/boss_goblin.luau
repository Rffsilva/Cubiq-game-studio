-- world: none
-- The goblins' yards (Snaggle, Fenwick, Gutrot, Mazka: field_boss.gd) and their god Skrabba (skrabba_fight.gd).
local DB = require("db")
local F = require("fight")
local Boss = require("boss")
local G = Boss.geo
local V, d2, within, ring, toward, line = G.V, G.d2, G.within, G.ring, G.toward, G.line
local ZERO = V(0, 0, 0)
local random = math.random
local K = {}

-- ---- Snaggle: under the mud to whoever stood still longest, and piglets that leave mud
K.goblin_snaggle = {
    init = function(R)
        R.timer, R.state, R.mud, R.still, R.last = 660, "idle", {}, {}, {}
    end,
    summon = function(R, unit, n)
        for k = 0, n - 1 do if R:count("piglet") < 6 then R:add("piglet", ring(R:at(R.boss), k + R.tick % 7, 7, 90)) end end
        return true
    end,
    fallen = function(R, f)
        if f.unit == "piglet" then
            local at = R:at(f)
            table.insert(R.mud, {pos = at, ticks = 600, id = R:show("mud", at, 90)})
        end
    end,
    step = function(R, f)
        for _, p in R:people() do
            local at, last = R:at(p), R.last[p.id]
            R.still[p.id] = last and within(at, last, 6) and (R.still[p.id] or 0) + 2 or 0
            R.last[p.id] = at
        end
        R:expire(R.mud)
        if R:every(20) then for _, m in R.mud do for _, p in R:people() do if within(R:at(p), m.pos, R:r(90)) then R:status(p, "slowed") end end end end
        R.timer -= 2
        if R.state == "idle" then
            if R.timer > 0 or #R:people() == 0 then return end
            for _, p in R:people() do if not R.prey or (R.still[p.id] or 0) > (R.still[R.prey.id] or 0) or R.prey.dead then R.prey = p end end
            R.state, R.timer, R.hump = "under", 150, R:at(f)
            R:event("burrow_start", R.hump)
            R.hump_id = R:show("hump", R.hump, 60)
        end
        if R.timer > 30 then R.hump = toward(R.hump, R:at(R.prey), 14)
        elseif not R.rung then
            R.rung = true
            R:event("burrow_bell", R.hump)
            R:warn(R.hump, 110, R.timer)
        end
        R:put(f, R.hump)
        R:move_thing(R.hump_id, R.hump)
        R:vanish(true)
        if R.timer <= 0 then
            R:unshow(R.hump_id)
            R.state, R.timer, R.rung, R.prey = "idle", R:low(35) and 440 or 660, nil, nil
            R:vanish(false)
            R:wait(90)
            R:burst(R.hump, 110, 16)
            R:event("burrow_erupt", R.hump)
        end
    end,
}

-- ---- Fenwick: ten trap plates for the whole fight; he keeps to his platform behind them
K.goblin_fenwick = {
    init = function(R)
        R.plates = {}
        for k = 0, 9 do
            local kind = ({"spike", "net", "bounce"})[k % 3 + 1]
            local at = ring(ZERO, k * 7 % 10, 10, 140 + k % 3 * 90 + random(-20, 20))
            table.insert(R.plates, {pos = at, kind = kind, rearm = 0, id = R:show("plate_" .. kind, at, 40)})
        end
    end,
    step = function(R, f)
        local at = R:at(f)
        if not within(at, ZERO, 80) and not f.act then R:put(f, toward(at, ZERO, 6)) end
        for _, plate in R.plates do
            plate.rearm = math.max(0, plate.rearm - 2)
            if plate.rearm > 0 then continue end
            for _, s in F.all(R.place) do
                if s.dead or not within(R:at(s), plate.pos, R:r(40)) then continue end
                plate.rearm = 240
                R:event("plate_" .. plate.kind, plate.pos)
                if plate.kind == "spike" then R:hurt(s, s == f and 4 or 12)
                elseif s == f then break
                elseif plate.kind == "net" then R:status(s, "rooted")
                else
                    local d = line(plate.pos, R:at(s))
                    F.push(s, {x = d.x, y = 0, z = d.z}, 180, 14)
                end
                break
            end
        end
    end,
}

-- ---- Gutrot: the throne charges; one of the yard's posts jams it and costs it a wheel
local WHEELS = {8, 11, 14}
K.goblin_gutrot = {
    init = function(R)
        R.timer, R.state, R.wheels, R.posts = 420, "idle", 3, {}
        for k = 0, 3 do
            local at = ring(ZERO, k * 2 + 1, 8, 230)
            table.insert(R.posts, {pos = at, id = R:show("post", at, 35)})
        end
    end,
    step = function(R, f)
        R.timer -= 2
        local at, prey = R:at(f), R:nearest(R:at(f))
        if R.state == "idle" then
            if R.wheels == 0 then if not f.mark then R:mark(25, 60000) end return end
            if R.timer > 0 or not prey then return end
            R.state, R.timer = "aim", 60
            R:rest_boss(true)
            R:event("charge_aim", at)
        elseif R.state == "aim" then
            if prey and R.timer > 30 then R.dir = line(at, R:at(prey)) f.yaw = math.atan2(R.dir.z, R.dir.x)
            elseif not R.locked then R.locked = true R:warn_line(at, at + R.dir * 900, 70, 30) end
            if R.timer <= 0 then R.state, R.gone, R.struck, R.locked = "charge", 0, {}, nil end
        elseif R.state == "charge" then
            local speed = WHEELS[R.wheels] * 2
            local to = at + R.dir * speed
            for _, post in R.posts do
                if within(to, post.pos, R:r(91)) then
                    R.wheels -= 1
                    R.state, R.timer = "jam", 240
                    R:mark(50, 240)
                    R:event("jam", at, R.wheels > 0 and "The throne jams: a wheel breaks! Hit him now." or "The last wheel is gone. The throne will not charge again.")
                    return
                end
            end
            R.gone += speed
            if not within(to, ZERO, R.radius - 60) or R.gone >= 900 then R.state, R.timer = "recover", 90 R:event("charge_end", at) return end
            R:put(f, to)
            for _, p in R:people() do if not R.struck[p.id] and within(R:at(p), to, R:r(70)) then R.struck[p.id] = true R:hurt(p, 20) end end
        elseif R.timer <= 0 then
            R.state, R.timer = "idle", 420
            R:rest_boss(false)
            R:wait(30)
        end
    end,
}

-- ---- Mazka: six fires feed her; three hits put one out, the one out longest burns again
K.goblin_mazka = {
    init = function(R)
        R.fires = {}
        for k = 0, 5 do local at = ring(ZERO, k, 6, 300) table.insert(R.fires, {f = R:add("ritual_fire", at), pos = at, hits = 0, out = 0, lit = true}) end
    end,
    step = function(R, f)
        local lit, oldest = 0, nil
        for _, fire in R.fires do
            if fire.lit then
                fire.hits += #R:hits_on(fire.f)
                if fire.hits >= 3 or not R:lives(fire.f) then
                    fire.lit, fire.out = false, 0
                    R:kill(fire.f)
                    R:event("fire_out", fire.pos)
                end
            else
                fire.out += 2
                if not oldest or fire.out > oldest.out then oldest = fire end
            end
            if fire.lit then lit += 1 end
        end
        if R:every(1200) and oldest then
            oldest.lit, oldest.hits, oldest.f = true, 0, R:add("ritual_fire", oldest.pos)
            R:event("fire_relit", oldest.pos)
        end
        if lit > 0 and R:every(30) then R:buff("mazka/fire_fury") end
        if lit == 0 and R.lit ~= 0 then R:event("fires_out", nil, "The fires are out: she can be hurt!") end
        R.lit = lit
    end,
}

-- ---- Skrabba, the Hoard Mother
local function offering(R, f, g)
    if R:every(g.cart_every, 2, R.pt) and #R.carts < g.cart_max then
        local from = ring(ZERO, (R.eaten + R.stopped + #R.carts) % 3 * 2 + 1, 8, R.radius - 150)
        table.insert(R.carts, {f = R:add("offering_cart", from), pos = from})
        R:event("cart_in", from)
    end
    for i = #R.carts, 1, -1 do
        local c = R.carts[i]
        if not R:lives(c.f) then
            R.stopped += 1
            table.remove(R.carts, i)
            R:event("cart_broken", c.pos)
            continue
        end
        c.pos = toward(c.pos, ZERO, g.cart_speed * 2)
        R:put(c.f, c.pos)
        if within(c.pos, ZERO, g.cart_mouth_px) then
            R.eaten += 1
            R:event("cart_eaten", c.pos)
            R:heal(g.cart_heal_percent)
            R:kill(c.f)
            table.remove(R.carts, i)
        end
    end
end
local function pit(R, f, g)
    if R:every(g.geyser_every, 0, R.pt) then
        for _ = 1, g.geysers do
            local at
            for _ = 1, 8 do
                at = V(random(-1300, 1300), 0, random(-1000, 1000))
                if math.abs(at.x) > g.lane_half_px and math.abs(at.z) > g.lane_half_px then break end
            end
            R:strike("geyser", at, g.geyser_telegraph, g.geyser_radius, g.geyser_percent)
        end
    end
    if R:every(g.larva_every, 0, R.pt) and #R.larvae < g.larva_max then
        for k = 0, 1 do
            local at = ring(ZERO, k * 3 + R.pt // g.larva_every, 8, 220)
            table.insert(R.larvae, {f = R:add("bomb_larva", at), pos = at, ticks = g.larva_fuse})
        end
    end
    for i = #R.larvae, 1, -1 do
        local l = R.larvae[i]
        if not R:lives(l.f) then table.remove(R.larvae, i) R:event("larva_broken", l.pos) continue end
        local prey = R:nearest(l.pos)
        if prey then l.pos = toward(l.pos, R:at(prey), 2) R:put(l.f, l.pos) end
        if l.ticks <= 60 and not l.told then l.told = true game.ring(l.f.id, R:r(g.larva_radius) / R.inv, {color = "#ff4020", seconds = 1}) end
        l.ticks -= 2
        if l.ticks <= 0 then
            R:burst(l.pos, g.larva_radius, g.larva_percent)
            R:event("larva_burst", l.pos)
            R:kill(l.f)
            table.remove(R.larvae, i)
        end
    end
end
local function hands(R, f, g)
    for _, h in R.hands do
        if not R:lives(h.f) then continue end
        h.timer -= 2
        local prey = h.timer <= 0 and R:nearest(h.pos)
        if not prey then continue end
        h.timer = g.hand_every
        local aim = R:at(prey)
        if h.kind == "slam" then R:strike("slam", aim, g.hand_telegraph, g.hand_radius, g.hand_percent)
        elseif h.kind == "clap" then for _, s in {-170, 170} do R:strike("clap", aim + V(s, 0, 0), g.hand_telegraph, g.hand_radius * 0.75, g.hand_percent) end
        else for j = 1, 5 do R:strike("sweep", toward(h.pos, aim, 140 * j), g.hand_telegraph + (j - 1) * 6, g.hand_radius * 2 / 3, g.hand_percent) end end
        R:event("hand_strike", h.pos)
    end
end
local function hoard(R, f, g)
    local glint
    for _, p in R.plates do
        if R:lives(p.f) then
            if p.order == R.plate then glint = p else p.f.foes.safe = true end
        end
    end
    if not glint and R.plate < g.plates then
        R.plate += 1
        R:event("plate_broken")
        return
    end
    if glint then
        glint.f.foes.safe, glint.f.safe = nil, nil
        if R:every(30) then game.ring(glint.f.id, 1.1, {color = "#ffe060", seconds = 0.6, size = 5}) end
    end
    f.foes.safe = R.plate < g.plates or nil
    if R:every(g.coin_every, 0, R.pt) and #R.coins < g.coins_max then
        local at = V(random(-1100, 1100), 0, random(-800, 800))
        table.insert(R.coins, {pos = at, id = R:show("coin", at, g.coin_px)})
    end
    for i = #R.coins, 1, -1 do
        for _, p in R:people() do
            if within(R:at(p), R.coins[i].pos, R:r(g.coin_px)) then
                R.shiny[p.id] = g.shiny_ticks
                R:buff("skrabba/shiny", p)
                R:event("coin", R.coins[i].pos)
                R:unshow(R.coins[i].id)
                table.remove(R.coins, i)
                break
            end
        end
    end
    for _, p in R:people() do
        local left = R.shiny[p.id]
        if left then
            R.shiny[p.id] = left > 2 and left - 2 or nil
            if R:every(g.shiny_hunt_every, 0, R.pt) then R:strike("hunt", R:at(p), g.hand_telegraph, g.shiny_hunt_radius, g.shiny_hunt_percent) end
        end
    end
end
-- The slow orbit of a light round the middle.
local function orbit(R, ticks, r) local a = R.pt % ticks / ticks * 6.28319 return V(math.cos(a) * r, 0, math.sin(a) * r * 0.6) end
local function heart(R, f, g)
    local singing = R.pt % (g.lullaby_ticks + g.silence_ticks) < g.lullaby_ticks
    R.ring = orbit(R, g.ring_orbit_ticks, g.ring_orbit_px)
    R.ring_id = R.ring_id or R:show("light", R.ring, g.ring_px)
    R:move_thing(R.ring_id, R.ring)
    R:shrink()
    if singing ~= R.singing then
        R.singing = singing
        R:event(singing and "lullaby" or "silence", nil, singing and "She sings: stay in the ring of light, and strike!" or "She falls silent. Nothing hurts her now.")
    end
    f.foes.safe = not singing or nil
    if singing and R:every(20, 0, R.pt) then
        for _, p in R:people() do
            if not within(R:at(p), R.ring, R:r(g.ring_px)) then
                R:status(p, "slowed")
                if R:every(60, 0, R.pt) then R:hurt(p, g.dream_percent) end
            end
        end
    end
end
K.goblin_skrabba = {
    god = "skrabba",
    lines = {"1. The Offering: break the carts' wheels before she eats them.", "2. The Pit Opens: stay on the planks, break the larvae.", "3. Many Hands: break the hands and their patterns stop.",
        "4. The Hoard: break the glinting plate. Coins make you Shiny.", "5. The Heart of the Heap: stay in the ring of light while she sings."},
    down_line = "Skrabba, the Hoard Mother, is down. The goblins stop cheering. Her chest is open to you.",
    reset = function(R)
        R.eaten, R.stopped, R.carts, R.larvae, R.hands, R.plates, R.plate, R.coins, R.shiny = 0, 0, {}, {}, {}, {}, 0, {}, {}
        R.singing, R.ring_id = nil, nil
    end,
    arm = function(R)
        local g = R.god
        if R.phase == 2 then for _, a in {{V(-1300, 0, 0), V(1300, 0, 0)}, {V(0, 0, -1300), V(0, 0, 1300)}} do R:bar(nil, "plank", a[1], a[2]) end
        elseif R.phase == 3 then
            for k = 0, g.hands - 1 do
                local at = ring(ZERO, k, g.hands, g.hand_ring_px)
                table.insert(R.hands, {f = R:add("skrabba_hand", at, {variant = k}), pos = at, timer = g.hand_every * (k + 1) / g.hands, kind = ({"slam", "sweep", "clap"})[k % 3 + 1]})
            end
        elseif R.phase == 4 then
            local order = {}
            for k = 0, g.plates - 1 do table.insert(order, random(#order + 1), k) end
            for k = 0, g.plates - 1 do
                local at = ring(ZERO, k, g.plates, g.plate_ring_px)
                table.insert(R.plates, {f = R:add("gold_plate", at), order = order[k + 1]})
            end
        end
    end,
    step = function(R, f) (({offering, pit, hands, hoard, heart})[R.phase])(R, f, R.god) end,
    finished = function(R)
        local g = R.god
        if R.phase == 1 then return R.eaten >= g.carts_to_eat
        elseif R.phase == 2 then return R.pt >= g.pit_ticks
        elseif R.phase == 3 then for _, h in R.hands do if R:lives(h.f) then return false end end return true
        elseif R.phase == 4 then return R.plate >= g.plates end
        return false
    end,
}
return K
