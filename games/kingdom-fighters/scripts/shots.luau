-- world: none
-- Everything that leaves its caster: bolts, orbiting blades, hunting familiars, lying zones, bombs, rains, boomerangs, rolling stones;
-- and what stands in the way of a fight for a while: rubble, walls, painted warnings.
local U = require("units")
local floor, min, max, sqrt, abs, cos, sin = math.floor, math.min, math.max, math.sqrt, math.abs, math.cos, math.sin
local M, TAU, random = U.PX, math.pi * 2, math.random
local GROUND_CAST, LINGER, STEPS, MOST = 60, 5, 64, 120

return function(F)
    local C, emit, ref = F.C, F.emit, F.ref
    local shots, walls, marks, serial = {}, {}, {}, 0
    local NONE = {}
    function F.zones(place) return shots[place] or NONE end
    local function facing(x, z) local n = sqrt(x * x + z * z) if n < 1e-4 then return {x = 1, y = 0, z = 0} end return {x = x / n, y = 0, z = z / n} end
    local function turned(d, a) local c, s = cos(a), sin(a) return {x = d.x * c - d.z * s, y = 0, z = d.x * s + d.z * c} end
    F.facing, F.turned = facing, turned

    -- ---- walls that a fight puts up
    -- A line of stone from a to b (rubble: a = b). Gives a handle; F.unwall takes it down early.
    function F.wall(place, a, b, thick, ticks, opts)
        local w = {place = place, a = {x = a.x, y = a.y or 0, z = a.z}, b = {x = b.x, y = b.y or 0, z = b.z}, half = thick * M / 2, left = ticks, blocks = {}, kind = opts and opts.kind or "wall", owner = opts and opts.owner}
        -- Boxes keep players out; everything else asks F.blocked.
        local far = U.dist(a, b)
        local n = max(1, math.ceil(far / max(0.4, w.half * 2)))
        for i = 0, n - 1 do
            local t = n == 1 and 0.5 or i / (n - 1)
            table.insert(w.blocks, game.spawn{kind = "platform", pos = {x = U.lerp(a.x, b.x, t), y = w.a.y, z = U.lerp(a.z, b.z, t)}, size = {w.half * 2, 1.6, w.half * 2}, props = {fight_wall = true}})
        end
        walls[place] = walls[place] or {}
        table.insert(walls[place], w)
        emit("wall", w)
        return w
    end
    function F.unwall(w, why)
        local list = walls[w.place]
        local i = list and table.find(list, w)
        if not i then return end
        table.remove(list, i)
        for _, id in w.blocks do if game.entity(id) then game.remove(id) end end
        emit("wall_end", w, why)
    end
    function F.walls(place) return walls[place] or NONE end
    local function near_wall(w, x, z, r)
        local ax, az, bx, bz = w.a.x, w.a.z, w.b.x - w.a.x, w.b.z - w.a.z
        local len = bx * bx + bz * bz
        local t = len > 0 and U.clamp(((x - ax) * bx + (z - az) * bz) / len, 0, 1) or 0
        local dx, dz = x - ax - bx * t, z - az - bz * t
        local reach = w.half + r
        return dx * dx + dz * dz < reach * reach
    end
    function F.walled(place, x, z, r)
        for _, w in walls[place] or NONE do if near_wall(w, x, z, r) then return w end end
        return nil
    end
    -- How far one sees from `a` along `d`: metres to the first wall, at most `far`.
    function F.sight(place, a, d, far)
        local hit = far > 0.01 and game.raycast({x = a.x, y = (a.y or 0) + 1.3, z = a.z}, d, far)
        local n = hit and hit.distance or far
        local list = walls[place]
        if list and #list > 0 then
            for s = 0.4, n, 0.4 do if F.walled(place, a.x + d.x * s, a.z + d.z * s, 0.05) then return s end end
        end
        return n
    end
    function F.line_clear(place, a, b)
        local far = U.dist(a, b)
        return far < 0.05 or F.sight(place, a, facing(b.x - a.x, b.z - a.z), far) >= far - 0.05
    end

    -- ---- one shot
    local function is_zone(p) return p.speed == 0 and p.lifetime >= 60 and p.motion == 0 and not p.familiar and p.rain_count == 0 and (p.heal_pulse > 0 or p.max_hits > 1 or p.hyperarmor_percent > 0) end
    -- opts: damage or percent, act (the action it belongs to: a target is hit once between it and the blow), ticks (how long it lives), echo, speed (percent), follows, angle, child
    function F.shot(src, a, p, pos, dir, opts)
        a, p, opts = ref(a), ref(p), opts or {}
        p = p or ref(a.projectile)
        if not p then return nil end
        local list = shots[src.place]
        if not list then list = {} shots[src.place] = list end
        if #list >= MOST and not is_zone(p) then
            for i, s in list do if not s.zone and s.owner.brain then s.left = 0 break end end
        end
        serial += 1
        dir = dir and facing(dir.x, dir.z) or U.dir(src.yaw)
        local damage = opts.damage or F.damage_of(src, a)
        if opts.percent then damage *= opts.percent / 100 end
        local s = {id = serial, owner = src, a = a, p = p, place = src.place, pos = {x = pos.x, y = pos.y or src.pos.y, z = pos.z}, dir = dir, left = opts.ticks or p.lifetime, life = opts.ticks or p.lifetime, hits = opts.hits or p.max_hits, cool = 0,
            struck = {}, ignored = {}, evaded = {}, damage = damage, poise = opts.poise or a.poise, act = opts.act, speed = p.speed * (opts.speed or 100) / 100, radius = p.radius, age = 0, zone = is_zone(p), everyone = p.pierce or p.speed == 0 and p.max_hits > 1 and p.motion == 0 and not p.familiar,
            follows = opts.follows, angle = opts.angle or math.atan2(dir.z, dir.x), slot = opts.slot or 0, child = opts.child, echo = opts.echo, inside = {}, edged = {}}
        s.vel = {x = dir.x * s.speed * M, y = 0, z = dir.z * s.speed * M}
        s.harmless = p.marker or p.burst_radius > 0 or damage <= 0 and (p.heal_pulse > 0 or p.pulse_status ~= nil or p.guard_percent > 0 or p.refill_percent > 0 or p.edge_root ~= nil or p.pulse_buff ~= nil or p.pull_px > 0)
        s.lasts = p.motion ~= 0 or s.zone or p.heal_pulse > 0 or p.speed == 0 or p.burst_radius > 0 or p.marker or p.returns
        if p.motion == 0 and s.speed > 0 then s.room = F.sight(s.place, s.pos, dir, s.speed * s.left / 60 * M + 0.5) end
        table.insert(list, s)
        if p.familiar then
            local mine, allowed = {}, max(C.familiars_per_player + F.total(src, "bonus_familiars"), p.orbit_count)
            for _, o in list do if o.owner == src and o.p.familiar and o.left > 0 then table.insert(mine, o) end end
            for k = 1, #mine - allowed do mine[k].left = 0 end
        end
        emit("shot", s)
        return s
    end
    function F.end_shot(s, why) s.left = 0 s.why = why or "ended" end
    -- A shot turned by hand (a bat, a bounce): it must look again how far it may fly.
    function F.turn_shot(s, dir, speed)
        s.dir = facing(dir.x, dir.z)
        if speed then s.speed = speed end
        s.vel = {x = s.dir.x * s.speed * M, y = 0, z = s.dir.z * s.speed * M}
        s.room = s.speed > 0 and F.sight(s.place, s.pos, s.dir, s.speed * s.left / 60 * M + 0.5) or nil
        emit("shot_turn", s)
    end

    -- ---- an action looses what it carries
    function F.ground_cast(a) local p = ref(a.projectile) return p ~= nil and p.speed == 0 and p.burst_radius == 0 and p.spawn_distance > GROUND_CAST and not a.telegraphed end
    local function ground_target(f, dir, range)
        local best, near = nil, range * f.size / 100 * M
        for _, t in F.list(f.place) do
            if t ~= f and not t.dead and not t.hidden and F.hostile(f, t) then
                local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
                local far = sqrt(x * x + z * z)
                if far <= near and (far < 1e-3 or (x * dir.x + z * dir.z) / far >= C.aim_assist_cone_cos / 1000) and F.line_clear(f.place, f.pos, t.pos) then best, near = t, far end
            end
        end
        return best
    end
    local function spawn_px(f, p, dir)
        local extra = p.spawn_distance > GROUND_CAST and 0 or f.weapon.projectile_offset or 0
        if extra <= 0 then return p.spawn_distance end
        local full = p.spawn_distance + extra
        for _, t in F.list(f.place) do
            if t ~= f and not t.dead and F.hostile(f, t) then
                local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
                local along = x * dir.x + z * dir.z
                if along > 0 and along <= full * M and abs(x * dir.z - z * dir.x) <= t.r + p.radius * M then return p.spawn_distance end
            end
        end
        return full
    end
    local function rain(f, a, p, at, dir, o, out)
        local foes = {}
        for _, t in F.list(f.place) do if t ~= f and not t.dead and not t.hidden and F.hostile(f, t) and U.dist(t.pos, f.pos) < 25 then table.insert(foes, t) end end
        table.sort(foes, function(x, y) return U.dist(x.pos, f.pos) < U.dist(y.pos, f.pos) end)
        local gap = {}
        if p.rain_lane_wall and p.rain_gaps > 0 then
            local stretch = floor(p.rain_count / p.rain_gaps)
            for g = 0, p.rain_gaps - 1 do
                local first = g * stretch + random(0, max(0, stretch - p.rain_gap_width))
                for w = 0, p.rain_gap_width - 1 do gap[first + w] = true end
            end
        end
        for k = 0, p.rain_count - 1 do
            if not gap[k] then
                local spot, follows
                if p.rain_lane_px > 0 then
                    local lane = turned(dir, p.rain_lane_turn * math.pi / 4)
                    local mid = p.rain_lane_wall and at or foes[1] and foes[1].pos or f.pos
                    local off = (2 * k - p.rain_count + 1) * p.rain_lane_px * M / 2
                    spot = {x = mid.x + lane.x * off, y = f.pos.y, z = mid.z + lane.z * off}
                    if p.rain_lane_wall and not F.line_clear(f.place, f.pos, spot) then spot = nil end
                elseif foes[k + 1] then
                    spot = foes[k + 1].pos
                    follows = p.rain_follow_ticks > 0 and foes[k + 1] or nil
                else
                    local r = max(1, p.rain_radius)
                    spot = {x = f.pos.x + random(-r, r) * M, y = f.pos.y, z = f.pos.z + random(-r, r) * M}
                end
                if spot then
                    local q = table.clone(o)
                    q.follows = follows
                    table.insert(out, F.shot(f, a, p, spot, dir, q))
                end
            end
        end
    end
    -- What `a` shoots when `f` uses it: every kind. opts goes on to F.shot. Gives the list of shots.
    function F.loose(f, a, dir, act, opts)
        a = ref(a)
        local p, out = ref(a.projectile), {}
        if not p then return out end
        local o = table.clone(opts or {})
        o.act, o.damage = act, o.damage or F.damage_of(f, a)
        o.speed = o.speed or 100 * F.total(f, "shot_speed")
        local far = spawn_px(f, p, dir) * M
        if far > 0 then far = min(far, max(0, F.sight(f.place, f.pos, dir, far + p.radius * M) - p.radius * M)) end
        local at, aim = {x = f.pos.x + dir.x * far, y = f.pos.y, z = f.pos.z + dir.z * far}, dir
        if F.ground_cast(a) then
            local t = f.aim_point == nil and ground_target(f, dir, p.spawn_distance) or nil
            if t then at = {x = t.pos.x, y = t.pos.y, z = t.pos.z}
            elseif f.aim_point then
                -- By pointer the spell lands where it points, as far as it reaches.
                local x, z = f.aim_point.x - f.pos.x, f.aim_point.z - f.pos.z
                local d = min(sqrt(x * x + z * z), far)
                at = {x = f.pos.x + dir.x * d, y = f.pos.y, z = f.pos.z + dir.z * d}
            end
        elseif act and p.speed > 0 and F.assisted(f, a) then
            local t = F.aim_target(f, dir)
            if t then
                local d = facing(t.pos.x - at.x, t.pos.z - at.z)
                if d.x * dir.x + d.z * dir.z > 0 then aim = d end
            end
        end
        if p.rain_count > 0 then rain(f, a, p, at, dir, o, out)
        elseif p.motion ~= 0 then
            local n = max(1, p.orbit_count)
            o.act = nil
            local base = math.atan2(dir.z, dir.x)
            for k = 0, n - 1 do
                local q = table.clone(o)
                q.angle, q.slot = base + k * TAU / n, k
                table.insert(out, F.shot(f, a, p, {x = f.pos.x + cos(q.angle) * p.orbit_radius * M, y = f.pos.y, z = f.pos.z + sin(q.angle) * p.orbit_radius * M}, dir, q))
            end
        else table.insert(out, F.shot(f, a, p, at, aim, o)) end
        emit("loosed", f, a, out, act)
        return out
    end

    -- ---- flying
    local function touches(s, t, grow)
        local r = (s.radius + (s.p.grow_px_per_second > 0 and s.p.grow_px_per_second * s.age / 60 or 0) + (grow or 0)) * M + t.r
        local x, z = t.pos.x - s.pos.x, t.pos.z - s.pos.z
        if s.from then
            -- The stretch flown this tick, so a fast bolt does not skip anyone.
            local bx, bz = s.from.x - s.pos.x, s.from.z - s.pos.z
            local len = bx * bx + bz * bz
            if len > 1e-6 then
                local k = U.clamp((x * bx + z * bz) / len, 0, 1)
                x -= bx * k
                z -= bz * k
            end
        end
        return x * x + z * z <= r * r
    end
    F.shot_touches = touches
    local function prey(s)
        local best, near, marked = nil, s.p.seek_range * M, false
        for _, t in F.list(s.place) do
            if t ~= s.owner and not t.dead and not t.hidden and not t.unseen and F.hostile(s.owner, t) then
                local d, m = U.dist(t.pos, s.pos), s.p.shade and t.mark ~= nil
                if d <= s.p.seek_range * M and (m and not marked or m == marked and d <= near) then best, near, marked = t, d, marked or m end
            end
        end
        return best
    end
    local function friend(s)
        local o = s.owner
        local best, share = o, o.hp / o.max_hp
        for _, t in F.list(s.place) do
            if t ~= o and not t.dead and not F.hostile(o, t) and U.dist(o.pos, t.pos) <= s.p.follow_range * M and t.hp / t.max_hp < share then best, share = t, t.hp / t.max_hp end
        end
        return best
    end
    local function fly_to(s, x, z, n)
        local step = s.speed * n / 60 * M
        local dx, dz = x - s.pos.x, z - s.pos.z
        local far = sqrt(dx * dx + dz * dz)
        if far <= step or far < 1e-4 then s.pos.x, s.pos.z = x, z return end
        s.dir.x, s.dir.z = dx / far, dz / far
        s.pos.x += s.dir.x * step
        s.pos.z += s.dir.z * step
        s.vel.x, s.vel.z = s.dir.x * s.speed * M, s.dir.z * s.speed * M
    end
    local function rubble(s)
        local p = s.p
        local mine = {}
        for _, w in walls[s.place] or NONE do if w.kind == "rubble" then table.insert(mine, w) end end
        if #mine >= p.rubble_max then F.unwall(mine[1], "old") end
        F.wall(s.place, s.pos, s.pos, p.rubble_px, p.rubble_seconds * 60, {kind = "rubble", owner = s.owner})
    end
    local function move(s, n)
        local p, o = s.p, s.owner
        s.from = nil
        if p.motion ~= 0 then
            if p.steered and o.stick and not o.dead then return fly_to(s, s.pos.x + o.stick.x * 5, s.pos.z + o.stick.z * 5, n) end
            local t = p.motion == 2 and prey(s) or nil
            local pick = s.steer and s.steer(s)
            t = pick or t
            if t then s.from = {x = s.pos.x, z = s.pos.z} return fly_to(s, t.pos.x, t.pos.z, n) end
            s.angle += p.orbit_turn * n * TAU / STEPS
            local c = p.follows_ally and friend(s) or o
            local r = p.orbit_radius * M
            local x, z = c.pos.x + cos(s.angle) * r, c.pos.z + sin(s.angle) * r
            if p.motion == 1 then s.pos.x, s.pos.y, s.pos.z = x, c.pos.y, z return end
            return fly_to(s, x, z, n)
        end
        if s.follows then
            if s.left <= p.rain_follow_ticks or s.follows.dead or s.follows.gone then s.follows = nil else s.pos.x, s.pos.z = s.follows.pos.x, s.follows.pos.z return end
        end
        if p.drift > 0 then
            local t = prey(s)
            if t then
                local dx, dz = t.pos.x - s.pos.x, t.pos.z - s.pos.z
                local far, step = sqrt(dx * dx + dz * dz), p.drift * n / 60 * M
                if far > step then s.pos.x += dx / far * step s.pos.z += dz / far * step end
            end
            return
        end
        if p.steer_speed > 0 and p.speed == 0 and o.stick then
            s.pos.x += o.stick.x * p.steer_speed * n / 60 * M
            s.pos.z += o.stick.z * p.steer_speed * n / 60 * M
        end
        if s.speed <= 0 then return end
        if p.returns and s.left <= s.life / 2 then
            if not s.back then
                s.back, s.room = true, nil
                table.clear(s.struck) table.clear(s.ignored) table.clear(s.evaded)
                s.hits = p.max_hits
                emit("shot_turn", s)
            end
            local dx, dz = o.pos.x - s.pos.x, o.pos.z - s.pos.z
            if dx * dx + dz * dz <= ((p.radius * M) + o.r) ^ 2 or o.dead then return F.end_shot(s, "caught") end
            s.dir = facing(dx, dz)
            s.vel.x, s.vel.z = s.dir.x * s.speed * M, s.dir.z * s.speed * M
        end
        local step = s.speed * n / 60 * M
        if s.room then
            -- A stone stops with its edge at the wall, a bolt with its middle.
            local room = s.room - (p.rolls and p.radius * M or 0)
            if step >= room then
                s.from = {x = s.pos.x, z = s.pos.z}
                s.pos.x += s.dir.x * max(0, room)
                s.pos.z += s.dir.z * max(0, room)
                if F.ask("shot_wall", s) then return end
                if p.burst_radius > 0 then s.room, s.speed, s.vel = nil, 0, {x = 0, y = 0, z = 0} return end
                if p.returns then s.left, s.room = min(s.left, floor(s.life / 2)), nil return end
                s.at_wall = true
                return
            end
            s.room -= step
        end
        s.from = {x = s.pos.x, z = s.pos.z}
        s.pos.x += s.dir.x * step
        s.pos.z += s.dir.z * step
        if #(walls[s.place] or NONE) > 0 and p.motion == 0 and F.walled(s.place, s.pos.x, s.pos.z, p.rolls and p.radius * M or 0) then s.at_wall = true end
    end

    -- ---- striking
    local function strike(s, t, damage)
        local dir = s.dir
        if s.speed == 0 then dir = facing(t.pos.x - s.pos.x, t.pos.z - s.pos.z) end
        return F.hit(s.owner, t, s.a, {shot = s, damage = damage, dir = dir, poise = s.poise, echo = s.echo})
    end
    local function hits(s)
        local o, p = s.owner, s.p
        local act = s.act
        local same = act and o.act == act and act or nil
        local volley = false
        for _, t in F.list(s.place) do
            if same and same.struck[t] and not s.struck[t] and not s.ignored[t] and not p.sibling_hits then
                if s.hits > 1 and not p.once_each then
                    s.struck[t] = true
                    s.hits -= 1
                    s.cool = max(s.cool, p.hit_interval)
                else s.ignored[t] = true end
            end
            if s.cool <= 0 and not s.ignored[t] and F.open(o, t) and touches(s, t) then
                if t.tomb then
                    if not s.struck[t] then s.struck[t] = true F.poke(t, o) end
                elseif (t.airborne or 0) > 0 and s.speed == 0 then
                elseif F.untouchable(t) then
                    if not s.evaded[t] then s.evaded[t] = true emit("evade", t, o, act, s) end
                else
                    if same then same.struck[t] = true end
                    local h = strike(s, t, s.damage * (s.a.zone_seconds > 0 and s.struck[t] and C.zone_tick_percent / 100 or 1))
                    s.struck[t] = true
                    if o.gone or s.left <= 0 then return end
                    if h then
                        if s.everyone and not h.blocked then
                            volley = true
                            if p.rolls or p.once_each then s.ignored[t] = true end
                        else
                            s.hits -= 1
                            if s.hits <= 0 or h.blocked then return F.end_shot(s, h.blocked and "blocked" or "hit") end
                            s.cool = p.hit_interval
                            return
                        end
                    end
                end
            end
        end
        if volley then
            s.hits -= 1
            if s.hits <= 0 then return F.end_shot(s, "hit") end
            s.cool = p.hit_interval
        end
    end
    local function burst(s)
        local p = s.p
        s.left, s.why = 0, "burst"
        if p.rubble_px > 0 then rubble(s) end
        if s.a.ally_heal_percent > 0 then F.heal_near(s.owner, s.pos, p.burst_radius, s.damage * s.a.ally_heal_percent / 100, true, s.a) end
        F.blast(s.owner, s.pos, p.burst_radius, s.a, {damage = s.damage, poise = s.poise, shot = s})
    end
    -- What a lying thing does by the beat: mends, blesses, pulls, holds the edge.
    local function pulse(s, n)
        local p, o = s.p, s.owner
        if o.dead then return end
        s.beat = (s.beat or 0) - n
        if s.beat <= 0 then
            s.beat += max(1, p.heal_interval)
            if p.heal_pulse > 0 then
                local amount = F.heal_of(o, s.a, p.heal_pulse)
                if p.follows_ally then F.heal(friend(s), amount, o, {a = s.a}) else F.heal_near(o, s.pos, p.radius, amount, true, s.a) end
            end
            local blessing, curse = ref(p.pulse_buff), ref(p.pulse_status)
            if blessing or curse or p.pull_px > 0 then
                for _, t in F.list(s.place) do
                    if not t.dead and touches(s, t) then
                        local foe = t ~= o and F.hostile(o, t)
                        local who = p.pulse_who
                        if who == 2 and foe or who ~= 2 and (t == o or who == 1 and not foe) then
                            if blessing and (not t.own_buff or not t.buffs[t.own_buff] or t.own_buff == blessing.id) then F.buff(t, blessing, o, {kind = "buff"}) end
                            if curse then F.buff(t, curse, o, {kind = "status"}) end
                        end
                        if p.pull_px > 0 and foe then
                            local far = U.dist(t.pos, s.pos)
                            if far > 0.02 then F.push(t, facing(s.pos.x - t.pos.x, s.pos.z - t.pos.z), min(p.pull_px, far / M), p.pull_frames) end
                        end
                    end
                end
            end
            emit("zone", s)
        end
    end
    local function edges(s)
        local root = ref(s.p.edge_root)
        for _, t in F.list(s.place) do
            local inside = not t.dead and touches(s, t)
            if s.edges_on and inside ~= (s.inside[t] or false) and not s.edged[t] and not t.dead and F.hostile(s.owner, t) then
                s.edged[t] = true
                F.buff(t, root, s.owner, {kind = "status"})
            end
            s.inside[t] = inside or nil
        end
        s.edges_on = true
    end
    -- Does a zone give `f` something? The best value of `key` among the zones of its own side it stands in.
    local gives = {} -- place -> key -> zones that have it, made anew each tick
    function F.zone_best(f, key, best)
        local by = gives[f.place]
        local list = by and by[key]
        if not list then return best end
        for _, s in list do
            local mine = s.owner == f or (key ~= "hyperarmor_percent" or s.p.shelters_allies) and not F.hostile(s.owner, f)
            if mine and not s.owner.dead and s.p[key] > best and touches(s, f) then best = s.p[key] end
        end
        return best
    end
    local GIVES = {"hyperarmor_percent", "refill_percent", "guard_percent"}

    -- A swing sends a bomb back where it came from.
    function F.bat(f, act)
        for _, s in shots[f.place] or NONE do
            if s.p.hit_back_percent > 0 and not s.batted and s.owner ~= f and s.left > 1 and F.hostile(f, s.owner) and F.inside(f, act.a, f.pos.x, f.pos.z, act.dir.x, act.dir.z, {pos = s.pos, r = s.p.radius * M}) then
                local from = s.owner
                s.batted, s.owner, s.damage = true, f, F.damage_of(f, act.a) * s.p.hit_back_percent / 100
                s.left = min(s.left, s.p.hit_back_fuse)
                F.turn_shot(s, {x = from.pos.x - s.pos.x, y = 0, z = from.pos.z - s.pos.z}, s.p.hit_back_speed)
                emit("batted", s, f, from)
            end
        end
    end

    function F.advance_shots(n)
        table.clear(gives)
        for place, list in shots do
            local count = #list
            for i = 1, count do
                local s = list[i]
                if s.left > 0 and (s.owner.gone or s.owner.place ~= place) then F.end_shot(s, "gone") end      -- what circles its owner does not follow it home
                if s.left > 0 then
                    local p = s.p
                    s.age += n
                    if s.cool > 0 then s.cool -= n end
                    if s.age > n or s.speed > 0 then move(s, n) end
                    if s.on_tick then s.on_tick(s, n) end
                    s.left -= n
                    if p.burst_radius > 0 then if s.left <= 0 then burst(s) end
                    else
                        if not s.harmless and s.why == nil then hits(s) end
                        if s.at_wall and s.why == nil then
                            if p.rolls and p.rubble_px > 0 then rubble(s) end
                            F.end_shot(s, "wall")
                        end
                    end
                    if (p.heal_pulse > 0 or p.pulse_buff or p.pulse_status or p.pull_px > 0) and s.why == nil then pulse(s, n) end
                    if p.edge_root and s.why == nil then edges(s) end
                    if p.freeze_after > 0 and not s.froze and s.age >= p.freeze_after then
                        s.froze = true
                        local frost = ref(p.freeze_status)
                        for _, t in F.list(place) do if frost and not t.dead and F.hostile(s.owner, t) and touches(s, t) then F.buff(t, frost, s.owner, {kind = "status"}) end end
                    end
                    if p.motion ~= 0 and s.owner.dead then F.end_shot(s, "owner") end
                    for _, key in GIVES do
                        if p[key] > 0 then
                            local by = gives[place]
                            if not by then by = {} gives[place] = by end
                            by[key] = by[key] or {}
                            table.insert(by[key], s)
                        end
                    end
                end
            end
            for i = #list, 1, -1 do
                local s = list[i]
                if s.left <= 0 then
                    table.remove(list, i)
                    s.gone = true
                    emit("shot_end", s, s.why or "faded")
                end
            end
            if #list == 0 then shots[place] = nil end
        end
        for _, list in walls do
            for i = #list, 1, -1 do
                local w = list[i]
                w.left -= n
                if w.left <= 0 then F.unwall(w, "faded") end
            end
        end
    end
    -- A place is torn down.
    function F.clear(place)
        for _, s in shots[place] or NONE do emit("shot_end", s, "cleared") end
        shots[place] = nil
        for _, w in table.clone(walls[place] or NONE) do F.unwall(w, "cleared") end
        for i = #marks, 1, -1 do if marks[i].place == place then table.remove(marks, i) end end
    end

    -- ---- painted warnings
    -- shape: {kind = "circle"|"box"|"cone"|"ring", pos, dir, radius, reach, half, inner} in pixels; opts: {owner, look, act (it goes when that action does), fn(mark) when the time is up}
    function F.telegraph(place, shape, ticks, opts)
        opts = opts or {}
        serial += 1
        local t = {id = serial, place = place, shape = shape, ticks = ticks, left = ticks, owner = opts.owner or opts.src, act = opts.act, fn = opts.fn, look = opts.look}
        table.insert(marks, t)
        emit("telegraph", t)
        return t
    end
    function F.end_telegraph(t, why)
        local i = table.find(marks, t)
        if i then table.remove(marks, i) t.why = why or "off" emit("telegraph_end", t, t.why) end
    end
    function F.telegraphs(place) local out = {} for _, t in marks do if t.place == place then table.insert(out, t) end end return out end
    -- Is a fighter (or a point) on a painted shape?
    function F.on_shape(shape, pos, r)
        r = r or 0
        local x, z = pos.x - shape.pos.x, pos.z - shape.pos.z
        if shape.kind == "circle" then local far = shape.radius * M + r return x * x + z * z <= far * far end
        if shape.kind == "ring" then local d = sqrt(x * x + z * z) return d <= shape.radius * M + r and d >= (shape.inner or 0) * M - r end
        local d = shape.dir
        local ahead, aside = x * d.x + z * d.z, abs(x * d.z - z * d.x)
        if ahead < -r or ahead > shape.reach * M + r then return false end
        return aside <= (shape.half or 0) * M + r or shape.kind == "cone" and aside <= ahead * (shape.cone or C.normal_cone_percent) / 100 + r
    end
    function F.advance_telegraphs(n)
        for i = #marks, 1, -1 do
            local t = marks[i]
            if t then
                t.left -= n
                local act = t.act
                if act and t.owner and (t.owner.act ~= act or t.owner.gone) then F.end_telegraph(t, "off")
                elseif t.left <= 0 then
                    table.remove(marks, i)
                    t.why = "done"
                    if t.fn then local ok, err = pcall(t.fn, t) if not ok then game.log("telegraph: " .. tostring(err)) end end
                    emit("telegraph_end", t, "done")
                end
            end
        end
    end
end
