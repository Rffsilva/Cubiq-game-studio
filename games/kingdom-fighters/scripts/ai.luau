-- world: none
-- How a fighter without a player fights (enemy_ai.gd with its AiProfile): it only presses buttons, like a player would.
-- Thinking is spread over the ticks: close to its target every 2nd tick, further off every 5th, asleep not at all.
local U = require("units")
local DB = require("db")
local F = require("fight")
local AI = {cost = 0, thoughts = 0}
local brains = {} -- id -> brain
local list = {}
local busy = {} -- target id -> how many attack it, by team
local random, floor, sqrt, abs = math.random, math.floor, math.sqrt, math.abs
local PX = U.PX
local ARCHER_SPACING, AVOID_TICKS = 260, 30
local tick_no = 0
local route -- way round walls, below

local function roll() return random(0, 99) end
local function ref(a) return a and (type(a) == "string" and DB.ref(a) or a) or nil end
local function moves(f)
    local w = F.weapon(f)
    if not w then return nil end
    return w, ref(w.light_attack), ref(w.medium_attack), ref(w.unique) or ref(w.heavy_attack), ref(w.defense)
end
AI.moves = moves
local function standing(f) return f and not f.dead and not f.gone end
local function visible(f) return standing(f) and not f.hidden and not (f.unseen and f.unseen > 0) end
local function gap(f, t)
    local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
    return sqrt(x * x + z * z) * 40 - f.radius - t.radius
end
AI.gap = gap
local function toward(f, p)
    local x, z = p.x - f.pos.x, p.z - f.pos.z
    local d = sqrt(x * x + z * z)
    if d < 1e-4 then return 1, 0 end
    return x / d, z / d
end

-- How far a move reaches, in pixels from the user's body.
local function reach_of(f, a)
    local shot = ref(a.projectile)
    if shot then
        if shot.ai_cast_range > 0 then return shot.ai_cast_range end
        if shot.motion == 1 then return shot.orbit_radius + shot.radius end
        if shot.motion == 2 then return shot.orbit_radius + shot.seek_range + shot.radius end
        if (shot.rain_count or 0) > 0 then return math.max(shot.rain_radius, 300) end
        return shot.spawn_distance + shot.radius + shot.speed * shot.lifetime / 60
    end
    local size = (f.size or 100) / 100
    if a.reach > 0 then return a.reach * size + (a.stop_in_range and math.max(a.move_distance, 0) or 0) end
    if a.area_radius > 0 then return a.area_radius * size - f.radius end
    return 0
end
AI.reach_of = reach_of

local function ready(f, slot, a) return a ~= nil and F.ready(f, slot, a) end

function AI.add(f, profile, o)
    local b = {f = f, p = profile, cd = random(0, 40), mode = "idle", threat = {}, wx = 0, wz = 0, share = 0, last = tick_no, next = tick_no + random(1, 5), side = f.id % 2 == 0 and 1 or -1,
        home = o and (o.home or o.pos), leash = o and o.leash, wander = o and o.wander, pack = o and o.pack, still = f.base_speed <= 5}
    f.brain = b
    brains[f.id] = b
    table.insert(list, b)
    return b
end
function AI.remove(f)
    local b = f.brain
    if not b then return end
    brains[f.id], f.brain = nil, nil
    local i = table.find(list, b)
    if i then table.remove(list, i) end
end
-- Battles: walk to a point, stay within `leash` px of it (nil: no leash), fight what is near.
function AI.goal(f, pos, radius, leash)
    local b = f.brain
    if b then b.goal, b.goal_radius, b.goal_leash = pos, radius or 60, leash end
end
-- A hit from afar, a pack mate's cry: it goes for `by`.
function AI.provoke(f, by)
    local b = f.brain
    if not b or not by or b.fled then return end
    f.dormant = f.dormant == true and false or f.dormant
    if not b.provoked then
        b.provoked = by
        for _, m in b.pack or {} do if m.brain and not m.brain.provoked and m.dormant ~= "fight" then m.dormant = false m.brain.provoked = by end end
    end
end
function AI.taunt(f, by, ticks60)
    local b = f.brain
    if not b then return end
    local top = 0
    for _, v in b.threat do top = math.max(top, v) end
    b.threat[by.id] = math.max(b.threat[by.id] or 0, top * 1.1)
    b.taunt_by, b.taunt = by, ticks60
end
function AI.threat(f, by, n)
    local b = f.brain
    if b and n > 0 then b.threat[by.id] = (b.threat[by.id] or 0) + n * (by.weapon and by.weapon.shield and 2 or 1) end
end

-- ---- choosing whom to fight
local function by_threat(b, f)
    if b.taunt and b.taunt > 0 and standing(b.taunt_by) then return b.taunt_by end
    local best, most
    for id, v in b.threat do
        local t = F.of(id)
        if not t or t.dead or t.place ~= f.place then b.threat[id] = nil
        elseif v > (most or 0) and visible(t) and F.hostile(f, t) then best, most = t, v end
    end
    local cur = b.hated
    if best and cur and cur ~= best and visible(cur) and (b.threat[cur.id] or 0) > 0 and most * 100 < b.threat[cur.id] * 110 then return cur end
    b.hated = best
    return best
end
local function find(b, f)
    if f.prey and standing(f.prey) then return f.prey end
    local t = by_threat(b, f)
    if t then return t end
    t = b.target
    if t and visible(t) and t.place == f.place and b.look and b.look > tick_no then return t end
    b.look = tick_no + 8 + f.id % 5
    t = F.nearest(f, b.p.aggro_range + 60, visible)
    if not t and b.provoked and visible(b.provoked) then t = b.provoked end
    b.target = t
    return t
end

-- ---- pressing
local function press(f, button, x, z)
    F.press(f, button, {x = x, y = 0, z = z})
end
local function cooldown(b, f, a)
    b.intent, b.intent_slot = nil, nil
    b.cd = random(b.p.attack_cooldown_min, b.p.attack_cooldown_max)
    local w = f.weapon
    if w and w.archer and a and a.projectile then b.cd = math.max(b.cd, w.shot_cooldown_ticks or 300) end
end
local function start(b, f, slot, a, x, z)
    if f.boss and slot ~= "dodge" or slot == "medium" or type(slot) == "number" then
        -- A boss's kit is longer than the buttons, and a monster may open with its medium attack.
        F.start(f, a, {dir = {x = x, y = 0, z = z}, target = b.target, slot = slot == "medium" and "combo" or slot})
    else press(f, slot, x, z) end
    local n = busy[b.target and b.target.id or 0]
    if n then n[f.team] = (n[f.team] or 0) + 1 end
    cooldown(b, f, a)
end
local SPECIAL = {"special1", "special2", "special3"}
local function super(f, ranged)
    local a = f.supers and ref(f.supers[1])
    if a and ((a.projectile ~= nil) == ranged) and ready(f, "super", a) and (f.sg or 0) >= a.super_cost * 100 then return a end
    return nil
end
local function phase_ok(f, a)
    local n = f.boss_phase or 0
    return n >= a.min_boss_phase and (a.max_boss_phase < 0 or n <= a.max_boss_phase)
end
-- One of the weapon's moves, or a Special of its own, by the profile's weights.
local function pick(b, f, light, medium, heavy)
    local p, opts, total = b.p, {}, 0
    local function add(a, w, slot)
        if a and w > 0 then total += w table.insert(opts, {a, w, slot}) end
    end
    add(light, p.light_weight, "combo")
    add(medium, p.medium_weight, "medium")
    add(heavy, p.heavy_weight, "unique")
    if p.special_weight > 0 then
        for k, s in f.specials or {} do
            local a = ref(s)
            if a and phase_ok(f, a) and (not a.no_hitbox or a.summon_count > 0 or (a.self_buff and f.boss)) and ready(f, SPECIAL[k] or k, a) and (not b.filter or b.filter(a)) then add(a, p.special_weight, SPECIAL[k] or k) end
        end
    end
    if total == 0 then return nil end
    local r = random() * total
    for _, o in opts do
        r -= o[2]
        if r < 0 then return o[1], o[3] end
    end
    return opts[#opts][1], opts[#opts][3]
end

local function walk(b, x, z, share)
    b.wx, b.wz, b.share = x, z, share or 1
end

-- Whether an attack `t` winds up will reach `f` where it stands.
local function threatens(t, f, max_lane)
    local act = t.act
    if not act then return false end
    local a = act.a
    local x, z = (f.pos.x - t.pos.x) * 40, (f.pos.z - t.pos.z) * 40
    local cx, cz = math.cos(t.yaw), math.sin(t.yaw)
    local along, across = x * cx + z * cz, abs(x * cz - z * cx)
    local size, shot = (t.size or 100) / 100, ref(a.projectile)
    if shot then
        local far = math.min(shot.spawn_distance + shot.speed * shot.lifetime / 60, max_lane or 360)
        if shot.burst_radius > 0 then
            local dx, dz = x - cx * far, z - cz * far
            return dx * dx + dz * dz <= (shot.burst_radius + f.radius) ^ 2
        end
        return along >= 0 and along <= far + f.radius and across <= shot.radius + f.radius
    end
    if a.area_radius > 0 then return x * x + z * z <= (a.area_radius * size + f.radius) ^ 2 end
    if a.reach > 0 then return along > -f.radius and along <= t.radius + a.reach * size + math.max(a.move_distance, 0) + f.radius and across <= a.half_width * size + f.radius end
    return false
end
AI.threatens = threatens

local function defend(b, f, x, z, guard)
    local p = b.p
    local r = roll()
    local dodge = f.dodge
    local block, slip = guard and p.block_percent or 0, p.dodge_percent + (guard and 0 or p.block_percent)
    if r < block then
        b.mode, b.guard = "defend", 16
        press(f, "unique", x, z)
        return true
    end
    if dodge and r < block + slip then
        b.mode = "defend"
        b.dash_attack = roll() < p.dash_attack_percent
        local turn = (b.dash_attack and 0.785 or 1.571) * (roll() < 50 and 1 or -1)
        local c, s = math.cos(turn), math.sin(turn)
        press(f, "dodge", x * c - z * s, x * s + z * c)
        return true
    end
    return false
end

local function think(b, f, dt)
    local p = b.p
    AI.thoughts += 1
    if b.cd > 0 then b.cd -= dt end
    if b.taunt and b.taunt > 0 then b.taunt -= dt end
    if b.guard then
        b.guard -= dt
        if b.guard <= 0 then b.guard = nil F.release(f, "unique") end
        walk(b, 0, 0, 0)
        return
    end
    -- Home: too far from it, it gives up, heals and walks back.
    if b.leash and b.home then
        local far = U.dist(f.pos, b.home)
        if b.fled then
            if far < 1.5 then b.fled = nil b.provoked = nil b.threat = {} b.target = nil else
                local x, z = toward(f, b.home)
                walk(b, x, z, 1.3)
                if f.hp < f.max_hp then F.heal(f, f.max_hp * 0.02 * dt, f) end
                return
            end
        elseif far > b.leash then b.fled = true b.intent = nil return end
    end
    local goal = b.goal
    if goal and b.goal_leash and not f.act and U.dist(f.pos, goal) * 40 > b.goal_leash then
        local x, z = toward(f, goal)
        return walk(b, x, z)
    end
    local t = find(b, f)
    local g = t and gap(f, t)
    if not t or (g > p.aggro_range and not b.provoked and not (b.hated == t)) then
        b.mode = "idle"
        if goal and U.dist(f.pos, goal) * 40 > b.goal_radius then
            local x, z = toward(f, goal)
            return walk(b, x, z)
        end
        if b.wander and not b.still then -- a camp's idle stroll
            b.stroll = (b.stroll or random(60, 240)) - dt
            if b.stroll <= 0 then
                b.stroll = random(180, 420)
                local a = random() * 6.283
                b.spot = {x = b.home.x + math.cos(a) * b.wander * random(), z = b.home.z + math.sin(a) * b.wander * random()}
            end
            if b.spot and U.dist(f.pos, b.spot) > 0.4 then
                local x, z = toward(f, b.spot)
                return walk(b, x, z, 0.4)
            end
        end
        return walk(b, 0, 0, 0)
    end
    b.target = t
    if b.pack and not b.provoked then AI.provoke(f, t) end
    local x, z = toward(f, t.image or t.pos)
    b.gap = g
    local w, light, medium, heavy, guard = moves(f)
    if not w then return walk(b, 0, 0, 0) end
    local act = f.act
    if act then
        local a = act.a
        if a.kind == 0 then b.string = (b.string or 0) + dt end
        if a.kind == 2 then
            if b.dash_attack and medium and g <= reach_of(f, medium) and act.t >= a.startup + a.active + a.recovery - 10 then
                b.dash_attack = nil
                press(f, "combo", x, z)
            end
            return
        end
        if a.is_gauge_move then b.followup = true end
        if b.queued and a.startup + a.active + a.recovery - act.t <= 22 then
            press(f, b.queued, x, z)
            b.queued = nil
        end
        if a.kind == 0 and b.contact == act and b.combo_act ~= act then
            b.combo_act = act
            if a.gatling_slot == 3 or a == heavy then
                local s = super(f, false)
                if s and roll() < p.super_combo_percent then b.queued = "super"
                elseif roll() < p.special_combo_percent then
                    local can = {}
                    for k, sp in f.specials or {} do
                        local q = ref(sp)
                        if q and k <= 3 and (q.damage > 0) and g <= reach_of(f, q) and ready(f, SPECIAL[k], q) then table.insert(can, SPECIAL[k]) end
                    end
                    if #can > 0 then b.queued = can[random(1, #can)] end
                else b.followup = true end
            elseif medium and roll() < p.combo_percent then press(f, "combo", x, z) end
        end
        return
    end
    if not F.free(f) then return walk(b, 0, 0, 0) end
    local follow = b.followup
    b.followup, b.queued = nil, nil
    local held = t.stun and t.stun > 0
    if follow and held then
        local best, slot
        for _, o in {{light, "combo"}, {medium, "medium"}, {heavy, "unique"}} do
            local a = o[1]
            if a and a.startup < t.stun and g <= reach_of(f, a) and (not best or a.damage_percent > best.damage_percent) then best, slot = a, o[2] end
        end
        if best and roll() < p.followup_percent then b.mode = "follow" return start(b, f, slot, best, x, z) end
    end
    -- Painted zones: the smart ones step out.
    if p.avoid_telegraph_percent > 0 then
        local zone
        F.near(f.place, f.pos, p.avoid_lane_max_px + 200, function(o)
            if not zone and o ~= f and o.act and (o.act.a.telegraphed or o.telegraphs) and o.act.phase == "startup" and F.hostile(o, f) and threatens(o, f, p.avoid_lane_max_px) then zone = o end
            return false
        end)
        if zone and b.avoid_act ~= zone.act then
            b.avoid_act = zone.act
            b.avoid = roll() < p.avoid_telegraph_percent and AVOID_TICKS or 0
        end
        if b.avoid and b.avoid > 0 then
            b.avoid -= dt
            if zone then
                b.mode = "retreat"
                local ox, oz = toward(zone, f.pos)
                if zone.act.a.projectile and zone.act.a.area_radius == 0 then -- out of a lane: sideways
                    local cx, cz = math.cos(zone.yaw), math.sin(zone.yaw)
                    local s = ox * -cz + oz * cx >= 0 and 1 or -1
                    ox, oz = -cz * s, cx * s
                end
                return walk(b, ox, oz)
            end
        end
    end
    -- Somebody casts in reach: an Interrupt Skill of its own.
    if p.interrupt_chance_percent > 0 and t.act and t.act.phase == "startup" and t.act.a.cast_shape > 0 and t.act.a.interruptible and b.interrupt_act ~= t.act then
        for k, s in f.specials or {} do
            local a = ref(s)
            if a and a.interrupts and k <= 3 and g <= reach_of(f, a) and ready(f, SPECIAL[k], a) then
                b.interrupt_act = t.act
                if roll() < p.interrupt_chance_percent then return start(b, f, SPECIAL[k], a, x, z) end
                break
            end
        end
    end
    local ta = t.act
    if ta and ta.a.kind == 0 then
        if ta.phase == "startup" and b.defend_act ~= ta and ta.t >= p.reaction_frames and threatens(t, f) then
            b.defend_act = ta
            local s = super(f, false)
            if not (s and g <= reach_of(f, s)) then s = super(f, true) end
            if s and roll() < p.super_reversal_percent then return start(b, f, "super", s, x, z) end
            if defend(b, f, x, z, guard) then return end
        elseif ta.phase == "recovery" and b.punish_act ~= ta and not ta.contact and ta.t - ta.a.startup - ta.a.active >= p.reaction_frames then
            b.punish_act = ta
            local best, slot
            for _, o in {{light, "combo"}, {medium, "medium"}, {heavy, "unique"}} do
                local a = o[1]
                if a and reach_of(f, a) >= g and (not best or a.startup < best.startup) then best, slot = a, o[2] end
            end
            if best and roll() < p.punish_percent then b.mode = "punish" return start(b, f, slot, best, x, z) end
        end
    end
    if p.projectile_warning_ticks > 0 then
        for _, s in F.zones(f.place) do
            local v = s.vel
            if v and s.owner ~= f and b.shot ~= s and (v.x ~= 0 or v.z ~= 0) then
                local speed = sqrt(v.x * v.x + v.z * v.z)
                local dx, dz = f.pos.x - s.pos.x, f.pos.z - s.pos.z
                local ahead, aside = (dx * v.x + dz * v.z) / speed, abs(dx * v.z - dz * v.x) / speed
                local r = ((s.radius or 10) + f.radius) * PX
                if ahead > -r and aside <= r and (ahead - r) / speed * 60 <= p.projectile_warning_ticks and F.hostile(s.owner, f) then
                    b.shot = s
                    if defend(b, f, x, z, guard) then return end
                    break
                end
            end
        end
    end
    if p.retreat_after_string_ticks > 0 and (b.string or 0) >= p.retreat_after_string_ticks then b.string = 0 b.retreat = p.retreat_ticks end
    if b.retreat and b.retreat > 0 then
        b.retreat -= dt
        b.mode = "retreat"
        if g < p.spacing * 2 then return walk(b, -x, -z) end
        return walk(b, 0, 0, 0)
    end
    if b.cd > 0 then
        b.mode = "spacing"
        local keep = w.archer and math.max(p.spacing, ARCHER_SPACING) or p.spacing
        if g < keep - p.spacing_tolerance then return walk(b, -x, -z) end
        if g > keep + p.spacing_tolerance then return walk(b, x, z) end
        b.face = true
        return walk(b, 0, 0, 0)
    end
    if p.max_attackers > 0 then
        local n = busy[t.id]
        if n and (n[f.team] or 0) >= p.max_attackers then
            b.mode = "wait"
            if g < p.wait_spacing - p.spacing_tolerance then return walk(b, -x, -z) end
            if g > p.wait_spacing + p.spacing_tolerance then return walk(b, x, z) end
            return walk(b, -z * b.side, x * b.side)
        end
    end
    if not b.intent then
        local s = f.supers and ref(f.supers[1])
        if s and ready(f, "super", s) and (f.sg or 0) >= s.super_cost * 100 then
            if s.cancels_anything and g <= p.big_super_max_gap and roll() < p.big_super_percent then return start(b, f, "super", s, x, z) end
            if s.projectile and g >= p.super_ranged_min_gap and roll() < p.super_ranged_percent then return start(b, f, "super", s, x, z) end
        end
        b.intent, b.intent_slot = pick(b, f, light, medium, heavy)
        b.wait = 0
        if b.intent and f.dodge and medium and not f.boss then
            local far = f.dodge.move_distance + reach_of(f, medium)
            if g > far / 2 and roll() < p.dash_in_percent then b.intent, b.intent_slot, b.dash_far = f.dodge, "dodge", far end
        end
    end
    local a = b.intent
    if not a then b.mode = "idle" return walk(b, 0, 0, 0) end
    -- Chasing with a move that never comes into reach: think again.
    b.wait += dt
    if b.wait > 240 then b.intent = nil end
    if a.kind == 2 then
        if g > b.dash_far - p.reach_margin then b.mode = "approach" return walk(b, x, z) end
        b.dash_attack = true
        return start(b, f, "dodge", a, x, z)
    end
    if not a.no_hitbox and g > reach_of(f, a) - p.reach_margin then
        if b.still then b.intent = nil return end
        b.mode = "approach"
        return walk(b, x, z)
    end
    if ref(a.projectile) and b.wall then b.mode = "approach" return walk(b, x, z) end
    b.mode = "attack"
    walk(b, 0, 0, 0)
    return start(b, f, b.intent_slot, a, x, z)
end
AI.think = think

-- ---- round walls: a look ahead now and then; when something is in the way, one path shared by all who are near it
local ways, searches = {}, 0
local function blocked(f, p, far)
    local a = {x = f.pos.x, y = (f.pos.y or 0) + 0.9, z = f.pos.z}
    local x, z = p.x - a.x, p.z - a.z
    local d = sqrt(x * x + z * z)
    if d < 1.2 then return false end
    local hit = game.hit_scan(a, {x = x / d, y = 0, z = z / d}, math.min(d - 0.6, far or 40), f.id)
    return hit ~= nil and hit.id == nil
end
AI.blocked = blocked
local function way(f, p)
    local key = floor(p.x / 3) .. ":" .. floor(p.z / 3) .. ":" .. floor(f.pos.x / 6) .. ":" .. floor(f.pos.z / 6)
    local w = ways[key]
    if w and w.till > tick_no then return w end
    if searches > tick_no then return nil end
    -- Ground nobody has searched yet costs up to 0.1 ms a square: short searches (what lies further is found on the way), and a rest after a dear one.
    local at, d = game.clock(), sqrt((p.x - f.pos.x) ^ 2 + (p.z - f.pos.z) ^ 2)
    local r = game.path({x = f.pos.x, y = f.pos.y or 0, z = f.pos.z}, {x = p.x, y = p.y or 0, z = p.z}, {jump = false, max_nodes = math.clamp(floor(d * 60), 300, 1200)})
    searches = tick_no + 1 + math.min(30, floor((game.clock() - at) * 0.75))
    w = {till = tick_no + 45, points = r and r.points}
    ways[key] = w
    return w
end
function route(b, f)
    local t = b.fled and {pos = b.home} or b.mode ~= "retreat" and b.target or b.goal and {pos = b.goal}
    if not t or b.share == 0 or b.still then b.way = nil return end
    if (b.look_way or 0) <= tick_no then
        b.look_way = tick_no + 12 + f.id % 6
        b.wall = blocked(f, t.pos)
        if b.wall then
            local w = way(f, t.pos)
            if w and w.points and b.way ~= w then b.way, b.at = w, 1 end
            if not w then b.look_way = tick_no + 2 end
        else b.way = nil end
    end
    local w = b.way
    if not w or not (b.mode == "approach" or b.mode == "spacing" or b.mode == "idle" or b.fled) then return end
    local pts = w.points
    while b.at < #pts do
        local q = pts[b.at]
        local x, z = (q.x or q[1]) - f.pos.x, (q.z or q[3]) - f.pos.z
        if x * x + z * z > 0.8 then break end
        b.at += 1
    end
    -- Joining somebody else's path: from the nearest point on.
    if b.joined ~= w then
        b.joined = w
        local best, bd = 1, math.huge
        for i, q in pts do
            local x, z = (q.x or q[1]) - f.pos.x, (q.z or q[3]) - f.pos.z
            if x * x + z * z < bd then best, bd = i, x * x + z * z end
        end
        b.at = math.min(best + 1, #pts)
    end
    local q = pts[b.at]
    if q then b.wx, b.wz = toward(f, {x = q.x or q[1], z = q.z or q[3]}) end
end

function AI.tick()
    local began = game.clock()
    tick_no += 1
    for _, n in busy do table.clear(n) end
    for _, b in list do
        local f, t = b.f, b.target
        if t and not f.dead then
            local n = busy[t.id]
            if not n then n = {} busy[t.id] = n end
            if f.act and f.act.a.kind == 0 and (b.gap or 0) <= b.p.slot_radius then n[f.team] = (n[f.team] or 0) + 1 end
        end
    end
    if tick_no % 600 == 0 then ways, busy = {}, {} end
    for i = #list, 1, -1 do
        local b = list[i]
        local f = b.f
        if f.gone or F.of(f.id) ~= f then
            brains[f.id] = nil
            table.remove(list, i)
        elseif f.dead or f.dormant or f.foes and f.foes.bones then
            if b.share ~= 0 then b.share = 0 F.walk(f, 0, 0, 0) end
            b.last = tick_no
        else
            if b.next <= tick_no then
                local dt = (tick_no - b.last) * 2
                b.last = tick_no
                b.face = nil
                think(b, f, dt)
                route(b, f)
                b.next = tick_no + ((b.gap or 999) < 400 and b.target and 2 or 5)
                if tick_no % 30 < 5 then for id, v in b.threat do b.threat[id] = v > 1 and v * 0.985 or nil end end
            end
            if not f.act then
                -- Neighbours keep apart a little, so a pack surrounds instead of stacking.
                F.walk(f, b.wx * b.share, b.wz * b.share, 1)
                if b.face and b.target then F.face(f, b.target.pos) end
            end
        end
    end
    AI.cost = AI.cost * 0.95 + (game.clock() - began) * 0.05
end

F.on("hit", function(h)
    local b = h.target and h.target.brain
    if h.src and h.src.brain and h.src.act then h.src.brain.contact = h.src.act end
    if b and h.src and F.hostile(h.src, h.target) then
        AI.threat(h.target, h.src, (h.damage or 0) * (h.src.brain and 1 or require("uniques").threat(h.src)) * (type(h.poise) == "number" and h.poise >= 10 and h.poise or 70) / 100)
        AI.provoke(h.target, h.src)
    end
end)
F.on("heal", function(target, n, src)
    if not src or not target or src == target or target.brain then return end
    for _, b in list do
        if b.f.place == target.place and next(b.threat) and F.hostile(b.f, src) then AI.threat(b.f, src, n * 0.5) end
    end
end)
return AI
