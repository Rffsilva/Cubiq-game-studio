-- world: none
-- What a chest holds, rolled the original's way (chest_roller.gd, world_loot.gd): the same seed gives the same chest. Pure: nothing is given here.
-- A roll is {gear = {items}, jewels = {5 counts}, gold, uniques = {[boss] = dropped?}}. `st` is the fighter's stats (S.stats): what it can wear is likelier.
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Items = require("gear_items")
local div = U.div
local Roll = {}
local C = DB.get("loot/chest_config")
local DEEP = DB.get("dungeons/deep_config")
local POOL = DB.get("loot/gear_pool").entries
local UNIQUES = DB.get("loot/uniques")
local entries, own = {}, {}
for i, e in POOL do
    entries[i] = {class = e.archetype, weapons = DB.refs(e.weapons), armor = DB.refs(e.armor)}
    own[e.archetype] = entries[i]
end
Roll.CONFIG = C
Roll.TIERS, Roll.RARITIES, Roll.KINDS = 4, 3, 5

local function row(list, width, level)
    local at = U.clamp(level - 1, 0, #list // width - 1) * width
    return table.move(list, at + 1, at + width, 1, {})
end
function Roll.tier_row(monster_level) return row(C.tier_weights, 4, div(math.max(monster_level, 1) - 1, C.tier_band_levels) + 1) end
function Roll.rarity_row(depth, rare)
    local out = row(C.rarity_weights, 3, depth)
    if (rare or 0) > 0 then for i, w in out do out[i] = w * (100 + (i >= 3 and rare or 0)) end end
    return out
end
function Roll.jewel_row(depth) return row(C.jewel_weights, 5, depth) end
function Roll.gold_for(monster_level, depth, percent)
    local share = C.depth_gold_percent[U.clamp(depth, 1, #C.depth_gold_percent)]
    return div(C.gold_per_level * math.max(monster_level, 1) * share * (percent or 100), 10000)
end

local function candidates(e, weapon, slot)
    if weapon then return e.weapons end
    local out = {}
    for _, a in e.armor do if a.slot == slot then table.insert(out, a) end end
    return out
end
local function usable(b, st)
    if not st then return 1 end
    local missing = 0
    for _, k in Rules.required_stats(b) do missing += math.max(0, b.requirement - (st[k] or 0)) end
    return missing <= 0 and C.usable_now_percent or missing <= C.usable_lookahead_points and C.usable_soon_percent or C.usable_far_percent
end
local function pick(rng, list, tiers, st)
    local weights, total = {}, 0
    for i, b in list do weights[i] = tiers[U.clamp(b.tier, 1, 4)] * usable(b, st) total += weights[i] end
    if total <= 0 then return nil end
    return list[rng:weighted(weights) + 1]
end

-- The cut most worn, else the class's usual one.
function Roll.favored_cut(class, st)
    local best, most = Rules.default_cut(class), 0
    if st then
        for _, c in Rules.cuts_of(class) do
            local n = 0
            for _, slot in Rules.ARMOR do if st[slot] and st[slot].cut == c.id then n += 1 end end
            if n > most then most, best = n, c.id end
        end
    end
    return best
end
local kinds_of = {[0] = {}, [1] = {}}
for k, a in Rules.ATTRIBUTES.attributes do if a.retired_into == "" then table.insert(kinds_of[a.face], k - 1) end end
local function lean_lines(b, cut, class, st)
    local c
    if b._class == "ArmorData" then c = Rules.cut(cut ~= "" and cut or b.cut) elseif class ~= "" then c = Rules.cut(Roll.favored_cut(class, st)) end
    return c and {[c.main_line] = true, [c.small_line] = true} or {}
end
-- One attribute of the kinds in `kinds` (it is taken out of the list): kinds that help the cut's lines weigh double.
local function roll_attribute(rng, kinds, lines)
    local weights = {}
    for i, k in kinds do
        weights[i] = 100
        for _, line in Rules.ATTRIBUTES.attributes[k + 1].lean_lines or {} do if lines[line] then weights[i] = C.attribute_lean_percent end end
    end
    local at = rng:weighted(weights) + 1
    local size = rng:weighted(C.attribute_weights)
    return table.remove(kinds, at) * 3 + size
end
function Roll.attributes(rng, b, rarity, st, cut, class)
    local out, kinds = {}, table.clone(kinds_of[b._class == "WeaponData" and 0 or 1])
    local lines = lean_lines(b, cut or "", class or "", st)
    for _ = 1, Items.attribute_slots(rarity) do if #kinds > 0 then table.insert(out, roll_attribute(rng, kinds, lines)) end end
    return out
end
-- A new attribute for a piece that has some already (Jewels of Upgrade and Shuffle).
function Roll.one_attribute(seed, item, st)
    local b, held, kinds = Items.bake(item), {}, {}
    for _, code in item.attrs do held[div(code, 3)] = true end
    for _, k in kinds_of[b._class == "WeaponData" and 0 or 1] do if not held[k] then table.insert(kinds, k) end end
    if #kinds == 0 then return nil end
    return roll_attribute(Rules.rng(seed), kinds, lean_lines(b, b.cut or "", Items.class(item.id) or "", st))
end
local function roll_cut(rng, b, st)
    local c = b._class == "ArmorData" and b.unique_id == "" and Rules.cut(b.cut)
    if not c then return "" end
    local options, favored, weights = Rules.cuts_of(c.archetype), Roll.favored_cut(c.archetype, st), {}
    for i, o in options do weights[i] = o.id == favored and C.cut_lean_percent or 100 end
    return options[rng:weighted(weights) + 1].id
end
local function roll_piece(rng, tiers, rarities, class, force_own, st, min_rarity)
    local weapon = rng:chance(C.weapon_percent)
    local slot = rng:range(0, 3)
    local e = (force_own or rng:chance(C.own_archetype_percent)) and own[class] or rng:pick(entries)
    local b = pick(rng, candidates(e, weapon, slot), tiers, st) or pick(rng, candidates(e, not weapon, slot), tiers, st)
    local rarity = rng:weighted(rarities)
    if not b then return nil end
    rarity = math.max(rarity, min_rarity or 0)
    return Items.new(b.id, rarity, Roll.attributes(rng, b, rarity, st, "", e.class)), e.class
end

function Roll.unique_of(boss)
    for _, u in UNIQUES.uniques do if u.boss == boss then return u end end
    return nil
end
function Roll.unique_percent(misses, survivor)
    local n = math.min(UNIQUES.max_percent, UNIQUES.base_percent + UNIQUES.miss_percent * math.max(misses or 0, 0))
    return survivor and math.max(1, div(n * UNIQUES.survivors_percent, 100)) or n
end
local function name_number(s)
    local h = 5381
    for _, b in {string.byte(s, 1, -1)} do h = (h * 33 + b) % 4294967296 end
    return h % 65536
end
local function roll_unique(out, boss, misses, seed, slot, st, survivor, scale)
    local u = Roll.unique_of(boss)
    if not u then return end
    local rng = Rules.rng(seed * 17 + slot * 104729 + 7 + (survivor and name_number(boss) or 0))
    out.uniques[boss] = false
    if not rng:chance(math.min(div(Roll.unique_percent(misses, survivor) * (scale or 100), 100), 100)) then return end
    out.uniques[boss] = true
    local b = DB.ref(u.piece)
    table.insert(out.gear, Items.new(b.id, 3, Roll.attributes(rng, b, 3, st, "", u.archetype)))
end
local function none() return {gear = {}, jewels = {0, 0, 0, 0, 0}, gold = 0, uniques = {}} end
local function deep_every(depth, every) return depth > 0 and every > 0 and depth % every == 0 end
function Roll.curse_count(depth) return depth < DEEP.curse_from_depth and 0 or depth >= DEEP.second_curse_from_depth and 2 or 1 end

-- o: {level = monster level, depth = 1..4, class, seed, seat, st, boss_cleared, boss (unit id), misses = {[boss] = n}, fighters, bosses = {ids of a Survivor run}, deep = 1..20, first,
--     perks = {rare, jewel, gold, unique} in percent, bonus = {gear, jewels, gold_percent}}
function Roll.chest(o)
    local perks, bonus, deep, seat, st, misses = o.perks or {}, o.bonus or {}, o.deep or 0, o.seat or 0, o.st, o.misses or {}
    local rng, out = Rules.rng(o.seed * 31 + seat * 7919 + 101), none()
    local tiers, rarities = Roll.tier_row(o.level), Roll.rarity_row(o.depth, perks.rare)
    local rolls, owned = C.gear_rolls + (bonus.gear or 0), 0
    for i = 0, rolls - 1 do
        local x, class = roll_piece(rng, tiers, rarities, o.class, C.guaranteed_own_pieces - owned >= rolls - i, st)
        if x then table.insert(out.gear, x) if class == o.class then owned += 1 end end
    end
    if o.boss_cleared then
        for _ = 1, C.boss_gear_rolls do table.insert(out.gear, (roll_piece(rng, tiers, rarities, o.class, false, st, C.boss_min_rarity))) end
    end
    local fighters = U.clamp((o.fighters or 0) + (deep_every(deep, DEEP.fighter_every) and DEEP.fighter_chest_rolls or 0), 0, C.fighter_rolls_max)
    for _ = 1, C.fighter_gear_rolls * fighters do table.insert(out.gear, (roll_piece(rng, tiers, rarities, o.class, false, st))) end
    local count = C.jewel_rolls + (bonus.jewels or 0) + (o.boss_cleared and C.boss_jewel_rolls or 0) + C.fighter_jewel_rolls * fighters
        + (table.find(DEEP.jewel_roll_depths, deep) and DEEP.extra_jewel_rolls or 0) + DEEP.curse_jewel_rolls * Roll.curse_count(deep)
    local kinds = Roll.jewel_row(o.depth)
    for _ = 1, count do out.jewels[rng:weighted(kinds) + 1] += 1 end
    if (perks.jewel or 0) > 0 then
        local extra = Rules.rng(o.seed * 43 + seat * 6151 + 13)
        for _ = 1, count do if extra:chance(perks.jewel) then out.jewels[extra:weighted(kinds) + 1] += 1 end end
    end
    if o.first and deep >= 1 and deep <= DEEP.first_clear_to_depth then out.jewels[DEEP.first_clear_jewel + 1] += DEEP.first_clear_jewels end
    local cuts, lean = Rules.rng(o.seed * 53 + seat * 3571 + 5), Rules.rng(o.seed * 59 + seat * 2713 + 11)
    for _, x in out.gear do
        local b = Items.base(x.id)
        x.cut = roll_cut(cuts, b, st)
        if x.cut ~= "" and x.cut ~= b.cut then x.attrs = Roll.attributes(lean, b, x.rarity, st, x.cut) end
    end
    out.gold = Roll.gold_for(o.level, o.depth, bonus.gold_percent)
    if deep > 0 then out.gold = div(out.gold * (100 + DEEP.curse_gold_percent * Roll.curse_count(deep)), 100) end
    out.gold = div(out.gold * (100 + (perks.gold or 0)), 100)
    if o.boss_cleared and (o.boss or "") ~= "" then
        roll_unique(out, o.boss, misses[o.boss], o.seed, seat, st, false, div((deep_every(deep, DEEP.unique_every) and DEEP.unique_chance_percent or 100) * (100 + (perks.unique or 0)), 100))
    end
    for _, boss in o.bosses or {} do if out.uniques[boss] == nil then roll_unique(out, boss, misses[boss], o.seed, seat, st, true) end end
    return out
end

-- Out in the open lands: fewer pieces, more Jewels of Upgrade and Shuffle. o as above, with region (WorldRegion), camp (number), fighter_camp, boss (unit id or nil), hard.
local function land_jewels(region, depth)
    local kinds = Roll.jewel_row(depth)
    for _, k in {4, 5} do kinds[k] = div(kinds[k] * region.jewel_boost_percent, 100) end
    return kinds
end
function Roll.camp(o)
    local g, boss, perks, out = o.region, o.boss ~= nil and o.boss ~= "", o.perks or {}, none()
    local depth = boss and g.boss_chest_depth or g.chest_depth
    if o.hard and not boss then depth = math.min(depth + g.hard_chest_depth_bonus, 4) end
    local rolled = Roll.chest({level = o.level, depth = depth, class = o.class, seed = o.seed, seat = o.camp, st = o.st})
    local pieces = boss and g.boss_chest_gear or o.fighter_camp and g.fighter_chest_gear or g.chest_gear
    if o.hard and not boss then pieces += g.hard_chest_gear_bonus end
    for i = 1, math.min(pieces, #rolled.gear) do out.gear[i] = rolled.gear[i] end
    local kinds, count = land_jewels(g, depth), boss and g.boss_chest_jewels or g.chest_jewels
    local rng = Rules.rng(o.seed * 53 + o.camp * 7919 + 11)
    for _ = 1, count do out.jewels[rng:weighted(kinds) + 1] += 1 end
    if boss and (perks.jewel or 0) > 0 then
        local extra = Rules.rng(o.seed * 59 + o.camp * 6007 + 17)
        for _ = 1, count do if extra:chance(perks.jewel) then out.jewels[extra:weighted(kinds) + 1] += 1 end end
    end
    out.gold = div(Roll.gold_for(o.level, 4) * (boss and g.boss_gold_percent or g.chest_gold_percent), 100)
    if boss then roll_unique(out, o.boss, (o.misses or {})[o.boss], o.seed, o.camp, o.st, false, 100 + (perks.unique or 0))
    else out.gold = div(out.gold * (100 + (perks.gold or 0)), 100) end
    return out
end
function Roll.god(o)
    local g = o.region
    local out = Roll.chest({level = o.level, depth = g.god_chest_depth, class = o.class, seed = o.seed, st = o.st, boss_cleared = true, boss = o.boss, misses = o.misses, perks = {unique = o.perks and o.perks.unique}})
    local kinds, rng = land_jewels(g, g.god_chest_depth), Rules.rng(o.seed * 53 + 4099)
    for _ = 1, g.boss_chest_jewels do out.jewels[rng:weighted(kinds) + 1] += 1 end
    return out
end
function Roll.bounty(o)
    local out = none()
    out.jewels[Rules.rng(o.seed * 71 + (o.index or 0) * 977 + 3):weighted(land_jewels(o.region, o.region.chest_depth)) + 1] += 1
    out.gold = o.gold or o.region.bounty_gold_per_level * o.level
    return out
end

-- The Gambler: a piece for `slot` (0 weapon, 1 helm, 2 gloves, 3 chest, 4 pants) of the fighter's own class.
function Roll.gamble(class, slot, level, seed, st, rare)
    local e = own[class]
    if not e then return nil end
    local rng = Rules.rng(seed * 61 + slot * 7919 + 29)
    local list = candidates(e, slot == 0, slot - 1)
    local b = pick(rng, list, Roll.tier_row(level), st)
    if not b then for _, x in list do if not b or x.tier < b.tier then b = x end end end
    if not b then return nil end
    local rarity = rng:weighted(Roll.rarity_row(C.gamble_depth, rare))
    local cut = roll_cut(Rules.rng(seed * 53 + slot * 3571 + 5), b, st)
    return Items.new(b.id, rarity, Roll.attributes(rng, b, rarity, st, cut, class), 0, cut)
end
-- A piece to order: {slot = "weapon"|"helm"..., tier, rarity, class, cut, level (upgrade level), seed}; what is left out is drawn.
function Roll.piece(o)
    local rng = Rules.rng(o.seed or game.random(0, 1000000000))
    local e = own[o.class] or rng:pick(entries)
    local slot = o.slot or Rules.SLOTS[rng:range(1, 5)]
    local list, best = candidates(e, slot == "weapon", (table.find(Rules.ARMOR, slot) or 1) - 1), {}
    local tier = o.tier or rng:weighted(Roll.tier_row(o.monster_level or 1)) + 1
    for _, b in list do if b.tier == tier then table.insert(best, b) end end
    local b = rng:pick(#best > 0 and best or list)
    local rarity = o.rarity or rng:weighted(Roll.rarity_row(o.depth or 1))
    local cut = o.cut or roll_cut(rng, b, o.st)
    return Items.new(b.id, rarity, Roll.attributes(rng, b, rarity, o.st, cut, e.class), o.level or 0, cut)
end
return Roll
