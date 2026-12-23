-- world: none
-- The way round the courtyard: the first steps of a new family (one line and an arrow each), the Helper's Kingdom tour with a card at every stop, the arrow to
-- the tracked quest's stop, and the tips a moment calls for.
-- Tour.start_tour(p) (the Helper's "Kingdom tour" button), Tour.stop_tour(p), Tour.page(p) -> {name, text, done, total, stops = {{id, title, hint, done}}}
local DB = require("db")
local S = require("sheet")
local Q = require("quests")
local DATA = require("quests_data")
local Tour = {NAME = "Kingdom", TEXT = "What to do in your Kingdom: the Armory, the shops, the Trainer, the pen, the Dungeon, the Open World, Survive and playing with friends."}
local TEXT = DATA.tour
local STOPS, FIRST = DB.get("tutorial/kingdom_tour").stops, {}
for _, s in STOPS do if s.first_step > 0 then table.insert(FIRST, s) end end
-- What is different here from the original's Pit.
for _, s in STOPS do
    if s.id == "duel_pit" then
        s.intro = "The Duel Pit is one against one, first to two rounds: against a friend, or against a ready-made fighter of any level. No rewards, no losses, just a duel to settle who is better. It is always open. Press {use} by the Pit Marshal to step in."
        s.hint = "Duel a friend or a ready-made fighter, no rewards."
    end
end
table.sort(FIRST, function(a, b) return a.first_step < b.first_step end)
local walks = {}     -- p -> {first = n} or {index = n} or {card = true}
local shown = {}     -- p -> what the arrow says now
local PEN = {x = -42, z = 8.4}

local function done(p) return S.account(p).tour end
local function mark(p, id)
    if done(p)[id] then return end
    done(p)[id] = true
    S.touch(p, "acc")
end
local function closed(p, stop) return Q.closed(p, stop.spot) ~= "" end
local function ask(p, title, text, choices, fn) return S.call("ui", "ask", p, title, text, choices, fn) end
local function spots() local ok, m = pcall(require, "castle_layout") return ok and m.spots or {} end
local function pos_of(spot)
    if spot == "pen" then return PEN, 7 end
    local s = spots()[spot]
    if not s then return nil end
    return {x = s.x, y = s.y or 0, z = s.z}, s.reach + 1
end
local function next_stop(p, from)
    for i = from, #STOPS do if not closed(p, STOPS[i]) then return i end end
    return nil
end
local function finish(p)
    walks[p] = nil
    local note = ""
    for id in DATA.closed do if Q.closed(p, id) ~= "" then note = "\n\nSome places still show a CLOSED board. They open by themselves as you play: walk up to one and it tells you what it waits for." end end
    ask(p, TEXT.finish_title, TEXT.finish .. note, {{TEXT.finish_go, main = true}})
end
local function walk(p, from)
    local i = next_stop(p, from)
    if not i then return finish(p) end
    walks[p] = {index = i}
    S.toast(p, "Kingdom tour: " .. STOPS[i].instruction, "tip")
end
function Tour.start_tour(p)
    local first
    for i, s in STOPS do if not closed(p, s) and not done(p)[s.id] then first = i break end end
    if done(p).welcomed then return walk(p, first or 1) end
    walks[p] = nil
    ask(p, TEXT.welcome_title, TEXT.welcome, {{TEXT.welcome_go, main = true}, {TEXT.welcome_skip}}, function(n)
        mark(p, "welcomed")
        if n == 1 then walk(p, first or 1) else S.toast(p, TEXT.skipped, "tip") end
    end)
end
function Tour.stop_tour(p) walks[p] = nil end
function Tour.page(p)
    local rows, n = {}, 0
    for i, s in STOPS do
        if done(p)[s.id] then n += 1 end
        rows[i] = {id = s.id, title = s.title, hint = s.hint, done = done(p)[s.id] == true}
    end
    return {name = Tour.NAME, text = Tour.TEXT, done = n, total = #STOPS, stops = rows, walking = walks[p] ~= nil and not walks[p].first}
end

local function card(p, s, i)
    walks[p] = {card = true}
    local n, total = 0, 0
    for k, x in STOPS do if not closed(p, x) then total += 1 if k <= i then n += 1 end end end
    ask(p, s.title, "Kingdom tour, " .. n .. " of " .. total .. "\n\n" .. string.gsub(s.intro, "{use}", "X"), {{"Continue", main = true}, {"Leave the tour"}}, function(c)
        mark(p, s.id)
        if c == 1 then walk(p, i + 1) else walks[p] = nil end
    end)
end
-- The stop to walk to and the words beside the arrow.
local function target(p, here)
    local w = walks[p]
    if w and w.card then return nil end
    if w and w.first then
        while FIRST[w.first] and (done(p)[FIRST[w.first].id] or closed(p, FIRST[w.first])) do w.first += 1 end
        local s = FIRST[w.first]
        if not s then walks[p] = nil return target(p, here) end
        if here(s.spot) then
            mark(p, s.id)
            if s.spot == "gatekeeper" then S.toast(p, TEXT.first_steps_last, "tip") end
            return target(p, here)
        end
        return s.spot, TEXT.first_steps .. " " .. w.first .. " of " .. #FIRST .. ": " .. s.title .. ". " .. s.hint
    end
    if w then
        local s = STOPS[w.index]
        if here(s.spot) then card(p, s, w.index) return nil end
        return s.spot, "Kingdom tour: " .. s.title
    end
    return Q.guide(p)
end
local function look(p)
    local e, char = game.entity(p), S.char(p)
    if not e then return end
    local function here(spot)
        local at, reach = pos_of(spot)
        return at ~= nil and (e.pos.x - at.x) ^ 2 + (e.pos.z - at.z) ^ 2 <= reach * reach
    end
    if not done(p).offered then
        mark(p, "offered")
        walks[p] = {first = 1}
    end
    if here("pen") and not done(p).pen then mark(p, "pen") end
    local spot, text = target(p, here)
    local at = spot and pos_of(spot)
    if at and here(spot) then at = nil end
    local key = at and spot .. text or ""
    if shown[p] ~= key then
        shown[p] = key
        S.call("ui", "guide", p, at or nil, text)
    end
    if walks[p] then return end
    if S.free_points(char) > 0 then Q.tip(p, "level_waiting")
    elseif here("feast") then Q.tip(p, "first_feast")
    elseif here("throne") then Q.tip(p, "throne_door")
    else for _, y in {"work_farm", "work_lumber", "work_quarry", "hearth"} do if here(y) then Q.tip(p, "first_work") end end end
end
local at = 0
function Tour.tick(dt)
    at += dt
    if at < 0.5 then return end
    at = 0
    local Go = require("go")
    for _, p in game.players() do
        if Go.place(p) == "castle" and S.char(p) then
            if not S.call("ui", "is_open", p) then look(p) end
        elseif shown[p] and shown[p] ~= "" then
            shown[p] = nil
            S.call("ui", "guide", p, nil)
        end
    end
end
function Tour.leave(p) walks[p] = nil shown[p] = nil end
return Tour
