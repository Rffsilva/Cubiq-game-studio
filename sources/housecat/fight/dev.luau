-- world: house
-- for trying things out; not in the game
local Y, F, U, C = require("prey"), require("fight"), require("util"), require("cat")
game.on("chat", function(p, t)
    local c = C.cats[p]
    if t == "wasp" then Y.spawn_wasp(U.v(c.pos.x + 3, c.pos.y + 2.5, c.pos.z + 2))
    elseif t == "duel" then C.duel(c)
    elseif t == "win" then c.duel.hits = 2
    elseif t:sub(1, 5) == "hour " then game.set_time_of_day(tonumber(t:sub(6)), 1000)
    elseif t:sub(1, 3) == "go " then local v = {} for q in t:gmatch("[%-%d.]+") do v[#v + 1] = tonumber(q) end game.move(p, U.v(v[1], v[2], v[3]), v[4]) end
end)

local auto
game.on("chat", function(p, t) if t == "auto" then auto = p elseif t == "manual" then auto = nil end end)
game.on("tick", function()
    local d = auto and F.duels[auto]
    if not d then return end
    if d.phase == "threat" and d.t > 0.45 and (d.jumped or 9) > 1 then F.press(d, "jump") end
    if d.phase == "open" and d.t > 0.4 then F.press(d, "primary") end
end)
game.on("chat", function(p, t) local d = F.duels[p] if d and t:sub(1, 6) == "press " then F.press(d, t:sub(7)) end end)
game.on("chat", function(p, t) local M, H = require("him"), require("house") if t:sub(1, 5) == "skip " then M.skip(tonumber(t:sub(6))) elseif t == "fill" then H.fill_bowl() elseif t == "empty" then H.food = 0 H.show_food() end end)
