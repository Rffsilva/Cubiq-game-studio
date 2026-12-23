-- Kingdom Fighters: loads every part, passes on what happens.
local Store = require("store")
local Party = require("party")
local Go = require("go")
local NAMES = {"look", "look_hero", "look_goblin", "look_skeleton", "look_orc", "look_troll", "look_demon", "look_dragonkin", "fx", "sound",
    "fight", "skills_fx", "uniques", "player", "foes", "boss", "sheet", "gear", "loot", "skillbook", "quests", "realm", "trades", "npcs",
    "castle", "dungeon", "lands", "survivor", "battle", "duel", "training", "tutorial", "hud", "ui"}
local SHARED = {"realm"}
local mods = {}
for _, name in NAMES do
    local ok, m = pcall(require, name)
    if ok and type(m) == "table" then table.insert(mods, {name = name, m = m})
    elseif not string.find(tostring(m), "there is no script '" .. name .. "'", 1, true) then game.log("part switched off: " .. name .. ": " .. tostring(m)) end
end
local function all(fn, ...)
    for _, x in mods do
        local f = x.m[fn]
        if f then
            local ok, err = pcall(f, ...)
            if not ok then game.log(x.name .. "." .. fn .. ": " .. tostring(err)) end
        end
    end
end

game.set_limits{saved_values = 65536, screen_values = 4096}
game.set_digging(false)
game.set_fall_limit(0)
game.set_movement{walk = 5.2, run = 5.2, jump = 0, step = 0.6}
local KEYS = {
    jump = false, run = false, primary = false, secondary = false, inventory = false, drop = false, own_menu = true, interact = false,
    key1 = false, key2 = false, key3 = false, key4 = false, key5 = false, key6 = false, key7 = false, key8 = false, key9 = false, key0 = false,
    controls = {combo = {"J", "MouseLeft"}, unique = {"K", "MouseRight"}, special1 = "Q", special2 = "E", special3 = "F", super = {"R", "I"},
        dodge = "Space", use = {"X", "P", "Enter"}, character = {"C", "Tab"}, map = "M", order = "T"},
}
all("start")
game.on("join", function(p, name)
    game.set_keys(KEYS, p)
    game.set_inventory(p, false)
    game.set_camera({view = "third", distance = 13, height = 0.4, pitch = -52, yaw = -90, hide_within = 0}, p)
    game.set_pointer({free = true, events = true, world_clicks = true}, p)
    if Store.join(p, SHARED) then all("kingdom_changed") end
    all("join", p, name)
end)
game.on("leave", function(p)
    Store.flush(p)
    all("leave", p)
    Go.gone(p)
    Party.gone(p)
end)
game.on("tick", function(dt)
    all("tick", dt)
    Store.tick(dt)
end)
game.on("action", function(...) all("action", ...) end)
game.on("control", function(...) all("control", ...) end)
game.on("ui_click", function(...) all("click", ...) end)
game.on("chat", function(...) all("chat", ...) end)
