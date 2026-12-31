-- What the game remembers for a player, kept apart for each world: world 3
-- keeps its values under "3/...". What belongs to the person and not to a
-- world (settings, the list of worlds) uses game.data with "me_" keys.
-- world: none
local M = {}

M.SLOTS = 6 -- worlds a player can keep
local uid = nil -- the number of the world being played, nil: none

-- The quest log reads its goals straight from the player's data, so these
-- are written there too, and put in place when a world is opened.
local QUEST = {
    "got_log", "made_planks", "placed_workbench", "made_pick", "got_stone", "placed_kiln", "placed_lantern", "slept", "harvested", "smelted",
    "iron_pick", "looted", "got_starstone", "champion", "founded", "ran_town", "oath", "trial_won",
}
local MIRROR = {}
for _, k in QUEST do
    MIRROR[k] = true
end
local LOG = { "quest_journey", "quest_journey_done", "quest_journey_step", "quest_journey_count" }
for _, id in { "logs", "planks", "bench", "pick", "stone", "kiln", "light", "bed", "crop", "smelt", "ironpick", "ruin", "star", "warden" } do
    table.insert(LOG, "quest_journey_" .. id)
end

-- What the town and the oath quest wait for: kept together in one value for
-- each world ("steps"), since a player can only have so many.
local STEPS = {
    "town_wood", "town_house", "town_people", "town_farm", "town_guard", "town_soldiers", "oath_skills", "oath_foes", "oath_boss", "oath_city",
}
local NEW_LOG = {
    town = { "found", "table", "wood", "house", "people", "farm", "guard", "soldiers" },
    oath = { "take", "skills", "foes", "trial", "boss", "city" },
}

function M.has_step(p, key)
    return uid ~= nil and string.find("," .. (game.data(p, uid .. "/steps") or "") .. ",", "," .. key .. ",", 1, true) ~= nil
end

function M.add_step(p, key)
    if not uid or M.has_step(p, key) then
        return false
    end
    local before = game.data(p, uid .. "/steps")
    game.set_data(p, uid .. "/steps", if before then before .. "," .. key else key)
    game.set_data(p, key, true)
    return true
end

function M.data(p, key)
    return if uid then game.data(p, uid .. "/" .. key) else nil
end

function M.set_data(p, key, value)
    if not uid then
        return
    end
    game.set_data(p, uid .. "/" .. key, value)
    if MIRROR[key] then
        game.set_data(p, key, value)
    end
end

function M.current()
    return uid
end

-- The quest log's own lines, into the world's save.
function M.keep_log(p)
    if uid then
        for _, k in LOG do
            local v = game.data(p, k)
            if v ~= game.data(p, uid .. "/" .. k) then
                game.set_data(p, uid .. "/" .. k, v)
            end
        end
    end
end

-- Play world number n from now on (nil: none).
function M.use(n)
    uid = n
end

-- Put the quest log of the world being played in front of the engine.
function M.show_log(p)
    for _, list in { QUEST, LOG } do
        for _, k in list do
            local v = game.data(p, uid .. "/" .. k)
            if game.data(p, k) ~= v then
                game.set_data(p, k, v)
            end
        end
    end
    -- The town and the oath start over in the log and pass what is done already.
    for name, ids in NEW_LOG do
        for _, k in { "", "_done", "_step", "_count" } do
            game.set_data(p, "quest_" .. name .. k, nil)
        end
        for _, id in ids do
            game.set_data(p, "quest_" .. name .. "_" .. id, nil)
        end
    end
    for _, k in STEPS do
        game.set_data(p, k, if M.has_step(p, k) then true else nil)
    end
end

---------------------------------------------------------------- the list of worlds

-- "me_world3" = "uid|land|hard|hero|x,z|name"; what is where on the land is
-- in "me_place3" and "me_place3b" (lands.luau).
function M.worlds(p)
    local out = {}
    for slot = 1, M.SLOTS do
        local text = game.data(p, "me_world" .. slot)
        local n, land, hard, hero, seed, name = string.match(text or "", "^(%d+)|([^|]*)|([^|]*)|([^|]*)|([^|]*)|(.*)$")
        if n then
            table.insert(out, {
                slot = slot, uid = tonumber(n), land = land, hard = hard, hero = hero, seed = seed, name = name,
                day = game.data(p, n .. "/day") or 1, new = game.data(p, n .. "/started") == nil,
            })
        end
    end
    return out
end

function M.world(p, slot)
    for _, w in M.worlds(p) do
        if w.slot == slot then
            return w
        end
    end
    return nil
end

function M.write_world(p, w)
    game.set_data(p, "me_world" .. w.slot, table.concat({ w.uid, w.land, w.hard, w.hero, w.seed, w.name }, "|"))
end

-- A free place in the list, with a number no world had before.
function M.add_world(p, w)
    for slot = 1, M.SLOTS do
        if not game.data(p, "me_world" .. slot) then
            w.slot, w.uid = slot, (game.data(p, "me_count") or 0) + 1
            game.set_data(p, "me_count", w.uid)
            M.write_world(p, w)
            return w
        end
    end
    return nil
end

-- Every key a world may have, but for chests and kilns (their number is not
-- used again, so what is left of them does no harm).
local function keys(fn)
    for _, k in {
        "started", "bag1", "bag2", "food", "day", "hour", "at", "home", "satchel", "satchel_at", "xp", "suit", "wolf", "oath", "founded", "town", "town_kit",
        "town_keys", "wore_suit", "trial_won", "ran_town", "opened_bag", "ate", "planted", "loot1", "loot2", "loot3", "loot4",
        "won_harrow", "won_bramble", "won_crag", "won_dune", "won_rime", "won_heart",
        "city_harrowgate", "city_rootholm", "city_cinderforge", "city_sunspire", "city_frostport",
    } do
        fn(k)
    end
    for _, list in { QUEST, LOG } do
        for _, k in list do
            fn(k)
        end
    end
    for name, n in { w = 400, tb = 8, tu = 1, tf = 6, tx = 1 } do
        for i = 1, n do
            fn(name .. i)
        end
    end
end

function M.delete_world(p, slot)
    local w = M.world(p, slot)
    if not w then
        return
    end
    keys(function(k)
        if game.data(p, w.uid .. "/" .. k) ~= nil then
            game.set_data(p, w.uid .. "/" .. k, nil)
        end
    end)
    for _, k in { "me_world", "me_place" } do
        game.set_data(p, k .. slot, nil)
    end
    if game.data(p, "me_last") == slot then
        game.set_data(p, "me_last", nil)
    end
end

-- The one world of version 0.14 and older becomes the first in the list.
-- Its old values stay too, so the older game still finds them.
function M.bring_old(p)
    if game.data(p, "me_count") or game.data(p, "started") ~= 3 then
        return
    end
    local w = M.add_world(p, { land = "overland", hard = "normal", hero = "wayfarer", seed = "", name = "My first world" })
    keys(function(k)
        local v = game.data(p, k)
        if v ~= nil then
            game.set_data(p, w.uid .. "/" .. k, v)
        end
    end)
    game.set_data(p, "me_last", w.slot)
    return w
end

return M
