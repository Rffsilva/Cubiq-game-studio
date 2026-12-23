-- Emberwick: the lamp is out, and somebody has to go up and light it.
-- world: isle
local U = require("util")
local S = require("state")
local F = require("foes")
local H = require("hero")
local T = require("things")
local B = require("bosses")
local L = require("stage")
local Y = require("story")
local health = require("kit/health")
local kit = require("kit/core")

game.set_digging(false)
game.set_fall_limit(0)
game.set_movement{walk = 3.2, run = 6.4, jump = 1.35, gravity = 18, step = 0.56, height = 1.7, width = 0.6, eye_height = 1.55, air_accel = 16, max_fall = 26}
health.settings.respawn_time = 3.2
health.settings.safe_time = 2
kit.screen("hud")
local quests = require("kit/quests")
quests.settings.messages = false
quests.settings.sound = ""
quests.settings.step_sound = ""

local built = false
local function objective(p)
    local state, step = game.quest_state(p, "main")
    local info = game.quest_info("main")
    local text = state == "active" and info and info.steps[step] and info.steps[step].text or (state == "done" and "Walk the island in the morning light." or nil)
    game.ui_set(p, "objective", text)
    local s2, n2 = game.quest_state(p, "cat")
    local cat = game.quest_info("cat")
    game.ui_set(p, "side", s2 == "active" and cat and cat.steps[n2] and cat.steps[n2].text or nil)
end
local function begin(p)
    S.started = true
    game.ui_set(p, "hud_on", true)
    game.quest_start(p, "main")
    objective(p)
    if not S.lamps.lamp_beach then U.say(p, "help", "WASD walk    Shift run    Space jump    Left mouse swing    Right mouse fire    Q dodge    E use    I journal    Esc menu", 24) end
end
game.on("join", function(p, name)
    game.ui(p, "hud")
    S.load(p)
    if not built then built = true T.build() Y.build() end
    H.join(p)
    H.set_max()
    L.join(p)
    local lit, all = T.lamp_count()
    game.ui_set(p, "lamps", lit .. " / " .. all)
    local spot = game.data(p, "spot")
    if spot then
        local at = {}
        for w in string.gmatch(spot, "%S+") do table.insert(at, tonumber(w)) end
        game.move(p, {at[1], at[2] + 0.1, at[3]}, at[4])
        game.set_prop(p, "checkpoint", {x = at[1], y = at[2], z = at[3]})
        game.set_prop(p, "checkpoint_yaw", at[4])
    end
    if game.data(p, "seen_intro") then begin(p)
    else
        game.set_data(p, "seen_intro", true)
        U.act(p, "dead")
        U.scene("intro", function()
            for _, o in game.players() do begin(o) U.rest(o) end
            U.banner("EMBERWICK", "Find the lamp on the beach. Press E to light it.", 6)
        end)
    end
end)
game.on("leave", function(p) H.leave(p) L.leave(p) end)
for _, e in {"quest_start", "quest_step", "quest_done"} do
    game.on(e, function(p, quest)
        game.after(0.05, function() if game.entity(p) then objective(p) end end)
        if e == "quest_step" and quest == "main" then game.sound_to(p, "checkpoint", 0.5) end
    end)
end
