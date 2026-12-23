-- world: none
-- The Ranger's capstones (ranger_rules.gd): Marks that spread, jump and deepen, bouncing and splitting shots, blinks, echoes, the stalk.
local K = require("sk_kit")
local C = K.C

-- ---- Marks
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if a.blur_shot then K.of(f).blur = a.blur_shot end
    if K.echo > 0 or not K.up(t) then return end
    local m = K.marked(t)
    if a.mark_percent > 0 and m then
        m.jump = a.mark_jump or m.jump
        if a.mark_renew then m.renew = a end
        if a.mark_single then
            for _, u in K.F.all(f.place) do
                local o = u ~= t and K.marked(u)
                if o and o.by == f then o.left = 0 u.mark = nil end
            end
        end
        if a.mark_spread > 0 then
            local n = 0
            for _, u in K.foes(f, t.pos, C.ranger_spread_radius_px) do
                if u ~= t and n < a.mark_spread then
                    n += 1
                    K.mark(f, u, a.mark_percent, a.mark_frames)
                    if u.mark then u.mark.jump = a.mark_jump end
                end
            end
        end
    end
    if a.mark_deepen > 0 and m then m.percent = math.min(C.ranger_mark_cap, m.percent + a.mark_deepen) end
    if a.marked_status and m then K.status(f, t, a.marked_status) end
    if a.splash_status and a.splash_radius > 0 then
        for _, u in K.foes(f, t.pos, a.splash_radius + 25) do if u ~= t then K.status(f, u, a.splash_status) end end
    end
    if a.strike_echo_percent > 0 then
        K.later(C.ranger_echo_delay_ticks, function()
            if K.up(f) and K.up(t) then
                K.show(f, a, t.pos, 40)
                K.strike(f, t, a, a.strike_echo_percent)
            end
        end)
    end
    if a.spread_strikes and f.act then
        local s = K.of(f)
        s.struck = s.struck and s.struck.chain == (f.act.chain or f.act) and s.struck or {chain = f.act.chain or f.act}
        s.struck[t] = true
    end
end)
K.on("kill", function(t)
    local m = K.marked(t)
    if not m or not m.by or m.by.dead then return end
    if m.renew and m.renew.contact_buff then K.status(m.by, m.by, m.renew.contact_buff) end
    if m.jump then
        local o = K.nearest(m.by, t.pos, C.ranger_bounce_range_px * 2, t)
        if o then
            K.mark(m.by, o, m.percent, m.left, m.heal)
            if o.mark then o.mark.jump = true end
        end
    end
end)

-- ---- shots
K.on("hit", function(h)
    local s, f, t, a = h.shot, h.src, h.target, h.a
    if not s or K.echo > 0 or s.child or not s.p or s.p.motion ~= 0 then return end
    s.seen = s.seen or {}
    s.seen[t] = true
    if a.bounce > 0 then
        local seen, from, left = s.seen, t, a.bounce
        local n = K.number(f, a)
        local function go()
            if left <= 0 or not K.up(f) then return end
            left -= 1
            local o = K.nearest(f, from.pos, C.ranger_bounce_range_px, seen)
            if not o then return end
            seen[o] = true
            local d = K.toward(from.pos, o.pos) or K.facing(f)
            local flight = math.max(2, K.px(from.pos, o.pos) / math.max(60, s.p.speed) * 60)
            K.tile(f, a, from.pos, d, {child = true, damage = 0, ticks = flight})
            from = o
            K.later(flight, function() if K.up(o) and n > 0 then K.strike(f, o, a, 100) end go() end)
        end
        if not s.bounced then s.bounced = true go() end
    end
    if a.split > 0 and not s.was_split then
        s.was_split = true
        local base = s.dir or K.facing(f)
        for n = 1, a.split do
            local turn = math.floor(n / 2) * (n % 2 == 0 and 1 or -1) * math.pi / 4
            K.tile(f, a, t.pos, K.turned(base, turn), {child = true, percent = C.ranger_split_percent}).ignored[t] = true
        end
    end
end)
K.on("more", function(h)
    local s, a, n = h.shot, h.a, 0
    if s then
        s.landed = s.landed or {}
        local before = s.landed[h.target] or 0
        s.landed[h.target] = before + 1
        if a.ramp_percent > 0 and before > 0 and (not a.ramp_marked or K.marked(h.target)) then n += a.ramp_percent * before end
        if a.first_status and before == 0 then K.status(h.src, h.target, a.first_status) end
        if a.last_status and before + 1 == s.p.max_hits then K.status(h.src, h.target, a.last_status) end
        if a.pull_to_centre > 0 then
            local d = K.toward(h.target.pos, s.pos)
            if d then K.push(h.src, h.target, d, math.min(a.pull_to_centre, K.px(h.target.pos, s.pos)), 10) end
        end
    end
    -- The stalk is spent on the first hit that follows it.
    local k = h.src.sk and h.src.sk.stalk
    if k and k.to > K.now and K.echo == 0 then n += k.percent h.src.sk.stalk = nil end
    return n
end)
K.on("fell", function(h)
    local a, t = h.a, h.target
    return a.fell_percent > 0 and K.marked(t) and not K.boss(t) and t.hp * 100 < t.max_hp * a.fell_percent
end)

-- ---- moving strikes
K.on("start", function(f, a, act)
    local s = K.of(f)
    act.from = K.at(f)
    if a.step_back_seconds > 0 then
        if s.back and s.back.to > K.now then
            local at = s.back.pos
            s.back = nil
            act.move_px = 0
            K.go(f, at)
        else s.back = {to = K.now + a.step_back_seconds * 60, pos = K.at(f)} end
    end
    if a.spread_strikes or a.home_strike then
        local skip = a.spread_strikes and s.struck and s.struck.chain == (act.chain or act) and s.struck or nil
        local t = K.nearest(f, f.pos, C.ranger_strike_range_px, skip)
        if t then
            act.move_px = 0
            K.beside(f, t)
        end
    end
end)
local function off_line(a, b, p)
    local x, z = b.x - a.x, b.z - a.z
    local len = x * x + z * z
    local k = len > 0 and math.clamp(((p.x - a.x) * x + (p.z - a.z) * z) / len, 0, 1) or 0
    return K.px(p, {x = a.x + x * k, z = a.z + z * k})
end
K.on("landed", function(f, a, act)
    if a.path_hit_percent > 0 and act.from then
        for _, t in K.foes(f, f.pos, K.px(act.from, f.pos) + 120) do
            if off_line(act.from, f.pos, t.pos) <= C.ranger_path_radius_px + t.r * 40 then K.strike(f, t, a, a.path_hit_percent, {from = act.from}) end
        end
    end
    if a.chain_dash then
        local t = K.nearest(f, f.pos, C.ranger_chain_range_px, act.met)
        if t then
            K.beside(f, t)
            K.strike(f, t, a, C.ranger_chain_percent)
        end
    end
end)
K.on("hit", function(h)
    local act = K.act(h.src, h.a)
    if act and h.a.chain_dash then act.met = act.met or {} act.met[h.target] = true end
end)

-- ---- what comes with the first active frame
K.on("active", function(f, a)
    local s = K.of(f)
    if a.blur_shot then s.blur = a.blur_shot end
    if a.unseen_seconds > 0 then f.unseen = a.unseen_seconds * 60 s.unseen = true end
    if a.stalk_percent > 0 then s.stalk = {to = K.now + C.ranger_stalk_ticks, percent = a.stalk_percent} end
    -- Blur: more arrows with every blow of the Combo.
    if s.blur and a ~= s.blur and a.kind == 0 and not K.is_skill(a) then
        local n = K.total(f, "combo_shots")
        for i = 1, n do
            local d = K.turned(K.facing(f), math.floor(i / 2) * (i % 2 == 0 and 1 or -1) * math.pi / 4)
            K.tile(f, s.blur, K.ahead(f.pos, d, s.blur.projectile.spawn_distance), d, {child = true})
        end
    end
end)
K.on("tick", function(f)
    if f.sk and f.sk.unseen then
        f.unseen = math.max(0, (f.unseen or 0) - 2)
        if f.unseen == 0 then f.unseen, f.sk.unseen = nil, nil end
    end
end)
-- ---- gear: Hunter, Volley, Trapper
K.on("more", function(h)
    local f, t, n = h.src, h.target, 0
    if K.marked(t) then n += K.rule(f, "ranger_hunter_marked") end
    local ranged = K.rule(f, "ranger_volley_ranged")
    if ranged > 0 and K.school(f, h.a) == "dexterity" then n += ranged end
    for _, z in K.F.zones(f.place) do
        local v = K.rule(z.owner, "ranger_trapper_exposed")
        if v > 0 and K.zone_like(z.p) and K.F.hostile(z.owner, t) and K.touches(z, t) then n += v break end
    end
    return n
end)
K.on("shot", function(s)
    local f, p = s.owner, s.p
    local every = K.rule(f, "ranger_volley_third")
    if every <= 0 or s.child or not s.a.is_special or p.speed <= 0 or p.familiar then return end
    local k = K.of(f)
    k.volley = (k.volley or 0) + 1
    if k.volley % every ~= 0 then return end
    local d = s.dir or K.facing(f)
    K.tile(f, s.a, K.ahead(s.pos, K.turned(d, math.pi / 2), 24), d, {child = true, percent = K.rule(f, "ranger_volley_third", 2)})
end)
K.on("kill", function(t)
    local m, reach = K.marked(t), 0
    if not m then return end
    local by
    for _, c in K.F.all(t.place) do
        local back = K.up(c) and K.F.hostile(c, t) and K.rule(c, "ranger_hunter_pass") or 0
        if back > 0 then K.mana(c, back) reach, by = math.max(reach, K.rule(c, "ranger_hunter_pass", 2)), c end
    end
    if by then
        local o = K.nearest(by, t.pos, reach, t)
        if o then K.mark(by, o, m.percent, m.left, m.heal) end
    end
end)
return {}
