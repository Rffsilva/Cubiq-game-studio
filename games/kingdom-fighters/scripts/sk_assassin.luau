-- world: none
-- The Assassin's capstones (assassin_rules.gd): Shades that cut along, prey, contracts, stolen Mana, second strikes.
local K = require("sk_kit")
local C = K.C

local function cut(f, a, percent, radius, count)
    local shades = K.beasts(f, true)
    if count > 0 and #shades > count then
        table.sort(shades, function(x, y) return K.px(x.pos, f.pos) < K.px(y.pos, f.pos) end)
    end
    percent = percent * (100 + K.rule(f, "assassin_shade_damage")) / 100
    for i, s in shades do
        if count > 0 and i > count then break end
        K.area(f, a, s.pos, math.max(radius, 40), percent)
    end
end
K.on("active", function(f, a)
    local s = K.of(f)
    if a.asn_where == 1 and a.companion then K.tile(f, a.companion, f.pos) end
    if a.asn_cut_percent > 0 then cut(f, a, a.asn_cut_percent, a.asn_cut_radius, a.asn_cut_count) end
    if s.copy and s.copy.to > K.now and a.is_special and a.asn_copy_seconds == 0 then
        cut(f, a, s.copy.percent, a.asn_cut_radius > 0 and a.asn_cut_radius or 90, 0)
    end
    if a.asn_copy_seconds > 0 then s.copy = {to = K.now + a.asn_copy_seconds * 60, percent = a.asn_copy_percent} end
end)
K.on("shot_end", function(s)
    if s.a.asn_where == 2 and s.a.companion and K.up(s.owner) then K.tile(s.owner, s.a.companion, s.pos) end
end)

local function beast_on(f, t)
    for _, s in K.beasts(f) do if K.px(s.pos, t.pos) <= C.asn_beast_radius_px then return true end end
    return false
end
K.on("more", function(h)
    local f, t, a, n = h.src, h.target, h.a, 0
    if a.asn_prey_percent > 0 and K.afflicted(t) then n += a.asn_prey_percent end
    if a.asn_beast_percent > 0 and beast_on(f, t) then n += a.asn_beast_percent end
    if a.asn_blood_percent > 0 then n += math.clamp(100 - f.hp * 100 / math.max(1, f.max_hp), 0, 100) * a.asn_blood_percent / 100 end
    if a.asn_finale_percent > 0 then
        for _, o in K.F.all(f.place) do if K.foe(f, o) and K.afflicted(o) then n += a.asn_finale_percent end end
    end
    if K.marked(t) then n += K.rule(f, "assassin_marked_more") end
    local first = K.rule(f, "assassin_first_hit")
    if first > 0 and K.of(f).last_target ~= t then n += first end
    return n
end)

local function knife_or_beast(a)
    local p = a.projectile
    return p and (p.familiar or p.shade) or a.required_class == 4 or not K.is_skill(a)
end
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    local s = K.of(f)
    s.last_target = t
    if a.asn_contract_seconds > 0 then
        local paid = f.act and f.act.a == a and f.act or nil
        K.of(t).contract = {to = K.now + a.asn_contract_seconds * 60, by = f, pass = a.asn_contract_pass, slot = paid and paid.slot,
            mana = K.is_super(a) and 0 or a.mana_cost, bars = K.is_super(a) and a.super_cost * 100 or 0}
    end
    if h.damage <= 0 or not K.up(t) then return end
    if a.asn_steal_percent > 0 then K.mana(f, h.damage * a.asn_steal_percent / 100) end
    if K.echo > 0 then return end
    if a.asn_blade_percent > 0 and #K.beasts(f, true) > 0 then K.bite(f, t, h.damage * a.asn_blade_percent / 100) end
    local twice = K.total(f, "asn_twice_percent")
    if twice > 0 and knife_or_beast(a) then K.bite(f, t, h.damage * twice / 100) end
end)
-- The contract is paid back when its enemy dies, and may go on to the next.
K.on("kill", function(t)
    local c = t.sk and t.sk.contract
    if not c or c.to <= K.now or not c.by or c.by.dead then return end
    t.sk.contract = nil
    K.mana(c.by, c.mana)
    K.gauge(c.by, c.bars)
    if c.slot and c.by.cd then c.by.cd[c.slot] = nil end
    if c.pass > 0 then
        local o = K.nearest(c.by, t.pos, C.asn_pass_range_px, t)
        if o then K.of(o).contract = {to = c.to, by = c.by, pass = c.pass - 1, slot = c.slot, mana = c.mana / 2, bars = c.bars / 2} end
    end
end)

-- ---- gear: Slow lasts longer and weakens, Shades hit harder and stay
K.on("status", function(f, t, b, x)
    if f and b.move_speed_percent < 100 and b.id ~= "staggered" then
        local longer = K.rule(f, "assassin_slow_longer")
        if longer > 0 and x and x.left then x.left = x.left * (100 + longer) / 100 end
        local weak = K.rule(f, "assassin_slow_weaken")
        K.of(t).slow_cut = weak > 0 and {id = b.id, percent = weak} or nil
    end
end)
K.on("taken", function(h)
    local s = h.src.sk and h.src.sk.slow_cut
    return s and K.under(h.src, s.id) and 1 - s.percent / 100 or 1
end)
K.on("shot", function(s)
    if not s.p.shade then return end
    local more, life = K.rule(s.owner, "assassin_shade_damage"), K.rule(s.owner, "assassin_shade_life")
    if more > 0 then s.damage *= 1 + more / 100 end
    if life > 0 then s.left += life * 60 end
end)
return {}
