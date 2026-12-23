-- world: none
-- What everybody shares: the throne, the builders, the estate, the Great Tree, the roll, this week, the map table, the Kingdom Bank, the deeds board, the Marshal's army.
return function(UI)
local C = UI.C
local opt = UI.opt
local Go = require("go")
local GOODS = {"food", "timber", "stone"}
local TABS = {"Throne", "Builders", "Estate", "Great Tree", "Roll", "This week", "Map"}
local PAGES = {"throne", "buildings", "estate", "great_tree", "roll", "week", "map"}
local function realm() return opt("realm") end
local function shut() return {title = "The Kingdom", empty = "The great hall is closed."} end
local function tabbed(p, d, extra)
    d.tabs, d.fill = TABS, function(v, on)
        for i, name in PAGES do on["tab" .. i] = function() if UI.name(p) ~= name then UI.swap(p, name) end end end
        if extra then extra(v, on) end
    end
    return d
end
local function tab(i) return function(_, _, s) s.tab = i end end
-- What a page's function did: it told the player itself, so only the sound and the reason stay.
local function done(p, ok, why) UI.did(p, ok and "" or type(why) == "string" and why or ok ~= true and type(ok) == "string" and ok or "That can't be done now.") end
local function stock(g) return string.format("Food %s · Timber %s · Stone %s", UI.num(g.food and g.food.have), UI.num(g.timber and g.timber.have), UI.num(g.stone and g.stone.have)) end
local function goods_of(d) local out = {} for _, g in d.goods or {} do out[g.id] = g end return out end
local function cost_rows(d, cost, seconds)
    local have, rows = goods_of(d), {}
    if (cost.gold or 0) > 0 then table.insert(rows, {"Gold of the treasury", UI.short(d.gold), UI.num(cost.gold), d.gold >= cost.gold and 1 or -1}) end
    for _, g in GOODS do if (cost[g] or 0) > 0 then table.insert(rows, {UI.words(g), UI.num(have[g] and have[g].have), UI.num(cost[g]), (have[g] and have[g].have or 0) >= cost[g] and 1 or -1}) end end
    if seconds then table.insert(rows, {"Time", UI.time(seconds)}) end
    return rows
end

-- ---- the treasury, at the throne and at the Kingdom Bank
local LEDGER = {gift = "i_l_gold_coin", spend = "i_c_keep", work = "i_c_farm", order = "i_c_keep"}
local function treasury_rows(p, d)
    local R, rows = realm(), {}
    table.insert(rows, {icon = "i_m_kingdom", title = "Kingdom level " .. d.level, sub = "Renown from fights, work and gifts raises it.", bar = {d.into, d.need, C.gold}, note = UI.short(d.into) .. " / " .. UI.short(d.need)})
    table.insert(rows, {icon = "i_l_gold_coin", title = "Treasury: " .. UI.num(d.gold) .. " gold", sub = "You carry " .. UI.num(d.purse) .. ".", buttons = {{text = "Give", fn = function()
        local list = {}
        for i, n in d.gifts do if i <= 3 then table.insert(list, {UI.num(n), off = d.purse < n and "You don't have that much gold." or nil, main = i == 1}) end end
        table.insert(list, {"Keep it"})
        UI.ask(p, "A gift to the treasury", "Gold pays for buildings, soldiers and upgrades. It also earns Renown.", list, function(i) if d.gifts[i] and i < #list then done(p, R.give(p, d.gifts[i])) end end)
    end}}})
    if d.reward then
        table.insert(rows, {icon = "i_l_jewel_power", title = "A reward for Kingdom level " .. d.reward.level, sub = "Pick one jewel.", on = true, buttons = {{text = "Pick", fn = function()
            local names, list = {[0] = "Jewel of Power", "Jewel of Chance", "Jewel of Chaos", "Jewel of Upgrade", "Jewel of Shuffle"}, {}
            for i, k in d.reward.jewels do if i <= 4 then table.insert(list, {names[k] or tostring(k), main = i == 1}) end end
            UI.ask(p, "Kingdom level " .. d.reward.level, "Pick your jewel.", list, function(i) done(p, R.claim(p, d.reward.jewels[i])) end)
        end}}})
    end
    for _, g in d.goods do table.insert(rows, {icon = "i_c_" .. g.id, title = g.name .. "  " .. UI.num(g.have), sub = "+" .. UI.num(g.hour) .. " an hour", bar = {g.have, g.room, C.dark}, note = "room " .. UI.short(g.room)}) end
    for _, l in d.ledger do table.insert(rows, {icon = LEDGER[l.kind] or "i_l_gold_coin", title = l.text, sub = l.ago, note = (l.amount > 0 and "+" or "") .. UI.num(l.amount) .. (l.unit == "Renown" and " Renown" or ""), dim = true}) end
    return rows
end
UI.menu("throne", {screen = "rows", title = "The throne", live = 2, open = function(p, _, s) s.tab = 1 local Q = opt("quests") if Q and Q.bump then Q.bump(p, "visit_throne", 1) end end, view = function(p)
    local R = realm()
    if not R then return shut() end
    return tabbed(p, {rows = treasury_rows(p, R.page_treasury(p)), heading = "Everybody on this server builds one Kingdom."})
end})
local BANK = {"Treasury", "Take gear", "Store gear"}
local function bank_tabs(p) return function(_, on) on.tab1 = function() UI.swap(p, "bank") end for i = 2, 3 do on["tab" .. i] = function() UI.swap(p, "bank_gear", {tab = i}) end end end end
UI.menu("bank", {screen = "rows", title = "Kingdom Bank", live = 2, view = function(p)
    local R = realm()
    if not R then return shut() end
    return {tabs = BANK, rows = treasury_rows(p, R.page_treasury(p)), heading = "The Kingdom's purse, and a shelf of gear for all.", fill = bank_tabs(p)}
end})
UI.menu("bank_gear", {screen = "grid", title = "Kingdom Bank", open = function(_, a, s) s.tab = a and a.tab or 2 end, view = function(p, s)
    local Gear, R = opt("gear"), realm()
    if not (Gear and R) then return shut() end
    local d, tiles, card = Gear.page_bank(p), {}, nil
    local take = s.tab == 2
    local list = take and d.bank or d.armory
    local cur
    for _, t in list do if t.uid == s.sel then cur = t end end
    cur = cur or list[1]
    for _, t in list do table.insert(tiles, UI.piece(t, cur == t, function() s.sel = t.uid end)) end
    if cur then
        local items = require("gear_items")
        local item = take and items.unpack(R.bank()[cur.index].piece) or cur.uid
        local c = Gear.card(p, item)
        card = c and UI.piece_card(c)
        if card then
            if take then card.sub = card.sub .. " · from " .. (cur.stored_by or "a friend") end
            card.buttons = {take and {text = "Take it", main = true, fn = function() if UI.did(p, Gear.bank_take(p, cur.index), cur.name .. " is in your Armory.") then s.sel = nil end end}
                or {text = "Store it", main = true, off = #d.bank >= d.capacity and "The Kingdom Bank is full." or nil, fn = function() if UI.did(p, Gear.bank_put(p, cur.uid), cur.name .. " lies on the shelf for everybody.") then s.sel = nil end end}}
        end
    end
    return {tabs = BANK, tiles = tiles, card = card, heading = string.format("The shelf holds %d of %d pieces.", #d.bank, d.capacity), info = "Whatever lies here, every member may take.", empty = take and "The shelf is empty." or "Your Armory is empty.", fill = bank_tabs(p)}
end})

-- ---- the builders' table
UI.menu("buildings", {screen = "worn", title = "The builders' table", live = 1, open = function(_, a, s) s.tab, s.sel = 2, a and a.id end, view = function(p, s)
    local R = realm()
    if not R then return shut() end
    local d = R.page_castle(p)
    local side, tiles, cur = {}, {}, nil
    for i, o in d.queue do
        if i <= 5 then side[i] = {icon = "i_c_" .. o.id, rim = o.running and C.gold or nil, dim = not o.running, name = o.running and math.floor(o.share * 100) .. "%" or "waits", label = "to " .. o.level, tip = o.name .. " " .. o.level .. "\n" .. o.text, fn = function()
            UI.ask(p, o.name .. " " .. o.level, o.running and "Ready in " .. o.text .. "." or "It waits for a crew.", {{"Go on", main = true}, {"Call it off", off = not d.admin and "Only the Kingdom's admin may do that." or nil}}, function(n) if n == 2 then done(p, R.cancel(p, o.index)) end end)
        end} end
    end
    s.sel = s.sel or d.advice and d.advice.id ~= "" and d.advice.id or "keep"
    for _, b in d.buildings do
        if b.id == s.sel then cur = b end
        table.insert(tiles, {icon = "i_c_" .. b.id, label = b.level .. (b.queued > 0 and " +" .. b.queued or ""), rim = b.problem == "" and C.up or b.max and C.gold or nil, on = b.id == s.sel, tip = b.name .. " " .. b.level .. "\n" .. b.gives, fn = function() s.sel = b.id end})
    end
    cur = cur or d.buildings[1]
    local card = {icon = "i_c_" .. cur.id, name = cur.name, sub = "Level " .. cur.level .. (cur.max and ", its highest" or ""), text = cur.gives .. (cur.max and "" or "\nAt " .. cur.next .. ": " .. cur.next_gives), rows = not cur.max and cost_rows(d, cur.cost, cur.seconds) or nil, state = cur.problem ~= "" and cur.problem or nil, bad = not cur.max,
        buttons = {{text = cur.max and "Finished" or "Build level " .. cur.next, main = true, off = cur.problem ~= "" and cur.problem or nil, fn = function() done(p, R.order(p, cur.id)) end},
            {text = "Ask the Steward", fn = function() UI.swap(p, "steward") end}}}
    return tabbed(p, {side = side, side_title = "Building", tiles = tiles, card = card, heading = string.format("%s gold · %s", UI.num(d.gold), stock(goods_of(d))), info = string.format("%d of %d orders wait, %d crew%s to build them.\n%s", #d.queue, #d.queue + d.room, d.crews, d.crews == 1 and "" or "s", d.advice and d.advice.line or "")})
end})
UI.menu("steward", {screen = "ask", title = "The Steward", view = function(p)
    local R = realm()
    if not R then return {text = "The Steward is away.", buttons = {{text = "Close", fn = function() UI.back(p) end}}} end
    local a = R.page_castle(p).advice
    local out = {}
    if a.kind == "castle" or a.kind == "estate" then table.insert(out, {text = "Order it", main = true, fn = function() done(p, R.advise(p)) end}) elseif a.kind == "map" then table.insert(out, {text = "The map table", main = true, fn = function() UI.swap(p, "map") end}) end
    table.insert(out, {text = "The builders' table", fn = function() UI.swap(p, "buildings") end})
    table.insert(out, {text = "The Great Tree", fn = function() UI.swap(p, "great_tree") end})
    table.insert(out, {text = "The roll of fighters", fn = function() UI.swap(p, "roll") end})
    return {text = a.line ~= "" and a.line or "The castle is in order.", buttons = out}
end})

local SHORT = {stonemason = "Mason", workshop = "Works"}      -- a tile holds nine letters
-- ---- the estate: plots above, what fits the chosen one below
UI.menu("estate", {screen = "grid", title = "The estate", live = 2, open = function(_, a, s) s.tab, s.plot = 3, a and a.plot or 1 end, view = function(p, s)
    local R = realm()
    if not R then return shut() end
    local d, tiles = R.page_estate(p), {}
    for _, x in d.plots do
        tiles[x.plot] = {icon = x.id and "i_c_" .. x.id or "i_m_kingdom", dim = not x.id, label = x.id and "Level " .. x.level or x.open and "Empty" or "Keep " .. x.needs, mark = not x.open and "shut" or nil, on = x.plot == s.plot, tip = "Plot " .. x.plot .. ": " .. x.name .. "\n" .. x.gives, fn = function() s.plot, s.pick = x.plot, nil end}
    end
    for i = #d.plots + 1, 8 do tiles[i] = false end
    local plot = d.plots[s.plot] or d.plots[1]
    local cur
    if not plot.id and plot.open then
        for i, o in plot.options do
            if o.id == s.pick then cur = o end
            table.insert(tiles, {icon = "i_c_" .. o.id, label = SHORT[o.id] or o.name, on = o.id == s.pick, rim = o.problem == "" and C.up or nil, tip = o.name .. "\n" .. o.gives, fn = function() s.pick = o.id end})
        end
    else cur = plot.options[1] end
    local card
    if not plot.open then card = {icon = "i_m_kingdom", name = "Plot " .. plot.plot, long = "This ground opens when the Keep reaches level " .. plot.needs .. "."}
    elseif not cur then card = {icon = "i_m_kingdom", name = "Plot " .. plot.plot, long = "Empty ground. Pick a building below."}
    else
        card = {icon = "i_c_" .. cur.id, name = cur.name, sub = plot.id and "Level " .. plot.level or "New", text = (plot.id and plot.gives .. "\n" or "") .. (cur.max and "It is at its highest level." or "At " .. cur.level .. ": " .. cur.gives), rows = not cur.max and cost_rows(d, cur.cost, cur.seconds) or nil, state = cur.problem ~= "" and cur.problem or nil, bad = true,
            buttons = {{text = plot.id and "Raise to " .. cur.level or "Build", main = true, off = cur.problem ~= "" and cur.problem or nil, fn = function() done(p, R.order_estate(p, plot.plot, cur.id)) end}}}
        if plot.id then table.insert(card.buttons, {text = "Clear the plot", off = not d.admin and "Only the Kingdom's admin may do that." or nil, fn = function()
            UI.ask(p, "Clear the plot?", plot.name .. " goes, with all its levels.", {{"Clear it"}, {"Leave it", main = true}}, function(n) if n == 1 then done(p, R.clear(p, plot.plot)) end end)
        end}) end
        if plot.id == "market" and d.market then
            s.from, s.to = s.from or 1, s.to or 2
            local function turn(k, other) s[k] = s[k] % 3 + 1 if s[k] == s[other] then s[k] = s[k] % 3 + 1 end end
            card.buttons[2] = {text = "Give " .. GOODS[s.from], fn = function() turn("from", "to") end}
            card.buttons[3] = {text = "Get " .. GOODS[s.to], fn = function() turn("to", "from") end}
            card.buttons[4] = {text = d.market.give .. " for " .. d.market.get, main = true, fn = function() done(p, R.swap(p, GOODS[s.from], GOODS[s.to], 1)) end}
        end
    end
    return tabbed(p, {tiles = tiles, card = card, heading = string.format("%s gold · %s", UI.num(d.gold), stock(goods_of(d))), info = "Each building stands once. It makes the Kingdom's goods grow faster, or a siege easier."})
end})

-- ---- the Great Tree
local TREE_ICON = {delver = "i_m_stop_gatekeeper", wanderer = "i_m_stop_open_world", survivor = "i_m_stop_arena", warlord = "i_m_siege_gate", artisan = "i_m_stop_blacksmith"}
local TREE_COLOR = {mana = "#6F9BE8", stamina = "#8FBF5A", timing = "#4FC0B0", health = "#D8545C", grace = C.gold}
UI.menu("great_tree", {screen = "great", title = "The Great Tree", open = tab(4), view = function(p, s)
    local R = realm()
    if not R then return shut() end
    local d, branches, cur, cur_icon, color = R.page_tree(p), {}, nil, nil, nil
    for i, b in d.branches do
        local icon, tint = TREE_ICON[b.id] or "i_m_kingdom", TREE_COLOR[b.color] or C.gold
        local list = {}
        for j, x in b.passives do
            if s.sel == nil then s.sel = x.id end
            if x.id == s.sel then cur, cur_icon, color = x, icon, tint end
            local above = b.passives[j - 1]
            list[j] = {icon = icon, rim = x.rank > 0 and tint or x.problem == "" and C.up or nil, dim = x.rank == 0 and x.problem ~= "", on = x.id == s.sel, label = x.rank .. " / " .. x.max, linked = above and above.rank > 0, tip = x.name .. "\n" .. x.text, fn = function() s.sel = x.id end}
        end
        branches[i] = {name = b.name, sub = b.mode, color = tint, tiles = list}
    end
    return tabbed(p, {branches = branches, heading = string.format("%d points to spend, %d spent. Every Kingdom level gives %d.", d.points, d.spent, d.per_level), card = cur and {icon = cur_icon, name = cur.name, color = color, sub = "Rank " .. cur.rank .. " of " .. cur.max, text = cur.text,
        rows = {{"Now", cur.now}, cur.next ~= "" and {"Next rank", cur.now, cur.next, 1} or nil}, state = cur.problem ~= "" and cur.problem or nil, bad = cur.rank < cur.max,
        buttons = {{text = "Grow it", main = true, off = cur.problem ~= "" and cur.problem or nil, fn = function() done(p, R.tree_buy(p, cur.id)) end},
            {text = "As the Steward says", off = d.points <= 0 and "No point is waiting." or nil, fn = function() done(p, R.tree_recommend(p)) end},
            {text = "Points back", off = d.spent == 0 and "There is nothing to take back." or not d.admin and "Only the Kingdom's admin may do that." or nil, fn = function() done(p, R.tree_refund(p)) end}}} or nil})
end})

-- ---- the roll of sworn fighters, and who did what this week
UI.menu("roll", {screen = "rows", title = "The roll of fighters", open = tab(5), view = function(p)
    local R, S = realm(), opt("sheet")
    if not R then return shut() end
    local d, rows = R.page_roll(p), {}
    if d.me then table.insert(rows, {head = true, icon = "i_c_oath", title = d.me.name .. ", level " .. d.me.level, sub = d.me.level < d.min_level and "Reach level " .. d.min_level .. " to swear in" or string.format("Each of you may swear in %d fighters. They lead soldiers and govern lands.", d.limit), note = d.mine .. " / " .. d.limit,
        buttons = d.can and {{text = "Swear in", fn = function() done(p, R.swear(p)) end}} or nil}) end
    for _, x in d.sworn do
        table.insert(rows, {icon = UI.class_icon(x.class), title = x.name, sub = (S and S.class_name(x.class) or "") .. " · Level " .. x.level .. " · " .. x.member, on = x.mine, buttons = x.mine and {{text = "Release", fn = function()
            UI.ask(p, "Release " .. x.name .. "?", "The fighter leaves the roll. An oath can be sworn again.", {{"Release"}, {"Keep", main = true}}, function(n) if n == 1 then done(p, R.unswear(p, x.name)) end end)
        end}} or nil})
    end
    return tabbed(p, {rows = rows, heading = "Fighters who swore to the Kingdom."})
end})
local WEEK = {{"renown", "Renown"}, {"goods", "goods"}, {"gold", "gold"}, {"built", "s built"}, {"feasts", "feasts"}, {"kits", "kits"}, {"steel", "steel"}}
local function week_rows(list)
    local rows = {}
    for i, w in list do
        local bits = {}
        for _, k in WEEK do if (w[k[1]] or 0) > 0 then table.insert(bits, UI.num(w[k[1]]) .. " " .. k[2]) end end
        table.insert(rows, {icon = i == 1 and "i_m_rank_champion" or "i_m_rank_fighter", title = w.name or w.member, sub = table.concat(bits, " · "), bar = {w.renown or 0, math.max(1, list[1].renown or 1), C.gold}, on = i == 1})
    end
    return rows
end
UI.menu("week", {screen = "rows", title = "This week", open = tab(6), view = function(p)
    local R = realm()
    if not R then return shut() end
    return tabbed(p, {rows = week_rows(R.page_week()), heading = "Who added to the Kingdom this week.", empty = "Nobody has added to the Kingdom this week yet."})
end})
local DEED = {boss = "i_m_rank_boss", god = "i_m_great_clock", deep = "i_m_hourglass", land = "i_m_take_field", siege = "i_m_siege_gate", work = "i_c_farm", gift = "i_l_gold_coin", order = "i_c_keep"}
UI.menu("deeds", {screen = "rows", title = "Deeds of the Kingdom", live = 5, view = function(p, s)
    local R = realm()
    if not R then return shut() end
    local d, rows = R.page_deeds(), {}
    if s.tab == 2 then return {tabs = {"Deeds", "This week"}, rows = week_rows(d.week), empty = "Nobody has added to the Kingdom this week yet."} end
    for _, l in d.lines do table.insert(rows, {icon = DEED[l.kind] or "i_m_kingdom", title = l.text, sub = l.ago}) end
    return {tabs = {"Deeds", "This week"}, rows = rows, heading = "Everybody on this server sees this board.", empty = "Nothing yet. Work a yard, beat a boss, win a siege: it is written here."}
end})

-- ---- the map table
local KIND = {farmland = "i_c_farm", forest = "i_c_lumber_camp", hills = "i_c_quarry", market_town = "i_c_market", shrine = "i_c_oath", capital = "i_c_keep"}
local LANDS = {"scrapmoor", "barrowfields", "warcamp", "deepmoss", "ember_marches", "cinderspine"}
local LAND_NAME = {warcamp = "The Bloodfields", scrapmoor = "The Scrapmoor", barrowfields = "The Barrowfields", deepmoss = "The Deepmoss", ember_marches = "The Ember Marches", cinderspine = "The Cinder Spine"}
local function war(p, opts) UI.close(p) if not Go.to(p, "battle", opts) then UI.toast(p, "Only the party's leader gives the order to march.", "bad") end end
UI.menu("map", {screen = "realm", title = "The map table", live = 2, open = tab(7), view = function(p, s)
    local R = realm()
    if not R then return shut() end
    local d, tiles, lands, ours = R.page_map(p), {}, {}, {}
    for _, t in d.territories do
        if t.held then ours[t.land] = (ours[t.land] or 0) + 1 end
        tiles[t.id + 1] = {icon = KIND[t.kind] or "i_m_kingdom", rim = t.raided and C.down or t.held and C.gold or t.can_attack and C.up or nil, bg = t.held and "#4A3A1C" or nil, on = s.sel == t.id, dim = not t.held and not t.can_attack, mark = t.raided and "!" or t.chest > 0 and "◊" or nil, mark_color = t.raided and C.down or C.gold,
            tip = t.name .. "\nThreat " .. t.threat .. (t.held and " · ours" or t.can_attack and " · within reach" or ""), fn = function() s.sel = s.sel ~= t.id and t.id or nil end}
    end
    for i, l in LANDS do lands[i] = {name = LAND_NAME[l] .. (ours[l] and "  " .. ours[l] .. " / 6" or ""), bg = ours[l] and "#33291C" or nil} end
    local card
    if s.sel then
        local t = R.page_land(p, s.sel)
        local rows = {{"Threat", t.threat .. " of 5"}, {"Gold an hour", UI.num(t.hour)}}
        card = {icon = KIND[t.kind], name = t.name, sub = t.held and "Ours" or "Held by " .. UI.words(t.race) .. "s", color = t.held and C.gold or nil, buttons = {}}
        if t.held then
            table.insert(rows, {"Defence", t.defence .. (t.holds and ", holds alone" or "")})
            table.insert(rows, {"Governor", t.governor and t.governor.name or "nobody"})
            local gives = {}
            for i, x in t.tracks do
                table.insert(rows, {x.name, x.level .. " / " .. x.max})
                if x.gives ~= "" then table.insert(gives, x.name .. " " .. x.level + 1 .. ": " .. x.gives) end
                if i <= 3 then
                    local cost = {}
                    for _, k in {"gold", "food", "timber", "stone"} do if (x.cost[k] or 0) > 0 then table.insert(cost, UI.num(x.cost[k]) .. " " .. k) end end
                    table.insert(card.buttons, {text = x.level >= x.max and x.name .. " full" or x.name .. " +1", off = x.problem ~= "" and x.problem or nil, fn = function()
                        UI.ask(p, x.name .. " " .. x.level + 1, x.gives .. "\nIt costs " .. table.concat(cost, ", ") .. ".", {{"Build it", main = true}, {"Not now"}}, function(n) if n == 1 then done(p, R.upgrade(p, t.id, x.id)) end end)
                    end})
                end
            end
            card.text = table.concat(gives, "\n")
            table.insert(card.buttons, t.governor and {text = "Call back", off = not t.governor.mine and "That fighter answers to another member." or nil, fn = function() done(p, R.ungovern(p, t.id)) end} or {text = "Governor", off = #t.sworn == 0 and "Swear in a fighter first: the roll in the great hall." or nil, fn = function()
                local list = {}
                for i, c in t.sworn do if i <= 3 then table.insert(list, {c.name, main = i == 1, off = c.governs and c.name .. " governs " .. c.governs .. "." or nil}) end end
                table.insert(list, {"Nobody"})
                UI.ask(p, "Who governs " .. t.name .. "?", "A governed land pays more.", list, function(n) if t.sworn[n] and n < #list then done(p, R.govern(p, t.id, t.sworn[n].name)) end end)
            end})
        else
            table.insert(rows, {"Its strength", t.strength})
            card.state, card.bad = t.problem ~= "" and t.problem or nil, true
            card.buttons[1] = {text = "March on it", main = true, off = t.problem ~= "" and t.problem or nil, fn = function() war(p, {mode = "attack", territory = t.id}) end}
            card.buttons[2] = {text = "The army", fn = function() UI.open(p, "army") end}
        end
        if t.raided then card.state, card.bad = "A raid marches on it", true card.buttons[4] = {text = "Defend it", main = true, fn = function() war(p, {mode = "outpost"}) end} end
        card.rows = rows
    else
        card = {icon = "i_m_kingdom", name = "The realm", color = C.gold, sub = "Click a land", rows = {{"Lands held", d.held .. " of " .. d.limit}, {"Gold an hour", UI.num(d.hour)}, {"Waiting", UI.num(d.waiting) .. " / " .. UI.num(d.cap)}},
            text = d.raid and "A raid marches on " .. d.raid.name .. ": strength " .. d.raid.strength .. " against " .. d.raid.defence .. ", in " .. d.raid.text .. "." or type(d.advice) == "table" and d.advice.line or nil, state = d.raid and "Raid!" or nil, bad = true,
            buttons = {{text = "Collect", main = d.waiting > 0, off = d.waiting <= 0 and "Nothing waits yet." or nil, fn = function() done(p, R.collect(p)) end}, {text = "The army", fn = function() UI.open(p, "army") end}, d.raid and {text = "Defend " .. UI.cut(d.raid.name, 14), main = true, fn = function() war(p, {mode = "outpost"}) end} or nil}}
        for i, n in d.news do if i <= 4 then table.insert(card.rows, {UI.cut(n.text, 26), n.ago}) end end
    end
    return tabbed(p, {title = "The map table", heading = "Gold: ours. Green: within reach. A diamond: a chest waits.", lands = lands, tiles = tiles, card = card})
end})

-- ---- the Marshal
local MAN = {grunt = "i_m_soldier_grunt", champion = "i_m_soldier_champion", elite = "i_m_soldier_elite", archer = "i_m_soldier_archer"}
UI.menu("army", {screen = "rows", title = "The Marshal", live = 2, view = function(p, s)
    local R = realm()
    if not R then return shut() end
    local d, rows = R.page_army(p), {}
    s.threat = math.clamp(s.threat or d.open, 1, math.max(1, d.open))
    table.insert(rows, {head = true, icon = "i_c_barracks", title = "The army  " .. d.total .. " / " .. d.cap, sub = string.format("%s gold and %s food in the stores · they fight %s", UI.num(d.gold), UI.num(d.food), d.soldier_level > 0 and d.soldier_level .. (d.soldier_level > 1 and " levels" or " level") .. " above you" or "at your level"), bar = {d.total, d.cap, C.gold}})
    for _, k in d.kinds do
        table.insert(rows, {icon = MAN[k.id] or "i_m_soldier_grunt", title = k.name .. "  " .. k.have, sub = k.gold .. " gold, " .. k.food .. " food each" .. (k.problem ~= "" and " · " .. k.problem or ""),
            buttons = {{text = "Hire 1", fn = function() done(p, R.hire(p, k.id, 1)) end}, {text = "Hire 5", fn = function() done(p, R.hire(p, k.id, 5)) end}}})
    end
    table.insert(rows, {icon = "i_m_siege_gate", title = "Hold the castle's gate, threat " .. s.threat, sub = d.open < d.max and "Win it to open threat " .. d.open + 1 .. "." or "Every threat is open.", on = true, buttons = {{text = "Fight", fn = function() war(p, {threat = s.threat}) end}, d.open > 1 and {text = s.threat < d.open and "Harder" or "Easiest", fn = function() s.threat = s.threat < d.open and s.threat + 1 or 1 end} or nil}})
    table.insert(rows, {icon = "i_m_take_field", title = "The map table", sub = "March on the lands of the races, or defend your own.", buttons = {{text = "Open", fn = function() UI.open(p, "map") end}}})
    return {rows = rows, heading = string.format("The gate holds %s%%. Archers on the walls: %s. Siege kits: %s.", tostring(d.gate), tostring(d.archers), tostring(d.kits))}
end})
end
