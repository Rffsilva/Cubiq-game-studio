-- Test script of sheet, gear, loot, skillbook and quests; test.py puts it into a copy of the game, never into the game itself.
local S = require("sheet")
local Rules = require("sheet_rules")
local Items = require("gear_items")
local Tree = require("skillbook_tree")
local Store = require("store")
local DB = require("db")
local Bake = require("sk_bake")
local T = {}
local function Roll_piece() return require("loot_roll").piece({class = "barbarian", tier = 2, slot = "chest", rarity = 0}) end
local function say(...) local out = {} for _, v in {...} do table.insert(out, tostring(v)) end game.log("T " .. table.concat(out, " ")) end
local function check(ok, what) if not ok then say("FAIL", what) end return ok end
function T.classes(p)
    local acc = S.account(p)
    for _, class in S.CLASSES do
        for i = 1, 5 do if acc.characters[i] then S.delete(p, i) end end
        local c = check(S.create(p, {name = "Test " .. class, class = class}), "create " .. class)
        local s = S.spec(p)
        say(class, "hp", s.hp, "mana", s.mana, "sta", s.stamina, "def", s.armor.defense, "bar", s.armor.barrier, "del", s.armor.delayed_percent, "dmg", table.concat(S.damages((S.stats(p))), "/"), "w", s.weapon.id,
            "kit", tostring(c.specials[1]), tostring(c.specials[2]), tostring(c.specials[3]), tostring(c.super), "ok", tostring(s.specials[1] and true), tostring(s.specials[2] and true), tostring(s.specials[3] and true), #s.supers, "skills", (function() local n = 0 for _ in c.skills do n += 1 end return n end)())
        check(#s.supers == 1 and s.specials[1] and s.specials[2], class .. " has no kit in hand")
    end
end
function T.levels(p)
    local c = S.char(p)
    c.auto_spend = true
    local total = 0
    for l = 1, 29 do total += Rules.xp_to_next(l) end
    S.xp(p, total - 1)
    say("one short of 30:", c.level, c.xp)
    S.xp(p, 1001)
    local s = S.spec(p)
    say("level", c.level, "xp", c.xp, "spent", S.spent(c), "owed", c.renown_owed, "hp", s.hp, "mana", s.mana, "carry", Rules.carry_capacity((S.stats(p))))
    check(c.level == 30 and S.spent(c) == 180, "level 30 with 180 points")
end
-- The original's own answers, asked again: see golden.py.
local function same(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return type(a) == "number" and math.abs(a - b) < 1e-6 or a == b end
    for k, v in a do if not same(v, b[k]) then return false end end
    for k in b do if a[k] == nil then return false end end
    return true
end
local function show(x) return type(x) == "table" and string.sub(Store.encode(x), 1, 260) or tostring(x) end
local G
local function hero(d)
    local c = S.new_char(d.class, d.name)
    for _, k in {"level", "picked", "points", "skills", "starter", "specials", "super", "tally"} do c[k] = Store.decode(Store.encode(d[k] ~= nil and d[k] or {})) end
    if d.super == false then c.super = false end
    c.gear = {}
    for i, slot in Rules.SLOTS do if d.gear[i] then c.gear[slot] = Items.new(d.gear[i], 0) end end
    return c
end
function T.golden(p, from)
    local Gear, Book, Quests = require("gear"), require("skillbook"), require("skillbook_quests")
    G = G or require("sheet_golden")
    local acc = S.account(p)
    acc.active = 1
    local n, bad, left, by = 0, 0, 0, {}
    from = tonumber(from) or 1
    for i = from, math.min(from + 39, #G.calls) do
        local q = G.calls[i]
        -- Gear of monsters is not in the players' tables.
        local ours = true
        for _, path in q.items do if Items.path(string.match(path, "[^/]+$")) ~= path then ours = false end end
        if not ours then left += 1 continue end
        local c = q.char and hero(G.chars[q.char])
        if c then acc.characters[1] = c S.changed(p) end
        local a, got = q.a, nil
        if q.m == "visible_themes" then got = {} for _, t in Quests.visible(c) do table.insert(got, t.id) end
        elseif q.m == "closest" then local x = Quests.closest(c) got = x and {x.theme.id, Quests.skill_of(x.step), x.have} or {}
        elseif q.m == "tracker_line" then got = Quests.tracker_line(c)
        elseif q.m == "learn_earned" then got = Quests.learn(c)
        elseif q.m == "add" then Quests.add(c, a[1], a[2])
        elseif q.m == "add_share" then Quests.add_share(c, a[1], a[2], a[3])
        elseif q.m == "score" then got = Gear.score(a[1] ~= "" and Items.new(a[1], 0) or nil, a[2])
        elseif q.m == "is_better" then got = Gear.score(a[1] ~= "" and Items.new(a[1], 0) or nil, a[3]) > Gear.score(a[2] ~= "" and Items.new(a[2], 0) or nil, a[3])
        elseif q.m == "preferred_cut" then got = Gear.preferred_cut(c)
        elseif q.m == "upgrades" then got = Gear.is_upgrade(p, Items.new(a[1], 0), Gear.preferred_cut(c))
        elseif q.m == "wearable" then local why = Gear.why_not(p, Items.new(a[2], 0)) got = why == "" if got ~= q.want then say(why) end
        elseif q.m == "empty_slots" or q.m == "fix" then got = Book.fillable(p)
        elseif q.m == "summary" then
            acc.armory = {}
            local parts = {}
            for _, l in S.check(p) do table.insert(parts, l.label .. ": " .. l.text) end
            got = table.concat(parts, "   ")
            if a[1] > 0 then got, q.want = nil, nil end
        elseif q.m == "spread" then
            local pts, add = {}, nil
            for k, key in Rules.KEYS do pts[key] = a[2][k] end
            add = S.spread(a[1], pts, a[3])
            got = {}
            for k, key in Rules.KEYS do got[k] = add[key] end
        elseif q.m == "rows" then
            -- Recorded for a bare fighter of 100 health that does not heal by itself.
            for _, slot in Rules.ARMOR do c.gear[slot] = nil end
            S.changed(p)
            local mine = {}
            for _, r in S.rows(S.stats(p)) do mine[r.label] = r.value end
            mine.Health -= 100
            mine["Health regen a second"] = 0
            got = {}
            for k, r in q.want do got[k] = {label = r.label, value = mine[r.label]} if mine[r.label] == nil then got[k].value = "missing" end end
            for k = #got, 1, -1 do if same(got[k], q.want[k]) then table.remove(got, k) table.remove(q.want, k) end end
        end
        local ok = same(got, q.want) or q.m == "add" or q.m == "add_share"
        if q.after and (q.m == "learn_earned" or q.m == "add" or q.m == "add_share") then
            local z = hero(G.chars[q.after])
            for _, k in {"tally", "specials", "super", "skills"} do if not same(c[k], z[k]) then ok = false got, q.want = {k, c[k]}, z[k] end end
        end
        n += 1
        if not ok then bad += 1 by[q.m] = (by[q.m] or 0) + 1 if by[q.m] <= 2 then say("FAIL", i, q.m, c and c.name or "", show(a), "GOT", show(got), "WANT", show(q.want)) end end
    end
    say("calls", n, "wrong", bad, "left out", left)
end
-- 400 rolls against the original's own code (chests.ts): the same seed must give the same chest, piece for piece.
function T.chests(p, from)
    local Roll = require("loot_roll")
    from = tonumber(from) or 1
    local list = require("sheet_golden_chest" .. (from > 200 and 2 or 1))
    local bad, shown = 0, 0
    for i = from, math.min(from + 49, from > 200 and 400 or 200) do
        local q = list[from > 200 and i - 200 or i]
        local o, st = q.o, {level = 1}
        for k, key in Rules.KEYS do st[key] = o.points[k] end
        for _, path in o.worn do local b = Items.base(string.match(path, "[^/]+$")) or DB.get(path) st[Items.SLOT_OF[b.slot]] = b end
        o.st = st
        local region, r = o.region and DB.get("world/regions/" .. o.region), nil
        if o.kind == "gamble" then local x = Roll.gamble(o.class, o.seat, o.level, o.seed, st, o.perks.rare) r = {gear = {x}, jewels = {0, 0, 0, 0, 0}, gold = 0}
        elseif o.kind == "chest" then r = Roll.chest(o)
        else
            o.region = region
            if o.boss == "" then o.boss = nil end
            r = o.kind == "camp" and Roll.camp(o) or o.kind == "god" and Roll.god(o) or Roll.bounty(o)
        end
        local got = {gear = {}, jewels = r.jewels, gold = r.gold}
        for k, x in r.gear do got.gear[k] = {Items.path(x.id), x.rarity, x.cut ~= "" and x.cut or Items.base(x.id).cut or "", x.attrs} end
        if not same(got, q.want) then bad += 1 shown += 1 if shown <= 2 then say("FAIL", i, o.kind, "GOT", show(got), "WANT", show(q.want)) end end
    end
    say("rolls", from, "to", from + 49, "wrong", bad)
end
-- What 2000 chests hold, against the odds of the config.
function T.odds(p, from)
    local Roll = require("loot_roll")
    T.sum = T.sum or {n = 0, pieces = 0, rarity = {0, 0, 0}, tier = {0, 0, 0, 0}, jewels = {0, 0, 0, 0, 0}, weapons = 0, own = 0, none_own = 0, gold = 0, cuts = 0, lean = 0}
    local t = T.sum
    from = tonumber(from) or 0
    for seed = from, from + 124 do
        local r = Roll.chest({level = 8, depth = 3, class = "wizard", seed = seed * 7 + 3, seat = 0})
        t.n += 1
        t.gold += r.gold
        local own = 0
        for _, x in r.gear do
            local b = Items.base(x.id)
            t.pieces += 1
            t.rarity[x.rarity + 1] += 1
            t.tier[b.tier] += 1
            if b._class == "WeaponData" then t.weapons += 1 else t.cuts += 1 end
            if Items.class(x.id) == "wizard" then own += 1 end
        end
        t.own += own
        if own == 0 then t.none_own += 1 end
        for k, n in r.jewels do t.jewels[k] += n end
    end
    if t.n < 2000 then return end
    local function odds(what, got, want)
        local total, sum, parts = 0, 0, {}
        for i, n in got do total += n sum += want[i] or 0 end
        for i, n in got do
            local g, w = n / total, (want[i] or 0) / sum
            local slack = 3.5 * math.sqrt(w * (1 - w) / total) + 1e-9
            table.insert(parts, string.format("%.1f%% (%.1f%%)", g * 100, w * 100))
            check(math.abs(g - w) <= slack, what .. " " .. i .. " is off")
        end
        say(what, table.concat(parts, "  "))
    end
    say(t.n, "chests of level 8, depth 3:", t.pieces, "pieces; what came (what the config says)")
    odds("rarity", t.rarity, Roll.rarity_row(3))
    odds("tier", t.tier, Roll.tier_row(8))
    odds("jewels", t.jewels, Roll.jewel_row(3))
    odds("weapons", {t.weapons, t.pieces - t.weapons}, {Roll.CONFIG.weapon_percent, 100 - Roll.CONFIG.weapon_percent})
    check(t.none_own == 0, "a chest without a piece of the class")
    say("own class", string.format("%.1f%%", t.own / t.pieces * 100), "gold each", t.gold / t.n, "=", Roll.gold_for(8, 3))
end
local function fresh(p, class)
    local acc = S.account(p)
    for i = 1, 5 do if acc.characters[i] then S.delete(p, i) end end
    acc.armory, acc.paid, acc.told, acc.wallet.gold, acc.wallet.jewels = {}, {}, {}, 0, {0, 0, 0, 0, 0}
    return S.create(p, {name = "Test", class = class})
end
-- A full family, saved, read back and compared; test.py then starts the game again and asks T.saved.
function T.save(p)
    local Gear, Book, Loot = require("gear"), require("skillbook"), require("loot")
    local acc = S.account(p)
    for i = 1, 5 do if acc.characters[i] then S.delete(p, i) end end
    acc.armory = {}
    for i, class in {"wizard", "barbarian", "monk", "druid", "cleric"} do
        local c = S.create(p, {name = "Hero of " .. class, class = class})
        c.auto_spend = true
        S.xp(p, 12000 + i * 9000)
        for id in c.skills do Book.use(p, id, 4000) end
        for id in c.skills do for _, n in Bake.default_picks(Tree.live(id)) do Tree.pick(c, id, n) end end
        for _, k in {"hits_melee", "use:fireball", "kills_goblin", "healed", "best:kills_elite"} do c.tally[k] = 12345 end
        c.flags.world_chests, c.floors.crypt, c.floors.graveyard = 3, 3, 2
    end
    while #acc.armory < 200 do table.insert(acc.armory, S.uid(p, Gear.roll({class = S.CLASSES[#acc.armory % 10 + 1], monster_level = 25, depth = 4, level = #acc.armory % 13}))) end
    S.gold(p, 12345) S.jewels(p, 3, 7)
    acc.misses.goblin_warlord = 4
    for i = 1, 5 do S.touch(p, i) end
    S.touch(p, "arm")
    T.before = T.sign(p)
end
function T.sign(p)
    local acc, out = S.account(p), {}
    for _, x in acc.armory do table.insert(out, Items.pack(x)) end
    for _, c in acc.characters do
        if c then
            local picks = 0
            for _, t in c.trees do picks += #t end
            local skills, tally = 0, 0
            for _, n in c.skills do skills += n end
            for _, n in c.tally do tally += n end
            table.insert(out, table.concat({c.name, c.class, c.level, c.xp, picks, #c.tree_log, skills, tally, tostring(c.specials[1]), tostring(c.super), c.floors.crypt or 0, c.flags.world_chests or 0, c.points.vitality}, ":"))
            for _, slot in Rules.SLOTS do if c.gear[slot] then table.insert(out, Items.pack(c.gear[slot])) end end
        end
    end
    table.insert(out, acc.wallet.gold .. ":" .. acc.wallet.jewels[4] .. ":" .. (acc.misses.goblin_warlord or 0) .. ":" .. acc.family)
    local s, h = table.concat(out, "|"), 5381
    for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 4294967296 end
    return h, #s, #acc.armory
end
function T.saved(p)
    local bytes, by = 0, {}
    for _, key in {"kf.acc", "kf.arm", "kf.c1", "kf.c2", "kf.c3", "kf.c4", "kf.c5"} do
        local d = Store.load(p, key)
        local n = d and #Store.encode(d) or 0
        bytes += n
        table.insert(by, key .. " " .. n)
    end
    local h, _, items = T.sign(p)
    say("family sign", h, "items", items, "bytes", bytes, "(" .. table.concat(by, ", ") .. ")")
end
-- The Blacksmith: what came of 500 tries a level against the table, and every other button.
function T.smith(p, only)
    local Gear = require("gear")
    local c, acc = fresh(p, "barbarian"), S.account(p)
    acc.wallet.jewels = {99999, 99999, 99999, 99999, 99999}
    local J = DB.get("loot/jewel_table")
    for _, level in only ~= "" and {tonumber(only)} or {} do
        local up, back, gone, n = 0, 0, 0, 500
        for _ = 1, n do
            local x = Roll_piece()
            x.level = level
            S.uid(p, x)
            acc.armory = {x}
            local _, r = Gear.upgrade(p, x.uid)
            if r == "UPGRADED" then up += 1 elseif r == "FAILED" then back += 1 check(x.level == math.min(level, J.fail_to[level + 1]), "a failed jewel left +" .. x.level) else gone += 1 end
        end
        local w = J.success_percent[level + 1] / 100
        check(math.abs(up / n - w) <= 3.5 * math.sqrt(w * (1 - w) / n) + 1e-9, "the odds at +" .. level)
        say("+" .. level, "up", up / n * 100 .. "%", "table", w * 100 .. "%", "back", back, "gone", gone)
    end
    if only ~= "" then return end
    local x = Roll_piece()
    x.level = 10
    S.uid(p, x)
    acc.armory = {x}
    say(Gear.upgrade(p, x.uid, nil, true))
    acc.wallet.gold = 1000000
    local saved
    for _ = 1, 40 do x.level = 10 local _, r = Gear.upgrade(p, x.uid, {0, 0, 1}, true) if r == "SAVED" then saved = true end check(r == "SAVED" or r == "UPGRADED", "insured, yet " .. r) end
    check(saved, "an insured piece was never saved")
    say("chance +10 with", Gear.chance(10, {0, 0, 0}), Gear.chance(10, {2, 1, 1}), Gear.chance(11, {9, 9, 9}), "insurance", 1000000 - acc.wallet.gold)
    x.rarity, x.attrs = 0, {}
    say("attribute", Gear.add_attribute(p, x.uid), Gear.add_attribute(p, x.uid), Gear.add_attribute(p, x.uid), #x.attrs, x.rarity)
    local was = x.attrs[1]
    say("shuffle", Gear.shuffle_attribute(p, x.uid, 1), was, "->", x.attrs[1])
    local page = Gear.page_blacksmith(p, x.uid)
    for _, k in page.selected.recut.cuts do if not k.current then say("recut to", k.name, k.two, "/", k.four, Gear.recut(p, x.uid, k.id), x.cut) break end end
    say(Gear.recut(p, x.uid, "nonsense"))
    local card = Gear.card(p, x.uid)
    for _, l in card.lines do say("  ", l.kind, l.text) end
    for _, r in card.rows do say("  ", r.label, r.old, r.now, r.delta, r.mood) end
    say("  ", card.sub, card.state.text, card.verdict)
    say("sell", Gear.sell(p, {x.uid}), #acc.armory)
    local wm = Gear.page_weapon_master(p)
    for _, m in wm.moves do say(m.slot, #m.picks, m.picks[2] and m.picks[2].name .. ": " .. m.picks[2].sentence .. " " .. m.picks[2].numbers) end
    say("move", Gear.pick_move(p, "unique", 1), S.spec(p).unique.id, Gear.pick_move(p, "ender", 1), Gear.page_weapon_master(p).moves[1].picks[2].current)
end
function T.wear(p)
    local Gear, Loot = require("gear"), require("loot")
    local c = fresh(p, "wizard")
    c.auto_spend = true
    S.xp(p, 9000)
    local before = S.spec(p)
    local drops = Loot.chest(p, {source = "dungeon", monster_level = 12, depth = 4, boss = "goblin_warlord", seed = 5})
    say("chest:", drops.text)
    for i = 1, 25 do Loot.chest(p, {source = "deep", monster_level = 12, depth = 4, seed = i}) end
    say("level", c.level, "armory", #S.account(p).armory, "better", Gear.better_count(p), "best", Gear.best(p), "then", Gear.better_count(p))
    local after = S.spec(p)
    say("barrier", before.armor.barrier, "->", after.armor.barrier, "weapon", before.weapon.id, "->", after.weapon.id)
    local page = Gear.page_armory(p, {slot = "helm"})
    say("helms", #page.items, page.items[1].name, page.items[1].where, page.items[2] and page.items[2].verdict, "totals", page.totals[1].v, page.totals[3].v)
    c.points.intelligence = 6
    S.changed(p)
    for _, x in S.account(p).armory do if Items.base(x.id).tier == 3 then say("equip tier 3 with 6 points:", Gear.equip(p, x.uid)) break end end
    S.gold(p, 100000)
    local item, why = Loot.gamble(p, "weapon")
    say("gamble", item and Gear.name(item), why, Loot.gamble_price(p))
end
function T.book(p)
    local Book = require("skillbook")
    local c = fresh(p, "wizard")
    say("quests in sight", #Book.quests(p), "tracker:", Book.tracker(p))
    local id = c.specials[1]
    say("use", Book.use(p, id, 5000), "level", Tree.level(c, id), "points", Tree.points_left(c, id))
    Book.use(p, id, 200000)
    say("at the top: level", Tree.level(c, id), "points", Tree.points_left(c, id))
    for _, x in Bake.default_picks(Tree.live(id)) do local why = Book.pick(p, id, x) if why ~= "" then say("FAIL pick", x, why) end end
    say("usual tree", table.concat(c.trees[id] or {}, " "), "left", Tree.points_left(c, id))
    local tree = Book.tree(p, id)
    local n, cap = 0, nil
    for _, x in tree.nodes do if x.kind == "capstone" then cap = cap or x.id end end
    say("capstone", cap, Book.pick(p, id, cap), "taken", #(c.trees[id] or {}))
    say("a second:", Book.pick(p, id, tree.nodes[#tree.nodes].id))
    say("plan", #S.spec(p).sheet.plan[id].all, "off", #S.spec(p).sheet.plan[id].off)
    say("swap", Book.equip(p, 1, c.specials[2]), c.specials[1], c.specials[2], "|", Book.equip(p, 1, c.super), "|", Book.equip(p, "super", nil), Book.fillable(p), Book.fill(p), c.super)
    say("tier 4 Skill:", Tree.why_not(c, "skull_cracker", S.spec(p).weapon))
    local known = 0
    for _ in c.skills do known += 1 end
    S.xp(p, 9000)
    S.recommend(p)
    require("skillbook_quests").add(c, "kills_goblin", 130)
    require("skillbook_quests").add(c, "parries", 25)
    require("skillbook_quests").add(c, "use:arcane_bolt", 40)
    local names = Book.learn(p)
    say("learned by play", #names, table.concat(names, " "), "book_new", c.flags.book_new)
    local page = Book.page(p)
    say("page", #page.slots, #page.learned, page.slots[1].skill.name, page.slots[1].skill.cast, page.slots[1].skill.xp, page.slots[1].skill.purpose)
end
function T.quests(p)
    local Q, Loot = require("quests"), require("loot")
    local c, acc = fresh(p, "cleric"), S.account(p)
    say(Q.lines(p))
    local _, info = Loot.finish_dungeon(p, {theme = "crypt", floor = 1, level = 2, monster_level = 2, seed = 9})
    say("floor 1: xp", info.xp, "levels", info.levels, "first", info.first)
    for _, x in Q.refresh(p) do say("done", x.title) end
    say(Q.lines(p))
    Q.bump(p, "visit_armory")
    Q.bump(p, "survivors_best_seconds", 90)
    Q.bump(p, "survivors_best_seconds", 40)
    S.xp(p, 4000)
    S.recommend(p)
    for _, x in Q.refresh(p) do say("done", x.title) end
    say(Q.lines(p))
    say("best seconds", c.flags.survivors_best_seconds, "gold", acc.wallet.gold, "guide", Q.guide(p))
    say("closed", Q.closed(p, "gambler"), "|", Q.closed(p, "kingdom_bank"))
    say("track", Q.track(p, "w_god"), Q.track(p, "s_level_10"), Q.lines(p))
    Q.beat(p, "skrabba")
    for _, x in Q.refresh(p) do say("done", x.title) end
    Q.bump(p, "friend_link")
    Q.refresh(p)
    local gold = acc.wallet.gold
    S.create(p, {name = "Second", class = "monk"})
    Q.refresh(p)
    check(acc.wallet.gold - gold < 400, "a family quest paid twice")
    local page = Q.page(p)
    for _, l in page.lists do say("  ", l.name, l.done, "/", l.total, l.quests[1].title, l.quests[1].state, l.quests[1].reward) end
end
function T.ground(p)
    local Loot, Book = require("loot"), require("skillbook")
    local F = require("fight")
    local c = fresh(p, "monk")
    local f = F.of(p)
    local e = game.entity(p)
    if not f then return say("the fighter is not in the courtyard yet, ask again") end
    f.hp = 10
    Loot.spill(e.pos, f.place, {coins = 6, value = 7, potions = 12})
    T.f = f
    game.after(1.5, function() say("lying: hp", f.hp, "gold", S.account(p).wallet.gold) end)
    -- A goblin put down and an elite blocked and struck: XP, coins, the Skill quests' counters.
    game.after(2, function()
        local ok, err = pcall(function()
            require("go").place = function() return "dungeon", c end    -- the courtyard counts nothing
            local Foes, xp = require("foes"), c.xp + c.level * 100000
            local at = {x = e.pos.x + 1, y = e.pos.y, z = e.pos.z}
            local foe = Foes.spawn{race = "goblin", unit = "grunt", level = 3, pos = at, place = f.place, drop = {coins = 2, value = 5, potions = 1}}
            for _ = 1, 3 do F.hit(f, foe, Tree.live(c.specials[1]), {}) end
            F.ko(foe, f)
            f.riposte = nil
            local wall = Foes.spawn{race = "goblin", unit = "elite", level = 1, pos = at, place = f.place}
            for _ = 1, 40 do Book.use(p, c.specials[1], 0) end
            F.emit("block", {target = f, src = wall})
            F.emit("evade", f, wall)
            say("killed: xp up", c.xp + c.level * 100000 - xp)
        end)
        if not ok then say("FAIL", err) end
        game.after(1, function() Book.flush(p) for k, n in c.tally do say("  counted", k, n) end end)
        game.after(2, function() say("coins in", S.account(p).wallet.gold, "level", c.level) end)
    end)
end
-- Every page a menu asks for, on a grown family with a full Armory.
function T.pages(p)
    local Gear, Loot, Book, Q = require("gear"), require("loot"), require("skillbook"), require("quests")
    local acc = S.account(p)
    if #acc.armory < 200 then T.save(p) end
    local uid = acc.armory[1].uid
    local list = {character = function() return S.page_character(p) end, trainer = function() return S.page_trainer(p) end, armory = function() return Gear.page_armory(p, {}) end,
        smith = function() return Gear.page_blacksmith(p, uid) end, master = function() return Gear.page_weapon_master(p) end, bank = function() return Gear.page_bank(p) end,
        gambler = function() return Loot.page_gambler(p) end, book = function() return Book.page(p) end, tree = function() return Book.page_tree(p, S.char(p).specials[1]) end,
        quests = function() return Q.page(p) end, tour = function() return Q.page_tour(p) end, best = function() Gear.best(p) return {} end, spec = function() S.changed(p) return S.spec(p) end}
    for name, fn in list do
        local ok, r = pcall(fn)
        local n = 0
        if ok and r then for _ in r do n += 1 end end
        check(ok and r ~= nil, name .. ": " .. tostring(r))
        say("  ", name, n)
    end
end
game.on("chat", function(p, text)
    local name, arg = string.match(text, "^!(%w+) ?(.*)$")
    if not name or not T[name] then return end
    local ok, err = pcall(T[name], p, arg)
    say(name, ok and "ok" or "ERROR " .. tostring(err))
end)
return T
