-- world: none
-- The modes' own pages, for those the menus' part does not make: settings of the Training Room, rivals of the Duel Pit, lessons, orders.
return function(UI, K)
    local Go = require("go")
    local function add(name, mod) if not UI.has(name) then UI.menu(name, mod) end end
    add("training", {screen = "rows", title = "Training Room", view = function(p)
        local T = require("training")
        local d, rows = T.page(p), {}
        for _, r in d.rows do
            table.insert(rows, {icon = "i_m_training", title = r.label, sub = r.text, buttons = {{text = "<", fn = function() UI.did(p, T.set(p, r.key, -1)) end}, {text = ">", fn = function() UI.did(p, T.set(p, r.key, 1)) end}}})
        end
        table.insert(rows, {icon = "i_m_training", title = "Opponents", sub = "One more by these settings, or start over", buttons = {{text = "Add", fn = function() UI.did(p, T.add(p)) end}, {text = "Reset", fn = function() UI.did(p, T.reset(p)) end}}})
        return {rows = rows, heading = "Try anything: nothing here costs or pays."}
    end})
    add("duel", {screen = "rows", title = "Duel Pit", view = function(p, s)
        local D = require("duel")
        local d, rows = D.page(p), {}
        s.level = s.level or math.min(d.level, 30)
        if d.asked then table.insert(rows, {icon = "i_m_rank_champion", title = d.asked.name .. " challenges you", sub = "First to two rounds.", on = true, buttons = {{text = "Accept", fn = function() if UI.did(p, D.accept(p)) then UI.close(p) end end}}}) end
        for _, q in d.players do table.insert(rows, {icon = "i_m_rank_fighter", title = q.name, sub = q.free and "In the castle" or "Out fighting", dim = not q.free, buttons = q.free and {{text = "Challenge", fn = function() UI.did(p, D.challenge(p, q.p), "The challenge is on its way.") end}} or nil}) end
        table.insert(rows, {icon = "i_m_rank_elite", title = "Rivals fight at level " .. s.level, head = true, buttons = {{text = "-", fn = function() s.level = math.max(1, s.level - 1) end}, {text = "+", fn = function() s.level = math.min(30, s.level + 1) end}}})
        for _, r in d.rivals do
            table.insert(rows, {icon = UI.gear_icon(r.weapon), title = r.name, sub = K.title(r.class), buttons = {{text = "Fight", fn = function() UI.close(p) Go.to(p, "duel", {alone = true, rival = r.i, level = s.level}) end}}})
        end
        return {rows = rows, heading = "One against one, first to two rounds. Nobody loses anything."}
    end})
    add("tutorial", {screen = "rows", title = "Tutorial", view = function(p)
        local T = require("tutorial")
        local d, rows = T.page(p), {}
        for _, l in d.lessons do
            table.insert(rows, {icon = l.done and "i_m_brazier_lit" or "i_m_tutorial", title = l.i .. ". " .. l.title, sub = l.level_name .. " · " .. l.chapter, note = l.done and "√" or nil, on = l.i == d.next, buttons = {{text = "Play", fn = function()
                UI.close(p)
                if d.now then T.play(p, l.i) else Go.to(p, "tutorial", {lesson = l.i, alone = true}) end
            end}}})
        end
        return {rows = rows, heading = "Short lessons with a fighter lent to you."}
    end})
    add("orders", {screen = "ask", title = "Orders", view = function(p)
        local B = require("battle")
        local o = B.orders(p)
        if not o then return {title = "Orders", text = "You lead no soldiers now.", buttons = {{text = "Close", fn = function() UI.close(p) end}}} end
        local buttons = {}
        for i, name in o.list do table.insert(buttons, {text = name, main = i == o.now, fn = function() B.order(p, i) UI.close(p) end}) end
        return {title = "Your battalion", text = "You lead the " .. o.lane .. " lane.", buttons = buttons}
    end})
end
