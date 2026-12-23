-- world: none
-- What the Kingdom owns and the rules that change it (kingdom_state.gd). `s` is one plain table, saved as it is;
-- `at` is the Kingdom's own clock in seconds. Problems come back as text, "" when all went well.
local C = require("realm_rules")
local M = require("realm_land")
local K, B, T, W, div = C.kingdom, C.castle, C.trade, C.battle, C.div
local X = {}

function X.new()
    return {clock = 0, gold = 0, renown = 0, level = 1, ledger = {}, claimed = {}, army = {}, siege_open = 1, goods = {}, buildings = {}, produced_at = 0,
        sworn = {}, queue = {}, estate = {false, false, false, false, false, false}, passives = {}, territories = M.new(), work = {}, feasts = {},
        pot = false, fed = {}, siege_kits = 0, bench_fill = 0, tempered = 0, forge_fill = 0, deeds = {}}
end
function X.fill(s)
    for k, v in X.new() do if s[k] == nil then s[k] = v end end
    M.fill(s.territories)
    return s
end

-- Treasury, ledger, Renown, deeds
local function note(s, who, kind, amount, what, at)
    table.insert(s.ledger, {who = who, kind = kind, amount = amount, what = what, at = at})
    while #s.ledger > K.ledger_lines do table.remove(s.ledger, 1) end
end
X.note = note
function X.add_renown(s, n)
    local before = C.level_of(s.renown)
    s.renown += math.clamp(math.floor(n), 0, K.report_cap)
    s.level = C.level_of(s.renown)
    return s.level - before
end
function X.give(s, who, n, at) s.gold += n note(s, who, "gift", n, "", at) end
function X.earn(s, what, n, at) if n > 0 then s.gold += n note(s, "", "income", n, what, at) end end
function X.spend(s, who, n, what, at)
    if n < 0 or n > s.gold then return false end
    s.gold -= n
    note(s, who, "spend", n, what, at)
    return true
end
local DEEDS = {boss = true, god = true, deep = true, land = true, siege = true}
function X.deed(s, who, kind, what, at)
    what = require("units").head(what, K.deed_name_length)
    if not DEEDS[kind] or what == "" or who == "" then return false end
    local times = 1
    for i = #s.deeds, 1, -1 do
        local d = s.deeds[i]
        if d.kind == kind and d.what == what then
            times = d.times + 1
            table.remove(s.deeds, i)
            break
        end
    end
    table.insert(s.deeds, {who = who, kind = kind, what = what, at = at, times = times})
    while #s.deeds > K.deed_lines do table.remove(s.deeds, 1) end
    return true
end
function X.reward_waiting(s, member)
    local nxt = math.max(s.claimed[member] or 1, 1) + 1
    return nxt <= s.level and nxt or 0
end

-- The Great Tree
function X.rank(s, id) return s.passives[id] or 0 end
function X.percent(s, id) return X.rank(s, id) * (C.passive[id] and C.passive[id].per_rank or 0) end
function X.tree_spent(s) local n = 0 for _, r in s.passives do n += r end return n end
function X.tree_points(s) return math.max(C.tree.points_per_kingdom_level * (s.level - 1) - X.tree_spent(s), 0) end
function X.tree_problem(s, id)
    if not C.passive[id] then return "There is no such passive." end
    if X.rank(s, id) >= C.MAX_RANK then return "It is at its highest rank." end
    local up = C.above(id)
    if up and X.rank(s, up) < C.tree.gate_ranks then return C.passive[up].name .. " needs " .. C.tree.gate_ranks .. " ranks first." end
    if X.tree_points(s) <= 0 then return "No points wait. Each Kingdom level gives " .. C.tree.points_per_kingdom_level .. "." end
    return ""
end
function X.tree_buy(s, id)
    local why = X.tree_problem(s, id)
    if why == "" then s.passives[id] = X.rank(s, id) + 1 end
    return why
end
function X.tree_recommend(s) -- each point to the branch with the fewest ranks, on its top open passive
    local n = 0
    while X.tree_points(s) > 0 do
        local pick, fewest = nil, math.huge
        for _, b in C.tree.branches do
            local open, total = nil, 0
            for _, id in C.branch[b.id] do
                total += X.rank(s, id)
                if not open and X.tree_problem(s, id) == "" then open = id end
            end
            if open and total < fewest then pick, fewest = open, total end
        end
        if not pick then break end
        X.tree_buy(s, pick)
        n += 1
    end
    return n
end

-- Goods and buildings
function X.goods_of(s, g) return s.goods[g] or 0 end
function X.building(s, id) return s.buildings[id] or 0 end
function X.out_level(s, id) for _, p in s.estate do if p and p.id == id then return p.level end end return 0 end
function X.plot_of(s, id) for i, p in s.estate do if p and p.id == id then return i end end return nil end
function X.out_percent(s, id) return X.out_level(s, id) * C.out_percent(id) end
function X.storage(s) return div(C.storage_at(X.building(s, "storehouse")) * (100 + X.out_percent(s, "granary")), 100) end
local BOOST = {food = "mill", timber = "sawmill", stone = "stonemason"}
function X.production(s, g) return div(C.production_at(g, X.building(s, C.MAKER[g])) * (100 + X.out_percent(s, BOOST[g])), 100) end
function X.settle(s, at)
    if s.produced_at <= 0 then
        s.produced_at = math.max(at, 1)
        for _, g in C.GOODS do s.goods[g] = math.max(X.goods_of(s, g), math.min(B.starting_goods[g], X.storage(s))) end
        return
    end
    local hours = div(at - s.produced_at, 3600)
    if hours > 0 then
        s.produced_at += hours * 3600
        local room = X.storage(s)
        for _, g in C.GOODS do
            local have = X.goods_of(s, g)
            s.goods[g] = math.max(have, math.min(have + X.production(s, g) * hours, room))
        end
    end
    X.settle_queue(s, at)
end
function X.add_goods(s, amounts, at)
    X.settle(s, at)
    local stored, room = {}, X.storage(s)
    for _, g in C.GOODS do
        local put = math.min(math.max(math.floor(amounts[g] or 0), 0), math.max(room - X.goods_of(s, g), 0))
        if put > 0 then s.goods[g] = X.goods_of(s, g) + put stored[g] = put end
    end
    return stored
end
local function refund(s, back)
    local room = X.storage(s)
    for g, n in back do s.goods[g] = math.max(X.goods_of(s, g), math.min(X.goods_of(s, g) + n, room)) end
end
local function short(s, cost)
    for _, g in C.GOODS do
        local n = (cost[g] or 0) - X.goods_of(s, g)
        if n > 0 then return "Short of " .. n .. " " .. g .. "." end
    end
    if (cost.gold or 0) > s.gold then return "Short of " .. cost.gold - s.gold .. " gold." end
    return ""
end
local function pay(s, cost, who, what, at)
    for _, g in C.GOODS do if (cost[g] or 0) > 0 then s.goods[g] = X.goods_of(s, g) - cost[g] end end
    X.spend(s, who, cost.gold or 0, what, at)
end

-- The crew's queue: {kind = "castle" | "estate", id, level, plot (0 for the castle), base, start, stop (0 while it waits), paid}
function X.queued(s, kind, id, plot)
    local n = 0
    for _, o in s.queue do if o.kind == kind and o.id == id and o.plot == plot then n += 1 end end
    return n
end
local function running(s) local n = 0 for _, o in s.queue do if o.stop > 0 then n += 1 end end return n end
function X.room(s) return C.crews_at(X.building(s, "keep")) + B.queue_size - #s.queue end
function X.seconds(s, base) return base > 0 and math.max(div(base * (100 - math.min(X.out_percent(s, "workshop"), 90)), 100), 1) or 0 end
local function start_waiting(s, t)
    for _, o in s.queue do
        if o.stop <= 0 then
            if running(s) >= C.crews_at(X.building(s, "keep")) then return end
            o.start = math.max(t, 1)
            o.stop = o.start + X.seconds(s, o.base)
        end
    end
end
local function first(s) -- the running order that ends first
    local best
    for i, o in s.queue do if o.stop > 0 and (not best or o.stop < s.queue[best].stop) then best = i end end
    return best
end
function X.settle_queue(s, at)
    for _ = 1, 64 do
        local i = first(s)
        if not i or s.queue[i].stop > at then break end
        local o = table.remove(s.queue, i)
        if o.kind == "estate" then s.estate[o.plot] = {id = o.id, level = o.level} else s.buildings[o.id] = o.level end
        note(s, "", "order", 0, C.name_of(o.id) .. " " .. o.level .. " is done", o.stop)
        start_waiting(s, o.stop)
    end
    start_waiting(s, at)
end
function X.speed_up(s, seconds, at)
    local i = first(s)
    if seconds > 0 and i then
        local o = s.queue[i]
        o.stop = math.max(o.stop - seconds, math.max(at, o.start))
    end
    X.settle_queue(s, at)
end
function X.next_level(s, id) return X.building(s, id) + X.queued(s, "castle", id, 0) + 1 end
function X.build_problem(s, id)
    if not B.buildings[id] then return "There is no such building." end
    local nxt = X.next_level(s, id)
    if nxt > C.MAX_LEVEL then return "It is at its highest level." end
    if id == "keep" then
        if s.level < C.keep_needs(nxt) then return "The Kingdom must reach level " .. C.keep_needs(nxt) .. " first." end
    elseif nxt > X.building(s, "keep") then
        return "The Keep must reach level " .. nxt .. " first."
    end
    local why = short(s, C.cost_of(id, nxt))
    if why == "" and C.castle_seconds(nxt) > 0 and X.room(s) <= 0 then return "The queue is full." end
    return why
end
local function place(s, kind, id, level, plot, cost, base, who, at)
    if base == 0 then
        pay(s, cost, who, "Built " .. C.name_of(id) .. " " .. level, at)
        if kind == "estate" then s.estate[plot] = {id = id, level = level} else s.buildings[id] = level end
        return
    end
    pay(s, cost, who, "Ordered " .. C.name_of(id) .. " " .. level, at)
    table.insert(s.queue, {kind = kind, id = id, level = level, plot = plot, base = base, start = 0, stop = 0, paid = cost})
    start_waiting(s, at)
end
function X.build(s, who, id, at)
    X.settle(s, at)
    local why = X.build_problem(s, id)
    if why == "" then
        local nxt = X.next_level(s, id)
        place(s, "castle", id, nxt, 0, C.cost_of(id, nxt), C.castle_seconds(nxt), who, at)
    end
    return why
end
function X.estate_problem(s, plot, id)
    if not s.estate[plot] and s.estate[plot] ~= false then return "There is no such plot." end
    if not B.outbuildings[id] then return "There is no such building." end
    local keep, here, nxt = X.building(s, "keep"), s.estate[plot], 1
    if keep < C.plot_needs(plot) then return "This plot opens at Keep " .. C.plot_needs(plot) .. "." end
    if here then
        if here.id ~= id then return "The plot is taken." end
        nxt = here.level + X.queued(s, "estate", id, plot) + 1
    elseif X.plot_of(s, id) then return "It stands on another plot." end
    if nxt > C.MAX_OUT then return "It is at its highest level." end
    if keep < C.out_needs(nxt) then return "The Keep must reach level " .. C.out_needs(nxt) .. " first." end
    local why = short(s, C.out_cost(nxt))
    if why == "" and C.out_seconds(nxt) > 0 and X.room(s) <= 0 then return "The queue is full." end
    return why, nxt
end
function X.estate_build(s, who, plot, id, at)
    X.settle(s, at)
    local why, nxt = X.estate_problem(s, plot, id)
    if why == "" then place(s, "estate", id, nxt, plot, C.out_cost(nxt), C.out_seconds(nxt), who, at) end
    return why
end
function X.estate_clear(s, plot, at)
    X.settle(s, at)
    local here = s.estate[plot]
    if not here then return "Nothing stands there." end
    if X.queued(s, "estate", here.id, plot) > 0 then return "The crew is at work on it." end
    local back = {timber = 0, stone = 0}
    for l = 1, here.level do for g in back do back[g] += C.out_cost(l)[g] end end
    for g in back do back[g] = div(back[g] * B.clear_refund_percent, 100) end
    s.estate[plot] = false
    refund(s, back)
    return ""
end
function X.cancel(s, index, at)
    X.settle(s, at)
    local f = s.queue[index]
    if not f then return "There is no such order." end
    local back, gold = {timber = 0, stone = 0}, 0
    for i = #s.queue, 1, -1 do
        local o = s.queue[i]
        if o.kind == f.kind and o.id == f.id and o.plot == f.plot and o.level >= f.level then
            local pct = o.stop > 0 and B.cancel_running_refund_percent or 100
            for g in back do back[g] += div((o.paid[g] or 0) * pct, 100) end
            gold += div((o.paid.gold or 0) * pct, 100)
            table.remove(s.queue, i)
        end
    end
    refund(s, back)
    X.earn(s, "An order called off", gold, at)
    start_waiting(s, at)
    return ""
end
-- A chest's cart comes home: the Stables add their share and the crew gets a hand.
function X.add_cart(s, cart, depth, at)
    X.settle(s, at)
    local more = {}
    for g, n in cart do more[g] = div(n * (100 + X.out_percent(s, "stables")), 100) end
    local stored = X.add_goods(s, more, at)
    X.speed_up(s, math.clamp(depth or 0, 0, B.chest_depth_cap) * B.chest_seconds_per_depth, at)
    return stored
end
function X.swap_problem(s, from, to, times)
    local give, get = C.swap_rate(X.out_level(s, "market"))
    if give <= 0 then return "The estate has no Market." end
    if from == to or not C.MAKER[from] or not C.MAKER[to] or times <= 0 then return "Pick two different goods." end
    if X.goods_of(s, from) < give * B.market_batch * times then return "Too little " .. from .. "." end
    if X.goods_of(s, to) + get * B.market_batch * times > X.storage(s) then return "The Storehouse has no room for it." end
    return "", give * B.market_batch * times, get * B.market_batch * times
end
function X.swap(s, from, to, times, at)
    X.settle(s, at)
    local why, give, get = X.swap_problem(s, from, to, times)
    if why == "" then s.goods[from] -= give s.goods[to] = X.goods_of(s, to) + get end
    return why
end

-- The army
function X.army_total(s) local n = 0 for _, c in s.army do n += c end return n end
function X.army_cap() return W.battalion_size * W.max_battalions end
local function allowed(kind, total)
    if kind == "archer" then return div(total, W.archer_one_in) end
    return math.max(1, math.ceil(total / W.battalion_size)) * W.elites_per_battalion
end
function X.hire_price(s, kind)
    local cut = math.min(B.barracks_gold_percent_per_level * X.building(s, "barracks") + X.percent(s, "warlord_gold"), 50)
    return div(W["price_" .. kind] * (100 - cut), 100), div(B.food_to_hire[kind] * (100 - math.min(X.percent(s, "warlord_food"), 50)), 100)
end
function X.hire_problem(s, kind, n)
    if not table.find(C.KINDS, kind) or n <= 0 then return "There is no such soldier." end
    local after = X.army_total(s) + n
    if after > X.army_cap() then return "The army is full at " .. X.army_cap() .. "." end
    if (kind == "archer" or kind == "elite") and (s.army[kind] or 0) + n > allowed(kind, after) then
        return kind == "archer" and "One soldier in five may be an archer." or "One elite for each battalion."
    end
    local gold, food = X.hire_price(s, kind)
    return short(s, {gold = gold * n, food = food * n})
end
function X.hire(s, who, kind, n, at)
    X.settle(s, at)
    local why = X.hire_problem(s, kind, n)
    if why == "" then
        local gold, food = X.hire_price(s, kind)
        pay(s, {gold = gold * n, food = food * n}, who, "Hired " .. n .. " " .. kind, at)
        s.army[kind] = (s.army[kind] or 0) + n
    end
    return why
end
local function bury(s, lost)
    local gone = {}
    for kind, n in lost or {} do
        n = math.clamp(math.floor(n), 0, s.army[kind] or 0)
        if n > 0 then s.army[kind] -= n gone[kind] = n end
    end
    return gone
end
-- What a siege does to the Kingdom: r = {won, threat, lost = {kind = n}}; `fed_gold` is the percent a Stew adds.
function X.battle(s, r, who, at, fed_gold)
    local threat = math.clamp(r.threat or 1, 1, W.max_threat)
    local out = {spoils = 0, renown = 0, repair = 0, levels = 0, lost = bury(s, r.lost), returned = {}}
    if r.won then
        local back = math.min(X.out_percent(s, "infirmary") + X.percent(s, "warlord_fallen"), B.fallen_cap_percent)
        for kind, n in out.lost do
            local home = div(n * back, 100)
            if home > 0 then s.army[kind] += home out.returned[kind] = home end
        end
        local full = 0
        for i, kind in C.KINDS do full += W.full_army_mix[i] * W["price_" .. kind] end
        out.spoils = div(div(div(full * W.spoils_percent[threat], 100) * (100 + X.percent(s, "warlord_spoils")), 100) * (100 + (fed_gold or 0)), 100)
        X.earn(s, "Siege spoils", out.spoils, at)
        out.renown = W.renown_per_win[threat]
        out.levels = X.add_renown(s, out.renown)
        s.siege_open = math.clamp(math.max(s.siege_open, threat + 1), 1, W.max_threat)
        X.deed(s, who, "siege", "Threat " .. threat, at)
    else
        out.repair = math.min(div(W.repair_cost[threat] * (100 - math.min(X.percent(s, "warlord_repair"), 50)), 100), s.gold)
        X.spend(s, who, out.repair, "Repairs", at)
    end
    return out
end
X.bury = bury

-- Work. Pay is counted in millionths; each member keeps the remainder.
local function rec(s, member)
    s.work[member] = s.work[member] or {carry = {}, shift = false, session = false, week = false}
    return s.work[member]
end
X.work_rec = rec
local function units(r, kind, micro)
    local total = (r.carry[kind] or 0) + math.max(math.floor(micro), 0)
    r.carry[kind] = total % 1000000
    return div(total, 1000000)
end
function X.week(s, member, name, at)
    local r, w = rec(s, member), div(at, T.week_seconds)
    if not r.week or r.week.w ~= w then r.week = {w = w, name = name, renown = 0, goods = 0, built = 0, feasts = 0, gold = 0, kits = 0, steel = 0} end
    r.week.name = name
    return r.week
end
function X.towns(s)
    local n = 0
    for _, id in s.territories.held do
        local kind = C.land(id).kind
        n += kind == "market_town" and 1 or kind == "capital" and 2 or 0
    end
    return n
end
-- Fills a pot, a kit or a bar: takes whole goods, credit left over pays the next stroke's start.
-- `cost` is millionths a full one takes; `more()` says another may still be made; `done()` counts a full one.
local function fill(s, r, scale, full, cost, have, more, done)
    local out, left, blocked = {scale = 0, made = 0, took = {}}, scale, ""
    while left > 0 and more() do
        local take = math.min(left, full - have.n)
        for g, c in cost do
            if c > 0 then take = math.min(take, div((X.goods_of(s, g) * 1000000 + (r.carry[g .. "_credit"] or 0)) * full, c)) end
        end
        if take <= 0 then blocked = out.scale == 0 and "goods" or "" break end
        for g, c in cost do
            local owed = div(take * c, full) - (r.carry[g .. "_credit"] or 0)
            local n = math.max(math.ceil(owed / 1000000), 0)
            r.carry[g .. "_credit"] = math.clamp(n * 1000000 - owed, 0, 999999)
            s.goods[g] = math.max(X.goods_of(s, g) - n, 0)
            out.took[g] = (out.took[g] or 0) + n
        end
        out.scale += take
        left -= take
        have.n += take
        if have.n >= full then have.n = 0 out.made += 1 done() end
    end
    if out.scale == 0 and not more() then blocked = "rack" end
    out.blocked = blocked
    return out
end
local function costs(s, yard)
    if yard == "hearth" then return {food = C.minutes_micro("food", X.building(s, "farm"), T.pot_food_minutes)} end
    local m = yard == "work_bench" and T.kit_cost_minutes or T.temper_cost_minutes
    return {timber = C.minutes_micro("timber", X.building(s, "lumber_camp"), m), stone = C.minutes_micro("stone", X.building(s, "quarry"), m)}
end
-- Why a yard that uses goods cannot take a stroke: "rack" (table or rack full), "goods", "".
function X.blocked(s, member, yard)
    local full = yard == "hearth" and C.pot_full or yard == "work_bench" and C.kit_full or yard == "work_forge" and C.steel_full
    if yard == "work_build" then return first(s) and "" or "idle" end
    if not full then
        local g = C.good_of(yard)
        return g ~= "" and X.goods_of(s, g) >= X.storage(s) and "rack" or ""
    end
    if yard == "hearth" and #s.feasts >= T.table_max or yard == "work_bench" and s.siege_kits >= T.siege_kit_cap or yard == "work_forge" and s.tempered >= T.tempered_cap then return "rack" end
    local r = rec(s, member)
    for g, c in costs(s, yard) do
        if c > 0 and div((X.goods_of(s, g) * 1000000 + (r.carry[g .. "_credit"] or 0)) * full, c) <= 0 then return "goods" end
    end
    return ""
end
function X.yard_level(s, yard)
    local g = C.good_of(yard)
    if yard == "work_pond" or g == "" then return 1 end
    return X.building(s, C.MAKER[g])
end
-- One ledger line for each stretch of work.
local function work_line(s, r, name, yard, gain, gold, at)
    local ses, what = r.session, C.yard(yard).name
    if ses and ses.yard == yard and at - ses.last <= T.session_gap_seconds then
        ses.last = at
        for i = #s.ledger, 1, -1 do
            local l = s.ledger[i]
            if l.kind == "work" and l.who == name and l.what == what and l.at == ses.start then
                l.amount += gain
                l.gold = (l.gold or 0) + gold
                return
            end
        end
    end
    r.session = {yard = yard, start = at, last = at}
    note(s, name, "work", gain, what, at)
    s.ledger[#s.ledger].gold = gold
end
-- `strokes` at `yard` (`clean` of them clean) at trade `level` with `others` friends beside; `percent` 100 by hand.
function X.work(s, member, name, yard, strokes, clean, level, others, at, percent)
    percent = percent or 100
    local out = {goods = 0, good = "", seconds = 0, renown = 0, xp = 0, strokes = 0, gold = 0, kits = 0, steel = 0, feasts = 0, blocked = ""}
    if not C.yard(yard) or strokes <= 0 then return out end
    if percent >= 100 then
        local shift = X.shift_settle(s, member, name, at, level, true)
        if shift then for k, v in shift do out[k] = v end end
    end
    X.settle(s, at)
    local r = rec(s, member)
    clean = math.clamp(clean, 0, strokes)
    local scale = ((strokes - clean) * 100 + clean * T.clean_percent) * C.multiplier(level, others) * percent
    local good, week, own_gold = C.good_of(yard), X.week(s, member, name, at), 0
    local made
    if yard == "work_stall" then
        own_gold = units(r, "gold", (T.merchant_base_per_hour + T.merchant_per_town_per_hour * X.towns(s)) * scale / C.strokes_per_hour)
        s.gold += own_gold
        out.gold += own_gold
        week.gold += own_gold
    elseif yard == "work_bench" then
        local h = {n = s.bench_fill}
        made = fill(s, r, scale, C.kit_full, costs(s, yard), h, function() return s.siege_kits < T.siege_kit_cap end, function() s.siege_kits += 1 end)
        s.bench_fill = h.n
        out.kits += made.made
        week.kits += made.made
    elseif yard == "work_forge" then
        local h = {n = s.forge_fill}
        made = fill(s, r, scale, C.steel_full, costs(s, yard), h, function() return s.tempered < T.tempered_cap end, function() s.tempered += 1 end)
        s.forge_fill = h.n
        out.steel += made.made
        week.steel += made.made
    elseif yard == "hearth" then
        s.pot = s.pot or {dish = "stew", filled = 0, cook = name}
        local pot, h = s.pot, {n = s.pot.filled}
        made = fill(s, r, scale, C.pot_full, costs(s, yard), h, function() return #s.feasts < T.table_max end, function()
            table.insert(s.feasts, {dish = pot.dish, servings = T.servings, cook = name})
        end)
        if h.n > 0 or made.made == 0 then pot.filled, pot.cook = h.n, name else s.pot = false end
        out.feasts += made.made
        week.feasts += made.made
    elseif good ~= "" then
        local n = units(r, good, C.field_cart(good, X.yard_level(s, yard)) * scale / C.strokes_per_cart)
        local stored = X.add_goods(s, {[good] = n}, at)[good] or 0
        out.goods += stored
        out.good = good
        week.goods += stored
        if stored < n then out.blocked = "rack" end
    else
        local secs = units(r, "seconds", T.stroke_seconds * T.build_percent * scale / 100)
        local i = first(s)
        secs = i and math.min(secs, math.max(s.queue[i].stop - math.max(at, s.queue[i].start), 0)) or 0
        X.speed_up(s, secs, at)
        out.seconds += secs
        week.built += secs
    end
    if made then
        out.blocked, out.took = made.blocked, made.took
        if made.scale <= 0 then return out end
        strokes = math.max(1, math.ceil(strokes * made.scale / scale))
        scale = made.scale
    end
    local gain = units(r, "renown", T.renown_per_hour * scale / C.strokes_per_hour)
    out.levels = X.add_renown(s, gain)
    out.renown += gain
    week.renown += gain
    out.xp += units(r, "xp", strokes * T.xp_per_stroke * 10000 * percent)
    out.strokes += strokes
    work_line(s, r, name, yard, gain, own_gold, at)
    return out
end
function X.shift_start(s, member, name, yard, at, level)
    X.shift_settle(s, member, name, at, level, true)
    rec(s, member).shift = {yard = yard, start = at, stop = at + T.shift_max_seconds}
end
-- Pays the shift up to now, whole strokes only.
function X.shift_settle(s, member, name, at, level, stop)
    local r = s.work[member]
    local sh = r and r.shift
    if not sh then return nil end
    local strokes = div(math.max(math.min(at, sh.stop) - sh.start, 0), T.stroke_seconds)
    if stop or at >= sh.stop then r.shift = false else sh.start += strokes * T.stroke_seconds end
    return strokes > 0 and X.work(s, member, name, sh.yard, strokes, 0, level, 0, at, T.shift_percent) or nil
end
function X.pick_dish(s, dish, level, name)
    local d = T.dishes[dish]
    if not d then return "There is no such dish." end
    if level < d.level then return d.name .. " opens at cook level " .. d.level .. "." end
    if s.pot and s.pot.filled > 0 then return "The pot on the fire keeps its dish." end
    s.pot = {dish = dish, filled = 0, cook = name}
    return ""
end
function X.eat(s, member)
    local f = s.feasts[1]
    if not f then return nil end
    s.fed[member] = f.dish
    f.servings -= 1
    if f.servings <= 0 then table.remove(s.feasts, 1) end
    return f.dish
end
-- The percent a member's dish adds to pay of `kind` ("gold", "cart", "xp", "renown").
function X.fed_percent(s, member, kind)
    local d = T.dishes[s.fed[member] or ""]
    return d and d.kind == kind and d.percent or 0
end

-- Sworn fighters: s.sworn[member] = {{name, class, level, ...}}, at most two each.
local function oath(s, member, name)
    for i, c in s.sworn[member] or {} do if c.name == name then return i, c end end
end
X.oath = oath
function X.swear(s, member, code)
    if code.level < B.sworn_min_level then return "A fighter swears in from level " .. B.sworn_min_level .. "." end
    if oath(s, member, code.name) then return "They are sworn in already." end
    s.sworn[member] = s.sworn[member] or {}
    if #s.sworn[member] >= B.sworn_limit then return "Each member may swear in " .. B.sworn_limit .. "." end
    table.insert(s.sworn[member], code)
    return ""
end
function X.unswear(s, member, name)
    local i = oath(s, member, name)
    if not i then return "They are not sworn in." end
    table.remove(s.sworn[member], i)
    return ""
end

-- The realm on the Kingdom's side
function X.realm_settle(s, at)
    local m = s.territories
    M.expire(m, at)
    for id, g in m.governors do if not oath(s, g.member, g.name) then m.governors[id] = nil end end
    M.settle(m, at)
    if next(m.owed) then
        X.add_goods(s, m.owed, at)
        X.add_renown(s, m.owed.renown or 0)
        m.owed = {}
    end
end
function X.stores(s) return {gold = s.gold, food = X.goods_of(s, "food"), timber = X.goods_of(s, "timber"), stone = X.goods_of(s, "stone")} end
function X.collect(s, who, at)
    X.realm_settle(s, at)
    local n = M.collect(s.territories, at)
    if n > 0 then s.gold += n note(s, who, "realm", n, "Realm gold", at) end
    return n
end
function X.realm_upgrade(s, id, track, who, at)
    X.settle(s, at)
    X.realm_settle(s, at)
    local m = s.territories
    local why = M.upgrade_problem(m, id, track, X.building(s, "keep"), X.stores(s))
    if why ~= "" then return M.WHY[why] end
    local nxt = M.track(m, id, track) + 1
    pay(s, C.track_cost(track, nxt), who, "Upgraded " .. track .. " " .. nxt, at)
    M.set_track(m, id, track, nxt)
    M.log(m, "upgraded", id, 0, at, nxt, track)
    return ""
end
function X.govern(s, id, member, name)
    local m = s.territories
    if not M.is_held(m, id) then return M.WHY.not_held elseif not oath(s, member, name) then return M.WHY.not_sworn
    elseif m.governors[id] then return M.WHY.taken end
    for _, g in m.governors do if g.member == member and g.name == name then return M.WHY.busy end end
    m.governors[id] = {member = member, name = name}
    return ""
end

-- The Steward's next order at the castle table (realm_advice.gd, the castle half)
local FIRST_ESTATE = {"mill", "sawmill", "stonemason", "granary", "stables", "workshop"}
local GROWTH = {"farm", "lumber_camp", "quarry", "storehouse", "barracks", "walls", "watchtower"}
local function sorted(list, value)
    local out, place = table.clone(list), {}
    for i, id in list do place[id] = i end
    table.sort(out, function(a, b) local x, y = value(a), value(b) return x < y or (x == y and place[a] < place[b]) end)
    return out
end
function X.advice(s, at)
    local hot = M.advice(s.territories, X.building(s, "keep"), X.stores(s), at)
    if hot.kind == "defend" or hot.kind == "collect" then return {kind = "map", line = hot.line, button = "Open map"} end
    local list = {{kind = "castle", id = "keep", plot = 0}}
    for _, id in FIRST_ESTATE do
        if not X.plot_of(s, id) then
            for plot, p in s.estate do
                if not p and X.building(s, "keep") >= C.plot_needs(plot) then table.insert(list, {kind = "estate", id = id, plot = plot}) break end
            end
        end
    end
    for _, id in sorted(GROWTH, function(i) return X.building(s, i) end) do table.insert(list, {kind = "castle", id = id, plot = 0}) end
    for _, id in sorted(FIRST_ESTATE, function(i) return X.out_level(s, i) end) do
        local plot = X.plot_of(s, id)
        if plot then table.insert(list, {kind = "estate", id = id, plot = plot}) end
    end
    local saving
    for _, c in list do
        local why, level, base
        if c.kind == "castle" then
            why, level = X.build_problem(s, c.id), X.next_level(s, c.id)
            base = C.castle_seconds(level)
        else
            why = X.estate_problem(s, c.plot, c.id)
            level = (s.estate[c.plot] and s.estate[c.plot].level + X.queued(s, "estate", c.id, c.plot) or 0) + 1
            base = C.out_seconds(level)
        end
        local name = C.name_of(c.id) .. " " .. level
        if why == "" then
            local secs = X.seconds(s, base)
            c.line, c.button = "Next, I would " .. (level == 1 and "build the " .. C.name_of(c.id) or "raise the " .. C.name_of(c.id) .. " to level " .. level) .. (secs == 0 and ". It stands at once." or ". It takes " .. C.time_text(secs) .. "."), "Order"
            return c
        elseif not saving and (string.find(why, "Short", 1, true) or why == "The queue is full.") then
            saving = {kind = "save", id = c.id, plot = c.plot, line = name .. ": " .. why, button = ""}
        end
    end
    return saving or {kind = "none", line = "The castle is in order.", button = ""}
end
return X
