-- world: none
-- The Crusader's capstones (crusader_rules.gd): the next blow, kindling, martyrdom, reckoning, the chain, pyres, rings of stone.
local K = require("sk_kit")
local C = K.C

K.on("start", function(f, a, act)
    local s = K.of(f)
    if a.blow_more_percent > 0 and a.blow_more_seconds > 0 then s.blow = {to = K.now + a.blow_more_seconds * 60, percent = a.blow_more_percent} end
    if a.kindle_px > 0 and a.kindle_seconds > 0 then s.kindle = {to = K.now + a.kindle_seconds * 60, px = a.kindle_px} end
    if a.martyr_seconds > 0 then s.martyr = K.now + a.martyr_seconds * 60 end
    -- Reckoning: what the stance took comes back on the blow that follows it.
    if a.reckon_percent > 0 then s.reckon = {percent = a.reckon_percent, n = 0, act = act}
    elseif s.reckon and not s.reckon.answer then s.reckon.answer = act
    elseif s.reckon and s.reckon.answer ~= act then s.reckon = nil end
end)
K.on("hurt", function(t, n)
    local r = t.sk and t.sk.reckon
    if r and r.act == t.act then r.n += n end
end)

K.on("more", function(h)
    local f, a, n = h.src, h.a, 0
    local b = f.sk and f.sk.blow
    if b and b.to > K.now and not K.is_skill(a) then n += b.percent f.sk.blow = nil end
    return n
end)

local function chain(f, t, seconds)
    local s = K.of(t)
    if s.chain then s.chain.dead = true end
    F.emit("tether", f, t, seconds * 60)
    s.chain = K.job(seconds * 60, 2, function()
        if not K.up(f) or not K.up(t) then return true end
        if K.px(f.pos, t.pos) > C.tether_leash_px then K.go(t, K.ahead(t.pos, K.toward(t.pos, f.pos), C.tether_pull_px * 2)) end
        return false
    end)
end
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if not K.up(f) then return end
    if a.hit_heal > 0 then K.heal(f, f, K.heal_number(f, a, a.hit_heal)) end
    if a.blow_heal > 0 then
        local o = K.allies(f, f.pos, C.field_heal_px, false)[1]
        if o then K.heal(f, o, K.heal_number(f, a, a.blow_heal)) end
    end
    if a.heal_per_hit > 0 and a.heal > 0 and a.heal_radius > 0 then
        K.heal_area(f, f.pos, a.heal_radius, K.heal_number(f, a, a.heal) * a.heal_per_hit / 100, true)
    end
    if not K.up(t) then return end
    if a.tether_seconds > 0 and not K.boss(t) then chain(f, t, a.tether_seconds) end
    if a.yank_px > 0 then K.push(f, t, K.toward(t.pos, f.pos) or K.facing(f), math.min(a.yank_px, math.max(0, K.gap(f, t))), a.push_frames) end
    local s = f.sk
    if not s then return end
    if s.reckon and s.reckon.answer and s.reckon.answer == f.act and s.reckon.n > 0 then
        K.bite(f, t, s.reckon.n * s.reckon.percent / 100, true)
        s.reckon = nil
    end
    if s.kindle and s.kindle.to > K.now and not K.is_skill(a) and K.under(t, "burning") then
        for _, o in K.foes(f, t.pos, s.kindle.px) do if o ~= t then K.named(f, o, "burning") end end
    end
end)

-- What is left at the end of a charge, and the ring that closes round a zone.
local function ring_at(f, act)
    for _, s in K.shots(f) do if s.act == act then return s.pos end end
    return f.pos
end
K.on("active", function(f, a, act)
    if a.ring_zone_px > 0 then K.later(2, function() K.ring(f, ring_at(f, act), a.ring_zone_px, a.ring_zone_seconds) end) end
end)
-- Hundred Blows: the active frames begin again while the Mana lasts.
K.on("during", function(f, a, act, lo, hi)
    local last = a.startup + a.active - 1
    if a.loop_mana <= 0 or hi < last or lo > last or (act.loops or 0) >= C.loop_cap or f.mana < a.loop_mana then return end
    K.mana(f, -a.loop_mana)
    act.loops = (act.loops or 0) + 1
    -- The frames that run now still count, so it starts just before the first one.
    act.t = a.startup - (hi - lo + 1)
    act.struck = {}
end)

K.on("save", function(t)
    local s = t.sk
    if s and s.martyr and s.martyr > K.now then s.martyr = nil return C.martyr_health_percent end
    return nil
end)
K.on("kill", function(t)
    for _, z in K.F.zones(t.place) do
        local a, f = z.a, z.owner
        if a.pyre_percent > 0 and K.up(f) and K.F.hostile(f, t) and K.touches(z, t) then
            K.show(f, a, t.pos, C.pyre_radius_px)
            local n = K.number(f, a) * a.pyre_percent / 100
            for _, o in K.foes(f, t.pos, C.pyre_radius_px) do if o ~= t then K.bite(f, o, n, true) end end
            if a.pyre_heal > 0 then K.heal_area(f, t.pos, C.field_heal_px, K.heal_number(f, a, a.pyre_heal), true) end
            return
        end
    end
end)

-- ---- gear: Templar shelters the party behind a block, Zeal swaps blows and heals, Chaplain hears his own prayers
local function kind(f, a) local s = K.school(f, a) return s == "strength" and 1 or s == "spirit" and 2 or 0 end
K.on("more", function(h)
    local f, n = h.src, 0
    local flat, swap = K.rule(f, "crusader_zeal_damage"), K.rule(f, "crusader_zeal_swap")
    if flat <= 0 and swap <= 0 then return 0 end
    local k = kind(f, h.a)
    if k > 0 then n += flat end
    if swap > 0 and k == 1 then
        local s = K.of(f)
        if f.act and s.zeal_act == f.act then n += swap
        elseif s.zeal_blow then s.zeal_blow, s.zeal_act = nil, f.act n += swap end
        s.zeal_mend = true
    end
    return n
end)
K.on("mend", function(src)
    local swap, s = K.rule(src, "crusader_zeal_swap"), K.of(src)
    if swap <= 0 then return 0 end
    if src.act and s.zeal_mend_act == src.act then return swap end
    if not s.zeal_mend then return 0 end
    s.zeal_mend, s.zeal_mend_act = nil, src.act
    return swap
end)
K.on("healed", function(src, t, n)
    if n <= 0 then return end
    if t ~= src then
        local echo = K.rule(src, "crusader_chaplain_echo")
        if echo > 0 then K.heal(src, src, n * echo / 100) end
    end
    if K.rule(src, "crusader_zeal_swap") > 0 then K.of(src).zeal_blow = true end
end)
K.on("block", function(h)
    local t = h.target
    local percent = K.rule(t, "crusader_templar_ward")
    if percent <= 0 then return end
    for _, o in K.allies(t, t.pos, K.rule(t, "crusader_templar_ward", 3), false) do
        K.of(o).templar = {to = K.now + K.rule(t, "crusader_templar_ward", 2) * 60, percent = percent}
    end
end)
K.on("taken", function(h)
    local w = h.target.sk and h.target.sk.templar
    return w and w.to > K.now and 1 - w.percent / 100 or 1
end)
return {}
