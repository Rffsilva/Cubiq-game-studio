-- world: none
-- The Druid's capstones (druid_rules.gd): echoes, venom, snapped casts, forms that bite, held prey, trampling.
local K = require("sk_kit")
local C = K.C

local function echo_base(f, a)
    if a.part2 then return K.number(f, a.part2) end
    local own = K.number(f, a)
    if own <= 0 and a.trail_action then return K.number(f, a.trail_action) end
    return own
end
K.on("start", function(f, a, act)
    local s = K.of(f)
    if a.self_status then K.status(f, f, a.self_status) end
    if s.snap and s.snap > K.now and a.is_special and a.cast_shape == 1 and a.snap_next_seconds == 0 then
        s.snap = nil
        act.t = math.max(act.t, a.startup - C.snap_cast_frames)
    end
    if a.snap_next_seconds > 0 then s.snap = K.now + a.snap_next_seconds * 60 end
    if a.echo_seconds > 0 and (a.echo_percent > 0 or a.echo_hit_percent > 0) then
        s.echo = {to = K.now + a.echo_seconds * 60, n = echo_base(f, a) * a.echo_percent / 100, share = a.echo_hit_percent, splash = a.echo_splash,
            need = a.echo_need or "", left = a.echo_hits}
    end
    if a.familiar_boost_seconds > 0 and a.familiar_boost_percent > 0 then
        s.boost = {to = K.now + a.familiar_boost_seconds * 60, percent = a.familiar_boost_percent}
    end
    -- Migration: every run of the herd sets off from where the first did.
    if a.rerun_mark then s.herd = K.at(f) end
    if a.rerun_replay and s.herd then K.go(f, s.herd) end
end)

K.on("more", function(h)
    local f, a, n = h.src, h.a, 0
    if a.held_bonus_percent > 0 and K.held(h.target) then n += a.held_bonus_percent end
    local act = K.act(f, a)
    if a.trample_damage_percent > 0 and act then n += (act.trampled or 0) * a.trample_damage_percent end
    if a.trail_grow_percent == 0 and h.shot and f.act and f.act.a.trail_grow_percent > 0 and f.act.a.trail_action == a then
        n += (f.act.trampled or 0) * f.act.a.trail_grow_percent
    end
    local boost = f.sk and f.sk.boost
    if boost and boost.to > K.now and h.shot and h.shot.p.familiar then n += boost.percent end
    return n
end)

local function venom(f, t, a, damage)
    local beat = C.venom_beat_ticks
    local beats = math.max(1, a.venom_seconds * 60 / beat)
    local s = K.of(t)
    if s.venom then s.venom.dead = true end
    local each = damage * a.venom_percent / 100 / beats
    s.venom = K.job(a.venom_seconds * 60, beat, function()
        if not K.up(t) then return true end
        K.bite(f, t, each)
        return false
    end)
end
local function echo(f, t, damage)
    local s = K.of(f)
    local e = s.echo
    if not e or e.to <= K.now or (e.need ~= "" and not K.under(t, e.need)) then return end
    K.bite(f, t, e.n, true)
    K.bite(f, t, damage * e.share / 100)
    if e.splash > 0 then
        for _, o in K.foes(f, t.pos, e.splash) do
            if o ~= t then K.bite(f, o, e.n / 2, true) K.bite(f, o, damage * e.share / 200) end
        end
    end
    if e.left > 0 then
        e.left -= 1
        if e.left == 0 then s.echo = nil end
    end
end
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if not K.up(t) then return end
    if (a.trail_grow_percent > 0 or a.trample_damage_percent > 0) and not h.shot then
        local act = K.act(f, a)
        if act then act.trampled = (act.trampled or 0) + 1 end
    end
    if a.venom_seconds > 0 and a.venom_percent > 0 and h.damage > 0 then venom(f, t, a, h.damage) end
    if a.spread_radius > 0 and a.hit_status and not (h.had and h.had[a.hit_status.id]) then
        for _, o in K.foes(f, t.pos, a.spread_radius) do
            if o ~= t then K.status(f, o, a.hit_status, a.hit_status.duration * a.spread_percent / 100) end
        end
    end
    if K.is_skill(a) or K.echo > 0 then return end
    K.states(f, function(b)
        if b.chimera then
            local s = K.of(f)
            local n = s.beast or 0
            s.beast = n + 1
            if n % 3 == 0 then K.taunt(f, t, C.chimera_taunt_ticks)
            elseif n % 3 == 1 then K.named(f, t, "bleeding")
            else K.bite(f, t, h.damage * C.chimera_bite_percent / 100) end
        end
        return nil
    end)
    echo(f, t, h.damage)
end)
-- A barrage whose blows come ever quicker (skills_fx has taken the even beat away).
K.on("during", function(f, a, act)
    if a.rehit_ramp <= 0 or act.t < a.startup or act.t >= a.startup + a.active then return end
    act.next_blow = act.next_blow or a.startup + a.sk_beat
    if act.t < act.next_blow then return end
    act.blows = (act.blows or 0) + 1
    act.next_blow += math.max(2, a.sk_beat - a.rehit_ramp * act.blows)
    act.struck = {}
end)

-- ---- gear: Beast mends in a form, Grove holds what it roots, Wildheart swaps between blow and spell
local function kind(f, a)
    local s = K.school(f, a)
    return s == "strength" and 1 or s == "intelligence" and 2 or 0
end
K.on("second", function(f)
    local n = K.rule(f, "druid_beast_regen")
    if n > 0 and f.form and K.up(f) then K.heal(f, f, f.max_hp * n / 100) end
end)
K.on("more", function(h)
    local f, t, n = h.src, h.target, 0
    local root = t.sk and t.sk.grove
    if root and root.to > K.now and K.held(t) then n += root.percent end
    local flat, swap = K.rule(f, "druid_wild_damage"), K.rule(f, "druid_wild_swap")
    if flat <= 0 and swap <= 0 then return n end
    local k = kind(f, h.a)
    if k == 0 then return n end
    n += flat
    if swap > 0 then
        local s = K.of(f)
        if s.wild_act ~= f.act then
            s.wild_act, s.wild_more = f.act, s.wild_from and s.wild_from ~= k and swap or 0
            s.wild_from = k
        end
        n += s.wild_more or 0
    end
    return n
end)
K.on("hit", function(h)
    local n = K.rule(h.src, "druid_grove_root")
    if n > 0 and h.a.hit_status and h.a.hit_status.rooted and K.held(h.target) then
        K.of(h.target).grove = {to = K.now + h.a.hit_status.duration, percent = n}
    end
end)
return {}
