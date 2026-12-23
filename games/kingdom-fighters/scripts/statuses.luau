-- world: none
-- Buffs and statuses. One status (from a foe) and one buff (one's own) at a time, a new one takes the old one's place,
-- as in the original; kind "extra" stands beside them. Also: poise and stun, regeneration, Barrier, Delayed damage, marks.
local DB = require("db")
local floor, min, max = math.floor, math.min, math.max

return function(F)
    local S, C, emit = F.S, F.C, F.emit
    -- Everything the buffs change is worked out once when one comes or goes.
    local function recount(f)
        local speed, action, taken, hp, mana = 1, 1, 1, 1, 1
        f.rooted, f.spell_cost, f.cooldown_cut, f.form_moves, f.form_percent, f.form, f.hit_bonus, f.poise_bonus = false, 100, 0, nil, 100, nil, 0, 0
        f.dealt, f.absorb, f.combo_shots, f.burst = 1, nil, 0, 0
        for id, e in f.buffs do
            local b = e.b
            speed *= b.move_speed_percent / 100
            action *= b.action_speed_percent / 100
            taken *= b.damage_taken_percent / 100
            hp *= b.max_health_percent / 100
            f.dealt *= b.damage_dealt_percent / 100
            if b.rooted then f.rooted = true end
            f.spell_cost = f.spell_cost * b.spell_cost_percent / 100
            f.cooldown_cut += b.cooldown_cut_percent
            f.hit_bonus += b.hit_bonus_damage
            f.poise_bonus += b.poise_bonus
            f.combo_shots += b.combo_shots
            f.burst = max(f.burst, b.burst_percent)
            if b.absorb_percent > 0 then f.absorb = b end
            if b.form_moves then f.form, f.form_moves, f.form_percent = id, F.ref(b.form_moves), b.form_damage_percent end
        end
        local function set(key, v) F.mod(f, key, "buffs", v ~= 1 and v or nil) end
        set("speed", speed) set("action_speed", action) set("taken", taken) set("max_hp", hp) set("damage", f.dealt)
        if f.form_moves ~= f.form_was then f.form_was = f.form_moves F.learn_moves(f) end
        F.limits(f)
    end
    -- The bars' ends, after anything that moves them.
    function F.limits(f)
        local was = f.max_hp
        f.max_hp = max(1, floor(f.base_hp * F.total(f, "max_hp") + F.total(f, "bonus_max_hp")))
        f.max_mana = floor(f.base_mana * F.total(f, "max_mana"))
        f.max_stamina = floor(f.base_stamina * F.total(f, "max_stamina"))
        f.max_barrier = floor(f.base_barrier * F.total(f, "max_barrier") + F.total(f, "bonus_barrier"))
        f.poise_max = f.base_poise * F.total(f, "poise") + f.poise_bonus * C.poise_buff_step
        if was and f.max_hp > was and not f.dead then f.hp += f.max_hp - was end
        f.hp, f.mana, f.stamina = min(f.hp, f.max_hp), min(f.mana, f.max_mana), min(f.stamina, f.max_stamina)
    end

    local function drop(f, id, why)
        local e = f.buffs[id]
        if not e then return end
        f.buffs[id] = nil
        if e.b.rooted then f.root_immune = C.root_immunity_frames end
        recount(f)
        if e.b.absorb_percent > 0 and e.stored and not f.dead then
            local a = F.ref(e.b.shock_action)
            if a then F.blast(f, f.pos, a.area_radius, a, {damage = e.stored, no_chain = true}) end
        end
        emit("unbuff", f, e.b, why)
    end
    function F.unbuff(f, id) drop(f, type(id) == "table" and id.id or id, "ended") end
    function F.has(f, id) local e = f.buffs[id] return e and e.left > 0 and e or nil end
    function F.status(f) return f.status and f.buffs[f.status] or nil end

    -- opts: {ticks = 60ths, kind = "status" | "buff" | "extra", longer = percent}
    function F.buff(t, b, src, opts)
        b = F.ref(b)
        if not b or not t or t.gone or t.dead then return false end
        local kind = opts and opts.kind or (src and src ~= t and F.hostile(src, t)) and "status" or (b.dot_damage > 0 or b.rooted) and "status" or "buff"
        local ticks = opts and opts.ticks or b.duration
        if kind == "status" then
            if b.rooted and ((t.root_immune or 0) > 0 or t.boss) or b.id == "staggered" and t.boss or F.total(t, "bonus_steady") > 0 then return false end
            for _, e in t.buffs do if e.b.clr_no_control and (b.rooted or b.move_speed_percent < 100 or b.id == "stunned") then return false end end
            ticks *= max(0, 100 - t.rank * C.status_rank_cut_percent) / 100 * (100 + (opts and opts.longer or 0)) / 100 * F.total(t, "status_time") * (src and F.total(src, "status_length") or 1)
        elseif kind == "buff" then ticks *= F.total(t, "buff_time") end
        if ticks <= 0 then return false end
        local slot = kind == "status" and "status" or kind == "buff" and "own_buff" or nil
        if slot and t[slot] and t[slot] ~= b.id and t.buffs[t[slot]] then drop(t, t[slot], "replaced") end
        if slot then t[slot] = b.id end
        local old = t.buffs[b.id]
        t.buffs[b.id] = {b = b, left = ticks, by = src, kind = kind, dot = old and old.dot or b.dot_interval, stored = old and old.stored}
        recount(t)
        if b.refill_dodge_percent > 0 then t.stamina = min(t.max_stamina, t.stamina + t.max_stamina * b.refill_dodge_percent / 100) end
        emit("buff", t, b, src)
        return true
    end

    -- ---- poise and stun
    function F.stun_ticks(t)
        if t.boss then return 0 end
        return t.player and C.player_stun_frames or C.rank_stun_frames[t.rank + 1] or 0
    end
    function F.stun(t, ticks, src)
        if t.boss or t.dead or (t.stun_immune or 0) > 0 or t.stun or F.total(t, "bonus_steady") > 0 then return false end
        ticks = ticks or F.stun_ticks(t)
        if ticks <= 0 then return false end
        F.interrupt(t, src)
        F.drop_act(t, "stunned")
        t.queued, t.stun, t.poise = nil, ticks, 0
        emit("stun", t, ticks, src)
        return true
    end
    function F.interrupt(t, src)
        local act = t.act
        if not act or act.a.cast_shape == 0 or act.phase == "recovery" or not act.a.interruptible then return false end
        if act.a.cast_shape == 1 and act.phase ~= "startup" then return false end
        if act.cd then t.cd[act.cd] = max(t.cd[act.cd] or 0, C.interrupt_lock_frames) end
        t.queued = nil
        F.drop_act(t, "interrupted")
        emit("interrupted", t, act, src)
        return true
    end
    function F.poise(t, n)
        if t.boss or (t.stun_immune or 0) > 0 then return false end
        t.poise += n
        t.poise_wait = C.poise_drain_delay_frames
        return t.poise >= t.poise_max
    end

    -- ---- marks and hexes (each a single one of its kind)
    function F.mark(t, percent, ticks, heal, src)
        local m = t.mark
        if m and (m.percent > percent or m.percent == percent and m.left >= ticks) then return end
        t.mark = {percent = percent, left = ticks, heal = heal or 0, by = src}
        emit("mark", t, src, percent)
    end

    -- ---- a tick of `n` 60ths
    function F.advance_body(f, n)
        local dt = n / 60
        if F.now >= f.expire then f.expire = math.huge table.clear(f.total) F.limits(f) end
        if f.stun then
            f.stun -= n
            if f.stun <= 0 then
                f.stun = nil
                f.stun_immune = f.player and C.player_stun_immunity_frames or C.rank_stun_immunity_frames[f.rank + 1]
                emit("stun_end", f)
            end
        elseif f.stun_immune then f.stun_immune -= n if f.stun_immune <= 0 then f.stun_immune = nil end end
        if f.root_immune then f.root_immune -= n if f.root_immune <= 0 then f.root_immune = nil end end
        if f.safe then f.safe -= n if f.safe <= 0 then f.safe = nil end end
        if f.mark then f.mark.left -= n if f.mark.left <= 0 then f.mark = nil end end
        if f.hex then f.hex.left -= n if f.hex.left <= 0 then f.hex = nil end end
        if next(f.buffs) then
            for id, e in f.buffs do
                e.left -= n
                local b = e.b
                if b.dot_damage > 0 then
                    e.dot -= n
                    if e.dot <= 0 then
                        e.dot += b.dot_interval
                        F.hurt(f, b.dot_damage * (e.scale or 1), e.by, {kind = "dot", status = id})
                        if f.dead then return end
                    end
                end
                if e.left <= 0 then drop(f, id, "ended") end
            end
        end
        if f.stagger > 0 then
            f.stagger_wait -= n
            if f.stagger_wait <= 0 then
                f.stagger_wait = S.stagger_interval_ticks
                local bite = min(f.stagger, max(f.stagger * S.stagger_tick_percent / 100, S.stagger_min_tick_damage))
                f.stagger -= bite
                F.hurt(f, bite, f.stagger_by, {kind = "stagger", true_damage = true, soft = true})
                if f.dead then return end
            end
        end
        if (f.poise_wait or 0) > 0 then f.poise_wait -= n elseif f.poise > 0 then f.poise = max(0, f.poise - C.poise_drain_per_second * dt) end
        for slot, left in f.cd do
            left -= n * (1 + f.cooldown_cut / 100) * F.total(f, "cooldown")
            f.cd[slot] = left > 0 and left or nil
        end
        if f.dead then return end -- the fallen get nothing back
        if f.hp < f.max_hp and f.health_rate > 0 then f.hp = min(f.max_hp, f.hp + f.health_rate * F.total(f, "health_regen") * dt) end
        if f.mana < f.max_mana then f.mana = min(f.max_mana, f.mana + f.mana_rate * (1 + f.cooldown_cut / 100) * F.total(f, "mana_regen") * dt) end
        if f.stamina < f.max_stamina then
            local a = f.act and f.act.a
            if not a or a.stamina_cost <= 0 and a.kind ~= 1 then
                f.stamina = min(f.max_stamina, f.stamina + f.max_stamina / S.stamina_regen_seconds * F.zone_best(f, "refill_percent", 100) / 100 * F.total(f, "stamina_regen") * dt)
            end
        end
        if f.max_barrier > 0 or f.barrier > 0 then
            if (f.barrier_wait or 0) > 0 then f.barrier_wait -= n
            elseif f.barrier < f.max_barrier then f.barrier = min(f.max_barrier, f.barrier + f.max_barrier / S.barrier_refill_ticks * n * F.total(f, "barrier_regen")) end
        end
        if f.free_skills then f.mana = f.max_mana table.clear(f.cd) end
        if f.free_supers then f.sg = f.max_sg end
    end
    F.recount = recount
end
