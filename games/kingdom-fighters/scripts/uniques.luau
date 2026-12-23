-- world: none
-- What gear does in a fight: the rule of every weapon family's signature Unique (signature_rules.gd, shield_rules.gd),
-- the bosses' unique pieces (unique_rules.gd, docs/design/boss-uniques.md) and the lines of gear cuts.
local U = require("units")
local DB = require("db")
local F = require("fight")
local K = require("sk_kit")
local C = K.C
local M = {}
local R = DB.ref

-- ==== signature Uniques ====
-- What a hit of this Unique is worth on this target, as a factor.
local function crowd(f, a)
    local n = 0
    for _, t in K.foes(f, f.pos, a.area_radius + 50) do if K.gap(f, t) <= a.area_radius then n += 1 end end
    return n
end
local function facing_away(t, f)
    local d, to = K.facing(t), {x = f.pos.x - t.pos.x, z = f.pos.z - t.pos.z}
    return d.x * to.x + d.z * to.z < 0
end
-- An action is a copy of its weapon's: they share the id.
local function is_move(a, of) of = R(of) return of ~= nil and a.id == of.id end
local function shatters(f, t, a)
    local s = t.sk and t.sk.brittle
    if not s or s.by ~= f or not K.under(t, "chilled") then return false end
    local w = f.weapon
    return is_move(a, w.light_attack) or is_move(a, w.medium_attack) or is_move(a, w.heavy_attack)
end
K.on("factor", function(h)
    local f, t, a, n = h.src, h.target, h.a, 1
    if a.sig_dist_range > 0 then
        n *= (a.sig_dist_near + (a.sig_dist_far - a.sig_dist_near) * math.clamp(K.gap(f, t), 0, a.sig_dist_range) / a.sig_dist_range) / 100
    end
    if a.sig_low_percent > 0 then n *= 1 + a.sig_low_percent / 100 * math.clamp(1 - t.hp / t.max_hp, 0, 1) end
    if a.sig_crowd_percent > 0 then n *= 1 + math.min(a.sig_crowd_max, (crowd(f, a) - 1) * a.sig_crowd_percent) / 100 end
    if a.sig_back_percent > 0 and facing_away(t, f) then n *= 1 + a.sig_back_percent / 100 end
    if a.sig_block_percent > 0 then
        local blocks = 0
        for _, at in f.sk and f.sk.blocks or {} do if K.now - at <= a.sig_block_ticks then blocks += 1 end end
        n *= 1 + a.sig_block_percent * math.min(blocks, a.sig_block_max) / 100
    end
    local act = K.act(f, a)
    if act then
        if a.sig_charge and a.sig_hold_max > 0 then n *= 1 + a.sig_charge_percent / 100 * math.min(act.held or 0, a.sig_hold_max) / a.sig_hold_max
        elseif a.sig_verse_max > 0 then n *= 1 + a.sig_verse_percent / 100 * (act.verses or 1) end
        if a.sig_spend_damage > 0 then n *= 1 + (act.spent or 0) * a.sig_spend_damage / 100 end
    end
    local s = t.sk
    if s then
        if shatters(f, t, a) then n *= 1 + s.brittle.percent / 100 end
        if a.sig_knife_percent > 0 and s.knives and s.knives.to > K.now then n *= 1 + s.knives.n * a.sig_knife_percent / 100 end
    end
    local weak = f.sk and f.sk.weak
    if weak and weak.to > K.now and weak.by ~= t then n *= 1 - weak.percent / 100 end
    -- Consecrate: the next hit on whoever is warded does nothing.
    if s and s.warded and s.warded > K.now then s.warded = nil return 0 end
    return n
end)
K.on("poise", function(h)
    local n, s = 1, h.target.sk
    if h.a.sig_poise_percent > 0 then n *= h.a.sig_poise_percent / 100 end
    if s and s.fill and s.fill.to > K.now then n *= s.fill.percent / 100 end
    return n
end)

local function marker_of(f, action)
    for _, s in K.shots(f) do if s.p.marker and (not action or s.a.id == action.id) then return s end end
    return nil
end
-- The Javelin's button leaps to the spear while it is stuck somewhere.
K.on("press", function(f, slot, a)
    if a and a.sig_follow and marker_of(f, R(a.sig_marker)) then return R(a.sig_follow) end
    return nil
end)
K.on("start", function(f, a, act)
    local s = K.of(f)
    act.verses = a.sig_verse_max > 0 and 1 or nil
    if a.sig_blink_range > 0 then
        for _, t in K.foes(f, f.pos, a.sig_blink_range + 50) do
            if K.gap(f, t) <= a.sig_blink_range then
                K.go(f, K.ahead(t.pos, K.facing(t), -(f.r * 40 + t.r * 40 + C.blink_gap_px)), t.pos)
                break
            end
        end
    end
    if a.sig_chain_max > 0 then
        s.chain_n = (s.chain_to or 0) > K.now and (s.chain_n or 0) < a.sig_chain_max and s.chain_n + 1 or 1
        s.chain_to = K.now + a.sig_chain_ticks
    end
    if a.sig_leap then
        local m = marker_of(f)
        if m then
            F.push(f, K.toward(f.pos, m.pos) or K.facing(f), K.px(f.pos, m.pos), math.max(1, a.startup))
            F.end_shot(m, "taken")
        end
    end
    -- Arena Charge: all the Stamina left goes into it.
    if a.sig_spend_damage > 0 then
        act.spent = F.tireless(f) and f.max_stamina or a.stamina_cost + f.stamina
        if not F.tireless(f) then f.stamina = 0 end
    end
    -- Briar Lash: an enemy under the thorns that attacks takes them.
    if s.briar and s.briar.to > K.now and a.kind == 0 then K.bite(s.briar.by, f, s.briar.n, true) end
end)
-- A held Unique: returns true while it stays where it is.
K.on("held", function(f, a, act, down)
    if a.sig_hold_max <= 0 then return false end
    act.held = act.held or 0
    if act.held >= a.sig_hold_max then return false end
    act.held += 2
    if not down and act.held > (act.tapped and a.sig_hold_min or 0) then return false end
    if a.sig_charge then return true end
    if a.sig_verse_max > 0 then
        if act.verses >= a.sig_verse_max then return false end
        if act.held % math.max(2, a.sig_verse_ticks) < 2 then
            if not F.tireless(f) then
                if f.stamina < a.sig_verse_stamina then return false end
                f.stamina -= a.sig_verse_stamina
            end
            act.verses += 1
            return act.verses < a.sig_verse_max
        end
        return true
    end
    if not F.tireless(f) then
        local drain = a.sig_hold_stamina / 30
        if f.stamina < drain then return false end
        f.stamina -= drain
    end
    if a.sig_hold_beat > 0 and act.held % a.sig_hold_beat < 2 then act.beat_now = true end
    return true
end)
-- Ground Breaker's quake grows with the wind-up.
function M.radius(f, a)
    local act = f.act
    return a.sig_charge and act and a.sig_hold_max > 0 and a.sig_charge_radius * math.min(act.held or 0, a.sig_hold_max) / a.sig_hold_max or 0
end
K.on("push_px", function(f, a) return a.sig_spend_damage > 0 and f.act and (f.act.spent or 0) * a.sig_spend_push or 0 end)

-- ---- on the first active frame
local function in_front(f, t)
    local d, e = K.facing(f), K.toward(f.pos, t.pos)
    return not e or d.x * e.x + d.z * e.z >= C.aim_assist_cone_cos / 1000
end
local function lash(f, a)
    local ally, foe
    for _, o in K.allies(f, f.pos, a.sig_pull_range + 50, false) do
        if in_front(f, o) and o.hp < o.max_hp and (not ally or o.hp / o.max_hp < ally.hp / ally.max_hp) then ally = o end
    end
    if not ally then for _, o in K.foes(f, f.pos, a.sig_pull_range + 50) do if in_front(f, o) then foe = o break end end end
    local t = ally or foe
    if not t then return end
    local d = K.facing(f)
    if ally then d = K.turned(d, math.pi / 2) end
    K.slide(f, t, K.ahead(f.pos, d, f.r * 40 + t.r * 40 + 10), 10)
end
local function cleanse(f, a)
    for _, o in K.allies(f, f.pos, a.area_radius + 50, true) do
        local gone
        for id, x in table.clone(o.buffs) do
            if id == "slowed" or id == "burning" or x.b.rooted then F.unbuff(o, id) gone = true end
        end
        if gone then K.heal(f, o, o.max_hp * a.sig_cleanse_percent / 100) end
    end
end
K.on("active", function(f, a)
    local s = K.of(f)
    if a.sig_ward_ticks > 0 then
        local t = f
        for _, o in K.allies(f, f.pos, a.sig_ward_range + 50, false) do t = o break end
        K.of(t).warded = K.now + a.sig_ward_ticks
    end
    if a.sig_pull_range > 0 then lash(f, a) end
    if a.sig_thorn_ticks > 0 then s.thorns = {to = K.now + a.sig_thorn_ticks, n = K.number(f, a) * a.sig_thorn_percent / 100} end
    if a.sig_cleanse_percent > 0 then cleanse(f, a) end
    if a.sig_link_ticks > 0 then
        local o = K.allies(f, f.pos, a.sig_link_range + 50, false)[1]
        if o then K.of(o).link = {to = K.now + a.sig_link_ticks, with = f, percent = a.sig_link_percent} end
    end
end)
K.on("during", function(f, a, act) if a.sig_chain_max > 0 and act.t > a.startup and (K.of(f).chain_n or 0) < a.sig_chain_max then act.again = true end end)
K.on("landed", function(f, a, act)
    if a.sig_root_last and act.last_met and K.up(act.last_met) then K.status(f, act.last_met, a.sig_root_last) end
end)

-- ---- after a hit
local function slam(f, t, n, px)
    K.show(f, R(f.weapon.unique), t.pos, px)
    K.bite(f, t, n, true)
    for _, o in K.foes(f, t.pos, px + 25) do if o ~= t then K.bite(f, o, n, true) end end
end
-- Thrown into another enemy, or a wall, both are hurt.
local function crash(f, t, n, dir, px, ticks)
    local to, last, still = K.ahead(t.pos, dir, px), K.at(t), 0
    K.job(ticks + 3, 2, function()
        if not K.up(t) then return true end
        for _, o in K.foes(f, t.pos, t.r * 40 + 60) do
            if o ~= t and K.px(o.pos, t.pos) <= t.r * 40 + o.r * 40 + 4 then K.bite(f, t, n, true) K.bite(f, o, n, true) return true end
        end
        still = K.px(last, t.pos) < 1 and still + 1 or 0
        last = K.at(t)
        if still >= 3 and K.px(t.pos, to) > 10 then K.bite(f, t, n, true) return true end
        return false
    end)
end
local function bind(f, t, a)
    for _, o in K.foes(f, t.pos, a.sig_bind_range + 50) do
        if o ~= t then
            local to = K.now + a.sig_bind_ticks
            K.of(t).bound = {to = to, with = o, percent = a.sig_bind_percent}
            K.of(o).bound = {to = to, with = t, percent = a.sig_bind_percent}
            return
        end
    end
end
local function refund(f, n) K.stamina(f, n) end
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if K.echo > 0 then return end
    local alive, s, act = K.up(t), K.of(t), K.act(f, a) or {}
    act.last_met = t
    if a.sig_knife_max > 0 and alive then
        local n = s.knives and s.knives.to > K.now and s.knives.n or 0
        s.knives = {to = K.now + a.sig_knife_seconds * 60, n = math.min(a.sig_knife_max, n + 1)}
    end
    if a.sig_mana_back > 0 and h.damage > 0 then K.mana(f, a.sig_mana_back) end
    if a.sig_hit_refund > 0 and (act.refunds or 0) < a.sig_hit_refund_max then act.refunds = (act.refunds or 0) + 1 refund(f, a.sig_hit_refund) end
    if a.sig_heal_percent > 0 and (act.heals or 0) < a.sig_heal_max then act.heals = (act.heals or 0) + 1 K.heal(f, f, f.max_hp * a.sig_heal_percent / 100) end
    if a.sig_taunt_ticks > 0 and alive then K.taunt(f, t, a.sig_taunt_ticks) end
    if a.sig_reap_ticks > 0 and alive then s.reap = K.now + a.sig_reap_ticks end
    if a.sig_hop_px > 0 and alive then F.push(f, K.toward(t.pos, f.pos) or K.turned(K.facing(f), math.pi), a.sig_hop_px, 10) end
    if a.sig_scourge_percent > 0 and h.damage > 0 then K.heal(f, K.worst(f, a.sig_scourge_range + 50, true) or f, h.damage * a.sig_scourge_percent / 100) end
    if a.sig_barrier_percent > 0 and (act.gifts or 0) < a.sig_barrier_max then
        act.gifts = (act.gifts or 0) + 1
        local gift = f.max_hp * a.sig_barrier_percent / 100
        K.barrier(f, gift, math.max(f.max_barrier or 0, gift * a.sig_barrier_max))
    end
    if a.sig_bless_hits > 0 and h.damage > 0 then K.of(f).bless = {to = K.now + a.sig_bless_ticks, n = a.sig_bless_hits} end
    if a.sig_shatter_percent > 0 then s.brittle = {by = f, percent = a.sig_shatter_percent}
    elseif s.brittle and shatters(f, t, a) then F.unbuff(t, "chilled") s.brittle = nil end
    if not alive then return end
    if a.sig_weak_ticks > 0 then s.weak = {to = K.now + a.sig_weak_ticks, percent = a.sig_weak_percent, by = f} end
    if a.sig_poise_fill > 0 then s.fill = {to = K.now + a.sig_poise_fill_ticks, percent = a.sig_poise_fill} end
    if a.sig_briar_ticks > 0 then s.briar = {to = K.now + a.sig_briar_ticks, by = f, n = K.number(f, a) * a.sig_briar_percent / 100} end
    if a.sig_cut_ticks > 0 then
        local n = K.number(f, a) * a.sig_cut_percent / 100
        K.later(a.sig_cut_ticks, function() K.bite(f, t, n, true) end)
    end
    if a.sig_bind_ticks > 0 then bind(f, t, a) end
    if K.boss(t) then return end
    if a.sig_swap then
        local mine = K.at(f)
        K.go(f, t.pos)
        K.go(t, mine)
    end
    if a.sig_hook_px > 0 and not act.hooked then
        act.hooked = true
        K.slide(f, t, K.ahead(f.pos, K.facing(f), -a.sig_hook_px), 14)
        local n = K.number(f, a) * a.sig_hook_percent / 100
        K.later(15, function() slam(f, t, n, a.sig_hook_radius) end)
    end
    if a.sig_crash_percent > 0 then
        crash(f, t, K.number(f, a) * a.sig_crash_percent / 100, h.dir or K.toward(f.pos, t.pos) or K.facing(f), a.push_distance, a.push_frames)
    end
end)
K.on("struck", function(h)
    local f, t = h.src, h.target
    local s = t.sk
    if not s or K.echo > 0 then return end
    if s.thorns and s.thorns.to > K.now then K.bite(t, f, s.thorns.n, true) end
    local b = s.bound
    if b and b.to > K.now and h.damage > 0 and K.up(b.with) then K.bite(f, b.with, h.damage * b.percent / 100) end
    local l = s.link
    if l and l.to > K.now and K.up(l.with) and l.with ~= t then K.bite(f, l.with, h.damage * l.percent / (100 - l.percent)) end
end)
K.on("taken", function(h)
    local l = h.target.sk and h.target.sk.link
    return l and l.to > K.now and K.up(l.with) and l.with ~= h.target and 1 - l.percent / 100 or 1
end)
K.on("block", function(h)
    local s = K.of(h.target)
    s.blocks = s.blocks or {}
    table.insert(s.blocks, K.now)
    if #s.blocks > 6 then table.remove(s.blocks, 1) end
end)
-- Hammer Rush: what meets the front of the charge is blocked, at no cost.
K.on("wards", function(h)
    local t = h.target
    local act = t.act
    if not act or not act.a.sig_guard_charge or act.t >= act.a.startup + act.a.active then return false end
    local d, e = K.facing(t), K.toward(t.pos, h.src.pos)
    return not e or d.x * e.x + d.z * e.z >= math.cos(math.pi * 3 / 8)
end)
-- Whether this block costs nothing: a blessed one.
K.on("free_block", function(t)
    local b = t.sk and t.sk.bless
    if b and b.to > K.now and b.n > 0 then b.n -= 1 return true end
    return false
end)
K.on("broke_cast", function(f, a) if a.sig_interrupt_refund then refund(f, a.stamina_cost) end end)
K.on("kill", function(t, f, a)
    if f and a and a.sig_kill_refund then refund(f, a.stamina_cost) end
    -- Reaped: the fallen leaves a health potion's worth to whoever is nearest.
    local s = t.sk
    if s and s.reap and s.reap > K.now and f then
        local o = K.worst(f, 700, true) or f
        K.heal(f, o, o.max_hp * 0.2)
    end
end)

-- ---- zones of the Uniques
K.on("shot_end", function(s, why)
    local m = R(s.a.sig_marker)
    if m and why ~= "gone" and K.up(s.owner) then
        local old = marker_of(s.owner, m)
        if old then F.end_shot(old, "moved") end
        K.tile(s.owner, m, s.pos, s.dir)
    end
end)
-- A Warden's zone: how much less whoever stands in it takes.
K.on("taken", function(h)
    local t, best = h.target, 0
    for _, z in F.zones(t.place) do
        local n = K.zone_like(z.p) and K.rule(z.owner, "zone_guard", z.owner == t and 1 or 2) or 0
        if n > best and K.friend(z.owner, t) and K.touches(z, t) then best = n end
    end
    if best <= 0 then return 1 end
    -- What the zone itself gives is already in the armor: only the better of the two counts.
    local own = F.zone_best(t, "guard_percent", 0)
    return best > own and (100 - best) / (100 - own) or 1
end)

-- ==== the bosses' unique pieces ====
local known
local function table_of()
    if not known then
        known = {}
        for _, u in DB.get("loot/uniques").uniques do u = R(u) known[u.id] = u end
    end
    return known
end
-- The values of a unique effect the fighter wears, or nil.
local function worn(f, effect)
    local sheet = f.sheet and f.sheet.uniques
    if sheet then return sheet[effect] and sheet[effect].values or nil end
    if f.uniques_of ~= f.weapon then
        f.uniques_of, f.uniques = f.weapon, {}
        local pieces = {f.weapon}
        for _, p in f.armor or {} do if type(p) == "table" then table.insert(pieces, p) end end
        for _, p in pieces do
            local u = p.unique_id and table_of()[p.unique_id]
            if u then
                local v = {}
                for i, n in u.values or {} do v[i] = (u.grows or {})[i] and U.div(n * (100 + 5 * (p.gear_level or 0)), 100) or n end
                f.uniques[u.effect] = v
            end
        end
    end
    return f.uniques[effect]
end
M.worn = worn
local function rest(f, key, seconds)
    local s = K.of(f)
    if (s[key] or 0) > K.now then return false end
    s[key] = K.now + seconds * 60
    return true
end
local function is_unique(f, a) return f.act and f.act.slot == "unique" and f.act.a == a or is_move(a, f.weapon.unique) end
local function burn(f, t) K.named(f, t, "burning") end
local function ring(f, a, pos, px, n, each)
    K.show(f, a, pos, px)
    for _, e in K.foes(f, pos, px) do
        K.bite(f, e, n, true)
        if each then each(e) end
    end
end
local function light(f) return R(f.weapon.light_attack) end
local function patch(f, id, seconds, pos)
    local a = DB.get("uniques/" .. id)
    if not a then return end
    local own = K.number(f, light(f)) * 0.2
    F.shot(f, a, R(a.projectile), pos or f.pos, K.facing(f), {damage = own, ticks = seconds and seconds * 60, child = true})
end

local HIT = {}      -- effect -> fn(h, values, is Combo, is Unique) after a hit of the wearer's on a living enemy
function HIT.brand(h, v, combo)
    if combo then burn(h.src, h.target)
    elseif h.a.is_special and h.had.burning then K.bite(h.src, h.target, h.base * v[1] / 100, true) end
end
function HIT.verdict(h, v)
    if not h.a.is_special and h.target.hp * 100 < h.target.max_hp * v[1] then K.bite(h.src, h.target, h.base * v[2] / 100, true) end
end
function HIT.reforge(h, v)
    if h.a.is_special and not h.shot then return end
    local s = K.of(h.src)
    s.forged = math.min(v[1], (s.forged or 0) + 1)
    if not h.a.is_special then K.bite(h.src, h.target, h.base * s.forged * v[2] / 100, true) end
end
function HIT.collect(h, v)
    if h.a.is_special then return end
    local f, s = h.src, K.of(h.src)
    s.debt = (s.debt or 0) + 1
    if s.debt < v[1] then return end
    s.debt = 0
    K.bite(f, h.target, h.base * v[2] / 100, true)
    K.heal(f, f, f.max_hp * v[3] / 100)
    local o = K.worst(f, v[4], false)
    if o then K.heal(f, o, f.max_hp * v[3] / 100) end
end
function HIT.skyfall(h, v)
    local f, s = h.src, K.of(h.src)
    if h.a.is_special or (s.dive or 0) <= K.now then return end
    s.dive = nil
    s.dive_rest = K.now + v[4] * 60
    ring(f, h.a, h.target.pos, v[3], h.base * v[2] / 100)
end
function HIT.storm_arc(h, v, combo)
    if not combo then return end
    local f, s, left = h.src, K.of(h.src), v[4]
    s.arcs = (s.arcs or 0) + 1
    if s.arcs < v[1] then return end
    s.arcs = 0
    for _, e in K.foes(f, h.target.pos, v[2]) do
        if e ~= h.target and left > 0 then left -= 1 K.bite(f, e, h.base * v[3] / 100, true) end
    end
end
function HIT.rime(h, v)
    if h.a.is_special then return end
    if h.had.slowed then K.bite(h.src, h.target, h.base * v[1] / 100, true) else K.named(h.src, h.target, "slowed") end
end
function HIT.plume(h, v)
    if h.a.is_special then return end
    local s = K.of(h.src)
    s.plumes = s.plume_on == h.target and 0 or math.min((s.plumes or 0) + 1, v[2])
    s.plume_on = h.target
    K.bite(h.src, h.target, h.base * s.plumes * v[1] / 100, true)
end
function HIT.ink_burn(h, v, _, unique)
    if unique then for _, e in K.foes(h.src, h.target.pos, v[1]) do burn(h.src, e) end end
end
function HIT.heat(h, v, combo)
    if not combo then return end
    local f, s = h.src, K.of(h.src)
    s.heat = (s.heat or 0) + 1
    if s.heat <= v[1] then return end
    s.heat = 0
    ring(f, h.a, h.target.pos, v[3], h.base * v[2] / 100, function(e) burn(f, e) end)
end
function HIT.hook(h, v, _, unique)
    local f, t, act = h.src, h.target, h.src.act
    if not unique or not act or act.hooks then return end
    act.hooks = true
    K.taunt(f, t, 60)
    if K.boss(t) then K.bite(f, t, h.base * v[2] / 100, true) return end
    K.push(f, t, K.toward(t.pos, f.pos) or K.facing(f), math.min(v[1], math.max(0, K.gap(f, t) - 10)), 8)
end
local function shatter(f, t, v, base)
    K.of(t).frozen = nil
    F.unbuff(t, "frozen")
    K.bite(f, t, base * v[3] / 100, true)
    for _, e in K.foes(f, t.pos, v[4]) do K.named(f, e, "slowed") end
end
function HIT.freeze(h, v)
    local f, t, s = h.src, h.target, K.of(h.target)
    local chill = h.a.hit_status and R(h.a.hit_status).id == "slowed"
    if not chill then if s.frozen and s.frozen > K.now then shatter(f, t, v, h.base) end return end
    s.chills = (s.chill_to or 0) > K.now and (s.chills or 0) + 1 or 1
    s.chill_to = K.now + v[1] * 60
    if s.chills < 3 then return end
    s.chills = 0
    if K.boss(t) then shatter(f, t, v, h.base) return end
    s.frozen = K.now + v[2] * 60
    K.status(f, t, DB.get("uniques/freeze_root"), v[2] * 60)
end
function HIT.blood_bond(h) K.of(h.src).bond = h.target end
function HIT.rockhide(h, v)
    if h.a.is_special and h.a.cooldown_ticks > 0 then F.mod(h.src, "taken", "rockhide", 1 - v[1] / 100, v[2] * 60) end
end
function HIT.quill_burn(h) if K.marked(h.target) then burn(h.src, h.target) end end
function HIT.dirge(h, v)
    if not h.a.is_special then return end
    K.bite(h.src, h.target, h.base * math.min(#K.beasts(h.src), v[2]) * v[1] / 100, true)
end
function HIT.slick(h, v)
    local s = K.of(h.src)
    if s.slipped == h.target then s.slipped = nil K.bite(h.src, h.target, h.base * v[1] / 100, true) end
end
function HIT.grasping_hands(h, v)
    if not h.a.is_special or not rest(h.src, "grasp", v[2]) then return end
    K.show(h.src, h.a, h.target.pos, v[1])
    for _, e in K.foes(h.src, h.target.pos, v[1]) do K.status(h.src, e, DB.get(K.boss(e) and "uniques/grave_slow" or "uniques/grave_root")) end
end
function HIT.bloodrage(h, v)
    local f = h.src
    if not h.a.is_special and f.hp * 100 < f.max_hp * 30 then f.hp = math.min(f.max_hp, f.hp + f.max_hp * v[3] / 100) end
end

local HURT = {}     -- effect -> fn(h, values): the wearer was hit by an enemy
function HURT.reforge(h, v) local s = K.of(h.target) s.forged = math.floor((s.forged or 0) * (100 - v[3]) / 100) end
function HURT.heat(h, v) local s = K.of(h.target) s.heat = math.floor((s.heat or 0) * (100 - v[4]) / 100) end
function HURT.molten(h, v)
    if h.shot then return end
    burn(h.target, h.src)
    K.bite(h.target, h.src, h.base * v[1] / 100)
end
function HURT.regrowth(h, v)
    local t, s = h.target, K.of(h.target)
    s.regrow = {n = (s.regrow and s.regrow.n or 0) + h.damage * v[1] / 100, left = v[2] * 60}
end
function HURT.slick(h, v)
    if h.shot or not rest(h.target, "slip", v[2]) then return end
    K.of(h.target).slipped = h.src
    K.named(h.target, h.src, "slowed")
end
function HURT.blood_bond(h, v)
    local e = K.of(h.target).bond
    if K.up(e) then K.bite(h.target, e, h.damage * v[1] / 100, true) end
end

local KILL = {}     -- effect -> fn(wearer, fallen, values, action)
function KILL.feast(f, t, v) K.barrier(f, t.max_hp * v[1] / 100, math.max(f.barrier or 0, f.max_hp * v[2] / 100)) end
function KILL.cave_in(f, t, v, a)
    local n = t.max_hp * v[2] / 100
    ring(f, a or light(f), t.pos, v[1], n)
end
function KILL.plague(f, t, v)
    local p = t.sk and t.sk.poison
    if not p or p <= K.now then return end
    for _, e in K.foes(f, t.pos, v[1]) do K.named(f, e, "poisoned", math.max(300, p - K.now)) end
end
function KILL.raise_fallen(f, t, v)
    if math.random(100) > v[1] then return end
    local n = 0
    for _, o in F.all(f.place) do if o.thrall_of and K.friend(o, f) and K.up(o) then n += 1 end end
    if n >= v[2] then return end
    local ok, foes = pcall(require, "foes")
    if not ok or not foes.spawn then return end
    local o = foes.spawn{race = "skeleton", unit = "grunt", level = f.level, pos = t.pos, place = f.place, team = f.team, party = 1}
    if not o then return end
    o.thrall_of = f
    K.later(v[3] * 60, function() if K.up(o) then F.hurt(o, o.hp + (o.barrier or 0) + 1, nil, {true_damage = true}) end end)
end
function KILL.rally(f, t, v)
    local s = K.of(f)
    s.kills = (s.kills_to or 0) > K.now and s.kills + 1 or 1
    s.kills_to = K.now + v[2] * 60
    if s.kills < v[1] then return end
    s.kills = 0
    for _, o in K.allies(f, f.pos, v[3], true) do K.status(f, o, DB.get("uniques/rally_buff")) end
end
function KILL.bombardment(f, t, v, a)
    local bomb = DB.get("uniques/bombardment_bomb")
    local n = a and a.id == bomb.id and (K.of(f).bombs or 0) + 1 or 1
    K.of(f).bombs = n
    if n <= v[2] then F.shot(f, bomb, R(bomb.projectile), t.pos, K.facing(f), {damage = K.number(f, light(f)) * v[1] / 100, ticks = v[3], child = true}) end
end

K.on("hit", function(h)
    local f = h.src
    if K.echo > 0 or not K.up(h.target) or not f.weapon then return end
    h.base = K.number(f, h.a)
    h.had = h.had or {}
    local unique = is_unique(f, h.a)
    local combo = not K.is_skill(h.a) and not unique
    for effect, fn in HIT do
        local v = worn(f, effect)
        if v then fn(h, v, combo, unique) end
    end
end)
K.on("struck", function(h)
    if K.echo > 0 or not h.target.weapon then return end
    h.base = K.number(h.src, h.a)
    for effect, fn in HURT do
        local v = worn(h.target, effect)
        if v then fn(h, v) end
    end
end)
K.on("kill", function(t, f, a)
    if not f or f == t or not f.weapon or not F.hostile(f, t) then return end
    for effect, fn in KILL do
        local v = worn(f, effect)
        if v then fn(f, t, v, a) end
    end
end)
K.on("status", function(f, t, b, x)
    if b.id == "poisoned" and x then K.of(t).poison = K.now + x.left end
end)
K.on("factor", function(h)
    local t, n = h.target, 1
    local v = worn(t, "hold_line")
    if v then n *= 1 - math.min(#K.foes(t, t.pos, v[1]), v[2]) * v[3] / 100 end
    v = worn(t, "black_veil")
    if v then
        local s = K.beasts(t, true)[1]
        if s then F.end_shot(s, "taken") n *= 1 - v[1] / 100 end
    end
    local c = t.sk and t.sk.cairn
    if c and c.to > K.now then n *= 1 - c.n * c.percent / 100 end
    v = worn(h.src, "bloodrage")
    if v then n *= 1 + math.floor((1 - h.src.hp / h.src.max_hp) * 10) * v[1] / 100 end
    return n
end)
-- A guard that a Line Breaker meets lets a share of the hit through.
K.on("guard_break", function(f)
    local v = worn(f, "line_break")
    return v and rest(f, "breaker", v[3]) and {through = v[1], down = v[2] * 6} or nil
end)
K.on("block", function(h)
    local v = h.shot and worn(h.target, "mirror_wall")
    if v and h.src ~= h.target then
        F.shot(h.target, h.a, h.shot.p, h.shot.pos, K.toward(h.shot.pos, h.src.pos), {percent = v[1], child = true})
    end
end)
K.on("healed", function(src, t, n, before, over)
    local v = worn(src, "death_knell")
    if v and before * 100 < t.max_hp * v[2] and rest(src, "bell_rest", v[3]) then for _, e in K.foes(src, t.pos, v[1]) do K.named(src, e, "slowed") end end
    v = worn(src, "venom_hex")
    if v and rest(src, "mend_rest", v[2]) then
        if t.status then F.unbuff(t, t.status) end
        K.mana(src, src.max_mana * v[1] / 100)
    end
    v = worn(src, "cairn")
    if v then
        local s = K.of(t)
        s.cairn = {n = math.min(v[1], (s.cairn and s.cairn.to > K.now and s.cairn.n or 0) + 1), to = K.now + v[2] * 60, percent = v[3]}
    end
    local share = K.rule(src, "heal_overflow_barrier")
    if share > 0 and over > 0 then K.barrier(t, over, math.max(t.barrier or 0, t.max_hp * share / 100)) end
end)
K.on("save", function(t)
    local v, s = worn(t, "rise_again"), K.of(t)
    if not v or s.risen then return nil end
    s.risen = true
    t.safe = v[1] * 60
    F.cancel(t)
    F.mod(t, "speed", "bones", 0, v[1] * 60)
    return v[2]
end)
-- A new run: what may happen once in it may happen again.
function M.fresh(f) if f.sk then f.sk.risen = nil end end

-- ---- dodges
local function ram(f, v, act)
    for _, t in K.foes(f, f.pos, 60 + f.r * 40 + 25) do
        act.rammed = true
        K.taunt(f, t, 60)
        K.bite(f, t, K.number(f, light(f)) * v[2] / 100, true)
        if not K.boss(t) then
            local d, from = K.toward(f.pos, t.pos) or K.facing(f), t.pos
            K.push(f, t, d, v[1], 12)
            K.later(14, function() if K.up(t) and K.px(from, t.pos) < v[1] * 0.6 then F.stun(t, v[3] * 60, f) end end)
        end
        return
    end
end
K.on("start", function(f, a)
    if a.kind ~= 2 or not f.weapon then return end
    local v = worn(f, "skyfall")
    if v and (K.of(f).dive_rest or 0) <= K.now then K.of(f).dive = K.now + v[1] * 60 end
    v = worn(f, "wings")
    if v then
        local a2 = DB.get("uniques/snare")
        if a2 then F.shot(f, a2, R(a2.projectile), f.pos, K.facing(f), {damage = 0, ticks = v[2] * 60, child = true}) end
    end
    v = worn(f, "ash_step")
    if v then patch(f, "ash_cloud", v[2]) end
end)
K.on("during", function(f, a, act)
    if a.kind ~= 2 or act.rammed then return end
    local v = f.weapon and worn(f, "ram")
    if v then ram(f, v, act) end
end)
-- How far a dodge goes, in percent of its own way.
function M.dodge_percent(f, a)
    local n, v = 100, worn(f, "ash_step")
    if v and a.move_distance > 0 then n = v[1] * 100 / a.move_distance end
    v = worn(f, "wings")
    return v and n * (100 + v[1]) / 100 or n
end

-- ---- what goes on all the time
local TICK = {}
function TICK.ember_trail(f, v, s)
    local last = s.trail_pos or f.pos
    s.trail_pos = K.at(f)
    if (s.trail_rest or 0) > K.now or K.px(last, f.pos) < v[2] * 2 or K.px(last, f.pos) > 200 then return end
    s.trail_rest = K.now + 6
    patch(f, "ember_patch", v[1])
end
function TICK.hex_siphon(f, v, s)
    if s.siphon_at and s.siphon_at > K.now then if s.siphon_on then K.barrier(f, v[2] / 30, math.max(f.barrier or 0, f.max_barrier or 0)) end return end
    s.siphon_at, s.siphon_on = K.now + 12, false
    for _, t in K.foes(f, f.pos, v[1]) do if t.status and t.buffs[t.status] then s.siphon_on = true break end end
    F.mod(f, "mana_cost", "siphon", 1 - v[3] / 100)
end
function TICK.drumbeat(f, v, s)
    if (s.drum_at or 0) > K.now then return end
    if s.drum_at and K.nearest(f, f.pos, 600) then
        for _, o in K.allies(f, f.pos, v[2], true) do K.stamina(o, F.stamina_cost(o, R(o.dodge) or DB.get("actions/dodge"))) end
    end
    s.drum_at = K.now + v[1] * 60
end
function TICK.stand_ground(f, v, s)
    if f.act or s.stood and K.px(s.stood, f.pos) > 2 then s.still = K.now end
    s.stood = K.at(f)
    local on = K.now - (s.still or K.now) >= v[1] * 60
    s.still = s.still or K.now
    if on ~= (s.standing or false) then
        s.standing = on
        F.mod(f, "taken", "ground", on and 1 - v[2] / 100 or nil)
        F.mod(f, "bonus_steady", "ground", on and 1 or nil)
    end
end
function TICK.whiteout(f, v, s)
    if (s.cold_at or 0) > K.now then return end
    s.cold_at = K.now + 12
    for _, e in K.foes(f, f.pos, v[1]) do
        F.mod(e, "speed", "whiteout", 1 - v[3] / 100, 16)
        F.mod(e, "action_speed", "whiteout", 1 - v[3] / 100, 16)
    end
    for _, z in F.zones(f.place) do
        if not z.cold and z.p.speed > 0 and F.hostile(f, z.owner) and K.px(z.pos, f.pos) <= v[1] then z.cold = true F.turn_shot(z, z.dir, z.speed * (1 - v[2] / 100)) end
    end
end
function TICK.bloodrage(f, v, s)
    local steps = math.floor(math.clamp(1 - f.hp / f.max_hp, 0, 1) * 10)
    if steps ~= s.rage then s.rage = steps F.mod(f, "action_speed", "bloodrage", 1 + steps * v[2] / 100) end
end
K.on("tick", function(f)
    local s = f.sk
    if f.dead or not f.weapon then return end
    if s and s.regrow then
        local step = s.regrow.n / s.regrow.left * 2
        s.regrow.n -= step
        s.regrow.left -= 2
        f.hp = math.min(f.max_hp, f.hp + step)
        if s.regrow.left <= 0 then s.regrow = nil end
    end
    local list = f.sheet and f.sheet.uniques or f.uniques
    if not list then if not worn(f, "") then list = f.uniques or {} end end
    for effect, x in list do
        local fn = TICK[effect]
        if fn then fn(f, x.values or x, K.of(f)) end
    end
end)

-- ==== gear cuts: the lines and what they do in every class ====
K.on("add", function(f)
    local line = f.sheet and f.sheet.lines
    if not line then return end
    local function by(key, name, sign) local n = line[name] or 0 F.mod(f, key, "cut", n ~= 0 and 1 + sign * n / 10000 or nil) end
    by("damage", "damage", 1)
    by("healing", "healing", 1)
    by("taken", "guard", -1)
    by("action_speed", "haste", 1)
    by("status_length", "control", 1)
end)
local function line(f, name) local l = f.sheet and f.sheet.lines return l and l[name] or 0 end
K.on("shot", function(s)
    local n = s.p.familiar and line(s.owner, "summons") or 0
    if n > 0 then s.damage *= 1 + n / 10000 end
    n = K.zone_like(s.p) and line(s.owner, "control") or 0
    if n > 0 then s.left *= 1 + n / 10000 end
end)
function M.threat(f) return 1 + line(f, "threat") / 10000 end
local function heals(a, depth)
    local shot = F.ref(a.projectile)
    if a.heal > 0 or a.ally_heal_percent > 0 or shot and shot.heal_pulse > 0 then return true end
    if depth >= 3 then return false end
    for _, k in {"part2", "trail_action", "after_zone", "next_action"} do local o = F.ref(a[k]) if o and heals(o, depth + 1) then return true end end
    return false
end
K.on("cost", function(f, a) return heals(a, 0) and K.rule(f, "heal_mana_discount") or 0 end)
K.on("more", function(h) return K.school(h.src, h.a) == "spirit" and K.rule(h.src, "incantation_damage") or 0 end)
K.on("hit", function(h)
    local f, px, percent = h.src, K.rule(h.src, "hit_heals_ally"), K.rule(h.src, "hit_heals_ally", 2)
    if px > 0 and h.damage > 0 then
        local o = K.worst(f, px, true) or f
        K.heal(f, o, h.damage * percent / 100)
    end
end)
return M
