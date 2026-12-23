-- world: none
-- The castle's own tests, run by test.py in a copy of the game: the Kingdom's rules on a fresh state, then the world by hand.
local C, X, M = require("realm_rules"), require("realm_state"), require("realm_land")
local R, L = require("realm"), require("castle_layout")
local T = {}
local function check(ok, what) game.log((ok and "PASS " or "FAIL ") .. what) end
local function eq(a, b, what) check(a == b, what .. (a == b and "" or ": " .. tostring(a) .. " instead of " .. tostring(b))) end
local tests = {}
function tests.rules()
    local s = X.new()
    X.settle(s, 0)
    check(s.level == 1 and s.gold >= 0 and (s.goods.food or 0) > 0, "a new Kingdom has a level and starting goods")
    s.gold, s.goods = 1e6, {food = 1e6, timber = 1e6, stone = 1e6}
    s.level, s.buildings.keep, s.buildings.farm, s.buildings.quarry = 30, 5, 3, 3
    eq(X.build(s, "Ana", "farm", 0), "", "a farm can be ordered")
    eq(#s.queue, 1, "the order stands in the queue")
    local before = X.building(s, "farm")
    X.settle(s, s.queue[1].stop - 1)
    eq(X.building(s, "farm"), before, "not done a second early")
    X.settle(s, s.queue[1] and s.queue[1].stop or 0)
    eq(X.building(s, "farm"), before + 1, "done on time")
    s.goods.timber = X.storage(s)
    local wood = s.goods.timber
    eq(X.build(s, "Ana", "quarry", s.clock), "", "a quarry can be ordered")
    local after = s.goods.timber
    X.cancel(s, 1, s.clock)
    check(#s.queue == 0 and after < wood and s.goods.timber > after, "a cancelled order gives half its goods back: " .. wood .. ", " .. after .. ", " .. s.goods.timber)
    eq(X.estate_build(s, "Ana", 1, "mill", 0) == "" or "why", true, "a mill on the first plot")
    local made = X.production(s, "food")
    check(made > 0, "the farm makes " .. made .. " food an hour")
    -- the tree
    check(X.tree_points(s) > 0, "points for the Great Tree")
    local bought
    for id in C.passive do if X.tree_problem(s, id) == "" then bought = id break end end
    check(bought ~= nil and X.tree_buy(s, bought) == "" and X.rank(s, bought) == 1, "a passive is bought: " .. tostring(bought))
    X.tree_recommend(s)
    local open = 0
    for id in C.passive do if X.tree_problem(s, id) == "" then open += 1 end end
    eq(open, 0, "the recommended way leaves nothing that could be bought, " .. X.tree_points(s) .. " points over, " .. X.tree_spent(s) .. " spent")
    -- goods
    s.goods.food, s.goods.timber = 1000, 0
    s.estate[2] = {id = "market", level = 3}
    eq(X.swap(s, "food", "timber", 1, 0), "", "food swapped for timber")
    check(s.goods.timber > 0 and s.goods.food < 1000, "the swap moved goods")
    -- the trades
    s.goods = {food = 0, timber = 5e5, stone = 5e5}
    local a, b = X.new(), X.new()
    a.goods, b.goods = {food = 0, timber = 0, stone = 0}, {food = 0, timber = 0, stone = 0}
    local plain, clean = X.work(a, "me", "Ana", "work_farm", 300, 0, 1, 0, 0), X.work(b, "me", "Ana", "work_farm", 300, 300, 1, 0, 0)
    check(plain.goods > 0 and math.abs(clean.goods / plain.goods - C.trade.clean_percent / 100) < 0.02, "clean strokes pay " .. C.trade.clean_percent .. "%: " .. plain.goods .. " and " .. clean.goods)
    check(plain.xp > 0 and plain.renown > 0, "work gives trade XP and Renown")
    a.goods.food = X.storage(a)
    eq(X.blocked(a, "me", "work_farm"), "rack", "full stores stop the farm")
    eq(X.blocked(a, "me", "work_build"), "idle", "no order, nothing to build")
    b.goods = {food = 5e5, timber = 5e5, stone = 5e5}
    local f = X.work(b, "me", "Ana", "hearth", C.trade.pot_strokes, 0, 1, 0, 0)
    check(f.feasts == 1 and #b.feasts == 1, "a full pot is a feast")
    eq(X.eat(b, "me"), "stew", "stew is eaten")
    eq(X.work(b, "me", "Ana", "work_bench", 4000, 0, 1, 0, 0).kits > 0, true, "the bench makes siege kits")
    eq(X.work(b, "me", "Ana", "work_forge", 4000, 0, 1, 0, 0).steel > 0, true, "the forge makes tempered steel")
    X.shift_start(b, "me", "Ana", "work_quarry", 100, 1)
    b.goods.stone = 0
    local out = X.shift_settle(b, "me", "Ana", 100 + 7200, 1, true)
    check(out ~= nil and out.goods > 0 and out.goods < plain.goods * 5, "a hand left for two hours cut " .. (out and out.goods or 0) .. " stone")
    -- soldiers and the realm
    s.gold = 1e6
    s.goods.food = 5e5
    s.buildings.barracks = 5
    eq(X.hire(s, "Ana", "grunt", 5, 0), "", "five grunts hired")
    eq(X.army_total(s) >= 5, true, "they stand in the army")
    local t, free = s.territories, nil
    for id = 0, 35 do if M.can_attack(t, id, s.buildings.keep or 1, 0) == "" then free = id break end end
    check(free ~= nil, "a land can be attacked: " .. tostring(free))
end
function tests.save()
    local Store = require("store")
    local s = R.state()
    s.goods.timber = 1234
    local copy = Store.decode(Store.encode(s))
    check(copy.goods.timber == 1234 and copy.level == s.level and #copy.estate == #s.estate, "the Kingdom's save reads back the same, " .. #Store.encode(s) .. " letters")
end
function tests.pages(p)
    for _, n in {"treasury", "castle", "estate", "tree", "map", "roll", "army", "deeds", "week"} do
        local ok, d = pcall(R["page_" .. n], p)
        check(ok and type(d) == "table", "page " .. n .. (ok and "" or ": " .. tostring(d)))
    end
    for id = 0, 35 do local ok, d = pcall(R.page_land, p, id) if not ok then check(false, "land " .. id .. ": " .. tostring(d)) end end
    local ok, d = pcall(require("trades").page, p)
    check(ok and #d.trades == 7 and #d.dishes == 4 and #d.yards == 9, "the trades page" .. (ok and "" or ": " .. tostring(d)))
end
function tests.rich(p)
    local s = R.state()
    s.gold, s.goods = 5e5, {food = 4000, timber = 3000, stone = 1500}
    s.renown = 0
    for l = 1, 19 do s.renown += C.renown_to_next(l) end    -- the level follows from the Renown, a quest's reward counts it anew
    s.level = C.level_of(s.renown)
    for _, b in C.BUILDINGS do s.buildings[b] = 5 end
    s.estate[1], s.estate[2], s.estate[3] = {id = "mill", level = 3}, {id = "market", level = 5}, {id = "stables", level = 1}
    s.feasts = {{dish = "stew", servings = 4, cook = "Ana"}, {dish = "pie", servings = 4, cook = "Ana"}}
    s.siege_kits, s.tempered = 2, 3
    s.army.grunt = 35
    for i, d in {{"boss", "Bone Lord"}, {"god", "Gruul"}, {"deep", "10"}} do X.deed(s, "Ana", d[1], d[2], 0) end
    s.territories.held = {0, 1, 2, 7, 8, 13}
    R.changed()
end
function tests.kept() local s = R.state() check((s.goods.food or 0) >= 4000 and s.level >= 20 and s.buildings.keep == 5 and s.estate[2] and s.estate[2].id == "market", "the Kingdom is there after a restart: level " .. s.level .. ", food " .. tostring(s.goods.food) .. ", Keep " .. tostring(s.buildings.keep) .. ", plot 2 " .. tostring(s.estate[2] and s.estate[2].id) .. ", feasts " .. #s.feasts .. ", lands " .. #s.territories.held) end
function tests.poor(p) local s = R.state() for _, b in C.BUILDINGS do s.buildings[b] = 0 end s.queue = {} R.changed() end
function tests.go(p, a, b)
    local f = require("player").fighter and require("player").fighter(p)
    if f then require("fight").warp(f, {x = tonumber(a), y = 0.1, z = tonumber(b)}) else game.move(p, {x = tonumber(a), y = 0.1, z = tonumber(b)}) end
end
function tests.spot(p, id) local s = L.spots[id] tests.go(p, s.x, s.z) end
function tests.at(p) game.log("INFO at " .. tostring(require("npcs").at(p)) .. ", place " .. tostring(require("go").place(p)) .. ", screen " .. tostring(require("ui").name and require("ui").name(p))) end
function tests.close(p) require("ui").close(p) end
function tests.home(p) if require("ui").close then require("ui").close(p) end require("go").to(p, "castle", {alone = true}) end
-- Every stop: stand there, is it the one found, does its floor carry a fighter.
function tests.stops(p)
    local ids, i = {}, 0
    for id, s in L.spots do if s.verb ~= "" then table.insert(ids, id) end end
    table.sort(ids)
    local function nxt()
        i += 1
        local id = ids[i]
        if not id then game.log("DONE stops") return end
        tests.spot(p, id)
        game.after(0.5, function()
            local e, s = game.entity(p), L.spots[id]
            local d = math.sqrt((e.pos.x - s.x) ^ 2 + (e.pos.z - s.z) ^ 2)
            check(require("npcs").at(p) == id and d < 1 and e.pos.y < 0.8, "stop " .. id .. (d >= 1 and " pushed " .. math.floor(d * 10) / 10 .. " m" or "") .. " y " .. math.floor(e.pos.y * 10) / 10 .. " finds " .. tostring(require("npcs").at(p)))
            nxt()
        end)
    end
    nxt()
end
function tests.opens(p)
    local ids, i = {}, 0
    for id, s in L.spots do if s.verb ~= "" and not C.yard(id) then table.insert(ids, id) end end
    table.sort(ids)
    local UI = require("ui")
    local S = require("sheet")
    if not S.char(p) then S.create(p, {name = "Ana", class = "barbarian"}) end
    S.char(p).level = 12
    local function nxt()
        i += 1
        local id = ids[i]
        UI.close(p)
        if not id then game.log("DONE opens") return end
        local ok, why = pcall(require("npcs").use, p, id)
        check(ok and (UI.is_open(p) or id == "feast" or id == "stands" or string.sub(id, 1, 4) == "duel"), "use " .. id .. " opens " .. tostring(UI.name(p)) .. (ok and "" or tostring(why)))
        game.after(0.2, nxt)
    end
    nxt()
end
-- Can one walk from the square to every stop?
function tests.ways(p)
    local ids, i = {}, 0
    for id, s in L.spots do table.insert(ids, id) end
    table.sort(ids)
    game.set_path_budget(20000)
    local function nxt()
        i += 1
        local id = ids[i]
        if not id then game.log("DONE ways") return end
        local s = L.spots[id]
        local w = game.path({x = L.spawn.x, y = 0.1, z = L.spawn.z}, {x = s.x, y = 0.1, z = s.z}, {max_nodes = 40000, body = p})
        check(w ~= nil and w.complete, "a way to " .. id)
        game.after(0.1, nxt)
    end
    nxt()
end
function tests.xp(p) game.log("INFO trade XP " .. require("trades").level(p, "field_hand") .. ", " .. require("trades").page(p).trades[1].have .. ", food " .. (R.state().goods.food or 0)) end
function tests.level(p, n) local S = require("sheet") local c = S.char(p) if c then c.level = tonumber(n) S.changed(p) end end
function T.chat(p, text)
    local w = string.split(text, " ")
    if w[1] ~= "t" or not tests[w[2]] then return end
    local ok, err = pcall(tests[w[2]], p, w[3], w[4])
    if not ok then check(false, w[2] .. ": " .. tostring(err)) end
    if w[2] ~= "stops" and w[2] ~= "ways" and w[2] ~= "opens" then game.log("DONE " .. w[2]) end
end
return T
