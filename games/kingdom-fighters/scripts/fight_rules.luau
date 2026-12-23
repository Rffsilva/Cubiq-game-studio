-- world: none
-- The numbers of a fight: what a fighter has, what an action costs and deals (combat_sim.gd, stat_rules.gd, armor_data.gd).
local DB = require("db")
local floor, min, max = math.floor, math.min, math.max
local S = require("d_defaults").StatRules
local C = DB.get("sim_config")
local CLASS_STAT = {"strength", "intelligence", "spirit", "dexterity"}     -- ActionData.WeaponClass 1..4
local CLASS_FLAG = {"melee", "magic", "holy", "ranged"}
local SCHOOL_STAT = {[0] = "strength", "dexterity", "intelligence", "spirit"} -- WeaponData.School
local ARMOR_STATS = {[0] = {}, {"strength"}, {"intelligence"}, {"dexterity"}, {"spirit"}, {"strength", "dexterity"}, {"strength", "spirit"},
    {"strength", "intelligence"}, {"intelligence", "dexterity"}, {"intelligence", "spirit"}, {"dexterity", "spirit"}}
-- AttributeData.Effect: only those no other has replaced.
local FX = {LEECH = 0, HASTE = 2, SURGE = 5, BULWARK = 10, HEALTH = 11, SPEED = 16, POISE = 24, HEALING = 34, MANA = 39, REGROWTH = 40, POWER = 47, REFILL = 48}
local NONE = {}
local SLOTS = {"helm", "gloves", "chest", "pants"}

return function(F)
    F.S, F.C, F.FX = S, C, FX
    local function ref(a) if type(a) == "string" then return DB.ref(a) end return a or nil end
    F.ref = ref

    -- ---- gear
    local kinds
    local function kind_of(code)
        if not kinds then
            kinds = {}
            local list = DB.get("attributes/attribute_table").attributes
            local by = {}
            for _, a in list do by[a.id] = a end
            for i, a in list do
                local k = a
                while (k.retired_into or "") ~= "" and by[k.retired_into] do k = by[k.retired_into] end
                kinds[i - 1] = k
            end
        end
        return kinds[floor(code / 3)], code % 3 + 1
    end
    local function sum(item, effect)
        local n = 0
        for _, code in item and item.attributes or NONE do
            local a, size = kind_of(code)
            if a and (a.effect or 0) == effect then n += a.values[size] or 0 end
        end
        if n > 0 and item.two_handed then n = floor(n * 1.2 + 0.5) end
        return n
    end
    F.attribute = sum
    local function level_percent(item) return 100 + 5 * (item and item.gear_level or 0) end
    local function scaled(piece, value, stats)
        if value == 0 then return 0 end
        local need, points = ARMOR_STATS[piece.armor_type] or NONE, 0
        for _, k in need do points += stats[k] or 0 end
        local growth = #need > 0 and 1 + points / #need * piece.scaling / 10000 or 1
        return value * growth * level_percent(piece) / 100 * (100 + sum(piece, FX.BULWARK)) / 100
    end
    local function wears(piece, stats)
        for _, k in ARMOR_STATS[piece.armor_type] or NONE do if (stats[k] or 0) < piece.requirement then return false end end
        return true
    end

    -- What the spec leaves out is worked out here; what gear gives is always worked out here.
    function F.measure(f, spec)
        local stats, lvl = f.stats, max(f.level, 1)
        local race = spec.race_data
        local past = min(lvl, S.max_level) - 1 + max(lvl - S.max_level, 0)
        local defense, barrier, glancing, percent, health, speed, mana, regrowth, refill = 0, 0, 0, 0, 0, 0, 0, 0, 0
        local gear = spec.armor or NONE
        for _, k in SLOTS do
            local p = ref(gear[k])
            if p and wears(p, stats) then
                defense += scaled(p, p.defense, stats)
                barrier += scaled(p, p.barrier, stats)
                glancing += scaled(p, p.glancing_percent, stats)
                percent += scaled(p, p.health_percent, stats)
                health += sum(p, FX.HEALTH)
                speed += sum(p, FX.SPEED)
                mana += sum(p, FX.MANA)
                regrowth += sum(p, FX.REGROWTH) / 1000
                refill += sum(p, FX.REFILL)
            end
        end
        -- The sheet has already added its gear up.
        if type(gear.defense) == "number" then defense, barrier, glancing = gear.defense, gear.barrier or 0, gear.delayed_percent or 0 end
        local w = f.weapon
        f.leech, f.haste, f.surge = sum(w, FX.LEECH), sum(w, FX.HASTE), sum(w, FX.SURGE)
        f.menace, f.mending, f.power = sum(w, FX.POISE), sum(w, FX.HEALING), sum(w, FX.POWER)
        f.defense, f.base_barrier, f.glancing = floor(defense + 0.5), floor(barrier + 0.5), floor(glancing + 0.5)
        local r = race or NONE
        f.base_hp = spec.hp or max(1, floor((200 + S.health_per_level * past + health + (stats.vitality or 0) * S.health_per_point) * (100 + percent) / 100 * (r.health_percent or 100) / 100))
        f.base_mana = spec.mana or floor((100 + past + (stats.intelligence or 0) * S.mana_per_point + mana) * (r.mana_percent or 100) / 100)
        f.base_stamina = spec.stamina or S.stamina_base + (stats.dexterity or 0) * S.stamina_per_point
        f.max_sg = f.super_gauge and floor((300 + (stats.spirit or 0) * 4) * (r.spirit_percent or 100) / 100) or 0
        f.dmg = spec.dmg or r.damage_percent or 100
        f.base_speed = (spec.speed or 260 * (r.speed_percent or 100) / 100) + (spec.speed and 0 or speed)
        f.health_rate = spec.health_regen_milli and spec.health_regen_milli / 1000 or (f.regen and f.base_hp / S.health_regen_seconds or 0) + regrowth
        f.mana_rate = spec.mana_regen_milli and spec.mana_regen_milli / 1000 or f.base_mana / S.mana_regen_seconds * (100 + refill) / 100
        f.dodge_percent, f.dodge_distance = r.dodge_percent or 100, r.dodge_distance_percent or 100
        f.taken = r.damage_taken_percent or 100
        f.rage, f.rage_below = r.rage_damage_percent or 100, r.rage_below_health_percent or 0
        f.touch = ref(r.touch_status)
        f.gauge_gain = 1 + (S.super_gain_percent_at_first_level / 100 - 1) * max(0, S.max_level - 1 - past) / (S.max_level - 1)
        local u = f.unit_data
        f.base_poise = ((u and u.poise_max or 0) > 0 and u.poise_max or f.player and C.player_poise_max or C.rank_poise_max[f.rank + 1] or 300) * (1 + C.coop_poise_percent_per_player / 100 * (max(1, f.party or 1) - 1)) * (1 + (stats.strength or 0) / 100)
    end

    -- ---- moves
    -- The weapon with the moves of the form its bearer has taken, if any.
    local forms = setmetatable({}, {__mode = "k"})
    function F.weapon(f)
        local w = f.weapon
        local form = f.form_moves
        if not form then return w end
        local by = forms[w]
        if not by then by = {} forms[w] = by end
        local c = by[form]
        if not c then
            c = DB.copy(w, {light_attack = form.light_attack or w.light_attack, medium_attack = form.medium_attack or w.medium_attack, heavy_attack = form.heavy_attack or w.heavy_attack,
                unique = form.unique or w.unique, defense = form.defense or w.defense})
            by[form] = c
        end
        return c
    end
    local MOVE = {combo = true, unique = true, block = true}
    function F.learn_moves(f)
        f.own_moves = {}
        for _, w in {f.weapon, F.weapon(f)} do
            for _, k in {"light_attack", "medium_attack", "heavy_attack", "unique", "defense"} do local a = ref(w[k]) if a then f.own_moves[a.id] = true end end
        end
    end
    -- A weapon's own move (also one a tree or a cut has rewritten) deals the weapon's damage.
    local function own(f, a) return f.own_moves[a.id] or f.act ~= nil and f.act.a == a and MOVE[f.act.slot or 0] and not a.is_special and a.required_class == 0 and a.damage == 0 end
    F.own_move = own
    local function type_stats(f, a)
        local w = f.weapon
        if own(f, a) then
            local one, two
            for i, flag in CLASS_FLAG do if w[flag] then if one then two = CLASS_STAT[i] else one = CLASS_STAT[i] end end end
            if one and two then return one, two end
            return one or SCHOOL_STAT[w.school] or "strength"
        end
        local c, one, two, n = a.required_class, nil, nil, 0
        for _, k in CLASS_STAT do
            if a["requires_" .. k] > 0 then n += 1 if one then two = k else one = k end end
        end
        if n == 2 and (c == 0 or CLASS_STAT[c] == one or CLASS_STAT[c] == two) then return one, two end
        if c > 0 then return CLASS_STAT[c] end
        local best, most = nil, 0
        for _, k in CLASS_STAT do if a["requires_" .. k] > most then best, most = k, a["requires_" .. k] end end
        if not best and a.own_scaling then
            local top = -1
            for _, k in CLASS_STAT do
                local v = (a.own_scaling[k] or 0) * (1 + (f.stats[k] or 0))
                if v > top then best, top = k, v end
            end
        end
        return best
    end
    F.type_stats = type_stats
    local function grown(f, one, two, skip)
        local s = f.stats
        local function p(k) return k == skip and 0 or s[k] or 0 end
        if two then return (1 + (p(one) + p(two)) * S.hybrid_damage_tenths_per_point / 1000) * S.hybrid_base_percent / 100 end
        if one then return 1 + p(one) * S.school_damage_tenths_per_point / 1000 end
        return 1
    end
    local function held(f, class) return f.weapon[CLASS_FLAG[class]] end
    function F.has_class(f, a) local c = a.required_class return c == 0 or f.boss or f.unit_data ~= nil or held(f, c) or false end
    local function spell(f, a)
        local c = a.required_class
        if c ~= 2 and c ~= 3 then return 1 end
        return 1 + (held(f, c) and f.weapon.spell_power or 0) * a.spell_power_percent * S.spell_power_tenths_per_point / 100 / 1000
    end
    local function gear(f, a) local c = a.required_class return (own(f, a) or c > 0 and held(f, c)) and level_percent(f.weapon) / 100 or 1 end
    function F.cast_power(a) return a.cast_shape == 1 and 1 + C.cast_power_percent_per_second / 100 * a.startup / 60 or 1 end

    local function part(f, a, whole)
        local w, c, one, two = f.weapon, a.required_class, type_stats(f, a)
        local n = 0
        if own(f, a) or c == 1 or c == 4 then
            if c > 0 and not held(f, c) and not f.unit_data then return 0 end
            n = floor(w.damage * a.damage_percent / 100 + 0.5) * level_percent(w) / 100
        elseif a.damage > 0 then n = a.damage * spell(f, a) * gear(f, a) end
        return n * grown(f, one, two)
    end
    -- What a hit of this action deals before the target's armor.
    function F.damage_of(f, a)
        local n = part(f, a)
        local two = ref(a.part2)
        if two then n += part(f, two) end
        if n <= 0 then return 0 end
        n *= F.cast_power(a)
        if (a.is_special or a.super_cost > 0) and not f.boss then n *= (a.super_cost > 0 and S.super_damage_percent or S.special_damage_percent) / 100 end
        n *= f.dmg / 100 * F.total(f, "damage")
        if f.rage > 100 and f.hp * 100 < f.max_hp * f.rage_below then n *= f.rage / 100 end
        if f.form_moves and own(f, a) then n *= f.form_percent / 100 end
        return n
    end
    function F.without_intelligence(f, a)
        local one, two = type_stats(f, a)
        if one ~= "intelligence" and two ~= "intelligence" then return 1 end
        return grown(f, one, two, "intelligence") / grown(f, one, two)
    end
    function F.heal_of(f, a, base)
        local one, two = type_stats(f, a)
        if not two then one = "spirit" end
        local c = a.required_class
        return base * F.cast_power(a) * spell(f, a) / ((c == 2 or c == 3) and S.heal_spell_power_base_permille / 1000 or 1) * grown(f, one, two) * gear(f, a) * (100 + f.mending) / 100 * F.total(f, "healing")
    end
    function F.after_defense(n, t) return n * C.defense_scale / (C.defense_scale + max(0, t.defense * F.total(t, "defense"))) * t.taken / 100 * F.total(t, "taken") * (100 - F.zone_best(t, "guard_percent", 0)) / 100 end

    -- ---- costs
    function F.tireless(f) return f.boss or f.tireless or false end
    function F.mana_cost(f, a)
        if a.mana_cost <= 0 or f.free_skills or f.base_mana <= 0 and f.unit_data then return 0 end
        local n = a.mana_cost
        if a.is_special then n *= f.spell_cost / 100 * F.total(f, "mana_cost") end
        return n
    end
    function F.stamina_cost(f, a)
        if F.tireless(f) then return 0 end
        if a.kind == 1 then return S.block_min_stamina end
        if a.kind == 2 then return a.stamina_cost * 100 / f.dodge_percent * F.total(f, "dodge_cost") end
        return a.stamina_cost
    end
    function F.super_cost(f, a) return a.super_cost <= 0 and 0 or f.free_supers and 0 or a.super_cost * a.super_cost_percent * F.total(f, "super_cost") end

    -- ---- changes by name: F.mod(f, "speed", "my rule", 1.2, ticks60). Factors multiply; "bonus_" keys add.
    function F.mod(f, key, name, value, ticks)
        local list = f.mods[key]
        if not list then
            if value == nil then return end
            list = {}
            f.mods[key] = list
        end
        list[name] = value ~= nil and {value, ticks and F.now + ticks} or nil
        f.total[key] = nil
    end
    function F.total(f, key)
        local t = f.total[key]
        if t then return t end
        local add = string.sub(key, 1, 6) == "bonus_"
        t = add and 0 or 1
        local due
        for name, m in f.mods[key] or NONE do
            if m[2] and m[2] <= F.now then f.mods[key][name] = nil
            else
                t = add and t + m[1] or t * m[1]
                if m[2] and (not due or m[2] < due) then due = m[2] end
            end
        end
        f.total[key] = t
        if due then f.expire = min(f.expire, due) end
        return t
    end
end
