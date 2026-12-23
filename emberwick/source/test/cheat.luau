-- For tests only: chat commands that jump through the game. Not part of the game.
-- world: isle
local U = require("util")
local S = require("state")
local H = require("hero")
local F = require("foes")
local T = require("things")
local B = require("bosses")
game.on("chat", function(p, text)
    local w = {}
    for x in string.gmatch(text, "%S+") do table.insert(w, x) end
    if w[1] == "tp" then game.set_motion(p, nil) game.move(p, {tonumber(w[2]), tonumber(w[3]), tonumber(w[4])}, tonumber(w[5] or "0")) H.list[p].dry = U.v({tonumber(w[2]), tonumber(w[3]), tonumber(w[4])}) H.list[p].dry_next = nil
    elseif w[1] == "flame" then S.flames[w[2]] = true H.choose(p, w[2]) H.refresh_all()
    elseif w[1] == "set" then S.set(w[2])
    elseif w[1] == "flag" then S.flag(w[2])
    elseif w[1] == "god" then S.hearts = 60 H.set_max() game.after(0.1, function() require("kit/health").heal(p, 9999) end) H.god = true
    elseif w[1] == "hurtboss" then if B.now then B.wound(B.now, tonumber(w[2]), p) end
    elseif w[1] == "foes" then for id, f in F.list do local e = game.entity(id) if e then game.log(e.name, e.pos.x, e.pos.y, e.pos.z, f.state) end end
    end
end)
