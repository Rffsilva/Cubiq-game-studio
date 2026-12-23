-- world: none
-- The rules of a fight, the original's at its own numbers (pixels, 60 ticks a second) while the world runs in metres at 30.
--
-- Fighters: F.add(id, spec) -> f, F.of(id) (a player's id or its body's), F.remove(f), F.all(place), F.refit(f, spec) (new gear, bars keep their share),
--   F.enter(f, place, pos), F.warp(f, pos), F.face(f, pos), F.hostile(a, b), F.nearest(f, px, filter), F.near(place, pos, px, fn).
--   A player's own figure always looks where the camera looks, so it is hidden and `f.body` stands in for it: put rigs, weapons, clips and
--   effects on `f.body` (the same as `f.id` for everyone else). F.of(f.body) finds the fighter too.
--   Beside the fields of the design: `body`, `player` (its id, or nil), `r` (body radius in metres), `stick` ({x, z} held direction or nil), `stun` (60ths left), `rooted`,
--   `safe` (60ths nothing touches it), `no_harm`, `tomb` (friend's hits left to raise it), `mark`, `hex`, `cd` ({slot = 60ths}), `spec`, `sheet`, `dormant` (true: asleep),
--   `hidden`, `still` (no push moves it), `free_skills`, `free_supers`, `tireless` (training), `locked` (a mode holds it still: a countdown), `menu` (its player has one open), `hurt_by`, `riposte`, `kit_version` (raise it to prepare actions anew).
-- Buttons: F.press(f, button, dir) and F.release(f, button, dir): "combo", "unique", "block", "medium", "dodge", "special1".."special3", "super". F.start(f, a, {dir, target, slot, free, force}).
--   F.ready(f, slot, a), F.free(f), F.cooldown(f, slot) -> when it is ready (game.time), how long in all; F.weapon(f) (with its form's moves), F.next_combo(f).
-- Act: {a, t, phase, slot, dir, target, heal_target, struck = {[f] = true}, contact, wind (wind-up left), total, speed}. A handler of "start" may set `move_px` and `heading`
--   ({x, z}: another way and distance for its movement), `hold`; `F.turn(f, dir)` turns a running action.
-- Hits: F.hit(src, target, a, opts), F.blast(src, pos, px, a, opts), F.hurt, F.heal, F.heal_near, F.cast_heal, F.take, F.mark, F.poise, F.stun, F.interrupt, F.push, F.ko, F.revive: see fight_hit, statuses.
--   A hit h: src, target, a, act, melee, shot, dir, level, poise, damage (before armor until "struck", then what it dealt), more (percent, added to the others), bonus (flat, past armor),
--   push, push_ticks, no_push, taunt, status, status_ticks, blocked, stunned, interrupted, killed, echo (an extra hit).
-- Numbers: F.damage_of(f, a), F.heal_of(f, a, base), F.after_defense(n, t), F.mana_cost, F.stamina_cost, F.super_cost, F.type_stats.
--   F.mod(f, key, name, value or nil, ticks60): named changes. Factors: speed, action_speed, damage, taken, defense, healing, heal_taken, max_hp, max_mana, max_stamina, max_barrier, poise, poise_taken,
--   poise_damage, mana_cost, dodge_cost, super_cost, block_cost, block_poise, super_gain, mana_gain, health_regen, mana_regen, stamina_regen, barrier_regen, cooldown, area, shot_speed, status_length,
--   status_time, buff_time, dodge_distance. Sums: bonus_max_hp, bonus_barrier, bonus_reach, bonus_hyperarmor, bonus_steady (no stun, no status), bonus_familiars. F.total(f, key) reads one.
-- Shots: F.shot (one), F.loose (all an action carries), F.zones(place), F.end_shot, F.turn_shot, F.wall, F.unwall, F.telegraph, F.on_shape: see shots.
-- Place: F.arena(place, {blocked = fn(x, z, r) -> true, ground = fn(x, z) -> y}) spares monsters the rays; F.clear(place).
-- Events, F.on(name, fn), beside the design's: hurt(t, n, src, opts), struck(h) (damage dealt, before anything follows), evade(t, src, act, shot), guard_broken(t, src), taunt, mark, stun_end, tomb(t, by, left),
--   heal_wave(src, pos, px, a), blast(src, pos, px, a), loosed(f, a, shots, act), shot_turn, batted, zone(s) (a beat of a lying zone), telegraph, telegraph_end(t, why), wall, wall_end, landed(f, act)
--   (its movement is over), step(f, act, lo, hi) (those 60ths pass now), summon(f, act), refused(f, slot, why), crash(f, act), moved(f, place).
--   Questions, where a handler answers true: before_ko(f, killer) (it lives), hold(f, act, ticks) (time stands still in the action), veto(f, slot, a) (it may not start), shot_wall(s) (it does not end there).
--   Changes, where a handler returns the new value: press(a, f, button, dir), next_action(a, f, act).
local U = require("units")
local DB = require("db")
local F = {now = 0, cost = 0, base_walk = 5.2}
local floor, min, max, sqrt, abs, cos, sin, atan2 = math.floor, math.min, math.max, math.sqrt, math.abs, math.cos, math.sin, math.atan2
local M = U.PX

-- ---- events
local hooks, told = {}, {}
function F.on(name, fn)
    hooks[name] = hooks[name] or {}
    table.insert(hooks[name], fn)
end
local function broke(name, err)
    local text = name .. ": " .. tostring(err)
    if (told[text] or -600) + 600 > F.now then return end
    told[text] = F.now
    game.log("fight hook " .. text)
end
function F.emit(name, ...)
    local list = hooks[name]
    if not list then return end
    for _, fn in list do
        local ok, err = pcall(fn, ...)
        if not ok then broke(name, err) end
    end
end
function F.ask(name, ...)
    for _, fn in hooks[name] or {} do
        local ok, yes = pcall(fn, ...)
        if not ok then broke(name, yes) elseif yes then return true end
    end
    return false
end
function F.change(name, value, ...)
    for _, fn in hooks[name] or {} do
        local ok, v = pcall(fn, value, ...)
        if not ok then broke(name, v) elseif v ~= nil then value = v end
    end
    return value
end
local emit = F.emit

-- ---- who is where
local by_id, order, places, arenas, NONE = {}, {}, {}, {}, {}
function F.of(id) return by_id[id] end
function F.list(place) return places[place] or NONE end
function F.all(place)
    if place == nil then return table.clone(order) end
    return table.clone(places[place] or NONE)
end
function F.hostile(a, b) return a ~= b and a.team ~= b.team end
function F.arena(place, rules) arenas[place] = rules end
-- No room there for a body of r metres, by the place's own rules.
function F.blocked(place, x, z, r) local a = arenas[place] return a ~= nil and a.blocked ~= nil and a.blocked(x, z, r or 0) end
local function leave(f)
    local list = places[f.listed]
    local i = list and table.find(list, f)
    if i then table.remove(list, i) end
    if list and #list == 0 then places[f.listed] = nil end
    f.listed = nil
end
local function list_in(f)
    leave(f)
    f.listed = f.place
    if not places[f.place] then places[f.place] = {} end
    table.insert(places[f.place], f)
end
function F.near(place, pos, px, fn)
    local reach = px * M
    for _, t in table.clone(F.list(place)) do
        local x, z, r = t.pos.x - pos.x, t.pos.z - pos.z, reach + t.r
        if not t.dead and x * x + z * z <= r * r and fn(t) then return t end
    end
    return nil
end
function F.nearest(f, px, filter)
    local best, near = nil, px and px * M or math.huge
    for _, t in F.list(f.place) do
        if t ~= f and not t.dead and not t.hidden and F.hostile(f, t) and (not filter or filter(t)) then
            local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
            local d = sqrt(x * x + z * z) - f.r - t.r
            if d <= near then best, near = t, d end
        end
    end
    return best, near / M
end

require("fight_rules")(F)
require("statuses")(F)
require("shots")(F)
require("fight_hit")(F)
local C, ref = F.C, F.ref
local MAX_CHAIN = C.chain_window_frames

local function take_spec(f, spec)
    f.spec = spec
    for _, k in {"team", "name", "race", "unit", "boss", "soldier", "party", "sheet", "owner", "telegraphs", "unit_data", "race_data", "tireless", "free_skills", "free_supers", "tombstone", "class", "skill_level"} do
        if spec[k] ~= nil then f[k] = spec[k] end
    end
    f.level, f.rank, f.size = spec.level or 1, spec.rank or 0, spec.size or 100
    f.radius = spec.radius or 24
    f.r = f.radius * M
    f.stats, f.armor = spec.stats or {}, spec.armor or {}
    f.weapon = ref(spec.weapon) or DB.ref(C.default_weapon)
    f.specials, f.supers = {}, {}
    -- An empty slot stays a hole, so the third button is still the third.
    for i, a in spec.specials or NONE do f.specials[i] = ref(a) or false end
    if spec.supers then for i, a in spec.supers do f.supers[i] = ref(a) or false end elseif spec.super then f.supers[1] = ref(spec.super) end
    f.dodge = ref(spec.dodge) or f.player and DB.get("actions/dodge") or nil
    f.pace = (spec.action_speed or 100) / 100 * (spec.attack_speed or 100) / 100
    f.super_gauge = spec.super_gauge ~= false
    f.regen = spec.health_regen or f.player ~= nil and spec.health_regen ~= false
    f.kit_version = (f.kit_version or 0) + 1
    F.measure(f, spec)
    F.recount(f)
    F.learn_moves(f)
end
function F.add(id, spec)
    if by_id[id] then F.remove(by_id[id]) end
    local e = game.entity(id)
    local f = {id = id, body = spec.body or id, team = "wild", place = spec.place or "world", yaw = math.rad(e and e.yaw or 0), pos = e and {x = e.pos.x, y = e.pos.y, z = e.pos.z} or {x = 0, y = 0, z = 0},
        buffs = {}, mods = {}, total = {}, expire = math.huge, cd = {}, cd_long = {}, down = {}, cast_hold = {}, poise = 0, barrier = 0, stagger = 0, sg = 0, dead = false, carry = 0, wx = 0, wz = 0, share = 1, kit = {}}
    f.player = e and e.is_player and id or nil
    f.hold_casts = f.player ~= nil
    f.shown_yaw = f.yaw
    f.hp, f.mana, f.stamina = 1, 0, 0
    take_spec(f, spec)
    f.hp, f.mana, f.stamina, f.barrier = f.max_hp, f.max_mana, f.max_stamina, f.max_barrier
    by_id[id] = f
    by_id[f.body] = f
    table.insert(order, f)
    list_in(f)
    emit("add", f)
    return f
end
-- The same fighter with another sheet: gear put on, a level gained. The bars keep their share.
function F.refit(f, spec)
    local hp, mana, stamina = f.hp / f.max_hp, f.max_mana > 0 and f.mana / f.max_mana or 1, f.stamina / f.max_stamina
    take_spec(f, spec)
    f.hp, f.mana, f.stamina, f.barrier, f.sg = f.dead and 0 or max(1, f.max_hp * hp), f.max_mana * mana, f.max_stamina * stamina, min(f.barrier, f.max_barrier), min(f.sg, f.max_sg)
    emit("refit", f)
end
function F.set_body(f, id)
    if f.body ~= f.id then by_id[f.body] = nil end
    f.body = id or f.id
    by_id[f.body] = f
end
function F.remove(f)
    if not f or f.gone then return end
    F.drop_act(f, "gone")
    f.gone = true
    leave(f)
    local i = table.find(order, f)
    if i then table.remove(order, i) end
    if by_id[f.id] == f then by_id[f.id] = nil end
    if by_id[f.body] == f then by_id[f.body] = nil end
    emit("gone", f)
end
function F.warp(f, pos)
    if f.gone then return end    -- a corpse taken away while a move still dragged it
    f.pos.x, f.pos.y, f.pos.z = pos.x, pos.y or f.pos.y, pos.z
    f.push_on, f.ray = nil, nil
    game.move(f.id, f.pos, f.player and nil or math.deg(f.shown_yaw))
    if f.body ~= f.id then game.move(f.body, f.pos, math.deg(f.shown_yaw)) end
end
F.place = F.warp
function F.enter(f, place, pos)
    f.place = place
    list_in(f)
    if pos then F.warp(f, pos) end
    emit("moved", f, place)
end
function F.face(f, pos)
    local x, z = pos.x - f.pos.x, pos.z - f.pos.z
    if x * x + z * z > 1e-6 then f.yaw = atan2(z, x) end
end
function F.turn(f, dir)
    f.yaw = atan2(dir.z, dir.x)
    if f.act then f.act.dir = {x = cos(f.yaw), y = 0, z = sin(f.yaw)} end
end
-- Everything as it was at the start: for a new round, a new life.
function F.renew(f)
    local lay = f.dead
    F.drop_act(f, "renew")
    for id in f.buffs do F.unbuff(f, id) end
    f.dead, f.tomb, f.stun, f.stun_immune, f.root_immune, f.mark, f.hex, f.queued, f.push_on, f.safe = false, nil, nil, nil, nil, nil, nil, nil, nil, nil
    f.stagger, f.poise = 0, 0
    table.clear(f.cd)
    if f.sk then f.sk.risen = nil end
    F.recount(f)
    f.hp, f.mana, f.stamina, f.barrier = f.max_hp, f.max_mana, f.max_stamina, f.max_barrier
    if lay then emit("revive", f) end               -- the figure gets up and a tombstone goes
end

-- ---- moves and what stops them
local function prepared(f, slot, a)
    if not a or not F.prepare then return a end
    if f.kit_of ~= f.kit_version then f.kit_of, f.kit = f.kit_version, {} end
    local got = f.kit[a]
    if got == nil then
        local ok, b = pcall(F.prepare, f, slot, a)
        if not ok then broke("prepare", b) b = nil end
        got = ref(b) or a
        f.kit[a] = got
    end
    return got
end
F.prepared = prepared
local SPECIAL = {"special1", "special2", "special3"}
local function slot_name(slot) if type(slot) == "number" then return SPECIAL[slot] or "special" .. slot end return slot end
-- What a button plays now.
function F.action_of(f, slot)
    slot = slot_name(slot)
    local w, a = F.weapon(f), nil
    if slot == "combo" then a = ref(w.light_attack)
    elseif slot == "medium" then a = ref(w.medium_attack)
    elseif slot == "unique" then a = ref(w.unique) or ref(w.heavy_attack)
    elseif slot == "block" then a = w.shield and not f.soldier and ref(w.defense) or nil
    elseif slot == "dodge" then a = f.dodge
    elseif slot == "super" then a = f.supers[1]
    else a = f.specials[tonumber(string.match(slot or "", "^special(%d+)$")) or 0] end
    return a and prepared(f, slot, a) or nil
end
local function phase_of(act)
    local a, t = act.a, act.t
    return t < a.startup and "startup" or t < a.startup + a.active and "active" or "recovery"
end
local function casting(act) return act.a.cast_shape == 1 and act.phase == "startup" end
local function channeling(act) return act.a.cast_shape == 2 and act.phase ~= "recovery" end
F.casting = function(f) return f.act ~= nil and casting(f.act) end
function F.free(f) return not f.act and not f.stun and not f.dead and not f.locked and not f.menu and not f.gone end
local function dash_window(act) return act.a.kind == 2 and act.total - act.t <= C.dash_attack_window_frames end
local function in_chain(act) return act.t > act.a.startup and act.t < act.a.startup + act.a.active + MAX_CHAIN end
-- The next hit of the Combo while the last one still swings.
function F.next_combo(f)
    local act = f.act
    if not act or act.a.kind ~= 0 or act.a.gatling_slot == 0 or act.slot ~= "combo" or not in_chain(act) then return nil end
    local w = F.weapon(f)
    for _, k in {"light_attack", "medium_attack", "heavy_attack"} do
        local a = ref(w[k])
        if a and a.gatling_slot == act.a.gatling_slot + 1 then return prepared(f, "combo", a) end
    end
    return nil
end
-- What it lacks, or nil when it can be paid.
local function lacks(f, slot, a)
    if a.super_cost > 0 and f.sg < F.super_cost(f, a) then return "gauge" end
    if f.mana < F.mana_cost(f, a) then return "mana" end
    if f.cd[slot] and not f.free_skills then return "cooldown" end
    if f.stamina < F.stamina_cost(f, a) then return "stamina" end
    if not F.has_class(f, a) then return "weapon" end
    if a.sig_health_gate and f.hp <= f.max_hp * a.health_cost_percent / 100 then return "health" end
    local n = f.boss_phase or 0
    if n < a.min_boss_phase or a.max_boss_phase >= 0 and n > a.max_boss_phase then return "phase" end
    if a.is_special or a.super_cost > 0 then for _, e in f.buffs do if e.b.sch_no_skills then return "silenced" end end end
    if F.ask("veto", f, slot, a) then return "veto" end
    return nil
end
function F.ready(f, slot, a)
    slot = slot_name(slot)
    a = ref(a) or F.action_of(f, slot)
    return a ~= nil and a ~= false and lacks(f, slot, prepared(f, slot, a)) == nil
end
function F.cooldown(f, slot)
    local left = f.cd[slot_name(slot)]
    if not left then return nil end
    return game.time() + left / 60, (f.cd_long[slot_name(slot)] or left) / 60
end
do
    -- The gauges ask by slot, the rules by action.
    local stamina, mana, super = F.stamina_cost, F.mana_cost, F.super_cost
    local function either(fn) return function(f, a) if type(a) == "string" and string.sub(a, 1, 1) ~= "@" then a = F.action_of(f, a) end a = ref(a) return a and fn(f, a) or 0 end end
    F.stamina_cost, F.mana_cost, F.super_cost = either(stamina), either(mana), either(super)
end
-- May the running action give way to this one?
local function gives_way(f, slot, a)
    local act = f.act
    if not act then return true end
    if a.kind == 2 then return act.a.kind ~= 2 and (act.phase == "recovery" or casting(act) or channeling(act)) end
    if a.super_cost > 0 then return a.cancels_anything or not act.a.is_gauge_move and (act.a.kind == 2 or act.phase == "startup") end
    if a.kind == 0 and (slot == "medium" or slot == "unique") and dash_window(act) then return true end
    if act.again and slot == act.slot then return true end
    return false
end

-- ---- aim
local function score(f, t, dir)
    local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
    local d = sqrt(x * x + z * z)
    if d < 1e-4 then return 1 end
    return (x * dir.x + z * dir.z) / d
end
-- Who stands close enough is faced by himself; with the pointer only who it points at.
local function auto_face(f, a, dir)
    local range = a.auto_face_range
    if range <= 0 then
        if a.kind ~= 0 then return nil end
        local light = ref(F.weapon(f).light_attack)
        range = light and light.auto_face_range or 0
    end
    range = range * f.size / 100
    if range <= 0 then return nil end
    local best, aim, near
    for _, t in F.list(f.place) do
        if t ~= f and not t.dead and not t.hidden and F.hostile(f, t) then
            local gap = U.dist(f.pos, t.pos) / M - f.radius - t.radius
            if gap <= range then
                local s = dir and score(f, t, dir) or 0
                if (not f.free_aim or not dir or s >= 0.7) and (not best or s > aim or s == aim and gap < near) then best, aim, near = t, s, gap end
            end
        end
    end
    return best
end
function F.assisted(f, a)
    if not a.aim_assist or a.telegraphed or f.act and f.act.painted then return false end
    if a.gatling_slot ~= 0 and not a.is_special and a.super_cost <= 0 then return false end
    return a.move_distance > 0 or a.projectile ~= nil
end
function F.aim_target(f, dir)
    local best, most = nil, C.aim_assist_cone_cos / 1000
    for _, t in F.list(f.place) do
        if t ~= f and not t.dead and not t.hidden and F.hostile(f, t) and U.dist(f.pos, t.pos) <= C.aim_assist_range * M then
            local s = score(f, t, dir)
            if s >= most and F.line_clear(f.place, f.pos, t.pos) then best, most = t, s end
        end
    end
    return best
end

-- ---- an action begins and ends
local function shape_of(f, a, dir)
    local p = ref(a.projectile)
    if a.area_radius > 0 then return {kind = "circle", pos = f.pos, dir = dir, radius = F.area_of(f, a) / M} end
    if F.has_hitbox(a) then
        local cone = F.cone_of(a)
        return {kind = cone > 0 and "cone" or "box", pos = f.pos, dir = dir, reach = F.reach_of(f, a) / M + max(0, a.move_distance), half = a.half_width * f.size / 100, cone = cone * 100}
    end
    if not p or p.rain_count > 0 or p.motion ~= 0 or p.marker then return nil end
    if p.speed > 0 then return {kind = "box", pos = f.pos, dir = dir, reach = p.spawn_distance + p.speed * p.lifetime / 60, half = p.radius} end
    local at = {x = f.pos.x + dir.x * p.spawn_distance * M, y = f.pos.y, z = f.pos.z + dir.z * p.spawn_distance * M}
    return {kind = "circle", pos = at, dir = dir, radius = max(p.radius, p.burst_radius)}
end
F.shape_of = shape_of
local serial = 0
local function enter(f, a, slot, dir, target)
    serial += 1
    local act = {a = a, t = 0, phase = a.startup > 0 and "startup" or "active", slot = slot, dir = dir, target = target, struck = {}, evaded = {}, count = 0, serial = serial, total = a.startup + a.active + a.recovery, wind = 0}
    f.act, f.carry = act, 0
    if a.kind == 0 and f.telegraphs and not f.boss and not a.telegraphed and (a.gatling_slot == 3 or a.is_special or a.super_cost > 0 or slot == "unique") then
        act.painted = true
        act.wind = max(0, C.telegraph_min_frames - a.startup)
    end
    act.speed = a.kind == 0 and f.pace * (100 + f.haste) / 100 * F.total(f, "action_speed") or 1
    emit("start", f, act)
    if f.act ~= act then return act end
    if a.cast_shape ~= 0 then emit("cast", f, act) end
    if act.painted or a.telegraphed and a.kind == 0 then
        local shape = shape_of(f, a, act.dir)
        if shape then act.paint = F.telegraph(f.place, shape, act.wind + a.startup / act.speed, {owner = f, act = act}) end
    end
    return act
end
function F.drop_act(f, why)
    local act = f.act
    if not act then return end
    f.act = nil
    act.over = why
    emit("finish", f, act, why)
end
function F.cancel(f) f.queued = nil F.drop_act(f, "cancelled") end
local function begin(f, slot, a, dir, opts)
    local old = f.act
    local free, dash = opts and opts.free, false
    if old then
        dash = a.kind == 0 and a.super_cost <= 0 and dash_window(old)
        -- What had not happened yet costs nothing.
        if old.paid and (a.super_cost > 0 and old.phase == "startup" or a.kind == 2 and casting(old)) then
            f.mana, f.stamina = min(f.max_mana, f.mana + old.paid.mana), min(f.max_stamina, f.stamina + old.paid.stamina)
            if old.cd then f.cd[old.cd] = nil end
        end
        F.drop_act(f, "chained")
    end
    if dir then f.yaw = atan2(dir.z, dir.x) end
    local target = opts and opts.target
    if not (opts and opts.exact) then
        target = auto_face(f, a, dir) or target
        if target then F.face(f, target.pos) end
    end
    local face = {x = cos(f.yaw), y = 0, z = sin(f.yaw)}
    local paid, cd = {mana = 0, stamina = 0}, nil
    if not free then
        paid.mana, paid.stamina = F.mana_cost(f, a), a.kind == 1 and 0 or F.stamina_cost(f, a)
        f.mana -= paid.mana
        f.stamina -= paid.stamina
        f.sg = max(0, f.sg - F.super_cost(f, a))
        if a.health_cost_percent > 0 then f.hp = max(min(f.hp, 1), f.hp - f.max_hp * a.health_cost_percent / 100) end
        if a.is_special and a.cooldown_ticks > 0 and slot and not f.free_skills then
            cd = slot
            f.cd[slot], f.cd_long[slot] = a.cooldown_ticks, a.cooldown_ticks
        end
    end
    local act = enter(f, a, slot, face, target)
    act.paid, act.cd = paid, cd
    act.heal_target = F.heal_target(f, a, dir)
    if dash and f.act == act then act.t, act.phase, act.dashed = a.startup, "active", true end
    return act
end
-- Any action, now. opts: dir, target, slot, free (costs nothing), exact (no turning to who stands close), force (even while stunned)
function F.start(f, a, opts)
    opts = opts or {}
    a = ref(a)
    if not a or f.dead or f.gone or f.stun and not opts.force then return nil end
    local slot = slot_name(opts.slot)
    if not opts.free then
        a = prepared(f, slot, a)
        if lacks(f, slot, a) then return nil end
    end
    return begin(f, slot, a, opts.dir and F.facing(opts.dir.x, opts.dir.z), opts)
end

-- ---- buttons
local function try(f)
    local q = f.queued
    if not q or f.stun or f.dead or f.locked or f.menu then return false end
    local slot, a = q.slot, q.a
    if slot == "combo" and f.act then
        local nxt = F.next_combo(f)
        if nxt then a = nxt
        elseif dash_window(f.act) then slot, a = "medium", F.action_of(f, "medium") or a end
        if not nxt and not gives_way(f, slot, a) then return false end
    elseif not gives_way(f, slot, a) then return false end
    local why = lacks(f, slot, a)
    if why then
        if not q.told then q.told = true emit("refused", f, slot, why) end
        return false
    end
    f.queued = nil
    begin(f, slot == "medium" and q.slot == "combo" and "combo" or slot, a, q.dir)
    return true
end
local function queue(f, slot, a, dir)
    a = F.change("press", a, f, slot, dir)
    if not a then return false end
    local skill = a.is_special or a.super_cost > 0
    f.queued = {slot = slot, a = a, dir = dir, left = (skill and C.skill_queue_frames or a.kind == 2 and C.dodge_buffer_frames_early or C.input_buffer_frames_early) + 1}
    return try(f)
end
local HOLD = {special1 = true, special2 = true, special3 = true, super = true}
function F.press(f, button, dir)
    f.down[button] = true
    if f.dead or f.locked or f.menu then return false end
    dir = dir and dir.x * dir.x + dir.z * dir.z > 1e-6 and F.facing(dir.x, dir.z) or nil
    if HOLD[button] then
        local a = F.action_of(f, button)
        if not a then return false end
        if f.hold_casts and a.channel_heal_percent <= 0 and a.hold_ticks <= 0 then f.cast_hold[button] = {t = 0, dir = dir} return true end
        return queue(f, button, a, dir)
    end
    -- Another button lets a held Skill go unused.
    table.clear(f.cast_hold)
    if button == "unique" then
        -- With a shield the button guards while held; a tap is the Unique. The AI says which it wants.
        local guard = F.action_of(f, "block")
        if guard and (f.player or f.brain and f.brain.guard) then
            f.guard_t = 0
            return queue(f, "block", guard, dir)
        end
    end
    local a = F.action_of(f, button)
    if not a then return false end
    if button == "block" then f.guard_t = C.block_tap_ticks + 1 end
    return queue(f, button, a, dir)
end
function F.release(f, button, dir)
    f.down[button] = nil
    dir = dir and dir.x * dir.x + dir.z * dir.z > 1e-6 and F.facing(dir.x, dir.z) or nil
    local held = f.cast_hold[button]
    if held then
        f.cast_hold[button] = nil
        local a = F.action_of(f, button)
        if a and not f.dead then return queue(f, button, a, dir or held.dir) end
        return false
    end
    if (button == "unique" or button == "block") and f.guard_t then
        local tap = f.player and f.guard_t <= C.block_tap_ticks
        f.guard_t = nil
        if f.queued and f.queued.slot == "block" then f.queued = nil
        elseif f.act and f.act.a.kind == 1 then if tap then F.drop_act(f, "tap") end
        else tap = false end
        if tap then
            local a = F.action_of(f, "unique")
            if a then return queue(f, "unique", a, dir) end
        end
    end
    return false
end
function F.walk(f, dx, dz, share)
    f.wx, f.wz, f.share = dx, dz, share or 1
end

-- ---- moving
local function step_y(f, rules) if rules and rules.ground then f.pos.y = rules.ground(f.pos.x, f.pos.z) or f.pos.y end end
-- Monsters are moved here: along the wall they meet, not through it. Gives false when a wall held it.
local function move_body(f, dx, dz)
    local far = sqrt(dx * dx + dz * dz)
    if far < 1e-6 then return true end
    local pos, rules = f.pos, arenas[f.place]
    local stone = #F.walls(f.place) > 0
    local ok = true
    if rules and rules.blocked then
        local free = function(x, z) return not rules.blocked(x, z, f.r) and not (stone and F.walled(f.place, x, z, f.r)) end
        if free(pos.x + dx, pos.z + dz) then pos.x += dx pos.z += dz
        else
            ok = false
            if free(pos.x + dx, pos.z) then pos.x += dx elseif free(pos.x, pos.z + dz) then pos.z += dz
            elseif not free(pos.x, pos.z) and not rules.blocked(pos.x + dx, pos.z + dz, 0.05) then pos.x += dx pos.z += dz end -- stuck in a wall: let it out
        end
        step_y(f, rules)
        return ok
    end
    local ux, uz = dx / far, dz / far
    local ray = f.ray
    if not ray or ray.x * ux + ray.z * uz < 0.97 or ray.room < far + f.r then
        local hit = game.raycast({x = pos.x, y = pos.y + 0.6, z = pos.z}, {x = ux, y = 0, z = uz}, 3 + f.r)
        ray = {x = ux, z = uz, room = hit and hit.distance or 3 + f.r, n = hit and hit.normal}
        f.ray = ray
        if ray.room < far + f.r then
            ok = false
            local n = ray.n
            local into = n and dx * n.x + dz * n.z or 0
            f.ray = nil
            if not n or into >= 0 then return false end
            dx, dz = dx - into * n.x, dz - into * n.z
            far = sqrt(dx * dx + dz * dz)
            if far < 1e-5 or game.raycast({x = pos.x, y = pos.y + 0.6, z = pos.z}, {x = dx / far, y = 0, z = dz / far}, far + f.r) then return false end
        end
    end
    if stone and F.walled(f.place, pos.x + dx, pos.z + dz, f.r) and not F.walled(f.place, pos.x, pos.z, f.r) then return false end
    pos.x += dx
    pos.z += dz
    if f.ray then f.ray.room -= far end
    step_y(f, rules)
    return ok
end
F.move_body = move_body

local function speed_of(f) return f.base_speed * F.total(f, "speed") end
F.speed_of = speed_of
-- How much of its walk a fighter has now.
local function walk_share(f)
    if f.dead or f.stun or f.locked or f.menu or f.rooted then return 0 end
    local act = f.act
    if not act then return 1 end
    local a = act.a
    if casting(act) then return C.cast_walk_percent / 100 end
    if a.kind == 1 then return C.block_walk_percent / 100 end
    if a.walk_percent > 0 then return a.walk_percent / 100 end
    return act.walk or 0
end
-- The movement of the action during its 60ths lo..hi, as metres this tick.
local function motion(f, act, lo, hi)
    local a = act.a
    if a.move_distance == 0 and not act.move_px or act.landed then return 0, 0 end
    local first, last = max(lo, a.move_start), min(hi, a.move_start + a.move_frames - 1)
    if last < first then
        if lo >= a.move_start + a.move_frames then act.landed = true emit("landed", f, act) end
        return 0, 0
    end
    if a.stop_on_contact and act.contact then return 0, 0 end
    if not act.heading then
        local d = act.dir
        if a.blink_to_shade then
            local best, far = nil, -1
            for _, s in F.zones(f.place) do
                local n = U.dist(s.pos, f.pos)
                if s.owner == f and s.p.shade and n <= a.move_distance * 2 * M and n > far then best, far = s, n end
            end
            if best then
                act.landed = true
                F.warp(f, best.pos)
                emit("landed", f, act)
                return 0, 0
            end
        end
        if a.move_distance > 0 and F.assisted(f, a) and a.kind == 0 then
            local t = act.target and not act.target.dead and act.target or F.aim_target(f, d)
            if t and score(f, t, d) > 0 then d = F.facing(t.pos.x - f.pos.x, t.pos.z - f.pos.z) end
        end
        act.heading = d
    end
    if a.stop_in_range and F.anyone_in(f, act) then return 0, 0 end
    local px = act.move_px or a.move_distance
    if a.kind == 2 then px *= f.dodge_distance / 100 * F.total(f, "dodge_distance") end
    if a.pass_heal then
        act.mended = act.mended or {}
        for _, t in F.list(f.place) do
            if t ~= f and not t.dead and not act.mended[t] and not F.hostile(f, t) and U.dist(t.pos, f.pos) <= f.r + t.r then act.mended[t] = true F.heal(t, F.heal_of(f, a, a.heal), f, {a = a}) end
        end
    end
    local step = px * M / a.move_frames * (last - first + 1)
    return act.heading.x * step, act.heading.z * step
end

-- ---- an action runs
local function fire(f, act)
    local a = act.a
    emit("active", f, act)
    if f.act ~= act then return end
    if not act.contact then
        if a.self_buff then F.buff(f, a.self_buff, f, {kind = "buff"}) end
        if a.summon_count > 0 then emit("summon", f, act) end
        if a.heal > 0 and not a.pass_heal then F.cast_heal(f, a, 100, act.heal_target) end
        if a.taunt_all_ticks > 0 then for _, t in F.list(f.place) do if not t.dead and F.hostile(f, t) then F.taunt(t, f, a.taunt_all_ticks) end end end
    end
    if a.projectile and f.act == act then F.loose(f, a, act.dir, act) end
end
-- Gives the metres its movement asks for.
local function run(f, n)
    local act = f.act
    local a = act.a
    if act.wind > 0 then act.wind -= n return 0, 0 end
    act.phase = phase_of(act)
    if a.kind == 1 then
        if f.guard_t then f.guard_t += n end
        if act.t >= a.startup + a.active - n and (f.down.unique or f.down.block) and act.t < a.startup + a.active then return 0, 0 end
    end
    if a.channel_heal_percent > 0 and act.t > a.startup and act.phase == "active" then
        act.channel = (act.channel or 0) + n
        local pulses = act.pulses or 0
        if pulses < C.channel_max_pulses and (act.channel <= C.channel_grace_ticks or f.down[act.slot]) and f.mana >= a.channel_mana then
            if act.channel >= (pulses + 1) * C.channel_pulse_ticks then
                act.pulses = pulses + 1
                f.mana -= a.channel_mana
                F.cast_heal(f, a, a.channel_heal_percent, act.heal_target)
                emit("channel", f, act)
            end
            return 0, 0
        end
    end
    if hooks.hold and F.ask("hold", f, act, n) then return 0, 0 end
    if f.act ~= act then return 0, 0 end
    -- Haste shortens the wind-up and the recovery, never the blow itself.
    local k = n
    if act.phase ~= "active" and act.speed ~= 1 then
        f.carry += n * act.speed
        k = floor(f.carry)
        f.carry -= k
        if k <= 0 then return 0, 0 end
    end
    local lo, hi = act.t, act.t + k - 1
    if (a.steer or a.steers) and f.stick and lo >= a.move_start and lo < a.move_start + a.move_frames then F.turn(f, f.stick) act.heading = act.dir end
    if hooks.step then emit("step", f, act, lo, hi) if f.act ~= act then return 0, 0 end end
    if not act.fired and hi >= a.startup then
        act.fired, act.phase = true, "active"
        fire(f, act)
        if f.act ~= act then return 0, 0 end
    end
    local mx, mz = motion(f, act, lo, hi)
    local s, e = a.startup, a.startup + a.active
    if hi >= s and lo < e then
        if a.kind == 0 and F.has_hitbox(a) then
            if a.rehit_interval > 0 and act.fired then
                local beat = floor((min(hi, e - 1) - s) / a.rehit_interval)
                if beat ~= act.beat then act.beat = beat act.struck = {} end
            end
            F.bat(f, act)
            F.sweep(f, act)
            if f.act ~= act then return 0, 0 end
        end
        local trail = a.trail_interval > 0 and ref(a.trail_action)
        if trail and trail.projectile then
            for t = max(lo, s), min(hi, e - 1) do if (t - s) % a.trail_interval == 0 then F.shot(f, trail, nil, f.pos, act.dir, {}) end end
        end
    end
    act.t += k
    act.phase = phase_of(act)
    if act.t >= act.total then
        local nxt = F.change("next_action", ref(a.next_action), f, act)
        f.act = nil
        act.over = "done"
        emit("finish", f, act, nxt and "next" or "done")
        if nxt and not f.act and not f.dead then
            local on = enter(f, nxt, act.slot, act.dir, act.target)
            on.paid, on.cd, on.heal_target, on.after = {mana = 0, stamina = 0}, nil, act.heal_target, act
        end
    end
    return mx, mz
end

-- ---- the players' engine bodies
-- Told only when something changes: the player's own machine then runs it smoothly.
local function drive_player(f, x, z, dt)
    local v = f.sent
    local vx, vz = x / dt, z / dt
    local still = vx * vx + vz * vz < 0.0025
    if still then if v then f.sent = nil game.set_motion(f.id, nil) end
    elseif not v or abs(v.x - vx) > 0.05 or abs(v.z - vz) > 0.05 or v.till <= F.now then
        f.sent = {x = vx, z = vz, till = F.now + 20}
        game.set_motion(f.id, {velocity = {x = vx, y = 0, z = vz}, seconds = 0.5})
    end
    local share = walk_share(f) * speed_of(f) * M / F.base_walk
    if abs((f.sent_share or 1) - share) > 0.01 then
        f.sent_share = share
        game.movement_effect(f.id, "fight", {speed = share})
    end
end
local function turn_toward(now, want, most)
    local d = (want - now + math.pi) % (2 * math.pi) - math.pi
    if abs(d) <= most then return want end
    return now + (d > 0 and most or -most)
end

local function separate(list, dt)
    local n = #list
    for i = 1, n - 1 do
        local a = list[i]
        if not a.dead and not a.ghost then
            local ax, az, ar = a.pos.x, a.pos.z, a.r
            for j = i + 1, n do
                local b = list[j]
                local x, z, r = b.pos.x - ax, b.pos.z - az, ar + b.r
                if x < r and x > -r and z < r and z > -r and not b.dead and not b.ghost and not (a.dormant == true and b.dormant == true) then
                    local d2 = x * x + z * z
                    if d2 < r * r then
                        local d = sqrt(d2)
                        if d < 1e-3 then x, z, d = 1, 0, 1 end
                        local over = min(r - d, 0.12)
                        local mine = (a.boss or a.still) and not (b.boss or b.still) and 0 or (b.boss or b.still) and not (a.boss or a.still) and 1 or 0.5
                        x, z = x / d * over, z / d * over
                        a.sx, a.sz = (a.sx or 0) - x * mine, (a.sz or 0) - z * mine
                        b.sx, b.sz = (b.sx or 0) + x * (1 - mine), (b.sz or 0) + z * (1 - mine)
                    end
                end
            end
        end
    end
end

local function advance(f, n, dt)
    F.advance_body(f, n)
    if f.dead then return 0, 0 end
    for _, h in f.cast_hold do h.t += n end
    local q = f.queued
    if q then
        if not try(f) and f.queued == q then
            q.left -= n
            if q.left <= 0 then f.queued = nil end
        end
    end
    local x, z = 0, 0
    if f.act then x, z = run(f, n) end
    local a = f.act and f.act.a
    f.ghost = a ~= nil and a.pass_through and (x ~= 0 or z ~= 0)
    local p = f.push_on
    if p then
        local k = min(n, p.left)
        x += p.x * k / 60
        z += p.z * k / 60
        p.left -= n
        if p.left <= 0 then f.push_on = nil end
    end
    return x, z
end

-- A lunge is held by the bodies in its way, as in the original: the one it runs into gives half of the way, a boss none.
local function shoulder(f, x, z)
    local step = sqrt(x * x + z * z)
    if step < 0.15 then return x, z end
    local ux, uz = x / step, z / step
    local at, who = step, nil
    for _, t in F.list(f.place) do
        if t ~= f and not t.dead and not t.ghost and not t.hidden then
            local dx, dz, r = t.pos.x - f.pos.x, t.pos.z - f.pos.z, f.r + t.r
            local along, side = dx * ux + dz * uz, dx * uz - dz * ux
            if along > 0 and side * side < r * r then
                local s = max(0, along - sqrt(r * r - side * side))
                if s < at then at, who = s, t end
            end
        end
    end
    if not who then return x, z end
    local over = (step - at) / 2
    if who.boss or who.still then over = 0 else who.sx, who.sz = (who.sx or 0) + ux * over, (who.sz or 0) + uz * over end
    return ux * (at + over), uz * (at + over)
end
-- Where a body is drawn just after a blow (f.nudge = {x, z, k metres, left ticks}); its place in the fight stays.
local function nudged(f)
    local g = f.nudge
    g.left -= 1
    if g.left <= 0 then f.nudge, f.stir = nil, true return f.pos end
    local k = g.k * g.left / 4
    return {x = f.pos.x + g.x * k, y = f.pos.y, z = f.pos.z + g.z * k}
end

local over = 0
function F.tick(dt)
    local began = game.clock()
    over += dt * 60
    local n = min(4, floor(over + 1e-3))
    over = max(0, over - n)
    if n <= 0 then return end
    local secs = n / 60
    F.now += n
    for i = #order, 1, -1 do
        local f = order[i]
        if f.listed ~= f.place then list_in(f) end
        if f.player then
            local e = game.entity(f.id)
            if not e then F.remove(f)
            else
                f.pos.x, f.pos.y, f.pos.z = e.pos.x, e.pos.y, e.pos.z
                local walking = game.motion(f.id)
                walking = walking and walking.walking
                local held = walking and walking.x * walking.x + walking.z * walking.z > 0.01
                f.stick = held and {x = walking.x, z = walking.z} or nil
            end
        end
    end
    for place, list in places do if #list > 1 then separate(list, secs) end end
    for _, f in table.clone(order) do
        if not f.gone then
            local asleep = f.dormant == true and not f.act and not f.stun and not f.push_on and next(f.buffs) == nil and f.hp >= f.max_hp
            if not asleep then
                local x, z = advance(f, n, secs)
                if f.act and f.act.a.kind == 0 and not f.ghost and (x ~= 0 or z ~= 0) then x, z = shoulder(f, x, z) end
                x += f.sx or 0
                z += f.sz or 0
                f.sx, f.sz = nil, nil
                if f.gone then
                elseif f.player then
                    if not f.act and f.stick and not f.stun and not f.dead and not f.locked and not f.menu then f.yaw = atan2(f.stick.z, f.stick.x) end
                    drive_player(f, x, z, secs)
                else
                    local share = walk_share(f)
                    if share > 0 and (f.wx ~= 0 or f.wz ~= 0) then
                        local step = speed_of(f) * M * secs * share * f.share
                        x += f.wx * step
                        z += f.wz * step
                        f.stick = {x = f.wx, z = f.wz}
                        if not f.act then f.yaw = atan2(f.wz, f.wx) end
                    else f.stick = nil end
                    if (x ~= 0 or z ~= 0) and not f.dead then
                        local act = f.act
                        if not move_body(f, x, z) and act and act.a.wall_crash_frames > 0 and act.phase ~= "startup" then
                            F.drop_act(f, "crash")
                            f.stun = act.a.wall_crash_frames
                            emit("crash", f, act)
                            emit("stun", f, f.stun)
                        end
                        f.stir = true
                    end
                end
            end
        end
    end
    F.advance_shots(n)
    F.advance_telegraphs(n)
    for _, f in order do
        local yaw = turn_toward(f.shown_yaw, f.yaw, f.act and 1.2 or 0.45)
        if f.player and f.body ~= f.id then
            f.shown_yaw = yaw
            game.move(f.body, f.nudge and nudged(f) or f.pos, math.deg(yaw))
        elseif not f.player and (f.stir or f.nudge or yaw ~= f.shown_yaw) then
            f.shown_yaw, f.stir = yaw, nil
            game.move(f.id, f.nudge and nudged(f) or f.pos, math.deg(yaw))
        end
    end
    F.cost = F.cost * 0.95 + (game.clock() - began) * 0.05
end

return F
