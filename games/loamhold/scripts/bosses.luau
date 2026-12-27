-- The biome bosses: a lair in each biome with an altar. Use the altar and the
-- boss wakes: a raid fight for a group, with warnings on the ground to step
-- out of, helpers, a second phase and a rage at the end. Beating one gives a
-- trophy, gold and rare stones; beating all five opens the Loam Heart.
-- world: none

local kit = require("kit/core")
local saves = require("saves")
local health = require("kit/health")
local combat = require("combat")
local moves = require("moves")
local flair = require("flair")
local land = require("land")

local M = {}
local host = {} -- give, ground, enemy_props, class_of, note: set by main

local FOES = combat.FOES
for _, k in { "boss", "scarecrow", "treant", "sapling", "bramble_root", "scarab" } do
    FOES[k] = true
end

-- Weapons that hold a boss's eye: it goes for whoever wields them first.
local DEFENDERS = { warrior = true, paladin = true, deathknight = true, demonhunter = true, druid = true, monk = true }

local R = 15 -- the floor reaches this far from the middle
local FIGHT_RANGE = 38 -- players this close to the middle are in the fight

---------------------------------------------------------------- the bosses

-- moves: { name, first (s after waking), every (s) }; phase 2 adds more and
-- makes every move come sooner.
M.LIST = {
    {
        id = "harrow", name = "The Harrow King", biome = "plains", rig = "boss_harrow", scale = 2.6, hp = 20000,
        hit = 40, every = 2.0, reach = 3.4, speed = 4.5, floor = "grass", edge = "ruin_stone", pillar = "lib_stone", trophy = "harrow_crown",
        moves = { { "furrow", 6, 13 }, { "crows", 11, 17 } },
        phase2 = { at = 0.5, say = "The Harrow King calls his scarecrows!", moves = { { "scarecrows", 0, 40 } } },
        about = "Burning furrows run from him in lines; step aside. Crows circle one of you: that one moves away from the others.",
    },
    {
        id = "bramble", name = "Mother Bramblehart", biome = "forest", rig = "boss_bramble", scale = 2.8, hp = 22000,
        hit = 44, every = 2.2, reach = 3.6, speed = 4.0, floor = "moss_rock", edge = "dirt", pillar = "lib_bark", trophy = "bramble_mantle",
        moves = { { "roots", 8, 19 }, { "saplings", 14, 26 } },
        phase2 = { at = 0.4, say = "Mother Bramblehart bristles with thorns!", moves = { { "thorns", 2, 13 } } },
        about = "Roots hold one of you fast: break them to set them free. Saplings grow into treants unless cut down.",
    },
    {
        id = "crag", name = "Cragmaw", biome = "mountains", rig = "boss_crag", scale = 3.0, hp = 24000,
        hit = 50, every = 2.4, reach = 3.8, speed = 3.6, floor = "rock", edge = "lib_stone_dark", pillar = "lib_stone_dark", trophy = "crag_greaves",
        moves = { { "boulder", 5, 11 }, { "quake", 22, 26 } },
        phase2 = { at = 0.35, say = "Cragmaw brings the mountain down!", moves = { { "avalanche", 3, 9 } } },
        about = "He throws boulders: out of the circle! When the ground shakes, hide behind a boulder where he cannot see you.",
    },
    {
        id = "dune", name = "The Sand Tyrant", biome = "desert", rig = "boss_dune", scale = 2.6, hp = 22000,
        hit = 34, every = 1.8, reach = 3.4, speed = 5.0, floor = "sand", edge = "su_dune", pillar = "su_carap_d", trophy = "dune_treads", venom = true,
        moves = { { "burrow", 10, 21 } },
        phase2 = { at = 0.5, say = "Scarabs pour out of the sand!", moves = { { "scarabs", 0, 30 } } },
        about = "Her sting leaves venom that grows: any heal washes it away. She dives into the sand and comes up under you: move out of the circle.",
    },
    {
        id = "rime", name = "Rimewarden", biome = "tundra", rig = "boss_rime", scale = 2.8, hp = 23000,
        hit = 42, every = 2.0, reach = 3.6, speed = 4.4, floor = "snow", edge = "su_ice", pillar = "su_ice", trophy = "rimefang", frost = true,
        moves = { { "spikes", 6, 10 }, { "blizzard", 18, 25 } },
        phase2 = { at = 0.3, say = "The cold bites deeper!", faster = 0.6, moves = {} },
        about = "Frost creeps into whoever stands still alone: keep moving, or huddle with two friends. In a blizzard, huddle together: alone, it hurts a lot more.",
    },
    {
        id = "heart", name = "The Loam Heart", biome = "heart", rig = "boss_heart", scale = 3.2, hp = 32000, final = true, enrage = 420, boulders = 3, dmg = 0.75,
        hit = 50, every = 2.0, reach = 4.0, speed = 4.2, floor = "lib_stone_dark", edge = "su_loam", pillar = "su_loam_d", trophy = "loamsong", venom = true,
        moves = { { "furrow", 6, 15 }, { "boulder", 9, 16 }, { "quake", 26, 34 }, { "blizzard", 40, 32 } },
        phase2 = { at = 0.5, say = "The Loam Heart beats faster. Everything it ever took, it gives back!", moves = { { "crows", 3, 18 }, { "saplings", 6, 30 }, { "burrow", 12, 28 } } },
        about = "Every boss's tricks, in turn. Beat the five lairs first.",
    },
}
M.BY = {}
for _, d in M.LIST do
    M.BY[d.id] = d
end
local NORMAL = { "harrow", "bramble", "crag", "dune", "rime" }

---------------------------------------------------------------- small helpers

local function flatd(a, b)
    local dx, dz = a.x - b.x, a.z - b.z
    return math.sqrt(dx * dx + dz * dz)
end

local function pick(list)
    return if #list > 0 then list[math.floor(game.random() * #list) + 1] else nil
end

local fights = {} -- boss id -> fight
local lairs = {} -- boss id -> { pos, altar }
local resting = {} -- boss id -> time it may wake again

-- Players in the fight: alive and close to the middle.
local function fighters(f)
    local list = {}
    for _, q in kit.players() do
        if not health.is_dead(q.id) and flatd(q.pos, f.center) < FIGHT_RANGE and math.abs(q.pos.y - f.center.y) < 16 then
            table.insert(list, q.id)
        end
    end
    return list
end

-- Blows with a warning (pierce) go through armour; the boss's own hits and
-- what wears on you (venom, frost, roots) do not.
local function hurt(f, p, amount, pierce)
    if game.entity(p) and not health.is_dead(p) then
        M.piercing = pierce == true
        game.damage(p, amount * f.mult * (f.def.dmg or 1), f.boss)
        M.piercing = false
    end
end

local function warn(at, radius, seconds, color)
    flair.warn(at, radius, seconds, color or "#FF5A3A")
    return game.ring(at, radius, { color = color or "#FF5A3A", seconds = seconds, size = 5 })
end

-- Who is in a circle on the ground.
local function inside(f, at, radius)
    local list = {}
    for _, p in fighters(f) do
        local e = game.entity(p)
        if e and flatd(e.pos, at) <= radius and math.abs(e.pos.y - at.y) < 4 then
            table.insert(list, p)
        end
    end
    return list
end

local function tell_all(f, text, seconds)
    for _, p in fighters(f) do
        host.note(p, text, seconds or 4)
    end
end

local function spot_in(f, spread)
    local a = game.random() * math.pi * 2
    local r = math.sqrt(game.random()) * (spread or R - 2)
    local x, z = f.center.x + math.cos(a) * r, f.center.z + math.sin(a) * r
    return { x = x, y = f.center.y, z = z }
end

local function boss_pos(f)
    local e = not f.under and f.boss and game.entity(f.boss)
    return e and e.pos
end

local function not_target(f)
    local list = {}
    for _, p in fighters(f) do
        if p ~= f.target then
            table.insert(list, p)
        end
    end
    return if #list > 0 then list else fighters(f)
end

local function add(f, kind, pos, spec)
    local id = game.spawn(spec)
    if id then
        f.adds[id] = kind
    end
    return id
end

local function enemy(f, kind, pos, rig, model, damage, hp, extra)
    local props = host.enemy_props(damage, hp, extra)
    props.sight, props.leash = 40, 60
    return add(f, kind, pos, { kind = kind, pos = pos, rig = rig, model = model, script = "kit/enemy", props = props })
end

---------------------------------------------------------------- moves

local MOVES = {}

-- Its own voice, seen and heard: every boss has a roar of its own.
local function roar(f)
    moves.foe(f.boss, "roar")
    local e = game.entity(f.boss)
    if e then
        game.sound("roar_" .. f.id, e.pos, 0.4)
    end
end


-- Lines of fire from the boss towards up to three players.
function MOVES.furrow(f)
    local from = boss_pos(f)
    if not from then
        return 0
    end
    local lines = {}
    local who = fighters(f)
    for k = 1, math.min(3, #who) do
        local e = game.entity(who[k])
        local d = combat.flat({ x = e.pos.x - from.x, z = e.pos.z - from.z })
        table.insert(lines, d)
        for s = 2, 24, 2.5 do
            warn({ x = from.x + d.x * s, y = from.y, z = from.z + d.z * s }, 1.5, 2.2, "#FF7A24")
        end
    end
    moves.foe(f.boss, "doom")
    tell_all(f, "Burning furrows: step out of the lines!", 2.5)
    game.after(2.2, function()
        if fights[f.id] ~= f then
            return
        end
        for _, d in lines do
            for s = 2, 24, 4 do
                flair.effect("fire_burst", { x = from.x + d.x * s, y = from.y + 0.3, z = from.z + d.z * s })
            end
            for _, p in fighters(f) do
                local e = game.entity(p)
                local rx, rz = e.pos.x - from.x, e.pos.z - from.z
                local along = rx * d.x + rz * d.z
                local off = math.abs(rx * d.z - rz * d.x)
                if along > 0 and along < 25 and off < 1.6 then
                    hurt(f, p, 40, true)
                end
            end
        end
        game.sound("furrow", from, 0.35)
    end)
    return 2.6
end

-- Crows gather over one player; whoever stands near them when they dive is hurt.
function MOVES.crows(f)
    local p = pick(not_target(f))
    if not p then
        return 0
    end
    game.ring(p, 3.5, { color = "#3A2A4A", seconds = 4, size = 7 })
    game.follow_effect("bone_hit", p, { every = 0.3, seconds = 4, height = 2.6 })
    game.sound("crows", game.entity(p).pos, 0.3)
    host.note(p, "Crows circle you: get away from the others!", 4)
    for _, q in fighters(f) do
        if q ~= p then
            host.note(q, "Crows circle " .. (game.entity(p).name or "someone") .. ": keep away from them!", 4)
        end
    end
    game.after(4, function()
        local e = fights[f.id] == f and game.entity(p)
        if not e then
            return
        end
        flair.effect("blood_burst", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
        game.sound("crows", e.pos, 0.35)
        game.sound("sword_swing", e.pos, 0.35)
        for _, q in inside(f, e.pos, 3.5) do
            hurt(f, q, if q == p then 15 else 45, true)
        end
    end)
    return 1
end

function MOVES.scarecrows(f)
    for k = 1, 3 do
        local at = spot_in(f, 9)
        game.effect("poof", at)
        game.sound("whoosh", at, 0.3)
        enemy(f, "scarecrow", at, "boss_harrow", nil, 10, 300, { run = true, reach = 0 }) -- (foes.luau strikes)
    end
    return 1
end

-- Roots hold a player still until someone breaks them.
function MOVES.roots(f)
    local p = pick(not_target(f))
    local e = p and game.entity(p)
    if not e then
        return 0
    end
    local id = add(f, "bramble_root", e.pos, { kind = "bramble_root", name = "Roots", pos = e.pos, model = "bramble_root", size = { x = 1.6, y = 1.5, z = 1.6 }, props = { hp = 220, max_hp = 220 } })
    f.rooted[p] = { root = id, at = e.pos, till = game.time() + 20 }
    game.movement_effect(p, "roots", { speed = 0, jump = 0 }, 20)
    game.sound("sk_druid_2", e.pos, 0.3)
    host.note(p, "Roots hold you! Your friends must break them.", 4)
    for _, q in fighters(f) do
        if q ~= p then
            host.note(q, "Roots hold " .. (e.name or "a friend") .. ": break them!", 4)
        end
    end
    return 1
end

function MOVES.saplings(f)
    for k = 1, 3 do
        local at = spot_in(f)
        local id = add(f, "sapling", at, { kind = "sapling", name = "Sapling", pos = at, model = "sapling", size = { x = 1, y = 1.4, z = 1 }, props = { hp = 100, max_hp = 100 } })
        game.after(12, function()
            if fights[f.id] == f and id and game.entity(id) then
                game.remove(id)
                f.adds[id] = nil
                flair.effect("nature_burst", at)
                game.sound("sk_druid_2", at, 0.3)
                local t = enemy(f, "treant", at, "treant", nil, 14, 500, { run = false, reach = 0 })
                if t then
                    game.set_movement({ height = 1.8 * 1.35, width = 0.6 * 1.35, eye_height = 1.6 * 1.35, jump = 1.5 }, t)
                end
            end
        end)
    end
    game.sound("build", f.center, 0.5, "leaves")
    tell_all(f, "Saplings! Cut them down before they grow.", 4)
    return 1
end

function MOVES.thorns(f)
    local at = boss_pos(f)
    if not at then
        return 0
    end
    warn(at, 8, 2.5, "#9CFF6A")
    roar(f)
    tell_all(f, "Thorns! Get away from her.", 2.5)
    game.after(2.5, function()
        if fights[f.id] ~= f then
            return
        end
        flair.effect("nature_burst", at)
        game.sound("sk_druid_2", at, 0.4)
        for _, p in inside(f, at, 8) do
            hurt(f, p, 45, true)
        end
    end)
    return 2.8
end

local function put_boulder(f, at)
    local x, z = math.floor(at.x) - 1, math.floor(at.z) - 1
    local y = math.floor(f.center.y)
    land.box({ x = x, y = y, z = z }, { x = x + 3, y = y + 4, z = z + 3 }, "rock")
    local rock = { x = x, y = y, z = z }
    table.insert(f.boulders, rock)
    if #f.boulders > (f.def.boulders or 4) then
        local old = table.remove(f.boulders, 1)
        land.box(old, { x = old.x + 3, y = old.y + 4, z = old.z + 3 }, nil)
    end
    -- boulders crumble after a while, so the floor never fills up
    game.after(25, function()
        local k = table.find(f.boulders, rock)
        if k then
            table.remove(f.boulders, k)
            land.box(rock, { x = rock.x + 3, y = rock.y + 4, z = rock.z + 3 }, nil)
            local mid = { x = rock.x + 1.5, y = rock.y + 1, z = rock.z + 1.5 }
            flair.effect("earth_burst", mid)
            game.sound("rock_break", mid, 0.25)
        end
    end)
    -- nobody is left stuck inside it
    for _, p in fighters(f) do
        local e = game.entity(p)
        if e and e.pos.x > x - 0.4 and e.pos.x < x + 3.4 and e.pos.z > z - 0.4 and e.pos.z < z + 3.4 then
            local away = combat.flat({ x = e.pos.x - (x + 1.5), z = e.pos.z - (z + 1.5) })
            game.move(p, { x = x + 1.5 + away.x * 3.2, y = y + 0.2, z = z + 1.5 + away.z * 3.2 })
        end
    end
end

-- A boulder at a player: a circle first, then a rock that stays.
function MOVES.boulder(f)
    local p = pick(fighters(f))
    local e = p and game.entity(p)
    if not e then
        return 0
    end
    local at = { x = e.pos.x, y = f.center.y, z = e.pos.z }
    if flatd(at, f.center) > R - 2 then
        local d = combat.flat({ x = at.x - f.center.x, z = at.z - f.center.z })
        at = { x = f.center.x + d.x * (R - 2), y = f.center.y, z = f.center.z + d.z * (R - 2) }
    end
    warn(at, 3, 2.2, "#C8A060")
    game.after(1, function()
        if fights[f.id] == f then
            moves.foe(f.boss, "throw")
            game.sound("throw", at, 0.3)
        end
    end)
    game.after(2.2, function()
        if fights[f.id] ~= f then
            return
        end
        flair.effect("earth_burst", at)
        game.sound("boss_slam", at, 0.38)
        for _, q in inside(f, at, 3) do
            hurt(f, q, 45, true)
        end
        put_boulder(f, at)
    end)
    return 2.4
end

-- The ground shakes: whoever the boss can see is thrown down.
function MOVES.quake(f)
    local at = boss_pos(f)
    if not at then
        return 0
    end
    -- two stones rise first, to hide behind
    local a0 = game.random() * math.pi * 2
    for k = 0, 1 do
        local a = a0 + k * math.pi * 0.8
        local spot = { x = at.x + math.cos(a) * 7, y = f.center.y, z = at.z + math.sin(a) * 7 }
        if flatd(spot, f.center) > R - 3 then
            local d = combat.flat({ x = spot.x - f.center.x, z = spot.z - f.center.z })
            spot = { x = f.center.x + d.x * (R - 3), y = f.center.y, z = f.center.z + d.z * (R - 3) }
        end
        flair.effect("earth_burst", spot)
        game.sound("rock_break", spot, 0.25)
        put_boulder(f, spot)
    end
    warn(at, R + 6, 5, "#FF9A3A")
    roar(f)
    tell_all(f, "The ground shakes: hide behind a boulder!", 5)
    game.after(5, function()
        local b = fights[f.id] == f and boss_pos(f)
        if not b then
            return
        end
        moves.foe(f.boss, "slam")
        flair.effect("earth_burst", b)
        game.sound("boss_slam", b, 0.45)
        game.sound("quake", b, 0.35)
        local eye = { x = b.x, y = b.y + 2.2, z = b.z }
        for _, p in fighters(f) do
            local e = game.entity(p)
            if game.can_see(eye, { x = e.pos.x, y = e.pos.y + 1.2, z = e.pos.z }) then
                hurt(f, p, 80, true)
                game.launch(p, { x = 0, y = 7, z = 0 })
            end
        end
    end)
    return 5.4
end

function MOVES.avalanche(f)
    for _, p in fighters(f) do
        local e = game.entity(p)
        local at = { x = e.pos.x + (game.random() - 0.5) * 4, y = f.center.y, z = e.pos.z + (game.random() - 0.5) * 4 }
        warn(at, 2.5, 2, "#C8A060")
        game.after(2, function()
            if fights[f.id] == f then
                flair.effect("earth_burst", at)
                game.sound("rock_break", at, 0.3)
                for _, q in inside(f, at, 2.5) do
                    hurt(f, q, 35, true)
                end
            end
        end)
    end
    return 1
end

-- Under the sand, then up beneath a player.
function MOVES.burrow(f)
    local b = boss_pos(f)
    local who = fighters(f)
    if not b or #who == 0 then
        return 0
    end
    -- the same boss all along: out of sight, and blows pass through it
    local boss = f.boss
    flair.effect("earth_burst", b)
    game.sound("burrow_down", b, 0.4)
    game.stop(boss)
    game.hide(boss, nil, { untouchable = true })
    f.under = true
    local spots = {}
    for k = 1, math.min(2, #who) do
        local e = game.entity(who[k])
        local at = { x = e.pos.x, y = f.center.y, z = e.pos.z }
        table.insert(spots, at)
        warn(at, 3.2, 2.6, "#E8C77A")
    end
    tell_all(f, (f.def.name) .. " dives into the ground: move out of the circles!", 3)
    game.after(2.6, function()
        if fights[f.id] ~= f then
            if game.entity(boss) then
                game.show(boss)
            end
            f.under = false
            return
        end
        for _, at in spots do
            flair.effect("earth_burst", at)
            for _, p in inside(f, at, 3.2) do
                hurt(f, p, 50, true)
                game.launch(p, { x = 0, y = 9, z = 0 })
            end
        end
        game.sound("burrow_up", spots[1], 0.42)
        if game.entity(boss) then
            game.move(boss, { x = spots[1].x, y = f.center.y + 0.5, z = spots[1].z })
            game.show(boss)
        end
        f.under, f.target = false, nil
    end)
    return 3
end

function MOVES.scarabs(f)
    for k = 1, 4 do
        local at = spot_in(f, 10)
        flair.effect("earth_burst", at)
        enemy(f, "scarab", at, nil, "scarab", 8, 120, { run = true, reach = 1.4 })
    end
    game.sound("burrow_up", f.center, 0.25)
    return 1
end

-- Ice under everyone.
function MOVES.spikes(f)
    local spots = {}
    for _, p in fighters(f) do
        local e = game.entity(p)
        local at = { x = e.pos.x, y = f.center.y, z = e.pos.z }
        table.insert(spots, at)
        warn(at, 2.2, 1.8, "#9FE0F4")
    end
    game.after(1.8, function()
        if fights[f.id] ~= f then
            return
        end
        if spots[1] then
            game.sound("spikes", spots[1], 0.35)
        end
        for _, at in spots do
            flair.effect("frost_burst", at)
            for _, p in inside(f, at, 2.2) do
                hurt(f, p, 28, true)
            end
        end
    end)
    return 2
end

-- Huddle: the storm's harm is shared among those standing together.
function MOVES.blizzard(f)
    for _, p in fighters(f) do
        game.ring(p, 4, { color = "#DFF6FF", seconds = 4, size = 4 })
    end
    roar(f)
    game.sound("blizzard", f.center, 0.5)
    -- it stands and gathers the storm: no blows while it does
    f.next_hit = math.max(f.next_hit, game.time() + 4.5)
    tell_all(f, "Blizzard! Huddle together: alone, it hurts much more.", 4)
    game.after(4, function()
        if fights[f.id] ~= f then
            return
        end
        local who = fighters(f)
        for _, p in who do
            local e = game.entity(p)
            local n = #inside(f, e.pos, 5) -- 5 m: room around a giant
            flair.effect("frost_burst", e.pos)
            hurt(f, p, 100 / math.max(1, n), true)
        end
    end)
    return 4.2
end

---------------------------------------------------------------- a fight

function M.raise(f, at, hp)
    local d = f.def
    local id = game.spawn({ kind = "boss", name = d.name, pos = at, rig = d.rig, props = { hp = hp or d.hp, max_hp = d.hp, keep = true, boss = d.id } })
    f.boss = id
    -- the rig is drawn at the boss's size already: the body only grows to match
    local body = { height = 1.8 * d.scale, width = 0.6 * d.scale, eye_height = 1.6 * d.scale, walk = d.speed, run = d.speed, jump = 1.6 }
    game.set_movement(body, id)
    game.label(id, d.name, { color = "#FFB04A", height = 1.8 * d.scale + 1.2 })
    f.target = nil
    return id
end

-- The roots let go of a player.
local function free(f, p)
    f.rooted[p] = nil
    if game.entity(p) then
        game.end_movement_effect(p, "roots")
    end
end

local function clear(f)
    for id in f.adds do
        if game.entity(id) then
            game.remove(id)
        end
    end
    f.adds = {}
    for _, b in f.boulders do
        land.box(b, { x = b.x + 3, y = b.y + 4, z = b.z + 3 }, nil)
    end
    f.boulders = {}
    for p in f.rooted do
        free(f, p)
    end
end

local function show(p, f)
    if not f then
        game.ui_set(p, "boss", nil)
        game.ui_set(p, "boss_hp", nil)
        game.ui_set(p, "boss_tip", nil)
        return
    end
    local hp = if f.boss and game.entity(f.boss) then health.get(f.boss) else f.hp_left
    f.hp_left = hp
    game.ui_set(p, "boss", f.def.name .. (if f.phase == 2 then "  (enraged)" else "") .. (if f.mult > 1 then "  RAGE" else ""))
    game.ui_set(p, "boss_hp", math.max(1, math.ceil(100 * hp / f.def.hp)))
    local tip
    if (f.venom[p] or 0) > 0 then
        tip = "Venom " .. f.venom[p] .. ": a heal washes it away"
    elseif (f.frost[p] or 0) > 0 then
        tip = "Frost " .. f.frost[p] .. ": keep moving"
    elseif f.rooted[p] then
        tip = "Rooted: your friends must break the roots"
    end
    game.ui_set(p, "boss_tip", tip)
end

local function finish(f, won)
    fights[f.id] = nil
    clear(f)
    for _, q in kit.players() do
        show(q.id, nil)
    end
    if not won then
        if f.boss and game.entity(f.boss) then
            game.effect("poof", boss_pos(f))
            game.remove(f.boss)
        end
        for p in f.party do
            if game.entity(p) then
                host.note(p, f.def.name .. " sinks back to sleep. Gather your friends and try again.", 6)
            end
        end
        resting[f.id] = game.time() + 10
        return
    end
    resting[f.id] = game.time() + 60
    game.track("boss_down", nil, 1)
    for p in f.party do
        if game.entity(p) then
            local first = not saves.data(p, "won_" .. f.id)
            saves.set_data(p, "won_" .. f.id, true)
            host.beaten(p)
            if first then
                host.give(p, f.def.trophy, 1)
            end
            host.give(p, "gold", if f.def.final then 60 else 20)
            host.give(p, "starstone", if f.def.final then 8 else 3)
            host.give(p, "glowshard", 6)
            kit.message(p, f.def.name .. " is beaten!", 5)
            game.sound_to(p, "jingle_win", 0.35)
            host.note(p, if first then "A trophy, gold and starstone are yours." else "Gold and starstone are yours.", 6)
            local left = 0
            for _, id in NORMAL do
                if not saves.data(p, "won_" .. id) then
                    left += 1
                end
            end
            if not f.def.final then
                game.after(6, function()
                    if game.entity(p) then
                        host.note(p, if left == 0 then "All five are beaten: the Loam Heart waits." else left .. " biome bosses left. Then the Loam Heart.", 6)
                    end
                end)
            end
        end
    end
end

local function choose_target(f)
    local who = fighters(f)
    local best, top
    for _, p in who do
        local t = f.threat[p] or 0
        if not top or t > top then
            best, top = p, t
        end
    end
    if top == 0 then
        local b = boss_pos(f)
        local d0
        for _, p in who do
            local d = flatd(game.entity(p).pos, b)
            if not d0 or d < d0 then
                best, d0 = p, d
            end
        end
    end
    local cur = f.target
    if cur and table.find(who, cur) and best ~= cur and (f.threat[best] or 0) < (f.threat[cur] or 0) * 1.15 + 1 then
        return cur
    end
    return best
end

local function step(f, now)
    local b = boss_pos(f)
    local who = fighters(f)
    for _, p in who do
        f.party[p] = true
    end
    if #who == 0 then
        f.empty = f.empty or now
        if now - f.empty > 6 then
            finish(f, false)
        end
        return
    end
    f.empty = nil
    if M.still then
        game.stop(f.boss) -- the developer menu holds everything
        return
    end
    if not b then
        return -- under the ground
    end
    -- the end of patience
    if now - f.started > (f.def.enrage or 300) and f.mult == 1 then
        f.mult = 3
        tell_all(f, f.def.name .. " flies into a rage!", 5)
        roar(f)
    end
    -- phase two
    local frac = health.get(f.boss) / f.def.hp
    if f.phase == 1 and f.def.phase2 and frac <= f.def.phase2.at then
        f.phase = 2
        tell_all(f, f.def.phase2.say, 5)
        roar(f)
        for _, m in f.def.phase2.moves do
            table.insert(f.moves, { m[1], m[3], next = now + m[2] })
        end
    end
    -- held at home
    if flatd(b, f.center) > R + 8 or b.y < f.center.y - 6 then
        game.stop(f.boss)
        game.move(f.boss, { x = f.center.x, y = f.center.y + 0.5, z = f.center.z })
        f.target = nil
    end
    -- whom it fights
    local t = choose_target(f)
    if t ~= f.target then
        f.target = t
        game.follow(f.boss, t, f.def.reach * 0.6, { run = true, later = true })
    elseif not game.walking(f.boss) and now > (f.refollow or 0) then
        f.refollow = now + 1
        game.follow(f.boss, t, f.def.reach * 0.6, { run = true, later = true })
    end
    -- a big move
    if now >= f.busy then
        local faster = if f.phase == 2 then (f.def.phase2.faster or 0.8) else 1
        for _, m in f.moves do
            if now >= m.next then
                local busy = MOVES[m[1]](f) or 1
                m.next = now + m[2] * faster
                f.busy = now + busy
                break
            end
        end
    end
    -- the blow
    local te = t and game.entity(t)
    if te and not f.under and flatd(te.pos, b) <= f.def.reach + 0.8 and now >= f.next_hit and now >= f.busy - 0.5 then
        f.next_hit = now + f.def.every
        moves.foe(f.boss, "attack")
        local boss = f.boss
        game.after(0.3, function()
            local e, b2 = game.entity(t), boss_pos(f)
            if fights[f.id] == f and f.boss == boss and e and b2 and flatd(e.pos, b2) <= f.def.reach + 1.4 then
                hurt(f, t, f.def.hit)
                game.sound("boss_slam", e.pos, 0.2)
                if f.def.venom then
                    game.sound("venom_hiss", e.pos, 0.2)
                    f.venom[t] = math.min(6, (f.venom[t] or 0) + 1)
                end
            end
        end)
    end
end

-- Once a second: venom, frost, roots.
local function each_second(f)
    for _, p in fighters(f) do
        local e = game.entity(p)
        if (f.venom[p] or 0) > 0 then
            hurt(f, p, 2 * f.venom[p])
            game.effect("fel_hit", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
        end
        if f.def.frost then
            local was = f.last[p]
            local moved = if was then flatd(was, e.pos) else 2
            f.last[p] = e.pos
            local warm = #inside(f, e.pos, 4) >= 3 -- huddled with two others
            if warm then
                f.frost[p] = math.max(0, (f.frost[p] or 0) - 1)
            elseif moved < 1.2 then
                f.frost[p] = math.min(8, (f.frost[p] or 0) + 1)
            else
                f.frost[p] = math.max(0, (f.frost[p] or 0) - 2)
            end
            if (f.frost[p] or 0) > 0 then
                hurt(f, p, 3 * f.frost[p])
                game.effect("frost_hit", { x = e.pos.x, y = e.pos.y + 1, z = e.pos.z })
            end
        end
        local r = f.rooted[p]
        if r then
            if not game.entity(r.root) or game.time() > r.till then
                if game.entity(r.root) then
                    game.remove(r.root)
                end
                free(f, p)
                game.sound("break", e.pos, 0.25, "bark")
                host.note(p, "You are free.", 2)
            else
                hurt(f, p, 6)
            end
        end
    end
end

-- A heal washes venom away.
function M.cleanse(p)
    for _, f in fights do
        if (f.venom[p] or 0) > 0 then
            f.venom[p] = 0
        end
    end
end

-- force: for the developer menu, at once and without the five before the last.
function M.summon(p, id, force)
    local d = M.BY[id]
    local lair = lairs[id]
    if not d or not lair then
        return
    end
    if fights[id] then
        host.note(p, d.name .. " is awake already!", 3)
        return
    end
    if not force and game.time() < (resting[id] or 0) then
        host.note(p, d.name .. " still sleeps off the last fight (" .. math.ceil(resting[id] - game.time()) .. " s).", 3)
        return
    end
    if d.final and not force then
        local left = {}
        for _, k in NORMAL do
            if not saves.data(p, "won_" .. k) then
                table.insert(left, M.BY[k].name)
            end
        end
        if #left > 0 then
            host.note(p, "The heart sleeps until the five lairs are beaten. Left: " .. table.concat(left, ", ") .. ".", 7)
            return
        end
    end
    local f = {
        id = id, def = d, center = lair.pos, started = game.time(), phase = 1, mult = 1, busy = game.time() + 3, next_hit = game.time() + 3,
        threat = {}, party = {}, adds = {}, boulders = {}, venom = {}, frost = {}, last = {}, rooted = {}, moves = {},
    }
    for _, m in d.moves do
        table.insert(f.moves, { m[1], m[3], next = game.time() + m[2] })
    end
    fights[id] = f
    local at = { x = lair.pos.x, y = lair.pos.y + 0.3, z = lair.pos.z + 3 }
    flair.effect("explosion", at)
    game.sound("boom", at, 0.35)
    M.raise(f, at)
    roar(f)
    for _, q in fighters(f) do
        f.party[q] = true
        kit.message(q, d.name .. " wakes!", 4)
        host.note(q, d.about, 9)
    end
    game.track("boss_wake", p, 1)
end

---------------------------------------------------------------- what happens to bosses and their helpers

kit.on("damage", function(id, amount, by)
    for _, f in fights do
        if id == f.boss and by then
            local who = by
            if not kit.is_player(who) then
                who = game.prop(by, "owner")
            end
            if who and kit.is_player(who) then
                local c = host.class_of(who)
                f.threat[who] = (f.threat[who] or 0) + amount * (if c and DEFENDERS[c] then 4 else 1)
                f.party[who] = true
            end
        end
    end
end)

kit.on("death", function(id)
    for _, f in fights do
        if id == f.boss then
            local at = boss_pos(f)
            roar(f)
            game.after(1.5, function()
                if game.entity(id) then
                    flair.effect("explosion", game.entity(id).pos)
                    game.remove(id)
                end
            end)
            if at then
                game.effect("level_up", at)
            end
            f.hp_left = 0
            finish(f, true)
            return
        end
        if f.adds[id] then
            f.adds[id] = nil
        end
        if kit.is_player(id) then
            f.venom[id], f.frost[id] = nil, nil
            free(f, id)
        end
    end
end)

game.every(0.1, function()
    local now = game.time()
    for _, f in table.clone(fights) do
        step(f, now)
        -- roots hold (a dash or a leap does not tear them)
        for p, r in f.rooted do
            local e = game.entity(p)
            if e and flatd(e.pos, r.at) > 0.5 then
                game.move(p, r.at)
            end
        end
    end
end)

game.every(1, function()
    for _, f in table.clone(fights) do
        each_second(f)
    end
end)

-- The bar at the top, for those close to a fight.
local shown = {}
game.every(0.5, function()
    for _, q in kit.players() do
        local near
        for _, f in fights do
            if flatd(q.pos, f.center) < FIGHT_RANGE + 12 then
                near = f
            end
        end
        if near then
            show(q.id, near)
            shown[q.id] = true
        elseif shown[q.id] then
            show(q.id, nil)
            shown[q.id] = nil
        end
    end
end)

-- Is a player in a boss fight now? (Their things stay with them if they fall.)
function M.fighting(p)
    local e = game.entity(p)
    if not e then
        return false
    end
    for _, f in fights do
        if flatd(e.pos, f.center) < FIGHT_RANGE + 6 then
            return true
        end
    end
    return false
end

-- The closest lair this player has not beaten yet, for the line at the top right.
function M.next_lair(p, pos)
    local best, d0
    for _, d in M.LIST do
        local lair = lairs[d.id]
        if lair and not saves.data(p, "won_" .. d.id) then
            local open = not d.final
            if d.final then
                open = true
                for _, k in NORMAL do
                    open = open and saves.data(p, "won_" .. k) == true
                end
            end
            local dist = flatd(pos, lair.pos)
            if open and (not d0 or dist < d0) then
                best, d0 = d, dist
            end
        end
    end
    return best, best and lairs[best.id].pos
end

-- Keep towns and resources off the lairs.
function M.near_lair(x, z, r)
    for _, lair in lairs do
        if math.abs(x - lair.pos.x) < R + 8 + r and math.abs(z - lair.pos.z) < R + 8 + r then
            return true
        end
    end
    return false
end

---------------------------------------------------------------- the lairs

-- Lairs are built with the engine's batch edits, a slice each tick, outside
-- the shared block queue: a player joining never waits behind them.
local pending, done_at = {}, 1
local SLICE = 120

local function lay(lo, hi, m)
    table.insert(pending, { min = { lo.x, lo.y, lo.z }, max = { hi.x, hi.y, hi.z }, material = m })
end

game.on("tick", function()
    if done_at > #pending then
        return
    end
    local slice = {}
    for i = done_at, math.min(#pending, done_at + SLICE - 1) do
        table.insert(slice, pending[i])
    end
    done_at += #slice
    game.edits(slice)
    if done_at > #pending then
        pending, done_at = {}, 1
    end
end)

local function build_lair(d, found)
    local cx, cz = d.at[1], d.at[2]
    local ys = {}
    for dx = -12, 12, 6 do
        for dz = -12, 12, 6 do
            table.insert(ys, host.ground(cx + dx + 0.5, cz + dz + 0.5) or 2)
        end
    end
    table.sort(ys)
    local y = found[d.id] or math.max(2, ys[math.ceil(#ys / 2)])
    found[d.id] = y
    local function box(x0, y0, z0, x1, y1, z1, m)
        lay({ x = cx + x0, y = y + y0, z = cz + z0 }, { x = cx + x1, y = y + y1, z = cz + z1 }, m)
    end
    -- terraces up or down to the land around, then the floor
    for k = 6, 1, -1 do
        box(-R - k, k, -R - k, R + 1 + k, 22, R + 1 + k, nil)
        box(-R - k, -12, -R - k, R + 1 + k, -k, R + 1 + k, d.edge)
    end
    box(-R, 0, -R, R + 1, 22, R + 1, nil)
    box(-R, -12, -R, R + 1, 0, R + 1, d.edge)
    box(-R + 1, -1, -R + 1, R, 0, R, d.floor)
    -- pillars around, with a light on top
    for k = 0, 7 do
        local a = k * math.pi / 4 + math.pi / 8
        local px, pz = math.floor(math.cos(a) * (R - 0.5) + 0.5), math.floor(math.sin(a) * (R - 0.5) + 0.5)
        box(px, 0, pz, px + 1, 5, pz + 1, d.pillar)
        box(px, 5, pz, px + 1, 6, pz + 1, "glowshard")
    end
    if d.id == "dune" then
        for _, m in { { -9, -6 }, { 7, 9 }, { 10, -8 } } do
            box(m[1] - 2, 0, m[2] - 2, m[1] + 2, 1, m[2] + 2, "sand")
            box(m[1] - 1, 1, m[2] - 1, m[1] + 1, 2, m[2] + 1, "sand")
        end
    elseif d.id == "rime" then
        box(-R + 1, -1, -R + 1, -R + 6, 0, -R + 6, "su_ice")
        box(R - 5, -1, R - 5, R, 0, R, "su_ice")
    end
    local pos = { x = cx + 0.5, y = y, z = cz + 0.5 }
    local altar = game.spawn({
        kind = "altar", name = if d.final then "Altar of the Loam Heart" else "Altar: " .. d.name, pos = { x = cx + 0.5, y = y, z = cz - R + 3.5 },
        model = if d.final then "heart_altar" else "boss_altar", size = { x = 1, y = 1.8, z = 1 }, props = { boss = d.id },
    })
    lairs[d.id] = { pos = pos, altar = altar }
end

function M.setup(h)
    host = h
    combat.on_heal = M.cleanse
end

-- Build the lairs of a world: at[id] = { x, z } (lands.luau).
function M.place(at)
    for _, d in M.LIST do
        d.at = at[d.id]
        build_lair(d, at.found)
    end
end

-- The world is closed: no lairs, no fights.
function M.clear()
    table.clear(fights)
    table.clear(lairs)
    table.clear(resting)
end

-- Send one back to sleep (the developer menu).
function M.stop(id)
    if fights[id] then
        finish(fights[id], false)
    end
end

function M.lair(id)
    return lairs[id]
end
M.fights = fights

return M
