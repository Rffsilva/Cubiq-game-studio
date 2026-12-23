-- world: none
-- The fighter's own pages: character, Trainer, Armory, Skill book, Skill trees, Skill quests, Weapon Master, Celestial Blacksmith, Gambler, quest log.
return function(UI)
local C = UI.C
local opt = UI.opt
local Go = require("go")
local Rules, Items = require("sheet_rules"), require("gear_items")
local function sheet() return opt("sheet") end
local function me(p) local S = sheet() return S and S.char(p) end
local function at_home(p) local at = Go.place(p) return at == nil or at == "castle" end
local function join(list, by) return table.concat(list, by or "\n") end
local WAY = {up = "up", down = "down", lock = "lock"}
local STAT = {strength = "i_s_stat_str", intelligence = "i_s_stat_int", dexterity = "i_s_stat_dex", spirit = "i_s_stat_spi", carry_weight = "i_l_potion_health", vitality = "i_k_stat_health"}
STAT.carry_weight = "i_m_stop_armory"

-- A piece of gear as a tile; t is a tile of gear.luau.
local function piece(t, on, fn)
    return {icon = UI.gear_icon(t.id), rim = UI.RARITY[t.rarity], on = on, label = t.level > 0 and "+" .. t.level or nil, mark = WAY[t.verdict], tip = t.name .. "\n" .. UI.RARITY_NAME[t.rarity] .. " · tier " .. t.tier .. (t.cut ~= "" and " · " .. t.cut or ""), fn = fn}
end
UI.piece = piece
-- The card of a piece: what it is, or what would change.
local function piece_card(c, whole)
    local lines, rows, chips = {}, {}, {}
    for _, l in c.lines do table.insert(lines, l.text) end
    for _, r in c.rows or {} do table.insert(rows, {r.label, r.old, r.now, r.mood}) end
    for _, r in c.reqs or {} do table.insert(chips, {r.label .. " " .. r.need, r.have >= r.need}) end
    local short = #rows > 0 and not whole
    local text = join(lines, short and " · " or "\n")
    return {icon = UI.gear_icon(c.id), name = c.name .. (c.level > 0 and " +" .. c.level or ""), color = UI.RARITY[c.rarity], sub = c.sub, text = short and UI.cut(text, 205) or nil, long = not short and text or nil,
        rows = short and rows or nil, chips = chips, state = c.state.text ~= "" and c.state.text or nil, bad = c.state.kind == "bad"}
end
UI.piece_card = piece_card

-- ---- character
UI.menu("character", {screen = "person", title = "Character", view = function(p, s)
    local S = sheet()
    local d = S and S.page_character(p)
    if not d then return {title = "Character", tabs = {"Overview"}} end
    local home = at_home(p)
    local side, tiles, groups = {}, {}, {}
    for i, g in d.gear do
        side[i] = {icon = g.empty and "i_o_" .. ({"main_hand", "helm", "gloves", "chest", "pants"})[i] or UI.gear_icon(g.id), rim = g.empty and "#4A3F33" or UI.RARITY[g.rarity], dim = g.empty, label = not g.empty and g.level > 0 and "+" .. g.level or nil,
            name = g.empty and "Empty" or g.name, color = g.empty and C.muted or UI.RARITY[g.rarity], sub = g.empty and g.slot_name or g.slot_name .. " · tier " .. g.tier .. (g.level > 0 and " · +" .. g.level or ""), fn = home and function() UI.open(p, "armory", {slot = g.slot}) end or nil}
    end
    for _, l in d.skills do for _, k in l.list do
        if #tiles < 4 then table.insert(tiles, {icon = UI.skill_icon(k.id), rim = UI.skill_color(k.id), name = k.name, tip = k.name .. "\n" .. (k.slot or "") .. "\n" .. (k.text or ""), fn = home and function() UI.open(p, "skillbook", {id = k.id}) end or function() UI.say(p, k.name .. ": " .. (k.text or "")) end}) end
    end end
    local from, pages = (s.tab or 1) == 1 and 0 or 4, d.groups
    if #pages <= from and from > 0 then from = math.max(0, #pages - 4) end
    for i = 1, 4 do
        local g = pages[from + i]
        if g then
            local rows = {}
            for j, r in g.rows do if j <= 9 then table.insert(rows, {UI.cut(r.label, 25), UI.cut(tostring(r.value), 16)}) end end
            table.insert(groups, {title = g.title, rows = rows})
        end
    end
    if (s.tab or 1) == 2 and #groups < 4 and #(d.check or {}) > 0 then
        local rows = {}
        for j, c in d.check do if j <= 9 then table.insert(rows, {UI.cut(c.label, 25), c.ok and "√" or "look"}) end end
        table.insert(groups, {title = "Ready to go?", rows = rows})
    end
    local tabs = {"Overview", "More"}
    if home then tabs = {"Overview", "More", "Armory", "Skill book", "Looks"} end
    return {title = d.name, crumb = d.class_name .. " · Level " .. d.level, tabs = tabs, side = side, tiles = tiles, groups = groups, fill = function(v, on)
        if not home then return end
        on.tab3, on.tab4, on.tab5 = function() UI.open(p, "armory") end, function() UI.open(p, "skillbook") end, function() UI.open(p, "creator", {edit = true}) end
    end}
end})

-- ---- Trainer
UI.menu("trainer", {screen = "rows", title = "Trainer", open = function(p)
    local S = sheet()
    local c = me(p)
    -- With auto-spend on, points that came since are spent on arrival.
    if c and c.auto_spend and S.free_points(c) > 0 then local line = S.auto_spend(p, true) if line ~= "" then UI.toast(p, line, "good") end end
end, view = function(p)
    local S = sheet()
    local d = S and S.page_trainer(p)
    if not d then return {empty = "The Trainer waits for a fighter."} end
    local rows = {{head = true, icon = "i_m_stop_trainer", title = d.free > 0 and d.free .. " points to spend" or "No points to spend", color = d.free > 0 and C.gold or nil, sub = d.free > 0 and d.per_level .. " for each level. Suggested: what your class asks for." or d.say,
        buttons = d.free > 0 and {{text = "Suggest", fn = function() UI.did(p, S.recommend(p), "Spent as your class asks for.") end}, {text = "Reset", fn = function() UI.did(p, S.respec(p), "Every point is back.") end}}
            or {{text = "Reset", fn = function() UI.did(p, S.respec(p), "Every point is back.") end}}}}
    local SAY = {strength = "Melee weapons and Skills", intelligence = "Magic, Mana and Barrier", dexterity = "Ranged weapons and Stamina", spirit = "Holy Skills and healing", carry_weight = "Heavier armor", vitality = "Health"}
    for _, x in d.stats do
        table.insert(rows, {icon = STAT[x.key] or "i_k_mark_up", title = x.name .. "  " .. x.value, sub = SAY[x.key], bar = {x.value, x.cap, C.gold}, note = x.recommended > 0 and "suggested +" .. x.recommended or nil,
            buttons = d.free > 0 and {{text = "+1", fn = function() UI.did(p, S.spend(p, x.key, 1)) end}, {text = "+" .. math.min(5, d.free), fn = function() UI.did(p, S.spend(p, x.key, math.min(5, d.free))) end}} or nil})
    end
    table.insert(rows, {icon = "i_m_ai", title = "Auto-spend", sub = "New points go where your class asks for.", note = d.auto and "on" or "off", on = d.auto, fn = function() UI.say(p, "Auto-spend is " .. (d.auto and "off." or "on.") .. " " .. S.auto_spend(p, not d.auto)) end})
    return {rows = rows, heading = string.format("Weight %d of %d. %s", d.weight, d.capacity, d.agility)}
end})

-- ---- Armory
UI.menu("armory", {screen = "worn", title = "Armory", open = function(p, a, s)
    s.tab = a and a.slot and (table.find(Rules.SLOTS, a.slot) or 0) + 1 or 1
    local Q = opt("quests")
    if Q and Q.bump then Q.bump(p, "visit_armory", 1) end
end, view = function(p, s)
    local Gear, S = opt("gear"), sheet()
    local slot = Rules.SLOTS[(s.tab or 1) - 1]
    local d = Gear and me(p) and Gear.page_armory(p, {slot = slot, uid = s.sel})
    if not d then return {empty = "The Armory is closed."} end
    local side, tiles = {}, {}
    local worn = me(p).gear
    for i, x in d.slots do
        local it = worn[x.slot]
        local b = it and Items.bake(it)
        side[i] = {icon = b and UI.gear_icon(b) or "i_o_" .. ({"main_hand", "helm", "gloves", "chest", "pants"})[i], dim = not b, rim = b and UI.RARITY[it.rarity] or nil, label = it and it.level > 0 and "+" .. it.level or nil, name = x.name, on = it and d.selected and d.selected.uid == it.uid,
            tip = b and b.display_name or "Empty", fn = function() s.tab, s.page, s.sel = i + 1, 1, it and it.uid or nil end}
    end
    for _, t in d.items do if not t.worn then table.insert(tiles, piece(t, d.selected and d.selected.uid == t.uid, function() s.sel = t.uid s.whole = nil end)) end end
    local card
    local c = d.selected
    if c then
        card = piece_card(c, s.whole)
        card.buttons = {c.worn and {text = "Take off", fn = function() UI.did(p, Gear.unequip(p, c.slot), c.name .. " is in the Armory.") end}
            or {text = "Put on", main = true, off = c.state.kind == "bad" and c.verdict == "lock" and c.state.text or nil, fn = function() UI.did(p, Gear.equip(p, c.uid), "You wear " .. c.name .. ".") end}}
        if not c.worn then
            table.insert(card.buttons, {text = "Sell for " .. UI.num(c.sale), fn = function()
                local worse = {}
                for _, t in d.items do if not t.worn and t.verdict == "down" and t.rarity < 3 then table.insert(worse, t.uid) end end
                UI.ask(p, "Sell", c.name .. " for " .. UI.num(c.sale) .. " gold?", {{"Sell it", main = true}, {"Keep it"}, #worse > 1 and {"Sell all " .. #worse .. " worse"} or nil}, function(n)
                    if n ~= 2 then UI.say(p, "Sold for " .. UI.num(Gear.sell(p, n == 1 and {c.uid} or worse)) .. " gold.") s.sel = nil end
                end)
            end})
            if #(c.rows or {}) > 0 then table.insert(card.buttons, {text = s.whole and "Changes" or "Details", fn = function() s.whole = not s.whole or nil end}) end
        end
        if d.better > 0 then table.insert(card.buttons, {text = "Best gear (" .. d.better .. ")", fn = function() local n = Gear.best(p) s.sel = nil UI.did(p, "", n .. (n == 1 and " better piece" or " better pieces") .. " put on.") end}) end
    end
    local info, sets = {}, {}
    for _, t in d.totals do table.insert(info, t.k .. " " .. t.v) end
    for _, b in d.bonuses do table.insert(sets, b.chip) end
    return {tabs = {"All", "Weapons", "Helms", "Gloves", "Chests", "Pants"}, side = side, side_title = "Worn", tiles = tiles, heading = #tiles .. " pieces, the best first", empty = "Nothing here. Loot of every fight lands in the Armory.", card = card,
        info = join(info, " · ") .. (#sets > 0 and "\n" .. join(sets, " · ") or "")}
end})

-- ---- Skills
local T = require("skillbook_tree")
local SLOTS = {"Special 1", "Special 2", "Special 3", "Super"}
local function in_slot(c, i) if i == 4 then return c.super or nil end return c.specials[i] or nil end
local function where(c, id) for i = 1, 4 do if in_slot(c, i) == id then return i end end return nil end
-- A Skill worn in another slot moves here, and what was here takes its place.
local function put(p, i, id)
    local Book, c = opt("skillbook"), me(p)
    if Book and Book.equip then return Book.equip(p, i == 4 and "super" or i, id) end
    local at = id and where(c, id)
    if at and at < 4 and i < 4 then c.specials[at] = c.specials[i] or false end
    if i == 4 then c.super = id or false else c.specials[i] = id or false end
    sheet().changed(p)
    return ""
end
local function skill_card(p, id)
    local c, a = me(p), T.live(id)
    if not a then return nil end
    local weapon = c.gear.weapon and Items.bake(c.gear.weapon)
    local at, learned = where(c, id), c.skills[id] ~= nil
    local purpose, say = T.purpose(id)
    local rows, chips = {}, {}
    local baked = learned and T.has_tree(id) and T.Bake.bake(a, T.Bake.effective(a, c.trees[id] or {}, T.level(c, id))) or a
    if T.is_super(id) then table.insert(rows, {"Super gauge", math.max(1, a.super_cost or 1) .. " bars"}) elseif (baked.mana_cost or 0) > 0 then table.insert(rows, {"Mana", baked.mana_cost}) end
    table.insert(rows, {"Cast", string.format("%.1f s", (baked.startup or 0) / 60)})
    for _, r in T.numbers(baked) do if #rows < 8 then table.insert(rows, r) end end
    for _, k in Rules.SCHOOLS do local need = T.requirements(id)[k] if need then table.insert(chips, {Rules.NAMES[k] .. " " .. need, c.starter[id] or c.points[k] >= need}) end end
    local why = T.why_not(c, id, weapon)
    return {icon = UI.skill_icon(id), name = T.name(id), color = C.pale, rim = UI.skill_color(id), sub = (at and SLOTS[at] or learned and "Learned" or "Not learned") .. " · " .. purpose .. (learned and " · Level " .. T.level(c, id) or ""),
        text = UI.cut(a.description ~= "" and a.description or say, 205), rows = rows, chips = chips, state = why ~= "" and why or nil, bad = why ~= ""}, why, at, learned
end
local function book_tabs(p) return function(v, on) on.tab1, on.tab2, on.tab3 = function() UI.swap(p, "skillbook") end, function() UI.swap(p, "skill_quests") end, function() UI.swap(p, "weapon_master") end end end
local BOOK_TABS = {"Skills", "Skill quests", "Weapon moves"}
UI.menu("skillbook", {screen = "worn", title = "Skill book", open = function(p, a, s)
    s.id = a and a.id
    s.slot = s.id and me(p) and where(me(p), s.id) or 1
    local Q = opt("quests")
    if Q and Q.bump then Q.bump(p, "visit_book", 1) end
end, view = function(p, s)
    local c = me(p)
    if not c then return {empty = "The book is empty."} end
    local side, tiles, list = {}, {}, {}
    for i = 1, 4 do
        local id = in_slot(c, i)
        side[i] = {icon = id and UI.skill_icon(id) or "i_o_main_hand", dim = not id, rim = id and UI.skill_color(id), name = SLOTS[i], on = s.slot == i, tip = id and T.name(id) or "Empty", fn = function() s.slot, s.id, s.page = i, id or nil, 1 end}
    end
    local weapon = c.gear.weapon and Items.bake(c.gear.weapon)
    for id in c.skills do if T.path(id) and T.is_super(id) == (s.slot == 4) then table.insert(list, id) end end
    table.sort(list, function(a, b) local x, y = T.usable(c, a, weapon), T.usable(c, b, weapon) if x ~= y then return x end return T.name(a) < T.name(b) end)
    local cur = s.id or in_slot(c, s.slot) or list[1]
    for _, id in list do
        local at, fine = where(c, id), T.usable(c, id, weapon)
        table.insert(tiles, {icon = UI.skill_icon(id), rim = UI.skill_color(id), on = id == cur, mark = at and tostring(at == 4 and "S" or at) or not fine and "lock" or T.has_tree(id) and T.points_left(c, id) > 0 and "up" or nil, label = "Lv " .. T.level(c, id), tip = T.name(id) .. "\n" .. (T.purpose(id)), fn = function() s.id = id end})
    end
    local card, why, at, learned
    if cur then card, why, at, learned = skill_card(p, cur) end
    if card then
        card.buttons = {}
        if learned then
            if at == s.slot then table.insert(card.buttons, {text = "Take out", fn = function() UI.did(p, put(p, s.slot, nil)) end})
            else table.insert(card.buttons, {text = "Put in " .. SLOTS[s.slot], main = true, off = why ~= "" and why or nil, fn = function() UI.did(p, put(p, s.slot, cur), T.name(cur) .. " is " .. SLOTS[s.slot] .. ".") end}) end
            if T.has_tree(cur) then local n = T.points_left(c, cur) table.insert(card.buttons, {text = n > 0 and "Skill tree (" .. n .. ")" or "Skill tree", main = n > 0, fn = function() UI.open(p, "tree", {id = cur}) end}) end
        end
    end
    return {tabs = BOOK_TABS, side = side, side_title = "Slots", tiles = tiles, heading = "Learned " .. (s.slot == 4 and "Supers" or "Specials") .. ", " .. #tiles, info = "Skills level up as you use them. Each level is a point for the Skill's tree.", empty = "Nothing learned yet: see the Skill quests.", card = card, fill = book_tabs(p)}
end})
UI.menu("tree", {screen = "tree", title = "Skill tree", view = function(p, s, a)
    local c, id = me(p), a.id
    local live = T.live(id)
    local B, picks = T.Bake, c.trees[id] or {}
    local roots, kids, caps, tiles, links = {}, {}, {}, {}, {}
    for _, n in B.nodes(live) do
        if B.is_capstone(n) then table.insert(caps, n) elseif (n.parent or "") == "" then table.insert(roots, n) else kids[n.parent] = kids[n.parent] or {} table.insert(kids[n.parent], n) end
    end
    -- A node with two hanging from it takes the next chain's lower place for the second.
    local low = {}
    for i, r in roots do for _, k in kids[r.id] or {} do local at = i while low[at] do at += 1 end if at <= 3 then low[at] = k end end end
    local element = require("menu_icons").skill[id]
    local taken, left = B.capstone_taken(live, picks), T.points_left(c, id)
    local open = B.choices(live, picks)
    local cur = s.sel and B.node(live, s.sel) or nil
    if not cur or not cur.id then cur = roots[1] end
    local function node(n, at)
        if not n then return end
        local rank = B.rank_of(picks, n.id)
        local can = left > 0 and table.find(open, n.id) ~= nil
        local icon = n.icon and n.icon ~= "" and (string.sub(n.icon, 1, 7) == "skills/" and element and "i_s_" .. string.sub(n.icon, 8) .. "_" .. element[2] or UI.art(n.icon)) or UI.skill_icon(id)
        tiles[at] = {icon = icon, name = n.name, rim = rank > 0 and C.gold or can and C.up or nil, on = cur.id == n.id, dim = rank == 0 and not can, label = n.ranks > 1 and rank .. " / " .. n.ranks or rank > 0 and "taken" or nil, mark = rank == 0 and B.is_capstone(n) and not taken and #picks < B.capstone_points() and "shut" or nil,
            fn = function() s.sel = n.id end}
    end
    for i = 1, 3 do
        node(roots[i], i) node(low[i], i + 3) node(caps[i], i + 6)
        links[i] = low[i] and B.rank_of(picks, low[i].parent) > 0
    end
    local card
    if cur then
        local rank = B.rank_of(picks, cur.id)
        local style
        for _, x in require("db").json("skill_trees").styles[c.class] or {} do if x.id == cur.style then style = x end end
        card = {icon = tiles[1] and nil, name = cur.name, sub = B.is_capstone(cur) and "Capstone" .. (style and " · " .. style.name or "") or "Rank " .. rank .. " of " .. cur.ranks, long = cur.text .. (style and "\n\n" .. style.name .. ": " .. style.text or "") .. (cur.parent ~= "" and cur.parent and rank == 0 and "\n\nHangs from " .. B.node(live, cur.parent).name .. "." or ""),
            state = rank >= cur.ranks and "Taken" or B.is_capstone(cur) and #picks < B.capstone_points() and "Opens after " .. B.capstone_points() .. " points" or left == 0 and "No points left: this Skill levels by use" or nil,
            buttons = {{text = "Take", main = true, off = rank >= cur.ranks and cur.name .. " is already taken." or nil, fn = function()
                local Book = opt("skillbook")
                local why
                if Book and Book.pick then why = Book.pick(p, id, cur.id) else why = T.pick(c, id, cur.id) if why == "" then sheet().changed(p) end end
                UI.did(p, why, cur.name .. " is taken.")
            end}, {text = "Reset", off = #picks == 0 and "Nothing is taken yet." or nil, fn = function()
                local Book = opt("skillbook")
                if Book and Book.reset then Book.reset(p, id) else T.reset(c, id) sheet().changed(p) end
                UI.say(p, "Every point is back.")
            end}}}
        for i = 1, 9 do if tiles[i] and tiles[i].on then card.icon = tiles[i].icon end end
    end
    local level = T.level(c, id)
    return {title = T.name(id), heading = "Level " .. level .. " · " .. left .. (left == 1 and " point" or " points") .. " to spend. Points left open are spent by the default build.", points = {#picks, B.points_at(level)}, tiles = tiles, links = links, card = card}
end})
UI.menu("skill_quests", {screen = "rows", title = "Skill book", open = function(_, _, s) s.tab = 2 end, view = function(p, s)
    local Book, rows = opt("skillbook"), {}
    local list = Book and Book.quests and Book.quests(p) or {}
    for _, x in list do
        local id = x.id or x.skill
        table.insert(rows, {icon = id and T.path(id) and UI.skill_icon(id) or x.icon and UI.art(x.icon) or "i_s_fist_blunt", title = x.name, sub = x.text, bar = (x.need or 0) > 0 and {x.have or 0, x.need, C.gold} or nil, note = (x.need or 0) > 0 and (x.have or 0) .. " / " .. x.need or nil})
    end
    return {tabs = BOOK_TABS, rows = rows, heading = "Skills are learned by playing.", empty = "Every Skill you can learn now is learned.", fill = book_tabs(p)}
end})

-- ---- Weapon Master
UI.menu("weapon_master", {screen = "cards", title = "Weapon Master", open = function(_, _, s) s.tab = 3 end, view = function(p, s)
    local Gear = opt("gear")
    local d = Gear and me(p) and Gear.page_weapon_master(p) or {empty = "The Weapon Master is away."}
    if d.empty then return {tabs = BOOK_TABS, heading = d.empty, fill = book_tabs(p)} end
    local cards = {}
    for _, m in d.moves do
        for i = 1, 3 do
            local x = m.picks[i]
            table.insert(cards, x and {icon = UI.move_icon(x.id), title = x.name, sub = m.slot .. " · " .. x.job, text = x.sentence .. "\n" .. x.numbers, on = x.current, rim = x.current and C.gold or nil,
                fn = function() UI.did(p, Gear.pick_move(p, m.kind, x.index), x.name .. " is your " .. m.slot .. ".") end} or {title = "", off = "Only one here."})
        end
    end
    return {tabs = BOOK_TABS, heading = d.weapon .. ", " .. d.family .. ". Upper row: the end of the Combo. Lower row: the Unique. " .. (d.shield or ""), cards = cards, fill = book_tabs(p)}
end})

-- ---- Celestial Blacksmith
UI.menu("blacksmith", {screen = "worn", title = "Celestial Blacksmith", open = function(_, _, s) s.extras = {0, 0, 0} end, view = function(p, s)
    local Gear = opt("gear")
    local d = Gear and me(p) and Gear.page_blacksmith(p, s.sel, s.extras)
    if not d then return {empty = "The forge is cold."} end
    local tab, sel = d.tabs[s.tab or 1], d.selected
    local side, tiles, card = {}, {}, nil
    for i, j in d.jewels do
        local can = tab == "Upgrade" and i <= 3 and sel and sel.upgrade.extras
        side[i] = {icon = "i_l_jewel_" .. j.kind, count = j.n > 0 and j.n or nil, dim = j.n == 0, name = UI.words(j.kind), rim = C.epic, mark = i <= 3 and s.extras[i] > 0 and "+" .. s.extras[i] or nil, tip = j.name .. (can and "\nClick: one more in the fire" or ""), fn = function()
            if not can then UI.say(p, j.name .. ": " .. j.n .. " in the pouch.") elseif j.n > s.extras[i] then s.extras[i] += 1 else UI.say(p, "No more of these.", true) end
        end}
    end
    for _, t in d.items do
        local x = piece(t, sel and sel.card.uid == t.uid, function() s.sel, s.extras, s.insured = t.uid, {0, 0, 0}, nil end)
        x.mark = t.worn and "on" or nil
        table.insert(tiles, x)
    end
    if sel then
        card = piece_card(sel.card)
        card.rows, card.long, card.state, card.bad = nil, nil, nil, nil
        if tab == "Upgrade" then
            local u, rows = sel.upgrade, {}
            for _, r in u.rows do if #rows < 7 then table.insert(rows, {r.label, r.old, r.now, r.mood}) end end
            if u.jewel then table.insert(rows, 1, {"Chance", u.chance .. "%"}) end
            card.rows, card.chips = rows, u.jewel and {{UI.words(({[0] = "power", "chance", "chaos"})[u.kind]), u.can == ""}} or nil
            card.text = u.jewel and u.jewel .. " makes it +" .. u.next .. ". " .. u.fail .. (u.extras and "\nMore jewels on the left raise the chance, up to " .. u.max_percent .. "%." or "") or u.can
            card.state, card.bad = u.can ~= "" and u.can or s.insured and "Insured for " .. UI.num(u.insurance) .. " gold" or nil, u.can ~= ""
            local function go()
                local text, result = Gear.upgrade(p, sel.card.uid, s.extras, s.insured)
                s.extras, s.insured = {0, 0, 0}, result ~= "DESTROYED" and s.insured or nil
                if result == "DESTROYED" then s.sel = nil end
                UI.say(p, text, result ~= "UPGRADED" and result ~= "SAVED")
            end
            card.buttons = {{text = u.next and "Upgrade to +" .. u.next or "Upgrade", main = true, off = u.can ~= "" and u.can or nil, fn = function()
                if u.warning ~= "" and not s.insured then UI.ask(p, "Really?", u.jewel .. ", " .. u.chance .. "%. On a failure " .. string.gsub(u.fail, "^Fails: ", "") .. ".", {{"Upgrade"}, {"Wait", main = true}}, function(n) if n == 1 then go() UI.redraw(p) end end) else go() end
            end}}
            if u.insurance > 0 then table.insert(card.buttons, {text = s.insured and "No insurance" or "Insure " .. UI.num(u.insurance), fn = function() s.insured = not s.insured or nil end}) end
            if s.extras[1] + s.extras[2] + s.extras[3] > 0 then table.insert(card.buttons, {text = "Extras back", fn = function() s.extras = {0, 0, 0} end}) end
        elseif tab == "Attributes" then
            local lines = {}
            for _, x in sel.attributes.list do table.insert(lines, x.index .. ". " .. x.text) end
            card.text, card.chips = nil, nil
            card.long = (#lines > 0 and join(lines) or "No attributes yet.") .. "\n\n" .. d.notes.Attributes
            card.state = sel.attributes.add
            card.buttons = {{text = "Add one", main = true, off = not sel.attributes.can_add and "It takes a Jewel of Upgrade and a piece that is not Rare yet." or nil, fn = function() UI.did(p, Gear.add_attribute(p, sel.card.uid), "A new attribute.") end}}
            for _, x in sel.attributes.list do if x.index <= 3 then table.insert(card.buttons, {text = "Shuffle " .. x.index, fn = function() UI.did(p, Gear.shuffle_attribute(p, sel.card.uid, x.index), "The attribute is another one now.") end}) end end
        else
            local r = sel.recut
            card.text, card.chips = nil, nil
            if not r then card.long = "This piece has no cut. Class armor has one: two lines of its own, and a bonus for 2 and for 4 pieces."
            else
                local lines = {}
                for _, c in r.cuts do table.insert(lines, c.name .. ": " .. c.lines) end
                card.long, card.state, card.bad = join(lines, "\n"), r.why ~= "" and r.why or r.free and "Free: the forge has tempered steel" or UI.num(r.gold) .. " gold for another cut", r.why ~= ""
                card.buttons = {}
                for _, c in r.cuts do if not c.current and #card.buttons < 4 then table.insert(card.buttons, {text = UI.cut(c.name, 18), off = r.why ~= "" and r.why or nil, fn = function() UI.did(p, Gear.recut(p, sel.card.uid, c.id, r.free), "Recut: " .. c.name .. ".") end}) end end
            end
        end
    end
    return {tabs = d.tabs, side = side, side_title = "Jewels", tiles = tiles, heading = "What you wear (√) and the Armory", info = tab == "Upgrade" and "A jewel makes a piece stronger. Up to +6 a failure costs little; beyond it can cost the piece." or d.notes[tab], empty = "Nothing to forge.", card = card}
end})

-- ---- Gambler
UI.menu("gambler", {screen = "grid", title = "Gambler", view = function(p, s)
    local Gear, Loot, S = opt("gear"), opt("loot"), sheet()
    local price = Loot and Loot.gamble_price and Loot.gamble_price(p)
    local tiles = {}
    for i, slot in Rules.SLOTS do
        tiles[i] = {icon = "i_o_" .. ({"main_hand", "helm", "gloves", "chest", "pants"})[i], label = Items.SLOT_NAMES[slot], on = s.sel == i, fn = function() s.sel = i s.prize = nil end}
    end
    local card
    if s.prize and Gear then card = piece_card(s.prize) card.state = "It is in your Armory" card.bad = false
    elseif s.sel then card = {icon = tiles[s.sel].icon, name = tiles[s.sel].label, sub = "Never seen before you pay", long = "A piece for this slot, made for your class and your level. It may be common. It may be the best you ever wore."} end
    if card then card.buttons = {{text = price and "Pay " .. UI.num(price) or "Pay", main = true, off = not price and "The Gambler is counting coins." or UI.purse(p) < price and "Not enough gold." or nil, fn = function()
        local prize, why = Loot.gamble(p, Rules.SLOTS[s.sel])
        if not prize then UI.say(p, why or "Nothing for that slot today.", true) return end
        s.prize = Gear.card(p, prize.uid or prize)
        UI.say(p, "It is in your Armory.")
        UI.cue(p, "ui_confirm")
    end}} end
    return {tiles = tiles, heading = "Pick a slot, pay, and see", info = "The Gambler sells pieces unseen.", card = card or {name = "Pick a slot", icon = "i_l_gold_coin"}}
end})

-- ---- the quest log
UI.menu("quests", {screen = "rows", title = "Quest log", live = 2, view = function(p, s)
    local Q = opt("quests")
    local d = Q and me(p) and Q.page(p)
    if not d then return {empty = "The log is empty."} end
    local lists, tabs, rows = d.lists, {}, {}
    -- There is room for seven tabs: the lessons stand below the last one.
    for i, l in lists do if i <= 7 then tabs[i] = l.name == "Gear and Skills" and "Gear, Skills" or l.name end end
    local l = lists[s.tab or 1]
    local all = table.clone(l and l.quests or {})
    if s.tab == 7 and lists[8] then table.move(lists[8].quests, 1, #lists[8].quests, #all + 1, all) end
    for _, x in all do
        table.insert(rows, {icon = x.done and "i_m_brazier_lit" or x.icon and UI.art(x.icon) or "i_m_tutorial", title = x.title or x.name, sub = x.done and "Done" or UI.cut(x.text, 90), dim = x.done or x.open == false, on = x.tracked, bar = not x.done and (x.need or 1) > 1 and {x.have or 0, x.need, C.gold} or nil,
            note = x.done and "√" or (x.need or 1) > 1 and (x.have or 0) .. " / " .. x.need or nil, buttons = not x.done and x.open ~= false and {{text = x.tracked and "Stop" or "Track", fn = function() UI.did(p, Q.track(p, not x.tracked and x.id or nil)) end}} or nil,
            fn = function() UI.say(p, (x.hint or x.text or "") .. (x.reward and x.reward ~= "" and "  Pays " .. x.reward .. "." or "")) end})
    end
    return {tabs = tabs, rows = rows, heading = l and l.blurb or "", empty = "Nothing in this list."}
end})
end
