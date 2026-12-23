-- world: none
-- The Scholar's capstones (scholar_rules.gd): blows that mend, verses, the open book, spirits that rise, judgments.
local K = require("sk_kit")
local C = K.C

-- ---- a second part that heals instead of hurting
local function near_ally(f, pos)
    local best, d
    for _, t in K.allies(f, f.pos, C.sch_mend_range_px, false) do
        local x = K.px(t.pos, pos)
        if not best or x < d then best, d = t, x end
    end
    return best or f
end
local WHO = {
    [0] = function(f, t) return {near_ally(f, t.pos)} end,
    [1] = function(f) return {f} end,
    [2] = function(f) return {K.worst(f, C.sch_mend_range_px, true) or f} end,
    [3] = function(f) return K.allies(f, f.pos, C.sch_mend_range_px, true) end,
    [4] = function(f, t) return K.allies(f, t.pos, C.sch_mend_radius_px, true) end,
}
K.on("hit", function(h)
    local f, t, a = h.src, h.target, h.a
    if not K.up(f) then return end
    local judged = K.total(t, "sch_mend_on_hit_percent")
    if judged > 0 then K.heal(f, f, h.damage * judged / 100) end
    if a.sch_mend_hit_percent > 0 then K.heal(f, near_ally(f, t.pos), h.damage * a.sch_mend_hit_percent / 100) end
    local part = a.part2
    if part and part.sch_mends then
        local n = K.number(f, part)
        for _, o in (WHO[part.sch_mend_who] or WHO[1])(f, t) do K.heal(f, o, n) end
    end
end)
K.on("more", function(h)
    local t, a = h.target, h.a
    return a.sch_weak_percent > 0 and t.hp * 100 < t.max_hp * C.sch_weak_health_percent and a.sch_weak_percent or 0
end)
-- Gagged: no Special and no Super starts.
K.on("forbid", function(f, a) return K.is_skill(a) and K.states(f, function(b) return b.sch_no_skills end) end)

-- ---- the book: Specials said a second time, the other way round
local function hymn(a)
    if a.required_class ~= 2 and a.required_class ~= 3 then return a end
    local s = K.B.live("specials/fireball")
    local h = setmetatable(table.clone(a), getmetatable(a) or getmetatable(s))
    h.required_class = a.required_class == 2 and 3 or 2
    h.requires_intelligence, h.requires_spirit = a.requires_spirit, a.requires_intelligence
    return h
end
K.on("start", function(f, a, act)
    local s = K.of(f)
    if a.sch_book > 0 then
        s.book = {to = K.now + a.sch_book_seconds * 60, left = a.sch_book, burn = a.sch_book_burn_percent}
        -- Unwritten: the wounds of the last seconds never happened.
        if a.sch_unwritten then
            for _, t in K.allies(f, f.pos, C.sch_mend_range_px, true) do
                local log = t.sk and t.sk.log
                if log then K.heal(f, t, log.now + log.before) t.sk.log = nil end
            end
        end
    elseif a.is_special and not K.is_super(a) and not act.hymn and s.book and s.book.to > K.now and s.book.left > 0 then
        s.book.left -= 1
        s.again = a
    end
    if a.sch_verses > 0 then
        s.verse = {left = a.sch_verses, n = 0, at = K.now + a.startup + a.sch_verse_ticks, a = a}
    end
end)
K.on("hurt", function(t, n)
    if not t.player and not t.sheet then return end
    local s = K.of(t)
    local log = s.log
    if not log or K.now - log.at > 300 then log = {at = K.now, now = 0, before = log and K.now - log.at < 600 and log.now or 0} s.log = log end
    log.now += n
end)
K.on("burn", function(f)
    local b = f.sk and f.sk.book
    return b and b.to > K.now and b.burn or 0
end)

-- ---- verses: the hymn goes on, wider each time
local function sing(f, a, pos, px, percent)
    if a.heal > 0 then K.heal_area(f, pos, px, K.heal_number(f, a, a.heal) * percent / 100, true) end
    if K.number(f, a) > 0 and not a.no_hitbox then K.area(f, a, pos, px, percent) else K.show(f, a, pos, px) end
end
K.on("tick", function(f)
    local s = f.sk
    if not s then return end
    if s.again and not f.act and K.up(f) then
        local a = s.again
        s.again = nil
        K.F.start(f, hymn(a), {free = true, hymn = true, dir = K.facing(f)})
        if f.act then f.act.hymn = true end
    end
    local v = s.verse
    if v and K.now >= v.at then
        if v.left <= 0 or f.dead then s.verse = nil return end
        v.left -= 1
        v.n += 1
        v.at = K.now + math.max(2, v.a.sch_verse_ticks)
        local px = v.a.area_radius + v.a.sch_verse_grow * v.n
        sing(f, v.a, f.pos, px, v.a.sch_verse_percent)
        if v.a.sch_canon_percent > 0 then for _, z in K.beasts(f) do sing(f, v.a, z.pos, px, v.a.sch_canon_percent) end end
    end
end)

-- ---- what shots leave behind, and the spirits of the fallen
K.on("zones", function(place, zones)
    for _, z in zones do
        local a = z.a
        if a.sch_trail_every > 0 and a.trail_action and z.left > 0 and K.up(z.owner) then
            z.trail_at = z.trail_at or K.now + a.sch_trail_every
            if K.now >= z.trail_at then
                z.trail_at += a.sch_trail_every
                K.tile(z.owner, a.trail_action, z.pos)
            end
        end
    end
end)
K.on("kill", function(t)
    for _, z in K.F.zones(t.place) do
        if z.a.sch_rise and z.a.line_tile and K.up(z.owner) and K.F.hostile(z.owner, t) and K.touches(z, t) then
            K.tile(z.owner, z.a.line_tile, t.pos)
            return
        end
    end
end)
-- Vigil Light fires again with every beat of its channel.
K.on("pulse", function(f, a)
    if a.sch_refire and a.projectile and a.projectile.motion == 0 then
        K.tile(f, a, K.ahead(f.pos, K.facing(f), a.projectile.spawn_distance))
    end
end)

-- ---- gear: Glyphs expose, Vigil mends on, the Choir burns
K.on("more", function(h)
    if not K.spell(h.a) then return 0 end
    local best = 0
    for _, z in K.F.zones(h.src.place) do
        local v = K.rule(z.owner, "scholar_glyph_more")
        if v > best and K.zone_like(z.p) and K.friend(z.owner, h.src) and K.F.hostile(z.owner, h.target) and K.touches(z, h.target) then best = v end
    end
    return best + K.rule(h.src, "scholar_spell_damage")
end)
K.on("healed", function(src, t, n)
    local percent = K.rule(src, "scholar_mend_trail")
    if percent <= 0 or n <= 0 then return end
    local s, seconds = K.of(t), math.max(1, K.rule(src, "scholar_mend_trail", 2))
    local each = n * percent / 100 / seconds
    if s.mend and not s.mend.dead and s.mend.to > K.now and s.mend.each > each then return end
    if s.mend then s.mend.dead = true end
    -- Straight onto the Health: a mending trail must not start another.
    s.mend = K.job(seconds * 60, 60, function() if not K.up(t) then return true end t.hp = math.min(t.max_hp, t.hp + each) return false end)
    s.mend.each = each
end)
K.on("zone_heal", function(z)
    local f = z.owner
    local percent = K.rule(f, "scholar_familiar_burn")
    if percent <= 0 or not z.p.familiar or z.p.heal_pulse <= 0 then return end
    local t = K.nearest(f, z.pos, C.sch_mend_range_px)
    if t then K.bite(f, t, K.heal_number(f, z.a, z.p.heal_pulse) * percent / 100, true) end
end)
return {}
