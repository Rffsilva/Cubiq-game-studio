-- world: none
-- The numbers of a fighter's sheet in whole numbers, as the original counts them. Pure: no player, no saving.
-- `st` is any table with level, the six stats by key, and optionally weapon, helm, gloves, chest, pants (items as gear_items bakes them),
-- race, unit (RaceData, UnitData), party (size), deep_levels, max_health, max_mana, specials, supers.
local DB = require("db")
local U = require("units")
local div = U.div
local Rules = {}
local R = require("d_defaults").StatRules
Rules.R = R
Rules.KEYS = {"strength", "intelligence", "dexterity", "spirit", "carry_weight", "vitality"}
Rules.NAMES = {strength = "Strength", intelligence = "Intelligence", dexterity = "Agility", spirit = "Spirit", carry_weight = "Carry Weight", vitality = "Health"}
Rules.SHORT = {strength = "Str", intelligence = "Int", dexterity = "Agi", spirit = "Spirit"}
Rules.SCHOOLS = {"strength", "intelligence", "dexterity", "spirit"}
Rules.SLOTS = {"weapon", "helm", "gloves", "chest", "pants"}
Rules.ARMOR = {"helm", "gloves", "chest", "pants"}
Rules.CLASS_NAMES = {[0] = "Neutral", "Melee", "Magic", "Holy", "Ranged"}
Rules.CLASS_STAT = {"strength", "intelligence", "spirit", "dexterity"}
Rules.TYPE_STATS = {[0] = {}, {"strength"}, {"intelligence"}, {"dexterity"}, {"spirit"}, {"strength", "dexterity"}, {"strength", "spirit"},
    {"strength", "intelligence"}, {"intelligence", "dexterity"}, {"intelligence", "spirit"}, {"dexterity", "spirit"}}
Rules.TYPE_NAMES = {[0] = "Untyped", "Plate", "Arcane", "Duelist", "Vestments", "Brigandine", "Templar Mail", "Barkhide", "Shadowweave", "Runecloth", "Pilgrim Wraps"}
local SCHOOL_STAT = {[0] = "strength", "dexterity", "intelligence", "spirit"}

-- The original's dungeon dice (32 bits), so the same seed gives the same chest.
local Rng = {}
Rng.__index = Rng
local band, bxor, lshift, rshift = bit32.band, bit32.bxor, bit32.lshift, bit32.rshift
local function mul32(a, b)
    local ah, al = rshift(a, 16), band(a, 0xffff)
    return (ah * b % 65536 * 65536 + al * b) % 4294967296
end
local function mix(v)
    local x = (mul32(v % 4294967296, 2654435761) + 1013904223) % 4294967296
    x = mul32(bxor(x, rshift(x, 15)), 2246822519)
    x = bxor(x, rshift(x, 13))
    return x == 0 and 1 or x
end
function Rules.rng(seed) return setmetatable({s = mix(seed)}, Rng) end
function Rng.next(r)
    local x = r.s
    x = bxor(x, lshift(x, 13))
    x = bxor(x, rshift(x, 17))
    x = bxor(x, lshift(x, 5))
    r.s = x
    return x
end
function Rng.range(r, lo, hi) return hi <= lo and lo or lo + r:next() % (hi - lo + 1) end
function Rng.chance(r, percent) return r:next() % 100 < percent end
function Rng.pick(r, list) return list[r:next() % #list + 1] end
-- 0-based index drawn by weight.
function Rng.weighted(r, list, from, count)
    from = from or 1
    count = count or #list
    local total = 0
    for i = from, from + count - 1 do total += list[i] end
    local roll = r:next() % math.max(total, 1)
    for i = from, from + count - 1 do
        roll -= list[i]
        if roll < 0 then return i - from end
    end
    return 0
end

-- Attributes: a code is kind * 3 + size (0 Small, 1 Medium, 2 Large).
local TABLE = DB.get("attributes/attribute_table")
Rules.ATTRIBUTES = TABLE
function Rules.attribute(code) return TABLE.attributes[div(code, 3) + 1], code % 3 end
local by_id = {}
for i, a in TABLE.attributes do by_id[a.id] = i - 1 end
function Rules.canonical(code)
    local a, size = Rules.attribute(code)
    for _ = 1, 8 do
        if a.retired_into == "" or not by_id[a.retired_into] then break end
        code = by_id[a.retired_into] * 3 + size
        a = Rules.attribute(code)
    end
    return code
end
function Rules.attribute_sum(item, effect)
    if not item or not item.attributes then return 0 end
    local total = 0
    for _, code in item.attributes do
        local a, size = Rules.attribute(code)
        if a.effect == effect then total += a.values[size + 1] end
    end
    if total > 0 and item._class == "WeaponData" and item.two_handed then total = div(total * TABLE.two_handed_percent + 50, 100) end
    return total
end

function Rules.level_percent(item) return 100 + DB.get("loot/jewel_table").percent_per_level * (item.gear_level or 0) end

-- Weapons.
local TYPES = {{1, "melee"}, {4, "ranged"}, {2, "magic"}, {3, "holy"}}
function Rules.types(w)
    local out = {}
    for _, t in TYPES do if w[t[2]] then table.insert(out, t[1]) end end
    return out
end
function Rules.has_type(w, class)
    for _, t in TYPES do if t[1] == class then return w[t[2]] == true end end
    return false
end
function Rules.school_stats(w)
    local ts = Rules.types(w)
    if #ts == 2 then return {Rules.CLASS_STAT[ts[1]], Rules.CLASS_STAT[ts[2]]} end
    return {SCHOOL_STAT[w.school or 0] or "strength"}
end
-- The stats an item asks for: `requirement` points in each.
function Rules.required_stats(item)
    if item._class ~= "WeaponData" then return Rules.TYPE_STATS[item.armor_type] or {} end
    local out, top = {}, 0
    if item.requirement <= 0 or not item.scaling then return out end
    for _, k in Rules.SCHOOLS do top = math.max(top, item.scaling[k] or 0) end
    for _, k in Rules.SCHOOLS do if top > 0 and (item.scaling[k] or 0) == top then table.insert(out, k) end end
    return out
end
function Rules.meets(st, item)
    for _, k in Rules.required_stats(item) do if (st[k] or 0) < item.requirement then return false end end
    return true
end

-- Armor.
function Rules.scaled_hundredths(piece, value, st)
    if value == 0 then return 0 end
    local growth, stats = 10000, Rules.required_stats(piece)
    if piece.scaling ~= 0 and #stats > 0 then
        local milli = 0
        for _, k in stats do milli += (st[k] or 0) * 1000 end
        growth += div(div(milli, #stats) * piece.scaling, 1000)
    end
    local level, more = Rules.level_percent(piece), Rules.attribute_sum(piece, 10)
    if more == 0 then return div(div(value * growth, 10000) * level, 100) * 100 end
    return div(value * growth * (100 + more) * level, 1000000)
end
function Rules.active_armor(st)
    local out = {}
    for _, slot in Rules.ARMOR do
        local a = st[slot]
        if a and Rules.meets(st, a) then table.insert(out, a) end
    end
    return out
end
local function armor_total(worn, field, st)
    local total = 0
    for _, a in worn do total += Rules.scaled_hundredths(a, a[field], st) end
    return div(total + 50, 100)
end
local function armor_attribute(worn, effect)
    local total = 0
    for _, a in worn do total += Rules.attribute_sum(a, effect) end
    return total
end

-- Cuts: a play style on a class's armor; its two lines and the 2 and 4 piece bonus.
local CUTS = DB.get("loot/cut_table")
Rules.CUTS = CUTS
Rules.LINES = {"damage", "healing", "guard", "threat", "health", "mana", "haste", "control", "summons"}
Rules.LINE_NAMES = {damage = "Damage", healing = "Healing", guard = "Guard", threat = "Threat", health = "Health", mana = "Mana", haste = "Haste", control = "Control", summons = "Summons"}
local cut_by = {}
for _, c in CUTS.cuts do cut_by[c.id] = c end
function Rules.cut(id) return id and cut_by[id] or nil end
function Rules.cuts_of(class)
    local out = {}
    for _, c in CUTS.cuts do if c.archetype == class then table.insert(out, c) end end
    return out
end
function Rules.default_cut(class)
    local list = Rules.cuts_of(class)
    for _, c in list do if c.is_default then return c.id end end
    return list[1] and list[1].id or ""
end
function Rules.main_hundredths(piece)
    if not cut_by[piece.cut] or piece.tier < 1 then return 0 end
    local full = CUTS.full_set_percent_by_tier[math.min(piece.tier, #CUTS.full_set_percent_by_tier)]
    return div(div(full * 100 * CUTS.slot_share[piece.slot + 1], 100) * Rules.level_percent(piece), 100)
end
function Rules.small_hundredths(piece)
    if not cut_by[piece.cut] or piece.tier < 1 then return 0 end
    local full = CUTS.full_set_percent_by_tier[math.min(piece.tier, #CUTS.full_set_percent_by_tier)]
    return div(div(div(full * 100 * CUTS.slot_share[piece.slot + 1], 100) * CUTS.small_line_percent, 100) * Rules.level_percent(piece), 100)
end
-- {lines = {damage = hundredths...}, rules = {[rule] = {values}}, count = {[cut] = pieces}} of the pieces that count.
function Rules.cut_totals(pieces)
    local lines, rules, count = {}, {}, {}
    for _, p in pieces do
        local c = cut_by[p.cut]
        if c then
            count[c.id] = (count[c.id] or 0) + 1
            lines[c.main_line] = (lines[c.main_line] or 0) + Rules.main_hundredths(p)
            lines[c.small_line] = (lines[c.small_line] or 0) + Rules.small_hundredths(p)
        end
    end
    local function rule(name, values)
        if name == "" then return end
        rules[name] = rules[name] or {}
        for i, v in values or {} do rules[name][i] = (rules[name][i] or 0) + v end
    end
    for id, n in count do
        local c = cut_by[id]
        if n >= 2 then
            if c.bonus_two_line ~= "" then lines[c.bonus_two_line] = (lines[c.bonus_two_line] or 0) + c.bonus_two_percent * 100 end
            rule(c.bonus_two_rule, c.bonus_two_values)
        end
        if n >= 4 then rule(c.bonus_four_rule, c.bonus_four_values) end
    end
    return {lines = lines, rules = rules, count = count}
end
local function more(value, hundredths) return div(value * (10000 + hundredths), 10000) end

-- Damage of an action by the stats behind its types.
function Rules.school_permille(st, key) return 1000 + div((st[key] or 0) * 1000 * R.school_damage_tenths_per_point, 1000) end
function Rules.action_permille(st, keys)
    if #keys == 1 then return Rules.school_permille(st, keys[1]) end
    if #keys >= 2 then
        local sum = ((st[keys[1]] or 0) + (st[keys[2]] or 0)) * 1000
        return div((1000 + div(sum * R.hybrid_damage_tenths_per_point, 1000)) * R.hybrid_base_percent, 100)
    end
    return 1000
end
function Rules.spell_permille(points, percent) return 1000 + div(points * (percent or 100) * R.spell_power_tenths_per_point, 100) end
function Rules.attack_damage(st, w, a, damage_percent)
    local base = div(w.damage * a.damage_percent + 50, 100) * 1000
    local milli = div(base * Rules.level_percent(w), 100)
    milli = div(milli * Rules.action_permille(st, Rules.school_stats(w)), 1000)
    return div(div(milli * (damage_percent or 100), 100) + 500, 1000)
end
function Rules.points_at(level) return U.clamp(level, 1, R.max_level) * R.stat_points_per_level end

local function stacked(st, race_key, unit_key)
    local percent = st.race and st.race[race_key] or 100
    if st.unit and unit_key then percent = div(percent * (st.unit[unit_key] or 100), 100) end
    return percent
end
function Rules.carry_capacity(st)
    local past = U.clamp(st.level, 1, R.max_level) - 1 + math.max(st.deep_levels or 0, 0)
    return div((R.base_carry_capacity + R.carry_capacity_per_level * past + (st.carry_weight or 0) * R.carry_capacity_per_point) * stacked(st, "carry_weight_percent"), 100)
end
function Rules.weight(st)
    local total = 0
    for _, slot in Rules.SLOTS do if st[slot] then total += st[slot].weight end end
    return total
end
-- Everything the fight and the pages show.
function Rules.derived(st)
    local d = {}
    local past = U.clamp(st.level, 1, R.max_level) - 1 + math.max(st.deep_levels or 0, 0)
    local worn = Rules.active_armor(st)
    local cuts = Rules.cut_totals(worn)
    local line = cuts.lines
    d.cuts = cuts
    local flat = (st.max_health or 200) + R.health_per_level * past + armor_attribute(worn, 11) + (st.vitality or 0) * R.health_per_point
    d.health_percent = armor_total(worn, "health_percent", st)
    local coop = 100 + R.coop_health_percent_per_player * (U.clamp(st.party or 1, 1, R.coop_max_players) - 1)
    d.max_health = more(div(div(flat * (100 + d.health_percent), 100) * stacked(st, "health_percent", "health_percent") * coop, 10000), line.health or 0)
    d.max_mana = more(div(((st.max_mana or 100) + R.mana_per_level * past + (st.intelligence or 0) * R.mana_per_point + armor_attribute(worn, 39)) * stacked(st, "mana_percent"), 100), line.mana or 0)
    d.max_stamina = R.stamina_base + (st.dexterity or 0) * R.stamina_per_point
    d.stamina_regen_milli = div(d.max_stamina * 1000, R.stamina_regen_seconds)
    d.health_regen_milli = div(d.max_health * 1000, R.health_regen_seconds) + armor_attribute(worn, 40)
    d.mana_regen_milli = div(div(d.max_mana * 1000, R.mana_regen_seconds) * (100 + armor_attribute(worn, 48)), 100)
    d.defense = armor_total(worn, "defense", st)
    d.barrier = armor_total(worn, "barrier", st) + armor_attribute(worn, 41)
    d.delayed_percent = armor_total(worn, "glancing_percent", st)
    d.damage_cut_percent = 100 - div(100 * 70, 70 + d.defense)
    d.damage_percent = stacked(st, "damage_percent", "damage_percent")
    d.speed_percent = stacked(st, "speed_percent", "speed_percent")
    d.move_bonus = armor_attribute(worn, 16)
    d.poise_permille = 1000 + div((st.strength or 0) * 1000 * R.poise_percent_per_point, 100)
    d.super_bonus_milli = div((st.spirit or 0) * 1000 * R.super_capacity_milli_per_point, 1000)
    d.super_gain_percent = 100 + div((R.super_gain_percent_at_first_level - 100) * (R.max_level - 1 - past), R.max_level - 1)
    d.carry_capacity = Rules.carry_capacity(st)
    d.weight = Rules.weight(st)
    d.attributes = {}
    for _, item in worn do
        for _, code in item.attributes or {} do d.attributes[Rules.attribute(code).effect] = true end
    end
    if st.weapon then for _, code in st.weapon.attributes or {} do d.attributes[Rules.attribute(code).effect] = true end end
    for effect in d.attributes do d.attributes[effect] = armor_attribute(worn, effect) + Rules.attribute_sum(st.weapon, effect) end
    return d
end

-- XP: what a level needs, what a kill and a chest pay.
local XP = DB.get("xp_config")
function Rules.xp_to_next(level)
    if level >= R.max_level then return 0 end
    local need = XP.xp_to_next_per_level * level
    local early = XP.early_need_percent[level]
    return early and div(need * early, 100) or need
end
local function difference(level, other)
    return U.clamp(100 + XP.difference_percent_per_level * (other - level), XP.difference_min_percent, XP.difference_max_percent)
end
-- `rank`: "grunt", "champion", "elite", "fighter" or "boss".
function Rules.kill_xp(rank, monster_level, level, party, opts)
    opts = opts or {}
    local pool = (XP.rank_xp_per_level[rank] or XP.rank_xp_per_level.grunt) * monster_level
    if opts.mini_boss then pool = div(pool * XP.mini_boss_percent, 100) end
    if opts.race_fighter then pool = div(pool * XP.race_fighter_percent, 100) end
    return div(pool * difference(level, monster_level) * (opts.percent or 100), math.max(party or 1, 1) * 10000)
end
function Rules.chest_xp(monster_level, depth, level, percent)
    return div(XP.chest_xp_per_level * monster_level * math.max(depth, 1) * difference(level, monster_level) * (percent or 100), 10000)
end
return Rules
