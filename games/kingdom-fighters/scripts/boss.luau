-- world: none
-- Boss fights: the rules every boss follows (boss_rules.gd: phases, ward, banner, hunt, heat, walls, ring, floor ...),
-- the frame of a field boss's yard and of a god's five phases (field_boss.gd, god_fight.gd). What only one boss does is
-- in boss_<race>.luau. A fight counts in the original's pixels round the arena's middle and in 60 ticks a second.
local U = require("units")
local DB = require("db")
local F = require("fight")
local AI = require("ai")
local Foes = require("foes")
local Boss = {runs = {}, kits = {}}
local floor, sqrt, random = math.floor, math.sqrt, math.random
local V = vector.create
local ZERO = V(0, 0, 0)
local function opt(name) local ok, m = pcall(require, name) return ok and type(m) == "table" and m or nil end
local UI, Fx, Snd, Hud

-- ---- lying things: a look on the ground (made by sources/kingdom-fighters/foes/build.py), gone after its time.
-- How far the rim (of a strip: the whole length) of each is drawn at scale 1, and which stand up instead of lying one voxel thick.
local BASE = {fire_floor = 4, frost_floor = 4, mud_floor = 4, dark = 4, sunk = 4, sinking = 4, light = 2, cut_ring = 2, cloud = 2, coin = 0.5, plank = 8, hand_fire = 8, hand_cold = 8, sunbeam = 8, sunbeam_thin = 8}
local STANDS = {icewall = true, hump = true, plate_spike = true, plate_net = true, plate_bounce = true, post = true, skull = true, skull_lit = true, banner = true, rubble = true, slab_up = true, roller = true, pylon = true, pylon_cut = true, brazier = true}
local LAYER = {fire_floor = 0.02, frost_floor = 0.02, mud_floor = 0.02, dark = 0.02, sunk = 0.025, ink_next = 0.03, cloud = 0.03, island = 0.06, light = 0.09, shadow = 0.1}
local shown, height, missing = {}, {}, {}
local function show(look, pos, radius, seconds, yaw)
    local scale = radius / (BASE[look] or 1)
    local y = STANDS[look] and 0 or (LAYER[look] or 0.05) - scale / 16
    local def = {kind = "zone", name = "", pos = {x = pos.x, y = (pos.y or 0) + y, z = pos.z}, yaw = yaw or 0, model = "fo_" .. look, scale = scale}
    local ok, id = pcall(game.spawn, def)
    if not ok then -- the model is not built yet: a plain ring says where
        if not missing[look] then missing[look] = true game.log("boss: " .. tostring(id)) end
        def.model, def.scale = nil, nil
        id = game.spawn(def)
        game.ring(id, radius, {color = "#ffb060", seconds = seconds or 20, size = 4})
    end
    height[id] = y
    if seconds then shown[id] = game.time() + seconds end
    return id
end
local function unshow(id) if id then shown[id], height[id] = nil, nil if game.entity(id) then game.remove(id) end end end
Boss.show, Boss.unshow = show, unshow

-- ---- one fight
local Run = {}
Run.__index = Run
Boss.Run = Run

function Run:px(p) return V((p.x - self.c.x) * self.inv, 0, (p.z - self.c.z) * self.inv) end
function Run:m(v) return {x = self.c.x + v.x / self.inv, y = self.c.y, z = self.c.z + v.z / self.inv} end
function Run:up(v, y) local p = self:m(v) p.y += y return p end
function Run:at(f) return self:px(f.pos) end
-- A body's or a blow's size in the fight's pixels: in an arena smaller than the original's it shrinks less than the distances do.
function Run:r(px) return px * self.grow end
-- A spot of the fight in metres; one in a wall or beyond it comes back towards the middle.
function Run:inside(v, r)
    local p = self:m(v)
    for k = 1, 12 do
        if not F.blocked(self.place, p.x, p.z, r or 0.5) then return p end
        p.x += (self.c.x - p.x) * 0.15
        p.z += (self.c.z - p.z) * 0.15
    end
    return self:m(v)
end
function Run:put(f, v)
    F.warp(f, self:inside(v, f.r))
end
function Run:every(n, off, t) return ((t or self.tick) - (off or 0)) % n < 2 end
local function spot(p) return {x = p.x, y = p.y or 0, z = p.z} end
local function d2(a, b) local x, z = a.x - b.x, a.z - b.z return x * x + z * z end
local function within(a, b, r) return d2(a, b) <= r * r end
local function ring(at, k, n, r) local a = (k % n) / n * 6.28319 return V(at.x + math.cos(a) * r, 0, at.z + math.sin(a) * r) end
local function toward(a, b, step)
    local x, z = b.x - a.x, b.z - a.z
    local d = sqrt(x * x + z * z)
    if d <= step then return V(b.x, 0, b.z) end
    return V(a.x + x * step / d, 0, a.z + z * step / d)
end
local function line(a, b)
    local x, z = b.x - a.x, b.z - a.z
    local d = math.max(1e-3, sqrt(x * x + z * z))
    return V(x / d, 0, z / d)
end
local function seg2(p, a, b)
    local ab = V(b.x - a.x, 0, b.z - a.z)
    local t = U.clamp(((p.x - a.x) * ab.x + (p.z - a.z) * ab.z) / math.max(1, ab.x * ab.x + ab.z * ab.z), 0, 1)
    return d2(p, V(a.x + ab.x * t, 0, a.z + ab.z * t))
end
local function dir(a) return V(math.cos(a), 0, math.sin(a)) end
Boss.geo = {V = V, d2 = d2, within = within, ring = ring, toward = toward, line = line, seg2 = seg2, dir = dir, free = F.free}

-- The people the fight is against, those standing first looked up once a tick.
function Run:people()
    if self.seen == self.tick and self.alive then return self.alive end
    local out = {}
    for _, f in F.all(self.place) do
        if not f.dead and not f.gone and F.hostile(self.boss, f) and U.dist(f.pos, self.c) < self.radius_m + 14 then table.insert(out, f) end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    self.alive, self.seen = out, self.tick
    return out
end
function Run:nearest(at)
    local best, bd
    for _, p in self:people() do
        local d = d2(self:at(p), at)
        if not best or d < bd then best, bd = p, d end
    end
    return best
end
-- A share of the target's Health: the yard's own dangers, no armor against them.
function Run:hurt(p, percent, kind)
    if p.dead then return end
    self.dealt += 1
    F.hurt(p, math.max(1, floor(p.max_hp * percent / 100)), self.boss, {kind = kind or "hazard", true_damage = true, hazard = true})
end
function Run:burst(at, radius, percent, kind)
    local r = self:r(radius)
    for _, p in self:people() do if within(self:at(p), at, r) then self:hurt(p, percent, kind) end end
end
function Run:heal(percent) if not self.boss.dead then F.heal(self.boss, self.boss.max_hp * percent / 100, self.boss) end end
function Run:heal_flat(n) if n > 0 and not self.boss.dead then F.heal(self.boss, n, self.boss) end end
function Run:status(p, id) local b = DB.get("statuses/" .. id) if b then F.buff(p, b, self.boss) end end
function Run:buff(path, f) F.buff(f or self.boss, DB.get("bosses/" .. path), self.boss, {kind = "buff"}) end
-- Easier to hurt for a while: every hit on it does `percent` more.
function Run:mark(percent, ticks, f) F.mark(f or self.boss, percent, ticks) end
-- Out of the fight: does nothing (dormant), nothing hits it (safe).
function Run:rest_boss(on, safe)
    local f = self.boss
    if on then
        if f.act then F.cancel(f) end
        self.queue = {}
        if f.brain then f.brain.intent = nil end
    end
    f.dormant = on and "fight" or false
    f.foes.safe = safe and on or nil
    if not f.foes.safe then f.safe = nil end
end
function Run:wait(ticks) if self.boss.brain then self.boss.brain.cd = math.max(self.boss.brain.cd, ticks) end end
function Run:say(text, kind)
    if self.on_say then self.on_say(text) end
    for _, p in self:people() do
        local owner = p.owner or p.id
        if game.entity(owner) and game.entity(owner).is_player then if UI and UI.toast then UI.toast(owner, text, kind or "boss") else game.tell(owner, text) end end
    end
end
function Run:event(name, at, text)
    self.log[name] = (self.log[name] or 0) + 1
    local pos = at and self:m(at) or self.boss.pos
    if Snd and Snd.cue then Snd.cue(name, pos) end
    if Fx and Fx.at then Fx.at(name, pos) end
    if text then self:say(text) end
end
-- A warning on the ground (pixels of the fight); a line has `to` and a half width.
function Run:warn(at, radius, ticks, look)
    F.telegraph(self.place, {kind = "circle", pos = self:m(at), radius = self:r(radius) / self.inv * 40}, ticks, {src = self.boss, look = look})
end
function Run:warn_line(a, b, half, ticks, look)
    local d = line(a, b)
    F.telegraph(self.place, {kind = "box", pos = self:m(a), dir = {x = d.x, y = 0, z = d.z}, reach = sqrt(d2(a, b)) / self.inv * 40, half = self:r(half) / self.inv * 40}, ticks, {src = self.boss, look = look})
end
function Run:show(look, at, radius, ticks, yaw, flat)
    local id = show(look, self:m(at), (flat and radius or self:r(radius)) / self.inv, ticks and ticks / 60, yaw)
    table.insert(self.things, id)
    return id
end
function Run:unshow(id) unshow(id) end
function Run:move_thing(id, at) if game.entity(id) then local p = self:m(at) p.y += height[id] or 0 game.move(id, p) end end

-- A helper of the fight (a fire, a drum, a cart ...): no kill, no loot. `rank` sets its level: a boss's helpers are grunts.
function Run:add(unit, at, o)
    o = o or {}
    local level = math.max(1, (o.boss and self.boss.level or self.boss.level - (self.helper_offset or 2)))
    local f = Foes.spawn{race = self.boss.race, unit = unit, level = level, pos = self:inside(at), place = self.place, party = self.party, team = self.boss.team, helper = not o.counts, twin = o.twin, variant = o.variant or #self.helpers, yaw = o.yaw}
    f.foes.run = self
    f.foes.fixed = o.fixed
    table.insert(self.helpers, f)
    if f.brain then f.brain.provoked = self:people()[1] end
    return f
end
-- Everything in `list` counts down; what runs out leaves it and `fn` says what happens.
function Run:expire(list, fn)
    for i = #list, 1, -1 do
        local e = list[i]
        if not e then continue end -- `fn` may have emptied the list
        e.ticks -= 2
        if e.ticks <= 0 then
            table.remove(list, i)
            if e.id then unshow(e.id) end
            if fn then fn(e) end
        end
    end
end
-- The blows since the last tick on f by the people of the fight.
function Run:hits_on(f)
    local out = {}
    for _, h in self.hits do if h.target == f then table.insert(out, h) end end
    return out
end
-- A strip on the ground from a to b (its look is long and thin); `id` moves the one that lies there.
function Run:bar(id, look, a, b)
    local mid, d = self:m((a + b) * 0.5), b - a
    local yaw = math.deg(math.atan2(d.z, d.x))
    if id and game.entity(id) then mid.y += height[id] or 0 game.move(id, mid, yaw) return id end
    id = show(look, mid, sqrt(d2(a, b)) / self.inv, nil, yaw)
    table.insert(self.things, id)
    return id
end
-- Up in the sky or under the ground: not drawn, not hit, does nothing.
function Run:vanish(on)
    self:rest_boss(on, true)
    if on then
        if self:every(20) or self.gone_since ~= true then game.hide(self.boss.id, 0.6, {untouchable = true}) end
    elseif self.gone_since then game.show(self.boss.id) end
    self.gone_since = on or nil
end
function Run:lives(f) return f ~= nil and not f.gone and (not f.dead or f.foes.bones ~= nil) end
function Run:kill(f) -- put away: it did not fall to anybody
    if not f or f.gone then return end
    f.foes.put_away = true
    local i = table.find(self.helpers, f)
    if i then table.remove(self.helpers, i) end
    Foes.remove(f)
end
function Run:count(unit)
    local n = 0
    for _, h in self.helpers do if h.unit == unit and self:lives(h) then n += 1 end end
    return n
end
function Run:low(percent) return self.boss.hp * 100 < self.boss.max_hp * percent end

-- ---- boss_rules.gd
local function living_of(run, unit)
    local n = 0
    for _, f in F.all(run.place) do if f ~= run.boss and f.unit == unit and f.team == run.boss.team and not f.dead then n += 1 end end
    return n
end
local function lay(run, action, pos)
    local a = DB.ref(action)
    F.shot(run.boss, a, DB.ref(a.projectile), {x = pos.x, y = pos.y or 0, z = pos.z}, U.dir(run.boss.yaw), {lying = true})
end
local function floor_spots(run)
    local u, out = run.unit, {}
    for k = 0, u.floor_islands - 1 do
        local a = k / u.floor_islands * 6.28319 - 1.5708
        table.insert(out, {x = run.floor_at.x + math.cos(a) * U.m(u.floor_spread_px), y = run.c.y, z = run.floor_at.z + math.sin(a) * U.m(u.floor_spread_px)})
    end
    return out
end
local function on_spot(run, pos, margin)
    for _, s in run.spots or {} do if U.dist(pos, s) <= U.m(run.unit.floor_island_px + (margin or 0)) then return true end end
    return false
end
local function wall_between(run)
    local f, u = run.boss, run.unit
    local t = run:nearest(run:at(f))
    if not t then return end
    for i = #run.walls, 1, -1 do if run.walls[i].till <= run.tick then unshow(run.walls[i].id) table.remove(run.walls, i) end end
    if #run.walls >= u.wall_max then return end
    local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
    local d = math.max(0.1, sqrt(x * x + z * z))
    local mx, mz, h = f.pos.x + x * 0.6, f.pos.z + z * 0.6, U.m(u.wall_length_px) / 2
    local a, b = {x = mx - z / d * h, y = 0, z = mz + x / d * h}, {x = mx + z / d * h, y = 0, z = mz - x / d * h}
    local w = F.wall(run.place, a, b, u.wall_thick_px, u.wall_life_seconds * 60)
    table.insert(run.walls, {wall = w, a = a, b = b, till = run.tick + u.wall_life_seconds * 60, id = show("icewall", {x = mx, y = 0, z = mz}, h, u.wall_life_seconds, math.deg(math.atan2(b.z - a.z, b.x - a.x)))})
    run:event("ice_wall", run:px({x = mx, z = mz}))
end
local function beam(run, a)
    local f, cur = run.boss, run.boss.pos
    local d, reach, width = U.dir(f.yaw), U.m(a.reach), U.m(a.beam_width_px)
    local points, used = {cur}, {}
    for _ = 1, a.beam_bounces do
        local best, along0
        for _, c in F.all(run.place) do
            if c.unit == a.beam_unit and not c.dead and not used[c] then
                local x, z = c.pos.x - cur.x, c.pos.z - cur.z
                local along, across = x * d.x + z * d.z, math.abs(x * d.z - z * d.x)
                if along > 0 and along <= reach and across <= width and (not best or along < along0) then best, along0 = c, along end
            end
        end
        if not best then break end
        used[best], cur = true, best.pos
        table.insert(points, cur)
        local near, nd
        for _, c in F.all(run.place) do
            if c.unit == a.beam_unit and not c.dead and not used[c] then
                local q = U.dist(c.pos, cur)
                if not near or q < nd then near, nd = c, q end
            end
        end
        local prey = not near and run:nearest(run:px(cur))
        local to = near or prey
        if not to then break end
        d = line(cur, to.pos)
        reach = U.dist(cur, to.pos) + width
        if prey then table.insert(points, prey.pos) break end
    end
    if #points == 1 then table.insert(points, {x = cur.x + d.x * reach, y = 0, z = cur.z + d.z * reach}) end
    for _, t in run:people() do
        for k = 2, #points do
            if seg2(t.pos, points[k - 1], points[k]) <= width * width then
                F.hurt(t, a.beam_damage * run.boss.level_scale, f, {kind = "beam", true_damage = true})
                if a.hit_status and not t.dead then F.buff(t, DB.ref(a.hit_status), f) end
                break
            end
        end
    end
    for k = 2, #points do
        local p, q = points[k - 1], points[k]
        -- The first stretch is as wide as the blow itself, which the ground showed; the bounces are the beam's own.
        local blow = k == 2 and F.shape_of(f, a, U.dir(f.yaw))
        if Fx and Fx.beam then Fx.beam(p, q, math.max(width, blow and blow.half and U.m(blow.half) or 0) * 2, "ice", 0.5) end
    end
    run:event("beam")
end
local function ramp(run) local u = run.unit return floor(U.clamp(100 - run.boss.hp * 100 / run.boss.max_hp, 0, 100) / u.ramp_step_percent) end

local MAX_HELPERS = 8
local function summon(run, a)
    local unit, n = a.summon_unit, a.summon_count
    if a.summon_temper_at ~= "" and living_of(run, a.summon_temper_at) > 0 then unit = a.summon_tempered_unit end
    run.log["summon " .. unit] = (run.log["summon " .. unit] or 0) + 1
    if run.kit and run.kit.summon and run.kit.summon(run, unit, n) then return end
    local still = unit == "spirit_totem" or unit == "frost_crystal" or unit == "forge_anvil" or unit == "dragon_egg"
    for k = 0, n - 1 do
        if run:count(unit) >= MAX_HELPERS then break end
        local r = still and math.min(run.radius_m * 0.62, 7.5) or math.min(run.radius_m * 0.7, 5)
        local base = still and run.c or run.boss.pos
        local at = run:px(base) + ring(ZERO, k + run.tick % 7 / 7, n, r * run.inv)
        if run.radius_m < U.dist(run:m(at), run.c) then at = ring(ZERO, k, n, r * run.inv) end
        local f = run:add(unit, at, {counts = unit == "grunt" or unit == "champion", variant = k})
        if unit == "dragon_egg" then f.foes.hatch = run.tick + 900 end
    end
end
local corpses = {} -- place -> the fallen soldiers a bonecaller can call back
local function raise(run, a)
    local pool = corpses[run.place] or {}
    table.sort(pool, function(p, q) return U.dist(p.pos, run.boss.pos) < U.dist(q.pos, run.boss.pos) end)
    for _ = 1, math.min(a.raise_fallen, #pool) do
        local c = table.remove(pool, 1)
        local f = Foes.spawn{race = c.race, unit = c.unit, level = c.level, pos = c.pos, place = run.place, party = run.party, team = run.boss.team, health_percent = a.raise_health_percent, helper = true, variant = c.variant}
        f.foes.raised, f.foes.run = true, run
        table.insert(run.helpers, f)
        run:event("raise_fallen", run:px(c.pos))
    end
end
local function sacrifice(run, a)
    local eaten = 0
    for _, h in table.clone(run.helpers) do
        if h.foes.raised and not h.dead and eaten < a.sacrifice_max then
            eaten += 1
            run:event("sacrifice", run:at(h))
            run:kill(h)
        end
    end
    run.sacrificed = {a, 100 + eaten * a.sacrifice_raised_percent}
end

-- The ring of flames that closes in stands where it hurts; no radius puts it out.
local function fire_ring(run, r)
    if Fx and Fx.ring_fire then Fx.ring_fire(run, run.ring_at, r) end
end
local function rules(run)
    local f, u = run.boss, run.unit
    if f.foes.bones then return end
    local percent = f.hp * 100 / f.max_hp
    local n = f.boss_phase or 0
    while u.phases and n < #u.phases and percent <= DB.ref(u.phases[n + 1]).health_percent do
        n += 1
        f.boss_phase = n
        local a = DB.ref(DB.ref(u.phases[n]).action)
        if a then table.insert(run.queue, a) end
        run.log["phase " .. n] = 1
        run:event("boss_phase")
        if run.o.on_phase then run.o.on_phase(f, n, a and a.display_name) end
    end
    if f.dormant then return end
    local free = F.free(f)
    if #run.queue > 0 and free then
        local a = table.remove(run.queue, 1)
        local t = run:nearest(run:at(f))
        local d = t and line(f.pos, t.pos) or U.dir(f.yaw)
        F.start(f, a, {dir = {x = d.x, y = 0, z = d.z}, target = t, free = true})
        if f.brain then f.brain.intent = nil f.brain.cd = math.max(f.brain.cd, 6) end
        free = false
    end
    if u.ward_unit ~= "" and u.ward_gain_per_second > 0 and run:every(30) then
        local w = living_of(run, u.ward_unit)
        if w > 0 then f.barrier = math.min(math.max(f.barrier or 0, u.ward_max), (f.barrier or 0) + w * u.ward_gain_per_second / 2) f.barrier_max = math.max(f.barrier_max or 0, u.ward_max) end
    end
    if u.banner_buff then
        if run.bearer and not run:lives(run.bearer) then run.bearer = nil end
        if not run.bearer then
            for _, h in run.helpers do if h.unit == "grunt" and not h.dead then
                run.bearer = h
                game.label(h.id, "Banner bearer", {color = "#ffb040"})
                run:event("banner_bearer", run:at(h))
                break
            end end
        end
        if run.bearer then if run:every(60) then F.buff(f, DB.ref(u.banner_buff), f) end
        elseif run.had_bearer then F.unbuff(f, DB.ref(u.banner_buff).id) end
        run.had_bearer = run.bearer ~= nil
    end
    if u.hunts then
        run.hunt = (run.hunt or 0) - 2
        if run.hunt <= 0 or not f.prey or f.prey.dead or f.prey.gone then
            local ps = run:people()
            f.prey = nil
            if #ps > 0 then
                run.hunted = (run.hunted or 0) % #ps + 1
                f.prey = ps[run.hunted]
                run.hunt = u.hunt_seconds * 60
                if f.prey ~= run.last_prey or #ps > 1 then run:event("hunted", run:at(f.prey), "Throk has marked you. Run, and make him chase.") end
                run.last_prey = f.prey
                if run.hunt_ring then game.unmark(run.hunt_ring) end
                run.hunt_ring = game.ring(f.prey.id, 1.1, {color = "#ff3020", seconds = u.hunt_seconds, size = 5})
            end
        end
    end
    if u.heat_max > 0 and (run.heat or 0) >= u.heat_max and free and #run.queue == 0 then
        run.heat = 0
        local loose = u.unbound_phase > 0 and n >= u.unbound_phase
        table.insert(run.queue, DB.ref(loose and u.unbound_vent or u.heat_vent))
        run:event("heat_vent")
    end
    if u.wall_seconds > 0 then
        run.wall = (run.wall or 0) - 2
        if run.wall <= 0 then run.wall = u.wall_seconds * 60 wall_between(run) end
    end
    if u.ramp_damage_percent > 0 or u.ramp_area_percent > 0 then
        local s = ramp(run)
        if s > (run.ramp or 0) then run.ramp = s F.mod(f, "area", "ramp", 1 + s * u.ramp_area_percent / 100) run:event("boss_ramp") end
    end
    if u.plague_status and u.plague_radius_px > 0 and run:every(u.plague_seconds * 60) then
        local s = DB.ref(u.plague_status)
        local ps, sick = run:people(), {}
        for _, p in ps do if p.buffs[s.id] then table.insert(sick, p) end end
        for _, c in sick do for _, p in ps do
            if not p.buffs[s.id] and U.dist(p.pos, c.pos) <= U.m(u.plague_radius_px) then F.buff(p, s, f) run:event("plague", run:at(p)) end
        end end
    end
    if u.frenzy_phase > 0 and n >= u.frenzy_phase and u.frenzy_pool then
        run.frenzy = run.frenzy or spot(f.pos)
        if U.dist(run.frenzy, f.pos) >= U.m(u.frenzy_step_px) then
            if not (u.floor_dry and on_spot(run, run.frenzy, DB.ref(DB.ref(u.frenzy_pool).projectile).radius)) then lay(run, u.frenzy_pool, run.frenzy) run.log.frenzy = (run.log.frenzy or 0) + 1 end
            run.frenzy = spot(f.pos)
        end
    end
    if u.blink_range_px > 0 then
        run.blink = (run.blink or 0) - 2
        local foe = run.blink <= 0 and free and #run.queue == 0 and run:nearest(run:at(f))
        if foe and U.dist(foe.pos, f.pos) <= U.m(u.blink_range_px) then
            local from, away = spot(f.pos), line(foe.pos, f.pos)
            local base, to = math.atan2(away.z, away.x), nil
            for _, share in {1, 0.6} do for _, turn in {0, 1, -1, 2, -2, 3, -3} do
                local a, r = base + turn * 0.7854, U.m(u.blink_distance_px) * share
                local p = {x = from.x + math.cos(a) * r, y = from.y, z = from.z + math.sin(a) * r}
                if not to and U.dist(p, run.c) < run.radius_m - 1 and not AI.blocked(f, p) then to = p end
            end end
            if to then
                run.blink = u.blink_seconds * 60
                run:put(f, run:px(to))
                if f.brain then f.brain.intent = nil end
                if u.blink_cloud then lay(run, u.blink_cloud, from) end
                run:event("blink", run:px(from))
                for k = 1, u.blink_doubles + (u.blink_late_phase > 0 and n >= u.blink_late_phase and 1 or 0) do
                    if run:count(u.blink_double) < MAX_HELPERS then run:add(u.blink_double, ring(run:px(from), k, 6, 30 * k)) end
                end
            end
        end
    end
    if u.veil_phase > 0 and n >= u.veil_phase and f.act and f.act.phase == "startup" and f.act.a.telegraphed and run.whispered ~= f.act then
        run.whispered = f.act
        for _, h in run.helpers do if h.unit == u.blink_double and not h.dead then game.float_text(h.id, f.act.a.display_name, {color = "#c080ff", seconds = 1.5}) end end
    end
    if u.ring_phase > 0 and n >= u.ring_phase then
        if not run.ring_at then run.ring_at, run.ring_t = {x = f.pos.x, y = run.c.y, z = f.pos.z}, 0 run:event("ring_start", nil, "The ring closes!") end
        run.ring_t += 2
        if run:every(60, 0, run.ring_t) then
            local total = u.ring_seconds * 60
            local r = u.ring_start_px - (u.ring_start_px - u.ring_end_px) * math.min(run.ring_t, total) / total
            run.ring_px = r
            if r ~= run.ring_drawn then run.ring_drawn = r fire_ring(run, U.m(r)) end
            game.ring(run.ring_at, U.m(r), {color = "#ff5010", size = 12, seconds = 1.1, to_radius = U.m(u.ring_start_px - (u.ring_start_px - u.ring_end_px) * math.min(run.ring_t + 60, total) / total)})
            for _, p in run:people() do
                if U.dist(p.pos, run.ring_at) > U.m(r) then
                    F.hurt(p, u.ring_damage * f.level_scale, f, {kind = "ring", true_damage = true, hazard = true})
                    if u.ring_status and not p.dead then F.buff(p, DB.ref(u.ring_status), f) end
                end
            end
        end
    end
    if u.floor_phase > 0 and n >= u.floor_phase then
        if not run.floor_at then
            run.floor_at, run.floor_t = {x = f.pos.x, y = run.c.y, z = f.pos.z}, 0
            if U.dist(run.floor_at, run.c) > run.radius_m - U.m(u.floor_spread_px) then run.floor_at = run.c end
            run.spots = floor_spots(run)
            local looks = {embers = {"island", "fire_floor"}, frost = {"brazier", "frost_floor"}, bog = {"island", "mud_floor"}}
            local l = looks[u.floor_look] or looks.embers
            for _, s in run.spots do table.insert(run.things, show(l[1], s, U.m(u.floor_island_px))) end
            if not u.floor_dry then run.floor_id = show(l[2], run.c, run.radius_m) table.insert(run.things, run.floor_id) end
            run:event("floor_start", nil, u.floor_dry and "Stand on the dry stones!" or u.floor_look == "frost" and "The floor freezes: get to a brazier!" or "The floor burns: get to an island!")
        end
        run.floor_t += 2
        if not u.floor_dry and run.floor_t >= u.floor_warn_seconds * 60 and run:every(60, 0, run.floor_t) then
            for _, p in run:people() do
                if not on_spot(run, p.pos) then
                    F.hurt(p, u.floor_damage * f.level_scale, f, {kind = "floor", true_damage = true, hazard = true})
                    if u.floor_status and not p.dead then F.buff(p, DB.ref(u.floor_status), f) end
                    run.log.floor_burn = (run.log.floor_burn or 0) + 1
                end
            end
        end
    end
    if u.beam_phase > 0 and n >= u.beam_phase and u.beam_move then
        run.beam_wait = (run.beam_wait or 0) - 2
        if run.beam_wait <= 0 and free and #run.queue == 0 then run.beam_wait = u.beam_seconds * 60 table.insert(run.queue, DB.ref(u.beam_move)) end
    end
    for _, h in table.clone(run.helpers) do
        if h.foes.hatch and h.foes.hatch <= run.tick and not h.dead then
            local at = run:at(h)
            run:kill(h)
            run:event("egg_hatch", at, "An egg hatches! Break the eggs early.")
            if run:count("wyrmling") < MAX_HELPERS then run:add("wyrmling", at) end
        end
    end
    local a = f.act
    if a and a.a.sweep_turns > 0 and a.phase == "active" then
        if run.sweep ~= a then
            run.sweep = a
            local t = run:nearest(run:at(f))
            local d = t and line(f.pos, t.pos) or U.dir(f.yaw)
            run.sweep_way = math.cos(f.yaw) * d.z - math.sin(f.yaw) * d.x >= 0 and 1 or -1
        end
        F.turn(f, U.dir(f.yaw + run.sweep_way * a.a.sweep_turns * 0.7854 * 2 / a.a.active))
    end
end

-- ---- gods (god_fight.gd): five phases, rests between, a Health floor each, retries when all are down
local function god_numbers(id)
    local own, d = DB.get("world/gods/" .. id), require("d_defaults")
    local out = table.clone(d.RaceGod)
    for k, v in d[own._class] or {} do out[k] = v end
    for k, v in own do out[k] = v end
    return out
end
local function clear_helpers(run)
    for _, h in table.clone(run.helpers) do run:kill(h) end
    run.strikes = {}
end
local function begin(run, n, rest)
    run.phase, run.rest, run.pt = n, rest, 0
    clear_helpers(run)
    for _, id in run.things do unshow(id) end
    run.things = {}
    if run.kit.reset then run.kit.reset(run) end
    run.start_hp = run.boss.hp
    run.half = run.god.arena_start_px
    for _, p in run:people() do F.heal(p, p.max_hp, run.boss) end
    run.log["phase " .. n] = (run.log["phase " .. n] or 0) + 1
    if run.o.on_phase then run.o.on_phase(run.boss, n, run.god.phase_lines[n]) end
    run:event("phase_rest", nil, run.god.phase_lines[n])
    if Snd and Snd.music and run.god.phase_music and run.god.phase_music[n] then
        for _, p in run:people() do if p.owner or game.entity(p.id).is_player then Snd.music(p.owner or p.id, run.god.phase_music[n]) end end
    end
end
-- A blow that lands when its time is out: {kind, pos, ticks, radius, percent}.
function Run:strike(kind, at, ticks, radius, percent)
    table.insert(self.strikes, {kind = kind, pos = at, ticks = ticks, radius = radius, percent = percent})
    self:warn(at, radius, ticks, kind)
end
-- The arena closes in over the phase.
function Run:shrink()
    local g = self.god
    self.half = g.arena_start_px - (g.arena_start_px - g.arena_end_px) * math.min(self.pt, g.shrink_ticks) / g.shrink_ticks
end
-- Nobody walks out of the god's arena while it is smaller than it was.
local function hold_in(run)
    if run.half >= run.god.arena_start_px then return end
    for _, p in run:people() do
        local at = run:at(p)
        local d = sqrt(at.x * at.x + at.z * at.z)
        if d > run.half then run:put(p, toward(ZERO, at, run.half)) end
    end
    if run:every(30) then game.ring(run.c, run.half / run.inv, {color = "#ffd060", size = 8, seconds = 0.6}) end
end
local function god_step(run)
    local f, g = run.boss, run.god
    if run.rest > 0 then
        run:rest_boss(true, true)
        run.rest -= 2
        if run.rest <= 0 then
            run:rest_boss(false)
            if run.kit.arm then run.kit.arm(run) end
            run:event("phase_start")
        end
        return
    end
    if #run:people() == 0 then
        run.empty = (run.empty or 0) + 2
        if run.empty >= 60 and run.o.on_wipe then run.o.on_wipe(run) end
        return
    end
    run.empty = 0
    run.pt += 2
    local at = run:at(f)
    if d2(at, ZERO) > 150 * 150 then run:put(f, toward(at, ZERO, 6)) end
    run.kit.step(run, f)
    if f.dead then return end
    for i = #run.strikes, 1, -1 do
        local s = run.strikes[i]
        s.ticks -= 2
        if s.ticks <= 0 then
            table.remove(run.strikes, i)
            run:burst(s.pos, s.radius, s.percent, s.kind)
            run:event("strike_" .. s.kind, s.pos)
        end
    end
    hold_in(run)
    rules(run)
    local n = run.phase
    if n < 5 then
        local low = f.max_hp * g.phase_ends[n] / 100
        if f.hp < low then f.hp = low end
        if f.hp <= low + 0.01 or (run.kit.finished and run.kit.finished(run)) then
            if f.hp > low then f.hp = low end
            run:event("phase_done")
            begin(run, n + 1, g.rest_ticks)
        end
    end
end
-- Everybody is down: true when the phase starts again (whoever runs the arena stands the party up), false when it is lost.
function Boss.retry(f)
    local run = Boss.runs[f.id]
    if not run or not run.god or run.retries <= 0 then return false end
    run.retries -= 1
    run.boss.hp = run.start_hp
    run.empty = 0
    begin(run, run.phase, run.god.checkpoint_rest_ticks)
    return true
end

-- ---- the life of a fight
local function kits()
    if Boss.loaded then return end
    Boss.loaded = true
    UI, Fx, Snd, Hud = opt("ui"), opt("fx"), opt("sound"), opt("hud")
    for _, m in {require("boss_goblin"), require("boss_skeleton"), require("boss_orc"), require("boss_troll"), require("boss_demon"), require("boss_dragonkin")} do
        for unit, kit in m do Boss.kits[unit] = kit end
    end
end
function Boss.spawn(o)
    kits()
    return Foes.spawn(o)
end
-- Every boss unit that is made gets its fight, whoever makes it.
function Boss.made(f, unit, o)
    f.level_scale = 1 + 0.05 * (f.level - 1)
    if unit.category ~= 2 or o.twin then return end
    kits()
    local kit = Boss.kits[unit.id]
    local arena = o.arena or {pos = o.pos, radius = kit and kit.radius and U.m(kit.radius) or 13}
    local god = kit and kit.god and god_numbers(kit.god)
    if god and kit.lines then god.phase_lines, god.down_line = kit.lines, kit.down_line end
    local span = god and god.arena_start_px or 520
    local radius = arena.radius or 13
    local k = math.min(1, radius * 40 / span)
    local run = setmetatable({boss = f, unit = unit, kit = kit, o = o, place = f.place, party = o.party or 1, god = god, tick = 0, timer = 0, log = {}, dealt = 0, queue = {}, helpers = {}, things = {}, walls = {},
        strikes = {}, hits = {}, c = {x = arena.pos.x, y = arena.pos.y or 0, z = arena.pos.z}, radius_m = radius, inv = 40 / k, grow = 1 / sqrt(k), helper_offset = o.helper_offset}, Run)
    run.radius = math.min(radius * run.inv, god and span or 1000)
    f.boss_phase = 0
    f.foes.fight = run
    Boss.runs[f.id] = run
    if god then run.retries = god.retries begin(run, 1, o.first_rest or god.checkpoint_rest_ticks) f.dormant = "fight"
    elseif kit and kit.init then run.pending = true end
    return run
end
local function over(run, won)
    if run.ring_drawn then fire_ring(run) end
    if run.hunt_ring then game.unmark(run.hunt_ring) end
    Boss.runs[run.boss.id] = nil
    clear_helpers(run)
    for _, id in run.things do unshow(id) end
    for _, w in run.walls do unshow(w.id) F.unwall(w.wall) end
    if won and run.god then run:say(run.god.down_line, "gold") end
    run.over = true
    if run.o.on_down and won then run.o.on_down(run.boss) end
end
function Boss.of(f) return f and f.foes and f.foes.fight end
function Boss.clear(place)
    for _, run in Boss.runs do if run.place == place then over(run, false) end end
    corpses[place] = nil
end
function Boss.tick()
    for id, t in shown do if game.time() >= t then unshow(id) end end
    for id, run in Boss.runs do
        local f = run.boss
        if f.gone or F.of(id) ~= f then over(run, false)
        elseif f.dead and not f.foes.bones and not (run.kit and run.kit.holds and run.kit.holds(run)) then over(run, true)
        elseif f.dormant ~= true then -- asleep until its yard wakes
            run.tick += 2
            local ok, err = xpcall(function()
                if run.pending then run.pending = nil run.kit.init(run) end
                if f.dead and not (run.kit and run.kit.holds) then return end
                if run.god then god_step(run)
                else
                    if run.kit and run.kit.step then run.kit.step(run, f) end
                    if not f.dead then rules(run) end
                end
            end, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
            if not ok then
                run.errors = (run.errors or 0) + 1
                if run.errors <= 3 then game.log("boss " .. run.unit.id .. ": " .. err) end
            end
            -- What nothing may hit now stays so for the next moments.
            if f.foes.safe then f.safe = 6 end
            for _, h in run.helpers do if h.foes.safe then h.safe = 6 end end
            table.clear(run.hits)
            for i = #run.helpers, 1, -1 do if run.helpers[i].gone then table.remove(run.helpers, i) end end
        end
    end
end

-- ---- what happens in the fight
F.on("active", function(f, act)
    local run = Boss.runs[f.id]
    if not run then return end
    local a = act.a
    run.log[a.id] = (run.log[a.id] or 0) + 1
    if a.raise_fallen > 0 then raise(run, a) end
    if a.sacrifice_raised_percent > 0 then sacrifice(run, a) end
    if a.beam_bounces > 0 then beam(run, a) end
    if a.shatter_walls then
        for _, w in run.walls do
            local mid = {x = (w.a.x + w.b.x) / 2, z = (w.a.z + w.b.z) / 2}
            for _, p in run:people() do if U.dist(p.pos, mid) <= U.m(a.shatter_radius) then F.hurt(p, a.shatter_damage * f.level_scale, f, {kind = "shatter", true_damage = true}) end end
            run:event("shatter", run:px(mid))
            unshow(w.id)
            F.unwall(w.wall)
        end
        run.walls = {}
    end
    if a.summon_count > 0 then summon(run, a) end
end)
F.on("before_hit", function(h)
    local s, t = h.src, h.target
    local run = s and Boss.runs[s.id]
    if run then
        if run.unit.ramp_damage_percent > 0 then h.damage *= 1 + (run.ramp or 0) * run.unit.ramp_damage_percent / 100 end
        if run.sacrificed and run.sacrificed[1] == h.a then h.damage *= run.sacrificed[2] / 100 end
        -- His own lying pools do not reach whoever stands on a dry stone.
        if run.unit.floor_dry and run.spots and h.shot and on_spot(run, t.pos) and (DB.ref(h.a.projectile) or {speed = 1}).speed == 0 then h.cancel = true end
    end
end)
F.on("hit", function(h)
    local s, t = h.src, h.target
    local run = t and (Boss.runs[t.id] or (t.foes and t.foes.run))
    if run and s and F.hostile(s, t) then table.insert(run.hits, h) end
    if t and Boss.runs[t.id] and run.unit.molt_hits > 0 then
        run.molt = (run.molt or 0) + 1
        if run.molt >= run.unit.molt_hits and (run.cracks or 0) < run.unit.molt_max then
            run.molt, run.cracks = 0, (run.cracks or 0) + 1
            local quick = 1 + run.cracks * run.unit.molt_speed_percent / 100
            F.mod(t, "speed", "molt", quick)
            F.mod(t, "action_speed", "molt", quick)
            run:event("molt", run:at(t))
        end
    end
    run = t and Boss.runs[t.id]
    if run and run.unit.reflect_percent > 0 and h.shot and h.guard and s then -- the Grave Knight's Shield Wall sends shots back
        local d = line(t.pos, s.pos)
        F.shot(t, h.a, DB.ref(h.a.projectile), {x = t.pos.x + d.x * 0.8, y = 1, z = t.pos.z + d.z * 0.8}, {x = d.x, y = 0, z = d.z}, {percent = run.unit.reflect_percent})
        run:event("mirror")
    end
    run = s and Boss.runs[s.id]
    if run and F.hostile(s, t) then
        local u = run.unit
        if u.heat_max > 0 then
            local vent = false
            for _, r in {u.heat_vent, u.unbound_vent} do local v = DB.ref(r) if v and (h.a == v or h.a == DB.ref(v.next_action)) then vent = true end end
            if not vent then run.heat = math.min(u.heat_max, (run.heat or 0) + u.heat_per_hit * (u.unbound_phase > 0 and s.boss_phase >= u.unbound_phase and u.unbound_heat_percent or 100) / 100) end
        end
        local st = DB.ref(h.a and h.a.hit_status)
        if u.chill_freezes and st and st.id == "slowed" and not t.dead then
            run.chill = run.chill or {}
            local c = run.chill[t.id]
            c = c and c[2] > run.tick and {c[1] + 1, run.tick + 360} or {1, run.tick + 360}
            if c[1] >= 3 then c = nil F.buff(t, DB.get("statuses/rooted"), s, {ticks = 120}) run:event("frozen", run:at(t), "Frozen!") end
            run.chill[t.id] = c
        end
    end
end)
-- Throk without the axe fights with bare hands until it is back.
local function unarmed(s, away)
    local f = s.owner
    local run = f and s.p.returns and Boss.runs[f.id]
    local fists = run and DB.ref(run.unit.unarmed_weapon)
    if not fists then return end
    run.away = math.max(0, (run.away or 0) + (away and 1 or -1))
    local w = run.away > 0 and fists or run.armed or f.weapon
    if w == f.weapon then return end
    if away then run.armed = f.weapon run.log.unarmed = (run.log.unarmed or 0) + 1 end
    f.weapon = w
    F.learn_moves(f)
end
F.on("shot", function(s) unarmed(s, true) end)
F.on("shot_end", function(s) unarmed(s, false) end)
F.on("ko", function(f)
    if not f.foes or f.foes.put_away then return end
    local unit, run = f.foes.unit, f.foes.run
    if run and run.kit and run.kit.fallen then run.kit.fallen(run, f) end
    if unit.death_burst_radius > 0 then
        for _, p in F.all(f.place) do
            if not p.dead and F.hostile(f, p) and U.dist(p.pos, f.pos) <= U.m(unit.death_burst_radius) then F.hurt(p, unit.death_burst_damage * (f.level_scale or 1), f, {kind = "burst"}) end
        end
        if Fx and Fx.at then Fx.at("death_burst", f.pos) end
    end
    if unit.category == 0 and unit.speed_percent > 1 and not f.foes.raised then
        local pool = corpses[f.place] or {}
        corpses[f.place] = pool
        table.insert(pool, {race = f.race, unit = f.unit, level = f.level, pos = {x = f.pos.x, y = f.pos.y, z = f.pos.z}, variant = f.foes.spec.variant})
        if #pool > 12 then table.remove(pool, 1) end
    end
end)
return Boss
