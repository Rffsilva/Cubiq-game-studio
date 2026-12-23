-- world: none
-- What the class rules stand on: who is near, extra hits, heals, zones, timers. Distances are the original's pixels,
-- times its 60 ticks a second; `K.now` is the clock they are measured on.
local U = require("units")
local DB = require("db")
local F = require("fight")
local B = require("sk_bake")
local K = {now = 0, echo = 0}
local C = setmetatable({}, {__index = function(_, k)
    local v = (DB.get("sim_config") or {})[k]
    if v == nil then v = require("d_defaults").SimConfig[k] end
    return v
end})
K.C = C
local handlers, waiting, jobs = {}, {}, {}
local floor, max, min = math.floor, math.max, math.min

function K.on(event, fn)
    handlers[event] = handlers[event] or {}
    table.insert(handlers[event], fn)
end
function K.each(event, ...) for _, fn in handlers[event] or {} do fn(...) end end
-- The sum of what every rule adds.
function K.sum(event, ...)
    local n = 0
    for _, fn in handlers[event] or {} do n += fn(...) or 0 end
    return n
end
function K.product(event, ...)
    local n = 1
    for _, fn in handlers[event] or {} do n *= fn(...) or 1 end
    return n
end
-- The first answer that is not nil.
function K.first(event, ...)
    for _, fn in handlers[event] or {} do
        local r = fn(...)
        if r ~= nil then return r end
    end
    return nil
end
function K.any(event, ...)
    for _, fn in handlers[event] or {} do if fn(...) then return true end end
    return false
end
function K.later(ticks, fn) table.insert(waiting, {K.now + max(ticks, 1), fn}) end
-- `fn` every `every` ticks for `ticks`; it ends early when `fn` returns true; `last` runs at the end of its time.
function K.job(ticks, every, fn, last)
    local j = {to = K.now + ticks, every = every, at = K.now + every, fn = fn, last = last}
    table.insert(jobs, j)
    return j
end
function K.tick()
    K.now = F.now
    local now = K.now
    for i = #waiting, 1, -1 do
        local w = waiting[i]
        if now >= w[1] then table.remove(waiting, i) w[2]() end
    end
    for i = #jobs, 1, -1 do
        local j = jobs[i]
        local over = j.dead or now > j.to
        if over then
            table.remove(jobs, i)
            if j.last and not j.dead then j.last() end
        elseif now >= j.at then
            j.at += j.every
            if j.fn() then j.dead = true end
        end
    end
end

-- ---- who
local none = {}
-- What the class rules remember about a fighter.
function K.of(f)
    local s = f.sk
    if not s then s = {} f.sk = s end
    return s
end
function K.up(t) return t and not t.dead and t.hp > 0 end
function K.foe(f, t) return t ~= f and K.up(t) and F.hostile(f, t) end
function K.friend(f, t) return t == f or not F.hostile(f, t) end
function K.boss(t) return t.boss and true or (t.rank or 0) >= 3 end
function K.px(a, b) return U.dist(a, b) * 40 end
function K.gap(a, b) return K.px(a.pos, b.pos) - (a.r + b.r) * 40 end
function K.toward(a, b)
    local x, z = b.x - a.x, b.z - a.z
    local d = math.sqrt(x * x + z * z)
    if d < 0.001 then return nil end
    return {x = x / d, y = 0, z = z / d}
end
-- Where a fighter is now, as a table of its own (`f.pos` moves on).
function K.at(f) return {x = f.pos.x, y = f.pos.y, z = f.pos.z} end
function K.facing(f) return U.dir(f.yaw or 0) end
function K.ahead(pos, dir, px) return {x = pos.x + dir.x * px / 40, y = pos.y or 0, z = pos.z + dir.z * px / 40} end
function K.turned(dir, rad)
    local c, s = math.cos(rad), math.sin(rad)
    return {x = dir.x * c - dir.z * s, y = 0, z = dir.x * s + dir.z * c}
end
local function gather(f, pos, px, ok)
    local out = {}
    for _, t in F.all(f.place) do
        if ok(f, t) then
            local d = K.px(pos, t.pos)
            if d <= px then table.insert(out, {d, t}) end
        end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    for i, x in out do out[i] = x[2] end
    return out
end
local function other(f, t) return t ~= f and K.up(t) and not F.hostile(f, t) end
local function side(f, t) return K.up(t) and K.friend(f, t) end
-- Enemies within `px` of a place, the nearest first.
function K.foes(f, pos, px) return gather(f, pos, px, K.foe) end
function K.allies(f, pos, px, self) return gather(f, pos, px, self and side or other) end
function K.nearest(f, pos, px, skip)
    for _, t in K.foes(f, pos, px) do if t ~= skip and not (type(skip) == "table" and skip[t]) then return t end end
    return nil
end
-- The ally with the smallest share of its Health left.
function K.worst(f, px, self)
    local best, share
    for _, t in K.allies(f, f.pos, px, self) do
        local s = t.hp / max(1, t.max_hp)
        if not best or s < share then best, share = t, s end
    end
    return best
end

-- ---- actions
K.R = DB.ref
function K.act(f, a) local x = f.act return x and x.a == a and x or nil end
function K.is_super(a) return a.is_gauge_move or (a.super_cost or 0) > 0 end
function K.is_skill(a) return a.is_special or K.is_super(a) end
function K.spell(a) return a.required_class == 2 or a.required_class == 3 end
local STAT = {"strength", "intelligence", "spirit", "dexterity"}
-- The stat an action's damage grows with (its school).
function K.school(f, a)
    local c = a.required_class
    return STAT[c] or (F.type_stats(f, a))
end
function K.zone_like(p)
    return p and (p.speed or 0) == 0 and p.lifetime >= 90 and p.motion == 0 and not p.familiar and p.rain_count == 0
        and (p.heal_pulse > 0 or p.max_hits > 1 or p.hyperarmor_percent > 0)
end

-- ---- hits: `K.echo` is above 0 while an extra hit lands, so it starts no more of them
function K.quiet(fn, ...)
    K.echo += 1
    local ok, err = pcall(fn, ...)
    K.echo -= 1
    if not ok then error(err, 0) end
    return err
end
function K.strike(f, t, a, percent, opts)
    local o = opts or {}
    o.percent = percent
    o.no_chain = true
    if not o.dir then o.dir = K.toward(o.from or f.pos, t.pos) or K.facing(f) end
    return K.quiet(F.hit, f, t, a, o)
end
-- An action's damage, or its trail's when it has none of its own.
function K.base(f, a)
    if a.damage <= 0 and a.trail_action and a.trail_action.damage > 0 then a = a.trail_action end
    return F.damage_of(f, a)
end
-- Everyone hostile within `px` of a place is hit for a share of the action's damage.
function K.area(f, a, pos, px, percent, skip, damage)
    return K.quiet(F.blast, f, pos, px, a, {damage = (damage or K.base(f, a)) * percent / 100, no_chain = true, skip = skip})
end
function K.burst(f, a, pos, px, percent, damage) return K.area(f, a, pos, px, percent, nil, damage) end
function K.number(f, a) return F.damage_of(f, a) end
-- Damage with no hit behind it: an echo, thorns, a share. `raw` still goes through the target's defense.
function K.bite(f, t, amount, raw)
    if amount > 0 and K.up(t) then K.quiet(F.hurt, t, amount, f, {kind = "echo", true_damage = not raw}) end
end
-- A ring to see where nothing is struck by it.
function K.show(f, a, pos, px) F.emit("blast", f, pos, px, a) end

-- ---- heals
function K.heal_number(f, a, amount) return F.heal_of(f, a, amount) end
function K.heal(f, t, amount) if amount > 0 and K.up(t) then return F.heal(t, amount, f) end return 0 end
function K.heal_area(f, pos, px, amount, self)
    for _, t in K.allies(f, pos, px, self) do K.heal(f, t, amount) end
end

-- ---- states
local BAD = {bleeding = true, burning = true, chilled = true, slowed = true, staggered = true, stunned = true}
function K.harm(b)
    return BAD[b.id] or b.rooted or b.dot_damage > 0 or b.move_speed_percent < 100 or b.damage_dealt_percent < 100 or b.sch_no_skills
        or b.sch_taken_more_percent > 0 or b.sch_familiar_more_percent > 0 or b.sch_mend_on_hit_percent > 0 or b.holy_taken_percent > 0
        or b.clr_absolve_percent > 0
end
function K.under(t, id) return t.buffs and t.buffs[id] or nil end
-- Goes through every state on a fighter: fn(b, x) with x = {b, left, by}; what it returns first is the answer.
function K.states(t, fn)
    for _, x in t.buffs or none do
        local b = DB.ref(x.b)
        local r = b and fn(b, x)
        if r then return r end
    end
    return nil
end
function K.total(t, field)
    local n = 0
    for _, x in t.buffs or none do n += x.b[field] or 0 end
    return n
end
function K.afflicted(t) return K.states(t, K.harm) and true or false end
function K.held(t) return K.states(t, function(b) return b.rooted end) and true or false end
function K.status(f, t, b, ticks)
    b = DB.ref(b)
    if b and K.up(t) then F.buff(t, b, f, ticks and {ticks = ticks} or nil) end
end
function K.named(f, t, id, ticks) K.status(f, t, DB.get("statuses/" .. id), ticks) end
function K.marked(t) local m = t.mark return m and m.left > 0 and m or nil end
function K.mark(f, t, percent, frames, heal) if K.up(t) then F.mark(t, percent, frames, heal or 0, f) end end
function K.taunt(f, t, ticks)
    if F.taunt then F.taunt(t, f, ticks) return end
    local ok, ai = pcall(require, "ai")
    if ok and t.brain then ai.taunt(t, f, ticks) end
end

-- ---- moving
function K.push(f, t, dir, px, ticks)
    if px < 0 then dir, px = {x = -dir.x, y = 0, z = -dir.z}, -px end
    if px > 0 and not K.boss(t) then F.push(t, dir, px, ticks or 10) end
end
function K.slide(f, t, to, ticks)
    local d = K.toward(t.pos, to)
    if d then K.push(f, t, d, K.px(t.pos, to), ticks or 10) end
end
function K.go(f, pos, look)
    if F.warp then F.warp(f, pos) else game.teleport(f.id, pos) f.pos = pos end
    if look and F.face then F.face(f, look) end
end
-- Beside a fighter, on the side you come from.
function K.beside(f, t, gap)
    local d = K.toward(f.pos, t.pos) or K.facing(f)
    K.go(f, K.ahead(t.pos, d, -(t.r * 40 + f.r * 40 + (gap or 6))), t.pos)
end
-- The way the fighter's stick is held, nil when it is not.
function K.stick(f)
    local s = f.stick
    return s and K.toward({x = 0, z = 0}, s) or nil
end

-- ---- what a fighter pays with
function K.mana(f, n) f.mana = U.clamp((f.mana or 0) + n, 0, f.max_mana or 0) end
function K.stamina(f, n) f.stamina = U.clamp((f.stamina or 0) + n, 0, f.max_stamina or 0) end
function K.gauge(f, n) f.sg = U.clamp((f.sg or 0) + n, 0, f.max_sg or 300) end
function K.barrier(f, n, cap) f.barrier = min(cap or math.huge, (f.barrier or 0) + n) end

-- ---- shots and zones
function K.tile(f, a, pos, dir, opts)
    if a and a.projectile then return F.shot(f, a, DB.ref(a.projectile), pos, dir or K.facing(f), opts or {child = true}) end
    return nil
end
-- The projectiles and zones of a fighter that still live.
function K.shots(f)
    local out = {}
    for _, s in F.zones(f.place) do if s.owner == f and s.left > 0 then table.insert(out, s) end end
    return out
end
function K.beasts(f, shades)
    local out = {}
    for _, s in K.shots(f) do
        if s.p and (s.p.shade or (not shades and s.p.familiar)) then table.insert(out, s) end
    end
    return out
end
function K.touches(s, t) return F.shot_touches(s, t) end

-- A ring of rubble `px` wide that no body crosses.
function K.ring(f, pos, px, seconds)
    if not F.wall or px <= 0 then return end
    local r, n = px / 80, C.ring_heaps
    local function corner(i) local a = i * 2 * math.pi / n return {x = pos.x + math.cos(a) * r, y = 0, z = pos.z + math.sin(a) * r} end
    for i = 1, n do F.wall(f.place, corner(i - 1), corner(i), C.rift_width_px, seconds * 60) end
end

-- ---- gear cuts: what the set bonuses of the worn armor give (gear_cuts.gd)
local function worn(f)
    local out, seen = {}, {}
    for _, piece in f.armor or none do
        local id = piece and piece.cut
        if id and id ~= "" then seen[id] = (seen[id] or 0) + 1 end
    end
    for _, r in (DB.get("loot/cut_table") or none).cuts or none do
        local c = DB.ref(r)
        local n = c and seen[c.id] or 0
        if n >= 2 and (c.bonus_two_rule or "") ~= "" then table.insert(out, {c.bonus_two_rule, c.bonus_two_values}) end
        if n >= 4 and (c.bonus_four_rule or "") ~= "" then table.insert(out, {c.bonus_four_rule, c.bonus_four_values}) end
    end
    local rules = {}
    for _, x in out do
        local have = rules[x[1]] or {}
        for i, v in x[2] or none do have[i] = (have[i] or 0) + v end
        rules[x[1]] = have
    end
    return rules
end
-- Value `i` (from 1) of a set bonus the fighter wears, 0 without it.
function K.rule(f, name, i)
    local rules = f.sheet and f.sheet.rules
    if not rules then
        if not f.armor then return 0 end
        local s = K.of(f)
        if s.rules_of ~= f.armor then s.rules, s.rules_of = worn(f), f.armor end
        rules = s.rules
    end
    local r = rules[name]
    return r and r[i or 1] or 0
end
K.B = B
K.F = F
K.floor = floor
return K
