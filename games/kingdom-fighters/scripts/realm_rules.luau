-- world: none
-- The Kingdom's numbers read by level: castle_config, kingdom_config, trade_config, passive_tree, realm_config, battle_config.
local DB = require("db")
local C = {
    kingdom = DB.get("kingdom/kingdom_config"), castle = DB.get("kingdom/castle_config"), trade = DB.get("kingdom/trade_config"),
    tree = DB.get("kingdom/passive_tree"), realm = DB.get("kingdom/realm_config"), battle = DB.get("battles/battle_config"),
}
local K, B, T, P, L, W = C.kingdom, C.castle, C.trade, C.tree, C.realm, C.battle
C.GOODS = {"food", "timber", "stone"}
C.BUILDINGS = {"keep", "farm", "lumber_camp", "quarry", "storehouse", "barracks", "walls", "watchtower"}
C.OUTBUILDINGS = {"mill", "sawmill", "stonemason", "granary", "market", "stables", "workshop", "infirmary"}
C.TRACKS = {"yield", "fort", "garrison"}
C.KINDS = {"elite", "champion", "archer", "grunt"}
C.DISHES = {"stew", "pie", "roast", "honey_cake"}
C.TRADES = {"field_hand", "builder", "cook", "angler", "merchant", "armourer", "smith"}
C.YARDS = {"work_farm", "work_lumber", "work_quarry", "work_build", "hearth", "work_pond", "work_stall", "work_bench", "work_forge"}
C.MAKER = {food = "farm", timber = "lumber_camp", stone = "quarry"}
C.MAX_LEVEL, C.MAX_OUT, C.MAX_RANK, C.PLOTS = 10, 5, 5, 6

-- The original divides whole numbers.
local function div(a, b) return a // b end
C.div = div
-- list[i] with i held inside the list
local function at(list, i) return list[math.clamp(i, 1, #list)] end

-- Renown and the Kingdom's level
function C.renown_to_next(level) return level >= K.max_level and 0 or K.renown_per_level * math.max(level, 1) end
function C.level_of(renown)
    local level, left = 1, renown
    while level < K.max_level and left >= C.renown_to_next(level) do
        left -= C.renown_to_next(level)
        level += 1
    end
    return level, level >= K.max_level and 0 or left
end
-- The two jewel kinds (0 to 4) offered for a level: the same for everyone.
function C.reward_options(level)
    local kinds, out = K.reward_kinds, {}
    local n, i = #kinds, (level * 2) % #kinds
    local want = math.min(K.reward_choices, n)
    while #out < want do
        table.insert(out, kinds[i % n + 1])
        i += 1 + level % 2
        while #out < want and table.find(out, kinds[i % n + 1]) do i += 1 end
    end
    return out
end

-- The castle
function C.name_of(id) local b = B.buildings[id] or B.outbuildings[id] return b and b.name or id end
function C.cost_of(id, level) -- reaching `level` of a castle building
    local b = B.buildings[id]
    if not b or level < 1 or level > C.MAX_LEVEL then return {timber = 0, stone = 0, gold = 0} end
    return {timber = b.timber[level] or 0, stone = b.stone[level] or 0, gold = b.gold[level] or 0}
end
function C.out_cost(level)
    local c = B.outbuilding_cost
    return {timber = c.timber[level] or 0, stone = c.stone[level] or 0, gold = c.gold[level] or 0}
end
function C.keep_needs(level) return at(B.keep_kingdom_level, level + 1) end
function C.production_at(good, level) return at(B.production[good], level + 1) end
function C.storage_at(level) return at(B.storage, level + 1) end
function C.archers_at(level) return at(B.watchtower_archers, level + 1) end
function C.castle_seconds(level) return at(B.castle_seconds, level + 1) end
function C.out_seconds(level) return at(B.outbuilding_seconds, level + 1) end
function C.crews_at(keep) return keep >= B.second_crew_keep and 2 or 1 end
function C.plot_needs(plot) return B.plot_keep[plot] or math.huge end
function C.out_needs(level) return B.keep_per_out_level * level end
function C.out_percent(id) local o = B.outbuildings[id] return o and o.percent or 0 end
function C.swap_rate(level)
    if level < 1 then return 0, 0 end
    return at(B.market_give, level + 1), at(B.market_get, level + 1)
end
-- The cart a chest of `depth` (1 to 4) brings home at a monster level.
function C.cart_for(monster_level, depth)
    local pct, out = at(B.cart_depth_percent, depth + 1), {}
    for _, g in C.GOODS do
        local n = div((B.cart_per_level[g] or 0) * math.max(monster_level, 1) * pct, 100)
        if n > 0 then out[g] = math.min(n, B.cart_cap[g] or n) end
    end
    return out
end

-- The Great Tree
local passive, branch_of = {}, {}
for _, b in P.branches do branch_of[b.id] = {} end
for _, p in P.passives do
    passive[p.id] = p
    table.insert(branch_of[p.branch], p.id)
end
C.passive, C.branch = passive, branch_of
function C.above(id) -- the passive that must grow first
    local list = branch_of[passive[id].branch]
    local i = table.find(list, id)
    return i and list[i - 1]
end

-- Trades
function C.yard(id)
    if id == "hearth" then return {name = "The hearth", trade = "cook", good = ""} end
    return T.yards[id] or T.extra_yards[id]
end
function C.good_of(yard)
    if yard == "work_pond" then return "food" end
    local y = T.yards[yard]
    return y and y.good or ""
end
C.strokes_per_hour = div(3600, T.stroke_seconds)
C.strokes_per_cart = div(T.field_minutes * 60, T.stroke_seconds)
function C.field_cart(good, level) return div((B.cart_per_level[good] or 0) * math.max(level, 1) * at(B.cart_depth_percent, T.field_cart_depth + 1), 100) end
function C.multiplier(level, others) return 100 + T.level_percent * (math.clamp(level, 1, T.max_level) - 1) + T.party_percent * math.max(others, 0) end
function C.trade_xp(level) return div(T.level_xp_step * level * (level - 1), 2) end
function C.trade_level(xp)
    local level = 1
    while level < T.max_level and xp >= C.trade_xp(level + 1) do level += 1 end
    return level
end
function C.trade_progress(xp)
    local level = C.trade_level(xp)
    if level >= T.max_level then return T.level_xp_step * (level - 1), T.level_xp_step * (level - 1) end
    return xp - C.trade_xp(level), C.trade_xp(level + 1) - C.trade_xp(level)
end
C.pot_full = T.pot_strokes * 1000000
C.kit_full = div(T.kit_minutes * 60, T.stroke_seconds) * 1000000
C.steel_full = div(T.temper_minutes * 60, T.stroke_seconds) * 1000000
function C.minutes_micro(good, level, minutes) return div(C.field_cart(good, level) * minutes * 1000000, T.field_minutes) end

-- The realm
function C.land(id) return L.territories[id + 1] end
function C.race_of(id)
    local i = table.find(L.lands, C.land(id).land)
    return i and L.land_races[i] or ""
end
local KIND_NAMES = {farmland = "Farmland", forest = "Forest", hills = "Hills", market_town = "Market town", shrine = "Shrine", capital = "Capital"}
C.KIND_NAMES = KIND_NAMES
function C.title(s) return (string.gsub(string.gsub(s, "_", " "), "(%a)(%w*)", function(a, b) return string.upper(a) .. b end)) end
function C.where(id) local t = C.land(id) return KIND_NAMES[t.kind] .. " in " .. C.title(t.land) end
function C.pay_of(id) return div(L.pay_per_hour * (L.pay_percent[C.land(id).kind] or 100), 100) end
function C.pay_with(id, yield, governed)
    local pct = 100 + L.yield_percent_per_level * yield + (governed and L.governor_percent or 0)
    return div(C.pay_of(id) * pct, 100) + (L.yield_extra_gold[C.land(id).kind] or 0) * yield
end
function C.yield_goods(id, level)
    local out = {}
    if level > 0 then for g, n in L.yield_goods_per_level[C.land(id).kind] or {} do out[g] = n * level end end
    return out
end
function C.track_cost(track, level)
    local out = {}
    if level < 1 or level > L.max_track_level then return out end
    for g, v in L.track_base[track] do
        for _ = 1, level - 1 do v = div(v * L.track_growth_percent[track], 100) end
        out[g] = v
    end
    return out
end
function C.land_limit(keep) return L.land_limit_base + math.max(keep, 0) end
function C.defence(fort, garrison, governed) return L.defence_per_fort * fort + L.defence_per_garrison * garrison + (governed and L.defence_governor or 0) end
function C.strength(threat) return at(L.raid_strength, threat) end
function C.garrison(level) return at(L.garrison_soldiers, level + 1) end
function C.raid_kit(threat, race) return {race = race, threat = threat, level = at(L.raid_level, threat), soldiers = at(L.raid_soldiers, threat)} end
function C.defender_kit(id) -- what a race holds its land with
    local t = C.land(id).threat
    return {race = C.race_of(id), threat = t, level = at(L.defender_level, t), soldiers = at(L.defender_soldiers, t), walls = at(L.defender_walls, t), watchtower = at(L.defender_watchtower, t)}
end

-- "5 h 12 m", "12 m" or "under a minute"
function C.time_text(seconds)
    local s = math.max(math.floor(seconds), 0)
    if s < 60 then return "under a minute" end
    local h, m = div(s, 3600), div(s % 3600, 60)
    return h > 0 and string.format("%d h %d m", h, m) or m .. " m"
end
function C.ago(seconds)
    if not (seconds >= 90) then return "just now" end
    local m, h = math.round(seconds / 60), math.round(seconds / 3600)
    if m < 60 then return m .. " min ago" elseif h < 48 then return h .. " h ago" end
    return math.round(seconds / 86400) .. " days ago"
end
function C.commas(n)
    local s = tostring(math.floor(n))
    local k
    repeat s, k = string.gsub(s, "^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return s
end
return C
