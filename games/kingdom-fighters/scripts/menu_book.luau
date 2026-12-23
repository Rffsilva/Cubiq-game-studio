-- world: none
-- The Glossary: every word of the game, read page by page.
return function(UI)
-- A page is four boxes of four lines; short paragraphs share a box, a heading starts one.
local LETTERS = 78
local function pages(part)
    local out, now, used, room = {}, {}, 0, 0
    for _, para in part.text do
        local head = string.sub(para, 1, 1) == "#"
        local text = head and string.sub(para, 2) or para
        local lines = math.ceil(#text / LETTERS)
        if room >= lines and not head and #now[#now] + #text < 280 then
            now[#now] ..= "\n" .. text
            room -= lines
        else
            local boxes = math.max(1, math.ceil(#text / 280))
            if used + boxes > 4 and used > 0 then table.insert(out, now) now, used = {}, 0 end
            table.insert(now, text)
            used += boxes
            room = boxes == 1 and 4 - lines or 0
        end
    end
    table.insert(out, now)
    return out
end
UI.menu("glossary", {screen = "book", title = "Glossary", view = function(p, s)
    local groups = require("menu_glossary")
    local g, tabs, list = groups[s.tab or 1], {}, {}
    for i, x in groups do tabs[i] = x.name end
    s.sel = s.sel or 1
    for i, part in g.parts do table.insert(list, {text = part.title, on = i == s.sel, fn = function() s.sel, s.leaf = i, 1 end}) end
    local part = g.parts[s.sel]
    local all = pages(part)
    s.leaf = math.clamp(s.leaf or 1, 1, #all)
    return {tabs = tabs, list = list, body = {icon = UI.art(part.icon), title = part.title, sub = #all > 1 and "Page " .. s.leaf .. " of " .. #all or "", text = all[s.leaf]}, fill = function(v, on)
        if #all > 1 then v.b_more, on.b_more = s.leaf < #all and "Read on" or "From the top", function() s.leaf = s.leaf % #all + 1 end end
    end}
end})
end
