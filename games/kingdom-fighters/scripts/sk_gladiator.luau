-- world: none
-- The Gladiator's capstones (gladiator_rules.gd): press again, leaps, juggling, the arena, the pit, thumbs down, the dance.
local K = require("sk_kit")
local C = K.C

-- ---- press again
local function arm(f, a, act, target, at)
    local slot = act and act.slot
    if slot then K.of(f).recast = {to = K.now + a.recast_seconds * 60, slot = slot, a = a.recast, target = target, at = at} end
end
-- What a button plays instead while the window is open.
K.on("press", function(f, slot)
    local r = f.sk and f.sk.recast
    return r and r.to > K.now and r.slot == slot and r.a or nil
end)
local function leap(f, r, a)
    local to = r.target and K.up(r.target) and r.target.pos or r.at
    if not to then return end
    local px = K.px(f.pos, to) - C.glad_leap_stop_px
    if px > 0 then K.F.push(f, K.toward(f.pos, to), px, math.max(1, a.startup)) end
end

-- ---- the arena
local function pit(f, a)
    local in_ring = K.foes(f, f.pos, a.arena_px / 2)
    local best
    for _, t in in_ring do if not best or t.max_hp > best.max_hp then best = t end end
    if not best then return end
    K.of(f).pit = {to = K.now + a.arena_seconds * 60, target = best, percent = a.pit_percent}
    for _, t in in_ring do
        if t ~= best and not K.boss(t) then
            K.go(t, K.ahead(f.pos, K.toward(f.pos, t.pos) or {x = 1, y = 0, z = 0}, a.arena_px / 2 + C.glad_pit_push_px))
        end
    end
end
local function arena(f, a)
    K.ring(f, f.pos, a.arena_px, a.arena_seconds)
    local s, at, r = K.of(f), K.at(f), a.arena_px / 2
    s.arena = {to = K.now + a.arena_seconds * 60, pos = at, r = r, games = a.games_percent}
    if a.sand_percent > 0 then
        K.job(a.arena_seconds * 60, C.glad_sand_beat_ticks, function()
            if not K.up(f) then return true end
            for _, o in K.foes(f, at, r) do
                K.named(f, o, "slowed")
                K.mark(f, o, a.sand_percent, C.glad_sand_mark_frames)
            end
            return false
        end)
    end
    if a.pit_percent > 0 then pit(f, a) end
end

K.on("start", function(f, a, act)
    local s = K.of(f)
    if s.recast and s.recast.to > K.now and s.recast.a == a then
        if a.leap_to then leap(f, s.recast, a) end
        s.recast = nil
    end
    if a.opening_seconds > 0 then s.opening = {to = K.now + a.opening_seconds * 60, percent = a.opening_percent}
    elseif s.opening and s.opening.to > K.now and a.is_special and a.projectile and a.shots < 2 and a.projectile.speed > 0 then
        act.shots, act.shot_percent = 3, s.opening.percent
        s.opening = nil
    end
    if a.recast and a.recast_on_start and a.recast_seconds > 0 then arm(f, a, act, nil, f.pos) end
    if a.arena_px > 0 and a.arena_seconds > 0 then arena(f, a) end
end)

-- ---- while it runs
local function dance(f, a, act)
    act.danced = act.danced or {}
    local t = K.nearest(f, f.pos, C.glad_dance_range_px, act.danced)
    if not t then act.steps = a.dance_count return end
    act.danced[t] = true
    act.steps = (act.steps or 0) + 1
    local d = K.toward(f.pos, t.pos) or K.facing(f)
    K.go(f, K.ahead(t.pos, d, -C.glad_leap_stop_px), t.pos)
    K.area(f, a, t.pos, C.glad_dance_radius_px, a.dance_percent)
end
K.on("during", function(f, a, act)
    if a.along_count > 0 and a.move_frames > 0 and act.t > a.move_start then
        local due = math.min(a.along_count, math.floor((act.t - a.move_start) * a.along_count / a.move_frames))
        while (act.along or 0) < due do
            act.along = (act.along or 0) + 1
            K.area(f, a, f.pos, a.along_radius, a.along_percent)
        end
    end
    if a.dance_count > 0 and act.t >= a.startup and (act.steps or 0) < a.dance_count and act.t >= (act.next_step or 0) then
        act.next_step = act.t + C.glad_dance_gap
        dance(f, a, act)
    end
    if (act.rush or 0) > 0 then
        local step = math.min(act.rush, 40)
        act.rush -= step
        K.go(f, K.ahead(f.pos, K.facing(f), step))
    end
end)
K.on("active", function(f, a)
    if a.giant_percent > 0 then
        local best
        for _, t in K.foes(f, f.pos, C.glad_giant_range_px) do if not best or t.max_hp > best.max_hp then best = t end end
        if best then K.area(f, a, best.pos, C.glad_giant_radius_px, a.giant_percent) end
    end
end)
K.on("landed", function(f, a) if a.hop_px > 0 then K.F.push(f, K.turned(K.facing(f), math.pi), a.hop_px, C.glad_hop_frames) end end)
K.on("shot", function(s) if s.a.pen_px > 0 then K.ring(s.owner, s.pos, s.a.pen_px, s.a.pen_seconds) end end)

-- ---- damage
K.on("more", function(h)
    local f, t, a, n = h.src, h.target, h.a, 0
    for _, z in K.shots(f) do
        if z.a.floor_percent > n and K.px(f.pos, z.pos) <= z.p.radius then n = z.a.floor_percent end
    end
    if a.verdict_percent > 0 and t.hp * 2 < t.max_hp then n += a.verdict_percent end
    local p, q = f.sk and f.sk.pit, t.sk and t.sk.pit
    if p and p.to > K.now and p.target == t then n += p.percent
    elseif q and q.to > K.now and q.target == f then n += q.percent end
    return n
end)
K.on("taken", function(h)
    local soft, k = h.src.sk and h.src.sk.soft, 1
    if soft and soft.to > K.now and soft.by ~= h.target then k = 1 - soft.percent / 100 end
    local cut = K.rule(h.target, "gladiator_champion_soften")
    if cut > 0 and (soft and soft.to > K.now and soft.by == h.target or h.src.brain and (h.src.brain.taunt or 0) > 0 and h.src.brain.taunt_by == h.target) then
        k *= 1 - cut / 100
    end
    return k
end)

-- ---- after a hit
local function fell(f, a, t)
    if t.hp > 0 then K.bite(f, t, t.hp + (t.barrier or 0) + 1) end
    local o = K.nearest(f, t.pos, C.glad_follow_up_px, t)
    if o then K.strike(f, o, a, 100, {from = t.pos}) end
end
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    local s = K.of(t)
    if s.juggle and K.up(t) then
        local add = math.min(s.juggle.each, s.juggle.left)
        if add > 0 and (t.stun or 0) > 0 then t.stun += add s.juggle.left -= add else s.juggle = nil end
    end
    if not K.up(t) then return end
    if a.fell and not K.boss(t) and t.hp * 2 < t.max_hp then fell(f, a, t) return end
    if a.lift_frames > 0 and not K.boss(t) and (t.stun or 0) <= 0 then
        K.F.stun(t, a.lift_frames)
        if a.juggle_frames > 0 then s.juggle = {each = a.juggle_frames, left = C.glad_juggle_cap_frames} end
    end
    if K.echo > 0 then return end
    if a.volley_count > 0 and a.volley_percent > 0 then
        local n = K.number(f, a) * a.volley_percent / 100
        for _ = 1, a.volley_count do K.bite(f, t, n, true) end
    end
    if a.drag_px > 0 then
        local step = math.min(a.drag_px, K.px(f.pos, t.pos) - C.glad_drag_stop_px)
        if step > 4 then K.push(f, t, K.toward(t.pos, f.pos), step, C.glad_drag_frames) end
    end
    if a.soften_percent > 0 and a.soften_seconds > 0 then s.soft = {to = K.now + a.soften_seconds * 60, percent = a.soften_percent, by = f} end
    if a.mark_spread_px > 0 and a.mark_percent > 0 then
        for _, o in K.foes(f, t.pos, a.mark_spread_px) do if o ~= t then K.mark(f, o, a.mark_percent, a.mark_frames) end end
    end
    local act = K.act(f, a)
    if a.thumbs_seconds > 0 then s.thumb = {to = K.now + a.thumbs_seconds * 60, by = f, slot = act and act.slot, mana = a.mana_cost} end
    if a.recast and not a.recast_on_start and a.recast_seconds > 0 then
        local slot = act and act.slot or h.shot and h.shot.act and h.shot.act.slot
        arm(f, a, {slot = slot}, t, t.pos)
    end
    if a.encore_frames > 0 and act and (act.encores or 0) < a.encore_max and act.encore_at ~= K.now and act.t - a.encore_frames >= a.startup then
        act.encore_at = K.now
        act.encores = (act.encores or 0) + 1
        act.t -= a.encore_frames
    end
end)

K.on("kill", function(t, f, a)
    local s = t.sk
    if s and s.thumb and s.thumb.to > K.now then
        local by = s.thumb.by
        if s.thumb.slot and by.cd then by.cd[s.thumb.slot] = nil end
        K.mana(by, s.thumb.mana)
        s.thumb = nil
    end
    if f and a then
        local act = K.act(f, a)
        if a.mercy_px > 0 and act and (act.mercies or 0) < C.glad_extend_max then
            act.mercies = (act.mercies or 0) + 1
            act.rush = (act.rush or 0) + a.mercy_px
            if a.move_distance > 0 and a.move_frames > 0 then act.t = math.max(a.startup, act.t - math.max(1, a.mercy_px * a.move_frames / a.move_distance)) end
        end
        if a.felled_percent > 0 and a.felled_radius > 0 then K.area(f, a, t.pos, a.felled_radius, a.felled_percent, t) end
        K.states(f, function(b, x)
            if b.glad_kill_seconds > 0 and (x.kills or 0) < C.glad_kill_extend_max and x.left then
                x.kills = (x.kills or 0) + 1
                x.left += b.glad_kill_seconds * 60
            end
            return nil
        end)
    end
    -- The games: every death in the arena feeds the party's Super gauge.
    for _, g in K.F.all(t.place) do
        local r = g.sk and g.sk.arena
        if r and r.to > K.now and r.games > 0 and K.F.hostile(g, t) and K.px(t.pos, r.pos) <= r.r then
            for _, o in K.allies(g, g.pos, C.field_heal_px, true) do K.gauge(o, r.games) end
        end
    end
end)

-- ---- gear: Bloodsand and Showman
K.on("more", function(h)
    local f, t, n = h.src, h.target, 0
    local ranged, show, follow = K.rule(f, "gladiator_ranged_damage"), K.rule(f, "gladiator_showman_damage"), K.rule(f, "gladiator_showman_follow", 2)
    if ranged <= 0 and show <= 0 and follow <= 0 then return 0 end
    local s = K.school(f, h.a)
    if s == "dexterity" then n += ranged + show
    elseif s == "strength" then
        n += show
        local thrown = t.sk and t.sk.thrown
        if follow > 0 and thrown and thrown.to > K.now and thrown.by == f then n += follow end
    end
    return n
end)
K.on("hit", function(h)
    local f, t = h.src, h.target
    if not h.shot then return end
    local window = K.rule(f, "gladiator_showman_follow")
    if window > 0 then K.of(t).thrown = {to = K.now + window * 60, by = f} end
    local rest, s = K.rule(f, "gladiator_skirmish_dodge"), K.of(f)
    if rest > 0 and K.marked(t) and (s.dodge_rest or 0) <= K.now and f.stamina < f.max_stamina then
        K.stamina(f, f.dodge and K.F.stamina_cost(f, f.dodge) or 25)
        s.dodge_rest = K.now + rest * 60
    end
end)
return {}
