-- world: none
local M, open, host = {}, {}, nil
function M.setup(h) host = h end
function M.open(p) open[p] = true end
function M.close(p) open[p] = nil end
function M.is_open(p) return open[p] == true end
function M.pause(p) game.ui(p, "menu") end
game.on("chat", function(p, text)
    local a, b, c = string.match(text, "^(%a+) ?(%w*) ?(%w*)")
    if a == "new" then host.create(p, { land = b, seed_text = c, name = b, hard = "normal" })
    elseif a == "play" then print("play", host.play(p, tonumber(b)))
    elseif a == "leave" then host.leave(p)
    elseif a == "del" then host.delete(p, tonumber(b))
    elseif a == "list" then for _, w in host.worlds(p) do print(w.slot, w.uid, w.name, w.land, w.day, w.new) end end
end)
return M
