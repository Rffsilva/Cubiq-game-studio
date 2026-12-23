-- world: none
-- The Kingdom everybody on this server shares: the state, what members may do with it, and the pages the menus show.
-- Its clock runs only while the server does: a stretch of time away counts as nothing.
local Store = require("store")
local C = require("realm_rules")
local M = require("realm_land")
local X = require("realm_state")
local R = {rules = C, land = M, x = X}
local B, K, T = C.castle, C.kingdom, C.trade
local s = X.new()
local dirty, slow, watchers = false, 0, {}
local bank = {items = {}}

local function part(name) local ok, m = pcall(require, name) return ok and type(m) == "table" and m or nil end
local function call(name, fn, ...)
    local m = part(name)
    if m and m[fn] then return m[fn](...) end
end
local function bump(p, what, n, detail) if p then call("quests", "bump", p, what, n or 1, detail) end end
local function toast(p, text, kind) if p and text ~= "" then call("ui", "toast", p, text, kind) end end
function R.now() return math.floor(s.clock) end
function R.state() return s end
function R.member(p) local e = game.entity(p) return e and e.name ~= "" and e.name or "me" end
function R.who(p)
    local c = call("sheet", "char", p)
    return c and c.name or R.member(p)
end
-- The first member is the Kingdom's admin; while no admin plays, everybody may act as one.
function R.admin(p)
    if s.admin == R.member(p) then return true end
    for _, q in game.players() do if R.member(q) == s.admin then return false end end
    return true
end
local ADMIN = "Only the Kingdom's admin may do that."
-- fn() runs after every change (the courtyard shows the Kingdom's state).
function R.on_change(fn) table.insert(watchers, fn) end
local function changed() dirty = true end
R.changed = changed
-- Runs an action that answers "" or a problem, tells the member, and keeps the change.
local function act(p, why, good, kind)
    if why == "" then
        changed()
        toast(p, good or "", kind or "good")
    else
        toast(p, why, "bad")
    end
    return why == "", why
end

-- Everyday calls of the other parts
function R.level() return s.level end
function R.building(id) return B.outbuildings[id] and X.out_level(s, id) or X.building(s, id) end
function R.tree_spent() return X.tree_spent(s) end
function R.estate_count() local n = 0 for _, e in s.estate do if e then n += 1 end end return n end
local function levelled(n)
    if n <= 0 then return end
    for _, p in game.players() do
        toast(p, "The Kingdom reached level " .. s.level .. ". A reward waits at the throne.", "level")
        call("sound", "cue", "kingdom_level", p)
    end
end
-- {renown, gold, food, timber, stone}: what p brings home. Gold goes to the treasury. Returns what was kept.
function R.add(p, t)
    local out, who = {}, p and R.who(p) or ""
    if (t.renown or 0) > 0 then
        local n = math.floor(t.renown * (100 + (p and X.fed_percent(s, R.member(p), "renown") or 0)) / 100)
        out.renown = n
        if p then X.week(s, R.member(p), who, R.now()).renown += n end
        levelled(X.add_renown(s, n))
    end
    if (t.gold or 0) > 0 then X.earn(s, t.what or "Brought home by " .. who, math.floor(t.gold), R.now()) out.gold = math.floor(t.gold) end
    if t.food or t.timber or t.stone then for g, n in X.add_goods(s, t, R.now()) do out[g] = n end end
    changed()
    return out
end
-- XP earned by a fighter: a tenth becomes Renown, all of it at the highest level.
function R.xp(p, n, at_top) R.add(p, {renown = n * (at_top and K.xp_renown_percent or K.renown_share_percent) // 100}) end
-- A field boss or a god fell ("boss", "god"); Herald raises the Renown.
function R.boss_down(p, kind, name)
    local n = kind == "god" and K.god_renown or K.field_boss_renown
    R.add(p, {renown = n * (100 + X.percent(s, "wanderer_renown")) // 100})
    R.deed(p, kind, name)
end
function R.deed(p, kind, what)
    if X.deed(s, R.who(p), kind, what, R.now()) then changed() end
end
-- A chest's cart: the goods of a chest at a monster level and depth (1 to 4), and time off the running order.
function R.cart(p, monster_level, depth, mode)
    local cart, pct = C.cart_for(monster_level, depth), X.percent(s, "wanderer_cart") + X.fed_percent(s, R.member(p), "cart")
    if mode == "dungeon" or mode == "deep" then pct += X.percent(s, "delver_potion") end
    for g, n in cart do cart[g] = n * (100 + pct) // 100 end
    local stored = X.add_cart(s, cart, depth, R.now())
    changed()
    return stored
end
function R.has(id) return X.rank(s, id) > 0 end
-- A passive's whole effect (percent, seconds or slots), or what a building gives.
local EFFECT = {
    gate = function() return 100 + B.gate_percent_per_level * X.building(s, "walls") end,
    soldier_level = function() return X.building(s, "barracks") // B.barracks_levels_per_soldier_level end,
    archers = function() return C.archers_at(X.building(s, "watchtower")) end,
    bank_slots = function() return 200 + X.percent(s, "artisan_vault") end,
    storage = function() return X.storage(s) end,
}
function R.perk(name) return EFFECT[name] and EFFECT[name]() or X.percent(s, name) end
-- What the tree and the member's dish add to a chest, in percent: mode "dungeon", "deep", "survivor" or "world".
function R.perks(p, mode)
    local q = function(id) return X.percent(s, id) end
    local out = mode == "survivor" and {rare = q("survivor_rarity"), gold = q("survivor_lump"), jewel = 0, unique = 0, coins = q("survivor_coins"), quest = q("survivor_quest"), sooner = q("survivor_chest")}
        or mode == "world" and {rare = 0, gold = q("wanderer_camp"), jewel = q("wanderer_boss_jewel"), unique = q("wanderer_unique")}
        or {rare = q("delver_rare"), gold = q("delver_gold") + (mode == "deep" and q("delver_sand") or 0), jewel = q("delver_jewel"), unique = 0}
    out.gold += X.fed_percent(s, R.member(p), "gold")
    return out
end
-- Percent more XP: Eager pupil below the highest level, and Roast.
function R.xp_percent(p, below_top) return (below_top and X.percent(s, "delver_study") or 0) + X.fed_percent(s, R.member(p), "xp") end
function R.fed(p) return s.fed[R.member(p)] end
-- A run was paid: the dish is used up.
function R.use_fed(p)
    local d = s.fed[R.member(p)]
    if d then s.fed[R.member(p)] = nil changed() end
    return d
end
function R.use_steel(p)
    if s.tempered < 1 then return false end
    s.tempered -= 1
    changed()
    return true
end
function R.eat(p)
    local d = X.eat(s, R.member(p))
    if not d then toast(p, "The long table is empty. A cook at the hearth can fill it.", "bad") return false end
    local dish = T.dishes[d]
    changed()
    bump(p, "feasts_eaten")
    toast(p, string.format("%s: your next run pays %d%% more %s.", dish.name, dish.percent, dish.kind == "cart" and "goods" or dish.kind == "xp" and "XP" or dish.kind), "good")
    return true
end

-- The treasury
local function purse(p)
    local a = call("sheet", "account", p)
    if not a then return 0 end
    return type(a.wallet) == "table" and (a.wallet.gold or 0) or a.gold or 0
end
R.purse = purse
function R.give(p, n)
    n = math.floor(n)
    if n <= 0 or purse(p) < n then toast(p, "Your purse holds too little gold.", "bad") return false end
    call("sheet", "gold", p, -n)
    X.give(s, R.who(p), n, R.now())
    bump(p, "gold_given", n)
    return act(p, "", "You gave " .. C.commas(n) .. " gold to the Kingdom.")
end
function R.spend(p, n, what)
    local ok = X.spend(s, R.who(p), n, what, R.now())
    if ok then changed() end
    return ok
end
function R.claim(p, kind)
    local level = X.reward_waiting(s, R.member(p))
    if level == 0 or not table.find(C.reward_options(level), kind) then return false end
    s.claimed[R.member(p)] = level
    call("sheet", "jewels", p, kind, 1)
    return act(p, "", "Kingdom level " .. level .. ": a jewel is yours.")
end

-- The castle table
function R.order(p, id)
    local why = X.build(s, R.who(p), id, R.now())
    if why == "" then bump(p, "orders_placed") bump(p, "built", 1, id) end
    return act(p, why, C.name_of(id) .. (X.queued(s, "castle", id, 0) > 0 and " is ordered." or " is built."), "built")
end
function R.order_estate(p, plot, id)
    local why = X.estate_build(s, R.who(p), plot, id, R.now())
    if why == "" then bump(p, "orders_placed") bump(p, "built", 1, id) end
    return act(p, why, C.name_of(id) .. (X.queued(s, "estate", id, plot) > 0 and " is ordered." or " is built."), "built")
end
function R.clear(p, plot) return act(p, R.admin(p) and X.estate_clear(s, plot, R.now()) or ADMIN, "The plot is clear.") end
function R.cancel(p, index) return act(p, R.admin(p) and X.cancel(s, index, R.now()) or ADMIN, "The order is called off.") end
function R.swap(p, from, to, times) return act(p, X.swap(s, from, to, times or 1, R.now()), "Swapped.") end
-- Takes the Steward's advice at the table.
function R.advise(p)
    local a = X.advice(s, R.now())
    if a.kind == "castle" then return R.order(p, a.id) elseif a.kind == "estate" then return R.order_estate(p, a.plot, a.id) end
    return false, a.line
end

-- The Great Tree
function R.tree_buy(p, id) return act(p, X.tree_buy(s, id), "") end
function R.tree_recommend(p)
    if not R.admin(p) then return act(p, ADMIN) end
    local n = X.tree_recommend(s)
    return act(p, n > 0 and "" or "No points wait.", n .. " points spread over the branches.")
end
function R.tree_refund(p)
    if not R.admin(p) then return act(p, ADMIN) end
    s.passives = {}
    return act(p, "", "Every point is back.")
end

-- The roll of fighters and the army
function R.swear(p)
    local c = call("sheet", "char", p)
    if not c then return false end
    return act(p, X.swear(s, R.member(p), {name = c.name, class = c.class, level = c.level, char = Store.decode(Store.encode(c))}), c.name .. " is sworn in.", "oath")
end
function R.unswear(p, name) return act(p, X.unswear(s, R.member(p), name), name .. " is released from the oath.") end
-- A sworn fighter's gear and level are renewed when their player walks in.
local function renew(p)
    local c = call("sheet", "char", p)
    local i = c and X.oath(s, R.member(p), c.name)
    if i then
        s.sworn[R.member(p)][i] = {name = c.name, class = c.class, level = c.level, char = Store.decode(Store.encode(c))}
        changed()
    end
end
function R.hire(p, kind, n)
    local ok, why = act(p, X.hire(s, R.who(p), kind, n, R.now()), "Hired " .. n .. " " .. kind .. (n == 1 and "." or "s."))
    if ok then bump(p, "hired", n, kind) end
    return ok, why
end

-- Sieges: what the Kingdom brings (Battles reads it), and what the fight did to it.
function R.army_kit(use_kits)
    local kits = s.siege_kits
    if use_kits and kits > 0 then s.siege_kits = 0 changed() end
    local sworn = {}
    for member, list in s.sworn do for _, c in list do table.insert(sworn, {member = member, name = c.name, class = c.class, level = c.level, char = c.char}) end end
    return {army = table.clone(s.army), total = X.army_total(s), cap = X.army_cap(), gate_percent = EFFECT.gate() + T.kit_gate_percent * kits, soldier_level = EFFECT.soldier_level(),
        archers = EFFECT.archers(), archer_percent = 100 + T.kit_archer_percent * kits, sworn = sworn, kits = kits, open = s.siege_open}
end
function R.battle_done(p, r)
    local out = X.battle(s, r, R.who(p), R.now(), X.fed_percent(s, R.member(p), "gold"))
    changed()
    levelled(out.levels)
    return out
end

-- The realm map
function R.collect(p)
    local n = X.collect(s, R.who(p), R.now())
    return act(p, n > 0 and "" or "The chests are empty.", C.commas(n) .. " gold from the realm.", "gold")
end
function R.upgrade(p, id, track)
    local why = X.realm_upgrade(s, id, track, R.who(p), R.now())
    if why == "" then bump(p, "land_upgraded", 1, track) end
    return act(p, why, C.title(track) .. " at " .. C.where(id) .. " is raised.", "built")
end
function R.govern(p, id, name) return act(p, X.govern(s, id, R.member(p), name), name .. " governs " .. C.where(id) .. ".") end
function R.ungovern(p, id)
    local g = s.territories.governors[id]
    if not g then return act(p, M.WHY.none) elseif g.member ~= R.member(p) then return act(p, M.WHY.not_yours) end
    s.territories.governors[id] = nil
    return act(p, "", g.name .. " comes home.")
end
-- Begins an attack: the siege's kit (defender = what the race holds the land with), or nil and why not.
function R.attack(p, id)
    X.realm_settle(s, R.now())
    local why = M.begin_attack(s.territories, id, X.building(s, "keep"), R.now())
    if why ~= "" then return nil, act(p, M.WHY[why]) end
    changed()
    local kit = R.army_kit(true)
    kit.mode, kit.territory, kit.defender = "attack", id, C.defender_kit(id)
    return kit
end
function R.attack_done(p, won, lost)
    X.realm_settle(s, R.now())
    local id = s.territories.attacking
    if id < 0 then return nil end
    local out = R.battle_done(p, {won = won, threat = C.land(id).threat, lost = lost})
    M.end_attack(s.territories, won, R.now())
    out.territory, out.won = id, won
    if won then X.deed(s, R.who(p), "land", string.gsub(C.land(id).land .. " " .. C.land(id).kind, "_", " "), R.now()) bump(p, "land_taken") end
    changed()
    return out
end
function R.defend(p)
    X.realm_settle(s, R.now())
    local outpost = M.begin_defence(s.territories, R.now())
    if not outpost then return nil, act(p, "No raid is marching.") end
    changed()
    local kit = R.army_kit(true)
    kit.mode, kit.territory, kit.outpost = "outpost", outpost.territory, outpost
    return kit
end
function R.defend_done(p, won, lost)
    X.realm_settle(s, R.now())
    local raid = s.territories.raid
    if not raid or raid.begun_at < 0 then return nil end
    local out = won and R.battle_done(p, {won = true, threat = raid.threat, lost = lost}) or {spoils = 0, renown = 0, repair = 0, levels = 0, lost = X.bury(s, lost), returned = {}}
    out.territory, out.land_lost = M.end_defence(s.territories, won, R.now())
    out.won = won
    changed()
    return out
end

-- The Kingdom Bank: pieces every member may store and take.
local function save_bank() Store.save_shared("bank", bank) end
function R.bank() return bank.items end
function R.bank_put(p, item)
    if #bank.items >= EFFECT.bank_slots() then return act(p, "The Bank is full.") end
    item.stored_by = R.who(p)
    table.insert(bank.items, item)
    save_bank()
    return true
end
function R.bank_take(i)
    local item = table.remove(bank.items, i)
    if item then item.stored_by = nil save_bank() end
    return item
end

-- Pages: plain data for the menus.
function R.page_treasury(p)
    local level, into = C.level_of(s.renown)
    local wait = X.reward_waiting(s, R.member(p))
    local ledger = {}
    for i = #s.ledger, 1, -1 do
        local l = s.ledger[i]
        local text = l.what
        if l.kind == "gift" then text = l.who .. " gave to the treasury"
        elseif l.kind == "work" then text = l.who .. " worked at " .. string.lower(string.sub(l.what, 1, 1)) .. string.sub(l.what, 2)
        elseif l.who ~= "" then text = l.who .. ": " .. l.what end
        table.insert(ledger, {text = text, kind = l.kind, amount = l.kind == "spend" and -l.amount or l.amount, unit = l.kind == "work" and "Renown" or "gold", gold = l.gold or 0, ago = C.ago(R.now() - l.at)})
    end
    return {gold = s.gold, purse = purse(p), level = level, renown = s.renown, into = into, need = C.renown_to_next(level), gifts = K.gift_sizes, reward = wait > 0 and {level = wait, jewels = C.reward_options(wait)} or nil,
        ledger = ledger, goods = R.goods(), admin = R.admin(p)}
end
function R.goods()
    X.settle(s, R.now())
    local out = {}
    for _, g in C.GOODS do table.insert(out, {id = g, name = C.title(g), have = X.goods_of(s, g), room = X.storage(s), hour = X.production(s, g)}) end
    return out
end
local GIVES = {
    keep = function(l) return "Buildings to level " .. l .. ", " .. C.land_limit(l) .. " lands" end,
    farm = function(l) return C.production_at("food", l) .. " food an hour" end,
    lumber_camp = function(l) return C.production_at("timber", l) .. " timber an hour" end,
    quarry = function(l) return C.production_at("stone", l) .. " stone an hour" end,
    storehouse = function(l) return "Holds " .. C.commas(C.storage_at(l)) .. " of each good" end,
    barracks = function(l) return "Soldiers +" .. l // B.barracks_levels_per_soldier_level .. " levels, " .. l * B.barracks_gold_percent_per_level .. "% cheaper" end,
    walls = function(l) return "Gate +" .. l * B.gate_percent_per_level .. "% strength" end,
    watchtower = function(l) return C.archers_at(l) .. " archers on the wall" end,
}
function R.gives(id, level) return GIVES[id] and GIVES[id](level) or "" end
local OUT_GIVES = {mill = "%d%% more food", sawmill = "%d%% more timber", stonemason = "%d%% more stone", granary = "%d%% more room", stables = "%d%% more goods in carts", workshop = "Orders %d%% faster", infirmary = "%d%% of the fallen return after a won siege"}
local function out_gives(id, level)
    if id == "market" then local a, b = C.swap_rate(level) return level > 0 and a .. " for " .. b or "Swaps goods" end
    return string.format(OUT_GIVES[id], C.out_percent(id) * level)
end
function R.page_castle(p)
    X.settle(s, R.now())
    local list, queue = {}, {}
    for _, id in C.BUILDINGS do
        local level, nxt = X.building(s, id), X.next_level(s, id)
        table.insert(list, {id = id, name = C.name_of(id), level = level, next = nxt, max = nxt > C.MAX_LEVEL, cost = C.cost_of(id, nxt), seconds = X.seconds(s, C.castle_seconds(nxt)),
            gives = R.gives(id, level), next_gives = nxt <= C.MAX_LEVEL and R.gives(id, nxt) or "", problem = X.build_problem(s, id), queued = nxt - 1 - level})
    end
    for i, o in s.queue do
        local whole = X.seconds(s, o.base)
        local left = o.stop > 0 and math.max(o.stop - R.now(), 0) or whole
        table.insert(queue, {index = i, name = C.name_of(o.id), id = o.id, level = o.level, running = o.stop > 0, left = left, text = o.stop > 0 and C.time_text(left) or "waits", share = o.stop > 0 and 1 - left / math.max(whole, 1) or 0})
    end
    return {gold = s.gold, goods = R.goods(), buildings = list, queue = queue, room = X.room(s), crews = C.crews_at(X.building(s, "keep")), advice = X.advice(s, R.now()), admin = R.admin(p)}
end
function R.page_estate(p)
    X.settle(s, R.now())
    local plots, keep = {}, X.building(s, "keep")
    for i, e in s.estate do
        local opts = {}
        for _, id in C.OUTBUILDINGS do
            if (e and e.id == id) or (not e and not X.plot_of(s, id)) then
                local why, nxt = X.estate_problem(s, i, id)
                nxt = nxt or (e and e.level + X.queued(s, "estate", id, i) + 1 or 1)
                table.insert(opts, {id = id, name = C.name_of(id), level = nxt, cost = C.out_cost(nxt), seconds = X.seconds(s, C.out_seconds(nxt)), gives = out_gives(id, math.min(nxt, C.MAX_OUT)), problem = why, max = nxt > C.MAX_OUT})
            end
        end
        table.insert(plots, {plot = i, open = keep >= C.plot_needs(i), needs = C.plot_needs(i), id = e and e.id, name = e and C.name_of(e.id) or "Empty plot", level = e and e.level or 0, gives = e and out_gives(e.id, e.level) or "", options = opts})
    end
    local give, get = C.swap_rate(X.out_level(s, "market"))
    return {gold = s.gold, goods = R.goods(), plots = plots, market = give > 0 and {give = give * B.market_batch, get = get * B.market_batch} or nil, admin = R.admin(p)}
end
function R.page_tree(p)
    local out = {points = X.tree_points(s), spent = X.tree_spent(s), per_level = C.tree.points_per_kingdom_level, branches = {}, admin = R.admin(p)}
    for _, b in C.tree.branches do
        local list = {}
        for _, id in C.branch[b.id] do
            local d, rank = C.passive[id], X.rank(s, id)
            local unit = d.unit == "seconds" and " s" or d.unit == "slots" and " slots" or "%"
            table.insert(list, {id = id, name = d.name, text = d.text, rank = rank, max = C.MAX_RANK, now = rank * d.per_rank .. unit, next = rank < C.MAX_RANK and (rank + 1) * d.per_rank .. unit or "", problem = X.tree_problem(s, id)})
        end
        table.insert(out.branches, {id = b.id, name = b.name, mode = b.mode, color = b.color, passives = list})
    end
    return out
end
function R.page_map(p)
    X.settle(s, R.now())
    X.realm_settle(s, R.now())
    local m, keep, list = s.territories, X.building(s, "keep"), {}
    for id = 0, #C.realm.territories - 1 do
        local t = C.land(id)
        local held = M.is_held(m, id)
        table.insert(list, {id = id, name = C.where(id), land = t.land, kind = t.kind, race = C.race_of(id), pos = t.pos, threat = t.threat, neighbours = t.neighbours, held = held, hold = m.hold[id] or 0, chest = m.chest[id] or 0,
            can_attack = M.can_attack(m, id, keep) == "", border = held and M.is_border(m, id), raided = m.raid and m.raid.territory == id or false, attacking = m.attacking == id})
    end
    local waiting, cap = M.waiting(m)
    local news = {}
    local SAY = {taken = "%s is ours.", raid = "A raid marches on %s.", beaten = "The raid on %s was beaten.", lost_raid = "The raid on %s was lost.", land_lost = "%s fell back to its race.", called_off = "The raid on %s turned back."}
    for i = #m.news, 1, -1 do
        local n = m.news[i]
        local text = n.kind == "collected" and C.commas(n.gold) .. " gold collected." or n.kind == "upgraded" and C.title(n.track) .. " " .. n.n .. " at " .. C.where(n.territory) .. "." or string.format(SAY[n.kind], C.where(n.territory))
        table.insert(news, {text = text, kind = n.kind, ago = C.ago(R.now() - n.at)})
    end
    return {territories = list, home = C.realm.home_pos, home_touches = C.realm.home_touches, size = C.realm.map_size, held = #m.held, limit = C.land_limit(keep), hour = M.pay_per_hour(m), waiting = waiting, cap = cap, news = news,
        raid = m.raid and {territory = m.raid.territory, name = C.where(m.raid.territory), threat = m.raid.threat, strength = m.raid.strength, defence = M.defence(m, m.raid.territory), left = m.raid.lands_at - R.now(), text = C.time_text(m.raid.lands_at - R.now()), begun = m.raid.begun_at >= 0} or nil,
        advice = M.advice(m, keep, X.stores(s), R.now()), gold = s.gold, goods = R.goods()}
end
function R.page_land(p, id)
    local m, keep, t = s.territories, X.building(s, "keep"), C.land(id)
    local held, tracks = M.is_held(m, id), {}
    for _, track in C.TRACKS do
        local lv = M.track(m, id, track)
        local why = M.upgrade_problem(m, id, track, keep, X.stores(s))
        local gives = track == "fort" and "+" .. C.realm.defence_per_fort .. " defence" or track == "garrison" and "+" .. C.realm.defence_per_garrison .. " defence, " .. C.garrison(lv + 1) .. " soldiers" or C.pay_with(id, lv + 1, m.governors[id] ~= nil) .. " gold an hour"
        table.insert(tracks, {id = track, name = C.title(track), level = lv, max = C.realm.max_track_level, cost = C.track_cost(track, lv + 1), gives = lv < C.realm.max_track_level and gives or "", problem = why == "" and "" or M.WHY[why]})
    end
    local sworn = {}
    for _, c in s.sworn[R.member(p)] or {} do
        local at
        for tid, g in m.governors do if g.member == R.member(p) and g.name == c.name then at = tid end end
        table.insert(sworn, {name = c.name, class = c.class, level = c.level, governs = at and C.where(at) or nil})
    end
    local why = M.can_attack(m, id, keep)
    local g = m.governors[id]
    return {id = id, name = C.where(id), kind = t.kind, land = t.land, race = C.race_of(id), threat = t.threat, held = held, hour = held and M.pay(m, id) or C.pay_of(id), hold = m.hold[id] or 0, chest = m.chest[id] or 0,
        defence = M.defence(m, id), strength = C.strength(t.threat), holds = M.holds_itself(m, id), tracks = held and tracks or {}, governor = g and {name = g.name, member = g.member, mine = g.member == R.member(p)} or nil,
        sworn = sworn, defender = C.defender_kit(id), problem = why == "" and "" or M.WHY[why], raided = m.raid and m.raid.territory == id or false}
end
function R.page_roll(p)
    local me, list = R.member(p), {}
    for member, codes in s.sworn do for _, c in codes do table.insert(list, {member = member, name = c.name, class = c.class, level = c.level, mine = member == me}) end end
    table.sort(list, function(a, b) return a.level > b.level or (a.level == b.level and a.name < b.name) end)
    local c = call("sheet", "char", p)
    return {sworn = list, limit = B.sworn_limit, min_level = B.sworn_min_level, mine = #(s.sworn[me] or {}), can = c ~= nil and c.level >= B.sworn_min_level and #(s.sworn[me] or {}) < B.sworn_limit and X.oath(s, me, c.name) == nil, me = c and {name = c.name, level = c.level} or nil}
end
function R.page_army(p)
    X.settle(s, R.now())
    local kinds = {}
    for i = #C.KINDS, 1, -1 do
        local kind = C.KINDS[i]
        local gold, food = X.hire_price(s, kind)
        table.insert(kinds, {id = kind, name = C.title(kind), have = s.army[kind] or 0, gold = gold, food = food, problem = X.hire_problem(s, kind, 1), problem5 = X.hire_problem(s, kind, 5)})
    end
    return {kinds = kinds, total = X.army_total(s), cap = X.army_cap(), gold = s.gold, food = X.goods_of(s, "food"), open = s.siege_open, max = C.battle.max_threat, kits = s.siege_kits, gate = EFFECT.gate(), archers = EFFECT.archers(), soldier_level = EFFECT.soldier_level()}
end
local DEED = {boss = "%s beat %s", god = "%s felled the god %s", deep = "%s cleared %s of the Deep", land = "%s took %s", siege = "%s broke a siege (%s)"}
function R.deed_text(d) return string.format(DEED[d.kind], d.who, d.what) .. (d.times > 1 and d.kind ~= "land" and " (" .. d.times .. " times now)" or "") end
function R.page_deeds()
    local lines, now = {}, R.now()
    for _, d in s.deeds do table.insert(lines, {text = R.deed_text(d), at = d.at, kind = d.kind}) end
    for _, l in s.ledger do
        if l.kind == "work" then table.insert(lines, {text = l.who .. " worked at " .. string.lower(string.sub(l.what, 1, 1)) .. string.sub(l.what, 2), at = l.at, kind = "work"})
        elseif l.kind == "gift" then table.insert(lines, {text = l.who .. " gave " .. C.commas(l.amount) .. " gold to the treasury", at = l.at, kind = "gift"})
        elseif l.kind == "spend" and l.who ~= "" and string.find(l.what, "Ordered", 1, true) then table.insert(lines, {text = l.who .. " ordered " .. string.sub(l.what, 9), at = l.at, kind = "order"}) end
    end
    table.sort(lines, function(a, b) return a.at > b.at end)
    for _, l in lines do l.ago = C.ago(now - l.at) end
    return {lines = lines, week = R.page_week()}
end
function R.page_week()
    local out, w = {}, R.now() // T.week_seconds
    for member, r in s.work do if r.week and r.week.w == w then local row = table.clone(r.week) row.member = member table.insert(out, row) end end
    table.sort(out, function(a, b) return a.renown > b.renown end)
    return out
end

-- What main calls
function R.start()
    Store.shared("realm") -- make the slot, so a member's save can fill it
end
function R.kingdom_changed()
    local t = Store.shared("realm")
    if t and t ~= s then s = X.fill(t) dirty = true end
end
function R.join(p)
    if Store.join(p, {"bank"}) then bank = Store.shared("bank") end
    if not s.admin then s.admin = R.member(p) end
    X.settle(s, R.now())
    X.realm_settle(s, R.now())
    renew(p)
    changed()
end
local last_minute = 0
function R.tick(dt)
    if #game.players() == 0 then return end -- an empty server's clock would outrank a member's save
    s.clock += dt
    slow += dt
    if slow >= 1 then
        slow = 0
        local done, raid, lands = #s.queue, s.territories.raid, #s.territories.held
        X.settle(s, R.now())
        X.realm_settle(s, R.now())
        if #s.queue < done then
            local l = s.ledger[#s.ledger]
            for _, p in game.players() do toast(p, l and l.what or "An order is done", "built") call("sound", "cue", "castle_build", p) end
            changed()
        end
        if s.territories.raid ~= raid or #s.territories.held ~= lands then
            changed()
            if s.territories.raid then for _, p in game.players() do toast(p, "A raid marches on " .. C.where(s.territories.raid.territory) .. ".", "bad") call("sound", "cue", "realm_raid", p) end end
        end
        last_minute += 1
        if last_minute >= 60 then last_minute = 0 dirty = true end
    end
    if dirty then
        dirty = false
        Store.save_shared("realm", s)
        for _, fn in watchers do fn() end
    end
end
return R
