-- world: none
-- Gear pieces: a saved piece is {uid, id, rarity (0 Normal 1 Uncommon 2 Rare 3 Unique), level (0..12), cut ("" = as made), attrs = {codes}}.
-- Items.bake(item) gives the WeaponData or ArmorData with rarity, attributes, gear_level and cut on it: what fight, look and pages read.
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Items = {}
Items.RARITY = {[0] = "Normal", "Uncommon", "Rare", "Unique"}
Items.RIM = {[0] = "common", "uncommon", "rare", "unique"}
Items.SLOT_OF = {[0] = "helm", "gloves", "chest", "pants"}
Items.SLOT_NAMES = {weapon = "Weapon", helm = "Helm", gloves = "Gloves", chest = "Chest", pants = "Pants"}
Items.SIZES = {[0] = "Small", "Medium", "Large"}
Items.MAX_LEVEL = 12

local base, class_of, path_of, unique_of = {}, {}, {}, {}
local ready = false
local function index()
    if ready then return end
    ready = true
    for _, group in {"weapons", "armor", "uniques"} do
        for _, path in DB.list(group) do
            local v = DB.get(path)
            if (v._class == "WeaponData" or v._class == "ArmorData") and v.id ~= "" then base[v.id] = v path_of[v.id] = path end
        end
    end
    for _, e in DB.get("loot/gear_pool").entries do
        for _, list in {e.weapons, e.armor} do for _, r in list do class_of[DB.ref(r).id] = e.archetype end end
    end
    for _, u in DB.get("loot/uniques").uniques do
        local piece = DB.ref(u.piece)
        class_of[piece.id] = u.archetype
        unique_of[piece.id] = u
    end
    for _, ref in DB.get("archetypes/all").archetypes do
        local a = DB.ref(ref)
        for _, list in {a.weapons, a.armor} do for _, r in list do local x = DB.ref(r) if x and not class_of[x.id] then class_of[x.id] = a.id end end end
    end
end
Items.index = index
function Items.base(id) index() return base[id] end
function Items.path(id) index() return path_of[id] end
function Items.class(id) index() return class_of[id] end
-- The UniqueData (display_name, boss, effect, values, grows, text) of a unique piece.
function Items.unique(id) index() return unique_of[id] end
function Items.slot(item)
    local b = Items.base(item.id)
    return b._class == "WeaponData" and "weapon" or Items.SLOT_OF[b.slot]
end

local baked = setmetatable({}, {__mode = "k"})
function Items.touch(item) baked[item] = nil end
function Items.bake(item)
    if not item then return nil end
    local b = baked[item]
    if b then return b end
    b = Items.base(item.id)
    if not b then return nil end
    local cut = b.cut
    if b._class == "ArmorData" and item.cut and item.cut ~= "" then
        local own, want = Rules.cut(b.cut), Rules.cut(item.cut)
        if own and want and own.archetype == want.archetype then cut = item.cut end
    end
    b = DB.copy(b, {rarity = item.rarity, attributes = item.attrs, gear_level = item.level, cut = cut, uid = item.uid})
    baked[item] = b
    return b
end
function Items.new(id, rarity, attrs, level, cut) return {id = id, rarity = rarity or 0, attrs = attrs or {}, level = level or 0, cut = cut or ""} end

-- Saving: "id;rarity;level;cut;codes" with what is usual left out.
function Items.pack(item)
    if not item then return "" end
    local s = item.id .. ";" .. item.rarity .. ";" .. item.level .. ";" .. (item.cut or "") .. ";" .. table.concat(item.attrs, ",")
    return (string.gsub(s, ";+$", ""))
end
function Items.unpack(s)
    if type(s) ~= "string" or s == "" then return nil end
    local f = string.split(s, ";")
    local b = Items.base(f[1])
    if not b then return nil end
    local item = Items.new(f[1], U.clamp(tonumber(f[2]) or 0, 0, 3), {}, U.clamp(tonumber(f[3]) or 0, 0, Items.MAX_LEVEL), f[4])
    local face = b._class == "WeaponData" and 0 or 1
    for _, c in string.split(f[5] or "", ",") do
        local code = tonumber(c)
        if code and code >= 0 and code < #Rules.ATTRIBUTES.attributes * 3 then
            code = Rules.canonical(code)
            if Rules.attribute(code).face == face and #item.attrs < Items.attribute_slots(item.rarity) then table.insert(item.attrs, code) end
        end
    end
    return item
end
function Items.attribute_slots(rarity) return Rules.ATTRIBUTES.slots_by_rarity[rarity + 1] or 0 end

function Items.attribute_name(code)
    local a, size = Rules.attribute(code)
    return Items.SIZES[size] .. " " .. a.display_name
end
local function value_text(a, v) return tostring(a.display_divisor > 1 and v / a.display_divisor or v) end
function Items.attribute_text(code)
    local a, size = Rules.attribute(code)
    return (string.gsub(a.description, "{v}", value_text(a, a.values[size + 1])))
end
local function hundredths(n) return (string.gsub(string.format("%.1f", n / 100), "%.0$", "")) end
Items.hundredths = hundredths

-- The play style's name on chips ("Bleeder"), as the Skill trees call it.
function Items.cut_name(cut)
    if not cut then return "" end
    local styles = DB.json("skill_trees").styles
    for _, s in styles and styles[cut.archetype] or {} do if s.id == cut.id then return s.name end end
    return cut.display_name
end
function Items.fill(text, values)
    return (string.gsub(text, "{(%d)}", function(i) return tostring(values and values[tonumber(i) + 1] or "") end))
end
function Items.bonus_text(cut, need)
    if need == 2 then return Items.fill(cut.bonus_two_text, cut.bonus_two_values) end
    return Items.fill(cut.bonus_four_text, cut.bonus_four_values)
end
function Items.cut_lines(b)
    local c = b._class == "ArmorData" and Rules.cut(b.cut)
    if not c then return "" end
    return Rules.LINE_NAMES[c.main_line] .. " +" .. hundredths(Rules.main_hundredths(b)) .. "%, " .. Rules.LINE_NAMES[c.small_line] .. " +" .. hundredths(Rules.small_hundredths(b)) .. "%"
end
-- Bonuses that are on: {cut, need, text}.
function Items.bonuses(count)
    local out = {}
    for _, c in Rules.CUTS.cuts do
        local n = count[c.id] or 0
        for _, need in {2, 4} do
            if n >= need and Items.bonus_text(c, need) ~= "" then table.insert(out, {cut = c, need = need, text = Items.bonus_text(c, need), chip = Items.cut_name(c) .. " " .. need}) end
        end
    end
    return out
end
-- Values that grow with the piece's upgrade level; the text of a boss's unique with them in.
function Items.unique_values(item)
    local u = Items.unique(item.id)
    if not u then return nil end
    local out, percent = {}, Rules.level_percent({gear_level = item.level})
    for i, v in u.values or {} do out[i] = u.grows and u.grows[i] and U.div(v * percent, 100) or v end
    return out, u
end
function Items.unique_text(item)
    local values, u = Items.unique_values(item)
    if not u then return "" end
    local i = 0
    return (string.gsub(string.gsub(u.text, "%%d", function() i += 1 return tostring(values[i] or 0) end), "%%%%", "%%"))
end

function Items.requirement_text(b)
    local parts = {}
    for _, k in Rules.required_stats(b) do table.insert(parts, Rules.SHORT[k] .. " " .. b.requirement) end
    return table.concat(parts, " / ")
end
function Items.types_text(w)
    local parts = {}
    for _, c in Rules.types(w) do table.insert(parts, Rules.CLASS_NAMES[c]) end
    return table.concat(parts, " / ")
end

-- The Weapon Master's picks: another Combo ender (the heavy hit) and another Unique.
local move_sets
function Items.move_set(w)
    if not w or not w.unique then return nil end
    if not move_sets then
        move_sets = {}
        for _, path in DB.list("weapon_moves") do
            local s = DB.get(path)
            if s._class == "WeaponMoveSet" and s.uniques and s.uniques[1] then move_sets[s.uniques[1]] = s end
        end
    end
    return move_sets[w.unique]
end
local pick_cache = setmetatable({}, {__mode = "k"})
function Items.with_picks(w, picks)
    local set = Items.move_set(w)
    local p = set and picks and picks[set.family]
    if not p or p[1] == 0 and p[2] == 0 then return w end
    local had = pick_cache[w]
    if had and had.e == p[1] and had.u == p[2] then return had.w end
    local c = DB.copy(w, {heavy_attack = p[1] > 0 and set.enders[p[1] + 1] or nil, unique = p[2] > 0 and set.uniques[p[2] + 1] or nil})
    pick_cache[w] = {e = p[1], u = p[2], w = c}
    return c
end

-- What the original asks for a piece that does not fit the Armory, and what a piece sells for.
function Items.sale_value(item)
    local c = DB.get("loot/chest_config")
    local b = Items.base(item.id)
    return c.overflow_gold_base * math.max(b.tier, 1) * c.overflow_rarity_multiplier[math.min(item.rarity, 2) + 1]
end
return Items
