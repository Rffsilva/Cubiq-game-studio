-- The developer menu (F3, or from the pause menu): try anything at once,
-- without collecting it first. Nothing here is kept between starts.
-- world: none
--
-- Every button of assets/ui/dev.glass is one entry of a list made here; its id
-- is "list_number", so what a click does stands next to what the button says.

local on_server = require("on_server")
local sound = require("sound")
local kit = require("kit/core")
local health = require("kit/health")
local items = require("items")
local bag = require("bag")
local land = require("land")
local classes = require("classes")
local combat = require("combat")
local spells = require("spells")
local suits = require("suits")
local town = require("town")
local raid = require("raid")
local bosses = require("bosses")
local city = require("city")
local zombies = require("zombies")

local M = {}

M.ON = true -- false: the game has no developer menu at all

local I, B = items.I, items.B
local DAY = 14 -- minutes in a day, as in main
local FLY = 22 -- metres a second
local EACH = 48 -- items on one page of a group

local host = {}
local mine = {} -- player -> what they have switched on

local function of(p)
    local d = mine[p]
    if not d then
        d = { page = "player", group = 1, at = 1, speed = 1, many = 1, share = 100, note = "" }
        mine[p] = d
    end
    return d
end

---------------------------------------------------------------- who, and what the others ask

-- Only whoever started the game; friends who came in may not.
function M.allowed(p)
    if not M.ON or on_server then
        return false
    end
    local first = p
    for _, q in game.players() do
        first = math.min(first, q)
    end
    return first == p
end

function M.is_open(p)
    return host.st ~= nil and host.st(p).menu == "dev"
end

local function on(p, key)
    return mine[p] ~= nil and mine[p][key] == true
end

function M.god(p)
    return on(p, "god") or (mine[p] ~= nil and M.is_open(p) and #game.players() == 1)
end

function M.free(p) -- crafting costs nothing
    return on(p, "free")
end

function M.quick(p) -- blocks break at a touch
    return on(p, "quick")
end

health.filter(function(id, amount)
    return if mine[id] and M.god(id) then 0 else amount
end)

---------------------------------------------------------------- small help

local function note(p, text)
    of(p).note = text
end

local function data(p, key)
    return (host.data or game.data)(p, key)
end

local function set_data(p, key, value)
    (host.set_data or game.set_data)(p, key, value)
end

local function big(word)
    return string.upper(string.sub(word, 1, 1)) .. string.sub(word, 2)
end

-- As much of a thing as asked, a stack at a time. False: the bag is full.
local function give(p, id, n)
    local s = host.st(p)
    while n > 0 do
        local k = math.min(n, I[id].max)
        if bag.put(table.clone(s.inv), 1, 36, { id = id, n = 1 }) then
            return false
        end
        host.give(p, id, k)
        n -= k
    end
    return true
end

local function give_all(p, list, name)
    for _, one in list do
        if I[one[1]] and not give(p, one[1], one[2]) then
            note(p, "The bag is full: not everything fitted.")
            return
        end
    end
    note(p, name .. " in the bag.")
end

---------------------------------------------------------------- going somewhere

-- A dry place with room to stand, as near to x, z as there is one.
local function landing(x, z)
    local wet
    for r = 0, 12 do
        for a = 0, if r == 0 then 0 else 7 do
            local cx = math.floor(x + math.cos(a * math.pi / 4) * r * 2) + 0.5
            local cz = math.floor(z + math.sin(a * math.pi / 4) * r * 2) + 0.5
            local y = host.ground(cx, cz)
            if y then
                local at = { x = cx, y = y + 0.1, z = cz }
                local under = game.voxel({ x = cx, y = y - 0.3, z = cz })
                if under and combat.room(at) then
                    if under ~= "water" and game.voxel({ x = cx, y = y + 0.4, z = cz }) ~= "water" then
                        return at
                    end
                    wet = wet or at
                end
            end
        end
    end
    return wet
end

local function go(p, to, name, exact)
    local e = game.entity(p)
    if not to or not e then
        note(p, name .. " is not there yet.")
        return
    end
    local at = if exact and combat.room(to) then to else landing(to.x, to.z)
    if not at then
        note(p, "There is no safe ground at " .. name .. ".")
        return
    end
    of(p).back = { x = e.pos.x, y = e.pos.y + 0.05, z = e.pos.z }
    suits.let_go(p)
    combat.soften(p, 4)
    game.move(p, at)
    local s = host.st(p)
    s.last_y, s.fallen = nil, nil
    host.close(p)
    host.hint(p, name .. ".", 3)
end

-- The nearest land of one kind: rings around the player, a little each tick.
local function find_biome(p, name)
    local e = game.entity(p)
    if not e then
        return
    end
    local d = of(p)
    d.search = (d.search or 0) + 1
    local turn, from, r = d.search, e.pos, 0
    note(p, "Looking for " .. name .. "...")
    local function look()
        if mine[p] ~= d or d.search ~= turn then
            return
        end
        local start = game.clock()
        while game.clock() - start < 5 do
            local n = math.max(1, math.floor(r * 2 * math.pi / 32))
            for k = 1, n do
                local a = k / n * 2 * math.pi
                local x, z = from.x + math.cos(a) * r, from.z + math.sin(a) * r
                if game.biome(x, z) == name and not city.at(x, z, 12) then
                    local y = game.ground(x, z)
                    if y and y > 0.5 then
                        go(p, { x = x, y = y, z = z }, big(name))
                        return
                    end
                end
            end
            r += 32
            if r > 3200 then
                note(p, "No " .. name .. " within 3 km.")
                M.show(p)
                return
            end
        end
        game.after(0, look)
    end
    look()
end

---------------------------------------------------------------- creatures

-- n places on the ground in front of a player.
local function in_front(p, n)
    local e = game.entity(p)
    local aim = game.aim(p) or { x = 1, y = 0, z = 0 }
    local f = combat.flat(aim)
    local list = {}
    for i = 1, n do
        local side = (i - (n + 1) / 2) * 1.8
        local far = 5.5 + 3 * game.random() -- not all in one another
        local x, z = e.pos.x + f.x * far - f.z * side, e.pos.z + f.z * far + f.x * side
        local y = host.ground(x, z)
        if not y or math.abs(y - e.pos.y) > 6 then
            -- under a roof or below ground: the floor there, else beside the player
            local hit = game.raycast({ x = x, y = e.pos.y + 1.5, z = z }, { x = 0, y = -1, z = 0 }, 12)
            y = hit and hit.point.y
        end
        local at = { x = x, y = (y or e.pos.y) + 0.05, z = z }
        if not combat.room(at) then
            at = { x = e.pos.x + f.x * 2, y = e.pos.y + 0.1, z = e.pos.z + f.z * 2 }
        end
        table.insert(list, at)
    end
    return list
end

-- One of the dead. In a dead city it is one of the crowd; elsewhere it walks as the night's creatures do.
local function spawn_zombie(kind, at)
    local c = city.at(at.x, at.z)
    if c and c.ready and zombies.put and zombies.put(c, kind, at) then
        return
    end
    local k = zombies.KINDS[kind]
    game.spawn({
        kind = "zombie", name = k.name, pos = at, rig = k.rig or city.LIST[1].zombie, scale = k.scale, script = "kit/enemy",
        props = { damage = k.damage, max_hp = k.hp, sight = 30, needs_sight = false, hit_every = k.every, reach = k.reach or 1.5, points = 0, stomp = false, run = k.speed > 3 },
    })
end

local FOES = { "gloomling", "rattler", "puffcap", "warden", "zombie" }

local function remove_foes(p)
    local n = 0
    for _, d in bosses.LIST do
        if bosses.fights[d.id] and bosses.stop then
            bosses.stop(d.id)
            n += 1
        end
    end
    for _, kind in FOES do
        for _, id in game.entities(kind) do
            if not zombies.all[id] then
                game.remove(id)
                n += 1
            end
        end
    end
    -- the dead of a city are counted by it, so they fall instead
    for id in table.clone(zombies.all) do
        game.damage(id, 99999)
        n += 1
    end
    note(p, n .. (if n == 1 then " creature" else " creatures") .. " gone.")
end

local still = false
game.every(0.5, function()
    if not still then
        return
    end
    local till = game.time() + 1
    for _, kind in { "gloomling", "rattler", "puffcap", "warden", "zombie", "animal", "boss" } do
        for _, id in game.entities(kind) do
            if combat.FOES[kind] then
                combat.slow(id, 0, 1) -- so that there is a state to change
                local ill = combat.status(id)
                if ill then
                    ill.stun = math.max(ill.stun, till)
                end
            end
            game.set_prop(id, "busy_until", till)
            game.stop(id)
            pcall(game.movement_effect, id, "dev_still", { stun = true }, 1)
        end
    end
end)

-- A boss by itself: nobody else has to be beaten first.
local function wake(p, d)
    local lair = bosses.lair(d.id)
    if not lair then
        note(p, d.name .. " has no lair here.")
        return
    end
    for _, other in bosses.LIST do
        if bosses.fights[other.id] and bosses.stop then
            bosses.stop(other.id)
        end
    end
    local share = of(p).share
    go(p, { x = lair.pos.x, y = lair.pos.y + 0.1, z = lair.pos.z - 8 }, d.name, true)
    game.after(0.3, function()
        if not game.entity(p) then
            return
        end
        bosses.summon(p, d.id, true)
        local f = bosses.fights[d.id]
        if f and f.boss then
            game.set_prop(f.boss, "hp", d.hp * share / 100)
        end
    end)
end

---------------------------------------------------------------- the lists of buttons

-- name, on (picked out), run(p, right, shift); slots have icon and tip instead of a name
local function switch(key, name, about, after)
    return function(p)
        local d = of(p)
        return {
            name = name, on = d[key] == true, about = about,
            run = function()
                d[key] = not d[key]
                note(p, name .. (if d[key] then ": on." else ": off."))
                if after then
                    after(p, d)
                end
            end,
        }
    end
end

local function fly(p, d)
    if d.fly then
        if suits.of(p) then
            host.wear_suit(p, nil)
        end
        game.set_motion(p, { mode = "fly", speed = FLY * d.speed })
    else
        combat.soften(p, 6)
        game.set_motion(p, nil)
    end
end

local SWITCHES = {
    switch("god", "Cannot be hurt", "No blow, fall or drowning"),
    switch("fed", "No hunger", "Food and breath stay full"),
    switch("fly", "Fly", "Look and walk; Space climbs", fly),
    switch("free", "Free crafting", "Any recipe, for nothing"),
    switch("quick", "Mine at once", "One touch, and it drops"),
    switch("cool", "No cooldowns", "Skills and suits, always ready"),
}

local function clear_bag(p)
    local d = of(p)
    if (d.sure or 0) < game.time() then
        d.sure = game.time() + 4
        note(p, "Click again to empty the bag, armour too.")
        return
    end
    d.sure = nil
    local s = host.st(p)
    for i = 1, 40 do
        s.inv[i] = nil
    end
    s.dirty = true
    host.refresh(p)
    note(p, "The bag is empty.")
end

local BLOCKS = { "planks", "log", "stone", "stone_brick", "brick", "glass", "wool", "dirt", "sand", "slab", "stairs", "door", "lantern", "snow", "leaves" }
local KITS = {
    { "Starter tools", { { "stone_pick", 1 }, { "stone_axe", 1 }, { "stone_shovel", 1 }, { "stone_sword", 1 }, { "workbench", 1 }, { "kiln", 1 }, { "coal", 16 }, { "bread", 8 }, { "lantern", 16 } } },
    { "Iron", { { "iron_pick", 1 }, { "iron_axe", 1 }, { "iron_shovel", 1 }, { "iron_sword", 1 }, { "iron_helmet", 1 }, { "iron_plate", 1 }, { "iron_legs", 1 }, { "iron_boots", 1 }, { "bow", 1 }, { "arrow", 64 }, { "cooked_meat", 16 } } },
    { "Starstone", { { "star_pick", 1 }, { "star_axe", 1 }, { "star_shovel", 1 }, { "star_sword", 1 }, { "star_helmet", 1 }, { "star_plate", 1 }, { "star_legs", 1 }, { "star_boots", 1 }, { "tonic", 16 }, { "maul", 1 }, { "breach_charge", 16 } } },
    { "Builder's blocks", {} },
    { "Town supplies", { { "town_center", 1 }, { "log", 64 }, { "stone", 64 }, { "gold", 64 }, { "bread", 64 } } },
    { "Class weapons", {} },
    { "Boss trophies", {} },
}
for _, id in BLOCKS do
    table.insert(KITS[4][2], { id, 64 })
end
for _, c in classes.LIST do
    table.insert(KITS[6][2], { c.weapon, 1 })
end
local TROPHY = {}
for _, d in bosses.LIST do
    TROPHY[d.trophy] = true
    table.insert(KITS[7][2], { d.trophy, 1 })
end

local GROUPS = { { "Blocks" }, { "Things" }, { "Food" }, { "Tools" }, { "Armour" }, { "Class weapons" }, { "Trophies" } }
for _, g in GROUPS do
    g.list = {}
end
for _, id in items.ORDER do
    local t = I[id]
    local k = if TROPHY[id] then 7 elseif t.class then 6 elseif t.part then 5 elseif t.tool or t.uses then 4 elseif t.food then 3 elseif B[id] then 1 else 2
    table.insert(GROUPS[k].list, id)
end

local function marks(name, ids)
    return function(p)
        local list = {}
        for _, one in ids() do
            local done = data(p, one.key) and true or false
            table.insert(list, {
                name = one.name, on = done,
                run = function()
                    set_data(p, one.key, if done then nil else true)
                    if one.fresh and done then
                        one.fresh()
                    end
                    note(p, one.name .. (if done then ": undone, as new." else ": beaten."))
                end,
            })
        end
        table.insert(list, { name = "All beaten", run = function()
            for _, one in ids() do
                set_data(p, one.key, true)
            end
            note(p, "All " .. name .. " beaten.")
        end })
        table.insert(list, { name = "All as new", run = function()
            for _, one in ids() do
                set_data(p, one.key, nil)
                if one.fresh then
                    one.fresh()
                end
            end
            note(p, "All " .. name .. " as new.")
        end })
        return list
    end
end

local function ruin_marks()
    local list = {}
    for i, r in host.ruins() do
        table.insert(list, { key = r.key, name = "Ruin " .. i, fresh = function()
            r.woken = nil
        end })
    end
    return list
end

local function boss_marks()
    local list = {}
    for _, d in bosses.LIST do
        table.insert(list, { key = "won_" .. d.id, name = d.name })
    end
    return list
end

local function city_marks()
    local list = {}
    for _, c in city.LIST do
        table.insert(list, { key = "city_" .. c.id, name = c.name, fresh = function()
            c.free = nil
            for _, n in c.nests or {} do
                n.dead = nil
            end
        end })
    end
    return list
end

-- The day's pace is the world's, not one player's.
local pace = 1
local function hour(name, h)
    return { name = name, run = function(p)
        game.set_time_of_day(h, if pace == 0 then nil else DAY / pace)
        note(p, name .. ".")
    end }
end

local function set_pace(p, k, name)
    pace = k
    game.set_time_of_day(game.time_of_day() or 12, if k == 0 then nil else DAY / k)
    note(p, name .. ".")
end

-- Three lines at the left of the hud (dev_info_1 to 3 in hud.toml).
local function show_info(p, text)
    local lines = string.split(text or "", "\n")
    for i = 1, 3 do
        game.ui_set(p, "dev_info_" .. i, if text then lines[i] else nil)
    end
end

local LISTS = {
    sw = function(p)
        local list = {}
        for _, make in SWITCHES do
            table.insert(list, make(p))
        end
        return list
    end,
    sp = function(p)
        local d, list = of(p), {}
        for _, k in { 1, 2, 4 } do
            table.insert(list, { name = "Speed x" .. k, on = d.speed == k, run = function()
                d.speed = k
                game.end_movement_effect(p, "dev_speed")
                if k > 1 then
                    game.movement_effect(p, "dev_speed", { speed = k })
                end
                if d.fly then
                    fly(p, d)
                end
                note(p, "Speed x" .. k .. ".")
            end })
        end
        return list
    end,
    act = function(p)
        return {
            { name = "Heal", run = function()
                health.heal(p, 1000)
                combat.on_heal(p)
                note(p, "Full health.")
            end },
            { name = "Full food", run = function()
                host.st(p).food, host.st(p).air = 100, 100
                note(p, "Not hungry.")
            end },
            { name = "+1 level", run = function()
                host.xp(p, 100)
                note(p, "Level " .. (data(p, "xp") or 0) // 100 .. ".")
            end },
            { name = "+10 levels", run = function()
                host.xp(p, 1000)
                note(p, "Level " .. (data(p, "xp") or 0) // 100 .. ".")
            end },
        }
    end,
    bag = function(p)
        return { { name = if (of(p).sure or 0) > game.time() then "Really empty it?" else "Empty the bag", run = clear_bag } }
    end,

    gr = function(p)
        local d, list = of(p), {}
        for i, g in GROUPS do
            table.insert(list, { name = g[1], on = d.group == i, run = function()
                d.group, d.at = i, 1
            end })
        end
        return list
    end,
    kit = function()
        local list = {}
        for _, k in KITS do
            table.insert(list, { name = k[1], run = function(p)
                give_all(p, k[2], k[1])
                local t = town.towns[p]
                if k[1] == "Town supplies" and t then
                    for res in t.stock do
                        t.stock[res] += 2000
                    end
                    t.dirty = true
                    note(p, "In the bag, and 2000 of everything in the town's stores.")
                end
            end })
        end
        return list
    end,

    pl = function()
        return {
            { name = "Home", run = function(p)
                go(p, kit.vec(game.prop(p, "checkpoint")) or kit.vec(game.prop(p, "spawn_pos")), "Home", true)
            end },
            { name = "Hall of Oaths", run = function(p)
                local h = host.hall()
                go(p, h and { x = h.pos.x + 2, y = h.pos.y + 0.1, z = h.pos.z + 3 }, "The Hall of Oaths", true)
            end },
            { name = "Your town", run = function(p)
                local t = town.towns[p]
                if t and t.builds[1] then
                    go(p, town.door_of(t.builds[1], 3), "Your town")
                else
                    note(p, "You have no town yet: place a Town center first.")
                end
            end },
            { name = "Last place", run = function(p)
                if of(p).back then
                    go(p, of(p).back, "Back again", true)
                else
                    note(p, "You have not gone anywhere yet.")
                end
            end },
        }
    end,
    ru = function()
        local list = {}
        for i, r in host.ruins() do
            table.insert(list, { name = "Ruin " .. i, run = function(p)
                go(p, { x = r.pos.x, y = r.pos.y, z = r.pos.z + 9 }, "Ruin " .. i)
            end })
        end
        return list
    end,
    la = function()
        local list = {}
        for _, d in bosses.LIST do
            table.insert(list, { name = d.name, run = function(p)
                local lair = bosses.lair(d.id)
                go(p, lair and { x = lair.pos.x, y = lair.pos.y + 0.1, z = lair.pos.z - 8 }, d.name .. "'s lair", true)
            end })
        end
        return list
    end,
    ci = function()
        local list = {}
        for _, c in city.LIST do
            table.insert(list, { name = c.name, run = function(p)
                go(p, { x = c.at[1], y = 0, z = c.at[2] + city.S / 2 + 2 }, c.name) -- the first step of its terraces: always dry
            end })
        end
        return list
    end,
    bi = function()
        local list, seen = {}, { heart = true }
        for _, from in { bosses.LIST, city.LIST } do
            for _, d in from do
                if d.biome and not seen[d.biome] then
                    seen[d.biome] = true
                    table.insert(list, { name = big(d.biome), run = function(p)
                        find_biome(p, d.biome)
                    end })
                end
            end
        end
        return list
    end,

    tm = function()
        return { hour("Morning", 7), hour("Noon", 12), hour("Dusk", 18.5), hour("Midnight", 0) }
    end,
    ck = function()
        local list = {}
        for _, k in { { 0, "Time stands still" }, { 1, "Time as usual" }, { 20, "Time x20" } } do
            table.insert(list, { name = k[2], on = pace == k[1], run = function(p)
                set_pace(p, k[1], k[2])
            end })
        end
        return list
    end,
    we = function()
        return {
            { name = "Rain", run = function(p)
                host.rain(300)
                note(p, "Rain for five minutes.")
            end },
            { name = "Clear sky", run = function(p)
                host.rain(0)
                note(p, "The sky is clear.")
            end },
            { name = "Next day", run = function(p)
                local h = game.time_of_day() or 12
                if not (h >= 20 or h < 5) then
                    host.set_day(host.day() + 1) -- from a night, main counts the dawn itself
                end
                game.set_time_of_day(7, if pace == 0 then nil else DAY / pace)
                note(p, "Morning of the next day.")
            end },
            { name = "Raid the town", run = function(p)
                local t = town.towns[p]
                if not t or not t.builds[1] then
                    note(p, "You have no town yet: place a Town center first.")
                    return
                end
                note(p, raid.raid(t, 8) .. " raiders are on their way to the town.")
            end },
        }
    end,
    mr = marks("ruins", ruin_marks),
    mb = marks("bosses", boss_marks),
    mc = marks("cities", city_marks),

    many = function(p)
        local d, list = of(p), {}
        for _, n in { 1, 5 } do
            table.insert(list, { name = tostring(n) .. " at once", on = d.many == n, run = function()
                d.many = n
            end })
        end
        return list
    end,
    fo = function()
        local list = {}
        for _, kind in { "gloomling", "rattler", "puffcap" } do
            table.insert(list, { name = big(kind), run = function(p)
                for _, at in in_front(p, of(p).many) do
                    host.spawn_foe(kind, at)
                end
                note(p, of(p).many .. " x " .. big(kind) .. " in front of you.")
            end })
        end
        for _, kind in { "gloomling", "rattler" } do
            table.insert(list, { name = if kind == "rattler" then "Raider, bow" else "Raider", run = function(p)
                local t = town.towns[p]
                for _, at in in_front(p, of(p).many) do
                    if t and t.builds[1] and raid.one then
                        raid.one(t, kind, at)
                    else
                        host.spawn_foe(kind, at, false, 1, { raid = true })
                    end
                end
                note(p, if t then "Raiders, on their way to your town." else "Raiders. You have no town, so they come for you.")
            end })
        end
        return list
    end,
    zo = function()
        local list = {}
        for _, kind in { "walker", "runner", "spitter", "brute" } do
            if zombies.KINDS[kind] then
                table.insert(list, { name = zombies.KINDS[kind].name, run = function(p)
                    for _, at in in_front(p, of(p).many) do
                        spawn_zombie(kind, at)
                    end
                    note(p, of(p).many .. " x " .. big(kind) .. " in front of you.")
                end })
            end
        end
        return list
    end,
    an = function()
        local list = {}
        for _, kind in { "sheep", "pig", "cow", "chicken", "wolf" } do
            table.insert(list, { name = big(kind), run = function(p)
                for _, at in in_front(p, of(p).many) do
                    host.spawn_animal(kind, at)
                end
                note(p, of(p).many .. " x " .. big(kind) .. " in front of you.")
            end })
        end
        return list
    end,
    hp = function(p)
        local d, list = of(p), {}
        for _, n in { 100, 10 } do
            table.insert(list, { name = n .. "% health", on = d.share == n, run = function()
                d.share = n
            end })
        end
        return list
    end,
    bo = function()
        local list = {}
        for _, d in bosses.LIST do
            table.insert(list, { name = d.name, run = function(p)
                wake(p, d)
            end })
        end
        return list
    end,
    cx = function()
        return {
            { name = "Creatures stand still", on = still, run = function(p)
                still = not still
                bosses.still = still
                note(p, if still then "Nothing moves but you." else "They move again.")
            end },
            { name = "Remove all foes", run = remove_foes },
        }
    end,

    su = function(p)
        local list = {}
        for _, s in suits.LIST do
            table.insert(list, { icon = "i_su_" .. s.id, on = suits.of(p) == s, tip = s.name .. "\n" .. s.about .. "\n" .. s.space .. "\n" .. s.r, run = function()
                local d = of(p)
                if d.fly then
                    d.fly = false
                    fly(p, d)
                end
                local off = suits.of(p) == s
                host.wear_suit(p, if off then nil else s.id)
                note(p, s.name .. (if off then " taken off." else " on."))
            end })
        end
        return list
    end,
    cl = function(p)
        local list = {}
        for _, c in classes.LIST do
            table.insert(list, { icon = "i_" .. c.weapon, on = bag.count(host.st(p).inv, 1, 36, c.weapon) > 0, tip = c.label .. "\n" .. c.name .. ". " .. c.about, run = function()
                local s = host.st(p)
                if bag.count(s.inv, 1, 36, c.weapon) == 0 and not give(p, c.weapon, 1) then
                    note(p, "The bag is full.")
                    return
                end
                -- into the hand: change places with what is held
                for i = 1, 36 do
                    if s.inv[i] and s.inv[i].id == c.weapon then
                        s.inv[i], s.inv[s.sel] = s.inv[s.sel], s.inv[i]
                        break
                    end
                end
                s.dirty = true
                host.refresh(p)
                note(p, c.label .. " is in your hand.")
            end })
        end
        return list
    end,
    co = function(p)
        return { SWITCHES[6](p) }
    end,
    inf = function(p)
        return { switch("info", "Numbers on the screen", "", function(_, d)
            if not d.info then
                show_info(p, nil)
            end
        end)(p) }
    end,
}

local PAGES = {
    player = { "sw", "sp", "act", "bag" }, items = { "gr", "kit" }, go = { "pl", "ru", "la", "ci", "bi" }, world = { "tm", "ck", "we", "mr", "mb", "mc" },
    creatures = { "many", "fo", "zo", "an", "hp", "bo", "cx" }, suits = { "su", "cl", "co" }, info = { "inf" },
}

---------------------------------------------------------------- the numbers

local spent, worst, ticks, budget = 0, 0, 0, 50
local cost, slowest = 0, 0

local function numbers(p)
    local e = game.entity(p)
    if not e then
        return nil
    end
    local biome = game.biome(e.pos.x, e.pos.z) or "?"
    return string.format("%.1f  %.1f  %.1f   %s\nscript %.1f ms a tick, worst %.1f\n%d entities, %d land edits waiting", e.pos.x, e.pos.y, e.pos.z, biome, cost, slowest, #game.entities(), land.waiting() + city.waiting())
end

---------------------------------------------------------------- the screen

-- One list on the screen: a value or two for each button; those left over from before go.
local function put(p, key, list)
    local d = of(p)
    local count = d.count or {}
    d.count = count
    for i = 1, math.max(#list, count[key] or 0) do
        local b, name = list[i], "dev_" .. key .. "_" .. i
        if b and b.icon then
            game.ui_set(p, name, { icon = b.icon, tip = b.tip, on = b.on or nil })
        else
            game.ui_set(p, name, b and b.name)
            game.ui_set(p, name .. "_on", b and b.on or nil)
            game.ui_set(p, name .. "_about", b and b.about)
        end
    end
    count[key] = #list
end

function M.show(p)
    if not M.is_open(p) then
        return
    end
    local d = of(p)
    game.ui_set(p, "dev_page", d.page)
    game.ui_set(p, "dev_note", d.note)
    for _, key in PAGES[d.page] do
        put(p, key, LISTS[key](p))
    end
    if d.page == "items" then
        local list, out = GROUPS[d.group].list, {}
        local pages = math.max(1, math.ceil(#list / EACH))
        d.at = math.clamp(d.at, 1, pages)
        for i = (d.at - 1) * EACH + 1, math.min(#list, d.at * EACH) do
            local v = bag.view(bag.new(list[i], 1))
            table.insert(out, { icon = v.icon, tip = v.tip })
        end
        put(p, "it", out)
        game.ui_set(p, "dev_pages", pages)
        game.ui_set(p, "dev_at", d.at)
    elseif d.page == "info" then
        game.ui_set(p, "dev_numbers", numbers(p))
    end
end

function M.close(p)
    if M.is_open(p) then
        host.close(p)
    end
end

function M.toggle(p)
    if not M.allowed(p) or not host.st then
        return
    end
    local s = host.st(p)
    if s.menu == "dev" then
        host.close(p)
        return
    elseif s.restoring or health.is_dead(p) then
        return
    elseif s.menu then
        host.close(p)
    end
    s.menu = "dev"
    game.block_progress(p, 0)
    s.mining = nil
    of(p).note = ""
    host.refresh(p)
    M.show(p)
    game.ui(p, "dev")
    sound.to(p, "ui_click", 0.25)
end

-- A new world, or gone: everything off again.
function M.forget(p)
    local d = mine[p]
    if d and game.entity(p) then
        game.end_movement_effect(p, "dev_speed")
        if d.fly then
            game.set_motion(p, nil)
        end
        show_info(p, nil)
    end
    mine[p] = nil
end

game.on("control", function(p, name, down)
    if name == "dev" and down then
        M.toggle(p)
    end
end)

game.on("ui_click", function(p, id, _, button, shift)
    if not M.is_open(p) or not M.allowed(p) then
        return
    end
    if id == "close" then
        M.close(p)
        return
    end
    local d = of(p)
    local page = string.match(id, "^tab_(%a+)$")
    local key, n = string.match(id, "^(%a+)_(%d+)$")
    n = tonumber(n)
    if page and PAGES[page] then
        d.page, d.note = page, ""
    elseif id == "it_prev" then
        d.at -= 1
    elseif id == "it_next" then
        d.at += 1
    elseif key == "it" and d.page == "items" then
        local item = GROUPS[d.group].list[(d.at - 1) * EACH + n]
        if item then
            local many = if button == "right" or shift then I[item].max else 1
            note(p, if give(p, item, many) then many .. " " .. I[item].label .. "." else "The bag is full.")
        end
    elseif key and table.find(PAGES[d.page], key) then
        local b = LISTS[key](p)[n]
        if b then
            b.run(p, button == "right", shift)
        end
    else
        return
    end
    sound.to(p, "ui_click", 0.2)
    M.show(p)
end)

-- What is switched on stays on, whatever else the game does.
game.every(0.25, function()
    for p, d in mine do
        local s = host.st and game.entity(p) and host.st(p)
        if s and not s.restoring then
            if d.fed then
                s.food, s.air = 100, 100
            end
            if d.fly and s.menu ~= "town" then
                combat.soften(p, 1)
                local m = game.motion(p)
                if m and m.mode ~= "fly" and not combat.of(p).dash then
                    fly(p, d)
                end
            end
            if d.info then
                show_info(p, numbers(p))
            end
            if d.page == "info" and M.is_open(p) then
                game.ui_set(p, "dev_numbers", numbers(p))
            end
        end
    end
end)

game.on("leave", M.forget)

function M.setup(h)
    host = h
    DAY = h.day_minutes or DAY
    host.wear_suit = h.wear_suit or function(p, id)
        suits.wear(p, id)
        set_data(p, "suit", id)
        host.refresh(p)
    end
    -- a timer set in the last tick handler runs after all else: what is left then
    -- tells what the whole tick took
    local function measure()
        local used = math.max(0, budget - game.time_left())
        spent += used
        worst = math.max(worst, used)
        ticks += 1
        if ticks == 30 then
            cost, slowest = spent / ticks, worst
            spent, worst, ticks = 0, 0, 0
        end
    end
    game.on("tick", function()
        if next(mine) then
            game.after(0, measure)
        end
        for p, d in mine do
            if d.cool then
                local b, u = spells.book and spells.book(p), suits.state(p)
                if b then
                    for key in b.ready do
                        b.ready[key] = nil
                    end
                    b.gcd = 0
                    if b.class then
                        b.pools[b.class.id] = 100
                    end
                end
                if u then
                    u.ready = 0
                end
            end
        end
    end)
end

return M
