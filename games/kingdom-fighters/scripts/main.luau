-- Kingdom Fighters: starts every part and passes on what happens; the ticks come from drive1 to drive5 (see parts).
local Store = require("store")
local Party = require("party")
local Go = require("go")
local Parts = require("parts")
local SHARED, all = {"realm"}, Parts.all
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
    game.set_pointer({free = true, events = true, world_clicks = true}, p)
    if Store.join(p, SHARED) then all("kingdom_changed") end
    all("join", p, name)
end)
game.on("leave", function(p)
    Go.gone(p) -- the place pays out what was won before the parts save and forget the player
    all("leave", p)
    Store.flush(p)
    Party.gone(p)
end)
game.on("action", function(...) all("action", ...) end)
game.on("control", function(...) all("control", ...) end)
game.on("ui_click", function(...) all("click", ...) end)
game.on("chat", function(...) all("chat", ...) end)
