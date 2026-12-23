-- world: none
-- What capstones of every class share (combat_sim.gd): fans of shots, bursts, beats, chained and burning heals, zones left behind,
-- charges, held casts, leaps to a friend, shots that hunt and shots that come back off a wall.
local K = require("sk_kit")
local C = K.C
local F = K.F
local FAN = math.asin(C.shot_fan_sin_permille / 1000)

-- ---- heals: this is what F.cast_heal does from here on
local function mended(f, t, amount, a, percent, reached)
    if a.low_heal_bonus_percent > 0 and t.hp * 100 < t.max_hp * C.low_heal_health_percent then amount *= (100 + a.low_heal_bonus_percent) / 100 end
    F.heal(t, amount, f, {a = a})
    table.insert(reached, {K.at(t), amount})
end
local function field(f) return K.states(f, function(b) return b.heal_field end) end
function F.cast_heal(f, a, percent, who)
    local amount, reached = F.heal_of(f, a, a.heal) * (percent or 100) / 100, {}
    who = who and not who.dead and who or f
    if not (a.heal_others_only and who == f) then mended(f, who, amount, a, percent, reached) end
    local wave = field(f) and C.field_heal_px or a.heal_radius
    if wave > 0 then
        for _, t in K.allies(f, f.pos, wave, false) do if t ~= who then mended(f, t, amount, a, percent, reached) end end
        F.emit("heal_wave", f, f.pos, wave, a)
    elseif a.heal_chain > 0 then
        local linked, at, n = {[who] = true, [f] = who == f or nil}, who, amount
        for _ = 1, a.heal_chain do
            n = n * (100 - a.heal_chain_falloff) / 100
            local best
            for _, t in K.allies(f, at.pos, C.heal_chain_range_px, false) do if not linked[t] then best = t break end end
            if not best then break end
            linked[best] = true
            F.emit("arc", at.pos, best.pos, a)
            mended(f, best, n, a, percent, reached)
            at = best
        end
    end
    local burn = math.max(a.heal_burn_percent, K.sum("burn", f))
    if burn > 0 then
        for _, t in K.foes(f, f.pos, C.field_heal_px) do
            local most = 0
            for _, r in reached do if K.px(r[1], t.pos) <= C.heal_burn_radius_px then most = math.max(most, r[2]) end end
            if most > 0 and not F.untouchable(t) then
                K.bite(f, t, most * burn / 100, true)
                if a.heal_burn_status then K.status(f, t, a.heal_burn_status) end
            end
        end
    end
    return amount
end
do
    -- Under an Ascension the healing zones of its wearer reach the whole field.
    local near = F.heal_near
    function F.heal_near(src, pos, px, ...) return near(src, pos, field(src) and C.field_heal_px or px, ...) end
end

-- ---- where the movement goes
local function friend_near(f, px)
    return K.allies(f, f.pos, px, false)[1]
end
K.on("start", function(f, a, act)
    act.origin = K.at(f)
    if a.face_back then act.heading = {x = -act.dir.x, y = 0, z = -act.dir.z} end
    if a.leap_ally_px > 0 and a.move_distance > 0 then
        local t = friend_near(f, a.leap_ally_px)
        if t then act.heading, act.move_px = K.toward(f.pos, t.pos), math.min(a.move_distance, K.px(f.pos, t.pos)) end
    end
    if a.leap_ally then
        local t = friend_near(f, C.leap_ally_px)
        local px = t and K.px(f.pos, t.pos) - 20 or 0
        if px > 0 then act.heading, act.move_px = K.toward(f.pos, t.pos), px end
    end
    -- Out in the first half, back in the second.
    if a.charge_back and a.move_frames > 1 then act.move_px = (act.move_px or a.move_distance) * 2 end
    -- The first use of a Skill with charges opens a window for the others and sets no cooldown.
    if a.charges > 1 and act.slot and f.cd[act.slot] and f.cd[act.slot] == a.cooldown_ticks then
        local s = K.of(f)
        s.charges = s.charges or {}
        local c = s.charges[act.slot]
        if c and c.left > 0 then
            c.left -= 1
            if c.left > 0 then f.cd[act.slot] = nil else s.charges[act.slot] = nil end
        else
            s.charges[act.slot] = {left = a.charges - 1, to = K.now + C.charge_window_ticks, cd = math.max(1, a.cooldown_ticks - C.charge_window_ticks)}
            f.cd[act.slot] = nil
        end
    end
end)
K.on("tick", function(f)
    local s = f.sk
    if not s then return end
    for slot, c in s.charges or {} do
        if K.now >= c.to then f.cd[slot], f.cd_long[slot] = c.cd, c.cd s.charges[slot] = nil end
    end
    local p = s.pulse
    if p then
        if f.dead then s.pulse = nil return end
        if K.now < p.at then return end
        local a = p.a
        p.left -= 1
        p.at += math.max(2, a.pulse_interval)
        if a.heal > 0 then F.cast_heal(f, a, a.pulse_percent, p.who) end
        if K.number(f, a) > 0 and a.area_radius > 0 then K.burst(f, a, f.pos, a.area_radius, a.pulse_percent) end
        if p.left <= 0 then s.pulse = nil end
    end
end)
K.on("during", function(f, a, act, lo, hi)
    if a.charge_back and not act.turned and act.heading and act.t >= a.move_start + a.move_frames / 2 then
        act.turned, act.heading = true, {x = -act.heading.x, y = 0, z = -act.heading.z}
    end
    if a.sweep_ticks <= 0 or act.t <= a.startup then return end
    -- A beam that sweeps: one eighth toward the stick a step, and it burns on through its recovery.
    if f.stick and math.floor(hi / a.sweep_ticks) > math.floor((lo - 1) / a.sweep_ticks) then
        local want = math.atan2(f.stick.z, f.stick.x)
        local d = (want - f.yaw + math.pi) % (2 * math.pi) - math.pi
        if math.abs(d) > 0.02 then F.turn(f, K.turned(K.facing(f), math.clamp(d, -math.pi / 4, math.pi / 4))) end
    end
    local from = a.startup + a.active
    if a.trail_interval > 0 and a.trail_action then
        for t = math.max(lo, from), math.min(hi, from + a.recovery - 1) do
            if (t - a.startup) % a.trail_interval == 0 then K.tile(f, a.trail_action, f.pos, act.dir) end
        end
    end
end)

-- ---- a held Skill waits at the end of its wind-up
K.on("hold", function(f, a, act, n)
    if a.hold_ticks <= 0 or act.fired or act.t + n < a.startup or not f.down[act.slot] or (act.charged or 0) >= a.hold_ticks then return false end
    act.charged = math.min(a.hold_ticks, (act.charged or 0) + n)
    K.each("hover", f, a, act)
    return true
end)

-- ---- zones
local function leave(f, a, act, pos)
    local tile = a.after_zone
    local p = tile.projectile
    pos = pos or K.at(f)
    if tile.damage > 0 or tile.damage_percent > 0 then
        if a.move_distance ~= 0 and not a.after_zone_at_end then pos = act.origin or pos end
        pos = K.ahead(pos, act.dir, p.spawn_distance)
    end
    K.tile(f, tile, K.ahead(pos, act.dir, a.mnk_ahead_px), act.dir)
end
local function line(f, a, act)
    for k = 1, a.line_zone_count do K.tile(f, a.line_zone, K.ahead(f.pos, act.dir, a.line_zone_spacing * k), act.dir) end
end
K.on("active", function(f, a, act)
    if a.self_buff and a.buff_radius > 0 then
        for _, t in K.allies(f, f.pos, a.buff_radius, false) do F.buff(t, a.buff_ally or a.ally_buff or a.self_buff, f, {kind = "buff"}) end
    end
    if a.area_ally_buff then
        for _, t in K.allies(f, f.pos, F.area_of(f, a) * 40 + 25, true) do F.buff(t, a.area_ally_buff, f, {kind = "status"}) end
    end
    if a.pulses > 0 then K.of(f).pulse = {left = a.pulses, at = K.now + math.max(2, a.pulse_interval), a = a, who = act.heal_target} end
    if a.after_zone and a.after_zone.projectile and not a.trap_at_end and not a.after_zone_at_end then leave(f, a, act) end
    if a.line_zone and not a.projectile then line(f, a, act) end
end)
K.on("landed", function(f, a, act)
    if a.land_burst_percent > 0 then
        K.quiet(F.blast, f, f.pos, C.land_burst_radius_px, a, {damage = K.base(f, a) * a.land_burst_percent / 100, no_chain = true, push = C.land_burst_push_px})
    end
    if a.after_zone and a.after_zone.projectile and a.after_zone_at_end then leave(f, a, act) end
    -- Umbral Step with a trade: the Shade stands where its master was.
    if a.asn_swap and act.origin then
        for _, s in K.beasts(f, true) do
            if K.px(s.pos, f.pos) < 2 then s.pos.x, s.pos.z = act.origin.x, act.origin.z break end
        end
    end
end)
K.on("shot_end", function(s, why)
    local a, f = s.a, s.owner
    if not K.up(f) then return end
    if why ~= "wall" and why ~= "stopped" and a.trap_at_end and a.after_zone and a.after_zone ~= a then K.tile(f, a.after_zone, s.pos, s.dir) end
    if a.expire_burst_percent > 0 and why ~= "stopped" then
        K.quiet(F.blast, f, s.pos, a.end_burst_radius > 0 and a.end_burst_radius or s.radius, a, {damage = s.damage * a.expire_burst_percent / 100, no_chain = true, status = a.expire_status})
    end
end)

-- ---- more shots than one
local function copy(f, a, s, pos, dir, percent, act)
    return F.shot(f, a, s.p, pos, dir, {child = true, act = act, damage = s.damage * percent / 100, ticks = s.left})
end
local function extra(f, a, s, act)
    local n, percent = act.shots or a.shots, act.shot_percent or a.shot_percent
    if n < 2 then return end
    if a.shot_ring then
        for k = 1, n - 1 do copy(f, a, s, s.pos, K.turned(s.dir, k * 2 * math.pi / n), percent, act) end
    elseif a.shot_fan then
        for k = 1, n - 1 do copy(f, a, s, s.pos, K.turned(s.dir, math.ceil(k / 2) * (k % 2 == 1 and 1 or -1) * FAN), percent, act) end
    else
        local ground = F.ground_cast(a)
        local reach = ground and s.p.spawn_distance or s.p.speed * s.p.lifetime / 60 + s.p.radius
        local taken, shots = {}, 0
        -- The first shot already goes for the one it lies on, or flies at.
        local best, most = nil, ground and -40 or 0.97
        for _, t in K.foes(f, f.pos, reach + 25) do
            local d = K.toward(s.pos, t.pos)
            local fit = ground and -K.px(s.pos, t.pos) or d and d.x * s.dir.x + d.z * s.dir.z or 1
            if fit >= most then best, most = t, fit end
        end
        if best then taken[best] = true end
        for _, t in K.foes(f, f.pos, reach + 25) do
            if shots < n - 1 and not taken[t] and F.line_clear(f.place, f.pos, t.pos) then
                shots += 1
                copy(f, a, s, ground and K.at(t) or s.pos, not ground and K.toward(s.pos, t.pos) or s.dir, percent, act)
            end
        end
        if shots == 0 then return end
    end
    s.damage *= percent / 100
end
K.on("loosed", function(f, a, out, act)
    if not act then return end
    local s = out[1]
    if act.charged and a.hold_ticks > 0 then for _, q in out do q.damage *= 1 + a.hold_percent * act.charged / a.hold_ticks / 100 end end
    if a.rerun_replay and s and f.sk.herd then s.pos.x, s.pos.z = f.sk.herd.x, f.sk.herd.z elseif a.rerun_mark and s then K.of(f).herd = {x = s.pos.x, y = s.pos.y, z = s.pos.z} end
    if s and s.p.motion == 0 and s.p.rain_count == 0 and a.flank_px <= 0 then extra(f, a, s, act) end
    if a.line_zone then line(f, a, act) end
end)

-- ---- shots with a mind of their own
local function nth(place, px)
    return function(s)
        local list = K.foes(s.owner, place(s), px)
        return #list > 0 and list[s.slot % #list + 1] or nil
    end
end
K.on("shot", function(s)
    local p = s.p
    if p.hunt_spread then s.steer = nth(function(x) return x.pos end, p.seek_range)
    elseif p.sch_jury then s.steer = nth(function(x) return x.owner.pos end, p.seek_range)
    elseif p.asn_prey then
        s.steer = function(x)
            for _, t in K.foes(x.owner, x.pos, p.seek_range) do if K.afflicted(t) then return t end end
            return nil
        end
    end
end)
F.on("shot_wall", function(s)
    if s.a.wall_bounce <= 0 or s.p.motion ~= 0 then return false end
    s.bounces = s.bounces or s.a.wall_bounce
    if s.bounces <= 0 then return false end
    s.bounces -= 1
    local d, best, room = s.dir, nil, 0
    for _, e in {{x = -d.x, y = 0, z = d.z}, {x = d.x, y = 0, z = -d.z}, {x = -d.x, y = 0, z = -d.z}} do
        local far = F.sight(s.place, s.pos, e, 1)
        if far > room + 0.1 then best, room = e, far end
    end
    if not best then return false end
    table.clear(s.struck) table.clear(s.ignored) table.clear(s.evaded)
    s.left += s.p.lifetime / 2
    F.turn_shot(s, best)
    return true
end)
-- Friends that a flying shot touches are healed, once each.
local function mend(s)
    if s.a.ally_heal_percent <= 0 or s.damage <= 0 or s.p.burst_radius > 0 then return end
    s.mended = s.mended or {}
    for _, t in K.allies(s.owner, s.pos, s.radius + 25, false) do
        if not s.mended[t] then s.mended[t] = true F.heal(t, s.damage * s.a.ally_heal_percent / 100, s.owner, {a = s.a}) end
    end
end
K.on("shot", mend)
K.on("shot_end", mend)
K.on("zones", function(place, zones) for _, s in zones do if s.left > 0 then mend(s) end end end)
-- A hit on someone already under the Skill's status goes on to those close by.
K.on("hit", function(h)
    local a = h.a
    if a.status_burst_percent > 0 and K.echo == 0 and a.hit_status and h.had[a.hit_status.id] then
        F.blast(h.src, h.target.pos, C.status_burst_radius_px, a, {percent = a.status_burst_percent, no_chain = true, skip = h.target})
    end
end)
return {}
