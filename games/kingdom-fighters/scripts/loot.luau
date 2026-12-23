-- world: none
-- What fights pay: experience, coins and potions of a kill, end chests, camp chests, the Gambler. How a chest is rolled is loot_roll's.
--
-- Loot.kill(p, f): called for every player near when a monster falls: experience for each, its floor drops once.
--     Options of the monster (Foes.spawn{...}): xp = percent (100), drop = {coins, value, potions} (mini bosses and bosses of dungeons), no_potions (the "dry" curse), mini_boss = true
-- Loot.chest(p, o) -> list of drops, already in the family's hands: {{kind = "gear" | "jewel" | "gold", name, text, n, and for gear `item` and a tile's fields (gear.luau) with worn = true when it was put on at once}},
--     and on the list itself: gold, jewels = {5}, gear = {items}, text (one line).
--     o.source = "dungeon" | "deep" | "survivor" | "battle" | "camp" | "boss" | "god" | "bounty"; o.monster_level (or level) = level of the monsters; o.seed (drawn when nil), o.perks (R.perks when nil)
--     dungeon, deep: depth = the floor's level 1..4, boss = unit id of the beaten boss, boss_cleared, theme, fighters, deep = 1..20, first
--     survivor, battle: depth, boss = won, boss_kills = {unit ids}, bonus = {gear_rolls, jewel_rolls, gold_percent}
--     camp, boss, god: region = land id, camp = number, fighter_camp, hard, boss = unit id        bounty: region, gold
-- Loot.finish_dungeon(p, {theme, floor, level, monster_level, boss, deep, in_time, ticks, seed}) -> drops, {xp, levels, first, opened}: chest, its experience, the record of the floor, the Kingdom's cart.
-- Loot.spill(pos, place, {coins, value, potions}): coins and potions on the ground, taken by walking over them.
-- Loot.gamble_price(p); Loot.gamble(p, slot ("weapon", "helm" ...)) -> item or nil, what the Gambler says; Loot.page_gambler(p) -> {price, gold, can, slots = {{slot, name}}}
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Items = require("gear_items")
local Roll = require("loot_roll")
local S = require("sheet")
local Gear = require("gear")
local Loot = {}
local div = U.div
local C, L, X = Roll.CONFIG, DB.get("loot_config"), DB.get("xp_config")
local COINS, COIN_VALUE = {champion = 1, elite = 3, boss = 6}, 2    -- in the open lands, a level of the monster each
local STINGS = {[0] = "drop_normal", "drop_uncommon", "drop_rare", "drop_unique"}
local RANKS = {[0] = "grunt", "champion", "elite", "boss"}
local F
local function realm(fn, ...) return S.call("realm", fn, ...) end

-- On the ground -----------------------------------------------------------------------------------------------------------------------
local MODELS = {gold = "kf_coin", health = "kf_potion_health", mana = "kf_potion_mana"}
local lying = {}    -- {id, kind, pos, place, value, from, till}
local function lose(i)
    game.remove(lying[i].id)
    table.remove(lying, i)
end
local function put(kind, pos, place, value)
    local px = kind == "gold" and L.coin_scatter_px or L.potion_scatter_px
    local at = {x = pos.x + U.m(game.random(-px, px)), y = pos.y or 0, z = pos.z + U.m(game.random(-px, px))}
    -- Nothing may land inside a wall: then it lies where the monster fell.
    local d = U.dist(pos, at)
    if d > 0 and game.raycast({x = pos.x, y = at.y + 0.5, z = pos.z}, {x = (at.x - pos.x) / d, y = 0, z = (at.z - pos.z) / d}, d) then at.x, at.z = pos.x, pos.z end
    if kind ~= "gold" then
        local first, n = nil, 0
        for i, x in lying do if x.kind ~= "gold" and x.place == place then n += 1 first = first or i end end
        if n >= L.max_floor_potions then lose(first) end
    end
    local now = game.time()
    -- A copy of the game without the models must still pay out: then the drop has the engine's own look.
    local ok, id = pcall(game.spawn, {kind = "pickup", pos = at, model = MODELS[kind], hover = true})
    if not ok then id = game.spawn{kind = "pickup", pos = at, hover = true} end
    table.insert(lying, {id = id, kind = kind, pos = at, place = place, value = value,
        from = now + U.s(kind == "gold" and L.coin_ready_ticks or L.potion_ready_ticks), till = kind ~= "gold" and now + U.s(L.potion_life_ticks)})
end
function Loot.spill(pos, place, d)
    for _ = 1, d.potions or 0 do put(game.random(0, 99) < L.health_potion_percent and "health" or "mana", pos, place, 0) end
    for _ = 1, d.coins or 0 do put("gold", pos, place, d.value or 1) end
    if (d.coins or 0) > 0 then S.call("sound", "cue", "gold_drop", pos) end
end
-- True when the fighter had use for it: a full one leaves the potion for the others.
local function take(f, x)
    local p = f.owner or f.id
    if x.kind == "gold" then
        -- Coins are the party's: each member in the place gets a share.
        local near = {}
        for _, t in F.all(x.place) do if t.player then table.insert(near, t.owner or t.id) end end
        for i, m in near do
            local share = div(x.value, #near) + (i <= x.value % #near and 1 or 0)
            if share > 0 then S.gold(m, share) end
        end
        S.call("sound", "cue", "gold", p)
        return true
    end
    if x.kind == "health" then
        if f.hp >= f.max_hp then return false end
        local more = 0
        for _, a in Rules.active_armor((S.stats(p))) do more += Rules.attribute_sum(a, 46) end
        F.heal(f, f.max_hp * L.health_restore_percent / 100 + more, f, {potion = true})
    else
        if f.mana >= f.max_mana then return false end
        f.mana = math.min(f.max_mana, f.mana + f.max_mana * L.mana_restore_percent / 100)
    end
    S.call("sound", "cue", "potion", p)
    S.call("fx", "at", "potion", f.pos)
    return true
end
function Loot.tick()
    if #lying == 0 or not F then return end
    local now, people = game.time(), {}
    for i = #lying, 1, -1 do
        local x = lying[i]
        if x.till and now >= x.till then lose(i)
        elseif now >= x.from then
            if not people[x.place] then
                local list = {}
                for _, f in F.all(x.place) do if f.player and not f.dead then table.insert(list, f) end end
                people[x.place] = list
            end
            for _, f in people[x.place] do
                local reach = U.m(L.pickup_radius_px + (f.radius or 25))
                local dx, dz = f.pos.x - x.pos.x, f.pos.z - x.pos.z
                if dx * dx + dz * dz <= reach * reach and take(f, x) then lose(i) break end
            end
        end
    end
end
-- Whatever still lies in a place is cleared away when the place is.
function Loot.clear(place)
    for i = #lying, 1, -1 do if lying[i].place == place then lose(i) end end
end

-- A kill -------------------------------------------------------------------------------------------------------------------------------
local function in_land(place) return type(place) == "string" and (string.sub(place, 1, 4) == "land" or DB.get("world/regions/" .. place) ~= nil) end
function Loot.kill(p, f)
    local x = f.foes or {}
    local o, char = x.spec or {}, S.char(p)
    local rank = x.fighter and "fighter" or RANKS[f.rank] or "grunt"
    if char then
        local xp = Rules.kill_xp(rank, f.level, char.level, math.max(x.party or 1, 1), {mini_boss = o.mini_boss, race_fighter = x.fighter ~= nil, percent = o.xp})
        S.xp(p, xp)
    end
    if x.looted then return end
    x.looted = true
    local coins, value, potions = 0, 0, 0
    if x.fighter then coins, value, potions = L.fighter_coins, L.fighter_coin_value_per_level * f.level, L.fighter_potions
    elseif o.drop then coins, value, potions = o.drop.coins or 0, o.drop.value or 0, o.drop.potions or 0
    elseif in_land(f.place) then coins, value = COINS[rank] or 0, COIN_VALUE * f.level end
    if o.no_potions then potions = 0
    elseif x.unit and x.unit.potion_drop_percent > 0 and game.random(0, 99) < x.unit.potion_drop_percent then potions += 1 end
    if coins > 0 or potions > 0 then Loot.spill(f.pos, f.place, {coins = coins, value = value, potions = potions}) end
end

-- Chests -------------------------------------------------------------------------------------------------------------------------------
local PERKS = {dungeon = "dungeon", deep = "deep", survivor = "survivor", camp = "world", boss = "world", god = "world", bounty = "world"}
local LANDS = {camp = true, boss = true, god = true}
local function receive(p, loot)
    local acc, sums = S.account(p), {gold = loot.gold, jewels = loot.jewels, gear = loot.gear}
    local out = setmetatable({}, {__index = sums})    -- so that walking the drops meets only drops
    for boss, dropped in loot.uniques do acc.misses[boss] = not dropped and (acc.misses[boss] or 0) + 1 or nil end
    local best = 0
    for _, item in loot.gear do
        local worn = Gear.give(p, item)
        local d = Gear.card(p, item)
        d.kind, d.item, d.n, d.worn, d.text = "gear", item, 1, worn, d.name .. (worn and " (now worn)" or "")
        best = math.max(best, item.rarity)
        table.insert(out, d)
    end
    for k, n in loot.jewels do
        if n > 0 then
            S.jewels(p, k - 1, n)
            table.insert(out, {kind = "jewel", id = k - 1, name = S.JEWELS[k], n = n, text = S.JEWELS[k] .. (n > 1 and " x" .. n or "")})
        end
    end
    if loot.gold > 0 then
        S.gold(p, loot.gold)
        table.insert(out, {kind = "gold", name = "Gold", n = loot.gold, text = "+" .. loot.gold .. " gold"})
    end
    S.touch(p, "acc")
    local names = {}
    for _, d in out do table.insert(names, d.text) end
    sums.text = table.concat(names, ", ")
    if #loot.gear > 0 then S.call("sound", "cue", STINGS[best], p) end
    return out
end
-- What Loot.chest would hold, without giving it.
function Loot.table_for(p, o)
    local char, acc = S.char(p), S.account(p)
    local st = S.stats(p)
    local level = o.monster_level or o.level or char.level
    local bonus = o.bonus or {}
    local a = {level = math.max(level, 1), depth = U.clamp(o.depth or 1, 1, 4), class = char.class, st = st, misses = acc.misses, seed = o.seed or game.random(0, 1000000000), seat = o.seat or 0,
        perks = o.perks or PERKS[o.source] and realm("perks", p, PERKS[o.source]) or {}, deep = o.deep, first = o.first, fighters = o.fighters}
    if LANDS[o.source] or o.source == "bounty" then
        a.region, a.camp, a.fighter_camp, a.hard, a.boss = DB.get("world/regions/" .. o.region), o.camp or 0, o.fighter_camp, o.hard, o.boss
        a.gold, a.index = o.gold, o.index
        return o.source == "god" and Roll.god(a) or o.source == "bounty" and Roll.bounty(a) or Roll.camp(a)
    end
    a.bonus = {gear = bonus.gear_rolls or bonus.gear, jewels = bonus.jewel_rolls or bonus.jewels, gold_percent = bonus.gold_percent}
    if o.source == "survivor" then a.boss_cleared, a.bosses, a.fighters = o.boss == true, o.boss_kills, #(o.boss_kills or {})
    elseif o.source == "battle" then a.boss_cleared, a.fighters = true, 1
    else a.boss_cleared, a.boss = o.boss_cleared or o.boss ~= nil and o.boss ~= false, type(o.boss) == "string" and o.boss or nil end
    return Roll.chest(a)
end
function Loot.chest(p, o)
    if not S.char(p) then return {} end
    local out = receive(p, Loot.table_for(p, o))
    if LANDS[o.source] then
        S.call("quests", "bump", p, "world_chests", 1)
        if o.source ~= "camp" and type(o.boss) == "string" then realm("boss_down", p, o.source, o.boss) end
    end
    return out
end
-- The end of a dungeon floor for one player, in the original's order: the floor counts first, so a first clear of the Deep pays its jewels.
function Loot.finish_dungeon(p, o)
    local char = S.char(p)
    if not char then return {}, {xp = 0, levels = 0} end
    local deep, info = o.deep or 0, {}
    if deep > 0 then
        info.first = deep > char.deep_best
        char.deep_best = math.max(char.deep_best, deep)
        info.opened = o.in_time and deep >= char.deep_open and deep < DB.get("dungeons/deep_config").last_depth
        char.deep_open = math.max(info.opened and deep + 1 or char.deep_open, 1)
        if o.week and o.ticks and o.in_time then
            if char.week ~= o.week then char.week, char.week_ticks = o.week, 0 end
            if char.week_ticks == 0 or o.ticks < char.week_ticks then char.week_ticks = o.ticks info.weekly = true end
        end
    elseif (o.floor or 0) > (char.floors[o.theme] or 0) then
        char.floors[o.theme] = o.floor
        info.first = true
    end
    S.touch(p)
    local level, depth = o.monster_level, U.clamp(o.level or 1, 1, 4)
    local drops = Loot.chest(p, {source = deep > 0 and "deep" or "dungeon", monster_level = level, depth = depth, seed = o.seed, seat = o.seat, boss = o.boss, fighters = o.fighters, theme = o.theme, deep = deep, first = info.first})
    info.xp, info.levels = S.xp(p, Rules.chest_xp(level, depth, char.level))
    realm("cart", p, level, depth, deep > 0 and "deep" or "dungeon")
    realm("use_fed", p)
    S.call("quests", "bump", p, "floor_cleared", 1, {theme = o.theme, floor = o.floor, deep = deep, clean = o.clean, party = o.party})
    return drops, info
end

-- The Gambler ----------------------------------------------------------------------------------------------------------------------------
function Loot.gamble_price(p) return div(C.gamble_gold_per_level * math.max(S.char(p).level, 1) * (100 - math.min(realm("perk", "artisan_price") or 0, 50)), 100) end
function Loot.gamble(p, slot)
    local char, cost = S.char(p), Loot.gamble_price(p)
    if S.account(p).wallet.gold < cost then return nil, "Not enough gold." end
    local item = Roll.gamble(char.class, table.find(Rules.SLOTS, slot) - 1, char.level, game.random(0, 1073741823), (S.stats(p)), realm("perk", "artisan_gamble") or 0)
    if not item then return nil, "Nothing for that slot today." end
    S.gold(p, -cost)
    local worn = Gear.give(p, item)
    S.call("quests", "bump", p, "gambles_done", 1)
    S.call("sound", "cue", STINGS[item.rarity], p)
    return item, worn and "Put on at once." or "It is in your Armory."
end
-- {price, gold, can, slots = {{slot, name}}}
function Loot.page_gambler(p)
    local price, gold, slots = Loot.gamble_price(p), S.account(p).wallet.gold, {}
    for i, slot in Rules.SLOTS do slots[i] = {slot = slot, name = string.upper(string.sub(slot, 1, 1)) .. string.sub(slot, 2)} end
    return {price = price, gold = gold, can = gold >= price, slots = slots}
end

function Loot.start()
    local ok, m = pcall(require, "fight")
    F = ok and m or nil
end
return Loot
