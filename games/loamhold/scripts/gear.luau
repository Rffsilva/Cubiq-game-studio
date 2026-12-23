-- What others see a player carry and wear: the item in the hand and the
-- armour on the body, carried on the rig's parts (game.attach). The player's
-- own first-person hand is game.hold, in main.luau.
-- world: none
local items = require("items")
local FIT = require("gear_fit")
local I = items.I
local M = {}

-- Which pieces each armour slot is made of: they are small enough to bend
-- with the elbows and knees.
local SLOTS = { { "helmet" }, { "chest", "belly", "arm" }, { "thigh", "knee" }, { "boot" } }
local LABEL = { "helmet", "plate", "legs", "boots" }
local PAIRED = { arm = true, leg = true, knee = true, foot = true }

-- Puts what one armour slot shows into `want` (part = { model, how }).
local function wear(want, slot, id)
    if not id then
        return
    end
    local set = string.match(id, "^(%a+)_" .. LABEL[slot] .. "$") or id -- "iron_legs" -> "iron"; a trophy is its own set
    local pieces = { "a_" .. set }
    for _, piece in SLOTS[slot] do
        table.insert(pieces, "a_" .. set .. "_" .. piece)
    end
    for _, model in pieces do
        local f = FIT[model]
        if f then
            local how = { offset = f[2] }
            if PAIRED[f[1]] then
                want[f[1] .. "_l"], want[f[1] .. "_r"] = { model, how }, { model, how }
            else
                want[f[1]] = { model, how }
            end
        end
    end
end

-- What is in the hands: the class weapons are whole models, held as the
-- moves in Kata hold them; the rest are flat pictures, handle in the fist.
local function wield(want, id)
    local it = I[id]
    local arms = FIT.hands[id]
    if arms then
        want.hand_r = if arms.r then { "wp_" .. id, arms.r } else nil
        want.hand_l = if arms.l then { "wp_" .. id, arms.l } else nil
    elseif it and (it.tool or id == "bow" or id == "hoe") then
        want.hand_r = { "i_" .. id, { scale = 0.5, offset = { 0.17, 0.16, 0 } } }
    elseif it then -- blocks, food and the rest: small, in the palm
        want.hand_r = { "i_" .. id, { scale = 0.28, offset = { 0.06, -0.06, 0 } } }
    end
end

-- What each player has on (part = { model, how }) and what they should have.
local shown, goal = {}, {}

-- One thing a tick for each player: putting something on costs the script a
-- few milliseconds (the engine reads the body's rig file each time), and a
-- whole suit of armour at once would be cut short.
local function dress(p)
    local want, was = goal[p], shown[p]
    for part in was do
        if not want[part] then
            was[part] = nil
            game.detach(p, part)
        end
    end
    local next_part = nil
    for part, w in want do
        if not was[part] or was[part][1] ~= w[1] then
            next_part = part
            if part == "hand_r" or part == "hand_l" then
                break -- the weapon first
            end
        end
    end
    if next_part then
        local w = want[next_part]
        was[next_part] = w
        pcall(game.attach, p, next_part, w[1], w[2])
    else
        goal[p] = nil -- all on
    end
end

game.every(0.03, function()
    for p in table.clone(goal) do
        for _ = 1, 4 do
            if goal[p] and game.entity(p) then
                dress(p)
            end
        end
    end
end)

-- Show what p carries and wears. `hand`: the item id in the hand (or nil);
-- `armour`: { head, chest, legs, boots } ids; `bare`: true while the body
-- is not a person (an animal shape) or a suit covers it.
function M.show(p, hand, armour, bare, suited)
    local want = {}
    if not bare then
        if hand then
            wield(want, hand)
        end
        if not suited then
            for slot = 1, 4 do
                wear(want, slot, armour[slot])
            end
        end
    end
    shown[p] = shown[p] or {}
    goal[p] = want
end

-- What the player sees in their own hand: the model and how it is held. The
-- class weapons and trophies are the same solid models others see; the rest
-- are the flat pictures of the bag.
local SOLID = { farwind = { 0.8, 0, 0 }, quiet_twins = { 1, 0, 0 }, duskfangs = { 1, 0, 0 } }
function M.in_hand(id)
    if not id then
        return "", nil
    end
    if FIT.hands[id] or id == "maul" then
        local h = SOLID[id] or { 1, 0, 0 }
        return "wp_" .. id, { scale = h[1], offset = { x = h[2], y = h[3], z = 0 }, turn = { x = 0, y = 0, z = 0 } }
    end
    return "i_" .. id, nil
end

function M.forget(p)
    shown[p], goal[p] = nil, nil
end

return M
