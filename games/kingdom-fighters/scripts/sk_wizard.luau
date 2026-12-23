-- world: none
-- The Wizard's capstones (combat_sim.gd, "Wizard capstones"): bursts, leaping lightning, twin and forked shots, hail, images, carried spells.
local K = require("sk_kit")
local C = K.C
local F = K.F

-- A decoy: the monsters go on fighting the image while the Wizard is gone from their minds.
K.on("start", function(f, a)
    if a.mirror_ticks > 0 then
        f.unseen = math.max(f.unseen or 0, a.mirror_ticks)
        K.of(f).unseen = true
        K.show(f, a, f.pos, 40)
    end
    if a.start_burst_percent > 0 then K.burst(f, a, f.pos, C.land_burst_radius_px, a.start_burst_percent) end
end)
K.on("landed", function(f, a)
    if a.companion and a.companion_at_end then K.tile(f, a.companion, f.pos) end
    if a.ring_px > 0 then K.ring(f, f.pos, a.ring_px, a.ring_seconds) end
end)

-- Lightning goes on to others, weaker each time.
K.on("hit", function(h)
    local f, a = h.src, h.a
    if a.chain_jump <= 0 or K.echo > 0 then return end
    local met, from, percent = {[h.target] = true}, h.target.pos, 100
    for _ = 1, a.chain_jump do
        local t = K.nearest(f, from, C.chain_jump_px + 25, met)
        if not t then return end
        met[t] = true
        percent = percent * (100 - a.chain_falloff) / 100
        K.strike(f, t, a, percent, {from = from})
        F.emit("arc", from, t.pos, a)
        from = t.pos
    end
end)
-- A beam that splits off its target to both sides.
K.on("hit", function(h)
    local s, a = h.shot, h.a
    if not s or a.split_percent <= 0 or s.child or K.echo > 0 then return end
    for way = -1, 1, 2 do
        local q = F.shot(h.src, a, s.p, h.target.pos, K.turned(s.dir, way * math.pi / 6), {child = true, damage = s.damage * a.split_percent / 100, hits = 1})
        q.ignored[h.target] = true
    end
end)

local function beside(f, s, px, percent)
    local side = K.turned(s.dir, math.pi / 2)
    return F.shot(f, s.a, s.p, K.ahead(s.pos, side, px), s.dir, {child = true, act = s.act, damage = s.damage * percent / 100})
end
K.on("loosed", function(f, a, out, act)
    if not act then return end
    local s, k = out[1], K.of(f)
    if a.companion and not a.companion_at_end and a.asn_where == 0 then K.tile(f, a.companion, s and s.pos or f.pos) end
    if not s or s.p.motion ~= 0 then return end
    if a.twin_px > 0 then beside(f, s, a.twin_px, a.twin_percent) end
    -- Each familiar says the carried spell again from where it flies.
    if k.carry and k.carry > K.now and a.is_special and not K.is_super(a) and a.carry_ticks == 0 then
        k.carry = nil
        for _, z in K.beasts(f) do
            if z.a ~= a then F.shot(f, a, s.p, z.pos, s.dir, {child = true, damage = s.damage / 2}) end
        end
    end
end)

local function burns(a)
    local b = a.hit_status or a.trail_action and a.trail_action.hit_status
    return b and b.id == "burning"
end
K.on("active", function(f, a)
    if a.carry_ticks > 0 then K.of(f).carry = K.now + a.carry_ticks end
    if a.is_special and burns(a) then
        for _, z in K.shots(f) do
            if z.p.relightable then z.left, z.hits, z.cool = z.life, z.p.max_hits, 0 table.clear(z.struck) end
        end
    end
end)
K.on("zones", function(place, zones)
    for _, z in zones do
        local a = z.a
        if a.hail_percent > 0 and z.left > 0 then
            z.hail = z.hail or z.age + a.hail_interval
            if z.age >= z.hail then
                z.hail += math.max(2, a.hail_interval)
                local inside = {}
                for _, t in K.foes(z.owner, z.pos, z.radius + 60) do if K.touches(z, t) then table.insert(inside, t) end end
                if #inside > 0 then K.burst(z.owner, a, inside[math.random(#inside)].pos, a.hail_radius, a.hail_percent, z.damage) end
            end
        end
    end
end)

-- ---- gear: Fire, Frost force, Summoner
K.on("more", function(h) return K.school(h.src, h.a) == "intelligence" and K.rule(h.src, "wizard_fire_spell") or 0 end)
K.on("hit", function(h)
    local f, t = h.src, h.target
    local percent = K.rule(f, "wizard_frost_barrier")
    if percent <= 0 or not (K.held(t) or K.under(t, "slowed")) then return end
    local s = K.of(f)
    if (s.frost_rest or 0) > K.now then return end
    s.frost_rest = K.now + K.rule(f, "wizard_frost_barrier", 2) * 60
    K.barrier(f, f.max_hp * percent / 100)
end)
K.on("kill", function(t, f, a, had)
    if not had or not had.burning then return end
    local reach, by = 0, nil
    for _, c in F.all(t.place) do
        if K.up(c) and F.hostile(c, t) then
            local n = K.rule(c, "wizard_fire_spread")
            if n > reach then reach, by = n, c end
        end
    end
    if by then for _, e in K.foes(by, t.pos, reach) do if e ~= t then K.named(by, e, "burning") end end end
end)
K.on("add", function(f)
    local n = K.rule(f, "wizard_summoner_extra")
    F.mod(f, "bonus_familiars", "summoner", n > 0 and n or nil)
end)
return {}
