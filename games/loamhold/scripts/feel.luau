-- What a player feels: being hit and from where, hitting, digging, picking up.
-- Everything here is shown to the one player it is about.
-- world: none
local kit = require("kit/core")
local health = require("kit/health")
local moves = require("moves")
local M = {}

local host = {} -- see M.setup
function M.setup(h)
    host = h
end

---------------------------------------------------------------- being hit

local SIDES = { "hurt_t", "hurt_r", "hurt_b", "hurt_l" }
local flashed, side_turn, low_beat = {}, {}, {}

local function side(p, key)
    local turns = side_turn[p] or {}
    side_turn[p] = turns
    turns[key] = (turns[key] or 0) + 1
    local mine = turns[key]
    game.ui_set(p, key, true)
    game.after(0.45, function()
        if side_turn[p] == turns and turns[key] == mine and game.entity(p) then
            game.ui_set(p, key, nil)
        end
    end)
end

-- Which edge of the screen a blow comes from: ahead, right, behind, left.
function M.side_of(aim, from, me)
    local dx, dz = from.x - me.x, from.z - me.z
    local ahead, right = dx * aim.x + dz * aim.z, dz * aim.x - dx * aim.z
    if math.abs(ahead) >= math.abs(right) then
        return if ahead >= 0 then "hurt_t" else "hurt_b"
    end
    return if right > 0 then "hurt_r" else "hurt_l"
end

local function hurt(p, amount, by)
    local e, now = game.entity(p), game.time()
    if not e then
        return
    end
    if amount >= 2 then
        moves.flinch(p)
    end
    local share = math.clamp(amount / health.max(p), 0.02, 0.5)
    if amount >= 2 and now - (flashed[p] or -9) > 0.4 then -- never a flicker
        flashed[p] = now
        game.flare(if share > 0.14 then "lh_hurt_hard" else "lh_hurt", p, { player = p })
        game.shake(p, 0.35 + share * 3, 0.2 + share * 0.5)
    end
    local o = by and by ~= p and game.entity(by)
    local aim = o and game.aim(p)
    if aim then
        side(p, M.side_of(aim, o.pos, e.pos))
    elseif amount >= 2 then
        for _, key in SIDES do
            side(p, key)
        end
    end
end

-- Badly hurt: a slow red beat, and a word on what to do about it.
game.every(0.4, function()
    for _, p in game.players() do
        if game.entity(p) and host.playing(p) and not health.is_dead(p) and health.get(p) <= health.max(p) * 0.25 then
            local b = low_beat[p] or { next = 0, tell = 0 }
            low_beat[p] = b
            local now = game.time()
            if now >= b.next then
                b.next = now + 1.6
                game.flare("lh_low", p, { player = p })
            end
            if now >= b.tell then
                b.tell = now + 45
                host.hint(p, "Badly hurt: get away and eat, or drink a tonic.", 4)
            end
        end
    end
end)

---------------------------------------------------------------- hitting

local NAMES = { gloomling = "Gloomling", rattler = "Rattler", puffcap = "Puffcap", warden = "The Warden", dummy = "Practice dummy", zombie = "Zombie", nest = "Nest", animal = "Animal", scarecrow = "Scarecrow", treant = "Treant" }
local dealt, due = {}, {} -- "player/foe" -> what to show as one number
local foe_turn = {}

local function show_foe(p, e, left)
    if host.has_class(p) then
        return -- the class bar shows its own target
    end
    foe_turn[p] = (foe_turn[p] or 0) + 1
    local mine = foe_turn[p]
    game.ui_set(p, "foe", if e.name ~= "" then e.name elseif e.kind == "animal" then string.gsub(e.props.species or "animal", "^%l", string.upper) else NAMES[e.kind] or e.kind)
    game.ui_set(p, "foe_hp", if left <= 0 then 0 else math.max(1, math.ceil(100 * left / health.max(e.id))))
    game.after(if left <= 0 then 1 else 3.5, function()
        if foe_turn[p] == mine and game.entity(p) and not host.has_class(p) then
            game.ui_set(p, "foe", nil)
            game.ui_set(p, "foe_hp", nil)
        end
    end)
end

kit.on("damage", function(id, amount, by, left)
    if kit.is_player(id) then
        hurt(id, amount, by)
        return
    elseif not by or not kit.is_player(by) then
        return
    end
    local e = game.entity(id)
    if not e then
        return
    end
    local key = by .. "/" .. id
    local d = dealt[key]
    if not d then
        d = { p = by, n = 0 }
        dealt[key] = d
        table.insert(due, key)
    end
    d.n += amount
    -- (on the side of it that the striker sees, not over its head)
    local me = game.entity(by).pos
    local dx, dz = me.x - e.pos.x, me.z - e.pos.z
    local far = math.max(0.1, math.sqrt(dx * dx + dz * dz))
    d.at = { x = e.pos.x + dx / far * 0.4, y = e.pos.y + math.min(1.3, (e.size and e.size.y or 1.4) * 0.55), z = e.pos.z + dz / far * 0.4 }
    d.dead = left <= 0
    show_foe(by, e, left)
end)

-- Many small wounds at once are one number, and a few numbers at most each time.
game.every(0.12, function()
    for k = 1, math.min(#due, 10) do
        local key = table.remove(due, 1)
        local d = dealt[key]
        dealt[key] = nil
        if d.n >= 0.5 and game.entity(d.p) then
            local n = math.floor(d.n + 0.5)
            game.float_text({ x = d.at.x + (game.random() - 0.5) * 0.5, y = d.at.y, z = d.at.z + (game.random() - 0.5) * 0.5 }, tostring(n), {
                player = d.p, height = 0, seconds = if d.dead then 1.1 else 0.8, rise = 0.8,
                size = if d.dead then 40 elseif n >= 25 then 34 else 27, color = if d.dead then "#ffd45a" elseif n >= 25 then "#ffb03a" else "#ffffff",
            })
            if d.dead then
                game.flare("lh_down", d.at, { player = d.p })
            end
        end
    end
end)

-- A blow by hand lands: where, and whether it was a heavy one.
function M.landed(p, point, heavy)
    game.flare("lh_strike", point, { scale = if heavy then 1.5 else 1 })
    game.shake(p, if heavy then 0.45 else 0.18, if heavy then 0.2 else 0.1)
end

-- Experience, where it was earned.
function M.earned(p, n, pos)
    local e = pos or game.entity(p) and game.entity(p).pos
    if e then
        game.float_text({ x = e.x, y = e.y + 1, z = e.z }, "+" .. n .. " xp", { player = p, height = 0, seconds = 1.4, rise = 0.7, size = 22, color = "#9be86a" })
    end
end

---------------------------------------------------------------- digging

local TINT = { dirt = "#a5794c", stone = "#c2c7cc", sand = "#ecd9a0", log = "#c08a52", leaves = "#7fc454", planks = "#d0a064", snow = "#f4faff", grass = "#8fbf58" }

function M.chip(p, point, normal, name)
    game.flare("lh_chip", point, { dir = normal, color = TINT[name] or "#cbbfae" })
    game.shake(p, 0.07, 0.08)
end

function M.broke(p, at, name)
    game.flare("lh_break", at, { color = TINT[name] or "#cbbfae" })
    game.shake(p, 0.2, 0.12)
end

---------------------------------------------------------------- things on the ground

local RARE = { glowshard = "#7fe8ff", starstone = "#c99bff", gold = "#ffd23a", tonic = "#ff8fb0", ingot = "#dfe6ee", raw_iron = "#e8b48c", heartstone = "#ff6a8a" }

-- A soft light under what was dropped, coloured for what is worth more.
function M.glow(id, item)
    game.flare("lh_drop", id, { color = RARE[item] or "#fff0b8" })
end

local got, got_turn = {}, {}

-- "+3 Log" beside the hotbar; the same thing again adds up.
function M.picked(p, label, n)
    local list = got[p] or {}
    got[p] = list
    local row
    for i, r in list do
        if r.label == label then
            row = table.remove(list, i)
            break
        end
    end
    row = row or { label = label, n = 0 }
    row.n += n
    table.insert(list, row)
    if #list > 4 then
        table.remove(list, 1)
    end
    for i = 1, 4 do
        local r = list[#list + 1 - i]
        game.ui_set(p, "got_" .. i, if r then "+" .. r.n .. " " .. r.label else nil)
    end
    got_turn[p] = (got_turn[p] or 0) + 1
    local mine = got_turn[p]
    game.after(2.8, function()
        if got_turn[p] == mine and game.entity(p) then
            got[p] = nil
            for i = 1, 4 do
                game.ui_set(p, "got_" .. i, nil)
            end
        end
    end)
end

function M.forget(p)
    for _, list in { flashed, side_turn, low_beat, foe_turn, got, got_turn } do
        list[p] = nil
    end
    if game.entity(p) then
        for _, key in { "hurt_t", "hurt_r", "hurt_b", "hurt_l", "got_1", "got_2", "got_3", "got_4", "foe", "foe_hp", "goal" } do
            game.ui_set(p, key, nil)
        end
    end
end

return M
