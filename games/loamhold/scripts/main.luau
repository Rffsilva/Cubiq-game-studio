-- Loamhold: dig, craft, build, farm and fight your way to the Warden.
-- world: main
--
-- Hold left click  : mine the block you look at; click: strike a creature
-- Right click      : place or use what you hold; open stations; hold to eat or draw a bow
-- E or I           : inventory and crafting     Q: drop one     1 to 9, wheel: pick
-- With a class weapon in the hand, 1 to 5 are its skills and left click strikes
-- (classes.luau, spells.luau, combat.luau).
-- A suit (put on in the inventory) changes how Space, Shift and R move you
-- (suits.luau).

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
local nodes = require("nodes")
local town = require("town")
local overview = require("overview")
local raid = require("raid")
local bosses = require("bosses")
local gear = require("gear")
local moves = require("moves")
local city = require("city")
local zombies = require("zombies")
local saves = require("saves")
local lands = require("lands")
local worlds = require("worlds")
local heroes = require("heroes")
local title = require("title")
local aiming = require("aim")
local dev = require("dev")
local feel = require("feel")
local on_server = require("on_server")
local guide = require("guide")
local foes = require("foes")
local I, B = items.I, items.B

game.set_digging(false) -- the engine's fine-voxel digging is replaced by blocks
game.set_fall_limit(0) -- a block stays where it was put
game.set_movement({ jump = 1.235, gravity = 24, walk = 4.4, run = 6.4 })
kit.screen("hud")
health.settings.regen = 0 -- food heals instead
health.settings.respawn_time = 3

local REACH = 5
local DAY_MINUTES = 14
local BAG = 36 -- slots 1 to 9 are the hotbar
local SLOTS = 40 -- 37 to 40: helmet, chestplate, leggings, boots
local KEYS = { key0 = { "R", "0" }, own_menu = true, controls = { dev = "F3" } }

---------------------------------------------------------------- players

local state = {}

local function st(p)
    local s = state[p]
    if not s then
        s = { inv = {}, grid = {}, keys = {}, sel = 1, food = 100, air = 100, next_hit = 0 }
        state[p] = s
    end
    return s
end

local function hint(p, text, seconds)
    local s = st(p)
    s.hint_turn = (s.hint_turn or 0) + 1
    local turn = s.hint_turn
    game.ui_set(p, "hint", text)
    game.after(seconds or 3, function()
        if state[p] and state[p].hint_turn == turn then
            game.ui_set(p, "hint", nil)
        end
    end)
end

local function held(p)
    local s = st(p)
    return s.inv[s.sel]
end

local function lower(id)
    return string.lower(I[id].label)
end

-- A player can have 256 saved values: of the many things made and placed only
-- those the quest asks for are kept, the rest is only counted.
local KEPT = { made_planks = true, made_pick = true, placed_workbench = true, placed_kiln = true, placed_lantern = true }

local function flag(p, key)
    if not KEPT[key] and (string.match(key, "^made_") or string.match(key, "^placed_") or string.match(key, "^cast_")) then
        local s = st(p)
        s.did = s.did or {}
        if not s.did[key] then
            s.did[key] = true
            saves.set_data(p, key, nil)
            game.track(key, p)
        end
        return
    end
    if not saves.data(p, key) then
        saves.set_data(p, key, true)
        game.track(key, p)
    end
end

---------------------------------------------------------------- what the screen shows


local function armour_cut(p)
    local cut = 0
    for i = BAG + 1, SLOTS do
        local a = st(p).inv[i]
        cut += if a then I[a.id].cut else 0
    end
    return cut
end

local function show_vitals(p)
    local s = st(p)
    local max = health.max(p)
    local h = math.max(0, health.get(p))
    game.ui_set(p, "life", 100 * h / max)
    game.ui_set(p, "life_t", math.ceil(h) .. " / " .. math.floor(max))
    game.ui_set(p, "fed", math.clamp(s.food, 0, 100))
    game.ui_set(p, "air", if s.air < 100 then math.floor(s.air) else nil)
end

-- What is in the hand, seen by the player.
-- What gives light in the hand: { metres, colour, strength, flicker }.
local LAMPS = {
    lantern = { 11, "#ffc680", 2.2, 0.15 }, wall_lantern = { 11, "#ffc680", 2.2, 0.15 }, glowshard = { 8, "#8fe8ff", 1.6, 0 }, hollow_lantern = { 7, "#8dff6a", 1.2, 0.3 },
}

local function show_hand(p)
    local s = st(p)
    local it = held(p)
    local id = if it then it.id else ""
    spells.wield(p, id)
    local shape = combat.shape(p)
    local paws = shape and shape.arm or nil
    local arm = paws or combat.of(p).arm or game.prop(p, "arm") or "arm_wayfarer"
    if s.in_hand ~= id or s.arm ~= arm then
        s.in_hand, s.arm = id, arm
        if s.lamp then
            game.unmark(s.lamp)
            s.lamp = nil
        end
        local glow = LAMPS[id]
        if glow then
            s.lamp = game.light(p, glow[1], { color = glow[2], strength = glow[3], flicker = glow[4], height = 1.2, side = 0.4, ahead = 0.4 })
        end
        local model, how = gear.in_hand(if it and not paws then id else nil)
        game.hold(p, model, arm, how)
        s.name_turn = (s.name_turn or 0) + 1
        local turn = s.name_turn
        game.ui_set(p, "sel_name", if it then I[id].label else nil)
        game.after(2, function()
            if state[p] and state[p].name_turn == turn then
                game.ui_set(p, "sel_name", nil)
            end
        end)
    end
    -- what everyone else sees: the item in the hand, the armour worn
    local animal = false
    for _, b in combat.of(p).buffs do
        animal = animal or (b.rig ~= nil and not heroes.is_person(b.rig))
    end
    local inv = s.inv
    local function id_at(i)
        return if inv[i] then inv[i].id else nil
    end
    gear.show(p, if it then id else nil, { id_at(BAG + 1), id_at(BAG + 2), id_at(BAG + 3), id_at(BAG + 4) }, animal, suits.of(p) ~= nil)
end

local affords -- below

local function refresh(p)
    local s = st(p)
    for i = 1, if s.menu then BAG else 9 do
        game.ui_set(p, "s" .. i, bag.view(s.inv[i], i == s.sel and not s.menu))
    end
    show_hand(p)
    game.ui_set(p, "armor", if s.menu ~= "bag" then (armour_cut(p) > 0 and math.round(armour_cut(p) * 100) or nil) else nil)
    if not s.menu then
        return
    end
    game.ui_set(p, "cur", bag.view(s.cur))
    if s.menu == "bag" then
        local on = suits.of(p)
        for i, suit in suits.LIST do
            game.ui_set(p, "u" .. i, {
                icon = "i_su_" .. suit.id, on = on == suit,
                tip = suit.name .. "\n" .. suit.about .. "\n" .. suit.space .. "\n" .. suit.r .. "\n" .. (if on == suit then "Click to take it off" else "Click to wear it"),
            })
        end
        for i = 1, 4 do
            local a = s.inv[BAG + i]
            game.ui_set(p, "a" .. i, if a then bag.view(a) else { icon = "i_ui_" .. items.PARTS[i], tip = "Put a " .. ({ "helmet", "chestplate", "pair of leggings", "pair of boots" })[i] .. " here" })
        end
        local cut = armour_cut(p)
        game.ui_set(p, "guard", if cut > 0 then "Armour turns away " .. math.round(cut * 100) .. "%" else "No armour on")
    end
    if s.menu == "bag" or s.menu == "bench" then
        for i = 1, 9 do
            game.ui_set(p, "g" .. i, bag.view(s.grid[i]))
        end
        local r = items.match(s.grid)
        s.recipe = r
        game.ui_set(p, "res", if r then bag.view(bag.new(r.out, r.n)) else nil)
        for i, b in items.RECIPES do
            local names = {}
            for id, n in b.cost do
                table.insert(names, n .. " " .. lower(id))
            end
            table.sort(names)
            local here = b.hand or s.menu == "bench" or dev.free(p)
            local can = here and affords(p, b.cost)
            game.ui_set(p, "b" .. i, {
                icon = "i_" .. b.out, count = b.n, dim = not can,
                tip = I[b.out].label .. "\n" .. table.concat(names, ", ") .. (if not here then "\nMade at a workbench" elseif can then "\nClick to make" else "\nNot enough yet"),
            })
        end
    elseif s.menu == "chest" then
        for i = 1, 27 do
            game.ui_set(p, "c" .. i, bag.view(s.chest[i]))
        end
    elseif s.menu == "kiln" then
        local k = s.kiln
        for i, name in { "kin", "kfuel", "kout" } do
            game.ui_set(p, name, bag.view(k[i]))
        end
        game.ui_set(p, "kburn", if k.burn > 0 then math.ceil(100 * k.burn / math.max(k.full, 1)) else 0)
        game.ui_set(p, "kdone", math.floor(100 * k.done / items.SMELT_TIME))
    end
end

---------------------------------------------------------------- things lying in the world

local drops, drop_count = {}, 0

-- Where something let go at pos comes to rest.
local function rest_of(pos)
    local hit = game.hit_scan({ x = pos.x, y = pos.y + 0.2, z = pos.z }, { x = 0, y = -1, z = 0 }, 60, game.players())
    while hit and hit.id do
        hit = game.hit_scan({ x = pos.x, y = hit.point.y - 0.05, z = pos.z }, { x = 0, y = -1, z = 0 }, 60, game.players())
    end
    return if hit then hit.point.y else pos.y
end

local LIFT = 0.32 -- things float above the grass, not in it
local function spill(stack, pos, wait, push)
    if drop_count >= 160 then
        return
    end
    local at = { x = pos.x + (push and push.x or (game.random() - 0.5) * 0.5), y = pos.y, z = pos.z + (push and push.z or (game.random() - 0.5) * 0.5) }
    local flat = not B[stack.id] or stack.id == "door"
    local id = game.spawn({
        kind = "drop", name = I[stack.id].label, pos = at, model = "i_" .. stack.id, hover = true,
        scale = if stack.id == "bed" then 0.26 elseif flat then 0.62 else 0.36, size = { x = 0.25, y = 0.25, z = 0.25 },
    })
    drop_count += 1
    drops[id] = { stack = stack, at = at, fall = -2.6, floor = rest_of(at) + LIFT, ready = game.time() + (wait or 0.45), ends = game.time() + 300 }
    feel.glow(id, stack.id)
end

-- What a player's look and click go past: themselves, their wolf, and what lies
-- about, so a dropped log never hides the block behind it.
local function past(p, eye)
    local s, list = st(p), { p }
    for _, id in { s.wolf or 0, s.satchel or 0 } do
        if id ~= 0 and game.entity(id) then
            table.insert(list, id)
        end
    end
    if drop_count > 0 then
        for id, d in drops do
            if math.abs(d.at.x - eye.x) < 7 and math.abs(d.at.z - eye.z) < 7 and #list < 60 then
                table.insert(list, id)
            end
        end
    end
    return list
end

-- Put things in the bag; what does not fit lands at their feet.
local function give(p, id, n, left)
    local s = st(p)
    local rest = bag.put(s.inv, 1, BAG, bag.new(id, n, left))
    s.dirty = true
    if rest then
        local e = game.entity(p)
        if e then
            spill(rest, { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z }, 2)
        end
    end
    refresh(p)
end

local function count(p, id)
    return bag.count(st(p).inv, 1, BAG, id)
end

local function take(p, id, n)
    local s = st(p)
    local ok = bag.take(s.inv, 1, BAG, id, n or 1)
    if ok then
        s.dirty = true
        refresh(p)
    end
    return ok
end

-- Use up one of the stack in the hand.
local function use_held(p)
    local s = st(p)
    local it = s.inv[s.sel]
    if it then
        it.n -= 1
        if it.n <= 0 then
            s.inv[s.sel] = nil
        end
        s.dirty = true
        refresh(p)
    end
end

function affords(p, cost)
    if dev.free(p) then
        return true
    end
    for id, n in cost do
        if count(p, id) < n then
            return false
        end
    end
    return true
end

game.on("tick", function(dt)
    local now = game.time()
    local who
    for id, d in drops do
        if d.floor < d.at.y or d.fall < 2 then -- it hops up, then falls
            d.fall += 24 * dt
            d.at.y = math.max(d.floor, d.at.y - (d.fall - 2) * dt)
            game.move(id, d.at)
        end
        if now > d.ready then
            who = who or kit.players()
            if d.at.y <= d.floor + 0.6 or d.drawn then
                -- close by it comes to the player, unless their bag is full
                for _, q in who do
                    local dx, dy, dz = q.pos.x - d.at.x, q.pos.y + 0.5 - d.at.y, q.pos.z - d.at.z
                    local flat = dx * dx + dz * dz
                    if flat < 7.3 and flat > 0.25 and math.abs(dy) < 2 and not health.is_dead(q.id) and now > (st(q.id).full_bag or 0) then
                        local by = math.min(1, 7 * dt / math.sqrt(flat))
                        d.at.x, d.at.z = d.at.x + dx * by, d.at.z + dz * by
                        d.at.y += dy * by
                        d.floor, d.drawn = math.min(d.floor, d.at.y), true
                        game.move(id, d.at)
                        break
                    end
                end
            end
            for _, q in who do
                if not health.is_dead(q.id) and math.abs(q.pos.x - d.at.x) < 1.4 and math.abs(q.pos.z - d.at.z) < 1.4 and d.at.y - q.pos.y > -1.2 and d.at.y - q.pos.y < 2.2 then
                    local s = st(q.id)
                    local before, item = d.stack.n, d.stack.id
                    local rest = bag.put(s.inv, 1, BAG, d.stack)
                    if rest then
                        if now > (s.full_bag or 0) + 6 then
                            hint(q.id, "Your bag is full.", 2)
                        end
                        s.full_bag = now + 4
                    end
                    if not rest or rest.n < before then
                        feel.picked(q.id, I[item].label, before - (if rest then rest.n else 0))
                        sound.to(q.id, if item == "glowshard" or item == "gold" or item == "starstone" then "gem_pickup" else "pickup", 0.3)
                        s.dirty = true
                        refresh(q.id)
                        flag(q.id, "got_" .. item)
                    end
                    d.stack = rest
                    break
                end
            end
        end
        if not d.stack or now > d.ends then
            drops[id] = nil
            drop_count -= 1
            game.remove(id)
        end
    end
end)

-- Close by, things say what they are.
game.every(0.3, function()
    if drop_count == 0 then
        return
    end
    local who, named = kit.players(), 0
    for id, d in drops do
        local near = false
        for _, q in who do
            near = near or named < 12 and kit.dist(q.pos, d.at) < 6
        end
        local text = if near then I[d.stack.id].label .. (if d.stack.n > 1 then " x" .. d.stack.n else "") else nil
        named += if near then 1 else 0
        if d.text ~= text then
            d.text = text
            game.label(id, text, if text then { size = 21, height = 0.6, color = "#fff6d8" } else nil)
        end
    end
end)

-- What lies on a block that went falls on.
game.every(0.7, function()
    for id, d in drops do
        if d.at.y <= d.floor then
            local floor = rest_of(d.at) + LIFT
            if floor < d.floor - 0.1 then
                d.floor, d.fall = floor, 2
            elseif not d.stack.left and not d.settled then
                -- the same thing side by side becomes one heap
                d.settled = true
                for other, o in drops do
                    if other ~= id and o.settled and o.stack.id == d.stack.id and o.stack.n + d.stack.n <= I[o.stack.id].max and kit.dist(o.at, d.at) < 1.3 then
                        o.stack.n += d.stack.n
                        drops[id] = nil
                        drop_count -= 1
                        game.remove(id)
                        break
                    end
                end
            end
        end
    end
end)

-- Experience: every 100 is a level, and each level adds 5 health (up to 200).
local function xp(p, n, pos)
    feel.earned(p, n, pos)
    local total = (saves.data(p, "xp") or 0) + n
    local before = (total - n) // 100
    saves.set_data(p, "xp", total)
    game.ui_set(p, "xp", total % 100)
    game.ui_set(p, "level", total // 100)
    if total // 100 > before then
        local max = math.min(200, 100 + 5 * (total // 100))
        game.set_prop(p, "max_hp", max)
        health.heal(p, 25)
        local e = game.entity(p)
        if e then
            game.effect("level_up", e.pos)
        end
        sound.to(p, "level_up_chime", 0.35)
        kit.message(p, "Level " .. (total // 100) .. ": more health", 3)
    end
end

-- Wear down what is in slot i by one use.
local function wear(p, i)
    local s = st(p)
    local it = s.inv[i]
    if not it or not I[it.id].uses then
        return
    end
    it.left -= 1
    s.dirty = true
    if it.left <= 0 then
        s.inv[i] = nil
        hint(p, "Your " .. lower(it.id) .. " broke.", 4)
        sound.to(p, "break", 0.4)
    end
    refresh(p)
end

---------------------------------------------------------------- the world, by cells

local function cell(v)
    return math.floor(v + 1e-6)
end

-- The cell a ray hit, and the one in front of it.
local function cells_of(hit)
    local n, at = hit.normal, hit.point
    local x, y, z = cell(at.x - n.x * 0.03), cell(at.y - n.y * 0.03), cell(at.z - n.z * 0.03)
    return x, y, z, x + math.round(n.x), y + math.round(n.y), z + math.round(n.z)
end

-- The height of the ground itself: not the trees on it.
local function ground_at(x, z)
    local y = game.ground(x, z)
    if not y then
        return nil
    end
    y = math.round(y)
    local cx, cz = math.floor(x), math.floor(z)
    for _ = 1, 14 do
        local name = land.name(cx, y - 1, cz)
        if name ~= "leaves" and name ~= "log" and name ~= "air" then
            break
        end
        y -= 1
    end
    return y
end

local function hash(a, b, c)
    local v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
    return v - math.floor(v)
end

local function middle(x, y, z)
    return { x = x + 0.5, y = y + 0.3, z = z + 0.5 }
end

local function chest_key(t)
    return "c" .. land.key(t.x, t.y, t.z)
end

local LOOT = {
    { bread = 4, arrow = 12, coal = 8, bow = 1, iron_shovel = 1 }, { ingot = 5, lantern = 6, wool = 3, bone = 2, iron_sword = 1 },
    { starstone = 2, tonic = 2, gloom = 5, iron_plate = 1 }, { starstone = 3, ingot = 6, tonic = 3, star_boots = 1 },
}

-- What is in a chest, as slots. A ruin's chest starts with its treasure.
local function chest_of(p, t)
    if t.loot and not saves.data(p, "loot" .. t.loot) then
        flag(p, "loot" .. t.loot)
        local slots, k = {}, t.loot
        for id, n in LOOT[t.loot] do
            repeat
                k = (k * 7 + 5) % 27
            until not slots[k + 1]
            slots[k + 1] = bag.new(id, n)
        end
        saves.set_data(p, chest_key(t), bag.encode(slots, 27))
        flag(p, "looted")
        xp(p, 40)
        kit.message(p, "Treasure!", 3)
    end
    return bag.decode(saves.data(p, chest_key(t)))
end

-- Kilns go on working while nobody looks: one per cell, { in, fuel, out }.
local kilns = {}

local function kiln_of(p, t)
    local key = "k" .. land.key(t.x, t.y, t.z)
    local k = kilns[key]
    if not k then
        k = bag.decode(saves.data(p, key))
        k.burn, k.full, k.done, k.owner, k.key, k.at = 0, 1, 0, p, key, middle(t.x, t.y, t.z)
        kilns[key] = k
    end
    return k
end

local function save_kiln(k)
    if state[k.owner] then
        saves.set_data(k.owner, k.key, bag.encode(k, 3))
    end
end

game.every(0.25, function()
    for _, k in kilns do
        local made = k[1] and items.SMELT[k[1].id]
        local room = made and (not k[3] or (k[3].id == made and k[3].n < 64))
        local before = k.done
        if k.burn <= 0 and made and room and k[2] and items.FUEL[k[2].id] then
            k.full = items.FUEL[k[2].id]
            k.burn = k.full
            k[2].n -= 1
            if k[2].n == 0 then
                k[2] = nil
            end
            save_kiln(k)
        end
        if k.burn > 0 then
            k.burn -= 0.25
            if game.time() >= (k.crackle or 0) then
                k.crackle = game.time() + 0.6 + 1.1 * game.random()
                sound.at("kiln_fire", k.at, 0.35)
            end
            k.done = if made and room then k.done + 0.25 else 0
            if k.done >= items.SMELT_TIME then
                k.done = 0
                k[1].n -= 1
                if k[1].n == 0 then
                    k[1] = nil
                end
                k[3] = k[3] or { id = made, n = 0 }
                k[3].n += 1
                sound.at("kiln_done", k.at, 0.35)
                save_kiln(k)
            end
        else
            k.done = 0
        end
        if k.burn > 0 or before ~= k.done then
            for p, s in state do
                if s.kiln == k then
                    refresh(p)
                end
            end
        end
    end
end)

-- Leaves with no trunk near wither, a few at a time.
local function wither(p, x, y, z)
    local function trunk_near(cx, cy, cz)
        for dx = -2, 2 do
            for dz = -2, 2 do
                for dy = -3, 1 do
                    if land.name(cx + dx, cy + dy, cz + dz) == "log" then
                        return true
                    end
                end
            end
        end
        return false
    end
    local todo = {}
    for dy = 4, -1, -1 do
        for dx = -2, 2 do
            for dz = -2, 2 do
                table.insert(todo, { x + dx, y + dy, z + dz })
            end
        end
    end
    local i = 0
    local timer
    timer = game.every(0.1, function()
        local n = 0
        while i < #todo and n < 6 do
            i += 1
            n += 1
            local c = todo[i]
            local name, t = land.name(c[1], c[2], c[3])
            if name == "leaves" and not t and not trunk_near(c[1], c[2], c[3]) then
                land.remove(p, c[1], c[2], c[3])
                sound.at("dig", middle(c[1], c[2], c[3]), 0.12, "leaves")
                local r = game.random()
                if r < 0.07 then
                    spill(bag.new("berries", 1), middle(c[1], c[2], c[3]))
                elseif r < 0.12 then
                    spill(bag.new("stick", 1), middle(c[1], c[2], c[3]))
                end
                n += 3
            end
        end
        if i >= #todo then
            game.cancel(timer)
        end
    end)
end

-- Break the block in a cell: gone from the world, its item on the ground.
local function break_block(p, x, y, z, how)
    local name, t = land.name(x, y, z)
    local b = B[name]
    if not b or not b.hard or town.owns(x, y, z) then
        return
    end
    local who = p -- whose saved world remembers it: the dead cities stand again next time
    if city.owns(x, y, z) then
        who = nil
    end
    local at = middle(x, y, z)
    if t then
        at = middle(t.x, t.y, t.z)
    end
    if name == "chest" then
        for _, stack in chest_of(p, t) do
            spill(stack, at)
        end
        saves.set_data(p, chest_key(t), nil)
    elseif name == "kiln" then
        local k = kiln_of(p, t)
        for i = 1, 3 do
            if k[i] then
                spill(k[i], at)
            end
        end
        kilns[k.key] = nil
        saves.set_data(p, k.key, nil)
    end
    -- a crop, a lantern or a door does not hang in the air
    if name == "tilled" then
        local up, crop = land.name(x, y + 1, z)
        if crop and string.sub(up, 1, 4) == "crop" then
            break_block(p, x, y + 1, z, how)
        end
    end
    land.remove(who, x, y, z)
    if how ~= "lost" then
        if b.drop then
            spill(bag.new(b.drop, 1), at)
        end
        if string.sub(name, 1, 4) == "crop" then
            local ripe = name == "crop4"
            spill(bag.new("seeds", if ripe then game.random(1, 3) else 1), at)
            if ripe then
                spill(bag.new("wheat", game.random(1, 2)), at)
                xp(p, 4)
                flag(p, "harvested")
            end
        elseif name == "grass" and game.random() < 0.2 then
            spill(bag.new("seeds", 1), at)
        elseif name == "leaves" and game.random() < 0.15 then
            spill(bag.new("berries", 1), at)
        end
        if b.xp then
            xp(p, b.xp)
        end
    end
    if not who then
        return
    end
    land.settle(p, x, y, z)
    if name == "log" and not t then
        game.after(0.4, function()
            wither(p, x, y, z)
        end)
    end
end

---------------------------------------------------------------- mining: hold the button

local function stop_mining(p)
    local s = st(p)
    if s.mining then
        s.mining = nil
        game.block_progress(p, 0)
    end
end

-- Seconds to break a block with what is in the hand, and whether it drops.
local function mining_time(p, b)
    if dev.quick(p) then
        return 0.05, true
    end
    local it = held(p)
    local d = it and I[it.id]
    local right = d and d.tool and d.tool == b.tool
    local keeps = not b.tier or (right and d.tier >= b.tier) or false
    local time = b.hard
    if right then
        time /= items.SPEED[d.tier]
    end
    return if keeps then time else time * 2.2, keeps
end

local maul_wall -- below
local function mine(p, s, dt)
    if s.menu or s.restoring or health.is_dead(p) or spells.class_of(p) or not game.held(p, "primary") then
        stop_mining(p)
        s.beat = 0.07
        return
    end
    -- the arm the player sees strikes every 0.28 s: the sound keeps time with it
    s.beat = (s.beat or 0.07) - dt
    local struck = s.beat <= 0
    if struck then
        s.beat += 0.28
    end
    local dir, eye = aiming.of(p, past(p, select(2, game.aim(p)) or game.entity(p).pos))
    if dir and held(p) and held(p).id == "maul" and maul_wall(p, dir, eye) then
        stop_mining(p)
        return
    end
    local hit = dir and game.hit_scan(eye, dir, REACH, past(p, eye))
    if not hit or hit.id then
        stop_mining(p)
        return
    end
    local x, y, z = cells_of(hit)
    local key = land.key(x, y, z) .. s.sel
    local m = s.mining
    if not m or m.key ~= key then
        local name = land.name(x, y, z)
        local b = B[name]
        if not b or not b.hard then
            stop_mining(p)
            return
        elseif town.owns(x, y, z) then
            hint(p, "This belongs to the town. Take it down at the map table.", 2)
            stop_mining(p)
            return
        end
        local time, keeps = mining_time(p, b)
        m = { key = key, t = 0, time = time, keeps = keeps, name = name }
        if not keeps and game.time() > (s.told_tier or 0) then
            s.told_tier = game.time() + 6
            hint(p, "Too hard for this: it will crumble. Take a " .. ({ "wooden", "stone", "iron", "starstone" })[b.tier] .. " pick or better.", 4)
            sound.to(p, "ui_error", 0.12)
        end
        s.mining = m
    end
    m.t += dt
    if struck then
        game.effect("dust", hit.point, hit.normal, hit.material)
        if m.keeps and B[m.name].tier then
            require("flair").spark(hit.point, hit.normal)
        end
        feel.chip(p, hit.point, hit.normal, m.name)
        moves.dig(p)
        sound.at("dig", hit.point, 0.34, hit.material)
    end
    if m.t < m.time then
        game.block_progress(p, m.t / m.time)
        return
    end
    stop_mining(p)
    game.effect("debris", middle(x, y, z), { x = 0, y = 1, z = 0 }, hit.material)
    feel.broke(p, middle(x, y, z), m.name)
    sound.at("dig", hit.point, 0.6, hit.material)
    break_block(p, x, y, z, if m.keeps then nil else "lost")
    if not m.keeps then
        local tier = B[m.name].tier
        hint(p, "It crumbled. That takes a " .. ({ "wooden", "stone", "iron", "starstone" })[tier] .. " pick or better.", 4)
    elseif m.name == "log" then
        flag(p, "got_log")
    elseif m.name == "stone" then
        flag(p, "got_stone")
    end
    if held(p) and I[held(p).id].tool then
        wear(p, s.sel)
    end
end

---------------------------------------------------------------- placing

local function in_the_way(x, y, z, x2, y2, z2)
    for _, q in kit.players() do
        for _, c in { { x, y, z }, { x2 or x, y2 or y, z2 or z } } do
            if q.pos.x > c[1] - 0.3 and q.pos.x < c[1] + 1.3 and q.pos.z > c[3] - 0.3 and q.pos.z < c[3] + 1.3 and q.pos.y < c[2] + 0.98 and q.pos.y + 1.79 > c[2] then
                return true
            end
        end
    end
    return false
end

-- 0 to 3: the way a player looks (see land.luau).
local function turn_of(aim)
    if math.abs(aim.x) > math.abs(aim.z) then
        return if aim.x > 0 then 3 else 1
    end
    return if aim.z > 0 then 0 else 2
end

local wake_warden -- below

local function place(p, hit, aim)
    local it = held(p)
    local name = it and it.id
    if not name or not B[name] then
        return false
    end
    local _, _, _, x, y, z = cells_of(hit)
    local turn = turn_of(aim)
    local x2, y2, z2 = land.second(name, x, y, z, turn)
    local free = land.open(x, y, z) and (not x2 or land.open(x2, y2, z2))
    if not free or in_the_way(x, y, z, x2, y2, z2) or y < -43 or y > 78 then
        return false
    end
    if name == "heartstone" and #game.entities("warden") > 0 then
        hint(p, "The Warden is already awake.", 3)
        return false
    end
    local made = name
    if name == "lantern" and math.abs(hit.normal.y) < 0.5 then
        made = "wall_lantern"
        turn = turn_of({ x = -hit.normal.x, z = -hit.normal.z })
    end
    land.set(p, made, x, y, z, turn)
    use_held(p)
    moves.swing(p, "use")
    sound.at("build", middle(x, y, z), 0.45, B[name].fill or "planks")
    if name == "sand" then
        -- let go in the air, it falls
        game.after(0.15, function()
            if land.name(x, y - 1, z) == "air" and land.name(x, y, z) == "sand" then
                land.remove(p, x, y, z)
                local floor = y
                while floor > y - 40 and land.name(x, floor - 1, z) == "air" do
                    floor -= 1
                end
                land.set(p, "sand", x, floor, z)
            end
        end)
    end
    flag(p, "placed_" .. name)
    if name == "heartstone" then
        wake_warden(p, middle(x, y, z))
    end
    return true
end

---------------------------------------------------------------- inventory, crafting, chests, kilns

local function close_menu(p)
    local s = st(p)
    if not s.menu then
        return
    end
    if s.menu == "town" then
        overview.close(p)
        title.view(p)
        game.set_keys(KEYS, p)
        s.in_hand = nil
        s.last_y = nil
    end
    -- what is on the mouse and the grid goes back in the bag
    local back = { s.cur }
    for i = 1, 9 do
        table.insert(back, s.grid[i])
        s.grid[i] = nil
    end
    s.cur = nil
    if s.menu == "chest" then
        sound.at("chest_shut", game.entity(p).pos, 0.3)
    elseif s.menu == "bag" or s.menu == "bench" then
        sound.to(p, "bag_open", 0.2)
    end
    s.menu, s.chest, s.kiln = nil, nil, nil
    s.shut = game.time()
    game.ui(p, "hud")
    game.ui_set(p, "cur", nil)
    for _, stack in back do
        give(p, stack.id, stack.n, stack.left)
    end
    refresh(p)
end

local function open_menu(p, menu)
    local s = st(p)
    stop_mining(p)
    s.menu = menu
    refresh(p)
    game.ui(p, menu)
    game.ui_set(p, "hint", nil)
end

-- At the map table: up above the town.
local function open_table(p, owner)
    if owner ~= p then
        hint(p, "This town is " .. kit.name(owner) .. "'s.", 3)
        return
    end
    local t = town.towns[p]
    local s = st(p)
    stop_mining(p)
    suits.let_go(p)
    if t and overview.open(p, t) then
        s.menu = "town"
        game.ui_set(p, "hint", nil)
        flag(p, "ran_town")
    else
        s.menu = nil
    end
end

local function made(p, r)
    local id = r.out
    xp(p, if I[id].tier then 4 * I[id].tier else 1)
    flag(p, "made_" .. id)
    if I[id].tool == "pick" then
        flag(p, "made_pick")
        if I[id].tier >= 3 then
            flag(p, "iron_pick")
        end
    end
    sound.to(p, "craft", 0.4)
end

local function craft_from_grid(p, s)
    local r = items.match(s.grid)
    if not r then
        return nil
    end
    for i = 1, 9 do
        local g = s.grid[i]
        if g then
            g.n -= 1
            if g.n == 0 then
                s.grid[i] = nil
            end
        end
    end
    made(p, r)
    return r
end

-- Put a suit on (nil: take it off).
local function wear_suit(p, id)
    local suit = suits.wear(p, id)
    saves.set_data(p, "suit", id)
    show_hand(p)
    if not suit then
        sound.to(p, "equip", 0.3)
    else
        flag(p, "wore_suit")
        hint(p, suit.name .. ". " .. suit.space .. ". " .. suit.r .. ".", 10)
    end
end

local function click_slot(p, id, right, shift)
    if overview.click(p, id) then
        return
    end
    local s = st(p)
    if not s.menu then
        return
    end
    s.dirty = true
    local kind, n = string.match(id, "^(%a+)(%d*)$")
    n = tonumber(n)
    if kind == "close" then
        close_menu(p)
        return
    elseif kind == "u" and suits.LIST[n] then
        wear_suit(p, if suits.of(p) == suits.LIST[n] then nil else suits.LIST[n].id)
        sound.to(p, "ui_click", 0.25)
    elseif kind == "b" and items.RECIPES[n] then
        -- the recipe book: make it straight from what is carried
        local r = items.RECIPES[n]
        local free = dev.free(p)
        if not r.hand and s.menu ~= "bench" and not free then
            game.ui_set(p, "note", "That needs a workbench (four planks)")
            sound.to(p, "ui_error", 0.2)
        elseif not affords(p, r.cost) then
            game.ui_set(p, "note", "Not enough yet for: " .. lower(r.out))
            sound.to(p, "ui_error", 0.2)
        else
            local k = 0
            repeat
                if not free then
                    for item, c in r.cost do
                        bag.take(s.inv, 1, BAG, item, c)
                    end
                end
                give(p, r.out, r.n)
                k += 1
            until not shift or k >= 16 or not affords(p, r.cost)
            made(p, r)
            game.ui_set(p, "note", "Made " .. (r.n * k) .. " " .. lower(r.out))
        end
    elseif kind == "res" then
        if shift then
            for _ = 1, 64 do
                local r = craft_from_grid(p, s)
                if not r then
                    break
                end
                give(p, r.out, r.n)
            end
        else
            local r = items.match(s.grid)
            if r and (not s.cur or (s.cur.id == r.out and s.cur.n + r.n <= I[r.out].max)) then
                craft_from_grid(p, s)
                s.cur = if s.cur then { id = r.out, n = s.cur.n + r.n, left = s.cur.left } else bag.new(r.out, r.n)
            end
        end
    else
        local slots, i, accepts = s.inv, n, nil
        if kind == "a" then
            i = BAG + n
            accepts = function(item)
                return I[item].part == n
            end
        elseif kind == "g" then
            slots = s.grid
        elseif kind == "c" and s.chest then
            slots = s.chest
        elseif s.kiln and (kind == "kin" or kind == "kfuel" or kind == "kout") then
            slots, i = s.kiln, ({ kin = 1, kfuel = 2, kout = 3 })[kind]
            accepts = function(item)
                return (kind == "kfuel" and items.FUEL[item] ~= nil) or (kind == "kin" and items.SMELT[item] ~= nil)
            end
        elseif kind ~= "s" then
            return
        end
        if shift and slots[i] then
            -- send the stack to the other side
            local stack = slots[i]
            slots[i] = nil
            local rest
            local part = I[stack.id].part
            if slots ~= s.inv or kind == "a" then
                rest = bag.put(s.inv, 1, BAG, stack)
            elseif s.chest then
                rest = bag.put(s.chest, 1, 27, stack)
            elseif s.kiln and items.SMELT[stack.id] and not (items.FUEL[stack.id] and s.kiln[1] and s.kiln[1].id ~= stack.id) then
                rest = bag.put(s.kiln, 1, 1, stack)
            elseif s.kiln and items.FUEL[stack.id] then
                rest = bag.put(s.kiln, 2, 2, stack)
            elseif part and not s.inv[BAG + part] then
                s.inv[BAG + part] = stack
            elseif i <= 9 then
                rest = bag.put(s.inv, 10, BAG, stack)
            else
                rest = bag.put(s.inv, 1, 9, stack)
            end
            slots[i] = slots[i] or rest
        elseif kind == "kout" and s.cur then
            -- only taking from here
            local out = slots[i]
            if out and out.id == s.cur.id and out.n + s.cur.n <= I[out.id].max then
                s.cur.n += out.n
                slots[i] = nil
            end
        else
            s.cur = bag.click(slots, i, s.cur, right, accepts)
        end
        if kind == "kout" then
            flag(p, "smelted")
        end
        if s.chest then
            saves.set_data(p, s.chest_key, bag.encode(s.chest, 27))
        elseif s.kiln then
            save_kiln(s.kiln)
        end
        sound.to(p, "ui_click", 0.25)
    end
    refresh(p)
end

local save
game.on("ui_click", function(p, id, screen, button, shift)
    if not title.mine(screen) and screen ~= "dev" then
        click_slot(p, id, button == "right", shift)
    end
end)

---------------------------------------------------------------- day, night and weather

local day = 1
local server_hour = nil -- the hour the always-on server stopped at when the last one left
local was_night = false
local raining = 0
local first_clock = true
game.set_time_of_day(7, if on_server then 0 else DAY_MINUTES)

local function clock()
    local h = game.time_of_day() or 12
    local part = if h >= 20 or h < 5 then "Night" elseif h < 10 then "Morning" elseif h < 14 then "Midday" elseif h < 18 then "Afternoon" else "Dusk"
    return part, part == "Night"
end

local function under_ground(pos)
    local top = ground_at(pos.x, pos.z)
    return top ~= nil and top - pos.y > 2.5
end

local function home_of(p)
    return kit.vec(game.prop(p, "checkpoint")) or kit.vec(game.prop(p, "spawn_pos"))
end

local function heading(from, to)
    local dx, dz = to.x - from.x, to.z - from.z
    local d = math.sqrt(dx * dx + dz * dz)
    if d < 12 then
        return nil
    end
    local a = math.floor(math.deg(math.atan2(dx, -dz)) / 45 + 0.5) % 8
    return math.floor(d) .. " m " .. ({ "N", "NE", "E", "SE", "S", "SW", "W", "NW" })[a + 1]
end

local ruins = {} -- filled in below
local hall -- { pos }, too
local use_hall -- below

local function fade_night_things()
    for _, kind in { "gloomling", "rattler", "puffcap" } do
        for _, id in game.entities(kind) do
            local e = game.entity(id)
            if e and not under_ground(e.pos) and not game.prop(id, "guard") then
                game.effect("poof", e.pos)
                game.remove(id)
            end
        end
    end
end

game.every(1, function()
    if not worlds.current() then
        return
    end
    local part, night = clock()
    if was_night and not night then
        day += 1
        fade_night_things()
        kit.message(nil, "Dawn of day " .. day .. ".", 4)
    elseif night and not was_night and not first_clock then
        kit.message(nil, "Night falls. Creatures stay away from lanterns.", 5)
        raid.nightfall()
    end
    first_clock = false
    was_night = night
    game.ui_set(nil, "clock", "Day " .. day .. "  " .. part .. (if raining > 0 then "  Rain" else ""))
    for _, q in kit.players() do
        if not worlds.inside(q.id) then
            continue
        end
        local home = home_of(q.id)
        local where = home and heading(q.pos, home)
        local text = if where then "Home " .. where else "At home"
        local oaths = hall and not saves.data(q.id, "oath") and heading(q.pos, hall.pos)
        if oaths then
            text ..= "   Hall of Oaths " .. oaths
        end
        for _, r in ruins do
            if not saves.data(q.id, r.key) then
                local there = heading(q.pos, r.pos)
                if there then
                    text ..= "   Ruin " .. there
                end
                break
            end
        end
        local lair, lair_at = bosses.next_lair(q.id, q.pos)
        local to_lair = lair and heading(q.pos, lair_at)
        if to_lair then
            text ..= "   " .. string.gsub(lair.name, "^The ", "") .. " " .. to_lair
        end
        local dead, dead_at = city.next(q.id, q.pos)
        local to_dead = dead and heading(q.pos, dead_at)
        if to_dead then
            text ..= "   " .. dead.name .. " " .. to_dead
        end
        local here, how_many = zombies.report(q.pos)
        if here and how_many then
            text = here.name .. ": " .. how_many.nests .. (if how_many.nests == 1 then " nest" else " nests") .. " left, " .. how_many.near .. " dead about"
        end
        local mine = town.towns[q.id]
        local way = mine and mine.builds[1] and heading(q.pos, town.middle_of(mine.builds[1]))
        if way then
            text ..= "   Town " .. way
        end
        game.ui_set(q.id, "where", text)
    end
end)

local function set_rain(seconds)
    raining = seconds
    if seconds > 0 then
        game.set_lighting({ sun_strength = 0.45, fog_m = 220, saturation = 0.8 })
    else
        game.set_lighting(nil)
    end
end

game.every(5, function()
    if raining > 0 then
        raining -= 5
        if raining <= 0 then
            set_rain(0)
            return
        end
        for _, q in kit.players() do
            if not under_ground(q.pos) then
                if raining % 15 == 0 then
                    game.effect("rain", { x = q.pos.x, y = q.pos.y + 7, z = q.pos.z })
                end
            end
        end
    elseif game.random(60) == 1 then -- about every five minutes
        set_rain(75)
    end
end)

---------------------------------------------------------------- the sounds of the land

-- What creatures say now and then, and how loud.
local VOICES = {
    gloomling = { "gloom_voice", 0.28 }, rattler = { "rattler_voice", 0.28 }, puffcap = { "puff_voice", 0.28 }, warden = { "warden_voice", 0.4 }, zombie = { "zombie_groan", 0.25 },
    cow = { "cow", 0.28 }, pig = { "pig", 0.26 }, sheep = { "sheep_baa", 0.25 }, chicken = { "chicken_cluck", 0.25 }, wolf = { "wolf_growl", 0.18 },
}
-- And when they are struck.
local CRIES = {
    gloomling = "gloom_hurt", rattler = "rattler_hurt", puffcap = "puff_voice", warden = "warden_voice",
    cow = "cow_hurt", pig = "pig_hurt", sheep = "sheep_hurt", chicken = "chicken_hurt", wolf = "wolf_hurt",
}
local cried = {} -- creature or player -> when it may cry out again

local function cry(id, volume)
    local e = game.entity(id)
    local name = e and CRIES[if e.kind == "animal" then e.props.species else e.kind]
    if name and game.time() >= (cried[id] or 0) then
        cried[id] = game.time() + (if e.kind == "warden" then 3 else 0.55)
        sound.at(name, e.pos, volume)
    end
end

kit.on("damage", function(id, amount, by, left)
    if not kit.is_player(id) then
        if by and left > 0 then
            cry(id, 0.35)
        end
        return
    end
    if game.time() < (cried[id] or 0) then
        return
    end
    cried[id] = game.time() + 0.4
    sound.to(id, "pain", if amount < 9 then 0.5 else 1)
end)

local spoke = {} -- creature -> when it may speak again
game.every(60, function()
    for _, list in { spoke, cried } do
        for id in list do
            if not game.entity(id) then
                list[id] = nil
            end
        end
    end
end)

-- One creature near each player speaks up, and then keeps quiet a while: friends standing together never make a din.
game.every(3.5, function()
    for _, q in kit.players() do
        if game.random() < 0.55 then
            local near = {}
            for kind in { gloomling = 1, rattler = 1, puffcap = 1, warden = 1, zombie = 1, animal = 1 } do
                for _, id in game.near(q.pos, 22, kind) do
                    if game.time() >= (spoke[id] or 0) then
                        table.insert(near, id)
                    end
                end
            end
            local id = near[game.random(1, math.max(1, #near))]
            local e = id and game.entity(id)
            local v = e and VOICES[if e.kind == "animal" then e.props.species else e.kind]
            if v then
                sound.at(v[1], e.pos, v[2])
                spoke[id] = game.time() + 12 + 10 * game.random()
            end
        end
    end
end)

local function by_water(pos)
    for k = 0, 7 do
        local a = k * math.pi / 4
        local x, z = math.floor(pos.x + math.cos(a) * 9), math.floor(pos.z + math.sin(a) * 9)
        for y = math.floor(pos.y) - 3, math.floor(pos.y) do
            if land.name(x, y, z) == "water" then
                return true
            end
        end
    end
    return false
end

-- The place itself, softly: drips below, birds by day, crickets by night, wind on bare ground, waves by a lake.
-- Each is heard only by the one standing there.
local BARE = { desert = true, mountains = true, tundra = true }
local hush = {} -- player -> when the next one may start

-- A sound that goes on for one player. The engine has 32 such places in all,
-- for everyone together, so a quiet one is given back; when a crowd has taken
-- them all, the last to come simply hear less.
local on = {} -- "player slot" -> the sound
local function keep_on(p, slot, name, volume)
    local key = p .. slot
    volume = (volume or 0) * sound.of(p).nature
    if name ~= on[key] then
        if name then
            on[key] = if pcall(game.loop_to, p, slot, name, { volume = volume, fade = 3 }) then name else nil
        else
            on[key] = nil
            game.loop_to(p, slot, nil, { fade = 3 })
            game.after(3.5, function()
                if not on[key] and game.entity(p) then
                    game.end_loop(slot, p)
                end
            end)
        end
    end
end
game.on("leave", function(p)
    on[p .. "weather"], on[p .. "place"] = nil, nil
    aiming.forget(p)
end)

game.every(1.5, function()
    local now = game.time()
    local part, night = clock()
    for _, q in kit.players() do
        -- what goes on without end: the rain, and the place's own air
        local below = under_ground(q.pos)
        keep_on(q.id, "weather", if raining > 0 and not below then "rain_loop" else nil, 0.12)
        local air, loud = nil, 0
        if below then
            air = nil
        elseif city.at(q.pos.x, q.pos.z, 10) then
            air, loud = "loop_city", 0.2
        elseif by_water(q.pos) then
            air, loud = "loop_waves", 0.14
        elseif BARE[game.biome(q.pos.x, q.pos.z) or ""] then
            air, loud = "loop_wind", 0.16
        elseif night and raining <= 0 then
            air, loud = "loop_crickets", 0.06
        end
        keep_on(q.id, "place", air, loud)
        if now >= (hush[q.id] or 0) and not health.is_dead(q.id) then
            local name, volume, wait
            local roll = game.random()
            if under_ground(q.pos) then
                if roll < 0.6 then
                    name, volume, wait = "amb_drip", 0.12, 3 + 6 * game.random()
                else
                    name, volume, wait = "amb_cave", 0.25, 8 + 6 * game.random()
                end
            elseif raining > 0 then
                if roll < 0.15 then
                    name, volume, wait = "thunder", 0.16, 14 + 12 * game.random()
                end
            elseif city.at(q.pos.x, q.pos.z, 10) then
                if roll < 0.35 then
                    name, volume, wait = "crows", 0.1, 14 + 16 * game.random()
                end
            elseif night then
                if roll < 0.2 then
                    name, volume, wait = "amb_owl", 0.1, 8 + 6 * game.random()
                end
            elseif part ~= "Dusk" and not BARE[game.biome(q.pos.x, q.pos.z) or ""] then
                name, volume, wait = "amb_birds", 0.1, 5 + 9 * game.random()
            end
            if name then
                sound.to(q.id, name, volume, "nature")
                hush[q.id] = now + wait
            else
                hush[q.id] = now + 4
            end
        end
    end
end)

-- Into the water, and strokes while swimming.
local wet = {} -- who -> when it may splash again
game.on("enter_water", function(id)
    local e, now = game.entity(id), game.time()
    if e and now >= (wet[id] or 0) and (e.is_player or e.kind == "animal" or e.kind == "companion") then
        wet[id] = now + 1.2
        local m = game.motion(id)
        sound.at("splash", e.pos, if m and m.velocity.y < -4 then 0.6 else 0.3)
        game.effect("splash", { x = e.pos.x, y = e.pos.y + 0.5, z = e.pos.z })
    end
end)
game.on("leave", function(p)
    wet[p], cried[p] = nil, nil
end)
game.every(0.6, function()
    for _, p in game.players() do
        if game.in_water(p) and not health.is_dead(p) then
            local m = game.motion(p)
            if m and not m.on_ground and m.speed > 0.8 then
                sound.at("foot", game.entity(p).pos, 0.3, "water")
            end
        end
    end
end)

---------------------------------------------------------------- farming

game.every(10, function()
    for t in land.crops do
        local stage = tonumber(string.sub(t.name, 5))
        if stage < 4 and game.random() < (if raining > 0 then 0.6 else 0.3) then
            land.set(t.owner, "crop" .. stage + 1, t.x, t.y, t.z)
        end
    end
end)

local function till(p, x, y, z)
    local name = land.name(x, y, z)
    if (name ~= "grass" and name ~= "dirt") or land.name(x, y + 1, z) ~= "air" then
        hint(p, "Till the top of grass or dirt.", 2)
        return
    end
    land.set(p, "tilled", x, y, z)
    moves.swing(p, "use")
    wear(p, st(p).sel)
    sound.at("dig", middle(x, y, z), 0.45, "dirt")
end

local function plant(p, x, y, z)
    if land.name(x, y, z) ~= "tilled" or land.name(x, y + 1, z) ~= "air" then
        hint(p, "Plant seeds on tilled soil (use a hoe on grass).", 3)
        return
    end
    use_held(p)
    moves.swing(p, "use")
    land.set(p, "crop1", x, y + 1, z)
    sound.at("build", middle(x, y, z), 0.35, "leaves")
    flag(p, "planted")
end

---------------------------------------------------------------- creatures

local function near_lantern(pos)
    for t in land.lanterns do
        if kit.dist(t, pos) < 11 then
            return true
        end
    end
    return false
end

local function enemy_props(damage, hp, extra)
    local props = { damage = damage, max_hp = hp, sight = 22, needs_sight = false, hit_every = 1.5, points = 0 }
    for k, v in extra or {} do
        props[k] = v
    end
    return props
end

local function spawn_foe(kind, pos, guard, tough, more)
    tough = tough or 1
    game.effect("poof", pos)
    if kind == "rattler" then
        local props = { attack = "none", damage = 7, range = 13, sight = 20, leash = if guard then 14 else 45,
                max_hp = 35 * tough, flee_below = 0, points = 0, run = false, guard = guard } -- (foes.luau draws its bow)
        for k, v in more or {} do
            props[k] = v
        end
        local id = game.spawn({ kind = "rattler", pos = pos, rig = "skeleton", script = "kit/npc", props = props })
        foes.arm(id, "bonebow")
        return id
    elseif kind == "puffcap" then
        return game.spawn({
            kind = "puffcap", pos = pos, model = "puffcap", script = "kit/enemy",
            props = enemy_props(1, 16 * tough, { run = true, stomp = false, reach = 1.7 }),
        })
    end
    local props = enemy_props(6, 30 * tough, { stomp_damage = 30, reach = 0 }) -- (foes.luau strikes)
    for k, v in more or {} do
        props[k] = v
    end
    return game.spawn({ kind = "gloomling", pos = pos, rig = "gloomling", script = "kit/enemy", props = props })
end

-- A spot near a player: on the surface, or on a cave floor when they are underground.
local function spot_near(pos, deep, min, max)
    for _ = 1, 6 do
        local a = game.random() * math.pi * 2
        local dist = min + game.random() * (max - min)
        local dir = { x = math.cos(a), y = 0, z = math.sin(a) }
        local at
        if deep then
            local from = { x = pos.x, y = pos.y + 1.2, z = pos.z }
            local wall = game.raycast(from, dir, dist)
            local run = if wall then wall.distance - 0.8 else dist
            if run > 5 then
                local floor = game.raycast({ x = pos.x + dir.x * run, y = pos.y + 1.2, z = pos.z + dir.z * run }, { x = 0, y = -1, z = 0 }, 8)
                at = floor and floor.point
            end
        else
            local x, z = pos.x + dir.x * dist, pos.z + dir.z * dist
            local y = ground_at(x, z)
            if y and math.abs(y - pos.y) < 9 and game.voxel({ x = x, y = y + 0.3, z = z }) == nil then
                at = { x = x, y = y, z = z }
            end
        end
        if at and not near_lantern(at) then
            return { x = at.x, y = at.y + 0.05, z = at.z }
        end
    end
    return nil
end

local FOES = { "gloomling", "rattler", "puffcap" }

game.every(7, function()
    local _, night = clock()
    local total = 0
    for _, kind in FOES do
        total += #game.entities(kind)
    end
    if total >= 14 then
        return
    end
    for _, q in kit.players() do
        local deep = under_ground(q.pos)
        local s = st(q.id)
        if not worlds.hard().calm and not city.at(q.pos.x, q.pos.z, 12) and (night or deep) and not s.menu and not health.is_dead(q.id) and not s.restoring then
            local close = 0
            for _, kind in FOES do
                close += #game.near(q.pos, 35, kind)
            end
            if close < (if deep then 2 else 1 + math.min(day, 4)) then
                local at = spot_near(q.pos, deep, if deep then 6 else 13, if deep then 12 else 20)
                if at then
                    local r = game.random()
                    spawn_foe(if r < 0.5 then "gloomling" elseif r < 0.8 then "rattler" else "puffcap", at)
                end
            end
        end
    end
end)

-- Creatures left far behind are let go.
game.every(11, function()
    for _, kind in { "gloomling", "rattler", "puffcap", "animal" } do
        for _, id in game.entities(kind) do
            local e = game.entity(id)
            if e and not kit.nearest_player(e.pos, if kind == "animal" then 110 elseif game.prop(id, "raid") then 140 else 60) and not game.prop(id, "guard") then
                game.remove(id)
            end
        end
    end
end)

-- A puffcap bursts when it reaches someone. It harms no blocks.
kit.on("enemy_hit", function(id)
    local e = game.entity(id)
    if not e or e.kind ~= "puffcap" then
        return
    end
    sound.at("puff_fuse", e.pos, 0.35)
    game.after(0.45, function()
        e = game.entity(id)
        if not e then
            return
        end
        require("flair").effect("explosion", e.pos)
        sound.at("boom", e.pos, 0.35)
        for _, hit in game.hit_sphere({ x = e.pos.x, y = e.pos.y + 0.6, z = e.pos.z }, 2.8, id) do
            game.damage(hit, 26, id)
        end
        game.remove(id)
    end)
end)

local function foe_down(id, p)
    local e = game.entity(id)
    if not e or not p then
        return
    end
    local function give(_, item, n)
        spill(bag.new(item, n), { x = e.pos.x, y = e.pos.y + 0.5, z = e.pos.z })
    end
    local dies = ({ rattler = "rattler_die", gloomling = "gloom_die" })[e.kind]
    if dies then
        sound.at(dies, e.pos, 0.35)
    else
        cried[id] = nil
        cry(id, 0.4)
    end
    if e.kind ~= "animal" then
        st(p).beaten = (st(p).beaten or 0) + 1
        if st(p).beaten >= 5 then
            guide.did(p, "oath_foes")
        end
    end
    if e.kind == "gloomling" then
        give(p, "gloom", game.random(1, 2))
        if game.random() < 0.35 then
            give(p, "glowshard")
        end
        xp(p, 10, e.pos)
    elseif e.kind == "rattler" then
        give(p, "bone", game.random(1, 2))
        give(p, "arrow", game.random(1, 3))
        xp(p, 15, e.pos)
    elseif e.kind == "puffcap" then
        give(p, "gloom", 3)
        xp(p, 12, e.pos)
    elseif e.kind == "animal" then
        local drop = ({ cow = { raw_meat = 3, hide = 2 }, pig = { raw_meat = 2, hide = 1 }, sheep = { raw_meat = 1, wool = 2 }, chicken = { raw_meat = 1, feather = 3 }, wolf = { bone = 1 } })[e.props.species] or {}
        for item, n in drop do
            give(p, item, n)
        end
        xp(p, 3, e.pos)
    elseif e.kind == "warden" then
        flag(p, "champion")
        xp(p, 300)
        give(p, "starstone", 8)
        game.track("win", p)
        kit.emit("win", p)
        sound.to(p, "jingle_win", 0.4)
        kit.message(nil, kit.name(p) .. " has put the Warden to rest. Loamhold is yours!", 10)
    end
end
kit.on("enemy_down", foe_down)
kit.on("npc_down", foe_down)

-- Animals
local HERD = { "sheep", "pig", "cow", "chicken", "sheep", "pig", "cow", "wolf" }
local FODDER = { sheep = "wheat", cow = "wheat", pig = "wheat", chicken = "seeds", wolf = "bone" }

local function spawn_animal(species, at)
    local function near_by()
        -- Somewhere it can walk to: no lake, no cliff.
        for _ = 1, 5 do
            local x, z = at.x + game.random(-6, 6), at.z + game.random(-6, 6)
            local y = ground_at(x, z)
            if y and math.abs(y - at.y) < 1.6 and not game.voxel({ x = x, y = y + 0.5, z = z }) then
                return { x, y, z }
            end
        end
        return { at.x, at.y, at.z }
    end
    return game.spawn({
        kind = "animal", pos = at, rig = species, script = "kit/npc",
        props = { hostile = false, attack = "none", patrol = { { at.x, at.y, at.z }, near_by(), near_by() }, wait = 5, run = true,
            max_hp = if species == "chicken" then 10 elseif species == "cow" then 30 else 20, points = 0, species = species },
    })
end

game.every(6, function()
    for _, q in kit.players() do
        if worlds.inside(q.id) and not under_ground(q.pos) and not city.at(q.pos.x, q.pos.z, 30) and #game.near(q.pos, 60, "animal") < 8 and #game.entities("animal") < 24 then
            local at = spot_near(q.pos, false, 18, 45)
            if at then
                spawn_animal(HERD[game.random(#HERD)], at)
            end
        end
    end
end)

local function call_wolf(p)
    local e = game.entity(p)
    if e and saves.data(p, "wolf") and not (st(p).wolf and game.entity(st(p).wolf)) then
        local at = spot_near(e.pos, false, 2, 4) or e.pos
        st(p).wolf = game.spawn({ kind = "companion", name = "Your wolf", pos = at, rig = "wolf", script = "companion", props = { owner = p } })
    end
end

local function feed(p, id)
    local e = game.entity(id)
    if not e or e.kind ~= "animal" then
        return false
    end
    local food = FODDER[e.props.species]
    if game.prop(id, "fed") then
        hint(p, "It has had enough for now.", 2)
        return true
    end
    local it = held(p)
    if not food or not it or it.id ~= food then
        hint(p, "It would like " .. lower(food or "wheat") .. ".", 2)
        return true
    end
    use_held(p)
    moves.swing(p, "use")
    sound.at("eat", e.pos, 0.4)
    if e.props.species == "wolf" then
        sound.at("wolf_happy", e.pos, 0.35)
        if game.random() < 0.5 then
            require("flair").effect("heal_aura", e.pos)
            game.remove(id)
            flag(p, "wolf")
            call_wolf(p)
            kit.message(p, "The wolf is yours. It fights beside you.", 4)
        else
            hint(p, "It sniffs your hand. Try another bone.", 3)
        end
        return true
    end
    game.set_prop(id, "fed", true)
    require("flair").effect("heal_aura", e.pos)
    game.after(0.5, function()
        local v, now = VOICES[e.props.species], game.entity(id)
        if v and now then
            sound.at(v[1], now.pos, v[2])
        end
    end)
    for _, other in game.near(e.pos, 10, "animal") do
        local o = game.entity(other)
        if other ~= id and o and o.props.fed and o.props.species == e.props.species then
            local young = spawn_animal(e.props.species, { x = (e.pos.x + o.pos.x) / 2, y = e.pos.y + 0.2, z = (e.pos.z + o.pos.z) / 2 })
            game.set_prop(young, "fed", true)
            hint(p, "A new " .. e.props.species .. " joins the herd.", 3)
            xp(p, 10)
            break
        end
    end
    game.after(90, function()
        if game.entity(id) then
            game.set_prop(id, "fed", nil)
        end
    end)
    return true
end

---------------------------------------------------------------- ruins

local RUIN_SPOTS = { { 44, -58 }, { -106, 46 }, { 4, 112 }, { -126, -118 } } -- from where players start

-- The flattest dry place near a spot.
local function flat_place(x, z)
    local best, at
    for r = 0, 4 do
        for a = 0, 7 do
            local cx, cz = math.floor(x + math.cos(a * 0.785) * r * 9), math.floor(z + math.sin(a * 0.785) * r * 9)
            local low, high = math.huge, -math.huge
            for dx = 0, 9, 3 do
                for dz = 0, 9, 3 do
                    local y = ground_at(cx + dx + 0.5, cz + dz + 0.5) or -99
                    low, high = math.min(low, y), math.max(high, y)
                end
            end
            local cost = (high - low) + r * 0.3
            if low > 1 and (not best or cost < best) then
                best, at = cost, { cx, math.round((low + high) / 2), cz }
            end
        end
    end
    return at
end

local function build_ruin(i, at)
    local x, y, z = at[1], at[2], at[3]
    local function wall(x0, y0, z0, x1, y1, z1, m)
        land.box({ x = x + x0, y = y + y0, z = z + z0 }, { x = x + x1, y = y + y1, z = z + z1 }, m)
    end
    wall(0, 0, 0, 10, 9, 10, nil)
    wall(0, -4, 0, 10, 0, 10, "ruin_stone")
    for n = 0, 9 do
        local function tall(salt)
            return 1 + math.floor(hash(i, n, salt) * 5)
        end
        wall(n, 0, 0, n + 1, tall(1), 1, "ruin_stone")
        wall(0, 0, n, 1, tall(2), n + 1, "ruin_stone")
        wall(9, 0, n, 10, tall(3), n + 1, "ruin_stone")
        if n < 4 or n > 5 then
            wall(n, 0, 9, n + 1, tall(4), 10, "ruin_stone")
        end
    end
    for _, c in { { 0, 0 }, { 9, 0 }, { 0, 9 }, { 9, 9 } } do
        wall(c[1], 0, c[2], c[1] + 1, 6, c[2] + 1, "lib_stone")
    end
    for step = 1, 3 do
        wall(4, -step - 1, 9 + step, 6, -step, 10 + step, "ruin_stone")
    end
    local chest = land.set(nil, "chest", x + 4, y, z + 2, 2)
    chest.loot = i
    table.insert(ruins, { key = "loot" .. i, pos = { x = x + 5, y = y, z = z + 5 } })
end


game.every(3, function()
    for _, r in ruins do
        local p = kit.nearest_player(r.pos, 24)
        if p and worlds.inside(p) and not r.woken and not saves.data(p, r.key) then
            r.woken = true
            for k = -1, 1, 2 do
                spawn_foe("rattler", { x = r.pos.x + k * 2, y = r.pos.y + 0.1, z = r.pos.z }, true)
            end
        end
    end
end)

---------------------------------------------------------------- the Hall of Oaths: thirteen weapons, and something to try them on

local function build_hall(sx, sz, found) -- where players start
    local best, at
    for r = 22, 46, 8 do
        for a = 0, 11 do
            local cx, cz = math.floor(sx + math.cos(a * 0.5236) * r), math.floor(sz + math.sin(a * 0.5236) * r)
            local low, high = math.huge, -math.huge
            for dx = -9, 9, 6 do
                for dz = -9, 9, 6 do
                    local y = ground_at(cx + dx + 0.5, cz + dz + 0.5) or -99
                    low, high = math.min(low, y), math.max(high, y)
                end
            end
            local cost = (high - low) + r * 0.1
            if low > 0 and (not best or cost < best) then
                best, at = cost, { cx, math.round((low + high) / 2), cz }
            end
        end
    end
    at = found.hall or at
    if not at then
        return
    end
    found.hall = at
    local x, y, z = at[1], at[2], at[3]
    local function box(x0, y0, z0, x1, y1, z1, m)
        land.box({ x = x + x0, y = y + y0, z = z + z0 }, { x = x + x1, y = y + y1, z = z + z1 }, m)
    end
    -- terraces up or down to the land around, then the floor
    for d = 5, 1, -1 do
        box(-8 - d, d, -8 - d, 9 + d, 14, 9 + d, nil)
        box(-8 - d, -10, -8 - d, 9 + d, -d, 9 + d, "ruin_stone")
    end
    box(-8, 0, -8, 9, 14, 9, nil)
    box(-8, -10, -8, 9, 0, 9, "lib_stone")
    box(-7, -1, -7, 8, 0, 8, "ruin_stone")
    for n = -6, 6, 3 do
        box(n, -1, -7, n + 1, 0, 8, "lib_stone")
        box(-7, -1, n, 8, 0, n + 1, "lib_stone")
    end
    for _, c in { { -8, -8 }, { 8, -8 }, { -8, 8 }, { 8, 8 } } do
        box(c[1], 0, c[2], c[1] + 1, 5, c[2] + 1, "lib_stone")
        box(c[1], 5, c[2], c[1] + 1, 6, c[2] + 1, "glowshard")
    end
    local n = #classes.LIST
    for i, c in classes.LIST do
        -- a horseshoe open to the south
        local a = math.rad(-90 + (i - (n + 1) / 2) * 22)
        local px, pz = math.floor(0.5 + math.cos(a) * 6.4), math.floor(0.5 + math.sin(a) * 6.4)
        box(px, 0, pz, px + 1, 1, pz + 1, "lib_stone")
        local pos = { x = x + px + 0.5, y = y + 1.15, z = z + pz + 0.5 }
        game.spawn({ kind = "oath", name = c.label, pos = pos, model = "wp_" .. c.weapon, hover = true, scale = 0.75, size = { x = 0.9, y = 1.4, z = 0.9 }, props = { class = c.id } })
    end
    for k = -1, 1 do
        game.spawn({ kind = "dummy", name = "Practice dummy", pos = { x = x + 0.5 + k * 3, y = y, z = z + 6.5 }, model = "dummy", size = { x = 0.9, y = 1.8, z = 0.9 }, props = { hp = 400, max_hp = 400, keep = true } })
    end
    game.spawn({ kind = "bell", name = "Trial bell", pos = { x = x + 0.5, y = y, z = z + 0.5 }, model = "trial_bell", size = { x = 1.2, y = 1.8, z = 0.6 } })
    hall = { pos = { x = x + 0.5, y = y, z = z + 0.5 } }
end

-- Everything a world has that the land itself has not, at its own places.
function build_world(at)
    local sx, sz = at.start[1], at.start[2]
    for i, spot in RUIN_SPOTS do
        local place = at.found["ruin" .. i]
        for far = 1, 3, 0.25 do
            local x, z = sx + spot[1] * far, sz + spot[2] * far
            place = place or (not on_site(at, x, z) and flat_place(x, z) or nil)
        end
        if place then
            at.found["ruin" .. i] = place
            build_ruin(i, place)
        end
    end
    build_hall(sx, sz, at.found)
    bosses.place(at)
    city.place(at, ground_at)
    nodes.on = true
end

-- Would a ruin here stand in a lair or a dead city?
function on_site(at, x, z)
    for id, c in at do
        if id == "found" then
            continue
        end
        local r = if city.BY[id] then 62 else 24
        if id ~= "start" and math.abs(x - c[1]) < r + 8 and math.abs(z - c[2]) < r + 8 then
            return true
        end
    end
    return false
end

-- Dummies are as good as new after a moment.
game.every(2, function()
    for _, id in game.entities("dummy") do
        local hp = health.get(id)
        if hp < 400 and hp == game.prop(id, "before") then
            health.heal(id, 400)
        end
        game.set_prop(id, "before", health.get(id))
    end
end)

-- The bell: three waves of creatures, tougher with the ringer's level.
local trial

local function next_wave(p)
    trial.wave += 1
    trial.foes, trial.ends = {}, game.time() + 90
    local tough = 1.6 + 0.12 * ((saves.data(p, "xp") or 0) // 100) + 0.4 * trial.wave
    local kinds = ({ { "gloomling", "gloomling", "gloomling" }, { "gloomling", "gloomling", "rattler", "puffcap" }, { "gloomling", "gloomling", "gloomling", "rattler", "rattler", "puffcap" } })[trial.wave]
    for i, kind in kinds do
        local a = i / #kinds * math.pi * 2
        local pos = { x = hall.pos.x + math.cos(a) * 4.2, y = hall.pos.y + 0.1, z = hall.pos.z + 1 + math.sin(a) * 3.5 }
        table.insert(trial.foes, spawn_foe(kind, pos, true, tough))
    end
    kit.message(p, "Wave " .. trial.wave .. " of 3", 2.5)
end

game.every(0.5, function()
    if not trial then
        return
    end
    local p, left = trial.p, 0
    for _, id in trial.foes do
        if game.entity(id) then
            left += 1
        end
    end
    local e = game.entity(p)
    if not e or health.is_dead(p) or kit.dist(e.pos, hall.pos) > 45 or game.time() > trial.ends then
        for _, id in trial.foes do
            if game.entity(id) then
                game.effect("poof", game.entity(id).pos)
                game.remove(id)
            end
        end
        trial = nil
        if e then
            hint(p, "The trial is over. Ring the bell to try again.", 5)
        end
    elseif left == 0 and not trial.resting then
        if trial.wave == 3 then
            trial = nil
            xp(p, 60)
            give(p, "glowshard", 4)
            give(p, "tonic", 1)
            flag(p, "trial_won")
            sound.to(p, "jingle_win", 0.25)
            kit.message(p, "The trial is won!", 4)
        else
            trial.resting = true
            game.after(2.5, function()
                if trial then
                    trial.resting = nil
                    next_wave(p)
                end
            end)
        end
    end
end)

-- Right click on what stands in the hall.
function use_hall(p, id)
    local e = game.entity(id)
    if not e then
        return false
    end
    if e.kind == "war_table" then
        open_table(p, e.props.owner)
        return true
    elseif e.kind == "altar" then
        bosses.summon(p, e.props.boss)
        return true
    elseif e.kind == "bell" then
        if trial then
            hint(p, "The trial is on already.", 2)
        else
            sound.at("bell", e.pos, 0.35)
            trial = { p = p, wave = 0, foes = {} }
            next_wave(p)
        end
        return true
    elseif e.kind == "oath" then
        local c = classes.BY_ID[e.props.class]
        if count(p, c.weapon) > 0 then
            hint(p, "You carry " .. c.label .. " already.", 2)
            return true
        end
        give(p, c.weapon, 1)
        -- into the hand at once, if there is room on the hotbar
        for i = 1, 9 do
            local it = st(p).inv[i]
            if it and it.id == c.weapon then
                st(p).sel = i
            end
        end
        refresh(p)
        flag(p, "oath")
        sound.to(p, "sk_paladin_5", 0.3)
        require("flair").effect("holy_aura", game.entity(p).pos)
        kit.message(p, c.name .. ": " .. c.label, 3)
        hint(p, "1 to 5: skills     Left click: strike     Wheel or 6 to 9: hold something else     Point at them in the inventory (E) to read them", 9)
        return true
    end
    return false
end

-- What a weapon on its stand is, for whoever looks at it.
game.every(0.3, function()
    for _, q in kit.players() do
        local s = st(q.id)
        if hall and kit.dist(q.pos, hall.pos) < 14 and not s.menu then
            local aim, eye = aiming.of(q.id)
            local hit = aim and game.hit_scan(eye, aim, REACH, past(q.id, eye))
            local e = hit and hit.id and game.entity(hit.id)
            if e and (e.kind == "oath" or e.kind == "bell") then
                if s.looking ~= hit.id then
                    s.looking = hit.id
                    local c = classes.BY_ID[e.props.class]
                    hint(q.id, if c then c.label .. ", the " .. c.name .. "'s weapon. " .. c.about .. ". Right click: take it" else "Trial bell. Right click: three waves come for you", 6)
                end
            else
                s.looking = nil
            end
        end
    end
end)

---------------------------------------------------------------- the Warden

function wake_warden(p, at)
    kit.message(nil, "The heartstone hums. Something answers...", 4)
    game.effect("magic_sparkle", { x = at.x, y = at.y + 1, z = at.z })
    game.after(5, function()
        local e = game.entity(p)
        local spot = e and (spot_near(e.pos, under_ground(e.pos), 8, 13) or at)
        if not spot then
            return
        end
        require("flair").effect("explosion", spot)
        sound.at("boom", spot, 0.2)
        sound.at("warden_voice", spot, 0.4)
        local id = game.spawn({
            kind = "warden", name = "The Warden", pos = spot, rig = "warden", script = "kit/enemy",
            props = enemy_props(26, 1100, { stomp = false, sight = 60, run = false, reach = 0 }),
        })
        kit.message(nil, "The Warden is awake. Keep moving!", 4)
        local timer
        timer = game.every(3, function()
            local w = game.entity(id)
            if not w then
                game.cancel(timer)
                game.ui_set(nil, "boss", nil)
                return
            end
            local target, d = kit.nearest_player(w.pos, 40)
            local te = target and game.entity(target)
            if te and d > 4 then
                local from = { x = w.pos.x, y = w.pos.y + 1.6, z = w.pos.z }
                moves.foe(id, "attack")
                sound.at("zap_shot", from, 0.3)
                game.flare("lh_glint", id, { part = "hand_r", color = "#c070ff" })
                game.shoot({ from = from, dir = { x = te.pos.x - from.x, y = te.pos.y + 1 - from.y, z = te.pos.z - from.z }, speed = 17, owner = id, damage = 18, radius = 0.25, effect = "magic_sparkle", model = "", life = 4 })
            end
            if #game.entities("gloomling") < 3 and game.random() < 0.3 then
                spawn_foe("gloomling", { x = w.pos.x + 1.5, y = w.pos.y + 0.2, z = w.pos.z })
            end
            if target then
                hint(target, "Warden: " .. math.ceil(100 * health.get(id) / 1100) .. "%", 3.5)
            end
        end)
    end)
end

---------------------------------------------------------------- kegs

local function light_keg(p, t)
    if t.lit then
        return
    end
    t.lit = true
    local c = { x = t.x + 0.5, y = t.y + 0.5, z = t.z + 0.5 }
    for i = 0, 4 do
        game.after(i * 0.5, function()
            game.effect("sparks", { x = c.x, y = c.y + 0.5, z = c.z }, { x = 0, y = 1, z = 0 })
            sound.at("fuse", c, 0.3)
        end)
    end
    game.after(2.6, function()
        if t.gone then
            return
        end
        land.remove(p, t.x, t.y, t.z)
        city.hit(c, 4.5, 420, p)
        require("flair").effect("explosion", c)
        sound.at("boom", c, 0.4)
        for _, id in game.hit_sphere(c, 4.5, nil, true) do
            game.damage(id, 45, p)
        end
        for dy = 3, -3, -1 do
            for dx = -3, 3 do
                for dz = -3, 3 do
                    local far = dx * dx + dy * dy + dz * dz
                    if far < 8 + hash(t.x + dx, t.y + dy, t.z + dz) * 4 then
                        local x, y, z = t.x + dx, t.y + dy, t.z + dz
                        local name, other = land.name(x, y, z)
                        local b = B[name]
                        if name == "keg" then
                            light_keg(p, other)
                        elseif b and b.hard and not (other and other.loot) and not city.owns(x, y, z) then
                            if b.drop and game.random() < 0.3 and (b.tier or 0) < 3 then
                                spill(bag.new(b.drop, 1), middle(x, y, z))
                            end
                            if name == "chest" or name == "kiln" then
                                break_block(p, x, y, z, "lost")
                            else
                                land.remove(p, x, y, z)
                            end
                        end
                    end
                end
            end
        end
        game.after(0.4, function()
            for dx = -3, 3 do
                for dz = -3, 3 do
                    land.settle(p, t.x + dx, t.y + 3, t.z + dz)
                end
            end
        end)
    end)
end

---------------------------------------------------------------- using things

local function sleep(p)
    local e = game.entity(p)
    game.set_prop(p, "checkpoint", { x = e.pos.x, y = e.pos.y + 0.1, z = e.pos.z })
    saves.set_data(p, "home", string.format("%.2f,%.2f,%.2f", e.pos.x, e.pos.y + 0.1, e.pos.z))
    flag(p, "slept")
    local _, night = clock()
    if not night then
        sound.to(p, "ui_click", 0.25)
        kit.message(p, "This is home now. Come back at night to sleep.", 4)
        return
    end
    for _, kind in FOES do
        if #game.near(e.pos, 10, kind) > 0 then
            hint(p, "Not with something prowling so close.", 3)
            return
        end
    end
    game.set_time_of_day(6.2, DAY_MINUTES)
    health.heal(p, 60)
    st(p).food = math.max(10, st(p).food - 15)
    sound.to(p, "rest", 0.4)
    kit.message(p, "You slept till morning.", 3)
end

local function use_thing(p, t)
    local s = st(p)
    local at = middle(t.x, t.y, t.z)
    if t.name == "workbench" then
        open_menu(p, "bench")
        sound.to(p, "bag_open", 0.3)
    elseif t.name == "kiln" then
        s.kiln = kiln_of(p, t)
        sound.at("build", at, 0.25, "stone")
        open_menu(p, "kiln")
    elseif t.name == "chest" then
        s.chest, s.chest_key = chest_of(p, t), chest_key(t)
        sound.at("chest_open", at, 0.35)
        open_menu(p, "chest")
    elseif t.name == "door" then
        if t.open and in_the_way(t.x, t.y, t.z) then
            return true
        end
        land.swing_door(t)
        sound.at(if t.open then "door_creak" else "door_shut", at, 0.35)
    elseif t.name == "bed" then
        sleep(p)
    elseif t.name == "keg" then
        hint(p, "Run!", 2)
        light_keg(p, t)
    else
        return false
    end
    moves.swing(p, "use")
    return true
end

local function strike(p, hit)
    local s = st(p)
    local e = game.entity(hit.id)
    if not e or e.is_player or not (combat.FOES[e.kind] or e.kind == "animal") or game.time() < s.next_hit then
        return
    end
    s.next_hit = game.time() + 0.35
    local it = held(p)
    local d = it and I[it.id]
    if it and it.id == "maul" then
        s.next_hit = game.time() + 0.6
        for _, id in combat.around(hit.point, 1.8) do
            if id ~= hit.id then
                game.damage(id, 18, p)
            end
            combat.throw(id, game.entity(p).pos, 7, 4)
        end
    end
    s.back = not s.back
    moves.act(p, if not (d and d.tool) then "thrust" elseif s.back then "slash" else "slash_back")
    game.effect("hit", hit.point)
    feel.landed(p, hit.point, it and it.id == "maul" or d and d.tool == "sword")
    if e.kind ~= "zombie" and e.kind ~= "warden" and e.kind ~= "boss" and combat.FOES[e.kind] and e.kind ~= "dummy" and e.kind ~= "nest" and not (it and it.id == "maul") and not game.prop(e.id, "raid") then
        combat.throw(hit.id, game.entity(p).pos, 3, 3.2) -- knocked back a step
    end
    sound.at(if d and d.tool == "sword" then "sword_hit" else "tool_hit", hit.point, 0.4)
    game.damage(hit.id, d and d.damage or 7, p)
    if d and d.tool then
        wear(p, s.sel)
    end
end

-- A swing of the maul at a wall of a dead city.
function maul_wall(p, aim, eye)
    local s = st(p)
    local hit = game.raycast(eye, aim, 4.2)
    if not hit or game.time() < s.next_hit or not city.at(hit.point.x, hit.point.z, 1) then
        return false
    end
    s.next_hit = game.time() + 0.6
    game.swing(p)
    moves.act(p, "smash")
    game.after(0.24, function()
        if city.hit(hit.point, 1.7, 150, p) > 0 then
            wear(p, s.sel)
        end
    end)
    return true
end

-- A breach charge flies, sticks where it lands and goes off.
local arrows = {} -- arrows of players in the air
local charges = {}
local function throw_charge(p, aim, eye)
    local id = game.shoot({
        from = { x = eye.x + aim.x * 0.6, y = eye.y + aim.y * 0.6, z = eye.z + aim.z * 0.6 }, dir = { x = aim.x, y = aim.y + 0.12, z = aim.z }, speed = 20, gravity = 12, life = 4,
        owner = p, radius = 0.15, model = "p_charge", effect = "sparks", sound = "",
    })
    if id then
        charges[id] = p
        sound.at("throw", eye, 0.35)
    end
end
game.on("projectile_hit", function(hit)
    if arrows[hit.id] then
        arrows[hit.id] = nil
        sound.at("arrow_hit", hit.pos, 0.8)
        return
    end
    local p = charges[hit.id]
    if not p then
        return
    end
    charges[hit.id] = nil
    local at = hit.pos
    local stuck = game.spawn({ kind = "charge", pos = { x = at.x, y = at.y - 0.12, z = at.z }, model = "p_charge" })
    local blink = game.light(at, 3, { color = "#ff5030", strength = 3, seconds = 1.2, flicker = 1 })
    for i = 0, 3 do
        game.after(i * 0.3, function()
            sound.at("beep", at, 0.6)
        end)
    end
    game.after(1.2, function()
        game.unmark(blink)
        if stuck then
            game.remove(stuck)
        end
        require("flair").effect("explosion", at)
        game.light(at, 14, { color = "#ffb060", strength = 12, seconds = 0.5, to_radius = 3 })
        sound.at("boom", at, 0.4)
        city.hit(at, 3.6, 330, p)
        for _, id in game.hit_sphere(at, 4, nil, true) do
            local e = game.entity(id)
            if e and not e.is_player then
                game.damage(id, if e.kind == "nest" then 130 else 60, p)
                combat.throw(id, at, 11, 7)
            elseif id == p then
                game.damage(id, 15, p)
            end
        end
    end)
end)

-- Right click: what is looked at first, then what is in the hand.
local function use(p, aim, eye, again)
    local s = st(p)
    if held(p) and held(p).id == "breach_charge" then
        if not again then
            throw_charge(p, aim, eye)
            use_held(p)
            moves.swing(p, "cast")
        end
        return
    end
    local hit = game.hit_scan(eye, aim, REACH, past(p, eye))
    if hit and hit.id then
        if not again and not use_hall(p, hit.id) then
            feed(p, hit.id)
        end
        return
    end
    local x, y, z
    if hit then
        x, y, z = cells_of(hit)
        local _, t = land.name(x, y, z)
        if t and B[t.name].use then
            if not again then
                use_thing(p, t)
            end
            return
        end
    end
    local it = held(p)
    local d = it and I[it.id]
    if not d then
        return
    end
    if B[it.id] then
        if hit then
            place(p, hit, aim)
        end
    elseif it.id == "town_center" then
        if again then
            return
        end
        local far = hit or game.raycast(eye, aim, 14)
        if not far then
            hint(p, "Point at open ground.", 2)
            return
        end
        local why = town.found(p, far.point)
        if why then
            hint(p, why .. ".", 3)
            sound.to(p, "ui_error", 0.2)
        else
            use_held(p)
            sound.at("build", far.point, 0.4, "planks")
            kit.message(p, "You found a town!", 4)
            hint(p, "Your first three villagers are building the town center", 8)
        end
    elseif again then
        return
    elseif d.part then
        -- armour goes on, and what was on comes to the hand
        s.inv[BAG + d.part], s.inv[s.sel] = it, s.inv[BAG + d.part]
        s.dirty = true
        sound.to(p, "equip", 0.4)
        hint(p, d.label .. " on.", 2)
        refresh(p)
    elseif it.id == "hoe" and hit then
        till(p, x, y, z)
    elseif it.id == "seeds" and hit then
        plant(p, x, y, z)
    elseif d.food and d.food > 0 and s.food > 96 then
        hint(p, "You are full.", 2)
    elseif it.id == "bow" and count(p, "arrow") < 1 then
        hint(p, "No arrows: a stone, a stick and a feather make four.", 3)
    end
end

-- Held down: eating takes a moment, a bow draws, blocks go on being placed.
local function hold_use(p, s, dt)
    local down = not s.menu and not s.restoring and not health.is_dead(p) and game.held(p, "secondary")
    local it = held(p)
    local d = it and I[it.id]
    if d and d.food and down and (d.heals or s.food <= 96) then
        if s.eating ~= s.sel then
            s.eating, s.chew = s.sel, 0
        end
        s.chew += dt
        if s.chew % 0.3 < dt then
            moves.swing(p, "eat")
            sound.to(p, if d.heals then "gulp" else "eat", 0.4)
        end
        game.ui_set(p, "draw", math.floor(100 * s.chew / 1.2))
        if s.chew >= 1.2 then
            s.eating = nil
            s.food = math.min(100, s.food + d.food)
            if d.heals then
                health.heal(p, d.heals)
                sound.to(p, "heal", 0.3)
                require("flair").effect("heal_aura", game.entity(p).pos)
            end
            use_held(p)
            flag(p, "ate")
            show_vitals(p)
            game.ui_set(p, "draw", nil)
        end
        return
    elseif s.eating then
        s.eating = nil
        game.ui_set(p, "draw", nil)
    end
    if it and it.id == "bow" and down and count(p, "arrow") > 0 then
        if not s.drawn then
            sound.to(p, "bow_draw", 0.35)
            moves.draw(p, true)
        end
        s.drawn = math.min(1, (s.drawn or 0) + dt)
        game.ui_set(p, "draw", math.floor(100 * s.drawn))
        return
    elseif s.drawn then
        local power = s.drawn
        s.drawn = nil
        moves.draw(p, false)
        game.ui_set(p, "draw", nil)
        local aim, eye = aiming.of(p)
        if aim and it and it.id == "bow" and power > 0.15 and take(p, "arrow", 1) then
            local flying = game.shoot({
                from = { x = eye.x + aim.x * 0.5, y = eye.y + aim.y * 0.5 - 0.1, z = eye.z + aim.z * 0.5 }, dir = aim, speed = 14 + 34 * power, gravity = 9, owner = p,
                damage = math.floor(8 + 26 * power), radius = 0.15, effect = "hit", sound = "",
            })
            if flying then
                arrows[flying] = true
            end
            sound.at("bow_shot", eye, 0.35)
            moves.swing(p, "shoot")
            wear(p, s.sel)
        end
    end
    if down and it and B[it.id] then
        s.again = (s.again or 0.3) - dt
        if s.again <= 0 then
            s.again = 0.2
            local aim, eye = aiming.of(p)
            if aim then
                use(p, aim, eye, true)
            end
        end
    else
        s.again = 0.3
    end
end

-- Third person: the camera fits the body, and the block in view has its outline.
local function behind(p, s)
    if not aiming.third(p) then
        return
    end
    local e = game.entity(p)
    if s.cam_rig ~= e.rig then
        s.cam_rig = e.rig
        title.view(p)
    end
    s.look = (s.look or 0) + 1
    if s.look % 3 == 0 then
        local hit
        if not s.menu and not s.restoring and not health.is_dead(p) and not spells.class_of(p) then
            local dir, eye = game.aim(p)
            local skip = dir and past(p, eye)
            dir = aiming.fix(p, dir, eye, skip)
            hit = dir and game.hit_scan(eye, dir, REACH, skip)
        end
        aiming.outline(p, if hit and not hit.id then hit else nil, s.mining and s.mining.t / s.mining.time)
    end
end

game.on("tick", function(dt)
    for p, s in state do
        if game.entity(p) then
            mine(p, s, dt)
            hold_use(p, s, dt)
            behind(p, s)
            local c = spells.class_of(p)
            if c then
                show_hand(p) -- an animal shape has its own paws
                if not s.menu and not s.restoring and not health.is_dead(p) and game.held(p, "primary") then
                    local aim, eye = aiming.of(p)
                    if aim then
                        spells.strike(p, aim, eye)
                    end
                end
            end
        end
    end
end)

suits.on_smash = function(p, x, y, z)
    break_block(p, x, y, z)
end

game.on("tick", function()
    suits.tick(function(p)
        local s = state[p]
        return not s or s.menu ~= nil or s.restoring
    end)
end)

local function pick_slot(p, slot)
    st(p).sel = slot
    stop_mining(p)
    refresh(p)
end

game.on("action", function(p, which, aim, eye)
    local s = st(p)
    if title.is_open(p) or s.menu == "title" then
        if which == "menu" then
            title.esc(p)
        end
        return
    elseif which == "menu" then
        -- Esc shuts what is open, or opens the menu. It also presses a "close" button, before
        -- or after this: once shut, it stays shut for a moment. A held Esc is one press.
        if overview.again(s.keys, "menu", 0.55) then
            return
        elseif s.menu == "menu" and title.esc(p) then
            return
        elseif s.menu then
            close_menu(p)
        elseif game.time() - (s.shut or -9) <= 0.3 then
            s.shut = game.time()
        elseif not s.restoring then
            pause(p)
        end
        return
    end
    if health.is_dead(p) or s.restoring then
        return
    end
    if overview.action(p, which, aim, eye) then
        return
    end
    if not s.menu then
        aim, eye = aiming.fix(p, aim, eye, past(p, eye))
    end
    if which == "interact" or which == "inventory" then
        if s.menu then
            close_menu(p)
            return
        end
        local hit = which == "interact" and game.hit_scan(eye, aim, REACH, past(p, eye))
        local at = hit and hit.id and game.entity(hit.id)
        if at and at.kind == "war_table" then
            open_table(p, at.props.owner)
            return
        end
        if hit and not hit.id then
            local x, y, z = cells_of(hit)
            local _, t = land.name(x, y, z)
            if t and B[t.name].use then
                use_thing(p, t)
                return
            end
        end
        game.ui_set(p, "note", nil)
        open_menu(p, "bag")
        sound.to(p, "bag_open", 0.3)
        flag(p, "opened_bag")
        return
    end
    if s.menu then
        return
    end
    if which == "key0" then -- R
        if suits.of(p) then
            local word = suits.press(p)
            if word then
                hint(p, word .. ".", 1.5)
            end
            show_hand(p)
        else
            hint(p, "R is for suits: press E and click one to wear it.", 3)
        end
        return
    end
    local key = string.match(which, "^key([1-9])$")
    local class = spells.class_of(p)
    if class and key and tonumber(key) <= 5 then
        local name, why = spells.cast(p, tonumber(key), aim, eye)
        if why then
            hint(p, why .. ".", 1.5)
            sound.to(p, "ui_error", 0.12)
        elseif name then
            flag(p, "cast_" .. class.id)
            s.casts = (s.casts or 0) + 1
            if s.casts == 3 then
                guide.did(p, "oath_skills")
            end
        end
    elseif key then
        pick_slot(p, tonumber(key))
    elseif which == "scroll_up" then
        pick_slot(p, (s.sel - 2) % 9 + 1)
    elseif which == "scroll_down" then
        pick_slot(p, s.sel % 9 + 1)
    elseif which == "drop" then
        local it = held(p)
        if it then
            spill({ id = it.id, n = 1, left = it.left }, { x = eye.x, y = eye.y - 0.4, z = eye.z }, 1.5, { x = aim.x * 1.8, z = aim.z * 1.8 })
            use_held(p)
            moves.swing(p, "use")
            sound.at("throw", eye, 0.16)
        end
    elseif which == "primary" and class then
        spells.strike(p, aim, eye)
    elseif which == "primary" then
        local hit = game.hit_scan(eye, aim, 3.6, past(p, eye))
        if aiming.third(p) and not (hit and hit.id) then
            -- from behind it is hard to point exactly: whoever is in front will do
            local id, e = combat.target(p, aim, eye, 3.2)
            if id then
                hit = { id = id, point = { x = e.pos.x, y = e.pos.y + math.min(1, (e.size and e.size.y or 1.4) * 0.6), z = e.pos.z } }
            end
        end
        if hit and hit.id then
            strike(p, hit)
        elseif held(p) and held(p).id == "maul" then
            maul_wall(p, aim, eye)
        elseif not hit and game.time() >= s.next_hit then
            -- through the air: the body swings too, not only the arm
            s.next_hit = game.time() + 0.35
            s.back = not s.back
            local d = held(p) and I[held(p).id]
            moves.act(p, if not (d and d.tool) then "thrust" elseif s.back then "slash" else "slash_back")
        end
    elseif which == "secondary" then
        s.again = 0.3
        use(p, aim, eye)
    end
end)

---------------------------------------------------------------- hunger, falling, air, armour

kit.on("damage", function(id)
    if kit.is_player(id) then
        show_vitals(id)
    end
end)

-- Armour turns away blows (not hunger or falls), and wears.
health.filter(function(id, amount, by)
    -- a boss's warned blows go through armour: dodge them instead
    if state[id] and (state[id].restoring or (state[id].menu == "menu" and #game.players() == 1)) then
        return 0
    elseif state[id] and by and by ~= id and not kit.is_player(by) then
        amount *= worlds.hard().harm
    end
    local cut = if by and by ~= id and state[id] and not bosses.piercing then armour_cut(id) else 0
    if cut > 0 then
        for i = BAG + 1, SLOTS do
            wear(id, i)
        end
    end
    return amount * (1 - cut)
end)

game.on("tick", function(dt)
    for _, p in game.players() do
        local s, e = state[p], game.entity(p)
        if s and e and not s.restoring then
            local y = e.pos.y
            local drop = (s.last_y or y) - y
            s.last_y = y
            if drop > 2 or drop < -2 then
                s.fallen = nil -- moved by the game, not falling
            elseif drop / dt > 9.5 then
                s.fallen = (s.fallen or 2) + drop
            elseif s.fallen then
                if drop / dt < 4 then
                    local d = s.fallen
                    s.fallen = nil
                    if d > 3.6 and not combat.is_soft(p) and not game.in_water(p) and not health.is_dead(p) then
                        game.damage(p, math.floor((d - 3) * 6))
                        hint(p, "Ouch. That was a long way down.", 2)
                    end
                end
            end
        end
    end
end)

game.every(1, function()
    for _, q in kit.players() do
        local p = q.id
        local s = st(p)
        if not health.is_dead(p) and not s.restoring and s.menu ~= "town" then
            local moved = if s.walk_from then kit.dist(s.walk_from, q.pos) else 0
            s.walk_from = q.pos
            local least = if worlds.hard().calm then 20 else 0
            s.food = math.max(math.min(s.food, least), s.food - (0.05 + (if moved > 5.5 then 0.12 elseif moved > 2 then 0.04 else 0)) * (worlds.hard().hunger or 1))
            local hp, max = health.get(p), health.max(p)
            if s.food <= 0 then
                game.damage(p, 2)
                hint(p, "You are starving. Find something to eat.", 2)
            elseif s.food > 55 and hp < max then
                health.heal(p, 2)
                s.food -= 0.25
            elseif s.food < 20 and game.random(12) == 1 then
                hint(p, "You are hungry.", 3)
            end
            local head = game.voxel({ x = q.pos.x, y = q.pos.y + 1.55, z = q.pos.z })
            if head == "water" then
                s.air -= 7
                if s.air <= 0 then
                    s.air = 0
                    game.damage(p, 8)
                end
            else
                s.air = math.min(100, s.air + 30)
            end
            show_vitals(p)
        end
    end
end)

---------------------------------------------------------------- dying: your things wait in a satchel

local function drop_satchel(p, pos, text)
    local s = st(p)
    if s.satchel and game.entity(s.satchel) then
        game.remove(s.satchel)
    end
    s.satchel = game.spawn({ kind = "satchel", name = "Your satchel", pos = pos, model = "satchel", size = { x = 0.7, y = 0.7, z = 0.7 } })
    s.satchel_pos, s.satchel_text = pos, text
end

kit.on("death", function(id)
    if not kit.is_player(id) then
        return
    end
    close_menu(id)
    stop_mining(id)
    spells.reset(id)
    show_vitals(id)
    local s, e = st(id), game.entity(id)
    s.food = 70
    if not e or not next(s.inv) then
        return
    end
    if bosses.fighting(id) or city.at(e.pos.x, e.pos.z, 20) then
        game.after(3.5, function()
            if state[id] then
                hint(id, "In a lair or a dead city your things stay with you. Hurry back!", 6)
            end
        end)
        return
    end
    -- an older satchel's things are added, so nothing is lost
    local all = bag.decode(saves.data(id, "satchel"))
    for i = 1, SLOTS do
        if s.inv[i] then
            bag.put(all, 1, 60, s.inv[i])
        end
    end
    s.inv, s.dirty = {}, true
    local text = bag.encode(all, 60)
    saves.set_data(id, "satchel", text)
    saves.set_data(id, "satchel_at", string.format("%.2f,%.2f,%.2f", e.pos.x, e.pos.y, e.pos.z))
    drop_satchel(id, e.pos, text)
    refresh(id)
    game.after(3.5, function()
        if state[id] then
            hint(id, "Your things are in a satchel where you fell.", 7)
        end
    end)
end)

game.every(0.5, function()
    for p, s in state do
        local e = s.satchel and game.entity(p)
        if e and not health.is_dead(p) and kit.dist(e.pos, s.satchel_pos) < 1.8 then
            if game.entity(s.satchel) then
                game.remove(s.satchel)
            end
            s.satchel = nil
            for _, stack in bag.decode(s.satchel_text) do
                local part = I[stack.id].part
                if part and not s.inv[BAG + part] then
                    s.inv[BAG + part] = stack
                else
                    give(p, stack.id, stack.n, stack.left)
                end
            end
            s.dirty = true
            saves.set_data(p, "satchel", nil)
            saves.set_data(p, "satchel_at", nil)
            refresh(p)
            sound.to(p, "equip", 0.4)
            hint(p, "You have your things back.", 3)
        end
    end
end)

---------------------------------------------------------------- the biome bosses

bosses.setup({
    give = give, ground = ground_at, enemy_props = enemy_props,
    class_of = function(p)
        local it = held(p)
        return it and I[it.id] and I[it.id].class
    end,
    note = function(p, text, seconds)
        hint(p, text, seconds or 4)
    end,
    beaten = function(p)
        guide.did(p, "oath_boss")
    end,
})

---------------------------------------------------------------- the town

feel.setup({
    hint = function(p, text, seconds)
        hint(p, text, seconds)
    end,
    playing = function(p)
        local s = state[p]
        return s ~= nil and not s.restoring and s.menu ~= "title" and not title.is_open(p)
    end,
    has_class = function(p)
        return spells.class_of(p) ~= nil
    end,
})
guide.setup({
    playing = function(p)
        local s = state[p]
        return s ~= nil and not s.restoring and s.menu ~= "title" and not title.is_open(p)
    end,
    has_class = function(p)
        return spells.class_of(p) ~= nil
    end,
    flag = flag,
    held = function(p)
        return held(p) and held(p).id
    end,
    in_town = function(p)
        local t, e = town.towns[p], game.entity(p)
        return t ~= nil and t.builds[1] ~= nil and (st(p).menu == "town" or kit.dist(town.middle_of(t.builds[1]), e.pos) < 22)
    end,
})
town.setup({
    give = give, take = take, count = count, spawn_foe = spawn_foe,
    note = function(p, text, seconds)
        hint(p, (string.gsub(text .. ".", "!%.$", "!")), seconds or 4)
    end,
    avoid = function(x, z, r)
        if bosses.near_lair(x, z, r) or city.at(x, z, 14 + r) then
            return true
        end
        if hall and math.abs(x - hall.pos.x) < 15 + r and math.abs(z - hall.pos.z) < 15 + r then
            return true
        end
        for _, ruin in ruins do
            if math.abs(x - ruin.pos.x) < 9 + r and math.abs(z - ruin.pos.z) < 9 + r then
                return true
            end
        end
        return false
    end,
    founded = function(p)
        flag(p, "founded")
        xp(p, 25)
        kit.message(p, "Your town center stands", 4)
        hint(p, "Go in and press E at the map table: run your town from above", 12)
    end,
})
function at_start(x, z)
    local w = worlds.current()
    return w ~= nil and math.abs(x - w.at.start[1]) + math.abs(z - w.at.start[2]) < 6
end
nodes.setup(function(x, z)
    if bosses.near_lair(x, z, 0) or city.at(x, z, 11) then
        return false
    end
    if town.building_at(x, z) or at_start(x, z) then
        return false
    end
    if hall and math.abs(x - hall.pos.x) < 14 and math.abs(z - hall.pos.z) < 14 then
        return false
    end
    for _, ruin in ruins do
        if math.abs(x - ruin.pos.x) < 9 and math.abs(z - ruin.pos.z) < 9 then
            return false
        end
    end
    return true
end)
zombies.setup({
    note = function(p, text, seconds)
        hint(p, text, seconds)
    end,
    break_other = function(x, y, z)
        land.lose(x, y, z)
        land.remove(nil, x, y, z)
        sound.at("rock_break", { x = x + 0.5, y = y + 0.5, z = z + 0.5 }, 0.2)
    end,
    fell = function(p, kind, pos, n)
        xp(p, n, pos)
        local at = { x = pos.x, y = pos.y + 0.5, z = pos.z }
        local r = game.random()
        if kind == "brute" then
            spill(bag.new("raw_iron", game.random(2, 4)), at)
            spill(bag.new("gold", 2), at)
        elseif r < 0.12 then
            spill(bag.new("gold", 1), at)
        elseif r < 0.24 then
            spill(bag.new("gloom", 1), at)
        elseif r < 0.3 then
            spill(bag.new("coal", 2), at)
        end
    end,
    freed = function(p, c)
        local key = "city_" .. c.id
        guide.did(p, "oath_city")
        kit.message(p, c.name .. " is free of the dead!", 7)
        sound.to(p, "jingle_win", 0.4)
        give(p, "gold", 20)
        give(p, "breach_charge", 4)
        if not saves.data(p, key) then
            flag(p, key)
            xp(p, 200)
            give(p, "starstone", 5)
        end
        game.track("city_free", p)
    end,
})
land.on_cell = city.changed_cell
raid.setup({
    spawn_foe = spawn_foe,
    note = function(p, text, seconds)
        hint(p, (string.gsub(text .. ".", "!%.$", "!")), seconds or 5)
    end,
})
overview.setup({
    close = function(p, esc)
        close_menu(p)
        if esc then
            overview.again(st(p).keys, "menu", 0.55) -- the same Esc, if it stays down
        end
    end,
    clock = clock, label = lower,
    note = function(p, text, seconds)
        hint(p, (string.gsub(text .. ".", "!%.$", "!")), seconds)
    end,
})

dev.setup({
    data = saves.data, set_data = saves.set_data,
    give = give, hint = hint, refresh = refresh, st = st, spawn_foe = spawn_foe, spawn_animal = spawn_animal, ground = ground_at, xp = xp,
    rain = set_rain, close = close_menu, wear_suit = wear_suit, day_minutes = DAY_MINUTES,
    day = function()
        return day
    end,
    set_day = function(n)
        day = n
    end,
    hall = function()
        return hall
    end,
    ruins = function()
        return ruins
    end,
})

---------------------------------------------------------------- joining, leaving and saving

local function vec_of(text)
    local x, y, z = string.match(text or "", "^(%-?[%d%.]+),(%-?[%d%.]+),(%-?[%d%.]+)$")
    return x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) }
end

-- Someone comes: the main menu first.
game.on("join", function(p)
    state[p] = nil
    game.set_inventory(p, false)
    game.set_keys(KEYS, p)
    saves.bring_old(p)
    to_title(p)
end)

function to_title(p)
    local s = st(p)
    s.restoring, s.menu = true, "title" -- nothing in the world reaches them
    game.block_cursor(p, nil)
    game.hold(p, nil)
    title.open(p)
end

-- Into the world that is open (worlds.luau), as this hero. first: nobody is
-- in it yet, so it is their day that counts.
function enter_world(p, hero, first)
    land.forget_player(p)
    state[p] = nil
    local s = st(p)
    s.restoring, s.menu = true, "title"
    local who = heroes.BY_ID[hero] or heroes.LIST[1]
    saves.show_log(p)
    game.set_prop(p, "body", who.rig)
    game.set_prop(p, "arm", who.arm)
    game.rig(p, who.rig)
    s.food = saves.data(p, "food") or 100
    if saves.data(p, "started") == 3 then
        s.inv = bag.decode((saves.data(p, "bag1") or string.rep("0", 100)) .. (saves.data(p, "bag2") or ""))
    else
        bag.put(s.inv, 1, BAG, bag.new("berries", 3))
        for _, g in who.gift or {} do
            bag.put(s.inv, 1, BAG, bag.new(g[1], g[2]))
        end
        s.dirty = true
        saves.set_data(p, "started", 3)
    end
    if first then
        -- (the server goes on where the last one left it, whoever comes back first)
        if not server_hour then
            day = saves.data(p, "day") or 1
        end
        game.set_time_of_day(server_hour or saves.data(p, "hour") or 7, DAY_MINUTES)
        first_clock, was_night = true, false
    end
    xp(p, 0)
    game.set_prop(p, "max_hp", math.min(200, 100 + 5 * ((saves.data(p, "xp") or 0) // 100)))
    health.heal(p, 200)
    local start = worlds.current().at.start
    start = { x = start[1] + 0.5, y = (ground_at(start[1] + 0.5, start[2] + 0.5) or 20) + 0.1, z = start[2] + 0.5 }
    game.set_prop(p, "checkpoint", vec_of(saves.data(p, "home")) or start)
    game.move(p, vec_of(saves.data(p, "at")) or start)
    refresh(p)
    show_vitals(p)
    if not saves.data(p, "town_kit") then
        if s.inv[9] then
            bag.put(s.inv, 1, BAG, bag.new("town_center", 1))
        else
            s.inv[9] = bag.new("town_center", 1) -- in sight, at the end of the hotbar
        end
        s.dirty = true
        saves.set_data(p, "town_kit", true)
        refresh(p)
    end
    town.forget(p)
    town.restore(p)
    local function finish()
        if state[p] ~= s then
            return -- gone again meanwhile
        end
        local at = vec_of(saves.data(p, "at")) or start
        if at and game.entity(p) then
            -- (the hall may have been built where an older save left them)
            if not combat.room(at) then
                at.y = ground_at(at.x, at.z) or at.y
            end
            game.move(p, { x = at.x, y = at.y + 0.1, z = at.z })
        end
        s.restoring, s.menu, s.last_y = nil, nil, nil
        title.close(p)
        game.ui(p, "hud")
        s.in_hand = nil
        refresh(p)
        town.wake(p)
        local sat = vec_of(saves.data(p, "satchel_at"))
        if sat and saves.data(p, "satchel") then
            drop_satchel(p, sat, saves.data(p, "satchel"))
        end
        call_wolf(p)
        local suit = saves.data(p, "suit")
        if suit and suits.BY_ID[suit] then
            suits.wear(p, suit)
            show_hand(p)
        end
        guide.start(p)
        if title.settings(p).tips then
            hint(p, "Hold left click: mine     Right click: place or use     E: inventory     1-9 or wheel: pick     Q: drop", 14)
        end
        if not saves.data(p, "wore_suit") then
            game.after(15, function()
                if state[p] == s and title.settings(p).tips and not s.menu and not saves.data(p, "wore_suit") then
                    hint(p, "Press E and click one of the twelve suits at the top: fly, swing, leap, tunnel...", 10)
                end
            end)
        end
        if not saves.data(p, "founded") then
            game.after(27, function()
                if state[p] == s and title.settings(p).tips and not town.towns[p] then
                    hint(p, "You carry a Town center (9): right click open ground with it to found your own town.", 10)
                end
            end)
        end
        if not saves.data(p, "oath") then
            game.after(40, function()
                if state[p] == s and title.settings(p).tips and not s.menu and not saves.data(p, "oath") then
                    hint(p, "The Hall of Oaths is close (see the top right): thirteen weapons, one for each class.", 10)
                end
            end)
        end
    end
    -- the dead cities stand first: what the player built in them goes on top
    local function begin()
        if state[p] ~= s then
            return
        elseif not city.built then
            game.busy("Making the land ready", nil)
            game.after(0.1, begin)
            return
        end
        game.not_busy("Making the land ready")
        land.restore(p, finish)
    end
    begin()
end

function save(p)
    local s, e = state[p], game.entity(p)
    if not s or s.restoring then
        return
    end
    if not land.save(p) and not s.full then
        s.full = true
        hint(p, "The land can hold no more changes between visits: new ones last until you leave.", 8)
    end
    if s.dirty then
        s.dirty = nil
        local all = table.clone(s.inv)
        -- nothing on the mouse or the grid is lost if the game stops now
        for _, stack in { s.cur or false, table.unpack(s.grid, 1, 9) } do
            if stack then
                bag.put(all, 1, BAG, { id = stack.id, n = stack.n, left = stack.left })
            end
        end
        local text = bag.encode(all, SLOTS) or string.rep("0", 200)
        saves.set_data(p, "bag1", string.sub(text, 1, 100))
        saves.set_data(p, "bag2", string.sub(text, 101))
    end
    saves.set_data(p, "food", math.floor(s.food))
    saves.set_data(p, "day", day)
    saves.set_data(p, "hour", math.floor((game.time_of_day() or 7) * 100) / 100)
    town.save(p)
    saves.keep_log(p)
    if e and not health.is_dead(p) then
        local at = overview.from(p) or e.pos
        saves.set_data(p, "at", string.format("%.2f,%.2f,%.2f", at.x, at.y, at.z))
    end
end

game.every(3, function()
    for _, p in game.players() do
        save(p)
    end
end)

-- shapes and suits come and go with buffs: keep the body's gear in step
game.every(0.5, function()
    for _, p in game.players() do
        if state[p] and game.entity(p) then
            show_hand(p)
        end
    end
end)

-- Out of the world: to the main menu, or out of the game.
function leave_world(p)
    local s = state[p]
    if game.entity(p) then
        if health.is_dead(p) then
            health.respawn(p)
        end
        close_menu(p)
        dev.forget(p)
        feel.forget(p)
        stop_mining(p)
        spells.reset(p)
        save(p)
        suits.wear(p, nil)
    end
    gear.show(p, nil, {}, true, false)
    gear.forget(p)
    moves.forget(p)
    if s then
        if s.lamp then
            game.unmark(s.lamp)
        end
        for _, id in { s.satchel or 0, s.wolf or 0 } do
            if id ~= 0 and game.entity(id) then
                game.remove(id)
            end
        end
    end
    for key, k in kilns do
        if k.owner == p then
            kilns[key] = nil
        end
    end
    state[p] = nil
    overview.forget(p)
    town.forget(p)
    suits.forget(p)
    spells.forget(p)
    land.forget_player(p)
end

game.on("leave", function(p)
    worlds.leave(p)
    state[p] = nil
    title.close(p)
end)

-- The last one is out: the world is empty until the next is opened.
function clear_world()
    if on_server then -- no days go by while nobody is there
        server_hour = game.time_of_day() or 7
        game.set_time_of_day(server_hour, 0)
    end
    nodes.on = false
    zombies.clear()
    raid.clear()
    bosses.clear()
    city.clear()
    land.clear()
    for _, id in game.entities() do
        local e = game.entity(id)
        if e and not e.is_player then
            game.remove(id)
        end
    end
    table.clear(ruins)
    table.clear(kilns)
    table.clear(drops)
    drop_count, hall, trial = 0, nil, nil
    game.ui_set(nil, "boss", nil)
    set_rain(0)
end

---------------------------------------------------------------- music

-- A quiet piece now and then, not on and on; in a boss fight for as long as it lasts.
local play_till, play_next = {}, {}
game.every(1, function()
    local now = game.time()
    local _, night = clock()
    for _, p in game.players() do
        local s = state[p]
        if not s or s.restoring or title.is_open(p) then
            play_till[p], play_next[p] = nil, now + 25
        elseif bosses.fighting(p) then
            sound.music(p, "music_fight")
            play_till[p] = now + 3
        elseif play_till[p] then
            if now >= play_till[p] then
                play_till[p], play_next[p] = nil, now + 120 + 90 * game.random()
                sound.music(p, nil)
            end
        elseif now >= (play_next[p] or 0) and not health.is_dead(p) then
            play_till[p] = now + 72
            sound.music(p, if night or under_ground(game.entity(p).pos) then "music_night" else "music_day")
        end
    end
end)
game.on("leave", function(p)
    play_till[p], play_next[p] = nil, nil
end)

---------------------------------------------------------------- the menus

function pause(p)
    save(p)
    stop_mining(p)
    st(p).menu = "menu"
    game.ui_set(p, "hint", nil)
    title.pause(p)
    game.ui_set(p, "m_note", if #game.players() == 1 then "Nothing can hurt you while this is open. The day goes on." else "The others play on.")
    sound.to(p, "ui_click", 0.25)
end

worlds.setup({
    build = build_world, clear = clear_world, enter = enter_world, leave = leave_world, back = to_title, ground = ground_at,
    day = function()
        return day
    end,
    note = function(p, text)
        kit.message(p, text, 4)
    end,
})
title.setup({
    worlds = worlds.list, lands = lands.LIST, hards = lands.HARDS, heroes = heroes.LIST,
    play = worlds.play, create = worlds.create, delete = worlds.delete, hero = worlds.hero, set_hero = worlds.set_hero,
    changed = function(_p, key)
        if key == "me_nature" then
            table.clear(on)
        end
    end,
    dev_ok = dev.allowed,
    resume = close_menu,
    leave = function(p)
        worlds.leave(p)
        to_title(p)
    end,
    quit = function(p)
        if worlds.inside(p) then
            close_menu(p)
            save(p)
        end
        game.quit(p)
    end,
    dev = function(p)
        close_menu(p)
        dev.toggle(p)
    end,
})
