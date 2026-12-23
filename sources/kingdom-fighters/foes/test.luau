-- The self test of the foes part (sources/kingdom-fighters/foes/test.py puts it into a copy of the game; never shipped).
local DB, F, AI, Foes, Boss, U
local jobs, queue, running, began, listening = {}, {}, nil, 0, false
local GODS = {"skeleton_morwen", "goblin_skrabba", "orc_gorthak", "troll_ulgrim", "demon_zulvahar", "dragonkin_aurelion"}
local RACES = {"goblin", "skeleton", "orc", "troll", "demon", "dragonkin", "human"}
local COST = {}
local function say(s) game.log("FOES " .. s) end
local function parts()
    if F then return end
    DB, F, AI, Foes, Boss, U = require("db"), require("fight"), require("ai"), require("foes"), require("boss"), require("units")
end
local function hero(pos, place, level, hp)
    local id = game.spawn{kind = "foe", name = "Tester", pos = pos}
    pcall(game.rig, id, "human")
    local w = DB.by_id("weapons", "hammer_2") or DB.get("weapons/club/club")
    local f = F.add(id, {team = "kingdom", place = place, name = "Tester", level = level, rank = 0, race = "human", hp = hp, mana = 1000, stamina = 1000, speed = 260, radius = 25, dmg = 100, weapon = w,
        stats = {strength = 60, intelligence = 0, dexterity = 0, spirit = 0, vitality = 0}, armor = {}, specials = {}, supers = {}})
    f.player = f.player or false
    AI.add(f, DB.get("fighters/brigand") and DB.ref(DB.get("fighters/brigand").ai), {pos = pos})
    return f
end
-- One fight at place number n.
local function open(n, o)
    local race, unit = o.race, o.unit
    local c = {x = 200 + (n % 6) * 60, y = 0, z = 1500 + (n // 6) * 60}
    local place = "foestest" .. n
    local level = o.level or 10
    local j = {o = o, place = place, c = c, name = race .. "/" .. unit, moves = {}, hits = 0, dealt = 0, t = 0, party = {}, phases = {}}
    for k = 1, o.boss and 2 or 1 do table.insert(j.party, hero({x = c.x - 5, y = 0, z = c.z + k * 2 - 3}, place, level, 200000)) end
    local ok, f = pcall(o.boss and Foes.boss or Foes.spawn, {race = race, unit = unit, level = level, pos = c, place = place, party = 1, loot = false, arena = o.boss and {pos = c, radius = o.god and 20 or 13} or nil, first_rest = 60,
        fighter = o.fighter, on_phase = function(_, k) table.insert(j.phases, k) end, on_down = function() j.down = true end})
    if not ok then say("ERROR " .. j.name .. " spawn: " .. tostring(f)) return nil end
    j.f, j.full = f, f.max_hp
    return j
end
local function finish(j, why)
    local moves, n = {}, 0
    for id, k in j.moves do table.insert(moves, id .. "x" .. k) n += k end
    table.sort(moves)
    local run = j.run
    local log = {}
    if run then for k, v in run.log do table.insert(log, k .. "x" .. v) end table.sort(log) end
    say(string.format("%s %s after %d s: hp %d, its hits %d for %d; phases %s; moves %s%s%s", j.name, why, j.t // 30, j.full, j.hits, j.dealt, table.concat(j.phases, ","), table.concat(moves, " "), #log > 0 and "; events " .. table.concat(log, " ") or "",
        run and run.errors and "; ERRORS " .. run.errors or ""))
    Foes.clear(j.place)
    for _, f in table.clone(F.all(j.place)) do AI.remove(f) F.remove(f) if game.entity(f.id) then game.remove(f.id) end end
end
local function step(j)
    j.t += 1
    local f, o = j.f, j.o
    j.run = j.run or Boss.of(f)
    local run = j.run
    for _, h in j.party do
        h.hp = math.max(h.hp, h.max_hp * 0.5)
        if h.dead then F.revive(h, 100) end
    end
    if o.boss then
        -- The rest between a god's phases is cut short; Health goes steadily; helpers are struck in turn.
        if run and run.god and run.rest > 60 then run.rest = 60 end
        if j.t % 15 == 0 and not f.dead then
            if not f.safe and not f.no_harm and not (o.god and run.pt < 1500) then
                local share = o.god and (run.pt or 0) > 900 and 1.2 or 1
                F.hurt(f, f.max_hp * share / 100, j.party[1], {true_damage = true})
            end
        end
        if j.t % 20 == 0 and run then
            local list = {}
            for _, h in run.helpers do if not h.dead and not h.safe then table.insert(list, h) end end
            table.sort(list, function(a, b) return a.hp / a.max_hp < b.hp / b.max_hp end)
            local h = list[1]
            if run.kit and run.kit.god and run.phase == 1 and run.eaten and run.eaten < 2 then h = nil end
            if h then
                local a = DB.ref(j.party[1].weapon.light_attack)
                F.hit(j.party[1], h, a, {sure = true, damage = h.max_hp / 2, no_block = true})
            end
        end
        -- What a player would do about the mechanic.
        if run and j.t % 5 == 0 then
            local at = o.unit == "orc_brakka" and run.up and run:m(Boss.geo.ring(vector.zero, run.post * 2 + 1, 8, 260))
            for _, py in o.unit == "demon_zulvahar" and run.phase == 4 and run.pylons or {} do if py.cut <= 0 then at = run:m(py.pos) end end
            if at then F.warp(j.party[1], at) end
        end
        if f.foes.bones and not j.bones then j.bones = true j.moves.BONES = (j.moves.BONES or 0) + 1 elseif not f.foes.bones then j.bones = nil end
        local limit = o.god and 9000 or 3600
        if j.down then finish(j, "down") return true end
        if j.t > limit then finish(j, "STILL UP (" .. math.floor(f.hp * 100 / f.max_hp) .. "%)") return true end
        return false
    end
    if j.t > 420 and not f.dead then F.hurt(f, f.max_hp / 60, j.party[1], {true_damage = true}) end
    if f.gone or f.dead then finish(j, "down") return true end
    if j.t > 1500 then finish(j, "STILL UP") return true end
    return false
end
local function listen()
    F.on("active", function(f, act) for _, j in jobs do if j.f == f then j.moves[act.a.id] = (j.moves[act.a.id] or 0) + 1 end end end)
    F.on("hit", function(h) for _, j in jobs do if h.src and h.src.place == j.place and h.src.team == "wild" then j.hits += 1 j.dealt += h.damage or 0 end end end)
end
-- Two rules a plain fight seldom shows: Throk's bare hands while the axe flies, the Grave Knight's wall that sends shots back.
local function probe()
    local c = {x = 200, y = 0, z = 1500}
    local h = hero({x = 206, y = 0, z = 1500}, "probe", 10, 1e6)
    h.still = true
    local throk = Foes.boss{race = "orc", unit = "orc_warchief", level = 10, pos = c, place = "probe", loot = false, arena = {pos = c, radius = 13}}
    local axe, seen, spare = throk.weapon.id, {}, {x = 260, y = 0, z = 1500}
    F.start(throk, DB.get("bosses/warchief/hurl_the_axe"), {dir = {x = 1, y = 0, z = 0}, target = h, free = true, force = true})
    for k = 1, 80 do game.after(k / 10, function() seen[throk.weapon.id] = true if k == 80 then
        say("probe: Throk held " .. axe .. " and " .. (seen.warchief_fists and "bare hands" or "ERROR never bare hands") .. ", at the end " .. throk.weapon.id)
        Foes.clear("probe")
    end end) end
    local g = hero({x = 266, y = 0, z = 1500}, "probe2", 10, 1e6)
    g.still = true
    local knight = Foes.boss{race = "skeleton", unit = "skeleton_grave_knight", level = 10, pos = spare, place = "probe2", loot = false, arena = {pos = spare, radius = 13}}
    F.start(knight, DB.get("bosses/grave_knight/shield_wall"), {dir = {x = 1, y = 0, z = 0}, target = g, free = true, force = true})
    local bolt = DB.get("bosses/hexmaster/hex_bolt")
    for k = 5, 25 do game.after(k / 10, function() if not knight.gone then F.shot(g, bolt, DB.ref(bolt.projectile), {x = 264, y = 1, z = 1500}, {x = -1, y = 0, z = 0}) end end) end
    game.after(8.5, function() say("probe: shots sent back " .. (Boss.of(knight).log.mirror or "ERROR none")) Foes.clear("probe2") say("done") running = nil end)
end
local function start(cmd)
    parts()
    if not listening then listening = true listen() end
    running, queue, began = cmd, {}, 0
    if cmd == "probe" then probe() return end
    if cmd == "load" then
        local c = {x = 200, y = 0, z = 1500}
        for k = 1, 4 do hero({x = 200 + k * 2, y = 0, z = 1500}, "load", 10, 1e7) end
        for i, race in {"goblin", "skeleton", "orc", "troll"} do
            for k = 1, 10 do Foes.spawn{race = race, unit = k % 5 == 0 and "champion" or "grunt", archer = k % 3 == 0, level = 10, pos = {x = 185 + k * 3, y = 0, z = 1485 + i * 7}, place = "load", loot = false, variant = k} end
        end
        return
    end
    if cmd == "units" then
        for _, race in RACES do for _, u in {"grunt", "champion", "elite"} do table.insert(queue, {race = race, unit = u}) end end
        for _, race in RACES do for _, r in Foes.roster(race) do table.insert(queue, {race = race, unit = "fighter", fighter = r, level = 20}) end end
        for _, path in DB.list("units") do
            local u = DB.get(path)
            local race = string.match(u.id, "^(%a+)_")
            if u.category ~= 2 and u.id ~= "fighter" and not (u.id == "grunt" or u.id == "champion" or u.id == "elite") then table.insert(queue, {race = table.find(RACES, race) and race or "goblin", unit = u.id}) end
        end
        return
    end
    for _, path in DB.list("units") do
        local u = DB.get(path)
        local race = string.match(u.id, "^(%a+)_")
        local god = table.find(GODS, u.id) ~= nil
        if u.category == 2 and u.id ~= "orc_twin" and (cmd == "gods" and god or cmd == "bosses" and not god or string.find(u.id, cmd, 1, true)) then table.insert(queue, {race = race, unit = u.id, boss = true, god = god}) end
    end
end
game.on("chat", function(_, text)
    local cmd = string.match(text, "^foes (%S+)")
    if cmd then local ok, err = pcall(start, cmd) if not ok then say("ERROR " .. tostring(err)) say("done") running = nil end end
end)
local worst, sum, count = 0, 0, 0
game.on("tick", function()
    if not running then return end
    began += 1
    if running == "probe" then return end
    if running == "load" then
        for _, f in F.all("load") do if f.team == "wild" then f.hp = f.max_hp end end
        if began > 90 then sum += AI.cost count += 1 worst = math.max(worst, AI.cost) end
        if began == 1000 then say(string.format("load: 40 monsters, AI %.2f ms a tick on average, %.2f at worst (smoothed)", sum / count, worst)) say("done") running = nil Foes.clear("load") end
        return
    end
    for n = 0, 11 do
        local j = jobs[n]
        if j then
            local ok, over = pcall(step, j)
            if not ok then say("ERROR " .. j.name .. ": " .. tostring(over)) pcall(finish, j, "BROKEN") end
            if not ok or over then jobs[n] = nil end
        elseif #queue > 0 then jobs[n] = open(n, table.remove(queue, 1)) end
    end
    if #queue == 0 and next(jobs) == nil then say("done") running = nil end
end)
