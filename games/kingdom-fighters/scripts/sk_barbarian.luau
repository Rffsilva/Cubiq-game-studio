-- world: none
-- The Barbarian's capstones (combat_sim.gd, "Barbarian capstones"): splashes, riders on the horns, lines of broken ground, rifts, the Headsman.
local K = require("sk_kit")
local C = K.C
local F = K.F
local WAYS = {[1] = {0}, [2] = {0, 4}, [3] = {0, 2, 6}, [4] = {0, 2, 4, 6}, [5] = {7, 0, 1}, [6] = {2, 6}}
local ALL = {0, 1, 2, 3, 4, 5, 6, 7}

local function lines(f, a)
    local d = K.facing(f)
    local from = K.ahead(f.pos, d, a.line_offset_px)
    for _, way in WAYS[a.line_dirs] or ALL do
        local e = K.turned(d, way * math.pi / 4)
        for k = 1, a.line_count do K.tile(f, a.line_tile, K.ahead(from, e, k * a.line_spacing), e) end
    end
end
local function rift(f, a)
    local d, thick = K.facing(f), C.rift_width_px
    if not a.rift_ring then F.wall(f.place, K.ahead(f.pos, d, 40), K.ahead(f.pos, d, 40 + a.rift_px), thick, a.rift_ticks, {owner = f}) return end
    local corner = {}
    for i = 0, 3 do corner[i] = K.ahead(f.pos, K.turned({x = 1, y = 0, z = 0}, math.pi / 4 + i * math.pi / 2), a.rift_px * math.sqrt(2)) end
    for i = 0, 3 do F.wall(f.place, corner[i], corner[(i + 1) % 4], thick, a.rift_ticks, {owner = f}) end
end
K.on("active", function(f, a)
    if a.line_count > 0 and a.line_tile then lines(f, a) end
    if a.rift_px > 0 then rift(f, a) end
end)

-- Riders: carried until the charge ends, then thrown.
local function moving(a, act) return a.move_frames > 0 and act.t >= a.move_start and act.t < a.move_start + a.move_frames end
local function drop(f, a, act)
    for _, t in act.riders or {} do
        t.push_on = nil
        if K.up(t) and a.carry_throw_px > 0 then
            K.push(f, t, K.facing(f), a.carry_throw_px, C.land_burst_push_frames)
            if a.carry_status then K.status(f, t, a.carry_status) end
        end
    end
    act.riders = nil
end
K.on("during", function(f, a, act)
    if not act.riders then return end
    if not moving(a, act) then drop(f, a, act) return end
    local d = K.facing(f)
    local side = K.turned(d, math.pi / 2)
    for i, t in act.riders do
        if K.up(t) then
            local slot = math.floor(i / 2) * (i % 2 == 0 and 1 or -1)
            K.go(t, K.ahead(K.ahead(f.pos, d, (f.r + t.r) * 40), side, slot * t.r * 80))
        end
    end
end)
K.on("ended", function(f, a, act) if act.riders then drop(f, a, act) end end)

K.on("more", function(h)
    local a, t = h.a, h.target
    return a.stagger_bonus_percent > 0 and (t.stun or K.under(t, "staggered")) and a.stagger_bonus_percent or 0
end)
K.on("fell", function(h)
    local t = h.target
    return h.a.fells_grunts and t.unit_data ~= nil and not K.boss(t) and (t.rank or 0) == 0
end)
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if a.fells_grunts and not K.up(t) then
        local s = K.of(f)
        s.felled = (s.felled or 0) + 1
        F.mod(f, "super_cost", "headsman", math.max(0.25, 1 - s.felled * C.fell_discount_percent / 100))
        if a.kill_heal_percent > 0 then K.heal(f, f, f.max_hp * a.kill_heal_percent / 100) end
    end
    if K.echo > 0 then return end
    if a.splash_count > 0 then F.blast(f, t.pos, C.status_burst_radius_px, a, {percent = a.splash_percent, limit = a.splash_count, skip = t, no_chain = true}) end
    if a.bleed_mana > 0 and h.had.bleeding then K.mana(f, a.bleed_mana) end
    local act = K.act(f, a)
    if a.carry_count > 0 and act and h.melee and K.up(t) and not K.boss(t) and moving(a, act) then
        act.riders = act.riders or {}
        if #act.riders < a.carry_count then table.insert(act.riders, t) end
    end
end)
K.on("start", function(f, a)
    -- The discount is for one stroke; what this one fells counts for the next.
    if a.fells_grunts then K.of(f).felled = 0 F.mod(f, "super_cost", "headsman", nil) end
end)
-- Spirit bulls run at both sides instead of one ahead.
K.on("loosed", function(f, a, out, act)
    local s = act and out[1]
    if not s or a.flank_px <= 0 then return end
    local side = K.turned(s.dir, math.pi / 2)
    s.damage *= a.flank_percent / 100
    F.shot(f, a, s.p, K.ahead(s.pos, side, a.flank_px), s.dir, {child = true, act = act, damage = s.damage})
    s.pos = K.ahead(s.pos, side, -a.flank_px)
end)
-- A wall of stone stops what flies into it.
K.on("zones", function(place, zones)
    for _, w in zones do
        if w.a.blocks_shots and w.left > 0 then
            for _, q in zones do
                if q.p.speed > 0 and q.left > 0 and F.hostile(w.owner, q.owner) and K.px(w.pos, q.pos) <= w.radius + q.radius then F.end_shot(q, "stopped") end
            end
        end
    end
end)

-- ---- gear: Wall, Reaver, Quake
K.on("more", function(h) return K.school(h.src, h.a) == "strength" and K.rule(h.src, "barbarian_reaver_melee") or 0 end)
K.on("taken", function(h)
    local t = h.target
    local per = K.rule(t, "barbarian_wall_guard")
    if per <= 0 then return 1 end
    local n = 0
    for _, c in F.all(t.place) do if c.act and c.brain and c.brain.target == t and K.foe(t, c) then n += 1 end end
    return 1 - math.min(n * per, K.rule(t, "barbarian_wall_guard", 2)) / 100
end)
K.on("hit", function(h)
    local f, a = h.src, h.a
    local leech, seconds = K.rule(f, "barbarian_reaver_leech"), K.rule(f, "barbarian_quake_crack")
    if leech > 0 and K.under(h.target, "bleeding") then K.heal(f, f, h.damage * leech / 100) end
    if seconds > 0 and a.is_special and a.area_radius > 0 and f.act and not f.act.cracked then
        f.act.cracked = true
        K.tile(f, K.B.live("loot/quake_crack"), f.pos, nil, {child = true, ticks = seconds * 60})
    end
end)
return {}
