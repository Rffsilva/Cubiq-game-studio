-- Reads the rigs that look asks for, one a tick. It stands alone because the engine counts a slow tick against the
-- script that had it, and a script with three of them within ten seconds is stopped: this one spaces them out.
local Look = require("look")
local PAUSE, SETTLE = 6, 2.2                -- seconds after a slow one; a project written just now is read anew every time for two seconds
local born, free, slow = nil, 0, 0
game.on("tick", function()
    born = born or game.clock()
    if not Look.wanted() or game.time() < free or game.clock() - born < SETTLE * 1000 then return end
    if game.time_left() < 38 and slow < 20 then slow += 1 return end        -- a busy tick: not on top of that
    slow = 0
    local t = game.clock()
    free = game.time() + PAUSE              -- stands if this very call is cut short
    Look.read()
    if game.clock() - t < 45 then free = 0 end
end)
