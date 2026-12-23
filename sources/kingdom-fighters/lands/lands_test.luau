-- world: none
-- The lands' own test, put into a copy of the game by test.py: chat lines that go somewhere, fell somebody or tell how the outing stands.
local T = {}
local Lands, Go, F, S = require("lands"), require("go"), require("fight"), require("sheet")
local function num(n) return n and math.floor(n * 10) / 10 end
local function state(p)
    local run = Lands.run(p)
    local e = game.entity(p)
    if not run then return "not out " .. num(e.pos.x) .. " " .. num(e.pos.y) .. " " .. num(e.pos.z) end
    local t = {}
    for k, c in run.camps do if c.state ~= 0 then table.insert(t, k .. ":" .. (c.boss or c.purpose or c.god) .. (c.hard and "!" or "") .. " st" .. c.state .. (c.awake and " awake " or " ") .. #c.foes .. (c.ready and " READY" or "") .. (c.taken and " taken" or "")) end end
    for i, g in run.patrols do table.insert(t, "p" .. i .. " st" .. g.state .. (g.awake and " awake" or "") .. " " .. math.floor(g.at.x) .. "," .. math.floor(g.at.z) .. " n" .. #g.foes) end
    local f = require("player").fighter(p)
    return run.id .. " L" .. run.level .. " at " .. num(e.pos.x) .. " " .. num(e.pos.y) .. " " .. num(e.pos.z) .. " hp " .. (f and math.floor(f.hp) .. "/" .. f.max_hp or "?") .. " q" .. #run.queue .. " | " .. table.concat(t, "; ")
end
function T.chat(p, text)
    local w = string.split(text, " ")
    local run, f = Lands.run(p), require("player").fighter(p)
    if w[1] == "new" then if not S.char(p) then S.create(p, {name = "Test", class = w[2] or "barbarian"}) end require("ui").close(p)
    elseif w[1] == "go" then Go.to(p, "lands", {land = w[2], arena = w[3] == "arena" or nil})
    elseif w[1] == "lvl" then S.char(p).level = tonumber(w[2]) S.touch(p) if Lands.run(p) then end
    elseif w[1] == "tp" then F.warp(f, {x = tonumber(w[2]), y = game.ground(tonumber(w[2]), tonumber(w[3])) + .1, z = tonumber(w[3])})
    elseif w[1] == "camp" then local c = run.camps[tonumber(w[2])] local dz = tonumber(w[3]) or 5 F.warp(f, {x = c.x, y = game.ground(c.x, c.z + dz) + .1, z = c.z + dz})
    elseif w[1] == "chest" then local c = run.camps[tonumber(w[2])].chest F.warp(f, {x = c.x, y = c.y + .1, z = c.z + 1.6})
    elseif w[1] == "at" then local q = run.d[w[2]] q = q.use or q F.warp(f, {x = q.x, y = (q.y or game.ground(q.x, q.z)) + .1, z = q.z + (tonumber(w[3]) or 1.5)})
    elseif w[1] == "kill" then for _, e in F.all(f.place) do if e.foes and not e.dead and (not w[2] or require("units").dist(e.pos, f.pos) < tonumber(w[2])) then F.hurt(e, 1e6, f, {true_damage = true}) end end
    elseif w[1] == "safe" then f.max_hp = 1e6 f.hp = 1e6
    elseif w[1] == "die" then F.hurt(f, 1e7, nil, {true_damage = true})
    elseif w[1] == "hurt" then f.hp = math.floor(f.max_hp / 2)
    elseif w[1] == "flag" then S.char(p).flags["world_boss_" .. w[2]] = tonumber(w[3]) or 1
    elseif w[1] == "sky" then local r, n = run.patrols[tonumber(w[2])], tonumber(w[3]) or 12 F.warp(f, {x = r.at.x, y = game.ground(r.at.x, r.at.z + n) + .1, z = r.at.z + n})
    elseif w[1] == "map" then local m = Lands.map(p) game.log(m.name .. " " .. #m.marks .. " marks") for _, l in Lands.list(p) do game.log(l.id .. " " .. tostring(l.open) .. " " .. l.god.name) end
    elseif w[1] == "bounties" then for _, j in Lands.bounties(p).jobs do game.log(j.text .. " " .. j.gold .. " " .. tostring(j.ready)) end
    elseif w[1] == "claim" then game.log("claim " .. tostring(Lands.claim(p, tonumber(w[2]))) .. " gold " .. S.account(p).wallet.gold)
    elseif w[1] == "gold" then S.gold(p, tonumber(w[2])) end
    if w[1] ~= "" then game.log(text .. " -> " .. state(p)) end
end
return T
