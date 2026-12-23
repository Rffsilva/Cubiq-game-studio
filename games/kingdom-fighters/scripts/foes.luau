-- world: none
-- Monsters: who they are by race, unit, level and party, what the races do by themselves, and what they leave behind.
local U = require("units")
local DB = require("db")
local F = require("fight")
local AI = require("ai")
local Foes = {TEAM = "wild", all = {}}
local RULES, STATS
local KEYS = {"strength", "intelligence", "dexterity", "spirit", "carry_weight", "vitality"}
local SLOTS = {"helm", "gloves", "chest", "pants"}
local floor, div = math.floor, U.div
local function opt(name) local ok, m = pcall(require, name) return ok and type(m) == "table" and m or nil end
local Look, Loot, Snd, Boss

local function tables()
    if RULES then return end
    RULES, STATS = DB.get("race_fighters/rules"), require("d_defaults").StatRules
end
local function reached(levels, level)
    local n = 0
    for _, l in levels do if level >= l then n += 1 end end
    return n
end

-- ---- stats (fighter_stats.gd, stat_rules.gd)
local function past_first(level) return U.clamp(level, 1, STATS.max_level) - 1 + math.max(level - STATS.max_level, 0) end
local function worn(list)
    local out = {}
    for i, piece in list do if piece then out[SLOTS[(piece.slot or i - 1) + 1]] = piece end end
    return out
end
local function party_percent(party) return 100 + STATS.coop_health_percent_per_player * (U.clamp(party, 1, STATS.coop_max_players) - 1) end
local function armor_health(armor, stats)
    local n = 0
    for _, a in armor do
        if (a.health_percent or 0) ~= 0 then n += a.health_percent * (100 + 5 * (a.gear_level or 0)) / 100 end
    end
    return n
end
local function max_health(base, level, vitality, armor, percent, party)
    local flat = base + STATS.health_per_level * past_first(level) + vitality * STATS.health_per_point
    return math.max(1, floor(flat * (100 + armor_health(armor)) / 100 * percent * party_percent(party) / 10000))
end

-- What a soldier of the race carries: its own weapon, or the race's for its rank; `archer` asks for the bow.
local function soldier_weapon(race, unit, variant, archer, dungeon_only)
    if unit.weapon then return DB.ref(unit.weapon) end
    local picks = {}
    for _, r in race.soldier_weapons or {} do
        local w = DB.ref(r)
        if w.soldier_unit == unit.id then
            if archer and w.archer then return w end
            if w.spawns_in_dungeons ~= false or not dungeon_only then table.insert(picks, w) end
        end
    end
    if #picks > 0 then return picks[variant % #picks + 1] end
    return DB.get("weapons/club/club")
end
local function soldier_armor(race, unit)
    local base, out = DB.get("fighters/brigand"), {}
    for i, slot in SLOTS do out[slot] = DB.ref(unit[slot] or base[slot]) end
    for _, r in race.soldier_armor or {} do
        local a = DB.ref(r)
        if a.soldier_unit == unit.id then out[SLOTS[a.slot + 1]] = a end
    end
    return out
end
-- The weapon with only the moves its unit may use.
local cut_moves = {}
local function allowed(w, unit)
    local key = unit.id .. "|" .. w.id
    if cut_moves[key] then return cut_moves[key] end
    if unit.allow_medium and unit.allow_heavy and unit.can_block then cut_moves[key] = w return w end
    local c = DB.copy(w)
    if not unit.allow_medium then c.medium_attack = false end
    if not unit.allow_heavy then c.heavy_attack = false c.unique = false end
    if not unit.can_block or not w.shield then c.defense = false end
    cut_moves[key] = c
    return c
end

-- ---- the named Fighters (race_fighters.gd)
local function nearest_tier(list, tier, fits)
    local best
    for _, r in list or {} do
        local x = DB.ref(r)
        if x and fits(x) then
            local d, bd = math.abs(x.tier - tier), best and math.abs(best.tier - tier)
            if not best or d < bd or (d == bd and x.tier < best.tier) then best = x end
        end
    end
    return best
end
local function codes(ids, rarity, size)
    local table_ = DB.get("attributes/attribute_table")
    local out, slots = {}, ({0, 1, 2, 1})[rarity + 1]
    if not ids or #ids == 0 then return out end
    for s = 0, slots - 1 do
        local id = ids[s % #ids + 1]
        for k, a in table_.attributes do
            if a.id == id then
                local kind = k
                if (a.retired_into or "") ~= "" then for j, b in table_.attributes do if b.id == a.retired_into then kind = j end end end
                table.insert(out, (kind - 1) * 3 + size)
            end
        end
    end
    return out
end
function Foes.roster(race)
    tables()
    local out = {}
    for _, r in RULES.fighters do local d = DB.ref(r) if d.race == race then table.insert(out, string.sub(r, 2)) end end
    return out
end
local function build_fighter(data, level)
    local capped = U.clamp(level, 1, STATS.max_level)
    local stats, total, given, first = {}, capped * STATS.stat_points_per_level, 0, nil
    for k, key in KEYS do
        local w = data.stat_weights[k] or 0
        stats[key] = floor(total * w / 100)
        given += stats[key]
        if not first and w > 0 then first = key end
    end
    if first then stats[first] += total - given end
    local tier, rarity, size = math.max(1, reached(RULES.tier_levels, capped)), reached(RULES.rarity_levels, capped), reached(RULES.attribute_size_levels, capped)
    local from, top = RULES.gear_level_from, STATS.max_level
    local gear_level = capped <= from and 0 or math.min(floor((capped - from) * RULES.gear_level_max / (top - from)), RULES.gear_level_max)
    local entry
    for _, e in DB.get("loot/gear_pool").entries do if e.archetype == data.archetype then entry = e end end
    local family = function(w) return w.family ~= "" and w.family == data.main_family or w.id == data.main_family end
    local w = nearest_tier(entry.weapons, tier, family)
    local weapon
    if w then
        weapon = DB.copy(w, {rarity = rarity, gear_level = gear_level, attributes = codes(data.weapon_attributes, rarity, size)})
        for _, path in DB.list("weapon_moves") do
            local set = DB.get(path)
            if set.uniques and set.uniques[1] == w.unique then
                if (data.ender_pick or 0) > 0 then weapon.heavy_attack = set.enders[data.ender_pick + 1] or weapon.heavy_attack end
                if (data.unique_pick or 0) > 0 then weapon.unique = set.uniques[data.unique_pick + 1] or weapon.unique end
            end
        end
    end
    local armor, weight = {}, weapon and weapon.weight or 0
    local carry = STATS.base_carry_capacity + STATS.carry_capacity_per_level * (capped - 1) + stats.carry_weight
    for i, slot in SLOTS do
        for t = tier, 1, -1 do -- a lighter tier when it cannot carry this one
            local a = nearest_tier(entry.armor, t, function(x) return x.slot == i - 1 end)
            if a and weight + a.weight <= carry then
                weight += a.weight
                armor[slot] = DB.copy(a, {rarity = rarity, gear_level = gear_level, attributes = codes(data.armor_attributes, rarity, size)})
                break
            end
        end
    end
    local function newest(list, levels, keep)
        local n, out = math.min(reached(levels, capped), #(list or {})), {}
        for k = math.max(1, n - keep + 1), n do table.insert(out, DB.ref(list[k])) end
        return out
    end
    return {stats = stats, weapon = weapon, armor = armor, specials = newest(data.specials, RULES.special_levels, 3), supers = newest(data.supers, RULES.super_levels, 1),
        skill_level = 1 + floor((capped - 1) * 9 / 29)}
end

-- ---- making one
-- What F.add gets for a monster; also for soldiers of the player's own side (team = "kingdom").
function Foes.spec(o)
    tables()
    local race = DB.get("races/" .. (o.race or "goblin"))
    local unit = DB.get("units/" .. (o.fighter and "fighter" or o.unit or "grunt"))
    assert(race and unit, "no such monster: " .. tostring(o.race) .. " " .. tostring(o.unit))
    local base, level, party = DB.get("fighters/brigand"), math.max(1, o.level or 1), o.party or 1
    local boss = unit.category == 2
    local s = {team = o.team or Foes.TEAM, place = o.place, level = level, rank = unit.rank, race = race.id, unit = unit.id, boss = boss, soldier = unit.category == 0,
        race_data = race, unit_data = unit, party = party, ai = DB.ref(unit.ai or base.ai), telegraphs = unit.telegraphs,
        radius = math.max(1, floor(base.body_radius * race.size_percent * unit.size_percent / 10000)), size = race.size_percent * unit.size_percent / 100,
        action_speed = race.speed_percent * (unit.stands_still and 100 or unit.speed_percent) / 100, attack_speed = unit.attack_speed_percent,
        speed = base.move_speed * race.speed_percent * unit.speed_percent / 10000}
    local health, damage = race.health_percent * unit.health_percent / 100, race.damage_percent * unit.damage_percent / 100
    if o.fighter then
        local data = DB.get(o.fighter)
        local b = build_fighter(data, level)
        s.name, s.stats, s.weapon, s.armor, s.specials, s.supers = data.display_name, b.stats, b.weapon, b.armor, b.specials, b.supers
        s.epithet, s.intro, s.fighter, s.skill_level, s.archetype = data.epithet, data.intro, o.fighter, b.skill_level, data.archetype
        s.dodge = DB.ref(base.dodge)
        damage *= 1 + STATS.soldier_damage_per_level_percent * math.max(level - STATS.max_level, 0) / 100
    else
        s.name = boss and unit.display_name or (unit.category == 0 and unit.telegraphs and race.id ~= "human" and race.display_name .. " " .. unit.display_name or unit.display_name)
        s.stats = {strength = 0, intelligence = 0, dexterity = 0, spirit = 0, carry_weight = 0, vitality = 0}
        s.weapon = allowed(soldier_weapon(race, unit, o.variant or 0, o.archer, o.dungeon), unit)
        s.armor = soldier_armor(race, unit)
        s.specials = unit.uses_skills and DB.refs(unit.specials) or {}
        s.supers = {}
        if unit.can_dodge and not boss then s.dodge = DB.ref(base.dodge) end
        if unit.category ~= 1 then damage *= 1 + STATS.soldier_damage_per_level_percent * past_first(level) / 100 end
        if boss and party > 2 then damage *= 1 + STATS.boss_party_damage_percent_per_player * (math.min(party, STATS.coop_max_players) - 2) / 100 end
    end
    s.dmg = damage * (o.damage_percent or 100) / 100
    s.hp = floor(max_health(base.max_health, level, s.stats.vitality, s.armor, health, party) * (o.health_percent or 100) / 100)
    s.super_gauge = unit.has_super_gauge
    s.mana = unit.uses_skills and floor((100 + past_first(level) + s.stats.intelligence * STATS.mana_per_point) * race.mana_percent / 100) or 0
    s.stamina = STATS.stamina_base + s.stats.dexterity * STATS.stamina_per_point
    return s, race, unit
end

function Foes.spawn(o)
    local spec, race, unit = Foes.spec(o)
    local pos = o.pos
    local at = {x = pos.x, y = pos.y or 0, z = pos.z}
    local id = game.spawn{kind = o.kind or "foe", name = spec.name, pos = at, yaw = math.deg(o.yaw or 0), props = {foe = true}}
    local f = F.add(id, spec)
    local x = {race = race, unit = unit, home = o.home or at, leash = o.leash, wander = o.wander, drops = o.drops, loot = o.loot ~= false, party = o.party or 1,
        bones_left = unit.revives, regen = unit.race_regen and race.regen_percent_per_second or 0, spec = o, helper = o.helper}
    f.foes = x
    f.pos = f.pos or at
    if o.dormant then f.dormant = true end
    if o.fighter then x.fighter = o.fighter end
    Foes.all[id] = f
    if unit.damage_percent > 0 or #(spec.specials or {}) > 0 then AI.add(f, spec.ai, o) end
    if Look and Look.foe then
        local ok, err = pcall(Look.foe, id, race.id, o.fighter and string.match(o.fighter, "[^/]+$") or unit.id, o.variant or 0, spec.size / 100)
        if not ok then game.log("look of " .. unit.id .. ": " .. tostring(err)) end
    end
    if Boss then Boss.made(f, unit, o) end
    return f
end
-- A boss with its fight: arena = {pos, radius}; on_phase(f, n, line) as each phase starts, on_down(f) when it is won.
function Foes.boss(o)
    Boss = Boss or require("boss")
    return Boss.spawn(o)
end
-- list = {{unit, count}, "champion", {fighter = ...}, ...} standing round pos; they wake together.
function Foes.pack(race, level, list, pos, place, extra)
    local want = {}
    for _, e in list do
        if type(e) == "string" then table.insert(want, {unit = e})
        elseif e[1] then for _ = 1, e[2] or 1 do table.insert(want, {unit = e[1], archer = e.archer, variant = e.variant}) end
        else table.insert(want, e) end
    end
    local out = {}
    for i, e in want do
        local a, r = i * 2.4, 0.7 * math.sqrt(i - 1) * 1.5
        local o = table.clone(extra or {})
        for k, v in e do o[k] = v end
        o.race, o.level, o.place = o.race or race, o.level or level, place
        o.variant = o.variant or i - 1
        o.pos = o.pos or {x = pos.x + math.cos(a) * r, y = pos.y or 0, z = pos.z + math.sin(a) * r}
        o.pack = out
        table.insert(out, Foes.spawn(o))
    end
    return out
end
function Foes.remove(f)
    if not f then return end
    Foes.all[f.id] = nil
    AI.remove(f)
    F.remove(f)
    if game.entity(f.id) then game.remove(f.id) end
end
-- Everything of a place goes (a floor torn down, a camp gone to sleep).
function Foes.clear(place)
    for _, f in Foes.all do if f.place == place then Foes.remove(f) end end
    if Boss then Boss.clear(place) end
end
function Foes.living(place, team)
    local n = 0
    for _, f in Foes.all do if f.place == place and (not f.dead or f.foes.bones) and not f.foes.helper and (not team or f.team == team) then n += 1 end end
    return n
end

-- ---- what the races do by themselves
-- A skeleton that falls is a pile of bones: hits break it, else it gets up again with half its Health.
local BONES = 300
F.on("before_ko", function(f)
    local x = f.foes
    if not x or x.put_away or x.bones then return false end
    if (x.race.revive_ticks or 0) <= 0 or x.bones_left == 0 or x.raised then return false end
    x.bones_left -= 1
    x.bones = {left = x.race.revive_ticks, hits = x.unit.bones_hits}
    F.cancel(f)
    for id in f.buffs do F.unbuff(f, id) end
    f.no_harm, f.still, f.stun, f.barrier = true, true, nil, 0
    if f.brain then f.brain.intent = nil end
    F.walk(f, 0, 0, 0)
    if Look and Look.anim then Look.anim(f, "ko") end
    if Snd then Snd.cue("bones", f.pos) end
    return true
end)
F.on("before_hit", function(h)
    local t = h.target
    local x = t.foes
    if x and x.bones then
        h.cancel = true
        if x.bones.struck == F.now then return end
        x.bones.struck = F.now
        x.bones.hits -= 1
        if x.bones.hits <= 0 then
            x.bones, x.bones_left, t.no_harm = nil, 0, nil
            t.hp = 0
            F.ko(t, h.src)
        end
    end
end)
local function rise(f)
    local x = f.foes
    x.bones, f.no_harm, f.still = nil, nil, nil
    f.hp, f.stamina, f.poise = math.max(1, floor(f.max_hp * x.race.revive_health_percent / 100)), f.max_stamina, 0
    if Look and Look.anim then Look.anim(f, "revive") end
    local a = DB.ref(x.unit.rise_action)
    if a then F.start(f, a, {dir = U.dir(f.yaw), free = true}) end
end

-- ---- falling: what it leaves, and its body goes after a while
local gone = {}
local function kingdom_near(f)
    local out = {}
    for _, t in F.all(f.place) do
        local e = t.player and game.entity(t.owner or t.id)
        if e and e.is_player then table.insert(out, e.id) end
    end
    return out
end
F.on("ko", function(f, by)
    local x = f.foes
    if not x then return end
    gone[f] = game.time() + (f.boss and 5 or 2)
    if x.put_away or x.helper or x.raised or not x.loot or f.team ~= Foes.TEAM then return end
    if x.drops then x.drops(f, by) return end
    if Loot and Loot.kill then for _, p in kingdom_near(f) do Loot.kill(p, f) end end
end)
F.on("revive", function(f) gone[f] = nil end)

function Foes.start()
    Look, Loot, Snd, Boss = opt("look"), opt("loot"), opt("sound"), opt("boss")
end
-- What floats or climbs is drawn off the floor; to the rules it stands where its shadow is.
local function float(f, x)
    local up, act = 0, f.act
    if not f.dead then
        if x.unit.hover_px > 0 then up = x.unit.hover_px + 4 * math.sin(game.time() * 4.2 + f.id % 7) end
        if act and (act.a.fly_from_px > 0 or act.a.fly_to_px > 0) then
            local t = U.clamp(act.t / math.max(1, act.a.startup), 0, 1)
            up += U.lerp(act.a.fly_from_px, act.a.fly_to_px, t * t * (3 - 2 * t))
        end
    end
    if up > 0 then x.up = true game.move(f.id, {x = f.pos.x, y = f.pos.y + up / 40, z = f.pos.z}, math.deg(f.shown_yaw))
    elseif x.up then x.up = nil game.move(f.id, f.pos, math.deg(f.shown_yaw)) end
end
function Foes.tick()
    AI.tick()
    for id, f in Foes.all do
        local x = f.foes
        if x.up or x.unit.hover_px > 0 or f.act and f.act.a.fly_from_px + f.act.a.fly_to_px > 0 then float(f, x) end
        if f.dead then continue end
        if x.bones then
            x.bones.left -= 2
            if x.bones.left <= 0 then rise(f) end
        elseif x.regen > 0 and f.hp < f.max_hp and f.dormant == nil then f.hp = math.min(f.max_hp, f.hp + f.max_hp * x.regen / 100 / 30) end
    end
    local now = game.time()
    for f, at in gone do
        if now >= at then
            gone[f] = nil
            local run = Boss and Boss.of(f)
            if f.dead and not f.gone and not (run and not run.over) then Foes.remove(f) end
        end
    end
end
return Foes
