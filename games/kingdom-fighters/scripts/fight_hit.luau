-- world: none
-- Who an attack touches and what the touch does: blocks, poise, damage, healing, falling and rising (combat_sim.gd _resolve_hits).
local U = require("units")
local floor, min, max, sqrt, abs, cos, sin = math.floor, math.min, math.max, math.sqrt, math.abs, math.cos, math.sin
local M = U.PX

return function(F)
    local S, C, emit, ref = F.S, F.C, F.emit, F.ref

    -- ---- shapes (metres; the target's body counts)
    local function aimed(a) return a.is_special or a.super_cost > 0 or a.is_gauge_move end
    function F.area_of(f, a) return a.area_radius * f.size / 100 * (aimed(a) and F.total(f, "area") or 1) * M end
    function F.reach_of(f, a) return f.r + (a.reach * f.size / 100 + F.total(f, "bonus_reach")) * M end
    local function cone_of(a)
        if a.cone_percent ~= 0 then return max(a.cone_percent, 0) / 100 end
        if a.kind == 0 and a.gatling_slot ~= 0 and a.area_radius <= 0 and not a.projectile and not a.is_special and not a.is_gauge_move then return C.normal_cone_percent / 100 end
        return 0
    end
    F.cone_of = cone_of
    -- Is `t` in the hitbox of `a`, used by `f` from (px, pz) looking along (dx, dz)?
    local function inside(f, a, px, pz, dx, dz, t)
        local x, z, r = t.pos.x - px, t.pos.z - pz, t.r
        if a.area_radius > 0 then
            local reach = F.area_of(f, a) + r
            return x * x + z * z <= reach * reach
        end
        local forward = x * dx + z * dz
        if forward < -r then return false end
        local length = F.reach_of(f, a)
        if forward > length + r then return false end
        local lateral = abs(x * dz - z * dx)
        if lateral <= a.half_width * f.size / 100 * M + r then return true end
        local cone = cone_of(a)
        return cone > 0 and forward > 0 and lateral <= forward * cone + r
    end
    F.inside = inside
    function F.has_hitbox(a) return a.kind == 0 and not a.no_hitbox and (not a.projectile or a.reach > 0 or a.area_radius > 0) and (a.reach > 0 or a.half_width > 0 or a.area_radius > 0) end
    -- Someone an attack can touch now. A fallen friend's tombstone counts: hitting it raises them.
    local function open(f, t) return t ~= f and not t.gone and not t.hidden and (not t.dead and F.hostile(f, t) or t.tomb ~= nil and not F.hostile(f, t)) end
    F.open = open
    function F.untouchable(t)
        if t.safe or (t.airborne or 0) > 0 then return true end
        local act = t.act
        if not act then return false end
        local a, at = act.a, act.t
        if a.kind == 2 then return at < a.startup + a.active end
        if a.is_gauge_move and at < a.startup + a.active and not (act.wind and act.wind > 0) then return true end
        return a.invulnerable_frames > 0 and at >= a.invulnerable_from and at < a.invulnerable_from + a.invulnerable_frames
    end
    function F.anyone_in(f, act)
        local d = act.dir
        for _, t in F.list(f.place) do
            if t ~= f and not t.dead and not t.hidden and F.hostile(f, t) and inside(f, act.a, f.pos.x, f.pos.z, d.x, d.z, t) then return true end
        end
        return false
    end
    -- One pass of a melee hitbox: whoever is in it and has not been struck by this action yet.
    function F.sweep(f, act)
        local a, d, at = act.a, act.dir, f.pos
        local ally = a.at_ally and act.heal_target
        if ally and not ally.dead then at = ally.pos end
        local damage, struck = nil, act.struck
        for _, t in F.list(f.place) do
            if not struck[t] and open(f, t) and inside(f, a, at.x, at.z, d.x, d.z, t) then
                if t.tomb then struck[t] = true F.poke(t, f)
                elseif F.untouchable(t) then
                    if not act.evaded[t] then act.evaded[t] = true emit("evade", t, f, act) end
                elseif a.max_targets <= 0 or act.count < a.max_targets then
                    struck[t] = true
                    act.count += 1
                    damage = damage or F.damage_of(f, a)
                    local dir = d
                    if a.area_radius > 0 then
                        local x, z = t.pos.x - at.x, t.pos.z - at.z
                        local n = sqrt(x * x + z * z)
                        if n > 1e-3 then dir = {x = x / n, y = 0, z = z / n} end
                    end
                    F.hit(f, t, a, {melee = true, damage = damage, dir = dir, act = act})
                    if f.dead or f.act ~= act then return end
                end
            end
        end
    end

    -- ---- a hit
    local ATTACK_GAIN = C.super_gain_milli_per_damage / 1000
    local TAKEN_GAIN = C.super_taken_milli_per_damage / 1000
    local function gain_super(f, n, rate)
        if f.dead or f.max_sg <= 0 then return end
        f.sg = min(f.max_sg, f.sg + n * rate * f.gauge_gain * f.max_sg / 300 * F.total(f, "super_gain"))
    end
    local function block_cost(src, a)
        if src and src.boss or a.is_special or a.super_cost > 0 then return S.block_stamina_skill end
        return (a.poise >= 2 or a.stamina_cost > 0) and S.block_stamina_unique or S.block_stamina_combo
    end
    function F.guarding(t) local act = t.act return act ~= nil and act.a.kind == 1 and act.phase == "active" end

    -- opts: percent (of the action's damage), damage (before armor, instead), dir, melee, shot, poise (level), status (false: none), no_push, no_block, no_chain, sure
    -- (an untouchable target is hit too), more (percent that adds to the others). Gives h, or nil when nothing landed.
    function F.hit(src, t, a, opts)
        opts = opts or {}
        a = ref(a)
        if not a or t.gone or t.dead or not opts.sure and not opts.melee and not opts.shot and F.untouchable(t) then return nil end
        local melee, shot = opts.melee or false, opts.shot
        local level = opts.poise or a.poise
        local poise = (C.poise_damage[level + 1] or 300) * (1 + (src.stats.strength or 0) / 100)
        if shot and shot.p.familiar then poise *= C.familiar_poise_percent / 100 end
        local dir = opts.dir
        if not dir then
            local x, z = t.pos.x - src.pos.x, t.pos.z - src.pos.z
            local n = sqrt(x * x + z * z)
            dir = n > 1e-3 and {x = x / n, y = 0, z = z / n} or {x = 1, y = 0, z = 0}
        end
        local hostile = F.hostile(src, t)
        local status
        if opts.status ~= nil then status = ref(opts.status) else status = ref(a.hit_status) end
        local h = {src = src, target = t, a = a, act = opts.act, melee = melee, shot = shot, dir = dir, level = level, poise = poise, hostile = hostile, status = status, more = opts.more or 0, bonus = 0,
            damage = opts.damage and opts.damage * (opts.percent or 100) / 100 or F.damage_of(src, a) * (opts.percent or 100) / 100, no_push = opts.no_push, no_chain = opts.no_chain or opts.echo, echo = opts.echo, opts = opts, push = a.push_distance, push_ticks = a.push_frames,
            taunt = a.taunt_ticks}
        emit("before_hit", h)
        if h.cancel or t.dead then return nil end
        local act = h.act or shot and shot.act or nil
        if act then act.contact = true end
        local contact = ref(a.contact_buff)
        if contact then F.buff(src, contact, src, {kind = "buff"}) end
        if t.dormant == true and hostile then t.dormant = false end

        if F.guarding(t) and not opts.no_block then
            local cost = F.tireless(t) and 0 or block_cost(src, a) * F.total(t, "block_cost")
            if t.stamina >= cost then
                t.stamina -= cost
                gain_super(t, h.damage * C.block_gauge_percent / 100, ATTACK_GAIN)
                h.blocked = true
                if melee and not src.boss and F.poise(src, poise * C.block_poise_percent / 100 * F.total(t, "block_poise")) then F.stun(src, nil, t) end
                t.riposte = F.now + C.riposte_ticks
                emit("block", h)
                return h
            end
            F.drop_act(t, "broken")
            emit("guard_broken", t, src)
        end
        -- A tower of a guard: a boss's front takes less.
        local guard = t.act and t.act.a.guard_cut_percent or 0
        if guard > 0 then
            local g = t.act.dir
            h.guard = -(dir.x * g.x + dir.z * g.z) >= cos((t.act.a.block_arc + 0.5) * math.pi / 4)
        end

        local hyper = max(t.act and t.act.a.hyperarmor_percent or 0, F.zone_best(t, "hyperarmor_percent", 0), F.total(t, "bonus_hyperarmor"))
        poise = h.poise * (100 + src.menace) / 100 * F.total(src, "poise_damage") * F.total(t, "poise_taken")
        local breaks = false
        if t.stun then t.poise = 0 elseif hyper <= 0 and not h.guard and not h.no_poise then breaks = F.poise(t, poise) end

        local n = h.damage
        if n > 0 then
            n = F.after_defense(n, t) * max(0, 100 - hyper) / 100
            local more = h.more + src.power
            if t.hp * 100 < t.max_hp * C.finisher_health_percent then more += a.execute_percent end
            if t.mark and hostile then more += t.mark.percent end
            local st = F.status(t)
            if st then
                local b = st.b
                more += b.sch_taken_more_percent
                if shot and shot.p.familiar then more += b.sch_familiar_more_percent end
                if b.holy_taken_percent > 0 and (a.required_class == 3 or F.own_move(src, a) and src.weapon.holy) then more += b.holy_taken_percent end
                local own = src.own_buff and src.buffs[src.own_buff]
                if own and own.b.asn_edge_percent > 0 and (own.b.asn_edge_need == "" or own.b.asn_edge_need == st.b.id) then more += own.b.asn_edge_percent end
            end
            n *= (100 + more) / 100
            if h.guard then n *= (100 - guard) / 100 end
        end
        if src.hit_bonus > 0 and not a.is_gauge_move then n += F.after_defense(src.hit_bonus, t) h.lightning = true end
        n += h.bonus
        n = n > 0 and max(1, n) or 0
        h.damage, h.killed = n, false
        h.barrier = F.take(t, n, src, true)
        emit("landed", h)

        if t.absorb and hostile then local e = t.buffs[t.absorb.id] if e then e.stored = (e.stored or 0) + n * t.absorb.absorb_percent / 100 end end
        for _, e in t.buffs do local thorns = e.b.thorns_status if thorns and hostile and not src.dead then F.buff(src, thorns, t, {kind = "status"}) end end
        if src.stagger > 0 then src.stagger = max(0, src.stagger - n * S.stagger_recovery_percent / 100) end
        if t.mark and t.mark.heal > 0 and hostile and not src.dead then F.heal(src, n * t.mark.heal / 100, src) end
        if src.hex and not src.hex.by.dead and hostile then
            local by = src.hex.by
            by.barrier = min(max(by.max_barrier, by.unit_data and by.unit_data.ward_max or 0), by.barrier + n * src.hex.percent / 100)
        end
        if src.leech > 0 and not src.dead then F.heal(src, n * src.leech / 100, src) end
        if not a.is_special and not a.is_gauge_move and a.super_cost <= 0 then src.mana = min(src.max_mana, src.mana + n * F.without_intelligence(src, a) * C.mana_gain_percent / 100 * F.total(src, "mana_gain")) end
        if not a.is_gauge_move and a.super_cost <= 0 then
            gain_super(src, n, ATTACK_GAIN)
            gain_super(t, n, TAKEN_GAIN)
            if src.surge > 0 then src.sg = min(src.max_sg, src.sg + src.surge) end
        end
        if a.interrupts and t.hp > 0 then h.interrupted = F.interrupt(t, src) end
        local stunned = breaks and t.hp > 0 and F.stun(t, nil, src)
        h.stunned = stunned
        if not h.no_push and t.hp > 0 and (stunned or t.stun or a.shoves) and h.push ~= 0 then
            local px, d = h.push, dir
            if px < 0 and shot and shot.p.speed == 0 then
                local x, z = t.pos.x - shot.pos.x, t.pos.z - shot.pos.z
                local far = sqrt(x * x + z * z)
                if far > 1e-3 then px, d = -min(-px, far / M), {x = x / far, y = 0, z = z / far} else px = 0 end
            end
            F.push(t, d, px, h.push_ticks)
        end
        if t.hp > 0 then
            if a.mark_percent > 0 then F.mark(t, a.mark_percent, a.mark_frames, a.mark_heal_percent, src) end
            if a.hex_frames > 0 and hostile then t.hex = {left = a.hex_frames, by = src, percent = a.hex_ward_percent} end
            if h.taunt > 0 and hostile then F.taunt(t, src, h.taunt) end
            if h.status then F.buff(t, h.status, src, {kind = "status", ticks = h.status_ticks})
            elseif src.touch and h.status ~= false and not (t.status and t.buffs[t.status]) then F.buff(t, src.touch, src, {kind = "status"}) end
            local own = src.own_buff and src.buffs[src.own_buff]
            if own and hostile and not h.no_chain then
                if own.b.hit_status then F.buff(t, own.b.hit_status, src, {kind = "status"}) end
                if own.b.hit_taunt_ticks > 0 then F.taunt(t, src, own.b.hit_taunt_ticks) end
            end
            if shot then
                local core = ref(shot.p.core_status)
                if core and shot.p.core_radius > 0 and U.dist(t.pos, shot.pos) <= shot.p.core_radius * M then F.buff(t, core, src, {kind = "status"}) end
            end
        end
        h.killed = t.hp <= 0
        emit("hit", h)
        if src.burst > 0 and hostile and not h.no_chain then F.blast(src, t.pos, C.status_burst_radius_px, a, {percent = src.burst, no_chain = true, skip = t}) end
        F.check(t, src)
        return h
    end

    -- Everyone hostile within `px` of a point is hit by `a`. opts as F.hit's, and skip = one who is not, limit = at most so many.
    function F.blast(src, pos, px, a, opts)
        opts = opts or {}
        local reach, n = px * M, 0
        for _, t in table.clone(F.list(src.place)) do
            if t ~= src and t ~= opts.skip and not t.dead and not t.hidden and F.hostile(src, t) then
                local x, z = t.pos.x - pos.x, t.pos.z - pos.z
                local r = reach + t.r
                if x * x + z * z <= r * r and not F.untouchable(t) then
                    local far = sqrt(x * x + z * z)
                    local o = table.clone(opts)
                    o.dir = opts.dir or far > 1e-3 and {x = x / far, y = 0, z = z / far} or nil
                    F.hit(src, t, a, o)
                    n += 1
                    if opts.limit and n >= opts.limit then break end
                end
            end
        end
        emit("blast", src, pos, px, a)
        return n
    end

    -- ---- damage, by whatever way it comes
    -- Barrier first, then Health; `late`: worn plate turns a share into Delayed damage. Gives what the Barrier took.
    function F.take(t, n, src, late, soft)
        if n <= 0 or t.dead or t.no_harm then return 0 end
        local absorbed = min(t.barrier, n)
        t.barrier -= absorbed
        local rest = n - absorbed
        if late and t.glancing > 0 and rest > 0 then
            local slow = rest * t.glancing / 100
            if t.stagger <= 0 then t.stagger_wait = S.stagger_interval_ticks end
            t.stagger += slow
            t.stagger_by = src
            rest -= slow
        end
        t.hp = max(0, t.hp - rest)
        if src and src ~= t then t.hurt_by, t.hurt_at = src, F.now end
        if not soft then t.barrier_wait = S.barrier_delay_ticks end
        for id, e in t.buffs do
            if e.b.crack_percent > 0 then
                e.cracked = (e.cracked or 0) + rest
                if e.cracked >= t.max_hp * e.b.crack_percent / 100 then F.unbuff(t, id) end
            end
        end
        return absorbed
    end
    -- opts: kind ("dot", "hazard", ...), true_damage (no armor), percent (amount is a share of max Health), soft (the Barrier's wait goes on)
    function F.hurt(t, amount, src, opts)
        opts = opts or {}
        if t.dead or t.gone or (t.safe or t.no_harm) and opts.kind ~= "stagger" then return 0 end
        if opts.percent then amount = t.max_hp * amount / 100 end
        local n = opts.true_damage and amount or F.after_defense(amount, t)
        if n <= 0 then return 0 end
        F.take(t, n, src, false, opts.soft)
        emit("hurt", t, n, src, opts)
        F.check(t, src)
        return n
    end
    function F.check(t, src)
        if t.hp > 0 or t.dead then return end
        if F.ask("before_ko", t, src) then t.hp = max(1, t.hp) return end
        F.ko(t, src or t.hurt_by)
    end

    -- ---- healing
    function F.heal(t, amount, src, opts)
        if t.dead or t.gone or amount <= 0 then return 0 end
        local h = {target = t, amount = amount * F.total(t, "heal_taken"), src = src, a = opts and opts.a}
        emit("before_heal", h)
        local n = min(t.max_hp - t.hp, h.amount)
        if n > 0 then t.hp += n end
        h.healed = max(0, n)
        h.over = h.amount - h.healed
        if opts and opts.a or n >= 1 then emit("heal", t, h.healed, src, h) end
        return h.healed
    end
    local function low(t, n, a) return a and a.low_heal_bonus_percent > 0 and t.hp * 100 < t.max_hp * C.low_heal_health_percent and n * (100 + a.low_heal_bonus_percent) / 100 or n end
    function F.heal_near(src, pos, px, amount, with_self, a)
        local reach = px * M
        for _, t in F.list(src.place) do
            if not t.dead and (t == src and with_self or t ~= src and not F.hostile(src, t)) then
                local x, z = t.pos.x - pos.x, t.pos.z - pos.z
                if x * x + z * z <= reach * reach then F.heal(t, low(t, amount, a), src, {a = a}) end
            end
        end
        emit("heal_wave", src, pos, px, a)
    end
    -- The friend a heal goes to: the one aimed at, else its caster.
    function F.heal_target(f, a, dir)
        if a.heal <= 0 and not a.at_ally then return nil end
        if a.heal_lowest then
            local best, share = f, f.hp / f.max_hp
            for _, t in F.list(f.place) do
                if t ~= f and not t.dead and not F.hostile(f, t) and U.dist(f.pos, t.pos) <= C.heal_aim_range_px * M and t.hp / t.max_hp < share then best, share = t, t.hp / t.max_hp end
            end
            return best
        end
        if not dir then return f end
        local reach, best, most = (a.heal_range > 0 and a.heal_range or C.heal_aim_range_px) * (100 + a.heal_range_percent) / 100 * M, f, C.heal_aim_min_permille / 1000
        for _, t in F.list(f.place) do
            if t ~= f and not t.dead and not F.hostile(f, t) then
                local x, z = t.pos.x - f.pos.x, t.pos.z - f.pos.z
                local far = sqrt(x * x + z * z)
                local c = far > 1e-3 and (x * dir.x + z * dir.z) / far or 1
                if far <= reach and c >= most then best, most = t, c end
            end
        end
        return best
    end
    function F.cast_heal(f, a, percent, who)
        local n = F.heal_of(f, a, a.heal) * (percent or 100) / 100
        who = who and not who.dead and who or f
        if not (a.heal_others_only and who == f) then F.heal(who, low(who, n, a), f, {a = a}) end
        if a.heal_radius > 0 then F.heal_near(f, f.pos, a.heal_radius, n, false, a) end
        return n
    end

    -- ---- falling and rising
    function F.ko(t, by)
        if t.dead then return end
        F.drop_act(t, "ko")
        t.dead, t.hp, t.stun, t.queued, t.push_on, t.stagger, t.barrier, t.poise, t.mark, t.hex = true, 0, nil, nil, nil, 0, 0, 0, nil, nil
        for id in t.buffs do F.unbuff(t, id) end
        table.clear(t.cast_hold)
        if t.player and t.tombstone ~= false then
            for _, o in F.list(t.place) do if o ~= t and o.player and not o.dead and not F.hostile(o, t) then t.tomb = C.tombstone_hits break end end
        end
        emit("ko", t, by)
    end
    -- A friend's hit on the tombstone.
    function F.poke(t, by)
        if not t.tomb then return end
        t.tomb -= 1
        emit("tomb", t, by, t.tomb)
        if t.tomb <= 0 then F.revive(t, C.revive_health_percent, C.revive_grace_ticks, by) end
    end
    function F.revive(t, percent, safe, by)
        t.dead, t.tomb = false, nil
        t.hp = max(1, floor(t.max_hp * (percent or 100) / 100))
        t.safe = safe or nil
        F.recount(t)
        emit("revive", t, by)
    end

    -- ---- threat is kept by the AI
    local AI
    function F.taunt(t, by, ticks)
        if AI == nil then local ok, m = pcall(require, "ai") AI = ok and type(m) == "table" and m or false end
        if AI and AI.taunt then AI.taunt(t, by, ticks) end
        emit("taunt", t, by, ticks)
    end

    -- A push goes on by itself; the walls stop it.
    function F.push(t, dir, px, ticks)
        if t.boss or t.still or px == 0 then return false end
        local n = sqrt(dir.x * dir.x + dir.z * dir.z)
        if n < 1e-4 then return false end
        ticks = max(1, ticks or 8)
        local v = px * M / (ticks / 60) / n
        t.push_on = {x = dir.x * v, z = dir.z * v, left = ticks}
        return true
    end
end
