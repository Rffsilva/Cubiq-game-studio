-- world: none
-- The trolls' yards (Mossback, Boulderchin, Greasetooth, Stalagmaw: troll_boss.gd) and their god Ulgrim, whose body
-- is the arena (ulgrim_fight.gd).
local F = require("fight")
local Boss = require("boss")
local G = Boss.geo
local V, d2, within, ring, toward, seg2 = G.V, G.d2, G.within, G.ring, G.toward, G.seg2
local ZERO = V(0, 0, 0)
local random = math.random
local K = {}

-- ---- Mossback: the moss he leaves heals him while he stands near it
local function grow(R, at) if #R.moss < 6 then table.insert(R.moss, {f = R:add("moss_patch", at), pos = at, hits = 0}) R:event("moss_grew", at) end end
K.troll_mossback = {
    init = function(R)
        R.moss, R.timer = {}, 360
        for k = 0, 2 do grow(R, ring(ZERO, k, 3, 300)) end
    end,
    step = function(R, f)
        for i = #R.moss, 1, -1 do
            local m = R.moss[i]
            m.hits += #R:hits_on(m.f)
            if m.hits >= 3 or not R:lives(m.f) then table.remove(R.moss, i) R:kill(m.f) R:event("moss_cut", m.pos) end
        end
        R.timer -= 2
        if R.timer <= 0 then R.timer = 360 grow(R, R:at(f)) end
        if R:every(30) then for _, m in R.moss do if within(m.pos, R:at(f), 280) then R:heal(0.05) R:event("moss_heal", m.pos) end end end
    end,
}

-- ---- Boulderchin: five boulders; a landed one is cover, then rolls home; without any he is hurt more
local function covered(R, at)
    local from = R:at(R.boss)
    for _, b in R.boulders do
        if not b.rolling and not within(b.pos, at, 90) and d2(b.pos, from) < d2(at, from) and seg2(b.pos, from, at) <= 90 * 90 then return true end
    end
    return false
end
K.troll_boulderchin = {
    init = function(R) R.timer, R.stock, R.boulders, R.throws = 540, 5, {}, {} end,
    step = function(R, f)
        local home = R:at(f)
        for i = #R.boulders, 1, -1 do
            local b = R.boulders[i]
            b.hits += #R:hits_on(b.f)
            if b.hits >= 4 or not R:lives(b.f) then table.remove(R.boulders, i) R:kill(b.f) R:event("boulder_broken", b.pos) continue end
            b.ticks -= 2
            if b.ticks <= 0 then
                if not b.rolling then b.rolling, b.hit = true, {} end
                b.pos = toward(b.pos, home, 8)
                R:put(b.f, b.pos)
                for _, p in R:people() do if not b.hit[p.id] and within(R:at(p), b.pos, R:r(60)) then b.hit[p.id] = true R:hurt(p, 10) end end
                if within(b.pos, home, 90) then R.stock += 1 table.remove(R.boulders, i) R:kill(b.f) R:event("boulder_home", b.pos) end
            end
        end
        if R.stock <= 0 and R:every(28) then R:mark(40, 30) end
        R:expire(R.throws, function(t)
            R.stock -= 1
            if not covered(R, t.pos) then R:burst(t.pos, 100, 20) end
            table.insert(R.boulders, {f = R:add("troll_boulder", t.pos), pos = t.pos, ticks = 900, hits = 0})
            R:event("boulder_land", t.pos)
        end)
        R.timer -= 2
        if R.timer <= 0 and R.stock > 0 and #R:people() > 0 then
            R.timer = 540
            for _, p in R:people() do
                if R.stock - #R.throws <= 0 then break end
                table.insert(R.throws, {pos = R:at(p), ticks = 75})
                R:warn(R:at(p), 100, 75)
            end
            R:event("volley", home)
        end
    end,
}

-- ---- Greasetooth: the cauldron's gas rises; hit it to let some out, or it boils over
K.troll_greasetooth = {
    init = function(R)
        R.gas, R.timer, R.pot = 25, 40, R:add("troll_cauldron", ZERO)
        R.cloud = {}
    end,
    summon = function(R, unit, n)
        R.gas = math.min(100, R.gas + 12)
        for k = 0, n - 1 do if R:count("grease_blob") < 4 then R:add("grease_blob", ring(R:at(R.boss), k + R.tick % 5, 5, 90)) end end
        return true
    end,
    step = function(R, f)
        local hits = #R:hits_on(R.pot)
        if hits > 0 then R.gas = math.max(0, R.gas - 3 * hits) R:event("vent", ZERO) end
        R.pot.hp = R.pot.max_hp
        R.timer -= 2
        if R.timer <= 0 then R.timer = 40 R.gas = math.min(100, R.gas + 1) end
        local px = 120 + R.gas * 5
        if R:every(30) then
            game.label(R.pot.id, "Gas " .. math.floor(R.gas) .. "%", {color = R.gas > 75 and "#ff6040" or "#b0e060"})
            R:unshow(R.cloud.id)
            R.cloud.id = R:show("cloud", ZERO, px)
            for _, p in R:people() do if within(R:at(p), ZERO, R:r(px)) then R:status(p, "poisoned") R:hurt(p, math.max(1, R.gas // 20)) end end
        end
        if R.gas >= 100 then
            R.gas = 40
            R:burst(ZERO, 700, 30)
            R:event("boil_over", ZERO, "The cauldron boils over!")
        end
    end,
}

-- ---- Stalagmaw: the ceiling falls in patterns, shown first; the rubble slows
local function cells(n)
    local out = {}
    local function add(at) table.insert(out, at) end
    if n % 4 == 0 then for k = 0, 7 do add(ring(ZERO, k, 8, 300)) end
    elseif n % 4 == 1 then add(ZERO) for k = 0, 3 do add(ring(ZERO, k, 4, 160)) add(ring(ZERO, k, 4, 320)) end
    elseif n % 4 == 2 then for k = 0, 8 do add(ring(ZERO, k * 2 + n, 18, 120 + k * 36)) end
    else for k = 0, 7 do add(ring(ZERO, k * 2 + 1, 16, 220)) add(ring(ZERO, k, 8, 400)) end end
    return out
end
K.troll_stalagmaw = {
    init = function(R) R.timer, R.n, R.falls, R.rubble = 480, 0, {}, {} end,
    step = function(R, f)
        R.timer -= 2
        if R.timer <= 0 then
            R.timer = 480
            for more = 0, R:low(50) and 1 or 0 do
                for _, at in cells(R.n + more) do table.insert(R.falls, {pos = at, ticks = 60 + more * 30}) R:warn(at, 80, 60 + more * 30) end
            end
            R.n += 1
            R:event("cavein_warn")
        end
        R:expire(R.falls, function(c)
            R:burst(c.pos, 80, 22)
            table.insert(R.rubble, {pos = c.pos, ticks = 480, id = R:show("rubble", c.pos, 70, nil, random(0, 3) * 90)})
            R:event("cavein", c.pos)
        end)
        R:expire(R.rubble)
        if R:every(20) then
            for _, p in R:people() do for _, r in R.rubble do if within(R:at(p), r.pos, R:r(70)) then R:status(p, "slowed") break end end end
        end
    end,
}

-- ---- Ulgrim, the Mountain
local DIRS = {V(1, 0, 0), V(0, 0, 1), V(-1, 0, 0), V(0, 0, -1)}
local function on_slab(at, s, h) return math.abs(at.x - s.x) <= h and math.abs(at.z - s.z) <= h end
local function heave(R, g)
    R.heave -= 2
    if R.heave <= 0 then
        R.heave = g.heave_every
        local lane, by_row = random(0, 2), random() < 0.5
        for i, s in R.slabs do
            local k = i - 1
            if k ~= 4 and (by_row and k // 3 or k % 3) == lane then
                s.state, s.ticks = 1, g.heave_warn
                R:unshow(s.id)
                s.id = R:show("slab_warn", s.pos, g.slab_half, nil, 0, true)
            end
        end
        R:event("heave_warn")
    end
    for _, s in R.slabs do
        if s.state == 0 then continue end
        s.ticks -= 2
        if s.ticks > 0 then continue end
        R:unshow(s.id)
        if s.state == 1 then
            s.state, s.ticks = 2, g.rise_ticks
            s.id = R:show("slab_up", s.pos, g.slab_half, nil, 0, true)
            for _, p in R:people() do if on_slab(R:at(p), s.pos, g.slab_half) then R:hurt(p, g.heave_percent) end end
            R:event("heave", s.pos)
        else s.state, s.id = 0, nil end
    end
end
-- A risen slab between him and `at` stops the rubble.
local function behind(R, at, h)
    local from = R:at(R.boss)
    for _, s in R.slabs do
        if s.state ~= 2 or on_slab(at, s.pos, h) then continue end
        local d = at - from
        local t = ((s.pos.x - from.x) * d.x + (s.pos.z - from.z) * d.z) / math.max(1, d.x * d.x + d.z * d.z)
        if t > 0 and t < 1 and on_slab(from + d * t, s.pos, h) then return true end
    end
    return false
end
local function spray(R, g, every)
    R.spray -= 2
    if R.spray <= 0 then
        R.spray = every
        for _, p in R:people() do table.insert(R.rocks, {pos = R:at(p), ticks = g.spray_warn}) R:warn(R:at(p), g.spray_radius, g.spray_warn) end
        R:event("spray")
    end
end
local function quakes(R, g, every)
    R.quake -= 2
    if R.quake > 0 then return end
    R.quake = every
    local at = R:at(R.boss)
    local prey = R:nearest(at)
    if not prey then return end
    for j = 1, 6 do R:strike("quake", at + G.line(at, R:at(prey)) * (170 * j), g.quake_warn + (j - 1) * 5, g.quake_radius, g.quake_percent) end
    R:event("quake_line", at)
end
local function crush(R, g)
    if not R:every(30, 0, R.pt) then return end
    for _, p in R:people() do
        local at = R:at(p)
        if R.half - math.sqrt(d2(at, ZERO)) <= g.crush_px then R:hurt(p, g.crush_percent) R:event("crush", at) end
    end
end
local PHASE = {
    function(R, f, g) heave(R, g) spray(R, g, g.spray_every) end,
    function(R, f, g) -- The Walls Close
        local t, start = R.pt % g.wall_cycle - g.wall_close_at, g.arena_start_px
        if t < 0 then R.half = start
        else
            if t < g.wall_close_ticks then R.half = start - (start - g.wall_min_px) * t / g.wall_close_ticks
            elseif t < g.wall_close_ticks + g.wall_hold_ticks then R.half = g.wall_min_px
            else R.half = g.wall_min_px + (start - g.wall_min_px) * (t - g.wall_close_ticks - g.wall_hold_ticks) / (g.wall_cycle - g.wall_close_at - g.wall_close_ticks - g.wall_hold_ticks) end
            crush(R, g)
        end
        quakes(R, g, g.quake_every)
    end,
    function(R, f, g) -- The Slope
        local start = g.arena_start_px
        R.turn -= 2
        if R.turn == g.slope_warn then
            R.next = DIRS[(table.find(DIRS, R.slope) - 1 + 1 + random(0, 2)) % 4 + 1]
            R:event("slope_warn", nil, "The floor is about to tilt the other way!")
        elseif R.turn <= 0 then
            R.slope, R.turn = R.next, g.slope_every
            R:event("slope_turn")
        end
        if R:every(60, 0, R.pt) then
            for k = -1, 1 do R:bar_arrow(R.slope, V(R.slope.z, 0, R.slope.x) * (k * 500)) end
        end
        for _, p in R:people() do
            local at = R:at(p) + R.slope * (g.drift_px * 2)
            if math.sqrt(d2(at, ZERO)) < start - 30 then R:put(p, at) end
            if at.x * R.slope.x + at.z * R.slope.z >= start - g.gutter_px and R:every(30, 0, R.pt) then R:status(p, "slowed") R:hurt(p, g.gutter_percent) end
        end
        R.roll -= 2
        local prey = R.roll <= 0 and R:nearest(R:at(f))
        if prey then
            R.roll = g.roll_every
            local at = R:at(prey)
            local from = R.slope * -start + V(R.slope.x == 0 and at.x or 0, 0, R.slope.z == 0 and at.z or 0)
            table.insert(R.rollers, {pos = from, dir = R.slope, ticks = g.roll_warn, hit = {}, id = R:show("roller", from, g.roll_radius)})
            R:warn_line(from, from + R.slope * (start * 2), g.roll_radius, g.roll_warn)
        end
        for i = #R.rollers, 1, -1 do
            local r = R.rollers[i]
            r.ticks -= 2
            if r.ticks > 0 then continue end
            r.pos += r.dir * (g.roll_speed * 2)
            R:move_thing(r.id, r.pos)
            for _, p in R:people() do if not r.hit[p.id] and within(R:at(p), r.pos, R:r(g.roll_radius)) then r.hit[p.id] = true R:hurt(p, g.roll_percent) end end
            if not within(r.pos, ZERO, start * 1.45) then R:unshow(r.id) table.remove(R.rollers, i) end
        end
    end,
    function(R, f, g) -- The Four Quarters
        local function sunk(at) return not within(at, ZERO, g.safe_px) and bit32.band(R.mask, bit32.lshift(1, (at.x >= 0 and 1 or 0) + (at.z >= 0 and 2 or 0))) ~= 0 end
        R.flip -= 2
        if R.flip == g.quarter_warn then R:event("quarters_warn", nil, "The quarters are about to change!") R:paint_quarters(15 - R.mask, "sinking", g.quarter_warn) end
        if R.flip <= 0 then
            R.mask, R.flip = 15 - R.mask, g.quarter_every
            for _, id in R.sunk_ids do R:unshow(id) end
            R.sunk_ids = R:paint_quarters(R.mask, "sunk")
            R:event("quarters_flip")
        end
        if R:every(30, 0, R.pt) then for _, p in R:people() do if sunk(R:at(p)) then R:status(p, "slowed") R:hurt(p, g.sunk_percent) end end end
        R.fall -= 2
        if R.fall <= 0 then
            R.fall = g.fall_every
            for _, p in R:people() do if not sunk(R:at(p)) and random() < 0.6 then R:strike("fall", R:at(p), g.fall_warn, g.fall_radius, g.fall_percent) end end
        end
    end,
    function(R, f, g) -- The Mountain Stands
        local t = R.pt % g.breath_cycle
        local open = t >= g.armored_ticks
        if open ~= R.open then
            R.open = open
            R:event(open and "heart_open" or "heart_closed", nil, open and "His Heart is open: strike!" or "Stone closes over his Heart.")
        end
        f.foes.safe = not open or nil
        if open then
            R.half = g.arena_start_px - (g.arena_start_px - g.breath_min_px) * (t - g.armored_ticks) / (g.breath_cycle - g.armored_ticks)
            quakes(R, g, 200)
            crush(R, g)
        else
            R.half = g.arena_start_px
            heave(R, g)
            spray(R, g, g.spray_every * 2 / 3)
        end
    end}
function Boss.Run:bar_arrow(d, at)
    game.beam(self:m(at - d * 200), self:m(at + d * 200), {color = "#ffd080", size = 10, seconds = 0.9})
end
function Boss.Run:paint_quarters(mask, look, ticks)
    local ids, r = {}, self.god.arena_start_px / 2
    for k = 0, 3 do
        if bit32.band(mask, bit32.lshift(1, k)) ~= 0 then table.insert(ids, self:show(look, V(k % 2 == 1 and r or -r, 0, k >= 2 and r or -r), r, ticks, 0, true)) end
    end
    return ids
end
K.troll_ulgrim = {
    god = "ulgrim",
    reset = function(R) R.slabs, R.rocks, R.rollers, R.sunk_ids, R.open = {}, {}, {}, {}, nil end,
    arm = function(R)
        local g = R.god
        for r = -1, 1 do for c = -1, 1 do table.insert(R.slabs, {pos = V(c * g.slab_gap, 0, r * g.slab_gap), state = 0, ticks = 0}) end end
        R.heave, R.spray, R.quake = g.heave_every / 2, g.spray_every / 2, g.quake_every
        if R.phase == 3 then R.slope = DIRS[random(4)] R.next, R.turn, R.roll = R.slope, g.slope_every, g.roll_every
        elseif R.phase == 4 then
            R.mask, R.flip, R.fall = 9, g.quarter_every, g.fall_every
            R.sunk_ids = R:paint_quarters(9, "sunk")
        end
    end,
    step = function(R, f)
        local g = R.god
        PHASE[R.phase](R, f, g)
        R:expire(R.rocks, function(c)
            local stopped = behind(R, c.pos, g.slab_half)
            if not stopped then R:burst(c.pos, g.spray_radius, g.spray_percent) end
            R:event(stopped and "rock_stopped" or "rock", c.pos)
        end)
    end,
    finished = function(R) return R.phase < 5 and R.pt >= R.god.phase_ticks_max end,
}
return K
