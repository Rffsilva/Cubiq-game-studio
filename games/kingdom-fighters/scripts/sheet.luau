-- world: none
-- The account of a player and its fighters: classes, levels, stat points, purse, what the fight gets, and saving.
--
-- S.account(p) = {family, color ("#rrggbb"), active (1..5), characters = {char or false, x5}, armory = {items}, auto (bit mask), misses = {[boss] = n},
--     wallet = {gold, jewels = {Power, Chance, Chaos, Upgrade, Shuffle}, potions}}
-- S.char(p) = the active character or nil: {name, class, level, xp, picked, looks, points = {strength, intelligence, dexterity, spirit, carry_weight, vitality},
--     gear = {weapon, helm, gloves, chest, pants} (items of gear_items), skills = {[id] = experience}, starter = {[id] = true}, specials = {id or false, x3}, super = id or false,
--     trees = {[id] = {nodes}}, tree_log, moves = {[weapon family] = {ender, unique}}, auto_spend, renown_owed, floors = {[dungeon] = n}, deep_open, deep_best, done, tracked, flags (counters of quests), tally (of Skill quests)}
--
-- S.spec(p) -> the spec for F.add of the active character; S.spec_of(char) of any other (see the function for its fields).
-- S.xp(p, n), S.gold(p, n), S.jewels(p, kind 0..4, n), S.owe_renown(p, n), S.changed(p) after changing the character, S.touch(p, "acc" | "arm") after changing the rest.
--
-- Pages for the menus (plain data, built again on every call; the functions beside each do what its buttons say and answer "" or why not):
-- S.page_character(p) -> {name, class, class_name, level, xp, need, renown_level, gear = {{slot, slot_name, id, name, rarity, tier, level, empty}}, skills = {{title, list = {{id, name, slot, purpose, level, text}}}},
--     groups = {{title, rows = {{label, value (text), raw, sentence?}}}}, check = {{label, ok, text, fixable}}}          S.fix(p) puts on better gear and fills empty Skill slots
-- S.page_trainer(p) -> {free, per_level, total, auto, say, agility, stats = {{key, name, value, cap, recommended}}}
--     S.spend(p, key, n?), S.recommend(p), S.respec(p) (all points back), S.confirm(p, {key = n}), S.auto_spend(p, on)
-- S.page_creator(p) -> {classes = {{id, name, text, weapon, stats, ring = {"#colour"}, skills = {{id, name}}, weapons = {{id, name, note}}, armor = {ids}}}, sexes, faces, hairs, ..., slots = {char summary or false x5}}
--     S.create(p, {name, class, looks, weapon}) -> char or nil, why      S.play(p, slot)      S.delete(p, slot)      S.restyle(p, looks)
-- S.page_family(p) -> {family, color, colors = {"#rrggbb" x8}}          S.set_family(p, name, color)
local DB = require("db")
local U = require("units")
local Store = require("store")
local Rules = require("sheet_rules")
local Items = require("gear_items")
local Tree = require("skillbook_tree")
local S = {SLOTS = 5, VERSION = 1, START_NAME = "Ashgrove"}
S.JEWELS = {"Jewel of Power", "Jewel of Chance", "Jewel of Chaos", "Jewel of Upgrade", "Jewel of Shuffle"}
S.COLORS = {"#c23a3f", "#3f78d0", "#3f9a5a", "#e0b040", "#8a55c8", "#e07a30", "#38a6a0", "#c8ccd4"}
S.STAT_COLORS = {strength = "#d2504f", intelligence = "#4a7fd0", dexterity = "#6fbf5a", spirit = "#e8b84a"}
S.LOOKS = {
    sex = {"Male", "Female"},
    face = {{"Stern", "Heavy", "Sharp", "Young", "Weathered", "Rugged", "Noble", "Grim", "Cheerful", "Cunning"}, {"Fierce", "Gentle", "Sharp", "Soft", "Bold", "Elegant", "Proud", "Wistful", "Merry", "Severe"}},
    hair = {{"Spiky", "Cropped", "Long", "Mohawk", "Shaved", "Topknot", "Dreadlocks", "Wild mane", "Balding", "Warrior braid"}, {"Long", "Ponytail", "Bob", "Bun", "Braids", "Pixie", "Twin buns", "Curls", "Side swept", "Crown braid"}},
    facial_hair = {"None", "Stubble", "Full beard", "Moustache", "Goatee", "Long beard", "Mutton chops", "Braided beard", "Chin strap", "Pointed beard"},
    jewelry = {"None", "Studs", "Hoops", "Drops", "Pearls", "Chains", "Circlet", "Tiara", "Forehead attribute", "Nose stud", "Ear cuffs"},
    jewelry_color = {"Gold", "Silver", "Copper", "Rose gold", "Bronze", "Black iron", "Pewter", "Platinum", "Jade", "Bone"},
    markings = {"None", "Scar", "Freckles", "War paint", "Tattoo"},
    marking_color = {"Blue", "Red", "Black", "White", "Green", "Gold", "Purple", "Ochre", "Teal", "Crimson"},
    hair_color = {"Black", "Dark brown", "Brown", "Chestnut", "Auburn", "Copper", "Golden blonde", "Ash blonde", "Grey", "White"},
    eye_color = {"Dark brown", "Brown", "Hazel", "Amber", "Green", "Grey", "Blue", "Ice blue", "Violet", "Red"},
    clothes_color = {"Linen", "White", "Grey", "Black", "Red", "Blue", "Green", "Brown", "Purple", "Ochre"},
    armor_dye = {"Original", "Crimson", "Royal blue", "Forest green", "Black", "Ivory", "Purple", "Gold", "Teal", "Rust", "Rose"},
    skin = {"#f6d9bf", "#f1c9a5", "#e3b48a", "#d9a374", "#c68c5e", "#a8704a", "#8a5a3a", "#6b4630", "#53362a", "#3b271f"},
}
local R = Rules.R
local PLAYER = DB.get("fighters/player")
local EVERY = 2 -- seconds between looking whether Renown waits

local accounts = {}   -- p -> {acc, dirty = {acc, arm, [slot]}, version, cache}
local refresh = {}
-- The other parts are asked for when they are needed: they lean on this one.
local function part(name) local ok, m = pcall(require, name) return ok and type(m) == "table" and m or nil end
-- A sound or a sparkle that fails must never cost a reward.
local SHOW = {fx = true, sound = true}
local function call(name, fn, ...)
    local m = part(name)
    if not (m and m[fn]) then return nil end
    if SHOW[name] then
        local ok, r = pcall(m[fn], ...)
        return ok and r or nil
    end
    return m[fn](...)
end
S.call = call

-- Characters ---------------------------------------------------------------------------------------------------------------------
local ARCH = {}
for _, ref in DB.get("archetypes/all").archetypes do local a = DB.ref(ref) ARCH[a.id] = a end
S.CLASSES = {}
for _, ref in DB.get("archetypes/all").archetypes do table.insert(S.CLASSES, DB.ref(ref).id) end
function S.archetype(class) return ARCH[class] end
function S.class_name(class) return ARCH[class] and ARCH[class].display_name or "balanced" end

local function item_of(ref) local b = DB.ref(ref) return b and Items.new(b.id, 0) or nil end
local function new_points(a)
    local points = {}
    for i, k in Rules.KEYS do points[k] = a.starting_stats[i] or 0 end
    return points
end
-- Moves of the bare body need nothing: every fighter knows them.
local body
local function body_skills()
    if not body then
        body = {}
        for _, id in {"tiger_knuckle", "force_palm", "hurricane_kick", "flying_knee", "leg_sweep", "battle_cry", "headbutt", "ki_wave", "axe_kick", "somersault_kick", "thunder_clap",
            "second_wind", "raging_demon", "inner_awakening", "one_inch_finale", "cyclone_ascension", "heaven_splitting_roar", "phoenix_dive"} do
            if Tree.path(id) then table.insert(body, id) end
        end
    end
    return body
end
-- The class's kit: its first two Specials the weapon can use, the third that asks least, and its first Super.
local function fixed_kit(char, a, weapon)
    local picks, third, least = {}, nil, math.huge
    for _, usable_only in {true, false} do
        for _, r in a.starter_specials do
            local id = Tree.id(r)
            if #picks < 2 and not table.find(picks, id) and (not usable_only or Tree.usable(char, id, weapon)) then table.insert(picks, id) end
        end
    end
    for _, usable_only in {true, false} do
        for _, r in a.starter_specials do
            local id = Tree.id(r)
            if not table.find(picks, id) and (not usable_only or Tree.usable(char, id, weapon)) then
                local need = 0
                for _, n in Tree.requirements(id) do need += n end
                if need < least then least, third = need, id end
            end
        end
        if third then break end
    end
    return {picks[1] or false, picks[2] or false, third or false}, Tree.id(a.starter_supers[1]) or false
end
function S.new_char(class, name, looks, weapon_id)
    local a = ARCH[class]
    local char = {name = name, class = class, level = 1, xp = 0, picked = 1, looks = looks or {}, points = new_points(a), gear = {}, skills = {}, starter = {}, specials = {false, false, false}, super = false,
        trees = {}, tree_log = {}, moves = {}, auto_spend = false, renown_owed = 0, floors = {}, deep_open = 0, deep_best = 0, done = {}, tracked = "", flags = {}, tally = {}}
    char.gear.weapon = weapon_id and Items.base(weapon_id) and Items.new(weapon_id, 0) or item_of(a.weapons[1])
    for i, slot in Rules.ARMOR do char.gear[slot] = item_of(a.armor[i]) end
    char.specials, char.super = fixed_kit(char, a, Items.bake(char.gear.weapon))
    for _, id in {char.specials[1], char.specials[2], char.specials[3], char.super} do if id then char.skills[id] = 0 char.starter[id] = true end end
    for _, id in body_skills() do char.skills[id] = 0 end
    return char
end
-- Tier 1 weapons the class's first stats allow.
function S.start_weapons(class)
    local a, out = ARCH[class], {}
    local st = new_points(a)
    for _, e in DB.get("loot/gear_pool").entries do
        for _, r in e.weapons do
            local w = DB.ref(r)
            if w.tier == 1 and w.soldier_unit == "" and Rules.meets(st, w) then table.insert(out, w) end
        end
    end
    return out
end

-- Saving --------------------------------------------------------------------------------------------------------------------------
-- What repeats is packed into short text; the rest is kept as it stands.
local function pack_map(t) local out = {} for k, v in t do table.insert(out, k .. "=" .. v) end return table.concat(out, ";") end
local function unpack_map(s)
    local out = {}
    for k, v in string.gmatch(s or "", "([^=;]+)=(-?%d+)") do out[k] = tonumber(v) end
    return out
end
local function pack_items(list) local out = {} for i, x in list do out[i] = Items.pack(x) end return table.concat(out, "|") end
local function pack_char(c)
    local gear, points, starter, trees = {}, {}, {}, {}
    for i, slot in Rules.SLOTS do gear[i] = Items.pack(c.gear[slot]) end
    for i, k in Rules.KEYS do points[i] = c.points[k] end
    for id in c.starter do table.insert(starter, id) end
    for id, picks in c.trees do if #picks > 0 then table.insert(trees, id .. "=" .. table.concat(picks, ",")) end end
    local out = {}
    for _, k in {"name", "class", "level", "xp", "picked", "looks", "specials", "super", "moves", "auto_spend", "renown_owed", "deep_open", "deep_best", "tracked", "week", "week_ticks"} do out[k] = c[k] end
    out.gear, out.points, out.starter, out.trees = table.concat(gear, "|"), table.concat(points, ","), table.concat(starter, ","), table.concat(trees, "|")
    out.skills, out.flags, out.tally, out.floors, out.log, out.done = pack_map(c.skills), pack_map(c.flags), pack_map(c.tally), pack_map(c.floors), table.concat(c.tree_log, ","), table.concat(c.done, ",")
    return out
end
local function words(s) return s and s ~= "" and string.split(s, ",") or {} end
local function unpack_char(d)
    if not ARCH[d.class] then return nil end
    local c = S.new_char(d.class, d.name, d.looks)
    for _, k in {"level", "xp", "picked", "specials", "super", "moves", "auto_spend", "renown_owed", "deep_open", "deep_best", "tracked", "week", "week_ticks"} do if d[k] ~= nil then c[k] = d[k] end end
    for i, s in string.split(d.gear or "", "|") do if Rules.SLOTS[i] then c.gear[Rules.SLOTS[i]] = Items.unpack(s) end end
    for i, n in words(d.points) do if Rules.KEYS[i] then c.points[Rules.KEYS[i]] = tonumber(n) or 0 end end
    c.starter = {}
    for _, id in words(d.starter) do if Tree.path(id) then c.starter[id] = true end end
    for id, xp in unpack_map(d.skills) do if Tree.path(id) then c.skills[id] = xp end end
    for _, s in string.split(d.trees or "", "|") do
        local id, picks = string.match(s, "^([^=]+)=(.+)$")
        if id and Tree.path(id) then c.trees[id] = string.split(picks, ",") end
    end
    c.tree_log, c.done, c.flags, c.tally, c.floors = words(d.log), words(d.done), unpack_map(d.flags), unpack_map(d.tally), unpack_map(d.floors)
    for i = 1, 3 do if c.specials[i] and c.skills[c.specials[i]] == nil then c.specials[i] = false end end
    if c.super and c.skills[c.super] == nil then c.super = false end
    return c
end
-- Saves of older versions are brought up step by step: MIGRATE[v](saved) makes a version v save a version v + 1 one.
local MIGRATE = {}
local function load(p)
    local acc = {family = "", color = "", active = 0, characters = {false, false, false, false, false}, armory = {}, auto = 0, misses = {}, paid = {}, told = {}, tour = {},
        wallet = {gold = 0, jewels = {0, 0, 0, 0, 0}, potions = 0}}
    local d = Store.load(p, "kf.acc")
    if d then
        for v = d.v or 1, S.VERSION - 1 do if MIGRATE[v] then MIGRATE[v](d) end end
        for _, k in {"family", "color", "active", "auto", "paid", "told", "tour", "misses"} do if d[k] ~= nil then acc[k] = d[k] end end
        acc.wallet.gold = d.gold or 0
        for i = 1, 5 do acc.wallet.jewels[i] = d.jewels and d.jewels[i] or 0 end
        for i = 1, S.SLOTS do
            local c = Store.load(p, "kf.c" .. i)
            acc.characters[i] = c and c.class and unpack_char(c) or false
        end
        local arm = Store.load(p, "kf.arm")
        for _, s in string.split(arm and arm.items or "", "|") do table.insert(acc.armory, Items.unpack(s)) end
    end
    if acc.color == "" then
        local n = 0
        for _, b in {string.byte((game.entity(p) or {}).name or "", 1, -1)} do n = (n * 31 + b) % 65536 end
        acc.color = S.COLORS[n % #S.COLORS + 1]
    end
    local uid = 0
    local function number(x) if x then uid += 1 x.uid = uid end end
    for _, c in acc.characters do if c then for _, slot in Rules.SLOTS do number(c.gear[slot]) end end end
    for _, x in acc.armory do number(x) end
    return {acc = acc, uid = uid, dirty = {}, version = 1}
end
local function box(p)
    local b = accounts[p]
    if not b then
        b = load(p)
        accounts[p] = b
    end
    return b
end
local function save(p, b)
    local acc = b.acc
    if b.dirty.acc then
        Store.save(p, "kf.acc", {v = S.VERSION, family = acc.family, color = acc.color, active = acc.active, auto = acc.auto, paid = acc.paid, told = acc.told, tour = acc.tour, misses = acc.misses, gold = acc.wallet.gold, jewels = table.clone(acc.wallet.jewels)})
    end
    if b.dirty.arm then Store.save(p, "kf.arm", {items = pack_items(acc.armory)}) end
    for i = 1, S.SLOTS do if b.dirty[i] then Store.save(p, "kf.c" .. i, acc.characters[i] and pack_char(acc.characters[i]) or {}) end end
    b.dirty = {}
end

-- Reading and marking changes ------------------------------------------------------------------------------------------------------
function S.account(p) return box(p).acc end
function S.char(p) local a = box(p).acc return a.characters[a.active] or nil end
function S.uid(p, item) local b = box(p) b.uid += 1 item.uid = b.uid return item end
-- Keep it: "acc" (purse, family), "arm" (Armory) or nothing for the active character.
function S.touch(p, what)
    local b = box(p)
    b.dirty[what or b.acc.active] = true
end
-- The active fighter changed: saved, worked out anew, and handed to the fight within the same tick.
function S.changed(p)
    local b = box(p)
    b.version += 1
    b.cache = nil
    b.dirty[b.acc.active] = true
    refresh[p] = true
end
-- Goes up with every change that matters to numbers.
function S.version(p) return box(p).version end

-- The numbers ---------------------------------------------------------------------------------------------------------------------
-- What Rules counts with; `swap` = {weapon = item...} tries another piece on, `points` other stats.
function S.stats_of(char, swap, points)
    local st = {level = char.level, max_health = PLAYER.max_health}
    for _, k in Rules.KEYS do st[k] = points and points[k] or char.points[k] end
    for _, slot in Rules.SLOTS do
        local x = char.gear[slot]
        if swap and swap[slot] ~= nil then x = swap[slot] end
        st[slot] = x and Items.bake(x) or nil
    end
    if st.weapon then st.weapon = Items.with_picks(st.weapon, char.moves) end
    return st
end
local FISTS = DB.ref(DB.get("sim_config").default_weapon)
function S.stats(p)
    local b = box(p)
    local char = b.acc.characters[b.acc.active]
    if not char then return nil end
    if not b.cache then
        local st = S.stats_of(char)
        b.cache = {st = st, derived = Rules.derived(st)}
    end
    return b.cache.st, b.cache.derived
end
function S.kit(char) return {char.specials[1], char.specials[2], char.specials[3], char.super} end
-- A Skill in a slot that the stats or the weapon do not allow stays there and does nothing.
local function in_hand(char, id, weapon) return id and char.skills[id] ~= nil and Tree.usable(char, id, weapon) and Tree.live(id) or nil end
-- `p` is nil for a fighter that no player steers (a sworn one of the Kingdom).
function S.spec_of(char, p)
    local st, d
    if p and char == S.char(p) then st, d = S.stats(p) else st = S.stats_of(char) d = Rules.derived(st) end
    local weapon = st.weapon or FISTS
    local acc = p and S.account(p)
    local specials = {}
    for i = 1, 3 do specials[i] = in_hand(char, char.specials[i], weapon) or false end
    local super = in_hand(char, char.super, weapon)
    local plan = Tree.plan(char, S.kit(char))
    local uniques = {}
    for _, slot in Rules.SLOTS do
        local x = char.gear[slot]
        if x and x.rarity == 3 and Rules.meets(st, st[slot]) then
            local values, u = Items.unique_values(x)
            if u then uniques[u.effect] = {id = u.id, values = values, item = x, slot = slot} end
        end
    end
    local stats = {level = char.level}
    for _, k in Rules.KEYS do stats[k] = char.points[k] end
    return {
        team = "kingdom", name = char.name, level = char.level, rank = 0, class = char.class, owner = p,
        hp = d.max_health, mana = d.max_mana, stamina = d.max_stamina, speed = PLAYER.move_speed + d.move_bonus, radius = PLAYER.body_radius, dmg = 100,
        weapon = weapon, weapon_active = not st.weapon or Rules.meets(st, st.weapon), stats = stats,
        armor = {defense = d.defense, barrier = d.barrier, delayed_percent = d.delayed_percent, health_percent = d.health_percent, helm = st.helm, gloves = st.gloves, chest = st.chest, pants = st.pants},
        specials = specials, supers = {super}, unique = DB.ref(weapon.unique) or DB.ref(weapon.heavy_attack), dodge = DB.ref(PLAYER.dodge),
        health_regen_milli = d.health_regen_milli, mana_regen_milli = d.mana_regen_milli, stamina_regen_milli = d.stamina_regen_milli,
        poise_permille = d.poise_permille, super_bonus_milli = d.super_bonus_milli, super_gain_percent = d.super_gain_percent,
        -- plan[id] = {picks, off, all, level}: the tree nodes that count; lines in hundredths of a percent; rules[rule] = {values}
        sheet = {class = char.class, plan = plan, starter = char.starter, cuts = d.cuts, lines = d.cuts.lines, rules = d.cuts.rules, attributes = d.attributes, uniques = uniques, auto = acc and acc.auto or 0, color = acc and acc.color, derived = d, version = p and S.version(p) or 0},
    }
end
function S.spec(p) local char = S.char(p) return char and S.spec_of(char, p) or nil end

-- Rows of the character's numbers, as the Info page lists them: {group, label, value, fmt, text, better}.
S.GROUPS = {"Stats", "Damage", "Vitals", "Defense", "Other", "Gear cuts", "Set bonuses"}
local function show(v, fmt)
    if fmt == "milli" then return string.format("%d.%d", U.div(v, 1000), U.div(math.abs(v) % 1000, 100))
    elseif fmt == "hundredth" then return Items.hundredths(v) .. "%"
    elseif fmt == "tenth" then return Items.hundredths(v * 10) .. "%"
    elseif fmt == "percent" then return v .. "%"
    elseif fmt == "on" then return v > 0 and "On" or "Off" end
    return tostring(v)
end
S.show = show
function S.damages(st)
    local w, out = st.weapon or FISTS, {}
    for i, a in {DB.ref(w.light_attack) or false, DB.ref(w.medium_attack) or false, DB.ref(w.heavy_attack) or false, DB.ref(w.unique) or false} do out[i] = a and Rules.attack_damage(st, w, a) or 0 end
    return out
end
function S.rows(st, d)
    d = d or Rules.derived(st)
    local out = {}
    local function add(group, label, value, fmt, better)
        local r = {group = group, label = label, value = value, fmt = fmt, text = show(value, fmt), better = better == nil and 1 or better}
        table.insert(out, r)
        return r
    end
    for _, k in Rules.KEYS do add("Stats", k == "vitality" and "Health points" or Rules.NAMES[k], st[k]).key = k end
    local w = st.weapon or FISTS
    local dmg = S.damages(st)
    for i, label in {"Combo hit 1", "Combo hit 2", "Combo hit 3", "Unique"} do add("Damage", label, dmg[i]) end
    add("Damage", "Damage bonus (" .. ({[0] = "Melee", "Ranged", "Spells", "Incantations"})[w.school or 0] .. ")", (Rules.action_permille(st, Rules.school_stats(w)) - 1000) * 10, "hundredth")
    add("Vitals", "Health", d.max_health)
    add("Vitals", "Health regen a second", d.health_regen_milli, "milli")
    add("Vitals", "Max Stamina (Agility)", d.max_stamina)
    add("Vitals", "Stamina refill a second", d.stamina_regen_milli, "milli")
    add("Vitals", "Max Mana", d.max_mana).icon = "mana"
    add("Vitals", "Mana refill a second", d.mana_regen_milli, "milli").icon = "mana"
    add("Defense", "Armor", d.defense)
    add("Defense", "Hit damage cut by Armor", d.damage_cut_percent, "percent")
    add("Defense", "Barrier", d.barrier)
    add("Defense", "Delayed damage share", d.delayed_percent, "percent")
    add("Defense", "Percent Health (Increase to max Health)", d.health_percent, "percent")
    add("Other", "Max poise and poise damage (Strength)", d.poise_permille - 1000, "tenth")
    add("Other", "Weight carried", d.weight, nil, 0)
    add("Other", "Carry capacity", d.carry_capacity)
    for _, line in Rules.LINES do if (d.cuts.lines[line] or 0) ~= 0 then add("Gear cuts", Rules.LINE_NAMES[line], d.cuts.lines[line], "hundredth").optional = true end end
    for _, b in Items.bonuses(d.cuts.count) do
        local r = add("Set bonuses", b.chip, 1, "on")
        r.optional, r.sentence = true, b.text
    end
    return out
end
-- Rows that differ: {label, old, now (texts), delta, mood (1 better, -1 worse, 0)}.
function S.compare(before, after)
    local out, later, seen = {}, {}, {}
    for _, r in after do later[r.label] = r end
    local function row(r, old, now)
        local delta = now - old
        table.insert(out, {label = r.label, old = show(old, r.fmt), now = show(now, r.fmt), delta = delta, mood = (delta == 0 or r.better == 0) and 0 or delta > 0 and 1 or -1})
    end
    for _, r in before do
        seen[r.label] = true
        row(r, r.value, later[r.label] and later[r.label].value or 0)
    end
    for _, r in after do if not seen[r.label] then row(r, 0, r.value) end end
    return out
end

-- Purse --------------------------------------------------------------------------------------------------------------------------
function S.gold(p, n)
    local w = S.account(p).wallet
    w.gold = math.max(w.gold + U.div(n, 1), 0)
    S.touch(p, "acc")
    return w.gold
end
-- Kinds 0 to 4: Power, Chance, Chaos, Upgrade, Shuffle.
function S.jewels(p, kind, n)
    local j = S.account(p).wallet.jewels
    j[kind + 1] = math.max(j[kind + 1] + n, 0)
    S.touch(p, "acc")
    return j[kind + 1]
end
function S.toast(p, text, kind) call("ui", "toast", p, text, kind) end

-- Levels -------------------------------------------------------------------------------------------------------------------------
function S.spent(char) local n = 0 for _, v in char.points do n += v end return n end
function S.free_points(char) return math.max(Rules.points_at(char.level) - S.spent(char), 0) end
-- Levels whose points are spent count as picked (the story's "Spend your level").
local function mark_picked(char) char.picked = math.max(char.picked, math.min(char.level, math.max(1, U.div(S.spent(char), R.stat_points_per_level)))) end
-- `n` points laid on top of `points` so that the class's recommended weights hold as well as they can.
function S.spread(class, points, n)
    local weight, sum, total, add = {}, 0, 0, {}
    local rec = ARCH[class].recommended_stats
    for i, k in Rules.KEYS do weight[k] = rec and rec[i] or 0 sum += weight[k] total += points[k] add[k] = 0 end
    for _ = 1, n do
        total += 1
        local best, gap
        for _, k in Rules.KEYS do
            if weight[k] > 0 then
                local g = weight[k] * total - sum * (points[k] + add[k])
                if not best or g > gap then best, gap = k, g end
            end
        end
        add[best] += 1
    end
    return add
end
local function spend_recommended(char)
    local n = S.free_points(char)
    if n <= 0 then return 0 end
    for k, v in S.spread(char.class, char.points, n) do char.points[k] += v end
    char.picked = char.level
    return n
end
-- Armor comes off from the head down until the rest can be carried.
local function shed(p, char)
    for _, slot in Rules.ARMOR do
        local st = S.stats_of(char)
        if Rules.weight(st) <= Rules.carry_capacity(st) then break end
        if char.gear[slot] then
            table.insert(S.account(p).armory, char.gear[slot])
            char.gear[slot] = nil
            S.touch(p, "arm")
        end
    end
end
-- XP: levels, stat points, and Renown for the Kingdom (all of it past the highest level, a tenth before). Returns the XP counted and the levels gained.
function S.xp(p, n)
    local char = S.char(p)
    if not char or n <= 0 then return 0, 0 end
    if char.level < R.max_level then n += U.div(n * (call("realm", "xp_percent", p, true) or 0), 100) end
    local before, xp = char.level, char.xp + n
    while char.level < R.max_level and xp >= Rules.xp_to_next(char.level) do
        xp -= Rules.xp_to_next(char.level)
        char.level += 1
    end
    local spilled = char.level >= R.max_level and xp or 0
    char.xp = char.level >= R.max_level and 0 or xp
    local K = DB.get("kingdom/kingdom_config")
    char.renown_owed += U.div(spilled * K.xp_renown_percent, 100) + U.div((n - spilled) * K.renown_share_percent, 100)
    local gained = char.level - before
    if gained > 0 then
        local spent = char.auto_spend and spend_recommended(char) or 0
        S.changed(p)
        S.toast(p, "Level " .. char.level .. (spent > 0 and ": auto-spend put " .. spent .. " stat points on the " .. S.class_name(char.class) .. " build." or ": " .. gained * R.stat_points_per_level .. " stat points wait at the Trainer."), "level")
        call("sound", "cue", "levelup", p)
        call("fx", "at", "level_up", game.entity(p) and game.entity(p).pos)
        call("skillbook", "learn", p)
        call("quests", "bump", p, "level", gained)
    else S.touch(p) end
    return n, gained
end
-- XP and Renown a quest or an outing pays that waits for the courtyard.
function S.owe_renown(p, n) local c = S.char(p) if c and n > 0 then c.renown_owed += n S.touch(p) end end
local function pay_dues(p)
    local c = S.char(p)
    local owed = c and c.renown_owed or 0
    if owed <= 0 then return end
    if call("realm", "add", p, {renown = owed}) then
        c.renown_owed = 0
        S.touch(p)
        S.toast(p, "+" .. owed .. " Renown for the Kingdom", "renown")
    end
end

-- The Trainer
function S.spend(p, key, n)
    local char = S.char(p)
    n = math.min(n or 1, S.free_points(char))
    if n <= 0 then return "No points to spend: levels give them." end
    char.points[key] += n
    mark_picked(char)
    S.changed(p)
    call("skillbook", "learn", p)
    return ""
end
function S.recommend(p)
    local n = spend_recommended(S.char(p))
    if n == 0 then return "No points to spend: levels give them." end
    S.changed(p)
    call("skillbook", "learn", p)
    return ""
end
function S.confirm(p, points)
    local char = S.char(p)
    local total = 0
    for _, k in Rules.KEYS do total += math.max(math.floor(points[k] or 0), 0) end
    if total > Rules.points_at(char.level) then return "More points than your levels give." end
    for _, k in Rules.KEYS do char.points[k] = math.max(math.floor(points[k] or 0), 0) end
    shed(p, char)
    mark_picked(char)
    S.changed(p)
    call("skillbook", "learn", p)
    return ""
end
function S.respec(p) return S.confirm(p, {}) end
function S.auto_spend(p, on)
    local char = S.char(p)
    char.auto_spend = on
    local n = on and spend_recommended(char) or 0
    S.changed(p)
    if n > 0 then call("skillbook", "learn", p) end
    return n > 0 and "Auto-spend put " .. n .. " stat point" .. (n == 1 and "" or "s") .. " on the " .. S.class_name(char.class) .. " build." or ""
end
function S.page_trainer(p)
    local char = S.char(p)
    if not char then return nil end
    local free, stats = S.free_points(char), {}
    local add = S.spread(char.class, char.points, free)
    for _, k in Rules.KEYS do table.insert(stats, {key = k, name = Rules.NAMES[k], value = char.points[k], cap = math.max(60, char.points[k]), recommended = add[k]}) end
    return {free = free, per_level = R.stat_points_per_level, total = Rules.points_at(char.level), auto = char.auto_spend, stats = stats, weight = Rules.weight(S.stats_of(char)), capacity = Rules.carry_capacity(S.stats_of(char)),
        say = free > 0 and "" or "Levels give points: " .. R.stat_points_per_level .. " for each level you reach.", agility = "Agility also makes your Stamina bar hold 2 more per point."}
end

-- Making, choosing and leaving characters -------------------------------------------------------------------------------------------
local function clean_name(name)
    name = string.gsub(string.gsub(tostring(name or ""), "[%c<>{}|]", ""), "^%s*(.-)%s*$", "%1")
    return name == "" and S.START_NAME or U.head(name, 24)
end
function S.create(p, o)
    if not ARCH[o.class] then return nil, "There is no such class." end
    local b = box(p)
    local at
    for i = 1, S.SLOTS do if not b.acc.characters[i] then at = i break end end
    if o.slot and b.acc.characters[o.slot] == false then at = o.slot end
    if not at then return nil, "All five slots are full. Delete a fighter first." end
    local char = S.new_char(o.class, clean_name(o.name), o.looks, o.weapon)
    for _, slot in Rules.SLOTS do if char.gear[slot] then S.uid(p, char.gear[slot]) end end
    b.acc.characters[at] = char
    b.acc.active = at
    b.dirty.acc = true
    S.changed(p)
    call("skillbook", "learn", p, true)
    return char
end
function S.play(p, slot)
    local acc = S.account(p)
    if not acc.characters[slot] then return "That slot is empty." end
    acc.active = slot
    S.touch(p, "acc")
    S.changed(p)
    return ""
end
-- Gear worn by a deleted fighter goes to the family's Armory.
function S.delete(p, slot)
    local acc = S.account(p)
    local char = acc.characters[slot]
    if not char then return "That slot is empty." end
    for _, s in Rules.SLOTS do if char.gear[s] then table.insert(acc.armory, char.gear[s]) end end
    acc.characters[slot] = false
    if acc.active == slot then
        acc.active = 0
        for i = 1, S.SLOTS do if acc.characters[i] then acc.active = i break end end
    end
    for _, what in {"acc", "arm", slot} do S.touch(p, what) end
    if acc.active > 0 then S.changed(p) end
    return ""
end
function S.restyle(p, looks) S.char(p).looks = looks S.changed(p) return "" end
function S.set_family(p, name, color)
    local acc = S.account(p)
    if name then acc.family = U.head(string.gsub(name, "[%c<>{}|]", ""), 24) end
    if color and string.match(color, "^#%x%x%x%x%x%x$") then acc.color = string.lower(color) end
    S.touch(p, "acc")
    refresh[p] = true
    return ""
end
function S.page_family(p) local a = S.account(p) return {family = a.family, color = a.color, colors = S.COLORS} end
local classes
function S.page_creator(p)
    if not classes then
        classes = {}
        for _, id in S.CLASSES do
            local a = ARCH[id]
            local top, stats, ring = {}, {}, {}
            for i, k in Rules.SCHOOLS do if a.starting_stats[i] > 0 then table.insert(top, {k = k, v = a.starting_stats[i], i = i}) end end
            table.sort(top, function(x, y) return x.v == y.v and x.i < y.i or x.v > y.v end)
            for _, t in top do table.insert(stats, Rules.NAMES[t.k]) table.insert(ring, S.STAT_COLORS[t.k]) end
            local c = S.new_char(id, "")
            local skills, weapons, armor = {}, {}, {}
            for i = 1, 3 do table.insert(skills, {id = Tree.id(a.starter_specials[i]), name = Tree.name(a.starter_specials[i])}) end
            table.insert(skills, {id = Tree.id(a.starter_supers[1]), name = Tree.name(a.starter_supers[1])})
            for _, w in S.start_weapons(id) do
                table.insert(weapons, {id = w.id, name = w.display_name, shield = w.shield, note = Items.types_text(w) .. " · " .. (w.shield and "Shield: tap strikes, hold blocks" or w.two_handed and "Two-handed" or "One-handed")})
            end
            for _, slot in Rules.ARMOR do if c.gear[slot] then armor[slot] = c.gear[slot].id end end
            table.insert(classes, {id = id, name = a.display_name, text = a.description, weapon = Items.base(c.gear.weapon.id).display_name, weapon_id = c.gear.weapon.id, stats = table.concat(stats, " · "), ring = ring, skills = skills, weapons = weapons, armor = armor})
        end
    end
    local slots = {}
    for i, c in S.account(p).characters do slots[i] = c and {name = c.name, class = c.class, class_name = S.class_name(c.class), level = c.level, active = i == S.account(p).active} or false end
    return {classes = classes, looks = S.LOOKS, slots = slots, default = {sex = 0, face = 0, hair = 0, skin = 2}}
end

-- The Info page ------------------------------------------------------------------------------------------------------------------
-- What a fighter should see to before going out: {label, ok, text, fixable}.
function S.check(p)
    local char = S.char(p)
    local out = {}
    local function line(label, ok, problem, fixable) table.insert(out, {label = label, ok = ok, text = ok and "ok" or problem, fixable = fixable and not ok}) end
    line("Weapon", char.gear.weapon ~= nil, "none in your main hand: open the Armory")
    line("Armor", char.gear.helm ~= nil or char.gear.gloves ~= nil or char.gear.chest ~= nil or char.gear.pants ~= nil, "none worn: open the Armory")
    local better = call("gear", "better_count", p) or 0
    if better > 0 then line("Gear", false, better .. " better piece" .. (better == 1 and " waits" or "s wait") .. " in the Armory", true) end
    local empty = call("skillbook", "fillable", p) or 0
    line("Skills", empty == 0, empty .. " slot" .. (empty == 1 and "" or "s") .. " empty with a Skill to put in", true)
    line("Level", char.picked >= char.level, "stat points wait at the Trainer")
    return out
end
function S.fix(p) call("gear", "best", p) call("skillbook", "fill", p) return "" end
function S.page_character(p)
    local char = S.char(p)
    if not char then return nil end
    local st, d = S.stats(p)
    local groups = {}
    local rows = S.rows(st, d)
    for _, title in S.GROUPS do
        local mine = {}
        for _, r in rows do if r.group == title then table.insert(mine, {label = r.label, value = r.text, raw = r.value, sentence = r.sentence, icon = r.icon, key = r.key}) end end
        if #mine > 0 then table.insert(groups, {title = title, rows = mine}) end
    end
    local gear = {}
    for _, slot in Rules.SLOTS do
        local x = char.gear[slot]
        local b = x and Items.bake(x)
        table.insert(gear, {slot = slot, slot_name = Items.SLOT_NAMES[slot], empty = not b, id = b and b.id, uid = x and x.uid, name = b and b.display_name or "Empty", rarity = x and x.rarity or 0, tier = b and b.tier or 0, level = x and x.level or 0,
            counts = not b or Rules.meets(st, b)})
    end
    local function skill(id, slot)
        return {id = id, name = Tree.name(id), slot = slot, purpose = (Tree.purpose(id)), level = Tree.level(char, id), text = Tree.data(id).description, on = in_hand(char, id, st.weapon or FISTS) ~= nil}
    end
    local specials = {}
    for i = 1, 3 do if char.specials[i] then table.insert(specials, skill(char.specials[i], "Special " .. i)) end end
    return {name = char.name, class = char.class, class_name = S.class_name(char.class), level = char.level, xp = char.xp, need = Rules.xp_to_next(char.level), family = S.account(p).family, color = S.account(p).color,
        gold = S.account(p).wallet.gold, jewels = S.account(p).wallet.jewels, renown_owed = char.renown_owed, gear = gear,
        skills = {{title = "Specials", list = specials}, {title = "Super", list = char.super and {skill(char.super, "Super")} or {}}}, groups = groups, check = S.check(p)}
end

-- What main calls ----------------------------------------------------------------------------------------------------------------
function S.start()
    Store.packer(function(p) local b = accounts[p] if b and next(b.dirty) ~= nil then save(p, b) end end)
    Items.index()
    Tree.path("fireball")
end
function S.join(p)
    accounts[p] = nil
    box(p)
end
function S.leave(p)
    local b = accounts[p]
    if not b then return end
    call("skillbook", "flush", p)
    Store.flush(p)
    accounts[p] = nil
    refresh[p] = nil
end
local due, dues = 0, 0
function S.tick(dt)
    for p in refresh do
        refresh[p] = nil
        if game.entity(p) then call("player", "refresh", p) end
    end
    due += dt
    if due < EVERY then return end
    due = 0
    local Go = require("go")
    for p, b in accounts do
        if not game.entity(p) then accounts[p] = nil continue end
        local at = Go.place(p)
        if at == nil or at == "castle" then pay_dues(p) end
    end
end
return S
