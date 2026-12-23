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
    elseif w[1] == "kill" then for _, e in F.all(f.place) do if e.foes and not e.dead and (not w[2] or require("units").dist(e.pos, f.pos) < tonumber(w[2])) then e.foes.bones, e.foes.bones_left, e.no_harm = nil, 0, nil F.hurt(e, 1e6, f, {true_damage = true}) end end
    elseif w[1] == "safe" then f.max_hp = 1e6 f.hp = 1e6
    elseif w[1] == "die" then F.hurt(f, 1e7, nil, {true_damage = true})
    elseif w[1] == "hurt" then f.hp = math.floor(f.max_hp / 2)
    elseif w[1] == "flag" then S.char(p).flags["world_boss_" .. w[2]] = tonumber(w[3]) or 1
    elseif w[1] == "sky" then local r, n = run.patrols[tonumber(w[2])], tonumber(w[3]) or 12 F.warp(f, {x = r.at.x, y = game.ground(r.at.x, r.at.z + n) + .1, z = r.at.z + n})
    elseif w[1] == "map" then local m = Lands.map(p) game.log(m.name .. " " .. #m.marks .. " marks") for _, l in Lands.list(p) do game.log(l.id .. " " .. tostring(l.open) .. " " .. l.god.name) end
    elseif w[1] == "clock" then -- how long each part's tick takes from now on: "clock" again tells it
        if T.time then
            local list = {}
            for n, c in T.time do if c.n > 0 then table.insert(list, {n = n, avg = c.sum / c.n, most = c.most}) end end
            table.sort(list, function(q, r) return q.avg > r.avg end)
            local text, sum = {}, 0
            for i, c in list do sum += c.avg if i <= 12 then table.insert(text, string.format("%s %.1f/%.0f", c.n, c.avg, c.most)) end end
            game.log(string.format("clock sum %.1f ms a tick: ", sum) .. table.concat(text, ", "))
        end
        local first = T.time == nil
        T.time = T.time or {}
        for _, n in {"look", "fx", "sound", "fight", "skills_fx", "uniques", "player", "foes", "boss", "sheet", "loot", "skillbook", "quests", "realm", "trades", "npcs", "camera", "castle", "lands", "hud", "ui"} do
            local m = require(n)
            if first and m.tick then
                local old = m.tick
                m.tick = function(dt) local at = game.clock() old(dt) local c, ms = T.time[n], game.clock() - at c.n += 1 c.sum += ms c.most = math.max(c.most, ms) end
            end
            T.time[n] = {n = 0, sum = 0, most = 0}
        end
    elseif w[1] == "path" then -- what a search for the way from one camp to another costs, by its limit
        local q, r = run.camps[tonumber(w[2])], run.camps[tonumber(w[3])]
        for _, most in {300, 600, 1200, 4000} do
            local at = game.clock()
            local way = game.path({x = q.x, y = q.y, z = q.z}, {x = r.x, y = r.y, z = r.z}, {jump = false, max_nodes = most})
            game.log(string.format("path %d nodes: %.1f ms, %s", most, game.clock() - at, way and way.points and #way.points .. " points" .. (way.partial and " partial" or "") or "none"))
        end
    elseif w[1] == "sight" then -- how many of the places one walks need a camera steeper than usual, and where none sees the player
        local d, far, n, steep, blind, list = require("land_" .. w[2]), tonumber(w[3]) or 13, 0, 0, 0, {}
        local j = 1
        local function some()
            for _ = 1, 6 do
                local row = d.rows[j]
                if not row then game.log("sight " .. w[2] .. " " .. n .. " steep " .. steep .. " blind " .. blind .. " " .. table.concat(list, " ")) return end
                for i = 1, 100 do
                    local c = string.sub(row, i, i)
                    if c == "." or c == "=" then
                        local x, z = d.x - 100 + i * 2 - 1, d.z - 100 + j * 2 - 1
                        local y = game.ground(x, z, 12)
                        if y then
                            n += 1
                            local function free(pitch) local a = math.rad(pitch) return not game.raycast({x = x, y = y + 2.02, z = z}, {x = 0, y = math.sin(a), z = math.cos(a)}, far) end
                            if not free(52) then steep += 1 if not free(64) and not free(76) and not free(86) then blind += 1 if #list < 30 then table.insert(list, i .. "," .. j) end end end
                        end
                    end
                end
                j += 1
            end
            game.after(.1, some)
        end
        some()
    elseif w[1] == "bounties" then for _, j in Lands.bounties(p).jobs do game.log(j.text .. " " .. j.gold .. " " .. tostring(j.ready)) end
    elseif w[1] == "claim" then game.log("claim " .. tostring(Lands.claim(p, tonumber(w[2]))) .. " gold " .. S.account(p).wallet.gold)
    elseif w[1] == "gold" then S.gold(p, tonumber(w[2])) end
    if w[1] ~= "" then game.log(text .. " -> " .. state(p)) end
end
return T
