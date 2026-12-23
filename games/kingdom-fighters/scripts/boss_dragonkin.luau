-- world: none
-- The dragonkin's yards (Skaldrake, Emberquill, Ossuun, Vael: dragonkin_boss.gd) and their god Aurelion, the
-- Sky-Father (aurelion_fight.gd).
local F = require("fight")
local Boss = require("boss")
local G = Boss.geo
local V, d2, within, ring, toward, line, seg2, dir = G.V, G.d2, G.within, G.ring, G.toward, G.line, G.seg2, G.dir
local ZERO = V(0, 0, 0)
local random = math.random
local K = {}

-- ---- shadows: each follows its prey, locks, then crashes down
local function shadow(R, prey, at, ticks, radius)
    table.insert(R.shadows, {pos = at, ticks = ticks, prey = prey, id = R:show("shadow", at, radius)})
end
local function shadows(R, radius, percent)
    for _, s in R.shadows do
        if s.ticks > 38 then if not s.prey.dead then s.pos = toward(s.pos, R:at(s.prey), 10) R:move_thing(s.id, s.pos) end
        elseif not s.locked then s.locked = true R:warn(s.pos, radius, s.ticks) end
    end
    R:expire(R.shadows, function(s) R:burst(s.pos, radius, percent) R:event("shadow_land", s.pos) end)
end
local function landing_spot(R, f, margin)
    local prey = R:nearest(R:at(f))
    local at = prey and R:at(prey) or ZERO
    return within(at, ZERO, R.radius - margin) and at or toward(ZERO, at, R.radius - margin)
end
local function drop_all(R) for _, s in R.shadows do R:unshow(s.id) end R.shadows = {} end

K.dragonkin_skaldrake = {
    init = function(R) R.state, R.timer, R.shadows, R.drops = "ground", 780, {}, 0 end,
    step = function(R, f)
        shadows(R, 95, 16)
        R.timer -= 2
        local up = R.state == "rise" or R.state == "air" or R.state == "land"
        if up then R:vanish(true) end
        if R.state == "ground" then
            if R.timer <= 0 and #R:people() > 0 then
                R.state, R.timer = "rise", 60
                R:event("drake_rise", R:at(f), "Skaldrake climbs out of sight. Watch the ground.")
            end
        elseif R.state == "rise" then if R.timer <= 0 then R.state, R.timer, R.drops = "air", 480, 0 end
        elseif R.state == "air" then
            if R:every(80, 10, 480 - R.timer) then
                for _, p in R:people() do
                    if #R.shadows < 10 then shadow(R, p, R:at(p), 80, 95) end
                    if R:low(40) and #R.shadows < 10 then shadow(R, p, ring(R:at(p), R.drops, 6, 140), 100, 95) end
                end
                R.drops += 1
                R:event("shadows")
            end
            if R.timer <= 0 then
                R.state, R.timer, R.spot = "land", 90, landing_spot(R, f, 120)
                R:warn(R.spot, 210, 90)
                R:event("drake_dive", R.spot)
            end
        elseif R.state == "land" then
            if R.timer <= 0 then
                R:put(f, R.spot)
                R:vanish(false)
                R:burst(R.spot, 210, 26)
                R.state, R.timer = "exposed", 300
                R:wait(60)
                R:mark(40, 300)
                drop_all(R)
                R:event("drake_crash", R.spot, "Skaldrake crashes down! Hit him while he catches his breath.")
            end
        elseif R.timer <= 0 then R.state, R.timer = "ground", R:low(40) and 540 or 780 end
    end,
}

-- ---- Emberquill: cones of fire that leave the yard burning
local function in_cone(from, d, at)
    local x, z = at.x - from.x, at.z - from.z
    local along = x * d.x + z * d.z
    return along > 0 and along <= 560 and math.abs(x * d.z - z * d.x) <= 50 + along * 0.34
end
K.dragonkin_emberquill = {
    init = function(R) R.timer, R.cones, R.fires = 320, {}, {} end,
    step = function(R, f)
        R:expire(R.fires)
        if R:every(30) then for _, p in R:people() do for _, fire in R.fires do if within(R:at(p), fire.pos, R:r(70)) then R:hurt(p, 3) break end end end end
        R.timer -= 2
        if R.timer > 0 then return end
        local angry, from = R:low(50), R:at(f)
        if #R.cones == 0 then
            local prey = R:nearest(from)
            if not prey then return end
            if f.act then F.cancel(f) end
            R:wait(132)
            R.queue = {}
            local a = math.atan2(R:at(prey).z - from.z, R:at(prey).x - from.x)
            f.yaw, R.timer, R.from = a, 72, from
            for k = 0, angry and 1 or 0 do
                table.insert(R.cones, dir(a + k * 0.611))
                local d = R.cones[#R.cones]
                F.telegraph(R.place, {kind = "cone", pos = R:m(from), dir = {x = d.x, y = 0, z = d.z}, reach = 560 / R.inv * 40, half = 50 / R.inv * 40, cone = 34}, 72, {src = f})
            end
            R:event("breath_aim", from, "Emberquill draws breath: get out of the cone.")
            return
        end
        for _, d in R.cones do
            F.emit("breath", R:m(R.from), {x = d.x, y = 0, z = d.z}, 560 / R.inv * 40, "fire", 0.7)
            for _, p in R:people() do if in_cone(R.from, d, R:at(p)) then R:hurt(p, 22) end end
            for j = 0, 4 do
                local at = R.from + d * (110 + j * 100)
                if within(at, ZERO, R.radius + 80) then
                    if #R.fires >= 16 then R:unshow(R.fires[1].id) table.remove(R.fires, 1) end
                    table.insert(R.fires, {pos = at, ticks = 1500, id = R:show("fire", at, 70)})
                end
            end
        end
        R:event("breath", R.from + R.cones[1] * 200)
        R.cones, R.timer = {}, angry and 220 or 320
    end,
}

-- ---- Ossuun: eggs all fight long; one that is not broken hatches a wyrmling
local function lay(R, k, n, ticks) local at = ring(ZERO, k, n, 330) table.insert(R.eggs, {f = R:add("dragon_egg", at), pos = at, ticks = ticks}) R.laid += 1 end
K.dragonkin_ossuun = {
    init = function(R)
        R.timer, R.eggs, R.laid = 840, {}, 0
        for k = 0, 3 do lay(R, k * 2 + 1, 8, 1500 - k * 120) end
    end,
    summon = function(R, unit, n)
        for k = 0, n - 1 do if R:count("wyrmling") < 8 then R:add("wyrmling", ring(R:at(R.boss), k + R.tick % 7, 7, 100)) end end
        return true
    end,
    step = function(R, f)
        R.timer -= 2
        if R.timer <= 0 then
            R.timer = 840
            if #R.eggs < 6 then lay(R, (R.laid * 3 + 1) % 9, 9, 1500) R:event("egg_laid") end
        end
        for i = #R.eggs, 1, -1 do
            local e = R.eggs[i]
            if not R:lives(e.f) then table.remove(R.eggs, i) R:event("egg_broken", e.pos) continue end
            e.ticks -= 2
            if e.ticks <= 0 then
                table.remove(R.eggs, i)
                R:kill(e.f)
                if R:count("wyrmling") < 8 then R:add("wyrmling", e.pos) end
                R:event("egg_hatch", e.pos, "An egg hatches! Break the eggs early.")
            end
        end
    end,
}

-- ---- Vael: stand still and you freeze, hurry and the ice breaks: walk
K.dragonkin_vael = {
    init = function(R) R.cold, R.crack, R.still, R.last, R.holes = {}, {}, {}, {}, {} end,
    step = function(R, f)
        R:expire(R.holes)
        for _, p in R:people() do
            local id, at = p.id, R:at(p)
            local last = R.last[id] or at
            local step = (math.abs(at.x - last.x) + math.abs(at.z - last.z)) / 2
            R.last[id] = at
            R.still[id] = step <= 3 and (R.still[id] or 0) + 2 or 0
            local cold, crack = R.cold[id] or 0, R.crack[id] or 0
            cold = R.still[id] >= 20 and cold + 4 or math.max(0, cold - 6)
            crack = step > 8 and crack + 12 or math.max(0, crack - 2)
            if cold >= 300 then
                cold = 90
                R:hurt(p, 12)
                R:status(p, "rooted")
                R:event("frozen", at, "Frozen! Keep walking: stand still and the cold takes you.")
            elseif cold >= 150 and R:every(30) then game.ring(id, 0.9, {color = "#90e0ff", seconds = 0.6, size = 3 + cold / 60}) end
            if crack >= 240 then
                crack = 0
                if #R.holes >= 10 then R:unshow(R.holes[1].id) table.remove(R.holes, 1) end
                table.insert(R.holes, {pos = at, ticks = 300, id = R:show("hole", at, 85)})
                R:event("ice_crack", at, "The ice cracks under you! Not so fast.")
            end
            R.cold[id], R.crack[id] = cold, crack
            if R:every(30) then for _, h in R.holes do if within(at, h.pos, R:r(85)) then R:hurt(p, 5) R:status(p, "slowed") break end end end
        end
    end,
}

-- ---- Aurelion, the Sky-Father
local function up(R, f, g) R.sky, R.timer = true, R.phase == 1 and g.air_ticks or g.sky_ticks R:event("drake_rise", R:at(f)) end
local function dive(R, f, g)
    R.spot = landing_spot(R, f, 150)
    R.fall = g.land_ticks
    R:warn(R.spot, g.crash_radius, g.land_ticks)
    R:event("drake_dive", R.spot, "Aurelion dives! Leave the gold ring.")
end
-- In the sky, falling, or on the ground where he can be hit.
local function flight(R, f, g, above)
    shadows(R, g.shadow_radius, g.shadow_percent)
    R.timer -= 2
    if not R.sky then if R.timer <= 0 then up(R, f, g) end return end
    R:vanish(true)
    if R.fall then
        R.fall -= 2
        if R.fall > 0 then return end
        R.fall, R.sky, R.timer = nil, false, R.phase == 1 and g.ground_ticks or g.last_ground_ticks
        R:put(f, R.spot)
        R:vanish(false)
        R:burst(R.spot, g.crash_radius, g.crash_percent)
        R:wait(60)
        R:mark(40, 300)
        drop_all(R)
        R.crashes += 1
        R:event("drake_crash", R.spot)
    elseif R.timer <= 0 then dive(R, f, g)
    else above() end
end
local function wave(R, g)
    R.called += 1
    R.brood = {}
    for k = 0, g.wave_size - 1 do table.insert(R.brood, R:add("wyrmling", ring(ZERO, k, g.wave_size, 520))) end
    R:event("wave", nil, "Wave " .. R.called .. " of the brood.")
end
local function standing(R, list) local n = 0 for _, e in list do if R:lives(e.f or e) then n += 1 end end return n end
local PHASE = {
    function(R, f, g)
        flight(R, f, g, function()
            if R:every(g.drop_every, 10, g.air_ticks - R.timer) then for _, p in R:people() do shadow(R, p, R:at(p), g.shadow_ticks, g.shadow_radius) end R:event("shadows") end
        end)
    end,
    function(R, f, g) -- The Storm
        R.timer -= 2
        if R.timer <= 0 then
            R.timer = g.arc_every
            for k, a in R.rods do
                local b = R.rods[k % #R.rods + 1]
                if R:lives(a.f) and R:lives(b.f) then
                    table.insert(R.arcs, {a = a.pos, b = b.pos, ticks = g.arc_telegraph})
                    R:warn_line(a.pos, b.pos, g.arc_half_px, g.arc_telegraph)
                end
            end
            R:event("arcs", nil, "Lightning arcs between the rods: stay off the lines.")
        end
        R:expire(R.arcs, function(c)
            for _, p in R:people() do if seg2(R:at(p), c.a, c.b) <= R:r(g.arc_half_px) ^ 2 then R:hurt(p, g.arc_percent) end end
            F.emit("arc", R:m(c.a), R:m(c.b), "lightning")
            R:event("arc_strike", (c.a + c.b) * 0.5)
        end)
        if R:every(g.bolt_every, 0, R.pt) then for _, p in R:people() do R:strike("bolt", R:at(p), g.arc_telegraph, g.bolt_radius, g.bolt_percent) end end
    end,
    function(R, f, g) -- The Wing
        if R:every(g.gust_every, g.gust_every - g.gust_warn, R.pt) then
            R.gust = g.gust_ticks + g.gust_warn
            R.wind = dir((R.pt // g.gust_every * 3 + 1) * 6.28319 / 16)
            R:event("gust_warn", nil, "A gust is coming: dig in, and keep off the rim.")
        end
        R.gust = math.max(0, R.gust - 2)
        local strong = R.gust > 0 and R.gust <= g.gust_ticks
        for _, p in R:people() do
            local at = R:at(p)
            local to = at + R.wind * (g.wind_px * (strong and g.gust_mult or 1) * 2 / g.wind_every)
            if within(to, ZERO, R.radius - 20) then R:put(p, to) end
            if R:every(60, 0, R.pt) and not within(at, ZERO, R.radius - g.rim_px) then R:hurt(p, g.rim_percent) end
        end
        if R:every(40, 0, R.pt) then for k = -1, 1 do R:wind_streak(R.wind, V(-R.wind.z, 0, R.wind.x) * (k * 450), strong) end end
        for _, pin in R.pins do
            if not R:lives(pin.f) then continue end
            pin.timer -= 2
            local prey = pin.timer <= 0 and R:nearest(pin.pos)
            if prey then
                pin.timer = g.pinion_every
                for j = 1, 5 do R:strike("sweep", toward(pin.pos, R:at(prey), 140 * j), g.pinion_telegraph + (j - 1) * 6, 70, g.pinion_percent) end
                R:event("hand_strike", pin.pos)
            end
        end
    end,
    function(R, f, g) -- Brood and Beam
        if standing(R, R.brood) == 0 and R.called > R.cleared then
            R.cleared = R.called
            if R.cleared < g.waves then wave(R, g) end
        end
        R.flip -= 2
        if R.flip <= 0 then R.turn, R.flip = -R.turn, g.beam_flip_every R:event("beam_flip", nil, "The sunbeam turns the other way!") end
        local harmless = R.flip > g.beam_flip_every - g.beam_flip_warn
        R.beam += R.turn * math.rad(g.beam_deg_per_sec) / 30
        local tip = dir(R.beam) * R.radius
        if harmless ~= R.harmless then R:unshow(R.beam_id) R.beam_id, R.harmless = nil, harmless end
        R.beam_id = R:bar(R.beam_id, harmless and "sunbeam_thin" or "sunbeam", ZERO, tip)
        if harmless then return end
        for _, p in R:people() do
            if (R.burnt[p.id] or 0) <= R.pt and seg2(R:at(p), ZERO, tip) <= R:r(g.beam_half_px) ^ 2 then
                R.burnt[p.id] = R.pt + g.beam_gap
                R:hurt(p, g.beam_percent)
            end
        end
    end,
    function(R, f, g) -- The Last Sky
        local a = R.pt % g.sun_ring_orbit_ticks / g.sun_ring_orbit_ticks * 6.28319
        R.ring = V(math.cos(a) * g.sun_ring_orbit_px, 0, math.sin(a) * g.sun_ring_orbit_px * 0.6)
        R.ring_id = R.ring_id or R:show("light", R.ring, g.sun_ring_px)
        R:move_thing(R.ring_id, R.ring)
        R:shrink()
        flight(R, f, g, function()
            if not R:every(g.meteor_every, 0, R.pt) then return end
            for _ = 1, g.meteors do
                local at = V(random(-1100, 1100), 0, random(-800, 800))
                if not within(at, R.ring, g.sun_ring_px) then R:strike("meteor", at, 60, g.meteor_radius, g.meteor_percent) end
            end
        end)
    end}
function Boss.Run:wind_streak(d, at, strong)
    local a = at - d * random(100, 600)
    game.beam(self:up(a, 0.4), self:up(a + d * 300, 0.4), {color = strong and "#ffffff" or "#b0c8d8", size = strong and 8 or 4, seconds = 0.5})
end
K.dragonkin_aurelion = {
    god = "aurelion",
    reset = function(R)
        if R.sky then R:vanish(false) end
        R.sky, R.fall, R.crashes, R.shadows, R.rods, R.arcs, R.pins, R.brood, R.called, R.cleared, R.burnt = false, nil, 0, {}, {}, {}, {}, {}, 0, 0, {}
        R.gust, R.wind, R.beam, R.turn, R.beam_id, R.harmless, R.ring_id = 0, V(0, 0, 1), 0, 1, nil, nil, nil
    end,
    arm = function(R)
        local g = R.god
        if R.phase == 1 or R.phase == 5 then up(R, R.boss, g)
        elseif R.phase == 2 then
            R.timer = g.arc_every
            for k = 0, g.rods - 1 do local at = ring(ZERO, k, g.rods, g.rod_ring_px) table.insert(R.rods, {f = R:add("storm_rod", at), pos = at}) end
        elseif R.phase == 3 then
            for k = 0, g.pinions - 1 do
                local at = ring(ZERO, k, g.pinions, g.pinion_ring_px)
                table.insert(R.pins, {f = R:add("wing_pinion", at), pos = at, timer = g.pinion_every * (k + 1) / g.pinions})
            end
        elseif R.phase == 4 then R.flip = g.beam_flip_every wave(R, g) end
    end,
    step = function(R, f) PHASE[R.phase](R, f, R.god) end,
    finished = function(R)
        if R.phase == 1 then return R.crashes >= R.god.dives_needed
        elseif R.phase == 2 then return standing(R, R.rods) == 0
        elseif R.phase == 3 then return standing(R, R.pins) == 0
        elseif R.phase == 4 then return R.cleared >= R.god.waves end
        return false
    end,
}
return K
