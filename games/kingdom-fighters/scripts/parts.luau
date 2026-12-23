-- world: none
-- Every part of the game, and the beat they run on.
--   Parts.all(fn, ...): calls Parts' `fn` wherever there is one. Parts.beat(i): drive1 to drive5 call it every tick, one of them does the work.
-- The engine stops a script for good after three ticks of more than 50 ms within ten seconds. On a slow computer that would
-- end the game, so five scripts share the beat: one that was cut short twice rests for ten seconds and the next goes on.
local Store = require("store")
local Parts = {}
local NAMES = {"look", "look_hero", "look_goblin", "look_skeleton", "look_orc", "look_troll", "look_demon", "look_dragonkin", "fx", "sound",
    "fight", "skills_fx", "uniques", "player", "foes", "boss", "sheet", "gear", "loot", "skillbook", "quests", "realm", "trades", "npcs",
    "camera", "castle", "dungeon", "lands", "survivor", "battle", "duel", "training", "tutorial", "hud", "ui"}
local mods = {}
for _, name in NAMES do
    local ok, m = pcall(require, name)
    if ok and type(m) == "table" then table.insert(mods, {name = name, m = m})
    elseif not string.find(tostring(m), "there is no script '" .. name .. "'", 1, true) then game.log("part switched off: " .. name .. ": " .. tostring(m)) end
end
function Parts.all(fn, ...)
    for _, x in mods do
        local f = x.m[fn]
        if f then
            local ok, err = pcall(f, ...)
            if not ok then game.log(x.name .. "." .. fn .. ": " .. tostring(err)) end
        end
    end
end

local COUNT, REST, MOST = 5, 10.5, 2
local cuts, busy, done, warming, tick = {}, nil, -1, true, 0
for i = 1, COUNT do cuts[i] = {} end
local function rested(i)
    local list, now = cuts[i], game.time()
    while list[1] and now - list[1] > REST do table.remove(list, 1) end
    return #list < MOST
end
function Parts.beat(i, dt)
    local now = game.time()
    if done == now then return end
    if busy then table.insert(cuts[busy], now) busy = nil end      -- it never came back: cut short
    if not rested(i) and i < COUNT then return end
    done, busy = now, i
    Parts.all("tick", dt)
    Store.tick(dt)
    tick += 1
    if warming and tick % 5 == 0 then warming = require("db").warm() end
    busy = nil
end
return Parts
