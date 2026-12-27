-- What to do next. Three quests are open from the start (assets/quests): the
-- journey (tools), a town, and the oath (class weapons). The line at the top
-- left follows what the player is doing now.
-- world: none
local kit = require("kit/core")
local saves = require("saves")
local town = require("town")
local quests = require("kit/quests")
local M = {}

local host = {}
function M.setup(h)
    host = h
end

M.ALL = { "journey", "town", "oath" }

-- Something the town or the oath quest waits for has happened. (These share one
-- saved value: a player can only have so many.)
function M.did(p, key)
    if saves.add_step(p, key) then
        game.track(key, p)
    end
end

-- Open the quests that are not yet, without a word for each.
function M.start(p)
    local s = quests.settings
    s.messages, s.step_sound, s.sound = false, "", ""
    for _, name in M.ALL do
        if game.quest_state(p, name) == "none" then
            game.quest_start(p, name)
        end
    end
    game.after(4, function() -- steps done in an earlier visit pass by quietly
        s.messages, s.step_sound, s.sound = true, "beep", "goal"
    end)
end

-- Which quest fits what the player is doing.
function M.fits(p)
    local hand = host.held(p)
    if host.has_class(p) or hand == "bow" or hand == "maul" or string.find(hand or "", "_sword$") then
        return "oath"
    elseif host.in_town(p) or hand == "town_center" then
        return "town"
    end
    return "journey"
end

local function line(p, name)
    local state, i = game.quest_state(p, name)
    local info = game.quest_info(name)
    local step = state == "active" and info and info.steps[i]
    return if step then info.title .. ": " .. step.text else nil
end

game.every(0.5, function()
    for _, p in game.players() do
        if game.entity(p) and host.playing(p) then
            if host.has_class(p) then
                host.flag(p, "oath") -- however they came by it
            end
            local text = line(p, M.fits(p))
            for _, name in M.ALL do
                text = text or line(p, name)
            end
            game.ui_set(p, "goal", text)
        end
    end
end)

-- What a town has come to.
game.every(1, function()
    for p, t in town.towns do
        if not t.loading and game.entity(p) then
            local people, soldiers, farmers, done = 0, 0, 0, {}
            for _, u in t.units do
                people += 1
                if u.def.soldier then
                    soldiers += 1
                elseif u.job.type == "farm" then
                    farmers += 1
                end
            end
            for _, b in t.builds do
                if b.done then
                    done[b.kind] = true
                end
            end
            if (t.got.wood or 0) >= 20 then
                M.did(p, "town_wood")
            end
            if done.house then
                M.did(p, "town_house")
            end
            if people >= 8 then
                M.did(p, "town_people")
            end
            if done.farm and farmers > 0 then
                M.did(p, "town_farm")
            end
            if done.barracks or done.range then
                M.did(p, "town_guard")
            end
            if soldiers >= 3 then
                M.did(p, "town_soldiers")
            end
        end
    end
end)

return M
