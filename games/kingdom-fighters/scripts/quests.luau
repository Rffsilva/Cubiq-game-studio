-- world: none
-- The quest log: a story of 21 quests in order, then seven lists that are open from the start. Nothing is taken: goals are read from the character, the gear and the
-- Kingdom, and what has no state is a counter. Quests finish and pay in the courtyard.
--
-- Q.bump(p, counter, n, detail): what other parts report. Counters of quests: "visit_<stop>", "work_strokes", "orders_placed", "feasts_eaten", "friend_link", "party_work", "world_outings",
--     "world_chests", "upgrades_done", "gambles_done", "survivors_best_seconds" (the longest counts), "survivors_won"; with a meaning of their own: "stop_used" (detail = stop),
--     "floor_cleared" (detail {theme, floor, deep, clean}), "duels_won", "lessons_done" (detail = lesson id), "level". Others are kept out of the save.
-- Q.page(p) -> {lists = {{id, name, blurb, done, total, quests = {{id, title, text, hint, state, done, open, tracked, have, need, progress, reward, gold, jewels, renown, icon ("menu/...")}}}}, tracked = id}
-- Q.track(p, id or nil to stop tracking) -> "" or why not        Q.tracked(p) -> {id, title, hint, have, need} or nil        Q.lines(p) -> title line, progress line
-- Q.guide(p) -> stop to walk to, words ("Next: the Trainer")     Q.tip(p, id): says a tip once a family        Q.closed(p, stop) -> why a stop of the courtyard is not open yet, or ""
-- Q.beaten(p, id), Q.rewind(p, id): field bosses (camp id) and gods (their id) a character has beaten; the Timeline Manager rewinds them.
-- The Kingdom tour (quests_tour): Q.start_tour(p), Q.stop_tour(p), Q.page_tour(p) -> {name, text, done, total, walking, stops = {{id, title, hint, done}}}
local DB = require("db")
local Items = require("gear_items")
local Rules = require("sheet_rules")
local Tree = require("skillbook_tree")
local S = require("sheet")
local DATA = require("quests_data")
local Q = {}
local LISTS, STORY = DATA.lists, DATA.lists[1]
local FAMILY = {kingdom = true, friends = true}    -- these pay once a family
local JEWELS = {"Power", "Chance", "Chaos"}
local OPEN_ALL_LEVEL = 5
local ALL, LIST_OF = {}, {}
for _, l in LISTS do for _, x in l.quests do ALL[x.id] = x LIST_OF[x.id] = l end end
local COUNTED = {}
for _, x in ALL do if x.goal == "flag" then COUNTED[x.key] = true end end
local dirty = {}

-- Beaten bosses of the open lands: which unit stands for which camp or god ------------------------------------------------------------------
local foe_of, camps, gods = {}, {}, {}
local function lands()
    -- DB.list names a whole group (the first part of the path), so the regions are picked out of "world".
    for _, path in DB.list("world") do
        if string.sub(path, 1, 14) ~= "world/regions/" then continue end
        local g = DB.get(path)
        for _, camp in g.boss_camps or {} do
            foe_of[(g.unit_prefix or "goblin_") .. camp] = camp
            camps[camp] = true
        end
        local god = DB.ref(g.god)
        if god then foe_of[god.unit] = god.id gods[god.id] = true end
    end
end
function Q.beaten(p, id) return (S.char(p).flags["world_boss_" .. id] or 0) > 0 end
function Q.beat(p, id) S.char(p).flags["world_boss_" .. id] = 1 S.touch(p) dirty[p] = true end
function Q.rewind(p, id) S.char(p).flags["world_boss_" .. id] = nil S.touch(p) return "" end
local function count_beaten(char, of) local n = 0 for id in of do if (char.flags["world_boss_" .. id] or 0) > 0 then n += 1 end end return n end

-- How far a goal is ---------------------------------------------------------------------------------------------------------------------
local lessons
local function lesson_level(char, level)
    if not lessons then
        lessons = {}
        for _, ref in DB.get("tutorial/course").lessons do
            local id, l = string.match(ref, "[^/]+$"), DB.ref(ref).level or 0
            lessons[l] = lessons[l] or {}
            table.insert(lessons[l], id)
        end
    end
    for _, id in lessons[level] or {} do if not char.flags["lesson_" .. id] then return 0 end end
    return lessons[level] and 1 or 0
end
local function worn(char, what)
    local least
    for _, slot in Rules.SLOTS do
        local x = char.gear[slot]
        if not x then return 0 end
        local n = what == "tier" and Items.bake(x).tier or x.level
        least = least and math.min(least, n) or n
    end
    return least
end
local GOALS = {
    level = function(_, c) return c.level end,
    spent = function(_, c) return c.picked end,
    floors = function(_, c, x) return c.floors[x.key] or 0 end,
    flag = function(_, c, x) return c.flags[x.key] or 0 end,
    deep = function(_, c) return c.deep_best end,
    tutorial = function(_, c, x) return lesson_level(c, tonumber(x.key)) end,
    skill_level = function(_, c) local most = 1 for id in c.skills do most = math.max(most, Tree.level(c, id)) end return most end,
    gear_level = function(p, c)
        local most = 0
        for _, x in c.gear do most = math.max(most, x.level) end
        for _, x in S.account(p).armory do most = math.max(most, x.level) end
        return most
    end,
    worn_tier = function(_, c) return worn(c, "tier") end,
    worn_level = function(_, c) return worn(c, "level") end,
    world_bosses = function(_, c) return count_beaten(c, camps) end,
    world_gods = function(_, c) return count_beaten(c, gods) end,
    kingdom_level = function() return S.call("realm", "level") or 1 end,
    building = function(_, _, x) return S.call("realm", "building", x.key) or 0 end,
    tree_spent = function() return S.call("realm", "tree_spent") or 0 end,
    estate = function() return S.call("realm", "estate_count") or 0 end,
}
function Q.value(p, x) return GOALS[x.goal](p, S.char(p), x) end
local function clock(s) return string.format("%d:%02d", s // 60, s % 60) end
local function progress_text(x, have)
    if x.target <= 1 and x.goal ~= "level" and x.goal ~= "floors" and x.goal ~= "spent" then return "" end
    have = math.min(have, x.target)
    if x.key == "survivors_best_seconds" then return clock(have) .. " / " .. clock(x.target) end
    return have .. " / " .. x.target
end
local function reward_text(x)
    local bits = {x.gold .. " gold"}
    for i, n in x.jewels or {} do if n > 0 then table.insert(bits, n .. " Jewel" .. (n > 1 and "s" or "") .. " of " .. JEWELS[i]) end end
    if x.renown then table.insert(bits, x.renown .. " Renown for the Kingdom") end
    return table.concat(bits, ", ")
end

-- The log ---------------------------------------------------------------------------------------------------------------------------------
local function done_set(p)
    local out = {}
    for _, id in S.char(p).done do out[id] = true end
    for _, id in S.account(p).paid do out[id] = true end
    return out
end
local function current(done) for _, x in STORY.quests do if not done[x.id] then return x end end return nil end
local function is_open(x, done) return not done[x.id] and (LIST_OF[x.id] ~= STORY or current(done) == x) end
local function active(char, done)
    if char.tracked == "none" then return nil end
    local x = ALL[char.tracked]
    if x and is_open(x, done) then return x end
    x = current(done)
    if x then return x end
    for i = 2, #LISTS do for _, y in LISTS[i].quests do if not done[y.id] then return y end end end
    return nil
end
function Q.done(p, id) return done_set(p)[id] == true end
-- Finishes and pays every quest whose goal is met: the story in order (one may finish the next), then the lists.
function Q.refresh(p)
    local char, acc = S.char(p), S.account(p)
    if not char then return {} end
    local own, paid, out = {}, {}, {}
    for _, id in char.done do own[id] = true end
    for _, id in acc.paid do paid[id] = true end
    local function finish(x)
        own[x.id] = true
        table.insert(char.done, x.id)
        if char.tracked == x.id then char.tracked = "" end
        if FAMILY[LIST_OF[x.id].id] then
            if paid[x.id] then return end
            paid[x.id] = true
            table.insert(acc.paid, x.id)
            S.touch(p, "acc")
        end
        S.gold(p, x.gold)
        for i, n in x.jewels or {} do if n > 0 then S.jewels(p, i - 1, n) end end
        if x.renown then S.owe_renown(p, x.renown) end
        table.insert(out, x)
    end
    local cur = current(own)
    while cur and Q.value(p, cur) >= cur.target do finish(cur) cur = current(own) end
    for i = 2, #LISTS do
        for _, x in LISTS[i].quests do
            if not own[x.id] and (paid[x.id] or Q.value(p, x) >= x.target) then finish(x) end
        end
    end
    if #out > 0 then
        S.touch(p)
        S.call("sound", "cue", "quest_done", p)
        for _, x in out do S.toast(p, "Quest done: " .. x.title .. "  (" .. reward_text(x) .. ")", "gold") end
    end
    return out
end
function Q.track(p, id)
    local char = S.char(p)
    if id and not (ALL[id] and is_open(ALL[id], done_set(p))) then return "That quest is not open." end
    char.tracked = id or "none"
    S.touch(p)
    dirty[p] = true
    return ""
end
function Q.tracked(p)
    local char = S.char(p)
    if not char then return nil end
    local done = done_set(p)
    local x = active(char, done)
    if not x then return nil end
    local l, n = LIST_OF[x.id], 0
    for _, y in l.quests do if done[y.id] then n += 1 end end
    local have = Q.value(p, x)
    return {id = x.id, title = l == STORY and "Story " .. n + 1 .. " / " .. #l.quests .. ": " .. x.title or l.name .. " (" .. n .. " / " .. #l.quests .. "): " .. x.title, name = x.title, hint = x.hint, text = x.text,
        have = math.min(have, x.target), need = x.target, progress = progress_text(x, have), spot = x.spot}
end
function Q.lines(p)
    local t = Q.tracked(p)
    if not t then return S.char(p) and S.char(p).tracked == "none" and "No quest tracked" or "Every quest is done", "" end
    return t.title, t.progress ~= "" and t.progress .. "  -  " .. t.hint or t.hint
end
local EMBLEM = {helper = "tutorial", pen = "training", online = "online", duel_pit = "versus", book = "info", armory = "stop_armory", kingdom_bank = "stop_kingdom_bank", blacksmith = "stop_blacksmith", trainer = "stop_trainer",
    gatekeeper = "stop_gatekeeper", arena = "stop_arena", open_world = "stop_open_world"}
function Q.page(p)
    local char = S.char(p)
    if not char then return nil end
    local done, lists = done_set(p), {}
    local now = active(char, done)
    for i, l in LISTS do
        local rows, n = {}, 0
        for k, x in l.quests do
            local is_done, open = done[x.id] == true, is_open(x, done)
            if is_done then n += 1 end
            local have = is_done and x.target or math.min(Q.value(p, x), x.target)
            rows[k] = {id = x.id, title = x.title, text = x.text, hint = x.hint, done = is_done, open = open, tracked = now == x, have = have, need = x.target, progress = is_done and "" or progress_text(x, have),
                state = is_done and "Done" or now == x and "On your tracker" or open and "Open" or "Later in the story", reward = reward_text(x), gold = x.gold, jewels = x.jewels, renown = x.renown,
                icon = "menu/" .. (x.goal == "floors" and "dungeon_" .. x.key or EMBLEM[x.spot] or "kingdom")}
        end
        lists[i] = {id = l.id, name = l.name, blurb = l.blurb, done = n, total = #l.quests, quests = rows}
    end
    return {lists = lists, tracked = now and now.id}
end
Q.log = Q.page

-- Guidance ----------------------------------------------------------------------------------------------------------------------------------
function Q.guide(p)
    local char = S.char(p)
    if not char then return nil end
    local spot = (char.flags.book_new or 0) > 0 and "book" or nil
    if not spot then local x = active(char, done_set(p)) spot = x and x.spot end
    return spot, spot and "Next: " .. (DATA.names[spot] or spot) or ""
end
function Q.tip(p, id)
    local acc = S.account(p)
    if not DATA.tips[id] or table.find(acc.told, id) then return end
    table.insert(acc.told, id)
    S.touch(p, "acc")
    S.toast(p, DATA.tips[id], "tip")
end
function Q.closed(p, stop)
    local rule, char = DATA.closed[stop], S.char(p)
    if not rule or not char or char.level >= OPEN_ALL_LEVEL or char.level >= rule.level or rule.quest and done_set(p)[rule.quest] then return "" end
    return "Closed for now. " .. rule.hint
end

-- What happened --------------------------------------------------------------------------------------------------------------------------------
local floor_at = {}
function Q.bump(p, counter, n, detail)
    local char = S.char(p)
    if not char then return end
    n = n or 1
    local flags = char.flags
    if counter == "stop_used" then counter = "visit_" .. tostring(detail) end
    if counter == "visit_book" then
        flags.book_new = nil
        flags.book_seen, flags.visit_book = 1, 1
    elseif counter == "floor_cleared" then
        -- The chest reports it as well as the dungeon may: one floor counts once.
        if (floor_at[p] or -60) + 20 > game.time() then return end
        floor_at[p] = game.time()
        if type(detail) == "table" and detail.theme and detail.floor and (detail.deep or 0) == 0 then char.floors[detail.theme] = math.max(char.floors[detail.theme] or 0, detail.floor) end
        S.call("skillbook", "floor", p)
        if (type(detail) == "table" and detail.party or require("party").of(p).size) > 1 then flags.party_floors = (flags.party_floors or 0) + 1 end
    elseif counter == "duels_won" then S.call("skillbook", "deed", p, "duel_wins", n)
    elseif counter == "lessons_done" and detail then flags["lesson_" .. detail] = 1
    elseif counter == "survivors_best_seconds" then flags[counter] = math.max(flags[counter] or 0, math.floor(n))
    elseif COUNTED[counter] then flags[counter] = (flags[counter] or 0) + math.max(math.floor(n), 0) end
    S.touch(p)
    dirty[p] = true
end
local Tour
function Q.start_tour(p) return Tour.start_tour(p) end
function Q.stop_tour(p) return Tour.stop_tour(p) end
function Q.page_tour(p) return Tour.page(p) end
function Q.start()
    Tour = require("quests_tour")
    lands()
    local ok, F = pcall(require, "fight")
    if not ok or type(F) ~= "table" or not F.on then return end
    F.on("ko", function(t)
        local id = t.boss and foe_of[t.unit]
        if not id then return end
        for _, f in F.all(t.place) do if f.player and S.char(f.player) then Q.beat(f.player, id) end end
    end)
end
local at = 0
function Q.tick(dt)
    Tour.tick(dt)
    at += dt
    if at < 0.5 then return end
    at = 0
    local Go = require("go")
    for _, p in game.players() do
        -- Gear, levels and the Kingdom change without a word: looked at every few seconds, each player in another half second.
        if Go.place(p) == "castle" and S.char(p) and (dirty[p] or (math.floor(game.time() * 2) + p) % 6 == 0) then dirty[p] = nil Q.refresh(p) end
    end
end
function Q.leave(p) dirty[p] = nil floor_at[p] = nil Tour.leave(p) end
return Q
