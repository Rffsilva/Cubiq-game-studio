-- world: none
-- What a player does with gear: wearing it, the family's Armory, the Celestial Blacksmith, the Weapon Master, the Kingdom Bank's shelf.
-- Pieces are named by their uid (S.char(p).gear[slot].uid, account.armory[i].uid). Functions behind buttons answer "" or say why not / what happened.
--
-- A tile = {uid, id, name, slot ("weapon".."pants"), slot_name, rarity (0 Normal 1 Uncommon 2 Rare 3 Unique), rim ("common", "uncommon", "rare", "unique"), tier, level, cut (name or ""), attrs (how many),
--     worn, where ("worn" | "Armory"), verdict ("up", "down", "lock", "same" or "" when worn), sale}
-- A card (Gear.card(p, uid) or Gear.card(p, item)) = a tile with {sub, lines = {{text, kind = "stat" | "cut" | "attribute" | "unique" | "gain" | "loss"}}, reqs = {{label, have, need}},
--     rows = {{label, old, now, delta, mood (1 better, -1 worse)}} against what is worn, state = {text, kind ("good", "bad" or nil)}}
-- Gear.page_armory(p, filter) -> {slots = {{slot, name}}, items = {tiles, worn first}, selected = card or nil, totals = {{k, v}}, bonuses = {{chip, text}}, better (pieces waiting), gold, jewels}
--     filter = {slot = "helm" or nil, uid = chosen}      Gear.equip(p, uid), Gear.unequip(p, slot), Gear.best(p) -> slots changed, Gear.sell(p, {uids}) -> gold
-- Gear.page_blacksmith(p, uid, extras) -> {jewels = {{name, kind, n}}, steel, items = {tiles}, selected = nil or {card, upgrade = {next (level), jewel, chance, fail, can ("" or why not), rows, cost = {3}, extras = {3} or nil, extra_percent,
--     insurance (gold, 0 when none), warning}, attributes = {add (text), can_add, list = {{index, text}}}, recut = {cuts = {{id, name, main, small, two, four, current}}, gold, free, why}}}
--     Gear.upgrade(p, uid, extras {Power, Chance, Chaos}, insured) -> text, result; Gear.add_attribute(p, uid); Gear.shuffle_attribute(p, uid, index); Gear.recut(p, uid, cut_id, steel)
-- Gear.page_weapon_master(p) -> {weapon, id, moves = {{slot, kind = "ender" | "unique", picks = {{index, id, name, job, sentence, numbers, current}}}}} or {empty = text}      Gear.pick_move(p, kind, index)
-- Gear.page_bank(p) -> {armory = {tiles}, bank = {tiles with index, stored_by}, capacity}      Gear.bank_put(p, uid), Gear.bank_take(p, index)
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Items = require("gear_items")
local Roll = require("loot_roll")
local S = require("sheet")
local div = U.div
local Gear = {}
local JEWELS = DB.get("loot/jewel_table")
local CHAOS_SEED = 1000000000
local function perk(name) return S.call("realm", "perk", name) or 0 end
local function cue(name, p) S.call("sound", "cue", name, p) end

Gear.bake, Gear.base = Items.bake, Items.base
-- An item by what it should be (see Roll.piece). The caller gives it with Gear.give.
function Gear.roll(o) return Roll.piece(o) end
function Gear.name(item) return Items.base(item.id).display_name end

-- Finding -------------------------------------------------------------------------------------------------------------------------
-- The item with this uid, its slot when it is worn, its place in the Armory when not.
function Gear.find(p, uid)
    local char, acc = S.char(p), S.account(p)
    if char then for slot, x in char.gear do if x.uid == uid then return x, slot end end end
    for i, x in acc.armory do if x.uid == uid then return x, nil, i end end
    return nil
end
local function changed(p, item, worn)
    if item then Items.touch(item) end
    if worn then S.changed(p) else S.touch(p, "arm") end
end

-- Better or worse: tier counts most, then the upgrade level, the play style worn most, the number of attributes.
function Gear.score(item, preferred)
    if not item then return -1 end
    local b = Items.bake(item)
    return b.tier * 1000000 + item.level * 1000 + ((preferred or "") ~= "" and b.cut == preferred and 500 or 0) + #item.attrs
end
local function preferred(char)
    local st = {}
    for _, slot in Rules.ARMOR do st[slot] = Items.bake(char.gear[slot]) end
    return Roll.favored_cut(char.class, st)
end
Gear.preferred_cut = preferred
local function weight_with(st, slot, b) return Rules.weight(st) - (st[slot] and st[slot].weight or 0) + b.weight end
-- "" when the fighter can wear it now. Something lighter than what is worn is never too heavy.
function Gear.why_not(p, item)
    local st, d = S.stats(p)
    local b, slot = Items.bake(item), Items.slot(item)
    for _, k in Rules.required_stats(b) do if st[k] < b.requirement then return "Needs " .. b.requirement .. " " .. Rules.NAMES[k] end end
    local w = weight_with(st, slot, b)
    if w > d.carry_capacity and w > d.weight then return "Too heavy: " .. w .. " of " .. d.carry_capacity end
    return ""
end
-- Whether loot is worth putting on by itself: better, wearable, and no loss of Armor or Barrier.
function Gear.is_upgrade(p, item, pref)
    local char = S.char(p)
    local worn = char.gear[Items.slot(item)]
    if Gear.score(item, pref) <= Gear.score(worn, pref) then return false end
    local a, b = Items.bake(worn), Items.bake(item)
    if a and b._class == "ArmorData" and (b.defense < a.defense or b.barrier < a.barrier) then return false end
    return Gear.why_not(p, item) == ""
end

-- Wearing -------------------------------------------------------------------------------------------------------------------------
local function put_on(p, item, at)
    local char, acc = S.char(p), S.account(p)
    local slot = Items.slot(item)
    local old = char.gear[slot]
    if at then table.remove(acc.armory, at) end
    if old then table.insert(acc.armory, old) end
    char.gear[slot] = item
    S.touch(p, "arm")
    S.changed(p)
end
function Gear.equip(p, uid)
    local item, slot, at = Gear.find(p, uid)
    if not item then return "That piece isn't in the Armory." end
    if slot then return "" end
    local why = Gear.why_not(p, item)
    if why ~= "" then return why end
    put_on(p, item, at)
    cue("weapon_equip", p)
    S.call("skillbook", "learn", p)
    return ""
end
function Gear.unequip(p, slot)
    local char = S.char(p)
    local x = char.gear[slot]
    if not x then return "" end
    char.gear[slot] = nil
    table.insert(S.account(p).armory, x)
    S.touch(p, "arm")
    S.changed(p)
    return ""
end
-- The best piece of the Armory for every slot that has a better one: {[slot] = {item, place}}.
local function better(p)
    local char, out, top = S.char(p), {}, {}
    if not char then return out end
    local pref = preferred(char)
    for _, slot in Rules.SLOTS do top[slot] = Gear.score(char.gear[slot], pref) end
    for i, x in S.account(p).armory do
        local slot, score = Items.slot(x), Gear.score(x, pref)
        if score > top[slot] and Gear.why_not(p, x) == "" then top[slot] = score out[slot] = {x, i} end
    end
    return out
end
function Gear.better_count(p) local n = 0 for _ in better(p) do n += 1 end return n end
function Gear.best(p)
    local n = 0
    for _, slot in Rules.SLOTS do
        local b = better(p)[slot]
        if b then put_on(p, b[1], b[2]) n += 1 end
    end
    if n > 0 then cue("weapon_equip", p) end
    return n
end
-- A piece for the family: into the Armory, or straight on when it is better. Returns true when it is worn now.
function Gear.give(p, item, keep)
    S.uid(p, item)
    local char = S.char(p)
    if not keep and char and Gear.is_upgrade(p, item, preferred(char)) then put_on(p, item) return true end
    table.insert(S.account(p).armory, item)
    S.touch(p, "arm")
    return false
end
function Gear.sell(p, uids)
    local gold = 0
    for _, uid in uids do
        local x, _, at = Gear.find(p, uid)
        if at then
            gold += Items.sale_value(x)
            table.remove(S.account(p).armory, at)
        end
    end
    if gold > 0 then S.gold(p, gold) S.touch(p, "arm") cue("coins", p) end
    return gold
end

-- Tiles and cards -------------------------------------------------------------------------------------------------------------------
local function tile(p, item, slot, pref)
    local b, own = Items.bake(item), slot or Items.slot(item)
    local verdict = ""
    if not slot and S.char(p) then
        local mine, now = Gear.score(item, pref), Gear.score(S.char(p).gear[own], pref)
        verdict = Gear.why_not(p, item) ~= "" and "lock" or mine > now and "up" or mine < now and "down" or "same"
    end
    return {uid = item.uid, id = item.id, name = b.display_name, slot = own, slot_name = Items.SLOT_NAMES[own], rarity = item.rarity, rim = Items.RIM[item.rarity], tier = b.tier, level = item.level, cut = Items.cut_name(Rules.cut(b.cut)),
        attrs = #item.attrs, worn = slot ~= nil, where = slot and "worn" or "Armory", verdict = verdict, sale = Items.sale_value(item)}
end
-- What a piece is by itself, in lines.
function Gear.lines(item)
    local b, out = Items.bake(item), {}
    local function line(text, kind) table.insert(out, {text = text, kind = kind}) end
    local percent = Rules.level_percent(b)
    if b._class == "WeaponData" then
        line("Damage " .. div(b.damage * percent + 50, 100) .. (item.level > 0 and " (+" .. percent - 100 .. "% from +" .. item.level .. ")" or ""), "stat")
        line(Items.types_text(b) .. (b.shield and " · Shield" or b.two_handed and " · Two-handed" or " · One-handed"), "stat")
        if b.spell_power > 0 then line("Spell Power " .. b.spell_power, "stat") end
    else
        line((Rules.TYPE_NAMES[b.armor_type] or "Untyped") .. " armor", "stat")
        for _, f in {{"defense", "Armor %d"}, {"barrier", "Barrier %d"}, {"glancing_percent", "Delayed damage %d%%"}, {"health_percent", "Health +%d%%"}} do
            if b[f[1]] > 0 then line(string.format(f[2], div(b[f[1]] * percent + 50, 100)), "stat") end
        end
        if Rules.cut(b.cut) then line(Items.cut_name(Rules.cut(b.cut)) .. ": " .. Items.cut_lines(b), "cut") end
    end
    line("Weight " .. b.weight, "stat")
    for _, code in item.attrs do line(Items.attribute_name(code) .. ": " .. Items.attribute_text(code), "attribute") end
    if item.rarity == 3 then line(Items.unique_text(item), "unique") end
    return out
end
local CARD_ROWS = {Armor = true, Barrier = true, ["Weight carried"] = true, ["Combo hit 1"] = true, ["Combo hit 2"] = true, ["Combo hit 3"] = true, Unique = true, ["Max Mana"] = true, Health = true}
local function compare_rows(p, slot, item)
    local before, after = S.rows(S.stats(p)), S.rows(S.stats_of(S.char(p), {[slot] = item}))
    local out = {}
    for _, r in S.compare(before, after) do
        if CARD_ROWS[r.label] and (r.delta ~= 0 or r.label == "Weight carried") then
            if r.label == "Weight carried" then r.label = "Weight" r.mood = -math.sign(r.delta) end
            table.insert(out, r)
        end
    end
    return out
end
local function bonus_changes(p, slot, item)
    local function on(st)
        local out = {}
        for _, b in Items.bonuses(Rules.cut_totals(Rules.active_armor(st)).count) do out[b.chip] = b end
        return out
    end
    local was, now, out = on((S.stats(p))), on(S.stats_of(S.char(p), {[slot] = item})), {}
    for k, b in now do if not was[k] then table.insert(out, {text = "Gains " .. k .. ": " .. b.text, kind = "gain"}) end end
    for k, b in was do if not now[k] then table.insert(out, {text = "Loses " .. k .. ": " .. b.text, kind = "loss"}) end end
    return out
end
function Gear.card(p, what)
    local item, slot = what, nil
    if type(what) ~= "table" then item, slot = Gear.find(p, what) end
    if not item then return nil end
    local char = S.char(p)
    local c = tile(p, item, slot, char and preferred(char))
    local b = Items.bake(item)
    c.sub = Items.RARITY[item.rarity] .. " · " .. string.lower(c.slot_name) .. " · tier " .. b.tier .. (item.level > 0 and " · +" .. item.level or "")
    c.lines, c.reqs = Gear.lines(item), {}
    if not char then c.rows, c.state = {}, {text = ""} return c end
    for _, k in Rules.required_stats(b) do table.insert(c.reqs, {label = Rules.NAMES[k], have = char.points[k], need = b.requirement}) end
    if c.worn then
        c.rows = {}
        c.state = Rules.meets(char.points, b) and {text = "Worn now"} or {text = "Worn, but it asks for more than you have", kind = "bad"}
        return c
    end
    c.rows = compare_rows(p, c.slot, item)
    if c.slot ~= "weapon" then for _, l in bonus_changes(p, c.slot, item) do table.insert(c.lines, l) end end
    local why = Gear.why_not(p, item)
    c.state = why ~= "" and {text = why, kind = "bad"} or c.verdict == "up" and {text = "Better for you", kind = "good"} or c.verdict == "down" and {text = "Worse than what you wear", kind = "bad"} or {text = "Same as what you wear"}
    return c
end
-- Worn pieces first, then the Armory from the best down.
local function tiles(p, filter)
    local char, out = S.char(p), {}
    local pref = char and preferred(char)
    if char then for _, slot in Rules.SLOTS do if char.gear[slot] and (not filter or filter == slot) then table.insert(out, tile(p, char.gear[slot], slot, pref)) end end end
    local rest, score = {}, {}
    for _, x in S.account(p).armory do
        if not filter or Items.slot(x) == filter then
            local t = tile(p, x, nil, pref)
            score[t] = Gear.score(x, pref)
            table.insert(rest, t)
        end
    end
    table.sort(rest, function(a, b) return score[a] == score[b] and a.uid < b.uid or score[a] > score[b] end)
    return table.move(rest, 1, #rest, #out + 1, out)
end
function Gear.page_armory(p, filter)
    filter = filter or {}
    if not S.char(p) then return nil end
    local st, d = S.stats(p)
    local items, slots, bonuses = tiles(p, filter.slot), {}, {}
    for _, slot in Rules.SLOTS do table.insert(slots, {slot = slot, name = Items.SLOT_NAMES[slot]}) end
    for _, b in Items.bonuses(d.cuts.count) do table.insert(bonuses, {chip = b.chip, text = b.text}) end
    local wallet = S.account(p).wallet
    return {slots = slots, items = items, selected = Gear.card(p, filter.uid or items[1] and items[1].uid), better = Gear.better_count(p), bonuses = bonuses, gold = wallet.gold, jewels = wallet.jewels,
        totals = {{k = "Defense", v = tostring(d.defense)}, {k = "Barrier", v = tostring(d.barrier)}, {k = "Weight", v = d.weight .. " of " .. d.carry_capacity}, {k = "Health", v = tostring(d.max_health)}}, level = st.level}
end

-- The Celestial Blacksmith ------------------------------------------------------------------------------------------------------------
local function next_jewel(level) return level < JEWELS.max_level and JEWELS.jewel_by_level[level + 1] or nil end
local function takes_extras(level) return level + 1 >= JEWELS.extra_jewels_from_level end
function Gear.chance(level, extras)
    if level >= JEWELS.max_level then return 0 end
    local base = JEWELS.success_percent[level + 1]
    local c = base
    if takes_extras(level) and extras then
        for k = 1, 3 do c += math.max(extras[k] or 0, 0) * JEWELS.extra_jewel_percent[k] end
        c = math.min(c, math.max(JEWELS.max_success_percent, base))
    end
    return c < 100 and math.min(c + perk("artisan_success"), 100) or c
end
local function failed_level(level) local to = JEWELS.fail_to[level + 1] return to < 0 and -1 or math.min(level, to) end
local function insurance(item)
    if item.level >= JEWELS.max_level or failed_level(item.level) >= 0 then return 0 end
    local gold = div(JEWELS.insurance_gold_per_tier * math.max(Items.base(item.id).tier, 1) * JEWELS.insurance_step_percent[item.level + 1], 100)
    return div(gold * (100 - math.min(perk("artisan_insure"), 50)), 100)
end
local function cost(item, extras)
    local out, kind = {0, 0, 0}, next_jewel(item.level)
    if kind then out[kind + 1] = 1 end
    if kind and takes_extras(item.level) and extras then for k = 1, 3 do out[k] += math.max(extras[k] or 0, 0) end end
    return out
end
local function upgrade_problem(p, item, extras, insured)
    local kind, w = next_jewel(item.level), S.account(p).wallet
    if not kind then return "It is at the top upgrade level.", "MAXED" end
    if w.jewels[kind + 1] == 0 then return "No such jewel in the Armory.", "NO_JEWEL" end
    for k, n in cost(item, extras) do if w.jewels[k] < n then return "Not enough jewels for the extras.", "NO_EXTRA" end end
    if insured and w.gold < insurance(item) then return "Not enough gold for the insurance.", "NO_GOLD" end
    return "", "OK"
end
-- One try with a jewel: +1, or back to +6, or from +9 on the piece is lost unless it was insured.
function Gear.upgrade(p, uid, extras, insured)
    local item, slot, at = Gear.find(p, uid)
    if not item then return "That piece isn't in the Armory.", "NONE" end
    local why, code = upgrade_problem(p, item, extras, insured)
    if why ~= "" then return why, code end
    local odds, name = Gear.chance(item.level, extras), Gear.name(item)
    for k, n in cost(item, extras) do if n > 0 then S.jewels(p, k - 1, -n) end end
    local premium = insured and insurance(item) or 0
    if premium > 0 then S.gold(p, -premium) end
    if game.random(0, 99) < odds then
        item.level += 1
        changed(p, item, slot)
        cue("gem_upgrade", p)
        S.call("quests", "bump", p, "upgrades_done", 1)
        return "Success: " .. name .. " is now +" .. item.level .. ".", "UPGRADED"
    end
    cue("gem_upgrade_fail", p)
    if premium > 0 then S.gold(p, div(premium * perk("artisan_salvage"), 100)) end
    local to = failed_level(item.level)
    if to < 0 and premium > 0 then return "The Jewel of Chaos failed, and the insurance paid: " .. name .. " is still +" .. item.level .. ".", "SAVED" end
    if to < 0 then
        if slot then S.char(p).gear[slot] = nil else table.remove(S.account(p).armory, at) end
        changed(p, item, slot)
        cue("gem_destroyed", p)
        return "The Jewel of Chaos failed: " .. name .. " was destroyed.", "DESTROYED"
    end
    item.level = to
    changed(p, item, slot)
    return "The jewel failed: " .. name .. " is +" .. item.level .. ".", "FAILED"
end
function Gear.add_attribute(p, uid)
    local item, slot = Gear.find(p, uid)
    if not item then return "That piece isn't in the Armory." end
    if item.rarity >= 2 then return "It is already Rare." end
    if S.account(p).wallet.jewels[4] <= 0 then return "No such jewel in the Armory." end
    local code = Roll.one_attribute(game.random(0, CHAOS_SEED), item, (S.stats(p)))
    if not code then return "No attribute left to roll." end
    table.insert(item.attrs, code)
    item.rarity += 1
    S.jewels(p, 3, -1)
    changed(p, item, slot)
    cue("gem_enchant", p)
    return ""
end
function Gear.shuffle_attribute(p, uid, index)
    local item, slot = Gear.find(p, uid)
    if not item or not item.attrs[index] then return "No attributes to shuffle." end
    if S.account(p).wallet.jewels[5] <= 0 then return "No such jewel in the Armory." end
    local code = Roll.one_attribute(game.random(0, CHAOS_SEED), item, (S.stats(p)))
    if not code then return "No attribute left to roll." end
    item.attrs[index] = code
    S.jewels(p, 4, -1)
    changed(p, item, slot)
    cue("gem_enchant", p)
    return ""
end
local function steel() local s = S.call("realm", "state") return s and s.tempered or 0 end
-- Another cut of the same class, for gold or one tempered steel of the Kingdom's forge.
function Gear.recut(p, uid, cut_id, with_steel)
    local item, slot = Gear.find(p, uid)
    local own = item and Rules.cut(Items.bake(item).cut)
    if not own then return "This piece has no cut." end
    if item.rarity == 3 then return "A Unique's cut is fixed." end
    local to = Rules.cut(cut_id)
    if not to or to.archetype ~= own.archetype then return "Not a cut of this class." end
    if to.id == own.id then return "It has that cut already." end
    local gold = Rules.CUTS.recut_gold_per_tier * math.max(Items.base(item.id).tier, 1)
    if with_steel then
        if not S.call("realm", "use_steel", p) then return "No tempered steel left. The price is gold now." end
    else
        if S.account(p).wallet.gold < gold then return "Not enough gold." end
        S.gold(p, -gold)
    end
    item.cut = cut_id
    changed(p, item, slot)
    cue("gem_prime", p)
    return ""
end
function Gear.page_blacksmith(p, uid, extras)
    local jewels, w = {}, S.account(p).wallet
    for k, name in S.JEWELS do table.insert(jewels, {name = name, kind = ({"power", "chance", "chaos", "upgrade", "shuffle"})[k], n = w.jewels[k]}) end
    local items = tiles(p)
    local out = {jewels = jewels, gold = w.gold, steel = steel(), items = items, tabs = {"Upgrade", "Attributes", "Recut"},
        notes = {Attributes = "Jewel of Upgrade: adds an attribute, raises the rarity. Jewel of Shuffle: rerolls one attribute.",
            Recut = "Recut: another cut of the same class for " .. Rules.CUTS.recut_gold_per_tier .. " gold a tier, or free with a tempered steel from the forge. Attributes, rarity and level stay."}}
    local item, slot = Gear.find(p, uid or items[1] and items[1].uid)
    if not item then return out end
    local b, sel = Items.bake(item), {card = Gear.card(p, item.uid)}
    out.selected = sel
    local kind = next_jewel(item.level)
    if kind then
        local up = table.clone(item)
        up.level += 1
        local to = failed_level(item.level)
        local fail = to < 0 and "the piece is destroyed" or to == item.level and "it stays +" .. to or "it goes back to +" .. to
        local chance = Gear.chance(item.level, extras)
        sel.upgrade = {next = item.level + 1, jewel = S.JEWELS[kind + 1], kind = kind, chance = chance, fail = chance >= 100 and "It cannot fail." or "Fails: " .. fail, can = (upgrade_problem(p, item, extras)), cost = cost(item, extras),
            rows = compare_rows(p, slot or Items.slot(item), up), insurance = insurance(item), extras = takes_extras(item.level) and {extras and extras[1] or 0, extras and extras[2] or 0, extras and extras[3] or 0} or nil,
            extra_percent = JEWELS.extra_jewel_percent, max_percent = JEWELS.max_success_percent, warning = to < 0 and "Really? On a failure " .. fail .. ". Press again to try." or ""}
    else sel.upgrade = {can = "It is at the top upgrade level.", chance = 0, rows = {}, cost = {0, 0, 0}, insurance = 0, fail = ""} end
    local list = {}
    for i, code in item.attrs do table.insert(list, {index = i, text = Items.attribute_name(code) .. ": " .. Items.attribute_text(code)}) end
    sel.attributes = {list = list, can_add = item.rarity < 2 and w.jewels[4] > 0, add = "Jewel of Upgrade: add an attribute, " .. (item.rarity < 2 and "make it " .. Items.RARITY[item.rarity + 1] or "Rare can't take it")}
    local own = Rules.cut(b.cut)
    if own then
        local cuts = {}
        for _, c in Rules.cuts_of(own.archetype) do
            local as = DB.copy(b, {cut = c.id})
            table.insert(cuts, c.id == own.id and 1 or #cuts + 1, {id = c.id, name = Items.cut_name(c), lines = Items.cut_lines(as), two = Items.bonus_text(c, 2), four = Items.bonus_text(c, 4), current = c.id == own.id})
        end
        sel.recut = {cuts = cuts, gold = Rules.CUTS.recut_gold_per_tier * math.max(b.tier, 1), free = out.steel > 0, why = item.rarity == 3 and "A Unique's cut is fixed." or ""}
    end
    return out
end

-- The Weapon Master ------------------------------------------------------------------------------------------------------------------
local JOBS = {balanced = true, ["single target"] = true, crowd = true, reach = true, mobility = true, control = true, ["damage over time"] = true, support = true}
local function job_and_sentence(purpose, a)
    local lead, rest = string.match(purpose, "^([^:]+):%s*(.+)$")
    lead = lead and string.lower(lead)
    if not lead or not JOBS[lead] then
        lead, rest = a.area_radius > 0 and "crowd" or a.projectile and "reach" or a.move_distance and a.move_distance > 60 and "mobility" or "single target", purpose
    end
    if rest ~= "" then rest = string.upper(string.sub(rest, 1, 1)) .. string.sub(rest, 2) .. (string.sub(rest, -1) == "." and "" or ".") end
    return lead, rest
end
function Gear.page_weapon_master(p)
    local char = S.char(p)
    local w = char and Items.bake(char.gear.weapon)
    local set = Items.move_set(w)
    if not set then return {empty = "Bring me a weapon. Fists have no moves to change: put a weapon in your main hand at the Armory."} end
    local now = char.moves[set.family] or {0, 0}
    local function side(slot, kind, list, purposes, cur)
        local picks = {}
        for i, ref in list do
            local a = DB.ref(ref)
            local job, sentence = job_and_sentence(purposes and purposes[i] or a.description or "", a)
            table.insert(picks, {index = i - 1, id = a.id, name = a.display_name, job = job, sentence = sentence, current = i - 1 == cur, numbers = "Frames " .. a.startup .. "/" .. a.active .. "/" .. a.recovery .. "   Damage " .. a.damage_percent .. "%"
                .. (a.stamina_cost > 0 and "   Stamina " .. a.stamina_cost or "") .. (a.health_cost_percent > 0 and "   Health " .. a.health_cost_percent .. "%" or "")})
        end
        return {slot = slot, kind = kind, picks = picks}
    end
    return {weapon = w.display_name, family = set.display_name, id = w.id, shield = w.shield and "With this shield, tap to strike with the Unique and hold to block." or nil,
        moves = {side("Combo ender", "ender", set.enders, set.ender_purposes, now[1]), side("Unique", "unique", set.uniques, set.unique_purposes, now[2])}}
end
function Gear.pick_move(p, kind, index)
    local char = S.char(p)
    local set = char and Items.move_set(Items.bake(char.gear.weapon))
    if not set or not (kind == "ender" and set.enders or set.uniques)[index + 1] then return "That weapon has no such move." end
    local now = char.moves[set.family] or {0, 0}
    now[kind == "ender" and 1 or 2] = index
    char.moves[set.family] = (now[1] > 0 or now[2] > 0) and now or nil
    S.changed(p)
    return ""
end

-- The Kingdom Bank's shelf: pieces every member may take ---------------------------------------------------------------------------------
function Gear.page_bank(p)
    local armory, bank = {}, {}
    local pref = S.char(p) and preferred(S.char(p))
    for _, x in S.account(p).armory do table.insert(armory, tile(p, x, nil, pref)) end
    for i, s in S.call("realm", "bank") or {} do
        local x = Items.unpack(s.piece)
        if x then
            local t = tile(p, x, nil, pref)
            t.index, t.stored_by = i, s.stored_by
            table.insert(bank, t)
        end
    end
    local slots = perk("bank_slots")
    return {armory = armory, bank = bank, capacity = slots > 0 and slots or Roll.CONFIG.kingdom_capacity}
end
function Gear.bank_put(p, uid)
    local x, _, at = Gear.find(p, uid)
    if not at then return "That piece isn't in the Armory." end
    if not S.call("realm", "bank_put", p, {piece = Items.pack(x)}) then return "The Kingdom Bank is full." end
    table.remove(S.account(p).armory, at)
    S.touch(p, "arm")
    return ""
end
function Gear.bank_take(p, index)
    local s = S.call("realm", "bank_take", index)
    local x = s and Items.unpack(s.piece)
    if not x then return "That piece isn't in the Kingdom Bank." end
    Gear.give(p, x, true)
    return ""
end
return Gear
