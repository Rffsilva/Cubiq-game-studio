-- world: none
-- The Cleric's capstones (cleric_rules.gd): hovering, rising, carrying, the angel, second life, the verdict, the wall of light.
local K = require("sk_kit")
local C = K.C

-- Hover: a held Skill flies its user where the stick points, mending and lighting the ground below.
K.on("hover", function(f, a, act)
    if not a.clr_hover then return end
    local dir = K.stick(f)
    if dir then K.go(f, K.ahead(f.pos, dir, C.clr_hover_px * 2)) end
    act.hover = (act.hover or 0) + 2
    if act.hover % C.clr_hover_every ~= 0 then return end
    if a.clr_hover_heal > 0 then K.heal_area(f, f.pos, C.clr_hover_mend_px, K.heal_number(f, a, a.clr_hover_heal), false) end
    K.tile(f, a.trail_action, f.pos)
end)

local function rise(f, a)
    for _, t in K.F.all(f.place) do
        if t ~= f and t.dead and t.player and not K.F.hostile(f, t) and K.px(f.pos, t.pos) <= a.clr_rise_px and K.F.revive then
            K.F.revive(t, a.clr_rise_percent, C.revive_grace_ticks, f)
        end
    end
end
local function carry(f, a)
    local t = K.worst(f, C.clr_ally_range_px, false)
    if not t then return end
    K.go(t, K.ahead(f.pos, K.facing(f), 40))
    K.heal(f, t, K.heal_number(f, a, a.heal) * a.clr_carry_percent / 100)
    if a.clr_carry_buff then K.status(f, t, a.clr_carry_buff) end
end
K.on("active", function(f, a)
    if a.clr_rise_percent > 0 then rise(f, a) end
    if a.clr_carry_percent > 0 then carry(f, a) end
    if a.clr_angel_buff then K.status(f, K.worst(f, C.clr_ally_range_px, true) or f, a.clr_angel_buff) end
    if a.clr_life_seconds > 0 then K.of(f).life = K.now + a.clr_life_seconds * 60 end
    if a.clr_gift then
        f.hp = math.min(f.hp, 1)
        for _, t in K.allies(f, f.pos, C.field_heal_px, false) do
            K.heal(f, t, t.max_hp)
            K.gauge(t, C.clr_gift_super_milli / 1000)
        end
    end
end)
-- The verdict weighs how hurt the whole party is.
K.on("more", function(h)
    local a = h.a
    if a.clr_verdict_percent <= 0 then return 0 end
    local most, now = 0, 0
    for _, x in K.F.all(h.src.place) do
        if K.friend(h.src, x) then most += x.max_hp now += math.clamp(x.hp, 0, x.max_hp) end
    end
    return most > 0 and a.clr_verdict_percent * (most - now) / most or 0
end)
K.on("save", function(t)
    for _, c in K.F.all(t.place) do
        local s = c.sk
        if s and s.life and s.life > K.now and K.friend(c, t) then
            s.life = nil
            return C.clr_life_health_percent
        end
    end
    return nil
end)
K.on("kill", function(t)
    local share = K.total(t, "clr_absolve_percent")
    if share > 0 then
        for _, x in K.F.all(t.place) do
            if K.foe(t, x) then K.heal(x, x, x.max_hp * share / 100) end
        end
    end
end)
-- A wall of light stops the shots of the other side.
K.on("zones", function(place, zones)
    local walls
    for _, s in zones do if s.a.clr_shot_wall and s.left > 0 then walls = walls or {} table.insert(walls, s) end end
    for _, w in walls or {} do
        for _, q in zones do
            if q.p.speed > 0 and q.left > 0 and not q.a.clr_shot_wall and K.F.hostile(w.owner, q.owner)
                and K.px(q.pos, w.pos) <= w.p.radius + q.p.radius then K.F.end_shot(q, "stopped") end
        end
    end
end)
return {}
