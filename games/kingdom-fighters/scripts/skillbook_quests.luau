-- world: none
-- The Skill quests: what teaches a Skill, how far a character is, what it has earned. Pure: works on a character of sheet.luau, whose counters are in
-- `tally` ({[counter] = n}; "counter@theme" for themes that count only what was done since they opened, "best:counter" for the best of one run).
local DB = require("db")
local U = require("units")
local Rules = require("sheet_rules")
local Tree = require("skillbook_tree")
local Q = {HIDDEN_BOSS = "Defeat a boss you have yet to meet", DEED_REVEAL_PERCENT = 20}
local DATA = DB.json("skill_quests")

local themes, ladders = {}, {}
function Q.themes(class)
    if not themes[class] then
        local out = {}
        for _, group in {DATA.all or {}, DATA[class] or {}} do for _, t in group do table.insert(out, t) end end
        themes[class] = out
    end
    return themes[class]
end
function Q.theme(class, id) for _, t in Q.themes(class) do if t.id == id then return t end end return nil end
function Q.skill_of(step) return Tree.id(step.skill) end
local function knows(char, id) return char.skills[id] ~= nil end
function Q.value(char, t) return char.tally[t.own and t.counter .. "@" .. t.id or t.counter] or 0 end
function Q.step_value(char, t, step)
    if not step.counter then return Q.value(char, t) end
    local own = t.own and string.sub(step.counter, 1, 5) ~= "best:"
    return char.tally[own and step.counter .. "@" .. t.id or step.counter] or 0
end
function Q.in_order(t) return t.family ~= "Boss" end
function Q.next_step(char, t)
    for _, step in t.steps do
        local id = Q.skill_of(step)
        if id and not knows(char, id) then return step end
    end
    return nil
end
function Q.is_visible(char, t)
    if t.family == "Weapon" or t.family == "Class" then
        local id = Q.skill_of(t.steps[1])
        if id and knows(char, id) then return true end
        if t.after then
            local before = Q.theme(char.class, t.after)
            return before ~= nil and Q.next_step(char, before) == nil
        end
        return id ~= nil and Tree.meets(char, id)
    elseif t.family == "Boss" then
        for key, n in char.tally do if n > 0 and string.sub(key, 1, 5) == "seen_" then return true end end
        return false
    end
    if (t.counter or "") == "" or Q.value(char, t) > 0 then return true end
    for _, step in t.steps do local id = Q.skill_of(step) if id and knows(char, id) then return true end end
    return false
end
function Q.visible(char)
    local out = {}
    for _, t in Q.themes(char.class) do if Q.is_visible(char, t) then table.insert(out, t) end end
    return out
end
-- {{name, have, need}} of the stats a step's Skill asks for.
function Q.stat_needs(char, id)
    local out = {}
    for _, k in Rules.SCHOOLS do
        local need = Tree.requirements(id)[k]
        if need then table.insert(out, {Rules.NAMES[k], char.points[k], need}) end
    end
    return out
end
function Q.goal(char, t, step)
    if step.level then return math.min(char.level, step.level), step.level end
    if step.needs_stats then
        local have, need = 0, 0
        for _, r in Q.stat_needs(char, Q.skill_of(step)) do have += math.min(r[2], r[3]) need += r[3] end
        return have, need
    end
    return math.min(Q.step_value(char, t, step), step.count), step.count
end
function Q.met(char, step)
    local c = step.counter or ""
    return string.sub(c, 1, 5) ~= "boss_" or (char.tally["seen_" .. string.sub(c, 6)] or 0) > 0
end
-- A deed stays a hint until a fifth of it is done.
function Q.deed_hidden(char, t, step)
    if t.family ~= "Deed" or (t.hint or "") == "" or step.count <= 0 then return false end
    local id = Q.skill_of(step)
    if id and knows(char, id) then return false end
    return Q.step_value(char, t, step) * 100 < step.count * Q.DEED_REVEAL_PERCENT
end
function Q.text(char, t, step)
    if not Q.met(char, step) then return Q.HIDDEN_BOSS end
    if Q.deed_hidden(char, t, step) then return t.hint end
    local text = step.text or t.text or ""
    return (string.gsub(text, "%%d", tostring(step.count)))
end
function Q.progress_text(char, t, step)
    if step.level then return "Level " .. char.level .. " / " .. step.level end
    if step.needs_stats then
        local parts = {}
        for _, r in Q.stat_needs(char, Q.skill_of(step)) do table.insert(parts, r[1] .. " " .. r[2] .. " / " .. r[3]) end
        return table.concat(parts, ", ")
    end
    if step.count == 0 or Q.deed_hidden(char, t, step) then return "" end
    local have, need = Q.goal(char, t, step)
    return have .. " / " .. need
end
-- The step nearest to done: theme, step, have.
function Q.closest(char)
    local best, share_of_best = nil, -1
    for _, t in Q.visible(char) do
        for _, step in t.steps do
            local id = Q.skill_of(step)
            if id and not knows(char, id) and Q.met(char, step) then
                if step.count == 0 then break end
                local have = Q.step_value(char, t, step)
                local share = U.div(math.min(have, step.count) * 1000, math.max(1, step.count))
                if share > share_of_best then share_of_best = share best = {theme = t, step = step, have = have} end
                if Q.in_order(t) then break end
            end
        end
    end
    return best
end
function Q.tracker_line(char)
    local c = Q.closest(char)
    if not c then return "" end
    if Q.deed_hidden(char, c.theme, c.step) then return "Skill quest (" .. c.theme.name .. "): " .. c.theme.hint end
    return "Skill quest (" .. c.theme.name .. "): " .. Tree.name(c.step.skill) .. "  " .. math.min(c.have, c.step.count) .. " / " .. c.step.count
end
-- Teaches what has been earned: the ids, new ones into an empty slot. `mark` is true when playing (not only levelling) earned one.
function Q.learn(char)
    local out, mark = {}, false
    for _, t in Q.themes(char.class) do
        local body = t.family == "Weapon" or t.family == "Class"
        if not body or Q.is_visible(char, t) then
            for _, step in t.steps do
                if step.level and char.level < step.level then break end
                if Q.step_value(char, t, step) < step.count then
                    if Q.in_order(t) then break end
                    continue
                end
                local id = Q.skill_of(step)
                if id and not knows(char, id) then
                    if step.needs_stats and not Tree.meets(char, id) then break end
                    char.skills[id] = 0
                    if Tree.is_super(id) then char.super = char.super or id
                    else for i = 1, 3 do if not char.specials[i] then char.specials[i] = id break end end end
                    table.insert(out, id)
                    if step.count > 0 or step.needs_stats and not body then mark = true end
                end
            end
        end
    end
    return out, mark
end
local function ladders_on(class, counter)
    if not ladders[class] then
        local index = {}
        for _, t in Q.themes(class) do
            if t.own then
                local seen = {}
                for _, step in t.steps do
                    if step.counter and not seen[step.counter] then
                        seen[step.counter] = true
                        index[step.counter] = index[step.counter] or {}
                        table.insert(index[step.counter], t)
                    end
                end
            end
        end
        ladders[class] = index
    end
    return ladders[class][counter]
end
function Q.add(char, counter, n)
    if n <= 0 then return end
    char.tally[counter] = (char.tally[counter] or 0) + n
    for _, t in ladders_on(char.class, counter) or {} do
        if Q.is_visible(char, t) then
            local key = counter .. "@" .. t.id
            char.tally[key] = (char.tally[key] or 0) + n
        end
    end
end
-- `percent` of n; what is left over waits under "counter%".
function Q.add_share(char, counter, n, percent)
    if percent >= 100 then return Q.add(char, counter, n) end
    local key = counter .. "%"
    local total = (char.tally[key] or 0) + n * math.max(percent, 0)
    Q.add(char, counter, U.div(total, 100))
    char.tally[key] = total % 100 > 0 and total % 100 or nil
end
return Q
