-- world: none
-- The Monk's capstones (monk_rules.gd): the windows (Offering, Smoke, Toll, Crescent, the Field of Life), wheel, tide, bell, gate.
local K = require("sk_kit")
local C = K.C
local OFFERING, SMOKE, TOLL, CRESCENT, FIELD = 1, 2, 3, 4, 5

local function open(f)
    local w = f.sk and f.sk.window
    return w and w.to > K.now and w or nil
end
local function ring(f, a, px, percent, mark)
    K.show(f, a, f.pos, px)
    local n = K.number(f, a) * percent / 100
    for _, o in K.foes(f, f.pos, px) do
        K.bite(f, o, n, true)
        if mark and a.mark_percent > 0 then K.mark(f, o, a.mark_percent, a.mark_frames, a.mark_heal_percent) end
    end
    if not mark and a.heal > 0 then K.heal_area(f, f.pos, math.max(a.heal_radius, a.area_radius), K.heal_number(f, a, a.heal), true) end
end
K.on("start", function(f, a)
    local w = open(f)
    if a.mnk_window_mode > 0 and a.mnk_window_seconds > 0 then
        w = {mode = a.mnk_window_mode, to = K.now + a.mnk_window_seconds * 60, amount = a.mnk_window_amount, a = a, feed = 0}
        K.of(f).window = w
        if a.mnk_nirvana then
            local function close()
                if K.of(f).window ~= w or f.dead then return end
                -- The window grew while it was fed: look again when it really ends.
                if w.to > K.now + 2 then K.later(w.to - K.now, close) return end
                K.show(f, a, f.pos, C.mnk_inside_px)
                for _, t in K.allies(f, f.pos, C.field_heal_px, true) do K.heal(f, t, t.max_hp) end
            end
            K.later(a.mnk_window_seconds * 60, close)
        end
    elseif w and w.mode == CRESCENT and a.kind == 2 then ring(f, w.a, C.mnk_crescent_px, C.mnk_crescent_percent, true) end
end)
K.on("marked", function(f)
    local w = open(f)
    if w and w.mode == TOLL and K.echo == 0 then K.quiet(ring, f, w.a, C.mnk_toll_ring_px, 100, false) end
end)

local function inside(o, w, t) return K.px(o.pos, t.pos) <= C.mnk_inside_px + w.feed * C.mnk_feed_px end
local function bell(f, a)
    local s = K.of(f)
    if a.mnk_bell_px > 0 or (s.bell or 0) > K.now then return end
    for _, z in K.shots(f) do
        if z.a.mnk_bell_px > 0 then
            s.bell = K.now + C.mnk_bell_cooldown_ticks
            K.show(f, z.a, z.pos, z.p.radius)
            for _, o in K.foes(f, z.pos, z.p.radius + 25) do K.push(f, o, K.toward(z.pos, o.pos) or K.facing(f), z.a.mnk_bell_px, 10) end
            return
        end
    end
end
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if K.echo > 0 then return end
    -- Karma: what an enemy inside the field deals comes back to it.
    for _, o in K.F.all(f.place) do
        local w = open(o)
        if w and w.mode == FIELD and w.a.mnk_karma > 0 and K.foe(o, f) and inside(o, w, f) then K.bite(o, f, h.damage * w.a.mnk_karma / 100) end
    end
    if not K.up(f) then return end
    local m = K.marked(t)
    if a.mnk_rain > 0 and m then K.heal_area(f, f.pos, C.field_heal_px, K.heal_number(f, a, a.mnk_rain), true) end
    bell(f, a)
    if a.mnk_twice_marked and m then K.bite(f, t, h.damage) end
    local w = open(f)
    if w and w.mode == OFFERING and K.under(t, "burning") then K.heal(f, f, w.amount)
    elseif w and w.mode == SMOKE then K.heal_area(f, f.pos, C.mnk_smoke_px, w.amount, true) end
end)

K.on("save", function(t)
    for _, o in K.F.all(t.place) do
        local w = open(o)
        if w and w.mode == FIELD and w.a.mnk_rebirth and not w.reborn and K.friend(o, t) and not K.boss(t) and inside(o, w, t) then
            w.reborn = true
            return C.mnk_rebirth_percent
        end
    end
    return nil
end)
K.on("kill", function(t)
    for _, z in K.F.zones(t.place) do
        if z.a.mnk_gate > 0 and K.F.hostile(z.owner, t) and K.touches(z, t) then
            for _, o in K.foes(z.owner, t.pos, C.mnk_gate_px) do if o ~= t then K.mark(z.owner, o, 10, 300, z.a.mnk_gate) end end
        end
    end
    for _, o in K.F.all(t.place) do
        local w = open(o)
        if w and w.mode == FIELD and K.F.hostile(o, t) and inside(o, w, t) then
            w.feed += 1
            w.to += C.mnk_feed_ticks
            for _, z in K.shots(o) do if z.a == w.a and z.left then z.left += C.mnk_feed_ticks end end
        end
    end
end)

-- The wheel: from one Marked enemy to the next.
local function wheel(f, a)
    local seen = {}
    for _ = 1, a.mnk_wheel do
        local t, m
        for _, o in K.foes(f, f.pos, C.mnk_wheel_range_px) do
            local k = K.marked(o)
            if not seen[o] and k and (k.heal or 0) > 0 then t, m = o, k break end
        end
        if not t then return end
        seen[t] = true
        K.beside(f, t, 0)
        local n = K.number(f, a) * C.mnk_wheel_percent / 100
        K.bite(f, t, n, true)
        K.heal(f, f, n * m.heal / 100 * (100 + K.rule(f, "monk_life_more")) / 100)
    end
end
K.on("active", function(f, a, act)
    if a.mnk_ally_pull then
        local t = K.allies(f, f.pos, C.mnk_tether_px, false)[1]
        if t then
            K.go(t, K.ahead(f.pos, K.facing(f), 60))
            K.heal(f, t, K.heal_number(f, a, math.max(a.heal, 10)))
        end
    end
    if a.mnk_step then act.step = true end
end)
-- Thunder Step: the user rises where the Skill's zone lands.
K.on("shot", function(s)
    local act = s.owner.act
    if act and act.a.mnk_step and s.a == act.a and not act.stepped then act.stepped = true K.go(s.owner, s.pos) end
end)
K.on("landed", function(f, a) if a.mnk_wheel > 0 then K.quiet(wheel, f, a) end end)
-- The tide carries enemies to its middle, or to the nearest one with the Mark of Life. Never a boss.
K.on("zones", function(place, zones)
    for _, z in zones do
        if z.a.mnk_tide_px > 0 and z.left > 0 then
            for _, t in K.foes(z.owner, z.pos, z.p.radius + 25) do
                if not K.boss(t) then
                    local goal = z.pos
                    if z.a.mnk_tide_mark then
                        for _, o in K.foes(z.owner, t.pos, 1000) do
                            local m = o ~= t and K.marked(o)
                            if m and (m.heal or 0) > 0 then goal = o.pos break end
                        end
                    end
                    local d = K.toward(t.pos, goal)
                    if d and K.px(t.pos, goal) > C.mnk_tide_stop_px then K.go(t, K.ahead(t.pos, d, z.a.mnk_tide_px * 2)) end
                end
            end
        end
    end
end)

K.on("more", function(h)
    local f, n = h.src, K.rule(h.src, "monk_wheel_lines")
    if K.marked(h.target) then n += K.rule(f, "monk_marked_more") + K.total(f, "mnk_marked_more_percent") end
    return n
end)
K.on("hit", function(h)
    local f, t = h.src, h.target
    local need = K.rule(f, "monk_arc_mana")
    if need > 0 and f.act and not h.shot then
        local arc = f.act.arc or {n = 0}
        f.act.arc = arc
        if not arc[t] and arc.n < need then
            arc[t] = true
            arc.n += 1
            if arc.n == need then K.mana(f, K.rule(f, "monk_arc_mana", 2)) end
        end
    end
    local life, m = K.rule(f, "monk_life_more"), K.marked(t)
    if life > 0 and m and (m.heal or 0) > 0 then K.heal(f, f, h.damage * m.heal / 100 * life / 100) end
end)
K.on("mend", function(src) return K.rule(src, "monk_wheel_lines") end)
K.on("healed", function(src, t, n)
    local percent = K.rule(src, "monk_heal_ward")
    if percent > 0 and n > 0 then
        local s = K.of(t)
        if not s.ward or s.ward.to <= K.now or percent >= s.ward.percent then s.ward = {to = K.now + K.rule(src, "monk_heal_ward", 2) * 60, percent = percent} end
    end
end)
K.on("taken", function(h)
    local w = h.target.sk and h.target.sk.ward
    return w and w.to > K.now and 1 - w.percent / 100 or 1
end)
return {}
