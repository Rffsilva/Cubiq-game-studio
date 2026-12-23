-- world: none
-- The courtyard's other people: the Helper, the trades, the long table, the Timeline Manager. And which page each stop of the courtyard opens.
return function(UI)
local C = UI.C
local opt = UI.opt
local Go = require("go")
local function me(p) local S = opt("sheet") return S and S.char(p) end

-- ---- the Helper: lessons first, then what else can be asked
UI.menu("helper", {screen = "rows", title = "The Helper", view = function(p)
    local T, rows, chapters, order = opt("tutorial"), {}, {}, {}
    local d = T and T.page and T.page(p)
    for _, l in d and d.lessons or {} do
        local c = chapters[l.level]
        if not c then c = {name = l.level_name, done = 0, all = 0, titles = {}} chapters[l.level] = c table.insert(order, c) end
        c.all += 1
        if l.done then c.done += 1 elseif not c.first then c.first = l.i end
        c.start = c.start or l.i
        table.insert(c.titles, l.title)
    end
    for _, c in order do
        local lesson = c.first or c.start
        table.insert(rows, {icon = c.done >= c.all and "i_m_brazier_lit" or "i_m_tutorial", title = c.name, sub = UI.cut(table.concat(c.titles, ", "), 88), bar = {c.done, c.all, C.gold}, note = c.done .. " / " .. c.all, buttons = {{text = "Play", fn = function() UI.close(p) Go.to(p, "tutorial", {alone = true, lesson = lesson, alone = true}) end}}})
    end
    if #order > 0 and UI.has("tutorial") then table.insert(rows, {icon = "i_m_info", title = "All lessons", sub = "Pick one by its name.", buttons = {{text = "Open", fn = function() UI.open(p, "tutorial") end}}}) end
    local Q = opt("quests")
    local tour = Q and Q.page_tour and me(p) and Q.page_tour(p)
    if tour then table.insert(rows, {icon = "i_m_kingdom", title = tour.name, sub = UI.cut(tour.text, 88), bar = {tour.done, tour.total, C.gold}, note = tour.done .. " / " .. tour.total, on = tour.walking, buttons = {{text = tour.walking and "Stop" or "Walk", fn = function() if tour.walking then Q.stop_tour(p) else UI.close(p) Q.start_tour(p) end end}}}) end
    table.insert(rows, {icon = "i_m_stop_armory", title = "What to do next", sub = "The quest log: the story, and lists to pick from.", buttons = {{text = "Open", fn = function() UI.open(p, "quests") end}}})
    table.insert(rows, {icon = "i_m_tutorial", title = "Glossary", sub = "Every word of the game, looked up.", buttons = {{text = "Open", fn = function() UI.open(p, "glossary") end}}})
    table.insert(rows, {icon = "i_m_training", title = "Training Room", sub = "Try your fighter on any opponent.", buttons = {{text = "Go", fn = function() UI.close(p) Go.to(p, "training", {alone = true}) end}}})
    return {rows = rows, heading = "Short lessons with a fighter lent to you. You come back here when they end."}
end})

-- ---- trades: the seven jobs of the castle
local TRADE = {field_hand = "i_c_farm", builder = "i_c_keep", cook = "i_c_food", angler = "i_c_food", merchant = "i_c_market", armourer = "i_m_siege_gate", smith = "i_m_stop_blacksmith"}
UI.menu("trades", {screen = "rows", title = "Trades", live = 2, view = function(p, s, a)
    local T, rows = opt("trades"), {}
    local d = T and T.page(p) or {trades = {}, dishes = {}}
    local shift = d.shift
    if shift then table.insert(rows, {icon = "i_m_hourglass", title = "A hand works at " .. string.gsub(shift.name, "^The", "the"), sub = "It goes on while you are out.", note = UI.time(shift.left), on = true, buttons = {{text = "Call back", fn = function() UI.did(p, T.end_shift(p), "The hand comes home.") end}}})
    elseif a and a.yard and a.yard ~= "hearth" then table.insert(rows, {icon = "i_m_hourglass", title = "Leave a hand here", sub = "Somebody of your family works on while you fight.", buttons = {{text = "Leave", fn = function() UI.did(p, T.start_shift(p, a.yard), "The hand is at work.") end}}}) end
    for _, x in d.trades do
        table.insert(rows, {icon = TRADE[x.id] or "i_c_farm", title = x.name .. (x.level and "  level " .. x.level or ""), sub = x.text or x.where, bar = (x.need or 0) > 0 and {x.have or 0, x.need, C.gold} or nil, note = (x.need or 0) > 0 and UI.short(x.have) .. " / " .. UI.short(x.need) or nil, on = x.now})
    end
    for _, x in d.dishes do
        table.insert(rows, {icon = "i_c_food", title = x.name, sub = x.text, dim = x.locked, on = x.on, note = x.locked and "Cook " .. x.level or x.on and "in the pot" or nil, buttons = not x.locked and {{text = "Cook it", fn = function() UI.did(p, T.dish(p, x.id), x.name .. " goes in the pot.") end}} or nil})
    end
    return {rows = rows, heading = "Work by hand at the castle's yards. Strike as the bar crosses the mark: a clean stroke counts more.", empty = "The yards are quiet."}
end})

-- ---- the board of a land
UI.menu("bounties", {screen = "rows", title = "Bounties", live = 1, view = function(p)
    local L, rows = opt("lands"), {}
    local d = L and L.bounties(p)
    if not d then return {empty = "The board is empty."} end
    for i, j in d.jobs do
        table.insert(rows, {icon = j.claimed and "i_m_brazier_lit" or "i_l_gold_coin", title = j.text, sub = "Pays " .. UI.num(j.gold) .. " gold", dim = j.claimed, on = j.ready, note = j.claimed and "√" or nil, buttons = j.ready and {{text = "Take", fn = function() L.claim(p, i) UI.cue(p, "coins") end}} or nil})
    end
    return {title = d.title, rows = rows, heading = "Jobs of this outing. When one is done, come back here for its pay."}
end})

-- ---- the Timeline Manager: beaten field bosses stand again
UI.menu("timeline", {screen = "cards", title = "The Timeline Manager", view = function(p)
    local cards = {}
    for _, l in UI.lands(p) do
        local minis, any = {}, false
        for _, b in l.bosses do any = any or b.beaten table.insert(minis, {icon = UI.boss_icon(b.unit), tip = b.name .. (b.beaten and "\nFallen" or "\nStanding"), lit = b.beaten}) end
        table.insert(cards, {icon = "i_m_land_" .. l.id, title = l.name, sub = "Levels " .. l.from .. " to " .. l.to, minis = minis, text = any and "Click: turn the great clock back, and choose who stands again." or "Nothing has fallen here.", off = not any and "Nothing has fallen here." or nil, fn = function()
            local list, back = {}, {}
            for _, b in l.bosses do if b.beaten and #list < 3 then table.insert(list, {UI.cut(b.name, 26)}) table.insert(back, {b.id}) end end
            local all = {}
            for _, b in l.bosses do if b.beaten then table.insert(all, b.id) end end
            table.insert(list, {"All of them", main = true})
            table.insert(back, all)
            UI.ask(p, l.name, "Who stands again? What you won stays yours.", list, function(n) UI.rewind(p, l.id, back[n]) UI.say(p, "The clock turns back. They stand again.") end)
        end})
    end
    return {cards = cards, heading = "Turning the clock back is free. Titles and quests are kept."}
end})

-- ---- which page a stop of the courtyard opens
local STOP = {online = {"party"}, arena = {"survive"}, survive = {"survive"}, duel_pit = {"duel"}, duel0 = {"duel"}, duel1 = {"duel"}, stands = {"duel"}, gatekeeper = {"dungeons"}, descent = {"dungeons"}, deep = {"dungeons", {tab = 2}}, kingdom_bank = {"bank"}, wardrobe = {"creator", {edit = true}},
    book = {"skillbook"}, open_world = {"lands"}, marshal = {"army"}, hearth = {"trades", {yard = "hearth"}}, board = {"deeds"}, table = {"buildings"}, tree = {"great_tree"}, pen = {"training"}, steward = {"steward"}, talk_steward = {"steward"}}
for _, id in {"farm", "lumber", "quarry", "build", "pond", "bench", "stall", "forge"} do STOP["work_" .. id] = {"trades", {yard = "work_" .. id}} end
for i = 1, 6 do STOP["plot" .. i] = {"estate", {plot = i}} end
for from, to in {farm = "farm", lumber_camp = "lumber_camp", quarry = "quarry", barracks = "barracks", storehouse = "storehouse", keep = "keep", walls = "walls", watchtower = "watchtower"} do STOP[from] = {"buildings", {id = to}} end
function UI.stop(p, id)
    if id == "feast" then local R = opt("realm") return R ~= nil and R.eat(p) end
    local to = STOP[id] or {id}
    return UI.open(p, to[1], to[2])
end
end
